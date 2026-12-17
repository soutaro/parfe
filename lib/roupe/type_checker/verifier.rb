# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # What a name stands for in a formula: the SMT term of its value, and its type
    Bound = Data.define(:term, :type)

    # A field that a reader or a field of `data` reads, and the type of its values. An observer of `Array`, `Hash`, or
    # `String` is a function of the state of the object, which is the field `Array#`: `(Array#size (Array#.3 xs))`.
    # The state of a frozen object is of the version `frozen`, which does not change: `(Array#size (Array#frozen xs))`.
    #
    # A model is `model`, which the code does not read. `inner` is of a model of a sequence whose instance variable is
    # an `Array`: it reads the elements of the object of the field.
    Accessor = Data.define(:family, :type, :observer, :fixed, :model, :inner) do
      def initialize(**fields)
        super(observer: nil, fixed: nil, model: false, inner: nil, **fields)
      end

      def read(locals, object)
        version = fixed
        state = version ? SMT.apply(version, [object]) : locals.read(family, object)
        function = observer
        value = function ? SMT.apply(function, [state]) : state
        following = inner
        following ? following.read(locals, value) : value
      end
    end

    # What a call that changes the representation of its receiver keeps. `self_term` is `self` of the method that calls,
    # and `inside` says that the receiver is `self`, of its representation, or new, so that it does not own `self`.
    # `unowned` and `owned` are the objects of the local variables that are shared or new, and of the representation of
    # `self`, by the types of the variables at the call.
    Kept = Data.define(:receiver, :self_term, :inside, :unowned, :owned) do
      def initialize(**fields)
        super(self_term: nil, **fields)
      end
    end

    # The objects of a query that were there where the method began, `old`, and those that the method created, `made`
    Known = Data.define(:old, :made)

    # The names of a formula: the variables, `self` whose instance variables `@x` are, and the state where the formula
    # holds. In `ensures`, `post` is the state after the method, where `x′` is read, and `result` is its value. They are
    # nil elsewhere. `narrowed` has the types of the values, by their terms, that the conditions on the left narrow, as
    # `x ≠ nil` in `x ≠ nil ⇒ x > 0`. `refined` is the name of the value in the formula of a refinement, which reads
    # no other variable. `blocks` has the block of the method, by the name of its parameter, in the postconditions of a
    # method of `extern`, which call it, and it is nil elsewhere.
    SpecScope = Data.define(:variables, :receiver, :state, :post, :result, :type_context, :narrowed, :refined, :blocks) do
      def initialize(**fields)
        super(receiver: nil, post: nil, result: nil, refined: nil, blocks: nil, **fields)
      end
    end

    # The block of a call as the contract of the method reads it, `blk(x)`. `type` is the type of the block as the method
    # declares it, and nil where the contract does not call the block: in a precondition, and in a method that is not
    # of `extern`. `parameters` are the names of the parameters of the block and `body` is the formula that its
    # expression is, of `scope`, which has the variables, `self`, and the state of the call. They are nil where the
    # method is declared, and for a call without a block that is a formula, whose `blk(x)` is not known. `text` is the
    # text of the string that the expression gives, as `BlockFormula` reads it, of a block that gives a string with a
    # text that a formula says: it gives a new string each time, so `blk(x)` is not a value that a formula says.
    BlockFunction = Data.define(:type, :parameters, :body, :text, :scope) do
      def initialize(**fields)
        super(type: nil, parameters: nil, body: nil, text: nil, scope: nil, **fields)
      end
    end

    # A method with a formula, as the objects of a type have it: `ancestor` is the class that declares it, with the
    # type arguments of the type, and `definition` is the definition of that class
    Defined = Data.define(:method, :ancestor, :definition)

    # A field of a `data`, with the field of the values that its reader reads, and its type as the `data` declares it
    DataField = Data.define(:name, :family, :type, :visibility)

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
    # object in a field of type `own T` is owned by the object that has the field. `(own.of x)` is that object and
    # `(own.at x)` the number of the field, which a query says for the fields of `own T` in it: such a field takes a
    # new object only, so the object of one is not the object of another.
    class Verifier
      # The most texts of a query that are compared, each with each
      COMPARED_TEXTS = 20

      # What an error says after its message, before the values of a counterexample
      VALUES_MARK = ", when "

      # The classes of `extern` whose objects have states, which their methods that are not `pure` change
      OBSERVED = [[:Array], [:Hash], [:String], [:Set]]

      # The functions of the sets and of the maps, which a query defines with the arrays
      SET_FUNCTIONS = ["set.union", "set.inter", "set.minus", "set.subset", "map.keys", "map.without"]

      def initialize(definitions, subtyping, values, diagnostics, solver)
        @definitions = definitions
        @subtyping = subtyping
        @values = values
        @solver = solver
        @diagnostics = diagnostics
        # The error of the first proof that Z3 did not run for
        @unavailable = nil
        @checked = {}
        # Whether the objects of each class can be shared while they have owners
        @gives = {}
        # The names of the ancestors of the classes
        @ancestors = {}
        # The groups of the measures that call each other, and the functions of their terms in the queries
        @measure_calls = MeasureCalls.new(definitions)
        @recursions = Recursions.new
        # The groups whose terms are being read, with the states: a call of a measure of one is of its placeholder
        @recursing = []
        # The functions of the group whose calls are proved to end, which the queries do not say what they are of
        # their calls
        @ending = []
        # The methods whose formulas are being read, as their classes and names
        @defining = []
        # The names of the least functions of the groups whose rules are being read: a call of one in a rule has a
        # value, which is a premise of the rule
        @deriving = []
        # Whether the values that formulas write with literals are of the refinements, by the values and the types
        @written = {}
        # The number of the models, the measures, and the sequences that the formulas read, which are of the
        # specifications: `check!` reads none, as the program does not have them when it runs
        @ghost_reads = 0
        # Whether the formula is of a method without a body, where it is declared
        @declaring = false
        # The types of the elements `(seq.nth s i)` that the formulas read, by their terms
        @elements = {}
        # The types of the values of the maps, `(select (map.of m) k)`, by the terms in SMT-LIB
        @map_values = {}
        # The types of the members of the sets, `(select (set.of s) x)`, by the terms of the members in SMT-LIB
        @set_members = {}
        # The types of the two values of each `=` and `≠` that the formulas read, in their order: `check!` runs them
        # as `==` and `!=`
        @compared = []
        # The types of the two values of each `=` and `≠` in the formulas of the blocks that the contracts call, which
        # the program runs as `==` and `!=`
        @block_compared = []
        # The types of the keys of the `Hash`es whose entries the formulas read, and of the members of the `Set`s: the
        # contracts of the prelude that read them say what Ruby does where the keys are compared by identity
        @hash_keys = []
        # The number of the quantifiers around the formula that is read, which names the variable of the next one
        @binding = 0
        # The functions of the comprehensions that the formulas read
        @maps = Maps.new
        # Whether the formula that is read next is given: a fact, which holds, at a place where a formula that it
        # implies can be written for it
        @given = false
        # Whether the fields that change are all declared
        @changing = false
      end

      # The error of the first proof that Z3 did not run for, or nil: when it did not run, the proofs were not checked,
      # which one error says, where the first of them is
      attr_reader :unavailable

      private def error(message, location)
        @diagnostics << Diagnostic.new(message: message, location: location)
      end

      # --- Values

      def nil_value
        SMT.name("v.nil")
      end

      def true_value
        SMT.name("v.true")
      end

      def false_value
        SMT.name("v.false")
      end

      def symbol_value(symbol)
        SMT.name("v.:#{symbol}")
      end

      def integer_value(number)
        SMT.integer(SMT.number(number))
      end

      # Neither `nil` nor `false`
      def truthy(value)
        SMT.conjunction([SMT.negation(SMT.equality(value, nil_value)), SMT.negation(SMT.equality(value, false_value))])
      end

      def instance_of(path, value)
        SMT.apply("is #{path.join("::")}", [value])
      end

      # A new value of the type
      def fresh(label, subject)
        SMT.name(@values.fresh(label, subject))
      end

      # The fact that the value has the type
      def type_fact(value, subject)
        SMT.disjunction(members(subject).map { |member| member_fact(value, member) })
      end

      private def member_fact(value, member)
        case member
        when Types::Nil
          SMT.equality(value, nil_value)
        when Types::Bool
          SMT.disjunction([SMT.equality(value, true_value), SMT.equality(value, false_value)])
        when Types::Literal
          literal = member.value
          case literal
          when true
            SMT.equality(value, true_value)
          when false
            SMT.equality(value, false_value)
          when Symbol
            SMT.equality(value, symbol_value(literal))
          when Integer
            SMT.equality(value, integer_value(literal))
          else
            instance_of(@subtyping.literal_class(member).name, value)
          end
        when Types::ClassInstance
          instance_of(member.name, value)
        when Types::Refinement
          SMT.conjunction([type_fact(value, member.base), refinement_fact(member, value) || SMT.truth])
        when Types::Tuple
          instance_of([:Array], value)
        when Types::Record
          instance_of([:Hash], value)
        when Types::Function
          instance_of([:Proc], value)
        when Types::Bottom
          SMT.falsity
        else
          SMT.truth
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
        term = refinement_formula(refinement, SMT.name("value"))
        unless term
          return
        end
        functions = {}
        SMT.functions(term, functions)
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

      # Whether a value of the ownership is frozen: `frozen`, and `freezing` of a place that freezes what it takes, as
      # the base of the refinement of a field of `frozen T` is there
      private def frozen_ownership?(ownership)
        ownership == :frozen || ownership == :freezing
      end

      # The formula of the refinement, whose name is the value
      private def refinement_formula(refinement, value)
        scope = SpecScope.new(
          variables: { refinement.name => Bound.new(term: value, type: refinement.base) }, receiver: nil, state: Locals.empty(@values),
          post: nil, result: nil, type_context: refinement.context, narrowed: {}, refined: refinement.name
        )
        formula(refinement.formula, scope, {})
      end

      private def members(subject)
        case subject
        when Types::Alias
          members(@definitions.expand(subject))
        when Types::Union
          subject.types.flat_map { |member| members(member) }
        else
          [subject]
        end
      end

      # The members of the type without their refinements
      private def plain_members(subject)
        members(subject).flat_map { |member| member.is_a?(Types::Refinement) ? plain_members(member.base) : [member] }
      end

      # Whether a value of a formula is one of the type, where a measure, a method with a formula, or a field of a
      # `data` takes it: by its type, as a formula does not prove a refinement. A value that is written with literals
      # only, as `70` of `amount`, is of a refinement when the formula of the refinement holds of it, which Z3 decides.
      private def given?(bound, expected)
        if @subtyping.subtype?(bound.type, expected)
          return true
        end
        names = {}
        SMT.names(bound.term, names)
        literal = names.each_key.all? { |name| name == "v.nil" || name == "v.true" || name == "v.false" || name.start_with?("v.:") }
        unless literal && @subtyping.subtype?(bound.type, Types.union(plain_members(expected)))
          return false
        end
        key = "#{bound.term} :: #{expected}"
        unless @written.key?(key)
          @written[key] = prove([], type_fact(bound.term, expected), {}).status == :unsat
        end
        @written.fetch(key)
      end

      # --- Fields

      # The field of an instance variable of the class
      # The field of an instance variable of the objects of the class, which the class or a superclass declares
      def instance_family(path, name)
        owner = path
        definition = @definitions.class_definition(owner)
        variable = definition ? definition.instance_variables[name] : nil
        while definition && variable.nil?
          superclass = definition.superclass
          owner = superclass ? superclass.name : nil
          definition = owner ? @definitions.class_definition(owner) : nil
          variable = definition ? definition.instance_variables[name] : nil
        end
        unless variable && owner
          return nil
        end
        family = "#{owner.join("::")}#{name}"
        @values.declare_family(Family.new(name: family, type: variable.type, mutable: variable.kind == :var))
        family
      end

      # The fields that change: the `var` instance variables of the classes, and the states of the objects of the
      # classes of `extern` that have them. A field is declared where it is first read, and the code that changes any
      # field, as the block of a method, changes those that are first read after it too.
      def changing_families
        unless @changing
          @definitions.class_definitions.each do |definition|
            definition.instance_variables.each do |name, variable|
              if variable.kind == :var
                instance_family(definition.name, name)
              end
            end
          end
          OBSERVED.each { |path| state_family(path) }
          @changing = true
        end
        @values.mutable_families
      end

      # The classes of `extern` whose objects have states, which their methods that are not `pure` change
      def observed?(path)
        OBSERVED.include?(path)
      end

      # The field of the states of the objects of the class
      def state_family(path)
        family = "#{path.join("::")}#"
        @values.declare_family(Family.new(name: family, type: Types::Unknown.new, mutable: true))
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
        value = return_type.is_a?(Types::Bool) || (return_type.is_a?(Types::ClassInstance) && return_type.name == [:Integer])
        node ? node.pure && method.overloads.size == 1 && method_type.block.nil? && value && parameters.requireds.empty? && parameters.optionals.empty? && parameters.rest.nil? && parameters.required_keywords.empty? && parameters.optional_keywords.empty? && parameters.keyword_rest.nil? : false
      end

      # The field that a reader or a field of `data` of the type reads, or the observer of the state of an object. The
      # type can be a refinement or an alias of a class.
      def accessor(subject, name)
        receiver_type =
          case subject
          when Types::Refinement
            return accessor(subject.base, name)
          when Types::Alias
            return accessor(@definitions.expand(subject), name)
          when Types::Union
            # The objects of a class that differ in who changes them, as a new array and a frozen one, whose state is
            # read where it is, as the frozen one keeps its state
            first = subject.types[0]
            same = first.is_a?(Types::ClassInstance) && subject.types.all? do |member|
              member.is_a?(Types::ClassInstance) && member.name == first.name && member.arguments == first.arguments
            end
            return same && first.is_a?(Types::ClassInstance) ? accessor(first.with(ownership: nil), name) : nil
          else
            subject
          end
        unless receiver_type.is_a?(Types::ClassInstance)
          return nil
        end
        @subtyping.ancestors(receiver_type).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          declared_model = definition ? definition.models[name] : nil
          modeled = declared_model ? declared_model.variable : nil
          declared = declared_model ? declared_model.type : nil
          if definition && declared_model && modeled
            # A model is read as its instance variable
            family = instance_family(definition.name, modeled)
            found = family ? @values.family(family) : nil
            unless family && found
              return nil
            end
            mapping = @subtyping.mapping(definition.type_parameters, ancestor.arguments)
            field_type = Types.substitute(found.type, mapping)
            if declared && element_type(declared) && element_type(found.type).nil?
              # A sequence is the elements of the `Array` of the instance variable
              inner = accessor(field_type, :elements)
              return inner ? Accessor.new(family: family, type: Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            if declared && map_types(declared) && map_types(found.type).nil?
              # A map is the entries of the `Hash` of the instance variable
              inner = accessor(field_type, :entries)
              return inner ? Accessor.new(family: family, type: Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            if declared && set_members(declared) && set_members(found.type).nil?
              # A set is the members of the `Set` of the instance variable
              inner = accessor(field_type, :elements)
              return inner ? Accessor.new(family: family, type: Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            return Accessor.new(family: family, type: field_type, model: true)
          end
          if definition && declared_model && declared && observed?(definition.name)
            # A model of a class of `extern` is an observer of the states of its objects, as the elements of an `Array`
            function = "#{definition.name.join("::")}##{name}"
            @values.declare_observer(function, declared)
            state = state_family(definition.name)
            fixed = frozen_ownership?(receiver_type.ownership) ? @values.frozen_version(state) : nil
            mapping = @subtyping.mapping(definition.type_parameters, ancestor.arguments)
            if (definition.name == [:Hash] && name == :entries) || (definition.name == [:Set] && name == :elements)
              @hash_keys << (ancestor.arguments[0] || Types::Unknown.new)
            end
            return Accessor.new(family: state, type: Types.substitute(declared, mapping), observer: function, fixed: fixed, model: true)
          end
          method = definition ? definition.methods[name] : nil
          attribute = method ? method.attribute : nil
          if definition && method
            if observed?(definition.name) && observer?(method)
              function = "#{definition.name.join("::")}##{name}"
              value_type = method.overloads.fetch(0).return_type
              @values.declare_observer(function, value_type)
              state = state_family(definition.name)
              fixed = frozen_ownership?(receiver_type.ownership) ? @values.frozen_version(state) : nil
              return Accessor.new(family: state, type: value_type, observer: function, fixed: fixed)
            end
            if attribute.nil? || name.to_s.end_with?("=")
              return nil
            end
            mapping = @subtyping.mapping(definition.type_parameters, ancestor.arguments)
            value_type = Types.substitute(method.overloads.fetch(0).return_type, mapping)
            if attribute.to_s.start_with?("@")
              family = instance_family(definition.name, attribute)
              return family ? Accessor.new(family: family, type: value_type) : nil
            end
            family = "#{definition.name.join("::")}.#{attribute}"
            @values.declare_family(Family.new(name: family, type: method.overloads.fetch(0).return_type, mutable: false))
            return Accessor.new(family: family, type: value_type)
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
        count = SMT.number_of(size.read(state, object))
        unless index
          return SMT.apply("<", [SMT.number(0), count])
        end
        number = SMT.number_of(index)
        SMT.conjunction([SMT.apply("<=", [SMT.apply("-", [count]), number]), SMT.apply("<", [number, count])])
      end

      # --- Formulas

      # Reports the errors of a formula of a method without a body, which the calls of the method read. A product and
      # a quotient of two parameters are not errors there: a call that gives a literal for one reads them.
      def check_declared_formula(node, scope)
        @declaring = true
        formula(node, scope, {})
        @declaring = false
      end

      # The term of `calls m of target` of a method of `extern`, which reports its errors where it is declared
      def check_callback_target(node, scope)
        @declaring = true
        callback_receiver(node, scope)
        @declaring = false
      end

      # The value of `calls m of target` that a method of `extern` calls a method of, with the type of the values and what
      # holds of it: an element of a sequence, a member of a set, a value of a map, or the value of another term. It is
      # nil after an error is reported.
      def callback_receiver(node, scope)
        bound = value(node, scope, {})
        unless bound
          return nil
        end
        element = element_type(bound.type)
        if element
          elements = SMT.sequence_of(bound.term)
          index = SMT.number_of(fresh("index", Types::ClassInstance.new(name: [:Integer], arguments: [])))
          within = SMT.conjunction([SMT.apply("<=", [SMT.number(0), index]), SMT.apply("<", [index, SMT.apply("seq.len", [elements])])])
          return [element, SMT.apply("seq.nth", [elements, index]), within]
        end
        members = set_members(bound.type)
        if members
          array, _ = members_of(bound, node)
          member = fresh("member", members)
          return [members, member, SMT.apply("select", [array, member])]
        end
        mapped = map_types(bound.type)
        if mapped
          keys, values = mapped
          value = SMT.apply("select", [SMT.map_of(bound.term), fresh("key", keys)])
          return [values, value, SMT.negation(SMT.equality(value, nil_value))]
        end
        [bound.type, bound.term, nil]
      end

      # The term of a formula that is a fact, as a postcondition of a method after a call of it. Where `x = blk(y)` is
      # of a block that gives a new string each time, the term says what is known of `x`, which is less: that it is a
      # string with the text that the block writes. So the term is not for a proof of the formula.
      def given_formula(node, scope, labels)
        @given = true
        formula(node, scope, labels)
      end

      # The term of a formula, or nil after reporting an error. `labels` gets the values in the formula as it writes
      # them, with their SMT terms.
      def formula(node, scope, labels)
        # A formula that is given gives the formulas that it holds with, or by one of: both sides of `∧` and `∨`, the
        # right of `⇒`, the branches of `if`, and what `∀` and `∃` say. It gives no other, as the operand of `¬`, so
        # each formula is read as one that is not given unless the formula around it says so.
        given = @given
        @given = false
        case node
        when AST::Spec::Binary
          operator = node.operator
          if operator == :"∈" || operator == :"∉"
            return membership(node, scope, labels)
          end
          if operator == :"⊑"
            return prefix(node, scope, labels)
          end
          if operator == :"⊆"
            return subset(node, scope, labels)
          end
          unless operator == :"∧" || operator == :"∨" || operator == :"⇒" || operator == :"⇔"
            return unsupported(node)
          end
          @given = given && (operator == :"∧" || operator == :"∨")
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
          @given = given && operator != :"⇔"
          right = formula(node.right, right_scope, labels)
          unless right
            return nil
          end
          case operator
          when :"∧" then SMT.conjunction([left, right])
          when :"∨" then SMT.disjunction([left, right])
          when :"⇒" then SMT.implication(left, right)
          else SMT.equality(left, right)
          end
        when AST::Spec::Unary
          unless node.operator == :"¬"
            return unsupported(node)
          end
          operand = formula(node.operand, scope, labels)
          operand ? SMT.negation(operand) : nil
        when AST::Spec::Comparison
          string = given ? given_string(node, scope, labels) : nil
          string || comparison(node, scope, labels)
        when AST::Spec::Is
          subject = value(node.subject, scope, labels)
          path = class_path(node.type, scope)
          subject && path ? instance_of(path, subject.term) : nil
        when AST::Spec::If
          test = formula(node.condition, scope, labels)
          unless test
            return nil
          end
          then_scope = narrow(node.condition, true, scope, labels)
          else_scope = narrow(node.condition, false, scope, labels)
          @given = given
          then_branch = formula(node.then_branch, then_scope, labels)
          @given = given
          else_branch = formula(node.else_branch, else_scope, labels)
          then_branch && else_branch ? SMT.condition(test, then_branch, else_branch) : nil
        when AST::Spec::Literal
          literal = node.value
          if literal == true
            return SMT.truth
          end
          if literal == false
            return SMT.falsity
          end
          error("`#{node.location.text}` is not a condition", node.location)
          nil
        when AST::Spec::Quantifier
          quantifier(node, node.binders, scope, labels, given)
        when AST::Spec::Variable, AST::Spec::InstanceVariable, AST::Spec::Result, AST::Spec::Post, AST::Spec::Call, AST::Spec::Sum,
             AST::Spec::Data
          function = node.is_a?(AST::Spec::Call) ? block_function(node, scope) : nil
          # A block that gives a string holds of every value
          if function && function.text && node.is_a?(AST::Spec::Call) && block_string(function, node, scope, labels)
            return SMT.truth
          end
          bound = value(node, scope, labels)
          unless bound
            return nil
          end
          unless @subtyping.subtype?(bound.type, Types::Bool.new)
            # A block holds of a value where what it gives is neither `nil` nor `false`, as Ruby reads it
            if node.is_a?(AST::Spec::Call) && block_function(node, scope)
              return truthy(bound.term)
            end
            hint = node.is_a?(AST::Spec::Sum) || node.is_a?(AST::Spec::Data) ? "" : ": compare it, as `#{node.location.text} ≠ nil`"
            error("`#{node.location.text}` is `#{bound.type}`, which is not a condition#{hint}", node.location)
            return nil
          end
          term = bound.term
          # A formula that is a value, as a measure of `bool`, is the formula
          if term.is_a?(SMT::Apply) && term.function == "ite" && term.arguments[1] == true_value && term.arguments[2] == false_value
            return term.arguments.fetch(0)
          end
          SMT.equality(term, true_value)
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
            unless compared_texts?(left, right, node.operands.fetch(index), node.operands.fetch(index + 1))
              return nil
            end
            @compared << [left.type, right.type]
            relations << SMT.equality(left.term, right.term)
          when :"≠"
            unless compared_texts?(left, right, node.operands.fetch(index), node.operands.fetch(index + 1))
              return nil
            end
            @compared << [left.type, right.type]
            relations << SMT.negation(SMT.equality(left.term, right.term))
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
            relations << SMT.apply(function, [left_number, right_number])
          end
        end
        SMT.conjunction(relations)
      end

      # The number of an integer, of the sort `Int`: `x + 1`, `2 * x`, `x / 2`, `x % 2`, and `-x`. A multiplication
      # needs an integer literal on one side, and a division a positive integer literal on the right.
      private def number(node, scope, labels)
        case node
        when AST::Spec::Literal
          literal = node.value
          if literal.is_a?(Integer)
            return SMT.number(literal)
          end
        when AST::Spec::Unary
          if node.operator == :-
            operand = number(node.operand, scope, labels)
            unless operand
              return nil
            end
            return operand.is_a?(SMT::Number) ? SMT.number(-operand.value) : SMT.apply("-", [operand])
          end
        when AST::Spec::Binary
          operator = node.operator
          if operator == :+ || operator == :- || operator == :* || operator == :/ || operator == :%
            left = number(node.left, scope, labels)
            right = number(node.right, scope, labels)
            unless left && right
              return nil
            end
            case operator
            when :+, :-
              return SMT.apply(operator.to_s, [left, right])
            when :*
              unless left.is_a?(SMT::Number) || right.is_a?(SMT::Number) || @declaring
                error("`#{node.location.text}` is not linear: one side of `*` must be an integer literal", node.location)
                return nil
              end
              return SMT.apply("*", [left, right])
            else
              unless (right.is_a?(SMT::Number) && right.value > 0) || @declaring
                error("`#{node.location.text}` divides by what is not a positive integer literal", node.location)
                return nil
              end
              return SMT.apply(operator == :/ ? "div" : "mod", [left, right])
            end
          end
        end
        bound = value(node, scope, labels)
        bound ? integer_number(bound, node) : nil
      end

      # The number of the value, which must be an integer
      private def integer_number(bound, node)
        integer = Types::ClassInstance.new(name: [:Integer], arguments: [])
        if @subtyping.subtype?(bound.type, integer)
          return SMT.number_of(bound.term)
        end
        text = node.location.text
        others = members(bound.type).reject { |member| member.is_a?(Types::Nil) }
        if others.size < members(bound.type).size && @subtyping.subtype?(Types.union(others), integer)
          error("`#{text}` can be nil, which is not an integer: write `#{text} ≠ nil ⇒` before it", node.location)
        else
          error("`#{text}` is `#{bound.type}`, which is not an integer", node.location)
        end
        nil
      end

      # Whether the node is arithmetic, whose value is an integer
      private def arithmetic?(node)
        case node
        when AST::Spec::Unary
          node.operator == :-
        when AST::Spec::Binary
          [:+, :-, :*, :/, :%].include?(node.operator)
        else
          false
        end
      end

      # The scope where the condition is true, or false, with the types that it narrows: `x ≠ nil` and `x is C`, with
      # `∧`, `∨`, and `¬`
      private def narrow(node, truthy, scope, labels)
        case node
        when AST::Spec::Comparison
          operator = node.operators[0]
          left = node.operands[0]
          right = node.operands[1]
          if node.operators.size == 1 && left && right && (left.is_a?(AST::Spec::Nil) || right.is_a?(AST::Spec::Nil))
            subject = left.is_a?(AST::Spec::Nil) ? right : left
            if (operator == :"≠") == truthy
              bound = value(subject, scope, labels)
              if bound
                narrowed = Types.union(members(bound.type).reject { |member| member.is_a?(Types::Nil) })
                return scope.with(narrowed: scope.narrowed.merge({ bound.term.to_s => narrowed }))
              end
            end
          end
          scope
        when AST::Spec::Is
          if truthy
            bound = value(node.subject, scope, labels)
            path = class_path(node.type, scope)
            if bound && path
              return scope.with(narrowed: scope.narrowed.merge({ bound.term.to_s => Types::ClassInstance.new(name: path, arguments: []) }))
            end
          end
          scope
        when AST::Spec::Binary
          if (node.operator == :"∧" && truthy) || (node.operator == :"∨" && !truthy)
            return narrow(node.right, truthy, narrow(node.left, truthy, scope, labels), labels)
          end
          if (node.operator == :"∈") == truthy && (node.operator == :"∈" || node.operator == :"∉")
            # The value of a key of a map is not nil
            map = value(node.right, scope, {})
            entries = map ? map_types(map.type) : nil
            key = entries ? value(node.left, scope, {}) : nil
            if entries && key
              looked = SMT.apply("select", [SMT.map_of(map.term), key.term])
              return scope.with(narrowed: scope.narrowed.merge({ looked.to_s => entries[1] }))
            end
          end
          scope
        when AST::Spec::Unary
          node.operator == :"¬" ? narrow(node.operand, !truthy, scope, labels) : scope
        else
          scope
        end
      end

      # A variable, an instance variable, a path of readers, `self`, `result`, `x′`, `nil`, `true`, `false`, or a symbol
      private def value(node, scope, labels)
        found =
          case node
          when AST::Spec::Variable
            variable = scope.variables[node.name]
            receiver = scope.receiver
            # A name that is not a variable is a reader of `self`, as `size` in the contracts of `Array`
            reader = variable.nil? && receiver ? accessor(receiver.type, node.name) : nil
            defined = variable.nil? && receiver && reader.nil? ? defined_method(receiver.type, node.name) : nil
            if receiver && reader
              if reader.model
                @ghost_reads += 1
              end
              Bound.new(term: reader.read(scope.state, receiver.term), type: reader.type)
            elsif receiver && defined
              method_value(defined, receiver, [], node, scope, labels)
            else
              measure_definition = variable.nil? ? @definitions.resolve_measure(node.name, scope.type_context.scopes) : nil
              if measure_definition
                measure_value(measure_definition, [], node, scope, labels)
              else
                refined = scope.refined
                if variable.nil? && refined
                  error("`#{node.name}` is not `#{refined}`, the value of the refinement, which is all that its formula reads", node.location)
                elsif variable.nil?
                  error("`#{node.name}` is not a parameter or a variable", node.location)
                end
                variable
              end
            end
          when AST::Spec::InstanceVariable
            if node.receiver
              return unsupported_value(node)
            end
            # The instance variable of a refinement is its value
            scope.variables[node.name] || field_value(node.name, node.location, scope)
          when AST::Spec::Self
            receiver = scope.receiver
            unless receiver
              error("`self` is not an object of a class here", node.location)
            end
            receiver
          when AST::Spec::Call
            path_value(node, scope, labels)
          when AST::Spec::Result
            bound = scope.result
            unless bound
              error("`result` is only in `ensures`", node.location)
            end
            bound
          when AST::Spec::Post
            post = scope.post
            unless post
              error("`′` is only in `ensures`", node.location)
              return nil
            end
            # What the subject reads is of the state after, which its text without `′` does not say
            value(node.subject, scope.with(state: post, post: nil), {})
          when AST::Spec::Nil
            Bound.new(term: nil_value, type: Types::Nil.new)
          when AST::Spec::Literal
            literal = node.value
            case literal
            when true
              Bound.new(term: true_value, type: Types::Literal.new(value: true))
            when false
              Bound.new(term: false_value, type: Types::Literal.new(value: false))
            when Symbol
              Bound.new(term: symbol_value(literal), type: Types::Literal.new(value: literal))
            when Integer
              Bound.new(term: integer_value(literal), type: Types::Literal.new(value: literal))
            when String
              @ghost_reads += 1
              text = text_value(literal)
              unless text
                error("`#{node.location.text}` has a character that is not supported in contracts yet", node.location)
                return nil
              end
              Bound.new(term: text, type: text_type)
            else
              return unsupported_value(node)
            end
          when AST::Spec::If
            test = formula(node.condition, scope, labels)
            unless test
              return nil
            end
            then_branch = value(node.then_branch, narrow(node.condition, true, scope, labels), labels)
            else_branch = value(node.else_branch, narrow(node.condition, false, scope, labels), labels)
            unless then_branch && else_branch
              return nil
            end
            return Bound.new(
              term: SMT.condition(test, then_branch.term, else_branch.term), type: Types.union([then_branch.type, else_branch.type])
            )
          when AST::Spec::Sequence
            sequence_literal(node, scope, labels)
          when AST::Spec::Map
            map_literal(node, scope, labels)
          when AST::Spec::Set
            set_literal(node, scope, labels)
          when AST::Spec::EmptySet
            @ghost_reads += 1
            Bound.new(term: SMT.set(SMT.empty_set), type: set_type(Types.union([])))
          when AST::Spec::Comprehension
            comprehension(node, scope, labels)
          when AST::Spec::Data
            data_value(node, scope, labels)
          when AST::Spec::Sum
            added = summation(node, node.binders, scope, labels)
            unless added
              return nil
            end
            # The quantifiers of a query are written before its sums, for the indexes it has then
            if SMT.quantified?(added)
              error("`∀`, `∃`, and `∈` are not supported in `Σ` yet", node.location)
              return nil
            end
            return Bound.new(term: SMT.integer(added), type: Types::ClassInstance.new(name: [:Integer], arguments: []))
          when AST::Spec::Unary, AST::Spec::Binary
            if node.is_a?(AST::Spec::Binary) && (node.operator == :"∪" || node.operator == :"∩")
              return set_operation(node, scope, labels)
            end
            unless arithmetic?(node)
              return unsupported_value(node)
            end
            if node.is_a?(AST::Spec::Binary) && node.operator == :+
              return sum(node, scope, labels)
            end
            if node.is_a?(AST::Spec::Binary) && node.operator == :-
              removed = removal(node, scope, labels)
              if removed != :number
                return removed
              end
            end
            computed = number(node, scope, labels)
            return computed ? Bound.new(term: SMT.integer(computed), type: Types::ClassInstance.new(name: [:Integer], arguments: [])) : nil
          else
            return unsupported_value(node)
          end
        unless found
          return nil
        end
        # A sequence is not shown with the values that break a proof
        written = node.is_a?(AST::Spec::Sequence) || node.is_a?(AST::Spec::Comprehension) || node.is_a?(AST::Spec::Data) ||
          node.is_a?(AST::Spec::Map) || node.is_a?(AST::Spec::Set) || node.is_a?(AST::Spec::EmptySet)
        if !node.is_a?(AST::Spec::Nil) && !node.is_a?(AST::Spec::Literal) && !written
          # `result` of the formula of a method is not written
          labels[node.is_a?(AST::Spec::Result) ? "result" : node.location.text] = found.term
        end
        narrowed = scope.narrowed[found.term.to_s]
        narrowed ? found.with(type: narrowed) : found
      end

      # `@x`, the instance variable of `self` in the state
      private def field_value(name, location, scope)
        receiver = scope.receiver
        receiver_type = receiver ? receiver.type : nil
        family = receiver_type.is_a?(Types::ClassInstance) ? instance_family(receiver_type.name, name) : nil
        found = family ? @values.family(family) : nil
        unless receiver && family && found
          error("`#{name}` is not declared in the class", location)
          return nil
        end
        Bound.new(term: scope.state.read(family, receiver.term), type: found.type)
      end

      # `cart.state`, `order.customer`: a reader or a field of `data` of a value
      private def path_value(node, scope, labels)
        receiver = node.receiver
        unless receiver
          # The block of the method is nearer than a method or a measure of its name
          function = block_function(node, scope)
          if function
            return block_value(function, node, scope, labels)
          end
          # A method of `self` with a formula is nearer than a measure
          current = scope.receiver
          defined = current ? defined_method(current.type, node.name) : nil
          if current && defined
            return method_value(defined, current, node.arguments, node, scope, labels)
          end
          measure_definition = @definitions.resolve_measure(node.name, scope.type_context.scopes)
          unless measure_definition
            variable = scope.variables[node.name]
            if variable && variable.type.is_a?(Types::Function)
              # The block of a method of the program is not a formula for its callers, whose proofs it would bind
              return block_value(BlockFunction.new, node, scope, labels)
            end
            error("`#{node.name}` is not a measure", node.name_location)
            return nil
          end
          return measure_value(measure_definition, node.arguments, node, scope, labels)
        end
        object = value(receiver, scope, labels)
        unless object
          return nil
        end
        elements = element_type(object.type)
        if elements
          return sequence_call(node, object, elements, scope, labels)
        end
        entries = map_types(object.type)
        if entries
          return map_call(node, object, entries, scope, labels)
        end
        if text?(object.type)
          return text_call(node, object)
        end
        if node.name == :to_s && node.arguments.empty? && @subtyping.subtype?(object.type, Types::ClassInstance.new(name: [:Integer], arguments: []))
          @ghost_reads += 1
          return Bound.new(term: digits(object.term), type: text_type)
        end
        defined = defined_method(object.type, node.name)
        if defined
          if defined.method.visibility == :private && !receiver.is_a?(AST::Spec::Self)
            error("`#{node.name}` is private", node.name_location)
            return nil
          end
          return method_value(defined, object, node.arguments, node, scope, labels)
        end
        unless node.arguments.empty?
          return unsupported_value(node)
        end
        found = accessor(object.type, node.name)
        unless found
          common = common_read(object.type, node.name, scope.state, object.term)
          unless common
            error("`#{node.name}` of `#{object.type}` is not a reader, a field of `data`, or a method with a formula", node.name_location)
            return nil
          end
          if plain_members(object.type).any? { |member| accessor(member, node.name).model }
            @ghost_reads += 1
          end
          return common
        end
        if found.model
          @ghost_reads += 1
        end
        Bound.new(term: found.read(scope.state, object.term), type: found.type)
      end

      # A reader or a field of `data` that each class of a union has, as `size` of `Small | Large`, of the object in the
      # state: its value is that of the class of the object. It is nil where a member is not a class that has it.
      def common_read(subject, name, locals, object)
        classes = plain_members(subject)
        unless classes.size > 1 && classes.all? { |member| member.is_a?(Types::ClassInstance) }
          return nil
        end
        found = classes.map { |member| accessor(member, name) }
        unless found.all? { |each| each }
          return nil
        end
        reads = found.map { |each| each.read(locals, object) }
        term = reads.fetch(-1)
        (classes.size - 2).downto(0) do |index|
          term = SMT.condition(instance_of(classes.fetch(index).name, object), reads.fetch(index), term)
        end
        Bound.new(term: term, type: Types.union(found.map { |each| each.type }))
      end

      # --- Blocks
      #
      # `blk(x)` in a postcondition of a method of `extern` is what the block of the call gives for `x`: the formula that
      # the expression of the block is, with `x` for its parameter, in the state of the call. A `pure` method changes
      # nothing, so the block gives it each time the method calls it with `x`. A call whose block is not such a formula
      # does not know the postcondition.

      # The block that the call in the formula is of, or nil
      private def block_function(node, scope)
        blocks = scope.blocks
        node.receiver.nil? && blocks ? blocks[node.name] : nil
      end

      private def block_value(function, node, scope, labels)
        arguments = block_arguments(function, node, scope, labels)
        declared = function.type
        unless arguments && declared
          return nil
        end
        body = function.body
        inner = block_scope(function, arguments)
        unless body && inner
          # Where the method is declared, the block gives a value of its type, and no call knows what a block that is
          # not a formula gives
          return @declaring ? Bound.new(term: fresh(node.name.to_s, declared.return_type), type: @subtyping.bounded(declared.return_type)) : nil
        end
        reads = @ghost_reads
        compared = @compared.size
        # An expression that compares or joins conditions is a formula, whose value is whether it holds
        compares = body.is_a?(AST::Spec::Comparison) || ((body.is_a?(AST::Spec::Unary) || body.is_a?(AST::Spec::Binary)) && !arithmetic?(body))
        found =
          if compares
            condition = formula(body, inner, {})
            condition ? Bound.new(term: SMT.condition(condition, true_value, false_value), type: Types::Bool.new) : nil
          else
            value(body, inner, {})
          end
        # The program does not have the names of the specifications, which the expression of a block does not read
        if @ghost_reads > reads
          @ghost_reads = reads
          return nil
        end
        @block_compared.concat(@compared.drop(compared))
        found
      end

      # The values of the arguments of `blk(x)`, or nil after reporting an error
      private def block_arguments(function, node, scope, labels)
        declared = function.type
        unless declared
          error("the block `#{node.name}` is called in the postconditions of a method of `extern` only, where `#{node.location.text}` is what the block of a call gives", node.location)
          return nil
        end
        expected = declared.parameters
        unless node.arguments.size == expected.size
          error("the block `#{node.name}` takes #{expected.size} #{expected.size == 1 ? "argument" : "arguments"}", node.location)
          return nil
        end
        arguments = []
        node.arguments.each_with_index do |argument, index|
          bound = value(argument, scope, labels)
          unless bound
            return nil
          end
          parameter = expected.fetch(index)
          # The types of a contract are read where it is declared, with the type parameters as they are written
          if @declaring && !@subtyping.subtype?(bound.type, parameter)
            error("`#{argument.location.text}` is `#{bound.type}`, and the block `#{node.name}` takes `#{parameter}`", argument.location)
            return nil
          end
          arguments << bound
        end
        arguments
      end

      # The names of the expression of the block, with the arguments for its parameters, or nil for a block that is not
      # read
      private def block_scope(function, arguments)
        names = function.parameters
        outer = function.scope
        unless names && outer && names.size == arguments.size
          return nil
        end
        variables = outer.variables.dup
        names.each_with_index { |name, index| variables[name] = arguments.fetch(index) }
        outer.with(variables: variables)
      end

      # --- Blocks that give strings
      #
      # A block whose expression writes a string, as `{ |entry| "#{entry.amount} #{entry.memo}" }`, gives a new string
      # each time it is called, so `blk(x)` is not a value that a formula says: two calls with one `x` give two objects.
      # What a formula says is the text of the string, `T(x)`, which the expression writes of `x` in the state of the
      # call. So `v = blk(x)` gives that `v` is a string with it, `v is String ∧ v.text = T(x)`, where the formula is
      # given, and nothing where it is to be proved or is not given, as under `¬`. `blk(x)` as a condition holds, as a
      # string is neither `nil` nor `false`, and another formula with it, as `blk(x) ≤ blk(y)`, is not known.

      # `v = blk(x)` of a block that gives a string, where it is given: `v` is a string with the text that the block
      # writes of `x`, in the state that `v.text` is of there. It is nil for another comparison, and for one whose text
      # is not known.
      private def given_string(node, scope, labels)
        unless node.operators == [:"="] && node.operands.size == 2
          return nil
        end
        left = node.operands.fetch(0)
        right = node.operands.fetch(1)
        left_function = left.is_a?(AST::Spec::Call) ? block_function(left, scope) : nil
        right_function = right.is_a?(AST::Spec::Call) ? block_function(right, scope) : nil
        call = left_function ? left : right
        other = left_function ? right : left
        function = left_function || right_function
        unless function && function.text && call.is_a?(AST::Spec::Call)
          return nil
        end
        text = block_string(function, call, scope, labels)
        unless text
          return nil
        end
        # Of two strings that the block gives, the other is not a value either
        found = value(other, scope, labels)
        # The text of a frozen string, as one of a literal, is read where it is
        found_type = found ? found.type : nil
        string_type = found_type.is_a?(Types::ClassInstance) && found_type.name == [:String] ? found_type : Types::ClassInstance.new(name: [:String], arguments: [])
        read = accessor(string_type, :text)
        unless found && read
          return nil
        end
        SMT.conjunction([instance_of([:String], found.term), SMT.equality(read.read(scope.state, found.term), text)])
      end

      # The text of the string that the block gives for the arguments of `blk(x)`. It is nil where the block is a
      # formula of them, which says the value that it gives, where it is not known to give a string, and where a
      # formula does not say the text.
      private def block_string(function, node, scope, labels)
        written = function.text
        count = @diagnostics.size
        # What a formula says of the value is said first: an expression can be read as both, as `a + b`, which adds
        # integers and joins strings
        known = function.body ? block_value(function, node, scope, {}) : nil
        @diagnostics.slice!(count..)
        arguments = written && known.nil? ? block_arguments(function, node, scope, labels) : nil
        inner = arguments ? block_scope(function, arguments) : nil
        unless written && inner
          return nil
        end
        reads = @ghost_reads
        compared = @compared.size
        text = block_text(written, inner)
        # The program does not have the names of the specifications, which the expression of a block does not read
        if @ghost_reads > reads
          @ghost_reads = reads
          return nil
        end
        @block_compared.concat(@compared.drop(compared))
        text
      end

      # The text that `BlockFormula` read of an expression, with the names of `scope`, or nil for one that is not known
      private def block_text(written, scope)
        case written
        when BlockFormula::Characters
          text_value(written.value)
        when BlockFormula::Printed
          bound = value(written.term, scope, {})
          unless bound
            return nil
          end
          if @subtyping.subtype?(bound.type, Types::ClassInstance.new(name: [:Integer], arguments: []))
            return digits(bound.term)
          end
          string_text(bound.type, scope.state, bound.term)
        when BlockFormula::Read
          bound = value(written.term, scope, {})
          bound ? string_text(bound.type, scope.state, bound.term) : nil
        when BlockFormula::Joined
          texts = []
          written.texts.each do |part|
            text = block_text(part, scope)
            unless text
              return nil
            end
            texts << text
          end
          joined_text(texts)
        when BlockFormula::Chosen
          test = formula(written.condition, scope, {})
          unless test
            return nil
          end
          then_text = block_text(written.then_text, narrow(written.condition, true, scope, {}))
          else_text = block_text(written.else_text, narrow(written.condition, false, scope, {}))
          then_text && else_text ? SMT.condition(test, then_text, else_text) : nil
        else
          nil
        end
      end

      # --- Sequences
      #
      # A sequence of the specifications, `seq⟨T⟩`, is a value that does not change: `[a, b]`, `s + t`, `s.size`, and
      # `s[i]`, which is not known when `i` is not within the size. The elements of an `Array` are a sequence, which is
      # of its state.

      # The type of the elements of a sequence, or nil for another type
      def element_type(subject)
        found = members(subject)
        member = found[0]
        if found.size == 1 && member.is_a?(Types::ClassInstance) && member.name == [:seq]
          return member.arguments[0] || Types::Unknown.new
        end
        nil
      end

      def sequence_type(elements)
        Types::ClassInstance.new(name: [:seq], arguments: [elements])
      end

      # The sequence of the values, in their order
      def sequence_value(terms)
        units = terms.map { |term| SMT.apply("seq.unit", [term]) }
        first = units[0]
        elements =
          if first.nil?
            SMT.empty_sequence
          elsif units.size == 1
            first
          else
            SMT.apply("seq.++", units)
          end
        SMT.sequence(elements)
      end

      # `[a, b]`
      private def sequence_literal(node, scope, labels)
        @ghost_reads += 1
        bounds = []
        node.elements.each do |element|
          bound = value(element, scope, labels)
          unless bound
            return nil
          end
          bounds << bound
        end
        Bound.new(
          term: sequence_value(bounds.map { |bound| bound.term }), type: sequence_type(Types.union(bounds.map { |bound| bound.type }))
        )
      end

      # `[t | x ∈ s]`, the sequence of the term for the elements of `s`, in their order. It is a function of `s`, which
      # a query says what it is of: the term reads no variable of a quantifier, of a sum, or of another comprehension,
      # as a query says it before it writes them.
      private def comprehension(node, scope, labels)
        binder = node.binder
        domain = binder.domain
        sequence = value(domain, scope, labels)
        unless sequence
          return nil
        end
        elements = element_type(sequence.type)
        unless elements
          text = domain.location.text
          hint = accessor(sequence.type, :elements) ? ": write `#{text}.elements`" : ""
          error("`#{text}` is `#{sequence.type}`, which is not a sequence#{hint}", domain.location)
          return nil
        end
        @ghost_reads += 1
        variable = SMT.name("?#{@binding}")
        @binding += 1
        bound = Bound.new(term: variable, type: elements)
        body = value(node.body, scope.with(variables: scope.variables.merge({ binder.name => bound })), {})
        @binding -= 1
        unless body
          return nil
        end
        if SMT.quantified?(body.term) || SMT.summed?(body.term)
          error("`∀`, `∃`, `∈`, and `Σ` are not supported in the term of a comprehension yet", node.body.location)
          return nil
        end
        names = {}
        SMT.names(sequence.term, names)
        SMT.names(body.term, names)
        if names.keys.any? { |name| name.start_with?("?") && name != variable.name }
          error("a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet", node.location)
          return nil
        end
        function = @maps.function(variable, body.term, elements, body.type)
        Bound.new(term: SMT.sequence(SMT.apply(function, [SMT.sequence_of(sequence.term)])), type: sequence_type(body.type))
      end

      # Two sequences are equal where their sizes are equal and their elements are, at every index: of the two values
      # of each pair, where they are sequences
      private def same_sequences(equalities)
        equalities.map do |left, right|
          first = SMT.sequence_of(left)
          second = SMT.sequence_of(right)
          same = SMT.conjunction([SMT.equality(SMT.apply("seq.len", [first]), SMT.apply("seq.len", [second])), Maps.same_elements(first, second)])
          SMT.implication(SMT.conjunction([instance_of([:seq], left), instance_of([:seq], right)]), SMT.apply("=", [SMT.equality(left, right), same]))
        end
      end

      # `s.size`, `s[i]`, and the first and the last elements, `s.first(n)` and `s.last(n)` of an `n` that is not
      # negative
      private def sequence_call(node, object, elements, scope, labels)
        @ghost_reads += 1
        sequence = SMT.sequence_of(object.term)
        integer = Types::ClassInstance.new(name: [:Integer], arguments: [])
        case node.name
        when :size, :length
          unless node.arguments.empty?
            error("`#{node.name}` of a sequence takes no arguments", node.name_location)
            return nil
          end
          Bound.new(term: SMT.integer(SMT.apply("seq.len", [sequence])), type: integer)
        when :[]
          index = node.arguments[0]
          position = index ? number(index, scope, labels) : nil
          unless position
            return nil
          end
          term = SMT.apply("seq.nth", [sequence, position])
          @elements[term.to_s] = elements
          Bound.new(term: term, type: elements)
        when :first, :last
          argument = node.arguments.size == 1 ? node.arguments[0] : nil
          unless argument
            error("`#{node.name}` of a sequence takes the number of the elements, as `s.#{node.name}(2)`", node.name_location)
            return nil
          end
          count = number(argument, scope, labels)
          unless count
            return nil
          end
          # The elements from where `count` of them are left, or from the first when the sequence has fewer
          rest = SMT.apply("-", [SMT.apply("seq.len", [sequence]), count])
          start = node.name == :first ? SMT.number(0) : SMT.condition(SMT.apply(">=", [rest, SMT.number(0)]), rest, SMT.number(0))
          Bound.new(term: SMT.sequence(SMT.apply("seq.extract", [sequence, start, count])), type: sequence_type(elements))
        else
          error("`#{node.name}` is not of a sequence, which has `size`, `[i]`, `first(n)`, and `last(n)`", node.name_location)
          nil
        end
      end

      # --- Maps
      #
      # A map of the specifications, `map⟨K, V⟩`, is a value that does not change: `{k => v}`, `{}`, `m[k]`, which is
      # nil where `k` is not a key, `k ∈ m`, and `m + {k => v}`, which has `v` for `k`. A map has no nil values: `m[k]`
      # of a key that a map does not have is nil, and `m + {k => nil}` does not have `k`. The entries of a `Hash` are
      # one, `h.entries`, which is of its state. Z3 reads a map as an array of the values, of nil where it has no key.

      # The types of the keys and of the values of a map, or nil for another type
      def map_types(subject)
        found = members(subject)
        member = found[0]
        if found.size == 1 && member.is_a?(Types::ClassInstance) && member.name == [:map]
          return [member.arguments[0] || Types::Unknown.new, member.arguments[1] || Types::Unknown.new]
        end
        nil
      end

      def map_type(keys, values)
        Types::ClassInstance.new(name: [:map], arguments: [keys, values])
      end

      # The map of the keys to the values, of the pairs of their terms, where a later one of a key takes the place of an
      # earlier one
      def map_value(pairs)
        SMT.map(pairs.reduce(SMT.empty_map) { |array, (key, item)| SMT.apply("store", [array, key, item]) })
      end

      # The type without nil, which a map does not have as a value
      private def non_nil(subject)
        Types.union(members(subject).reject { |member| member.is_a?(Types::Nil) })
      end

      # The array of the map, with the entries stored in it, where a later one takes the place of an earlier one
      private def stored(array, entries, scope, labels)
        keys = []
        values = []
        entries.each do |entry|
          key = value(entry.key, scope, labels)
          item = key ? value(entry.value, scope, labels) : nil
          unless key && item
            return nil
          end
          array = SMT.apply("store", [array, key.term, item.term])
          keys << key.type
          values << item.type
        end
        [array, keys, values]
      end

      # `{k => v, l => w}` and `{}`
      private def map_literal(node, scope, labels)
        @ghost_reads += 1
        written = stored(SMT.empty_map, node.entries, scope, labels)
        unless written
          return nil
        end
        array, keys, values = written
        Bound.new(term: SMT.map(array), type: map_type(Types.union(keys), non_nil(Types.union(values))))
      end

      # `m + {k => v}`: the map with the entries written after the ones of `m`
      private def map_update(node, left, entries, scope, labels)
        added = node.right
        unless added.is_a?(AST::Spec::Map)
          error("`+` of a map takes the entries written in a map, as `#{node.left.location.text} + {k => v}`", added.location)
          return nil
        end
        @ghost_reads += 1
        written = stored(SMT.map_of(left.term), added.entries, scope, labels)
        unless written
          return nil
        end
        array, keys, values = written
        Bound.new(
          term: SMT.map(array),
          type: map_type(Types.union([entries[0]] + keys), non_nil(Types.union([entries[1]] + values)))
        )
      end

      # `m[k]`, the value of the key, or nil, and `m.keys`, the set of the keys
      private def map_call(node, object, entries, scope, labels)
        if node.name == :keys && node.arguments.empty?
          @ghost_reads += 1
          return Bound.new(term: SMT.set(SMT.apply("map.keys", [SMT.map_of(object.term)])), type: set_type(entries[0]))
        end
        unless node.name == :[] && node.arguments.size == 1
          error("`#{node.name}` is not of a map, which has `[k]` and `keys`", node.name_location)
          return nil
        end
        key = value(node.arguments[0], scope, labels)
        unless key
          return nil
        end
        @ghost_reads += 1
        term = SMT.apply("select", [SMT.map_of(object.term), key.term])
        @map_values[term.to_s] = entries[1]
        Bound.new(term: term, type: Types.union([entries[1], Types::Nil.new]))
      end

      # --- Sets
      #
      # A set of the specifications, `set⟨T⟩`, is a value that does not change: `{a, b}`, `∅`, `x ∈ s`, `s ∪ t`,
      # `s ∩ t`, `s - t`, and `s ⊆ t`. The keys of a map are one, `m.keys`, and `m - s` is the map without the keys of
      # `s`. Z3 reads a set as an array of `Bool`, which is true of its members. `∀ x ∈ s. φ` is of its members, which
      # a query writes for the values that it has, in `Quantifiers`.

      # The type of the members of a set, or nil for another type
      def set_members(subject)
        found = members(subject)
        member = found[0]
        if found.size == 1 && member.is_a?(Types::ClassInstance) && member.name == [:set]
          return member.arguments[0] || Types::Unknown.new
        end
        nil
      end

      def set_type(elements)
        Types::ClassInstance.new(name: [:set], arguments: [elements])
      end

      # `{a, b}`
      private def set_literal(node, scope, labels)
        array = SMT.empty_set
        types = []
        node.elements.each do |element|
          member = value(element, scope, labels)
          unless member
            return nil
          end
          array = SMT.apply("store", [array, member.term, SMT.truth])
          types << member.type
        end
        @ghost_reads += 1
        Bound.new(term: SMT.set(array), type: set_type(Types.union(types)))
      end

      # The members of the set, of a set or of the keys of a map, with their type, or nil after reporting an error
      private def members_of(bound, operand)
        found = set_members(bound.type)
        if found
          array = SMT.set_of(bound.term)
          @set_members[array.to_s] = found
          return [array, found]
        end
        error("`#{operand.location.text}` is `#{bound.type}`, which is not a set", operand.location)
        nil
      end

      # `s ∪ t` and `s ∩ t`
      private def set_operation(node, scope, labels)
        left = value(node.left, scope, labels)
        right = left ? value(node.right, scope, labels) : nil
        left_members = right ? members_of(left, node.left) : nil
        right_members = left_members ? members_of(right, node.right) : nil
        unless left_members && right_members
          return nil
        end
        @ghost_reads += 1
        function = node.operator == :"∪" ? "set.union" : "set.inter"
        ty = node.operator == :"∪" ? Types.union([left_members[1], right_members[1]]) : left_members[1]
        Bound.new(term: SMT.set(SMT.apply(function, [left_members[0], right_members[0]])), type: set_type(ty))
      end

      # `s - t` of sets, and `m - s`, the map without the keys of the set. It is `:number` of another value, which is
      # an integer.
      private def removal(node, scope, labels)
        left = value(node.left, scope, labels)
        unless left
          return nil
        end
        entries = map_types(left.type)
        removed = set_members(left.type)
        unless entries || removed
          return :number
        end
        right = value(node.right, scope, labels)
        right_members = right ? members_of(right, node.right) : nil
        unless right_members
          return nil
        end
        @ghost_reads += 1
        if entries
          return Bound.new(term: SMT.map(SMT.apply("map.without", [SMT.map_of(left.term), right_members[0]])), type: map_type(entries[0], entries[1]))
        end
        Bound.new(term: SMT.set(SMT.apply("set.minus", [SMT.set_of(left.term), right_members[0]])), type: set_type(removed))
      end

      # `s ⊆ t` of two sets
      private def subset(node, scope, labels)
        left = value(node.left, scope, labels)
        right = left ? value(node.right, scope, labels) : nil
        left_members = right ? members_of(left, node.left) : nil
        right_members = left_members ? members_of(right, node.right) : nil
        unless left_members && right_members
          return nil
        end
        @ghost_reads += 1
        SMT.apply("set.subset", [left_members[0], right_members[0]])
      end

      # --- Texts
      #
      # A text of the specifications, `text`, is a value that does not change: `"a"`, `s + t`, `s.size`, and `n.to_s`,
      # the digits of an integer. The text of a `String` is one, `memo.text`, which is of its state.

      # Whether the type is of the texts
      def text?(subject)
        found = members(subject)
        member = found[0]
        found.size == 1 && member.is_a?(Types::ClassInstance) && member.name == [:text]
      end

      def text_type
        Types::ClassInstance.new(name: [:text], arguments: [])
      end

      # The text of the characters, or nil of one with a character that Z3 does not have, which has those to U+2FFFF
      def text_value(characters)
        known = characters.valid_encoding? && characters.each_char.all? { |character| character.ord <= 0x2FFFF }
        known ? SMT.text(SMT.characters(characters)) : nil
      end

      # The digits of an integer as `to_s` writes them, with `-` before those of a negative one
      def digits(integer)
        SMT.text(SMT.apply("int.text", [SMT.number_of(integer)]))
      end

      # The text of a string in the state, or nil for a value of a type that is not of the strings only: an object of
      # another class can have a reader `text`, which is not what `#{x}` writes of it
      def string_text(subject, state, value)
        found = plain_members(subject)
        read = accessor(subject, :text)
        unless read && !found.empty? && found.all? { |member| member.is_a?(Types::ClassInstance) && member.name == [:String] }
          return nil
        end
        read.read(state, value)
      end

      # The text with the characters of the texts, in their order
      def joined_text(texts)
        first = texts[0]
        unless first
          return SMT.text(SMT.characters(""))
        end
        if texts.size == 1
          return first
        end
        SMT.text(SMT.apply("str.++", texts.map { |text| SMT.text_of(text) }))
      end

      # `s.size`
      private def text_call(node, object)
        @ghost_reads += 1
        unless node.name == :size || node.name == :length
          error("`#{node.name}` is not of a text, which has `size`", node.name_location)
          return nil
        end
        unless node.arguments.empty?
          error("`#{node.name}` of a text takes no arguments", node.name_location)
          return nil
        end
        Bound.new(
          term: SMT.integer(SMT.apply("str.len", [SMT.text_of(object.term)])), type: Types::ClassInstance.new(name: [:Integer], arguments: [])
        )
      end

      # How the text of a value that is not one is written: `memo.text` of a `String`, and `n.to_s` of an integer
      private def text_hint(node, subject)
        simple = node.is_a?(AST::Spec::Variable) || node.is_a?(AST::Spec::Call) || node.is_a?(AST::Spec::Post) || node.is_a?(AST::Spec::Result)
        written = simple ? node.location.text : "(#{node.location.text})"
        if accessor(subject, :text)
          return ": write `#{written}.text`"
        end
        if @subtyping.subtype?(subject, Types::ClassInstance.new(name: [:Integer], arguments: []))
          return ": write `#{written}.to_s`"
        end
        ""
      end

      # Whether the two are compared: a text is not a string or an integer, so `memo = "rent"` is an error
      private def compared_texts?(left, right, left_node, right_node)
        left_text = text?(left.type)
        if left_text == text?(right.type)
          return true
        end
        other = left_text ? right : left
        other_node = left_text ? right_node : left_node
        hint = text_hint(other_node, other.type)
        if hint.empty?
          return true
        end
        error("`#{other_node.location.text}` is `#{other.type}`, which is not a text#{hint}", other_node.location)
        false
      end

      # `a + b` of integers, `s + t` of sequences, which has the elements of `s` and then of `t`, and `s + t` of texts
      private def sum(node, scope, labels)
        left = value(node.left, scope, labels)
        unless left
          return nil
        end
        entries = map_types(left.type)
        if entries
          return map_update(node, left, entries, scope, labels)
        end
        right = value(node.right, scope, labels)
        unless right
          return nil
        end
        if map_types(right.type)
          error("`#{node.left.location.text}` is `#{left.type}`, which is not a map", node.left.location)
          return nil
        end
        left_elements = element_type(left.type)
        right_elements = element_type(right.type)
        if left_elements && right_elements
          @ghost_reads += 1
          term = SMT.sequence(SMT.apply("seq.++", [SMT.sequence_of(left.term), SMT.sequence_of(right.term)]))
          return Bound.new(term: term, type: sequence_type(Types.union([left_elements, right_elements])))
        end
        if left_elements || right_elements
          other = left_elements ? node.right : node.left
          other_type = left_elements ? right.type : left.type
          error("`#{other.location.text}` is `#{other_type}`, which is not a sequence: write `[#{other.location.text}]`", other.location)
          return nil
        end
        left_text = text?(left.type)
        right_text = text?(right.type)
        if left_text && right_text
          @ghost_reads += 1
          term = SMT.text(SMT.apply("str.++", [SMT.text_of(left.term), SMT.text_of(right.term)]))
          return Bound.new(term: term, type: text_type)
        end
        if left_text || right_text
          other = left_text ? node.right : node.left
          other_type = left_text ? right.type : left.type
          error("`#{other.location.text}` is `#{other_type}`, which is not a text#{text_hint(other, other_type)}", other.location)
          return nil
        end
        [[left, node.left], [right, node.right]].each do |bound, operand|
          if accessor(bound.type, :text)
            # `+` of two strings is of their texts
            error("`#{operand.location.text}` is `#{bound.type}`, which is not a text#{text_hint(operand, bound.type)}", operand.location)
            return nil
          end
        end
        left_number = integer_number(left, node.left)
        right_number = left_number ? integer_number(right, node.right) : nil
        unless left_number && right_number
          return nil
        end
        Bound.new(term: SMT.integer(SMT.apply("+", [left_number, right_number])), type: Types::ClassInstance.new(name: [:Integer], arguments: []))
      end

      # `s ⊑ t` of two sequences: `t` begins with the elements of `s`
      private def prefix(node, scope, labels)
        left = value(node.left, scope, labels)
        right = left ? value(node.right, scope, labels) : nil
        unless left && right
          return nil
        end
        [[left, node.left], [right, node.right]].each do |bound, operand|
          unless element_type(bound.type)
            error("`#{operand.location.text}` is `#{bound.type}`, which is not a sequence", operand.location)
            return nil
          end
        end
        @ghost_reads += 1
        SMT.apply("seq.prefixof", [SMT.sequence_of(left.term), SMT.sequence_of(right.term)])
      end

      # `x ∈ s` and `x ∉ s` of a sequence: `x` is an element of `s`, `∃ i ∈ 0...s.size. s[i] = x`
      private def membership(node, scope, labels)
        element = value(node.left, scope, labels)
        sequence = element ? value(node.right, scope, labels) : nil
        unless element && sequence
          return nil
        end
        if map_types(sequence.type)
          # A key of a map is one that has a value, which is not nil
          @ghost_reads += 1
          term = SMT.negation(SMT.equality(SMT.apply("select", [SMT.map_of(sequence.term), element.term]), nil_value))
          return node.operator == :"∈" ? term : SMT.negation(term)
        end
        if set_members(sequence.type)
          @ghost_reads += 1
          array, _ = members_of(sequence, node.right)
          term = SMT.apply("select", [array, element.term])
          return node.operator == :"∈" ? term : SMT.negation(term)
        end
        unless element_type(sequence.type)
          error("`#{node.right.location.text}` is `#{sequence.type}`, which is not a sequence", node.right.location)
          return nil
        end
        @ghost_reads += 1
        elements = SMT.sequence_of(sequence.term)
        variable = SMT.name("?#{@binding}")
        term = SMT::Quantifier.new(
          kind: :exists, variable: variable, low: SMT.number(0), high: SMT.apply("seq.len", [elements]),
          body: SMT.equality(SMT.apply("seq.nth", [elements, variable]), element.term)
        )
        node.operator == :"∈" ? term : SMT.negation(term)
      end

      # --- Quantifiers
      #
      # `∀ i ∈ 0...n. φ` and `∃ x ∈ s. φ`, of the integers of a range and of the elements of a sequence, which are
      # `s[i]` of the indexes `0...s.size`. A query writes them for the indexes it has, in `Quantifiers`.

      # The quantifier of the binders, the first one outside. The terms of the formula have the variables, so they
      # are not shown with the values that break a proof.
      private def quantifier(node, binders, scope, labels, given)
        binder = binders[0]
        unless binder
          @given = given
          return formula(node.body, scope, {})
        end
        variable = SMT.name("?#{@binding}")
        domain = binder.domain
        if domain.is_a?(AST::Spec::Range)
          low = number(domain.left, scope, labels)
          last = low ? number(domain.right, scope, labels) : nil
          unless low && last
            return nil
          end
          high = domain.exclude_end ? last : SMT.apply("+", [last, SMT.number(1)])
          bound = Bound.new(term: SMT.integer(variable), type: Types::ClassInstance.new(name: [:Integer], arguments: []))
        else
          sequence = value(domain, scope, labels)
          unless sequence
            return nil
          end
          keys = map_types(sequence.type)
          if keys || set_members(sequence.type)
            # The members of a set, and the keys of a map, are values of the sort `Value`
            @ghost_reads += 1
            set = keys ? SMT.apply("map.keys", [SMT.map_of(sequence.term)]) : members_of(sequence, domain).fetch(0)
            member_type = keys ? keys[0] : set_members(sequence.type)
            @set_members[set.to_s] = member_type
            @binding += 1
            inner = scope.with(variables: scope.variables.merge({ binder.name => Bound.new(term: variable, type: member_type) }))
            if keys
              # The value of a key of the map is not nil
              looked = SMT.apply("select", [SMT.map_of(sequence.term), variable])
              inner = inner.with(narrowed: inner.narrowed.merge({ looked.to_s => keys[1] }))
            end
            body = quantifier(node, binders.drop(1), inner, {}, given)
            @binding -= 1
            return body ? SMT::Quantifier.new(kind: node.kind, variable: variable, set: set, body: body) : nil
          end
          elements = element_type(sequence.type)
          unless elements
            text = domain.location.text
            hint = accessor(sequence.type, :elements) ? ": write `#{text}.elements`" : ""
            error("`#{text}` is `#{sequence.type}`, which is not a sequence, a set, a map, or a range of integers#{hint}", domain.location)
            return nil
          end
          @ghost_reads += 1
          terms = SMT.sequence_of(sequence.term)
          low = SMT.number(0)
          high = SMT.apply("seq.len", [terms])
          element = SMT.apply("seq.nth", [terms, variable])
          @elements[element.to_s] = elements
          bound = Bound.new(term: element, type: elements)
        end
        @binding += 1
        body = quantifier(node, binders.drop(1), scope.with(variables: scope.variables.merge({ binder.name => bound })), {}, given)
        @binding -= 1
        body ? SMT::Quantifier.new(kind: node.kind, variable: variable, low: low, high: high, body: body) : nil
      end

      # --- Sums
      #
      # `Σ x ∈ s. t`, the integers `t` of the elements of a sequence, added up. A query writes it as a function of the
      # sequences, and what the function is of the sequences that it is written with, in `Sums`.

      # The number of the sum of the binders, the first one outside. The terms have the variables, so they are not
      # shown with the values that break a proof.
      private def summation(node, binders, scope, labels)
        binder = binders[0]
        unless binder
          return number(node.body, scope, {})
        end
        domain = binder.domain
        if domain.is_a?(AST::Spec::Range)
          error("`Σ` is of the elements of a sequence, and `#{domain.location.text}` is a range of integers", domain.location)
          return nil
        end
        sequence = value(domain, scope, labels)
        unless sequence
          return nil
        end
        elements = element_type(sequence.type)
        unless elements
          text = domain.location.text
          hint = accessor(sequence.type, :elements) ? ": write `#{text}.elements`" : ""
          error("`#{text}` is `#{sequence.type}`, which is not a sequence#{hint}", domain.location)
          return nil
        end
        @ghost_reads += 1
        variable = SMT.name("?#{@binding}")
        @binding += 1
        bound = Bound.new(term: variable, type: elements)
        body = summation(node, binders.drop(1), scope.with(variables: scope.variables.merge({ binder.name => bound })), {})
        @binding -= 1
        body ? SMT::Sum.new(variable: variable, sequence: SMT.sequence_of(sequence.term), body: body) : nil
      end

      # --- Measures
      #
      # A call of a measure is its term with the arguments for the parameters, in the state of the call. A measure of a
      # group, which calls itself directly or through the others of the group, is a function of the queries instead,
      # which says what it is of the arguments of the calls that it is given (`Recursions`), and its `decreases`
      # decreases at each call of a measure of the group, so that the calls end.

      # A group of measures whose terms are being read in the state: a call of one of them there is of its placeholder
      Recursing = Data.define(:group, :state)

      attr_reader :ghost_reads, :compared, :block_compared, :hash_keys

      # Reports the errors of the declaration of a measure, with any values of the types of its parameters, and of its
      # `decreases`
      def check_measure(definition)
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        variables = {}
        definition.node.parameters.each do |parameter|
          if variables.key?(parameter.name)
            error("the parameter `#{parameter.name}` is already declared", parameter.location)
          end
          declared = @definitions.resolve(parameter.type, context)
          variables[parameter.name] = Bound.new(term: fresh(parameter.name.to_s, declared), type: declared)
        end
        if definition.node.rules
          check_least(definition, variables)
          return
        end
        measure_term(definition, variables, Locals.empty(@values))
        group = @measure_calls.group(definition)
        decreasing = definition.node.decreases
        if group && group.any? { |member| member.node.rules }
          # `check_least` reports it
          return
        end
        if group
          check_decreases(definition, group, variables)
        elsif decreasing
          error("`#{definition.node.name}` does not call itself, and has no `decreases`", decreasing.location)
        end
      end

      # `signed(entry)`, and `limit` of a measure without parameters
      private def measure_value(definition, arguments, node, scope, labels)
        name = definition.node.name
        parameters = definition.node.parameters
        source = node.location.source
        @ghost_reads += 1
        if @definitions.environment.implementation_source?(definition.node.location.source) &&
            !@definitions.environment.implementation_source?(source)
          error("`#{name}` is internal to the implementation, and a specification cannot name it", node.location)
          return nil
        end
        unless parameters.size == arguments.size
          error("`#{name}` takes #{parameters.size} #{parameters.size == 1 ? "argument" : "arguments"}", node.location)
          return nil
        end
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        variables = {}
        parameters.each_with_index do |parameter, index|
          argument = arguments.fetch(index)
          bound = value(argument, scope, labels)
          unless bound
            return nil
          end
          declared = @definitions.resolve(parameter.type, context)
          unless given?(bound, declared)
            error("`#{argument.location.text}` is `#{bound.type}`, and `#{parameter.name}` of `#{name}` is `#{declared}`", argument.location)
            return nil
          end
          variables[parameter.name] = Bound.new(term: bound.term, type: declared)
        end
        group = @measure_calls.group(definition)
        if group
          called = recursive_call(definition, group, variables, scope.state)
          if called && @deriving.last && @deriving.last.include?(definition.name)
            return called.with(type: Types.union(members(called.type).reject { |member| member.is_a?(Types::Nil) }))
          end
          return called
        end
        # The errors of the term are of the declaration, which `check_measure` reports too
        measure_term(definition, variables, scope.state)
      end

      # The term of the measure with the values of its parameters. A measure of `bool` is a formula.
      private def measure_term(definition, variables, state)
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        node = definition.node
        scope = SpecScope.new(variables: variables, receiver: nil, state: state, post: nil, result: nil, type_context: context, narrowed: {})
        declared = @definitions.resolve(node.return_type, context)
        if node.rules && least_function?(definition)
          term = least_value(definition, scope)
          return term ? Bound.new(term: term, type: declared) : nil
        end
        if node.rules
          term = least_formula(definition, scope)
          return term ? Bound.new(term: SMT.condition(term, true_value, false_value), type: declared) : nil
        end
        if @subtyping.subtype?(declared, Types::Bool.new)
          term = formula(node.body, scope, {})
          term ? Bound.new(term: SMT.condition(term, true_value, false_value), type: declared) : nil
        else
          bound = value(node.body, scope, {})
          if bound && !@subtyping.subtype?(bound.type, declared)
            error("`#{node.name}` is `#{declared}`, and its term is `#{bound.type}`", node.body.location)
            bound = nil
          end
          bound ? bound.with(type: declared) : nil
        end
      end

      # The call of a measure of a group: the function of the measure in the state, of the arguments
      private def recursive_call(definition, group, variables, state)
        functions = recursive_functions(group, state)
        unless functions
          return nil
        end
        arguments = definition.node.parameters.map { |parameter| variables.fetch(parameter.name).term }
        application = SMT.apply(functions.fetch(definition.name), arguments)
        declared = @definitions.resolve(definition.node.return_type, TypeContext.new(scopes: definition.scopes, variables: []))
        if @subtyping.subtype?(declared, Types::Bool.new)
          Bound.new(term: SMT.condition(application, true_value, false_value), type: declared)
        else
          Bound.new(term: application, type: declared)
        end
      end

      # The names of the functions of the measures of the group in the state, by the names of the measures. While the
      # terms of the group are read in the state, they are the placeholders.
      private def recursive_functions(group, state)
        if @recursing.any? { |entry| entry.group.equal?(group) && entry.state.equal?(state) }
          placeholders = {}
          group.each { |member| placeholders[member.name] = Recursions.placeholder(member.name) }
          return placeholders
        end
        @recursing << Recursing.new(group: group, state: state)
        templates = group.map { |member| recursive_template(member, state) }
        @recursing.pop
        if templates.any? { |template| template.nil? }
          return nil
        end
        @recursions.define(templates.compact)
      end

      # The term of a measure of a group in the state, with the names of its parameters in the queries
      private def recursive_template(definition, state)
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        variables = {}
        parameters = []
        definition.node.parameters.each_with_index do |parameter, index|
          parameter_name = "?r.#{index}"
          parameters << parameter_name
          variables[parameter.name] = Bound.new(term: SMT.name(parameter_name), type: @definitions.resolve(parameter.type, context))
        end
        found = measure_term(definition, variables, state)
        unless found
          return nil
        end
        decreasing = recursive_decreases(definition, variables, state)
        declared = @definitions.resolve(definition.node.return_type, context)
        unless @subtyping.subtype?(declared, Types::Bool.new)
          return Recursions::Template.new(
            measure: definition.name, parameters: parameters, body: found.term, sort: "Value", type: declared, decreases: decreasing
          )
        end
        term = found.term
        body =
          if term.is_a?(SMT::Apply) && term.function == "ite" && term.arguments[1] == true_value && term.arguments[2] == false_value
            term.arguments.fetch(0)
          else
            SMT.equality(term, true_value)
          end
        Recursions::Template.new(measure: definition.name, parameters: parameters, body: body, sort: "Bool", type: declared, decreases: decreasing)
      end

      # The numbers of the terms of `decreases` of a measure of a group in the state, with the names of its parameters
      # in the queries, and nil where `check_decreases` reports an error of them: of a group whose measures do not have
      # as many of them, and of terms that call a measure of the group
      private def recursive_decreases(definition, variables, state)
        decreasing = definition.node.decreases
        group = @measure_calls.group(definition)
        unless decreasing && group && group.all? { |member| member.node.decreases && member.node.decreases.terms.size == decreasing.terms.size }
          return nil
        end
        if @measure_calls.calls(decreasing.terms, definition).any? { |site| group.any? { |member| member.name == site.callee.name } }
          return nil
        end
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        decreases_numbers(definition, SpecScope.new(variables: variables, receiver: nil, state: state, post: nil, result: nil, type_context: context, narrowed: {}))
      end

      # That the terms of `decreases` of the measure, which are integers, decrease at each call of a measure of its
      # group in its term, in their order: a term is not negative and decreases, after the terms before it that are
      # the same. The measures of a group have as many terms.
      private def check_decreases(definition, group, variables)
        node = definition.node
        decreasing = node.decreases
        unless decreasing
          others = group.reject { |member| member.name == definition.name }.map { |member| "`#{member.node.name}`" }
          through = others.empty? ? "" : " through #{others.join(", ")}"
          error("`#{node.name}` calls itself#{through}: write `decreases` with the integers that its calls make smaller", node.name_location)
          return
        end
        if group.any? { |member| member.node.decreases && member.node.decreases.terms.size != decreasing.terms.size }
          error("the measures that call each other have as many terms in `decreases`", decreasing.location)
          return
        end
        called = @measure_calls.calls(decreasing.terms, definition).find { |site| group.any? { |member| member.name == site.callee.name } }
        if called
          error(
            "`decreases` of `#{node.name}` calls `#{called.callee.node.name}`, and its terms do not call the measures that call each other",
            called.node.location
          )
          return
        end
        state = Locals.empty(@values)
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        scope = SpecScope.new(variables: variables, receiver: nil, state: state, post: nil, result: nil, type_context: context, narrowed: {})
        caller = decreases_numbers(definition, scope)
        unless caller
          return
        end
        labels = {}
        variables.each { |name, bound| labels[name.to_s] = bound.term }
        @measure_calls.sites(definition, group).each do |site|
          check_site(definition, site, scope, caller, labels)
        end
      end

      # That `decreases` decreases at the call of the site
      private def check_site(definition, site, scope, caller, labels)
        callee = site.callee
        text = site.node.location.text
        if site.quantified
          error("`#{definition.node.name}` calls `#{callee.node.name}` in a quantifier, a sum, or a comprehension, which is not supported yet", site.node.location)
          return
        end
        callee_decreases = callee.node.decreases
        unless callee_decreases && callee_decreases.terms.size == caller.size
          return
        end
        scopes = [scope]
        site.lets.each do |let_binding|
          bound = value(let_binding.value, scopes.last, {})
          unless bound
            return
          end
          scopes << scopes.last.with(variables: scopes.last.variables.merge({ let_binding.name => bound }))
        end
        facts = []
        site.conditions.each do |condition|
          term = formula(condition.formula, scopes.fetch(condition.lets), {})
          unless term
            return
          end
          facts << (condition.holds ? term : SMT.negation(term))
        end
        arguments = site.node.is_a?(AST::Spec::Call) ? site.node.arguments : []
        unless arguments.size == callee.node.parameters.size
          return
        end
        context = TypeContext.new(scopes: callee.scopes, variables: [])
        variables = {}
        callee.node.parameters.each_with_index do |parameter, index|
          bound = value(arguments.fetch(index), scopes.last, {})
          unless bound
            return
          end
          variables[parameter.name] = Bound.new(term: bound.term, type: @definitions.resolve(parameter.type, context))
        end
        called_scope = SpecScope.new(variables: variables, receiver: nil, state: scope.state, post: nil, result: nil, type_context: context, narrowed: {})
        called = decreases_numbers(callee, called_scope)
        unless called
          return
        end
        terms = definition.node.decreases.terms.map { |term| term.location.text }.join(", ")
        message = "`decreases #{terms}` of `#{definition.node.name}` does not decrease at the call `#{text}`"
        # What a call of the group is, which is what the measure is where the calls end, is not known here: the calls
        # before this one, in its conditions and its arguments, are of the values that they are of, which are of the
        # types of the measures. The measures of the other groups are known, as their calls end.
        functions = recursive_functions(@measure_calls.group(definition), scope.state)
        @ending = functions ? functions.values : []
        proved = prove(facts, smaller(called, caller), labels)
        @ending = []
        report(proved, message, site.node.location, labels)
      end

      # The numbers of the terms of `decreases` of the measure
      private def decreases_numbers(definition, scope)
        integer_terms(definition.node.decreases.terms, scope, "a measure")
      end

      # The numbers of the terms of `decreases` of a measure, a lemma, or a method, which are integers. `labels` takes
      # the texts of the values that they read.
      def integer_terms(terms, scope, kind, labels = {})
        integer = Types::ClassInstance.new(name: [:Integer], arguments: [])
        numbers = []
        terms.each do |term|
          bound = value(term, scope, labels)
          unless bound
            return nil
          end
          unless @subtyping.subtype?(bound.type, integer)
            error("`decreases` of #{kind} takes integers, and `#{term.location.text}` is `#{bound.type}`", term.location)
            return nil
          end
          numbers << SMT.number_of(bound.term)
        end
        numbers
      end

      # That the numbers of `decreases` of a call are smaller than those where it is made: one of them is smaller and
      # the one of the caller is not negative, after those that are the same
      def smaller(called, caller)
        alternatives = caller.each_index.map do |index|
          same = (0...index).map { |before| SMT.equality(called.fetch(before), caller.fetch(before)) }
          SMT.conjunction(same + [SMT.apply("<=", [SMT.number(0), caller.fetch(index)]), SMT.apply("<", [called.fetch(index), caller.fetch(index)])])
        end
        SMT.disjunction(alternatives)
      end

      # --- Terms of `decreases` of methods
      #
      # A term of `decreases` of a method is an integer, which is smaller where it is smaller and is not negative where
      # it is compared, a set, which is smaller where it is a subset that is not the same set, as a set is finite, or a
      # value of a `data`, which is smaller where it is the value of a field of it, as a value of a `data` is made after
      # the values of its fields. Z3 reads the order of the values of `data` as `rank.of`, an integer of the values,
      # which a query says is smaller of the value of a field of a `data`, of the type of a `data`, than of the value
      # that has it.

      # A term of `decreases` of the `kind`, `:integer`, `:set`, or `:data`, with its term: the number of an integer,
      # and the members of a set
      Ordered = Data.define(:kind, :term)

      # The terms of `decreases` of a method, or nil after reporting an error. `labels` takes the texts of the values
      # that they read.
      def decreases_terms(terms, scope, kind, labels = {})
        integer = Types::ClassInstance.new(name: [:Integer], arguments: [])
        terms.map do |term|
          bound = value(term, scope, labels)
          unless bound
            return nil
          end
          if @subtyping.subtype?(bound.type, integer)
            Ordered.new(kind: :integer, term: SMT.number_of(bound.term))
          elsif set_members(bound.type)
            Ordered.new(kind: :set, term: members_of(bound, term).fetch(0))
          elsif data_values?(bound.type)
            Ordered.new(kind: :data, term: bound.term)
          else
            error("`decreases` of #{kind} takes integers, sets, and values of `data`, and `#{term.location.text}` is `#{bound.type}`", term.location)
            return nil
          end
        end
      end

      # That the terms of `decreases` of a call are smaller than those where it is made: one of them is smaller, after
      # those that are the same. It is nil where two of them are of different kinds.
      def decreasing(called, caller)
        unless called.size == caller.size && called.each_index.all? { |index| called.fetch(index).kind == caller.fetch(index).kind }
          return nil
        end
        alternatives = caller.each_index.map do |index|
          same = (0...index).map { |before| SMT.equality(called.fetch(before).term, caller.fetch(before).term) }
          SMT.conjunction(same + [smaller_term(called.fetch(index), caller.fetch(index))])
        end
        SMT.disjunction(alternatives)
      end

      private def smaller_term(called, caller)
        case caller.kind
        when :integer
          SMT.conjunction([SMT.apply("<=", [SMT.number(0), caller.term]), SMT.apply("<", [called.term, caller.term])])
        when :set
          SMT.conjunction([SMT.apply("set.subset", [called.term, caller.term]), SMT.negation(SMT.equality(called.term, caller.term))])
        else
          SMT.apply("<", [SMT.apply("rank.of", [called.term]), SMT.apply("rank.of", [caller.term])])
        end
      end

      # Whether the values of the type are values of `data`, or nil
      private def data_values?(subject)
        found = members(subject).reject { |member| member.is_a?(Types::Nil) }
        !found.empty? && found.all? { |member| member.is_a?(Types::ClassInstance) && data_path?(member.name) }
      end

      private def data_path?(path)
        definition = @definitions.class_definition(path)
        definition ? definition.kind == :data : false
      end

      # What the query says of `rank.of`, where it reads it: that it is smaller of the value of each field of a `data`
      # that it reads, of the type of a `data` or nil, than of the value of the `data` that has it, and of each element
      # that it reads of a field that is a frozen array of such values. Of nil, it is the smallest, and of a value of a
      # `data`, larger than of those of its fields and of the elements of its arrays.
      #
      # A frozen array of a field is frozen where the value of the `data` is made, which it was before, and it does
      # not change: it does not have the value, which a field of `Array⟨T⟩` could be given after.
      private def rank_facts(assertions)
        used = {}
        assertions.each { |assertion| SMT.functions(assertion, used) }
        unless used.key?("rank.of")
          return []
        end
        applications = []
        assertions.each { |assertion| collect_applications(assertion, applications) }
        facts = applications.uniq.filter_map do |application|
          owner = data_field(application, false)
          if owner
            object = application.arguments.fetch(0)
            SMT.implication(instance_of(owner, object), SMT.apply("<", [SMT.apply("rank.of", [application]), SMT.apply("rank.of", [object])]))
          end
        end
        elements = []
        assertions.each { |assertion| collect_elements(assertion, elements) }
        elements.uniq.each do |element|
          sequence, index = element.arguments
          application = frozen_elements(sequence)
          owner = application ? data_field(application, true) : nil
          unless owner
            next
          end
          object = application.arguments.fetch(0)
          within = [instance_of(owner, object), SMT.apply("<=", [SMT.number(0), index]), SMT.apply("<", [index, SMT.apply("seq.len", [sequence])])]
          facts << SMT.implication(SMT.conjunction(within), SMT.apply("<", [SMT.apply("rank.of", [element]), SMT.apply("rank.of", [object])]))
        end
        facts
      end

      # The path of the `data` whose field the application reads, where the field does not change and its values are
      # values of `data` or nil, or, with `array`, frozen arrays of them, or nil
      private def data_field(application, array)
        family = @values.family(application.function)
        path, _, _field = application.function.rpartition(".")
        owner = path.split("::").map { |part| part.to_sym }
        unless family && !family.mutable && !path.empty? && data_path?(owner)
          return nil
        end
        values = array ? frozen_arrays(family.type) : data_values?(family.type)
        values ? owner : nil
      end

      # The field that the elements of a sequence are of, where they are those of a frozen `Array` in it,
      # `(seq.of (|Array#elements| (|Array#frozen| (Node.children t))))`, or nil
      private def frozen_elements(sequence)
        unless sequence.is_a?(SMT::Apply) && sequence.function == "seq.of"
          return nil
        end
        observed = sequence.arguments.fetch(0)
        unless observed.is_a?(SMT::Apply) && observed.function == "Array#elements"
          return nil
        end
        state = observed.arguments.fetch(0)
        unless state.is_a?(SMT::Apply) && @values.frozen_version?(state.function)
          return nil
        end
        field = state.arguments.fetch(0)
        field.is_a?(SMT::Apply) && field.arguments.size == 1 ? field : nil
      end

      # Whether the values of the type are frozen arrays of values of `data` or nil, or nil
      private def frozen_arrays(subject)
        found = members(subject).reject { |member| member.is_a?(Types::Nil) }
        !found.empty? && found.all? do |member|
          member.is_a?(Types::ClassInstance) && member.name == [:Array] && frozen_ownership?(member.ownership) && data_values?(member.arguments.fetch(0))
        end
      end

      # --- Least predicates and least functions
      #
      # `least predicate means(n :: Symbol, t :: Symbol)` holds of the arguments that its rules derive: the least
      # relation that has the conclusion of each rule where the premises hold. A rule reads the predicates of its group
      # only where they hold, not under `¬`, so the rules have such a least relation, and it is the one that has what
      # they say of each argument: its formula, which is a rule with the arguments that its conclusion has, one of the
      # rules or another. A query has it of the calls, as of a measure that calls itself (`Recursions`), and needs no
      # `decreases`, as its formula of any arguments holds of the least relation.
      #
      # `least function means(n :: Symbol) → Symbol?` is the value that its rules derive of the arguments, and nil of
      # the arguments that they do not derive. A rule derives a value where its premises hold and each call of the
      # functions of its group in it has a value, which is what a premise of the call says, so a rule may read them
      # anywhere but in a quantifier, a sum, or a comprehension. That two rules do not derive two values of the same
      # arguments is proved where the function is written, of any values of the calls of its group, so the least
      # relation is a function, and its term is the value of the first rule that derives one, or nil.

      # The variables of a rule as it is read: the scope, with the variables of the rule, of the arguments `$0`, `$1`,
      # and so on, and with the types that the premises before narrow, the formulas that hold where the rule derives,
      # and the names of the variables of the rule
      RuleReading = Data.define(:scope, :terms, :bound)

      # The formula of a least predicate of the arguments, which are the variables of the scope: one of the rules
      # derives them, with its variables for what its conclusion has of them
      private def least_formula(definition, scope)
        found = least_rules(definition, scope)
        found ? SMT.disjunction(found.map { |entry| entry.fetch(0) }) : nil
      end

      # The term of a least function of the arguments, which are the variables of the scope: the value of the first rule
      # that derives one, or nil
      private def least_value(definition, scope)
        found = least_rules(definition, scope)
        unless found
          return nil
        end
        found.reverse.reduce(nil_value) { |otherwise, (derives, value)| SMT.condition(derives, value, otherwise) }
      end

      # What each rule of a least predicate or function derives of the arguments, which are the variables of the scope:
      # the formula where it does, and the term of the value of a function, or nil
      private def least_rules(definition, scope)
        parameters = definition.node.parameters
        arguments = {}
        parameters.each_with_index { |parameter, index| arguments[:"$#{index}"] = scope.variables.fetch(parameter.name) }
        base = scope.with(variables: arguments)
        functions = least_functions(definition, scope.state)
        declared = @definitions.resolve(definition.node.return_type, scope.type_context)
        group = @measure_calls.group(definition) || []
        deriving = group.select { |member| least_function?(member) }.map { |member| member.name }
        definition.node.rules.map do |rule|
          @deriving << deriving
          reading = rule_reading(definition, rule, base)
          if reading && rule.value
            bound = value(rule.value, reading.scope, {})
          end
          @deriving.pop
          unless reading
            return nil
          end
          terms = reading.terms
          value = nil
          if rule.value
            unless bound
              return nil
            end
            unless @subtyping.subtype?(bound.type, declared)
              error("`#{definition.node.name}` is `#{declared}`, and the value of the rule is `#{bound.type}`", rule.value.location)
              return nil
            end
            value = bound.term
            terms += [SMT.negation(SMT.equality(value, nil_value))]
          end
          # Each call of a function of the group has a value where the rule derives
          calls = []
          (terms + [value].compact).each { |term| least_calls(term, functions, calls) }
          calls.uniq { |call| call.to_s }.each { |call| terms << SMT.negation(SMT.equality(call, nil_value)) }
          [SMT.conjunction(terms), value]
        end
      end

      # The names of the functions of the least functions of the group of a least predicate or function in the state,
      # whose calls in a rule have values where it derives
      private def least_functions(definition, state)
        group = @measure_calls.group(definition)
        unless group && group.any? { |member| least_function?(member) }
          return []
        end
        names = recursive_functions(group, state)
        unless names
          return []
        end
        group.select { |member| least_function?(member) }.map { |member| names.fetch(member.name) }
      end

      private def least_function?(definition)
        rules = definition.node.rules
        rules ? !rules.first.value.nil? : false
      end

      # The calls of the functions in the term, outside the quantifiers
      private def least_calls(term, functions, found)
        unless term.is_a?(SMT::Apply)
          return
        end
        term.arguments.each { |argument| least_calls(argument, functions, found) }
        if functions.include?(term.function)
          found << term
        end
      end

      # The variables of a rule, of the arguments of `base`, which are `$0`, `$1`, and so on, and the formulas that hold
      # where it derives: the conclusion has the shapes of the arguments, the equations of the premises give the
      # variables that they name first, and the premises hold, each with the types that those before it narrow
      private def rule_reading(definition, rule, base)
        node = definition.node
        conclusion = rule.conclusion
        unless conclusion.arguments.size == node.parameters.size
          count = node.parameters.size
          error("`#{node.name}` takes #{count} #{count == 1 ? "argument" : "arguments"}", conclusion.location)
          return nil
        end
        reading = RuleReading.new(scope: base, terms: [], bound: {})
        conclusion.arguments.each_with_index do |argument, index|
          target = AST::Spec::Variable.new(name: :"$#{index}", location: argument.location)
          reading = rule_pattern(argument, target, reading, definition)
          unless reading
            return nil
          end
        end
        MeasureCalls.conjuncts(rule.premises).each do |conjunct|
          equation = MeasureCalls.binding(conjunct, reading.bound)
          if equation
            reading = rule_pattern(equation.fetch(0), equation.fetch(1), reading, definition)
            unless reading
              return nil
            end
            next
          end
          reading = rule_premise(conjunct, reading, definition)
          unless reading
            return nil
          end
        end
        free = rule.value && rule_free(rule.value, reading.scope.variables, {}, definition)
        if free
          error(
            "`#{free.name}` is not a variable of the rule, which are the names of its conclusion and of the equations of its premises, as `full` of `placed(n) = full`",
            free.location
          )
          return nil
        end
        reading
      end

      # The reading with a formula of the rule that holds where it derives, which narrows the types after it
      private def rule_premise(node, reading, definition)
        free = rule_free(node, reading.scope.variables, {}, definition)
        if free
          error(
            "`#{free.name}` is not a variable of the rule, which are the names of its conclusion and of the equations of its premises, as `full` of `placed(n) = full`: a name that only a premise reads, which would be a witness, is not supported yet",
            free.location
          )
          return nil
        end
        term = formula(node, reading.scope, {})
        unless term
          return nil
        end
        reading.with(scope: narrow(node, true, reading.scope, {}), terms: reading.terms + [term])
      end

      # The reading with the term of a rule matched with `target`, the term of an argument or of the other side of an
      # equation: a variable that the term names first is the part of the target where it is, and the formulas hold
      # where the target has the shape of the term. A term is a variable, `s + [x]`, `[x] + s`, `n + 2`, a value of a
      # `data` with its fields, or a term of the variables before it.
      private def rule_pattern(node, target, reading, definition)
        location = node.location
        case node
        when AST::Spec::Variable
          unless reading.bound.key?(node.name)
            bound = value(target, reading.scope, {})
            unless bound
              return nil
            end
            return reading.with(
              scope: reading.scope.with(variables: reading.scope.variables.merge({ node.name => bound })), bound: reading.bound.merge({ node.name => true })
            )
          end
        when AST::Spec::Binary
          left = node.left
          right = node.right
          if node.operator == :+ && right.is_a?(AST::Spec::Sequence) && right.elements.size == 1
            size = rule_call(target, :size, [], location)
            last = AST::Spec::Binary.new(operator: :-, left: size, right: AST::Spec::Literal.new(value: 1, location: location), location: location)
            reading = rule_premise(AST::Spec::Comparison.new(operands: [size, AST::Spec::Literal.new(value: 0, location: location)], operators: [:>], location: location), reading, definition)
            reading &&= rule_pattern(left, rule_call(target, :first, [last], location), reading, definition)
            return reading && rule_pattern(right.elements.fetch(0), rule_call(target, :[], [last], location), reading, definition)
          end
          if [:+, :-].include?(node.operator) && right.is_a?(AST::Spec::Literal) && right.value.is_a?(Integer) && !rule_closed?(left, reading.bound)
            # `n + 2` is the argument, of the variable that is 2 less
            other = node.operator == :+ ? :- : :+
            return rule_pattern(left, AST::Spec::Binary.new(operator: other, left: target, right: right, location: location), reading, definition)
          end
          if node.operator == :+ && left.is_a?(AST::Spec::Sequence) && left.elements.size == 1
            size = rule_call(target, :size, [], location)
            rest = AST::Spec::Binary.new(operator: :-, left: size, right: AST::Spec::Literal.new(value: 1, location: location), location: location)
            reading = rule_premise(AST::Spec::Comparison.new(operands: [size, AST::Spec::Literal.new(value: 0, location: location)], operators: [:>], location: location), reading, definition)
            first = rule_call(target, :[], [AST::Spec::Literal.new(value: 0, location: location)], location)
            reading &&= rule_pattern(left.elements.fetch(0), first, reading, definition)
            return reading && rule_pattern(right, rule_call(target, :last, [rest], location), reading, definition)
          end
        when AST::Spec::Data
          created = @definitions.resolve(node.type, reading.scope.type_context)
          data_definition = created.is_a?(Types::ClassInstance) ? @definitions.class_definition(created.name) : nil
          if data_definition && data_definition.kind == :data && !rule_closed?(node, reading.bound)
            fields = data_fields(created.name)
            unless fields.size == node.arguments.size
              listed = fields.map { |field| "`#{field.name}`" }.join(", ")
              error("`#{node.type.path.join("::")}` has #{fields.size} #{fields.size == 1 ? "field" : "fields"}: #{listed}", location)
              return nil
            end
            reading = rule_premise(AST::Spec::Is.new(subject: target, type: node.type, location: location), reading, definition)
            fields.each_with_index do |field, index|
              reading &&= rule_pattern(node.arguments.fetch(index), rule_call(target, field.name, [], location), reading, definition)
            end
            return reading
          end
        end
        # A term of the variables before it, which the target is
        rule_premise(AST::Spec::Comparison.new(operands: [node, target], operators: [:"="], location: location), reading, definition)
      end

      # The first name of the node that is not a variable of the rule, `variables`, of a quantifier or `let` in it, or a
      # measure, or nil
      private def rule_free(node, variables, bound, definition)
        case node
        when AST::Spec::Variable
          if variables.key?(node.name) || bound.key?(node.name) || @definitions.resolve_measure(node.name, definition.scopes)
            return nil
          end
          node
        when AST::Spec::Quantifier, AST::Spec::Sum
          inner = bound.dup
          node.binders.each do |binder|
            found = rule_free(binder.domain, variables, inner, definition)
            if found
              return found
            end
            inner[binder.name] = true
          end
          rule_free(node.body, variables, inner, definition)
        when AST::Spec::Comprehension
          found = rule_free(node.binder.domain, variables, bound, definition)
          found || rule_free(node.body, variables, bound.merge({ node.binder.name => true }), definition)
        when AST::Spec::Let
          found = rule_free(node.value, variables, bound, definition)
          found || rule_free(node.body, variables, bound.merge({ node.name => true }), definition)
        when ::Data
          node.to_h.each_value do |value|
            parts = value.is_a?(::Array) ? value : [value]
            parts.each do |part|
              if part.is_a?(::Data) && !part.is_a?(Roupe::Location)
                found = rule_free(part, variables, bound, definition)
                if found
                  return found
                end
              end
            end
          end
          nil
        end
      end

      # Whether the term names only the variables before it
      private def rule_closed?(node, variables)
        names = {}
        MeasureCalls.variables(node, names)
        names.keys.all? { |name| variables.key?(name) }
      end

      private def rule_call(receiver, name, arguments, location)
        AST::Spec::Call.new(receiver: receiver, name: name, name_location: location, arguments: arguments, location: location)
      end

      # Reports the errors of a least predicate or function: of its rules, of the measures that it calls and that call
      # it, and of a function whose rules derive two values of the same arguments
      private def check_least(definition, variables)
        node = definition.node
        if least_function?(definition)
          declared = @definitions.resolve(node.return_type, TypeContext.new(scopes: definition.scopes, variables: []))
          unless @subtyping.subtype?(Types::Nil.new, declared)
            error("`#{node.name}` is nil of the arguments that its rules do not derive, so its type is one with nil, as `#{declared}?`", node.return_type.location)
            return
          end
        end
        measure_term(definition, variables, Locals.empty(@values))
        group = @measure_calls.group(definition)
        if group
          measures = group.reject { |member| member.node.rules }
          unless measures.empty?
            listed = measures.map { |member| "`#{member.node.name}`" }.join(", ")
            error("`#{node.name}` and #{listed} call each other: a least predicate or function and a measure do not call each other", node.name_location)
            return
          end
          @measure_calls.sites(definition, group).each do |site|
            if site.quantified
              error("`#{node.name}` reads `#{site.callee.node.name}` in a quantifier, a sum, or a comprehension, which is not supported yet", site.node.location)
            end
          end
          # The calls of the functions of the group are premises that they have values, wherever they are
          names = {}
          group.each { |member| names[member.name] = true unless least_function?(member) }
          node.rules.each do |rule|
            bound = MeasureCalls.rule_variables(rule)
            rule.conclusion.arguments.each { |argument| check_polarity(argument, definition, names, bound, :term) }
            check_polarity(rule.premises, definition, names, bound, :positive)
            check_polarity(rule.value, definition, names, bound, :term)
          end
        end
        if least_function?(definition)
          check_unique(definition, variables, group)
        end
      end

      # That two rules of a least function do not derive two values of the same arguments, of any values of the calls of
      # its group
      private def check_unique(definition, variables, group)
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        scope = SpecScope.new(variables: variables, receiver: nil, state: Locals.empty(@values), post: nil, result: nil, type_context: context, narrowed: {})
        found = least_rules(definition, scope)
        unless found
          return
        end
        labels = {}
        variables.each { |name, bound| labels[name.to_s] = bound.term }
        rules = definition.node.rules
        functions = group ? recursive_functions(group, scope.state) : nil
        found.each_with_index do |(derives, value), index|
          found.each_with_index do |(other_derives, other_value), other|
            unless index < other
              next
            end
            @ending = functions ? functions.values : []
            proved = prove([derives, other_derives], SMT.equality(value, other_value), labels)
            @ending = []
            line = rules.fetch(index).location.start_line
            report(proved, "this rule and the one on line #{line} can give `#{definition.node.name}` two values of the same arguments", rules.fetch(other).location, labels)
          end
        end
      end

      # Reports a call of a least predicate of the group, `names`, where it does not hold only: under `¬`, on the left
      # of `⇒`, in `⇔`, in a condition of `if`, and in a term. `place` is `:positive`, `:negative`, or `:term`, which
      # says where the node is.
      private def check_polarity(node, definition, names, bound, place)
        case node
        when AST::Spec::Unary
          check_polarity(node.operand, definition, names, bound, node.operator == :"¬" ? flip(place) : :term)
        when AST::Spec::Binary
          case node.operator
          when :"∧", :"∨"
            check_polarity(node.left, definition, names, bound, place)
            check_polarity(node.right, definition, names, bound, place)
          when :"⇒"
            check_polarity(node.left, definition, names, bound, flip(place))
            check_polarity(node.right, definition, names, bound, place)
          when :"⇔"
            check_polarity(node.left, definition, names, bound, :both)
            check_polarity(node.right, definition, names, bound, :both)
          else
            check_polarity(node.left, definition, names, bound, :term)
            check_polarity(node.right, definition, names, bound, :term)
          end
        when AST::Spec::If
          check_polarity(node.condition, definition, names, bound, :both)
          check_polarity(node.then_branch, definition, names, bound, place)
          check_polarity(node.else_branch, definition, names, bound, place)
        when AST::Spec::Quantifier
          inner = bound.dup
          node.binders.each do |binder|
            check_polarity(binder.domain, definition, names, inner, :term)
            inner[binder.name] = true
          end
          check_polarity(node.body, definition, names, inner, place)
        when AST::Spec::Sum
          inner = bound.dup
          node.binders.each do |binder|
            check_polarity(binder.domain, definition, names, inner, :term)
            inner[binder.name] = true
          end
          check_polarity(node.body, definition, names, inner, :term)
        when AST::Spec::Comprehension
          check_polarity(node.binder.domain, definition, names, bound, :term)
          inner = bound.dup
          inner[node.binder.name] = true
          check_polarity(node.body, definition, names, inner, :term)
        when AST::Spec::Let
          check_polarity(node.value, definition, names, bound, :term)
          inner = bound.dup
          inner[node.name] = true
          check_polarity(node.body, definition, names, inner, place)
        when AST::Spec::Comparison
          node.operands.each { |operand| check_polarity(operand, definition, names, bound, :term) }
        when AST::Spec::Is
          check_polarity(node.subject, definition, names, bound, :term)
        when AST::Spec::Range
          check_polarity(node.left, definition, names, bound, :term)
          check_polarity(node.right, definition, names, bound, :term)
        when AST::Spec::Call, AST::Spec::Variable
          receiver = node.is_a?(AST::Spec::Call) ? node.receiver : nil
          arguments = node.is_a?(AST::Spec::Call) ? node.arguments : []
          if receiver
            check_polarity(receiver, definition, names, bound, :term)
          end
          arguments.each { |argument| check_polarity(argument, definition, names, bound, :term) }
          callee = receiver.nil? && !bound.key?(node.name) ? @definitions.resolve_measure(node.name, definition.scopes) : nil
          if callee && names.key?(callee.name) && place != :positive
            placement =
              case place
              when :negative then "where it does not hold, as under `¬` or on the left of `⇒`"
              when :both then "in `⇔` or in the condition of `if`, where it holds and does not"
              else "in a term"
              end
            error("a rule of `#{definition.node.name}` reads `#{callee.node.name}` #{placement}: a rule derives what holds from what holds", node.location)
          end
        when AST::Spec::Post
          check_polarity(node.subject, definition, names, bound, :term)
        when AST::Spec::Sequence, AST::Spec::Set
          node.elements.each { |element| check_polarity(element, definition, names, bound, :term) }
        when AST::Spec::Map
          node.entries.each do |entry|
            check_polarity(entry.key, definition, names, bound, :term)
            check_polarity(entry.value, definition, names, bound, :term)
          end
        when AST::Spec::Data
          node.arguments.each { |argument| check_polarity(argument, definition, names, bound, :term) }
        end
      end

      private def flip(place)
        case place
        when :positive then :negative
        when :negative then :positive
        else place
        end
      end

      # --- Lemmas
      #
      # A lemma states what holds of its parameters where its preconditions hold, and its body proves it with `assert`
      # and `if`, which the program does not run. `assert φ by total_append(s, t)` proves the preconditions of the lemma
      # of the arguments, and proves `φ` with what it states of them: in a method, in the state where it is written, and
      # in a proof, where a call of a lemma that calls it, directly or through others, is the hypothesis of an
      # induction, whose `decreases` decreases.

      # A lemma whose proof is being checked, with the names of the lemmas of its group and the numbers of its
      # `decreases`, of which the calls of the group are smaller, or the `Derivation` of its `decreases`
      Proving = Data.define(:definition, :group, :numbers, :derivation) do
        def initialize(**fields)
          super(derivation: nil, **fields)
        end
      end

      # A derivation of a least predicate or function of a group of them, `decreases means(n, t)` of a lemma: the call
      # of a predicate or function, `predicate`, with the terms of its arguments, and the `height` of the derivation, an
      # `Int`, of the proof of the lemma
      Derivation = Data.define(:predicate, :arguments, :height)

      # What a lemma states of the arguments of a call: the arguments of parameters with refinements, with the facts
      # that they are of them, the `RequiresNode`s with their terms, the terms of its postconditions, and the numbers of
      # its `decreases`, or nil, or the `Derivation` of its `decreases`, without a height
      Stated = Data.define(:definition, :refined, :requires, :ensures, :numbers, :derivation) do
        def initialize(**fields)
          super(derivation: nil, **fields)
        end
      end

      # Reports the errors of a lemma and of its proof, whose statements are written in `scopes`. `group` is the names
      # of the lemmas that call each other with it in their proofs, in the order they are declared, or nil of a lemma
      # that does not call itself.
      def check_lemma(definition, scopes, group)
        node = definition.node
        name = node.name
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        variables = {}
        node.parameters.each do |parameter|
          if variables.key?(parameter.name)
            error("the parameter `#{parameter.name}` is already declared", parameter.location)
          end
          ty = parameter.type
          unless ty
            error("the parameter `#{parameter.name}` of `#{name}` has no type", parameter.location)
            return
          end
          declared = @definitions.resolve(ty, context)
          variables[parameter.name] = Bound.new(term: fresh(parameter.name.to_s, declared), type: declared)
        end
        scope = SpecScope.new(variables: variables, receiver: nil, state: Locals.empty(@values), post: nil, result: nil, type_context: context, narrowed: {})
        labels = {}
        variables.each { |variable, bound| labels[variable.to_s] = bound.term }
        facts = []
        postconditions = []
        node.contract.each do |clause|
          case clause
          when AST::RequiresNode
            term = formula(clause.formula, scope, labels)
            if term
              facts << term
            end
          when AST::EnsuresNode
            term = formula(clause.formula, scope, labels)
            if term
              postconditions << [clause, term]
            end
          end
        end
        proving = lemma_proving(definition, scope, facts, labels, group)
        derivation = proving && proving.derivation
        if derivation
          functions = prefix_functions(@measure_calls.group(derivation.predicate), scope.state)
          if functions
            facts << derivation_fact(functions, derivation.predicate, SMT.integer(derivation.height), derivation.arguments)
          end
        end
        proved = proof(node.body || [], scope.with(type_context: TypeContext.new(scopes: scopes, variables: [])), facts, labels, proving)
        # The errors are of the proof, which is where the lemma is written with its body
        postconditions.each do |clause, term|
          message = "the proof of `#{name}` does not show `#{clause.formula.location.text.gsub(/\s+/, " ")}`"
          report(prove(proved, term, labels), message, node.name_location, labels)
        end
      end

      # The lemma as its proof is checked, with the numbers of its `decreases` where it calls itself, or the derivation
      # that the facts, its preconditions, show
      private def lemma_proving(definition, scope, facts, labels, group)
        node = definition.node
        clauses = node.contract.select { |clause| clause.is_a?(AST::DecreasesNode) }
        if clauses.size > 1
          error("a lemma has one `decreases`", clauses.fetch(1).location)
        end
        decreasing = clauses[0]
        unless group
          if decreasing
            error("`#{node.name}` does not call itself, and has no `decreases`", decreasing.location)
          end
          return nil
        end
        unless decreasing
          others = group.reject { |member| member == definition.name }.map { |member| "`#{member.fetch(-1)}`" }
          through = others.empty? ? "" : " through #{others.join(", ")}"
          error("`#{node.name}` calls itself#{through}: write `decreases` with the integers that its calls make smaller", node.name_location)
          return Proving.new(definition: definition, group: group, numbers: nil)
        end
        least_predicate = derivation_predicate(decreasing, definition)
        unless least_predicate
          numbers = integer_terms(decreasing.terms, scope, "a lemma")
          return Proving.new(definition: definition, group: group, numbers: numbers)
        end
        call = decreasing.terms.fetch(0)
        unless @measure_calls.group(least_predicate)
          error("`#{least_predicate.node.name}` does not call itself, so a lemma does not decrease its derivations: write `decreases` with integers", call.location)
          return Proving.new(definition: definition, group: group, numbers: nil)
        end
        arguments = derivation_arguments(least_predicate, call, scope, labels)
        function = least_function?(least_predicate)
        holds = nil
        if arguments
          bound = function ? value(call, scope, labels) : nil
          holds = function ? bound && SMT.negation(SMT.equality(bound.term, nil_value)) : formula(call, scope, labels)
        end
        unless holds
          return Proving.new(definition: definition, group: group, numbers: nil)
        end
        text = call.location.text.gsub(/\s+/, " ")
        shown = function ? "that `#{text}` has a value" : "`#{text}`"
        report(prove(facts, holds, labels), "the preconditions of `#{node.name}` do not show #{shown}, whose derivation `decreases` is", call.location, labels)
        height = SMT.number_of(fresh("height", Types::ClassInstance.new(name: [:Integer], arguments: [])))
        Proving.new(definition: definition, group: group, numbers: nil, derivation: Derivation.new(predicate: least_predicate, arguments: arguments, height: height))
      end

      # The least predicate of `decreases means(n, t)` of a lemma, whose derivations the lemma is proved by induction
      # on, or nil of the integers of `decreases`
      private def derivation_predicate(decreasing, definition)
        terms = decreasing.terms
        call = terms[0]
        unless terms.size == 1 && call.is_a?(AST::Spec::Call) && call.receiver.nil?
          return nil
        end
        least_predicate = @definitions.resolve_measure(call.name, definition.scopes)
        least_predicate && least_predicate.node.rules ? least_predicate : nil
      end

      # The terms of the arguments of the call of a least predicate
      private def derivation_arguments(least_predicate, call, scope, labels)
        parameters = least_predicate.node.parameters
        unless parameters.size == call.arguments.size
          return nil
        end
        call.arguments.map do |argument|
          bound = value(argument, scope, labels)
          unless bound
            return nil
          end
          bound.term
        end
      end

      # The functions of the derivations of the least predicates of a group in the state, `means#` of a height and the
      # arguments, by the names of the predicates: what the rules derive in that many steps, which implies what the
      # predicate is of the arguments, and what they derive in more. The derivations of a height are of the rules with
      # the derivations of the height before it, so a lemma proved by induction on them calls itself with what holds
      # at that height.
      private def prefix_functions(group, state)
        base = recursive_functions(group, state)
        unless base
          return nil
        end
        @recursing << Recursing.new(group: group, state: state)
        templates = group.map { |member| recursive_template(member, state) }
        @recursing.pop
        if templates.any? { |template| template.nil? }
          return nil
        end
        height = SMT.name("?r.k")
        smaller = SMT.integer(SMT.apply("-", [SMT.number_of(height), SMT.number(1)]))
        prefixed = templates.map do |template|
          derived = prefix_calls(template.body, group, smaller)
          positive = SMT.apply(">", [SMT.number_of(height), SMT.number(0)])
          # A function has no value of the derivations of the height 0
          body = template.sort == "Bool" ? SMT.conjunction([positive, derived]) : SMT.condition(positive, derived, nil_value)
          Recursions::Template.new(
            measure: prefix_name(template.measure), parameters: ["?r.k"] + template.parameters, body: body,
            sort: template.sort, type: template.type, decreases: [SMT.number_of(height)], link: base.fetch(template.measure)
          )
        end
        found = @recursions.define(prefixed)
        names = {}
        group.each { |member| names[member.name] = found.fetch(prefix_name(member.name)) }
        names
      end

      # That the least predicate has a derivation of the height of the arguments, or that the least function has a value
      # of one
      private def derivation_fact(functions, least_predicate, height, arguments)
        call = SMT.apply(functions.fetch(least_predicate.name), [height] + arguments)
        least_function?(least_predicate) ? SMT.negation(SMT.equality(call, nil_value)) : call
      end

      private def prefix_name(path)
        path[0...-1] + [:"#{path.last}#"]
      end

      # The term with the calls of the predicates of the group, which are their placeholders, made calls of their
      # derivations of the height
      private def prefix_calls(subject, group, height)
        case subject
        when SMT::Apply
          arguments = subject.arguments.map { |argument| prefix_calls(argument, group, height) }
          member = group.find { |candidate| Recursions.placeholder(candidate.name) == subject.function }
          member ? SMT.apply(Recursions.placeholder(prefix_name(member.name)), [height] + arguments) : SMT.apply(subject.function, arguments)
        when SMT::Quantifier
          subject.with(
            low: subject.low && prefix_calls(subject.low, group, height), high: subject.high && prefix_calls(subject.high, group, height),
            set: subject.set && prefix_calls(subject.set, group, height), body: prefix_calls(subject.body, group, height)
          )
        when SMT::Sum
          subject.with(sequence: prefix_calls(subject.sequence, group, height), body: prefix_calls(subject.body, group, height))
        else
          subject
        end
      end

      # The facts after the statements of a proof, which are proved from the facts before them. A name of `let` is its
      # term in the statements after it, so the facts are written with the term, and hold after its case of `if` too.
      private def proof(statements, scope, facts, labels, proving)
        statements.each do |statement|
          case statement
          when AST::AssertNode
            term = assertion(statement, facts, scope, labels, proving)
            if term
              facts += [term]
            end
          when AST::ProofLetNode
            name = statement.name
            if scope.variables.key?(name)
              error("`#{name}` is already a parameter or a name of the proof", statement.name_location)
            end
            bound = value(statement.value, scope, labels)
            unless bound
              # The statements after it, which can read the name, are not checked
              return facts
            end
            scope = scope.with(variables: scope.variables.merge({ name => bound }))
          when AST::ProofIfNode
            condition = formula(statement.condition, scope, labels)
            unless condition
              next
            end
            negation = SMT.negation(condition)
            # The branches have the types that the condition narrows, as the right of `⇒` does
            then_scope = narrow(statement.condition, true, scope, labels)
            else_scope = narrow(statement.condition, false, scope, labels)
            then_facts = proof(statement.then_body, then_scope, facts + [condition], labels, proving).drop(facts.size + 1)
            else_facts = proof(statement.else_body, else_scope, facts + [negation], labels, proving).drop(facts.size + 1)
            facts += [SMT.disjunction([SMT.conjunction([condition] + then_facts), SMT.conjunction([negation] + else_facts)])]
          else
            error("the proof of a lemma is written with `assert`, `let`, and `if`", statement.location)
          end
        end
        facts
      end

      # The term of `assert φ`, which is proved from the facts where it is written, and which holds after it, or nil
      # where it is not proved: an error is reported, and the statements after it do not know it, so that each of them
      # is proved on its own. Of `assert φ by L(a, b)`, it is proved with what the lemma states of the arguments too,
      # which `by_lemma` gives: the statement is how the lemma is used, and the facts after it have `φ` and not the rest.
      def assertion(node, facts, scope, labels, proving)
        term = formula(node.formula, scope, labels)
        lemma_definition = node.lemma
        given = lemma_definition ? by_lemma(lemma_definition, node.location, facts, scope, labels, proving) : []
        unless term && given
          return nil
        end
        text = "cannot prove `#{node.formula.location.text.gsub(/\s+/, " ")}`"
        message = lemma_definition ? "#{text} by `#{lemma_definition.location.text.gsub(/\s+/, " ")}`" : text
        answer = prove(facts + given, term, labels)
        report(answer, message, node.location, labels)
        answer.status == :unsat ? term : nil
      end

      # `by L(a, b)` of an `assert` at `location`, with the facts where it is written: the preconditions of the lemma
      # of the arguments are proved, and what it states of them is given, or nil after an error. In the proof of a lemma
      # of its group, `proving`, its `decreases` decreases.
      private def by_lemma(call, location, facts, scope, labels, proving)
        stated = lemma_call(call, scope, labels)
        unless stated
          return nil
        end
        name = stated.definition.node.name
        stated.refined.each do |argument, declared, term|
          text = argument.location.text.gsub(/\s+/, " ")
          report(prove(facts, term, labels), "`#{text}` may not be `#{declared}`", argument.location, labels)
        end
        stated.requires.each do |clause, term|
          message = "the precondition `#{clause.formula.location.text.gsub(/\s+/, " ")}` of `#{name}` does not hold"
          report(prove(facts, term, labels), message, location, labels)
        end
        if proving && proving.group.include?(stated.definition.name) && (proving.derivation || stated.derivation)
          smaller_derivation(proving, stated, call, location, facts, scope, labels)
        elsif proving && proving.group.include?(stated.definition.name)
          caller = proving.numbers
          called = stated.numbers
          if caller && called && caller.size == called.size
            terms = proving.definition.node.contract.find { |clause| clause.is_a?(AST::DecreasesNode) }.terms.map { |term| term.location.text }
            message = "`decreases #{terms.join(", ")}` of `#{proving.definition.node.name}` does not decrease at `by #{call.location.text}`"
            report(prove(facts, smaller(called, caller), labels), message, location, labels)
          elsif caller && called
            error("the lemmas that call each other have as many terms in `decreases`", location)
          end
        end
        stated.ensures
      end

      # That a call of a lemma of the group of the proof, which decreases a derivation, is of a derivation of the same
      # least predicates that is one step lower: of a height smaller than that of the proof
      private def smaller_derivation(proving, stated, call, location, facts, scope, labels)
        caller = proving.derivation
        called = stated.derivation
        group = caller && called && @measure_calls.group(caller.predicate)
        unless group && group.any? { |member| member.name == called.predicate.name }
          error("the lemmas that call each other decrease the derivations of the least predicates that call each other, or integers", location)
          return
        end
        functions = prefix_functions(group, scope.state)
        unless functions
          return
        end
        lower = SMT.integer(SMT.apply("-", [caller.height, SMT.number(1)]))
        goal = derivation_fact(functions, called.predicate, lower, called.arguments)
        terms = proving.definition.node.contract.find { |clause| clause.is_a?(AST::DecreasesNode) }.terms.map { |term| term.location.text }
        message = "`decreases #{terms.join(", ")}` of `#{proving.definition.node.name}` does not decrease at `by #{call.location.text}`"
        report(prove(facts, goal, labels), message, location, labels)
      end

      # What the lemma of a call states of its arguments, in the state of the scope
      def lemma_call(call, scope, labels)
        definition = @definitions.resolve_lemma(call.name, scope.type_context.scopes)
        unless definition
          error("`#{call.name}` is not a lemma", call.name_location)
          return nil
        end
        node = definition.node
        name = node.name
        parameters = node.parameters
        arguments = call.arguments
        unless parameters.size == arguments.size
          error("`#{name}` takes #{parameters.size} #{parameters.size == 1 ? "argument" : "arguments"}", call.location)
          return nil
        end
        context = TypeContext.new(scopes: definition.scopes, variables: [])
        variables = {}
        # A refinement of a parameter is proved of the argument from the facts, as a precondition is
        refined = []
        parameters.each_with_index do |parameter, index|
          ty = parameter.type
          argument = arguments.fetch(index)
          bound = value(argument, scope, labels)
          unless ty && bound
            return nil
          end
          declared = @definitions.resolve(ty, context)
          unless given?(bound, declared)
            unless @subtyping.subtype?(bound.type, Types.union(plain_members(declared)))
              error("`#{argument.location.text}` is `#{bound.type}`, and `#{parameter.name}` of `#{name}` is `#{declared}`", argument.location)
              return nil
            end
            refined << [argument, declared, type_fact(bound.term, declared)]
          end
          variables[parameter.name] = Bound.new(term: bound.term, type: declared)
        end
        called = SpecScope.new(variables: variables, receiver: nil, state: scope.state, post: nil, result: nil, type_context: context, narrowed: {})
        preconditions = []
        postconditions = []
        numbers = nil
        derivation = nil
        node.contract.each do |clause|
          case clause
          when AST::RequiresNode, AST::EnsuresNode
            term = formula(clause.formula, called, {})
            unless term
              return nil
            end
            if clause.is_a?(AST::RequiresNode)
              preconditions << [clause, term]
            else
              postconditions << term
            end
          when AST::DecreasesNode
            least_predicate = derivation_predicate(clause, definition)
            if least_predicate
              # A predicate that does not call itself has no derivations of heights, which the proof of the lemma reports
              arguments = @measure_calls.group(least_predicate) && derivation_arguments(least_predicate, clause.terms.fetch(0), called, {})
              derivation ||= arguments && Derivation.new(predicate: least_predicate, arguments: arguments, height: nil)
            else
              numbers ||= integer_terms(clause.terms, called, "a lemma")
            end
          end
        end
        Stated.new(definition: definition, refined: refined, requires: preconditions, ensures: postconditions, numbers: numbers, derivation: derivation)
      end

      # --- Methods with formulas
      #
      # `pure def balance → Integer ≜ signed_sum(entries)` returns what its formula is, and a call of it in a formula,
      # `account.balance`, is the formula with the object for `self` and the arguments for the parameters, in the
      # state of the call. Such a method is not overridden, and does not call itself.

      # The method of the objects of the type that has a formula, with the class that declares it as the type has it
      def defined_method(subject, name)
        receiver_type =
          case subject
          when Types::Refinement
            return defined_method(subject.base, name)
          when Types::Alias
            return defined_method(@definitions.expand(subject), name)
          else
            subject
          end
        unless receiver_type.is_a?(Types::ClassInstance)
          return nil
        end
        @subtyping.ancestors(receiver_type).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          method = definition ? definition.methods[name] : nil
          if definition && method
            node = method.node
            return node && node.formula && node.body ? Defined.new(method: method, ancestor: ancestor, definition: definition) : nil
          end
        end
        nil
      end

      # `result = t` of a method whose formula is `t`, and `result ⇔ φ` of one of `bool`: what its contract says of
      # its result. It is nil for a method without a formula.
      def result_formula(node, return_type)
        term = node.formula
        unless term && !return_type.is_a?(Types::Void)
          return nil
        end
        result_node = AST::Spec::Result.new(location: term.location)
        if @subtyping.subtype?(return_type, Types::Bool.new)
          AST::Spec::Binary.new(operator: :"⇔", left: result_node, right: term, location: term.location)
        elsif array_elements(return_type)
          # The formula of a method that returns an `Array` is the sequence of the elements of the array
          elements = AST::Spec::Call.new(receiver: result_node, name: :elements, name_location: term.location, arguments: [], location: term.location)
          AST::Spec::Comparison.new(operands: [elements, term], operators: [:"="], location: term.location)
        else
          AST::Spec::Comparison.new(operands: [result_node, term], operators: [:"="], location: term.location)
        end
      end

      # The type of the elements of an `Array`, whose method with a formula says the sequence of them, or nil
      private def array_elements(subject)
        found = members(subject)
        member = found[0]
        if found.size == 1 && member.is_a?(Types::ClassInstance) && member.name == [:Array]
          return member.arguments[0] || Types::Unknown.new
        end
        nil
      end

      # The type that the formula of a method is of: the type that the method returns, and for an `Array` the sequence of
      # its elements
      private def formula_type(return_type)
        elements = array_elements(return_type)
        elements ? sequence_type(elements) : return_type
      end

      # Reports the errors of the formula of a method, with the names at its entry: it is a value of the type that the
      # method returns, and it does not call the method
      def check_method_formula(method, scope, return_type)
        node = method.node
        term = node ? node.formula : nil
        unless node && term
          return
        end
        @defining << [method.owner, method.name]
        if return_type.is_a?(Types::Void)
          error("`#{node.name}` returns nothing, and a method with a formula returns what it is", term.location)
        elsif @subtyping.subtype?(return_type, Types::Bool.new)
          formula(term, scope, {})
        else
          bound = value(term, scope, {})
          if bound && !@subtyping.subtype?(bound.type, formula_type(return_type))
            error("`#{node.name}` returns `#{return_type}`, and its formula is `#{bound.type}`#{sequence_hint(return_type)}", term.location)
          end
        end
        @defining.pop
      end

      # `account.balance` and `cart.price(item)`: the formula of the method, of the object and the arguments
      private def method_value(defined, object, arguments, node, scope, labels)
        method = defined.method
        declaration = method.node
        term = declaration ? declaration.formula : nil
        type_context = method.type_context
        unless declaration && term && type_context
          return nil
        end
        name = method.name
        environment = @definitions.environment
        if environment.implementation_source?(term.location.source) && !environment.implementation_source?(node.location.source)
          error("`#{name}` is internal to the implementation, and a specification cannot name it", node.location)
          return nil
        end
        written = declaration.parameters
        names = written ? written.requireds.filter_map { |parameter| parameter.is_a?(AST::RequiredParameterNode) ? parameter.name : nil } : []
        declared = method.overloads.fetch(0)
        simple = written.nil? || (
          names.size == written.requireds.size && written.optionals.empty? && written.rest.nil? && written.keywords.empty? &&
          written.keyword_rest.nil? && written.block.nil?
        )
        unless simple && declared.type_parameters.empty?
          error("`#{name}` takes what a formula does not give yet: a default value, a keyword, a rest, a block, or a type parameter", node.location)
          return nil
        end
        unless names.size == arguments.size
          error("`#{name}` takes #{names.size} #{names.size == 1 ? "argument" : "arguments"}", node.location)
          return nil
        end
        mapping = @subtyping.mapping(defined.definition.type_parameters, defined.ancestor.arguments)
        variables = {}
        names.each_with_index do |parameter, index|
          argument = arguments.fetch(index)
          bound = value(argument, scope, labels)
          unless bound
            return nil
          end
          expected = Types.substitute(declared.parameters.requireds.fetch(index), mapping)
          unless given?(bound, expected)
            error("`#{argument.location.text}` is `#{bound.type}`, and `#{parameter}` of `#{name}` is `#{expected}`", argument.location)
            return nil
          end
          variables[parameter] = Bound.new(term: bound.term, type: expected)
        end
        key = [method.owner, name]
        if @defining.include?(key)
          error("the formula of `#{name}` calls `#{name}`, which is not supported yet", node.location)
          return nil
        end
        return_type = Types.substitute(declared.return_type, mapping)
        inner = SpecScope.new(variables: variables, receiver: object, state: scope.state, post: nil, result: nil, type_context: type_context, narrowed: {})
        # The program has the method, so a call of it is not of the specifications only, whatever its formula reads
        ghost_reads = @ghost_reads
        @defining << key
        found =
          if @subtyping.subtype?(return_type, Types::Bool.new)
            condition = formula(term, inner, {})
            condition ? Bound.new(term: SMT.condition(condition, true_value, false_value), type: return_type) : nil
          else
            bound = value(term, inner, {})
            if bound && !@subtyping.subtype?(bound.type, formula_type(return_type))
              error("`#{name}` returns `#{return_type}`, and its formula is `#{bound.type}`#{sequence_hint(return_type)}", term.location)
              bound = nil
            end
            bound ? bound.with(type: formula_type(return_type)) : nil
          end
        @defining.pop
        @ghost_reads = ghost_reads
        # The call of a method that returns an `Array` is the sequence of its elements, which the program does not have
        if array_elements(return_type)
          @ghost_reads += 1
        end
        found
      end

      # What the formula of a method that returns an `Array` is, for the error of one that is not
      private def sequence_hint(return_type)
        elements = array_elements(return_type)
        elements ? ": the formula of a method that returns an `Array` is the sequence of its elements, `#{sequence_type(elements)}`" : ""
      end

      # --- Values of `data`
      #
      # `Entry(:deposit, amount)` is the value of the `data` with the fields, in the order of its declaration. Z3 reads
      # it as a function of the fields, `data.Entry`, and a query that has one says what the fields of its value are,
      # and that each value of `Entry` in it is the function of its fields: two values with the same fields are equal.

      # The fields of the `data`, in the order of its declaration
      private def data_fields(path)
        definition = @definitions.class_definition(path)
        unless definition
          return []
        end
        definition.fields.map do |field|
          family = "#{path.join("::")}.#{field.name}"
          @values.declare_family(Family.new(name: family, type: field.type, mutable: false))
          DataField.new(name: field.name, family: family, type: field.type, visibility: field.visibility)
        end
      end

      private def data_value(node, scope, labels)
        written = node.type
        name = written.path.join("::")
        created = @definitions.resolve(written, scope.type_context)
        if created.is_a?(Types::Invalid)
          return nil
        end
        definition = created.is_a?(Types::ClassInstance) ? @definitions.class_definition(created.name) : nil
        unless created.is_a?(Types::ClassInstance) && definition && definition.kind == :data
          error("`#{name}` is not a `data`, and a formula writes only a value of a `data` with its fields", written.location)
          return nil
        end
        path = created.name
        unless definition.type_parameters.size == created.arguments.size
          count = definition.type_parameters.size
          error("`#{name}` takes #{count} type #{count == 1 ? "argument" : "arguments"}", written.location)
          return nil
        end
        mapping = @subtyping.mapping(definition.type_parameters, created.arguments)
        definition.type_parameters.each_with_index do |parameter, index|
          bound = parameter.upper_bound
          argument = created.arguments.fetch(index)
          expected = bound ? Types.substitute(bound, mapping) : nil
          if expected && !@subtyping.subtype?(argument, expected)
            error("the type parameter `#{parameter.name}` of `#{name}` is `#{argument}`, which is not `#{expected}`", written.location)
            return nil
          end
        end
        # The methods of the `data`, of its values and of the class, read its private fields and write its values
        inside = scope.type_context.scopes.fetch(0).namespace == path
        if definition.private_new && !inside
          error("`#{name}` has `private new`, and its values are written only in its methods", written.location)
          return nil
        end
        fields = data_fields(path)
        unless fields.size == node.arguments.size
          listed = fields.map { |field| "`#{field.name}`" }.join(", ")
          error("`#{name}` has #{fields.size} #{fields.size == 1 ? "field" : "fields"}: #{listed}", node.location)
          return nil
        end
        @ghost_reads += 1
        terms = []
        fields.each_with_index do |field, index|
          argument = node.arguments.fetch(index)
          unless field.visibility == :public || inside
            error("the field `#{field.name}` of `#{name}` is #{field.visibility}", argument.location)
            return nil
          end
          bound = value(argument, scope, labels)
          unless bound
            return nil
          end
          expected = Types.substitute(field.type, mapping)
          unless given?(bound, expected)
            error("`#{argument.location.text}` is `#{bound.type}`, and the field `#{field.name}` of `#{name}` is `#{expected}`", argument.location)
            return nil
          end
          terms << bound.term
        end
        Bound.new(term: SMT.apply("data.#{path.join("::")}", terms), type: created)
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
        query(facts + [SMT.negation(goal)], labels.values.uniq)
      end

      # Whether the fact can hold with the facts: it can unless Z3 shows that it cannot
      def possible?(facts, fact)
        query(facts + [fact], []).status != :unsat
      end

      # What a formula reads where a method began of an object that is not known to have been there then, or to be
      # created by the method: the texts of `labels` with the terms of the fields that they read so, the shortest first
      def unknown_reads(labels)
        found = []
        labels.each do |label, term|
          read = unknown_read(term)
          if read
            found << [label, read]
          end
        end
        found.sort_by { |label, _| label.size }
      end

      private def unknown_read(term)
        unless term.is_a?(SMT::Apply)
          return nil
        end
        term.arguments.each do |argument|
          inner = unknown_read(argument)
          if inner
            return inner
          end
        end
        @values.old_version?(term.function) ? term : nil
      end

      # Reports `message` unless the answer shows that the goal holds, with the values that break it
      def report(answer, message, location, labels)
        case answer.status
        when :unsat
          nil
        when :sat
          shown = counterexample(answer, labels)
          error(shown.empty? ? message : "#{message}#{VALUES_MARK}#{shown}", location)
        when :unknown
          error("#{message}: Z3 cannot decide it", location)
        when :rejected
          # The query is wrong, and the others can be right: each of them is reported
          error("#{message}: Z3 does not accept the query: #{answer.message || ""}", location)
        else
          # Z3 does not run for any proof. The error is kept apart, as the errors of a check that is tried are taken
          # back.
          unless @unavailable
            @unavailable = Diagnostic.new(message: "cannot check the contracts: #{answer.message || "Z3 fails"}", location: location)
          end
        end
      end

      # `@x = nil, y = :paid, n = -1, memo.text = "rent"`: the values that are constants, integers, or texts
      private def counterexample(answer, labels)
        # The values of the constants are by their names
        constants = answer.values.keys.select { |name| constant?(name) }
        shown = []
        labels.each do |label, term|
          declared_model = answer.values[term.to_s]
          constant = constants.find { |candidate| answer.values[candidate] == declared_model }
          number = answer.values[SMT.apply("int.of", [term]).to_s]
          characters = answer.values[SMT.text_of(term).to_s]
          written = characters && answer.values[instance_of([:text], term).to_s] == "true" ? written_text(characters) : nil
          if declared_model && constant
            shown << "#{label} = #{constant_text(constant)}"
          elsif number && answer.values[instance_of([:Integer], term).to_s] == "true"
            shown << "#{label} = #{number.start_with?("(- ") ? "-#{number.delete_prefix("(- ").delete_suffix(")")}" : number}"
          elsif written
            shown << "#{label} = #{written}"
          end
        end
        shown.uniq.join(", ")
      end

      # The characters that Z3 writes as `"a""b\u{e9}"`, as Ruby writes them, or nil of what is not written so
      private def written_text(characters)
        unless characters.size >= 2 && characters.start_with?("\"") && characters.end_with?("\"")
          return nil
        end
        inner = characters.delete_prefix("\"").delete_suffix("\"")
        read = inner.gsub("\"\"", "\"").gsub(/\\u\{[0-9a-fA-F]+\}/) do |escape|
          [escape.delete_prefix("\\u{").delete_suffix("}").to_i(16)].pack("U")
        end
        read.inspect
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
        when "v.nil" then Types::Nil.new
        when "v.true" then Types::Literal.new(value: true)
        when "v.false" then Types::Literal.new(value: false)
        else Types::Literal.new(value: constant.delete_prefix("v.:").to_sym)
        end
      end

      # The assertions with the facts of the versions of the fields for the objects in them, the declarations of the
      # names, the facts of their types, and the facts of the classes
      private def query(given, wanted)
        # The quantifiers are written for the indexes of the query, and their elements are of the types of the ones
        # they are written for
        quantifiers = Quantifiers.new(@values)
        # The sums are functions of their sequences, with what they are of the sequences of the query, and the values
        # shown are of the functions
        sums = Sums.new
        # The measures that call themselves are functions, with what they are of the calls of the query, except those
        # of a group whose calls are proved to end
        recursion = @recursions.expand(given, @ending)
        stated = recursion.assertions
        # The comprehensions are functions of their sequences, with what they are of the sequences of the query, which
        # is written with quantifiers
        described = @maps.describe(stated)
        described.elements.each { |element, element_type| @elements[element] = element_type }
        # What a quantifier writes for an element has what the measures that call themselves are of its calls too
        unfolding = Recursions::Unfolding.new(@recursions, @ending, recursion.defined, recursion.origins)
        assertions = sums.expand(quantifiers.expand(stated + described.facts + same_sequences(@maps.equalities(stated)), unfolding))
        shown = wanted.map { |term| sums.replace(term) }
        (recursion.origins + described.origins + quantifiers.origins + sums.origins).each do |written, original|
          element_type = @elements[original]
          if element_type
            @elements[written] = element_type
          end
        end
        objects = {}
        named = {}
        assertions.each do |assertion|
          collect_objects(assertion, objects)
          SMT.names(assertion, named)
        end
        # The values shown are of the values that the query names: a lemma shows its parameters, which a goal of it can
        # leave out
        kept = wanted.each_index.select do |index|
          used = {}
          SMT.names(shown.fetch(index), used)
          used.keys.all? { |name| named.key?(name) || @values.type_of(name).nil? }
        end
        wanted = kept.map { |index| wanted.fetch(index) }
        shown = kept.map { |index| shown.fetch(index) }
        # Whether the facts are of `initialize`, which is making its `self`
        making = named.keys.any? { |name| @values.initializing?(name) }
        applied = {}
        assertions.each { |assertion| SMT.functions(assertion, applied) }
        # What a field was where the method began is said only of a field that is read so
        read = assertions.reject { |assertion| unread?(assertion, applied) }
        known = known_objects(read, named.keys, making)
        terms = {}.compare_by_identity
        expanded_assertions = read.map { |assertion| expand(assertion, objects, known, making, terms) }
        state_applications = []
        expanded_assertions.each { |assertion| collect_applications(assertion, state_applications) }
        expanded = expanded_assertions + observer_facts(state_applications.uniq)
        expanded += data_facts(expanded)
        found = {}
        applications = []
        observations = []
        expanded.each do |assertion|
          SMT.names(assertion, found)
          collect_applications(assertion, applications)
          collect_observations(assertion, observations)
        end
        variables = found.keys.select { |name| !@values.type_of(name).nil? }
        type_facts = variables.filter_map do |name|
          declared = @values.type_of(name)
          declared ? type_fact(SMT.name(name), declared) : nil
        end
        applications.uniq.each do |application|
          version = application.is_a?(SMT::Apply) ? @values.version(application.function) : nil
          if version
            type_facts << type_fact(application, version.type)
          end
        end
        # The values of the measures that call themselves are of their types
        recursive = []
        expanded.each { |assertion| collect_recursive(assertion, recursive) }
        recursive.uniq.each do |application|
          function = @recursions.function(application.function)
          if function && function.sort == "Value"
            type_facts << type_fact(application, function.type)
            applications << application
          end
        end
        observations.uniq.each do |observation|
          observed_type = observation.is_a?(SMT::Apply) ? @values.observer(observation.function) : nil
          if observed_type
            type_facts << type_fact(observation, observed_type)
          end
          applications << observation
        end
        # An element of a sequence is of the type of its elements, when its index is within the size
        elements = []
        expanded.each { |assertion| collect_elements(assertion, elements) }
        elements.uniq.each do |element|
          element_type = @elements[element.to_s]
          sequence = element.arguments[0]
          index = element.arguments[1]
          if element_type && sequence && index
            within = SMT.conjunction([SMT.apply("<=", [SMT.number(0), index]), SMT.apply("<", [index, SMT.apply("seq.len", [sequence])])])
            type_facts << SMT.implication(within, type_fact(element, element_type))
          end
          applications << element
        end
        # A value of a map is nil, or of the type of its values
        looked_up = []
        expanded.each { |assertion| collect_map_values(assertion, looked_up) }
        looked_up.uniq.each do |looked|
          value_type = @map_values[looked.to_s]
          if value_type
            type_facts << SMT.implication(SMT.negation(SMT.equality(looked, nil_value)), type_fact(looked, value_type))
          end
          applications << looked
        end
        # A member of a set is of the type of its members
        selected = []
        expanded.each { |assertion| collect_members(assertion, selected) }
        selected.uniq.each do |selection|
          member_type = @set_members[selection.arguments.fetch(0).to_s]
          member = selection.arguments.fetch(1)
          if member_type
            type_facts << SMT.implication(selection, type_fact(member, member_type))
            applications << member
          end
        end
        integers = []
        sequences = []
        texts = []
        maps = []
        sets = []
        used = {}
        (expanded + type_facts).each do |assertion|
          collect_integers(assertion, integers)
          collect_sequences(assertion, sequences)
          collect_texts(assertion, texts)
          collect_maps(assertion, maps)
          collect_sets(assertion, sets)
          SMT.functions(assertion, used)
        end
        # The values shown are asked for their numbers and their characters
        shown.each do |term|
          collect_integers(term, integers)
          collect_texts(term, texts)
        end
        numbered = !integers.empty? || used.key?("int.of")
        sequenced = !sequences.empty? || used.key?("seq.of")
        written = !texts.empty? || used.key?("text.of")
        mapped = !maps.empty? || used.key?("map.of")
        setted = !sets.empty? || used.key?("set.of")
        all = expanded + type_facts + (numbered ? integer_facts(integers.uniq, variables, applications.uniq) : []) +
          (sequenced ? sequence_facts(sequences.uniq, variables, applications.uniq) : []) +
          (written ? text_facts(texts.uniq, variables, applications.uniq) : []) +
          (mapped ? map_facts(maps.uniq, variables, applications.uniq) : []) +
          (setted ? set_facts(sets.uniq, variables, applications.uniq) : []) + created_facts(variables, applications.uniq) +
          owned_facts(applications.uniq)
        all += rank_facts(all)
        names = {}
        functions = {}
        all.each do |assertion|
          SMT.names(assertion, names)
          SMT.functions(assertion, functions)
        end
        constants = (["v.nil", "v.true", "v.false"] + names.keys.select { |name| name.start_with?("v.:") }).uniq
        predicates = functions.keys.select { |name| name.start_with?("is ") }
        paths = predicates.map { |name| name.delete_prefix("is ").split("::").map { |part| part.to_sym } }
        intervals = class_intervals(paths)
        versions = functions.keys.select { |name| !@values.version(name).nil? || !@values.observer(name).nil? }
        commands = ["(declare-sort Value 0)"]
        constants.each { |name| commands << "(declare-const #{SMT.quote(name)} Value)" }
        commands << "(assert (distinct #{constants.map { |name| SMT.quote(name) }.join(" ")}))"
        commands << "(declare-fun class.of (Value) Int)"
        predicates.each do |name|
          unless intervals.key?(name.delete_prefix("is "))
            commands << "(declare-fun #{SMT.quote(name)} (Value) Bool)"
          end
        end
        if numbered
          commands << "(declare-fun v.int (Int) Value)"
          commands << "(declare-fun int.of (Value) Int)"
        end
        versions.each { |name| commands << "(declare-fun #{SMT.quote(name)} (Value) Value)" }
        sums.functions.each { |name| commands << "(declare-fun #{SMT.quote(name)} ((Seq Value)) Int)" }
        functions.each_key do |name|
          recursive_function = @recursions.function(name)
          if recursive_function
            commands << "(declare-fun #{SMT.quote(name)} (#{recursive_function.parameters.map { "Value" }.join(" ")}) #{recursive_function.sort})"
          end
          if @maps.function?(name)
            commands << "(declare-fun #{SMT.quote(name)} ((Seq Value)) (Seq Value))"
          end
          if name.start_with?("data.")
            fields = data_fields(data_path(name))
            commands << "(declare-fun #{SMT.quote(name)} (#{fields.map { "Value" }.join(" ")}) Value)"
          end
        end
        if functions.key?("rank.of")
          commands << "(declare-fun rank.of (Value) Int)"
        end
        if functions.key?("own.of")
          commands << "(declare-fun own.of (Value) Value)"
          commands << "(declare-fun own.at (Value) Int)"
        end
        if sequenced || names.key?(SMT.empty_sequence.name)
          commands << "(declare-fun v.seq ((Seq Value)) Value)"
          commands << "(declare-fun seq.of (Value) (Seq Value))"
          commands << "(define-fun #{SMT.empty_sequence} () (Seq Value) (as seq.empty (Seq Value)))"
        end
        if written
          commands << "(declare-fun v.text (String) Value)"
          commands << "(declare-fun text.of (Value) String)"
        end
        if mapped || setted || names.key?(SMT.empty_map.name) || names.key?(SMT.empty_set.name) || SET_FUNCTIONS.any? { |name| functions.key?(name) }
          commands << "(declare-fun v.map ((Array Value Value)) Value)"
          commands << "(declare-fun map.of (Value) (Array Value Value))"
          commands << "(define-fun #{SMT.empty_map} () (Array Value Value) ((as const (Array Value Value)) v.nil))"
          commands << "(declare-fun v.set ((Array Value Bool)) Value)"
          commands << "(declare-fun set.of (Value) (Array Value Bool))"
          commands << "(define-fun #{SMT.empty_set} () (Array Value Bool) ((as const (Array Value Bool)) false))"
          commands << "(define-fun set.union ((a (Array Value Bool)) (b (Array Value Bool))) (Array Value Bool) ((_ map or) a b))"
          commands << "(define-fun set.inter ((a (Array Value Bool)) (b (Array Value Bool))) (Array Value Bool) ((_ map and) a b))"
          commands << "(define-fun set.minus ((a (Array Value Bool)) (b (Array Value Bool))) (Array Value Bool) ((_ map and) a ((_ map not) b)))"
          commands << "(define-fun set.subset ((a (Array Value Bool)) (b (Array Value Bool))) Bool (= ((_ map and) a b) a))"
          commands << "(define-fun map.keys ((m (Array Value Value))) (Array Value Bool) (lambda ((k Value)) (not (= (select m k) v.nil))))"
          commands << "(define-fun map.without ((m (Array Value Value)) (s (Array Value Bool))) (Array Value Value) " \
                      "(lambda ((k Value)) (ite (select s k) v.nil (select m k))))"
        end
        if functions.key?("int.text")
          # The digits of an integer, as `to_s` writes them: `str.from_int` is of the numbers that are not negative
          commands << "(define-fun int.text ((n Int)) String (ite (>= n 0) (str.from_int n) (str.++ \"-\" (str.from_int (- n)))))"
        end
        variables.each { |name| commands << "(declare-const #{SMT.quote(name)} Value)" }
        terms = []
        variables.each { |name| terms << SMT.name(name) }
        applications.uniq.each { |application| terms << application }
        integers.uniq.each { |integer| terms << integer }
        # The texts that are written have names, which the terms are written with
        text_names = {}
        texts_written = {}.compare_by_identity
        classes_written = {}.compare_by_identity
        asserted = (class_facts(paths, constants, terms, intervals) + all).map do |assertion|
          "(assert #{SMT.shared_text(numbered_classes(name_texts(assertion, text_names, texts_written), intervals, classes_written))})"
        end
        # The numbers of the values shown, which are integers
        numbers = numbered ? shown.flat_map { |term| [SMT.apply("int.of", [term]), instance_of([:Integer], term)] } : []
        # The characters of those that are texts
        characters = written ? shown.flat_map { |term| [SMT.text_of(term), instance_of([:text], term)] } : []
        asked = shown + numbers + characters
        asked_texts = asked.map { |term| numbered_classes(name_texts(term, text_names), intervals).to_s }
        text_names.each_value do |name|
          commands << "(declare-const #{name} Value)"
          commands << "(assert #{SMT.equality(name, SMT.text(SMT.apply("text.of", [name])))})"
        end
        commands.concat(asserted)
        answer = @solver.check(commands, asked_texts + constants.map { |name| SMT.quote(name) })
        # The values are of the terms as they are written here, with the predicates of the classes, and of the
        # constants by their names, which are not what is written for a symbol as `:"a|b"`
        values = answer.values.dup
        asked.each_with_index do |term, index|
          value = answer.values[asked_texts.fetch(index)]
          if value
            values[term.to_s] = value
          end
        end
        constants.each do |name|
          value = answer.values[SMT.quote(name)]
          if value
            values[name] = value
          end
        end
        # The values of the terms with sums are the values of the terms that are written for them
        wanted.each_with_index do |term, index|
          written = shown.fetch(index)
          if written != term
            pairs = [
              [term, written], [SMT.apply("int.of", [term]), SMT.apply("int.of", [written])],
              [instance_of([:Integer], term), instance_of([:Integer], written)]
            ]
            pairs.each do |original, replaced|
              value = values[replaced.to_s]
              if value
                values[original.to_s] = value
              end
            end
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
      # `written` has the terms that are written so, by the terms, which are the same objects in many places of a query,
      # and a term without them is itself
      private def numbered_classes(subject, intervals, written = {}.compare_by_identity)
        unless subject.is_a?(SMT::Apply)
          return subject
        end
        found = written[subject]
        if found
          return found
        end
        arguments = subject.arguments.map { |argument| numbered_classes(argument, intervals, written) }
        interval = subject.function.start_with?("is ") ? intervals[subject.function.delete_prefix("is ")] : nil
        value = arguments[0]
        written[subject] =
          if interval && value
            first, last = interval
            number = SMT.apply("class.of", [value])
            SMT.apply("and", [SMT.apply("<=", [SMT.number(first), number]), SMT.apply("<=", [number, SMT.number(last)])])
          elsif same_terms?(arguments, subject.arguments)
            subject
          else
            SMT.apply(subject.function, arguments)
          end
      end

      # Whether the terms are the objects of the others
      private def same_terms?(terms, others)
        terms.each_index.all? { |index| terms.fetch(index).equal?(others.fetch(index)) }
      end

      # The postconditions of the observers about the states of the objects in the assertions: `size ≥ 0`, and
      # `empty? ⇔ size = 0` of an `Array`
      private def observer_facts(applications)
        facts = []
        applications.each do |application|
          version = application.is_a?(SMT::Apply) ? @values.version(application.function) : nil
          object = application.is_a?(SMT::Apply) ? application.arguments[0] : nil
          path = version ? state_class(version.family) : nil
          definition = path ? @definitions.class_definition(path) : nil
          if application.is_a?(SMT::Apply) && version && object && definition
            state = Locals.empty(@values).with(heap: { version.family => application.function })
            receiver = Bound.new(term: object, type: definition.self_type)
            definition.methods.each do |name, method|
              node = method.node
              type_context = method.type_context
              observed = observer?(method) ? accessor(definition.self_type, name) : nil
              if node && type_context && observed
                observation = Bound.new(term: observed.read(state, object), type: observed.type)
                scope = SpecScope.new(variables: {}, receiver: receiver, state: state, post: nil, result: observation, type_context: type_context, narrowed: {})
                node.contract.each do |clause|
                  if clause.is_a?(AST::EnsuresNode)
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
        if subject.is_a?(SMT::Apply)
          if @values.observer(subject.function)
            observations << subject
          end
          subject.arguments.each { |argument| collect_observations(argument, observations) }
        end
      end

      # The integers `(v.int n)` in the term
      private def collect_integers(subject, integers)
        if subject.is_a?(SMT::Apply)
          if subject.function == "v.int"
            integers << subject
          end
          subject.arguments.each { |argument| collect_integers(argument, integers) }
        end
      end

      # A new object is not any value that was there before it: the value of a name made before the name of the object,
      # and what a field had for such a value before it. The names and the versions are numbered in the order the code
      # is checked, which is the order it runs in.
      private def created_facts(variables, applications)
        created = variables.select { |name| @values.created?(name) }
        if created.empty?
          return []
        end
        making = variables.any? { |name| @values.initializing?(name) }
        candidates = variables.select { |name| allocated?(@values.type_of(name)) }.map { |name| SMT.name(name) }
        applications.each do |application|
          version = application.is_a?(SMT::Apply) ? @values.version(application.function) : nil
          # The states of the objects of `extern` are not objects
          if version && state_class(version.family).nil? && allocated?(version.type)
            candidates << application
          end
        end
        facts = []
        ages = candidates.map { |candidate| age(candidate, making) }
        created.each do |name|
          stamp = @values.stamp(name)
          candidates.each_with_index do |candidate, index|
            before = ages.fetch(index)
            if stamp && before && before < stamp
              facts << SMT.negation(SMT.equality(SMT.name(name), candidate))
            end
          end
        end
        facts
      end

      # The object of an instance variable of `own T` is of that instance variable of that object, and of no other: the
      # instance variable takes a new object only, which no other has had, and nothing gives its object to another
      # one. So two of them have different objects, at any time: two of an object, and one of two objects.
      private def owned_facts(applications)
        # The fields of the objects, by the terms that read them
        families = {}
        applications.each do |application|
          version = application.is_a?(SMT::Apply) ? @values.version(application.function) : nil
          family = version ? @values.family(version.family) : nil
          if family && application.arguments.size == 1 && owning?(family)
            families[application] = family.name
          end
        end
        if families.size < 2
          return []
        end
        numbers = families.values.uniq
        families.map do |application, family|
          SMT.implication(
            SMT.negation(SMT.equality(application, nil_value)),
            SMT.conjunction([
              SMT.equality(SMT.apply("own.of", [application]), application.arguments.fetch(0)),
              SMT.equality(SMT.apply("own.at", [application]), SMT.number(numbers.index(family) || 0))
            ])
          )
        end
      end

      # Whether the field is an instance variable of `own T`, whose object has the object of the field as its owner.
      # The objects of `data` have no owners.
      private def owning?(family)
        unless family.name.include?("@") && type_ownership(family.type) == :own
          return false
        end
        members(family.type).none? { |member| member.is_a?(Types::ClassInstance) && @subtyping.immutable?(member.name) }
      end

      # Whether a value of the type can be an object that the code creates. The others, `nil`, `true`, `false`, the
      # symbols, and the numbers, are known from the objects by their classes.
      private def allocated?(subject)
        if subject.nil?
          return true
        end
        members(subject).any? do |member|
          case member
          when Types::Nil, Types::Bool
            false
          when Types::Literal
            member.value.is_a?(String)
          when Types::ClassInstance
            ![[:Integer], [:Float], [:Symbol], [:NilClass], [:TrueClass], [:FalseClass]].include?(member.name)
          else
            true
          end
        end
      end

      # The number of the name or of the version that the value of the term is of, or of its object when it is larger:
      # the value was there before the names and the versions with larger numbers. It is nil when it is not known.
      # `making` is whether the facts are of `initialize`, which has the name of its `self`.
      private def age(term, making)
        case term
        when SMT::Name
          @values.stamp(term.name)
        when SMT::Apply
          object = term.arguments[0]
          version = @values.version(term.function)
          unless version && object && term.arguments.size == 1
            return nil
          end
          at = @values.stamp(term.function)
          of = age(object, making)
          unless at && of
            return nil
          end
          family = @values.family(version.family)
          # A field that does not change has its value from where its object was made, by `new`. `initialize` is
          # making `self`, whose field gets an object that the method creates after the names of the facts: the field
          # of a new object, which another `initialize` has made, is the only one that is known not to be it.
          if making && !(family && family.mutable) && !(object.is_a?(SMT::Name) && @values.created?(object.name))
            return nil
          end
          at > of ? at : of
        else
          nil
        end
      end

      # The sequences `(v.seq s)` in the term
      private def collect_sequences(subject, sequences)
        if subject.is_a?(SMT::Apply)
          if subject.function == "v.seq"
            sequences << subject
          end
          subject.arguments.each { |argument| collect_sequences(argument, sequences) }
        end
      end

      # The maps `(v.map a)` in the term
      private def collect_maps(subject, maps)
        if subject.is_a?(SMT::Apply)
          if subject.function == "v.map"
            maps << subject
          end
          subject.arguments.each { |argument| collect_maps(argument, maps) }
        end
      end

      # The sets `(v.set a)` in the term
      private def collect_sets(subject, sets)
        if subject.is_a?(SMT::Apply)
          if subject.function == "v.set"
            sets << subject
          end
          subject.arguments.each { |argument| collect_sets(argument, sets) }
        end
      end

      # The members of the sets that the term looks up, `(select a x)` of an array `a` of the members of a set
      private def collect_members(subject, found)
        if subject.is_a?(SMT::Apply)
          if subject.function == "select" && subject.arguments.size == 2 && @set_members.key?(subject.arguments.fetch(0).to_s)
            found << subject
          end
          subject.arguments.each { |argument| collect_members(argument, found) }
        end
      end

      # The values of the maps, `(select (map.of m) k)`, in the term
      private def collect_map_values(subject, found)
        if subject.is_a?(SMT::Apply)
          if subject.function == "select" && @map_values.key?(subject.to_s)
            found << subject
          end
          subject.arguments.each { |argument| collect_map_values(argument, found) }
        end
      end

      # The texts `(v.text t)` in the term
      private def collect_texts(subject, texts)
        if subject.is_a?(SMT::Apply)
          if subject.function == "v.text"
            texts << subject
          end
          subject.arguments.each { |argument| collect_texts(argument, texts) }
        end
      end

      # The term with a name for each text `(v.text t)` whose characters are written: Z3 does not decide a query where
      # a function of the values is of characters as those of `n.to_s`, and it decides the one where a name has them.
      # `named` has the names by the characters, and a name is the text of its characters, as any value of `text` is.
      private def name_texts(subject, named, written = {}.compare_by_identity)
        unless subject.is_a?(SMT::Apply)
          return subject
        end
        found = written[subject]
        if found
          return found
        end
        written[subject] = name_text(subject, named, written)
      end

      private def name_text(subject, named, written)
        arguments = subject.arguments.map { |argument| name_texts(argument, named, written) }
        characters = arguments[0]
        unless subject.function == "v.text" && characters && !(characters.is_a?(SMT::Apply) && characters.function == "text.of")
          return same_terms?(arguments, subject.arguments) ? subject : SMT.apply(subject.function, arguments)
        end
        key = characters.to_s
        name = named[key]
        unless name
          # A name of a value has no space
          name = SMT.name("text #{named.size}")
          named[key] = name
        end
        name
      end

      # The path of the `data` of the function `data.Ledger::Entry`
      private def data_path(function)
        function.delete_prefix("data.").split("::").map { |part| part.to_sym }
      end

      private def collect_data(subject, written)
        if subject.is_a?(SMT::Apply)
          if subject.function.start_with?("data.")
            written << subject
          end
          subject.arguments.each { |argument| collect_data(argument, written) }
        end
      end

      # What the values of `data` written with their fields are, in the assertions that have one: its fields are the
      # ones it is written with, and a value of its `data` in the assertions is the one with its fields
      private def data_facts(assertions)
        written = []
        assertions.each { |assertion| collect_data(assertion, written) }
        if written.empty?
          return []
        end
        state = Locals.empty(@values)
        facts = []
        fields = {}
        written.uniq.each do |term|
          path = data_path(term.function)
          unless fields.key?(path)
            fields[path] = data_fields(path)
          end
          facts << instance_of(path, term)
          fields.fetch(path).each_with_index do |field, index|
            argument = term.arguments[index]
            if argument
              facts << SMT.equality(state.read(field.family, term), argument)
            end
          end
        end
        names = {}
        applications = []
        elements = []
        assertions.each do |assertion|
          SMT.names(assertion, names)
          collect_applications(assertion, applications)
          collect_elements(assertion, elements)
        end
        names.each_key do |name|
          declared = @values.type_of(name)
          if declared
            facts.concat(whole_facts(SMT.name(name), declared, nil, fields, state))
          end
        end
        applications.uniq.each do |application|
          version = application.is_a?(SMT::Apply) ? @values.version(application.function) : nil
          if version
            facts.concat(whole_facts(application, version.type, nil, fields, state))
          end
        end
        elements.uniq.each do |element|
          element_type = @elements[element.to_s]
          sequence = element.arguments[0]
          index = element.arguments[1]
          if element_type && sequence && index
            within = SMT.conjunction([SMT.apply("<=", [SMT.number(0), index]), SMT.apply("<", [index, SMT.apply("seq.len", [sequence])])])
            facts.concat(whole_facts(element, element_type, within, fields, state))
          end
        end
        facts
      end

      # The value of the type is the value of its `data` with its fields, when it is of one of `fields`, by their paths
      private def whole_facts(term, declared, condition, fields, state)
        all = members(declared)
        all.filter_map do |member|
          base = member
          while base.is_a?(Types::Refinement)
            base = base.base
          end
          listed = base.is_a?(Types::ClassInstance) ? fields[base.name] : nil
          unless base.is_a?(Types::ClassInstance) && listed
            next nil
          end
          whole = SMT.apply("data.#{base.name.join("::")}", listed.map { |field| state.read(field.family, term) })
          premises = []
          if condition
            premises << condition
          end
          if all.size > 1
            premises << instance_of(base.name, term)
          end
          equal = SMT.equality(term, whole)
          premises.empty? ? equal : SMT.implication(SMT.conjunction(premises), equal)
        end
      end

      # The elements `(seq.nth s i)` in the term
      private def collect_elements(subject, elements)
        if subject.is_a?(SMT::Apply)
          if subject.function == "seq.nth"
            elements << subject
          end
          subject.arguments.each { |argument| collect_elements(argument, elements) }
        end
      end

      # The elements of a sequence are the elements it is of, and a value of `seq` is the sequence of its elements, so
      # that two sequences with the same elements are the same value
      private def sequence_facts(sequences, variables, applications)
        facts = []
        sequences.each do |sequence|
          elements = sequence.arguments[0]
          if elements
            facts << SMT.equality(SMT.apply("seq.of", [sequence]), elements)
            facts << instance_of([:seq], sequence)
          end
        end
        values = applications.dup
        variables.each { |name| values << SMT.name(name) }
        values.each do |value|
          facts << SMT.implication(instance_of([:seq], value), SMT.equality(value, SMT.sequence(SMT.apply("seq.of", [value]))))
        end
        facts
      end

      # The values of a map are the array it is of, and a value of `Map` is the map of its values, so that two maps with
      # the same keys and values are the same value
      private def map_facts(maps, variables, applications)
        facts = []
        maps.each do |map|
          array = map.arguments[0]
          if array
            facts << SMT.equality(SMT.apply("map.of", [map]), array)
            facts << instance_of([:map], map)
          end
        end
        values = applications.dup
        variables.each { |name| values << SMT.name(name) }
        values.each do |value|
          facts << SMT.implication(instance_of([:map], value), SMT.equality(value, SMT.map(SMT.apply("map.of", [value]))))
        end
        facts
      end

      # The members of a set are the array it is of, and a value of `set` is the set of its members, so that two sets
      # with the same members are the same value
      private def set_facts(sets, variables, applications)
        facts = []
        sets.each do |set|
          array = set.arguments[0]
          if array
            facts << SMT.equality(SMT.apply("set.of", [set]), array)
            facts << instance_of([:set], set)
          end
        end
        values = applications.dup
        variables.each { |name| values << SMT.name(name) }
        values.each do |value|
          facts << SMT.implication(instance_of([:set], value), SMT.equality(value, SMT.set(SMT.apply("set.of", [value]))))
        end
        facts
      end

      # The characters of a text are the characters it is of, and a value of `text` is the text of its characters, so
      # that two texts with the same characters are the same value. Z3 does not find that of two texts whose characters
      # it computes, as the digits of an integer that another fact gives: it is said of each two of the texts that are
      # written, the first `COMPARED_TEXTS` of them, which Z3 then decides by their characters.
      private def text_facts(texts, variables, applications)
        facts = []
        texts.each do |text|
          characters = text.arguments[0]
          if characters
            facts << SMT.equality(SMT.apply("text.of", [text]), characters)
            facts << instance_of([:text], text)
          end
        end
        compared = texts.first(COMPARED_TEXTS)
        compared.each_with_index do |first, index|
          compared.drop(index + 1).each do |second|
            same = SMT.equality(SMT.apply("text.of", [first]), SMT.apply("text.of", [second]))
            facts << SMT.implication(same, SMT.equality(first, second))
          end
        end
        values = applications.dup
        variables.each { |name| values << SMT.name(name) }
        values.each do |value|
          facts << SMT.implication(instance_of([:text], value), SMT.equality(value, SMT.text(SMT.apply("text.of", [value]))))
        end
        facts
      end

      # The number of an integer is the number it is of, and a value of `Integer` is the integer of its number
      private def integer_facts(integers, variables, applications)
        facts = []
        integers.each do |integer|
          number = integer.is_a?(SMT::Apply) ? integer.arguments[0] : nil
          if number
            facts << SMT.equality(SMT.apply("int.of", [integer]), number)
            facts << instance_of([:Integer], integer)
          end
        end
        values = applications.dup
        variables.each { |name| values << SMT.name(name) }
        values.each do |value|
          facts << SMT.implication(instance_of([:Integer], value), SMT.equality(value, SMT.integer(SMT.apply("int.of", [value]))))
        end
        facts
      end

      # The objects that the versions of each field are applied to
      private def collect_objects(subject, objects)
        unless subject.is_a?(SMT::Apply)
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

      # Whether the assertion is `=old` of a version that nothing reads
      private def unread?(assertion, applied)
        first = assertion.is_a?(SMT::Apply) && assertion.function == "=old" ? assertion.arguments[0] : nil
        first.is_a?(SMT::Name) && !applied.key?(first.name)
      end

      # The objects in the assertions that were there where the method began, and those that the method created, for
      # `=old`: nil without it
      private def known_objects(assertions, names, making)
        unless assertions.any? { |assertion| assertion.is_a?(SMT::Apply) && assertion.function == "=old" }
          return nil
        end
        values = []
        assertions.each { |assertion| collect_values(assertion, values) }
        names.each do |name|
          # The names of the values, which the versions of `=frame` are not
          unless @values.type_of(name).nil?
            values << SMT.name(name)
          end
        end
        candidates = values.uniq
        Known.new(
          old: candidates.select { |value| @values.old?(value, making) },
          made: candidates.select { |value| value.is_a?(SMT::Name) && @values.made?(value.name) }
        )
      end

      # The values of the fields and the elements of the sequences in the term, which can be objects
      private def collect_values(subject, values)
        unless subject.is_a?(SMT::Apply)
          return
        end
        if subject.function == "seq.nth" || (subject.arguments.size == 1 && @values.version(subject.function))
          values << subject
        end
        subject.arguments.each { |argument| collect_values(argument, values) }
      end

      # `=frame`, `=same`, `=kept`, and `=old` for the objects. `making` is whether the facts are of `initialize`.
      # `expanded` has the terms that are written so, by the terms, which are the same objects in many places of a
      # query, and a term without them is itself.
      private def expand(subject, objects, known, making, expanded = {}.compare_by_identity)
        unless subject.is_a?(SMT::Apply)
          return subject
        end
        found = expanded[subject]
        if found
          return found
        end
        expanded[subject] = expand_term(subject, objects, known, making, expanded)
      end

      private def expand_term(subject, objects, known, making, expanded)
        arguments = subject.arguments
        first = arguments[0]
        second = arguments[1]
        third = arguments[2]
        if subject.function == "=old" && known && first.is_a?(SMT::Name) && second.is_a?(SMT::Name) && third.is_a?(SMT::Name)
          # The version of `first` is the one of `second`, where the method began, for the objects that were there, and
          # the one of `third`, where it leaves, for those that it created
          facts = known.old.map { |object| SMT.equality(SMT.apply(first.name, [object]), SMT.apply(second.name, [object])) }
          facts += known.made.map { |object| SMT.equality(SMT.apply(first.name, [object]), SMT.apply(third.name, [object])) }
          return SMT.conjunction(facts)
        end
        if (subject.function == "=frame" || subject.function == "=same") && first.is_a?(SMT::Name) && second.is_a?(SMT::Name)
          version = @values.version(first.name)
          applied = version ? objects[version.family] || [] : []
          changed = arguments[2]
          time = @values.stamp(first.name)
          return SMT.conjunction(applied.map do |object|
            equal = SMT.equality(SMT.apply(first.name, [object]), SMT.apply(second.name, [object]))
            different = changed.nil? || separate?(object, changed) || apart?(object, changed, time, making) || written_after?(object, changed, making)
            different ? equal : SMT.implication(SMT.negation(SMT.equality(object, changed)), equal)
          end)
        end
        if subject.function == "=kept" && first.is_a?(SMT::Name) && second.is_a?(SMT::Name)
          receiver = arguments[2]
          scope = arguments[3]
          unowned = arguments[4]
          owned = arguments[5]
          facts = []
          if receiver && scope.is_a?(SMT::Apply) && unowned.is_a?(SMT::Apply) && owned.is_a?(SMT::Apply)
            kept = Kept.new(
              receiver: receiver, self_term: scope.arguments[0], inside: scope.function == "=inside", unowned: unowned.arguments,
              owned: owned.arguments
            )
            version = @values.version(first.name)
            applied = version ? objects[version.family] || [] : []
            time = @values.stamp(first.name)
            applied.each do |object|
              outside = not_owned_by(object, kept, time, making)
              if outside
                facts << SMT.implication(outside, SMT.equality(SMT.apply(first.name, [object]), SMT.apply(second.name, [object])))
              end
            end
          end
          return SMT.conjunction(facts)
        end
        written = arguments.map { |argument| expand(argument, objects, known, making, expanded) }
        same_terms?(written, arguments) ? subject : SMT.apply(subject.function, written)
      end

      # Whether the object is the string of a literal that is written after the object that changes was there: the
      # string of a literal is a new one, or one that does not change, so it is not that object
      private def written_after?(object, changed, making)
        unless object.is_a?(SMT::Name) && @values.literal?(object.name)
          return false
        end
        written = @values.stamp(object.name)
        before = age(changed, making)
        !written.nil? && !before.nil? && before < written
      end

      # Whether the objects are different by their ownership: an object of the representation of `self` is not shared
      private def separate?(first, second)
        first_ownership = ownership_of(first)
        second_ownership = ownership_of(second)
        (first_ownership == :own && second_ownership == :shared) || (first_ownership == :shared && second_ownership == :own)
      end

      # Whether the object is not the one that changes, because one of them was an object that nothing else changes,
      # of `unique T`, when the other was shared or of a representation, which it is from then on. An object of
      # `unique T` is handed over, so it can be shared or of a representation later: the types tell the two apart only
      # with the order of the names and the versions. `time` is the number of the version of the change.
      private def apart?(object, changed, time, making)
        sole = sole_at(changed, time)
        known = settled(object, making)
        if sole && known && known <= sole
          return true
        end
        sole = sole_at(object, nil)
        known = settled(changed, making)
        if sole && known && known <= sole
          return true
        end
        elsewhere?(object, changed, time)
      end

      # Whether the object is not the one that changes, because each is in its own place at the change, whose number
      # is `time`: an instance variable of `unique T` has an object that no other one has and that no variable changes,
      # where no variable has taken it, and a method changes nothing while one has. So the objects of two of them are
      # different, and the object of one is not the object of a variable of `unique T`, which changes only before it
      # is given. A variable that took its object from the instance variable can still have it. The object of a
      # variable that is read is not the one of the instance variable when the variable is named before the change,
      # and the instance variable is not assigned after it is.
      private def elsewhere?(object, changed, time)
        if time.nil?
          return false
        end
        kept_field = held(object, time)
        changed_field = held(changed, time)
        if kept_field && changed_field
          return kept_field != changed_field
        end
        if kept_field && changed.is_a?(SMT::Name)
          return !sole_at(changed, nil).nil? && @values.taken_from(changed.name) != kept_field
        end
        if changed_field && object.is_a?(SMT::Name) && changed.is_a?(SMT::Apply)
          named = sole_at(object, nil)
          assigned = @values.stamp(changed.function)
          return !named.nil? && !assigned.nil? && assigned <= named && named < time && @values.taken_from(object.name) != changed_field
        end
        false
      end

      # The field of the instance variable of `unique T` that the term reads, when it is read as it is at the number:
      # no version of the field is made between
      private def held(term, time)
        unless term.is_a?(SMT::Apply) && handed?(term) && !@values.stale?(term.function) && @values.current?(term.function, time)
          return nil
        end
        version = @values.version(term.function)
        version ? version.family : nil
      end

      # A number at which the object of the term is one that nothing else changes, or nil: where a value of `unique T`
      # is named, and where the version of the instance variable of `unique T` that has it is made, but while a local
      # variable has taken the object. What changes is read where it changes, so the object of an instance variable is
      # in it at `changing`, the number of the change.
      private def sole_at(term, changing)
        case term
        when SMT::Name
          declared = @values.type_of(term.name)
          declared && type_ownership(declared) == :unique ? @values.stamp(term.name) : nil
        when SMT::Apply
          handed?(term) && !@values.stale?(term.function) ? changing || @values.stamp(term.function) : nil
        else
          nil
        end
      end

      # Whether the term reads an instance variable of `unique T`
      private def handed?(term)
        version = term.is_a?(SMT::Apply) ? @values.version(term.function) : nil
        family = version ? @values.family(version.family) : nil
        !family.nil? && term.arguments.size == 1 && family.name.include?("@") && type_ownership(family.type) == :unique
      end

      # The number from which the object of the term is known to be shared or of a representation, by its type, or nil
      private def settled(term, making)
        ownership = ownership_of(term)
        ownership == :shared || ownership == :own ? age(term, making) : nil
      end

      # The ownership of the objects of the type of the term, when its members agree
      private def ownership_of(subject)
        subject_type =
          case subject
          when SMT::Name
            @values.type_of(subject.name)
          when SMT::Apply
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
          if member.is_a?(Types::ClassInstance)
            case member.ownership
            when :own
              found << :own
            when :view
              found << :view
            when :fresh
              found << :fresh
            when :unique
              found << :unique
            when :frozen, :freezing
              found << :frozen
            else
              if gives_self?(member.name)
                return nil
              end
              found << :shared
            end
          elsif !member.is_a?(Types::Nil)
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
        related = @definitions.self_givers.any? { |giver| giver == path || ancestor?(path, giver) || ancestor?(giver, path) }
        @gives[path] = related
        related
      end

      # The objects that a call on the receiver keeps when it changes the representation of the receiver, as the
      # arguments of `=kept` after the versions: see `Kept`
      def kept(receiver, inside, locals)
        unowned = []
        owned = []
        locals.variables.each do |name, local|
          value = local.value
          if value.is_a?(SMT::Name)
            case type_ownership(local.current)
            when :own then owned << value
            when :shared, :fresh, :unique, :frozen then unowned << value
            end
          end
        end
        self_name = locals.receiver
        scope = SMT.apply(inside ? "=inside" : "=outside", self_name ? [SMT.name(self_name)] : [])
        [receiver, scope, SMT.apply("=unowned", unowned), SMT.apply("=owned", owned)]
      end

      # The condition that the receiver of the call is not an owner of the object, directly or through its owners, so
      # that the call does not change the object when it changes its representation. It is nil when the owners of the
      # object are not known.
      # `time` is the number of the version that the call makes: the type of a value or of a field tells what its
      # object was before the call only when it is older, as the object of an instance variable of `unique T` of the
      # receiver, which the call can change, can be shared or of another representation after the call.
      private def not_owned_by(object, kept, time, making)
        if object == kept.self_term
          # An owner of `self` is not known, but it is not `self`, of its representation, or new
          return kept.inside ? SMT.truth : nil
        end
        if unowned?(object, kept, time, making)
          return SMT.truth
        end
        owner = owner_of(object, kept, time, making)
        unless owner
          return nil
        end
        above = not_owned_by(owner, kept, time, making)
        above ? SMT.conjunction([SMT.negation(SMT.equality(kept.receiver, owner)), above]) : nil
      end

      # Whether the object has no owner: it is shared, or new, by the type of its variable at the call, or of its value
      # or of the field that has it when they are from before the call
      private def unowned?(object, kept, time, making)
        if kept.owned.include?(object)
          return false
        end
        if kept.unowned.include?(object)
          return true
        end
        case object
        when SMT::Name
          declared = @values.type_of(object.name)
          ownership = declared ? type_ownership(declared) : nil
          (ownership == :shared || ownership == :frozen) && older?(object, time, making)
        when SMT::Apply
          version = @values.version(object.function)
          family = version ? @values.family(version.family) : nil
          ownership = family && state_class(family.name).nil? ? type_ownership(family.type) : nil
          (ownership == :shared || ownership == :frozen) && older?(object, time, making)
        else
          false
        end
      end

      # The owner of the object: `self` for the object of a variable of the representation, and the object that has
      # the instance variable of type `own T` that the object is read from, when it is from before the call
      private def owner_of(object, kept, time, making)
        if kept.owned.include?(object)
          return kept.self_term
        end
        if object.is_a?(SMT::Apply)
          version = @values.version(object.function)
          family = version ? @values.family(version.family) : nil
          holder = object.arguments[0]
          if family && holder && family.name.include?("@") && type_ownership(family.type) == :own && older?(object, time, making)
            return holder
          end
        end
        nil
      end

      # Whether the value of the term was there before the version of the number was made
      private def older?(term, time, making)
        known = age(term, making)
        !time.nil? && !known.nil? && known < time
      end

      # The terms that apply the versions of fields
      # The calls of the measures that call themselves, without the variables of the terms, whose names begin with `?`.
      # Whether the term has such a variable.
      private def collect_recursive(subject, found)
        case subject
        when SMT::Apply
          bound = false
          subject.arguments.each { |argument| bound = collect_recursive(argument, found) || bound }
          if !bound && @recursions.function(subject.function)
            found << subject
          end
          bound
        when SMT::Name
          subject.name.start_with?("?")
        else
          names = {}
          SMT.names(subject, names)
          names.keys.any? { |name| name.start_with?("?") }
        end
      end

      private def collect_applications(subject, applications)
        if subject.is_a?(SMT::Apply)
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
            facts << SMT.equality(SMT.apply("class.of", [SMT.name(constant)]), SMT.number(first))
          end
        end
        modules = paths.reject { |path| intervals.key?(path.join("::")) }
        modules.each do |path|
          module_type = Types::ClassInstance.new(name: path, arguments: [])
          constants.each do |constant|
            fact = instance_of(path, SMT.name(constant))
            facts << (@subtyping.subtype?(constant_type(constant), module_type) ? fact : SMT.negation(fact))
          end
          paths.each do |sub|
            if sub != path && ancestor?(sub, path)
              terms.each { |value| facts << SMT.implication(instance_of(sub, value), instance_of(path, value)) }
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
        names = @subtyping.ancestors(Types::ClassInstance.new(name: sub, arguments: [])).map { |ancestor| ancestor.name }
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
