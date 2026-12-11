module Roupe
  module TypeChecker
    # What a name stands for in a formula: the SMT term of its value, and its type
    Bound = ::Data.define(:term, :type)

    # A field that a reader or a field of `data` reads, and the type of its values. An observer of `Array`, `Hash`, or
    # `String` is a function of the state of the object, which is the field `Array#`: `(Array#size (Array#.3 xs))`.
    # The state of a frozen object is of the version `frozen`, which does not change: `(Array#size (Array#frozen xs))`.
    Accessor = ::Data.define(:family, :type, :observer, :fixed) do
      def initialize(observer: nil, fixed: nil, **fields)
        super
      end

      def read(locals, object)
        version = fixed
        state = version ? ::Roupe::TypeChecker::SMT.apply(version, [object]) : locals.read(family, object)
        function = observer
        function ? ::Roupe::TypeChecker::SMT.apply(function, [state]) : state
      end
    end

    # What a call that changes the representation of its receiver keeps. `self_term` is `self` of the method that calls,
    # and `inside` says that the receiver is `self`, of its representation, or new, so that it does not own `self`.
    # `unowned` and `owned` are the objects of the local variables that are shared or new, and of the representation of
    # `self`, by the types of the variables at the call.
    Kept = ::Data.define(:receiver, :self_term, :inside, :unowned, :owned) do
      def initialize(self_term: nil, **fields)
        super
      end
    end

    # The names of a formula: the variables, `self` whose instance variables `@x` are, and the state where the formula
    # holds. In `ensures`, `post` is the state after the method, where `x′` is read, and `result` is its value. They are
    # nil elsewhere. `narrowed` has the types of the values, by their terms, that the conditions on the left narrow, as
    # `x ≠ nil` in `x ≠ nil ⇒ x > 0`.
    SpecScope = ::Data.define(:variables, :receiver, :state, :post, :result, :type_context, :narrowed) do
      def initialize(receiver: nil, post: nil, result: nil, **fields)
        super
      end
    end

    # Translates the formulas of contracts into SMT terms, and proves them with Z3.
    #
    # The values of Ruby are of the sort `Value`. `nil`, `true`, `false`, and the symbols are the constants `v.nil`,
    # `v.true`, `v.false`, and `v.:name`, which are different from each other. `(|is C| x)` is `x.is_a?(C)`, which holds
    # for the constants as the subtyping says, and which holds for a class and the ancestors of the class but not for
    # another class. An integer is `(v.int n)` of the number `n` of the sort `Int`, which `(int.of x)` gives back: a
    # query says it for the integers and the values of `Integer` in it.
    #
    # In a query, the classes are numbered so that the numbers of a class and of the classes that inherit it are an
    # interval, and `(|is C| x)` is written as `(class.of x)` in the interval of `C`: a class in another is its
    # ancestor, and two classes apart do not have an object of both. A module keeps its predicate.
    #
    # A field is a function from the objects to the values, with a version for each change. `(=frame f g o)` says that
    # the version `f` is `g` except at the object `o`, and `(=same f g)` that they are the same: a query writes them
    # for the objects in it. `(=kept f g r ...)` says that `f` is `g` at the objects that the receiver `r` of a call
    # does not own, directly or through their owners, which the types tell: a shared object has no owner, and the
    # object in a field of type `own T` is owned by the object that has the field.
    class Verifier
      def initialize(definitions, subtyping, values, diagnostics)
        @definitions = definitions
        @subtyping = subtyping
        @values = values
        @solver = ::Roupe::TypeChecker::SMT::Solver.new
        @diagnostics = diagnostics
        # The error of the first proof that Z3 did not run for, which `close` reports
        @unavailable = nil
        @checked = {}
        # Whether the objects of each class can be shared while they have owners, and the classes whose methods give
        # `self` to other objects, under `:classes`
        @gives = {}
        @givers = {}
        # The names of the ancestors of the classes
        @ancestors = {}
      end

      # Stops Z3. When it did not run, the proofs were not checked: one error says so, where the first of them is.
      def close
        @solver.close
        unavailable = @unavailable
        if unavailable
          @diagnostics << unavailable
        end
        @unavailable = nil
      end

      private def error(message, location)
        @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
      end

      # --- Values

      def nil_value
        ::Roupe::TypeChecker::SMT.name("v.nil")
      end

      def true_value
        ::Roupe::TypeChecker::SMT.name("v.true")
      end

      def false_value
        ::Roupe::TypeChecker::SMT.name("v.false")
      end

      def symbol_value(symbol)
        ::Roupe::TypeChecker::SMT.name("v.:#{symbol}")
      end

      def integer_value(number)
        ::Roupe::TypeChecker::SMT.integer(::Roupe::TypeChecker::SMT.number(number))
      end

      # Neither `nil` nor `false`
      def truthy(value)
        ::Roupe::TypeChecker::SMT.conjunction([::Roupe::TypeChecker::SMT.negation(::Roupe::TypeChecker::SMT.equality(value, nil_value)), ::Roupe::TypeChecker::SMT.negation(::Roupe::TypeChecker::SMT.equality(value, false_value))])
      end

      def instance_of(path, value)
        ::Roupe::TypeChecker::SMT.apply("is #{path.join("::")}", [value])
      end

      # A new value of the type
      def fresh(label, subject)
        ::Roupe::TypeChecker::SMT.name(@values.fresh(label, subject))
      end

      # The fact that the value has the type
      def type_fact(value, subject)
        ::Roupe::TypeChecker::SMT.disjunction(members(subject).map { |member| member_fact(value, member) })
      end

      private def member_fact(value, member)
        case member
        when ::Roupe::TypeChecker::Types::Nil
          ::Roupe::TypeChecker::SMT.equality(value, nil_value)
        when ::Roupe::TypeChecker::Types::Bool
          ::Roupe::TypeChecker::SMT.disjunction([::Roupe::TypeChecker::SMT.equality(value, true_value), ::Roupe::TypeChecker::SMT.equality(value, false_value)])
        when ::Roupe::TypeChecker::Types::Literal
          literal = member.value
          case literal
          when true
            ::Roupe::TypeChecker::SMT.equality(value, true_value)
          when false
            ::Roupe::TypeChecker::SMT.equality(value, false_value)
          when ::Symbol
            ::Roupe::TypeChecker::SMT.equality(value, symbol_value(literal))
          when ::Integer
            ::Roupe::TypeChecker::SMT.equality(value, integer_value(literal))
          else
            instance_of(@subtyping.literal_class(member).name, value)
          end
        when ::Roupe::TypeChecker::Types::ClassInstance
          instance_of(member.name, value)
        when ::Roupe::TypeChecker::Types::Refinement
          ::Roupe::TypeChecker::SMT.conjunction([type_fact(value, member.base), refinement_fact(member, value) || ::Roupe::TypeChecker::SMT.truth])
        when ::Roupe::TypeChecker::Types::Tuple
          instance_of([:Array], value)
        when ::Roupe::TypeChecker::Types::Record
          instance_of([:Hash], value)
        when ::Roupe::TypeChecker::Types::Function
          instance_of([:Proc], value)
        when ::Roupe::TypeChecker::Types::Bottom
          ::Roupe::TypeChecker::SMT.falsity
        else
          ::Roupe::TypeChecker::SMT.truth
        end
      end

      # The formula of the refinement about the value, or nil when it cannot be translated, as the errors of the formula
      # are reported where the refinement is declared
      def refinement_fact(refinement, value)
        count = @diagnostics.size
        term = refinement_formula(refinement, value)
        if @diagnostics.size > count
          @diagnostics.slice!(count..)
          return nil
        end
        term
      end

      # Reports the errors of the formula of the refinement, which reads its value, the fields that do not change, and
      # constants, once for each refinement
      def check_refinement(refinement)
        location = refinement.formula.location
        key = "#{location.source.name}:#{location.start_pos}"
        if @checked.key?(key)
          return
        end
        @checked[key] = true
        term = refinement_formula(refinement, ::Roupe::TypeChecker::SMT.name("value"))
        unless term
          return
        end
        functions = {}
        ::Roupe::TypeChecker::SMT.functions(term, functions)
        changing = functions.keys.any? do |function|
          # The state of a frozen object does not change
          version = @values.frozen_version?(function) ? nil : @values.version(function)
          family = version ? @values.family(version.family) : nil
          family ? family.mutable : false
        end
        if changing
          node = refinement.formula
          error("`#{node.location.text.gsub(/\s+/, " ")}` reads a field that changes, which a refinement cannot: write it in an `invariant`", node.location)
        end
      end

      # The formula of the refinement, whose name is the value
      private def refinement_formula(refinement, value)
        scope = ::Roupe::TypeChecker::SpecScope.new(
          variables: { refinement.name => ::Roupe::TypeChecker::Bound.new(term: value, type: refinement.base) }, receiver: nil, state: ::Roupe::TypeChecker::Locals.empty(@values),
          post: nil, result: nil, type_context: refinement.context, narrowed: {}
        )
        formula(refinement.formula, scope, {})
      end

      private def members(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Alias
          members(@definitions.expand(subject))
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| members(member) }
        else
          [subject]
        end
      end

      # --- Fields

      # The field of an instance variable of the class
      def instance_family(path, name)
        definition = @definitions.class_definition(path)
        variable = definition ? definition.instance_variables[name] : nil
        unless variable
          return nil
        end
        family = "#{path.join("::")}#{name}"
        @values.declare_family(::Roupe::TypeChecker::Family.new(name: family, type: variable.type, mutable: variable.kind == :var))
        family
      end

      # The classes of `extern` whose objects have states, which their methods that are not `pure` change
      def observed?(path)
        [[:Array], [:Hash], [:String]].include?(path)
      end

      # The field of the states of the objects of the class
      def state_family(path)
        family = "#{path.join("::")}#"
        @values.declare_family(::Roupe::TypeChecker::Family.new(name: family, type: ::Roupe::TypeChecker::Types::Unknown.new, mutable: true))
        family
      end

      # The class whose states the field has
      def state_class(family)
        [[:Array], [:Hash], [:String]].find { |path| family == "#{path.join("::")}#" }
      end

      # A method of an observed class that reads its state: `pure`, without parameters and a block, and of an integer or
      # a boolean
      def observer?(method)
        node = method.node
        method_type = method.overloads.fetch(0)
        parameters = method_type.parameters
        return_type = method_type.return_type
        value = return_type.is_a?(::Roupe::TypeChecker::Types::Bool) || (return_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && return_type.name == [:Integer])
        node ? node.pure && method.overloads.size == 1 && method_type.block.nil? && value && parameters.requireds.empty? && parameters.optionals.empty? && parameters.rest.nil? && parameters.required_keywords.empty? && parameters.optional_keywords.empty? && parameters.keyword_rest.nil? : false
      end

      # The field that a reader or a field of `data` of the type reads, or the observer of the state of an object. The
      # type can be a refinement or an alias of a class.
      def accessor(subject, name)
        receiver_type =
          case subject
          when ::Roupe::TypeChecker::Types::Refinement
            return accessor(subject.base, name)
          when ::Roupe::TypeChecker::Types::Alias
            return accessor(@definitions.expand(subject), name)
          else
            subject
          end
        unless receiver_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
          return nil
        end
        @subtyping.ancestors(receiver_type).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          method = definition ? definition.methods[name] : nil
          attribute = method ? method.attribute : nil
          if definition && method
            if observed?(definition.name) && observer?(method)
              function = "#{definition.name.join("::")}##{name}"
              value_type = method.overloads.fetch(0).return_type
              @values.declare_observer(function, value_type)
              state = state_family(definition.name)
              fixed = receiver_type.ownership == :frozen ? @values.frozen_version(state) : nil
              return ::Roupe::TypeChecker::Accessor.new(family: state, type: value_type, observer: function, fixed: fixed)
            end
            if attribute.nil? || name.to_s.end_with?("=")
              return nil
            end
            mapping = @subtyping.mapping(definition.type_parameters, ancestor.arguments)
            value_type = ::Roupe::TypeChecker::Types.substitute(method.overloads.fetch(0).return_type, mapping)
            if attribute.to_s.start_with?("@")
              family = instance_family(definition.name, attribute)
              return family ? ::Roupe::TypeChecker::Accessor.new(family: family, type: value_type) : nil
            end
            family = "#{definition.name.join("::")}.#{attribute}"
            @values.declare_family(::Roupe::TypeChecker::Family.new(name: family, type: method.overloads.fetch(0).return_type, mutable: false))
            return ::Roupe::TypeChecker::Accessor.new(family: family, type: value_type)
          end
        end
        nil
      end

      # The condition that an `Array` or a `String` has an element at the index, which counts from the first or, when
      # it is negative, from the last: `-size ≤ index < size`. Without an index, it is that it has a first and a last
      # element: `size > 0`. It is nil for a type whose `size` is not an observer.
      def within_size(subject, object, index, state)
        size = accessor(subject, :size)
        unless size && size.observer
          return nil
        end
        count = ::Roupe::TypeChecker::SMT.number_of(size.read(state, object))
        unless index
          return ::Roupe::TypeChecker::SMT.apply("<", [::Roupe::TypeChecker::SMT.number(0), count])
        end
        number = ::Roupe::TypeChecker::SMT.number_of(index)
        ::Roupe::TypeChecker::SMT.conjunction([::Roupe::TypeChecker::SMT.apply("<=", [::Roupe::TypeChecker::SMT.apply("-", [count]), number]), ::Roupe::TypeChecker::SMT.apply("<", [number, count])])
      end

      # --- Formulas

      # The term of a formula, or nil after reporting an error. `labels` gets the values in the formula as it writes
      # them, with their SMT terms.
      def formula(node, scope, labels)
        case node
        when ::Roupe::AST::Spec::Binary
          operator = node.operator
          unless operator == :"∧" || operator == :"∨" || operator == :"⇒" || operator == :"⇔"
            return unsupported(node)
          end
          left = formula(node.left, scope, labels)
          unless left
            return nil
          end
          # The right of `∧` and `⇒` is where the left holds, and the right of `∨` where it does not
          right_scope =
            case operator
            when :"∧", :"⇒" then narrow(node.left, true, scope, labels)
            when :"∨" then narrow(node.left, false, scope, labels)
            else scope
            end
          right = formula(node.right, right_scope, labels)
          unless right
            return nil
          end
          case operator
          when :"∧" then ::Roupe::TypeChecker::SMT.conjunction([left, right])
          when :"∨" then ::Roupe::TypeChecker::SMT.disjunction([left, right])
          when :"⇒" then ::Roupe::TypeChecker::SMT.implication(left, right)
          else ::Roupe::TypeChecker::SMT.equality(left, right)
          end
        when ::Roupe::AST::Spec::Unary
          unless node.operator == :"¬"
            return unsupported(node)
          end
          operand = formula(node.operand, scope, labels)
          operand ? ::Roupe::TypeChecker::SMT.negation(operand) : nil
        when ::Roupe::AST::Spec::Comparison
          comparison(node, scope, labels)
        when ::Roupe::AST::Spec::Is
          subject = value(node.subject, scope, labels)
          path = class_path(node.type, scope)
          subject && path ? instance_of(path, subject.term) : nil
        when ::Roupe::AST::Spec::If
          test = formula(node.condition, scope, labels)
          unless test
            return nil
          end
          then_branch = formula(node.then_branch, narrow(node.condition, true, scope, labels), labels)
          else_branch = formula(node.else_branch, narrow(node.condition, false, scope, labels), labels)
          then_branch && else_branch ? ::Roupe::TypeChecker::SMT.condition(test, then_branch, else_branch) : nil
        when ::Roupe::AST::Spec::Literal
          literal = node.value
          if literal == true
            return ::Roupe::TypeChecker::SMT.truth
          end
          if literal == false
            return ::Roupe::TypeChecker::SMT.falsity
          end
          error("`#{node.location.text}` is not a condition", node.location)
          nil
        when ::Roupe::AST::Spec::Variable, ::Roupe::AST::Spec::InstanceVariable, ::Roupe::AST::Spec::Result, ::Roupe::AST::Spec::Post, ::Roupe::AST::Spec::Call
          bound = value(node, scope, labels)
          unless bound
            return nil
          end
          unless @subtyping.subtype?(bound.type, ::Roupe::TypeChecker::Types::Bool.new)
            error("`#{node.location.text}` is `#{bound.type}`, which is not a condition: compare it, as `#{node.location.text} ≠ nil`", node.location)
            return nil
          end
          ::Roupe::TypeChecker::SMT.equality(bound.term, true_value)
        else
          unsupported(node)
        end
      end

      # `x = nil`, `x ≠ :paid`, `0 ≤ i < n`, and their chains. The order is of integers.
      private def comparison(node, scope, labels)
        operands = []
        node.operands.each do |operand|
          bound = value(operand, scope, labels)
          unless bound
            return nil
          end
          operands << bound
        end
        relations = []
        node.operators.each_with_index do |operator, index|
          left = operands.fetch(index)
          right = operands.fetch(index + 1)
          case operator
          when :"="
            relations << ::Roupe::TypeChecker::SMT.equality(left.term, right.term)
          when :"≠"
            relations << ::Roupe::TypeChecker::SMT.negation(::Roupe::TypeChecker::SMT.equality(left.term, right.term))
          else
            left_number = integer_number(left, node.operands.fetch(index))
            right_number = integer_number(right, node.operands.fetch(index + 1))
            unless left_number && right_number
              return nil
            end
            function =
              case operator
              when :< then "<"
              when :"≤" then "<="
              when :> then ">"
              else ">="
              end
            relations << ::Roupe::TypeChecker::SMT.apply(function, [left_number, right_number])
          end
        end
        ::Roupe::TypeChecker::SMT.conjunction(relations)
      end

      # The number of an integer, of the sort `Int`: `x + 1`, `2 * x`, `x / 2`, `x % 2`, and `-x`. A multiplication
      # needs an integer literal on one side, and a division a positive integer literal on the right.
      private def number(node, scope, labels)
        case node
        when ::Roupe::AST::Spec::Literal
          literal = node.value
          if literal.is_a?(::Integer)
            return ::Roupe::TypeChecker::SMT.number(literal)
          end
        when ::Roupe::AST::Spec::Unary
          if node.operator == :-
            operand = number(node.operand, scope, labels)
            unless operand
              return nil
            end
            return operand.is_a?(::Roupe::TypeChecker::SMT::Number) ? ::Roupe::TypeChecker::SMT.number(-operand.value) : ::Roupe::TypeChecker::SMT.apply("-", [operand])
          end
        when ::Roupe::AST::Spec::Binary
          operator = node.operator
          if operator == :+ || operator == :- || operator == :* || operator == :/ || operator == :%
            left = number(node.left, scope, labels)
            right = number(node.right, scope, labels)
            unless left && right
              return nil
            end
            case operator
            when :+, :-
              return ::Roupe::TypeChecker::SMT.apply(operator.to_s, [left, right])
            when :*
              unless left.is_a?(::Roupe::TypeChecker::SMT::Number) || right.is_a?(::Roupe::TypeChecker::SMT::Number)
                error("`#{node.location.text}` is not linear: one side of `*` must be an integer literal", node.location)
                return nil
              end
              return ::Roupe::TypeChecker::SMT.apply("*", [left, right])
            else
              unless right.is_a?(::Roupe::TypeChecker::SMT::Number) && right.value > 0
                error("`#{node.location.text}` divides by what is not a positive integer literal", node.location)
                return nil
              end
              return ::Roupe::TypeChecker::SMT.apply(operator == :/ ? "div" : "mod", [left, right])
            end
          end
        end
        bound = value(node, scope, labels)
        bound ? integer_number(bound, node) : nil
      end

      # The number of the value, which must be an integer
      private def integer_number(bound, node)
        integer = ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Integer], arguments: [])
        if @subtyping.subtype?(bound.type, integer)
          return ::Roupe::TypeChecker::SMT.number_of(bound.term)
        end
        text = node.location.text
        others = members(bound.type).reject { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) }
        if others.size < members(bound.type).size && @subtyping.subtype?(::Roupe::TypeChecker::Types.union(others), integer)
          error("`#{text}` can be nil, which is not an integer: write `#{text} ≠ nil ⇒` before it", node.location)
        else
          error("`#{text}` is `#{bound.type}`, which is not an integer", node.location)
        end
        nil
      end

      # Whether the node is arithmetic, whose value is an integer
      private def arithmetic?(node)
        case node
        when ::Roupe::AST::Spec::Unary
          node.operator == :-
        when ::Roupe::AST::Spec::Binary
          [:+, :-, :*, :/, :%].include?(node.operator)
        else
          false
        end
      end

      # The scope where the condition is true, or false, with the types that it narrows: `x ≠ nil` and `x is C`, with
      # `∧`, `∨`, and `¬`
      private def narrow(node, truthy, scope, labels)
        case node
        when ::Roupe::AST::Spec::Comparison
          operator = node.operators[0]
          left = node.operands[0]
          right = node.operands[1]
          if node.operators.size == 1 && left && right && (left.is_a?(::Roupe::AST::Spec::Nil) || right.is_a?(::Roupe::AST::Spec::Nil))
            subject = left.is_a?(::Roupe::AST::Spec::Nil) ? right : left
            if (operator == :"≠") == truthy
              bound = value(subject, scope, labels)
              if bound
                narrowed = ::Roupe::TypeChecker::Types.union(members(bound.type).reject { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) })
                return scope.with(narrowed: scope.narrowed.merge({ bound.term.to_s => narrowed }))
              end
            end
          end
          scope
        when ::Roupe::AST::Spec::Is
          if truthy
            bound = value(node.subject, scope, labels)
            path = class_path(node.type, scope)
            if bound && path
              return scope.with(narrowed: scope.narrowed.merge({ bound.term.to_s => ::Roupe::TypeChecker::Types::ClassInstance.new(name: path, arguments: []) }))
            end
          end
          scope
        when ::Roupe::AST::Spec::Binary
          if (node.operator == :"∧" && truthy) || (node.operator == :"∨" && !truthy)
            return narrow(node.right, truthy, narrow(node.left, truthy, scope, labels), labels)
          end
          scope
        when ::Roupe::AST::Spec::Unary
          node.operator == :"¬" ? narrow(node.operand, !truthy, scope, labels) : scope
        else
          scope
        end
      end

      # A variable, an instance variable, a path of readers, `self`, `result`, `x′`, `nil`, `true`, `false`, or a symbol
      private def value(node, scope, labels)
        found =
          case node
          when ::Roupe::AST::Spec::Variable
            variable = scope.variables[node.name]
            receiver = scope.receiver
            # A name that is not a variable is a reader of `self`, as `size` in the contracts of `Array`
            reader = variable.nil? && receiver ? accessor(receiver.type, node.name) : nil
            if receiver && reader
              ::Roupe::TypeChecker::Bound.new(term: reader.read(scope.state, receiver.term), type: reader.type)
            else
              unless variable
                error("`#{node.name}` is not a parameter or a variable", node.location)
              end
              variable
            end
          when ::Roupe::AST::Spec::InstanceVariable
            if node.receiver
              return unsupported_value(node)
            end
            # The instance variable of a refinement is its value
            scope.variables[node.name] || field_value(node.name, node.location, scope)
          when ::Roupe::AST::Spec::Self
            receiver = scope.receiver
            unless receiver
              error("`self` is not an object of a class here", node.location)
            end
            receiver
          when ::Roupe::AST::Spec::Call
            path_value(node, scope, labels)
          when ::Roupe::AST::Spec::Result
            bound = scope.result
            unless bound
              error("`result` is only in `ensures`", node.location)
            end
            bound
          when ::Roupe::AST::Spec::Post
            post = scope.post
            unless post
              error("`′` is only in `ensures`", node.location)
              return nil
            end
            value(node.subject, scope.with(state: post, post: nil), labels)
          when ::Roupe::AST::Spec::Nil
            ::Roupe::TypeChecker::Bound.new(term: nil_value, type: ::Roupe::TypeChecker::Types::Nil.new)
          when ::Roupe::AST::Spec::Literal
            literal = node.value
            case literal
            when true
              ::Roupe::TypeChecker::Bound.new(term: true_value, type: ::Roupe::TypeChecker::Types::Literal.new(value: true))
            when false
              ::Roupe::TypeChecker::Bound.new(term: false_value, type: ::Roupe::TypeChecker::Types::Literal.new(value: false))
            when ::Symbol
              ::Roupe::TypeChecker::Bound.new(term: symbol_value(literal), type: ::Roupe::TypeChecker::Types::Literal.new(value: literal))
            when ::Integer
              ::Roupe::TypeChecker::Bound.new(term: integer_value(literal), type: ::Roupe::TypeChecker::Types::Literal.new(value: literal))
            else
              return unsupported_value(node)
            end
          when ::Roupe::AST::Spec::Unary, ::Roupe::AST::Spec::Binary
            unless arithmetic?(node)
              return unsupported_value(node)
            end
            computed = number(node, scope, labels)
            return computed ? ::Roupe::TypeChecker::Bound.new(term: ::Roupe::TypeChecker::SMT.integer(computed), type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Integer], arguments: [])) : nil
          else
            return unsupported_value(node)
          end
        unless found
          return nil
        end
        if !node.is_a?(::Roupe::AST::Spec::Nil) && !node.is_a?(::Roupe::AST::Spec::Literal)
          labels[node.location.text] = found.term
        end
        narrowed = scope.narrowed[found.term.to_s]
        narrowed ? found.with(type: narrowed) : found
      end

      # `@x`, the instance variable of `self` in the state
      private def field_value(name, location, scope)
        receiver = scope.receiver
        receiver_type = receiver ? receiver.type : nil
        family = receiver_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? instance_family(receiver_type.name, name) : nil
        found = family ? @values.family(family) : nil
        unless receiver && family && found
          error("`#{name}` is not declared in the class", location)
          return nil
        end
        ::Roupe::TypeChecker::Bound.new(term: scope.state.read(family, receiver.term), type: found.type)
      end

      # `cart.state`, `order.customer`: a reader or a field of `data` of a value
      private def path_value(node, scope, labels)
        receiver = node.receiver
        unless receiver && node.arguments.empty?
          return unsupported_value(node)
        end
        object = value(receiver, scope, labels)
        unless object
          return nil
        end
        found = accessor(object.type, node.name)
        unless found
          error("`#{node.name}` of `#{object.type}` is not a reader or a field of `data`", node.name_location)
          return nil
        end
        ::Roupe::TypeChecker::Bound.new(term: found.read(scope.state, object.term), type: found.type)
      end

      # The class or the module of `is C`
      private def class_path(node, scope)
        unless node.arguments.empty?
          error("`is` takes a class without type arguments", node.location)
          return nil
        end
        path = @definitions.environment.resolve(node.path, node.absolute, scope.type_context.scopes)
        declaration = path ? @definitions.environment.declaration(path) : nil
        unless path && declaration && (declaration.kind == :class || declaration.kind == :module || declaration.kind == :data)
          error("`is` takes a class or a module", node.location)
          return nil
        end
        path
      end

      private def unsupported(node)
        error("`#{node.location.text}` is not supported in contracts yet", node.location)
        nil
      end

      private def unsupported_value(node)
        error("`#{node.location.text}` is not supported in contracts yet", node.location)
        nil
      end

      # --- Queries

      # Whether the facts imply the goal, which they do when the answer is `:unsat`. The model has the values of the
      # terms in `labels`.
      def prove(facts, goal, labels)
        query(facts + [::Roupe::TypeChecker::SMT.negation(goal)], labels.values.uniq)
      end

      # Whether the fact can hold with the facts: it can unless Z3 shows that it cannot
      def possible?(facts, fact)
        query(facts + [fact], []).status != :unsat
      end

      # Reports `message` unless the answer shows that the goal holds, with the values that break it
      def report(answer, message, location, labels)
        case answer.status
        when :unsat
          nil
        when :sat
          shown = counterexample(answer, labels)
          error(shown.empty? ? message : "#{message}, when #{shown}", location)
        when :unknown
          error("#{message}: Z3 cannot decide it", location)
        when :rejected
          # The query is wrong, and the others can be right: each of them is reported
          error("#{message}: Z3 does not accept the query: #{answer.message || ""}", location)
        else
          # Z3 does not run for any proof. The error is kept until `close`, as the errors of a check that is tried are
          # taken back.
          unless @unavailable
            @unavailable = ::Roupe::Diagnostic.new(message: "cannot check the contracts: #{answer.message || "Z3 fails"}", location: location)
          end
        end
      end

      # `@x = nil, y = :paid, n = -1`: the values that are constants or integers
      private def counterexample(answer, labels)
        # The values of the constants are by their names
        constants = answer.values.keys.select { |name| constant?(name) }
        shown = []
        labels.each do |label, term|
          model = answer.values[term.to_s]
          constant = constants.find { |candidate| answer.values[candidate] == model }
          number = answer.values[::Roupe::TypeChecker::SMT.apply("int.of", [term]).to_s]
          if model && constant
            shown << "#{label} = #{constant_text(constant)}"
          elsif number && answer.values[instance_of([:Integer], term).to_s] == "true"
            shown << "#{label} = #{number.start_with?("(- ") ? "-#{number.delete_prefix("(- ").delete_suffix(")")}" : number}"
          end
        end
        shown.uniq.join(", ")
      end

      private def constant?(name)
        name == "v.nil" || name == "v.true" || name == "v.false" || name.start_with?("v.:")
      end

      # `nil`, `true`, `false`, or the symbol as Ruby writes it
      private def constant_text(constant)
        constant.start_with?("v.:") ? constant.delete_prefix("v.:").to_sym.inspect : constant.delete_prefix("v.")
      end

      private def constant_type(constant)
        case constant
        when "v.nil" then ::Roupe::TypeChecker::Types::Nil.new
        when "v.true" then ::Roupe::TypeChecker::Types::Literal.new(value: true)
        when "v.false" then ::Roupe::TypeChecker::Types::Literal.new(value: false)
        else ::Roupe::TypeChecker::Types::Literal.new(value: constant.delete_prefix("v.:").to_sym)
        end
      end

      # The assertions with the facts of the versions of the fields for the objects in them, the declarations of the
      # names, the facts of their types, and the facts of the classes
      private def query(assertions, shown)
        objects = {}
        assertions.each { |assertion| collect_objects(assertion, objects) }
        expanded_assertions = assertions.map { |assertion| expand(assertion, objects) }
        state_applications = []
        expanded_assertions.each { |assertion| collect_applications(assertion, state_applications) }
        expanded = expanded_assertions + observer_facts(state_applications.uniq)
        found = {}
        applications = []
        observations = []
        expanded.each do |assertion|
          ::Roupe::TypeChecker::SMT.names(assertion, found)
          collect_applications(assertion, applications)
          collect_observations(assertion, observations)
        end
        variables = found.keys.select { |name| !@values.type_of(name).nil? }
        type_facts = variables.filter_map do |name|
          declared = @values.type_of(name)
          declared ? type_fact(::Roupe::TypeChecker::SMT.name(name), declared) : nil
        end
        applications.uniq.each do |application|
          version = application.is_a?(::Roupe::TypeChecker::SMT::Apply) ? @values.version(application.function) : nil
          if version
            type_facts << type_fact(application, version.type)
          end
        end
        observations.uniq.each do |observation|
          observed_type = observation.is_a?(::Roupe::TypeChecker::SMT::Apply) ? @values.observer(observation.function) : nil
          if observed_type
            type_facts << type_fact(observation, observed_type)
          end
          applications << observation
        end
        integers = []
        used = {}
        (expanded + type_facts).each do |assertion|
          collect_integers(assertion, integers)
          ::Roupe::TypeChecker::SMT.functions(assertion, used)
        end
        # The values shown are asked for their numbers
        shown.each { |term| collect_integers(term, integers) }
        numbered = !integers.empty? || used.key?("int.of")
        all = expanded + type_facts + (numbered ? integer_facts(integers.uniq, variables, applications.uniq) : [])
        names = {}
        functions = {}
        all.each do |assertion|
          ::Roupe::TypeChecker::SMT.names(assertion, names)
          ::Roupe::TypeChecker::SMT.functions(assertion, functions)
        end
        constants = (["v.nil", "v.true", "v.false"] + names.keys.select { |name| name.start_with?("v.:") }).uniq
        predicates = functions.keys.select { |name| name.start_with?("is ") }
        paths = predicates.map { |name| name.delete_prefix("is ").split("::").map { |part| part.to_sym } }
        intervals = class_intervals(paths)
        versions = functions.keys.select { |name| !@values.version(name).nil? || !@values.observer(name).nil? }
        commands = ["(declare-sort Value 0)"]
        constants.each { |name| commands << "(declare-const #{::Roupe::TypeChecker::SMT.quote(name)} Value)" }
        commands << "(assert (distinct #{constants.map { |name| ::Roupe::TypeChecker::SMT.quote(name) }.join(" ")}))"
        commands << "(declare-fun class.of (Value) Int)"
        predicates.each do |name|
          unless intervals.key?(name.delete_prefix("is "))
            commands << "(declare-fun #{::Roupe::TypeChecker::SMT.quote(name)} (Value) Bool)"
          end
        end
        if numbered
          commands << "(declare-fun v.int (Int) Value)"
          commands << "(declare-fun int.of (Value) Int)"
        end
        versions.each { |name| commands << "(declare-fun #{::Roupe::TypeChecker::SMT.quote(name)} (Value) Value)" }
        variables.each { |name| commands << "(declare-const #{::Roupe::TypeChecker::SMT.quote(name)} Value)" }
        terms = []
        variables.each { |name| terms << ::Roupe::TypeChecker::SMT.name(name) }
        applications.uniq.each { |application| terms << application }
        integers.uniq.each { |integer| terms << integer }
        class_facts(paths, constants, terms, intervals).each { |fact| commands << "(assert #{numbered_classes(fact, intervals)})" }
        all.each { |assertion| commands << "(assert #{numbered_classes(assertion, intervals)})" }
        # The numbers of the values shown, which are integers
        numbers = numbered ? shown.flat_map { |term| [::Roupe::TypeChecker::SMT.apply("int.of", [term]), instance_of([:Integer], term)] } : []
        asked = shown + numbers
        answer = @solver.check(commands, asked.map { |term| numbered_classes(term, intervals).to_s } + constants.map { |name| ::Roupe::TypeChecker::SMT.quote(name) })
        # The values are of the terms as they are written here, with the predicates of the classes, and of the
        # constants by their names, which are not what is written for a symbol as `:"a|b"`
        values = answer.values.dup
        asked.each do |term|
          value = answer.values[numbered_classes(term, intervals).to_s]
          if value
            values[term.to_s] = value
          end
        end
        constants.each do |name|
          value = answer.values[::Roupe::TypeChecker::SMT.quote(name)]
          if value
            values[name] = value
          end
        end
        answer.with(values: values)
      end

      # The intervals of the numbers of the classes among the paths, and of the classes of the constants, by their
      # names: a class has the intervals of the classes that inherit it in its own
      private def class_intervals(paths)
        classes = (paths.select { |path| class?(path) } + [[:NilClass], [:TrueClass], [:FalseClass], [:Symbol]]).uniq
        # The parent of a class is its nearest ancestor among the classes, which has the most ancestors among them
        depths = {}
        classes.each { |path| depths[path] = classes.count { |other| other != path && ancestor?(path, other) } }
        children = {}
        roots = []
        classes.each do |path|
          depth = depths.fetch(path, 0)
          parent = classes.find { |other| other != path && ancestor?(path, other) && depths.fetch(other, 0) == depth - 1 }
          if parent
            name = parent.join("::")
            known = children[name]
            children[name] = known ? known + [path.join("::")] : [path.join("::")]
          else
            roots << path.join("::")
          end
        end
        intervals = {}
        counter = 0
        roots.each { |root| counter = number_classes(root, children, intervals, counter) }
        intervals
      end

      # Numbers the class from `start`, and the classes that inherit it after it. It returns the next number.
      private def number_classes(name, children, intervals, start)
        counter = start + 1
        inheriting = children[name]
        if inheriting
          inheriting.each { |child| counter = number_classes(child, children, intervals, counter) }
        end
        intervals[name] = [start, counter]
        counter + 1
      end

      # The term with `(|is C| x)` of the classes as the number of the class of `x` in the interval of `C`
      private def numbered_classes(subject, intervals)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return subject
        end
        arguments = subject.arguments.map { |argument| numbered_classes(argument, intervals) }
        interval = subject.function.start_with?("is ") ? intervals[subject.function.delete_prefix("is ")] : nil
        value = arguments[0]
        if interval && value
          first, last = interval
          number = ::Roupe::TypeChecker::SMT.apply("class.of", [value])
          return ::Roupe::TypeChecker::SMT.apply("and", [::Roupe::TypeChecker::SMT.apply("<=", [::Roupe::TypeChecker::SMT.number(first), number]), ::Roupe::TypeChecker::SMT.apply("<=", [number, ::Roupe::TypeChecker::SMT.number(last)])])
        end
        ::Roupe::TypeChecker::SMT.apply(subject.function, arguments)
      end

      # The postconditions of the observers about the states of the objects in the assertions: `size ≥ 0`, and
      # `empty? ⇔ size = 0` of an `Array`
      private def observer_facts(applications)
        facts = []
        applications.each do |application|
          version = application.is_a?(::Roupe::TypeChecker::SMT::Apply) ? @values.version(application.function) : nil
          object = application.is_a?(::Roupe::TypeChecker::SMT::Apply) ? application.arguments[0] : nil
          path = version ? state_class(version.family) : nil
          definition = path ? @definitions.class_definition(path) : nil
          if application.is_a?(::Roupe::TypeChecker::SMT::Apply) && version && object && definition
            state = ::Roupe::TypeChecker::Locals.empty(@values).with(heap: { version.family => application.function })
            receiver = ::Roupe::TypeChecker::Bound.new(term: object, type: definition.self_type)
            definition.methods.each do |name, method|
              node = method.node
              type_context = method.type_context
              observed = observer?(method) ? accessor(definition.self_type, name) : nil
              if node && type_context && observed
                observation = ::Roupe::TypeChecker::Bound.new(term: observed.read(state, object), type: observed.type)
                scope = ::Roupe::TypeChecker::SpecScope.new(variables: {}, receiver: receiver, state: state, post: nil, result: observation, type_context: type_context, narrowed: {})
                node.contract.each do |clause|
                  if clause.is_a?(::Roupe::AST::EnsuresNode)
                    count = @diagnostics.size
                    term = formula(clause.formula, scope, {})
                    if @diagnostics.size > count
                      @diagnostics.slice!(count..)
                    elsif term
                      facts << term
                    end
                  end
                end
              end
            end
          end
        end
        facts
      end

      # The observations `(Array#size s)` in the term
      private def collect_observations(subject, observations)
        if subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          if @values.observer(subject.function)
            observations << subject
          end
          subject.arguments.each { |argument| collect_observations(argument, observations) }
        end
      end

      # The integers `(v.int n)` in the term
      private def collect_integers(subject, integers)
        if subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          if subject.function == "v.int"
            integers << subject
          end
          subject.arguments.each { |argument| collect_integers(argument, integers) }
        end
      end

      # The number of an integer is the number it is of, and a value of `Integer` is the integer of its number
      private def integer_facts(integers, variables, applications)
        facts = []
        integers.each do |integer|
          number = integer.is_a?(::Roupe::TypeChecker::SMT::Apply) ? integer.arguments[0] : nil
          if number
            facts << ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply("int.of", [integer]), number)
            facts << instance_of([:Integer], integer)
          end
        end
        values = applications.dup
        variables.each { |name| values << ::Roupe::TypeChecker::SMT.name(name) }
        values.each do |value|
          facts << ::Roupe::TypeChecker::SMT.implication(instance_of([:Integer], value), ::Roupe::TypeChecker::SMT.equality(value, ::Roupe::TypeChecker::SMT.integer(::Roupe::TypeChecker::SMT.apply("int.of", [value]))))
        end
        facts
      end

      # The objects that the versions of each field are applied to
      private def collect_objects(subject, objects)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return
        end
        version = @values.version(subject.function)
        object = subject.arguments[0]
        if version && object
          found = objects[version.family] || ([])
          unless found.include?(object)
            objects[version.family] = found + [object]
          end
        end
        if subject.function == "=frame" || subject.function == "=kept"
          # The object that changes, and the receiver of the call
          changed = subject.arguments[2]
          if changed
            collect_objects(changed, objects)
          end
          return
        end
        subject.arguments.each { |argument| collect_objects(argument, objects) }
      end

      # `=frame`, `=same`, and `=kept` for the objects
      private def expand(subject, objects)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return subject
        end
        arguments = subject.arguments
        first = arguments[0]
        second = arguments[1]
        if (subject.function == "=frame" || subject.function == "=same") && first.is_a?(::Roupe::TypeChecker::SMT::Name) && second.is_a?(::Roupe::TypeChecker::SMT::Name)
          version = @values.version(first.name)
          applied = version ? objects[version.family] || [] : []
          changed = arguments[2]
          return ::Roupe::TypeChecker::SMT.conjunction(applied.map do |object|
            equal = ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply(first.name, [object]), ::Roupe::TypeChecker::SMT.apply(second.name, [object]))
            changed && !separate?(object, changed) ? ::Roupe::TypeChecker::SMT.implication(::Roupe::TypeChecker::SMT.negation(::Roupe::TypeChecker::SMT.equality(object, changed)), equal) : equal
          end)
        end
        if subject.function == "=kept" && first.is_a?(::Roupe::TypeChecker::SMT::Name) && second.is_a?(::Roupe::TypeChecker::SMT::Name)
          receiver = arguments[2]
          scope = arguments[3]
          unowned = arguments[4]
          owned = arguments[5]
          facts = []
          if receiver && scope.is_a?(::Roupe::TypeChecker::SMT::Apply) && unowned.is_a?(::Roupe::TypeChecker::SMT::Apply) && owned.is_a?(::Roupe::TypeChecker::SMT::Apply)
            kept = ::Roupe::TypeChecker::Kept.new(
              receiver: receiver, self_term: scope.arguments[0], inside: scope.function == "=inside", unowned: unowned.arguments,
              owned: owned.arguments
            )
            version = @values.version(first.name)
            applied = version ? objects[version.family] || [] : []
            applied.each do |object|
              outside = not_owned_by(object, kept)
              if outside
                facts << ::Roupe::TypeChecker::SMT.implication(outside, ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply(first.name, [object]), ::Roupe::TypeChecker::SMT.apply(second.name, [object])))
              end
            end
          end
          return ::Roupe::TypeChecker::SMT.conjunction(facts)
        end
        ::Roupe::TypeChecker::SMT.apply(subject.function, arguments.map { |argument| expand(argument, objects) })
      end

      # Whether the objects are different by their ownership: an object of the representation of `self` is not shared
      private def separate?(first, second)
        first_ownership = ownership_of(first)
        second_ownership = ownership_of(second)
        (first_ownership == :own && second_ownership == :shared) || (first_ownership == :shared && second_ownership == :own)
      end

      # The ownership of the objects of the type of the term, when its members agree
      private def ownership_of(subject)
        subject_type =
          case subject
          when ::Roupe::TypeChecker::SMT::Name
            @values.type_of(subject.name)
          when ::Roupe::TypeChecker::SMT::Apply
            version = @values.version(subject.function)
            version ? version.type : nil
          else
            nil
          end
        subject_type ? type_ownership(subject_type) : nil
      end

      # The ownership of the objects of the type, when its members agree. An object of a class that gives `self` to
      # other objects can be shared while it has an owner, so its type does not tell that it is shared.
      private def type_ownership(subject)
        found = []
        members(subject).each do |member|
          if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            case member.ownership
            when :own
              found << :own
            when :view
              found << :view
            when :fresh
              found << :fresh
            when :frozen
              found << :frozen
            else
              if gives_self?(member.name)
                return nil
              end
              found << :shared
            end
          elsif !member.is_a?(::Roupe::TypeChecker::Types::Nil)
            return nil
          end
        end
        found.uniq.size == 1 ? found[0] : nil
      end

      # Whether an object of the class can be shared while it has an owner: a method of the class, of its ancestors, or
      # of the classes that inherit it gives `self` to another object
      def gives_self?(path)
        known = @gives[path]
        unless known.nil?
          return known
        end
        related = self_givers.any? { |giver| giver == path || ancestor?(path, giver) || ancestor?(giver, path) }
        @gives[path] = related
        related
      end

      # The classes and the modules whose methods give `self`. The objects of `data` do not change.
      private def self_givers
        known = @givers[:classes]
        if known
          return known
        end
        # The methods that give their receiver back, as `tap` and `then`: a call of one on `self` has `self` as a value
        handing = {}
        @definitions.class_definitions.each do |definition|
          definition.methods.each do |name, method|
            nodes = method.overload_nodes || [method.node]
            if nodes.any? { |node| node ? self_type_in?(node.return_type) || self_type_in?(node.parameters) : false }
              handing[name] = true
            end
          end
        end
        found = []
        @definitions.class_definitions.each do |definition|
          if definition.kind != :data && definition.methods.values.any? { |method| method_gives_self?(method, handing) }
            found << definition.name
          end
        end
        @givers[:classes] = found
        found
      end

      # Whether the type `self` is in the types of the syntax
      private def self_type_in?(value)
        case value
        when ::Roupe::AST::Types::Self
          true
        when ::Array
          value.any? { |element| self_type_in?(element) }
        when ::Roupe::Location
          false
        when ::Data
          value.to_h.values.any? { |field| self_type_in?(field) }
        else
          false
        end
      end

      private def method_gives_self?(method, handing)
        node = method.node
        body = node ? node.body : nil
        unless node && body
          return false
        end
        # `self` at the end of a method that returns `self` is the receiver, as its caller has it
        if node.return_type.is_a?(::Roupe::AST::Types::Self) && body.is_a?(::Roupe::AST::StatementsNode) && body.body[-1].is_a?(::Roupe::AST::SelfNode)
          return body.body.take(body.body.size - 1).any? { |statement| self_given?(statement, handing) }
        end
        self_given?(body, handing)
      end

      # Whether `self` is a value in the code, and not only the receiver of calls
      private def self_given?(value, handing)
        case value
        when ::Roupe::AST::SelfNode
          true
        when ::Roupe::AST::CallNode
          receiver = value.receiver
          if (receiver.nil? || receiver.is_a?(::Roupe::AST::SelfNode)) && handing.key?(value.name)
            return true
          end
          value.to_h.any? { |name, field| !(name == :receiver && receiver.is_a?(::Roupe::AST::SelfNode)) && self_given?(field, handing) }
        when ::Array
          value.any? { |element| self_given?(element, handing) }
        when ::Roupe::Location
          false
        when ::Data
          value.to_h.values.any? { |field| self_given?(field, handing) }
        else
          false
        end
      end

      # The objects that a call on the receiver keeps when it changes the representation of the receiver, as the
      # arguments of `=kept` after the versions: see `Kept`
      def kept(receiver, inside, locals)
        unowned = []
        owned = []
        locals.variables.each do |name, local|
          value = local.value
          if value.is_a?(::Roupe::TypeChecker::SMT::Name)
            case type_ownership(local.current)
            when :own then owned << value
            when :shared, :fresh, :frozen then unowned << value
            end
          end
        end
        self_name = locals.receiver
        scope = ::Roupe::TypeChecker::SMT.apply(inside ? "=inside" : "=outside", self_name ? [::Roupe::TypeChecker::SMT.name(self_name)] : [])
        [receiver, scope, ::Roupe::TypeChecker::SMT.apply("=unowned", unowned), ::Roupe::TypeChecker::SMT.apply("=owned", owned)]
      end

      # The condition that the receiver of the call is not an owner of the object, directly or through its owners, so
      # that the call does not change the object when it changes its representation. It is nil when the owners of the
      # object are not known.
      private def not_owned_by(object, kept)
        if object == kept.self_term
          # An owner of `self` is not known, but it is not `self`, of its representation, or new
          return kept.inside ? ::Roupe::TypeChecker::SMT.truth : nil
        end
        if unowned?(object, kept)
          return ::Roupe::TypeChecker::SMT.truth
        end
        owner = owner_of(object, kept)
        unless owner
          return nil
        end
        above = not_owned_by(owner, kept)
        above ? ::Roupe::TypeChecker::SMT.conjunction([::Roupe::TypeChecker::SMT.negation(::Roupe::TypeChecker::SMT.equality(kept.receiver, owner)), above]) : nil
      end

      # Whether the object has no owner: it is shared, or new, by the type of its variable at the call, of its value, or
      # of the field that has it
      private def unowned?(object, kept)
        if kept.owned.include?(object)
          return false
        end
        if kept.unowned.include?(object)
          return true
        end
        case object
        when ::Roupe::TypeChecker::SMT::Name
          declared = @values.type_of(object.name)
          ownership = declared ? type_ownership(declared) : nil
          ownership == :shared || ownership == :frozen
        when ::Roupe::TypeChecker::SMT::Apply
          version = @values.version(object.function)
          family = version ? @values.family(version.family) : nil
          ownership = family && state_class(family.name).nil? ? type_ownership(family.type) : nil
          ownership == :shared || ownership == :frozen
        else
          false
        end
      end

      # The owner of the object: `self` for the object of a variable of the representation, and the object that has
      # the instance variable of type `own T` that the object is read from
      private def owner_of(object, kept)
        if kept.owned.include?(object)
          return kept.self_term
        end
        if object.is_a?(::Roupe::TypeChecker::SMT::Apply)
          version = @values.version(object.function)
          family = version ? @values.family(version.family) : nil
          holder = object.arguments[0]
          if family && holder && family.name.include?("@") && type_ownership(family.type) == :own
            return holder
          end
        end
        nil
      end

      # The terms that apply the versions of fields
      private def collect_applications(subject, applications)
        if subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          if @values.version(subject.function)
            applications << subject
          end
          subject.arguments.each { |argument| collect_applications(argument, applications) }
        end
      end

      # Which classes the constants are, and how the classes of the values are related
      # The classes of the constants, and what the modules say: which constants are of them, and that an object of a
      # class or a module that has a module is of the module. The intervals say the rest about the classes.
      private def class_facts(paths, constants, terms, intervals)
        facts = []
        constants.each do |constant|
          exact =
            case constant
            when "v.nil" then "NilClass"
            when "v.true" then "TrueClass"
            when "v.false" then "FalseClass"
            else "Symbol"
            end
          interval = intervals[exact]
          if interval
            first, _last = interval
            facts << ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply("class.of", [::Roupe::TypeChecker::SMT.name(constant)]), ::Roupe::TypeChecker::SMT.number(first))
          end
        end
        modules = paths.reject { |path| intervals.key?(path.join("::")) }
        modules.each do |path|
          module_type = ::Roupe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [])
          constants.each do |constant|
            fact = instance_of(path, ::Roupe::TypeChecker::SMT.name(constant))
            facts << (@subtyping.subtype?(constant_type(constant), module_type) ? fact : ::Roupe::TypeChecker::SMT.negation(fact))
          end
          paths.each do |sub|
            if sub != path && ancestor?(sub, path)
              terms.each { |value| facts << ::Roupe::TypeChecker::SMT.implication(instance_of(sub, value), instance_of(path, value)) }
            end
          end
        end
        facts
      end

      private def ancestor?(sub, sup)
        known = @ancestors[sub]
        if known
          return known.include?(sup)
        end
        names = @subtyping.ancestors(::Roupe::TypeChecker::Types::ClassInstance.new(name: sub, arguments: [])).map { |ancestor| ancestor.name }
        @ancestors[sub] = names
        names.include?(sup)
      end

      private def class?(path)
        definition = @definitions.class_definition(path)
        definition ? definition.kind == :class || definition.kind == :data : false
      end
    end
  end
end
