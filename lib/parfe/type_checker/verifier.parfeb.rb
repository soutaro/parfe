# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What a name stands for in a formula: the SMT term of its value, and its type
    ::Parfe::TypeChecker::Bound = ::Data.define(:term, :type); class ::Parfe::TypeChecker::Bound
    end

    # A field that a reader or a field of `data` reads, and the type of its values. An observer of `Array`, `Hash`, or
    # `String` is a function of the state of the object, which is the field `Array#`: `(Array#size (Array#.3 xs))`.
    # The state of a frozen object is of the version `frozen`, which does not change: `(Array#size (Array#frozen xs))`.
    #
    # A model is `model`, which the code does not read. `inner` is of a model of a sequence whose instance variable is
    # an `Array`: it reads the elements of the object of the field.
    ::Parfe::TypeChecker::Accessor = ::Data.define(:family, :type, :observer, :fixed, :model, :inner); class ::Parfe::TypeChecker::Accessor; def initialize(family:, type:, observer: nil, fixed: nil, model: false, inner: nil) = super(family: family.freeze, type: type, observer: observer.freeze, fixed: fixed.freeze, model: model, inner: inner)








      def read(locals, object)

        version = fixed
        state = version ? ::Parfe::TypeChecker::SMT.apply(version, [object].freeze) : locals.read(family, object)
        function = observer
        value = function ? ::Parfe::TypeChecker::SMT.apply(function, [state].freeze) : state
        following = inner
        following ? following.read(locals, value) : value
      end
    end

    # What a call that changes the representation of its receiver keeps. `self_term` is `self` of the method that calls,
    # and `inside` says that the receiver is `self`, of its representation, or new, so that it does not own `self`.
    # `unowned` and `owned` are the objects of the local variables that are shared or new, and of the representation of
    # `self`, by the types of the variables at the call.
    ::Parfe::TypeChecker::Kept = ::Data.define(:receiver, :self_term, :inside, :unowned, :owned); class ::Parfe::TypeChecker::Kept; def initialize(receiver:, self_term: nil, inside:, unowned:, owned:) = super(receiver: receiver, self_term: self_term, inside: inside, unowned: unowned.freeze, owned: owned.freeze)






    end

    # The objects of a query that were there where the method began, `old`, and those that the method created, `made`
    ::Parfe::TypeChecker::Known = ::Data.define(:old, :made); class ::Parfe::TypeChecker::Known; def initialize(old:, made:) = super(old: old.freeze, made: made.freeze)
    end

    # The names of a formula: the variables, `self` whose instance variables `@x` are, and the state where the formula
    # holds. In `ensures`, `post` is the state after the method, where `x′` is read, and `result` is its value. They are
    # nil elsewhere. `narrowed` has the types of the values, by their terms, that the conditions on the left narrow, as
    # `x ≠ nil` in `x ≠ nil ⇒ x > 0`. `refined` is the name of the value in the formula of a refinement, which reads
    # no other variable. `blocks` has the block of the method, by the name of its parameter, in the postconditions of a
    # method of `extern`, which call it, and it is nil elsewhere.
    #
    # A formula is read where it is written, which reports its errors, and again for the calls of what it is of, where
    # `called` is true: the types of its values there can be others, as `Integer` for a type parameter, and `view T`,
    # so the errors of types are of the first reading only.
    ::Parfe::TypeChecker::SpecScope = ::Data.define(:variables, :receiver, :state, :post, :result, :type_context, :narrowed, :refined, :blocks, :called); class ::Parfe::TypeChecker::SpecScope; def initialize(variables:, receiver: nil, state:, post: nil, result: nil, type_context:, narrowed:, refined: nil, blocks: nil, called: false) = super(variables: variables.freeze, receiver: receiver, state: state, post: post, result: result, type_context: type_context, narrowed: narrowed.freeze, refined: refined, blocks: blocks.freeze, called: called)











    end

    # The block of a call as the contract of the method reads it, `blk(x)`. `type` is the type of the block as the method
    # declares it, and nil where the contract does not call the block: in a precondition, and in a method that is not
    # of `extern`. `parameters` are the names of the parameters of the block and `body` is the formula that its
    # expression is, of `scope`, which has the variables, `self`, and the state of the call. They are nil where the
    # method is declared, and for a call without a block that is a formula, whose `blk(x)` is not known. `text` is the
    # text of the string that the expression gives, as `BlockFormula` reads it, of a block that gives a string with a
    # text that a formula says: it gives a new string each time, so `blk(x)` is not a value that a formula says.
    ::Parfe::TypeChecker::BlockFunction = ::Data.define(:type, :parameters, :body, :text, :scope); class ::Parfe::TypeChecker::BlockFunction; def initialize(type: nil, parameters: nil, body: nil, text: nil, scope: nil) = super(type: type, parameters: parameters.freeze, body: body, text: text, scope: scope)






    end

    # A method with a formula, as the objects of a type have it: `ancestor` is the class that declares it, with the
    # type arguments of the type, and `definition` is the definition of that class
    ::Parfe::TypeChecker::Defined = ::Data.define(:method, :ancestor, :definition); class ::Parfe::TypeChecker::Defined
      # The name of the method among those of the program, which no measure has: `[:Tree, :"#", :depth]`, and
      # `[:Type, :self, :union]` of a method of the class
      def key
        (method.owner + [method.singleton ? :self : :"#", method.name].freeze).freeze
      end

      # `Tree#depth`, or `Type.union` of a method of the class
      def label
        "#{method.owner.join("::".freeze)}#{method.singleton ? ".".freeze : "#".freeze}#{method.name}"
      end
    end

    # A method with a formula that a formula calls, and whether a measure that the formula calls does
    ::Parfe::TypeChecker::Reached = ::Data.define(:defined, :measured); class ::Parfe::TypeChecker::Reached
    end

    # What the formula that is read to find the methods that it calls has called, and the values that stand for the
    # calls, by the methods and the arguments
    ::Parfe::TypeChecker::Probe = ::Data.define(:reached, :values); class ::Parfe::TypeChecker::Probe
    end

    # A call, in the formula of a method, of a method of its group, whose `decreases` is to be proved smaller with the
    # `facts`, the conditions where it is written. `quantified` is whether it is in a quantifier, a sum, or a
    # comprehension.
    ::Parfe::TypeChecker::GroupCall = ::Data.define(:callee, :object, :variables, :state, :facts, :quantified, :location); class ::Parfe::TypeChecker::GroupCall; def initialize(callee:, object:, variables:, state:, facts:, quantified:, location:) = super(callee: callee, object: object, variables: variables.freeze, state: state, facts: facts.freeze, quantified: quantified, location: location)








    end

    # A value of a `data` that a formula writes with its fields, whose invariants are to be proved with the `facts`, the
    # conditions where it is written
    ::Parfe::TypeChecker::WrittenData = ::Data.define(:type, :term, :facts, :quantified, :location); class ::Parfe::TypeChecker::WrittenData; def initialize(type:, term:, facts:, quantified:, location:) = super(type: type, term: term, facts: facts.freeze, quantified: quantified, location: location)






    end

    # What is to be proved of the term of a measure, or of the formula of a method, that is being read. `group` are the
    # names of the methods of the group of the method.
    ::Parfe::TypeChecker::Collecting = ::Data.define(:group, :calls, :written); class ::Parfe::TypeChecker::Collecting; def initialize(group:, calls:, written:) = super(group: group.freeze, calls: calls, written: written)
    end

    # A group of methods whose formulas are being read in the state: a call of one of them there is of its placeholder
    ::Parfe::TypeChecker::DefiningGroup = ::Data.define(:group, :state); class ::Parfe::TypeChecker::DefiningGroup; def initialize(group:, state:) = super(group: group.freeze, state: state)
    end

    # An object whose state a formula reads, which other code can change: one of the class, of no instance variable that
    # owns it, or, where `given` holds, one of an instance variable of `own T` whose methods give `self` to others
    ::Parfe::TypeChecker::ForeignRead = ::Data.define(:path, :given); class ::Parfe::TypeChecker::ForeignRead; def initialize(path:, given:) = super(path: path.freeze, given: given)
    end

    # A field of a `data`, with the field of the values that its reader reads, and its type as the `data` declares it
    ::Parfe::TypeChecker::DataField = ::Data.define(:name, :family, :type, :visibility); class ::Parfe::TypeChecker::DataField; def initialize(name:, family:, type:, visibility:) = super(name: name, family: family.freeze, type: type, visibility: visibility)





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
    # object in a field of type `own T` is owned by the object that has the field. `(own.of x)` is that object and
    # `(own.at x)` the number of the field, which a query says for the fields of `own T` in it: such a field takes a
    # new object only, so the object of one is not the object of another.
    class Verifier
      # Where a least predicate is read in a rule: where it holds only (`:positive`), under `¬` or on the left of `⇒`
      # (`:negative`), in `⇔` or the condition of `if` (`:both`), or in a term


      # How many aliases and models deep `accessor` reads a type, as an alias can be its own type, which is an error of
      # its declaration
      DEPTH = 1000


      # The classes of `extern` whose objects have states

















      # Whether a class of the program inherits the class, of those that are asked


















      # The types of the values of the hashes whose keys, in their order, the formulas read







      # The most texts of a query that are compared, each with each
      COMPARED_TEXTS = 20

      # The functions that give the value of an integer, a text, a sequence, a map, or a set of the specifications
      CONTENTS = ["v.int".freeze, "v.text".freeze, "v.seq".freeze, "v.map".freeze, "v.set".freeze].freeze

      # What an error says after its message, before the values of a counterexample
      VALUES_MARK = ", when ".freeze

      # The classes of the core whose frozen objects keep their states
      FREEZABLE = [[:Array].freeze, [:Hash].freeze, [:String].freeze, [:Set].freeze].freeze

      # The collections of the specifications, whose values do not change
      COLLECTIONS = [[:seq].freeze, [:set].freeze, [:map].freeze].freeze

      # The function of the keys of a `Hash` in their order
      ORDERED_KEYS = "Hash#keys".freeze

      # The rounds in which the postconditions of the observers of a query are written: those that the terms read,
      # then those that the ones before read, and in the last one all the others
      OBSERVER_ROUNDS = 4

      # The functions of the sets and of the maps, which a query defines with the arrays
      # The classes whose frozen objects are values of their elements in the proofs
      VALUED = [[:Array].freeze, [:Set].freeze, [:Hash].freeze].freeze

      SET_FUNCTIONS = ["set.union".freeze, "set.inter".freeze, "set.minus".freeze, "set.subset".freeze, "map.keys".freeze, "map.without".freeze, "seq.minus".freeze].freeze

      # The names of the parameters of the definitions in the queries, as `?r.replaced.1`, begin with this
      PARAMETER = "?r.".freeze

      def initialize(definitions, subtyping, values, diagnostics, solver)
        @definitions = definitions
        @subtyping = subtyping
        @values = values
        @solver = solver
        @diagnostics = diagnostics
        @observed = (definitions.observed_classes).freeze
        # The error of the first proof that Z3 did not run for
        @unavailable = nil
        @checked = ::Hash.new()
        # Whether the objects of each class can be shared while they have owners
        @gives = ::Hash.new()
        # The names of the ancestors of the classes
        @ancestors = ::Hash.new()
        # The groups of the measures that call each other, and the functions of their terms in the queries
        @measure_calls = ::Parfe::TypeChecker::MeasureCalls.new(definitions)
        @recursions = ::Parfe::TypeChecker::Recursions.new()
        # The groups whose terms are being read, with the states: a call of a measure of one is of its placeholder
        @recursing = ::Array.new()
        # The terms of the groups that are read, by the groups and what they read of the states
        @recursed = ::Hash.new()
        # The calls of the measures with comprehensions that are written by their terms, by the terms
        @links = ::Hash.new()
        # The same of the groups of the methods whose formulas call each other
        @defining_groups = ::Array.new()
        # The functions of the group whose calls are proved to end, which the queries do not say what they are of
        # their calls
        @ending = [].freeze
        # The names of the methods whose formulas are being read
        @defining = ::Array.new()
        # The groups of the methods with formulas that call each other, by the names of the methods, and the methods that
        # the formula of each calls
        @method_groups = ::Hash.new()
        @extended = ::Parfe::Shared::Table.new()
        @probed = ::Hash.new()
        # What the formula that is read to find the methods that it calls has called, or nil
        @probing = nil
        # The number of the measures whose terms are being read, one in another
        @measuring = 0
        @choosing = false
        # What is to be proved of the term that is being read, where it is written, or nil
        @collecting = nil
        # The conditions with which the part of the formula that is being read is what the formula is: those of the
        # branches of `if`, and of the operands of `∧`, `∨`, and `⇒` on its left
        @path = ::Array.new()
        # The names of the least functions of the groups whose rules are being read: a call of one in a rule has a
        # value, which is a premise of the rule
        @deriving = ::Array.new()
        # Whether the values that formulas write with literals are of the refinements, by the values and the types
        @written = ::Hash.new()
        # The number of the models, the measures, and the sequences that the formulas read, which are of the
        # specifications: `check!` reads none, as the program does not have them when it runs
        @ghost_reads = 0
        # Whether the formula is of a method without a body, where it is declared
        @declaring = false
        # The types of the elements `(seq.nth s i)` that the formulas read, by their terms
        @elements = ::Hash.new()
        # The types of the values of the maps, `(select (map.of m) k)`, by the terms
        @map_values = ::Hash.new()
        # The types of the members of the sets, `(select (set.of s) x)`, by the terms of the members
        @set_members = ::Hash.new()
        # The types of the two values of each `=` and `≠` that the formulas read, in their order: `check!` runs them
        # as `==` and `!=`
        @compared = ::Array.new()
        # The types of the two values of each `=` and `≠` in the formulas of the blocks that the contracts call, which
        # the program runs as `==` and `!=`
        @block_compared = ::Array.new()
        # The types of the keys of the `Hash`es whose entries the formulas read, and of the members of the `Set`s: the
        # contracts of the prelude that read them say what Ruby does where the keys are compared by identity
        @hash_keys = ::Array.new()
        @hash_values = ::Array.new()
        # The number of the quantifiers around the formula that is read, which names the variable of the next one
        @binding = 0
        # The functions of the comprehensions that the formulas read
        @maps = ::Parfe::TypeChecker::Maps.new()
        # Whether the formula that is read next is given: a fact, which holds, at a place where a formula that it
        # implies can be written for it
        @given = false
        # Whether the fields that change are all declared
        @changing = false
        # The names of the values of `data` whose invariants are being proved, which their facts do not say
        @proving = ::Hash.new()
      end

      # The invariants of the `data` of the value of the name are proved, and its facts do not say them until `proved`
      def proving(name); name.freeze

        @proving[name] = true
      end

      def proved(name); name.freeze

        @proving.delete(name)
      end

      # The error of the first proof that Z3 did not run for, or nil: when it did not run, the proofs were not checked,
      # which one error says, where the first of them is
      attr_reader :unavailable

      private def error(message, location); message.freeze
        @diagnostics << ::Parfe::Diagnostic.new(message: message, location: location)
      end

      # --- Values

      def nil_value
        ::Parfe::TypeChecker::SMT.named("v.nil".freeze)
      end

      def true_value
        ::Parfe::TypeChecker::SMT.named("v.true".freeze)
      end

      def false_value
        ::Parfe::TypeChecker::SMT.named("v.false".freeze)
      end

      def symbol_value(symbol)
        ::Parfe::TypeChecker::SMT.named("v.:#{symbol}")
      end

      def integer_value(number)
        ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.number(number))
      end

      # Neither `nil` nor `false`
      def truthy(value)
        ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(value, nil_value)), ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(value, false_value))].freeze)
      end

      def instance_of(path, value)
        ::Parfe::TypeChecker::SMT.apply("is #{path.join("::".freeze)}", [value].freeze)
      end

      # A new value of the type
      def fresh(label, subject)
        ::Parfe::TypeChecker::SMT.named(@values.fresh(label, subject))
      end

      # The fact that the value has the type. Without `quantified`, it leaves out the formulas of the refinements with
      # quantifiers or sums, which are written for the query with its assertions (`quantified_refinements`), and not
      # with the facts of the types that are found after them.
      def type_fact(value, subject, quantified = true)

        ::Parfe::TypeChecker::SMT.disjunction(members(subject).freeze.map { |member| member_fact(value, member, quantified) })
      end

      private def member_fact(value, member, quantified)


        case member
        when ::Parfe::TypeChecker::Types::Nil
          ::Parfe::TypeChecker::SMT.equality(value, nil_value)
        when ::Parfe::TypeChecker::Types::Bool
          ::Parfe::TypeChecker::SMT.disjunction([::Parfe::TypeChecker::SMT.equality(value, true_value), ::Parfe::TypeChecker::SMT.equality(value, false_value)].freeze)
        when ::Parfe::TypeChecker::Types::Literal
          literal = member.value
          case literal
          when true
            ::Parfe::TypeChecker::SMT.equality(value, true_value)
          when false
            ::Parfe::TypeChecker::SMT.equality(value, false_value)
          when ::Symbol
            ::Parfe::TypeChecker::SMT.equality(value, symbol_value(literal))
          when ::Integer
            ::Parfe::TypeChecker::SMT.equality(value, integer_value(literal))
          else
            instance_of(@subtyping.literal_class(member).name, value)
          end
        when ::Parfe::TypeChecker::Types::ClassInstance
          mixer = @subtyping.mixer(member)
          ::Parfe::TypeChecker::SMT.conjunction([
            instance_of(member.name, value), data_invariants_fact(member, value, quantified),
            mixer ? type_fact(value, mixer, quantified) : ::Parfe::TypeChecker::SMT.truth
          ].freeze)
        when ::Parfe::TypeChecker::Types::Refinement
          fact = refinement_fact(member, value)
          written = fact && (quantified || !(::Parfe::TypeChecker::SMT.quantified?(fact) || ::Parfe::TypeChecker::SMT.summed?(fact))) ? fact : ::Parfe::TypeChecker::SMT.truth
          ::Parfe::TypeChecker::SMT.conjunction([type_fact(value, member.base, quantified), written].freeze)
        when ::Parfe::TypeChecker::Types::Tuple
          instance_of([:Array].freeze, value)
        when ::Parfe::TypeChecker::Types::Record
          instance_of([:Hash].freeze, value)
        when ::Parfe::TypeChecker::Types::Function
          instance_of([:Proc].freeze, value)
        when ::Parfe::TypeChecker::Types::Bottom
          ::Parfe::TypeChecker::SMT.falsity
        else
          ::Parfe::TypeChecker::SMT.truth
        end
      end

      # The invariants of a `data` of the value, which hold of each of its values, as `new` and `with` prove them. Without
      # `quantified`, it leaves out those with quantifiers or sums, which are written for the query with its assertions.
      private def data_invariants_fact(member, value, quantified)

        definition = @definitions.class_definition(member.name)
        if definition.nil? || definition.kind != :data || definition.invariants.empty?
          return ::Parfe::TypeChecker::SMT.truth
        end
        if value.is_a?(::Parfe::TypeChecker::SMT::Name) && @proving.key?(value.name)
          return ::Parfe::TypeChecker::SMT.truth
        end
        facts = ::Array.new()
        definition.invariants.each do |invariant_definition|
          count = @diagnostics.size
          scope = ::Parfe::TypeChecker::SpecScope.new(
            variables: {}.freeze, receiver: ::Parfe::TypeChecker::Bound.new(term: value, type: member), state: ::Parfe::TypeChecker::Locals.empty(@values), post: nil, result: nil,
            type_context: invariant_definition.type_context, narrowed: {}.freeze, called: true
          )
          term = formula(invariant_definition.node.formula, scope, ::Parfe::Shared::Table.new())
          if @diagnostics.size > count
            @diagnostics.truncate(count)
          elsif term && (quantified || !(::Parfe::TypeChecker::SMT.quantified?(term) || ::Parfe::TypeChecker::SMT.summed?(term)))
            facts << term
          end
        end
        ::Parfe::TypeChecker::SMT.conjunction(facts)
      end

      # The formula of the refinement about the value, or nil when it cannot be translated, as the errors of the formula
      # are reported where the refinement is declared
      def refinement_fact(refinement, value)

        count = @diagnostics.size
        term = refinement_formula(refinement, value, true)
        if @diagnostics.size > count
          @diagnostics.truncate(count)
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
        term = refinement_formula(refinement, ::Parfe::TypeChecker::SMT.named("value".freeze), false)
        unless term
          return
        end
        if changing?(term)
          node = refinement.formula
          error("`#{node.location.text.gsub(/\s+/, " ".freeze)}` reads a field that changes, which a refinement cannot: write it in an `invariant`", node.location)
        end
      end

      # Whether the term reads the state of an object that changes, of a field whose version is not that of a frozen
      # object, itself or in a measure that it calls or a comprehension that it has
      def changing?(term)

        !foreign_read(term, {}.freeze, [].freeze, ::Hash.new(), ::Parfe::TypeChecker::Verifier::DEPTH).nil?
      end

      # The object that the invariant of a class reads and that other code can change, or nil. The methods of the class
      # are what changes `self` and the objects that it owns, those of its instance variables of `own T` and of
      # `unique T`, of the instance variables of those, and the elements of `own T` of their collections, and each of
      # them proves the invariant where it ends. Any code that has another object changes it where no method of the class
      # is, which proves nothing of `self`. An object of a class whose methods give `self` to others is another one too.
      # `steady` are the fields of the states of `extern` that no method changes.
      def invariant_read(term, receiver, subject, steady); receiver.freeze; steady.freeze

        foreign_read(term, { receiver => subject, "v.nil".freeze => ::Parfe::TypeChecker::Types::Nil.new() }.freeze, steady, ::Hash.new(), ::Parfe::TypeChecker::Verifier::DEPTH)
      end

      # The first object whose state the term reads, which changes, and which is not one of `objects` or of those that
      # they own. `objects` are the types of the objects that the names of the term are of, which are `self` and the
      # objects that it owns, and `steady` the fields that do not change. `seen` has the measures that are read, each with
      # what is known of its arguments.
      private def foreign_read(term, objects, steady, seen, depth); objects.freeze; steady.freeze


        if depth <= 0
          return ::Parfe::TypeChecker::ForeignRead.new(path: [:Object].freeze, given: false)
        end
        case term
        when ::Parfe::TypeChecker::SMT::Apply
          # The state of a frozen object does not change
          version = @values.frozen_version?(term.function) ? nil : @values.version(term.function)
          family = version ? @values.family(version.family) : nil
          object = term.arguments[0]
          if family && family.mutable && !steady.include?(family.name) && object && represented(object, objects, depth - 1).nil?
            return ::Parfe::TypeChecker::ForeignRead.new(path: field_class(family.name), given: given_part?(object, objects, depth - 1))
          end
          recursive = @recursions.function(term.function)
          if recursive
            inner = ::Hash.new()
            known = objects["v.nil".freeze]
            inner["v.nil".freeze] = known if known
            recursive.parameters.each_with_index do |parameter, index|
              argument = term.arguments[index]
              found = argument ? represented(argument, objects, depth - 1) : nil
              if found
                inner[parameter] = found
              end
            end
            key = "#{term.function} #{inner.map { |name, subject| "#{name} #{subject}" }.join(" ".freeze)}".freeze
            unless seen.key?(key)
              seen[key] = true
              found = foreign_read(recursive.body, inner.freeze, steady, seen, depth - 1)
              if found
                return found
              end
            end
          end
          comprehension = @maps.named(term.function)
          if comprehension && object
            parts = comprehension.domain ? nil : represented_parts(object, objects, depth - 1)
            # The term of the comprehension reads its element, and the other values that it is given
            inner = bound_object(objects, ::Parfe::TypeChecker::Maps::VARIABLE, parts)
            (0...comprehension.parameters).each do |index|
              argument = term.arguments[index + 1]
              inner = bound_object(inner, "#{::Parfe::TypeChecker::Maps::PARAMETER}#{index}".freeze, argument ? represented(argument, objects, depth - 1) : nil)
            end
            found = foreign_read(comprehension.body, inner, steady, seen, depth - 1)
            if found
              return found
            end
          end
          term.arguments.each do |argument|
            found = foreign_read(argument, objects, steady, seen, depth - 1)
            if found
              return found
            end
          end
          nil
        when ::Parfe::TypeChecker::SMT::Quantifier
          set = term.set
          bounds = [term.low, term.high, set].freeze
          bounds.each do |bound|
            found = bound ? foreign_read(bound, objects, steady, seen, depth - 1) : nil
            if found
              return found
            end
          end
          foreign_read(term.body, bound_object(objects, term.variable.name, set ? represented_parts(set, objects, depth - 1) : nil), steady, seen, depth - 1)
        when ::Parfe::TypeChecker::SMT::Sum
          found = foreign_read(term.sequence, objects, steady, seen, depth - 1)
          found || foreign_read(term.body, bound_object(objects, term.variable.name, represented_parts(term.sequence, objects, depth - 1)), steady, seen, depth - 1)
        end
      end

      # The objects where the name of a variable is of an object of the type, or of one that is not known
      private def bound_object(objects, name, subject); objects.freeze; name.freeze
        subject ? (objects.merge({ name => subject }.freeze)).freeze : (objects.reject { |known, _| known == name }).freeze
      end

      # The class of the objects of the field
      private def field_class(family); family.freeze
        observed = state_class(family)
        if observed
          return (observed.dup).freeze
        end
        path = family.split("@".freeze)[0] || family
        (path.split("::".freeze).map { |name| name.to_sym }).freeze
      end

      # The type of the object of the term where it is one of `objects`, or one that they own, or nil
      private def represented(term, objects, depth); objects.freeze


        if depth <= 0
          return nil
        end
        case term
        when ::Parfe::TypeChecker::SMT::Name
          objects[term.name]
        when ::Parfe::TypeChecker::SMT::Apply
          case term.function
          when "ite".freeze
            left = represented(term.arguments.fetch(1), objects, depth - 1)
            right = represented(term.arguments.fetch(2), objects, depth - 1)
            left && right ? ::Parfe::TypeChecker::Types.union([left, right].freeze) : nil
          when "seq.nth".freeze, "select".freeze
            represented_parts(term.arguments.fetch(0), objects, depth - 1)
          else
            owned = part_type(term, objects, depth - 1)
            owned && !given_type?(owned) ? owned : nil
          end
        end
      end

      # The type of `own T` or of `unique T` of the instance variable that the term reads, of one of `objects` or of an
      # object that they own, or nil
      private def part_type(term, objects, depth); objects.freeze


        unless depth > 0 && term.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return nil
        end
        version = @values.version(term.function)
        family = version ? @values.family(version.family) : nil
        holder = term.arguments[0]
        unless family && holder && family.name.include?("@".freeze)
          return nil
        end
        holder_type = represented(holder, objects, depth - 1)
        field_type = holder_type ? declared_in(field_class(family.name), family.type, holder_type) : nil
        field_type && own_type?(field_type) ? field_type : nil
      end

      # Whether the object of the term is of an instance variable that owns it, and its methods give it to others
      private def given_part?(term, objects, depth); objects.freeze

        owned = part_type(term, objects, depth)
        owned ? given_type?(owned) : false
      end

      # The type of the elements of the sequence, of the members of the set, or of the values of the map, where they are
      # of `own T` of a collection that is one of `objects` or that they own, or nil
      private def represented_parts(term, objects, depth); objects.freeze


        unless depth > 0 && term.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return nil
        end
        case term.function
        when "seq.of".freeze, "map.of".freeze, "set.of".freeze, "seq.extract".freeze, "seq.minus".freeze, "set.minus".freeze, "map.without".freeze
          return represented_parts(term.arguments.fetch(0), objects, depth - 1)
        when "seq.unit".freeze
          return represented(term.arguments.fetch(0), objects, depth - 1)
        when "seq.++".freeze, "set.union".freeze
          known = term.arguments.filter_map { |argument| represented_parts(argument, objects, depth - 1) }
          return known.size == term.arguments.size ? ::Parfe::TypeChecker::Types.union(known) : nil
        when "ite".freeze
          left = represented_parts(term.arguments.fetch(1), objects, depth - 1)
          right = represented_parts(term.arguments.fetch(2), objects, depth - 1)
          return left && right ? ::Parfe::TypeChecker::Types.union([left, right].freeze) : nil
        end
        observed = @values.observer(term.function)
        state = term.arguments[0]
        version = state.is_a?(::Parfe::TypeChecker::SMT::Apply) ? @values.version(state.function) : nil
        path = version ? state_class(version.family) : nil
        object = state.is_a?(::Parfe::TypeChecker::SMT::Apply) ? state.arguments[0] : nil
        holder_type = object ? represented(object, objects, depth - 1) : nil
        unless observed && path && holder_type
          return nil
        end
        declared = declared_in(path, observed, holder_type)
        pair = map_types(declared)
        parts = element_type(declared) || set_members(declared) || (pair ? pair.fetch(1) : nil)
        parts && own_type?(parts) && !given_type?(parts) ? parts : nil
      end

      # The type that the class at the path declares, as an object of the type has it: with the type arguments of the
      # object for the type parameters of the class
      private def declared_in(path, declared, subject)
        definition = @definitions.class_definition(path)
        found = ::Array.new()
        members(subject).each do |member|
          ancestor = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @subtyping.ancestors(member).find { |ancestor| ancestor.name == path } : nil
          if definition && ancestor
            found << ::Parfe::TypeChecker::Types.substitute(declared, @subtyping.mapping(definition.type_parameters, ancestor.arguments))
          end
        end
        found.empty? ? declared : ::Parfe::TypeChecker::Types.union(found)
      end

      # Whether an instance variable of the type owns its object, as one of `own T` and one of `unique T` do
      private def own_type?(subject)

        ownership = type_ownership(subject)
        ownership == :own || ownership == :unique
      end

      # Whether the methods of a class of the type give `self` to other objects, which can have it while it has an owner
      private def given_type?(subject)

        members(subject).freeze.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? gives_self?(member.name) : false }
      end

      # --- Frozen arrays, sets, and hashes as values
      #
      # A frozen array or a frozen set does not change, so a program tells two of them with the same elements apart by
      # `equal?` only. The proofs do not, as they do not tell two values of a `data` with the same fields apart: in the
      # field of a `data`, one is the value `(frozen.Array s)` or `(frozen.Set s)` of its elements, whatever object
      # `new` is given, and `=` of two frozen arrays or sets compares their elements. So `Classes({a} ∪ p.names->elements)`
      # of `data Classes(names :: frozen Set⟨Symbol⟩)` is the value that `new Classes(names: …)` makes of a set of those
      # members. A frozen hash is the value `(frozen.Hash m)` of its entries, a map, which has no order of its keys, as `==`
      # of Ruby has none: two frozen hashes that are equal can have their keys in different orders, so a contract does
      # not read `h->keys` of a hash that can be a frozen one. One whose values can be nil has keys that its entries do
      # not, and is the object that it is. An object of a class that inherits `Array`, `Set`, or `Hash` can have more than
      # its elements, so where a class of the program does, nothing of this holds.

      # Whether the value of the type, a member of a union, is a frozen array, a frozen set, or a frozen hash
      def content_member?(member)
        unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && frozen_ownership?(member.ownership) && ::Parfe::TypeChecker::Verifier::VALUED.include?(member.name)
          return false
        end
        !extended?(member.name) && !(member.name == [:Hash].freeze && can_be_nil?(member.arguments[1] || ::Parfe::TypeChecker::Types::Unknown.new()))
      end

      # Whether a value of the type can be nil, as one of a type parameter can
      def can_be_nil?(subject)
        members(subject).any? do |member|
          case member
          when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Unknown, ::Parfe::TypeChecker::Types::Variable
            true
          when ::Parfe::TypeChecker::Types::Refinement
            @definitions.nilable?(member.base)
          when ::Parfe::TypeChecker::Types::ClassInstance
            [[:Object].freeze, [:BasicObject].freeze, [:Kernel].freeze, [:NilClass].freeze].freeze.include?(member.name)
          when ::Parfe::TypeChecker::Types::Interface
            true
          else
            false
          end
        end
      end

      # Whether a class of the program inherits the class
      private def extended?(path); path.freeze
        known = @extended[path]
        unless known.nil?
          return known
        end
        found = @definitions.class_definitions.any? do |definition|
          definition.name != path && definition.kind == :class && @subtyping.ancestors(definition.self_type).any? { |ancestor| ancestor.name == path }
        end
        @extended[path] = found
        found
      end

      # The value of the type where the frozen arrays and the frozen sets are the values of their elements
      def contents(value, subject)

        all = members(subject)
        found = all.select { |member| content_member?(member) }
        if found.empty? || value == nil_value
          return value
        end
        if value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function.start_with?("frozen.".freeze)
          return value
        end
        found.reduce(value) do |otherwise, member|
          read = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? content_of(value, member) : nil
          if read.nil? || !member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            otherwise
          elsif all.size == 1
            read
          else
            ::Parfe::TypeChecker::SMT.condition(instance_of(member.name, value), read, otherwise)
          end
        end
      end

      private def content_of(value, member)

        keys = @hash_keys.size
        reader = model_accessor(member.with(ownership: :frozen), member.name == [:Hash].freeze ? :entries : :elements)
        # What `Set` says of its members, and `Hash` of its entries, is known of some only, and that two with the same
        # ones are equal is so of all
        @hash_keys.slice!(keys, @hash_keys.size - keys)
        reader ? ::Parfe::TypeChecker::SMT.apply("frozen.#{member.name.join("::".freeze)}", [reader.read(::Parfe::TypeChecker::Locals.empty(@values), value)].freeze) : nil
      end

      # The value of a formula as a place of the type takes it: a sequence or a set, where the type is a frozen array or
      # a frozen set of its elements, is the value of them
      private def coerced(bound, expected)
        entries = map_types(bound.type)
        if entries
          return coerced_hash(bound, entries, expected)
        end
        sequence = element_type(bound.type)
        elements = sequence || set_members(bound.type)
        unless elements
          return bound
        end
        name = ((sequence ? [:Array].freeze : [:Set].freeze)).freeze
        taking = members(expected).find do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == name && content_member?(member) && @subtyping.subtype?(elements, member.arguments[0] || ::Parfe::TypeChecker::Types::Unknown.new())
        end
        taking.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.apply("frozen.#{name.join("::".freeze)}", [bound.term].freeze), type: taking.with(ownership: :frozen)) : bound
      end

      # The map, where the type is a frozen hash of its entries
      private def coerced_hash(bound, entries, expected)
        keys, values = entries
        taking = members(expected).find do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:Hash].freeze && content_member?(member)
            declared = member.arguments.fetch(0)
            @subtyping.subtype?(keys, ::Parfe::TypeChecker::Types.content_key(declared) || declared) && @subtyping.subtype?(values, member.arguments.fetch(1))
          else
            false
          end
        end
        taking.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.apply("frozen.Hash".freeze, [bound.term].freeze), type: taking.with(ownership: :frozen)) : bound
      end

      # The arguments of a measure or of a method that calls itself, which a query reads as a function of them: a frozen
      # array, set, or hash is the value of its elements or entries, so what the measure says of an array is said of a field that
      # `new` is given the array for. A field of a `data` is that value.
      private def argument_values(variables)

        found = ::Hash.new()
        variables.each do |name, bound|
          term = bound.term
          field = term.is_a?(::Parfe::TypeChecker::SMT::Apply) && term.arguments.size == 1 && content_field?(term.function)
          found[name] = field ? bound : bound.with(term: contents(term, bound.type))
        end
        found
      end

      # What a query says of the frozen arrays, sets, and hashes that are values of their elements, where it has one:
      # the elements of each, and that one that a field of a `data` has is one too, of the fields that the query
      # compares with such a value or gives one, as the others are many in a query of large trees
      private def content_facts(assertions)

        facts = ::Array.new()
        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        assertions.dup.freeze.each { |assertion| survey.add(assertion) }
        unless survey.functions.keys.any? { |name| name.start_with?("frozen.".freeze) }
          return facts
        end
        applications = ::Array.new()
        written = ::Hash.new()
        # The terms that each is read of
        contained = ::Hash.new()
        placed = ::Hash.new()
        assertions.each do |assertion|
          collect_contents(assertion, applications, contained)
          collect_written(assertion, written, placed)
        end
        compared = ::Hash.new()
        places = written.dup.freeze
        places.each_key do |function, index|
          if function.start_with?("data.".freeze)
            field = data_fields(data_path(function).freeze)[index]
            if field
              compared[field.family] = true
            end
          end
        end
        read_terms = ::Hash.new()
        assertions.each { |assertion| collect_compared(assertion, places, compared, read_terms) }
        # The fields that the assertions say the elements of, as those of a new value
        given = ::Hash.new()
        assertions.each do |assertion|
          field = assertion.is_a?(::Parfe::TypeChecker::SMT::Apply) && assertion.function == "=".freeze ? assertion.arguments[0] : nil
          value = assertion.is_a?(::Parfe::TypeChecker::SMT::Apply) ? assertion.arguments[1] : nil
          if field && value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function.start_with?("frozen.".freeze)
            given[field] = true
          end
        end
        applications.uniq.freeze.each do |application|
          if application.function.start_with?("frozen.".freeze)
            name = application.function.delete_prefix("frozen.".freeze).to_sym
            member = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [name].freeze, arguments: application.arguments.map { |_| ::Parfe::TypeChecker::Types::Unknown.new() }, ownership: :frozen)
            read = content_of(application, member)
            if read.is_a?(::Parfe::TypeChecker::SMT::Apply)
              read.arguments.each_with_index { |argument, index| facts << ::Parfe::TypeChecker::SMT.equality(argument, application.arguments.fetch(index)) }
              facts << instance_of([name].freeze, application)
            end
          elsif compared.key?(family_of(application.function)) && !given.key?(application)
            family = @values.family(application.function)
            version = @values.version(application.function)
            declared = family ? family.type : (version ? version.type : nil)
            whole = declared ? contents(application, declared) : application
            unless whole == application
              facts << ::Parfe::TypeChecker::SMT.equality(application, whole)
            end
          end
        end
        facts.dup
      end

      # The fields of the values of `data`, and the values of elements, in the term, without the variables of quantifiers
      #
      # `read` has the terms that are read.
      private def collect_contents(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          if !::Parfe::TypeChecker::SMT.bound?(subject) && (subject.function.start_with?("frozen.".freeze) || (subject.arguments.size == 1 && content_field?(subject.function)))
            found << subject
          end
          subject.arguments.each { |argument| collect_contents(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          if low
            collect_contents(low, found, read)
          end
          if high
            collect_contents(high, found, read)
          end
          if set
            collect_contents(set, found, read)
          end
          collect_contents(subject.body, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_contents(subject.sequence, found, read)
          collect_contents(subject.body, found, read)
        end
      end

      # The name of the family of the functions that read a field, which each state has one of
      private def family_of(function); function.freeze
        version = @values.version(function)
        version ? (version.family).freeze : (function).freeze
      end

      # The places of the functions, by the indexes of their arguments, that take a value of elements in the term
      #
      # `read` has the terms that are read.
      private def collect_written(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          other = subject.function == "=".freeze
          subject.arguments.each_with_index do |argument, index|
            if content_value?(argument)
              found[[subject.function, other ? 0 : index].freeze] = true
            end
          end
          subject.arguments.each { |argument| collect_written(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_written(subject.body, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_written(subject.body, found, read)
        end
      end

      # The fields that the term compares with a value of elements, or gives to a function where it takes one
      #
      # `read` has the terms that are read.
      private def collect_compared(subject, places, found, read); places.freeze


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          valued = subject.function == "=".freeze && subject.arguments.any? { |argument| content_value?(argument) }
          subject.arguments.each_with_index do |argument, index|
            if argument.is_a?(::Parfe::TypeChecker::SMT::Apply) && argument.arguments.size == 1 && (subject.function == "=".freeze ? valued : places.key?([subject.function, index].freeze))
              found[family_of(argument.function)] = true
            end
          end
          subject.arguments.each { |argument| collect_compared(argument, places, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_compared(subject.body, places, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_compared(subject.body, places, found, read)
        end
      end

      # Whether the term is a value of elements, or one of two values that has one
      private def content_value?(subject)

        subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && (subject.function.start_with?("frozen.".freeze) || (subject.function == "ite".freeze && subject.arguments.any? { |argument| content_value?(argument) }))
      end

      # Whether the function reads a field of a `data`
      private def content_field?(function); function.freeze
        version = @values.version(function)
        family = @values.family(version ? version.family : function)
        path, _, _field = function.rpartition(".".freeze)
        family ? !family.mutable && !path.empty? && data_path?(path.delete_prefix("::".freeze).split("::".freeze).map { |part| part.to_sym }) : false
      end

      # Whether a value of the ownership is frozen: `frozen`, and `freezing` of a place that freezes what it takes, as
      # the base of the refinement of a field of `frozen T` is there
      private def frozen_ownership?(ownership)
        ownership == :frozen || ownership == :freezing
      end

      # The formula of the refinement, whose name is the value
      private def refinement_formula(refinement, value, called)

        scope = ::Parfe::TypeChecker::SpecScope.new(
          variables: { refinement.name => ::Parfe::TypeChecker::Bound.new(term: value, type: refinement.base) }.freeze, receiver: nil, state: ::Parfe::TypeChecker::Locals.empty(@values),
          post: nil, result: nil, type_context: refinement.context, narrowed: {}.freeze, refined: refinement.name, called: called
        )
        formula(refinement.formula, scope, ::Parfe::Shared::Table.new())
      end

      private def members(subject)
        @definitions.members(subject)
      end

      # The members of the type without their refinements
      private def plain_members(subject)
        @definitions.members(subject, true)
      end

      # Whether a value of a formula is one of the type, where a measure, a method with a formula, or a field of a
      # `data` takes it: by its type, as a formula does not prove a refinement. A value that is written with literals
      # only, as `70` of `amount`, is of a refinement when the formula of the refinement holds of it, which Z3 decides.
      private def given?(bound, expected)

        if @subtyping.subtype?(bound.type, expected)
          return !written_data?(bound.term, expected) || proved_type?(bound.term, expected)
        end
        names = ::Hash.new()
        ::Parfe::TypeChecker::SMT.names(bound.term, names)
        literal = names.keys.all? { |name| name == "v.nil".freeze || name == "v.true".freeze || name == "v.false".freeze || name.start_with?("v.:".freeze) }
        unless literal && @subtyping.subtype?(bound.type, ::Parfe::TypeChecker::Types.union(plain_members(expected)))
          return false
        end
        proved_type?(bound.term, expected)
      end

      # The type that a formula reads a parameter as, whose type is `declared`, of a value of the type `given`: a frozen
      # object given to a `view` is read as a frozen one, whose state is the same in every state
      private def read_type(given, declared)
        objects = members(given).select { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) }
        unless !objects.empty? && objects.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && frozen_ownership?(member.ownership) }
          return declared
        end
        ::Parfe::TypeChecker::Types.union(members(declared).map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :view ? member.with(ownership: :frozen) : member })
      end

      # The type that a formula reads a parameter of the type `declared` as, of the value that it is given, or nil where
      # the value is not of the type. Where a contract is read for a call, its types are not those that are written, as
      # `Integer` for a type parameter, and `view T` in an object that is only read: the types are checked where the
      # contract is written, and the parameter is read as a value of the type that is given.
      private def given_type(bound, declared, scope)

        if given?(bound, declared)
          return read_type(bound.type, declared)
        end
        scope.called ? bound.type : nil
      end

      # What the error of a value that is not given says after the types, where the type of the value is the one that
      # it is given as, and the invariants of a `data` are not proved of it
      private def unproved_note(bound, expected)
        @subtyping.subtype?(bound.type, expected) ? ", whose invariants are not proved of the fields written".freeze : "".freeze
      end

      # Whether Z3 proves the facts of the type of the value, with no other facts
      private def proved_type?(term, expected)

        key = [term, expected.to_s.dup.freeze].freeze
        unless @written.key?(key)
          collecting = @collecting
          @collecting = nil
          @written[key] = prove([].freeze, type_fact(term, expected)).status == :unsat
          @collecting = collecting
        end
        @written.fetch(key)
      end

      # Whether the value has a value of a `data` with invariants that a formula writes with its fields, as
      # `Span(1, 0)`, which the invariants are not known of: a lemma that takes it, whose proof reads them, is used
      # where they are proved of the fields, as of literals
      private def written_data?(term, expected)
        functions = ::Hash.new()
        ::Parfe::TypeChecker::SMT.functions(term, functions)
        members(expected).any? do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && invariant_data?(member) && functions.key?("data.#{member.name.join("::".freeze)}")
        end
      end

      # --- Fields

      # The field of an instance variable of the objects of the class, which the class or a superclass declares, or, of a
      # module that says `self :: T`, the class `T`
      def instance_family(path, name)
        owner = path
        definition = @definitions.class_definition(path)
        variable = definition ? definition.instance_variables[name] : nil
        steps = ::Parfe::TypeChecker::Verifier::DEPTH
        while definition && variable.nil? && steps > 0

          steps -= 1
          superclass = definition.source
          owner = superclass ? superclass.name : nil
          definition = owner ? @definitions.class_definition(owner) : nil
          variable = definition ? definition.instance_variables[name] : nil
        end
        unless variable && owner
          return (nil).freeze
        end
        family = "#{owner.join("::".freeze)}#{name}"
        @values.declare_family(::Parfe::TypeChecker::Family.new(name: family, type: variable.type, mutable: variable.kind == :var))
        (family).freeze
      end

      # The fields that change: the `var` instance variables of the classes, and the states of the objects of the
      # classes of `extern` that have them. A field is declared where it is first read, and the code that changes any
      # field, as the block of a method, changes those that are first read after it too.
      def changing_families

        unless @changing
          @definitions.class_definitions.freeze.each do |definition|
            definition.instance_variables.each do |name, variable|
              if variable.kind == :var
                instance_family(definition.name, name)
              end
            end
          end
          @observed.each { |path| state_family(path) }
          @changing = true
        end
        @values.mutable_families
      end

      # Whether the class is one of `extern` whose objects have states, which their methods with `modifies` change
      def observed?(path)
        @observed.include?(path)
      end

      # Whether the state of an object of the class does not change once it is frozen. What the model of another class of
      # `extern` says can change then, as what is written to a frozen `IO`.
      def freezable?(path)
        ::Parfe::TypeChecker::Verifier::FREEZABLE.include?(path)
      end

      # The field of the states of the objects of the class
      def state_family(path)
        family = "#{path.join("::".freeze)}#"
        @values.declare_family(::Parfe::TypeChecker::Family.new(name: family, type: ::Parfe::TypeChecker::Types::Unknown.new(), mutable: true))
        (family).freeze
      end

      # The class whose states the field has
      def state_class(family)
        @observed.find { |path| family == "#{path.join("::".freeze)}#" }
      end

      # A method of an observed class that reads its state: without `modifies`, parameters, and a block, and of an integer or
      # a boolean
      def observer?(method)
        node = method.node
        endless = node && node.contract.any? { |clause| clause.is_a?(::Parfe::AST::DivergesNode) }
        method_type = method.overloads.fetch(0)
        parameters = method_type.parameters
        return_type = method_type.return_type
        value = return_type.is_a?(::Parfe::TypeChecker::Types::Bool) || (return_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && return_type.name == [:Integer].freeze)
        node && !endless ? method.unchanging? && method.overloads.size == 1 && method_type.block.nil? && value && parameters.requireds.empty? && parameters.optionals.empty? && parameters.rest.nil? && parameters.required_keywords.empty? && parameters.optional_keywords.empty? && parameters.keyword_rest.nil? : false
      end

      # The field that a reader or a field of `data` of the type reads, or the observer of the state of an object, as
      # `xs.size`. The type can be a refinement or an alias of a class.
      def accessor(subject, name)

        accessor_of(subject, name, false, ::Parfe::TypeChecker::Verifier::DEPTH)
      end

      # The model of the state of the objects of the type, as `xs->elements`
      def model_accessor(subject, name)

        accessor_of(subject, name, true, ::Parfe::TypeChecker::Verifier::DEPTH)
      end

      # What the name alone reads of `self`: a model, or a reader, as `size` in the contracts of `Array`
      private def own_accessor(subject, name)

        model_accessor(subject, name) || accessor(subject, name)
      end

      private def accessor_of(subject, name, modelled, depth)


        if depth <= 0
          return nil
        end
        receiver_type =
          case subject
          when ::Parfe::TypeChecker::Types::Refinement
            return accessor_of(subject.base, name, modelled, depth - 1)
          when ::Parfe::TypeChecker::Types::Alias
            return accessor_of(@definitions.expand(subject), name, modelled, depth - 1)
          when ::Parfe::TypeChecker::Types::Union
            # The objects of a class that differ in who changes them, as a new array and a frozen one, whose state is
            # read where it is, as the frozen one keeps its state
            first = subject.types[0]
            same = first.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && subject.types.all? do |member|
              member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == first.name && member.arguments == first.arguments
            end
            fixed = subject.types.find { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && [:frozen, :freezing, :view].freeze.include?(member.ownership) }
            ownership = name == :keys && fixed.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? fixed.ownership : nil
            return same && first.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? accessor_of(first.with(ownership: ownership), name, modelled, depth - 1) : nil
          when ::Parfe::TypeChecker::Types::Tuple
            # A tuple is a frozen array of its members
            ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [::Parfe::TypeChecker::Types.union(subject.types)].freeze, ownership: :frozen)
          else
            subject
          end
        unless receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return nil
        end
        @subtyping.ancestors(receiver_type).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          declared_model = definition && modelled ? definition.models[name] : nil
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
            field_type = ::Parfe::TypeChecker::Types.substitute(found.type, mapping)
            member = declared_model.member
            if declared && member
              # `model keys = @values->keys` is the model of the object of the instance variable
              inner = accessor_of(field_type, member, true, depth - 1)
              return inner ? ::Parfe::TypeChecker::Accessor.new(family: family, type: ::Parfe::TypeChecker::Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            if declared && element_type(declared) && element_type(found.type).nil?
              # A sequence is the elements of the `Array` of the instance variable
              inner = accessor_of(field_type, :elements, true, depth - 1)
              return inner ? ::Parfe::TypeChecker::Accessor.new(family: family, type: ::Parfe::TypeChecker::Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            if declared && map_types(declared) && map_types(found.type).nil?
              # A map is the entries of the `Hash` of the instance variable
              inner = accessor_of(field_type, :entries, true, depth - 1)
              return inner ? ::Parfe::TypeChecker::Accessor.new(family: family, type: ::Parfe::TypeChecker::Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            if declared && set_members(declared) && set_members(found.type).nil?
              # A set is the members of the `Set` of the instance variable
              inner = accessor_of(field_type, :elements, true, depth - 1)
              return inner ? ::Parfe::TypeChecker::Accessor.new(family: family, type: ::Parfe::TypeChecker::Types.substitute(declared, mapping), model: true, inner: inner) : nil
            end
            return ::Parfe::TypeChecker::Accessor.new(family: family, type: field_type, model: true)
          end
          if definition && declared_model && declared && observed?(definition.name)
            # A model of a class of `extern` is an observer of the states of its objects, as the elements of an `Array`
            function = "#{definition.name.join("::".freeze)}##{name}"
            @values.declare_observer(function, declared)
            state = state_family(definition.name)
            fixed = frozen_ownership?(receiver_type.ownership) ? @values.frozen_version(state) : nil
            mapping = @subtyping.mapping(definition.type_parameters, ancestor.arguments)
            keys = ancestor.arguments[0] || ::Parfe::TypeChecker::Types::Unknown.new()
            # A hash finds a frozen array of integers and symbols by its elements, which are the keys of its entries
            content = definition.name == [:Hash].freeze && name == :entries ? ::Parfe::TypeChecker::Types.content_key(keys) : nil
            if content
              values = ancestor.arguments[1] || ::Parfe::TypeChecker::Types::Unknown.new()
              return ::Parfe::TypeChecker::Accessor.new(family: state, type: map_type(content, values), observer: function, fixed: fixed, model: true)
            end
            if (definition.name == [:Hash].freeze && name == :entries) || (definition.name == [:Set].freeze && name == :elements)
              @hash_keys << keys
            end
            if definition.name == [:Hash].freeze && name == :keys && [:frozen, :freezing, :view].freeze.include?(receiver_type.ownership)
              # Two frozen hashes with the same entries are one value, whatever the order of their keys
              return nil
            end
            if definition.name == [:Hash].freeze && name == :keys
              # A key whose value is nil is one of the keys, and not of the entries, which the contracts read
              @hash_keys << keys
              @hash_values << (ancestor.arguments[1] || ::Parfe::TypeChecker::Types::Unknown.new())
            end
            return ::Parfe::TypeChecker::Accessor.new(family: state, type: ::Parfe::TypeChecker::Types.substitute(declared, mapping), observer: function, fixed: fixed, model: true)
          end
          method = definition && !modelled ? definition.methods[name] : nil
          attribute = method ? method.attribute : nil
          if definition && method
            if observed?(definition.name) && observer?(method)
              function = "#{definition.name.join("::".freeze)}##{name}"
              value_type = method.overloads.fetch(0).return_type
              @values.declare_observer(function, value_type)
              state = state_family(definition.name)
              fixed = frozen_ownership?(receiver_type.ownership) ? @values.frozen_version(state) : nil
              return ::Parfe::TypeChecker::Accessor.new(family: state, type: value_type, observer: function, fixed: fixed)
            end
            if attribute.nil? || name.to_s.end_with?("=".freeze)
              return nil
            end
            mapping = @subtyping.mapping(definition.type_parameters, ancestor.arguments)
            value_type = ::Parfe::TypeChecker::Types.substitute(method.overloads.fetch(0).return_type, mapping)
            if attribute.to_s.start_with?("@".freeze)
              family = instance_family(definition.name, attribute)
              return family ? ::Parfe::TypeChecker::Accessor.new(family: family, type: value_type) : nil
            end
            family = field_family(definition.name, attribute)
            @values.declare_family(::Parfe::TypeChecker::Family.new(name: family, type: method.overloads.fetch(0).return_type, mutable: false))
            return ::Parfe::TypeChecker::Accessor.new(family: family, type: value_type)
          end
        end
        # An object of a module has the fields of the class that the module says by `self :: T`
        mixer = @subtyping.mixer(receiver_type)
        mixer ? accessor_of(mixer, name, modelled, depth - 1) : nil
      end

      # The name of the field of the `data` at the path in the queries, as `Ledger::Entry.kind`. That of a `model data` at
      # the top is `::str.len`, as `str.len` is a function of Z3.
      private def field_family(path, name)
        written = "#{path.join("::".freeze)}.#{name}"
        path.size == 1 && @definitions.model_data?(path) ? "::#{written}" : written
      end

      # The condition that an `Array` or a `String` has an element at the index, which counts from the first or, when
      # it is negative, from the last: `-size ≤ index < size`. Without an index, it is that it has a first and a last
      # element: `size > 0`. It is nil for a type whose `size` is not an observer.
      def within_size(subject, object, index, state)

        size = accessor(subject, :size)
        unless size && size.observer
          return nil
        end
        count = ::Parfe::TypeChecker::SMT.number_of(size.read(state, object))
        unless index
          return ::Parfe::TypeChecker::SMT.apply("<".freeze, [::Parfe::TypeChecker::SMT.number(0), count].freeze)
        end
        number = ::Parfe::TypeChecker::SMT.number_of(index)
        ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.apply("-".freeze, [count].freeze), number].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [number, count].freeze)].freeze)
      end

      # --- Formulas

      # Reports the errors of a formula of a method without a body, which the calls of the method read. A product and
      # a quotient of two parameters are not errors there: a call that gives a literal for one reads them.
      def check_declared_formula(node, scope)

        @declaring = true
        formula(node, scope, ::Parfe::Shared::Table.new())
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

        bound = value(node, scope, ::Parfe::Shared::Table.new())
        unless bound
          return nil
        end
        element = element_type(bound.type)
        if element
          elements = ::Parfe::TypeChecker::SMT.sequence_of(bound.term)
          index = ::Parfe::TypeChecker::SMT.number_of(fresh("index".freeze, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)))
          within = ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), index].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [index, ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [elements].freeze)].freeze)].freeze)
          return [element, ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [elements, index].freeze), within].freeze
        end
        members = set_members(bound.type)
        if members
          found = members_of(bound, node)
          unless found
            return nil
          end
          array, _ = found
          member = fresh("member".freeze, members)
          return [members, member, ::Parfe::TypeChecker::SMT.apply("select".freeze, [array, member].freeze)].freeze
        end
        mapped = map_types(bound.type)
        if mapped
          keys, values = mapped
          value = ::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(bound.term), fresh("key".freeze, keys)].freeze)
          return [values, value, ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(value, nil_value))].freeze
        end
        [bound.type, bound.term, nil].freeze
      end

      # That `given` is what the block of a method of the program is given, as its `blk takes` says, of the term of the
      # state of the scope, where the method begins: an element of a sequence, a member of a set, the value of a key
      # that a map has, or the value of another term, or nil after reporting an error.
      def given_goal(node, scope, given)

        bound = value(node, scope, ::Parfe::Shared::Table.new())
        unless bound
          return nil
        end
        if element_type(bound.type)
          elements = ::Parfe::TypeChecker::SMT.sequence_of(bound.term)
          variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
          return ::Parfe::TypeChecker::SMT::Quantifier.new(
            kind: :exists, variable: variable, low: ::Parfe::TypeChecker::SMT.number(0), high: ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [elements].freeze),
            body: ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [elements, variable].freeze), given)
          )
        end
        if set_members(bound.type)
          found = members_of(bound, node)
          unless found
            return nil
          end
          array, _member_type = found
          return ::Parfe::TypeChecker::SMT.apply("select".freeze, [array, given].freeze)
        end
        mapped = map_types(bound.type)
        if mapped
          key_type, _value_type = mapped
          map = ::Parfe::TypeChecker::SMT.map_of(bound.term)
          keys = ::Parfe::TypeChecker::SMT.apply("map.keys".freeze, [map].freeze)
          key = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
          @set_members[keys] = key_type
          return ::Parfe::TypeChecker::SMT::Quantifier.new(kind: :exists, variable: key, set: keys, body: ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("select".freeze, [map, key].freeze), given))
        end
        ::Parfe::TypeChecker::SMT.equality(bound.term, given)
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
        when ::Parfe::AST::Spec::Binary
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
          @path << (operator == :"∨" ? ::Parfe::TypeChecker::SMT.negation(left) : operator == :"⇔" ? ::Parfe::TypeChecker::SMT.truth : left)
          right = formula(node.right, right_scope, labels)
          @path.pop
          unless right
            return nil
          end
          case operator
          when :"∧" then ::Parfe::TypeChecker::SMT.conjunction([left, right].freeze)
          when :"∨" then ::Parfe::TypeChecker::SMT.disjunction([left, right].freeze)
          when :"⇒" then ::Parfe::TypeChecker::SMT.implication(left, right)
          else ::Parfe::TypeChecker::SMT.equality(left, right)
          end
        when ::Parfe::AST::Spec::Unary
          unless node.operator == :"¬"
            return unsupported(node)
          end
          operand = formula(node.operand, scope, labels)
          operand ? ::Parfe::TypeChecker::SMT.negation(operand) : nil
        when ::Parfe::AST::Spec::Comparison
          string = given ? given_string(node, scope, labels) : nil
          string || comparison(node, scope, labels)
        when ::Parfe::AST::Spec::Is
          subject = value(node.subject, scope, labels)
          path = class_path(node.type, scope)
          subject && path ? instance_of(path, subject.term) : nil
        when ::Parfe::AST::Spec::If
          test = formula(node.condition, scope, labels)
          unless test
            return nil
          end
          then_scope = narrow(node.condition, true, scope, labels)
          else_scope = narrow(node.condition, false, scope, labels)
          @given = given
          @path << test
          then_branch = formula(node.then_branch, then_scope, labels)
          @path.pop
          @given = given
          @path << ::Parfe::TypeChecker::SMT.negation(test)
          else_branch = formula(node.else_branch, else_scope, labels)
          @path.pop
          then_branch && else_branch ? ::Parfe::TypeChecker::SMT.condition(test, then_branch, else_branch) : nil
        when ::Parfe::AST::Spec::Let
          inner = let_scope(node, scope, labels)
          unless inner
            return nil
          end
          @given = given
          formula(node.body, inner, let_labels(node, inner, labels))
        when ::Parfe::AST::Spec::Literal
          literal = node.value
          if literal == true
            return ::Parfe::TypeChecker::SMT.truth
          end
          if literal == false
            return ::Parfe::TypeChecker::SMT.falsity
          end
          error("`#{node.location.text}` is not a condition", node.location)
          nil
        when ::Parfe::AST::Spec::Quantifier
          quantifier(node, node.binders, scope, labels, given)
        when ::Parfe::AST::Spec::Variable, ::Parfe::AST::Spec::InstanceVariable, ::Parfe::AST::Spec::Result, ::Parfe::AST::Spec::Post, ::Parfe::AST::Spec::Call, ::Parfe::AST::Spec::Sum,
             ::Parfe::AST::Spec::Data
          function = node.is_a?(::Parfe::AST::Spec::Call) ? block_function(node, scope) : nil
          # A block that gives a string holds of every value
          if function && function.text && node.is_a?(::Parfe::AST::Spec::Call) && block_string(function, node, scope, labels)
            return ::Parfe::TypeChecker::SMT.truth
          end
          bound = value(node, scope, labels)
          unless bound
            return nil
          end
          unless @subtyping.subtype?(bound.type, ::Parfe::TypeChecker::Types::Bool.new())
            # A block holds of a value where what it gives is neither `nil` nor `false`, as Ruby reads it
            if node.is_a?(::Parfe::AST::Spec::Call) && block_function(node, scope)
              return truthy(bound.term)
            end
            written = node.is_a?(::Parfe::AST::Spec::Data) || (node.is_a?(::Parfe::AST::Spec::Call) && !@definitions.written_type(node, scope.type_context.scopes).nil?)
            hint = node.is_a?(::Parfe::AST::Spec::Sum) || written ? "".freeze : ": compare it, as `#{node.location.text} ≠ nil`"
            error("`#{node.location.text}` is `#{bound.type}`, which is not a condition#{hint}", node.location)
            return nil
          end
          term = bound.term
          # A formula that is a value, as a measure of `bool`, is the formula
          if term.is_a?(::Parfe::TypeChecker::SMT::Apply) && term.function == "ite".freeze && term.arguments[1] == true_value && term.arguments[2] == false_value
            return term.arguments.fetch(0)
          end
          ::Parfe::TypeChecker::SMT.equality(term, true_value)
        else
          unsupported(node)
        end
      end

      # `x = nil`, `x ≠ :paid`, `0 ≤ i < n`, and their chains. The order is of integers.
      private def comparison(node, scope, labels)

        operands = ::Array.new()
        node.operands.each do |operand|
          bound = value(operand, scope, labels)
          unless bound
            return nil
          end
          operands << bound
        end
        relations = ::Array.new()
        node.operators.each_with_index do |operator, index|
          left = operands.fetch(index)
          right = operands.fetch(index + 1)
          case operator
          when :"="
            unless compared_texts?(left, right, node.operands.fetch(index), node.operands.fetch(index + 1))
              return nil
            end
            @compared << [left.type, right.type].freeze
            relations << (from_block?(node, scope) ? ::Parfe::TypeChecker::SMT.equality(left.term, right.term) : value_equality(left, right))
          when :"≠"
            unless compared_texts?(left, right, node.operands.fetch(index), node.operands.fetch(index + 1))
              return nil
            end
            @compared << [left.type, right.type].freeze
            relations << ::Parfe::TypeChecker::SMT.negation(from_block?(node, scope) ? ::Parfe::TypeChecker::SMT.equality(left.term, right.term) : value_equality(left, right))
          else
            left_number = integer_number(left, node.operands.fetch(index))
            right_number = integer_number(right, node.operands.fetch(index + 1))
            unless left_number && right_number
              return nil
            end
            function =
              case operator
              when :< then "<".freeze
              when :"≤" then "<=".freeze
              when :> then ">".freeze
              else ">=".freeze
              end
            relations << ::Parfe::TypeChecker::SMT.apply(function, [left_number, right_number].freeze)
          end
        end
        ::Parfe::TypeChecker::SMT.conjunction(relations)
      end

      # Whether the comparison is of what a block gives, as `result->elements[i] = blk(elements[i])` of a method of
      # `extern`, which says that the two are one object
      private def from_block?(node, scope)
        node.operands.any? { |operand| operand.is_a?(::Parfe::AST::Spec::Call) && !block_function(operand, scope).nil? }
      end

      # `=` of the two, which compares two frozen arrays, sets, or hashes by what they have. What the values of the
      # elements are is said of those that a query names, `content_facts`, so `=` of two that read the variable of a
      # quantifier is of the elements themselves.
      private def value_equality(left, right)

        unless members(left.type).any? { |member| content_member?(member) } && members(right.type).any? { |member| content_member?(member) }
          return ::Parfe::TypeChecker::SMT.equality(left.term, right.term)
        end
        whole = contents(left.term, left.type)
        other = contents(right.term, right.type)
        unless ::Parfe::TypeChecker::SMT.bound?(whole) || ::Parfe::TypeChecker::SMT.bound?(other)
          return ::Parfe::TypeChecker::SMT.equality(whole, other)
        end
        unless whole.is_a?(::Parfe::TypeChecker::SMT::Apply) && other.is_a?(::Parfe::TypeChecker::SMT::Apply) && whole.function.start_with?("frozen.".freeze) && whole.function == other.function
          return ::Parfe::TypeChecker::SMT.equality(whole, other)
        end
        ::Parfe::TypeChecker::SMT.equality(whole.arguments.fetch(0), other.arguments.fetch(0))
      end

      # The number of an integer, of the sort `Int`: `x + 1`, `2 * x`, `x / 2`, `x % 2`, and `-x`. A multiplication
      # needs an integer literal on one side, and a division a positive integer literal on the right.
      private def number(node, scope, labels)


        case node
        when ::Parfe::AST::Spec::Literal
          literal = node.value
          if literal.is_a?(::Integer)
            return ::Parfe::TypeChecker::SMT.number(literal)
          end
        when ::Parfe::AST::Spec::Unary
          if node.operator == :-
            operand = number(node.operand, scope, labels)
            unless operand
              return nil
            end
            return operand.is_a?(::Parfe::TypeChecker::SMT::Number) ? ::Parfe::TypeChecker::SMT.number(-operand.value) : ::Parfe::TypeChecker::SMT.apply("-".freeze, [operand].freeze)
          end
        when ::Parfe::AST::Spec::Binary
          operator = node.operator
          if operator == :+ || operator == :- || operator == :* || operator == :/ || operator == :%
            left = number(node.left, scope, labels)
            right = number(node.right, scope, labels)
            unless left && right
              return nil
            end
            case operator
            when :+, :-
              return ::Parfe::TypeChecker::SMT.apply(operator.to_s, [left, right].freeze)
            when :*
              unless left.is_a?(::Parfe::TypeChecker::SMT::Number) || right.is_a?(::Parfe::TypeChecker::SMT::Number) || @declaring
                error("`#{node.location.text}` is not linear: one side of `*` must be an integer literal", node.location)
                return nil
              end
              return ::Parfe::TypeChecker::SMT.apply("*".freeze, [left, right].freeze)
            else
              unless (right.is_a?(::Parfe::TypeChecker::SMT::Number) && right.value > 0) || @declaring
                error("`#{node.location.text}` divides by what is not a positive integer literal", node.location)
                return nil
              end
              return ::Parfe::TypeChecker::SMT.apply(operator == :/ ? "div".freeze : "mod".freeze, [left, right].freeze)
            end
          end
        end
        bound = value(node, scope, labels)
        bound ? integer_number(bound, node) : nil
      end

      # The number of the value, which must be an integer
      private def integer_number(bound, node)
        integer = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
        if @subtyping.subtype?(bound.type, integer)
          return ::Parfe::TypeChecker::SMT.number_of(bound.term)
        end
        text = node.location.text
        others = members(bound.type).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
        if others.size < members(bound.type).size && @subtyping.subtype?(::Parfe::TypeChecker::Types.union(others), integer)
          error("`#{text}` can be nil, which is not an integer: write `#{text} ≠ nil ⇒` before it", node.location)
        else
          error("`#{text}` is `#{bound.type}`, which is not an integer", node.location)
        end
        nil
      end

      # Whether the node is arithmetic, whose value is an integer
      private def arithmetic?(node)
        case node
        when ::Parfe::AST::Spec::Unary
          node.operator == :-
        when ::Parfe::AST::Spec::Binary
          [:+, :-, :*, :/, :%].freeze.include?(node.operator)
        else
          false
        end
      end

      # The types of the values that both narrow, each of which is of one or of the other
      private def either_type(left, right); left.freeze; right.freeze
        either = ::Hash.new()
        left.each do |term, subject|
          other = right[term]
          if other
            either[term] = ::Parfe::TypeChecker::Types.union([subject, other].freeze)
          end
        end
        either
      end

      # The scope where the condition is true, or false, with the types that it narrows: `x ≠ nil` and `x is C`, with
      # `∧`, `∨`, and `¬`: `x is C ∨ x is D` narrows `x` to `C | D`, and `x :: C | D` is a `D` where `x is C` is false
      private def narrow(node, truthy, scope, labels)


        case node
        when ::Parfe::AST::Spec::Comparison
          operator = node.operators[0]
          left = node.operands[0]
          right = node.operands[1]
          if node.operators.size == 1 && left && right && (left.is_a?(::Parfe::AST::Spec::Nil) || right.is_a?(::Parfe::AST::Spec::Nil))
            subject = left.is_a?(::Parfe::AST::Spec::Nil) ? right : left
            if (operator == :"≠") == truthy
              bound = narrowed_value(subject, scope, labels)
              if bound
                narrowed = ::Parfe::TypeChecker::Types.union(members(bound.type).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) })
                return scope.with(narrowed: scope.narrowed.merge({ bound.term => narrowed }.freeze))
              end
            end
          end
          scope
        when ::Parfe::AST::Spec::Is
          bound = narrowed_value(node.subject, scope, labels)
          path = class_path(node.type, scope)
          unless bound && path
            return scope
          end
          tested = ::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze)
          if truthy
            return scope.with(narrowed: scope.narrowed.merge({ bound.term => tested }.freeze))
          end
          # The members of the class of the test, and of those that inherit it, are left out
          all = @subtyping.opened(bound.type)
          left = all.reject { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @subtyping.ancestors(member).any? { |ancestor| ancestor.name == path } }
          left.empty? || left.size == all.size ? scope : scope.with(narrowed: scope.narrowed.merge({ bound.term => ::Parfe::TypeChecker::Types.union(left) }.freeze))
        when ::Parfe::AST::Spec::Binary
          if (node.operator == :"∧" && truthy) || (node.operator == :"∨" && !truthy)
            return narrow(node.right, truthy, narrow(node.left, truthy, scope, labels), labels)
          end
          if node.operator == :"∨" || node.operator == :"∧"
            # One of the two is so, and the right one is read where the left one is not
            left = narrow(node.left, truthy, scope, labels)
            right = narrow(node.right, truthy, narrow(node.left, !truthy, scope, labels), labels)
            return scope.with(narrowed: either_type(left.narrowed, right.narrowed))
          end
          if (node.operator == :"∈") == truthy && (node.operator == :"∈" || node.operator == :"∉")
            # The value of a key of a map is not nil
            map = narrowed_value(node.right, scope, ::Parfe::Shared::Table.new())
            entries = map ? map_types(map.type) : nil
            key = entries ? narrowed_value(node.left, scope, ::Parfe::Shared::Table.new()) : nil
            if map && entries && key
              _keys, values = entries
              looked = ::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(map.term), key.term].freeze)
              return scope.with(narrowed: scope.narrowed.merge({ looked => values }.freeze))
            end
          end
          scope
        when ::Parfe::AST::Spec::Unary
          node.operator == :"¬" ? narrow(node.operand, !truthy, scope, labels) : scope
        when ::Parfe::AST::Spec::Let
          # The types are of the terms, so what the body narrows by the name is narrowed after it, where the name is not
          collecting = @collecting
          @collecting = nil
          inner = let_scope(node, scope, ::Parfe::Shared::Table.new())
          @collecting = collecting
          inner ? scope.with(narrowed: narrow(node.body, truthy, inner, ::Parfe::Shared::Table.new()).narrowed) : scope
        else
          scope
        end
      end

      # The value of a term of a condition, which is read again to narrow its type: what is to be proved of it is where the
      # condition is read
      private def narrowed_value(node, scope, labels)

        collecting = @collecting
        @collecting = nil
        found = value(node, scope, labels)
        @collecting = collecting
        found
      end

      # The scope of the body of `let x = e in φ`, where `x` is the term `e` in the state where it is written, or nil
      # after reporting an error
      private def let_scope(node, scope, labels)

        # A formula that is read for a call has its error where it is written
        if scope.variables.key?(node.name) && !scope.called
          error("`#{node.name}` is already a name here: write another name", node.name_location)
          return nil
        end
        bound = value(node.value, scope, labels)
        bound ? scope.with(variables: scope.variables.merge({ node.name => bound }.freeze)) : nil
      end

      # The values in the body of a `let` that are shown where a proof breaks: with those around it, unless the name is
      # that of another value there, as of another `let`, whose terms are written as those of this one
      private def let_labels(node, inner, labels)
        name = node.name.to_s
        shown = labels.key?(name) ? labels[name] : nil
        bound = inner.variables[node.name]
        shown.nil? || (bound && shown == bound.term) ? labels : ::Parfe::Shared::Table.new()
      end

      # A variable, an instance variable, a path of readers, `self`, `result`, `x′`, `nil`, `true`, `false`, or a symbol
      private def value(node, scope, labels)


        found =
          case node
          when ::Parfe::AST::Spec::Variable
            variable = scope.variables[node.name]
            receiver = scope.receiver
            # A name that is not a variable is a model or a reader of `self`, as `size` in the contracts of `Array`
            reader = variable.nil? && receiver ? own_accessor(receiver.type, node.name) : nil
            defined = variable.nil? && receiver && reader.nil? ? defined_method(receiver.type, node.name) : nil
            # `self` of a module that says `self :: A | B` has what each of the two has
            common = variable.nil? && receiver && reader.nil? && defined.nil? ? own_common(receiver, node, scope) : nil
            if common
              common
            elsif receiver && reader
              if reader.model
                @ghost_reads += 1
              end
              ::Parfe::TypeChecker::Bound.new(term: reader.read(scope.state, receiver.term), type: reader.type)
            elsif receiver && defined
              method_value(defined, receiver, [].freeze, node, scope, labels)
            else
              measure_definition = variable.nil? ? @definitions.resolve_measure(node.name, scope.type_context.scopes) : nil
              if measure_definition
                measure_value(measure_definition, [].freeze, node, scope, labels)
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
          when ::Parfe::AST::Spec::InstanceVariable
            if node.receiver
              return unsupported_value(node)
            end
            # The instance variable of a refinement is its value
            scope.variables[node.name] || field_value(node.name, node.location, scope)
          when ::Parfe::AST::Spec::Self
            receiver = scope.receiver
            if receiver.nil? || receiver.type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
              error("`self` is not an object of a class here".freeze, node.location)
              return nil
            end
            receiver
          when ::Parfe::AST::Spec::Constant
            error("`#{node.location.text}` is a class, which is not a value of a formula", node.location)
            return nil
          when ::Parfe::AST::Spec::Call
            path_value(node, scope, labels)
          when ::Parfe::AST::Spec::Result
            bound = scope.result
            unless bound
              error("`result` is only in `ensures`".freeze, node.location)
            end
            bound
          when ::Parfe::AST::Spec::Post
            post = scope.post
            unless post
              error("`′` is only in `ensures`".freeze, node.location)
              return nil
            end
            # The name of a parameter hides that of a model, so `capacity′ = capacity` would say nothing
            subject = node.subject
            if subject.is_a?(::Parfe::AST::Spec::Variable) && scope.variables.key?(subject.name)
              receiver = scope.receiver
              modelled = receiver && model_accessor(receiver.type, subject.name)
              hidden = modelled || (receiver && (accessor(receiver.type, subject.name) || defined_method(receiver.type, subject.name)))
              hint = hidden ? "`self#{modelled ? "->".freeze : ".".freeze}#{subject.name}′` for that of `self`" : "`#{subject.name}`, or `′` after what is read of it, as `xs.size′`"
              error("`#{subject.name}′` is the variable `#{subject.name}`, which does not change: write #{hint}", node.location)
              return nil
            end
            # What the subject reads is of the state after, which its text without `′` does not say
            value(node.subject, scope.with(state: post, post: nil), ::Parfe::Shared::Table.new())
          when ::Parfe::AST::Spec::Nil
            ::Parfe::TypeChecker::Bound.new(term: nil_value, type: ::Parfe::TypeChecker::Types::Nil.new())
          when ::Parfe::AST::Spec::Literal
            literal = node.value
            case literal
            when true
              ::Parfe::TypeChecker::Bound.new(term: true_value, type: ::Parfe::TypeChecker::Types::Literal.new(value: true))
            when false
              ::Parfe::TypeChecker::Bound.new(term: false_value, type: ::Parfe::TypeChecker::Types::Literal.new(value: false))
            when ::Symbol
              ::Parfe::TypeChecker::Bound.new(term: symbol_value(literal), type: ::Parfe::TypeChecker::Types::Literal.new(value: literal))
            when ::Integer
              ::Parfe::TypeChecker::Bound.new(term: integer_value(literal), type: ::Parfe::TypeChecker::Types::Literal.new(value: literal))
            when ::String
              @ghost_reads += 1
              text = text_value(literal)
              unless text
                error("`#{node.location.text}` has a character that is not supported in contracts yet", node.location)
                return nil
              end
              ::Parfe::TypeChecker::Bound.new(term: text, type: text_type)
            else
              return unsupported_value(node)
            end
          when ::Parfe::AST::Spec::If
            test = formula(node.condition, scope, labels)
            unless test
              return nil
            end
            then_scope = narrow(node.condition, true, scope, labels)
            else_scope = narrow(node.condition, false, scope, labels)
            @path << test
            then_branch = value(node.then_branch, then_scope, labels)
            @path.pop
            @path << ::Parfe::TypeChecker::SMT.negation(test)
            else_branch = value(node.else_branch, else_scope, labels)
            @path.pop
            unless then_branch && else_branch
              return nil
            end
            return ::Parfe::TypeChecker::Bound.new(
              term: ::Parfe::TypeChecker::SMT.condition(test, then_branch.term, else_branch.term), type: branches_type(then_branch.type, else_branch.type)
            )
          when ::Parfe::AST::Spec::Let
            inner = let_scope(node, scope, labels)
            return inner ? value(node.body, inner, let_labels(node, inner, labels)) : nil
          when ::Parfe::AST::Spec::Sequence
            sequence_literal(node, scope, labels)
          when ::Parfe::AST::Spec::Map
            map_literal(node, scope, labels)
          when ::Parfe::AST::Spec::Set
            set_literal(node, scope, labels)
          when ::Parfe::AST::Spec::EmptySet
            @ghost_reads += 1
            ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.set(::Parfe::TypeChecker::SMT.empty_set), type: set_type(::Parfe::TypeChecker::Types.union([].freeze)))
          when ::Parfe::AST::Spec::Comprehension
            comprehension(node, scope, labels)
          when ::Parfe::AST::Spec::Entries
            entries_comprehension(node, scope, labels)
          when ::Parfe::AST::Spec::Data
            data_value(node.type, node.arguments, node.location, node.created, scope, labels)
          when ::Parfe::AST::Spec::Sum
            added = summation(node, node.binders, scope, labels)
            unless added
              return nil
            end
            # The quantifiers of a query are written before its sums, for the indexes it has then
            if ::Parfe::TypeChecker::SMT.quantified?(added)
              error("`∀`, `∃`, and `∈` are not supported in `Σ` yet".freeze, node.location)
              return nil
            end
            return ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.integer(added), type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze))
          when ::Parfe::AST::Spec::Unary, ::Parfe::AST::Spec::Binary
            if node.is_a?(::Parfe::AST::Spec::Binary) && (node.operator == :"∪" || node.operator == :"∩")
              return set_operation(node, scope, labels)
            end
            unless arithmetic?(node)
              return unsupported_value(node)
            end
            if node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == :+
              return sum(node, scope, labels)
            end
            if node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == :-
              removed = removal(node, scope, labels)
              case removed
              when ::Parfe::TypeChecker::Bound
                return removed
              when nil
                return nil
              end
            end
            computed = number(node, scope, labels)
            return computed ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.integer(computed), type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)) : nil
          else
            return unsupported_value(node)
          end
        unless found
          return nil
        end
        # A sequence is not shown with the values that break a proof
        written = node.is_a?(::Parfe::AST::Spec::Sequence) || node.is_a?(::Parfe::AST::Spec::Comprehension) || node.is_a?(::Parfe::AST::Spec::Entries) || node.is_a?(::Parfe::AST::Spec::Data) ||
          node.is_a?(::Parfe::AST::Spec::Map) || node.is_a?(::Parfe::AST::Spec::Set) || node.is_a?(::Parfe::AST::Spec::EmptySet) ||
          (node.is_a?(::Parfe::AST::Spec::Call) && !@definitions.written_type(node, scope.type_context.scopes).nil?)
        if !node.is_a?(::Parfe::AST::Spec::Nil) && !node.is_a?(::Parfe::AST::Spec::Literal) && !written
          # `result` of the formula of a method is not written
          labels[node.is_a?(::Parfe::AST::Spec::Result) ? "result".freeze : node.location.text.freeze] = found.term
        end
        narrowed = scope.narrowed[found.term]
        narrowed && !disjoint?(found.type, narrowed) ? found.with(type: narrowed) : found
      end

      # Whether no value is of both types, as of `Leaf` and `Pair`: a condition narrows the type of `result`, and the
      # value that a method returns can be a parameter, whose type is another one, where the condition does not hold
      private def disjoint?(one, other)
        left = members(one)
        right = members(other)
        !left.empty? && !right.empty? && left.all? do |member|
          right.all? { |found| only_class?(member) && only_class?(found) && !@subtyping.subtype?(member, found) && !@subtyping.subtype?(found, member) }
        end
      end

      # Whether the type is nil, a boolean, a literal, or a class, which has no object of another class that does not
      # inherit it, as a module and an interface can
      private def only_class?(subject)
        case subject
        when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Bool, ::Parfe::TypeChecker::Types::Literal
          true
        when ::Parfe::TypeChecker::Types::ClassInstance
          definition = @definitions.class_definition(subject.name)
          definition ? definition.kind == :class || definition.kind == :data : false
        else
          false
        end
      end

      # `@x`, the instance variable of `self` in the state
      private def field_value(name, location, scope)
        receiver = scope.receiver
        receiver_type = receiver ? receiver.type : nil
        family = receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? instance_family(receiver_type.name, name) : nil
        found = family ? @values.family(family) : nil
        unless receiver && family && found
          error("`#{name}` is not declared in the class", location)
          return nil
        end
        ::Parfe::TypeChecker::Bound.new(term: scope.state.read(family, receiver.term), type: found.type)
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
          written = @definitions.written_type(node, scope.type_context.scopes)
          if written
            return data_value(written, node.arguments, node.location, false, scope, labels)
          end
          measure_definition = @definitions.resolve_measure(node.name, scope.type_context.scopes)
          unless measure_definition
            variable = scope.variables[node.name]
            if variable && variable.type.is_a?(::Parfe::TypeChecker::Types::Function)
              # The block of a method of the program is not a formula for its callers, whose proofs it would bind
              return block_value(::Parfe::TypeChecker::BlockFunction.new(), node, scope, labels)
            end
            error("`#{node.name}` is not a measure", node.name_location)
            return nil
          end
          return measure_value(measure_definition, node.arguments, node, scope, labels)
        end
        called_class = class_receiver(receiver, scope)
        if called_class
          defined = node.model ? nil : defined_method(called_class.type, node.name)
          unless defined
            error("`#{node.name}` is not a method of `#{receiver.location.text}` with a formula", node.name_location)
            return nil
          end
          if defined.method.visibility == :private && !receiver.is_a?(::Parfe::AST::Spec::Self)
            error("`#{node.name}` is private", node.name_location)
            return nil
          end
          return method_value(defined, called_class, node.arguments, node, scope, labels)
        end
        if receiver.is_a?(::Parfe::AST::Spec::Constant)
          return nil
        end
        object = value(receiver, scope, labels)
        unless object
          return nil
        end
        if node.model
          return model_value(node, receiver, object, scope)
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
          return text_call(node, object, scope, labels)
        end
        if node.name == :to_s && node.arguments.empty? && @subtyping.subtype?(object.type, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze))
          @ghost_reads += 1
          return ::Parfe::TypeChecker::Bound.new(term: digits(object.term), type: text_type)
        end
        defined = defined_method(object.type, node.name)
        if defined
          if defined.method.visibility == :private && !receiver.is_a?(::Parfe::AST::Spec::Self)
            error("`#{node.name}` is private", node.name_location)
            return nil
          end
          return method_value(defined, object, node.arguments, node, scope, labels)
        end
        unless node.arguments.empty?
          return common_method(object, node, scope, labels) || unsupported_value(node)
        end
        found = accessor(object.type, node.name)
        unless found
          common = common_read(object.type, node.name, scope.state, object.term, node.name_location)
          unless common
            # `.` is of the methods and of the fields, and `->` of the models, whose value is read after the error, so
            # that all of them are reported
            if model_accessor(object.type, node.name) || common_model(object.type, node.name, scope.state, object.term)
              error("`#{node.name}` is a model of `#{object.type}`: write `#{receiver.location.text}->#{node.name}`", node.name_location)
              return model_value(node, receiver, object, scope)
            end
            error("`#{node.name}` of `#{object.type}` is not a reader, a field of `data`, or a method with a formula", node.name_location)
            return nil
          end
          return common
        end
        ::Parfe::TypeChecker::Bound.new(term: found.read(scope.state, object.term), type: found.type)
      end

      # The class or the module that `receiver` names, `Type` of `Type.union(s, t)`, or `self` in a method of the class,
      # or nil where it is an object, or after reporting an error
      private def class_receiver(receiver, scope)
        case receiver
        when ::Parfe::AST::Spec::Self
          current = scope.receiver
          current && current.type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? current : nil
        when ::Parfe::AST::Spec::Constant
          named = receiver.type
          path = named.arguments.empty? ? @definitions.environment.resolve(named.path, named.absolute, scope.type_context.scopes) : nil
          declaration = path ? @definitions.environment.declaration(path) : nil
          unless path && declaration && (declaration.kind == :class || declaration.kind == :module || declaration.kind == :data)
            error("`#{receiver.location.text}` is not a class or a module, whose methods with formulas a formula calls", receiver.location)
            return nil
          end
          class_object(path)
        end
      end

      # `cart->state`, the model of the object, `object`, that `receiver` writes
      private def model_value(node, receiver, object, scope)

        found = model_accessor(object.type, node.name)
        read = found ? ::Parfe::TypeChecker::Bound.new(term: found.read(scope.state, object.term), type: found.type) : common_model(object.type, node.name, scope.state, object.term)
        unless read
          hint = accessor(object.type, node.name) || defined_method(object.type, node.name) ? ": write `#{receiver.location.text}.#{node.name}`" : "".freeze
          if node.name == :keys && model_accessor(object.type, :entries)
            error("the order of the keys of `#{receiver.location.text}` is not of its value: `#{object.type}` can be a frozen `Hash`, which is the map `#{receiver.location.text}->entries`, whose keys have no order", node.name_location)
            return nil
          end
          error("`#{node.name}` is not a model of `#{object.type}`#{hint}", node.name_location)
          return nil
        end
        @ghost_reads += 1
        read
      end

      # The model that each class of a union has, of the object in the state, or nil where one does not have it
      private def common_model(subject, name, locals, object)

        all = having(subject, name)
        classes = all.filter_map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member : nil }.freeze
        unless classes.size > 1 && classes.size == all.size
          return nil
        end
        found = ::Array.new()
        classes.each do |member|
          read = model_accessor(member, name)
          unless read
            return nil
          end
          found << ::Parfe::TypeChecker::Bound.new(term: read.read(locals, object), type: read.type)
        end
        chosen(classes, found.freeze, object)
      end

      # What the name alone reads of `self` where its class is one of some: the model or the reader that each has
      private def own_common(receiver, node, scope)

        read = common_model(receiver.type, node.name, scope.state, receiver.term)
        if read
          @ghost_reads += 1
        end
        read || common_read(receiver.type, node.name, scope.state, receiver.term, node.location)
      end

      # The members of the type, where a module that does not have the name, and says the type of its objects by
      # `self :: T`, is the members of `T`
      private def having(subject, name, depth = ::Parfe::TypeChecker::Verifier::DEPTH)

        found = plain_members(subject)
        if depth <= 0
          return found
        end
        found.flat_map do |member|
          mixer = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && !names?(member, name) ? @subtyping.mixer(member) : nil
          mixer ? having(mixer, name, depth - 1) : ([member].freeze).dup
        end
      end

      # Whether the class or one of its ancestors has a method or a model of the name
      private def names?(subject, name)
        @subtyping.ancestors(subject).any? do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          definition ? definition.methods.key?(name) || definition.models.key?(name) : false
        end
      end

      # The value that is of the class of the object, of those of the classes
      private def chosen(classes, values, object); classes.freeze; values.freeze
        term = values.fetch(-1).term
        index = classes.size - 2
        while index >= 0

          term = ::Parfe::TypeChecker::SMT.condition(instance_of(classes.fetch(index).name, object), values.fetch(index).term, term)
          index -= 1
        end
        ::Parfe::TypeChecker::Bound.new(term: term, type: ::Parfe::TypeChecker::Types.union(values.map { |each| each.type }))
      end

      # A reader, a field of `data`, or a method with a formula without parameters that each class of a union has, as
      # `size` of `Small | Large`, of the object in the state: its value is that of the class of the object, as `hard`
      # of a `data` that has it as a field and of one that says it with a formula. It is nil where a member is not a
      # class that has it, and where one of the methods is private, or is internal to the implementation and is read at
      # `location` in a specification.
      def common_read(subject, name, locals, object, location)

        all = having(subject, name)
        classes = all.filter_map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member : nil }.freeze
        unless classes.size > 1 && classes.size == all.size
          return nil
        end
        environment = @definitions.environment
        found = ::Array.new()
        classes.each do |member|
          member_accessor = accessor(member, name)
          if member_accessor
            found << ::Parfe::TypeChecker::Bound.new(term: member_accessor.read(locals, object), type: member_accessor.type)
          else
            defined = defined_method(member, name)
            declaration = defined ? defined.method.node : nil
            term = declaration ? declaration.formula : nil
            written = declaration ? declaration.parameters : nil
            declared = defined ? defined.method.overloads.fetch(0) : nil
            unless defined && term && declared && defined.method.visibility == :public && declared.type_parameters.empty?
              return nil
            end
            if written && !(written.requireds.empty? && written.optionals.empty? && written.rest.nil? && written.keywords.empty? && written.keyword_rest.nil? && written.block.nil?)
              return nil
            end
            if environment.implementation_source?(term.location.source) && !environment.implementation_source?(location.source)
              error("`#{name}` of `#{member}` is internal to the implementation, and a specification cannot name it", location)
              return nil
            end
            @path << instance_of(member.name, object)
            value = formula_value(defined, ::Parfe::TypeChecker::Bound.new(term: object, type: member), {}.freeze, locals, location)
            @path.pop
            unless value
              return nil
            end
            found << value
          end
        end
        chosen(classes, found.freeze, object)
      end

      # The classes of a union, where each member is one and it has two or more, and nil of another type
      private def union_classes(subject)
        all = plain_members(subject)
        classes = all.filter_map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member : nil }.freeze
        classes.size > 1 && classes.size == all.size ? (classes).freeze : (nil).freeze
      end

      # The value of the class of the object, of the values of the classes of a union, one of each
      private def by_class(classes, found, object); classes.freeze
        term = found.fetch(-1).term
        index = classes.size - 2
        while index >= 0

          term = ::Parfe::TypeChecker::SMT.condition(instance_of(classes.fetch(index).name, object), found.fetch(index).term, term)
          index -= 1
        end
        ::Parfe::TypeChecker::Bound.new(term: term, type: ::Parfe::TypeChecker::Types.union(found.map { |each| each.type }))
      end

      # A method with a formula that each class of a union has, of the object and the arguments of a contract, as
      # `t.sub(s)` of `Leaf | Pair`: its value is that of the class of the object. It is nil where a member is not a
      # class that has it, public and with a formula.
      private def common_method(object, node, scope, labels)

        classes = union_classes(object.type)
        unless classes
          return nil
        end
        found = ::Array.new()
        classes.each do |member|
          defined = defined_method(member, node.name)
          declaration = defined ? defined.method.node : nil
          unless defined && declaration && declaration.formula && defined.method.visibility == :public
            return nil
          end
          @path << instance_of(member.name, object.term)
          value = method_value(defined, ::Parfe::TypeChecker::Bound.new(term: object.term, type: member), node.arguments, node, scope, labels)
          @path.pop
          unless value
            return nil
          end
          found << value
        end
        by_class(classes, found, object.term)
      end

      # The same of a call of the code, whose arguments are the values of the parameters of the method of each class,
      # by the name of the class. A method takes them as a formula does: by its required parameters only.
      def common_call(subject, name, variables, locals, object, location)

        classes = union_classes(subject)
        unless classes
          return nil
        end
        environment = @definitions.environment
        found = ::Array.new()
        classes.each do |member|
          defined = defined_method(member, name)
          declaration = defined ? defined.method.node : nil
          term = declaration ? declaration.formula : nil
          written = declaration ? declaration.parameters : nil
          declared = defined ? defined.method.overloads.fetch(0) : nil
          given = variables[member.name]
          unless defined && term && declared && given && defined.method.visibility == :public && declared.type_parameters.empty?
            return nil
          end
          if written && !(written.optionals.empty? && written.rest.nil? && written.keywords.empty? && written.keyword_rest.nil? && written.block.nil?)
            return nil
          end
          if environment.implementation_source?(term.location.source) && !environment.implementation_source?(location.source)
            return nil
          end
          value = formula_value(defined, ::Parfe::TypeChecker::Bound.new(term: object, type: member), given, locals, location)
          unless value
            return nil
          end
          found << value
        end
        by_class(classes, found, object)
      end

      # --- Blocks
      #
      # `blk(x)` in a postcondition of a method of `extern` is what the block of the call gives for `x`: the formula that
      # the expression of the block is, with `x` for its parameter, in the state of the call. A method without `modifies` changes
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
          return @declaring ? ::Parfe::TypeChecker::Bound.new(term: fresh(node.name.to_s, declared.return_type), type: @subtyping.bounded(declared.return_type)) : nil
        end
        reads = @ghost_reads
        compared = @compared.size
        # An expression that compares or joins conditions is a formula, whose value is whether it holds
        compares = body.is_a?(::Parfe::AST::Spec::Comparison) || ((body.is_a?(::Parfe::AST::Spec::Unary) || body.is_a?(::Parfe::AST::Spec::Binary)) && !arithmetic?(body))
        found =
          if compares
            condition = formula(body, inner, ::Parfe::Shared::Table.new())
            condition ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.condition(condition, true_value, false_value), type: ::Parfe::TypeChecker::Types::Bool.new()) : nil
          else
            value(body, inner, ::Parfe::Shared::Table.new())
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
          error("the block `#{node.name}` takes #{expected.size} #{expected.size == 1 ? "argument".freeze : "arguments".freeze}", node.location)
          return nil
        end
        arguments = ::Array.new()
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

        unless node.operators == [:"="].freeze && node.operands.size == 2
          return nil
        end
        left = node.operands.fetch(0)
        right = node.operands.fetch(1)
        left_function = left.is_a?(::Parfe::AST::Spec::Call) ? block_function(left, scope) : nil
        right_function = right.is_a?(::Parfe::AST::Spec::Call) ? block_function(right, scope) : nil
        call = left_function ? left : right
        other = left_function ? right : left
        function = left_function || right_function
        unless function && function.text && call.is_a?(::Parfe::AST::Spec::Call)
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
        string_type = found_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && found_type.name == [:String].freeze ? found_type : ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:String].freeze, arguments: [].freeze)
        read = model_accessor(string_type, :text)
        unless found && read
          return nil
        end
        ::Parfe::TypeChecker::SMT.conjunction([instance_of([:String].freeze, found.term), ::Parfe::TypeChecker::SMT.equality(read.read(scope.state, found.term), text)].freeze)
      end

      # The text of the string that the block gives for the arguments of `blk(x)`. It is nil where the block is a
      # formula of them, which says the value that it gives, where it is not known to give a string, and where a
      # formula does not say the text.
      private def block_string(function, node, scope, labels)

        written = function.text
        count = @diagnostics.size
        # What a formula says of the value is said first: an expression can be read as both, as `a + b`, which adds
        # integers and joins strings
        known = function.body ? block_value(function, node, scope, ::Parfe::Shared::Table.new()) : nil
        @diagnostics.truncate(count)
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
        when ::Parfe::TypeChecker::BlockFormula::Characters
          text_value(written.value)
        when ::Parfe::TypeChecker::BlockFormula::Printed
          bound = value(written.term, scope, ::Parfe::Shared::Table.new())
          unless bound
            return nil
          end
          if @subtyping.subtype?(bound.type, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze))
            return digits(bound.term)
          end
          string_text(bound.type, scope.state, bound.term)
        when ::Parfe::TypeChecker::BlockFormula::Read
          bound = value(written.term, scope, ::Parfe::Shared::Table.new())
          bound ? string_text(bound.type, scope.state, bound.term) : nil
        when ::Parfe::TypeChecker::BlockFormula::Joined
          texts = ::Array.new()
          written.texts.each do |part|
            text = block_text(part, scope)
            unless text
              return nil
            end
            texts << text
          end
          joined_text(texts)
        when ::Parfe::TypeChecker::BlockFormula::Chosen
          test = formula(written.condition, scope, ::Parfe::Shared::Table.new())
          unless test
            return nil
          end
          then_text = block_text(written.then_text, narrow(written.condition, true, scope, ::Parfe::Shared::Table.new()))
          else_text = block_text(written.else_text, narrow(written.condition, false, scope, ::Parfe::Shared::Table.new()))
          then_text && else_text ? ::Parfe::TypeChecker::SMT.condition(test, then_text, else_text) : nil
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
        if found.size == 1 && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:seq].freeze
          return member.arguments[0] || ::Parfe::TypeChecker::Types::Unknown.new()
        end
        nil
      end

      def sequence_type(elements)
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:seq].freeze, arguments: [elements].freeze)
      end

      # The type of `if` of terms of the types. Two sequences, sets, or maps are one of the elements of both, as
      # `if x = y then [] else [x]` is a sequence of the type of `x`, as they do not change.
      private def branches_type(left, right)
        if left.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && right.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && left.name == right.name && ::Parfe::TypeChecker::Verifier::COLLECTIONS.include?(left.name)
          joined = left.arguments.each_with_index.map { |argument, index| ::Parfe::TypeChecker::Types.union([argument, right.arguments.fetch(index)].freeze) }
          return ::Parfe::TypeChecker::Types::ClassInstance.new(name: left.name, arguments: joined)
        end
        ::Parfe::TypeChecker::Types.union([left, right].freeze)
      end

      # The sequence of the values, in their order
      def sequence_value(terms)
        units = terms.map { |term| ::Parfe::TypeChecker::SMT.apply("seq.unit".freeze, [term].freeze) }
        first = units[0]
        elements =
          if first.nil?
            ::Parfe::TypeChecker::SMT.empty_sequence
          elsif units.size == 1
            first
          else
            ::Parfe::TypeChecker::SMT.apply("seq.++".freeze, units)
          end
        ::Parfe::TypeChecker::SMT.sequence(elements)
      end

      # `[a, b]`
      private def sequence_literal(node, scope, labels)

        @ghost_reads += 1
        bounds = ::Array.new()
        # The invariants of a value of a `data` that is an element of a sequence are not checked where it is written
        collecting = @collecting
        @collecting = collecting ? collecting.with(written: ::Parfe::Shared::Log.new()) : nil
        node.elements.each do |element|
          bound = value(element, scope, labels)
          unless bound
            @collecting = collecting
            return nil
          end
          bounds << bound
        end
        @collecting = collecting
        ::Parfe::TypeChecker::Bound.new(
          term: sequence_value(bounds.map { |bound| bound.term }), type: sequence_type(::Parfe::TypeChecker::Types.union(bounds.map { |bound| bound.type }))
        )
      end

      # `[t | x ∈ s]`, the sequence of the term for the elements of `s`, in their order. It is a function of `s` and of
      # the other values that the term reads, which a query says what it is of: the term reads no variable of a
      # quantifier, of a sum, or of another comprehension, as a query says it before it writes them. The parameters of a
      # definition whose term is read, a measure that calls itself or a rule, are such values, which a query writes the
      # arguments of a call for.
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
          hint = model_accessor(sequence.type, :elements) ? ": write `#{text}->elements`" : "".freeze
          error("`#{text}` is `#{sequence.type}`, which is not a sequence#{hint}", domain.location)
          return nil
        end
        @ghost_reads += 1
        variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
        @binding += 1
        bound = ::Parfe::TypeChecker::Bound.new(term: variable, type: binder_type(binder, elements, "elements".freeze, scope))
        body = value(node.body, scope.with(variables: scope.variables.merge({ binder.name => bound }.freeze)), ::Parfe::Shared::Table.new())
        @binding -= 1
        unless body
          return nil
        end
        if ::Parfe::TypeChecker::SMT.quantified?(body.term) || ::Parfe::TypeChecker::SMT.summed?(body.term)
          error("`∀`, `∃`, `∈`, and `Σ` are not supported in the term of a comprehension yet".freeze, node.body.location)
          return nil
        end
        names = ::Hash.new()
        ::Parfe::TypeChecker::SMT.names(sequence.term, names)
        ::Parfe::TypeChecker::SMT.names(body.term, names)
        if names.keys.any? { |name| name.start_with?("?".freeze) && name != variable.name && !name.start_with?(::Parfe::TypeChecker::Verifier::PARAMETER) }
          error("a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet".freeze, node.location)
          return nil
        end
        captured = ::Array.new()
        captured_values(body.term, variable.name, captured, ::Hash.new())
        ::Parfe::TypeChecker::Bound.new(
          term: ::Parfe::TypeChecker::SMT.sequence(@maps.comprehension(variable, body.term, ::Parfe::TypeChecker::SMT.sequence_of(sequence.term), captured.dup.freeze, elements, body.type)),
          type: sequence_type(body.type)
        )
      end

      # The values that the term of a comprehension reads and that are not of its element, whose name is `variable`:
      # the largest terms without it that are values and name a value of the program or a parameter of a definition.
      # The function of the comprehension is of them, so that the comprehensions of a term are of one function
      # whatever those values are written as, as `by` in the term of a measure and `subst(s->entries)` in a contract.
      # `read` has the terms that are read.
      private def captured_values(term, variable, found, read)


        if read.key?(term)
          return
        end
        read[term] = true
        names = ::Hash.new()
        ::Parfe::TypeChecker::SMT.names(term, names)
        unless names.keys.any? { |name| value_name?(name) }
          return
        end
        if !names.key?(variable) && value_term?(term)
          found << term
          return
        end
        if term.is_a?(::Parfe::TypeChecker::SMT::Apply)
          term.arguments.each { |argument| captured_values(argument, variable, found, read) }
        end
      end

      # Whether the name is of a value of the program, or of a parameter of a definition
      private def value_name?(name); name.freeze
        !@values.type_of(name).nil? || name.start_with?(::Parfe::TypeChecker::Verifier::PARAMETER)
      end

      # Whether the term is of the sort `Value`, as its name or its function says: it is not known of the others
      private def value_term?(term)

        case term
        when ::Parfe::TypeChecker::SMT::Name
          value_name?(term.name)
        when ::Parfe::TypeChecker::SMT::Apply
          function = term.function
          if function == "ite".freeze
            return value_term?(term.arguments.fetch(1))
          end
          recursive = @recursions.function(function)
          function.start_with?("v.".freeze) || function.start_with?("data.".freeze) || function.start_with?("frozen.".freeze) || !@values.version(function).nil? ||
            !@values.family(function).nil? || (recursive ? recursive.sort == "Value".freeze : false)
        else
          false
        end
      end

      # What the keys of `{k => t | …}` are of: the sequence, the set, or the map that gives them, `term`, with the types
      # of the keys and of the values, where it is a map
      ::Parfe::TypeChecker::Verifier::KeySource = ::Data.define(:domain, :term, :keys, :values); class ::Parfe::TypeChecker::Verifier::KeySource; def initialize(domain:, term:, keys:, values: nil) = super(domain: domain, term: term, keys: keys, values: values)





      end

      # `{k => t | k ∈ s}` and `{k => t | k => v ∈ m}`, the map of the keys to the term, which is a function as a
      # comprehension of a sequence is
      private def entries_comprehension(node, scope, labels)

        binder = node.binder
        given = value(binder.domain, scope, labels)
        source = given ? key_source(given, binder.domain, scope) : nil
        unless source
          return nil
        end
        @ghost_reads += 1
        variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
        variables = scope.variables.dup
        variables[binder.name] = ::Parfe::TypeChecker::Bound.new(term: variable, type: binder_type(binder, source.keys, "keys".freeze, scope))
        item = node.value
        if item
          bound = value_of_key(source, variable)
          unless bound
            error("`#{binder.domain.location.text}` has no values of its keys: write `#{binder.name} ∈ #{binder.domain.location.text}`", binder.domain.location)
            return nil
          end
          variables[item] = bound
          # A method of `extern` that says so what it does with the values of a hash does it with those that are nil too,
          # which the entries do not have: its contract is known of a hash that has none
          @hash_values << (source.values || ::Parfe::TypeChecker::Types::Unknown.new())
        end
        @binding += 1
        body = value(node.body, scope.with(variables: variables), ::Parfe::Shared::Table.new())
        @binding -= 1
        unless body
          return nil
        end
        if ::Parfe::TypeChecker::SMT.quantified?(body.term) || ::Parfe::TypeChecker::SMT.summed?(body.term)
          error("`∀`, `∃`, `∈`, and `Σ` are not supported in the term of a comprehension yet".freeze, node.body.location)
          return nil
        end
        names = ::Hash.new()
        ::Parfe::TypeChecker::SMT.names(source.term, names)
        ::Parfe::TypeChecker::SMT.names(body.term, names)
        if names.keys.any? { |name| name.start_with?("?".freeze) && name != variable.name && !name.start_with?(::Parfe::TypeChecker::Verifier::PARAMETER) }
          error("a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet".freeze, node.location)
          return nil
        end
        captured = ::Array.new()
        captured_values(body.term, variable.name, captured, ::Hash.new())
        map = ::Parfe::TypeChecker::SMT.map(@maps.comprehension(variable, body.term, source.term, captured.dup.freeze, source.keys, body.type, source.domain))
        ::Parfe::TypeChecker::Bound.new(term: map, type: map_type(source.keys, non_nil(body.type)))
      end

      # What the term after `∈` of `{k => t | …}`, whose value is `given`, gives, or nil after reporting an error
      private def key_source(given, domain, scope)

        elements = element_type(given.type)
        if elements
          return ::Parfe::TypeChecker::Verifier::KeySource.new(domain: :sequence, term: ::Parfe::TypeChecker::SMT.sequence_of(given.term), keys: elements, values: nil)
        end
        found = set_members(given.type)
        if found
          return ::Parfe::TypeChecker::Verifier::KeySource.new(domain: :set, term: ::Parfe::TypeChecker::SMT.set_of(given.term), keys: found, values: nil)
        end
        entries = map_types(given.type)
        if entries
          keys, values = entries
          return ::Parfe::TypeChecker::Verifier::KeySource.new(domain: :map, term: ::Parfe::TypeChecker::SMT.map_of(given.term), keys: keys, values: values)
        end
        text = domain.location.text
        hint = model_accessor(given.type, :entries) ? ": write `#{text}->entries`" : "".freeze
        error("`#{text}` is `#{given.type}`, which has no keys, as a sequence, a set, or a map has#{hint}", domain.location)
        nil
      end

      # The value of a key of a map, which is not nil, or nil for what has no values
      private def value_of_key(source, key)

        values = source.values
        unless values
          return nil
        end
        term = ::Parfe::TypeChecker::SMT.apply("select".freeze, [source.term, key].freeze)
        map_value_of(term, values)
        ::Parfe::TypeChecker::Bound.new(term: term, type: values)
      end

      # Keeps the type of a value `(select m k)` that a formula reads, as `element_of`
      private def map_value_of(term, ty)

        known = term.bound ? @map_values[term] : nil
        @map_values[term] = known ? ::Parfe::TypeChecker::Types.union([known, ty].freeze) : ty
      end

      # Two maps are equal where their values of every key are: of the two values of each pair, where they are maps
      private def same_maps(equalities)
        facts = ::Array.new()
        origins = ::Array.new()
        values = ::Array.new()
        stated = ::Array.new()
        pairs = equalities.dup.freeze
        pairs.each { |left, right, hashes| stated << left << right unless hashes }
        pairs.each do |left, right, hashes|
          key = ::Parfe::TypeChecker::SMT.named(@values.fresh(hashes ? "differs".freeze : "member".freeze, ::Parfe::TypeChecker::Types::Unknown.new()).freeze)
          guard = ::Parfe::TypeChecker::SMT.conjunction([instance_of([:map].freeze, left), instance_of([:map].freeze, right)].freeze)
          described = @maps.difference(left, right, stated, key)
          facts.concat(described.facts.map { |fact| ::Parfe::TypeChecker::SMT.implication(guard, fact) })
          origins.concat(described.origins)
          values.concat(described.values)
        end
        ::Parfe::TypeChecker::Maps::Described.new(facts: facts.dup, elements: [].freeze, origins: origins.dup, values: values.dup)
      end

      # Two sequences are equal where their sizes are equal and their elements are, at every index: of the two values
      # of each pair, where they are sequences
      private def same_sequences(equalities)
        equalities.dup.freeze.map do |left, right|
          first = ::Parfe::TypeChecker::SMT.sequence_of(left)
          second = ::Parfe::TypeChecker::SMT.sequence_of(right)
          same = ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [first].freeze), ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [second].freeze)), ::Parfe::TypeChecker::Maps.same_elements(first, second)].freeze)
          ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction([instance_of([:seq].freeze, left), instance_of([:seq].freeze, right)].freeze), ::Parfe::TypeChecker::SMT.apply("=".freeze, [::Parfe::TypeChecker::SMT.equality(left, right), same].freeze))
        end
      end

      # `s.size`, `s[i]`, and the first and the last elements, `s.first(n)` and `s.last(n)` of an `n` that is not
      # negative
      private def sequence_call(node, object, elements, scope, labels)

        @ghost_reads += 1
        sequence = ::Parfe::TypeChecker::SMT.sequence_of(object.term)
        integer = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
        case node.name
        when :size, :length
          unless node.arguments.empty?
            error("`#{node.name}` of a sequence takes no arguments", node.name_location)
            return nil
          end
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)), type: integer)
        when :[]
          index = node.arguments[0]
          position = index ? number(index, scope, labels) : nil
          unless position
            return nil
          end
          term = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [sequence, position].freeze)
          element_of(term, elements)
          ::Parfe::TypeChecker::Bound.new(term: term, type: elements)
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
          rest = ::Parfe::TypeChecker::SMT.apply("-".freeze, [::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze), count].freeze)
          start = node.name == :first ? ::Parfe::TypeChecker::SMT.number(0) : ::Parfe::TypeChecker::SMT.condition(::Parfe::TypeChecker::SMT.apply(">=".freeze, [rest, ::Parfe::TypeChecker::SMT.number(0)].freeze), rest, ::Parfe::TypeChecker::SMT.number(0))
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.sequence(::Parfe::TypeChecker::SMT.apply("seq.extract".freeze, [sequence, start, count].freeze)), type: sequence_type(elements))
        else
          error("`#{node.name}` is not of a sequence, which has `size`, `[i]`, `first(n)`, and `last(n)`", node.name_location)
          nil
        end
      end

      # Keeps the type of an element `(seq.nth s i)` that a formula reads. The variables of two quantifiers can have the
      # same name, so an element of them, as `r[0]` of `∀ r ∈ s. r[0] = 1`, can be of two types: it is of one of them.
      private def element_of(element, ty)

        known = element.bound ? @elements[element] : nil
        @elements[element] = known ? ::Parfe::TypeChecker::Types.union([known, ty].freeze) : ty
      end

      # --- Maps
      #
      # A map of the specifications, `map⟨K, V⟩`, is a value that does not change: `{k => v}`, `{}`, `m[k]`, which is
      # nil where `k` is not a key, `k ∈ m`, and `m + {k => v}`, which has `v` for `k`. A map has no nil values: `m[k]`
      # of a key that a map does not have is nil, and `m + {k => nil}` does not have `k`. The entries of a `Hash` are
      # one, `h->entries`, which is of its state. Z3 reads a map as an array of the values, of nil where it has no key.

      # The types of the keys and of the values of a map, or nil for another type
      def map_types(subject)
        found = members(subject)
        member = found[0]
        if found.size == 1 && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:map].freeze
          return [member.arguments[0] || ::Parfe::TypeChecker::Types::Unknown.new(), member.arguments[1] || ::Parfe::TypeChecker::Types::Unknown.new()].freeze
        end
        nil
      end

      def map_type(keys, values)
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:map].freeze, arguments: [keys, values].freeze)
      end

      # The map of the keys to the values, of the pairs of their terms, where a later one of a key takes the place of an
      # earlier one
      def map_value(pairs)
        ::Parfe::TypeChecker::SMT.map(pairs.reduce(::Parfe::TypeChecker::SMT.empty_map) { |array, (key, item)| ::Parfe::TypeChecker::SMT.apply("store".freeze, [array, key, item].freeze) })
      end

      # The term of a key of a map whose keys are sequences, as the entries of a `Hash` of frozen arrays of integers and
      # symbols, which finds an array by its elements: an array is its elements, in the state of the scope, and so is a
      # value of a type parameter, which is the type of the keys of the `Hash` in its contracts
      private def key_term(key, key_type, scope)

        found = members(key.type)
        member = found[0]
        unless element_type(key_type) && key_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && found.size == 1
          return key.term
        end
        array =
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:Array].freeze
            member
          elsif member.is_a?(::Parfe::TypeChecker::Types::Variable)
            ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: key_type.arguments)
          else
            nil
          end
        reader = array ? model_accessor(array, :elements) : nil
        reader ? reader.read(scope.state, key.term) : key.term
      end

      # The type without nil, which a map does not have as a value
      private def non_nil(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) })
      end

      # The array of the map, with the entries stored in it, where a later one takes the place of an earlier one
      private def stored(array, entries, scope, labels, key_type = nil)

        stored_array = array
        keys = ::Array.new()
        values = ::Array.new()
        entries.dup.freeze.each do |entry|
          key = value(entry.key, scope, labels)
          item = key ? value(entry.value, scope, labels) : nil
          unless key && item
            return nil
          end
          key_value = key_type ? key_term(key, key_type, scope) : key.term
          stored_array = ::Parfe::TypeChecker::SMT.apply("store".freeze, [stored_array, key_value, item.term].freeze)
          keys << (key_value == key.term ? key.type : key_type || key.type)
          values << item.type
        end
        [stored_array, keys.freeze, values.freeze].freeze
      end

      # `{k => v, l => w}` and `{}`
      private def map_literal(node, scope, labels)

        @ghost_reads += 1
        written = stored(::Parfe::TypeChecker::SMT.empty_map, node.entries, scope, labels)
        unless written
          return nil
        end
        array, keys, values = written
        ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.map(array), type: map_type(::Parfe::TypeChecker::Types.union(keys), non_nil(::Parfe::TypeChecker::Types.union(values))))
      end

      # `m + {k => v}`: the map with the entries written after the ones of `m`
      private def map_update(node, left, entries, scope, labels)

        added = node.right
        unless added.is_a?(::Parfe::AST::Spec::Map)
          error("`+` of a map takes the entries written in a map, as `#{node.left.location.text} + {k => v}`", added.location)
          return nil
        end
        @ghost_reads += 1
        key_type, value_type = entries
        written = stored(::Parfe::TypeChecker::SMT.map_of(left.term), added.entries, scope, labels, key_type)
        unless written
          return nil
        end
        array, keys, values = written
        ::Parfe::TypeChecker::Bound.new(
          term: ::Parfe::TypeChecker::SMT.map(array),
          type: map_type(::Parfe::TypeChecker::Types.union([key_type].freeze + keys), non_nil(::Parfe::TypeChecker::Types.union([value_type].freeze + values)))
        )
      end

      # `m[k]`, the value of the key, or nil, and `m.keys`, the set of the keys
      private def map_call(node, object, entries, scope, labels)

        key_type, value_type = entries
        if node.name == :keys && node.arguments.empty?
          @ghost_reads += 1
          return ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.set(::Parfe::TypeChecker::SMT.apply("map.keys".freeze, [::Parfe::TypeChecker::SMT.map_of(object.term)].freeze)), type: set_type(key_type))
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
        term = ::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(object.term), key_term(key, key_type, scope)].freeze)
        map_value_of(term, value_type)
        ::Parfe::TypeChecker::Bound.new(term: term, type: ::Parfe::TypeChecker::Types.union([value_type, ::Parfe::TypeChecker::Types::Nil.new()].freeze))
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
        if found.size == 1 && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:set].freeze
          return member.arguments[0] || ::Parfe::TypeChecker::Types::Unknown.new()
        end
        nil
      end

      def set_type(elements)
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:set].freeze, arguments: [elements].freeze)
      end

      # `{a, b}`
      private def set_literal(node, scope, labels)

        array = ::Parfe::TypeChecker::SMT.empty_set
        types = ::Array.new()
        node.elements.each do |element|
          member = value(element, scope, labels)
          unless member
            return nil
          end
          array = ::Parfe::TypeChecker::SMT.apply("store".freeze, [array, member.term, ::Parfe::TypeChecker::SMT.truth].freeze)
          types << member.type
        end
        @ghost_reads += 1
        ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.set(array), type: set_type(::Parfe::TypeChecker::Types.union(types)))
      end

      # The set of the values
      def set_value(terms)
        ::Parfe::TypeChecker::SMT.set(terms.reduce(::Parfe::TypeChecker::SMT.empty_set) { |array, term| ::Parfe::TypeChecker::SMT.apply("store".freeze, [array, term, ::Parfe::TypeChecker::SMT.truth].freeze) })
      end

      # The members of the set, of a set or of the keys of a map, with their type, or nil after reporting an error
      private def members_of(bound, operand)

        found = set_members(bound.type)
        if found
          array = ::Parfe::TypeChecker::SMT.set_of(bound.term)
          @set_members[array] = found
          return [array, found].freeze
        end
        error("`#{operand.location.text}` is `#{bound.type}`, which is not a set", operand.location)
        nil
      end

      # `s ∪ t` and `s ∩ t`
      private def set_operation(node, scope, labels)

        left = value(node.left, scope, labels)
        right = left ? value(node.right, scope, labels) : nil
        left_members = left && right ? members_of(left, node.left) : nil
        right_members = left_members && right ? members_of(right, node.right) : nil
        unless left_members && right_members
          return nil
        end
        @ghost_reads += 1
        left_set, left_type = left_members
        right_set, right_type = right_members
        function = node.operator == :"∪" ? "set.union".freeze : "set.inter".freeze
        ty = node.operator == :"∪" ? ::Parfe::TypeChecker::Types.union([left_type, right_type].freeze) : left_type
        ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.set(::Parfe::TypeChecker::SMT.apply(function, [left_set, right_set].freeze)), type: set_type(ty))
      end

      # `s - t` of sets, `m - s`, the map without the keys of the set, and `q - s`, the sequence without the members of
      # the set. It is `:number` of another value, which is an integer.
      private def removal(node, scope, labels)

        left = value(node.left, scope, labels)
        unless left
          return nil
        end
        entries = map_types(left.type)
        removed = set_members(left.type)
        elements = element_type(left.type)
        unless entries || removed || elements
          return :number
        end
        right = value(node.right, scope, labels)
        right_members = right ? members_of(right, node.right) : nil
        unless right_members
          return nil
        end
        @ghost_reads += 1
        right_set, _right_type = right_members
        if entries
          key_type, value_type = entries
          return ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.map(::Parfe::TypeChecker::SMT.apply("map.without".freeze, [::Parfe::TypeChecker::SMT.map_of(left.term), right_set].freeze)), type: map_type(key_type, value_type))
        end
        if elements
          return ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.sequence(::Parfe::TypeChecker::SMT.apply(::Parfe::TypeChecker::Removals::FUNCTION, [::Parfe::TypeChecker::SMT.sequence_of(left.term), right_set].freeze)), type: sequence_type(elements))
        end
        ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.set(::Parfe::TypeChecker::SMT.apply("set.minus".freeze, [::Parfe::TypeChecker::SMT.set_of(left.term), right_set].freeze)), type: set_type(removed || ::Parfe::TypeChecker::Types::Unknown.new()))
      end

      # `s ⊆ t` of two sets
      private def subset(node, scope, labels)

        left = value(node.left, scope, labels)
        right = left ? value(node.right, scope, labels) : nil
        left_members = left && right ? members_of(left, node.left) : nil
        right_members = left_members && right ? members_of(right, node.right) : nil
        unless left_members && right_members
          return nil
        end
        @ghost_reads += 1
        left_set, _left_type = left_members
        right_set, _right_type = right_members
        ::Parfe::TypeChecker::SMT.apply("set.subset".freeze, [left_set, right_set].freeze)
      end

      # --- Texts
      #
      # A text of the specifications, `text`, is a value that does not change: `"a"`, `s + t`, `s.size`, `s[i]`,
      # `s.first(n)`, `s.last(n)`, and `n.to_s`, the digits of an integer. The text of a `String` is one, `memo.text`,
      # which is of its state.

      # Whether the type is of the texts
      def text?(subject)
        found = members(subject)
        member = found[0]
        found.size == 1 && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:text].freeze
      end

      def text_type
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:text].freeze, arguments: [].freeze)
      end

      # The text of the characters, or nil of one with a character that Z3 does not have, which has those to U+2FFFF
      def text_value(characters)
        known = characters.valid_encoding? && characters.chars.all? { |character| character.ord <= 0x2FFFF }
        known ? ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.characters(characters.dup.freeze)) : nil
      end

      # The digits of an integer as `to_s` writes them, with `-` before those of a negative one
      def digits(integer)
        ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("int.text".freeze, [::Parfe::TypeChecker::SMT.number_of(integer)].freeze))
      end

      # The text of a string in the state, or nil for a value of a type that is not of the strings only: an object of
      # another class can have a reader `text`, which is not what `#{x}` writes of it
      def string_text(subject, state, value)

        found = plain_members(subject)
        read = model_accessor(subject, :text)
        unless read && !found.empty? && found.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:String].freeze }
          return nil
        end
        read.read(state, value)
      end

      # The text with the characters of the texts, in their order
      def joined_text(texts)
        first = texts[0]
        unless first
          return ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.characters("".freeze))
        end
        if texts.size == 1
          return first
        end
        ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("str.++".freeze, texts.map { |text| ::Parfe::TypeChecker::SMT.text_of(text) }))
      end

      # `t.size`, and the parts of a text, which are texts: `t[i]`, the character at `i`, or `""` where `i` is not
      # within the size, and the first and the last characters, `t.first(n)` and `t.last(n)` of an `n` that is not
      # negative
      private def text_call(node, object, scope, labels)

        @ghost_reads += 1
        characters = ::Parfe::TypeChecker::SMT.text_of(object.term)
        size = ::Parfe::TypeChecker::SMT.apply("str.len".freeze, [characters].freeze)
        case node.name
        when :size, :length
          unless node.arguments.empty?
            error("`#{node.name}` of a text takes no arguments", node.name_location)
            return nil
          end
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.integer(size), type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze))
        when :[]
          index = node.arguments[0]
          position = index ? number(index, scope, labels) : nil
          unless position
            return nil
          end
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("str.at".freeze, [characters, position].freeze)), type: text_type)
        when :first, :last
          argument = node.arguments.size == 1 ? node.arguments[0] : nil
          unless argument
            error("`#{node.name}` of a text takes the number of the characters, as `t.#{node.name}(2)`", node.name_location)
            return nil
          end
          count = number(argument, scope, labels)
          unless count
            return nil
          end
          # The characters from where `count` of them are left, or from the first when the text has fewer
          rest = ::Parfe::TypeChecker::SMT.apply("-".freeze, [size, count].freeze)
          start = node.name == :first ? ::Parfe::TypeChecker::SMT.number(0) : ::Parfe::TypeChecker::SMT.condition(::Parfe::TypeChecker::SMT.apply(">=".freeze, [rest, ::Parfe::TypeChecker::SMT.number(0)].freeze), rest, ::Parfe::TypeChecker::SMT.number(0))
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("str.substr".freeze, [characters, start, count].freeze)), type: text_type)
        else
          error("`#{node.name}` is not of a text, which has `size`, `[i]`, `first(n)`, and `last(n)`", node.name_location)
          nil
        end
      end

      # How the text of a value that is not one is written: `memo->text` of a `String`, and `n.to_s` of an integer
      private def text_hint(node, subject)

        simple = node.is_a?(::Parfe::AST::Spec::Variable) || node.is_a?(::Parfe::AST::Spec::Call) || node.is_a?(::Parfe::AST::Spec::Post) || node.is_a?(::Parfe::AST::Spec::Result)
        written = simple ? node.location.text : "(#{node.location.text})"
        if model_accessor(subject, :text)
          return ": write `#{written}->text`"
        end
        if @subtyping.subtype?(subject, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze))
          return ": write `#{written}.to_s`"
        end
        "".freeze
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
          text = node.left.location.text
          hint = model_accessor(left.type, :entries) ? ": write `#{text}->entries`" : "".freeze
          error("`#{text}` is `#{left.type}`, which is not a map#{hint}", node.left.location)
          return nil
        end
        left_elements = element_type(left.type)
        right_elements = element_type(right.type)
        if left_elements && right_elements
          @ghost_reads += 1
          term = ::Parfe::TypeChecker::SMT.sequence(::Parfe::TypeChecker::SMT.apply("seq.++".freeze, [::Parfe::TypeChecker::SMT.sequence_of(left.term), ::Parfe::TypeChecker::SMT.sequence_of(right.term)].freeze))
          return ::Parfe::TypeChecker::Bound.new(term: term, type: sequence_type(::Parfe::TypeChecker::Types.union([left_elements, right_elements].freeze)))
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
          term = ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("str.++".freeze, [::Parfe::TypeChecker::SMT.text_of(left.term), ::Parfe::TypeChecker::SMT.text_of(right.term)].freeze))
          return ::Parfe::TypeChecker::Bound.new(term: term, type: text_type)
        end
        if left_text || right_text
          other = left_text ? node.right : node.left
          other_type = left_text ? right.type : left.type
          error("`#{other.location.text}` is `#{other_type}`, which is not a text#{text_hint(other, other_type)}", other.location)
          return nil
        end
        ([[left, node.left].freeze, [right, node.right].freeze].freeze).each do |bound, operand|
          if model_accessor(bound.type, :text)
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
        ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.apply("+".freeze, [left_number, right_number].freeze)), type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze))
      end

      # `s ⊑ t` of two sequences: `t` begins with the elements of `s`
      private def prefix(node, scope, labels)

        left = value(node.left, scope, labels)
        right = left ? value(node.right, scope, labels) : nil
        unless left && right
          return nil
        end
        ([[left, node.left].freeze, [right, node.right].freeze].freeze).each do |bound, operand|
          unless element_type(bound.type)
            error("`#{operand.location.text}` is `#{bound.type}`, which is not a sequence", operand.location)
            return nil
          end
        end
        @ghost_reads += 1
        ::Parfe::TypeChecker::SMT.apply("seq.prefixof".freeze, [::Parfe::TypeChecker::SMT.sequence_of(left.term), ::Parfe::TypeChecker::SMT.sequence_of(right.term)].freeze)
      end

      # `x ∈ s` and `x ∉ s` of a sequence: `x` is an element of `s`, `∃ i ∈ 0...s.size. s[i] = x`
      private def membership(node, scope, labels)

        element = value(node.left, scope, labels)
        sequence = element ? value(node.right, scope, labels) : nil
        unless element && sequence
          return nil
        end
        mapped = map_types(sequence.type)
        if mapped
          # A key of a map is one that has a value, which is not nil
          @ghost_reads += 1
          key_type, _value_type = mapped
          key = key_term(element, key_type, scope)
          term = ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(sequence.term), key].freeze), nil_value))
          return node.operator == :"∈" ? term : ::Parfe::TypeChecker::SMT.negation(term)
        end
        if set_members(sequence.type)
          @ghost_reads += 1
          found = members_of(sequence, node.right)
          unless found
            return nil
          end
          array, _member_type = found
          term = ::Parfe::TypeChecker::SMT.apply("select".freeze, [array, element.term].freeze)
          return node.operator == :"∈" ? term : ::Parfe::TypeChecker::SMT.negation(term)
        end
        unless element_type(sequence.type)
          error("`#{node.right.location.text}` is `#{sequence.type}`, which is not a sequence", node.right.location)
          return nil
        end
        @ghost_reads += 1
        elements = ::Parfe::TypeChecker::SMT.sequence_of(sequence.term)
        variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
        term = ::Parfe::TypeChecker::SMT::Quantifier.new(
          kind: :exists, variable: variable, low: ::Parfe::TypeChecker::SMT.number(0), high: ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [elements].freeze),
          body: ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [elements, variable].freeze), element.term)
        )
        node.operator == :"∈" ? term : ::Parfe::TypeChecker::SMT.negation(term)
      end

      # --- Quantifiers
      #
      # `∀ i ∈ 0...n. φ` and `∃ x ∈ s. φ`, of the integers of a range and of the elements of a sequence, which are
      # `s[i]` of the indexes `0...s.size`. A query writes them for the indexes it has, in `Quantifiers`.

      # The quantifier of the binders, the first one outside. The terms of the formula have the variables, so they
      # are not shown with the values that break a proof.
      private def quantifier(node, binders, scope, labels, given); binders.freeze


        if binders.empty?
          @given = given
          return formula(node.body, scope, ::Parfe::Shared::Table.new())
        end
        binder = binders.fetch(0)
        rest = binders.last(binders.size - 1)
        variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
        domain = binder.domain
        if domain.is_a?(::Parfe::AST::Spec::Every)
          return every(node, domain, binders, scope, given)
        end
        if domain.is_a?(::Parfe::AST::Spec::Range)
          low = number(domain.left, scope, labels)
          last = low ? number(domain.right, scope, labels) : nil
          unless low && last
            return nil
          end
          high = domain.exclude_end ? last : ::Parfe::TypeChecker::SMT.apply("+".freeze, [last, ::Parfe::TypeChecker::SMT.number(1)].freeze)
          integer = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
          bound = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.integer(variable), type: binder_type(binder, integer, "integers".freeze, scope))
        else
          sequence = value(domain, scope, labels)
          unless sequence
            return nil
          end
          keys = map_types(sequence.type)
          if keys || set_members(sequence.type)
            # The members of a set, and the keys of a map, are values of the sort `Value`
            @ghost_reads += 1
            set = keys ? ::Parfe::TypeChecker::SMT.apply("map.keys".freeze, [::Parfe::TypeChecker::SMT.map_of(sequence.term)].freeze) : ::Parfe::TypeChecker::SMT.set_of(sequence.term)
            member_type = (keys ? keys[0] : set_members(sequence.type)) || ::Parfe::TypeChecker::Types::Unknown.new()
            @set_members[set] = member_type
            read_as = binder_type(binder, member_type, keys ? "keys".freeze : "members".freeze, scope)
            @binding += 1
            inner = scope.with(variables: scope.variables.merge({ binder.name => ::Parfe::TypeChecker::Bound.new(term: variable, type: read_as) }.freeze))
            if keys
              # The value of a key of the map is not nil
              _key_type, value_type = keys
              looked = ::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(sequence.term), variable].freeze)
              inner = inner.with(narrowed: inner.narrowed.merge({ looked => value_type }.freeze))
            end
            body = quantifier(node, rest, inner, ::Parfe::Shared::Table.new(), given)
            @binding -= 1
            return body ? ::Parfe::TypeChecker::SMT::Quantifier.new(kind: node.kind, variable: variable, set: set, body: body) : nil
          end
          elements = element_type(sequence.type)
          unless elements
            text = domain.location.text
            hint = model_accessor(sequence.type, :elements) ? ": write `#{text}->elements`" : "".freeze
            error("`#{text}` is `#{sequence.type}`, which is not a sequence, a set, a map, or a range of integers#{hint}", domain.location)
            return nil
          end
          @ghost_reads += 1
          terms = ::Parfe::TypeChecker::SMT.sequence_of(sequence.term)
          low = ::Parfe::TypeChecker::SMT.number(0)
          high = ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [terms].freeze)
          element = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [terms, variable].freeze)
          element_of(element, elements)
          bound = ::Parfe::TypeChecker::Bound.new(term: element, type: binder_type(binder, elements, "elements".freeze, scope))
        end
        @binding += 1
        body = quantifier(node, rest, scope.with(variables: scope.variables.merge({ binder.name => bound }.freeze)), ::Parfe::Shared::Table.new(), given)
        @binding -= 1
        body ? ::Parfe::TypeChecker::SMT::Quantifier.new(kind: node.kind, variable: variable, low: low, high: high, body: body) : nil
      end

      # The quantifier of the values of a type, `∃ y :: node. φ`, whose body says that the variable is of the type. A
      # value is one in every state, as those of the type do not change.
      private def every(node, domain, binders, scope, given); binders.freeze



        binder = binders.fetch(0)
        unless @choosing
          error("`∃` of the values of a type is of the premises of a rule of a least predicate or function, as `| ∃ y :: node. above(x, y) ∧ parent(y, z) ⟹ above(x, z)`".freeze, node.location)
          return nil
        end
        if scope.variables.key?(binder.name)
          error("`#{binder.name}` is already a name of the rule, whose value is not the one of `∃`: write another name", binder.name_location)
          return nil
        end
        declared = @definitions.resolve(domain.type, scope.type_context)
        if declared.is_a?(::Parfe::TypeChecker::Types::Invalid)
          return nil
        end
        unless changeless?(declared, [].freeze, ::Parfe::TypeChecker::Verifier::DEPTH)
          error("`#{binder.name}` is `#{declared}`, whose objects can change: a variable of `∃` is of the values that do not change, as those of a `data` whose fields are such values", domain.location)
          return nil
        end
        @ghost_reads += 1
        variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
        @binding += 1
        inner = scope.with(variables: scope.variables.merge({ binder.name => ::Parfe::TypeChecker::Bound.new(term: variable, type: declared) }.freeze))
        body = quantifier(node, binders.last(binders.size - 1), inner, ::Parfe::Shared::Table.new(), given)
        typed = type_fact(variable, declared)
        @binding -= 1
        unless body
          return nil
        end
        ::Parfe::TypeChecker::SMT::Quantifier.new(kind: node.kind, variable: variable, body: node.kind == :exists ? ::Parfe::TypeChecker::SMT.conjunction([typed, body].freeze) : ::Parfe::TypeChecker::SMT.implication(typed, body))
      end

      # Whether the values of the type are the same in every state: nil, the booleans, the numbers, the symbols, the
      # values of the specifications, the frozen collections of such values, and the values of a `data` whose fields
      # are of such types. `seen` are the `data` that are being read, which have their own values in their fields.
      def changeless?(subject, seen, depth); seen.freeze

        if depth <= 0
          return false
        end
        case subject
        when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Bool, ::Parfe::TypeChecker::Types::Literal
          true
        when ::Parfe::TypeChecker::Types::Alias
          changeless?(@definitions.expand(subject), seen, depth - 1)
        when ::Parfe::TypeChecker::Types::Union
          subject.types.all? { |member| changeless?(member, seen, depth - 1) }
        when ::Parfe::TypeChecker::Types::Tuple
          subject.types.all? { |member| changeless?(member, seen, depth - 1) }
        when ::Parfe::TypeChecker::Types::Refinement
          changeless?(subject.base, seen, depth - 1)
        when ::Parfe::TypeChecker::Types::ClassInstance
          name = subject.name
          definition = @definitions.class_definition(name)
          if [[:Integer].freeze, [:Float].freeze, [:Symbol].freeze, [:NilClass].freeze, [:TrueClass].freeze, [:FalseClass].freeze].freeze.include?(name)
            true
          elsif [[:seq].freeze, [:text].freeze, [:map].freeze, [:set].freeze].freeze.include?(name)
            subject.arguments.all? { |argument| changeless?(argument, seen, depth - 1) }
          elsif definition && definition.kind == :data
            seen.include?(name) ||
              (subject.arguments.all? { |argument| changeless?(argument, seen, depth - 1) } &&
                definition.fields.all? { |field| changeless?(field.type, (seen + [name].freeze).freeze, depth - 1) })
          elsif subject.ownership == :frozen || subject.ownership == :freezing
            [[:Array].freeze, [:Hash].freeze, [:Set].freeze, [:String].freeze].freeze.include?(name) && subject.arguments.all? { |argument| changeless?(argument, seen, depth - 1) }
          else
            false
          end
        else
          false
        end
      end

      # The type that a formula reads the variable of a binder as, whose values, the `kind` of its domain, are of the type
      # `given`: the type that is written, which the values are of, or theirs. What a proof knows of the values is of
      # `given`, whatever is written. A formula that is read for a call has its error where it is written.
      private def binder_type(binder, given, kind, scope)
        written = binder.type
        unless written
          return given
        end
        declared = @definitions.resolve(written, scope.type_context)
        if declared.is_a?(::Parfe::TypeChecker::Types::Invalid)
          return given
        end
        if @subtyping.subtype?(given, declared)
          return read_type(given, declared)
        end
        unless scope.called
          error("`#{binder.name}` is `#{declared}`, and the #{kind} of `#{binder.domain.location.text}` are `#{given}`", written.location)
        end
        given
      end

      # --- Sums
      #
      # `Σ x ∈ s. t`, the integers `t` of the elements of a sequence, added up. A query writes it as a function of the
      # sequences, and what the function is of the sequences that it is written with, in `Sums`.

      # The number of the sum of the binders, the first one outside. The terms have the variables, so they are not
      # shown with the values that break a proof.
      private def summation(node, binders, scope, labels); binders.freeze


        if binders.empty?
          return number(node.body, scope, ::Parfe::Shared::Table.new())
        end
        binder = binders.fetch(0)
        rest = binders.last(binders.size - 1)
        domain = binder.domain
        if domain.is_a?(::Parfe::AST::Spec::Range)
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
          hint = model_accessor(sequence.type, :elements) ? ": write `#{text}->elements`" : "".freeze
          error("`#{text}` is `#{sequence.type}`, which is not a sequence#{hint}", domain.location)
          return nil
        end
        @ghost_reads += 1
        variable = ::Parfe::TypeChecker::SMT.named("?#{@binding}")
        @binding += 1
        bound = ::Parfe::TypeChecker::Bound.new(term: variable, type: binder_type(binder, elements, "elements".freeze, scope))
        body = summation(node, rest, scope.with(variables: scope.variables.merge({ binder.name => bound }.freeze)), ::Parfe::Shared::Table.new())
        @binding -= 1
        body ? ::Parfe::TypeChecker::SMT::Sum.new(variable: variable, sequence: ::Parfe::TypeChecker::SMT.sequence_of(sequence.term), body: body) : nil
      end

      # --- Measures
      #
      # A call of a measure is its term with the arguments for the parameters, in the state of the call. A measure of a
      # group, which calls itself directly or through the others of the group, is a function of the queries instead,
      # which says what it is of the arguments of the calls that it is given (`Recursions`), and its `decreases`
      # decreases at each call of a measure of the group, so that the calls end. A least predicate or function is one
      # too, whether it calls itself or not.

      # A group of measures whose terms are being read in the state: a call of one of them there is of its placeholder
      ::Parfe::TypeChecker::Verifier::Recursing = ::Data.define(:group, :state); class ::Parfe::TypeChecker::Verifier::Recursing; def initialize(group:, state:) = super(group: group.freeze, state: state)
      end

      # What the terms of a group of measures that are read in a state are found again by
      ::Parfe::TypeChecker::Verifier::RecursedKey = ::Data.define(:measures, :defining, :heap, :began); class ::Parfe::TypeChecker::Verifier::RecursedKey; def initialize(measures:, defining:, heap:, began: nil) = super(measures: measures.freeze, defining: defining.freeze, heap: heap.freeze, began: began)





      end

      # The call of the function of a measure with a comprehension, of the arguments and in the state that a term of
      # the measure is written with, and the name of the function
      ::Parfe::TypeChecker::Verifier::Link = ::Data.define(:call, :function); class ::Parfe::TypeChecker::Verifier::Link; def initialize(call:, function:) = super(call: call, function: function.freeze)
      end

      # The terms of a group of measures as they are read in a state: the names of their functions, and what the
      # reading added to the logs of the formulas, which the checker reads
      ::Parfe::TypeChecker::Verifier::Recursed = ::Data.define(:functions, :ghost_reads, :compared, :block_compared, :hash_keys, :hash_values); class ::Parfe::TypeChecker::Verifier::Recursed; def initialize(functions:, ghost_reads:, compared:, block_compared:, hash_keys:, hash_values:) = super(functions: functions.freeze, ghost_reads: ghost_reads, compared: compared.freeze, block_compared: block_compared.freeze, hash_keys: hash_keys.freeze, hash_values: hash_values.freeze)







      end

      attr_reader :ghost_reads, :compared, :block_compared, :hash_keys, :hash_values

      # Reports the errors of the declaration of a measure, with any values of the types of its parameters, and of its
      # `decreases`
      def check_measure(definition)

        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        variables = ::Hash.new()
        definition.node.parameters.each do |parameter|
          if variables.key?(parameter.name)
            error("the parameter `#{parameter.name}` is already declared", parameter.location)
          end
          declared = @definitions.resolve(parameter.type, context)
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: fresh(parameter.name.to_s, declared), type: declared)
        end
        if definition.node.rules
          check_least(definition, variables)
          return
        end
        group = @measure_calls.group(definition)
        # What a call of a measure of a group is, a query says to be of its type, so its values of `data` have their
        # invariants
        collecting = new_collecting([].freeze)
        @collecting = group ? collecting : nil
        measure_term(definition, variables, ::Parfe::TypeChecker::Locals.empty(@values), false)
        @collecting = nil
        check_written(collecting, "`#{definition.node.name}`", variables)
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
          error("`#{name}` takes #{parameters.size} #{parameters.size == 1 ? "argument".freeze : "arguments".freeze}", node.location)
          return nil
        end
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        variables = ::Hash.new()
        parameters.each_with_index do |parameter, index|
          argument = arguments.fetch(index)
          written = value(argument, scope, labels)
          unless written
            return nil
          end
          declared = @definitions.resolve(parameter.type, context)
          bound = coerced(written, declared)
          given = given_type(bound, declared, scope)
          unless given
            error("`#{argument.location.text}` is `#{bound.type}`, and `#{parameter.name}` of `#{name}` is `#{declared}`#{unproved_note(bound, declared)}", argument.location)
            return nil
          end
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: bound.term, type: given)
        end
        # The rules of a least predicate or function are many terms, which a call that is the argument of a call would
        # write in each place of the parameter
        group = @measure_calls.group(definition) || (definition.node.rules ? [definition].freeze : nil)
        if group
          called = recursive_call(definition, group, argument_values(variables), scope.state)
          deriving = @deriving.last
          if called && deriving && deriving.include?(definition.name)
            return called.with(type: ::Parfe::TypeChecker::Types.union(members(called.type).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }))
          end
          return called
        end
        # A measure with a comprehension is a function too, of a group of one, where a call is of the variable of a
        # comprehension, of a quantifier, or of the term of a function: the comprehension of its term is not one in
        # the term of another, and a query does not have its term of every value
        mapped = ::Parfe::TypeChecker::MeasureCalls.comprehension?(definition.node.body)
        if mapped && variables.values.any? { |bound| ::Parfe::TypeChecker::SMT.bound?(bound.term) }
          return recursive_call(definition, [definition].freeze, argument_values(variables), scope.state)
        end
        # The errors of the term are of the declaration, which `check_measure` reports too
        @measuring += 1
        term = measure_term(definition, variables, scope.state, true)
        @measuring -= 1
        if mapped && term
          link(definition, variables, scope.state, term.term)
        end
        term
      end

      # The term of a call of a measure with a comprehension is what the function of the measure is of the arguments
      # too, which a query that has the term and the function is told: a comprehension that calls the measure is
      # written with the function, so `[applied(a, by) | a ∈ all + [b]]` has `applied(b, by)` as a call of it, which
      # is the value that `assert made = applied(b, by)` writes the term of
      private def link(definition, variables, state, term)

        unless term.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        called = recursive_call(definition, [definition].freeze, argument_values(variables), state)
        unless called
          return
        end
        call = called.term
        test = call.is_a?(::Parfe::TypeChecker::SMT::Apply) && call.function == "ite".freeze ? call.arguments.fetch(0) : call
        if test.is_a?(::Parfe::TypeChecker::SMT::Apply)
          @links[term] = ::Parfe::TypeChecker::Verifier::Link.new(call: call, function: test.function)
        end
      end

      # What the functions of the measures with comprehensions are of the calls that the query writes by their terms,
      # of the functions that it has
      private def linked_calls(survey)
        facts = ::Array.new()
        if @links.empty?
          return facts
        end
        functions = survey.functions
        survey.applications.each do |application|
          found = @links[application]
          if found && functions.key?(found.function)
            facts << ::Parfe::TypeChecker::SMT.equality(found.call, application)
          end
        end
        facts
      end

      # The term of the measure with the values of its parameters, those of a call where `called` is true. A measure of
      # `bool` is a formula.
      private def measure_term(definition, variables, state, called)

        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        node = definition.node
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: state, post: nil, result: nil, type_context: context, narrowed: {}.freeze, called: called)
        declared = @definitions.resolve(node.return_type, context)
        if node.rules && least_function?(definition)
          term = least_value(definition, scope)
          return term ? ::Parfe::TypeChecker::Bound.new(term: term, type: declared) : nil
        end
        if node.rules
          term = least_formula(definition, scope)
          return term ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.condition(term, true_value, false_value), type: declared) : nil
        end
        body = node.body
        unless body
          return nil
        end
        if @subtyping.subtype?(declared, ::Parfe::TypeChecker::Types::Bool.new())
          term = formula(body, scope, ::Parfe::Shared::Table.new())
          term ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.condition(term, true_value, false_value), type: declared) : nil
        else
          bound = value(body, scope, ::Parfe::Shared::Table.new())
          unless bound
            return nil
          end
          if @subtyping.subtype?(bound.type, declared)
            return bound.with(type: declared)
          end
          if called
            return bound
          end
          error("`#{node.name}` is `#{declared}`, and its term is `#{bound.type}`", body.location)
          nil
        end
      end

      # The call of a measure of a group: the function of the measure in the state, of the arguments
      private def recursive_call(definition, group, variables, state); group.freeze

        functions = recursive_functions(group, state)
        unless functions
          return nil
        end
        arguments = definition.node.parameters.map { |parameter| variables.fetch(parameter.name).term }
        application = ::Parfe::TypeChecker::SMT.apply(functions.fetch(definition.name), arguments)
        declared = @definitions.resolve(definition.node.return_type, ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze))
        if @subtyping.subtype?(declared, ::Parfe::TypeChecker::Types::Bool.new())
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.condition(application, true_value, false_value), type: declared)
        else
          ::Parfe::TypeChecker::Bound.new(term: application, type: declared)
        end
      end

      # The names of the functions of the measures of the group in the state, by the names of the measures. While the
      # terms of the group are read in the state, they are the placeholders.
      #
      # The terms are read once for the states with the same versions of the fields: a call of a measure of the group
      # in such a state is of the functions that the first one read, and the logs of the formulas get what that reading
      # added to them.
      private def recursive_functions(group, state); group.freeze

        if @recursing.any? { |entry| entry.group.equal?(group) && entry.state.equal?(state) }
          placeholders = ::Hash.new()
          group.each { |member| placeholders[member.name] = ::Parfe::TypeChecker::Recursions.placeholder(member.name) }
          return placeholders
        end
        key = recursed_key(group, state)
        known = key ? @recursed[key] : nil
        if known
          @ghost_reads += known.ghost_reads
          @compared.concat(known.compared)
          @block_compared.concat(known.block_compared)
          @hash_keys.concat(known.hash_keys)
          @hash_values.concat(known.hash_values)
          return known.functions
        end
        ghost_reads = @ghost_reads
        compared = @compared.size
        block_compared = @block_compared.size
        hash_keys = @hash_keys.size
        hash_values = @hash_values.size
        errors = @diagnostics.size
        count = @values.count
        @recursing << ::Parfe::TypeChecker::Verifier::Recursing.new(group: group, state: state)
        collecting = @collecting
        @collecting = nil
        @measuring += 1
        templates = group.filter_map { |member| recursive_template(member, state) }
        @measuring -= 1
        @collecting = collecting
        @recursing.pop
        if templates.size < group.size
          return nil
        end
        functions = defined_group(templates)
        # A reading that reports an error, or names a value, is not the same the next time
        if key && @diagnostics.size == errors && @values.count == count
          @recursed[key] = ::Parfe::TypeChecker::Verifier::Recursed.new(
            functions: functions, ghost_reads: @ghost_reads - ghost_reads, compared: @compared.drop(compared),
            block_compared: @block_compared.drop(block_compared), hash_keys: @hash_keys.drop(hash_keys),
            hash_values: @hash_values.drop(hash_values)
          )
        end
        functions
      end

      # The names of the functions of a group with the templates, by the names of its measures. A comprehension of a
      # template is a function of `@maps` whose term calls the measures of the group by their placeholders, so the
      # templates are of the functions of the same terms with the names of the functions of the group.
      private def defined_group(templates)

        known = @recursions.group(templates)
        if known
          return (known).freeze
        end
        (@recursions.define(templates, @maps.renamed(@recursions.names(templates)))).freeze
      end

      # What the terms of the group in the state are kept by: the names of its measures, the methods whose formulas are
      # being read, a call of which is an error, and what a term reads of the state, the versions of its fields. It is
      # nil where the terms are read again: where a formula is read to find the methods that it calls, or where it is
      # declared, which read it in another way, and in the formulas of the methods that call each other, whose calls
      # are their placeholders in one state only.
      private def recursed_key(group, state); group.freeze
        if !@probing.nil? || @declaring || @given || !@defining_groups.empty?
          return nil
        end
        ::Parfe::TypeChecker::Verifier::RecursedKey.new(measures: group.map { |member| member.name }, defining: @defining.dup, heap: state.heap, began: state.began)
      end

      # The term of a measure of a group in the state, with the names of its parameters in the queries
      private def recursive_template(definition, state)

        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        variables = ::Hash.new()
        parameters = ::Array.new()
        definition.node.parameters.each_with_index do |parameter, index|
          parameter_name = "?r.#{definition.name.join("::".freeze)}.#{index}".freeze
          parameters << parameter_name
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(parameter_name), type: @definitions.resolve(parameter.type, context))
        end
        # The quantifiers of the term are numbered from the first, so that a call in a quantifier, which is of one that is
        # numbered after it, is of the same function as the others
        binding = @binding
        @binding = 0
        found = measure_term(definition, variables, state, true)
        @binding = binding
        unless found
          return nil
        end
        decreasing = recursive_decreases(definition, variables, state)
        recursion_template(definition.name, parameters, found, @definitions.resolve(definition.node.return_type, context), decreasing)
      end

      # The function of a measure or of a method of a group, whose term is `found`, of the type `declared`: a formula
      # where it is of `bool`
      private def recursion_template(name, parameters, found, declared, decreasing); name.freeze
        unless @subtyping.subtype?(declared, ::Parfe::TypeChecker::Types::Bool.new())
          return ::Parfe::TypeChecker::Recursions::Template.new(
            measure: name, parameters: parameters.dup, body: found.term, sort: "Value".freeze, type: declared, decreases: decreasing ? decreasing.dup : nil
          )
        end
        term = found.term
        body =
          if term.is_a?(::Parfe::TypeChecker::SMT::Apply) && term.function == "ite".freeze && term.arguments[1] == true_value && term.arguments[2] == false_value
            term.arguments.fetch(0)
          else
            ::Parfe::TypeChecker::SMT.equality(term, true_value)
          end
        ::Parfe::TypeChecker::Recursions::Template.new(measure: name, parameters: parameters.dup, body: body, sort: "Bool".freeze, type: declared, decreases: decreasing ? decreasing.dup : nil)
      end

      # The numbers of the terms of `decreases` of a measure of a group in the state, with the names of its parameters
      # in the queries, and nil where one of them is not an integer, and where `check_decreases` reports an error of
      # them: of a group whose measures do not have as many of them, and of terms that call a measure of the group
      private def recursive_decreases(definition, variables, state)

        decreasing = definition.node.decreases
        group = @measure_calls.group(definition)
        unless decreasing && group && group.all? { |member| same_count?(member.node.decreases, decreasing) }
          return nil
        end
        if @measure_calls.calls(decreasing.terms, definition).any? { |site| group.any? { |member| member.name == site.callee.name } }
          return nil
        end
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        terms = decreases_terms(decreasing.terms, ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: state, post: nil, result: nil, type_context: context, narrowed: {}.freeze, called: true), "a measure".freeze)
        terms && terms.all? { |ordered| ordered.kind == :integer } ? terms.map { |ordered| ordered.term } : nil
      end

      # Whether `decreases` of a measure has as many terms as the other one
      private def same_count?(clause, other)
        clause ? clause.terms.size == other.terms.size : false
      end

      # That the terms of `decreases` of the measure, which `Ordered` orders, decrease at each call of a measure of its
      # group in its term, in their order: a term decreases, after the terms before it that are the same. The measures
      # of a group have as many terms.
      private def check_decreases(definition, group, variables); group.freeze

        node = definition.node
        decreasing = node.decreases
        unless decreasing
          others = group.reject { |member| member.name == definition.name }.map { |member| "`#{member.node.name}`" }
          through = others.empty? ? "".freeze : " through #{others.join(", ".freeze)}"
          error("`#{node.name}` calls itself#{through}: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller", node.name_location)
          return
        end
        if group.any? { |member| !member.node.decreases.nil? && !same_count?(member.node.decreases, decreasing) }
          error("the measures that call each other have as many terms in `decreases`".freeze, decreasing.location)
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
        state = ::Parfe::TypeChecker::Locals.empty(@values)
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: state, post: nil, result: nil, type_context: context, narrowed: {}.freeze)
        caller = decreases_terms(decreasing.terms, scope, "a measure".freeze)
        unless caller
          return
        end
        labels = ::Parfe::Shared::Table.new()
        variables.each { |name, bound| labels[name.to_s] = bound.term }
        @measure_calls.sites(definition, group).dup.freeze.each do |site|
          check_site(definition, site, scope, caller, labels)
        end
      end

      # That `decreases` decreases at the call of the site
      private def check_site(definition, site, scope, caller, labels)

        callee = site.callee
        text = site.node.location.text
        if site.within != :nothing && site.within != :each
          error("`#{definition.node.name}` calls `#{callee.node.name}` in a quantifier or a sum, which is not supported yet", site.node.location)
          return
        end
        callee_decreases = callee.node.decreases
        unless callee_decreases && callee_decreases.terms.size == caller.size
          return
        end
        current = scope
        facts = ::Array.new()
        # A condition is of the scope with the `let`s before it, and narrows what is written after it, as the term does
        (0..site.lets.size).each do |count|
          let_binding = count > 0 ? site.lets.fetch(count - 1) : nil
          if let_binding.is_a?(::Parfe::AST::Spec::Let)
            bound = value(let_binding.value, current, ::Parfe::Shared::Table.new())
            unless bound
              return
            end
            current = current.with(variables: current.variables.merge({ let_binding.name => bound }.freeze))
          elsif let_binding
            # A call in a comprehension is of an element of its sequence, any of them: the one at an index that is
            # not known
            binder = let_binding.binder
            if let_binding.is_a?(::Parfe::AST::Spec::Entries)
              # A call in a map is of a key of it, any of them, and of its value
              given = value(binder.domain, current, ::Parfe::Shared::Table.new())
              source = given ? key_source(given, binder.domain, current) : nil
              unless source
                return
              end
              key = ::Parfe::TypeChecker::SMT.named(@values.fresh("key".freeze, source.keys))
              facts << ::Parfe::TypeChecker::Maps.key_of(source.domain, source.term, key)
              bound = current.variables.merge({ binder.name => ::Parfe::TypeChecker::Bound.new(term: key, type: binder_type(binder, source.keys, "keys".freeze, current)) }.freeze)
              item = let_binding.value
              read = item ? value_of_key(source, key) : nil
              if item && read
                bound[item] = read
              end
              current = current.with(variables: bound)
              next
            end
            sequence = value(binder.domain, current, ::Parfe::Shared::Table.new())
            elements = sequence ? element_type(sequence.type) : nil
            unless sequence && elements
              return
            end
            index = ::Parfe::TypeChecker::SMT.named(@values.fresh("each".freeze, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)))
            place = ::Parfe::TypeChecker::SMT.number_of(index)
            parts = ::Parfe::TypeChecker::SMT.sequence_of(sequence.term)
            facts << ::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), place].freeze)
            facts << ::Parfe::TypeChecker::SMT.apply("<".freeze, [place, ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [parts].freeze)].freeze)
            element = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [parts, place].freeze), type: binder_type(binder, elements, "elements".freeze, current))
            current = current.with(variables: current.variables.merge({ binder.name => element }.freeze))
          end
          site.conditions.each do |condition|
            next unless condition.lets == count
            term = formula(condition.formula, current, ::Parfe::Shared::Table.new())
            unless term
              return
            end
            facts << (condition.holds ? term : ::Parfe::TypeChecker::SMT.negation(term))
            current = narrow(condition.formula, condition.holds, current, ::Parfe::Shared::Table.new())
          end
        end
        site_node = site.node
        arguments = site_node.is_a?(::Parfe::AST::Spec::Call) ? site_node.arguments : ([].freeze)
        unless arguments.size == callee.node.parameters.size
          return
        end
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: callee.scopes, variables: [].freeze)
        variables = ::Hash.new()
        callee.node.parameters.each_with_index do |parameter, index|
          bound = value(arguments.fetch(index), current, ::Parfe::Shared::Table.new())
          unless bound
            return
          end
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: bound.term, type: @definitions.resolve(parameter.type, context))
        end
        called_scope = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: scope.state, post: nil, result: nil, type_context: context, narrowed: {}.freeze, called: true)
        called = decreases_terms(callee_decreases.terms, called_scope, "a measure".freeze)
        own_decreases = definition.node.decreases
        unless called && own_decreases
          return
        end
        terms = own_decreases.terms.map { |term| term.location.text }.join(", ".freeze)
        goal = decreasing(called, caller)
        unless goal
          other = callee_decreases.terms.map { |term| term.location.text }.join(", ".freeze)
          error("`decreases #{terms}` of `#{definition.node.name}` and `decreases #{other}` of `#{callee.node.name}` have terms of different kinds, at the call `#{text}`", site.node.location)
          return
        end
        message = "`decreases #{terms}` of `#{definition.node.name}` does not decrease at the call `#{text}`"
        # What a call of the group is, which is what the measure is where the calls end, is not known here: the calls
        # before this one, in its conditions and its arguments, are of the values that they are of, which are of the
        # types of the measures. The measures of the other groups are known, as their calls end.
        group = @measure_calls.group(definition)
        functions = group ? recursive_functions(group, scope.state) : nil
        @ending = (functions ? functions.values : [].freeze).freeze
        proved = prove(facts, goal, labels)
        @ending = [].freeze
        report(proved, message, site.node.location, labels)
      end

      # --- Terms of `decreases`
      #
      # A term of `decreases` of a method, a loop, a measure, or a lemma is an integer, which is smaller where it is
      # smaller and is not negative where it is compared, a set, which is smaller where it is a subset that is not the
      # same set, as a set is finite, or a value of a `data`, a tuple, or a frozen array or a frozen hash of them,
      # which is smaller where it is the value of a field of it, an element of a frozen array or of a tuple, or a value
      # of a frozen hash, as a value of a `data` is made after the values of its fields, and an array or a hash is
      # frozen after its elements or its values are made. Z3 reads the order of these values as `rank.of`, an integer
      # of the values, which a query says is smaller of the value of a field of a `data`, of the type of a `data` or of
      # a frozen array or a frozen hash of them, than of the value that has it, of an element of a frozen array than of
      # the array, and of a value of a frozen hash than of the hash.

      # A term of `decreases` of the `kind`, `:integer`, `:set`, or `:data`, with its term: the number of an integer,
      # and the members of a set
      ::Parfe::TypeChecker::Verifier::Ordered = ::Data.define(:kind, :term); class ::Parfe::TypeChecker::Verifier::Ordered
      end

      # The terms of `decreases` of the `kind`, as "a method", or nil after reporting an error. `labels` takes the texts
      # of the values that they read.
      def decreases_terms(terms, scope, kind, labels = ::Parfe::Shared::Table.new()); terms.freeze

        integer = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
        terms.map do |term|
          bound = value(term, scope, labels)
          unless bound
            return nil
          end
          set = set_members(bound.type) ? members_of(bound, term) : nil
          if @subtyping.subtype?(bound.type, integer)
            ::Parfe::TypeChecker::Verifier::Ordered.new(kind: :integer, term: ::Parfe::TypeChecker::SMT.number_of(bound.term))
          elsif set
            ::Parfe::TypeChecker::Verifier::Ordered.new(kind: :set, term: ::Parfe::TypeChecker::SMT.set_of(bound.term))
          elsif ranked_values?(bound.type)
            ::Parfe::TypeChecker::Verifier::Ordered.new(kind: :data, term: bound.term)
          else
            error("`decreases` of #{kind} takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `#{term.location.text}` is `#{bound.type}`", term.location)
            return nil
          end
        end
      end

      # That the terms of `decreases` of a call are smaller than those where it is made: one of them is smaller, after
      # those that are the same. It is nil where two of them are of different kinds.
      def decreasing(called, caller)
        unless called.size == caller.size && called.each_with_index.all? { |ordered, index| ordered.kind == caller.fetch(index).kind }
          return nil
        end
        alternatives = (0...caller.size).map do |index|
          same = (0...index).map { |before| ::Parfe::TypeChecker::SMT.equality(called.fetch(before).term, caller.fetch(before).term) }
          ::Parfe::TypeChecker::SMT.conjunction(same + [smaller_term(called.fetch(index), caller.fetch(index))].freeze)
        end
        ::Parfe::TypeChecker::SMT.disjunction(alternatives)
      end

      private def smaller_term(called, caller)
        case caller.kind
        when :integer
          ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), caller.term].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [called.term, caller.term].freeze)].freeze)
        when :set
          ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("set.subset".freeze, [called.term, caller.term].freeze), ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(called.term, caller.term))].freeze)
        else
          ::Parfe::TypeChecker::SMT.apply("<".freeze, [::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [called.term].freeze), ::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [caller.term].freeze)].freeze)
        end
      end

      # Whether the values of the type are values of `data`, or nil
      private def data_path?(path)
        definition = @definitions.class_definition(path)
        definition ? definition.kind == :data : false
      end

      # What the query says of `rank.of`, where it reads it: that it is smaller of the value of each field of a `data`
      # that it reads, whose values are values of `data`, frozen arrays or frozen hashes of them, or nil, than of the
      # value of the `data` that has it, of each element that it reads of a frozen array of such values, or of a tuple,
      # than of the array, and of each value that it reads of a frozen hash of such values than of the hash, and than
      # of the value of the `data` whose field the array or the hash is. Of nil, it is the smallest, of a frozen array
      # or a frozen hash, larger than of its elements or its values, and of a value of a `data`, larger than of those
      # of its fields and of the elements and the values of its arrays and its hashes.
      #
      # A frozen array or a frozen hash of a field is frozen where the value of the `data` is made, which it was
      # before, and it does not change: it does not have the value, which a field of `Array⟨T⟩` or of `Hash⟨K, V⟩`
      # could be given after. A frozen array has the elements that it had where it was frozen, which were made before,
      # and its elements are values of `data` or tuples, which are not arrays or hashes that change: it does not have
      # itself, and neither does a frozen hash, of its values. The value of a key that a hash does not have is nil,
      # which is not smaller.
      private def rank_facts(survey)

        unless survey.functions.key?("rank.of".freeze)
          return ::Array.new()
        end
        applications = survey.applications.freeze
        facts = applications.select { |application| !@values.version(application.function).nil? }.filter_map do |application|
          owner = data_field(application)
          if owner
            object = application.arguments.fetch(0)
            ::Parfe::TypeChecker::SMT.implication(instance_of(owner, object), ::Parfe::TypeChecker::SMT.apply("<".freeze, [::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [application].freeze), ::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [object].freeze)].freeze))
          end
        end
        applications.select { |application| application.function == "seq.nth".freeze }.freeze.each do |element|
          sequence = element.arguments[0]
          index = element.arguments[1]
          array = sequence ? frozen_elements(sequence) : nil
          unless array && sequence && index
            next
          end
          within = [::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), index].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [index, ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)].freeze)].freeze
          # A tuple has as many elements as its type has members
          tuple = written_type(array)
          if tuple.is_a?(::Parfe::TypeChecker::Types::Tuple)
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze), ::Parfe::TypeChecker::SMT.number(tuple.types.size))
          end
          if ranked_array?(array)
            facts << ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction(within), ::Parfe::TypeChecker::SMT.apply("<".freeze, [::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [element].freeze), ::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [array].freeze)].freeze))
          end
          array_facts(array, element, within, facts)
        end
        # A value of a frozen hash, which is not nil, as that of a key that the hash does not have is
        applications.select { |application| application.function == "select".freeze && application.arguments.size == 2 }.freeze.each do |value|
          map = value.arguments[0]
          hash = map ? frozen_entries(map) : nil
          unless hash
            next
          end
          found = ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(value, nil_value))
          if ranked_array?(hash)
            facts << ::Parfe::TypeChecker::SMT.implication(found, ::Parfe::TypeChecker::SMT.apply("<".freeze, [::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [value].freeze), ::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [hash].freeze)].freeze))
          end
          array_facts(hash, value, [found].freeze, facts)
        end
        facts.dup
      end

      # That the element of the array, or the value of the hash, is smaller than the value of the `data` whose field the
      # array or the hash is, with what holds where it is one. A field that each class of a union has is `ite` of those of the classes.
      private def array_facts(array, element, holding, facts); holding.freeze


        unless array.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        parts = array.arguments
        if array.function == "ite".freeze && parts.size == 3
          array_facts(parts.fetch(1), element, holding + [parts.fetch(0)].freeze, facts)
          array_facts(parts.fetch(2), element, holding + [::Parfe::TypeChecker::SMT.negation(parts.fetch(0))].freeze, facts)
          return
        end
        owner = parts.size == 1 ? data_field(array) : nil
        if owner
          object = parts.fetch(0)
          facts << ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction(holding + [instance_of(owner, object)].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [element].freeze), ::Parfe::TypeChecker::SMT.apply("rank.of".freeze, [object].freeze)].freeze))
        end
      end

      # Whether the value, where it is an array or a hash, is a frozen array or a frozen hash of values of `data`, or a
      # tuple, by the type of its name or of its field
      private def ranked_array?(value)
        subject = written_type(value)
        subject ? ranked_values?(subject) : false
      end

      # The type of the name or of the field that the value is written as, or nil
      private def written_type(value)
        case value
        when ::Parfe::TypeChecker::SMT::Name
          @values.type_of(value.name)
        when ::Parfe::TypeChecker::SMT::Apply
          family = @values.family(value.function)
          version = @values.version(value.function)
          family ? family.type : (version ? version.type : nil)
        end
      end

      # The path of the `data` whose field the application reads, where the field does not change and its values are
      # values of `data`, frozen arrays or frozen hashes of them, or nil, or nil
      private def data_field(application)
        family = @values.family(application.function)
        path, _, _field = application.function.rpartition(".".freeze)
        owner = path.delete_prefix("::".freeze).split("::".freeze).map { |part| part.to_sym }
        unless family && !family.mutable && !path.empty? && data_path?(owner)
          return nil
        end
        ranked_values?(family.type) ? owner : nil
      end

      # The array that the elements of a sequence are of, where they are those of a frozen `Array` in it, as the field
      # `(Node.children t)` of `(seq.of (|Array#elements| (|Array#frozen| (Node.children t))))`, or nil
      private def frozen_elements(sequence)
        unless sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && sequence.function == "seq.of".freeze
          return nil
        end
        observed = sequence.arguments.fetch(0)
        unless observed.is_a?(::Parfe::TypeChecker::SMT::Apply) && observed.function == "Array#elements".freeze
          return nil
        end
        state = observed.arguments.fetch(0)
        unless state.is_a?(::Parfe::TypeChecker::SMT::Apply) && @values.frozen_version?(state.function)
          return nil
        end
        state.arguments.fetch(0)
      end

      # Whether the values of the type are values of `data`, frozen arrays or frozen hashes whose elements or values
      # are values of `data`, tuples, or nil, tuples, or nil
      private def ranked_values?(subject)
        found = @subtyping.opened(subject).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
        !found.empty? && found.all? do |member|
          case member
          when ::Parfe::TypeChecker::Types::Tuple
            true
          when ::Parfe::TypeChecker::Types::ClassInstance
            data_path?(member.name) ||
              (member.name == [:Array].freeze && frozen_ownership?(member.ownership) && contained_values?(member.arguments.fetch(0))) ||
              (member.name == [:Hash].freeze && frozen_ownership?(member.ownership) && contained_values?(member.arguments.fetch(1)))
          else
            false
          end
        end
      end

      # Whether the values of the type are values of `data`, tuples, or nil: what a frozen array or a frozen hash has,
      # which were made before it was frozen, and are not arrays or hashes that could have it
      private def contained_values?(subject)
        found = @subtyping.opened(subject).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
        !found.empty? && found.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::Tuple) || (member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && data_path?(member.name)) }
      end

      # The hash that the entries of a map are of, where they are those of a frozen `Hash` in it, as the field
      # `(Record.fields t)` of `(map.of (|Hash#entries| (|Hash#frozen| (Record.fields t))))`, or nil
      private def frozen_entries(map)
        unless map.is_a?(::Parfe::TypeChecker::SMT::Apply) && map.function == "map.of".freeze
          return nil
        end
        observed = map.arguments.fetch(0)
        unless observed.is_a?(::Parfe::TypeChecker::SMT::Apply) && observed.function == "Hash#entries".freeze
          return nil
        end
        state = observed.arguments.fetch(0)
        unless state.is_a?(::Parfe::TypeChecker::SMT::Apply) && @values.frozen_version?(state.function)
          return nil
        end
        state.arguments.fetch(0)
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
      ::Parfe::TypeChecker::Verifier::RuleReading = ::Data.define(:scope, :terms, :bound); class ::Parfe::TypeChecker::Verifier::RuleReading; def initialize(scope:, terms:, bound:) = super(scope: scope, terms: terms.freeze, bound: bound.freeze)
      end

      # The formula of a least predicate of the arguments, which are the variables of the scope: one of the rules
      # derives them, with its variables for what its conclusion has of them
      private def least_formula(definition, scope)

        found = least_rules(definition, scope)
        found ? ::Parfe::TypeChecker::SMT.disjunction(found.map { |derives, _value| derives }) : nil
      end

      # The term of a least function of the arguments, which are the variables of the scope: the value of the first rule
      # that derives one, or nil
      private def least_value(definition, scope)

        found = least_rules(definition, scope)
        unless found
          return nil
        end
        found.reverse.reduce(nil_value) { |otherwise, (derives, value)| ::Parfe::TypeChecker::SMT.condition(derives, value || nil_value, otherwise) }
      end

      # What each rule of a least predicate or function derives of the arguments, which are the variables of the scope:
      # the formula where it does, and the term of the value of a function, or nil
      private def least_rules(definition, scope)


        parameters = definition.node.parameters
        arguments = ::Hash.new()
        parameters.each_with_index { |parameter, index| arguments[:"$#{index}"] = scope.variables.fetch(parameter.name) }
        base = scope.with(variables: arguments)
        functions = least_functions(definition, scope.state)
        declared = @definitions.resolve(definition.node.return_type, scope.type_context)
        group = @measure_calls.group(definition) || ([].freeze)
        deriving = group.select { |member| least_function?(member) }.map { |member| member.name }.freeze
        (definition.node.rules || ([].freeze)).map do |rule|
          @deriving << deriving
          reading = rule_reading(definition, rule, base)
          @path << (reading ? ::Parfe::TypeChecker::SMT.conjunction(reading.terms) : ::Parfe::TypeChecker::SMT.truth)
          collecting = @collecting
          written = ::Parfe::Shared::Log.new()
          @collecting = collecting ? collecting.with(written: written) : nil
          bound = reading && rule.value ? value(rule.value, reading.scope, ::Parfe::Shared::Table.new()) : nil
          @collecting = collecting
          @path.pop
          @deriving.pop
          unless reading
            return nil
          end
          terms = reading.terms.dup
          value = nil
          rule_value = rule.value
          if rule_value
            unless bound
              return nil
            end
            unless @subtyping.subtype?(bound.type, declared)
              error("`#{definition.node.name}` is `#{declared}`, and the value of the rule is `#{bound.type}`", rule_value.location)
              return nil
            end
            term = bound.term
            value = term
            terms << ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(term, nil_value))
          end
          # Each call of a function of the group has a value where the rule derives
          calls = ::Array.new()
          read = (value ? terms + [value].freeze : terms.dup).freeze
          listed = ::Hash.new()
          read.each { |term| least_calls(term, functions, calls, listed) }
          valued = calls.uniq.map { |call| ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(call, nil_value)) }
          if collecting
            written.to_a.each { |made| collecting.written << made.with(facts: (made.facts + valued).freeze) }
          end
          [::Parfe::TypeChecker::SMT.conjunction(terms + valued), value].freeze
        end
      end

      # The names of the functions of the least functions of the group of a least predicate or function in the state,
      # whose calls in a rule have values where it derives
      private def least_functions(definition, state)

        group = @measure_calls.group(definition)
        unless group && group.any? { |member| least_function?(member) }
          return [].freeze
        end
        names = recursive_functions(group, state)
        unless names
          return [].freeze
        end
        (group.select { |member| least_function?(member) }.map { |member| names.fetch(member.name) }).freeze
      end

      private def least_function?(definition)
        rules = definition.node.rules
        first = rules ? rules.first : nil
        first ? !first.value.nil? : false
      end

      # The calls of the functions in the term, outside the quantifiers. `read` has the terms that are read.
      private def least_calls(term, functions, found, read)


        unless term.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        if read.key?(term)
          return
        end
        read[term] = true
        term.arguments.each { |argument| least_calls(argument, functions, found, read) }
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
          error("`#{node.name}` takes #{count} #{count == 1 ? "argument".freeze : "arguments".freeze}", conclusion.location)
          return nil
        end
        reading = ::Parfe::TypeChecker::Verifier::RuleReading.new(scope: base, terms: [].freeze, bound: {}.freeze)
        conclusion.arguments.each_with_index do |argument, index|
          before = reading
          unless before
            return nil
          end
          target = ::Parfe::AST::Spec::Variable.new(name: :"$#{index}", location: argument.location)
          reading = rule_pattern(argument, target, before, definition.scopes)
        end
        ::Parfe::TypeChecker::MeasureCalls.conjuncts(rule.premises).freeze.each do |conjunct|
          before = reading
          unless before
            return nil
          end
          equation = ::Parfe::TypeChecker::MeasureCalls.binding(conjunct, before.bound)
          reading = equation ? rule_pattern(equation.fetch(0), equation.fetch(1), before, definition.scopes) : rule_premise(conjunct, before, definition.scopes)
        end
        read = reading
        unless read
          return nil
        end
        rule_value = rule.value
        free = rule_value ? rule_free(rule_value, read.scope.variables, {}.freeze, definition.scopes) : nil
        if free
          error(
            "`#{free.name}` is not a variable of the rule, which are the names of its conclusion and of the equations of its premises, as `full` of `placed(n) = full`",
            free.location
          )
          return nil
        end
        read
      end

      # The reading with a formula of the rule that holds where it derives, which narrows the types after it
      private def rule_premise(node, reading, scopes); scopes.freeze

        free = rule_free(node, reading.scope.variables, {}.freeze, scopes)
        if free
          error(
            "`#{free.name}` is not a variable of the rule, which are the names of its conclusion and of the equations of its premises, as `full` of `placed(n) = full`: write `∃ #{free.name} :: T.` before the premises that read another value",
            free.location
          )
          return nil
        end
        choosing = @choosing
        @choosing = true
        term = formula(node, reading.scope, ::Parfe::Shared::Table.new())
        @choosing = choosing
        unless term
          return nil
        end
        reading.with(scope: narrow(node, true, reading.scope, ::Parfe::Shared::Table.new()), terms: reading.terms + [term].freeze)
      end

      # The reading with the term of a rule matched with `target`, the term of an argument or of the other side of an
      # equation: a variable that the term names first is the part of the target where it is, and the formulas hold
      # where the target has the shape of the term. A term is a variable, `s + [x]`, `[x] + s`, `n + 2`, a value of a
      # `data` with its fields, or a term of the variables before it.
      private def rule_pattern(node, target, given_reading, scopes); scopes.freeze


        reading = given_reading
        location = node.location
        case node
        when ::Parfe::AST::Spec::Variable
          unless reading.bound.key?(node.name)
            bound = value(target, reading.scope, ::Parfe::Shared::Table.new())
            unless bound
              return nil
            end
            return reading.with(
              scope: reading.scope.with(variables: reading.scope.variables.merge({ node.name => bound }.freeze)), bound: reading.bound.merge({ node.name => true }.freeze)
            )
          end
        when ::Parfe::AST::Spec::Binary
          left = node.left
          right = node.right
          if node.operator == :+ && right.is_a?(::Parfe::AST::Spec::Sequence) && right.elements.size == 1
            size = rule_call(target, :size, [].freeze, location)
            last = ::Parfe::AST::Spec::Binary.new(operator: :-, left: size, right: ::Parfe::AST::Spec::Literal.new(value: 1, location: location), location: location)
            premised = rule_premise(::Parfe::AST::Spec::Comparison.new(operands: [size, ::Parfe::AST::Spec::Literal.new(value: 0, location: location)].freeze, operators: [:>].freeze, location: location), reading, scopes)
            patterned = premised ? rule_pattern(left, rule_call(target, :first, [last].freeze, location), premised, scopes) : nil
            return patterned ? rule_pattern(right.elements.fetch(0), rule_call(target, :[], [last].freeze, location), patterned, scopes) : nil
          end
          if [:+, :-].freeze.include?(node.operator) && right.is_a?(::Parfe::AST::Spec::Literal) && right.value.is_a?(::Integer) && !rule_closed?(left, reading.bound)
            # `n + 2` is the argument, of the variable that is 2 less
            other = node.operator == :+ ? :- : :+
            return rule_pattern(left, ::Parfe::AST::Spec::Binary.new(operator: other, left: target, right: right, location: location), reading, scopes)
          end
          if node.operator == :+ && left.is_a?(::Parfe::AST::Spec::Sequence) && left.elements.size == 1
            size = rule_call(target, :size, [].freeze, location)
            rest = ::Parfe::AST::Spec::Binary.new(operator: :-, left: size, right: ::Parfe::AST::Spec::Literal.new(value: 1, location: location), location: location)
            premised = rule_premise(::Parfe::AST::Spec::Comparison.new(operands: [size, ::Parfe::AST::Spec::Literal.new(value: 0, location: location)].freeze, operators: [:>].freeze, location: location), reading, scopes)
            first = rule_call(target, :[], [::Parfe::AST::Spec::Literal.new(value: 0, location: location)].freeze, location)
            patterned = premised ? rule_pattern(left.elements.fetch(0), first, premised, scopes) : nil
            return patterned ? rule_pattern(right, rule_call(target, :last, [rest].freeze, location), patterned, scopes) : nil
          end
        when ::Parfe::AST::Spec::Data, ::Parfe::AST::Spec::Call
          written = node.is_a?(::Parfe::AST::Spec::Data) ? node.type : @definitions.written_type(node, scopes)
          created = written ? @definitions.resolve(written, reading.scope.type_context) : nil
          created_name = created.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? created.name : nil
          data_definition = created_name ? @definitions.class_definition(created_name) : nil
          if written && created_name && data_definition && data_definition.kind == :data && !rule_closed?(node, reading.bound)
            fields = data_fields(created_name)
            unless fields.size == node.arguments.size
              listed = fields.map { |field| "`#{field.name}`" }.join(", ".freeze)
              error("`#{written.path.join("::".freeze)}` has #{fields.size} #{fields.size == 1 ? "field".freeze : "fields".freeze}: #{listed}", location)
              return nil
            end
            current = rule_premise(::Parfe::AST::Spec::Is.new(subject: target, type: written, location: location), reading, scopes)
            node.arguments.each_with_index do |argument, index|
              field = fields.fetch(index)
              before = current
              current = before ? rule_pattern(argument, rule_call(target, field.name, [].freeze, location), before, scopes) : nil
            end
            return current
          end
        end
        # A term of the variables before it, which the target is
        rule_premise(::Parfe::AST::Spec::Comparison.new(operands: [node, target].freeze, operators: [:"="].freeze, location: location), reading, scopes)
      end

      # The first name of the node that is not a variable of the rule, `variables`, of a quantifier or `let` in it, or a
      # measure, or nil
      private def rule_free(node, variables, bound, scopes); scopes.freeze

        case node
        when ::Parfe::AST::Spec::Variable
          if variables.key?(node.name) || bound.key?(node.name) || @definitions.resolve_measure(node.name, scopes)
            return nil
          end
          node
        when ::Parfe::AST::Spec::Quantifier
          inner = bound.dup
          node.binders.each do |binder|
            found = rule_free(binder.domain, variables, inner, scopes)
            if found
              return found
            end
            inner[binder.name] = true
          end
          rule_free(node.body, variables, inner, scopes)
        when ::Parfe::AST::Spec::Sum
          inner = bound.dup
          node.binders.each do |binder|
            found = rule_free(binder.domain, variables, inner, scopes)
            if found
              return found
            end
            inner[binder.name] = true
          end
          rule_free(node.body, variables, inner, scopes)
        when ::Parfe::AST::Spec::Comprehension
          found = rule_free(node.binder.domain, variables, bound, scopes)
          found || rule_free(node.body, variables, bound.merge({ node.binder.name => true }.freeze), scopes)
        when ::Parfe::AST::Spec::Entries
          found = rule_free(node.binder.domain, variables, bound, scopes)
          inner = bound.merge({ node.binder.name => true }.freeze)
          item = node.value
          if item
            inner[item] = true
          end
          found || rule_free(node.body, variables, inner, scopes)
        when ::Parfe::AST::Spec::Let
          found = rule_free(node.value, variables, bound, scopes)
          found || rule_free(node.body, variables, bound.merge({ node.name => true }.freeze), scopes)
        when ::Parfe::AST::Spec::Range, ::Parfe::AST::Spec::Binary
          rule_free(node.left, variables, bound, scopes) || rule_free(node.right, variables, bound, scopes)
        when ::Parfe::AST::Spec::Unary
          rule_free(node.operand, variables, bound, scopes)
        when ::Parfe::AST::Spec::Is, ::Parfe::AST::Spec::Post
          rule_free(node.subject, variables, bound, scopes)
        when ::Parfe::AST::Spec::If
          rule_free(node.condition, variables, bound, scopes) || rule_free(node.then_branch, variables, bound, scopes) ||
            rule_free(node.else_branch, variables, bound, scopes)
        when ::Parfe::AST::Spec::InstanceVariable
          receiver = node.receiver
          receiver ? rule_free(receiver, variables, bound, scopes) : nil
        when ::Parfe::AST::Spec::Call
          receiver = node.receiver
          found = receiver ? rule_free(receiver, variables, bound, scopes) : nil
          if found
            return found
          end
          node.arguments.each do |argument|
            in_argument = rule_free(argument, variables, bound, scopes)
            if in_argument
              return in_argument
            end
          end
          nil
        when ::Parfe::AST::Spec::Comparison
          node.operands.each do |operand|
            found = rule_free(operand, variables, bound, scopes)
            if found
              return found
            end
          end
          nil
        when ::Parfe::AST::Spec::Sequence
          node.elements.each do |element|
            found = rule_free(element, variables, bound, scopes)
            if found
              return found
            end
          end
          nil
        when ::Parfe::AST::Spec::Set
          node.elements.each do |element|
            found = rule_free(element, variables, bound, scopes)
            if found
              return found
            end
          end
          nil
        when ::Parfe::AST::Spec::Data
          node.arguments.each do |argument|
            found = rule_free(argument, variables, bound, scopes)
            if found
              return found
            end
          end
          nil
        when ::Parfe::AST::Spec::Map
          node.entries.each do |entry|
            found = rule_free(entry.key, variables, bound, scopes) || rule_free(entry.value, variables, bound, scopes)
            if found
              return found
            end
          end
          nil
        else
          nil
        end
      end

      # Whether the term names only the variables before it
      private def rule_closed?(node, variables)
        names = ::Hash.new()
        ::Parfe::TypeChecker::MeasureCalls.variables(node, names)
        names.keys.all? { |name| variables.key?(name) }
      end

      private def rule_call(receiver, name, arguments, location); arguments.freeze
        ::Parfe::AST::Spec::Call.new(receiver: receiver, name: name, name_location: location, arguments: arguments, location: location)
      end

      # Reports the errors of a least predicate or function: of its rules, of the measures that it calls and that call
      # it, and of a function whose rules derive two values of the same arguments
      private def check_least(definition, variables)

        node = definition.node
        if least_function?(definition)
          declared = @definitions.resolve(node.return_type, ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze))
          unless @subtyping.subtype?(::Parfe::TypeChecker::Types::Nil.new(), declared)
            error("`#{node.name}` is nil of the arguments that its rules do not derive, so its type is one with nil, as `#{declared}?`", node.return_type.location)
            return
          end
        end
        collecting = new_collecting([].freeze)
        @collecting = collecting
        measure_term(definition, variables, ::Parfe::TypeChecker::Locals.empty(@values), false)
        @collecting = nil
        check_written(collecting, "`#{node.name}`", variables)
        group = @measure_calls.group(definition)
        if group
          measures = group.reject { |member| member.node.rules }
          unless measures.empty?
            listed = measures.map { |member| "`#{member.node.name}`" }.join(", ".freeze)
            error("`#{node.name}` and #{listed} call each other: a least predicate or function and a measure do not call each other", node.name_location)
            return
          end
          @measure_calls.sites(definition, group).dup.freeze.each do |site|
            # A derivation has one of the call for a value of `∃`, and many for `∀`. The calls of a function are premises
            # that they have values, which are written outside the quantifiers.
            if site.within == :every || site.within == :each || (site.within == :some && least_function?(site.callee))
              error("`#{node.name}` reads `#{site.callee.node.name}` in a quantifier, a sum, or a comprehension, which is not supported yet", site.node.location)
            end
          end
          # The calls of the functions of the group are premises that they have values, wherever they are
          names = ::Hash.new()
          group.each { |member| names[member.name] = true unless least_function?(member) }
          (node.rules || ([].freeze)).each do |rule|
            bound = ::Parfe::TypeChecker::MeasureCalls.rule_variables(rule)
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
      private def check_unique(definition, variables, group); group.freeze

        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: ::Parfe::TypeChecker::Locals.empty(@values), post: nil, result: nil, type_context: context, narrowed: {}.freeze)
        found = least_rules(definition, scope)
        unless found
          return
        end
        labels = ::Parfe::Shared::Table.new()
        variables.each { |name, bound| labels[name.to_s] = bound.term }
        rules = definition.node.rules
        unless rules
          return
        end
        functions = group ? recursive_functions(group, scope.state) : nil
        derived = found.freeze
        derived.each_with_index do |(derives, value), index|
          derived.each_with_index do |(other_derives, other_value), other|
            unless index < other
              next
            end
            @ending = (functions ? functions.values : ([].freeze)).freeze
            proved = prove([derives, other_derives].freeze, ::Parfe::TypeChecker::SMT.equality(value || nil_value, other_value || nil_value), labels)
            @ending = [].freeze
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
        when ::Parfe::AST::Spec::Unary
          check_polarity(node.operand, definition, names, bound, node.operator == :"¬" ? flip(place) : :term)
        when ::Parfe::AST::Spec::Binary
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
        when ::Parfe::AST::Spec::If
          check_polarity(node.condition, definition, names, bound, :both)
          check_polarity(node.then_branch, definition, names, bound, place)
          check_polarity(node.else_branch, definition, names, bound, place)
        when ::Parfe::AST::Spec::Quantifier
          inner = bound.dup
          node.binders.each do |binder|
            check_polarity(binder.domain, definition, names, inner, :term)
            inner[binder.name] = true
          end
          check_polarity(node.body, definition, names, inner, place)
        when ::Parfe::AST::Spec::Sum
          inner = bound.dup
          node.binders.each do |binder|
            check_polarity(binder.domain, definition, names, inner, :term)
            inner[binder.name] = true
          end
          check_polarity(node.body, definition, names, inner, :term)
        when ::Parfe::AST::Spec::Comprehension, ::Parfe::AST::Spec::Entries
          check_polarity(node.binder.domain, definition, names, bound, :term)
          inner = bound.dup
          inner[node.binder.name] = true
          item = node.is_a?(::Parfe::AST::Spec::Entries) ? node.value : nil
          if item
            inner[item] = true
          end
          check_polarity(node.body, definition, names, inner, :term)
        when ::Parfe::AST::Spec::Let
          check_polarity(node.value, definition, names, bound, :term)
          inner = bound.dup
          inner[node.name] = true
          check_polarity(node.body, definition, names, inner, place)
        when ::Parfe::AST::Spec::Comparison
          node.operands.each { |operand| check_polarity(operand, definition, names, bound, :term) }
        when ::Parfe::AST::Spec::Is
          check_polarity(node.subject, definition, names, bound, :term)
        when ::Parfe::AST::Spec::Range
          check_polarity(node.left, definition, names, bound, :term)
          check_polarity(node.right, definition, names, bound, :term)
        when ::Parfe::AST::Spec::Call, ::Parfe::AST::Spec::Variable
          receiver = node.is_a?(::Parfe::AST::Spec::Call) ? node.receiver : nil
          if node.is_a?(::Parfe::AST::Spec::Call)
            called = node.receiver
            if called
              check_polarity(called, definition, names, bound, :term)
            end
            node.arguments.each { |argument| check_polarity(argument, definition, names, bound, :term) }
          end
          callee = receiver.nil? && !bound.key?(node.name) ? @definitions.resolve_measure(node.name, definition.scopes) : nil
          if callee && names.key?(callee.name) && place != :positive
            placement =
              case place
              when :negative then "where it does not hold, as under `¬` or on the left of `⇒`".freeze
              when :both then "in `⇔` or in the condition of `if`, where it holds and does not".freeze
              else "in a term".freeze
              end
            error("a rule of `#{definition.node.name}` reads `#{callee.node.name}` #{placement}: a rule derives what holds from what holds", node.location)
          end
        when ::Parfe::AST::Spec::Post
          check_polarity(node.subject, definition, names, bound, :term)
        when ::Parfe::AST::Spec::Sequence
          node.elements.each { |element| check_polarity(element, definition, names, bound, :term) }
        when ::Parfe::AST::Spec::Set
          node.elements.each { |element| check_polarity(element, definition, names, bound, :term) }
        when ::Parfe::AST::Spec::Map
          node.entries.each do |entry|
            check_polarity(entry.key, definition, names, bound, :term)
            check_polarity(entry.value, definition, names, bound, :term)
          end
        when ::Parfe::AST::Spec::Data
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

      # A lemma whose proof is being checked, with the names of the lemmas of its group and the terms of its
      # `decreases`, of which the calls of the group are smaller, or the `Derivation` of its `decreases`
      ::Parfe::TypeChecker::Verifier::Proving = ::Data.define(:definition, :group, :terms, :derivation); class ::Parfe::TypeChecker::Verifier::Proving; def initialize(definition:, group:, terms: nil, derivation: nil) = super(definition: definition, group: group.freeze, terms: terms.freeze, derivation: derivation)





      end

      # A derivation of a least predicate or function of a group of them, `decreases means(n, t)` of a lemma: the call
      # of a predicate or function, `predicate`, with the terms of its arguments, and the `height` of the derivation, an
      # `Int`, of the proof of the lemma
      ::Parfe::TypeChecker::Verifier::Derivation = ::Data.define(:predicate, :arguments, :height); class ::Parfe::TypeChecker::Verifier::Derivation; def initialize(predicate:, arguments:, height: nil) = super(predicate: predicate, arguments: arguments.freeze, height: height)
      end

      # What the end of a proof, or of a case of it, shows: the postconditions of the lemma, their formulas with their
      # terms. `types` has what the cases around it say of the types of the values, with which `φ` of `show φ` is read, as
      # `t.length` where `t` is a `Copy`. `location` is where the proof or the case is written.
      ::Parfe::TypeChecker::Verifier::Conclusion = ::Data.define(:lemma, :postconditions, :types, :location); class ::Parfe::TypeChecker::Verifier::Conclusion; def initialize(lemma:, postconditions:, types:, location:) = super(lemma: lemma, postconditions: postconditions.freeze, types: types.freeze, location: location)





      end

      # What a lemma states of the arguments of a call: the arguments of parameters with refinements, with the facts
      # that they are of them, its preconditions with their terms, the terms of its postconditions, and the terms of
      # its `decreases`, or nil, or the `Derivation` of its `decreases`, without a height
      ::Parfe::TypeChecker::Verifier::Stated = ::Data.define(:definition, :refined, :requires, :ensures, :terms, :derivation); class ::Parfe::TypeChecker::Verifier::Stated; def initialize(definition:, refined:, requires:, ensures:, terms: nil, derivation: nil) = super(definition: definition, refined: refined.freeze, requires: requires.freeze, ensures: ensures.freeze, terms: terms.freeze, derivation: derivation)







      end

      # The preconditions of a lemma, the formulas that `∧` joins on the left of the `⇒` of its statement, and its
      # postconditions, those on the right, or of the statement without `⇒`. Each formula of a statement that is
      # `let x = e in φ ⇒ ψ` has the `let` around it.
      private def preconditions(statement)

        if statement.is_a?(::Parfe::AST::Spec::Let)
          return (preconditions(statement.body).map { |part| statement.with(body: part, location: part.location) }).freeze
        end
        (::Parfe::TypeChecker::MeasureCalls.conjuncts(statement.is_a?(::Parfe::AST::Spec::Binary) && statement.operator == :"⇒" ? statement.left : nil)).freeze
      end

      private def postconditions(statement)

        if statement.is_a?(::Parfe::AST::Spec::Let)
          return (postconditions(statement.body).map { |part| statement.with(body: part, location: part.location) }).freeze
        end
        (::Parfe::TypeChecker::MeasureCalls.conjuncts(statement.is_a?(::Parfe::AST::Spec::Binary) && statement.operator == :"⇒" ? statement.right : statement)).freeze
      end

      # Reports the errors of a lemma and of its proof, whose statements are written in `scopes`. `group` is the names
      # of the lemmas that call each other with it in their proofs, in the order they are declared, or nil of a lemma
      # that does not call itself.
      def check_lemma(definition, scopes, group); scopes.freeze; group.freeze

        node = definition.node
        name = node.name
        statement = node.statement
        unless statement
          error("`#{name}` is not a lemma of the specification: one that only the implementation has is stated here, as `lemma #{name}: ∀ n :: Integer. φ`", node.name_location)
          return
        end
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        variables = ::Hash.new()
        node.parameters.each do |parameter|
          if variables.key?(parameter.name)
            error("the variable `#{parameter.name}` is already declared", parameter.location)
          end
          ty = parameter.type
          unless ty
            raise "a variable of the statement of a lemma has a type".freeze
          end
          declared = @definitions.resolve(ty, context)
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: fresh(parameter.name.to_s, declared), type: declared)
        end
        # Each of the formulas narrows the types of those after it, as the left of `∧` and of `⇒` does
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: ::Parfe::TypeChecker::Locals.empty(@values), post: nil, result: nil, type_context: context, narrowed: {}.freeze)
        labels = ::Parfe::Shared::Table.new()
        variables.each { |variable, bound| labels[variable.to_s] = bound.term }
        facts = ::Array.new()
        preconditions(statement).each do |precondition|
          term = formula(precondition, scope, labels)
          if term
            facts << term
          end
          scope = narrow(precondition, true, scope, labels)
        end
        shown = ::Array.new()
        # The proof is of the scope of the preconditions, as it shows the postconditions
        stated = scope
        postconditions(statement).each do |postcondition|
          term = formula(postcondition, stated, labels)
          if term
            shown << [postcondition, term].freeze
          end
          stated = narrow(postcondition, true, stated, labels)
        end
        proving = lemma_proving(definition, scope, facts, labels, group)
        derivation = proving && proving.derivation
        if derivation
          predicate_group = @measure_calls.group(derivation.predicate)
          functions = predicate_group ? prefix_functions(predicate_group, scope.state) : nil
          height = derivation.height
          if functions && height
            facts << derivation_fact(functions, derivation.predicate, ::Parfe::TypeChecker::SMT.integer(height), derivation.arguments)
          end
        end
        body = node.body
        statements =
          case body
          when nil, ::Parfe::AST::ElidedNode
            [].freeze
          else
            body
          end
        unless statements.empty?
          # A proof that is written says what it concludes, by `show`
          conclusion = ::Parfe::TypeChecker::Verifier::Conclusion.new(lemma: name, postconditions: shown, types: [].freeze, location: node.name_location)
          proof(statements, scope.with(type_context: ::Parfe::TypeChecker::TypeContext.new(scopes: scopes, variables: [].freeze)), facts, labels, proving, conclusion)
          return
        end
        # The errors are of the proof, which is where the lemma is written with its body
        shown.each do |postcondition, term|
          message = "the proof of `#{name}` does not show `#{postcondition.location.text.gsub(/\s+/, " ".freeze)}`"
          report(prove(facts, term, labels), message, node.name_location, labels)
        end
      end

      # The lemma as its proof is checked, with the terms of its `decreases` where it calls itself, or the derivation
      # that the facts, its preconditions, show
      private def lemma_proving(definition, scope, facts, labels, group); group.freeze

        node = definition.node
        decreasing = node.decreases
        unless group
          if decreasing
            error("`#{node.name}` does not call itself, and has no `decreases`", decreasing.location)
          end
          return nil
        end
        unless decreasing
          others = group.reject { |member| member == definition.name }.map { |member| "`#{member.fetch(-1)}`" }
          through = others.empty? ? "".freeze : " through #{others.join(", ".freeze)}"
          error("`#{node.name}` calls itself#{through}: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller", node.name_location)
          return ::Parfe::TypeChecker::Verifier::Proving.new(definition: definition, group: group, terms: nil)
        end
        least_predicate = derivation_predicate(decreasing, definition)
        unless least_predicate
          terms = decreases_terms(decreasing.terms, scope, "a lemma".freeze)
          return ::Parfe::TypeChecker::Verifier::Proving.new(definition: definition, group: group, terms: terms)
        end
        call = decreasing.terms.fetch(0)
        unless @measure_calls.group(least_predicate)
          error("`#{least_predicate.node.name}` does not call itself, so a lemma does not decrease its derivations: write `decreases` with integers, sets, or values of `data`", call.location)
          return ::Parfe::TypeChecker::Verifier::Proving.new(definition: definition, group: group, terms: nil)
        end
        arguments = derivation_arguments(least_predicate, call, scope, labels)
        function = least_function?(least_predicate)
        holds = nil
        if arguments
          bound = function ? value(call, scope, labels) : nil
          holds = function ? bound && ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(bound.term, nil_value)) : formula(call, scope, labels)
        end
        unless holds
          return ::Parfe::TypeChecker::Verifier::Proving.new(definition: definition, group: group, terms: nil)
        end
        text = call.location.text.gsub(/\s+/, " ".freeze)
        shown = function ? "that `#{text}` has a value" : "`#{text}`"
        report(prove(facts, holds, labels), "the preconditions of `#{node.name}` do not show #{shown}, whose derivation `decreases` is", call.location, labels)
        height = ::Parfe::TypeChecker::SMT.number_of(fresh("height".freeze, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)))
        ::Parfe::TypeChecker::Verifier::Proving.new(definition: definition, group: group, terms: nil, derivation: ::Parfe::TypeChecker::Verifier::Derivation.new(predicate: least_predicate, arguments: arguments, height: height))
      end

      # The least predicate of `decreases means(n, t)` of a lemma, whose derivations the lemma is proved by induction
      # on, or nil of the integers of `decreases`
      private def derivation_predicate(decreasing, definition)
        terms = decreasing.terms
        call = terms[0]
        unless terms.size == 1 && call.is_a?(::Parfe::AST::Spec::Call) && call.receiver.nil?
          return nil
        end
        least_predicate = @definitions.resolve_measure(call.name, definition.scopes)
        least_predicate && least_predicate.node.rules ? least_predicate : nil
      end

      # The terms of the arguments of the call of a least predicate
      private def derivation_arguments(least_predicate, call, scope, labels)

        parameters = least_predicate.node.parameters
        unless call.is_a?(::Parfe::AST::Spec::Call) && parameters.size == call.arguments.size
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
      private def prefix_functions(group, state); group.freeze

        base = recursive_functions(group, state)
        unless base
          return nil
        end
        @recursing << ::Parfe::TypeChecker::Verifier::Recursing.new(group: group, state: state)
        collecting = @collecting
        @collecting = nil
        @measuring += 1
        templates = group.filter_map { |member| recursive_template(member, state) }
        @measuring -= 1
        @collecting = collecting
        @recursing.pop
        if templates.size < group.size
          return nil
        end
        height = ::Parfe::TypeChecker::SMT.named("?r.k".freeze)
        smaller = ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.apply("-".freeze, [::Parfe::TypeChecker::SMT.number_of(height), ::Parfe::TypeChecker::SMT.number(1)].freeze))
        prefixed = templates.map do |template|
          derived = prefix_calls(template.body, group, smaller, ::Hash.new())
          positive = ::Parfe::TypeChecker::SMT.apply(">".freeze, [::Parfe::TypeChecker::SMT.number_of(height), ::Parfe::TypeChecker::SMT.number(0)].freeze)
          # A function has no value of the derivations of the height 0
          body = template.sort == "Bool".freeze ? ::Parfe::TypeChecker::SMT.conjunction([positive, derived].freeze) : ::Parfe::TypeChecker::SMT.condition(positive, derived, nil_value)
          ::Parfe::TypeChecker::Recursions::Template.new(
            measure: prefix_name(template.measure), parameters: ["?r.k".freeze].freeze + template.parameters, body: body,
            sort: template.sort, type: template.type, decreases: [::Parfe::TypeChecker::SMT.number_of(height)].freeze, link: base.fetch(template.measure)
          )
        end
        found = defined_group(prefixed)
        names = ::Hash.new()
        group.each { |member| names[member.name] = found.fetch(prefix_name(member.name)) }
        names
      end

      # That the least predicate has a derivation of the height of the arguments, or that the least function has a value
      # of one
      private def derivation_fact(functions, least_predicate, height, arguments)
        call = ::Parfe::TypeChecker::SMT.apply(functions.fetch(least_predicate.name), [height].freeze + arguments)
        least_function?(least_predicate) ? ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(call, nil_value)) : call
      end

      private def prefix_name(path)
        path.take(path.size > 0 ? path.size - 1 : 0) + [:"#{path.last}#"].freeze
      end

      # The term with the calls of the predicates of the group, which are their placeholders, made calls of their
      # derivations of the height. `written` has the terms that are written so, by the terms.
      private def prefix_calls(subject, group, height, written); group.freeze


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          found = written[subject]
          if found
            return found
          end
          arguments = subject.arguments.map { |argument| prefix_calls(argument, group, height, written) }
          member = group.find { |candidate| ::Parfe::TypeChecker::Recursions.placeholder(candidate.name) == subject.function }
          made = member ? ::Parfe::TypeChecker::SMT.apply(::Parfe::TypeChecker::Recursions.placeholder(prefix_name(member.name)), [height].freeze + arguments) : ::Parfe::TypeChecker::SMT.apply(subject.function, arguments)
          written[subject] = made
          made
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          subject.with(
            low: low ? prefix_calls(low, group, height, written) : nil, high: high ? prefix_calls(high, group, height, written) : nil,
            set: set ? prefix_calls(set, group, height, written) : nil, body: prefix_calls(subject.body, group, height, written)
          )
        when ::Parfe::TypeChecker::SMT::Sum
          subject.with(sequence: prefix_calls(subject.sequence, group, height, written), body: prefix_calls(subject.body, group, height, written))
        else
          subject
        end
      end

      # The facts after the statements of a proof, which are proved from the facts before them. A name of `let` is its
      # term in the statements after it, so the facts are written with the term, and hold after its case of `if` too.
      # `conclusion` is what the last statement shows, by `show`, or by each case of the `if` or the `case` that it is,
      # and nil in the cases of an `if` or a `case` before it, which give facts to the statements after them.
      private def proof(statements, given_scope, given_facts, labels, proving, conclusion, depth = ::Parfe::TypeChecker::Verifier::DEPTH); statements.freeze


        scope = given_scope
        facts = given_facts
        if depth <= 0
          return facts.dup
        end
        if conclusion && !conclusion.postconditions.empty?
          check_end(statements, conclusion)
        end
        statements.each_with_index do |statement, index|
          concluding = index == statements.size - 1 ? conclusion : nil
          case statement
          when ::Parfe::AST::AssertNode
            term = assertion(statement, facts, scope, labels, proving)
            if term
              facts += [term].freeze
            end
          when ::Parfe::AST::ShowNode
            term = assertion(statement, facts, scope, labels, proving)
            unless concluding
              error("`show` ends a proof, or each case of the `if` or the `case` that ends it: write `assert` of a step before the end".freeze, statement.location)
            end
            if term && concluding
              conclude(statement, term, concluding, labels)
            end
            if term
              facts += [term].freeze
            end
          when ::Parfe::AST::ProofLetNode
            name = statement.name
            if scope.variables.key?(name)
              error("`#{name}` is already a parameter or a name of the proof", statement.name_location)
            end
            bound = value(statement.value, scope, labels)
            unless bound
              # The statements after it, which can read the name, are not checked
              return facts.dup
            end
            scope = scope.with(variables: scope.variables.merge({ name => bound }.freeze))
          when ::Parfe::AST::ProofWitnessNode
            chosen = witness(statement, facts, scope, labels, proving)
            unless chosen
              # The statements after it, which can read the name, are not checked
              return facts.dup
            end
            named, terms = chosen
            facts += terms
            scope = narrow(statement.formula, true, scope.with(variables: scope.variables.merge({ statement.name => named }.freeze)), labels)
          when ::Parfe::AST::ProofIfNode
            condition = formula(statement.condition, scope, labels)
            unless condition
              next
            end
            negation = ::Parfe::TypeChecker::SMT.negation(condition)
            # The branches have the types that the condition narrows, as the right of `⇒` does
            then_scope = narrow(statement.condition, true, scope, labels)
            else_scope = narrow(statement.condition, false, scope, labels)
            then_conclusion = concluding && in_case(concluding, [condition].freeze, statement.location)
            # The end of an `if` without `else` is an error of the `if`
            else_conclusion = concluding && !statement.else_body.empty? ? in_case(concluding, [negation].freeze, statement.location) : nil
            then_facts = proof(statement.then_body, then_scope, facts + [condition].freeze, labels, proving, then_conclusion, depth - 1).drop(facts.size + 1)
            else_facts = proof(statement.else_body, else_scope, facts + [negation].freeze, labels, proving, else_conclusion, depth - 1).drop(facts.size + 1)
            facts += [::Parfe::TypeChecker::SMT.disjunction([::Parfe::TypeChecker::SMT.conjunction([condition].freeze + then_facts), ::Parfe::TypeChecker::SMT.conjunction([negation].freeze + else_facts)].freeze)].freeze
          when ::Parfe::AST::ProofCaseNode
            alternatives = ::Array.new()
            subject = statement.subject
            unless value(subject, scope, labels)
              next
            end
            # A value that the patterns before do not match, with its type
            missed = [].freeze
            missed_scope = scope
            read = true
            statement.clauses.each do |clause|
              pattern = proof_pattern(clause.pattern, scope, ::Hash.new())
              reading = pattern && rule_pattern(pattern, subject, ::Parfe::TypeChecker::Verifier::RuleReading.new(scope: missed_scope, terms: [].freeze, bound: {}.freeze), scope.type_context.scopes)
              unless reading
                read = false
                next
              end
              matched = ::Parfe::TypeChecker::SMT.conjunction(reading.terms)
              # The names are the parts of the value, so the value is the pattern of them
              equation = clause.pattern.is_a?(::Parfe::AST::Spec::Variable) ? nil : formula(::Parfe::AST::Spec::Comparison.new(operands: [subject, clause.pattern].freeze, operators: [:"="].freeze, location: clause.pattern.location), reading.scope, labels)
              given = equation ? missed + [matched, equation].freeze : missed + [matched].freeze
              shown = proof(clause.body, reading.scope, facts + given, labels, proving, concluding && in_case(concluding, given, clause.location), depth - 1).drop(facts.size + given.size)
              alternatives << ::Parfe::TypeChecker::SMT.conjunction(given + shown)
              missed = (missed + [::Parfe::TypeChecker::SMT.negation(matched)].freeze).freeze
              if clause.pattern.is_a?(::Parfe::AST::Spec::Nil)
                absent = ::Parfe::AST::Spec::Comparison.new(operands: [subject, clause.pattern].freeze, operators: [:"="].freeze, location: clause.pattern.location)
                missed_scope = narrow(absent, false, missed_scope, labels)
              end
            end
            if read
              message = "the `case` has no `when` for some value of `#{subject.location.text.gsub(/\s+/, " ".freeze)}`"
              report(prove(facts + missed, ::Parfe::TypeChecker::SMT.falsity, labels), message, statement.location, labels)
              facts += [::Parfe::TypeChecker::SMT.disjunction(alternatives)].freeze
            end
          else
            error("the proof of a lemma is written with `assert`, `let`, `if`, `case`, and `show`".freeze, statement.location)
          end
        end
        facts.dup
      end

      # The name of `let y :: node where φ`, and what is known of its value: that it is of the type, and `φ`. That there
      # is one is proved from the facts. In a proof by induction on the derivations of a least predicate, the calls of
      # the group of the predicate in `φ` are of the derivations that are one step lower where the facts show that one of
      # those has such a value, so that a lemma of the group is used of it.
      private def witness(node, facts, scope, labels, proving)

        name = node.name
        if scope.variables.key?(name)
          error("`#{name}` is already a parameter or a name of the proof", node.name_location)
          return nil
        end
        domain = ::Parfe::AST::Spec::Every.new(type: node.type, location: node.type.location)
        binder = ::Parfe::AST::Spec::Binder.new(name: name, name_location: node.name_location, type: nil, domain: domain, location: node.name_location)
        @choosing = true
        goal = formula(::Parfe::AST::Spec::Quantifier.new(kind: :exists, binders: [binder].freeze, body: node.formula, location: node.location), scope, labels)
        @choosing = false
        unless goal.is_a?(::Parfe::TypeChecker::SMT::Quantifier)
          return nil
        end
        lower = lower_calls(goal.body, scope, proving)
        body = goal.body
        found = false
        if lower
          both = ::Parfe::TypeChecker::SMT.conjunction([goal.body, lower].freeze)
          found = prove(facts, goal.with(body: both), labels).status == :unsat
          if found
            body = both
          end
        end
        unless found
          answer = prove(facts, goal, labels)
          report(answer, "cannot prove that there is `#{name}` with `#{node.formula.location.text.gsub(/\s+/, " ".freeze)}`", node.location, labels)
          unless answer.status == :unsat
            return nil
          end
        end
        # The facts say its type, as those of a case that is not possible can be of a type without values
        chosen = fresh(name.to_s, ::Parfe::TypeChecker::Types::Unknown.new())
        labels[name.to_s] = chosen
        declared = @definitions.resolve(node.type, scope.type_context)
        origins = ::Array.new()
        [::Parfe::TypeChecker::Bound.new(term: chosen, type: declared), ::Parfe::TypeChecker::SMT.conjuncts(::Parfe::TypeChecker::SMT.substitute(body, goal.variable.name, chosen, origins)).freeze].freeze
      end

      # The formula with the calls of the least predicates of the group that the proof decreases a derivation of made
      # calls of their derivations that are one step lower than the one of the proof, or nil where it has none
      private def lower_calls(subject, scope, proving)

        derivation = proving ? proving.derivation : nil
        height = derivation ? derivation.height : nil
        group = derivation ? @measure_calls.group(derivation.predicate) : nil
        unless height && group
          return nil
        end
        base = recursive_functions(group, scope.state)
        prefixes = prefix_functions(group, scope.state)
        unless base && prefixes
          return nil
        end
        names = ::Hash.new()
        group.each { |member| names[base.fetch(member.name)] = prefixes.fetch(member.name) }
        used = ::Hash.new()
        ::Parfe::TypeChecker::SMT.functions(subject, used)
        unless used.keys.any? { |function| names.key?(function) }
          return nil
        end
        ::Parfe::TypeChecker::Recursions.lowered(subject, names, ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.apply("-".freeze, [height, ::Parfe::TypeChecker::SMT.number(1)].freeze)))
      end

      # Reports the end of a proof, or of a case of it, that does not say what it concludes
      private def check_end(statements, conclusion); statements.freeze

        last = statements.last
        case last
        when nil
          error("this case of the proof of `#{conclusion.lemma}` does not say what it concludes: write `show φ`, or `show false` of a case that is not possible", conclusion.location)
        when ::Parfe::AST::AssertNode, ::Parfe::AST::ProofLetNode, ::Parfe::AST::ProofWitnessNode
          error("the proof of `#{conclusion.lemma}` does not say what it concludes here: end it with `show φ`, which gives the postconditions", last.location)
        when ::Parfe::AST::ProofIfNode
          if last.else_body.empty?
            error("the proof of `#{conclusion.lemma}` ends with an `if` that says nothing of the other case: write `else` with what it shows, or `show φ` after the `if`", last.location)
          end
        end
      end

      # The conclusion of a case at `location`, whose conditions say more of the types of the values: of which class one
      # is, and that one is not nil
      private def in_case(conclusion, conditions, location)
        types = conditions.flat_map { |condition| ::Parfe::TypeChecker::SMT.conjuncts(condition) }.select { |condition| condition_of_type?(condition) }
        conclusion.with(types: conclusion.types + types, location: location)
      end

      private def condition_of_type?(condition)
        unless condition.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return false
        end
        if condition.function == "not".freeze
          negated = condition.arguments.fetch(0)
          return negated.is_a?(::Parfe::TypeChecker::SMT::Apply) && negated.function == "=".freeze && negated.arguments.include?(nil_value)
        end
        condition.function.start_with?("is ".freeze)
      end

      # Proves the postconditions from the formula of `show` alone, so that a reader sees that the proof ends there
      private def conclude(node, term, conclusion, labels)

        shown = ::Parfe::TypeChecker::SMT.conjuncts(term)
        conclusion.postconditions.each do |formula, postcondition|
          if ::Parfe::TypeChecker::SMT.conjuncts(postcondition).all? { |conjunct| shown.include?(conjunct) }
            next
          end
          message = "`#{formula.location.text.gsub(/\s+/, " ".freeze)}` of `#{conclusion.lemma}` does not follow from the formula of `show` alone"
          report(prove(conclusion.types + [term].freeze, postcondition, labels), message, node.location, labels)
        end
      end

      # The pattern of `when` of a proof as `rule_pattern` reads it, with `s + [x, y]` as `s + [x] + [y]`, and its names
      # added to `names`, or nil after an error
      private def proof_pattern(node, scope, names)


        case node
        when ::Parfe::AST::Spec::Nil, ::Parfe::AST::Spec::Literal
          return node
        when ::Parfe::AST::Spec::Variable
          if scope.variables.key?(node.name) || names.key?(node.name)
            error("`#{node.name}` is already a parameter or a name of the proof: a name of a pattern is of a part of the value", node.location)
            return nil
          end
          names[node.name] = true
          return node
        when ::Parfe::AST::Spec::Sequence
          elements = ::Parfe::AST::Spec::Sequence.new(elements: [].freeze, location: node.location)
          node.elements.each { |element| elements = pattern_sum(elements, proof_pattern(element, scope, names), false, node.location) }
          return elements
        when ::Parfe::AST::Spec::Binary
          left = node.left
          right = node.right
          if node.operator == :+ && right.is_a?(::Parfe::AST::Spec::Sequence) && !right.elements.empty?
            pattern = proof_pattern(left, scope, names)
            right.elements.each { |element| pattern = pattern_sum(pattern, proof_pattern(element, scope, names), false, node.location) }
            return pattern
          end
          if node.operator == :+ && left.is_a?(::Parfe::AST::Spec::Sequence) && !left.elements.empty?
            pattern = proof_pattern(right, scope, names)
            elements = left.elements.map { |element| proof_pattern(element, scope, names) }
            elements.reverse.each { |element| pattern = pattern_sum(pattern, element, true, node.location) }
            return pattern
          end
          if [:+, :-].freeze.include?(node.operator) && right.is_a?(::Parfe::AST::Spec::Literal) && right.value.is_a?(::Integer)
            pattern = proof_pattern(left, scope, names)
            return pattern && node.with(left: pattern)
          end
        when ::Parfe::AST::Spec::Unary
          operand = node.operand
          if node.operator == :- && operand.is_a?(::Parfe::AST::Spec::Literal)
            return node
          end
        when ::Parfe::AST::Spec::Data
          arguments = proof_patterns(node.arguments, scope, names)
          return arguments && node.with(arguments: arguments)
        when ::Parfe::AST::Spec::Call
          if @definitions.written_type(node, scope.type_context.scopes)
            arguments = proof_patterns(node.arguments, scope, names)
            return arguments && node.with(arguments: arguments)
          end
        end
        error("a pattern of `when` is a name, `nil`, a literal, `[]`, `rest + [last]`, `[first] + rest`, `n + 1`, or a value of a `data` with its fields, as `Entry(kind, amount)`".freeze, node.location)
        nil
      end

      # The patterns of the fields of a value of a `data`, or nil after an error
      private def proof_patterns(fields, scope, names); fields.freeze


        patterns = ::Array.new()
        fields.each do |field|
          pattern = proof_pattern(field, scope, names)
          if pattern
            patterns << pattern
          end
        end
        patterns.size == fields.size ? (patterns).freeze : (nil).freeze
      end

      # `sequence + [element]`, or `[element] + sequence`, of the patterns, or nil where one of them has an error
      private def pattern_sum(sequence, element, before, location)
        unless sequence && element
          return nil
        end
        one = ::Parfe::AST::Spec::Sequence.new(elements: [element].freeze, location: location)
        ::Parfe::AST::Spec::Binary.new(operator: :+, left: before ? one : sequence, right: before ? sequence : one, location: location)
      end

      # The term of `assert φ`, which is proved from the facts where it is written, and which holds after it, or nil
      # where it is not proved: an error is reported, and the statements after it do not know it, so that each of them
      # is proved on its own. Of `assert φ by L(a, b)`, it is proved with what the lemma states of the arguments too,
      # which `by_lemma` gives: the statement is how the lemma is used, and the facts after it have `φ` and not the rest.
      # `show φ` is proved as `assert φ` is.
      def assertion(node, facts, scope, labels, proving)

        term = formula(node.formula, scope, labels)
        lemma_definition = node.lemma
        given = lemma_definition ? by_lemma(lemma_definition, node.location, facts, scope, labels, proving) : ([].freeze)
        unless term && given
          return nil
        end
        text = "cannot prove `#{node.formula.location.text.gsub(/\s+/, " ".freeze)}`"
        message = lemma_definition ? "#{text} by `#{lemma_definition.location.text.gsub(/\s+/, " ".freeze)}`" : text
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
          text = argument.location.text.gsub(/\s+/, " ".freeze)
          report(prove(facts, term, labels), "`#{text}` may not be `#{declared}`", argument.location, labels)
        end
        stated.requires.each do |precondition, term|
          message = "the precondition `#{precondition.location.text.gsub(/\s+/, " ".freeze)}` of `#{name}` does not hold"
          report(prove(facts, term, labels), message, location, labels)
        end
        if proving && proving.group.include?(stated.definition.name) && (proving.derivation || stated.derivation)
          smaller_derivation(proving, stated, call, location, facts, scope, labels)
        elsif proving && proving.group.include?(stated.definition.name)
          caller = proving.terms
          called = stated.terms
          goal = caller && called ? decreasing(called, caller) : nil
          if goal
            message = "`decreases #{decreases_text(proving.definition)}` of `#{proving.definition.node.name}` does not decrease at `by #{call.location.text}`"
            report(prove(facts, goal, labels), message, location, labels)
          elsif caller && called
            differ = caller.size == called.size ? "terms of the same kinds".freeze : "as many terms".freeze
            error("the lemmas that call each other have #{differ} in `decreases`", location)
          end
        end
        stated.ensures
      end

      # That a call of a lemma of the group of the proof, which decreases a derivation, is of a derivation of the same
      # least predicates that is one step lower: of a height smaller than that of the proof
      private def smaller_derivation(proving, stated, call, location, facts, scope, labels)

        caller = proving.derivation
        called = stated.derivation
        group = caller && called ? @measure_calls.group(caller.predicate) : nil
        called_name = called ? called.predicate.name : nil
        unless caller && called && group && group.any? { |member| member.name == called_name }
          error("the lemmas that call each other decrease the derivations of the least predicates that call each other, or integers".freeze, location)
          return
        end
        functions = prefix_functions(group, scope.state)
        height = caller.height
        unless functions && height
          return
        end
        lower = ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.apply("-".freeze, [height, ::Parfe::TypeChecker::SMT.number(1)].freeze))
        goal = derivation_fact(functions, called.predicate, lower, called.arguments)
        message = "`decreases #{decreases_text(proving.definition)}` of `#{proving.definition.node.name}` does not decrease at `by #{call.location.text}`"
        report(prove(facts, goal, labels), message, location, labels)
      end

      # The terms of `decreases` of the lemma, as they are written
      private def decreases_text(definition)
        decreasing = definition.node.decreases
        decreasing ? decreasing.terms.map { |term| term.location.text }.join(", ".freeze) : "".freeze.dup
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
        statement = node.statement
        unless statement
          # The lemma has the error
          return nil
        end
        parameters = node.parameters
        arguments = call.arguments
        unless parameters.size == arguments.size
          error("`#{name}` takes #{parameters.size} #{parameters.size == 1 ? "argument".freeze : "arguments".freeze}", call.location)
          return nil
        end
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: [].freeze)
        variables = ::Hash.new()
        # A refinement of a parameter is proved of the argument from the facts, as a precondition is
        refined = ::Array.new()
        parameters.each_with_index do |parameter, index|
          ty = parameter.type
          argument = arguments.fetch(index)
          bound = value(argument, scope, labels)
          unless ty && bound
            return nil
          end
          declared = @definitions.resolve(ty, context)
          unless given?(bound, declared)
            unless @subtyping.subtype?(bound.type, ::Parfe::TypeChecker::Types.union(plain_members(declared)))
              error("`#{argument.location.text}` is `#{bound.type}`, and `#{parameter.name}` of `#{name}` is `#{declared}`#{unproved_note(bound, declared)}", argument.location)
              return nil
            end
            refined << [argument, declared, type_fact(bound.term, declared)].freeze
          end
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: bound.term, type: read_type(bound.type, declared))
        end
        called = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: nil, state: scope.state, post: nil, result: nil, type_context: context, narrowed: {}.freeze, called: true)
        required = ::Array.new()
        preconditions(statement).each do |precondition|
          term = formula(precondition, called, ::Parfe::Shared::Table.new())
          unless term
            return nil
          end
          required << [precondition, term].freeze
          called = narrow(precondition, true, called, ::Parfe::Shared::Table.new())
        end
        given = ::Array.new()
        stated = called
        postconditions(statement).each do |postcondition|
          term = formula(postcondition, stated, ::Parfe::Shared::Table.new())
          unless term
            return nil
          end
          given << term
          stated = narrow(postcondition, true, stated, ::Parfe::Shared::Table.new())
        end
        decreasing = node.decreases
        least_predicate = decreasing && derivation_predicate(decreasing, definition)
        terms = (nil).freeze
        derivation = nil
        if decreasing && least_predicate
          # A predicate that does not call itself has no derivations of heights, which the proof of the lemma reports
          derived = @measure_calls.group(least_predicate) ? derivation_arguments(least_predicate, decreasing.terms.fetch(0), called, ::Parfe::Shared::Table.new()) : nil
          if derived
            derivation = ::Parfe::TypeChecker::Verifier::Derivation.new(predicate: least_predicate, arguments: derived, height: nil)
          end
        elsif decreasing
          found = decreases_terms(decreasing.terms, called, "a lemma".freeze)
          terms = found ? found.freeze : nil
        end
        ::Parfe::TypeChecker::Verifier::Stated.new(definition: definition, refined: refined, requires: required, ensures: given, terms: terms, derivation: derivation)
      end

      # --- Methods with formulas
      #
      # `def balance → Integer ≜ signed_sum(entries)` returns what its formula is, and a call of it in a formula,
      # `account.balance`, is the formula with the object for `self` and the arguments for the parameters, in the
      # state of the call. Such a method is not overridden, and does not call itself.

      # The method of the objects of the type that has a formula, with the class that declares it as the type has it
      def defined_method(subject, name, depth = ::Parfe::TypeChecker::Verifier::DEPTH)

        if depth <= 0
          return nil
        end
        receiver_type =
          case subject
          when ::Parfe::TypeChecker::Types::Refinement
            return defined_method(subject.base, name, depth - 1)
          when ::Parfe::TypeChecker::Types::Alias
            return defined_method(@definitions.expand(subject), name, depth - 1)
          else
            subject
          end
        if receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
          return defined_singleton(receiver_type.name, name)
        end
        unless receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return nil
        end
        @subtyping.ancestors(receiver_type).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          method = definition ? definition.methods[name] : nil
          if definition && method
            node = method.node
            return defines?(node) ? ::Parfe::TypeChecker::Defined.new(method: method, ancestor: ancestor, definition: definition) : nil
          end
        end
        mixer = @subtyping.mixer(receiver_type)
        mixer ? defined_method(mixer, name, depth - 1) : nil
      end

      # Whether the method has a formula, and a body, which returns what the formula is
      private def defines?(node)
        node ? !node.formula.nil? && !node.body.nil? : false
      end

      # The method of the class or of the module of the path, or of a superclass, that has a formula
      private def defined_singleton(path, name); path.freeze
        definition = @definitions.class_definition(path)
        steps = ::Parfe::TypeChecker::Verifier::DEPTH
        while definition && steps > 0

          steps -= 1
          method = definition.singleton_methods[name]
          if method
            return defines?(method.node) ? ::Parfe::TypeChecker::Defined.new(method: method, ancestor: definition.self_type, definition: definition) : nil
          end
          superclass = definition.source
          definition = superclass ? @definitions.class_definition(superclass.name) : nil
        end
        nil
      end

      # `result = t` of a method whose formula is `t`, and `result ⇔ φ` of one of `bool`: what its contract says of
      # its result. It is nil for a method without a formula.
      def result_formula(node, return_type)
        term = node.formula
        unless term && !return_type.is_a?(::Parfe::TypeChecker::Types::Void)
          return nil
        end
        result_node = ::Parfe::AST::Spec::Result.new(location: term.location)
        if @subtyping.subtype?(return_type, ::Parfe::TypeChecker::Types::Bool.new())
          ::Parfe::AST::Spec::Binary.new(operator: :"⇔", left: result_node, right: term, location: term.location)
        elsif elements_type(return_type)
          # The formula of a method that returns an `Array` or a `Set` is the sequence of the elements of the array, or
          # the set of the members
          elements = ::Parfe::AST::Spec::Call.new(receiver: result_node, name: :elements, name_location: term.location, arguments: [].freeze, location: term.location, model: true)
          ::Parfe::AST::Spec::Comparison.new(operands: [elements, term].freeze, operators: [:"="].freeze, location: term.location)
        else
          ::Parfe::AST::Spec::Comparison.new(operands: [result_node, term].freeze, operators: [:"="].freeze, location: term.location)
        end
      end

      # The type of the sequence of the elements of an `Array`, or of the set of the members of a `Set`, which the formula
      # of a method that returns one is, or nil
      private def elements_type(subject)
        found = members(subject)
        member = found[0]
        if found.size == 1 && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name != [:Hash].freeze && ::Parfe::TypeChecker::Verifier::VALUED.include?(member.name)
          elements = member.arguments[0] || ::Parfe::TypeChecker::Types::Unknown.new()
          return member.name == [:Array].freeze ? sequence_type(elements) : set_type(elements)
        end
        nil
      end

      # The type that the formula of a method is of: the type that the method returns, and for an `Array` the sequence of
      # its elements, and for a `Set` the set of its members
      private def formula_type(return_type)
        elements_type(return_type) || return_type
      end

      # Reports the errors of the formula of a method, with the names at its entry: it is a value of the type that the
      # method returns, and where it calls the method, `decreases` decreases at each call
      def check_method_formula(method, scope, return_type)

        node = method.node
        term = node ? node.formula : nil
        unless node && term
          return
        end
        definition = @definitions.class_definition(method.owner)
        unless definition
          return
        end
        defined = ::Parfe::TypeChecker::Defined.new(method: method, ancestor: definition.self_type, definition: definition)
        group = method_group(defined)
        collecting = new_collecting(group ? group.map { |member| member.key } : [].freeze)
        @collecting = collecting
        @defining << defined.key
        if return_type.is_a?(::Parfe::TypeChecker::Types::Void)
          error("`#{node.name}` returns nothing, and a method with a formula returns what it is", term.location)
        elsif @subtyping.subtype?(return_type, ::Parfe::TypeChecker::Types::Bool.new())
          formula(term, scope, ::Parfe::Shared::Table.new())
        else
          bound = value(term, scope, ::Parfe::Shared::Table.new())
          if bound && !@subtyping.subtype?(bound.type, formula_type(return_type))
            error("`#{node.name}` returns `#{return_type}`, and its formula is `#{bound.type}`#{sequence_hint(return_type)}", term.location)
          end
        end
        @defining.pop
        @collecting = nil
        check_written(collecting, "`#{node.name}`", scope.variables)
        if group
          check_group_calls(defined, group, collecting, scope, term)
        end
      end

      # --- Methods with formulas that call themselves
      #
      # `def depth → Integer ≜ if self is Leaf then 0 else left.depth + 1` with `decreases self` calls itself. The
      # methods with formulas that call each other are a group, as the measures are: each is a function of the queries,
      # of the object, but of a method of the class, and of the parameters, which a query says what it is of the calls
      # that it has (`Recursions`), and `decreases` is proved to decrease at each call in the formulas, with the
      # conditions where it is written and with no precondition, as the function is of all the values of the parameters.
      #
      # The method that a call is of is known by the type of its receiver, so the formula of a method is read with a
      # value that is not known for each call to find those that it calls.

      # Whether the formula of the method calls the method, directly or through other formulas
      def formula_calls_itself?(method)

        definition = @definitions.class_definition(method.owner)
        unless definition && defines?(method.node)
          return false
        end
        !method_group(::Parfe::TypeChecker::Defined.new(method: method, ancestor: definition.self_type, definition: definition)).nil?
      end

      # Whether the two methods have formulas that call each other, whose calls the check of the formulas proves to
      # decrease what their `decreases` say
      def formulas_call_each_other?(method, other)

        definition = @definitions.class_definition(method.owner)
        unless definition && defines?(method.node) && defines?(other.node)
          return false
        end
        group = method_group(::Parfe::TypeChecker::Defined.new(method: method, ancestor: definition.self_type, definition: definition))
        group ? group.any? { |defined| defined.method.node.equal?(other.node) } : false
      end

      # The methods of the group of the method, or nil where it does not call itself
      private def method_group(defined)

        unless @method_groups.key?(defined.key)
          group_methods(defined)
        end
        group = @method_groups.fetch(defined.key)
        group.empty? ? (nil).freeze : (group).freeze
      end

      # Finds the groups of the method and of the methods that it calls, directly or through others
      private def group_methods(defined)

        found = [defined].freeze.dup
        numbers = { defined.key => 0 }.freeze.dup
        calls = ::Set.new()
        number = 0
        left = @definitions.class_definitions.sum { |definition| definition.methods.size + definition.singleton_methods.size }
        while number < found.size && left > 0

          left -= 1
          method_calls(found.fetch(number)).each do |reached|
            callee = reached.defined
            index = numbers[callee.key]
            unless index
              index = found.size
              numbers[callee.key] = index
              found << callee
            end
            calls << ::Parfe::CallGroups::Call.new(caller: number, callee: index)
          end
          number += 1
        end
        members = found.dup.freeze
        ::Parfe::TypeChecker::MeasureCalls.recursive_groups(members.size, calls.dup).each do |group|
          methods = group.map { |index| members.fetch(index) }.freeze
          methods.each { |member| @method_groups[member.key] = methods }
        end
        members.each do |member|
          unless @method_groups.key?(member.key)
            @method_groups[member.key] = [].freeze
          end
        end
      end

      # The methods with formulas that the formula of the method calls, itself and through the measures that it calls
      private def method_calls(defined)

        known = @probed[defined.key]
        if known
          return (known).freeze
        end
        probe = ::Parfe::TypeChecker::Probe.new(reached: ::Parfe::Shared::Log.new(), values: ::Parfe::Shared::Table.new())
        count = @diagnostics.size
        ghost_reads = @ghost_reads
        compared = @compared.size
        block_compared = @block_compared.size
        hash_keys = @hash_keys.size
        hash_values = @hash_values.size
        measuring = @measuring
        collecting = @collecting
        given = @given
        variables = ::Hash.new()
        method_parameters(defined).each { |parameter| variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: fresh(parameter.name.to_s, parameter.type), type: parameter.type) }
        @measuring = 0
        @choosing = false
        @collecting = nil
        @probing = probe
        self_type = defined.definition.self_type
        object = defined.method.singleton ? class_object(defined.method.owner) : ::Parfe::TypeChecker::Bound.new(term: fresh("self".freeze, self_type), type: self_type)
        method_term(defined, object, variables, ::Parfe::TypeChecker::Locals.empty(@values), defined.method.overloads.fetch(0).return_type)
        @probing = nil
        @given = given
        @collecting = collecting
        @measuring = measuring
        @hash_values.slice!(hash_values, @hash_values.size - hash_values)
        @hash_keys.slice!(hash_keys, @hash_keys.size - hash_keys)
        @block_compared.slice!(block_compared, @block_compared.size - block_compared)
        @compared.slice!(compared, @compared.size - compared)
        @ghost_reads = ghost_reads
        # The errors of the formula are reported where it is checked
        @diagnostics.truncate(count)
        reached = probe.reached.to_a.freeze
        @probed[defined.key] = reached
        (reached).freeze
      end

      # The class or the module of the path, whose methods a formula calls, and which is not a value of a formula
      def class_object(path); path.freeze
        ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("class.#{path.join("::".freeze)}"), type: ::Parfe::TypeChecker::Types::ClassSingleton.new(name: path))
      end

      # A parameter of a method with a formula
      ::Parfe::TypeChecker::Verifier::FormulaParameter = ::Data.define(:name, :type); class ::Parfe::TypeChecker::Verifier::FormulaParameter
      end

      # The parameters of the method, which are all required
      private def method_parameters(defined)
        declaration = defined.method.node
        written = declaration ? declaration.parameters : nil
        requireds = written ? written.requireds : ([].freeze)
        types = defined.method.overloads.fetch(0).parameters.requireds
        found = ::Array.new()
        requireds.each_with_index do |parameter, index|
          declared = types[index]
          if declared && parameter.is_a?(::Parfe::AST::RequiredParameterNode)
            found << ::Parfe::TypeChecker::Verifier::FormulaParameter.new(name: parameter.name, type: declared)
          end
        end
        found.dup
      end

      # The value that stands for a call in the formula that is read to find the methods that it calls: the same for the
      # same arguments
      private def probed_call(probe, defined, object, variables, return_type)

        general = defined.with(ancestor: defined.definition.self_type)
        probe.reached << ::Parfe::TypeChecker::Reached.new(defined: general, measured: @measuring > 0)
        result_type = formula_type(return_type)
        key = [defined.key.join("::".freeze).freeze, ([object.term].freeze + variables.values.map { |bound| bound.term }).freeze].freeze
        known = probe.values[key]
        if known
          return ::Parfe::TypeChecker::Bound.new(term: known, type: result_type)
        end
        term = fresh(defined.method.name.to_s, result_type)
        probe.values[key] = term
        ::Parfe::TypeChecker::Bound.new(term: term, type: result_type)
      end

      private def new_collecting(group); group.freeze
        ::Parfe::TypeChecker::Collecting.new(group: group, calls: ::Parfe::Shared::Log.new(), written: ::Parfe::Shared::Log.new())
      end

      # Keeps the call of a method of the group whose formula is being read, where it is
      private def collect_call(defined, object, variables, state, location)
        collecting = @collecting
        if collecting && collecting.group.include?(defined.key)
          collecting.calls << ::Parfe::TypeChecker::GroupCall.new(
            callee: defined, object: object, variables: variables.dup, state: state, facts: @path.dup, quantified: @binding > 0, location: location
          )
        end
      end

      # The invariants of the values of `data` that the term writes hold of their fields: what the function of a query
      # is, is of its type. `subject` is what the term is of.
      private def check_written(collecting, subject, variables)

        labels = ::Parfe::Shared::Table.new()
        variables.each { |name, bound| labels[name.to_s] = bound.term }
        collecting.written.to_a.uniq.freeze.each do |written|
          text = written.location.text.gsub(/\s+/, " ".freeze)
          if written.quantified
            error("#{subject} writes `#{text}`, whose `data` has invariants, in a quantifier, a sum, or a comprehension, which is not supported yet", written.location)
            next
          end
          definition = @definitions.class_definition(written.type.name)
          (definition ? definition.invariants : ([].freeze)).each do |invariant_definition|
            scope = ::Parfe::TypeChecker::SpecScope.new(
              variables: {}.freeze, receiver: ::Parfe::TypeChecker::Bound.new(term: written.term, type: written.type), state: ::Parfe::TypeChecker::Locals.empty(@values), post: nil, result: nil,
              type_context: invariant_definition.type_context, narrowed: {}.freeze, called: true
            )
            count = @diagnostics.size
            goal = formula(invariant_definition.node.formula, scope, ::Parfe::Shared::Table.new())
            # The errors of the invariant are reported where it is written
            @diagnostics.truncate(count)
            if goal
              condition = invariant_definition.node.formula.location.text.gsub(/\s+/, " ".freeze)
              report(prove(written.facts, goal, labels), "the invariant `#{condition}` of `#{written.type}` does not hold of `#{text}` in the term of #{subject}", written.location, labels)
            end
          end
        end
      end

      # The calls of the methods of the group in the formula `term` of the method end: `decreases` decreases at each
      private def check_group_calls(defined, group, collecting, scope, term); group.freeze

        node = defined.method.node
        unless node
          return
        end
        names = group.map { |member| member.key }.freeze
        measured = method_calls(defined).find { |reached| reached.measured && names.include?(reached.defined.key) }
        if measured
          error("the formula of `#{defined.label}` calls a measure that calls `#{measured.defined.label}`, and a method and a measure do not call each other", term.location)
          return
        end
        decreasing = method_decreases(defined)
        unless decreasing
          others = group.reject { |member| member.key == defined.key }.map { |member| "`#{member.label}`" }
          through = others.empty? ? "".freeze : " through #{others.join(", ".freeze)}"
          error("`#{defined.label}` calls itself#{through}: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller", node.name_location)
          return
        end
        if decreasing.trusted
          error("the proofs read the formula of `#{defined.label}`, which calls itself, so that it ends is proved: write what its calls make smaller", decreasing.location)
          return
        end
        if group.any? { |member| other_count?(method_decreases(member), decreasing) }
          error("the methods whose formulas call each other have as many terms in `decreases`".freeze, decreasing.location)
          return
        end
        terms_read = new_collecting(names)
        @collecting = terms_read
        caller = decreases_terms(decreasing.terms, scope, "a method".freeze)
        @collecting = nil
        called = terms_read.calls.to_a.first
        if called
          error("`decreases` of `#{defined.label}` calls `#{called.callee.label}`, and its terms do not call the methods that call each other", called.location)
          return
        end
        unless caller
          return
        end
        labels = ::Parfe::Shared::Table.new()
        scope.variables.each { |name, bound| labels[name.to_s] = bound.term }
        collecting.calls.to_a.freeze.each { |call| check_group_call(defined, group, call, decreasing, caller, scope.state, labels) }
      end

      # Whether the two have different numbers of terms
      private def other_count?(clause, other)
        clause ? clause.terms.size != other.terms.size : false
      end

      # `decreases` of the method, or nil
      private def method_decreases(defined)
        node = defined.method.node
        clause = node ? node.contract.find { |found| found.is_a?(::Parfe::AST::DecreasesNode) } : nil
        clause.is_a?(::Parfe::AST::DecreasesNode) ? clause : nil
      end

      private def check_group_call(defined, group, call, written, caller, state, labels); group.freeze

        text = call.location.text.gsub(/\s+/, " ".freeze)
        if call.quantified
          error("the formula of `#{defined.label}` calls `#{call.callee.label}` in a quantifier, a sum, or a comprehension, which is not supported yet", call.location)
          return
        end
        clause = method_decreases(call.callee)
        unless clause && clause.terms.size == caller.size
          return
        end
        count = @diagnostics.size
        called = called_decreases(call.callee, call.object, call.variables, call.state)
        # The errors of the terms are reported where they are written
        @diagnostics.truncate(count)
        unless called
          return
        end
        terms = written.terms.map { |term| term.location.text }.join(", ".freeze)
        goal = decreasing(called, caller)
        unless goal
          other = clause.terms.map { |term| term.location.text }.join(", ".freeze)
          error("`decreases #{terms}` of `#{defined.label}` and `decreases #{other}` of `#{call.callee.label}` have terms of different kinds, at the call `#{text}`", call.location)
          return
        end
        # What a call of the group is, is not known here, as of the measures in `check_site`
        functions = method_functions(group, state)
        @ending = (functions ? functions.values : [].freeze).freeze
        proved = prove(call.facts, goal, labels)
        @ending = [].freeze
        report(proved, "`decreases #{terms}` of `#{defined.method.name}` does not decrease at the call `#{text}`", call.location, labels)
      end

      # The terms of `decreases` of the method where it is called with the object and the values of the parameters
      private def called_decreases(callee, object, variables, state)

        clause = method_decreases(callee)
        type_context = callee.method.type_context
        unless clause && type_context
          return (nil).freeze
        end
        given = ::Hash.new()
        method_parameters(callee).each do |parameter|
          bound = variables[parameter.name]
          if bound
            given[parameter.name] = bound.with(type: parameter.type)
          end
        end
        receiver = callee.method.singleton ? object : object.with(type: callee.definition.self_type)
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: given.dup, receiver: receiver, state: state, post: nil, result: nil, type_context: type_context, narrowed: {}.freeze, called: true)
        terms = decreases_terms(clause.terms, scope, "a method".freeze)
        terms ? (terms.freeze).freeze : (nil).freeze
      end

      # The call of a method of a group: the function of the method in the state, of the object and the arguments
      private def recursive_method_call(defined, group, object, variables, state, return_type); group.freeze

        functions = method_functions(group, state)
        unless functions
          return nil
        end
        values = method_parameters(defined).map { |parameter| variables.fetch(parameter.name).term }
        given = ((defined.method.singleton ? [].freeze : [object.term].freeze)).freeze
        application = ::Parfe::TypeChecker::SMT.apply(functions.fetch(defined.key), given + values)
        if @subtyping.subtype?(return_type, ::Parfe::TypeChecker::Types::Bool.new())
          ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.condition(application, true_value, false_value), type: return_type)
        else
          ::Parfe::TypeChecker::Bound.new(term: application, type: formula_type(return_type))
        end
      end

      # The names of the functions of the methods of the group in the state, as `recursive_functions` gives those of the
      # measures
      private def method_functions(group, state); group.freeze

        if @defining_groups.any? { |entry| entry.group.equal?(group) && entry.state.equal?(state) }
          placeholders = ::Hash.new()
          group.each { |member| placeholders[member.key] = ::Parfe::TypeChecker::Recursions.placeholder(member.key) }
          return placeholders
        end
        @defining_groups << ::Parfe::TypeChecker::DefiningGroup.new(group: group, state: state)
        collecting = @collecting
        @collecting = nil
        ghost_reads = @ghost_reads
        templates = group.filter_map { |member| method_template(member, state) }
        @ghost_reads = ghost_reads
        @collecting = collecting
        @defining_groups.pop
        if templates.size < group.size
          return nil
        end
        defined_group(templates)
      end

      # The formula of a method of a group in the state, with the names of its object and its parameters in the queries
      private def method_template(defined, state)

        name = defined.key.join("::".freeze)
        parameters = ::Array.new()
        self_type = defined.definition.self_type
        object = class_object(defined.method.owner)
        unless defined.method.singleton
          receiver = "?r.#{name}.self".freeze
          parameters << receiver
          object = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: self_type)
        end
        variables = ::Hash.new()
        method_parameters(defined).each_with_index do |parameter, index|
          parameter_name = "?r.#{name}.#{index}".freeze
          parameters << parameter_name
          variables[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(parameter_name), type: parameter.type)
        end
        return_type = defined.method.overloads.fetch(0).return_type
        binding = @binding
        @binding = 0
        found = method_term(defined, object, variables, state, return_type)
        @binding = binding
        unless found
          return nil
        end
        clause = method_decreases(defined)
        count = @diagnostics.size
        ordered = clause && !clause.trusted ? called_decreases(defined, object, variables, state) : nil
        @diagnostics.truncate(count)
        numbers = ordered && ordered.all? { |term| term.kind == :integer } ? ordered.map { |term| term.term } : nil
        recursion_template(defined.key, parameters, found, formula_type(return_type), numbers)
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
        names = written ? written.requireds.filter_map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name : nil }.freeze : ([].freeze)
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
          error("`#{name}` takes #{names.size} #{names.size == 1 ? "argument".freeze : "arguments".freeze}", node.location)
          return nil
        end
        mapping = @subtyping.mapping(defined.definition.type_parameters, defined.ancestor.arguments)
        variables = ::Hash.new()
        names.each_with_index do |parameter, index|
          argument = arguments.fetch(index)
          written_bound = value(argument, scope, labels)
          unless written_bound
            return nil
          end
          expected = ::Parfe::TypeChecker::Types.substitute(declared.parameters.requireds.fetch(index), mapping)
          bound = coerced(written_bound, expected)
          given = given_type(bound, expected, scope)
          unless given
            error("`#{argument.location.text}` is `#{bound.type}`, and `#{parameter}` of `#{name}` is `#{expected}`#{unproved_note(bound, expected)}", argument.location)
            return nil
          end
          variables[parameter] = ::Parfe::TypeChecker::Bound.new(term: bound.term, type: given)
        end
        formula_value(defined, object, variables, scope.state, node.location)
      end

      # The formula of the method, with the object for `self` and the values of the parameters, in the state
      private def formula_value(defined, object, variables, state, location)

        method = defined.method
        declaration = method.node
        term = declaration ? declaration.formula : nil
        type_context = method.type_context
        unless declaration && term && type_context
          return nil
        end
        name = method.name
        declared = method.overloads.fetch(0)
        mapping = @subtyping.mapping(defined.definition.type_parameters, defined.ancestor.arguments)
        return_type = ::Parfe::TypeChecker::Types.substitute(declared.return_type, mapping)
        # The call of a method that returns an `Array` or a `Set` is the sequence of its elements or the set of its
        # members, which the program does not have
        if elements_type(return_type)
          @ghost_reads += 1
        end
        probe = @probing
        if probe
          return probed_call(probe, defined, object, variables, return_type)
        end
        group = method_group(defined)
        if group
          collect_call(defined, object, variables, state, location)
          return recursive_method_call(defined, group, object, argument_values(variables), state, return_type)
        end
        if @defining.include?(defined.key)
          error("the formula of `#{name}` calls `#{name}`, which is not supported yet", location)
          return nil
        end
        # The program has the method, so a call of it is not of the specifications only, whatever its formula reads
        ghost_reads = @ghost_reads
        @defining << defined.key
        found = method_term(defined, object, variables, state, return_type)
        @defining.pop
        @ghost_reads = ghost_reads
        found
      end

      # The term of the formula of the method, with the object for `self` and the values of the parameters
      private def method_term(defined, object, variables, state, return_type)

        declaration = defined.method.node
        term = declaration ? declaration.formula : nil
        type_context = defined.method.type_context
        unless term && type_context
          return nil
        end
        inner = ::Parfe::TypeChecker::SpecScope.new(variables: variables.dup, receiver: object, state: state, post: nil, result: nil, type_context: type_context, narrowed: {}.freeze, called: true)
        if @subtyping.subtype?(return_type, ::Parfe::TypeChecker::Types::Bool.new())
          condition = formula(term, inner, ::Parfe::Shared::Table.new())
          return condition ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.condition(condition, true_value, false_value), type: return_type) : nil
        end
        # `check_method_formula` reports a formula of another type
        bound = value(term, inner, ::Parfe::Shared::Table.new())
        bound && @subtyping.subtype?(bound.type, formula_type(return_type)) ? bound.with(type: formula_type(return_type)) : bound
      end

      # What the formula of a method that returns an `Array` or a `Set` is, for the error of one that is not
      private def sequence_hint(return_type)
        elements = elements_type(return_type)
        unless elements
          return "".freeze
        end
        elements.name == [:seq].freeze ? ": the formula of a method that returns an `Array` is the sequence of its elements, `#{elements}`" : ": the formula of a method that returns a `Set` is the set of its members, `#{elements}`"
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
          return ([].freeze).freeze
        end
        (definition.fields.map do |field|
          family = field_family(path, field.name)
          @values.declare_family(::Parfe::TypeChecker::Family.new(name: family, type: field.type, mutable: false))
          ::Parfe::TypeChecker::DataField.new(name: field.name, family: family, type: field.type, visibility: field.visibility)
        end).freeze
      end

      # The value of the `data` of the type `written` with the fields `arguments`, at the location. The code makes the
      # value with `new` where it is `by_code`, and a formula writes it elsewhere, which the program does not have.
      private def data_value(written, arguments, location, by_code, scope, labels); arguments.freeze

        name = written.path.join("::".freeze)
        created = @definitions.resolve(written, scope.type_context)
        if created.is_a?(::Parfe::TypeChecker::Types::Invalid)
          return nil
        end
        definition = created.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @definitions.class_definition(created.name) : nil
        unless created.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && definition && definition.kind == :data
          error("`#{name}` is not a `data`, and a formula writes only a value of a `data` with its fields", written.location)
          return nil
        end
        path = created.name
        unless definition.type_parameters.size == created.arguments.size
          count = definition.type_parameters.size
          error("`#{name}` takes #{count} type #{count == 1 ? "argument".freeze : "arguments".freeze}", written.location)
          return nil
        end
        mapping = @subtyping.mapping(definition.type_parameters, created.arguments)
        definition.type_parameters.each_with_index do |parameter, index|
          bound = parameter.upper_bound
          argument = created.arguments.fetch(index)
          expected = bound ? ::Parfe::TypeChecker::Types.substitute(bound, mapping) : nil
          if expected && !scope.called && !@subtyping.subtype?(argument, expected)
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
        unless fields.size == arguments.size
          listed = fields.map { |field| "`#{field.name}`" }.join(", ".freeze)
          error("`#{name}` has #{fields.size} #{fields.size == 1 ? "field".freeze : "fields".freeze}: #{listed}", location)
          return nil
        end
        unless by_code
          @ghost_reads += 1
        end
        terms = ::Array.new()
        fields.each_with_index do |field, index|
          argument = arguments.fetch(index)
          unless field.visibility == :public || inside
            error("the field `#{field.name}` of `#{name}` is #{field.visibility}", argument.location)
            return nil
          end
          written_bound = value(argument, scope, labels)
          unless written_bound
            return nil
          end
          expected = ::Parfe::TypeChecker::Types.substitute(field.type, mapping)
          bound = coerced(written_bound, expected)
          unless scope.called || given?(bound, expected)
            error("`#{argument.location.text}` is `#{bound.type}`, and the field `#{field.name}` of `#{name}` is `#{expected}`#{unproved_note(bound, expected)}", argument.location)
            return nil
          end
          terms << contents(bound.term, expected)
        end
        written_term = ::Parfe::TypeChecker::SMT.apply("data.#{path.join("::".freeze)}", terms)
        collecting = @collecting
        if collecting && !definition.invariants.empty?
          collecting.written << ::Parfe::TypeChecker::WrittenData.new(type: created, term: written_term, facts: @path.dup, quantified: @binding > 0, location: location)
        end
        ::Parfe::TypeChecker::Bound.new(term: written_term, type: created)
      end

      # The class or the module of `is C`
      private def class_path(node, scope)
        unless node.arguments.empty?
          error("`is` takes a class without type arguments".freeze, node.location)
          return nil
        end
        model_data = @definitions.model_data_path(node, scope.type_context.scopes)
        if model_data
          return model_data.dup
        end
        path = @definitions.environment.resolve(node.path, node.absolute, scope.type_context.scopes)
        declaration = path ? @definitions.environment.declaration(path) : nil
        unless path && declaration && (declaration.kind == :class || declaration.kind == :module || declaration.kind == :data)
          error("`is` takes a class or a module".freeze, node.location)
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
      def prove(facts, goal, labels = ::Parfe::Shared::Table.new())

        query(facts, ::Parfe::TypeChecker::SMT.negation(goal), labels.values.uniq)
      end

      # Whether Z3 shows that the facts imply the goal within the limits of its resources: a check that goes on without
      # it where Z3 does not, as with a type that is wider, does not wait for an answer as a proof does
      def shows?(facts, goal)

        query(facts, ::Parfe::TypeChecker::SMT.negation(goal), [].freeze, false).status == :unsat
      end

      # Whether the fact can hold with the facts: it can unless Z3 shows, within the limits of its resources, that it
      # cannot
      def possible?(facts, fact)

        query(facts, fact, [].freeze, false).status != :unsat
      end

      # What a formula reads where a method began of an object that is not known to have been there then, or to be
      # created by the method: the texts of `labels` with the terms of the fields that they read so, the shortest first
      def unknown_reads(labels)
        found = ::Array.new()
        labels.to_h.each do |label, term|
          read = unknown_read(term, ::Hash.new())
          if read
            found << [label, read].freeze
          end
        end
        found.sort_by { |label, _| label.size }
      end

      # `read` has the terms that are read, which have none
      private def unknown_read(term, read)


        unless term.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return nil
        end
        if read.key?(term)
          return nil
        end
        read[term] = true
        term.arguments.each do |argument|
          inner = unknown_read(argument, read)
          if inner
            return inner
          end
        end
        @values.old_version?(term.function) ? term : nil
      end

      # Reports `message` unless the answer shows that the goal holds, with the values that break it
      def report(answer, message, location, labels = ::Parfe::Shared::Table.new())

        case answer.status
        when :unsat
          nil
        when :sat
          shown = counterexample(answer, labels)
          error(shown.empty? ? message.dup.freeze : "#{message}#{::Parfe::TypeChecker::Verifier::VALUES_MARK}#{shown}", location)
        when :unknown
          error("#{message}: Z3 cannot decide it", location)
        when :rejected
          # The query is wrong, and the others can be right: each of them is reported
          error("#{message}: Z3 does not accept the query: #{answer.message || "".freeze}", location)
        else
          # Z3 does not run for any proof. The error is kept apart, as the errors of a check that is tried are taken
          # back.
          unless @unavailable
            @unavailable = ::Parfe::Diagnostic.new(message: "cannot check the contracts: #{answer.message || "Z3 fails".freeze}", location: location)
          end
        end
      end

      # `@x = nil, y = :paid, n = -1, memo.text = "rent"`: the values that are constants, integers, or texts
      private def counterexample(answer, labels)
        # The values of the constants are by their names
        constants = answer.values.keys.select { |name| constant?(name) }
        shown = ::Array.new()
        labels.to_h.each do |label, term|
          declared_model = answer.term_values[term]
          constant = constants.find { |candidate| answer.values[candidate] == declared_model }
          number = answer.term_values[::Parfe::TypeChecker::SMT.apply("int.of".freeze, [term].freeze)]
          characters = answer.term_values[::Parfe::TypeChecker::SMT.text_of(term)]
          written = characters && answer.term_values[instance_of([:text].freeze, term)] == "true".freeze ? written_text(characters) : nil
          if declared_model && constant
            shown << "#{label} = #{constant_text(constant)}"
          elsif number && answer.term_values[instance_of([:Integer].freeze, term)] == "true".freeze
            shown << "#{label} = #{number.start_with?("(- ".freeze) ? "-#{number.delete_prefix("(- ".freeze).delete_suffix(")".freeze)}" : number}"
          elsif written
            shown << "#{label} = #{written}"
          end
        end
        shown.uniq.join(", ".freeze)
      end

      # The characters that Z3 writes as `"a""b\u{e9}"`, as Ruby writes them, or nil of what is not written so
      private def written_text(characters)
        unless characters.size >= 2 && characters.start_with?("\"".freeze) && characters.end_with?("\"".freeze)
          return nil
        end
        inner = characters.delete_prefix("\"".freeze).delete_suffix("\"".freeze)
        read = inner.gsub("\"\"".freeze, "\"".freeze).gsub(/\\u\{[0-9a-fA-F]+\}/) do |escape|
          [escape.delete_prefix("\\u{".freeze).delete_suffix("}".freeze).to_i(16)].freeze.pack("U".freeze)
        end
        read.inspect
      end

      private def constant?(name)
        name == "v.nil".freeze || name == "v.true".freeze || name == "v.false".freeze || name.start_with?("v.:".freeze)
      end

      # `nil`, `true`, `false`, or the symbol as Ruby writes it
      private def constant_text(constant)
        constant.start_with?("v.:".freeze) ? constant.delete_prefix("v.:".freeze).to_sym.inspect : constant.delete_prefix("v.".freeze)
      end

      private def constant_type(constant)
        case constant
        when "v.nil".freeze then ::Parfe::TypeChecker::Types::Nil.new()
        when "v.true".freeze then ::Parfe::TypeChecker::Types::Literal.new(value: true)
        when "v.false".freeze then ::Parfe::TypeChecker::Types::Literal.new(value: false)
        else ::Parfe::TypeChecker::Types::Literal.new(value: constant.delete_prefix("v.:".freeze).to_sym)
        end
      end

      # A query with the quantifiers, the sums, the measures that call themselves, and the comprehensions written for the
      # terms that it has, and the fields of the objects expanded: the assertions, the terms asked whose values are shown,
      # `wanted`, the terms that are written for them, `shown`, and the functions of the sums. `whole` is whether a query
      # of more rounds is the same, and `left` whether the calls of the facts are left without what the measures are of
      # them.
      ::Parfe::TypeChecker::Verifier::Prepared = ::Data.define(:assertions, :wanted, :shown, :sums, :whole, :left); class ::Parfe::TypeChecker::Verifier::Prepared; def initialize(assertions:, wanted:, shown:, sums:, whole:, left:) = super(assertions: assertions.freeze, wanted: wanted.freeze, shown: shown.freeze, sums: sums.freeze, whole: whole, left: left)







      end

      # The commands of a query, the terms whose values it asks for, with their texts, and its constants
      ::Parfe::TypeChecker::Verifier::Written = ::Data.define(:commands, :queried, :asked, :constants); class ::Parfe::TypeChecker::Verifier::Written; def initialize(commands:, queried:, asked:, constants:) = super(commands: commands.freeze, queried: queried.freeze, asked: asked.freeze, constants: constants.freeze)





      end

      # The names of the values in the assertions of a query, the applications in them, and the facts of their types, with
      # the types of the values whose facts hold wherever they are, and not under a condition only. The value of a key of
      # a map, which has the type of the values, can be nil too.
      ::Parfe::TypeChecker::Verifier::Typing = ::Data.define(:variables, :applications, :facts, :types); class ::Parfe::TypeChecker::Verifier::Typing; def initialize(variables:, applications:, facts:, types:) = super(variables: variables.freeze, applications: applications.freeze, facts: facts.freeze, types: types.freeze)





      end

      # The assertions of a query with the facts of its types and of the theories that it reads, which the flags say, and
      # the integers in it
      ::Parfe::TypeChecker::Verifier::Theories = ::Data.define(:all, :integers, :numbered, :sequenced, :written, :mapped, :setted); class ::Parfe::TypeChecker::Verifier::Theories; def initialize(all:, integers:, numbered:, sequenced:, written:, mapped:, setted:) = super(all: all.freeze, integers: integers.freeze, numbered: numbered, sequenced: sequenced, written: written, mapped: mapped, setted: setted)








      end

      # The commands that declare the sorts, the constants, and the functions of a query, with its constants, the paths
      # of the classes that it tests, and the intervals of the numbers of the classes
      ::Parfe::TypeChecker::Verifier::Declared = ::Data.define(:commands, :constants, :paths, :intervals); class ::Parfe::TypeChecker::Verifier::Declared; def initialize(commands:, constants:, paths:, intervals:) = super(commands: commands.freeze, constants: constants.freeze, paths: paths.freeze, intervals: intervals.freeze)





      end

      # Whether the facts and the goal, which is negated in a proof, can hold, with the values of the terms asked where
      # they can. The quantifiers and the measures are written for the terms of the query first, and not for those that
      # this writes, and the measures of the calls of the goal only: most proofs need no more, as those of a loop, whose
      # invariant is one of the facts, and all the rounds can write ten times as many assertions. Where Z3 does not find
      # soon that the first ones cannot hold, which says that all of them cannot, it is asked again with those of the
      # calls of the facts, and then with all the rounds, for which it is given its ten seconds where the caller is
      # `patient`.
      private def query(facts, goal, asked, patient = true)

        given = (facts + [goal].freeze).freeze
        count = @values.count
        first = prepared_query(given, asked, goal, true)
        if first.whole
          return answered(first, patient)
        end
        if refuted?(first)
          return ::Parfe::TypeChecker::SMT::Answer.new(status: :unsat, values: {}.freeze, message: nil)
        end
        @values.forget_after(count)
        if first.left
          if refuted?(prepared_query(given, asked, nil, true))
            return ::Parfe::TypeChecker::SMT::Answer.new(status: :unsat, values: {}.freeze, message: nil)
          end
          @values.forget_after(count)
        end
        answered(prepared_query(given, asked, nil, false), patient)
      end

      private def refuted?(prepared)

        @solver.refutes?(written_query(prepared).commands)
      end

      # What Z3 answers for the query
      private def answered(prepared, patient)

        written = written_query(prepared)
        quoted = written.constants.map { |name| ::Parfe::TypeChecker::SMT.quote(name).dup.freeze }
        answer = @solver.check(written.commands, written.asked + quoted, patient)
        with_values(answer, prepared, written.queried, written.asked, written.constants)
      end

      # The assertions with the facts of the versions of the fields for the objects in them, the declarations of the
      # names, the facts of their types, and the facts of the classes
      private def written_query(prepared)

        # The assertions are read once for all that is read of them, and so are the facts that are written of them
        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        typing = query_types(prepared.assertions, survey)
        theories = theory_facts(prepared, typing, survey)
        declared = query_declarations(prepared, typing, theories, survey)
        variables = typing.variables
        applications = typing.applications
        integers = theories.integers
        paths = declared.paths
        constants = declared.constants
        intervals = declared.intervals
        all = theories.all
        numbered = theories.numbered
        written = theories.written
        shown = prepared.shown
        commands = declared.commands.dup
        listed = ::Array.new()
        variables.each { |name| listed << ::Parfe::TypeChecker::SMT.named(name) }
        applications.uniq.each { |application| listed << application }
        integers.uniq.each { |integer| listed << integer }
        # The texts that are written have names, which the terms are written with
        text_names = ::Hash.new()
        texts_written = ::Hash.new()
        classes_written = ::Hash.new()
        # A query without texts has none to name. The assertions are written as one, so that a term that several of them
        # have, as most of a large query are, is written once.
        asserted = (class_facts(paths, constants, listed, intervals) + all).freeze.map do |assertion|
          named = written ? name_texts(assertion, text_names, texts_written) : assertion
          numbered_classes(named, intervals, classes_written)
        end
        # The numbers of the values shown, which are integers
        numbers = numbered ? shown.flat_map { |term| ([::Parfe::TypeChecker::SMT.apply("int.of".freeze, [term].freeze), instance_of([:Integer].freeze, term)].freeze) } : ([].freeze)
        # The characters of those that are texts
        characters = written ? shown.flat_map { |term| ([::Parfe::TypeChecker::SMT.text_of(term), instance_of([:text].freeze, term)].freeze) } : ([].freeze)
        queried = (shown + numbers + characters).freeze
        asked_texts = queried.map do |term|
          named = name_texts(term, text_names, ::Hash.new())
          ::Parfe::TypeChecker::SMT.shared_text(numbered_classes(named, intervals, ::Hash.new())).freeze
        end
        text_names.each_value do |name|
          commands << "(declare-const #{name} Value)"
          commands << "(assert #{::Parfe::TypeChecker::SMT.equality(name, ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("text.of".freeze, [name].freeze)))})"
        end
        commands << "(assert #{::Parfe::TypeChecker::SMT.shared_text(::Parfe::TypeChecker::SMT.conjunction(asserted))})"
        ::Parfe::TypeChecker::Verifier::Written.new(commands: commands, queried: queried, asked: asked_texts, constants: constants)
      end

      # The query with the quantifiers, the sums, the measures that call themselves, and the comprehensions written, and
      # the fields of the objects expanded. The quantifiers and the measures are written once, where it is `shallow`,
      # and not for what this writes, and the measures of the calls of the `goal` only, where there is one.
      private def prepared_query(given, asked, goal, shallow)

        wanted = asked.dup.freeze
        # The quantifiers are written for the indexes of the query, and their elements are of the types of the ones
        # they are written for
        quantifiers = ::Parfe::TypeChecker::Quantifiers.new(@values, shallow ? 1 : ::Parfe::TypeChecker::Quantifiers::ROUNDS)
        # The sums are functions of their sequences, with what they are of the sequences of the query, and the values
        # shown are of the functions
        sums = ::Parfe::TypeChecker::Sums.new()
        # The measures that call themselves are functions, with what they are of the calls of the query, except those
        # of a group whose calls are proved to end
        recursion = @recursions.expand(given + quantified_refinements(given), @ending, shallow ? 1 : ::Parfe::TypeChecker::Recursions::ROUNDS, goal)
        contained = recursion.assertions + content_facts(recursion.assertions)
        stated = contained + ::Parfe::TypeChecker::Removals.facts(contained)
        # The comprehensions are functions of their sequences, with what they are of the sequences of the query, which
        # is written with quantifiers
        described = @maps.describe(stated)
        described.elements.each { |element, element_type| @elements[element] = element_type }
        described.values.each { |item, value_type| @map_values[item] = value_type }
        # What a quantifier writes for an element has what the measures that call themselves are of its calls too
        unfolding = ::Parfe::TypeChecker::Recursions::Unfolding.new(recursions: @recursions, ending: @ending.dup, defined: recursion.defined)
        differences = same_maps(@maps.map_equalities(stated, shallow))
        differences.values.each { |item, value_type| @map_values[item] = value_type }
        quantified = quantifiers.expand(stated + described.facts + same_sequences(@maps.equalities(stated, shallow)) + differences.facts, recursion.left ? nil : unfolding)
        joins = ::Parfe::TypeChecker::Joins.new()
        summed = sums.expand(quantified + joins.facts(quantified))
        shown = wanted.map { |term| sums.replace(term) }.freeze
        # The values of the maps that the quantifiers write are of their types where the query has a map of a
        # comprehension, whose terms read them: the others are many in a query of large trees
        mapped = !described.values.empty? || !differences.values.empty?
        (recursion.origins + described.origins + differences.origins + quantifiers.origins + joins.origins + sums.origins).each do |written, original|
          element_type = @elements[original]
          if element_type && !@elements.key?(written)
            @elements[written] = element_type
          end
          value_type = mapped ? @map_values[original] : nil
          if value_type && !@map_values.key?(written)
            @map_values[written] = value_type
          end
        end
        objects = ::Hash.new()
        visited = ::Hash.new()
        plain = ::Parfe::TypeChecker::SMT::Survey.new()
        summed.each do |assertion|
          collect_objects(assertion, objects, visited)
          plain.add(assertion)
        end
        # A call of a measure with a comprehension that the query writes, by its term, is the function of the measure
        # too, where a comprehension of the query calls it
        linked = linked_calls(plain)
        linked.each do |assertion|
          collect_objects(assertion, objects, visited)
          plain.add(assertion)
        end
        assertions = summed + linked
        named = plain.names
        # The values shown are of the values that the query names: a lemma shows its parameters, which a goal of it can
        # leave out
        kept = ::Array.new()
        shown.each_with_index do |term, index|
          used = ::Hash.new()
          ::Parfe::TypeChecker::SMT.names(term, used)
          if used.keys.all? { |name| named.key?(name) || @values.type_of(name).nil? }
            kept << index
          end
        end
        wanted = kept.map { |index| wanted.fetch(index) }.freeze
        shown = kept.map { |index| shown.fetch(index) }.freeze
        # Whether the facts are of `initialize`, which is making its `self`
        making = named.keys.any? { |name| @values.initializing?(name) }
        applied = plain.functions
        # What a field was where the method began is said only of a field that is read so
        read = assertions.reject { |assertion| unread?(assertion, applied) }
        known = known_objects(read, named.keys, making)
        terms = ::Hash.new()
        expanded_assertions = read.freeze.map { |assertion| expand(assertion, objects, known, making, terms) }
        # The observers say what they are of the states that the assertions observe only: each version of the state of
        # a class has a state of each object that the query knows, and what they say of a state that no term observes
        # changes no answer, as its observers can be any values that they say. A query that is asked again with more
        # where Z3 does not find soon that it cannot hold leaves out the observers that its terms do not read too.
        light = shallow && !(recursion.whole && quantifiers.whole?)
        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        expanded_assertions.each { |assertion| survey.add(assertion) }
        observers = observer_facts(observed_states(survey), survey.functions, light ? ::Parfe::TypeChecker::Verifier::OBSERVER_ROUNDS : 1)
        observers.each { |fact| survey.add(fact) }
        expanded = expanded_assertions + observers + data_facts(survey)
        ::Parfe::TypeChecker::Verifier::Prepared.new(assertions: expanded, wanted: wanted, shown: shown, sums: sums.functions, whole: recursion.whole && quantifiers.whole?, left: recursion.left)
      end

      # The facts of the refinements with quantifiers or sums of the types of the values that the assertions name, which
      # are written with the assertions, so that their quantifiers and sums are written for the indexes and the
      # sequences of the query: the facts of the types of the values that the query has after them, as the fields of the
      # objects that are expanded, leave those formulas out
      private def quantified_refinements(assertions)

        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        assertions.dup.freeze.each { |assertion| survey.add(assertion) }
        typed = ::Array.new()
        survey.names.each_key do |name|
          declared = @values.type_of(name)
          if declared
            typed << [::Parfe::TypeChecker::SMT.named(name), declared].freeze
          end
        end
        survey.applications.each do |application|
          version = @values.version(application.function)
          if version
            typed << [application, version.type].freeze
          end
        end
        facts = ::Array.new()
        typed.each do |entry|
          value, declared = entry
          if members(declared).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Refinement) || invariant_data?(member) }
            fact = type_fact(value, declared)
            if ::Parfe::TypeChecker::SMT.quantified?(fact) || ::Parfe::TypeChecker::SMT.summed?(fact)
              facts << fact
            end
          end
        end
        facts
      end

      private def invariant_data?(member)
        unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return false
        end
        definition = @definitions.class_definition(member.name)
        definition ? definition.kind == :data && !definition.invariants.empty? : false
      end

      # The field is of a value of a `data` that a formula writes with its fields, as `Box(x).value`
      private def written_field?(application)
        object = application.is_a?(::Parfe::TypeChecker::SMT::Apply) ? application.arguments[0] : nil
        object.is_a?(::Parfe::TypeChecker::SMT::Apply) && object.function.start_with?("data.".freeze)
      end

      # What the value of such a field is written with, as `x` of `Box(x).value`
      private def written_with(application, family)
        object = application.is_a?(::Parfe::TypeChecker::SMT::Apply) ? application.arguments[0] : nil
        unless object.is_a?(::Parfe::TypeChecker::SMT::Apply) && object.function.start_with?("data.".freeze)
          return nil
        end
        index = data_fields(data_path(object.function).freeze).index { |field| field.family == family }
        index ? object.arguments[index] : nil
      end

      # The names of the values in the assertions, the applications in them, and the facts of their types. The survey,
      # which has read nothing, reads the assertions.
      private def query_types(expanded, survey); expanded.freeze

        expanded.each { |assertion| survey.add(assertion) }
        versioned = ::Array.new()
        observations = ::Array.new()
        elements = ::Array.new()
        looked_up = ::Array.new()
        selected = ::Array.new()
        survey.applications.each do |application|
          function = application.function
          if @values.version(function)
            versioned << application
          end
          if @values.observer(function)
            observations << application
          end
          if function == "seq.nth".freeze
            elements << application
          elsif function == "select".freeze
            # The values of the maps, `(select (map.of m) k)`
            if @map_values.key?(application)
              looked_up << application
            end
            # The members of the sets that are looked up, `(select a x)` of an array `a` of the members of a set
            if application.arguments.size == 2 && @set_members.key?(application.arguments.fetch(0))
              selected << application
            end
          end
        end
        applications = ::Array.new()
        applications.concat(versioned)
        variables = survey.names.keys.select { |name| !@values.type_of(name).nil? }.freeze
        types = ::Hash.new()
        type_facts = ::Array.new()
        variables.each do |name|
          declared = @values.type_of(name)
          if declared
            types[::Parfe::TypeChecker::SMT.named(name)] = declared
            type_facts << type_fact(::Parfe::TypeChecker::SMT.named(name), declared, false)
          end
        end
        # A field of a value of a `data` that a formula writes with its fields is what it is written with, which is of
        # the type of the field where the formula writes the value only, as `x` of `x is Integer ⇒ Box(x).value = x`: it
        # is of the type where what it is written with is, which says nothing new, and with which Z3 finds the values
        # of a counterexample sooner
        versioned.dup.freeze.each do |application|
          version = @values.version(application.function)
          if version && written_field?(application)
            argument = written_with(application, version.family)
            if argument
              given = type_fact(argument, version.type, false)
              type_facts << ::Parfe::TypeChecker::SMT.implication(given, type_fact(application, version.type, false))
            end
          elsif version
            types[application] = version.type
            type_facts << type_fact(application, version.type, false)
          end
        end
        # The values of the measures that call themselves are of their types
        recursive = ::Array.new()
        read = ::Hash.new()
        expanded.each { |assertion| collect_recursive(assertion, recursive, read) }
        recursive.dup.freeze.each do |application|
          function = @recursions.function(application.function)
          if function && function.sort == "Value".freeze
            types[application] = function.type
            type_facts << type_fact(application, function.type, false)
            applications << application
          end
        end
        observations.dup.freeze.each do |observation|
          observed_type = @values.observer(observation.function)
          if observed_type
            types[observation] = observed_type
            type_facts << type_fact(observation, observed_type, false)
          end
          applications << observation
        end
        # An element of a sequence is of the type of its elements, when its index is within the size
        elements.dup.freeze.each do |element|
          element_type = @elements[element]
          sequence = element.arguments[0]
          index = element.arguments[1]
          if element_type && sequence && index
            within = ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), index].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [index, ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)].freeze)].freeze)
            type_facts << ::Parfe::TypeChecker::SMT.implication(within, type_fact(element, element_type, false))
          end
          applications << element
        end
        # A value of a map is nil, or of the type of its values
        looked_up.dup.freeze.each do |looked|
          value_type = @map_values[looked]
          if value_type
            types[looked] = value_type
            type_facts << ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(looked, nil_value)), type_fact(looked, value_type, false))
          end
          applications << looked
        end
        # A member of a set is of the type of its members
        selected.dup.freeze.each do |selection|
          member_type = @set_members[selection.arguments.fetch(0)]
          member = selection.arguments.fetch(1)
          if member_type
            type_facts << ::Parfe::TypeChecker::SMT.implication(selection, type_fact(member, member_type, false))
            applications << member
          end
        end
        ::Parfe::TypeChecker::Verifier::Typing.new(variables: variables, applications: applications, facts: type_facts, types: types)
      end

      # The values that can be of the class, whose contents are said where they are of it: those whose types say that
      # they are not are left out, as what is said of them says nothing. In a large query most of the values are of one
      # class, and what the integers, the texts, the sequences, the maps, and the sets are would be said of each of them.
      private def values_of(path, values, types); path.freeze

        values.dup.freeze.select do |value|
          declared = types[value]
          declared.nil? || can_be?(declared, path)
        end
      end

      # Whether a value of the type can be of the class, as far as the fact of its type says: a value is of two classes
      # only where one inherits the other
      private def can_be?(subject, path); path.freeze

        plain_members(subject).freeze.any? do |member|
          case member
          when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Bool, ::Parfe::TypeChecker::Types::Tuple, ::Parfe::TypeChecker::Types::Record, ::Parfe::TypeChecker::Types::Function, ::Parfe::TypeChecker::Types::Bottom
            false
          when ::Parfe::TypeChecker::Types::Literal
            @subtyping.literal_class(member).name == path
          when ::Parfe::TypeChecker::Types::ClassInstance
            member.name == path || !class?(member.name) || ancestor?(member.name, path) || ancestor?(path, member.name)
          else
            true
          end
        end
      end

      # The assertions with the facts of their types and of the theories that they read. The survey, which has read
      # the assertions, reads the facts.
      private def theory_facts(prepared, typing, survey)

        expanded = prepared.assertions
        shown = prepared.shown
        variables = typing.variables
        applications = typing.applications.uniq
        values = applications + variables.map { |name| ::Parfe::TypeChecker::SMT.named(name) }
        types = typing.types
        type_facts = typing.facts
        type_facts.each { |fact| survey.add(fact) }
        integers = ::Array.new()
        sequences = ::Array.new()
        texts = ::Array.new()
        maps = ::Array.new()
        sets = ::Array.new()
        survey.applications.each do |application|
          function = application.function
          if function == "v.int".freeze
            integers << application
          elsif function == "v.seq".freeze
            sequences << application
          elsif function == "v.text".freeze
            texts << application
          elsif function == "v.map".freeze
            maps << application
          elsif function == "v.set".freeze
            sets << application
          end
        end
        # The values shown are asked for their numbers and their characters, which can be of a sequence that no assertion
        # reads, as the size of one in a field of a `data`
        asked = ::Hash.new()
        asked_integers = ::Hash.new()
        asked_texts = ::Hash.new()
        shown.each do |term|
          collect_integers(term, integers, asked_integers)
          collect_texts(term, texts, asked_texts)
          ::Parfe::TypeChecker::SMT.functions(term, asked)
        end
        used = survey.functions
        numbered = !integers.empty? || used.key?("int.of".freeze) || asked.key?("int.of".freeze)
        sequenced = !sequences.empty? || used.key?("seq.of".freeze) || asked.key?("seq.of".freeze)
        written = !texts.empty? || used.key?("text.of".freeze) || asked.key?("text.of".freeze)
        mapped = !maps.empty? || used.key?("map.of".freeze) || asked.key?("map.of".freeze)
        setted = !sets.empty? || used.key?("set.of".freeze) || asked.key?("set.of".freeze)
        theories = ::Array.new()
        if numbered
          theories.concat(integer_facts(integers.uniq, values_of([:Integer].freeze, values, types)))
        end
        if sequenced
          theories.concat(sequence_facts(sequences, values_of([:seq].freeze, values, types)))
        end
        if written
          theories.concat(text_facts(texts.uniq, values_of([:text].freeze, values, types)))
        end
        if mapped
          theories.concat(map_facts(maps, values_of([:map].freeze, values, types)))
        end
        if setted
          theories.concat(set_facts(sets, values_of([:set].freeze, values, types)))
        end
        theories.concat(created_facts(variables, applications))
        theories.concat(owned_facts(applications))
        theories.each { |fact| survey.add(fact) }
        ranks = rank_facts(survey)
        ranks.each { |fact| survey.add(fact) }
        all = expanded + type_facts + theories + ranks
        ::Parfe::TypeChecker::Verifier::Theories.new(all: all, integers: integers.dup, numbered: numbered, sequenced: sequenced, written: written, mapped: mapped, setted: setted)
      end

      # The commands that declare the sorts, the constants, and the functions of the query
      private def query_declarations(prepared, typing, theories, survey)

        variables = typing.variables
        numbered = theories.numbered
        sequenced = theories.sequenced
        written = theories.written
        mapped = theories.mapped
        setted = theories.setted
        names = survey.names
        functions = survey.functions
        constants = (["v.nil".freeze, "v.true".freeze, "v.false".freeze].freeze + names.keys.select { |name| name.start_with?("v.:".freeze) }).uniq.freeze
        predicates = functions.keys.select { |name| name.start_with?("is ".freeze) }.freeze
        paths = predicates.map { |name| name.delete_prefix("is ".freeze).split("::".freeze).map { |part| part.to_sym }.freeze }
        intervals = class_intervals(paths)
        versions = functions.keys.select { |name| !@values.version(name).nil? || !@values.observer(name).nil? }.freeze
        commands = ::Array.new()
        commands << "(declare-sort Value 0)".freeze
        constants.each { |name| commands << "(declare-const #{::Parfe::TypeChecker::SMT.quote(name)} Value)" }
        commands << "(assert (distinct #{constants.map { |name| ::Parfe::TypeChecker::SMT.quote(name) }.join(" ".freeze)}))"
        commands << "(declare-fun class.of (Value) Int)".freeze
        predicates.each do |name|
          unless intervals.key?(name.delete_prefix("is ".freeze))
            commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} (Value) Bool)"
          end
        end
        if numbered
          commands << "(declare-fun v.int (Int) Value)".freeze
          commands << "(declare-fun int.of (Value) Int)".freeze
        end
        versions.each { |name| commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} (Value) Value)" }
        prepared.sums.each { |name| commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} ((Seq Value)) Int)" }
        functions.each_key do |name|
          recursive_function = @recursions.function(name)
          if recursive_function
            commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} (#{recursive_function.parameters.map { "Value".freeze }.join(" ".freeze)}) #{recursive_function.sort})"
          end
          comprehension = @maps.named(name)
          if comprehension
            sorts =
              case comprehension.domain
              when :sequence then ["(Seq Value)".freeze, "(Array Value Value)".freeze].freeze
              when :set then ["(Array Value Bool)".freeze, "(Array Value Value)".freeze].freeze
              when :map then ["(Array Value Value)".freeze, "(Array Value Value)".freeze].freeze
              else ["(Seq Value)".freeze, "(Seq Value)".freeze].freeze
              end
            commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} (#{sorts.fetch(0)}#{" Value".freeze * comprehension.parameters}) #{sorts.fetch(1)})"
          end
          if name.start_with?("data.".freeze)
            fields = data_fields(data_path(name))
            commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} (#{fields.map { "Value".freeze }.join(" ".freeze)}) Value)"
          end
        end
        if functions.key?("rank.of".freeze)
          commands << "(declare-fun rank.of (Value) Int)".freeze
        end
        if functions.key?("own.of".freeze)
          commands << "(declare-fun own.of (Value) Value)".freeze
          commands << "(declare-fun own.at (Value) Int)".freeze
        end
        if sequenced || names.key?(::Parfe::TypeChecker::SMT.empty_sequence.name)
          commands << "(declare-fun v.seq ((Seq Value)) Value)".freeze
          commands << "(declare-fun seq.of (Value) (Seq Value))".freeze
          commands << "(define-fun #{::Parfe::TypeChecker::SMT.empty_sequence} () (Seq Value) (as seq.empty (Seq Value)))"
        end
        if written
          commands << "(declare-fun v.text (String) Value)".freeze
          commands << "(declare-fun text.of (Value) String)".freeze
        end
        if mapped || setted || names.key?(::Parfe::TypeChecker::SMT.empty_map.name) || names.key?(::Parfe::TypeChecker::SMT.empty_set.name) || ::Parfe::TypeChecker::Verifier::SET_FUNCTIONS.any? { |name| functions.key?(name) }
          commands << "(declare-fun v.map ((Array Value Value)) Value)".freeze
          commands << "(declare-fun map.of (Value) (Array Value Value))".freeze
          commands << "(define-fun #{::Parfe::TypeChecker::SMT.empty_map} () (Array Value Value) ((as const (Array Value Value)) v.nil))"
          commands << "(declare-fun v.set ((Array Value Bool)) Value)".freeze
          commands << "(declare-fun set.of (Value) (Array Value Bool))".freeze
          commands << "(define-fun #{::Parfe::TypeChecker::SMT.empty_set} () (Array Value Bool) ((as const (Array Value Bool)) false))"
          commands << "(define-fun set.union ((a (Array Value Bool)) (b (Array Value Bool))) (Array Value Bool) ((_ map or) a b))".freeze
          commands << "(define-fun set.inter ((a (Array Value Bool)) (b (Array Value Bool))) (Array Value Bool) ((_ map and) a b))".freeze
          commands << "(define-fun set.minus ((a (Array Value Bool)) (b (Array Value Bool))) (Array Value Bool) ((_ map and) a ((_ map not) b)))".freeze
          commands << "(define-fun set.subset ((a (Array Value Bool)) (b (Array Value Bool))) Bool (= ((_ map and) a b) a))".freeze
          commands << "(define-fun map.keys ((m (Array Value Value))) (Array Value Bool) (lambda ((k Value)) (not (= (select m k) v.nil))))".freeze
          commands << "(define-fun map.without ((m (Array Value Value)) (s (Array Value Bool))) (Array Value Value) " \
                      "(lambda ((k Value)) (ite (select s k) v.nil (select m k))))".freeze
        end
        if functions.key?(::Parfe::TypeChecker::Removals::FUNCTION)
          commands << "(declare-fun #{::Parfe::TypeChecker::Removals::FUNCTION} ((Seq Value) (Array Value Bool)) (Seq Value))"
        end
        functions.each_key do |name|
          if name.start_with?("frozen.".freeze)
            commands << "(declare-fun #{::Parfe::TypeChecker::SMT.quote(name)} (Value) Value)"
          end
        end
        if functions.key?("int.text".freeze)
          # The digits of an integer, as `to_s` writes them: `str.from_int` is of the numbers that are not negative
          commands << "(define-fun int.text ((n Int)) String (ite (>= n 0) (str.from_int n) (str.++ \"-\" (str.from_int (- n)))))".freeze
        end
        variables.each { |name| commands << "(declare-const #{::Parfe::TypeChecker::SMT.quote(name)} Value)" }
        ::Parfe::TypeChecker::Verifier::Declared.new(commands: commands, constants: constants, paths: paths, intervals: intervals.dup)
      end

      # The answer with the values of the terms as the query asks them
      private def with_values(answer, prepared, queried, asked_texts, constants); queried.freeze
        wanted = prepared.wanted
        shown = prepared.shown
        # The values are of the terms as they are written here, with the predicates of the classes, and of the
        # constants by their names, which are not what is written for a symbol as `:"a|b"`
        values = answer.values.dup
        term_values = ::Hash.new()
        queried.each_with_index do |term, index|
          value = answer.values[asked_texts.fetch(index)]
          if value
            term_values[term] = value
          end
        end
        constants.each do |name|
          value = answer.values[::Parfe::TypeChecker::SMT.quote(name)]
          if value
            values[name] = value
          end
        end
        # The values of the terms with sums are the values of the terms that are written for them
        wanted.each_with_index do |term, index|
          rewritten = shown.fetch(index)
          if rewritten != term
            pairs = [
              [term, rewritten].freeze, [::Parfe::TypeChecker::SMT.apply("int.of".freeze, [term].freeze), ::Parfe::TypeChecker::SMT.apply("int.of".freeze, [rewritten].freeze)].freeze,
              [instance_of([:Integer].freeze, term), instance_of([:Integer].freeze, rewritten)].freeze
            ].freeze
            pairs.each do |original, replaced|
              value = term_values[replaced]
              if value
                term_values[original] = value
              end
            end
          end
        end
        answer.with(values: values.dup, term_values: term_values.dup)
      end

      # The intervals of the numbers of the classes among the paths, and of the classes of the constants, by their
      # names: a class has the intervals of the classes that inherit it in its own
      private def class_intervals(paths)

        classes = (paths.select { |path| class?(path) } + [[:NilClass].freeze, [:TrueClass].freeze, [:FalseClass].freeze, [:Symbol].freeze].freeze).uniq
        present = ::Hash.new()
        classes.each { |path| present[path] = true }
        children = ::Hash.new()
        roots = ::Array.new()
        classes.each do |path|
          # The parent of a class is its nearest ancestor among the classes: the first of them in its ancestors, which
          # are in the order that Ruby looks up the methods in
          parent = ancestor_names(path).find { |other| other != path && present.key?(other) }
          child = path.join("::".freeze).freeze
          if parent
            name = parent.join("::".freeze).freeze
            known = children[name]
            children[name] = known ? (known + [child].freeze).freeze : [child].freeze
          else
            roots << child
          end
        end
        intervals = ::Hash.new()
        counter = 0
        roots.each { |root| counter = number_classes(root, children, intervals, counter) }
        intervals
      end

      # Numbers the class from `start`, and the classes that inherit it after it. It returns the next number.
      private def number_classes(name, children, intervals, start, depth = ::Parfe::TypeChecker::Verifier::DEPTH); name.freeze


        counter = start + 1
        inheriting = children[name]
        if inheriting && depth > 0
          inheriting.each { |child| counter = number_classes(child, children, intervals, counter, depth - 1) }
        end
        intervals[name] = [start, counter].freeze
        counter + 1
      end

      # The term with `(|is C| x)` of the classes as the number of the class of `x` in the interval of `C`, and with the
      # equalities of the contents of two values that have them.
      # `written` has the terms that are written so, by the terms, which are in many places of a query, and a term without
      # them is itself
      private def numbered_classes(subject, intervals, written)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return subject
        end
        found = written[subject]
        if found
          return found
        end
        arguments = subject.arguments.map { |argument| numbered_classes(argument, intervals, written) }
        interval = subject.function.start_with?("is ".freeze) ? intervals[subject.function.delete_prefix("is ".freeze)] : nil
        value = arguments[0]
        written[subject] =
          if interval && value
            first, last = interval
            number = ::Parfe::TypeChecker::SMT.apply("class.of".freeze, [value].freeze)
            within(number, first, last)
          elsif subject.function == "or".freeze
            joined_classes(subject.arguments, arguments, intervals) || (::Parfe::TypeChecker::SMT.same_terms?(arguments, subject.arguments) ? subject : ::Parfe::TypeChecker::SMT.apply("or".freeze, arguments))
          elsif subject.function == "=".freeze
            contents_equality(arguments) || (::Parfe::TypeChecker::SMT.same_terms?(arguments, subject.arguments) ? subject : ::Parfe::TypeChecker::SMT.apply("=".freeze, arguments))
          elsif ::Parfe::TypeChecker::SMT.same_terms?(arguments, subject.arguments)
            subject
          else
            ::Parfe::TypeChecker::SMT.apply(subject.function, arguments)
          end
      end

      # `(= s t)` of `(= (v.seq s) (v.seq t))`, and of the other values that have one content, or nil. The two say the
      # same, as `(seq.of (v.seq s))` is `s`, but Z3 compares the sequences of the first soon, and not those of the second.
      private def contents_equality(sides)
        left = sides[0]
        right = sides[1]
        unless left.is_a?(::Parfe::TypeChecker::SMT::Apply) && right.is_a?(::Parfe::TypeChecker::SMT::Apply) && left.function == right.function && ::Parfe::TypeChecker::Verifier::CONTENTS.include?(left.function)
          return nil
        end
        ::Parfe::TypeChecker::SMT.equality(left.arguments.fetch(0), right.arguments.fetch(0))
      end

      private def within(number, first, last)
        ::Parfe::TypeChecker::SMT.apply("and".freeze, [::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(first), number].freeze), ::Parfe::TypeChecker::SMT.apply("<=".freeze, [number, ::Parfe::TypeChecker::SMT.number(last)].freeze)].freeze)
      end

      # The alternatives `terms`, which are written as `numbered`, with the classes of a value whose intervals follow one
      # another in one interval, as those of a union of the classes of a module, or nil where no two of them do
      private def joined_classes(terms, numbered, intervals); terms.freeze
        ranges = ::Hash.new()
        alternatives = ::Array.new()
        terms.each_with_index do |term, index|
          written = numbered.fetch(index)
          interval = term.is_a?(::Parfe::TypeChecker::SMT::Apply) && term.function.start_with?("is ".freeze) ? intervals[term.function.delete_prefix("is ".freeze)] : nil
          bound = interval && written.is_a?(::Parfe::TypeChecker::SMT::Apply) ? written.arguments[0] : nil
          number = bound.is_a?(::Parfe::TypeChecker::SMT::Apply) ? bound.arguments[1] : nil
          if interval && number
            ranges[number] = ((ranges[number] || ([].freeze)) + [interval].freeze).freeze
          else
            alternatives << written
          end
        end
        ranges.each do |number, found|
          start = nil
          ending = 0
          found.sort.each do |first, last|
            begun = start
            if begun.nil?
              start = first
              ending = last
            elsif first <= ending + 1
              ending = last > ending ? last : ending
            else
              alternatives << within(number, begun, ending)
              start = first
              ending = last
            end
          end
          begun = start
          if begun
            alternatives << within(number, begun, ending)
          end
        end
        alternatives.size < terms.size ? ::Parfe::TypeChecker::SMT.disjunction(alternatives) : nil
      end

      # The functions that the terms apply
      private def functions_of(terms)
        applied = ::Hash.new()
        terms.dup.freeze.each { |term| ::Parfe::TypeChecker::SMT.functions(term, applied) }
        applied.dup
      end

      # The postconditions of the observers about the states of the objects in the assertions: `size ≥ 0`, and
      # `empty? ⇔ size = 0` of an `Array`
      # What `size` and `empty?` of a `Hash` say of the order of its keys is left out where the terms `read` it nowhere:
      # they say the same of each other and of the entries without it.
      # Where there are `rounds`, an observer that no term reads is left out, with what its postconditions say of what
      # it returns, which can be any value that they say: `size ≥ 0` of a `Set` whose members only are read. The
      # postconditions that are written read other observers, which are written in the next round, and all that are
      # left in the last one, so one round writes them all. A query with less is smaller, and cannot hold where it
      # cannot; the values of a counterexample are of a query with all of them, where the observers are what they say.
      private def observer_facts(applications, read, rounds)

        facts = ::Array.new()
        needed = read.dup
        written = ::Hash.new()
        left = rounds
        grown = true
        while grown && left > 0

          left -= 1
          grown = observe(applications, read, needed, written, facts, left == 0)
        end
        facts.dup
      end

      # Writes the postconditions of the observers of the states that are not `written` yet: of those whose functions
      # are `needed`, or of `all`. Whether they read a function that was not needed, which is needed after it.
      private def observe(
        applications,
        read,
        needed,
        written,
        facts,
        all
      )

        grown = false
        applications.dup.freeze.each do |application|
          version = application.is_a?(::Parfe::TypeChecker::SMT::Apply) ? @values.version(application.function) : nil
          object = application.is_a?(::Parfe::TypeChecker::SMT::Apply) ? application.arguments[0] : nil
          path = version ? state_class(version.family) : nil
          definition = path ? @definitions.class_definition(path) : nil
          if application.is_a?(::Parfe::TypeChecker::SMT::Apply) && version && object && definition
            state = ::Parfe::TypeChecker::Locals.empty(@values).with(heap: { version.family => application.function }.freeze)
            receiver = ::Parfe::TypeChecker::Bound.new(term: object, type: definition.self_type)
            definition.methods.each do |name, method|
              node = method.node
              type_context = method.type_context
              observed = observer?(method) ? accessor(definition.self_type, name) : nil
              if node && type_context && observed
                returned = observed.read(state, object)
                function = returned.is_a?(::Parfe::TypeChecker::SMT::Apply) ? returned.function : nil
                if !written.key?(returned) && (all || function.nil? || needed.key?(function) || says_more?(node))
                  written[returned] = true
                  observation = ::Parfe::TypeChecker::Bound.new(term: returned, type: observed.type)
                  scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: receiver, state: state, post: nil, result: observation, type_context: type_context, narrowed: {}.freeze, called: true)
                  node.contract.each do |clause|
                    if clause.is_a?(::Parfe::AST::EnsuresNode) && clause.variables.empty?
                      count = @diagnostics.size
                      term = formula(clause.formula, scope, ::Parfe::Shared::Table.new())
                      if @diagnostics.size > count
                        @diagnostics.truncate(count)
                      elsif term && (read.key?(::Parfe::TypeChecker::Verifier::ORDERED_KEYS) || !functions_of([term].freeze).key?(::Parfe::TypeChecker::Verifier::ORDERED_KEYS))
                        facts << term
                        known = needed.size
                        ::Parfe::TypeChecker::SMT.functions(term, needed)
                        if needed.size > known
                          grown = true
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
        grown
      end

      # Whether a postcondition of the observer says something without what it returns, which holds of a state whose
      # observer no term reads too
      private def says_more?(node)
        node.contract.any? do |clause|
          clause.is_a?(::Parfe::AST::EnsuresNode) && clause.variables.empty? && !clause.formula.location.text.include?("result".freeze)
        end
      end

      # The states that the observations of the terms read, as `(Array#.3 xs)` of `(Array#size (Array#.3 xs))`
      private def observed_states(survey)
        observations = survey.applications.select { |application| !@values.observer(application.function).nil? }
        observations.filter_map { |observation| observation.arguments[0] }.uniq
      end

      # The integers `(v.int n)` in the term. `read` has the terms that are read.
      private def collect_integers(subject, integers, read)


        if subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && !read.key?(subject)
          read[subject] = true
          if subject.function == "v.int".freeze
            integers << subject
          end
          subject.arguments.each { |argument| collect_integers(argument, integers, read) }
        end
      end

      # A new object is not any value that was there before it: the value of a name made before the name of the object,
      # and what a field had for such a value before it. The names and the versions are numbered in the order the code
      # is checked, which is the order it runs in.
      private def created_facts(variables, applications)
        created = variables.select { |name| @values.created?(name) }
        if created.empty?
          return ::Array.new()
        end
        making = variables.any? { |name| @values.initializing?(name) }
        candidates = variables.select { |name| allocated?(@values.type_of(name)) }.map { |name| (::Parfe::TypeChecker::SMT.named(name)) }
        applications.each do |application|
          version = application.is_a?(::Parfe::TypeChecker::SMT::Apply) ? @values.version(application.function) : nil
          # The states of the objects of `extern` are not objects
          if version && state_class(version.family).nil? && allocated?(version.type)
            candidates << application
          end
        end
        facts = ::Array.new()
        ages = candidates.map { |candidate| age(candidate, making) }
        created.each do |name|
          stamp = @values.stamp(name)
          candidates.each_with_index do |candidate, index|
            before = ages.fetch(index)
            if stamp && before && before < stamp
              facts << ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.named(name), candidate))
            end
          end
        end
        facts.dup
      end

      # The object of an instance variable of `own T` is of that instance variable of that object, and of no other: the
      # instance variable takes a new object only, which no other has had, and nothing gives its object to another
      # one. So two of them have different objects, at any time: two of an object, and one of two objects.
      private def owned_facts(applications)

        # The fields of the objects, by the terms that read them
        families = ::Hash.new()
        applications.dup.freeze.each do |application|
          unless application.is_a?(::Parfe::TypeChecker::SMT::Apply)
            next
          end
          version = @values.version(application.function)
          family = version ? @values.family(version.family) : nil
          if family && application.arguments.size == 1 && owning?(family)
            families[application] = family.name
          end
        end
        if families.size < 2
          return ::Array.new()
        end
        numbers = families.values.uniq
        families.map do |application, family|
          ::Parfe::TypeChecker::SMT.implication(
            ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(application, nil_value)),
            ::Parfe::TypeChecker::SMT.conjunction([
              ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("own.of".freeze, [application].freeze), application.arguments.fetch(0)),
              ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("own.at".freeze, [application].freeze), ::Parfe::TypeChecker::SMT.number(numbers.index(family) || 0))
            ].freeze)
          )
        end
      end

      # Whether the field is an instance variable of `own T`, whose object has the object of the field as its owner.
      # The objects of `data` have no owners.
      private def owning?(family)

        unless family.name.include?("@".freeze) && type_ownership(family.type) == :own
          return false
        end
        members(family.type).none? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @subtyping.immutable?(member.name) }
      end

      # Whether a value of the type can be an object that the code creates. The others, `nil`, `true`, `false`, the
      # symbols, and the numbers, are known from the objects by their classes.
      private def allocated?(subject)
        if subject.nil?
          return true
        end
        members(subject).any? do |member|
          case member
          when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Bool
            false
          when ::Parfe::TypeChecker::Types::Literal
            member.value.is_a?(::String)
          when ::Parfe::TypeChecker::Types::ClassInstance
            ![[:Integer].freeze, [:Float].freeze, [:Symbol].freeze, [:NilClass].freeze, [:TrueClass].freeze, [:FalseClass].freeze].freeze.include?(member.name)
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
        when ::Parfe::TypeChecker::SMT::Name
          @values.stamp(term.name)
        when ::Parfe::TypeChecker::SMT::Apply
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
          if making && !(family && family.mutable) && !(object.is_a?(::Parfe::TypeChecker::SMT::Name) && @values.created?(object.name))
            return nil
          end
          at > of ? at : of
        else
          nil
        end
      end

      # The texts `(v.text t)` in the term. `read` has the terms that are read.
      private def collect_texts(subject, texts, read)


        if subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && !read.key?(subject)
          read[subject] = true
          if subject.function == "v.text".freeze
            texts << subject
          end
          subject.arguments.each { |argument| collect_texts(argument, texts, read) }
        end
      end

      # The term with a name for each text `(v.text t)` whose characters are written: Z3 does not decide a query where
      # a function of the values is of characters as those of `n.to_s`, and it decides the one where a name has them.
      # `named` has the names by the characters, and a name is the text of its characters, as any value of `text` is.
      private def name_texts(subject, named, written)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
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
        unless subject.function == "v.text".freeze && characters && !(characters.is_a?(::Parfe::TypeChecker::SMT::Apply) && characters.function == "text.of".freeze)
          return ::Parfe::TypeChecker::SMT.same_terms?(arguments, subject.arguments) ? subject : ::Parfe::TypeChecker::SMT.apply(subject.function, arguments)
        end
        name = named[characters]
        unless name
          # A name of a value has no space
          name = ::Parfe::TypeChecker::SMT.named("text #{named.size}")
          named[characters] = name
        end
        name
      end

      # The path of the `data` of the function `data.Ledger::Entry`
      private def data_path(function)
        function.delete_prefix("data.".freeze).split("::".freeze).map { |part| part.to_sym }
      end

      # What the values of `data` written with their fields are, in the assertions that have one: its fields are the
      # ones it is written with, and a value of its `data` in the assertions is the one with its fields
      private def data_facts(survey)

        read = survey.applications.freeze
        written = read.select { |application| application.function.start_with?("data.".freeze) }
        if written.empty?
          return ::Array.new()
        end
        state = ::Parfe::TypeChecker::Locals.empty(@values)
        facts = ::Array.new()
        fields = ::Hash.new()
        written.each do |term|
          path = data_path(term.function).freeze
          unless fields.key?(path)
            fields[path] = data_fields(path)
          end
          facts << instance_of(path, term)
          fields.fetch(path).each_with_index do |field, index|
            argument = term.arguments[index]
            if argument
              facts << ::Parfe::TypeChecker::SMT.equality(state.read(field.family, term), argument)
            end
          end
        end
        survey.names.each_key do |name|
          declared = @values.type_of(name)
          if declared
            facts.concat(whole_facts(::Parfe::TypeChecker::SMT.named(name), declared, nil, fields, state))
          end
        end
        read.each do |application|
          version = @values.version(application.function)
          if version
            facts.concat(whole_facts(application, version.type, nil, fields, state))
          end
        end
        read.select { |application| application.function == "seq.nth".freeze }.freeze.each do |element|
          element_type = @elements[element]
          sequence = element.arguments[0]
          index = element.arguments[1]
          if element_type && sequence && index
            within = ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), index].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [index, ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)].freeze)].freeze)
            facts.concat(whole_facts(element, element_type, within, fields, state))
          end
        end
        facts.dup
      end

      # The value of the type is the value of its `data` with its fields, when it is of one of `fields`, by their paths
      private def whole_facts(term, declared, condition, fields, state)

        all = members(declared)
        all.filter_map do |member|
          base = member
          while base.is_a?(::Parfe::TypeChecker::Types::Refinement)

            base = base.base
          end
          listed = base.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? fields[base.name] : nil
          unless base.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && listed
            next nil
          end
          whole = ::Parfe::TypeChecker::SMT.apply("data.#{base.name.join("::".freeze)}", listed.map { |field| contents(state.read(field.family, term), field.type) })
          premises = ::Array.new()
          if condition
            premises << condition
          end
          if all.size > 1
            premises << instance_of(base.name, term)
          end
          equal = ::Parfe::TypeChecker::SMT.equality(term, whole)
          premises.empty? ? equal : ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction(premises), equal)
        end
      end

      # The elements of a sequence are the elements it is of, and a value of `seq` is the sequence of its elements, so
      # that two sequences with the same elements are the same value
      private def sequence_facts(sequences, values)
        facts = ::Array.new()
        sequences.each do |sequence|
          elements = sequence.arguments[0]
          if elements
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.of".freeze, [sequence].freeze), elements)
            facts << instance_of([:seq].freeze, sequence)
          end
        end
        values.each do |value|
          facts << ::Parfe::TypeChecker::SMT.implication(instance_of([:seq].freeze, value), ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.sequence(::Parfe::TypeChecker::SMT.apply("seq.of".freeze, [value].freeze))))
        end
        facts
      end

      # The values of a map are the array it is of, and a value of `Map` is the map of its values, so that two maps with
      # the same keys and values are the same value
      private def map_facts(maps, values)
        facts = ::Array.new()
        maps.each do |map|
          array = map.arguments[0]
          if array
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("map.of".freeze, [map].freeze), array)
            facts << instance_of([:map].freeze, map)
          end
        end
        values.each do |value|
          facts << ::Parfe::TypeChecker::SMT.implication(instance_of([:map].freeze, value), ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.map(::Parfe::TypeChecker::SMT.apply("map.of".freeze, [value].freeze))))
        end
        facts
      end

      # The members of a set are the array it is of, and a value of `set` is the set of its members, so that two sets
      # with the same members are the same value
      private def set_facts(sets, values)
        facts = ::Array.new()
        sets.each do |set|
          array = set.arguments[0]
          if array
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("set.of".freeze, [set].freeze), array)
            facts << instance_of([:set].freeze, set)
          end
        end
        values.each do |value|
          facts << ::Parfe::TypeChecker::SMT.implication(instance_of([:set].freeze, value), ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.set(::Parfe::TypeChecker::SMT.apply("set.of".freeze, [value].freeze))))
        end
        facts
      end

      # The characters of a text are the characters it is of, and a value of `text` is the text of its characters, so
      # that two texts with the same characters are the same value. Z3 does not find that of two texts whose characters
      # it computes, as the digits of an integer that another fact gives: it is said of each two of the texts that are
      # written, the first `COMPARED_TEXTS` of them, which Z3 then decides by their characters.
      private def text_facts(texts, values)
        facts = ::Array.new()
        texts.each do |text|
          characters = text.arguments[0]
          if characters
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("text.of".freeze, [text].freeze), characters)
            facts << instance_of([:text].freeze, text)
          end
        end
        compared = texts.first(::Parfe::TypeChecker::Verifier::COMPARED_TEXTS)
        compared.each_with_index do |first, index|
          compared.drop(index + 1).each do |second|
            same = ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("text.of".freeze, [first].freeze), ::Parfe::TypeChecker::SMT.apply("text.of".freeze, [second].freeze))
            facts << ::Parfe::TypeChecker::SMT.implication(same, ::Parfe::TypeChecker::SMT.equality(first, second))
          end
        end
        values.each do |value|
          facts << ::Parfe::TypeChecker::SMT.implication(instance_of([:text].freeze, value), ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.text(::Parfe::TypeChecker::SMT.apply("text.of".freeze, [value].freeze))))
        end
        facts.dup
      end

      # The number of an integer is the number it is of, and a value of `Integer` is the integer of its number
      private def integer_facts(integers, values)
        facts = ::Array.new()
        integers.each do |integer|
          number = integer.is_a?(::Parfe::TypeChecker::SMT::Apply) ? integer.arguments[0] : nil
          if number
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("int.of".freeze, [integer].freeze), number)
            facts << instance_of([:Integer].freeze, integer)
          end
        end
        values.each do |value|
          facts << ::Parfe::TypeChecker::SMT.implication(instance_of([:Integer].freeze, value), ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.integer(::Parfe::TypeChecker::SMT.apply("int.of".freeze, [value].freeze))))
        end
        facts
      end

      # The objects that the versions of each field are applied to, except the version of the frozen objects, which
      # does not change: what the others have for an object that only it is applied to is not read
      private def collect_objects(subject, objects, visited)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        # A term that is read has its objects found
        if visited.key?(subject)
          return
        end
        visited[subject] = true
        version = @values.version(subject.function)
        object = subject.arguments[0]
        if version && object && !@values.frozen_version?(subject.function)
          found = objects[version.family] || ([].freeze)
          unless found.include?(object)
            objects[version.family] = found + [object].freeze
          end
        end
        if subject.function == "=frame".freeze || subject.function == "=kept".freeze
          # The object that changes, and the receiver of the call
          changed = subject.arguments[2]
          if changed
            collect_objects(changed, objects, visited)
          end
          return
        end
        subject.arguments.each { |argument| collect_objects(argument, objects, visited) }
      end

      # Whether the assertion is `=old` of a version that nothing reads
      private def unread?(assertion, applied)
        first = assertion.is_a?(::Parfe::TypeChecker::SMT::Apply) && assertion.function == "=old".freeze ? assertion.arguments[0] : nil
        first.is_a?(::Parfe::TypeChecker::SMT::Name) && !applied.key?(first.name)
      end

      # The objects in the assertions that were there where the method began, and those that the method created, for
      # `=old`: nil without it
      private def known_objects(assertions, names, making)

        unless assertions.any? { |assertion| assertion.is_a?(::Parfe::TypeChecker::SMT::Apply) && assertion.function == "=old".freeze }
          return nil
        end
        # The values of the fields and the elements of the sequences in the assertions, which can be objects
        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        assertions.dup.freeze.each { |assertion| survey.add(assertion) }
        values = survey.applications.select do |application|
          application.function == "seq.nth".freeze || (application.arguments.size == 1 && !@values.version(application.function).nil?)
        end
        all = ::Array.new()
        all.concat(values)
        names.each do |name|
          # The names of the values, which the versions of `=frame` are not
          unless @values.type_of(name).nil?
            all << ::Parfe::TypeChecker::SMT.named(name)
          end
        end
        candidates = all.uniq
        ::Parfe::TypeChecker::Known.new(
          old: candidates.select { |value| @values.old?(value, making) },
          made: candidates.filter_map { |value| value.is_a?(::Parfe::TypeChecker::SMT::Name) && @values.made?(value.name) ? value : nil }
        )
      end

      # `=frame`, `=same`, `=kept`, and `=old` for the objects. `making` is whether the facts are of `initialize`.
      # `expanded` has the terms that are written so, by the terms, which are in many places of a query, and a term
      # without them is itself.
      private def expand(subject, objects, known, making, expanded)

        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return subject
        end
        found = expanded[subject]
        if found
          return found
        end
        expanded[subject] = expand_term(subject, objects, known, making, expanded)
      end

      # The objects whose fields of the version are read in the query, as they are where it is expanded
      private def applied_objects(objects, version_name)
        version = @values.version(version_name)
        found = version ? objects[version.family] : nil
        found ? (found.dup.freeze).freeze : (([].freeze).freeze)
      end

      private def expand_term(subject, objects, known, making, expanded)


        arguments = subject.arguments
        first = arguments[0]
        second = arguments[1]
        third = arguments[2]
        if subject.function == "=old".freeze && known && first.is_a?(::Parfe::TypeChecker::SMT::Name) && second.is_a?(::Parfe::TypeChecker::SMT::Name) && third.is_a?(::Parfe::TypeChecker::SMT::Name)
          # The version of `first` is the one of `second`, where the method began, for the objects that were there, and
          # the one of `third`, where it leaves, for those that it created
          facts = known.old.map { |object| ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(first.name, [object].freeze), ::Parfe::TypeChecker::SMT.apply(second.name, [object].freeze)) }
          facts += known.made.map { |object| ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(first.name, [object].freeze), ::Parfe::TypeChecker::SMT.apply(third.name, [object].freeze)) }
          return ::Parfe::TypeChecker::SMT.conjunction(facts)
        end
        if (subject.function == "=frame".freeze || subject.function == "=same".freeze) && first.is_a?(::Parfe::TypeChecker::SMT::Name) && second.is_a?(::Parfe::TypeChecker::SMT::Name)
          applied = applied_objects(objects, first.name)
          changed = arguments[2]
          time = @values.stamp(first.name)
          return ::Parfe::TypeChecker::SMT.conjunction(applied.map do |object|
            equal = ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(first.name, [object].freeze), ::Parfe::TypeChecker::SMT.apply(second.name, [object].freeze))
            different = changed.nil? || separate?(object, changed) || apart?(object, changed, time, making) || written_after?(object, changed, making)
            changed.nil? || different ? equal : ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(object, changed)), equal)
          end)
        end
        if subject.function == "=kept".freeze && first.is_a?(::Parfe::TypeChecker::SMT::Name) && second.is_a?(::Parfe::TypeChecker::SMT::Name)
          receiver = arguments[2]
          scope = arguments[3]
          unowned = arguments[4]
          owned = arguments[5]
          facts = ::Array.new()
          if receiver && scope.is_a?(::Parfe::TypeChecker::SMT::Apply) && unowned.is_a?(::Parfe::TypeChecker::SMT::Apply) && owned.is_a?(::Parfe::TypeChecker::SMT::Apply)
            kept = ::Parfe::TypeChecker::Kept.new(
              receiver: receiver, self_term: scope.arguments[0], inside: scope.function == "=inside".freeze, unowned: unowned.arguments,
              owned: owned.arguments
            )
            applied = applied_objects(objects, first.name)
            time = @values.stamp(first.name)
            applied.each do |object|
              outside = not_owned_by(object, kept, time, making)
              if outside
                facts << ::Parfe::TypeChecker::SMT.implication(outside, ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(first.name, [object].freeze), ::Parfe::TypeChecker::SMT.apply(second.name, [object].freeze)))
              end
            end
          end
          return ::Parfe::TypeChecker::SMT.conjunction(facts)
        end
        written = arguments.map { |argument| expand(argument, objects, known, making, expanded) }
        ::Parfe::TypeChecker::SMT.same_terms?(written, arguments) ? subject : ::Parfe::TypeChecker::SMT.apply(subject.function, written)
      end

      # Whether the object is the string of a literal that is written after the object that changes was there: the
      # string of a literal is a new one, or one that does not change, so it is not that object
      private def written_after?(object, changed, making)
        unless object.is_a?(::Parfe::TypeChecker::SMT::Name) && @values.literal?(object.name)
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
        if kept_field && changed.is_a?(::Parfe::TypeChecker::SMT::Name)
          return !sole_at(changed, nil).nil? && @values.taken_from(changed.name) != kept_field
        end
        if changed_field && object.is_a?(::Parfe::TypeChecker::SMT::Name) && changed.is_a?(::Parfe::TypeChecker::SMT::Apply)
          named = sole_at(object, nil)
          assigned = @values.stamp(changed.function)
          return !named.nil? && !assigned.nil? && assigned <= named && named < time && @values.taken_from(object.name) != changed_field
        end
        false
      end

      # The field of the instance variable of `unique T` that the term reads, when it is read as it is at the number:
      # no version of the field is made between
      private def held(term, time)

        unless term.is_a?(::Parfe::TypeChecker::SMT::Apply) && handed?(term) && !@values.stale?(term.function) && @values.current?(term.function, time)
          return (nil).freeze
        end
        version = @values.version(term.function)
        version ? (version.family).freeze : (nil).freeze
      end

      # A number at which the object of the term is one that nothing else changes, or nil: where a value of `unique T`
      # is named, and where the version of the instance variable of `unique T` that has it is made, but while a local
      # variable has taken the object. What changes is read where it changes, so the object of an instance variable is
      # in it at `changing`, the number of the change.
      private def sole_at(term, changing)

        case term
        when ::Parfe::TypeChecker::SMT::Name
          declared = @values.type_of(term.name)
          declared && type_ownership(declared) == :unique ? @values.stamp(term.name) : nil
        when ::Parfe::TypeChecker::SMT::Apply
          handed?(term) && !@values.stale?(term.function) ? changing || @values.stamp(term.function) : nil
        else
          nil
        end
      end

      # Whether the term reads an instance variable of `unique T`
      private def handed?(term)

        version = term.is_a?(::Parfe::TypeChecker::SMT::Apply) ? @values.version(term.function) : nil
        family = version ? @values.family(version.family) : nil
        !family.nil? && term.arguments.size == 1 && family.name.include?("@".freeze) && type_ownership(family.type) == :unique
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
          when ::Parfe::TypeChecker::SMT::Name
            @values.type_of(subject.name)
          when ::Parfe::TypeChecker::SMT::Apply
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

        found = ::Array.new()
        members(subject).freeze.each do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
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
          elsif !member.is_a?(::Parfe::TypeChecker::Types::Nil)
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
        @gives[path.dup.freeze] = related
        related
      end

      # The objects that a call on the receiver keeps when it changes the representation of the receiver, as the
      # arguments of `=kept` after the versions: see `Kept`. `holding` is whether the receiver has objects of the
      # representation as its elements, so that one that a local variable has can be one of them.
      def kept(receiver, inside, holding, locals)

        unowned = ::Array.new()
        owned = ::Array.new()
        locals.variables.each do |name, local|
          value = local.value
          if value.is_a?(::Parfe::TypeChecker::SMT::Name)
            case type_ownership(local.current)
            when :own
              unless holding
                owned << value
              end
            when :shared, :fresh, :unique, :frozen
              unowned << value
            end
          end
        end
        self_name = locals.receiver
        scope = ::Parfe::TypeChecker::SMT.apply(inside ? "=inside".freeze : "=outside".freeze, self_name ? [::Parfe::TypeChecker::SMT.named(self_name)].freeze : ([].freeze))
        [receiver, scope, ::Parfe::TypeChecker::SMT.apply("=unowned".freeze, unowned.dup), ::Parfe::TypeChecker::SMT.apply("=owned".freeze, owned.dup)].freeze
      end

      # The condition that the receiver of the call is not an owner of the object, directly or through its owners, so
      # that the call does not change the object when it changes its representation. It is nil when the owners of the
      # object are not known.
      # `time` is the number of the version that the call makes: the type of a value or of a field tells what its
      # object was before the call only when it is older, as the object of an instance variable of `unique T` of the
      # receiver, which the call can change, can be shared or of another representation after the call.
      private def not_owned_by(object, kept, time, making, depth = ::Parfe::TypeChecker::Verifier::DEPTH)


        if depth <= 0
          return nil
        end
        if object == kept.self_term
          # An owner of `self` is not known, but it is not `self`, of its representation, or new
          return kept.inside ? ::Parfe::TypeChecker::SMT.truth : nil
        end
        if unowned?(object, kept, time, making)
          return ::Parfe::TypeChecker::SMT.truth
        end
        owner = owner_of(object, kept, time, making)
        unless owner
          return nil
        end
        above = not_owned_by(owner, kept, time, making, depth - 1)
        above ? ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(kept.receiver, owner)), above].freeze) : nil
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
        when ::Parfe::TypeChecker::SMT::Name
          declared = @values.type_of(object.name)
          ownership = declared ? type_ownership(declared) : nil
          (ownership == :shared || ownership == :frozen) && older?(object, time, making)
        when ::Parfe::TypeChecker::SMT::Apply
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
        if object.is_a?(::Parfe::TypeChecker::SMT::Apply)
          version = @values.version(object.function)
          family = version ? @values.family(version.family) : nil
          holder = object.arguments[0]
          if family && holder && family.name.include?("@".freeze) && type_ownership(family.type) == :own && older?(object, time, making)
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

      # The calls of the measures that call themselves, without the variables of the terms, whose names begin with `?`.
      # Whether the term has such a variable. `read` has it of the terms that are read, whose calls are found.
      private def collect_recursive(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          known = read[subject]
          unless known.nil?
            return known
          end
          bound = false
          subject.arguments.each { |argument| bound = collect_recursive(argument, found, read) || bound }
          if !bound && @recursions.function(subject.function)
            found << subject
          end
          read[subject] = bound
          bound
        when ::Parfe::TypeChecker::SMT::Name
          subject.name.start_with?("?".freeze)
        else
          ::Parfe::TypeChecker::SMT.bound?(subject)
        end
      end

      # The classes of the constants, and what the modules say: which constants are of them, that an object of a class or
      # a module that has a module is of the module, and that a value of a `data` that does not have it, which no class
      # inherits, is not (`Definitions#apart?`). The intervals say the rest about the classes.
      private def class_facts(paths, constants, terms, intervals)

        facts = ::Array.new()
        constants.each do |constant|
          exact =
            case constant
            when "v.nil".freeze then "NilClass".freeze
            when "v.true".freeze then "TrueClass".freeze
            when "v.false".freeze then "FalseClass".freeze
            else "Symbol".freeze
            end
          interval = intervals[exact]
          if interval
            first, _last = interval
            facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("class.of".freeze, [::Parfe::TypeChecker::SMT.named(constant)].freeze), ::Parfe::TypeChecker::SMT.number(first))
          end
        end
        modules = paths.reject { |path| intervals.key?(path.join("::".freeze)) }
        modules.each do |path|
          module_type = ::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze)
          constants.each do |constant|
            fact = instance_of(path, ::Parfe::TypeChecker::SMT.named(constant))
            facts << (@subtyping.subtype?(constant_type(constant), module_type) ? fact : ::Parfe::TypeChecker::SMT.negation(fact))
          end
          paths.dup.freeze.each do |sub|
            if sub != path && ancestor?(sub, path)
              terms.each { |value| facts << ::Parfe::TypeChecker::SMT.implication(instance_of(sub, value), instance_of(path, value)) }
            elsif @definitions.apart?(sub, path)
              terms.each { |value| facts << ::Parfe::TypeChecker::SMT.implication(instance_of(sub, value), ::Parfe::TypeChecker::SMT.negation(instance_of(path, value))) }
            end
          end
        end
        facts.dup
      end

      private def ancestor?(sub, sup)

        ancestor_names(sub).include?(sup)
      end

      # The names of the ancestors of the class, in the order that Ruby looks up the methods in
      private def ancestor_names(path)

        known = @ancestors[path]
        if known
          return (known).freeze
        end
        key = path.dup.freeze
        names = @subtyping.ancestors(::Parfe::TypeChecker::Types::ClassInstance.new(name: key, arguments: [].freeze)).map { |ancestor| ancestor.name }.freeze
        @ancestors[key] = names
        (names).freeze
      end

      private def class?(path)
        definition = @definitions.class_definition(path)
        definition ? definition.kind == :class || definition.kind == :data : false
      end
    end
  end
end
