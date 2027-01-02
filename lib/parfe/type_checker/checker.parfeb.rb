# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # Where the code is: the class whose instance variables it sees, `self`, the namespaces of the names, the type
    # parameters, and the method with its return type and block
    #
    # - `raised` collects the checked exceptions that the code raises, and `rescued` is the exception of the `rescue` clause.
    # - `breaks` collects the values of `break` in the loop or the block, with the states where it leaves, and `nexts`
    #   the values of `next` in the block, which `next_type` checks when the type of the block is known.
    # - In an escaping block or a lambda, `escaping` is `:block` or `:lambda`, and `outer` has the variables outside it.
    # - In a method, `frame` has what its contract needs. `rescues` are the exceptions that the enclosing `rescue`
    #   clauses take, and `loop_invariants` the invariants of the enclosing loop, and `loop_decreasing` the terms of
    #   its `decreases` where the round begins. `keeping` are the objects that the enclosing block keeps, as the method
    #   of its call says, with their states where the round begins.
    # - `cleanup` is what the code leaves the method through, the innermost last: the enclosing `ensure` clauses, which
    #   run then, and the calls whose blocks it is in. `round_cleanup` are the `ensure` clauses inside the enclosing loop
    #   or block, which run where `break` and `next` leave it.
    # - `held` are the variables from before the enclosing loops, blocks, and bodies with `rescue`, where the code runs
    #   again or stops midway: the result of a method that returns `self` of a new object of them is only read there.
    # - `takes` are the instance variables of `unique T` whose objects the enclosing loop or block takes: they are
    #   assigned again where a round ends. `in_use` is the instance variable of `unique T` whose object the call that
    #   is checked changes in place, for its block.
    # - `keeps` is whether the enclosing loop or block calls the block of the method, or is the block of a call that
    #   needs the invariants of the class: they hold where a round of it ends. `during` is what the method of the
    #   call that is checked does while its block runs, for its block.
    # - In a lambda or an escaping block, which has no `frame`, `writer` is the frame of the method that it is written in,
    #   whose calls the calls there are.
    # - `isolated` is whether the code is in the body of `ractor`, whose `self` is the Ractor, and `unending` whether it
    #   is the body itself or a block of a call there, which may not end, and not a lambda or an escaping block there.
    ::Parfe::TypeChecker::Context = ::Data.define(:class_name, :self_type, :scopes, :variables, :method_name, :return_type, :block, :raised, :rescued, :breaks, :nexts, :next_type, :escaping, :outer, :frame, :writer, :rescues, :cleanup, :round_cleanup, :loop_invariants, :loop_decreasing, :keeping, :held, :takes, :in_use, :keeps, :unsettled, :during, :isolated, :unending); class ::Parfe::TypeChecker::Context; def initialize(class_name: nil, self_type:, scopes:, variables:, method_name: nil, return_type: nil, block: nil, raised:, rescued: nil, breaks: nil, nexts: nil, next_type: nil, escaping: nil, outer:, frame: nil, writer: nil, rescues:, cleanup:, round_cleanup: [].freeze, loop_invariants: nil, loop_decreasing: nil, keeping: [].freeze, held: [].freeze, takes: [].freeze, in_use: nil, keeps: false, unsettled: [].freeze, during: nil, isolated: false, unending: false) = super(class_name: class_name.freeze, self_type: self_type, scopes: scopes.freeze, variables: variables.freeze, method_name: method_name, return_type: return_type, block: block, raised: raised, rescued: rescued, breaks: breaks, nexts: nexts, next_type: next_type, escaping: escaping, outer: outer.freeze, frame: frame, writer: writer, rescues: rescues.freeze, cleanup: cleanup.freeze, round_cleanup: round_cleanup.freeze, loop_invariants: loop_invariants.freeze, loop_decreasing: loop_decreasing, keeping: keeping.freeze, held: held.freeze, takes: takes.freeze, in_use: in_use, keeps: keeps, unsettled: unsettled.freeze, during: during, isolated: isolated, unending: unending)































    end

    # The method whose body is checked, with what its contract needs: the state at its entry, the instance variables it
    # can assign, which `initialize` does not declare, the invariants of its class, the constraints that bind it, each
    # with the type of `self` that its formula reads, and the context of the types in its
    # contract. `decreasing` is its `decreases` where it begins, which the calls of the methods that call it decrease.
    ::Parfe::TypeChecker::Frame = ::Data.define(:method, :node, :entry, :footprint, :initializer, :invariants, :subclass_invariants, :constraints, :type_context, :return_type, :decreasing); class ::Parfe::TypeChecker::Frame; def initialize(method:, node:, entry:, footprint:, initializer:, invariants:, subclass_invariants:, constraints:, type_context:, return_type:, decreasing: nil) = super(method: method, node: node, entry: entry, footprint: footprint, initializer: initializer, invariants: invariants.freeze, subclass_invariants: subclass_invariants.freeze, constraints: constraints.freeze, type_context: type_context, return_type: return_type, decreasing: decreasing)












    end

    # `decreases` of a method, with its terms where the method begins and the texts of the values that they read
    ::Parfe::TypeChecker::Decreasing = ::Data.define(:clause, :terms, :labels); class ::Parfe::TypeChecker::Decreasing; def initialize(clause:, terms:, labels:) = super(clause: clause, terms: terms.freeze, labels: labels)




    end

    # What `modifies` lists: the `var` instance variables of `self`, the parameters whose objects change, the instance
    # variables of the parameters (`from.@balance`), and those of the objects in the instance variables
    # (`@cart.@state`)
    ::Parfe::TypeChecker::Footprint = ::Data.define(:fields, :objects, :object_fields, :field_paths, :held, :whole); class ::Parfe::TypeChecker::Footprint; def initialize(fields:, objects:, object_fields:, field_paths:, held:, whole:) = super(fields: fields.freeze, objects: objects.freeze, object_fields: object_fields.freeze, field_paths: field_paths.freeze, held: held.freeze, whole: whole)







    end

    # The states of a call of a method as its callers know them: where it begins, where it returns, with `result` for
    # what it returns, and where it raises each exception
    ::Parfe::TypeChecker::InheritedCall = ::Data.define(:pre, :returned, :raised, :result); class ::Parfe::TypeChecker::InheritedCall; def initialize(pre:, returned:, raised:, result:) = super(pre: pre, returned: returned, raised: raised.freeze, result: result)





    end

    # An instance variable of the objects of a class, with the field of its values
    ::Parfe::TypeChecker::InstanceField = ::Data.define(:name, :variable, :family); class ::Parfe::TypeChecker::InstanceField; def initialize(name:, variable:, family:) = super(name: name, variable: variable, family: family.freeze)
    end

    # A checked exception raised at the location. `locals` is the state where it is raised, when the code between there
    # and a `rescue` clause changes nothing: a clause that takes the exception starts with it.
    ::Parfe::TypeChecker::Raised = ::Data.define(:type, :location, :locals); class ::Parfe::TypeChecker::Raised; def initialize(type:, location:, locals: nil) = super(type: type, location: location, locals: locals)
    end

    # The methods that a piece of code calls: `names` are those called on receivers other than `self`, `self_names` those
    # called on `self`, `apart` those called on local variables, with the variable, `given` the calls on `self` and on
    # constants that are given local variables, neither of which `names` and `self_names` have, and `creations` the
    # objects created by `new`
    ::Parfe::TypeChecker::CalledMethods = ::Data.define(:names, :self_names, :apart, :given, :creations); class ::Parfe::TypeChecker::CalledMethods; def initialize(names:, self_names:, apart:, given:, creations:) = super(names: names.freeze, self_names: self_names.freeze, apart: apart.freeze, given: given.freeze, creations: creations.freeze)






    end

    # The methods of `CalledMethods`, as they are collected
    ::Parfe::TypeChecker::Calls = ::Data.define(:names, :self_names, :apart, :given, :creations); class ::Parfe::TypeChecker::Calls






    end

    # A field that a call of a method can change: of the object that is its argument at `position`, or of any object
    ::Parfe::TypeChecker::ChangedField = ::Data.define(:family, :position); class ::Parfe::TypeChecker::ChangedField; def initialize(family:, position: nil) = super(family: family.freeze, position: position)
    end

    # What a piece of code can change of the objects: `families` are the fields of any object, and `objects` the other
    # fields, each with an object, the only ones that have it changed
    ::Parfe::TypeChecker::Changes = ::Data.define(:families, :objects); class ::Parfe::TypeChecker::Changes; def initialize(families:, objects:) = super(families: families.freeze, objects: objects.freeze)
    end

    # An `ensure` clause that the code leaves through, with the context of its `begin` and the names of the variables
    # from before it, which the clause sees wherever its body is left. `found` collects the errors of the clause where
    # it runs after the code has left.
    ::Parfe::TypeChecker::Cleanup = ::Data.define(:clause, :context, :variables, :found); class ::Parfe::TypeChecker::Cleanup; def initialize(clause:, context:, variables:, found:) = super(clause: clause, context: context, variables: variables.freeze, found: found)
    end

    # An error of an `ensure` clause where it runs after the code has left, with the words of how it has
    ::Parfe::TypeChecker::Left = ::Data.define(:diagnostic, :by); class ::Parfe::TypeChecker::Left; def initialize(diagnostic:, by:) = super(diagnostic: diagnostic, by: by.freeze)
    end

    # A call whose block the code is in, with the context of the call. The code that leaves the block leaves the method
    # of the call, which runs its own `ensure` clauses then: `families` are the fields that it can change, and `keeps`
    # is whether it needs the invariants of the class, as `During` says. `leaving` is what the method says of the state
    # where its block leaves it, and `keeping` the objects that the block keeps there then. `unsettled` are the fields that
    # `During` says the invariants are not known of.
    ::Parfe::TypeChecker::Running = ::Data.define(:context, :families, :keeps, :leaving, :keeping, :unsettled); class ::Parfe::TypeChecker::Running; def initialize(context:, families:, keeps:, leaving: nil, keeping: [].freeze, unsettled: [].freeze) = super(context: context, families: families.freeze, keeps: keeps, leaving: leaving, keeping: keeping.freeze, unsettled: unsettled.freeze)







    end

    # A method found for a call, with the type arguments of its class
    ::Parfe::TypeChecker::Found = ::Data.define(:method, :mapping); class ::Parfe::TypeChecker::Found; def initialize(method:, mapping:) = super(method: method, mapping: mapping.freeze)
    end

    # What `when x` of a `case` says of the value of its subject: `fact` holds where the clause is taken, and its
    # negation where it is not, if `exact`
    ::Parfe::TypeChecker::WhenTest = ::Data.define(:fact, :exact); class ::Parfe::TypeChecker::WhenTest
    end

    # The type of a call, the variables after it, the types inferred for the type parameters, the overload that the
    # arguments chose, and the values of the arguments that the checker knows. `block` is the block that the method
    # calls, as it is written at the call or for `&:name`, and `broken` whether a `break` in it leaves the method.
    # `entry` is the state where the method begins: after the arguments, and before the block, which the method calls.
    # `changes` is whether the block can change an object that is there while the method runs.
    #
    # `type_arguments` has the types inferred for the type parameters of the method, by their names.
    ::Parfe::TypeChecker::Called = ::Data.define(:type, :locals, :inferred, :overload, :values, :argument_types, :block, :broken, :entry, :changes, :type_arguments); class ::Parfe::TypeChecker::Called; def initialize(type:, locals:, inferred:, overload:, values:, argument_types: {}.freeze, block: nil, broken: false, entry:, changes: false, type_arguments: {}.freeze) = super(type: type, locals: locals, inferred: inferred.freeze, overload: overload, values: values.freeze, argument_types: argument_types.freeze, block: block, broken: broken, entry: entry, changes: changes, type_arguments: type_arguments.freeze)












    end

    # What the method of a call does while its block runs: `families` are the fields that it can change before it
    # calls the block, and `keeps` is whether the invariants of the class hold before the call, so that they hold
    # where the block begins and where a round of it ends, where the method goes on. `receiver` is the receiver of the
    # call, and `kept` the objects that the block does not change, as the method, `callee`, says. `given` are the
    # values that the block is given, `Given`s by the indexes of its parameters, where they are known. `single` is whether
    # the call runs one method, and not one of those of a union, whose `blocks` are those of all of them, and `leaving`
    # what the method says of its block that leaves it. `given_from` are the instance variables of `self` and the parameters
    # that the objects of the representation which the block is given are of, or nil where the code does not say.
    # `unsettled` are the fields of the objects that `self` owns which the call itself changes, as `@bag.add(x) { … }`
    # does: the block runs in the middle of the change, so the invariants that read them are not known in it.
    ::Parfe::TypeChecker::During = ::Data.define(:families, :keeps, :receiver, :kept, :callee, :given, :single, :blocks, :leaving, :given_from, :unsettled); class ::Parfe::TypeChecker::During; def initialize(families:, keeps:, receiver: nil, kept: [].freeze, callee: nil, given: {}.freeze, single: false, blocks: [].freeze, leaving: nil, given_from: nil, unsettled: [].freeze) = super(families: families.freeze, keeps: keeps, receiver: receiver, kept: kept.freeze, callee: callee.freeze, given: given.freeze, single: single, blocks: blocks.freeze, leaving: leaving, given_from: given_from.freeze, unsettled: unsettled.freeze)












    end

    # A call of a method with `blk leaves ensures φ`: the names of its contract, with the state where the method begins,
    # `entry`, and the objects that the block keeps, `kept`. `known` is whether the call runs the method, and not one
    # that overrides it, so that φ holds where the block leaves it.
    ::Parfe::TypeChecker::Leaving = ::Data.define(:method, :receiver, :parameters, :entry, :kept, :known); class ::Parfe::TypeChecker::Leaving; def initialize(method:, receiver:, parameters:, entry:, kept:, known:) = super(method: method, receiver: receiver, parameters: parameters.freeze, entry: entry, kept: kept.freeze, known: known)







    end

    # A value that a block is given, as `blk takes elements` says: `term`, of which `fact` holds, or nil, as that the
    # index of an element is within the sequence. `member` is whether it is a member of the tuple that is the one
    # parameter of the block, as the key or the value of `Hash#each`, which a block with as many parameters takes.
    ::Parfe::TypeChecker::Given = ::Data.define(:term, :fact, :member); class ::Parfe::TypeChecker::Given; def initialize(term:, fact: nil, member: false) = super(term: term, fact: fact, member: member)
    end

    # An object that a block keeps, with the words for it in an error, and the method that says it. `pairs` are the
    # fields and the states that it keeps, of the objects, with their values where a round of the block begins.
    ::Parfe::TypeChecker::Keeping = ::Data.define(:bound, :label, :method_name, :pairs, :hint); class ::Parfe::TypeChecker::Keeping; def initialize(bound:, label:, method_name: nil, pairs: [].freeze, hint: "".freeze) = super(bound: bound, label: label.freeze, method_name: method_name, pairs: pairs.freeze, hint: hint.freeze)






    end

    # How a call reads the types of the method that it calls. `renaming` gives the type parameters of the method new
    # variables, with the type arguments of the receiver, and `kept` is the same with those that take what the method
    # keeps, of a method that changes its receiver, `changing`: `keeper` is the receiver with them. `seen` are the type
    # arguments of the receiver as the call sees them. `foreign` is whether the receiver is another object than `self`,
    # and `freezing` whether the method freezes what its parameters of `frozen T` take.
    ::Parfe::TypeChecker::CallTypes = ::Data.define(:receiver_type, :keeper, :renaming, :kept, :seen, :foreign, :changing, :freezing); class ::Parfe::TypeChecker::CallTypes; def initialize(receiver_type:, keeper:, renaming:, kept:, seen:, foreign:, changing:, freezing:) = super(receiver_type: receiver_type, keeper: keeper, renaming: renaming.freeze, kept: kept.freeze, seen: seen.freeze, foreign: foreign, changing: changing, freezing: freezing)









    end

    # A part of the program that is checked on its own: the body of a method, a lemma with its proof, or a measure,
    # which `node` is, with the context of the body of the class or of the file where it is written. `group` is the
    # names of the lemmas that call each other with a lemma in their proofs, in the order they are declared, or nil.
    # Its check reads them, the declarations, which are the definitions without the bodies and the proofs, and its own
    # code, and nothing that the check of another task finds, so the tasks are checked in any order, each by a checker
    # of its own, and what is found of one is the same whatever the other bodies and proofs are.
    # `declared`, `reported`, and `trusted` are the numbers of the errors of the definitions, of the errors of the
    # checker, and of the methods that the proofs trust, which the code before the task in the files has: those of the
    # task are after them.
    ::Parfe::TypeChecker::Task = ::Data.define(:node, :context, :group, :declared, :reported, :trusted); class ::Parfe::TypeChecker::Task; def initialize(node:, context:, group: nil, declared:, reported:, trusted:) = super(node: node, context: context, group: group.freeze, declared: declared, reported: reported, trusted: trusted)







      # The bytes of the code, which tell the tasks that take long
      def size
        location = node.location
        location.end_pos - location.start_pos
      end
    end

    # What a checker has found: the errors of the definitions and its own, the methods of `extern` that the code calls,
    # the error of the first proof that Z3 did not run for, the calls of the methods of the program in the bodies that
    # it has checked, a `MethodCalls::Calls`, with the errors that are reported of the methods that call each other,
    # the locations of the loops with `decreases trusted`, and those of the calls of the lambdas and the escaping blocks,
    # `functions`, whose ends are not proved, and the changes of the `untracked` instance variables
    ::Parfe::TypeChecker::Outcome = ::Data.define(:declared, :reported, :trusted, :unavailable, :calls, :loops, :functions, :changes); class ::Parfe::TypeChecker::Outcome; def initialize(declared:, reported:, trusted:, unavailable: nil, calls:, loops: [].freeze, functions: [].freeze, changes: [].freeze) = super(declared: declared.freeze, reported: reported.freeze, trusted: trusted.freeze, unavailable: unavailable, calls: calls, loops: loops.freeze, functions: functions.freeze, changes: changes.freeze)









    end

    # Checks the code of the files: the method bodies, and the statements in class bodies and at the top level
    class Checker
      # How deep the walks of the syntax trees go
      DEPTH = 10_000

      # How many times a call knows a postcondition with `∀`, of the values that it has
      UNIVERSAL_LIMIT = 64






























      # The calls in class bodies that declare members, which the definitions have read
      DECLARING_CALLS = [:attr_reader, :attr_writer, :attr_accessor, :private_constant].freeze

      # What an error of an `ensure` clause says after its message, before how the code has left
      CLEANUP_MARK = ", where the `ensure` clause runs after ".freeze

      def initialize(definitions, solver)
        @definitions = definitions
        # The subtyping with the type parameters where the checked code is
        @subtyping = ::Parfe::TypeChecker::Subtyping.new(definitions)
        @diagnostics = ::Parfe::Shared::Log.new()
        @counter = ::Parfe::Shared::Counter.new()
        @values = ::Parfe::TypeChecker::Values.new()
        # The contracts are read without the type parameters of the code
        @verifier = ::Parfe::TypeChecker::Verifier.new(definitions, ::Parfe::TypeChecker::Subtyping.new(definitions), @values, @diagnostics, solver)
        # The fields of the objects that the objects of each class own, which a call that changes the object can change
        @represented = ::Parfe::Shared::Table.new()
        # Whether each `initialize`, by the key of its node (`AST.key`), can give `self` to another object
        @giving = ::Parfe::Shared::Table.new()
        # The classes that are related to each class by inheritance, and the fields that the calls of the methods of each
        # name can change, which are computed once
        @related = definitions.memos.related
        # The classes whose instance variables an object of each class, module, or interface can have
        @field_classes = definitions.memos.field_classes
        # The invariants of the classes that inherit each class
        @subclass_invariants = ::Parfe::Shared::Table.new()
        # The `untracked` instance variables that the objects of each class can have, whether a call of each name can run
        # a method of the program, and the classes whose objects are in an `untracked` instance variable
        @untracked = ::Parfe::Shared::Table.new()
        @running = ::Parfe::Shared::Table.new()
        @enclosed = ::Parfe::Shared::Table.new()
        # What `==` of the objects of each class compares, by the path of the class
        @equalities = ::Parfe::Shared::Table.new()
        # The instance variable of `own T` that the objects of each class can have, in the words of an error
        @copied = ::Parfe::Shared::Table.new()
        @called = ::Parfe::Shared::Table.new()
        @self_called = ::Parfe::Shared::Table.new()
        # The methods of `extern` that the bodies of the methods call, by the keys of their declarations (`AST.key`)
        @trusted = ::Parfe::Shared::Table.new()
        # The locations of the loops with `decreases trusted`
        @trusted_loops = ::Parfe::Shared::Log.new()
        # The locations of the calls of the lambdas and the escaping blocks, which are taken to end
        @trusted_functions = ::Parfe::Shared::Log.new()
        # The changes of the `untracked` instance variables, which `parfe review` lists
        @untracked_changes = ::Parfe::Shared::Log.new()
        # The calls that `calls` of a method of `extern` says, of the methods of the program or too deep to know
        @called_back = ::Parfe::Shared::Counter.new()
        # The method bodies, the lemmas, and the measures of the files that are read, which are not checked with them
        @tasks = ::Parfe::Shared::Log.new()
        # The calls of the methods of the program in the bodies of the methods, and the methods that each call can run,
        # by the method that the call reads, its singleton, and the class of the receiver
        @method_calls = ::Parfe::TypeChecker::MethodCalls.new()
        @dispatched = definitions.memos.dispatched
        # The lemmas that call each other in their proofs, which are read where the files are
        @lemma_calls = ::Parfe::TypeChecker::LemmaCalls.new(definitions)
      end

      # What is found so far. The methods of `extern` that the bodies of the methods call are in the order of the
      # calls: no proof reads their bodies, so the proofs of the specifications take their types and their contracts as
      # they are declared.
      def outcome
        ::Parfe::TypeChecker::Outcome.new(
          declared: @definitions.diagnostics.to_a, reported: @diagnostics.to_a, trusted: @trusted.values, unavailable: @verifier.unavailable,
          calls: @method_calls.calls, loops: @trusted_loops.to_a, functions: @trusted_functions.to_a,
          changes: @untracked_changes.to_a
        )
      end

      # The method bodies, the lemmas, and the measures of the files that are read, in their order, which
      # `check_program` does not check: the check of a task changes nothing of it
      def tasks
        (@tasks.to_a).freeze
      end

      def check_program(program)

        body(program.statements, ::Parfe::TypeChecker::Locals.empty(@values), body_context(nil, class_type(:Object), @definitions.top_scopes, [].freeze))
      end

      # Checks the task, with the definitions of the declarations only: the body of the method and the proof of the
      # lemma are those of the task
      def check_task(task)

        node = task.node
        context = task.context
        case node
        when ::Parfe::AST::DefNode
          method_body(node, context)
        when ::Parfe::AST::MeasureNode
          measure_definition = @definitions.resolve_measure(node.name, context.scopes)
          if measure_definition
            @verifier.check_measure(measure_definition)
          end
        when ::Parfe::AST::LemmaNode
          lemma_definition = @definitions.resolve_lemma(node.name, context.scopes)
          if lemma_definition
            @verifier.check_lemma(lemma_definition.with(node: node), context.scopes, task.group)
          end
        end
      end

      # The task of the statement, which is checked after the files are read
      private def add_task(statement, context, group); group.freeze
        @tasks << ::Parfe::TypeChecker::Task.new(
          node: statement, context: context, group: group, declared: @definitions.diagnostics.size, reported: @diagnostics.size,
          trusted: @trusted.size
        )
      end

      # Whether the `def` is the one that the class has its method from, and not one that another `def` replaces
      private def defining?(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        unless definition
          return false
        end
        found = node.singleton ? definition.singleton_methods[node.name] : definition.methods[node.name]
        found ? found.node.equal?(node) : false
      end

      # Reads the contracts of the methods without bodies, of `extern`, of an interface, and `abstract`, which reports
      # their errors once: no body reads them, and a call reads a formula with an error as one that says nothing
      def check_declared_contracts

        @definitions.class_definitions.freeze.each do |definition|
          (definition.methods.values + definition.singleton_methods.values).freeze.each do |method|
            if method.owner == definition.name
              method.overloads.each_index do |index|
                overload = method.overload(index)
                check_divergence(overload)
                check_raised_classes(overload)
                check_calls_clauses(overload)
                check_declared_contract(definition, overload)
              end
            end
          end
        end
      end

      # A model of a map is of the entries of a `Hash` whose keys are compared by identity, which the contracts of
      # `Hash` say, and a model of a set of the members of such a `Set`
      def check_hashed_models
        @definitions.class_definitions.freeze.each do |definition|
          definition.models.each_value do |declared_model|
            name = declared_model.variable
            variable = name ? definition.instance_variables[name] : nil
            hash = variable ? variable.type : nil
            model_type = declared_model.type
            mapped = hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && hash.name == [:Hash].freeze && model_type && @verifier.map_types(model_type)
            setted = hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && hash.name == [:Set].freeze && model_type && @verifier.set_members(model_type)
            ordered = hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && hash.name == [:Hash].freeze && declared_model.member == :keys
            keys = hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (mapped || setted || ordered) ? hash.arguments[0] : nil
            values = ordered && hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? hash.arguments[1] : nil
            if values && can_be_nil?(values)
              error("the keys of `#{name}` are not known for the model `#{declared_model.name}`: a value of `#{values}` can be nil", declared_model.location)
            end
            if keys && !hashed_by_identity?(keys) && !(mapped && ::Parfe::TypeChecker::Types.content_key(keys))
              what = mapped ? "entries".freeze : ordered ? "keys".freeze : "members".freeze
              error("the #{what} of `#{name}` are not known for the model `#{declared_model.name}`: #{setted ? "a set".freeze : "a hash".freeze} finds #{setted ? "members".freeze : "keys".freeze} of `#{keys}` by `eql?` and `hash`, which do not compare them by identity", declared_model.location)
            end
          end
        end
      end

      private def check_declared_contract(definition, method)

        node = method.node
        types = method.type_context
        unless node && types && node.body.nil? && !node.contract.empty?
          return
        end
        method_type = method.overloads.fetch(0)
        @subtyping.scope(definition.type_parameters, method_type.type_parameters)
        self_type = method.singleton ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: method.owner, arguments: [].freeze) : definition.self_type
        pre = ::Parfe::TypeChecker::Locals.empty(@values)
        parameters = node.parameters
        block = parameters ? parameters.block : nil
        entry = ::Parfe::TypeChecker::SpecScope.new(
          variables: parameter_bounds(method, nil, pre, {}.freeze), receiver: ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh("self".freeze, self_type), type: self_type),
          state: pre, post: nil, result: nil, type_context: types, narrowed: {}.freeze,
          # The contract calls the block of the method in the postconditions of a method of `extern` only
          blocks: block ? { block.name => ::Parfe::TypeChecker::BlockFunction.new() }.freeze : nil
        )
        return_type = method_type.return_type
        result_bound = ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh("result".freeze, return_type), type: @subtyping.bounded(return_type))
        universals = ::Hash.new()
        universal_variables(node, types, entry.variables.keys).each do |name, local|
          universals[name] = ::Parfe::TypeChecker::Bound.new(term: local.value, type: @subtyping.bounded(local.current))
        end
        universals.freeze
        node.contract.each do |clause|
          case clause
          when ::Parfe::AST::RequiresNode
            @verifier.check_declared_formula(clause.formula, entry)
          when ::Parfe::AST::EnsuresNode
            exit = entry.with(post: pre, result: result_bound, blocks: block_functions(method, nil, false, pre, nil) || entry.blocks)
            @verifier.check_declared_formula(clause.formula, exit.with(variables: exit.variables.merge(universals)))
          when ::Parfe::AST::RaisesNode
            formula = clause.formula
            if formula
              @verifier.check_declared_formula(formula, entry.with(post: pre))
            end
            condition = clause.condition
            if condition
              @verifier.check_declared_formula(condition, entry)
            end
          when ::Parfe::AST::ModifiesNode
            clause.targets.each { |target| check_state_target(target, definition, method) }
          when ::Parfe::AST::DecreasesNode
            # What the calls of a body make smaller
            error("`#{node.name}` has no body, and has no `decreases`", clause.location)
          when ::Parfe::AST::CallsNode
            clause_type = clause.type
            target = clause.target
            if clause_type
              @definitions.resolve(clause_type, types)
            elsif target && !block_values(method, target)
              @verifier.check_callback_target(target, entry)
            end
          when ::Parfe::AST::TakesNode
            clause.targets.each do |target|
              unless unsaid?(target)
                @verifier.check_callback_target(target, entry)
              end
            end
          when ::Parfe::AST::LeavesNode
            @verifier.check_declared_formula(clause.formula, entry.with(post: pre))
          end
        end
        check_changed_state(node, method)
      end

      # A name in the `modifies` of a method of `extern` is a parameter or a model of its class
      private def check_state_target(target, definition, method)
        node = method.node
        if node && target.is_a?(::Parfe::AST::Spec::Variable) && extern_method?(method) && !parameter_names(node).include?(target.name) && !definition.models.key?(target.name)
          error("`#{target.name}` is not a parameter, or a model of `#{definition.name.join("::".freeze)}`", target.location)
        end
      end

      # The variables of `∀` of the postconditions of a method, `ensures ∀ u :: Entry. φ`: each is a value of its type
      # that was there where the method begins, as a parameter is, and that the body does not know, of which the
      # postcondition is proved, so it holds of every such value of the type. The formulas of the body name it, as an
      # `assert` that uses a lemma of it. The values of the type do not change, and a caller knows the postcondition of
      # the values that it has before the call.
      private def universal_variables(node, types, parameters)

        variables = ::Hash.new()
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::EnsuresNode)
            if !clause.variables.empty? && (node.modifier == :overridable || node.modifier == :abstract || node.modifier == :override)
              error("`#{node.name}` is `#{node.modifier}`, and `∀` of a postcondition is of a method that no class overrides", clause.location)
            elsif !clause.variables.empty? && node.body.nil?
              error("`∀` of a postcondition is of a method with a body, which proves it".freeze, clause.location)
            end
            clause.variables.each do |variable|
              written = variable.type
              declared = written ? @definitions.resolve(written, types) : nil
              existing = variables[variable.name]
              if written.nil? || declared.nil? || declared.is_a?(::Parfe::TypeChecker::Types::Invalid)
                next
              elsif parameters.include?(variable.name)
                error("`#{variable.name}` is a parameter of `#{node.name}`", variable.location)
                next
              elsif existing
                if existing.declared != declared
                  error("`#{variable.name}` is `#{existing.declared}` in another postcondition of `#{node.name}`", variable.location)
                end
                next
              end
              if declared.is_a?(::Parfe::TypeChecker::Types::Refinement)
                error("a call knows the postcondition of the values of the type that it has: write the condition of `#{variable.name}` on the left of `⇒`", written.location)
              elsif !@verifier.changeless?(declared, [].freeze, ::Parfe::TypeChecker::Checker::DEPTH)
                error(
                  "`#{variable.name}` is `#{declared}`, whose objects can change: a variable of `∀` of a postcondition is of the values that do not change, as those of a `data` whose fields are such values",
                  written.location
                )
              end
              value = @verifier.fresh(variable.name.to_s, declared)
              # The value is one that was there where the method begins
              @values.declare_entry(value.name)
              variables[variable.name] = ::Parfe::TypeChecker::Local.new(kind: :let, declared: declared, current: declared, noescape: false, value: value)
            end
          end
        end
        (variables.dup.freeze).freeze
      end

      # The values that a call has, of which it knows a postcondition with `∀`: the object and the arguments of the
      # call, as its scope has them, and the variables and `self` of the code of the call. They were there before the
      # call, as the value that the method proves the postcondition of is: its result is not one of them, as the
      # method knows the objects that it creates from that value.
      private def universal_candidates(scope, caller)
        candidates = ::Array.new()
        terms = ::Array.new()
        all = ::Array.new()
        all.concat(scope.variables.values)
        all.concat(variable_bounds(caller).values)
        receiver = scope.receiver
        caller_receiver = receiver_bound(caller)
        if receiver
          all << receiver
        end
        if caller_receiver
          all << caller_receiver
        end
        all.each do |bound|
          text = bound.term.to_s.freeze
          unless terms.include?(text)
            terms << text
            candidates << bound
          end
        end
        candidates
      end

      # The scopes of a call where it knows a postcondition of its method: the scope of the call, and for a
      # postcondition with `∀` one for each of the values of the types of its variables that the call has
      private def universal_scopes(clause, scope, caller)
        scopes = [scope].freeze
        if clause.variables.empty?
          return (scopes).freeze
        end
        candidates = universal_candidates(scope, caller).freeze
        clause.variables.each do |variable|
          written = variable.type
          declared = written ? @definitions.resolve(written, scope.type_context) : nil
          extended = ::Array.new()
          scopes.each do |inner|
            candidates.each do |candidate|
              if declared && extended.size < ::Parfe::TypeChecker::Checker::UNIVERSAL_LIMIT && @verifier.changeless?(declared, [].freeze, ::Parfe::TypeChecker::Checker::DEPTH) && @subtyping.subtype?(candidate.type, declared)
                extended << inner.with(variables: inner.variables.merge({ variable.name => candidate }.freeze))
              end
            end
          end
          scopes = extended.dup.freeze
        end
        (scopes).freeze
      end

      # What a call knows by a postcondition of its method, in the scope of the call
      private def known_postcondition(clause, scope, caller)

        known = ::Array.new()
        universal_scopes(clause, scope, caller).each do |inner|
          term = translate(clause.formula, inner, ::Parfe::Shared::Table.new(), false)
          if term
            known << term
          end
        end
        known
      end

      # A method of `extern` whose contract says what the state of `self` is after it says that it changes it: the callers
      # of one without `modifies` know the state as it was, against its contract
      private def check_changed_state(node, method)
        unless extern_method?(method) && !method.singleton && method.name != :initialize
          return
        end
        names = parameter_names(node).freeze
        if modifies_targets(node).any? { |target| target.is_a?(::Parfe::AST::Spec::InstanceVariable) || state_target?(target, method, names) }
          return
        end
        node.contract.each do |clause|
          formula =
            case clause
            when ::Parfe::AST::EnsuresNode then clause.formula
            when ::Parfe::AST::RaisesNode then clause.formula
            end
          read = formula ? changed_state(formula, names) : nil
          if read
            error("`#{text_of(read)}` is the state after `#{node.name}`, which has no `modifies` of `self` or of a model", read.location)
            return
          end
        end
      end

      # The first `x′` in the formula that is of the state of `self`
      private def changed_state(value, parameters, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return nil
        end
        case value
        when ::Parfe::AST::Spec::Post
          of_self?(value.subject, parameters) ? value : nil
        when ::Parfe::Location
          nil
        when ::Array
          found = nil
          value.dup.freeze.each { |element| found ||= changed_state(element, parameters, depth - 1) }
          found
        when ::Data
          found = nil
          value.to_h.values.freeze.each { |field| found ||= changed_state(field, parameters, depth - 1) }
          found
        end
      end

      # Whether the term is of `self`, as a model or an observer of its class, and not of a parameter or the result
      private def of_self?(term, parameters)

        case term
        when ::Parfe::AST::Spec::Self
          true
        when ::Parfe::AST::Spec::Variable
          !parameters.include?(term.name)
        when ::Parfe::AST::Spec::Call
          receiver = term.receiver
          receiver ? of_self?(receiver, parameters) : true
        else
          false
        end
      end

      # `calls` says what a method of `extern` calls, whose body is not read
      private def check_calls_clauses(method)
        node = method.node
        unless node && !(extern_method?(method) && node.body.nil?)
          return
        end
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::CallsNode)
            error("`calls` is written of the methods of `extern`, whose bodies are not read".freeze, clause.location)
          end
        end
      end

      # The context of the code in a file or a class body, outside methods
      private def body_context(class_name, self_type, scopes, variables); class_name.freeze; scopes.freeze; variables.freeze
        ::Parfe::TypeChecker::Context.new(
          class_name: class_name, self_type: self_type, scopes: scopes, variables: variables, method_name: nil, return_type: nil,
          block: nil, raised: ::Parfe::Shared::Log.new(), rescued: nil, breaks: nil, nexts: nil, next_type: nil, escaping: nil, outer: [].freeze, frame: nil,
          rescues: [].freeze, cleanup: [].freeze, loop_invariants: nil
        )
      end

      # An error is reported once, also where the code is checked for each member of a union
      private def error(message, location); message.freeze
        diagnostic = ::Parfe::Diagnostic.new(message: message, location: location)
        unless @diagnostics.include?(diagnostic)
          @diagnostics << diagnostic
        end
      end

      private def class_type(name)
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: [name].freeze, arguments: [].freeze)
      end

      private def nil_type
        ::Parfe::TypeChecker::Types::Nil.new()
      end

      private def unknown_type
        ::Parfe::TypeChecker::Types::Unknown.new()
      end

      # The type of an expression with an error
      private def invalid
        ::Parfe::TypeChecker::Types::Invalid.new()
      end

      private def subtype?(sub, sup)
        @subtyping.subtype?(sub, sup)
      end

      # --- Declarations

      # The statements of a file or a class body, where `import` adds names for the statements after it
      private def body(statements, locals, context)


        current_context = context
        current_locals = locals
        statements.body.each do |statement|
          # A class and a method in the statements before this one have set the type parameters of their own
          scope(context, [].freeze)
          case statement
          when ::Parfe::AST::ImportNode
            current_context = current_context.with(scopes: @definitions.with_import(statement, current_context.scopes))
          when ::Parfe::AST::ClassNode
            check_header(statement.name, statement.type_parameters, statement.superclass, current_context)
            check_unchecked_mark(statement, current_context)
            check_variance(statement, current_context)
            check_initializer(statement, current_context)
            class_body(statement.name, statement.body, current_context)
          when ::Parfe::AST::ModuleNode, ::Parfe::AST::InterfaceNode
            check_header(statement.name, statement.type_parameters, nil, current_context)
            check_variance(statement, current_context)
            class_body(statement.name, statement.body, current_context)
          when ::Parfe::AST::DataNode
            # The fields are read with the type parameters of the data
            check_header(statement.name, statement.type_parameters, nil, current_context)
            check_variance(statement, current_context)
            parameters = statement.type_parameters.map { |parameter| parameter.name }
            statement.fields.each { |field| check_refinements(field.type, current_context, parameters, true, true) }
            check_field_defaults(statement.name, current_context)
            class_body(statement.name, statement.body, current_context)
          when ::Parfe::AST::ModelDataNode
            check_header(statement.name, statement.type_parameters, nil, current_context)
            check_variance(statement, current_context)
            parameters = statement.type_parameters.map { |parameter| parameter.name }
            statement.fields.each { |field| check_refinements(field.type, current_context, parameters, true, true) }
          when ::Parfe::AST::DefNode
            if current_context.class_name
              check_signature(statement, current_context)
              check_override(statement, current_context)
              check_formula_method(statement, current_context)
              if statement.body && defining?(statement, current_context)
                add_task(statement, current_context, nil)
              end
            else
              # Ruby makes it a private method of `Object`, which takes the place of a method of `Kernel` for every
              # object, and no class declares
              error("#{misplaced(statement)}, not at the top of a file", statement.location)
            end
          when ::Parfe::AST::ImplementsNode
            check_implements(statement, current_context)
          when ::Parfe::AST::InvariantNode
            check_invariant_formula(statement, current_context)
          when ::Parfe::AST::ConstraintNode
            check_constraint_formula(statement, current_context)
            check_untracked_reads(statement.formula, "a constraint".freeze, current_context)
          when ::Parfe::AST::InstanceVariableDeclarationNode
            check_refinements(statement.type, current_context, [].freeze, true, true, statement.kind == :var)
            check_inherited_variable(statement, current_context)
            check_nil_refinement(statement, current_context)
            check_untracked_variable(statement, current_context)
          when ::Parfe::AST::TypeAliasNode
            # The definitions read the type of an alias where it is used
            check_refinements(statement.type, current_context, statement.type_parameters.map { |parameter| parameter.name }, false, true)
          when ::Parfe::AST::MixNode
            check_declared(statement.type, type_context(current_context), true, true)
            check_mixin(statement, current_context)
          when ::Parfe::AST::ConstantDeclarationNode
            check_declared(statement.type, type_context(current_context), true, true)
          when ::Parfe::AST::SelfTypeNode
            class_name = current_context.class_name
            opened = class_name ? @definitions.class_definition(class_name) : nil
            if opened && opened.kind == :module
              check_declared(statement.type, type_context(current_context), true, true)
            else
              error("#{misplaced(statement)}#{class_name ? "".freeze : ", not at the top of a file".freeze}", statement.location)
            end
          when ::Parfe::AST::ExternNode, ::Parfe::AST::ModelNode, ::Parfe::AST::ModelValueNode
            nil
          when ::Parfe::AST::MeasureNode
            measure_definition = @definitions.resolve_measure(statement.name, current_context.scopes)
            if measure_definition && measure_definition.node.equal?(statement)
              add_task(statement, current_context, nil)
            end
          when ::Parfe::AST::LemmaNode
            # A lemma of a specification is checked where the implementation proves it
            lemma_definition = @definitions.resolve_lemma(statement.name, current_context.scopes)
            if lemma_definition && lemma_definition.node.equal?(statement)
              group = @lemma_calls.group(lemma_definition)
              add_task(statement, current_context, group ? group.map { |member| member.name } : nil)
            end
          when ::Parfe::AST::CallNode
            if statement.receiver.nil? && ::Parfe::TypeChecker::Checker::DECLARING_CALLS.include?(statement.name)
              check_attributes(statement, current_context)
              check_writers(statement, current_context)
            else
              current_locals = synthesize(statement, current_locals, current_context).locals
            end
          else
            current_locals = synthesize(statement, current_locals, current_context).locals
          end
        end
      end

      # The type parameters where the code is checked from here on: those of the class of the context, and those of a
      # method
      private def scope(context, parameters)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        class_parameters = definition ? definition.type_parameters : ([].freeze)
        @subtyping.scope(class_parameters, parameters)
      end

      # Reports the errors of the formulas of the refinements in a declared type, and of its type arguments
      private def check_refinements(node, context, parameters, defined = true, kept = false, handing = false)

        resolved = check_declared(node, ::Parfe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: context.variables + parameters), defined, kept, handing)
        deep_refinements(resolved).each { |refinement| @verifier.check_refinement(refinement) }
      end

      # A type in a declaration, whose type arguments are subtypes of the upper bounds of the type parameters. The
      # definitions have reported the errors of the type that they read, which is `defined`. `kept` is of the type of
      # what keeps its objects, as an instance variable, which is not `fresh T`, and `handing` of a `var` instance
      # variable, which can be `unique T`.
      private def check_declared(node, type_context, defined = true, kept = false, handing = false)
        count = @definitions.diagnostics.size
        resolved = @definitions.resolve(node, type_context)
        if defined
          @definitions.diagnostics.truncate(count)
        end
        check_type_arguments(resolved, node.location)
        check_new_types(resolved, node.location, !kept, handing)
        resolved
      end

      # The type of the syntax in the code
      private def resolve(node, context)
        resolved = @definitions.code_type(@definitions.resolve(node, type_context(context)), node.location)
        check_type_arguments(resolved, node.location)
        check_new_types(resolved, node.location, true)
        resolved
      end

      # `fresh T` is the type of a new object where it is given: a parameter, a result, and the value of an annotation,
      # which `given` is. What keeps its objects has no new one, as what is read from it twice is the same object: an
      # instance variable, a constant, a field of a `data`, and the elements of a type argument, a tuple, or a record.
      # `unique T` is the same, and it is also the type of a `var` instance variable, `handing`, which hands its
      # object over: what its object owns goes with it, so its type arguments have no `own`, whose objects the
      # variables of the methods can have.
      private def check_new_types(subject, location, given, handing = false)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments
          held = handing && subject.ownership == :unique
          if sole?(subject.ownership) && !given && !held
            places = subject.ownership == :unique ? ", of the value of an annotation, or of a `var` instance variable".freeze : ", or of the value of an annotation".freeze
            error("`#{subject}` is the type of a parameter, of a result#{places} only", location)
          end
          if held && represented?(subject)
            error("an instance variable of `unique T` has no `own` in its type arguments: `#{subject}`", location)
          end
          arguments.each { |argument| check_new_types(argument, location, false) }
        when ::Parfe::TypeChecker::Types::Interface
          subject.arguments.each { |argument| check_new_types(argument, location, false) }
        when ::Parfe::TypeChecker::Types::Alias
          subject.arguments.each { |argument| check_new_types(argument, location, false) }
        when ::Parfe::TypeChecker::Types::Union
          subject.types.each { |member| check_new_types(member, location, given, handing) }
        when ::Parfe::TypeChecker::Types::Tuple
          subject.types.each { |member| check_new_types(member, location, false) }
        when ::Parfe::TypeChecker::Types::Record
          subject.fields.each { |field| check_new_types(field.type, location, false) }
        when ::Parfe::TypeChecker::Types::Refinement
          check_new_types(subject.base, location, given, handing)
        when ::Parfe::TypeChecker::Types::Function
          # Each call gives and returns its objects
          subject.parameters.each { |parameter| check_new_types(parameter, location, true) }
          check_new_types(subject.return_type, location, true)
        end
      end

      # The type arguments of the classes in the type are subtypes of the upper bounds of the type parameters, which
      # the code of the classes relies on. The bounds can refer to the type parameters.
      private def check_type_arguments(subject, location)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance
          check_type_bounds(subject.name, subject.arguments, location)
          subject.arguments.each { |argument| check_type_arguments(argument, location) }
        when ::Parfe::TypeChecker::Types::Interface
          check_type_bounds(subject.name, subject.arguments, location)
          subject.arguments.each { |argument| check_type_arguments(argument, location) }
        when ::Parfe::TypeChecker::Types::Alias
          subject.arguments.each { |argument| check_type_arguments(argument, location) }
        when ::Parfe::TypeChecker::Types::Union
          subject.types.each { |member| check_type_arguments(member, location) }
        when ::Parfe::TypeChecker::Types::Tuple
          subject.types.each { |member| check_type_arguments(member, location) }
        when ::Parfe::TypeChecker::Types::Record
          subject.fields.each { |field| check_type_arguments(field.type, location) }
        when ::Parfe::TypeChecker::Types::Refinement
          check_type_arguments(subject.base, location)
        when ::Parfe::TypeChecker::Types::Function
          subject.parameters.each { |parameter| check_type_arguments(parameter, location) }
          binding = subject.self_type
          if binding
            check_type_arguments(binding, location)
          end
          check_type_arguments(subject.return_type, location)
          subject.raises.each { |exception| check_type_arguments(exception, location) }
        end
      end

      # The type arguments of the class are subtypes of the upper bounds of its type parameters
      private def check_type_bounds(name, arguments, location); name.freeze; arguments.freeze
        definition = @definitions.class_definition(name)
        unless definition
          return
        end
        mapping = @subtyping.mapping(definition.type_parameters, arguments)
        definition.type_parameters.each_with_index do |parameter, index|
          bound = parameter.upper_bound
          argument = arguments[index]
          if bound && argument
            expected = ::Parfe::TypeChecker::Types.substitute(bound, mapping)
            unless subtype?(argument, expected)
              error("the type parameter `#{parameter.name}` of `#{name.join("::".freeze)}` is `#{argument}`, which is not `#{expected}`", location)
            end
          end
        end
      end

      # The types in the header of a class: the upper bounds of its type parameters, and its superclass
      private def check_header(name, parameters, superclass, context)
        path = context.scopes.fetch(0).namespace + [name].freeze
        definition = @definitions.class_definition(path)
        unless definition
          return
        end
        @subtyping.scope(definition.type_parameters, [].freeze)
        variables = definition.type_parameters.map { |parameter| parameter.name }
        inner = ::Parfe::TypeChecker::TypeContext.new(scopes: @definitions.inner_scopes(path, context.scopes), variables: variables)
        parameters.each do |parameter|
          bound = parameter.upper_bound
          if bound
            check_declared(bound, inner)
          end
        end
        if superclass
          check_declared(superclass, ::Parfe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: variables))
          inherited = definition.superclass
          if inherited && stop_iteration?(inherited)
            error("`#{name}` does not inherit `#{inherited}`: `loop` ends where its block raises a `StopIteration`, which the proofs read as stopping the program, so leave a loop by `break`", superclass.location)
          end
        end
      end

      # Whether the method is `loop` of `Kernel`, which takes a `StopIteration` that its block raises, and returns
      private def kernel_loop?(method)
        method.owner == [:Kernel].freeze && method.name == :loop && !method.singleton
      end

      # The block of `loop` does not raise a `StopIteration`, as `Ractor::ClosedError` of a message to a Ractor that has
      # ended: `loop` takes it and returns, where the proofs read it as raised. The exceptions after `count` are those of
      # the block, which do not leave `loop`.
      private def leave_loop(count, context)
        stopping = context.raised.to_a.drop(count).select { |exception| stop_iteration?(exception.type) }
        stopping.each do |exception|
          error("`#{exception.type}` can be raised in the block of `loop`, which ends where its block raises a `StopIteration` and returns: rescue it in the block", exception.location)
        end
        unless stopping.empty?
          others = context.raised.to_a.drop(count).reject { |exception| stop_iteration?(exception.type) }
          context.raised.truncate(count)
          others.each { |exception| context.raised << exception }
        end
      end

      # Whether the objects of the class are a `StopIteration`, which `loop` takes where its block raises one: it ends
      # the loop as a `break` does, where the proofs read an exception that the core raises as one that stops the program
      private def stop_iteration?(instance_type)
        @subtyping.ancestors(instance_type).any? { |ancestor| ancestor.name == [:StopIteration].freeze }
      end

      # A type parameter that is `out` is in the types of what the objects give only, and one that is `in` in the types
      # of what they take only, so that a `Box⟨Integer⟩` given as a `Box⟨Integer?⟩` is not given nil: of the methods
      # of the objects but the private ones, which are called on `self` with its values, and `initialize` and `with`
      # of a `data`, which create objects, of the attributes, and of the classes and the modules that it inherits, mixes in, and
      # implements, which it is given as
      private def check_variance(statement, context)
        path = context.scopes.fetch(0).namespace + [statement.name].freeze
        definition = @definitions.class_definition(path)
        if definition.nil?
          return
        end
        variances = ::Hash.new()
        definition.type_parameters.each do |parameter|
          variance = parameter.variance
          if variance
            variances[parameter.name] = variance
          end
        end
        if variances.empty?
          return
        end
        ancestors = ::Array.new()
        superclass = definition.superclass
        if superclass
          ancestors << superclass
        end
        definition.mixins.each { |mixin| ancestors << mixin.type }
        ancestors.concat(definition.implements)
        mixer = definition.mixer
        if mixer
          ancestors << mixer
        end
        ancestors.each do |ancestor|
          misplaced_variables(ancestor, :out, variances, [].freeze).uniq.each do |name, _position|
            only = variances.fetch(name) == :out ? "give values of it only".freeze : "take values of it only".freeze
            error("`#{name}` is `#{variances.fetch(name)}`, but `#{path.join("::".freeze)}` is a `#{ancestor}`, which does not #{only}", statement.name_location)
          end
        end
        definition.methods.each_value do |method|
          # `with` of a `data` creates an object, as `initialize` does
          if method.owner != path || method.visibility == :private || method.name == :initialize || (definition.kind == :data && method.name == :with)
            next
          end
          method_node = method.node
          location = method_node ? method_node.name_location : statement.name_location
          method.overloads.each do |overload|
            found = ::Array.new()
            overload.type_parameters.each do |parameter|
              bound = parameter.upper_bound
              if bound
                found.concat(misplaced_variables(bound, :in, variances, [].freeze))
              end
            end
            parameters = overload.parameters
            [*parameters.requireds, *parameters.optionals, parameters.rest, *parameters.required_keywords.values, *parameters.optional_keywords.values, parameters.keyword_rest].freeze.each do |parameter|
              if parameter
                found.concat(misplaced_variables(parameter, :in, variances, [].freeze))
              end
            end
            block = overload.block
            if block
              found.concat(misplaced_variables(block.function, :in, variances, [].freeze))
            end
            found.concat(misplaced_variables(overload.return_type, :out, variances, [].freeze))
            found.uniq.each do |name, position|
              how =
                case position
                when :in
                  "takes a value of it".freeze
                when :out
                  "gives a value of it".freeze
                else
                  "has it in a type argument that is neither `out` nor `in`, whose values are given and taken".freeze
                end
              error("`#{name}` is `#{variances.fetch(name)}`, but `#{method.name}` #{how}", location)
            end
          end
        end
      end

      # The type parameters of the variances that the type has in a place that their variance does not allow, with the
      # place: `position` is `:out` where the values of the type are given, `:in` where they are taken, and `:both`
      # where they are given and taken, as in a type argument of neither `out` nor `in`. An `Array`, a `Hash`, or a `Set`
      # that is frozen or only read, as `frozen Array⟨T⟩`, takes no value that it keeps, as the methods without
      # `modifies` only compare what they take: it gives the values of its type arguments only.
      private def misplaced_variables(subject, position, variances, expanded, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return ([].freeze).freeze
        end
        case subject
        when ::Parfe::TypeChecker::Types::Variable
          variance = variances[subject.name]
          variance && variance != position ? [[subject.name, position].freeze].freeze : [].freeze
        when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Interface
          definition = @definitions.class_definition(subject.name)
          parameters = definition ? definition.type_parameters : ([].freeze)
          read_only = subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @subtyping.read_only?(subject)
          found = ::Array.new()
          subject.arguments.each_with_index do |argument, index|
            parameter = parameters[index]
            inner =
              case parameter ? parameter.variance : nil
              when :out
                position
              when :in
                opposite_position(position)
              else
                read_only ? position : :both
              end
            found.concat(misplaced_variables(argument, inner, variances, expanded, depth - 1))
          end
          (found).freeze
        when ::Parfe::TypeChecker::Types::Alias
          if expanded.include?(subject)
            [].freeze
          else
            (misplaced_variables(@definitions.expand(subject), position, variances, expanded + [subject].freeze, depth - 1)).freeze
          end
        when ::Parfe::TypeChecker::Types::Union
          (subject.types.flat_map { |member| misplaced_variables(member, position, variances, expanded, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Tuple
          (subject.types.flat_map { |member| misplaced_variables(member, position, variances, expanded, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Record
          (subject.fields.flat_map { |field| misplaced_variables(field.type, position, variances, expanded, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Refinement
          (misplaced_variables(subject.base, position, variances, expanded, depth - 1)).freeze
        when ::Parfe::TypeChecker::Types::Function
          # A function takes its parameters and `self`, and gives its result and its exceptions
          binding = subject.self_type
          taken_types = binding ? (subject.parameters + [binding].freeze).freeze : subject.parameters
          taken = taken_types.flat_map do |parameter|
            misplaced_variables(parameter, opposite_position(position), variances, expanded, depth - 1)
          end
          given = [subject.return_type, *subject.raises].freeze.flat_map { |member| misplaced_variables(member, position, variances, expanded, depth - 1) }
          (taken + given).freeze
        else
          [].freeze
        end
      end

      private def opposite_position(position)
        case position
        when :out
          :in
        when :in
          :out
        else
          :both
        end
      end

      # The types of a method: of its parameters, its result, and its exceptions, and the upper bounds of its type
      # parameters
      private def check_signature(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        found = definition ? (node.singleton ? definition.singleton_methods[node.name] : definition.methods[node.name]) : nil
        type_context = found ? found.type_context : nil
        unless found && found.node == node && type_context
          return
        end
        scope(context, found.overloads.fetch(0).type_parameters)
        written = ::Array.new()
        node.type_parameters.each { |parameter| written << parameter.upper_bound }
        parameters = node.parameters
        if parameters
          parameters.requireds.each { |parameter| written << (parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.type : nil) }
          parameters.optionals.each { |parameter| written << parameter.type }
          parameters.keywords.each { |parameter| written << parameter.type }
          written << parameters.rest&.type
          written << parameters.keyword_rest&.type
          written << parameters.block&.type
        end
        written << node.return_type
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::RaisesNode)
            clause.types.each { |exception| written << exception }
          end
        end
        written.each do |type_node|
          if type_node
            check_declared(type_node, type_context)
          end
        end
      end

      # A method with a formula, `def balance → Integer ≜ signed_sum(entries)`, is one of the objects that
      # changes nothing, and whose body returns the formula: the formulas that call it read its formula, which is
      # what every object of the class returns when no class overrides the method.
      private def check_formula_method(node, context)
        formula = node.formula
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        found = definition ? (node.singleton ? definition.singleton_methods[node.name] : definition.methods[node.name]) : nil
        # The declaration of a specification is checked with its body, where the implementation is
        unless formula && found && found.node == node
          return
        end
        modifier = node.modifier
        if !found.unchanging?
          error("`#{node.name}` has `modifies`, and a method with a formula changes nothing", formula.location)
        elsif modifier == :overridable || modifier == :abstract || modifier == :override
          error("`#{node.name}` is `#{modifier}`, and a method with a formula is one that no class overrides", formula.location)
        end
      end

      # The refinements in the type and in its type arguments, but not in the aliases
      private def deep_refinements(subject)

        case subject
        when ::Parfe::TypeChecker::Types::Refinement
          ([subject].freeze + deep_refinements(subject.base)).freeze
        when ::Parfe::TypeChecker::Types::ClassInstance
          (subject.arguments.flat_map { |argument| deep_refinements(argument) }).freeze
        when ::Parfe::TypeChecker::Types::Interface
          (subject.arguments.flat_map { |argument| deep_refinements(argument) }).freeze
        when ::Parfe::TypeChecker::Types::Alias
          (subject.arguments.flat_map { |argument| deep_refinements(argument) }).freeze
        when ::Parfe::TypeChecker::Types::Union
          (subject.types.flat_map { |member| deep_refinements(member) }).freeze
        when ::Parfe::TypeChecker::Types::Tuple
          (subject.types.flat_map { |member| deep_refinements(member) }).freeze
        when ::Parfe::TypeChecker::Types::Record
          (subject.fields.flat_map { |field| deep_refinements(field.type) }).freeze
        when ::Parfe::TypeChecker::Types::Function
          (subject.parameters.flat_map { |parameter| deep_refinements(parameter) } + deep_refinements(subject.return_type)).freeze
        else
          [].freeze
        end
      end

      # An instance variable that needs a value has it from an `initialize` of its class: an object of a class without
      # one is made by the `initialize` of a superclass, which does not assign it
      private def check_initializer(node, context)
        path = context.scopes.fetch(0).namespace + [node.name].freeze
        definition = @definitions.class_definition(path)
        declaration = @definitions.environment.declaration(path)
        if definition.nil? || (declaration && declaration.extern)
          return
        end
        initializer = definition.methods[:initialize]
        if initializer && initializer.owner == path
          return
        end
        node.body.body.each do |statement|
          variable = statement.is_a?(::Parfe::AST::InstanceVariableDeclarationNode) ? definition.instance_variables[statement.name] : nil
          if variable && valued?(variable)
            error("`#{variable.name}` has no value: `#{path.join("::".freeze)}` has no `initialize` that assigns it", statement.location)
          end
        end
      end

      # The default value of a field of a `data` is of the type of the field, refinements too
      private def check_field_defaults(name, context)

        path = (context.scopes.fetch(0).namespace + [name].freeze).freeze
        definition = @definitions.class_definition(path)
        unless definition
          return
        end
        variables = definition.type_parameters.map { |parameter| parameter.name }.freeze
        inner = body_context(path, ::Parfe::TypeChecker::Types::ClassSingleton.new(name: path), @definitions.inner_scopes(path, context.scopes), variables)
        definition.fields.each do |field|
          default = field.default
          if default
            check(default, ::Parfe::TypeChecker::Types.freezing(field.type), ::Parfe::TypeChecker::Locals.empty(@values), inner)
          end
        end
      end

      # The body of a class runs with the class as `self`
      private def class_body(name, statements, context)

        path = (context.scopes.fetch(0).namespace + [name].freeze).freeze
        definition = @definitions.class_definition(path)
        variables = definition ? definition.type_parameters.map { |parameter| parameter.name }.freeze : ([].freeze)
        inner = body_context(path, ::Parfe::TypeChecker::Types::ClassSingleton.new(name: path), @definitions.inner_scopes(path, context.scopes), variables)
        body(statements, ::Parfe::TypeChecker::Locals.empty(@values), inner)
      end

      private def method_body(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        written = node.body
        method_body = written.is_a?(::Parfe::AST::DefinitionNode) ? written.statements : written
        unless definition && method_body
          return
        end
        if method_body.is_a?(::Parfe::AST::ElidedNode)
          return
        end
        found = node.singleton ? definition.singleton_methods[node.name] : definition.methods[node.name]
        unless found
          return
        end
        method_type = found.overloads.fetch(0)
        scope(context, method_type.type_parameters)
        parameters = method_type.parameters
        signature = parameters.requireds + parameters.optionals + parameters.required_keywords.values + parameters.optional_keywords.values + [method_type.return_type].freeze
        signature.each { |declared| deep_refinements(declared).each { |refinement| @verifier.check_refinement(refinement) } }
        self_type = node.singleton ? ::Parfe::TypeChecker::Types::ClassSingleton.new(name: definition.name) : definition.self_type
        raised = ::Parfe::Shared::Log.new()
        variables = context.variables + method_type.type_parameters.map { |parameter| parameter.name }
        @values.enter
        locals = parameter_locals(node.parameters, method_type, entry_fields(definition, node, self_type))
        made = locals.receiver
        if made && node.name == :initialize
          # The facts of `initialize` have its `self`, by which the proofs know that the object is being made
          @values.declare_initializing(made)
          locals = locals.assume(::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.named(made), @verifier.nil_value))).with(unassigned: unassigned_at_entry(definition))
        end
        contract_types = found.type_context || ::Parfe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: variables)
        locals = locals.with(ghosts: universal_variables(node, contract_types, locals.variables.keys))
        frame = ::Parfe::TypeChecker::Frame.new(
          method: found,
          node: node,
          entry: locals,
          footprint: declared_modifies(node, definition, locals),
          initializer: node.name == :initialize,
          invariants: node.singleton || definition.kind == :data ? [].freeze : definition.invariants,
          subclass_invariants: node.singleton ? ([].freeze) : subclass_invariants(definition),
          constraints: constrained?(found) ? class_constraints(definition.self_type) : [].freeze,
          type_context: contract_types,
          return_type: method_type.return_type
        )
        @method_calls.enter(found)
        frame = frame.with(decreasing: method_decreasing(frame))
        check_takes_clause(frame)
        # The method freezes what it returns where its type is `frozen T`
        return_type = ::Parfe::TypeChecker::Types.freezing(method_type.return_type)
        inner = context.with(
          self_type: self_type,
          variables: variables,
          method_name: node.name,
          return_type: return_type,
          block: method_type.block,
          raised: raised,
          frame: frame
        )
        # The code of a formula has the errors of the formula, which are reported once
        defining = written.is_a?(::Parfe::AST::DefinitionNode)
        count = @diagnostics.size
        entered = enter(frame, default_values(node.parameters, method_type, locals, inner))
        if defining && @diagnostics.size > count
          return
        end
        typed =
          if return_type.is_a?(::Parfe::TypeChecker::Types::Void)
            body_statements(method_body, entered, inner, nil)
          else
            body_statements(method_body, entered, inner, return_type)
          end
        unless typed.type.is_a?(::Parfe::TypeChecker::Types::Bottom) || (defining && @diagnostics.size > count)
          check_exit(frame, typed.locals, typed.value, exit_location(node, method_body))
        end
        # A method declares the checked exceptions it raises
        raised.to_a.each do |exception|
          unless method_type.raises.any? { |declared| subtype?(exception.type, declared) }
            error("`#{exception.type}` can be raised: add `raises #{exception.type}` to `#{node.name}`", exception.location)
          end
        end
      end

      # Records the checked exceptions of the type
      private def raise_exception(exception, location, context)
        members(exception).each do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && checked?(member)
            context.raised << ::Parfe::TypeChecker::Raised.new(type: member, location: location)
          end
        end
      end

      # The exceptions of `StandardError` but those of the classes marked `unchecked`, as the classes of the core that a
      # caller causes, which the core raises where no contract says. The mark is of the class, and not of those that
      # inherit it: `Psych::SyntaxError` of `YAML.safe_load`, a `RuntimeError`, is checked. No `rescue` takes
      # one that is not checked, or an exception that is not a `StandardError`, and Parfe says nothing of the program
      # after it, as of the `ensure` clauses that it runs.
      private def checked?(exception)
        subtype?(exception, class_type(:StandardError)) && !(exception.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @definitions.environment.unchecked?(exception.name))
      end

      # `unchecked` marks a class of `StandardError`: an exception that is not one is not checked whatever it is
      private def check_unchecked_mark(node, context)
        path = context.scopes.fetch(0).namespace + [node.name].freeze
        if node.unchecked && !@definitions.environment.standard_error?(path)
          error("`unchecked` marks a class of `StandardError`: the other exceptions are not checked".freeze, node.name_location)
        end
      end

      # A method declares the exceptions that its callers can rescue, which are the checked ones: no
      # `rescue` takes one of a class marked `unchecked`
      private def check_raised_classes(method)
        node = method.node
        unless node
          return
        end
        declared = node.contract.flat_map { |clause| clause.is_a?(::Parfe::AST::RaisesNode) ? clause.types : ([].freeze) }
        declared_raises = method.overloads.fetch(0).raises
        declared.each_with_index do |type_node, index|
          exception = declared_raises[index]
          if exception.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && subtype?(exception, class_type(:StandardError)) && !checked?(exception)
            error("`#{exception}` is not checked: `raises` declares the checked exceptions, which a caller can rescue", type_node.location)
          end
        end
      end

      # The parameters are `let` variables with the types of the method
      private def parameter_locals(node, method_type, locals)
        unless node
          return locals
        end
        current = locals
        parameters = method_type.parameters
        node.requireds.each_with_index do |parameter, index|
          if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
            current = entry_value(current.declare(parameter.name, :let, handed(parameters.requireds[index] || unknown_type)), parameter.name)
          end
        end
        node.optionals.each_with_index do |parameter, index|
          current = current.declare(parameter.name, :let, handed(parameters.optionals[index] || unknown_type))
        end
        rest = node.rest
        rest_type = parameters.rest
        if rest
          current = current.declare(rest.name, :let, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [rest_type || unknown_type].freeze))
        end
        node.keywords.each do |parameter|
          keyword_type = parameters.required_keywords[parameter.name] || parameters.optional_keywords[parameter.name] || unknown_type
          declared = current.declare(parameter.name, :let, handed(keyword_type))
          current = parameter.is_a?(::Parfe::AST::OptionalKeywordParameterNode) ? declared : entry_value(declared, parameter.name)
        end
        keyword_rest = node.keyword_rest
        keyword_rest_type = parameters.keyword_rest
        if keyword_rest
          current = current.declare(keyword_rest.name, :let, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [class_type(:Symbol), keyword_rest_type || unknown_type].freeze))
        end
        block = node.block
        block_type = method_type.block
        if block && block_type
          function = block_type.function
          declared = block_type.required ? function : ::Parfe::TypeChecker::Types.optional(function)
          current = block_type.escaping ? current.declare(block.name, :let, declared) : current.declare_block(block.name, declared)
        end
        current
      end

      # The value of a parameter that the caller gives is there at the entry of the method. A default value can be an
      # object that the method creates.
      private def entry_value(locals, name)
        local = locals.get(name)
        value = local ? local.value : nil
        if value.is_a?(::Parfe::TypeChecker::SMT::Name)
          @values.declare_entry(value.name)
        end
        locals
      end

      # The object of a parameter of `fresh T` is one that the caller created, and that nothing else changes: in the
      # method, the lambda, or the block, it is handed over, `unique T`, and not a new object of its own, which the
      # result of `fresh T` is.
      private def handed(subject)
        unless members(subject).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :fresh }
          return subject
        end
        ::Parfe::TypeChecker::Types.union(members(subject).map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :fresh ? member.with(ownership: :unique) : member
        end)
      end

      # The default values of the parameters are of their types. A default value reads the parameters before its own,
      # and what it does to a variable may have been done in the body: a new object that it gives is new there only
      # when the argument is given.
      private def default_values(node, method_type, locals, context)

        unless node
          return locals
        end
        parameters = method_type.parameters
        names = ::Array.new()
        node.requireds.each do |parameter|
          if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
            names << parameter.name
          end
        end
        defaults = ::Array.new()
        node.optionals.each_with_index do |parameter, index|
          names << parameter.name
          defaults << [parameter, parameters.optionals[index]].freeze
        end
        rest = node.rest
        if rest
          names << rest.name
        end
        node.keywords.each do |parameter|
          names << parameter.name
          if parameter.is_a?(::Parfe::AST::OptionalKeywordParameterNode)
            defaults << [parameter, parameters.optional_keywords[parameter.name]].freeze
          end
        end
        keyword_rest = node.keyword_rest
        if keyword_rest
          names << keyword_rest.name
        end
        block = node.block
        if block
          names << block.name
        end
        current = locals
        defaults.each do |parameter, declared|
          # The parameters before this one, and the other variables
          later = names.drop(names.index(parameter.name) || 0)
          visible = ::Hash.new()
          current.variables.each do |name, local|
            if !later.include?(name)
              visible[name] = local
            end
          end
          before = current.with(variables: visible)
          # The method freezes the value of a parameter of `frozen T` where its body begins
          typed = declared ? check(parameter.value, ::Parfe::TypeChecker::Types.freezing(handed(declared)), before, context) : synthesize(parameter.value, before, context)
          visible.each do |name, local|
            after = typed.locals.get(name)
            if after && after.current != local.current
              current = current.narrow(name, ::Parfe::TypeChecker::Types.union([local.current, after.current].freeze))
            end
          end
        end
        current
      end

      # The body of a method or a block, which may have `rescue`
      private def body_statements(node, locals, context, expected)

        case node
        when ::Parfe::AST::BeginNode
          begin_node(node, locals, context, expected)
        else
          statements(node, locals, context, expected)
        end
      end

      # --- Statements

      # The type is of the last statement, which is checked against `expected`
      private def statements(node, locals, context, expected)

        current = locals
        body = node.body
        if body.empty?
          if expected
            unless subtype?(nil_type, expected)
              error("expected `#{expected}`, but the body is empty", node.location)
            end
          end
          return ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: current)
        end
        body.take(body.size - 1).freeze.each do |statement|
          current = synthesize(statement, current, context).locals
        end
        last = body.fetch(-1)
        expected ? check(last, expected, current, context) : synthesize(last, current, context)
      end

      # --- Checking against an expected type

      def check(node, expected, locals, context)

        if expected.is_a?(::Parfe::TypeChecker::Types::Void)
          return synthesize(node, locals, context)
        end
        count = @diagnostics.size
        typed = expected.is_a?(::Parfe::TypeChecker::Types::Unknown) ? synthesize(node, locals, context) : frozen_given(check_node(node, expected, locals, context), expected)
        if @diagnostics.size == count
          check_enclosed(node, typed.type, typed.locals, context)
        end
        typed
      end

      private def check_node(node, expected, locals, context)


        case node
        when ::Parfe::AST::ArrayNode
          size = node.elements.size
          tuple = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::Tuple) && member.types.size == size }
          if tuple.is_a?(::Parfe::TypeChecker::Types::Tuple) && node.elements.none? { |element| element.is_a?(::Parfe::AST::SplatNode) }
            return tuple_node(node, tuple, locals, context)
          end
          element = collection_argument(expected, :Array, 0)
          if element
            # The literal is frozen, and a refinement is proved of it with its elements
            typed, elements = array(node, element, locals, context, unowned(expected))
            literal = frozen_literal_value(node, created(typed, "array".freeze, literal_size(node.elements), elements))
            return check_typed(literal, expected, node.location, literal: :Array)
          end
        when ::Parfe::AST::SetNode
          element = collection_argument(expected, :Set, 0)
          if element
            return check_typed(set_node(node, element, locals, context), expected, node.location)
          end
        when ::Parfe::AST::HashNode
          found = record_type(expected)
          if found
            return created(record(node, found, locals, context), "record".freeze, nil, nil)
          end
          key = collection_argument(expected, :Hash, 0)
          value = collection_argument(expected, :Hash, 1)
          if key && value
            typed, entries = hash_node(node, key, value, locals, context, unowned(expected))
            literal = frozen_literal_value(node, created(typed, "hash".freeze, node.elements.empty? ? 0 : nil, nil, entries))
            return check_typed(literal, expected, node.location, literal: :Hash)
          end
        when ::Parfe::AST::SymbolNode, ::Parfe::AST::StringNode, ::Parfe::AST::IntegerNode, ::Parfe::AST::TrueNode, ::Parfe::AST::FalseNode
          literal = literal_value(node)
          members = members(expected)
          if members.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Literal) && member.value == literal }
            return ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Literal.new(value: literal), locals: locals, value: simple_value(node, locals))
          end
          if node.is_a?(::Parfe::AST::StringNode)
            return check_typed(string_literal(node, locals), expected, node.location, literal: :String)
          end
        when ::Parfe::AST::RactorNode
          return check_typed(ractor_node(node, locals, context, expected), expected, node.location)
        when ::Parfe::AST::LambdaNode
          function = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::Function) }
          if function.is_a?(::Parfe::TypeChecker::Types::Function)
            # The parameters that the lambda declares take what the function is given
            return check_typed(lambda_node(node, function, locals, context), expected, node.location)
          end
        when ::Parfe::AST::IfNode
          return if_node(node, locals, context, expected)
        when ::Parfe::AST::UnlessNode
          return unless_node(node, locals, context, expected)
        when ::Parfe::AST::CaseNode
          return case_node(node, locals, context, expected)
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          return body ? statements(body, locals, context, expected) : check_type(nil_type, expected, locals, node.location)
        when ::Parfe::AST::BeginNode
          return begin_node(node, locals, context, expected)
        when ::Parfe::AST::AndNode, ::Parfe::AST::OrNode
          logical_typed = logical(node, locals, context, expected)
          return check_typed(logical_typed, expected, node.location)
        when ::Parfe::AST::CallNode
          called = call(node, locals, context, expected)
          returned = called.variable
          unless returned && new?(called.type)
            return check_typed(called, expected, node.location).with(variable: nil)
          end
          # The result of a method that returns `self` of the variable of a new object is the object of the variable,
          # which goes where the value does, as where the variable is read. Where the code runs again or stops midway,
          # it is only read.
          local = called.locals.get(returned)
          unless local && new?(local.current) && !context.held.include?(returned)
            return check_typed(called.with(type: given(called.type, :view), variable: nil), expected, node.location)
          end
          checked = check_typed(called, expected, node.location)
          return checked.with(locals: checked.locals.narrow(returned, transfer(local.current, expected)), variable: returned)
        when ::Parfe::AST::NewNode
          created = new_instance(node, locals, context, expected)
          return check_typed(created, expected, node.location)
        end
        if node.is_a?(::Parfe::AST::LocalVariableReadNode)
          read = local_read(node, locals)
          checked = check_typed(read, expected, node.location)
          return new?(read.type) ? checked.with(locals: checked.locals.narrow(node.name, transfer(read.type, expected)), variable: node.name) : checked
        end
        check_typed(synthesize(node, locals, context), expected, node.location)
      end

      # A local variable as it is, which a receiver reads without taking its object
      private def local_read(node, locals)
        local = locals.get(node.name)
        unless local
          error("`#{node.name}` is not declared", node.location)
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: locals)
        end
        if local.noescape
          error("`#{node.name}` is a block that does not escape: call it, or pass it as a block", node.location)
        end
        ::Parfe::TypeChecker::Typed.new(type: local.current, locals: locals, value: local.value)
      end

      # Whether the type is of an object that nothing else changes: a new one, `fresh T`, or one that is handed over,
      # `unique T`. Its variable is the only reference that changes it, until it is given.
      private def new?(subject)
        members(subject).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sole?(member.ownership) }
      end

      # Whether the ownership is of an object that nothing else changes
      private def sole?(ownership)
        ownership == :fresh || ownership == :unique
      end

      # The type of a new object after it is given: of the representation, shared, which is nil, or only read
      private def given(subject, ownership)
        ::Parfe::TypeChecker::Types.union(members(subject).map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sole?(member.ownership) ? member.with(ownership: ownership) : member
        end)
      end

      # A new object that is stored or given is, from then on, what the expected type where it goes says: of the
      # representation or shared. A view only reads it, so it stays new. What takes a new object has it, as a parameter
      # of the representation of another object, so it is only read from then on.
      private def transfer(subject, expected)
        target = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) }
        unless target.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return given(subject, nil)
        end
        case target.ownership
        when :view
          subject
        when :fresh, :unique
          given(subject, :view)
        when :freezing
          given(subject, :frozen)
        else
          given(subject, target.ownership)
        end
      end

      # The variables of new objects among the names are shared, or only read, from then on
      private def release(locals, names, ownership)
        current = locals
        names.uniq.each do |name|
          local = locals.get(name)
          if local && new?(local.current)
            current = current.narrow(name, given(local.current, ownership))
          end
        end
        current
      end

      # The local variables that the code reads as values, and also as the receivers of calls with `receivers`. A
      # lambda and a block can run later, so they have what they read.
      private def collect_read(value, receivers, names, depth = ::Parfe::TypeChecker::Checker::DEPTH)


        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::LocalVariableReadNode
          names << value.name
        when ::Parfe::AST::LambdaNode, ::Parfe::AST::BlockNode
          value.to_h.each_value { |field| collect_read(field, true, names, depth - 1) }
        when ::Parfe::AST::CallNode
          receiver = value.receiver
          value.to_h.each do |name, field|
            unless name == :receiver && receiver.is_a?(::Parfe::AST::LocalVariableReadNode) && !receivers
              collect_read(field, receivers, names, depth - 1)
            end
          end
        when ::Array
          value.dup.freeze.each { |element| collect_read(element, receivers, names, depth - 1) }
        when ::Parfe::Location
          nil
        when ::Data
          value.to_h.each_value { |field| collect_read(field, receivers, names, depth - 1) }
        end
      end

      # Checks the type of a value, which the facts about it can narrow
      private def check_typed(given_typed, expected, location, literal: nil)

        typed = frozen_given(given_typed, expected)
        if subtype?(typed.type, expected)
          return typed
        end
        value = typed.value
        if value
          # The facts are asked of the members that are not of the expected type only
          questioned = @subtyping.opened(typed.type).reject { |member| subtype?(member, expected) }
          refined = refine(typed.type, value, typed.locals, questioned.freeze)
          if subtype?(refined, expected)
            return typed.with(type: refined)
          end
        end
        proved = check_refinement(typed, expected, location)
        if proved
          return proved
        end
        error("expected `#{expected}`, but `#{typed.type}`#{freeze_hint(typed.type, expected)}#{literal_hint(literal, expected)}", location)
        ::Parfe::TypeChecker::Typed.new(type: expected, locals: typed.locals)
      end

      # The members of the type, without the refinements and the ownership of the classes: the types of a literal and
      # of its elements, before it is frozen, which `check_typed` compares with the type
      private def unowned(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member.with(ownership: nil) : member })
      end

      # Where a literal, which is frozen, goes where an array or a hash that changes is expected
      private def literal_hint(name, expected)
        unless name
          return "".freeze
        end
        changing = members(expected).find do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [name].freeze && member.ownership != :frozen && member.ownership != :view
        end
        unless changing.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return "".freeze
        end
        if name == :String
          return ": a literal is frozen, so the place takes a `frozen String` or a `view String`, or `.dup` makes a string that changes".freeze
        end
        noun = name == :Array ? "an array".freeze : "a hash".freeze
        ": a literal is frozen, so write `new #{changing.with(ownership: nil)}()` for #{noun} that changes"
      end

      # An array or a hash literal, which the Ruby freezes where it is written: its state is its state there, and it is
      # not a new object, as Ruby makes a frozen literal of constants once
      private def frozen_literal_value(node, literal)
        freeze_call(node, literal.type, literal.value, literal, node.location, nil) || literal
      end

      # Where a new object goes where `frozen T` is expected, and the place does not freeze it, as an element or an
      # argument of a method of `extern`
      private def freeze_hint(given_type, expected)
        freezing = members(expected).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :frozen }
        freezing && new?(given_type) ? ": write `.freeze`, as the Ruby does not freeze it here".freeze : "".freeze
      end

      # A new collection, which can become the representation or shared as a new object, and which the method that
      # creates it can change, even without `modifies`. `size` is the number of its elements, `elements` are their
      # values, and `entries` the pairs of the values of the keys and of the values of a hash, when the literal tells.
      private def created(typed, label, size, elements, entries = nil)

        created_type = typed.type
        fresh_type = created_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && created_type.ownership.nil? ? created_type.with(ownership: :fresh) : created_type
        name = @values.fresh(label, fresh_type)
        @values.declare_created(name)
        current = typed.locals.created(name)
        observed = fresh_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @verifier.accessor(fresh_type, :size) : nil
        if size && observed
          current = current.assume(::Parfe::TypeChecker::SMT.equality(observed.read(current, ::Parfe::TypeChecker::SMT.named(name)), @verifier.integer_value(size)))
        end
        contents = elements && fresh_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @verifier.model_accessor(fresh_type, :elements) : nil
        if elements && contents
          current = current.assume(::Parfe::TypeChecker::SMT.equality(contents.read(current, ::Parfe::TypeChecker::SMT.named(name)), @verifier.sequence_value(elements)))
        end
        # The entries of a hash whose keys are compared by identity
        keyed = entries && fresh_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && hashed_by_identity?(fresh_type.arguments[0] || unknown_type)
        mapped = keyed ? @verifier.model_accessor(fresh_type, :entries) : nil
        if entries && keyed && mapped
          current = current.assume(::Parfe::TypeChecker::SMT.equality(mapped.read(current, ::Parfe::TypeChecker::SMT.named(name)), @verifier.map_value(entries)))
        end
        typed.with(type: fresh_type, locals: current, value: ::Parfe::TypeChecker::SMT.named(name))
      end

      # The number of the elements of an array literal, without splats
      private def literal_size(elements)
        elements.any? { |element| element.is_a?(::Parfe::AST::SplatNode) } ? nil : elements.size
      end

      # The result of a method that returns `fresh T` is a new object, which the caller changes as one that it creates.
      # `declared` is the type that the method declares: the proofs know the object from the values before it when the
      # method says `fresh T` itself. `fresh T?` can be `nil`, and `self` of a new receiver can be the receiver. The
      # result of a method that returns `unique T` is handed over: the caller changes it too, and it can be an object
      # that was there before.
      private def fresh_result(typed, declared)
        unless new?(typed.type)
          return typed
        end
        made = declared.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && declared.ownership == :fresh
        value = typed.value
        if value.is_a?(::Parfe::TypeChecker::SMT::Name)
          # The name is of the result of the call, which its contract made
          if made
            @values.declare_created(value.name)
          end
          return typed.with(locals: typed.locals.created(value.name))
        end
        name = @values.fresh("result".freeze, typed.type)
        if value.nil? && made
          @values.declare_created(name)
        end
        named = value ? typed.locals.assume(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.named(name), value)) : typed.locals
        typed.with(locals: named.created(name), value: ::Parfe::TypeChecker::SMT.named(name))
      end

      # The members of the type that the value can be, as the facts say of the members of `questioned`, or of all of
      # them without it. A module that says the type of its objects by `self :: T` is the members of `T`, where the
      # value is not of one of them.
      private def refine(subject, value, locals, questioned = nil); questioned.freeze

        all = @subtyping.opened(subject)
        if all.size < 2 || locals.facts.empty?
          return subject
        end
        possible = all.select { |member| (questioned && !questioned.include?(member)) || @verifier.possible?(locals.facts, @verifier.type_fact(value, member)) }
        possible.size == all.size ? subject : ::Parfe::TypeChecker::Types.union(possible)
      end

      # The value of a variable or a literal, which the checker knows without checking the node
      private def simple_value(node, locals)

        case node
        when ::Parfe::AST::NilNode
          @verifier.nil_value
        when ::Parfe::AST::TrueNode
          @verifier.true_value
        when ::Parfe::AST::FalseNode
          @verifier.false_value
        when ::Parfe::AST::SymbolNode
          @verifier.symbol_value(node.value)
        when ::Parfe::AST::IntegerNode
          @verifier.integer_value(node.value)
        when ::Parfe::AST::LocalVariableReadNode
          local = locals.get(node.name)
          local ? local.value : nil
        when ::Parfe::AST::InstanceVariableReadNode
          locals.field(node.name)
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          first = body ? body.body[0] : nil
          body && body.body.size == 1 && first ? simple_value(first, locals) : nil
        else
          nil
        end
      end

      # The term of the value, or a new value of its type
      private def value_term(typed, label)
        typed.value || ::Parfe::TypeChecker::SMT.named(@values.fresh(label, typed.type))
      end

      # `[a, b]` against `[A, B]`
      private def tuple_node(node, tuple, locals, context)

        current = locals
        elements = [].freeze
        types = node.elements.each_with_index.map do |element, index|
          typed = check(element, @definitions.taking(tuple.types.fetch(index)), current, context)
          current = typed.locals
          value = typed.value
          elements = elements && value ? elements + [value].freeze : nil
          typed.type
        end
        # A value of the type of the tuple, which is not nil where the place takes nil
        ty = ::Parfe::TypeChecker::Types::Tuple.new(types: types)
        value = ::Parfe::TypeChecker::SMT.named(@values.fresh("tuple".freeze, ty))
        # The tuple is frozen with its members, which are its elements
        contents = @verifier.model_accessor(ty, :elements)
        if elements && contents
          current = current.assume(::Parfe::TypeChecker::SMT.equality(contents.read(current, value), @verifier.sequence_value(elements)))
        end
        ::Parfe::TypeChecker::Typed.new(type: ty, locals: current, value: value)
      end

      # The type of an element of a literal without an expected type: an object of the representation is only read
      private def read_element(subject)
        ::Parfe::TypeChecker::Types.read(subject)
      end

      private def check_type(actual, expected, locals, location)

        if subtype?(actual, expected)
          return ::Parfe::TypeChecker::Typed.new(type: actual, locals: locals)
        end
        proved = check_refinement(::Parfe::TypeChecker::Typed.new(type: actual, locals: locals), expected, location)
        if proved
          return proved
        end
        error("expected `#{expected}`, but `#{actual}`#{freeze_hint(actual, expected)}", location)
        ::Parfe::TypeChecker::Typed.new(type: expected, locals: locals)
      end

      # A value of a refinement: of the base type, and of which Z3 proves the formula. It is nil when the type is not
      # of the base, or the expected type has no refinement.
      private def check_refinement(typed, expected, location)

        found = refinements(expected)
        if found.empty? || !subtype?(typed.type, ::Parfe::TypeChecker::Types.union(members(expected)))
          return nil
        end
        found.each { |refinement| @verifier.check_refinement(refinement) }
        value = typed.value || ::Parfe::TypeChecker::SMT.named(@values.fresh("value".freeze, typed.type))
        labels = ::Parfe::Shared::Table.new()
        text = location.text.gsub(/\s+/, " ".freeze).freeze
        unless value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function == "v.int".freeze
          labels[text] = value
        end
        goal = @verifier.type_fact(value, expected)
        @verifier.report(@verifier.prove(typed.locals.facts, goal, labels), "`#{text}` may not be `#{expected}`", location, labels)
        typed.with(type: expected, value: value)
      end

      # The members of a union, through the aliases. A refinement is its base, whose values the facts tell.
      private def members(subject)
        (@definitions.members(subject, true)).freeze
      end

      # The refinements among the members of the type
      private def refinements(subject, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return ([].freeze).freeze
        end
        case subject
        when ::Parfe::TypeChecker::Types::Alias
          (refinements(@definitions.expand(subject), depth - 1)).freeze
        when ::Parfe::TypeChecker::Types::Union
          (subject.types.flat_map { |member| refinements(member, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Refinement
          [subject].freeze
        else
          [].freeze
        end
      end

      # `T` of `Array⟨T⟩` in the expected type
      private def collection_argument(expected, name, index)
        members(expected).each do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [name].freeze
            return member.arguments[index] || unknown_type
          end
        end
        nil
      end

      private def record_type(expected)
        found = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::Record) }
        found.is_a?(::Parfe::TypeChecker::Types::Record) ? found : nil
      end

      private def literal_value(node)
        case node
        when ::Parfe::AST::SymbolNode, ::Parfe::AST::StringNode, ::Parfe::AST::IntegerNode
          (node.value).freeze
        when ::Parfe::AST::TrueNode
          (true).freeze
        else
          (false).freeze
        end
      end

      # --- Synthesizing types

      def synthesize(node, locals, context)


        case node
        when ::Parfe::AST::NilNode
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals, value: @verifier.nil_value)
        when ::Parfe::AST::TrueNode
          ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Literal.new(value: true), locals: locals, value: @verifier.true_value)
        when ::Parfe::AST::FalseNode
          ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Literal.new(value: false), locals: locals, value: @verifier.false_value)
        when ::Parfe::AST::SelfNode
          check_initialized(locals, "`self` is used".freeze, node.location)
          self_value = locals.receiver
          ::Parfe::TypeChecker::Typed.new(type: context.self_type, locals: locals, value: self_value ? ::Parfe::TypeChecker::SMT.named(self_value) : nil)
        when ::Parfe::AST::IntegerNode
          ::Parfe::TypeChecker::Typed.new(type: class_type(:Integer), locals: locals, value: @verifier.integer_value(node.value))
        when ::Parfe::AST::FloatNode
          ::Parfe::TypeChecker::Typed.new(type: class_type(:Float), locals: locals)
        when ::Parfe::AST::StringNode
          string_literal(node, locals)
        when ::Parfe::AST::InterpolatedStringNode
          interpolated_string(node, locals, context)
        when ::Parfe::AST::SymbolNode
          ::Parfe::TypeChecker::Typed.new(type: class_type(:Symbol), locals: locals, value: @verifier.symbol_value(node.value))
        when ::Parfe::AST::InterpolatedSymbolNode
          ::Parfe::TypeChecker::Typed.new(type: class_type(:Symbol), locals: parts(node.parts, locals, context).locals)
        when ::Parfe::AST::RegularExpressionNode
          ::Parfe::TypeChecker::Typed.new(type: class_type(:Regexp), locals: locals)
        when ::Parfe::AST::InterpolatedRegularExpressionNode
          ::Parfe::TypeChecker::Typed.new(type: class_type(:Regexp), locals: parts(node.parts, locals, context).locals)
        when ::Parfe::AST::ArrayNode
          typed, elements = array(node, nil, locals, context, nil)
          frozen_literal_value(node, created(typed, "array".freeze, literal_size(node.elements), elements))
        when ::Parfe::AST::HashNode
          typed, entries = hash_node(node, nil, nil, locals, context, nil)
          frozen_literal_value(node, created(typed, "hash".freeze, node.elements.empty? ? 0 : nil, nil, entries))
        when ::Parfe::AST::SetNode
          set_node(node, nil, locals, context)
        when ::Parfe::AST::KeywordHashNode
          keywords, _keyword_entries = hash_node(::Parfe::AST::HashNode.new(elements: node.elements, location: node.location), nil, nil, locals, context, nil)
          keywords
        when ::Parfe::AST::RangeNode
          range(node, locals, context)
        when ::Parfe::AST::LambdaNode
          lambda_node(node, nil, locals, context)
        when ::Parfe::AST::LocalVariableReadNode
          # What takes a new object as a value can keep it, so the variable is shared from then on
          read = local_read(node, locals)
          new?(read.type) ? read.with(type: given(read.type, nil), locals: read.locals.narrow(node.name, given(read.type, nil))) : read
        when ::Parfe::AST::LocalVariableWriteNode
          local_write(node, locals, context)
        when ::Parfe::AST::LocalVariableDeclarationNode
          local_declaration(node, locals, context)
        when ::Parfe::AST::InstanceVariableReadNode
          instance_variable_read(node, locals, context)
        when ::Parfe::AST::InstanceVariableWriteNode
          instance_variable_write(node, locals, context)
        when ::Parfe::AST::ConstantReadNode, ::Parfe::AST::ConstantPathNode
          ::Parfe::TypeChecker::Typed.new(type: constant(node, context), locals: locals)
        when ::Parfe::AST::ConstantWriteNode
          path = context.scopes.fetch(0).namespace + [node.name].freeze
          declared = @definitions.constant(path)
          declared ? check(node.value, declared, locals, context) : synthesize(node.value, locals, context)
        when ::Parfe::AST::MultiWriteNode
          multi_write(node, locals, context)
        when ::Parfe::AST::OperatorWriteNode
          operator_write(node, locals, context)
        when ::Parfe::AST::CallNode
          called = call(node, locals, context, nil)
          # The result of a method that returns `self` of the variable of a new object is not another new object: it
          # is only read, and the variable still has the object
          called.variable && new?(called.type) ? called.with(type: given(called.type, :view), variable: nil) : called.with(variable: nil)
        when ::Parfe::AST::SplatNode
          synthesize(node.expression, locals, context)
        when ::Parfe::AST::SuperNode
          super_node(node, locals, context)
        when ::Parfe::AST::YieldNode
          yield_node(node, locals, context)
        when ::Parfe::AST::NewNode
          new_instance(node, locals, context, nil)
        when ::Parfe::AST::AnnotationNode
          annotated = resolve(node.type, context)
          # The value of an annotation of `frozen T` is frozen there
          typed = check(node.expression, ::Parfe::TypeChecker::Types.freezing(annotated), locals, context)
          ::Parfe::TypeChecker::Typed.new(type: annotated, locals: typed.locals, value: typed.value)
        when ::Parfe::AST::AndNode, ::Parfe::AST::OrNode
          logical(node, locals, context, nil)
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          body ? statements(body, locals, context, nil) : ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        when ::Parfe::AST::IfNode
          if_node(node, locals, context, nil)
        when ::Parfe::AST::UnlessNode
          unless_node(node, locals, context, nil)
        when ::Parfe::AST::CaseNode
          case_node(node, locals, context, nil)
        when ::Parfe::AST::WhileNode, ::Parfe::AST::UntilNode
          loop_node(node.predicate, node.statements, node.contract, node.is_a?(::Parfe::AST::UntilNode), node.location, locals, context)
        when ::Parfe::AST::AssertNode
          assert_node(node, locals, context)
        when ::Parfe::AST::MeasureNode
          kind = node.rules ? "a least predicate".freeze : "a measure".freeze
          error("#{kind} is declared at the top of a file, or in the body of a module or a class", node.location)
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        when ::Parfe::AST::ModelDataNode
          error("a `model data` is declared at the top of a file, or in the body of a module or a class".freeze, node.location)
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        when ::Parfe::AST::LemmaNode
          error("a lemma is declared at the top of a file, or in the body of a module or a class".freeze, node.location)
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        when ::Parfe::AST::CheckNode
          reads = @verifier.ghost_reads
          compared = @verifier.compared.size
          term = translate(node.formula, state_scope(locals, type_context(context)), ::Parfe::Shared::Table.new(), true)
          if @verifier.ghost_reads > reads
            error("`check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`".freeze, node.location)
          end
          @verifier.compared.drop(compared).each do |left, right|
            other = run_equality(left, right)
            if other
              error("`check!` runs `=` as `==`, which is not `=` of `#{other}`: use `assert`", node.location)
            end
          end
          # The Ruby runs the methods with formulas that the formula calls
          frame = context.frame
          running = disturbs?([node].freeze, context)
          if frame && running
            check_invariants(frame, locals, "before `check!`".freeze, node.location)
          end
          checked = term ? locals.assume(term) : locals
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: running ? restored(checked, context) : checked)
        when ::Parfe::AST::BreakNode
          break_node(node, locals, context)
        when ::Parfe::AST::NextNode
          next_node(node, locals, context)
        when ::Parfe::AST::ReturnNode
          return_node(node, locals, context)
        when ::Parfe::AST::BeginNode
          begin_node(node, locals, context, nil)
        when ::Parfe::AST::RescueModifierNode
          error("`rescue` of an expression takes the exceptions that are not checked too: use `begin` and `rescue`".freeze, node.location)
          typed = synthesize(node.expression, locals, context)
          rescued = synthesize(node.rescue_expression, locals, context)
          ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types.union([typed.type, rescued.type].freeze), locals: typed.locals.join(rescued.locals))
        when ::Parfe::AST::RactorNode
          ractor_node(node, locals, context, nil)
        when ::Parfe::AST::DefNode, ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode,
          ::Parfe::AST::TypeAliasNode, ::Parfe::AST::ImportNode, ::Parfe::AST::ExternNode, ::Parfe::AST::MixNode, ::Parfe::AST::ImplementsNode,
          ::Parfe::AST::InstanceVariableDeclarationNode, ::Parfe::AST::SelfTypeNode, ::Parfe::AST::ConstantDeclarationNode
          # The definitions read the declarations of the bodies of the files, the modules, and the classes only, so
          # one in code, which Ruby runs where the code runs, would declare what no proof knows: a method that takes
          # the place of one of its class, or a class that reopens one
          error("#{misplaced(node)}, not in code", node.location)
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        else
          # The other declarations in a method are errors of the parser
          ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        end
      end

      # Where a declaration is written, for the error of one in code, or of a method at the top of a file
      private def misplaced(node)
        case node
        when ::Parfe::AST::DefNode
          "a method is declared in the body of a module or a class".freeze
        when ::Parfe::AST::MixNode
          "`mix` is written in the body of a module or a class".freeze
        when ::Parfe::AST::ImplementsNode
          "`implements` is written in the body of a class".freeze
        when ::Parfe::AST::InstanceVariableDeclarationNode
          "an instance variable is declared in the body of a class".freeze
        when ::Parfe::AST::SelfTypeNode
          "`self ::` is written in the body of a module".freeze
        when ::Parfe::AST::ImportNode
          "`import` is written at the top of a file, or in the body of a module or a class".freeze
        when ::Parfe::AST::ExternNode
          "`extern` is written at the top of a file, or in the body of a module or a class".freeze
        else
          kind =
            case node
            when ::Parfe::AST::ClassNode then "a class".freeze
            when ::Parfe::AST::ModuleNode then "a module".freeze
            when ::Parfe::AST::DataNode then "a `data`".freeze
            when ::Parfe::AST::InterfaceNode then "an interface".freeze
            when ::Parfe::AST::TypeAliasNode then "a type alias".freeze
            else "a constant".freeze
            end
          "#{kind} is declared at the top of a file, or in the body of a module or a class"
        end
      end

      # The parts of an interpolation, in their order: the characters that are written, and the value of `#{x}`
      private def parts(nodes, locals, context); nodes.freeze

        current = locals
        pieces = ::Array.new()
        nodes.each do |part|
          if part.is_a?(::Parfe::AST::EmbeddedStatementsNode)
            embedded = part.statements
            only = embedded && embedded.body.size == 1 ? embedded.body[0] : nil
            if only.is_a?(::Parfe::AST::LocalVariableReadNode)
              # An interpolation reads the variable, and does not take its object
              read = local_read(only, current)
              current = read.locals
              current = implicit_call(:to_s, read, part.location, current, context)
              pieces << read
            elsif embedded
              typed = statements(embedded, current, context, nil)
              current = typed.locals
              current = implicit_call(:to_s, typed, part.location, current, context)
              pieces << typed
            else
              pieces << "".freeze
            end
          elsif part.is_a?(::Parfe::AST::StringNode)
            pieces << part.value
          else
            pieces << nil
          end
        end
        ::Parfe::TypeChecker::Interpolated.new(locals: current, pieces: pieces)
      end

      # A call of a method of the value that the syntax makes, which can be a method of the program: `to_s` of `#{x}`
      # of a value that is not a string, `===` of `when x`, `hash` and `eql?` of a key of a hash literal and of a
      # member of a set that a definition makes, and `<=>` of the ends of a range
      #
      # The state after the call is given, as the method can change the `untracked` instance variables of `self`.
      private def implicit_call(name, typed, location, locals, context)

        count = @called_back.value
        callback(name, ::Parfe::TypeChecker::Bound.new(term: typed.value || @verifier.fresh("value".freeze, typed.type), type: typed.type), locals, locals, location, context, 0)
        check_called_back(count, name, locals, location, context)
        called_back?(count, context) ? restored(locals, context) : locals
      end

      # The string of a literal, with its characters as its text, which the Ruby freezes where it is written: a
      # `frozen String`, which is not a new object, as Ruby makes it once
      private def string_literal(node, locals)

        string_type = class_type(:String)
        text = @verifier.text_value(node.value)
        written = text ? @verifier.model_accessor(string_type, :text) : nil
        unless text && written
          literal = ::Parfe::TypeChecker::Typed.new(type: string_type, locals: locals)
          return freeze_call(node, string_type, nil, literal, node.location, nil) || literal
        end
        name = @values.fresh("string".freeze, string_type)
        @values.declare_literal(name)
        literal = ::Parfe::TypeChecker::Typed.new(type: string_type, locals: locals.assume(::Parfe::TypeChecker::SMT.equality(written.read(locals, ::Parfe::TypeChecker::SMT.named(name)), text)), value: ::Parfe::TypeChecker::SMT.named(name))
        freeze_call(node, string_type, literal.value, literal, node.location, nil) || literal
      end

      # A new string, which a literal without interpolation is not. Its text is the texts of its parts: the characters
      # that are written, the digits of an integer, and the text of a string where all the parts have their values,
      # which is when Ruby reads it.
      private def interpolated_string(node, locals, context)

        # Literals written next to each other, `"a" "b"`, are one literal
        if node.parts.all? { |part| part.is_a?(::Parfe::AST::StringNode) }
          joined = node.parts.map { |part| part.is_a?(::Parfe::AST::StringNode) ? part.value : "".freeze }.join
          return string_literal(::Parfe::AST::StringNode.new(value: joined, location: node.location), locals)
        end
        interpolated = parts(node.parts, locals, context)
        string = created(::Parfe::TypeChecker::Typed.new(type: class_type(:String), locals: interpolated.locals), "string".freeze, nil, nil)
        value = string.value
        current = string.locals
        texts = ::Array.new()
        interpolated.pieces.each do |piece|
          text =
            case piece
            when ::String
              @verifier.text_value(piece)
            when ::Parfe::TypeChecker::Typed
              part_text(piece, current)
            else
              nil
            end
          unless text
            return string
          end
          texts << text
        end
        written = @verifier.model_accessor(string.type, :text)
        unless value && written
          return string
        end
        string.with(locals: current.assume(::Parfe::TypeChecker::SMT.equality(written.read(current, value), @verifier.joined_text(texts))))
      end

      # What `#{x}` writes of the value: the digits of an integer, and the text of a string. `to_s` of another object is
      # not known.
      private def part_text(typed, locals)

        value = typed.value
        unless value
          return nil
        end
        if subtype?(typed.type, class_type(:Integer))
          return @verifier.digits(value)
        end
        @verifier.string_text(typed.type, locals, value)
      end

      private def noescape_local?(node, locals)
        local = locals.get(node.name)
        local ? local.noescape : false
      end

      # An escaping block or a lambda cannot use a block that does not escape from outside it
      private def check_captured(node, locals, context)
        if context.escaping && context.outer.include?(node.name)
          error("`#{node.name}` does not escape, and cannot be used in an escaping block or a lambda", node.location)
        end
      end

      # An escaping block or a lambda cannot assign the variables outside it
      private def check_outer_assignment(name, location, context)
        if context.escaping && context.outer.include?(name)
          place = escaping_place(context)
          error("`#{name}` is outside #{place}, which cannot assign it", location)
        end
      end

      # The literal type of a value becomes the type of its class when it is the type of a variable, and a new object
      # in a collection or a type argument is shared
      private def widen(subject)

        case subject
        when ::Parfe::TypeChecker::Types::Literal
          value = subject.value
          value == true || value == false ? ::Parfe::TypeChecker::Types::Bool.new() : @subtyping.literal_class(subject)
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| widen(member) })
        when ::Parfe::TypeChecker::Types::ClassInstance
          sole?(subject.ownership) ? subject.with(ownership: nil) : subject
        else
          subject
        end
      end

      # A variable keeps a new object new, until it is stored as the representation or as a shared object
      private def widen_declared(subject)

        case subject
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| widen_declared(member) })
        when ::Parfe::TypeChecker::Types::ClassInstance
          subject
        else
          widen(subject)
        end
      end

      # --- Collections

      # An element of `own T` is a new object, which is then an element of the array only. Without an expected type,
      # the array only reads an object of the representation that it is given.
      # The array of a literal, and the values of its elements, which are nil where one of them has no value or is a
      # splat
      private def array(node, element, locals, context, expected)

        current = locals
        types = ::Array.new()
        elements = [].freeze
        taken = element ? @definitions.taking(element) : nil
        node.elements.each do |element_node|
          if element_node.is_a?(::Parfe::AST::SplatNode)
            splatted = synthesize(element_node.expression, current, context)
            current = splatted.locals
            splatted_element = collection_argument(splatted.type, :Array, 0) || unknown_type
            if taken && !subtype?(splatted_element, taken)
              error("expected `#{taken}`, but `#{splatted_element}`", element_node.location)
            end
            types << read_element(splatted_element)
            elements = nil
          else
            typed = taken ? check(element_node, taken, current, context) : synthesize(element_node, current, context)
            current = typed.locals
            unless taken
              check_enclosed(element_node, typed.type, current, context)
            end
            types << (taken ? typed.type : read_element(widen(typed.type)))
            value = typed.value
            elements = elements && value ? elements + [value].freeze : nil
          end
        end
        if expected && element
          return [check_type(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [element].freeze, ownership: :fresh), expected, current, node.location), elements].freeze
        end
        if types.empty?
          error("the type of an empty array needs an annotation: `[] :: frozen Array⟨T⟩`, or `new Array⟨T⟩()` for one that changes".freeze, node.location)
          return [::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [unknown_type].freeze), locals: current), elements].freeze
        end
        [::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [::Parfe::TypeChecker::Types.union(types)].freeze), locals: current), elements].freeze
      end

      # A frozen set of the values that the code of a formula writes, with its members
      private def set_node(node, element, locals, context)

        current = locals
        types = ::Array.new()
        values = ::Array.new()
        node.elements.each do |element_node|
          typed = element ? check(element_node, element, current, context) : synthesize(element_node, current, context)
          hashed = implicit_call(:hash, typed, element_node.location, typed.locals, context)
          current = implicit_call(:eql?, typed, element_node.location, hashed, context)
          types << read_element(widen(typed.type))
          values << (typed.value || @verifier.fresh("member".freeze, typed.type))
        end
        # The empty set is one of any type
        member = element || (types.empty? ? ::Parfe::TypeChecker::Types::Bottom.new() : ::Parfe::TypeChecker::Types.union(types))
        created_type = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Set].freeze, arguments: [member].freeze, ownership: :frozen)
        object = @verifier.fresh("set".freeze, created_type)
        reader = hashed_by_identity?(member) ? @verifier.model_accessor(created_type, :elements) : nil
        if reader
          current = current.assume(::Parfe::TypeChecker::SMT.equality(reader.read(current, object), @verifier.set_value(values)))
        end
        ::Parfe::TypeChecker::Typed.new(type: created_type, locals: current, value: object)
      end

      # The hash of a literal, and the pairs of the values of its keys and of its values, which are nil where one of
      # them has no value or is a splat
      private def hash_node(node, key, value, locals, context, expected)

        current = locals
        keys = ::Array.new()
        values = ::Array.new()
        entries = [].freeze
        taken_key = key ? @definitions.taking(key) : nil
        taken_value = value ? @definitions.taking(value) : nil
        node.elements.each do |element|
          case element
          when ::Parfe::AST::AssocNode
            key_typed = taken_key ? check(element.key, taken_key, current, context) : synthesize(element.key, current, context)
            hashed = implicit_call(:hash, key_typed, element.key.location, key_typed.locals, context)
            compared = implicit_call(:eql?, key_typed, element.key.location, hashed, context)
            value_typed = taken_value ? check(element.value, taken_value, compared, context) : synthesize(element.value, compared, context)
            current = value_typed.locals
            unless taken_value
              check_enclosed(element.value, value_typed.type, current, context)
            end
            keys << read_element(widen(key_typed.type))
            values << read_element(widen(value_typed.type))
            key_value = key_typed.value
            value_value = value_typed.value
            entries = entries && key_value && value_value ? entries + [[key_value, value_value].freeze].freeze : nil
          when ::Parfe::AST::AssocSplatNode
            splatted = synthesize(element.value, current, context)
            current = splatted.locals
            splatted_key = collection_argument(splatted.type, :Hash, 0) || unknown_type
            splatted_value = collection_argument(splatted.type, :Hash, 1) || unknown_type
            if taken_key && !subtype?(splatted_key, taken_key)
              error("expected `#{taken_key}`, but `#{splatted_key}`", element.location)
            elsif taken_value && !subtype?(splatted_value, taken_value)
              error("expected `#{taken_value}`, but `#{splatted_value}`", element.location)
            end
            keys << read_element(splatted_key)
            values << read_element(splatted_value)
            entries = nil
          end
        end
        if expected && key && value
          return [check_type(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [key, value].freeze, ownership: :fresh), expected, current, node.location), entries].freeze
        end
        if keys.empty?
          error("the type of an empty hash needs an annotation: `{} :: frozen Hash⟨K, V⟩`, or `new Hash⟨K, V⟩()` for one that changes".freeze, node.location)
          return [::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [unknown_type, unknown_type].freeze), locals: current), entries].freeze
        end
        [::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [::Parfe::TypeChecker::Types.union(keys), ::Parfe::TypeChecker::Types.union(values)].freeze), locals: current), entries].freeze
      end

      # `{ name: "a", age: 1 }` against `{ name: String, age: Integer }`
      private def record(node, expected, locals, context)

        current = locals
        given = ::Array.new()
        node.elements.each do |element|
          key = element.is_a?(::Parfe::AST::AssocNode) ? element.key : nil
          if element.is_a?(::Parfe::AST::AssocNode) && key.is_a?(::Parfe::AST::SymbolNode)
            name = key.value
            field = expected.field(name)
            if field
              current = check(element.value, @definitions.taking(field), current, context).locals
              given << name
            else
              error("`#{name}` is not a field of `#{expected}`", key.location)
              current = synthesize(element.value, current, context).locals
            end
          else
            error("a record has symbol keys".freeze, element.location)
          end
        end
        missing = expected.names - given
        unless missing.empty?
          error("the record needs #{missing.map { |name| "`#{name}`" }.join(", ".freeze)}", node.location)
        end
        ::Parfe::TypeChecker::Typed.new(type: expected, locals: current)
      end

      private def range(node, locals, context)

        current = locals
        types = ::Array.new()
        left = node.left
        right = node.right
        first = nil
        if left
          typed = synthesize(left, current, context)
          first = typed
          current = typed.locals
          types << widen(typed.type)
        end
        if right
          typed = synthesize(right, current, context)
          current = typed.locals
          types << widen(typed.type)
          # A range of two ends compares them by `<=>` of the first
          if first
            current = implicit_call(:<=>, first, node.location, current, context)
          end
        else
          # A range without an end has nil as its end
          types << nil_type
        end
        ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Range].freeze, arguments: [::Parfe::TypeChecker::Types.union(types)].freeze), locals: current)
      end

      # `->(x :: Integer) { x + 1 }`, whose parameter types can come from the expected function
      private def lambda_node(node, expected, locals, context)

        parameters = ::Array.new()
        # A lambda has the new objects of the variables that it reads, which are shared from then on
        read = ::Array.new()
        collect_read(node.body, true, read)
        released = release(locals, read, nil)
        inner = escaped(released)
        parameters_node = node.parameters
        if parameters_node
          parameters_node.requireds.each_with_index do |parameter, index|
            if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
              annotation = parameter.type
              expected_parameter = expected ? expected.parameters[index] : nil
              parameter_type =
                if annotation
                  resolve(annotation, context)
                elsif expected_parameter
                  expected_parameter
                else
                  error("the parameter needs its type: `#{parameter.name} :: T`", parameter.name_location)
                  unknown_type
                end
              parameters << parameter_type
              inner = inner.declare(parameter.name, :let, handed(parameter_type))
            end
          end
        end
        # A lambda is a method of its own for `return` and its exceptions, and sees the variables around it without
        # assigning them
        raised = ::Parfe::Shared::Log.new()
        lambda_context = context.with(
          return_type: expected ? expected.return_type : nil, raised: raised, rescued: nil, breaks: nil, nexts: nil, next_type: nil,
          escaping: :lambda, outer: locals.variables.keys, frame: nil, writer: writing_frame(context), rescues: [].freeze, cleanup: [].freeze,
          round_cleanup: [].freeze, loop_invariants: nil, loop_decreasing: nil, keeping: [].freeze, takes: [].freeze, keeps: false, unending: false
        )
        return_type = expected ? expected.return_type : nil
        body = body_statements(node.body, inner, lambda_context, return_type && !return_type.is_a?(::Parfe::TypeChecker::Types::Void) ? return_type : nil)
        exceptions = raised.to_a.map { |exception| exception.type }.uniq
        if expected
          raised.to_a.each do |exception|
            unless expected.raises.any? { |declared| subtype?(exception.type, declared) }
              error("`#{exception.type}` can be raised in the lambda, but `#{expected}` does not raise it", exception.location)
            end
          end
        end
        function = ::Parfe::TypeChecker::Types::Function.new(
          parameters: parameters, self_type: nil, return_type: return_type || widen(body.type), raises: expected ? expected.raises : exceptions
        )
        ::Parfe::TypeChecker::Typed.new(type: function, locals: released)
      end

      # --- Variables

      private def local_write(node, locals, context)

        local = locals.get(node.name)
        unless local
          error("declare `#{node.name}` with `let` or `var`", node.location)
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize(node.value, locals, context).locals)
        end
        if local.kind == :let
          error("`#{node.name}` is `let`, and cannot be assigned", node.location)
        end
        check_outer_assignment(node.name, node.location, context)
        # A variable that only reads does not take the object of an instance variable of `unique T`
        taken = only_read?(local.declared) ? nil : taken_value(node.value, locals, context)
        typed = taken ? check_typed(taken, local.declared, node.location) : check(node.value, local.declared, locals, context)
        value = value_term(typed, node.name.to_s)
        ::Parfe::TypeChecker::Typed.new(type: typed.type, locals: typed.locals.assign(node.name, typed.type, value), value: value)
      end

      # Whether the objects of the type are only read
      private def only_read?(subject)
        classes = members(subject).select { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) }
        !classes.empty? && classes.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :view }
      end

      # The instance variables of `self` and the parameters that the object of the representation which the code gives is
      # of, or nil where the value is not such an object, or the code does not say
      private def value_holders(node, subject, locals, context)
        frame = context.frame
        frame && owned?(subject) ? (holder_of(frame, locals, node, member_classes(subject))).freeze : (nil).freeze
      end

      # The classes that an object of the type can be of
      private def member_classes(subject)
        members(subject).flat_map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? related_classes(member.name) : ([].freeze) }
      end

      private def local_declaration(node, locals, context)

        typed = taken_value(node.value, locals, context) || synthesize(node.value, locals, context)
        target = node.target
        case target
        when ::Parfe::AST::LocalVariableTargetNode
          # An annotated value keeps its literal types: `let state = :open :: :open | :closed`
          declared = node.value.is_a?(::Parfe::AST::AnnotationNode) ? typed.type : widen_declared(typed.type)
          declared_locals = declare_local(target.name, node.kind, declared, typed.locals, target.location)
          assigned = declared_locals.assign(target.name, declared, value_term(typed, target.name.to_s))
          ::Parfe::TypeChecker::Typed.new(type: typed.type, locals: assigned.held(target.name, value_holders(node.value, declared, locals, context)))
        else
          declared_locals = declare_targets(target, node.kind, typed.type, typed.locals)
          ::Parfe::TypeChecker::Typed.new(type: typed.type, locals: tuple_members(target, typed, declared_locals))
        end
      end

      # The variables of `let a, b = pair` of a tuple are its members, which are its elements
      private def tuple_members(node, typed, locals)

        tuple = subtract(typed.type, nil_type)
        value = typed.value
        # The variables of a tuple that can be nil are nil of it
        nilable = members(typed.type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
        contents = tuple.is_a?(::Parfe::TypeChecker::Types::Tuple) && !nilable ? @verifier.model_accessor(tuple, :elements) : nil
        unless tuple.is_a?(::Parfe::TypeChecker::Types::Tuple) && value && contents && node.rights.empty?
          return locals
        end
        current = locals
        elements = ::Parfe::TypeChecker::SMT.sequence_of(contents.read(current, value))
        node.lefts.each_with_index do |target, index|
          local = target.is_a?(::Parfe::AST::LocalVariableTargetNode) && index < tuple.types.size ? current.get(target.name) : nil
          member = local ? local.value : nil
          if member
            current = current.assume(::Parfe::TypeChecker::SMT.equality(member, ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [elements, ::Parfe::TypeChecker::SMT.number(index)].freeze)))
          end
        end
        current
      end

      private def declare_local(name, kind, declared, locals, location)
        if locals.get(name)
          error("`#{name}` is already declared", location)
        end
        locals.declare(name, kind, declared)
      end

      # `let a, b = pair` takes the members of a tuple, or the elements of an array
      private def declare_targets(node, kind, value, locals)

        current = locals
        lefts = node.lefts
        rights = node.rights
        count = lefts.size + rights.size
        # An optional tuple gives optional members
        nilable = members(value).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
        tuple = subtract(value, nil_type)
        lefts.each_with_index do |target, index|
          member = tuple.is_a?(::Parfe::TypeChecker::Types::Tuple) ? tuple.types[index] : collection_argument(value, :Array, 0)
          element = member && nilable ? ::Parfe::TypeChecker::Types.optional(member) : member
          case target
          when ::Parfe::AST::LocalVariableTargetNode, ::Parfe::AST::RequiredParameterNode
            current = declare_local(target.name, kind, widen(element || nil_type), current, target.location)
          when ::Parfe::AST::MultiTargetNode
            current = declare_targets(target, kind, element || unknown_type, current)
          end
        end
        rights.each_with_index do |target, index|
          member = tuple.is_a?(::Parfe::TypeChecker::Types::Tuple) ? tuple.types[tuple.types.size - count + lefts.size + index] : collection_argument(value, :Array, 0)
          element = member && nilable ? ::Parfe::TypeChecker::Types.optional(member) : member
          case target
          when ::Parfe::AST::LocalVariableTargetNode, ::Parfe::AST::RequiredParameterNode
            current = declare_local(target.name, kind, widen(element || nil_type), current, target.location)
          when ::Parfe::AST::MultiTargetNode
            current = declare_targets(target, kind, element || unknown_type, current)
          end
        end
        rest = node.rest
        if rest
          current = declare_local(rest.name, kind, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [collection_argument(value, :Array, 0) || unknown_type].freeze), current, rest.location)
        end
        current
      end

      private def multi_write(node, locals, context)

        typed = synthesize(node.value, locals, context)
        current = typed.locals
        (node.lefts + node.rights).each do |target|
          if target.is_a?(::Parfe::AST::LocalVariableTargetNode)
            local = current.get(target.name)
            if local.nil?
              error("declare `#{target.name}` with `let` or `var`", target.location)
            elsif local.kind == :let
              error("`#{target.name}` is `let`, and cannot be assigned", target.location)
            else
              check_outer_assignment(target.name, target.location, context)
              current = current.reset([target.name].freeze)
            end
          end
        end
        ::Parfe::TypeChecker::Typed.new(type: typed.type, locals: current)
      end

      private def operator_write(node, locals, context)

        target = node.target
        case target
        when ::Parfe::AST::LocalVariableTargetNode
          local = locals.get(target.name)
          unless local
            error("declare `#{target.name}` with `let` or `var`", target.location)
            return synthesize(node.value, locals, context)
          end
          if local.kind == :let
            error("`#{target.name}` is `let`, and cannot be assigned", target.location)
          end
          check_outer_assignment(target.name, target.location, context)
          assigned = operator_value(local.current, node, locals, context, local.value)
          # The target is the new value
          checked = check_typed(assigned, local.declared, target.location)
          value = assigned.value || ::Parfe::TypeChecker::SMT.named(@values.fresh(target.name.to_s, checked.type))
          ::Parfe::TypeChecker::Typed.new(type: checked.type, locals: checked.locals.assign(target.name, checked.type, value), value: value)
        when ::Parfe::AST::InstanceVariableTargetNode
          variable = instance_variable(target.name, target.location, context)
          unless variable
            return synthesize(node.value, locals, context)
          end
          check_instance_variable_kind(variable, target.location, context)
          check_field_assignment(variable, target.location, context)
          if node.operator == :"||" || node.operator == :"&&"
            check_written_object(variable, node.value, context)
          end
          if handing?(variable.type)
            check_not_taken(target.name, locals, target.location)
          end
          # An instance variable of `own T` takes a new object only, and keeps the one it has
          taken = @definitions.taking(variable.type)
          kept = node.operator == :"||" || node.operator == :"&&"
          expected = taken == variable.type && !handing?(variable.type) ? nil : taken
          assigned = operator_value(variable.type, node, locals, context, locals.field(target.name), expected)
          checked = check_typed(assigned, kept ? variable.type : taken, target.location)
          assigned_value = assigned.value || ::Parfe::TypeChecker::SMT.named(@values.fresh(target.name.to_s, checked.type))
          assigned_locals = checked.locals.give_back(target.name).assign_field(target.name, assigned_value, checked.type)
          ::Parfe::TypeChecker::Typed.new(type: stored(checked.type, variable), locals: assigned_locals, value: assigned_value)
        else
          member_write(node, target, locals, context)
        end
      end

      # `a.b += 1` and `h[k] ||= v` call the methods that read and write: `b` and `b=` of `a`, `[]` and `[]=` of `h`.
      # The receiver and the indexes are evaluated once.
      private def member_write(node, target, locals, context)

        receiver_node = target.receiver
        receiver =
          if receiver_node.is_a?(::Parfe::AST::LocalVariableReadNode)
            # A receiver does not take the object of a variable
            local_read(receiver_node, locals)
          elsif receiver_node.is_a?(::Parfe::AST::CallNode)
            call(receiver_node, locals, context, nil)
          else
            synthesize(receiver_node, locals, context)
          end
        current = receiver.locals
        receiver_type = @subtyping.bounded(receiver.type)
        optional = false
        if target.is_a?(::Parfe::AST::CallTargetNode) && target.safe_navigation
          optional = members(receiver_type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
          receiver_type = subtract(receiver_type, nil_type)
        end
        reader = target.is_a?(::Parfe::AST::CallTargetNode) ? target.name : :[]
        writer = target.is_a?(::Parfe::AST::CallTargetNode) ? :"#{target.name}=" : :[]=
        receiver_value = receiver.value
        receiver_type = receiving(receiver_type, reader)
        # The facts can show that the receiver is not the members without the method
        if receiver_value && members(receiver_type).any? { |member| lookup(member, reader).nil? }
          receiver_type = refine(receiver_type, receiver_value, current)
        end
        arguments = target.is_a?(::Parfe::AST::IndexTargetNode) ? target.arguments : ([].freeze)
        types = ::Array.new()
        values = ::Hash.new()
        arguments.each_with_index do |argument, index|
          typed = synthesize(argument, current, context)
          current = typed.locals
          types << typed.type
          value = typed.value
          if value
            values[index] = value
          end
        end
        reported = @diagnostics.size
        written_type = receiving(receiver_type, writer)
        read = call_method(receiver_type, reader, arguments, types, nil, receiver_node, target.location, target.location, current, context, nil, receiver_value, values)
        if read.type.is_a?(::Parfe::TypeChecker::Types::Invalid) || @diagnostics.size > reported
          # The method that writes has the errors of the one that reads, of the receiver and of the indexes
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize(node.value, read.locals, context).locals)
        end
        stored =
          if node.operator == :"||" || node.operator == :"&&"
            # The value at the right is stored only where the member is not there, or is: `h[k] ||= v` writes where
            # `h[k]` is nil or false, and keeps it where it is not
            condition = value_condition(read)
            writing, keeping = node.operator == :"||" ? [condition.falsy, condition.truthy].freeze : [condition.truthy, condition.falsy].freeze
            written = call_method(
              written_type, writer, arguments + [node.value].freeze, types + [nil].freeze, nil, receiver_node, target.location, node.location, writing,
              context, nil, receiver_value, values
            )
            kept = node.operator == :"||" ? truthy_part(read.type) : falsy_part(read.type)
            ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types.union([kept, written.type].freeze), locals: keeping.join(written.locals))
          else
            applied = operator_value(read.type, node, read.locals, context, read.value)
            applied_value = applied.value
            written = call_method(
              written_type, writer, arguments + [node.value].freeze, types + [applied.type].freeze, nil, receiver_node, target.location, node.location,
              applied.locals, context, nil, receiver_value, values
            )
            ::Parfe::TypeChecker::Typed.new(type: applied.type, locals: written.locals, value: optional ? nil : applied_value)
          end
        optional ? stored.with(type: ::Parfe::TypeChecker::Types.optional(stored.type)) : stored
      end

      # The value at the right of `x ||= v` and `x &&= v`, which is of `taken` when the variable takes only such values
      private def operand(node, taken, locals, context)

        taken ? check(node, taken, locals, context) : synthesize(node, locals, context)
      end

      # The value of `x += v`, `x ||= v`, and `x &&= v`
      private def operator_value(current, node, locals, context, receiver_value, taken = nil)

        case node.operator
        when :"||"
          value = operand(node.value, taken, locals, context)
          ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types.union([truthy_part(current), value.type].freeze), locals: value.locals)
        when :"&&"
          value = operand(node.value, taken, locals, context)
          ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types.union([falsy_part(current), value.type].freeze), locals: value.locals)
        else
          value = synthesize(node.value, locals, context)
          argument_value = value.value
          known = ::Hash.new()
          if argument_value
            known[0] = argument_value
          end
          # The receiver is the variable, and not `self`
          target = node.target
          receiver =
            case target
            when ::Parfe::AST::LocalVariableTargetNode
              ::Parfe::AST::LocalVariableReadNode.new(name: target.name, location: target.location)
            when ::Parfe::AST::InstanceVariableTargetNode
              ::Parfe::AST::InstanceVariableReadNode.new(name: target.name, location: target.location)
            when ::Parfe::AST::CallTargetNode
              member_read(target.receiver, target.name, [].freeze, target.safe_navigation, target.location)
            when ::Parfe::AST::IndexTargetNode
              member_read(target.receiver, :[], target.arguments, false, target.location)
            else
              nil
            end
          call_method(current, node.operator, [node.value].freeze, [value.type].freeze, nil, receiver, node.location, node.location, value.locals, context, nil, receiver_value, known)
        end
      end

      # `a.b` of `a.b += 1` and `h[k]` of `h[k] += 1`, which the operator is called on
      private def member_read(receiver, name, arguments, safe_navigation, location); arguments.freeze
        ::Parfe::AST::CallNode.new(
          receiver: receiver, name: name, name_location: location, type_arguments: [].freeze, type_arguments_location: nil, arguments: arguments,
          block: nil, safe_navigation: safe_navigation, location: location
        )
      end

      # A lambda, an escaping block, or the body of `ractor`, which the errors of the code there name
      private def escaping_place(context)
        if context.escaping == :lambda
          "a lambda".freeze
        elsif context.isolated
          "the body of `ractor`".freeze
        else
          "an escaping block".freeze
        end
      end

      # The instance variables of a class are seen only in its own body
      private def instance_variable(name, location, context)
        variable = declared_instance_variable(name, context)
        if variable.nil? && context.isolated
          error("the body of `ractor` runs with the Ractor as `self`, which has no `#{name}`", location)
        elsif variable.nil?
          error("`#{name}` is not declared in the class", location)
        end
        variable
      end

      # The instance variable of the class of the code, or nil
      private def declared_instance_variable(name, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        definition && !context.self_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? definition.instance_variables[name] : nil
      end

      # Whether the type is of an instance variable that hands its object over: `unique T`
      private def handing?(subject)
        members(subject).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :unique }
      end

      # The instance variable of `unique T` that the node reads where its object can be changed in place: not in a lambda or
      # an escaping block, which only read it
      private def handing_variable(node, context)
        unless node.is_a?(::Parfe::AST::InstanceVariableReadNode)
          return nil
        end
        variable = declared_instance_variable(node.name, context)
        variable && handing?(variable.type) && !context.escaping ? variable : nil
      end

      # The value of an instance variable. One of `unique T` is only read as a value: its object stays where it is,
      # until a local variable takes it.
      private def instance_variable_read(node, locals, context)
        variable = instance_variable(node.name, node.location, context)
        unless variable
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: locals)
        end
        check_assigned(node.name, locals, node.location)
        unless handing?(variable.type)
          return ::Parfe::TypeChecker::Typed.new(type: variable.type, locals: locals, value: simple_value(node, locals))
        end
        check_not_taken(node.name, locals, node.location)
        ::Parfe::TypeChecker::Typed.new(type: given(variable.type, :view), locals: locals, value: simple_value(node, locals))
      end

      # The instance variables that `initialize` assigns: those whose types do not take nil, which Ruby gives an
      # instance variable that is not assigned, and `:super`, the call that assigns those of the superclasses
      private def unassigned_at_entry(definition)
        names = definition.instance_variables.values.filter_map { |variable| valued?(variable) ? variable.name : nil }
        inherited_values?(definition) || inherited_invariants?(definition) ? names + [:super].freeze : names
      end

      # Whether the instance variable needs a value from `initialize`: its type does not take nil
      private def valued?(variable)
        members(variable.type).none? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) || member.is_a?(::Parfe::TypeChecker::Types::Unknown) }
      end

      # Whether a superclass has an instance variable that needs a value from its `initialize`
      private def inherited_values?(definition)
        superclass = definition.superclass
        seen = ::Array.new()
        steps = ::Parfe::TypeChecker::Checker::DEPTH
        while steps > 0 && superclass.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && !seen.include?(superclass.name)

          steps -= 1
          seen << superclass.name
          parent = @definitions.class_definition(superclass.name)
          unless parent
            return false
          end
          if parent.instance_variables.values.any? { |variable| valued?(variable) }
            return true
          end
          superclass = parent.superclass
        end
        false
      end

      # Whether a superclass has invariants that the `initialize` of a superclass gives the object, where it is of the
      # program: the methods of the superclasses begin with them, and the code of the class does not assign their
      # instance variables. Where the `initialize` of the superclass is of `extern`, which assigns no instance variable of
      # the program, the invariants hold of the object with nil in all of them, which is proved where they are written.
      private def inherited_invariants?(definition)
        superclass = definition.superclass
        parent = superclass.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @definitions.class_definition(superclass.name) : nil
        unless superclass.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && parent && program_initialize?(parent)
          return false
        end
        @subtyping.ancestors(superclass).any? do |ancestor|
          found = @definitions.class_definition(ancestor.name)
          found ? found.kind == :class && !found.invariants.empty? : false
        end
      end

      # Whether `new` of the class runs an `initialize` of the program, its own or that of a superclass
      private def program_initialize?(definition)
        @subtyping.ancestors(definition.self_type).each do |ancestor|
          found = @definitions.class_definition(ancestor.name)
          initializer = found ? found.methods[:initialize] : nil
          if initializer
            return !extern_method?(initializer)
          end
        end
        false
      end

      # An instance variable whose type takes nil is nil until it is assigned, as Ruby gives it, and the code reads it
      # with its refinements from where the object is made: they hold of nil
      private def check_nil_refinement(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        variable = definition ? definition.instance_variables[node.name] : nil
        if variable.nil? || valued?(variable)
          return
        end
        found = refinements(variable.type)
        if found.empty?
          return
        end
        found.each { |refinement| @verifier.check_refinement(refinement) }
        goal = @verifier.type_fact(@verifier.nil_value, variable.type)
        @verifier.report(@verifier.prove([].freeze, goal), "`#{node.name}` is nil until it is assigned, and nil may not be `#{variable.type}`", node.location)
      end

      # What `initialize` has not done yet: `assigns `@a`, `@b` and calls `super``
      private def unassigned_text(names)
        fields = names.reject { |name| name == :super }.sort
        parts = ::Array.new()
        unless fields.empty?
          parts << "assigns #{fields.map { |name| "`#{name}`" }.join(", ".freeze)}"
        end
        if names.include?(:super)
          parts << "calls `super`".freeze
        end
        parts.join(" and ".freeze)
      end

      # An instance variable has no value until `initialize` assigns it
      private def check_assigned(name, locals, location)
        if locals.unassigned.include?(name)
          error("`#{name}` is read before `initialize` assigns it", location)
        end
      end

      # `self` is not used until `initialize` gives the instance variables their values: the methods of the class, and
      # the objects that are given `self`, read them
      private def check_initialized(locals, used, location)
        unless locals.unassigned.empty?
          error("#{used} before `initialize` #{unassigned_text(locals.unassigned)}", location)
        end
      end

      # An object has one instance variable of a name, which the methods of its class and of the superclasses read and
      # assign: a class does not declare one that a superclass declares
      private def check_inherited_variable(node, context)
        class_name = context.class_name
        unless class_name
          return
        end
        definition = @definitions.class_definition(class_name)
        superclass = definition ? definition.superclass : nil
        seen = ::Array.new()
        steps = ::Parfe::TypeChecker::Checker::DEPTH
        while steps > 0 && superclass.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && !seen.include?(superclass.name)

          steps -= 1
          seen << superclass.name
          parent = @definitions.class_definition(superclass.name)
          if parent && parent.instance_variables.key?(node.name)
            error("`#{node.name}` is an instance variable of `#{parent.name.join("::".freeze)}`, which `#{class_name.join("::".freeze)}` inherits: its objects have one `#{node.name}`", node.location)
            return
          end
          superclass = parent ? parent.superclass : nil
        end
      end

      # The instance variable that the class or a superclass declares
      private def inherited_instance_variable(definition, name)
        current = definition
        seen = ::Array.new()
        steps = ::Parfe::TypeChecker::Checker::DEPTH
        while steps > 0 && current && !seen.include?(current.name)

          steps -= 1
          seen << current.name
          variable = current.instance_variables[name]
          if variable
            return variable
          end
          superclass = current.source
          current = superclass ? @definitions.class_definition(superclass.name) : nil
        end
        nil
      end

      # Whether the method is of a class of `extern`, whose code reads no instance variable of the program
      private def extern_method?(method)
        declaration = @definitions.environment.declaration(method.owner)
        !declaration.nil? && declaration.extern
      end

      # An instance variable of `unique T` whose object a local variable took has no object until it is assigned, and
      # one whose object a method is changing in place is not read in the block of the method
      private def check_not_taken(name, locals, location)
        if locals.taken.include?(name)
          error("`#{name}` has no object: a variable took it, and `#{name}` is not assigned since", location)
        elsif locals.lent.include?(name)
          error("`#{name}` is not read in the block of a method that is changing its object", location)
        end
      end

      # `let tokens = @tokens` takes the object of an instance variable of `unique T`: the variable is the only one
      # that changes it from then on, as the variable of the result of `unique T`, and the instance variable has no
      # object until it is assigned. It is nil for another value, and in a method that does not change the instance
      # variable, which only reads it.
      private def taken_value(node, locals, context)
        variable = taken_variable(node, context)
        unless variable && node.is_a?(::Parfe::AST::InstanceVariableReadNode)
          return nil
        end
        check_assigned(node.name, locals, node.location)
        value = locals.field(node.name)
        if locals.taken.include?(node.name) || locals.lent.include?(node.name)
          check_not_taken(node.name, locals, node.location)
          return ::Parfe::TypeChecker::Typed.new(type: given(variable.type, :view), locals: locals, value: value)
        end
        name = @values.fresh(node.name.to_s.delete_prefix("@".freeze), variable.type)
        family = locals.own_family(node.name)
        if family
          @values.declare_taken(name, family)
        end
        current = value ? locals.assume(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.named(name), value)) : locals
        ::Parfe::TypeChecker::Typed.new(type: variable.type, locals: current.created(name).take(node.name), value: ::Parfe::TypeChecker::SMT.named(name))
      end

      # The instance variable of `unique T` whose object a variable takes where it is given the node: in a method that has
      # the instance variable in its `modifies`, as it assigns it again
      private def taken_variable(node, context)
        variable = handing_variable(node, context)
        frame = context.frame
        unless variable && frame
          return variable
        end
        assigned = frame.initializer || frame.footprint.whole || frame.footprint.fields.include?(variable.name)
        assigned ? variable : nil
      end

      # The instance variables of `unique T` whose objects the code takes, by the nodes that read them
      private def take_sites(value, sites, context, depth = ::Parfe::TypeChecker::Checker::DEPTH)


        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::LocalVariableDeclarationNode, ::Parfe::AST::LocalVariableWriteNode
          taken = value.value
          if taken.is_a?(::Parfe::AST::InstanceVariableReadNode) && taken_variable(taken, context)
            sites << taken
          end
          take_sites(taken, sites, context, depth - 1)
        when ::Array
          value.dup.freeze.each { |element| take_sites(element, sites, context, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          nil
        when ::Data
          value.to_h.each_value { |field| take_sites(field, sites, context, depth - 1) }
        end
      end

      # The names of the instance variables of `unique T` whose objects the code takes
      private def taken_names(value, context)
        sites = ::Array.new()
        take_sites(value, sites, context)
        sites.map { |site| site.name }.uniq
      end

      # A round of a loop or of a block ends with the objects of the instance variables that it took: the next round
      # reads them, and so does the code after it
      private def check_round(locals, context, place, location)

        locals.taken.each do |name|
          if context.takes.include?(name)
            error("`#{name}` has no object #{place}: a variable took it, so assign `#{name}` before", location)
          end
        end
        frame = context.frame
        if frame && context.keeps
          check_invariants(frame, locals, place, location, false, context.unsettled)
        end
      end

      # Whether the loop or the block calls the block of the method. The block changes any field, so what the code
      # knows of the fields where a round begins is the invariants of the class: they hold before the first round, which
      # is checked here, and where each round ends.
      #
      # The same holds of a loop or a block that calls a method of `self` that needs the invariants, which it changes:
      # they hold where each round begins, as they hold where the method of the call returns.
      private def keeps_invariants(node, locals, place, location, context)

        frame = context.frame
        unless frame
          return disturbs?(node, context)
        end
        if calls_block?(node, locals)
          check_invariants(frame, locals, "#{place}, which calls the block of the method", location)
          return true
        end
        called = self_call(node, locals, context)
        if called.nil? && disturbs?(node, context)
          check_invariants(frame, locals, "#{place}, which calls a method of the program", location)
          return true
        end
        unless called
          return false
        end
        check_invariants(frame, locals, "#{place}, which calls `#{called}`", location)
        true
      end

      # The name of a method of `self` that the code calls, which needs the invariants of the class, or nil
      private def self_call(value, locals, context, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return nil
        end
        case value
        when ::Parfe::AST::CallNode
          receiver = value.receiver
          self_type = context.self_type
          if (receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode)) && self_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            running = members(receiving(self_type, value.name)).any? do |member|
              found = lookup(member, value.name)
              !found.nil? && needs_invariants?(found.method, receiver, member, nil, locals, context)
            end
            if running
              return value.name
            end
          end
          value.to_h.values.freeze.each do |field|
            name = self_call(field, locals, context, depth - 1)
            if name
              return name
            end
          end
          nil
        when ::Array
          value.dup.freeze.each do |element|
            name = self_call(element, locals, context, depth - 1)
            if name
              return name
            end
          end
          nil
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          nil
        when ::Data
          value.to_h.values.freeze.each do |field|
            name = self_call(field, locals, context, depth - 1)
            if name
              return name
            end
          end
          nil
        else
          nil
        end
      end

      # The state where a round of a loop or of a block that keeps the invariants begins, and after it
      private def kept_invariants(locals, keeps, context, unsettled = [].freeze); unsettled.freeze

        keeps ? restored(locals, context, unsettled) : locals
      end

      # Where the code of others runs, and where the method ends, the instance variables of `unique T` have their
      # objects: a call that changes something can read them, change their objects, and hand them over
      private def check_taken(locals, place, location)
        locals.taken.each do |name|
          error("`#{name}` has no object #{place}: a variable took it, so assign `#{name}` before", location)
        end
        locals.lent.each do |name|
          error("`#{name}` is in use #{place}: this is the block of a method that is changing its object", location)
        end
      end

      # The value of an assignment to an instance variable is the object that the instance variable has from then on,
      # as the instance variable says it: a new object is of the representation, shared, or only read
      private def stored(subject, variable)
        new?(subject) ? transfer(subject, variable.type) : subject
      end

      private def instance_variable_write(node, locals, context)

        variable = instance_variable(node.name, node.location, context)
        unless variable
          return synthesize(node.value, locals, context)
        end
        check_instance_variable_kind(variable, node.location, context)
        check_field_assignment(variable, node.location, context)
        # The value of an instance variable of `frozen T` is frozen where it is assigned
        typed = check(node.value, ::Parfe::TypeChecker::Types.freezing(@definitions.taking(variable.type)), locals, context)
        check_written_object(variable, node.value, context)
        current = typed.locals
        # The variable of a new object that is stored is what the instance variable says from then on: of the
        # representation, which the method still changes, and not only read as what another object takes
        taken = typed.variable
        before = taken ? locals.get(taken) : nil
        if taken && before && new?(before.current)
          current = current.narrow(taken, transfer(before.current, variable.type))
        end
        value = value_term(typed, node.name.to_s)
        ::Parfe::TypeChecker::Typed.new(type: stored(typed.type, variable), locals: current.give_back(node.name).assigned(node.name).assign_field(node.name, value, typed.type), value: value)
      end

      # A method assigns only the `var` instance variables in its `modifies`, and those that are `untracked`, and an
      # escaping block and a lambda, which run after the method, assign none
      private def check_field_assignment(variable, location, context)
        place = context.escaping
        if place
          error("#{escaping_place(context)} cannot assign `#{variable.name}`", location)
          return
        end
        frame = context.frame
        if frame && variable.kind == :var && !frame.initializer && !frame.footprint.whole && !frame.footprint.fields.include?(variable.name)
          error("`#{frame.method.name}` assigns `#{variable.name}`: add `modifies #{variable.name}`", location)
        end
        if frame && variable.untracked
          record_changes(frame, [variable.name].freeze, location)
        end
      end

      private def check_instance_variable_kind(variable, location, context)
        if variable.kind == :let && context.method_name != :initialize
          error("`#{variable.name}` is `let`, and can be assigned only in `initialize`", location)
        end
      end

      # The class of `Foo`, or the type of the constant
      private def constant(node, context)
        if node.is_a?(::Parfe::AST::ConstantPathNode)
          parent = node.parent
          if parent && !parent.is_a?(::Parfe::AST::ConstantReadNode) && !parent.is_a?(::Parfe::AST::ConstantPathNode)
            error("the namespace of a constant is a constant".freeze, parent.location)
            return invalid
          end
        end
        names, absolute = @definitions.constant_names(node)
        path = @definitions.environment.resolve(names, absolute, context.scopes)
        declaration = path ? @definitions.environment.declaration(path) : nil
        unless path && declaration
          error("cannot find `#{names.join("::".freeze)}`", node.location)
          return invalid
        end
        @definitions.check_visible(path, node.location, context.scopes)
        case declaration.kind
        when :constant
          @definitions.constant(path) || unknown_type
        when :interface
          error("`#{path.join("::".freeze)}` is an interface, which is not a value", node.location)
          invalid
        else
          ::Parfe::TypeChecker::Types::ClassSingleton.new(name: path)
        end
      end

      # --- Control flow

      private def if_node(node, locals, context, expected)


        condition = condition(node.predicate, locals, context)
        then_typed = statements(node.statements, condition.truthy, context, expected)
        subsequent = node.subsequent
        else_typed =
          case subsequent
          when ::Parfe::AST::IfNode
            if_node(subsequent, condition.falsy, context, expected)
          when ::Parfe::AST::ElseNode
            statements(subsequent.statements, condition.falsy, context, expected)
          else
            if expected
              check_type(nil_type, expected, condition.falsy, node.location)
            else
              ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: condition.falsy)
            end
          end
        branches(then_typed, else_typed)
      end

      private def unless_node(node, locals, context, expected)

        condition = condition(node.predicate, locals, context)
        then_typed = statements(node.statements, condition.falsy, context, expected)
        else_clause = node.else_clause
        else_typed = else_clause ? statements(else_clause.statements, condition.truthy, context, expected) : ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: condition.truthy)
        branches(then_typed, else_typed)
      end

      # The branches meet: a branch that does not return leaves no variables. The value is the value of the branch.
      private def branches(first, second)
        first_type = first.type
        second_type = second.type
        joined_type = ::Parfe::TypeChecker::Types.union([first_type, second_type].freeze)
        if first_type.is_a?(::Parfe::TypeChecker::Types::Bottom)
          return ::Parfe::TypeChecker::Typed.new(type: joined_type, locals: second.locals, value: second.value)
        end
        if second_type.is_a?(::Parfe::TypeChecker::Types::Bottom)
          return ::Parfe::TypeChecker::Typed.new(type: joined_type, locals: first.locals, value: first.value)
        end
        first_value = first.value
        second_value = second.value
        unless first_value && second_value
          return ::Parfe::TypeChecker::Typed.new(type: joined_type, locals: first.locals.join(second.locals))
        end
        if first_value == second_value
          return ::Parfe::TypeChecker::Typed.new(type: joined_type, locals: first.locals.join(second.locals), value: first_value)
        end
        merged = ::Parfe::TypeChecker::SMT.named(@values.fresh("branch".freeze, joined_type))
        joined = first.locals.assume(::Parfe::TypeChecker::SMT.equality(merged, first_value)).join(second.locals.assume(::Parfe::TypeChecker::SMT.equality(merged, second_value)))
        # The value is of an object that the method created where each branch created it
        if first.locals.created?(first_value) && second.locals.created?(second_value)
          joined = joined.created(merged.name)
        end
        ::Parfe::TypeChecker::Typed.new(type: joined_type, locals: joined, value: merged)
      end

      private def case_node(node, locals, context, expected)

        subject_node = node.predicate
        current = locals
        subject = nil
        subject_value = nil
        if subject_node
          typed = synthesize(subject_node, current, context)
          current = typed.locals
          subject = typed.type
          subject_value = typed.value
        end
        variable = subject_node.is_a?(::Parfe::AST::LocalVariableReadNode) ? subject_node.name : nil
        # The facts narrow `self`, which is not a variable, and is one object as a variable is one value
        settled = !variable.nil? || subject_node.is_a?(::Parfe::AST::SelfNode)
        remaining = subject
        joined = nil
        node.conditions.each do |clause|
          branch = current
          narrowed = ::Array.new()
          tests = ::Array.new()
          clause.conditions.each do |when_condition|
            typed = subject_node ? synthesize(when_condition, branch, context) : condition(when_condition, branch, context).truthy.then { |truthy| ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: truthy) }
            branch = typed.locals
            # `when x` calls `x === subject`
            if subject_node
              branch = implicit_call(:===, typed, when_condition.location, branch, context)
            end
            checked = typed.type
            if subject_node && function?(checked)
              trust_function(when_condition.location, context)
            end
            tested = tested_class(when_condition, checked, context)
            if tested && subject
              narrowed << intersect(subject, tested)
            elsif when_condition.is_a?(::Parfe::AST::NilNode) && subject
              narrowed << intersect(subject, nil_type)
            end
            tests << (subject_value ? when_test(when_condition, checked, subject_value, context) : nil)
          end
          if settled && narrowed.size == clause.conditions.size && !narrowed.empty?
            if variable
              branch = branch.narrow(variable, ::Parfe::TypeChecker::Types.union(narrowed))
            end
            current_remaining = remaining
            if current_remaining
              remaining = clause.conditions.reduce(current_remaining) { |rest, when_condition| subtract_class(rest, when_condition, context) }
            end
          end
          # The branch knows that one of its conditions holds, and the clauses after it that none of them held
          found_tests = tests.filter_map { |test| test }
          if !tests.empty? && found_tests.size == tests.size
            branch = branch.assume(::Parfe::TypeChecker::SMT.disjunction(found_tests.map { |test| test.fact }))
          end
          tests.each do |test|
            if test && test.exact
              current = current.assume(::Parfe::TypeChecker::SMT.negation(test.fact))
            end
          end
          typed = statements(clause.statements, branch, context, expected)
          previous = joined
          joined = previous ? branches(previous, typed) : typed
        end
        else_clause = node.else_clause
        else_locals = variable && remaining ? current.narrow(variable, remaining) : current
        # The `when`s cover every member of the subject, and the case without `else` does not return nil
        exhaustive = settled && remaining.is_a?(::Parfe::TypeChecker::Types::Bottom)
        else_typed =
          if else_clause
            statements(else_clause.statements, else_locals, context, expected)
          elsif exhaustive
            ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Bottom.new(), locals: else_locals)
          elsif expected
            check_type(nil_type, expected, else_locals, node.location)
          else
            ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: else_locals)
          end
        previous = joined
        previous ? branches(previous, else_typed) : else_typed
      end

      # What `when x` says of the value of the subject where `x === subject` holds: of a class, that the value is an
      # instance of it, and of nil, `true`, `false`, and a symbol, that the value is it. `exact` says that it does not hold
      # where `x === subject` does not, as of a class that its constant names, and not of another value of a class, as
      # `self` of a class method, which can be a class that inherits the class of its type. It is nil of another value,
      # as an integer, whose `===` is `==`, which takes a float of the same value too.
      #
      # `self.class` is so too: an object of the class of `self` is what the type of `self` says.
      private def when_test(condition, checked, value, context)

        case condition
        when ::Parfe::AST::NilNode, ::Parfe::AST::TrueNode, ::Parfe::AST::FalseNode, ::Parfe::AST::SymbolNode
          constant = simple_value(condition, ::Parfe::TypeChecker::Locals.empty(@values))
          constant ? ::Parfe::TypeChecker::WhenTest.new(fact: ::Parfe::TypeChecker::SMT.equality(value, constant), exact: true) : nil
        else
          path = class_constant(condition, context)
          if path
            ::Parfe::TypeChecker::WhenTest.new(fact: @verifier.instance_of(path, value), exact: true)
          else
            tested = tested_class(condition, checked, context)
            tested ? ::Parfe::TypeChecker::WhenTest.new(fact: @verifier.type_fact(value, tested), exact: false) : nil
          end
        end
      end

      # The class whose instances the value of the node, of the type `checked`, is a test of, in `when` and `is_a?`: a
      # class, or `self.class` of the class or the module of `self`, whose class can be one that inherits it or mixes it
      # in. It is nil of another value.
      private def tested_class(node, checked, context)
        if checked.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
          return ::Parfe::TypeChecker::Types::ClassInstance.new(name: checked.name, arguments: [].freeze)
        end
        self_type = context.self_type
        unless node.is_a?(::Parfe::AST::CallNode) && node.name == :class && node.arguments.empty? && self_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return nil
        end
        running = members(receiving(self_type, :class)).map { |member| lookup(member, :class) }
        of_self = node.receiver.nil? || node.receiver.is_a?(::Parfe::AST::SelfNode)
        of_self && running.all? { |found| found ? found.method.owner == [:Object].freeze : false } ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: self_type.name, arguments: [].freeze) : nil
      end

      # The type without the instances of the class of `when C`, and without nil of `when nil`
      private def subtract_class(subject, condition, context)
        if condition.is_a?(::Parfe::AST::NilNode)
          return subtract(subject, nil_type)
        end
        if condition.is_a?(::Parfe::AST::ConstantReadNode) || condition.is_a?(::Parfe::AST::ConstantPathNode)
          checked = constant(condition, context)
          if checked.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
            return subtract(subject, ::Parfe::TypeChecker::Types::ClassInstance.new(name: checked.name, arguments: [].freeze))
          end
        end
        subject
      end

      private def loop_node(condition_node, body, contract, until_loop, location, locals, context)

        # The variables and the instance variables assigned in the loop have their declared types and unknown values in
        # it and after it, with the facts of the loop invariants
        assigned = assigned_names(body) + assigned_names(condition_node)
        fields = assigned_fields([condition_node, body].freeze, context)
        invariants = contract.filter_map { |clause| clause.is_a?(::Parfe::AST::InvariantNode) ? clause : nil }.freeze
        invariants.each { |clause| translate(clause.formula, state_scope(locals, type_context(context)), ::Parfe::Shared::Table.new(), true) }
        check_loop_invariants(invariants, locals, "before the loop".freeze, context)
        # A new object that a round gives is shared, so that the next rounds do not give it again as a new one
        read = ::Array.new()
        collect_read([condition_node, body].freeze, false, read)
        changes = changes_of([condition_node, body].freeze, assigned, locals, context)
        entry = forget_changes(release(locals, read, nil).reset(assigned).havoc_fields(fields), changes)
        keeps = keeps_invariants([condition_node, body].freeze, locals, "before the loop".freeze, condition_node.location, context)
        entry = kept_invariants(entry, keeps, context)
        # What a block around keeps is as it was before the loop where a round begins, as each round keeps it
        kept = context.keeping.map do |keeping|
          keeping.with(pairs: kept_state(keeping.bound, locals).map { |family, object| ([family, object, locals.read(family, object)].freeze) })
        end
        kept.each do |keeping|
          keeping.pairs.each { |family, object, value| entry = entry.assume(::Parfe::TypeChecker::SMT.equality(entry.read(family, object), value)) }
        end
        invariants.each do |clause|
          term = translate(clause.formula, state_scope(entry, type_context(context)), ::Parfe::Shared::Table.new(), false)
          if term
            entry = entry.assume(term)
          end
        end
        condition = condition(condition_node, entry, context)
        round = until_loop ? condition.falsy : condition.truthy
        breaks = ::Parfe::Shared::Log.new()
        takes = taken_names([condition_node, body].freeze, context)
        loop_context = context.with(
          breaks: breaks, nexts: nil, next_type: nil, round_cleanup: [].freeze, loop_invariants: invariants,
          loop_decreasing: loop_decreasing(contract, round, location, context), keeping: kept, held: context.held + locals.variables.keys,
          takes: takes, keeps: keeps, unsettled: [].freeze
        )
        body_typed = statements(body, round, loop_context, nil)
        unless body_typed.type.is_a?(::Parfe::TypeChecker::Types::Bottom)
          check_loop_invariants(invariants, body_typed.locals, "at the end of the loop".freeze, context)
          check_loop_decreases(body_typed.locals, loop_context, "at the end of the loop".freeze)
          check_round(body_typed.locals, loop_context, "at the end of the loop".freeze, body ? body.location : condition_node.location)
          check_keeping(body_typed.locals, loop_context.keeping, "at the end of the loop".freeze, location)
        end
        # A loop is nil, or the value of a `break`, which leaves it in any round with the state where it is, where the
        # invariants of the loop need not hold
        finished = until_loop ? condition.truthy : condition.falsy
        broken = breaks.to_a
        left = broken.reduce(finished) { |joined, typed| joined.join(typed.locals) }
        ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types.union(([nil_type].freeze) + broken.map { |typed| typed.type }), locals: left)
      end

      # `break` gives the value of the loop or of the call with the block. In a lambda, it returns from the lambda.
      private def break_node(node, locals, context)

        value = node.value
        breaks = context.breaks
        if breaks.nil? && context.escaping == :lambda
          returned = jump_value(value, context.return_type, node.location, locals, context)
          after_cleanup(returned.locals, context.cleanup, "`break`".freeze, node.location)
          return to_bottom(returned)
        end
        typed = value ? synthesize(value, locals, context) : ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        if value
          check_enclosed(value, typed.type, typed.locals, context)
        end
        # The round ends after the `ensure` clauses that `break` leaves through
        left = after_cleanup(typed.locals, context.round_cleanup, "`break`".freeze, node.location)
        if left
          check_round(left, context, "at `break`".freeze, node.location)
          # The round of the innermost block, and not of a loop in it, leaves the method that calls the block
          running = context.nexts ? context.cleanup[-1 - context.round_cleanup.size] : nil
          if running.is_a?(::Parfe::TypeChecker::Running)
            check_keeping(left, running.keeping, "at `break`".freeze, node.location)
          end
        end
        if breaks
          # A `break` whose `ensure` clauses do not end does not leave
          if left
            breaks << ::Parfe::TypeChecker::Typed.new(type: typed.type, locals: left)
          end
        elsif context.escaping == :block
          error("#{escaping_place(context)} cannot `break`", node.location)
        else
          error("`break` is outside a loop or a block".freeze, node.location)
        end
        ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Bottom.new(), locals: typed.locals)
      end

      # `next` gives a value of the block, and starts the next round of a loop. In a lambda, it returns from the lambda.
      private def next_node(node, locals, context)

        value = node.value
        nexts = context.nexts
        if nexts.nil? && context.breaks.nil? && context.escaping == :lambda
          returned = jump_value(value, context.return_type, node.location, locals, context)
          after_cleanup(returned.locals, context.cleanup, "`next`".freeze, node.location)
          return to_bottom(returned)
        end
        if nexts.nil? && context.breaks.nil?
          error("`next` is outside a loop or a block".freeze, node.location)
        end
        typed = jump_value(value, context.next_type, node.location, locals, context)
        if nexts && value
          nexts << typed.type
        end
        # The round ends after the `ensure` clauses that `next` leaves through
        left = after_cleanup(typed.locals, context.round_cleanup, "`next`".freeze, node.location)
        invariants = context.loop_invariants
        if left && invariants && nexts.nil?
          check_loop_invariants(invariants, left, "at `next`".freeze, context)
          check_loop_decreases(left, context, "at `next`".freeze)
        end
        if left
          check_round(left, context, "at `next`".freeze, node.location)
          check_keeping(left, context.keeping, "at `next`".freeze, node.location)
        end
        to_bottom(typed)
      end

      # The value of `break` and `next`, checked against the expected type
      private def jump_value(value, expected, location, locals, context)

        if value
          return expected && !expected.is_a?(::Parfe::TypeChecker::Types::Void) ? check(value, expected, locals, context) : synthesize(value, locals, context)
        end
        if expected && !expected.is_a?(::Parfe::TypeChecker::Types::Void) && !subtype?(nil_type, expected)
          error("expected `#{expected}`, but nil", location)
        end
        ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: locals)
      end

      # The jump does not return
      private def to_bottom(typed)
        ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Bottom.new(), locals: typed.locals)
      end

      private def return_node(node, locals, context)

        if context.escaping == :block
          error("#{escaping_place(context)} cannot `return`", node.location)
        end
        value = node.value
        return_type = context.return_type
        current = locals
        returned = @verifier.nil_value
        if value
          typed = return_type ? check(value, return_type, locals, context) : synthesize(value, locals, context)
          current = typed.locals
          returned = typed.value
        elsif return_type && !return_type.is_a?(::Parfe::TypeChecker::Types::Void) && !subtype?(nil_type, return_type)
          error("expected `#{return_type}`, but `return` returns nil", node.location)
        end
        # The method returns after the `ensure` clauses that `return` leaves through, unless one of them leaves
        left = after_cleanup(current, context.cleanup, "`return`".freeze, node.location)
        frame = context.frame
        if left && frame && context.escaping.nil?
          check_exit(frame, left, returned, node.location)
        end
        ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Bottom.new(), locals: current)
      end

      private def begin_node(node, locals, context, expected)

        else_clause = node.else_clause
        ensure_clause = node.ensure_clause
        raised_count = context.raised.size
        # The body and the clauses run in the context of the `ensure` clause, which runs where they are left
        cleanup = ensure_clause ? [::Parfe::TypeChecker::Cleanup.new(clause: ensure_clause, context: context, variables: locals.variables.keys, found: ::Parfe::Shared::Log.new())].freeze : ([].freeze)
        clause_context = context.with(cleanup: context.cleanup + cleanup, round_cleanup: context.round_cleanup + cleanup)
        # The exceptions of the body that no clause rescues go out of the `begin`
        raised = ::Parfe::Shared::Log.new()
        rescues = node.rescue_clauses.flat_map { |clause| rescued_classes(clause, context) }
        # The body can stop midway where a clause rescues or runs after it, with the instance variable of `unique T`
        # and the variable that took its object
        unless node.rescue_clauses.empty? && ensure_clause.nil?
          sites = ::Array.new()
          take_sites(node.statements, sites, context)
          sites.each do |site|
            error("`#{site.name}` is taken in a body with `rescue` or `ensure`, which can stop before `#{site.name}` is assigned", site.location)
          end
        end
        stopping = node.rescue_clauses.empty? && ensure_clause.nil? ? context.held : context.held + locals.variables.keys
        body_context = clause_context.with(raised: raised, rescues: context.rescues + rescues, held: stopping)
        body = statements(node.statements, locals, body_context, else_clause ? nil : expected)
        typed = else_clause ? statements(else_clause.statements, body.locals, clause_context, expected) : body
        # A rescue clause starts with the variables before the body, which may have stopped anywhere: a new object that
        # the body gives is only read in the clause
        read = ::Array.new()
        collect_read(node.statements, false, read)
        assigned = assigned_names(node.statements)
        released = release(locals, read, :view).reset(assigned).havoc_fields(assigned_fields(node.statements, context))
        changed_locals = forget_changes(released, changes_of(node.statements, assigned, locals, context))
        rescue_locals = disturbs?(node.statements, context) ? disturbed(changed_locals, context) : changed_locals
        rescued_types = ::Array.new()
        node.rescue_clauses.each do |clause|
          exceptions = ::Array.new()
          clause.exceptions.each do |exception|
            exception_typed = synthesize(exception, rescue_locals, context)
            members(exception_typed.type).each do |member|
              if member.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
                rescued = ::Parfe::TypeChecker::Types::ClassInstance.new(name: member.name, arguments: [].freeze)
                check_rescued(rescued, exception.location)
                exceptions << rescued
              else
                element = collection_argument(member, :Array, 0)
                if element.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
                  rescued = ::Parfe::TypeChecker::Types::ClassInstance.new(name: element.name, arguments: [].freeze)
                  check_rescued(rescued, exception.location)
                  exceptions << rescued
                else
                  error("`rescue` takes exception classes".freeze, exception.location)
                end
              end
            end
          end
          exception_type = exceptions.empty? ? class_type(:StandardError) : ::Parfe::TypeChecker::Types.union(exceptions)
          rescued_types << exception_type
          # A clause of the exceptions of the program starts where the body raises them
          clause_locals = raise_locals(exception_type, raised.to_a, locals, read) || rescue_locals
          reference = clause.reference
          if reference
            clause_locals = declare_local(reference.name, :let, exception_type, clause_locals, reference.location)
          end
          typed = branches(typed, statements(clause.statements, clause_locals, clause_context.with(rescued: exception_type), expected))
        end
        raised.to_a.each do |exception|
          unless rescued_types.any? { |rescued| subtype?(exception.type, rescued) }
            context.raised << exception
          end
        end
        if ensure_clause
          ensured = statements(ensure_clause.statements, typed.locals, context, nil)
          cleanup.each { |left| report_cleanup(left) }
          # An exception leaves the body and the clauses through the `ensure` clause, which changes the state, and the
          # clause raises one from any of the states that it runs with
          forget_states(context.raised, raised_count)
          # A clause that does not reach its end, as one that returns, leaves the `begin`
          return ensured.type.is_a?(::Parfe::TypeChecker::Types::Bottom) ? to_bottom(ensured) : typed.with(locals: ensured.locals)
        end
        typed
      end

      # The state after what the code leaves through, the innermost first. An `ensure` clause runs from the state where
      # the code leaves, with the variables from before its `begin`. The block of a call is left with the invariants of
      # the class where the call needs them, as a round of it ends, and with the objects that the block keeps, where the
      # method says what holds where its block leaves it. The method of the call, which is left too, can change what it
      # changes: it runs its own `ensure` clauses, and `method_left` gives the state after it. The state is nil when a clause does not reach its end,
      # as one that raises or returns, so the code does not leave as it would. `how` says how the code leaves at the
      # location, for the errors of the clauses, which are reported where their `begin` ends. The exceptions that a
      # clause raises are those of its `begin`, as the ones that it raises after the end of the body.
      private def after_cleanup(locals, cleanups, how, location); cleanups.freeze

        current = locals
        cleanups.reverse_each do |cleanup|
          if current
            case cleanup
            when ::Parfe::TypeChecker::Cleanup
              visible = current.with(variables: current.variables.select { |name, _local| cleanup.variables.include?(name) })
              count = @diagnostics.size
              typed = statements(cleanup.clause.statements, visible, cleanup.context, nil)
              by = "#{how} in line #{location.start_line}".freeze
              @diagnostics.truncate(count).each { |diagnostic| cleanup.found << ::Parfe::TypeChecker::Left.new(diagnostic: diagnostic, by: by) }
              current = typed.type.is_a?(::Parfe::TypeChecker::Types::Bottom) ? nil : typed.locals
            when ::Parfe::TypeChecker::Running
              frame = cleanup.context.frame
              if frame && cleanup.keeps
                check_invariants(frame, current, "where the block is left".freeze, location, false, cleanup.unsettled)
              end
              check_keeping(current, cleanup.keeping, "where the block is left".freeze, location)
              current = method_left(current, cleanup.families, cleanup.leaving)
              if cleanup.keeps
                # The methods of `self` that the call runs keep the invariants where the block leaves them too
                current = restored(current, cleanup.context, cleanup.unsettled)
              end
            end
          end
        end
        current
      end

      # The state where a call is left by its block, from the state where the block leaves: the method can have changed
      # `families`, and what it says of its block that leaves it, `blk leaves ensures φ`, holds
      private def method_left(locals, families, leaving); families.freeze

        current = locals.havoc_families(families)
        node = leaving ? leaving.method.node : nil
        type_context = leaving ? leaving.method.type_context : nil
        unless leaving && leaving.known && node && type_context
          return current
        end
        scope = ::Parfe::TypeChecker::SpecScope.new(
          variables: leaving.parameters, receiver: leaving.receiver, state: leaving.entry, post: current, result: nil,
          type_context: type_context, narrowed: {}.freeze
        )
        node.contract.each do |clause|
          term = clause.is_a?(::Parfe::AST::LeavesNode) ? translate(clause.formula, scope, ::Parfe::Shared::Table.new(), false) : nil
          if term
            current = current.assume(term)
          end
        end
        current
      end

      # What the exception leaves through: the `ensure` clauses and the blocks inside the `rescue` clause that takes it
      private def left_through(exception, context)
        inner = context.cleanup.reverse.take_while do |cleanup|
          context.rescues.drop(cleanup.context.rescues.size).none? { |rescued| subtype?(exception, rescued) }
        end
        inner.reverse
      end

      # The errors of the `ensure` clause where it runs after the code has left. An error that the clause has after the
      # end of its body too is reported once, and so is one of two ways to leave.
      private def report_cleanup(cleanup)
        cleanup.found.to_a.each do |left|
          diagnostic = left.diagnostic
          failed_part = failed_proof(diagnostic.message)
          known = @diagnostics.to_a.any? { |reported| reported.location == diagnostic.location && failed_proof(reported.message) == failed_part }
          unless known
            # How the code has left is said once, before the values
            failed, values = diagnostic.message.split(::Parfe::TypeChecker::Verifier::VALUES_MARK, 2)
            if failed.nil? || failed.include?(::Parfe::TypeChecker::Checker::CLEANUP_MARK)
              error(diagnostic.message, diagnostic.location)
            else
              shown = values ? "#{::Parfe::TypeChecker::Verifier::VALUES_MARK}#{values}" : "".freeze
              error("#{failed}#{::Parfe::TypeChecker::Checker::CLEANUP_MARK}#{left.by}#{shown}", diagnostic.location)
            end
          end
        end
      end

      # The message without the values of a counterexample and how the code has left
      private def failed_proof(message)
        (message.split(::Parfe::TypeChecker::Verifier::VALUES_MARK, 2)[0] || "".freeze).split(::Parfe::TypeChecker::Checker::CLEANUP_MARK, 2)[0] || "".freeze
      end

      # The state where a `rescue` clause of the exceptions starts: one of the states where the body raises them, with
      # the variables from before the body. It is known for the checked exceptions of the classes of the program, which
      # are raised by `raise` and by the calls that declare them only, and when each of those tells its state. A new
      # object that the body gives is only read in the clause.
      private def raise_locals(exception_type, raised, locals, read)
        classes = members(exception_type)
        owned = classes.all? do |member|
          declaration = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @definitions.environment.declaration(member.name) : nil
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && checked?(member) && !declaration.nil? && !declaration.extern
        end
        unless owned
          return nil
        end
        joined = nil
        raised.each do |exception|
          if classes.any? { |member| subtype?(exception.type, member) || subtype?(member, exception.type) }
            state = exception.locals
            unless state
              return nil
            end
            outer = state.with(variables: state.variables.select { |name, _local| locals.variables.key?(name) })
            joined = joined ? joined.join(outer) : outer
          end
        end
        joined ? release(joined, read, :view) : nil
      end

      # The exceptions recorded from the index leave the block of a call, and the method of the call, which can have
      # changed what it changes
      private def leave_call(raised, index, during, context)

        unless during && during.receiver
          forget_states(raised, index)
          return
        end
        (index...raised.size).each do |position|
          exception = raised.fetch(position)
          state = exception.locals
          left = state ? method_left(state, during.families, during.leaving) : nil
          raised.replace(position, exception.with(locals: left && during.keeps ? disturbed(left, context) : left))
        end
      end

      # The exceptions recorded from the index leave through code that changes the state where they were raised
      private def forget_states(raised, index)
        (index...raised.size).each do |position|
          raised.replace(position, raised.fetch(position).with(locals: nil))
        end
      end

      # A `rescue` clause takes the checked exceptions only: one that is not checked passes it, so the code after
      # it does not see the objects that a method left midway. `rescue StandardError` and `rescue Exception` take
      # the checked ones.
      private def check_rescued(exception, location)
        unless checked?(exception) || subtype?(class_type(:StandardError), exception)
          error("`#{exception}` is not checked: `rescue` takes the checked exceptions", location)
        end
      end

      # The classes of the exceptions that a `rescue` clause takes, read without errors: a clause without them takes
      # `StandardError`
      private def rescued_classes(clause, context)
        if clause.exceptions.empty?
          return [class_type(:StandardError)].freeze
        end
        (clause.exceptions.filter_map do |exception|
          path = class_constant(exception, context)
          path ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze) : nil
        end).freeze
      end

      # The names of the local variables that the code assigns
      private def assigned_names(node)
        names = ::Array.new()
        collect_assigned(node, names)
        names.uniq
      end

      private def collect_assigned(value, names, depth = ::Parfe::TypeChecker::Checker::DEPTH)


        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::LocalVariableWriteNode
          names << value.name
          collect_assigned(value.value, names, depth - 1)
        when ::Parfe::AST::LocalVariableTargetNode
          # `a` of `a += 1`, of `a, *b = xs`, and of `let a = 1`, which declares a variable that has no value before
          names << value.name
        when ::Array
          value.dup.freeze.each { |element| collect_assigned(element, names, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          nil
        when ::Data
          value.to_h.each_value { |field| collect_assigned(field, names, depth - 1) }
        end
      end

      # --- Conditions

      # The variables when the condition is true and false
      private def condition(node, locals, context)


        case node
        when ::Parfe::AST::LocalVariableReadNode
          local = locals.get(node.name)
          unless local
            error("`#{node.name}` is not declared", node.location)
            return ::Parfe::TypeChecker::Condition.new(type: invalid, truthy: locals, falsy: locals)
          end
          truthy = @verifier.truthy(local.value)
          ::Parfe::TypeChecker::Condition.new(
            type: local.current,
            truthy: locals.narrow(node.name, truthy_part(local.current)).assume(truthy),
            falsy: locals.narrow(node.name, falsy_part(local.current)).assume(::Parfe::TypeChecker::SMT.negation(truthy))
          )
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          if body && body.body.size == 1
            return condition(body.body.fetch(0), locals, context)
          end
          value_condition(synthesize(node, locals, context))
        when ::Parfe::AST::AndNode
          left = condition(node.left, locals, context)
          right = condition(node.right, left.truthy, context)
          ::Parfe::TypeChecker::Condition.new(type: ::Parfe::TypeChecker::Types.union([falsy_part(left.type), right.type].freeze), truthy: right.truthy, falsy: left.falsy.join(right.falsy))
        when ::Parfe::AST::OrNode
          left = condition(node.left, locals, context)
          right = condition(node.right, left.falsy, context)
          ::Parfe::TypeChecker::Condition.new(type: ::Parfe::TypeChecker::Types.union([truthy_part(left.type), right.type].freeze), truthy: left.truthy.join(right.truthy), falsy: right.falsy)
        when ::Parfe::AST::CallNode
          call_condition(node, locals, context)
        else
          value_condition(synthesize(node, locals, context))
        end
      end

      # The facts that the value is truthy and falsy
      private def value_condition(typed)
        value = typed.value
        unless value
          return ::Parfe::TypeChecker::Condition.new(type: typed.type, truthy: typed.locals, falsy: typed.locals)
        end
        truthy = @verifier.truthy(value)
        ::Parfe::TypeChecker::Condition.new(type: typed.type, truthy: typed.locals.assume(truthy), falsy: typed.locals.assume(::Parfe::TypeChecker::SMT.negation(truthy)), value: value)
      end

      # `!x`, `x.nil?`, and `x.is_a?(C)` narrow `x`
      private def call_condition(node, locals, context)

        receiver = node.receiver
        if receiver && node.name == :! && node.arguments.empty?
          inner = condition(receiver, locals, context)
          return ::Parfe::TypeChecker::Condition.new(type: ::Parfe::TypeChecker::Types::Bool.new(), truthy: inner.falsy, falsy: inner.truthy)
        end
        typed = synthesize(node, locals, context)
        base = value_condition(typed)
        if receiver.is_a?(::Parfe::AST::LocalVariableReadNode)
          local = typed.locals.get(receiver.name)
          if local
            if node.name == :nil? && node.arguments.empty? && !node.safe_navigation
              return ::Parfe::TypeChecker::Condition.new(
                type: typed.type,
                truthy: base.truthy.narrow(receiver.name, intersect(local.current, nil_type)),
                falsy: base.falsy.narrow(receiver.name, subtract(local.current, nil_type))
              )
            end
            argument = node.arguments[0]
            if (node.name == :is_a? || node.name == :kind_of? || node.name == :instance_of?) && node.arguments.size == 1 && argument
              checked = synthesize(argument, typed.locals, context).type
              instance_type = tested_class(argument, checked, context)
              if instance_type
                # An object of a class that inherits the class is not an instance of it, and `self` of a class method, or
                # another value of a class, can be a class that inherits the class of its type
                exact = node.name != :instance_of? && !class_constant(argument, context).nil?
                falsy = exact ? base.falsy.narrow(receiver.name, subtract(local.current, instance_type)) : base.falsy
                return ::Parfe::TypeChecker::Condition.new(type: typed.type, truthy: base.truthy.narrow(receiver.name, intersect(local.current, instance_type)), falsy: falsy)
              end
            end
          end
        end
        base
      end

      # `a && b` and `a || b`, whose right side is checked against the expected type. The value is the value of the side
      # that it returns.
      private def logical(node, locals, context, expected)

        left = condition(node.left, locals, context)
        and_node = node.is_a?(::Parfe::AST::AndNode)
        right_locals = and_node ? left.truthy : left.falsy
        right = expected ? check(node.right, expected, right_locals, context) : synthesize(node.right, right_locals, context)
        left_type = and_node ? falsy_part(left.type) : truthy_part(left.type)
        left_locals = and_node ? left.falsy : left.truthy
        source = node.left
        # The new object of a call or of `new` is the value, which no variable has: the result of a method that returns
        # `self` of a variable is only read already
        if new?(left_type) && !source.is_a?(::Parfe::AST::CallNode) && !source.is_a?(::Parfe::AST::NewNode)
          # The value of `xs || ys` that is `xs` is the new object of the variable, which goes where the value does, as
          # where the variable is read. The new object of another expression, which a variable can have, is only read.
          local = source.is_a?(::Parfe::AST::LocalVariableReadNode) ? left_locals.get(source.name) : nil
          if local && source.is_a?(::Parfe::AST::LocalVariableReadNode) && expected
            left_locals = left_locals.narrow(source.name, transfer(local.current, expected))
          elsif local && source.is_a?(::Parfe::AST::LocalVariableReadNode)
            left_type = given(left_type, nil)
            left_locals = left_locals.narrow(source.name, given(local.current, nil))
          else
            left_type = given(left_type, :view)
          end
        end
        returned = ::Parfe::TypeChecker::Typed.new(type: left_type, locals: left_locals, value: left.value || simple_value(node.left, locals) || only_value(left_type))
        branches(returned, right)
      end

      # The value of a type that has one only: `true` is what `a && b || c` returns where its left side is true
      private def only_value(subject)
        case subject
        when ::Parfe::TypeChecker::Types::Nil
          @verifier.nil_value
        when ::Parfe::TypeChecker::Types::Literal
          value = subject.value
          value == true ? @verifier.true_value : (value == false ? @verifier.false_value : nil)
        else
          nil
        end
      end

      # Without `nil` and `false`
      private def truthy_part(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).filter_map do |member|
          case member
          when ::Parfe::TypeChecker::Types::Nil
            nil
          when ::Parfe::TypeChecker::Types::Literal
            member.value == false ? nil : member
          when ::Parfe::TypeChecker::Types::Bool
            ::Parfe::TypeChecker::Types::Literal.new(value: true)
          else
            member
          end
        end)
      end

      # Only `nil` and `false`
      private def falsy_part(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).filter_map do |member|
          case member
          when ::Parfe::TypeChecker::Types::Nil
            member
          when ::Parfe::TypeChecker::Types::Literal
            member.value == false ? member : nil
          when ::Parfe::TypeChecker::Types::Bool
            ::Parfe::TypeChecker::Types::Literal.new(value: false)
          when ::Parfe::TypeChecker::Types::Unknown
            ::Parfe::TypeChecker::Types.optional(::Parfe::TypeChecker::Types::Literal.new(value: false))
          else
            nil
          end
        end)
      end

      # The members that are `target`, with a member narrowed to `target` when `target` is its subtype. An object of a
      # class can be of a module or an interface that the class does not have, as a subclass has it. A test of the
      # class of an object does not say who changes the object: what a member is narrowed to is only read, of the
      # representation, new, or frozen as the member is. A value of a type parameter that is of `target` is what its
      # upper bound gives, and without a bound, as a value of `unknown`, it can be an object that is only read. A value of
      # a `data` is of no module that the `data` does not have, as no class inherits it.
      private def intersect(subject, target)

        if subject.is_a?(::Parfe::TypeChecker::Types::Unknown)
          return read_only(target)
        end
        ::Parfe::TypeChecker::Types.union(members(subject).filter_map do |member|
          tested = owned_as(target, member)
          if subtype?(member, tested)
            member
          elsif subtype?(tested, member)
            tested
          elsif member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && target.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (@definitions.apart?(member.name, target.name) || @definitions.apart?(target.name, member.name))
            nil
          elsif member.is_a?(::Parfe::TypeChecker::Types::Variable)
            bound = @subtyping.upper_bound(member)
            bound ? intersect(bound, target) : read_only(target)
          else
            # An object of a module is of the type that the module says by `self :: T`
            mixer = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @subtyping.mixer(member) : nil
            if mixer
              intersect(mixer, target)
            elsif (mixed_in?(member) && named?(target)) || (mixed_in?(target) && named?(member))
              tested
            end
          end
        end)
      end

      # The class `target` of an object of `member`, which is only read, of the representation, new, or frozen as the
      # object is
      private def owned_as(target, member)
        target.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? target.with(ownership: member.ownership) : target
      end

      # The class `target` of a value of `unknown` or of a type parameter without a bound, which can be an object that
      # is only read or of the representation of another: it is only read, unless the objects of the class do not change
      private def read_only(target)
        if target.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && target.ownership.nil? && !unchanging?(target.name)
          target.with(ownership: :view)
        else
          target
        end
      end

      # The classes whose objects do not change, which are the same for all that have them
      private def unchanging?(name)
        [[:Integer].freeze, [:Float].freeze, [:Symbol].freeze, [:NilClass].freeze, [:TrueClass].freeze, [:FalseClass].freeze].freeze.include?(name) || @subtyping.immutable?(name)
      end

      # A class, a module, or an interface
      private def named?(subject)
        subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || subject.is_a?(::Parfe::TypeChecker::Types::Interface)
      end

      # A module or an interface, which the objects of classes that are not related can be
      private def mixed_in?(subject)
        case subject
        when ::Parfe::TypeChecker::Types::Interface
          true
        when ::Parfe::TypeChecker::Types::ClassInstance
          definition = @definitions.class_definition(subject.name)
          definition ? definition.kind == :module || definition.kind == :interface : false
        else
          false
        end
      end

      # The members that are not `target`. A module that says the type of its objects by `self :: T` is the members of
      # `T` that are left, where one is not.
      private def subtract(subject, target)
        if subject.is_a?(::Parfe::TypeChecker::Types::Unknown)
          return subject
        end
        ::Parfe::TypeChecker::Types.union(members(subject).filter_map do |member|
          if subtype?(member, owned_as(target, member))
            nil
          else
            opened = @subtyping.opened(member)
            left = opened.reject { |inner| subtype?(inner, owned_as(target, inner)) }
            left.size == opened.size ? member : ::Parfe::TypeChecker::Types.union(left)
          end
        end)
      end

      # --- Calls

      private def call(node, locals, context, expected)


        receiver = node.receiver
        if receiver.nil? && node.name == :raise
          return raise_call(node, locals, context)
        end
        if node.name == :initialize
          # The `let` instance variables have the values that `new` gave them
          error("`initialize` cannot be called: `new` calls it, and `super` in `initialize`".freeze, node.name_location)
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, node.block, locals, context))
        end
        current = locals
        receiver_type = context.self_type
        receiver_value = nil
        block_called = false
        if receiver.nil? && !current.unassigned.empty?
          found = members(receiving(receiver_type, node.name)).filter_map { |member| lookup(member, node.name) }
          if found.any? { |running| !extern_method?(running.method) }
            check_initialized(current, "`#{node.name}` is called on `self`", node.name_location)
          end
        end
        # The local variable of a new object that the receiver is
        origin = nil
        # The instance variable of `unique T` that the receiver is: the method is called on its object in place
        in_place = receiver ? handing_variable(receiver, context) : nil
        if receiver.is_a?(::Parfe::AST::LocalVariableReadNode) && noescape_local?(receiver, current)
          # A block that does not escape can be called
          check_captured(receiver, current, context)
          local = current.get(receiver.name)
          receiver_type = local ? local.current : invalid
          block_called = true
        elsif receiver
          literal_type = expected ? frozen_literal(node, expected) : nil
          typed =
            if receiver.is_a?(::Parfe::AST::LocalVariableReadNode)
              # A receiver does not take the object of a variable
              local_read(receiver, current)
            elsif receiver.is_a?(::Parfe::AST::CallNode)
              # Nor the object of the variable that the receiver is, as `xs` of `xs.push(1).push(2)`
              call(receiver, current, context, nil)
            elsif in_place && receiver.is_a?(::Parfe::AST::InstanceVariableReadNode)
              # Nor the object of an instance variable of `unique T`, which nothing else changes
              check_not_taken(receiver.name, current, receiver.location)
              ::Parfe::TypeChecker::Typed.new(type: in_place.type, locals: current, value: current.field(receiver.name))
            elsif literal_type
              check(receiver, literal_type, current, context)
            else
              synthesize(receiver, current, context)
            end
          current = typed.locals
          receiver_type = typed.type
          receiver_value = typed.value
          if new?(receiver_type)
            origin = receiver.is_a?(::Parfe::AST::LocalVariableReadNode) ? receiver.name : (receiver.is_a?(::Parfe::AST::CallNode) ? typed.variable : nil)
          end
        end
        # The methods of a value of `N < Node` are those of `Node`, which is also the `self` of their types
        receiver_type = @subtyping.bounded(receiver_type)
        optional = false
        if node.safe_navigation
          optional = members(receiver_type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
          receiver_type = subtract(receiver_type, nil_type)
        end
        # The facts can show that the receiver is not the members without the method
        self_value = receiver ? nil : current.receiver
        questioned = receiver_value || (self_value ? ::Parfe::TypeChecker::SMT.named(self_value) : nil)
        having = receiving(receiver_type, node.name)
        # What a call without a receiver reads of `self` is of its class, where it is one of some
        known_receiver = having == receiver_type ? receiver_value : questioned
        # `self` is not narrowed as a variable is: the facts tell which class of `self :: T` it is of, where the classes
        # have methods of their own
        owners = having == receiver_type ? 0 : members(having).map { |member| lookup(member, node.name)&.method&.owner }.uniq.size
        receiver_type = having
        if questioned && (owners > 1 || members(receiver_type).any? { |member| lookup(member, node.name).nil? })
          receiver_type = refine(receiver_type, questioned, current)
        end
        block = node.block
        # A method that changes the object of an instance variable of `unique T` in place has it until it returns:
        # its block does not read the instance variable, and the instance variable is not assigned meanwhile
        changing = !in_place.nil? && members(receiver_type).any? do |member|
          found = lookup(member, node.name)
          !found.nil? && !unchanging_call?(found.method, receiver_type)
        end
        returned = call_method(
          receiver_type, node.name, node.arguments, nil, block, receiver, node.name_location, node.location, current,
          changing && in_place ? context.with(in_use: in_place.name) : context, expected, known_receiver
        )
        family = in_place ? current.own_family(in_place.name) : nil
        if changing && in_place && family && returned.locals.version(family) != current.version(family)
          error("`#{in_place.name}` can be assigned while `#{node.name}` changes its object", node.location)
        end
        called = block_called ? returned.with(locals: after_block(returned.locals, node.location, context)) : returned
        if receiver && node.name == :freeze && node.arguments.empty? && block.nil? && !optional
          # The object of an instance variable stays where it is, and is not frozen there
          frozen_object = freeze_call(receiver, in_place ? given(receiver_type, :view) : receiver_type, known_receiver, called, node.location, origin)
          if frozen_object
            return frozen_object
          end
        end
        result_type = optional ? ::Parfe::TypeChecker::Types.optional(called.type) : called.type
        if in_place && new?(result_type) && returns_self?(receiver_type, node.name)
          # The result of a method that returns `self` is the object of the instance variable, which is only read
          result_type = given(result_type, :view)
        end
        # `x&.nil?` of nil is nil, and not what `nil?` says
        defining = known_receiver && !optional ? predicate_fact(node, known_receiver, context) : nil
        if defining
          return deciding(called.with(type: result_type), node.name, defining)
        end
        # The result of a method that returns `self` of the variable of a new object is the object of the variable,
        # and not another new object
        returned_variable = origin && new?(result_type) && returns_self?(receiver_type, node.name) ? origin : nil
        ::Parfe::TypeChecker::Typed.new(type: result_type, locals: called.locals, value: optional ? nil : called.value, variable: returned_variable)
      end

      # The type of a receiver whose method of the name is called: a module that does not have the method, and says the
      # type of its objects by `self :: T`, is `T`, whose method they have
      private def receiving(subject, name, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        all = members(subject)
        if depth <= 0 || all.none? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && lookup(member, name).nil? && @subtyping.mixer(member) }
          return subject
        end
        ::Parfe::TypeChecker::Types.union(all.map do |member|
          mixer = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && lookup(member, name).nil? ? @subtyping.mixer(member) : nil
          mixer ? receiving(mixer, name, depth - 1) : member
        end)
      end

      # Whether the type of a method of the receiver says that it returns the receiver
      private def returns_self?(receiver_type, name)
        members(receiver_type).any? do |member|
          found = lookup(member, name)
          !found.nil? && found.method.overloads.any? do |overload|
            members(overload.return_type).any? { |returned| returned.is_a?(::Parfe::TypeChecker::Types::SelfType) }
          end
        end
      end

      # The type that the expected type of `[a, b].freeze` or `{ a => b }.freeze` tells of the literal: the array or the
      # hash of the expected type, before it is frozen. It is nil for the other calls, and when no array or hash is
      # expected.
      private def frozen_literal(node, expected)
        unless node.name == :freeze && node.arguments.empty? && node.block.nil? && !node.safe_navigation
          return nil
        end
        receiver = node.receiver
        name = receiver.is_a?(::Parfe::AST::ArrayNode) ? :Array : (receiver.is_a?(::Parfe::AST::HashNode) ? :Hash : nil)
        unless name
          return nil
        end
        found = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [name].freeze }
        found.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? found.with(ownership: :frozen) : nil
      end

      # `xs.freeze` of a new array, hash, or string, which does not change from then on, as no other reference can
      # change a new object. Its state is the state at `freeze`. It is nil for the objects of the other classes.
      # `variable` is the local variable that the receiver is, whose object is frozen from then on.
      private def freeze_call(receiver, receiver_type, receiver_value, called, location, variable)
        classes = members(receiver_type)
        unless !classes.empty? && classes.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @verifier.freezable?(member.name) }
          return nil
        end
        if classes.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :frozen }
          return called.with(type: receiver_type, value: receiver_value)
        end
        frozen_type = ::Parfe::TypeChecker::Types.union(classes.map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member.with(ownership: :frozen) : member })
        # A string literal without interpolation is an object that nothing else has
        unless new?(receiver_type) && classes.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sole?(member.ownership) } || receiver.is_a?(::Parfe::AST::StringNode)
          error("only a new object can be frozen, and `#{receiver.location.text.gsub(/\s+/, " ".freeze)}` is `#{receiver_type}`", location)
          return called.with(type: frozen_type, value: receiver_value)
        end
        value = receiver_value || ::Parfe::TypeChecker::SMT.named(@values.fresh("frozen".freeze, frozen_type))
        # Ruby makes a literal that is frozen where it is written once, so it is not a new object each time
        if value.is_a?(::Parfe::TypeChecker::SMT::Name) && variable.nil?
          @values.forget_created(value.name)
        end
        current = called.locals
        classes.each do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            family = @verifier.state_family(member.name)
            current = current.assume(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(@values.frozen_version(family), [value].freeze), current.read(family, value)))
          end
        end
        if variable
          current = current.narrow(variable, frozen_type)
        end
        ::Parfe::TypeChecker::Typed.new(type: frozen_type, locals: current, value: value)
      end

      # The call, whose value is true where the fact holds, and false where it does not
      private def deciding(called, name, fact)
        value = @verifier.fresh(name.to_s, ::Parfe::TypeChecker::Types::Bool.new())
        ::Parfe::TypeChecker::Typed.new(type: called.type, locals: called.locals.assume(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.equality(value, @verifier.true_value), fact)), value: value)
      end

      # What `x.nil?`, `x.is_a?(C)`, and `!x` say about the value
      private def predicate_fact(node, receiver, context)
        arguments = node.arguments
        argument = arguments[0]
        if arguments.empty?
          case node.name
          when :nil?
            return ::Parfe::TypeChecker::SMT.equality(receiver, @verifier.nil_value)
          when :!
            return ::Parfe::TypeChecker::SMT.negation(@verifier.truthy(receiver))
          end
          return nil
        end
        unless arguments.size == 1 && argument
          return nil
        end
        if node.name == :is_a? || node.name == :kind_of?
          path = class_constant(argument, context)
          return path ? @verifier.instance_of(path, receiver) : nil
        end
        nil
      end

      # What `x == y` and `x != y` say about the values, where `==` is `=` of their types, or is whether two arrays have
      # the same elements. What `==` of two integers says is in its contract. It is nil of the other calls.
      private def equality_fact(name, receiver, receiver_type, called)

        other = called.values[0]
        other_type = called.argument_types[0]
        unless (name == :== || name == :!=) && other && other_type
          return nil
        end
        # `x == nil` and `x == :paid` are also of the classes of the core that compare the contents, whose objects are
        # equal to no such value
        identical = members(receiver_type).all? { |member| equality_of(member) == :identity } || run_equality(receiver_type, other_type).nil?
        integers = (members(receiver_type) + members(other_type)).all? { |member| integer?(member) }
        equality =
          if identical
            integers ? nil : ::Parfe::TypeChecker::SMT.equality(receiver, other)
          else
            array_equality(receiver, receiver_type, other, other_type, called.locals)
          end
        equality && name == :!= ? ::Parfe::TypeChecker::SMT.negation(equality) : equality
      end

      # `xs == ys` of two arrays of integers and symbols, which compares their elements: whether they have the same
      # elements. It is nil of the other values.
      private def array_equality(receiver, receiver_type, other, other_type, locals)

        left = plain_sequence(receiver, receiver_type, locals)
        right = plain_sequence(other, other_type, locals)
        left && right ? ::Parfe::TypeChecker::SMT.equality(left, right) : nil
      end

      # The elements of an array of integers and symbols, or of an array or a set of values whose `==` is `=` where it is
      # frozen, or nil of another value. The elements of an array that is
      # frozen, which do not change, are not those of a state, so an array that can be frozen or not is another value.
      private def plain_sequence(array, subject, locals)

        types = members(subject)
        frozen_types = types.select { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :frozen }
        whole = types[0]
        if whole && types.size == 1 && content_equal?(whole, [].freeze)
          elements = @verifier.model_accessor(whole, :elements)
          return elements ? elements.read(locals, array) : nil
        end
        if types.any? { |member| ::Parfe::TypeChecker::Types.plain_elements(member).nil? } || (!frozen_types.empty? && frozen_types.size < types.size)
          return nil
        end
        only = types[0]
        reader = only ? @verifier.model_accessor(only, :elements) : nil
        reader ? reader.read(locals, array) : nil
      end

      # `nil`, `true`, `false`, and the symbols are equal only to themselves
      private def identity_compared?(member)
        case member
        when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Bool
          true
        when ::Parfe::TypeChecker::Types::Literal
          value = member.value
          value == true || value == false || value.is_a?(::Symbol)
        when ::Parfe::TypeChecker::Types::ClassInstance
          [[:Symbol].freeze, [:NilClass].freeze, [:TrueClass].freeze, [:FalseClass].freeze].freeze.include?(member.name)
        else
          false
        end
      end

      # What `==` of the values of the type compares. `:identity`: whether the two are the same object, which is `=`,
      # as `==` of `BasicObject`. `:contents`: the contents of the objects, by a declaration of `extern`, which is not
      # `=`, and is false with a value that is not such an object. `:unknown`: what a `def` says, or a class that is
      # not known. It is of the class of the type and of the classes that inherit it, whose objects the value can be,
      # and of the classes that implement an interface.
      private def equality_of(member)
        if identity_compared?(member)
          return :identity
        end
        case member
        when ::Parfe::TypeChecker::Types::ClassInstance
          class_equality(member.name, [].freeze)
        when ::Parfe::TypeChecker::Types::Interface
          implementers = @definitions.class_definitions.select do |definition|
            definition.implements.any? { |implemented| implemented.is_a?(::Parfe::TypeChecker::Types::Interface) && implemented.name == member.name }
          end
          implementers.empty? ? :unknown : weakest_equality(implementers.map { |definition| class_equality(definition.name, [].freeze) })
        when ::Parfe::TypeChecker::Types::Tuple
          class_equality([:Array].freeze, [].freeze)
        when ::Parfe::TypeChecker::Types::Record
          class_equality([:Hash].freeze, [].freeze)
        when ::Parfe::TypeChecker::Types::Literal
          class_equality(@subtyping.literal_class(member).name, [].freeze)
        else
          :unknown
        end
      end

      # The type of the two whose `==` is not `=` of its values, when `==` runs for `=` of the two types, or nil. `==`
      # is `=` of the integers and of the values that are compared by identity, and of the others with `nil`, `true`,
      # `false`, and a symbol.
      private def run_equality(left, right)
        constant = members(left).all? { |member| identity_compared?(member) } || members(right).all? { |member| identity_compared?(member) }
        (members(left) + members(right)).find do |member|
          compared = equality_of(member)
          !(integer?(member) || compared == :identity || (constant && compared == :contents))
        end
      end

      private def integer?(member)
        (member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:Integer].freeze) || (member.is_a?(::Parfe::TypeChecker::Types::Literal) && member.value.is_a?(::Integer))
      end

      private def weakest_equality(equalities)
        if equalities.include?(:unknown)
          :unknown
        elsif equalities.include?(:contents)
          :contents
        else
          :identity
        end
      end

      # Whether a `Hash` finds the values of the type as its keys by `=` of the contracts: the integers, and the values
      # that `==` compares by identity, whose classes take `eql?` and `hash` from `Object`. A `Hash` takes a copy of a
      # string as a key, and finds an array or a string by its contents, so the entries of a hash of them are not known.
      private def hashed_by_identity?(subject)
        members(subject).all? do |member|
          member.is_a?(::Parfe::TypeChecker::Types::Bottom) || integer?(member) || identity_compared?(member) || (equality_of(member) == :identity && !own_hashing?(member))
        end
      end

      # Whether a value of the type can be nil, as one of a type parameter can
      private def can_be_nil?(subject)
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

      # Whether a class of the type, or one that inherits it or implements it, has its own `eql?` or `hash`
      private def own_hashing?(member)
        paths =
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance
            related_classes(member.name)
          when ::Parfe::TypeChecker::Types::Interface
            @definitions.class_definitions.select do |definition|
              definition.implements.any? { |implemented| implemented.is_a?(::Parfe::TypeChecker::Types::Interface) && implemented.name == member.name }
            end.map { |definition| definition.name }
          else
            [].freeze
          end
        paths.any? do |path|
          [:eql?, :hash].freeze.any? do |name|
            found = lookup(::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze), name)
            found && found.method.owner != [:Object].freeze
          end
        end
      end

      # `seen` are the `data` whose fields are being read
      private def class_equality(path, seen); path.freeze
        known = @equalities[path]
        if known
          return known
        end
        if seen.include?(path)
          return :identity
        end
        ancestors = @subtyping.ancestors(::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze)).map { |ancestor| ancestor.name }
        classes = related_classes(path).select { |related| related == path || !ancestors.include?(related) }
        compared = weakest_equality(classes.map do |related|
          definition = @definitions.class_definition(related)
          found = lookup(::Parfe::TypeChecker::Types::ClassInstance.new(name: related, arguments: [].freeze), :==)
          if found.nil?
            :unknown
          elsif found.method.owner != [:BasicObject].freeze
            # `==` of `Comparable` is by `<=>` of the class, which is of a `def`
            declaration = @definitions.environment.declaration(found.method.owner)
            declaration && declaration.extern && found.method.owner != [:Comparable].freeze ? :contents : :unknown
          elsif definition && definition.kind == :data
            # `==` of a `data` compares its fields, which is `=` when it is so of each field
            constructor = definition.methods[:initialize]
            parameters = constructor ? constructor.overloads.fetch(0).parameters : nil
            fields = parameters ? parameters.required_keywords.values + parameters.optional_keywords.values : ([].freeze)
            fields.all? { |field| field_equal?(field, seen + [path].freeze) } ? :identity : :contents
          else
            :identity
          end
        end)
        if seen.empty?
          @equalities[path] = compared
        end
        compared
      end

      # `==` of the values of the type of a field of a `data` is `=`: of the values that the core compares by identity,
      # of the integers, and of the objects that are compared by identity
      private def field_equal?(subject, seen)

        members(subject).all? do |member|
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance
            member.name == [:Integer].freeze || identity_compared?(member) || content_equal?(member, seen) || class_equality(member.name, seen) == :identity
          when ::Parfe::TypeChecker::Types::Literal
            member.value.is_a?(::Integer) || identity_compared?(member)
          else
            member.is_a?(::Parfe::TypeChecker::Types::Bottom) || identity_compared?(member)
          end
        end
      end

      # Whether the value of the type is a frozen array or a frozen set of values whose `==` is `=`, so its own is too, as
      # the proofs read it as the value of its elements
      private def content_equal?(member, seen)

        unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @verifier.content_member?(member)
          return false
        end
        element = member.arguments[0]
        !element.nil? && field_equal?(element, seen) && (member.name == [:Array].freeze || members(element).none? { |found| own_hashing?(found) })
      end

      # The class of a constant, without reporting errors
      private def class_constant(node, context)
        unless node.is_a?(::Parfe::AST::ConstantReadNode) || node.is_a?(::Parfe::AST::ConstantPathNode)
          return nil
        end
        names, absolute = @definitions.constant_names(node)
        path = @definitions.environment.resolve(names, absolute, context.scopes)
        declaration = path ? @definitions.environment.declaration(path) : nil
        declaration && (declaration.kind == :class || declaration.kind == :module || declaration.kind == :data) ? path : nil
      end

      # `raise` does not return
      # `raise E`, `raise new E(...)`, `raise "message"` (a `RuntimeError`), and `raise` in a `rescue` clause
      private def raise_call(node, locals, context)

        current = locals
        types = ::Array.new()
        node.arguments.each do |argument|
          typed = synthesize(argument, current, context)
          current = typed.locals
          types << typed.type
        end
        first = types[0]
        argument = node.arguments[0]
        # `raise E`, `raise E, "message"`, `raise new E(...)`, and `raise "message"` raise an object of the class, and
        # another value can be one of a class that inherits its class
        raised = ::Array.new()
        if first.nil?
          raised << [context.rescued || class_type(:RuntimeError), true].freeze
        else
          members(first).each do |member|
            case member
            when ::Parfe::TypeChecker::Types::ClassSingleton
              raised << [::Parfe::TypeChecker::Types::ClassInstance.new(name: member.name, arguments: [].freeze), argument.is_a?(::Parfe::AST::ConstantReadNode) || argument.is_a?(::Parfe::AST::ConstantPathNode)].freeze
            when ::Parfe::TypeChecker::Types::ClassInstance
              raised << (member.name == [:String].freeze ? [class_type(:RuntimeError), true].freeze : [member.with(ownership: nil), argument.is_a?(::Parfe::AST::NewNode)].freeze)
            when ::Parfe::TypeChecker::Types::Literal
              raised << [class_type(:RuntimeError), true].freeze
            else
              raised << [member, false].freeze
            end
          end
        end
        exceptions = raised.flat_map { |exception, exact| checked_exceptions(exception, exact) }.uniq
        exceptions.each do |member|
          context.raised << ::Parfe::TypeChecker::Raised.new(type: member, location: node.location, locals: current)
          exceptional_exit(member, current, node.location, context)
        end
        ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Bottom.new(), locals: current)
      end

      # The checked exceptions that a raised value of the type can be: those of its classes, and any of them, as
      # `StandardError`, for a type that has the values of the others too, as `Exception`, `Object`, a module, and a
      # type parameter. A value of a class that is not checked, unless it is `exact`, can be one of a class that
      # inherits it and is, as `Psych::Exception` of `RuntimeError`.
      private def checked_exceptions(raised, exact = true)
        standard = class_type(:StandardError)
        environment = @definitions.environment
        found = ::Array.new()
        members(@subtyping.bounded(raised)).each do |member|
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance
            declaration = environment.declaration(member.name)
            if checked?(member)
              found << member
            elsif subtype?(standard, member) || member.name == [:Class].freeze || member.name == [:Module].freeze || (declaration && declaration.kind == :module)
              found << standard
            elsif !exact && subtype?(member, standard)
              environment.checked_under(member.name).each { |path| found << ::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze) }
            end
          when ::Parfe::TypeChecker::Types::Interface, ::Parfe::TypeChecker::Types::Variable
            found << standard
          end
        end
        found.uniq
      end

      # Calls a method of `receiver_type` with the argument nodes, or with the types of the arguments when
      # `argument_types` is given. `receiver` is nil for a call on `self` without a receiver.
      private def call_method(receiver_type, name, arguments, argument_types, block, receiver, name_location, location, locals, context, expected, receiver_value = nil, argument_values = {}.freeze)

        receivers = members(receiver_type)
        if receivers.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Bottom) }
          return ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types::Bottom.new(), locals: locals)
        end
        if receivers.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Invalid) }
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(arguments, block, locals, context))
        end
        found = ::Array.new()
        missing = ::Array.new()
        receivers.each do |member|
          method = lookup(member, name)
          if method
            found << [member, method].freeze
          else
            missing << member
          end
        end
        unless missing.empty?
          absent = receiver.nil? ? unwritten_name(name, receiver_type, context) : nil
          if absent
            error(absent, name_location)
          else
            report_missing_method(missing, name, receiver_type, name_location)
          end
        end
        if !missing.empty? || found.empty?
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(arguments, block, locals, context))
        end
        first_receiver, first_found = found.fetch(0)
        method = first_found.method
        if receiver && !receiver.is_a?(::Parfe::AST::SelfNode)
          visibilities = found.map { |member, member_found| member_found.method }
          if visibilities.any? { |found_method| found_method.visibility == :private }
            error("`#{name}` is private", name_location)
          end
          # Ruby calls a protected method of another object only where `self` is an object of the module of the method
          protected_method = visibilities.find { |found_method| found_method.visibility == :protected && !protected_caller?(found_method.owner, context) }
          if protected_method
            error("`#{name}` is protected, and is called on another object only where `self` is a `#{protected_method.owner.join("::".freeze)}`", name_location)
          end
        end
        # `with` of a data with `private new` is used only in its methods, as `new`
        owner = @definitions.class_definition(method.owner)
        if name == :with && owner && owner.private_new && context.class_name != method.owner
          error("`#{method.owner.join("::".freeze)}` has `private new`, and `with` is used only in its methods", name_location)
        end
        found.each do |member, member_found|
          check_copy(member, member_found.method, name_location)
          unless check_endless(member, member_found.method, name_location, context)
            check_succeeding(member, member_found.method, name_location, context)
          end
        end
        foreign = !receiver.nil? && !receiver.is_a?(::Parfe::AST::SelfNode)
        # The block runs while one of the methods does
        during = block ? during_call(found.map { |member, member_found| ([member, member_found.method].freeze) }, receiver, receiver_value, locals, context) : nil
        running = during && receiver ? during.with(given_from: block_holders(receiver, arguments, locals, context)) : during
        called = call_overloads(
          first_receiver, first_found, arguments, argument_types, block, name_location, location, locals, running ? context.with(during: running) : context,
          expected, foreign
        )
        # The other members of a union receiver use the types inferred for the first
        types = found.map do |member_receiver, member_found|
          if member_receiver == first_receiver
            called.type
          else
            overload = member_found.method.overloads.fetch(0)
            declared = foreign ? ::Parfe::TypeChecker::Types.read(overload.return_type) : overload.return_type
            bind_result(read_arguments(read_arguments(declared, seen_arguments(member_found.mapping, member_receiver, foreign), [].freeze), called.inferred, [].freeze), member_receiver)
          end
        end
        typed = ::Parfe::TypeChecker::Typed.new(type: ::Parfe::TypeChecker::Types.union(types), locals: called.locals)
        values = called.values.merge(argument_values)
        equality = receiver_value ? equality_fact(name, receiver_value, receiver_type, called) : nil
        # The members of a union that differ in their ownership only, as a new object that one branch gave, call one
        # method
        if found.all? { |_, member_found| member_found.method.owner == method.owner && member_found.method.singleton == method.singleton }
          chosen = method.overload(called.overload)
          element = receiver_value && block.nil? ? element_type(chosen, first_found, first_receiver, receiver_value, arguments, values, called.locals, foreign) : nil
          narrowed = element ? typed.with(type: element) : typed
          contracted = call_contract(
            chosen, receiver, receiver_type, receiver_value, arguments, values, narrowed, called.entry, name_location, locals, context, true, called.block,
            unknown_return?(called, chosen), call: location, inferred: called.type_arguments, argument_types: called.argument_types
          )
          returned = fresh_result(contracted, chosen.overloads.fetch(0).return_type)
          if name == :with && owner && owner.kind == :data && receiver_value
            return copied_data(owner, receiver_value, arguments, values, returned, location)
          end
          return equality ? deciding(returned, name, equality) : returned
        end
        # The value that `with` makes is proved of the invariants of its `data`, of one `data` at a time
        if name == :with && found.any? { |_, member_found| data_with_invariants?(member_found.method.owner) }
          error("`with` of a `data` with invariants is called on a receiver of the `data` only, and not of `#{receiver_type}`", name_location)
        end
        # A receiver of a union calls one of the methods: the preconditions of all hold before the call, and what any
        # of them changes is not known after it, as their postconditions are not, but those of the methods without
        # `modifies`
        ran = false
        found.each do |member_receiver, member_found|
          member_bound = ::Parfe::TypeChecker::Bound.new(term: receiver_value || @verifier.fresh("receiver".freeze, member_receiver), type: member_receiver)
          check_requires(member_found.method, member_bound, parameter_bounds(member_found.method, arguments, locals, values), called.entry, name_location)
          check_call_decreases(member_found.method, member_bound, member_receiver, arguments, values, locals, called.entry, true, location, context)
          count = @called_back.value
          check_callbacks(member_found.method, member_bound, arguments, values, locals, called.entry, location, context, called.type_arguments, argument_types: called.argument_types)
          check_called_back(count, name, called.entry, name_location, context)
          ran ||= called_back?(count, context)
        end
        changed = ran ? typed.with(locals: restored(typed.locals, context)) : typed
        found.each do |member_receiver, member_found|
          changed = call_contract(
            member_found.method, receiver, member_receiver, receiver_value, arguments, values, changed, called.entry, name_location, locals, context, false,
            argument_types: called.argument_types
          )
        end
        # What `==` says of the two values is the value of the call
        if equality
          return deciding(typed.with(locals: changed.locals), name, equality)
        end
        # A reader that each class has, as a field of `data`, gives the value of the class of the object
        common = nil
        if receiver_value && block.nil?
          if arguments.empty?
            common = @verifier.common_read(receiver_type, name, changed.locals, receiver_value, name_location)
          elsif found.all? { |_, member_found| member_found.method.overloads.fetch(0).parameters == method.overloads.fetch(0).parameters }
            # A method with a formula that each class has, with the same parameters, gives the value of the class of
            # the object too
            variables = ::Hash.new()
            found.each do |member_receiver, member_found|
              if member_receiver.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
                variables[member_receiver.name] = parameter_bounds(member_found.method, arguments, locals, values)
              end
            end
            common = @verifier.common_call(receiver_type, name, variables, changed.locals, receiver_value, name_location)
          end
        end
        if common
          return typed.with(locals: changed.locals, value: common.term)
        end
        # A method without `modifies` of a class of the union returns what its postconditions say where the object is
        # of the class: the method that runs is that of the class of the object, or one that overrides it, which keeps
        # them
        classes = found.filter_map { |member_receiver, member_found| member_receiver.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && unchanging_call?(member_found.method, member_receiver) ? member_receiver : nil }.freeze
        plain = found.all? do |_, member_found|
          declared = member_found.method.overloads.fetch(0).return_type
          !(declared.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && declared.ownership == :fresh)
        end
        unless receiver_value && block.nil? && plain && classes.size == found.size && !called.broken
          return typed.with(locals: changed.locals)
        end
        returned = @verifier.fresh(name.to_s, typed.type)
        after = changed.locals
        found.each_with_index do |pair, index|
          member_receiver, member_found = pair
          if member_receiver.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            terms = postcondition_terms(
              member_found.method, ::Parfe::TypeChecker::Bound.new(term: receiver_value, type: member_receiver), member_receiver,
              parameter_bounds(member_found.method, arguments, locals, values), called.entry, changed.locals, returned, types.fetch(index), nil, true, context
            )
            terms.each do |term|
              after = after.assume(::Parfe::TypeChecker::SMT.implication(@verifier.instance_of(member_receiver.name, receiver_value), term))
            end
          end
        end
        typed.with(locals: after, value: returned)
      end

      # `dup` of `Object` gives the copy the objects of the instance variables, and the object of one of `own T` or of
      # `unique T` is of one object only. The receiver can be of a class that inherits its class.
      private def check_copy(receiver, method, location)
        unless method.name == :dup && method.owner == [:Object].freeze
          return
        end
        path = receiver.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? receiver.name : [:Object].freeze
        unless @copied.key?(path)
          first = related_classes(path).filter_map do |related|
            definition = @definitions.class_definition(related)
            owned = definition ? definition.instance_variables.values.find { |variable| owned?(variable.type) } : nil
            owned ? "`#{owned.name}` of `#{related.join("::".freeze)}`, which is `#{handing?(owned.type) ? "unique".freeze : "own".freeze}`".freeze : nil
          end.first
          @copied[path] = first
        end
        owned = @copied[path]
        if owned
          error("`dup` gives the copy the object of #{owned}", location)
        end
      end

      # The type of `xs[i]`, `xs.first`, and `xs.last` of an `Array`, and of `s[i]` of a `String`, where the facts show
      # that the element is there: the declared `T?` without its `nil`. An index is within the size, from the first or
      # from the last, `-xs.size ≤ i < xs.size`, and the first and the last elements are of `xs.size > 0`. It is nil
      # for the other calls, and where the facts do not show it.
      private def element_type(method, found, receiver_type, receiver, arguments, values, locals, foreign)

        method_type = method.overloads.fetch(0)
        requireds = method_type.parameters.requireds
        parameter = requireds[0]
        argument = arguments[0]
        indexed = method.name == :[] && (method.owner == [:Array].freeze || method.owner == [:String].freeze) && arguments.size == 1 && requireds.size == 1
        ended = (method.name == :first || method.name == :last) && method.owner == [:Array].freeze && arguments.empty? && requireds.empty?
        index = nil
        if indexed && argument && parameter.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && parameter.name == [:Integer].freeze
          index = values[0]
        end
        unless ended || index
          return nil
        end
        goal = @verifier.within_size(receiver_type, receiver, index, locals)
        unless goal && @verifier.shows?(locals.facts, goal)
          return nil
        end
        element = ::Parfe::TypeChecker::Types.union(members(method_type.return_type).reject { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) })
        bind_receiver(read_arguments(foreign ? ::Parfe::TypeChecker::Types.read(element) : element, seen_arguments(found.mapping, receiver_type, foreign), [].freeze), receiver_type)
      end

      # The error of a name of the formula that a method is written by, which only the specifications have
      private def unwritten_name(name, receiver_type, context)

        frame = context.frame
        unless frame && frame.node.body.is_a?(::Parfe::AST::DefinitionNode)
          return nil
        end
        kind =
          if @verifier.model_accessor(receiver_type, name)
            "a model".freeze
          elsif @definitions.resolve_measure(name, context.scopes)
            "a measure".freeze
          else
            nil
          end
        kind ? "`#{name}` is #{kind}, which the Ruby does not have: write the body of `#{frame.node.name}` in the implementation" : nil
      end

      # One error for the members of the receiver without the method
      private def report_missing_method(missing, name, receiver_type, location)
        if missing.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }
          error("`#{name}` is called on `#{receiver_type}`, which can be nil", location)
        elsif missing.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Unknown) }
          error("`#{name}` is called on `unknown`: narrow its type first", location)
        elsif missing.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Void) }
          error("`#{name}` is called on the value of a `void` method", location)
        elsif missing.size == 1 || missing.size == members(receiver_type).size
          # A module has no methods of `Object`, unless it says that its objects have them
          only = missing.fetch(0)
          bare = missing.size == 1 && only.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @definitions.class_definition(only.name)&.kind == :module && @subtyping.mixer(only, true).nil?
          hint = bare && lookup(class_type(:Object), name) ? ": a module says what the objects that mix it in are, as `self :: Object`".freeze : "".freeze
          error("`#{name}` is not a method of `#{missing.size == 1 ? only : receiver_type}`#{hint}", location)
        else
          shown = missing.take(3).map { |member| "`#{member}`" }.join(", ".freeze)
          more = missing.size > 3 ? ", and #{missing.size - 3} more" : "".freeze
          error("`#{name}` is not a method of #{shown}#{more} in `#{receiver_type}`", location)
        end
      end

      private def synthesize_arguments(arguments, block, locals, context)

        current = locals
        arguments.dup.freeze.each { |argument| current = synthesize(argument, current, context).locals }
        if block.is_a?(::Parfe::AST::BlockArgumentNode)
          current = synthesize(block.expression, current, context).locals
        end
        current
      end

      # The first overload whose arguments have no error, or the errors of the first one
      private def call_overloads(receiver_type, found, arguments, argument_types, block, name_location, location, locals, context, expected, foreign = false)

        overloads = found.method.overloads
        changing = !unchanging_call?(found.method, receiver_type)
        freezing = freezing_method?(found.method)
        if overloads.size > 1
          overloads.each_with_index do |overload, index|
            count = @diagnostics.size
            raised_count = context.raised.size
            called = check_arguments(
              found.method.name, overload, found.mapping, receiver_type, arguments, argument_types, block, name_location, location, locals, context, expected, foreign,
              changing, freezing: freezing, declaration: found.method.overload(index)
            )
            if @diagnostics.size == count
              return called.with(overload: index)
            end
            @diagnostics.truncate(count)
            context.raised.truncate(raised_count)
          end
        end
        check_arguments(
          found.method.name, overloads.fetch(0), found.mapping, receiver_type, arguments, argument_types, block, name_location, location, locals, context, expected, foreign,
          changing, freezing: freezing, declaration: found.method.overload(0)
        )
      end

      # Whether a parameter of the type freezes what it takes: `frozen T` is written in it, not in a type alias. A method
      # that takes the place of another freezes where that one does, as its callers give new objects there.
      private def freezes?(subject)
        ::Parfe::TypeChecker::Types.freezing(subject) != subject
      end

      # Whether the method freezes what its parameters of `frozen T` take: a method of the program, whose body and
      # whose overrides do, unlike a method of `extern` and an attribute writer
      private def freezing_method?(method)
        !extern_method?(method) && method.attribute.nil?
      end

      private def bind_receiver(subject, receiver_type)
        instance_type = receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: receiver_type.name, arguments: [].freeze) : receiver_type
        ::Parfe::TypeChecker::Types.bind_self(subject, receiver_type, instance_type)
      end

      # The type of the result of a method of the receiver. A new object is `self` as the result itself only, which is
      # then the object of the receiver. As `instance`, and as `self` in a type argument, it is only read: the result
      # is not another new object, and the receiver still has its object.
      private def bind_result(subject, receiver_type)

        unless new?(receiver_type)
          return bind_receiver(subject, receiver_type)
        end
        case subject
        when ::Parfe::TypeChecker::Types::SelfType
          receiver_type
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| bind_result(member, receiver_type) })
        else
          bind_receiver(subject, given(receiver_type, :view))
        end
      end

      # The type of the block of a method of the receiver. The block only reads a new object that is `self` in its
      # parameters, as `x` of `xs.tap { |x| x.size }`, which the receiver still has.
      private def bind_block(function, receiver_type)
        unless new?(receiver_type)
          bound = bind_receiver(function, receiver_type)
          return bound.is_a?(::Parfe::TypeChecker::Types::Function) ? bound : function
        end
        function.with(
          parameters: function.parameters.map { |parameter| bind_receiver(parameter, given(receiver_type, :view)) },
          return_type: bind_receiver(function.return_type, receiver_type)
        )
      end

      # The block of `&:name`, which calls the method of the first value that it is given, with the others as the
      # arguments: `{ |element| element.name }`, and `{ |sum, element| sum + element }` of `reduce(0, &:+)`. The names
      # of its parameters are not names of the program.
      private def symbol_block(symbol, count, location)
        names = (0...count).map { |index| :"&#{index}" }
        parameters = ::Parfe::AST::ParametersNode.new(
          requireds: names.map { |name| ::Parfe::AST::RequiredParameterNode.new(name: name, name_location: location, type: nil, location: location) },
          optionals: [].freeze, rest: nil, keywords: [].freeze, keyword_rest: nil, block: nil, location: location
        )
        values = names.map { |name| ::Parfe::AST::LocalVariableReadNode.new(name: name, location: symbol.location) }
        call = ::Parfe::AST::CallNode.new(
          receiver: values.fetch(0), name: symbol.value, name_location: symbol.location, type_arguments: [].freeze, type_arguments_location: nil,
          arguments: values.drop(1), block: nil, safe_navigation: false, location: symbol.location
        )
        ::Parfe::AST::BlockNode.new(parameters: parameters, body: ::Parfe::AST::StatementsNode.new(body: [call].freeze, location: location), location: location)
      end

      private def fresh_variable(name)
        ::Parfe::TypeChecker::Types::Variable.new(name: :"#{name}'#{@counter.count_up}")
      end

      # Checks the arguments against a method type. The type parameters of the method are inferred from the arguments
      # and the block. `changing` says that the method can change an object.
      #
      # `declaration` is the method of the call, with the declaration of the overload, where it is one of a class.
      private def check_arguments(name, method_type, mapping, receiver_type, arguments, argument_types, block, name_location, location, locals, outer, expected, foreign = false, changing = false, freezing: false, declaration: nil)

        # The instance variable of `unique T` whose object the method changes in place, which is of this call and not
        # of the calls in its arguments: it has no object in the block, which runs while the method has it
        in_use = outer.in_use
        # What the method does while its block runs is of this call too
        during = outer.during
        context = in_use || during ? outer.with(in_use: nil, during: nil) : outer
        renamed = mapping.dup
        method_type.type_parameters.each { |parameter| renamed[parameter.name] = fresh_variable(parameter.name) }
        renaming = renamed.dup.freeze
        free = method_type.type_parameters.map { |parameter| renaming.fetch(parameter.name) }.filter_map { |variable| variable.is_a?(::Parfe::TypeChecker::Types::Variable) ? variable.name : nil }
        # A method that changes its receiver can keep what it is given, as an element. Where a type argument of the
        # receiver is `own T`, it takes a new object, which is then an element of that receiver only.
        kept = changing ? taking_arguments(renaming) : renaming
        keeper = changing && receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? receiver_type.with(arguments: receiver_type.arguments.map { |argument| @definitions.taking(argument) }) : receiver_type
        seen = seen_arguments(renaming, receiver_type, foreign)
        typing = ::Parfe::TypeChecker::CallTypes.new(
          receiver_type: receiver_type, keeper: keeper, renaming: renaming, kept: kept, seen: seen.dup, foreign: foreign, changing: changing,
          freezing: freezing
        )
        parameters = method_type.parameters
        inferred = ::Hash.new()
        current = locals

        # The keyword arguments are the last argument without braces
        last = arguments[-1]
        keywords = last.is_a?(::Parfe::AST::KeywordHashNode) ? last : nil
        positional = (keywords ? arguments.take(arguments.size - 1) : arguments.dup).freeze
        positional_parameters = parameters.requireds + parameters.optionals
        rest_parameter = parameters.rest
        rest_parameters = rest_parameter ? ([rest_parameter].freeze) : ([].freeze)
        splat = positional.any? { |argument| argument.is_a?(::Parfe::AST::SplatNode) }
        if !splat
          maximum = parameters.rest ? nil : positional_parameters.size
          if positional.size < parameters.requireds.size || (maximum && positional.size > maximum)
            expected_count = maximum == parameters.requireds.size ? "#{maximum}" : (maximum ? "#{parameters.requireds.size}..#{maximum}" : "#{parameters.requireds.size} or more")
            error("`#{name}` takes #{expected_count} arguments, but #{positional.size} given", name_location)
          end
        end
        # The values of the arguments, by the indexes of the positional ones and the names of the keywords, and the
        # types of the positional ones
        values = ::Hash.new()
        positional_types = ::Hash.new()
        # The parameter of the next argument. After a splat of an array, whose number of elements is not known, it is
        # nil, and `spread` is where that splat is: an argument from there on can be of any parameter from there on.
        position = 0
        spread = nil
        # The number of the arguments that are known to be given
        count = 0
        positional.each_with_index do |argument, index|
          given = argument_types ? argument_types[index] : nil
          if argument.is_a?(::Parfe::AST::SplatNode) && given.nil?
            splatted = synthesize(argument, current, context)
            current = splatted.locals
            elements = splat_elements(splatted.type)
            element_types = elements ? elements.dup.freeze : ([splat_element(splatted.type)].freeze)
            positional_types[index] = ::Parfe::TypeChecker::Types.union(element_types)
            count += elements ? elements.size : 0
            tuple_position = position
            if elements && tuple_position
              # The elements of a tuple are the arguments in their order
              next_position = tuple_position
              element_types.each do |element|
                parameter = positional_parameters[next_position] || rest_parameter
                if parameter
                  check_argument(argument, element, prepared(parameter, typing), free, inferred, current, context)
                end
                next_position += 1
              end
              position = next_position
            else
              start = spread || position || 0
              spread = start
              position = nil
              candidates = (positional_parameters.drop(start) + rest_parameters).map { |parameter| prepared(parameter, typing) }
              element_types.each do |element|
                check_spread(argument, element, candidates, free, inferred, current, context)
              end
            end
          elsif position.nil?
            count += 1
            typed = given ? ::Parfe::TypeChecker::Typed.new(type: given, locals: current) : synthesize(argument, current, context)
            positional_types[index] = typed.type
            current = typed.locals
            candidates = (positional_parameters.drop(spread || 0) + rest_parameters).map { |parameter| prepared(parameter, typing) }
            check_spread(argument, typed.type, candidates, free, inferred, current, context)
          else
            count += 1
            parameter = positional_parameters[position] || rest_parameter
            position += 1
            if argument.is_a?(::Parfe::AST::SplatNode) || parameter.nil?
              current = given ? current : synthesize(argument, current, context).locals
            else
              checked = check_argument(argument, given, prepared_argument(parameter, typing), free, inferred, current, context)
              positional_types[index] = checked.type
              current = frozen_state(settled(checked, current, parameter, typing, inferred), checked.type, checked.value)
              value = checked.value
              if value
                values[index] = value
              end
            end
          end
        end
        if splat && argument_types.nil?
          # A splat of an array can give any number of arguments, and one of a tuple gives its elements
          maximum = parameters.rest ? nil : positional_parameters.size
          if (spread.nil? && count < parameters.requireds.size) || (maximum && count > maximum)
            expected_count = maximum == parameters.requireds.size ? "#{maximum}" : (maximum ? "#{parameters.requireds.size}..#{maximum}" : "#{parameters.requireds.size} or more")
            error("`#{name}` takes #{expected_count} arguments, but #{count}#{spread ? " or more".freeze : "".freeze} given", name_location)
          end
        end

        if keywords
          given_names = ::Array.new()
          # Whether `**options` of a hash gives keywords whose names are not known
          spread_keywords = false
          keywords.elements.each do |element|
            key = element.is_a?(::Parfe::AST::AssocNode) ? element.key : nil
            if element.is_a?(::Parfe::AST::AssocNode) && key.is_a?(::Parfe::AST::SymbolNode)
              keyword = key.value
              given_names << keyword
              parameter = parameters.required_keywords[keyword] || parameters.optional_keywords[keyword] || parameters.keyword_rest
              if parameter
                checked = check_argument(element.value, nil, prepared_argument(parameter, typing), free, inferred, current, context)
                current = frozen_state(settled(checked, current, parameter, typing, inferred), checked.type, checked.value)
                value = checked.value
                if value
                  values[keyword] = value
                end
              else
                error("`#{name}` has no keyword `#{keyword}`", key.location)
                current = synthesize(element.value, current, context).locals
              end
            elsif element.is_a?(::Parfe::AST::AssocSplatNode)
              # The values of `**options` are the arguments of the keywords of their names, or of any keyword
              spread_typed = synthesize(element.value, current, context)
              current = spread_typed.locals
              spread_type = spread_typed.type
              fields = spread_type.is_a?(::Parfe::TypeChecker::Types::Record) ? spread_type.fields : nil
              if fields
                fields.each do |record_field|
                  keyword = record_field.name
                  field = record_field.type
                  parameter = parameters.required_keywords[keyword] || parameters.optional_keywords[keyword] || parameters.keyword_rest
                  if parameter
                    given_names << keyword
                    check_argument(element.value, field, prepared(parameter, typing), free, inferred, current, context)
                  else
                    error("`#{name}` has no keyword `#{keyword}`", element.value.location)
                  end
                end
              else
                spread_keywords = true
                keyword_rest = parameters.keyword_rest
                candidates = parameters.required_keywords.values + parameters.optional_keywords.values + (keyword_rest ? ([keyword_rest].freeze) : ([].freeze))
                check_spread(element.value, hash_value(spread_type), candidates.map { |parameter| prepared(parameter, typing) }, free, inferred, current, context)
              end
            else
              current = synthesize(element.key, current, context).locals
            end
          end
          missing = parameters.required_keywords.keys - given_names
          if !spread_keywords && !missing.empty?
            error("`#{name}` needs the keywords #{missing.map { |keyword| "`#{keyword}`" }.join(", ".freeze)}", name_location)
          end
        elsif !parameters.required_keywords.empty?
          error("`#{name}` needs the keywords #{parameters.required_keywords.keys.map { |keyword| "`#{keyword}`" }.join(", ".freeze)}", name_location)
        end

        # The expected type decides the type parameters that the arguments did not, before the block, as `Array⟨U⟩` of
        # `map`
        # A type parameter that the expected type decides as `own T` takes new objects from the block, so that the
        # result has them as it says: `Array⟨own T⟩` of `map` with a block that creates its value.
        taken = ::Array.new()
        if expected && !free.empty? && !expected.is_a?(::Parfe::TypeChecker::Types::Void) && !expected.is_a?(::Parfe::TypeChecker::Types::Unknown)
          decided_before = inferred.keys
          infer_expected(prepared_result(method_type.return_type, typing), expected, free, inferred)
          (inferred.keys - decided_before).each do |variable|
            if represented?(inferred.fetch(variable))
              taken << variable
            end
          end
        end

        method_block = method_type.block
        # The objects that the block keeps, as the method says, or one of those that the call can run
        blocks = (method_block ? [method_block].freeze : ([].freeze)) + (during ? during.blocks : ([].freeze))
        kept_objects = blocks.flat_map { |one| one.kept }.uniq.freeze
        if method_block && !kept_objects.empty? && !method_block.escaping
          targets = keeping_targets(name, kept_objects, during, positional, keywords, parameters, values, splat, current, typing)
          during = during ? during.with(kept: targets) : ::Parfe::TypeChecker::During.new(families: [].freeze, keeps: false, kept: targets)
        end
        # What the method says of the state where its block leaves it, as `blk leaves ensures φ`
        if during && declaration && method_block && blocks.any? { |one| one.leaves }
          during = during.with(leaving: leaving_call(declaration, during, receiver_type, arguments, values, current))
        end
        # A block in a round of another block keeps what that one keeps
        if during && !context.keeping.empty? && method_block && !method_block.escaping
          during = during.with(kept: during.kept + context.keeping.map { |keeping| keeping.with(pairs: [].freeze) })
        end
        # What the method gives its block, as `blk takes elements, object` says
        if block && during && during.receiver && declaration && method_block && !method_block.escaping
          given = given_values(declaration, during, receiver_type, arguments, values, current)
          unless given.empty?
            during = during.with(given: given)
          end
        end
        breaks = ::Parfe::Shared::Log.new()
        # The method begins after its arguments, and calls the block
        entry = current
        # The block that the method calls
        run = nil
        changes = false
        raised_count = context.raised.size
        case block
        when ::Parfe::AST::BlockNode
          if method_block
            function = block_type(prepared_block(method_block.function, typing), inferred, taken)
            if function.is_a?(::Parfe::TypeChecker::Types::Function)
              current = used_block(block, function, method_block.escaping, free, inferred, breaks, current, context, in_use, during)
              run = method_block.escaping ? nil : block
              changes = !method_block.escaping && changing_block?(block, entry, context)
            end
          else
            error("`#{name}` takes no block", block.location)
            current = synthesize_arguments([].freeze, nil, current, context)
          end
        when ::Parfe::AST::BlockArgumentNode
          expression = block.expression
          if method_block.nil?
            error("`#{name}` takes no block", block.location)
          elsif expression.is_a?(::Parfe::AST::SymbolNode)
            # `&:name` is the block that calls the method of what it is given: `{ |element| element.name }`
            function = block_type(prepared_block(method_block.function, typing), inferred, taken)
            if function.is_a?(::Parfe::TypeChecker::Types::Function)
              if function.parameters.empty?
                error("`&:#{expression.value}` calls `#{expression.value}` of what the block is given, and the block of `#{name}` is given nothing", block.location)
              else
                called = symbol_block(expression, function.parameters.size, block.location)
                current = used_block(called, function, method_block.escaping, free, inferred, breaks, current, context, in_use, during)
                run = method_block.escaping ? nil : called
                changes = !method_block.escaping && changing_block?(called, entry, context)
              end
            end
          elsif expression.is_a?(::Parfe::AST::LocalVariableReadNode) && noescape_local?(expression, current)
            # A block that does not escape is passed only to a parameter that does not escape
            if method_block.escaping
              error("`#{expression.name}` does not escape, and cannot be passed to an escaping block", expression.location)
            end
            if in_use
              error("`#{name}` changes the object of `#{in_use}`, and `#{expression.name}` can assign `#{in_use}` meanwhile: write the block here", expression.location)
            end
            # The block is the code of the caller, which the method calls
            block_frame = context.frame
            if block_frame
              check_invariants(block_frame, current, "where `#{expression.name}` is called", expression.location)
            end
            check_taken(current, "where `#{expression.name}` is called", expression.location)
            check_captured(expression, current, context)
            if during
              check_kept_given(during.kept, during.callee || name.to_s, expression.name, current, context, expression.location)
              check_leaving_given(during, during.callee || name.to_s, expression.name, context, expression.location)
            end
            current = after_block(current, expression.location, context, during)
            changes = true
          else
            given = check_argument(expression, nil, ::Parfe::TypeChecker::Types.optional(block_type(prepared_block(method_block.function, typing), inferred, taken)), free, inferred, current, context)
            current = given.locals
            # The method calls the lambda, which can run the methods of `self`
            if untracked?(context)
              given_frame = context.frame
              if given_frame && open_self?(given_frame, context)
                check_invariants(given_frame, current, "before calling `#{name}`", expression.location)
              end
              if given_frame.nil? || open_self?(given_frame, context)
                current = restored(current, context)
                changes = true
              end
            end
            # The method calls the lambda, which is not known there to be one that is not proved to end
            if function?(given.type) && (!method_block.escaping || typing.foreign)
              trust_function(expression.location, context)
            end
          end
        else
          if method_block && method_block.required
            error("`#{name}` needs a block", name_location)
          end
        end
        if declaration && kernel_loop?(declaration)
          leave_loop(raised_count, context)
        end

        # The type parameters that nothing decided are their upper bounds, and `unknown` without one. The others are
        # subtypes of their upper bounds, which can refer to the type parameters.
        decided = inferred.keys
        method_type.type_parameters.each_with_index do |parameter, index|
          variable = free.fetch(index)
          declared = parameter.upper_bound
          unless inferred.key?(variable)
            inferred[variable] = declared ? closed_type(::Parfe::TypeChecker::Types.substitute(bind_receiver(::Parfe::TypeChecker::Types.substitute(declared, renaming), receiver_type), inferred), free) : unknown_type
          end
        end
        method_type.type_parameters.each_with_index do |parameter, index|
          variable = free.fetch(index)
          declared = parameter.upper_bound
          argument = inferred[variable]
          if declared && argument && decided.include?(variable)
            bound = ::Parfe::TypeChecker::Types.substitute(bind_receiver(::Parfe::TypeChecker::Types.substitute(declared, renaming), receiver_type), inferred)
            unless subtype?(argument, bound)
              owner = name == :new && receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? receiver_type.name.join("::".freeze) : name.to_s
              error("the type parameter `#{parameter.name}` of `#{owner}` is `#{argument}`, which is not `#{bound}`", name_location)
            end
          end
        end
        if changing
          # A method that changes an object can give what it takes as `T` to another place of `T`, as an array that it is
          # given too, so its `T` is not an object of the representation, which is in one place. The objects of a
          # type parameter that the expected type decided are new.
          method_type.type_parameters.each_with_index do |parameter, index|
            variable = free.fetch(index)
            argument = inferred[variable]
            if argument && !taken.include?(variable) && represented?(argument)
              owner = name == :new && receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? receiver_type.name.join("::".freeze) : name.to_s
              error("the type parameter `#{parameter.name}` of `#{owner}` is `#{argument}`, which a method with `modifies` does not take: it can keep the objects in two places", name_location)
            end
          end
        end
        method_type.raises.each { |exception| raise_exception(::Parfe::TypeChecker::Types.substitute(prepared(exception, typing), inferred), name_location, context) }
        # A call with a block is also the value of a `break` in the block
        return_type = ::Parfe::TypeChecker::Types.union(([read_arguments(prepared_result(method_type.return_type, typing), inferred, taken)].freeze) + breaks.to_a.map { |broken| broken.type })
        type_arguments = ::Hash.new()
        method_type.type_parameters.each { |parameter| type_arguments[parameter.name] = ::Parfe::TypeChecker::Types.substitute(renaming.fetch(parameter.name), inferred) }
        ::Parfe::TypeChecker::Called.new(
          type: return_type, locals: current, inferred: inferred.dup, overload: 0, values: values.dup, argument_types: positional_types.dup, block: run, broken: !breaks.empty?, entry: entry,
          changes: changes, type_arguments: type_arguments.dup
        )
      end

      # Whether the block of a call, which does not escape, can change an object that was there: it assigns an instance
      # variable, calls a method that can change a field, or calls the block of the method, which changes anything.
      # What it does to the objects that it creates is of them too, as the calls are known by their names.
      # The type of the method, a parameter or an exception, as the call reads it. Another object sees the
      # representation of the receiver, which the method declares with `own`, as views, and gives its parameters of the
      # representation new objects. The `own` in the type arguments of the receiver is of the object whose field it is.
      private def prepared(subject, typing)
        declared = typing.foreign ? ::Parfe::TypeChecker::Types.adapt(subject, :own, :unique) : subject
        bind_receiver(::Parfe::TypeChecker::Types.substitute(declared, typing.kept), typing.keeper)
      end

      # The type of a parameter as the call reads it: a method of the program freezes what its parameters of `frozen T`
      # take, where its body begins
      private def prepared_argument(parameter, typing)
        prepared(typing.freezing ? ::Parfe::TypeChecker::Types.freezing(parameter) : parameter, typing)
      end

      # The type of the result as the call reads it. The objects of the representation of the receiver in its type
      # arguments are only read through a shared receiver or a view, as the elements of `xs :: Array⟨own Counter⟩`.
      private def prepared_result(subject, typing)
        declared = typing.foreign ? ::Parfe::TypeChecker::Types.read(subject) : subject
        bind_result(read_arguments(declared, typing.seen, [].freeze), typing.receiver_type)
      end

      # The type of the block as the call reads it: the block of another object reads what the method gives it of its
      # representation, and gives it new objects
      private def prepared_block(function, typing)
        declared =
          if typing.foreign && function.is_a?(::Parfe::TypeChecker::Types::Function)
            function.with(
              parameters: function.parameters.map { |parameter| ::Parfe::TypeChecker::Types.read(parameter) },
              return_type: ::Parfe::TypeChecker::Types.adapt(function.return_type, :own, :unique)
            )
          else
            function
          end
        bound = declared.with(
          parameters: declared.parameters.map { |parameter| read_arguments(parameter, typing.seen, [].freeze) },
          return_type: ::Parfe::TypeChecker::Types.substitute(declared.return_type, typing.kept)
        )
        bind_block(bound, typing.receiver_type)
      end

      # The variables after an argument of the parameter, which `checked` is. A new object that a type argument of
      # `own T` takes is of the representation from then on, as the element that it is, and not only read, as one that
      # another object takes is.
      private def settled(checked, before, parameter, typing, inferred)
        variable = checked.variable
        local = variable ? before.get(variable) : nil
        unless typing.changing && variable && local && new?(local.current)
          return checked.locals
        end
        declared = typing.foreign ? ::Parfe::TypeChecker::Types.adapt(parameter, :own, :unique) : parameter
        plain = bind_receiver(::Parfe::TypeChecker::Types.substitute(declared, typing.renaming), typing.receiver_type)
        plain == prepared(parameter, typing) ? checked.locals : checked.locals.narrow(variable, transfer(local.current, ::Parfe::TypeChecker::Types.substitute(plain, inferred)))
      end

      private def changing_block?(node, locals, context)

        body = node.body
        !assigned_fields(body, context).empty? || !changed_families(body, locals, context).empty? || disturbs?(body, context)
      end

      # Whether what a call says of the method where it returns is not known: a `break` in the block leaves the method
      # where it calls the block, and a method of `extern`, whose contract is not proved, is declared with a block
      # that changes nothing that the contract reads
      private def unknown_return?(called, method)
        called.broken || (called.changes && extern_method?(method))
      end

      # The type arguments of the receiver where a call reads them, in its result and in the parameters of its block. An
      # object of the representation in them, as `own Counter` of `Array⟨own Counter⟩`, is of the receiver: it is of
      # the representation of `self` only where the receiver is, and a shared receiver or a view has it as its own,
      # which the others only read.
      private def seen_arguments(mapping, receiver_type, foreign)
        found = members(receiver_type)
        shared = foreign && !found.empty? && found.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership != :own && !sole?(member.ownership) }
        unless shared
          return mapping
        end
        seen = ::Hash.new()
        mapping.each { |name, argument| seen[name] = ::Parfe::TypeChecker::Types.read(argument) }
        seen
      end

      # The type arguments as a method that changes its receiver takes them: a new object for `own T`
      private def taking_arguments(mapping)
        taken = ::Hash.new()
        mapping.each { |name, argument| taken[name] = @definitions.taking(argument) }
        taken
      end

      # The type with the type arguments where its values are read: a result, or a parameter of a block. An object that
      # a type argument says is of the representation is that as the value itself, as `xs.fetch(0)` and the parameter
      # of the block of `each`. In another object that has it too, as the array of `xs.dup`, it is only read, so that
      # it is an element of one object. `kept` are the type parameters whose objects are new.
      private def read_arguments(subject, mapping, kept)

        case subject
        when ::Parfe::TypeChecker::Types::Variable
          ::Parfe::TypeChecker::Types.substitute(subject, mapping)
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| read_arguments(member, mapping, kept) })
        when ::Parfe::TypeChecker::Types::Tuple
          # A pair of a key and a value, as the parameter of the block of `Hash#each`, is its members
          subject.with(types: subject.types.map { |member| read_arguments(member, mapping, kept) })
        else
          ::Parfe::TypeChecker::Types.substitute_read(subject, mapping, kept)
        end
      end

      # The type of the block with the types inferred for the type parameters. The block gives new objects for the
      # type parameters in `taken`.
      private def block_type(function, inferred, taken)
        given = ::Hash.new()
        inferred.each { |name, argument| given[name] = taken.include?(name) ? @definitions.taking(argument) : argument }
        function.with(
          parameters: function.parameters.map { |parameter| read_arguments(parameter, inferred, taken) },
          return_type: ::Parfe::TypeChecker::Types.substitute(function.return_type, given)
        )
      end

      # Whether the type says an object of the representation, itself or in a type argument
      private def represented?(subject)
        ::Parfe::TypeChecker::Types.read(subject) != subject
      end

      # The types of the elements of `*pair` of a tuple, which are the arguments in their order. It is nil for the
      # other types, whose number of elements is not known.
      private def splat_elements(subject)
        found = members(subject)
        only = found.size == 1 ? found[0] : nil
        only.is_a?(::Parfe::TypeChecker::Types::Tuple) ? only.types : nil
      end

      # The type of the elements of `*xs` of an array, any of which can be an argument. The elements of another value
      # are not known.
      private def splat_element(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).map do |member|
          case member
          when ::Parfe::TypeChecker::Types::Tuple
            ::Parfe::TypeChecker::Types.union(member.types)
          when ::Parfe::TypeChecker::Types::ClassInstance
            member.name == [:Array].freeze ? member.arguments[0] || unknown_type : unknown_type
          else
            unknown_type
          end
        end)
      end

      # The type of the values of `**options` of a hash, any of which can be the argument of a keyword
      private def hash_value(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:Hash].freeze ? member.arguments[1] || unknown_type : unknown_type
        end)
      end

      # Checks a value of the type against the parameters that it can be the argument of: an element of a splat whose
      # number of elements is not known, and an argument after it. The first error is reported.
      private def check_spread(argument, given, candidates, free, inferred, locals, context)

        candidates.dup.freeze.each do |parameter|
          reported = @diagnostics.size
          check_argument(argument, given, parameter, free, inferred, locals, context)
          if @diagnostics.size > reported
            return
          end
        end
      end

      # Checks an argument, inferring the free type variables of the parameter. The value is of the argument.
      private def check_argument(argument, given, parameter, free, inferred, locals, context)

        substituted = ::Parfe::TypeChecker::Types.substitute(parameter, inferred)
        open = ::Parfe::TypeChecker::Types.variables(substituted).any? { |variable| free.include?(variable) }
        if given
          check_enclosed(argument, given, locals, context)
          infer(substituted, given, free, inferred)
          unless subtype?(given, ::Parfe::TypeChecker::Types.substitute(substituted, inferred))
            error("expected `#{::Parfe::TypeChecker::Types.substitute(substituted, inferred)}`, but `#{given}`", argument.location)
          end
          return ::Parfe::TypeChecker::Typed.new(type: given, locals: locals)
        end
        unless open
          return check(argument, substituted, locals, context)
        end
        # The variable of a new object that a parameter that freezes it takes is frozen from then on, as where the type
        # has no type parameter
        frozen_parameter = members(substituted).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :freezing }
        read = frozen_parameter && argument.is_a?(::Parfe::AST::LocalVariableReadNode) ? local_read(argument, locals) : nil
        synthesized = read && new?(read.type) ? read : synthesize(argument, locals, context)
        check_enclosed(argument, synthesized.type, synthesized.locals, context)
        infer(substituted, widen(synthesized.type), free, inferred)
        bound = ::Parfe::TypeChecker::Types.substitute(substituted, inferred)
        typed = frozen_given(synthesized, bound)
        unless subtype?(typed.type, bound)
          error("expected `#{bound}`, but `#{typed.type}`", argument.location)
        end
        if argument.is_a?(::Parfe::AST::LocalVariableReadNode) && read && synthesized.equal?(read)
          return typed.with(locals: typed.locals.narrow(argument.name, transfer(read.type, bound)), variable: argument.name)
        end
        typed
      end

      # A new object, or one that nothing else changes, that goes to a place that freezes what it takes, `:freezing`,
      # is frozen there, as Ruby freezes it, and from then on: the variable that has it is `frozen T` too. Its state is
      # the state of its version `frozen`, which is the state where it goes there. It stays as it is where a type that
      # does not freeze it takes it too, as a `view`.
      private def frozen_given(typed, expected)
        targets = members(expected).select { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) }
        changed = false
        ty = ::Parfe::TypeChecker::Types.union(members(typed.type).map do |member|
          accepting = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sole?(member.ownership) ? targets.select { |target| subtype?(member, target) } : ([].freeze)
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (member.ownership == :freezing || !accepting.empty? && accepting.all? { |target| target.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && target.ownership == :freezing })
            changed = true
            member.with(ownership: :frozen)
          else
            member
          end
        end)
        changed ? typed.with(type: ty, locals: frozen_state(typed.locals, ty, typed.value)) : typed
      end

      # A frozen object has the state of its version `frozen` in every state. The contract of a method whose parameter
      # is not `frozen`, as a `view`, reads the state of the argument where the method is called, which is so the state
      # that the caller reads.
      private def frozen_state(locals, ty, value)
        classes = members(ty)
        unless value && !classes.empty? && classes.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :frozen && @verifier.freezable?(member.name) }
          return locals
        end
        current = locals
        classes.filter_map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @verifier.state_family(member.name) : nil }.uniq.each do |family|
          current = current.assume(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(@values.frozen_version(family), [value].freeze), current.read(family, value)))
        end
        current
      end

      # Binds the free variables in `parameter` to make `argument` its subtype
      private def infer(parameter, argument, free, inferred)


        case parameter
        when ::Parfe::TypeChecker::Types::Variable
          if free.include?(parameter.name)
            existing = inferred[parameter.name]
            inferred[parameter.name] =
              if existing.nil?
                argument
              elsif subtype?(argument, existing)
                existing
              elsif subtype?(existing, argument)
                argument
              else
                ::Parfe::TypeChecker::Types.union([existing, argument].freeze)
              end
          end
        when ::Parfe::TypeChecker::Types::ClassInstance
          instances = members(argument).filter_map do |member|
            case member
            when ::Parfe::TypeChecker::Types::ClassInstance
              @subtyping.ancestors(member).find { |ancestor| ancestor.name == parameter.name }
            when ::Parfe::TypeChecker::Types::Tuple
              parameter.name == [:Array].freeze ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [::Parfe::TypeChecker::Types.union(member.types)].freeze) : nil
            else
              nil
            end
          end
          instances.each do |ancestor|
            parameter.arguments.each_with_index do |parameter_argument, index|
              argument_argument = ancestor.arguments[index]
              if argument_argument
                infer(parameter_argument, argument_argument, free, inferred)
              end
            end
          end
        when ::Parfe::TypeChecker::Types::Union
          # `T | nil` against `String | nil` binds `T` to `String`
          open = parameter.types.count { |member| opened?(member, free) }
          closed = parameter.types.reject { |member| opened?(member, free) }
          rest = ::Parfe::TypeChecker::Types.union(members(argument).reject { |member| closed.any? { |closed_member| subtype?(member, closed_member) } })
          if open == 1 && !rest.is_a?(::Parfe::TypeChecker::Types::Bottom)
            parameter.types.each do |member|
              if opened?(member, free)
                infer(member, rest, free, inferred)
              end
            end
          end
        when ::Parfe::TypeChecker::Types::Tuple
          if argument.is_a?(::Parfe::TypeChecker::Types::Tuple) && argument.types.size == parameter.types.size
            parameter.types.each_with_index { |member, index| infer(member, argument.types.fetch(index), free, inferred) }
          end
        when ::Parfe::TypeChecker::Types::Function
          if argument.is_a?(::Parfe::TypeChecker::Types::Function)
            parameter.parameters.each_with_index do |member, index|
              argument_parameter = argument.parameters[index]
              if argument_parameter
                infer(member, argument_parameter, free, inferred)
              end
            end
            infer(parameter.return_type, argument.return_type, free, inferred)
          end
        end
      end

      # Binds the free variables in the return type to the members of the expected type
      # Whether the type has a type parameter that is not inferred yet
      private def opened?(subject, free)
        ::Parfe::TypeChecker::Types.variables(subject).any? { |variable| free.include?(variable) }
      end

      private def infer_expected(return_type, expected, free, inferred)


        case return_type
        when ::Parfe::TypeChecker::Types::Variable
          if free.include?(return_type.name) && !inferred.key?(return_type.name)
            inferred[return_type.name] = expected
          end
        when ::Parfe::TypeChecker::Types::ClassInstance
          target = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == return_type.name }
          if target.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            return_type.arguments.each_with_index do |argument, index|
              target_argument = target.arguments[index]
              if target_argument
                infer_expected(argument, target_argument, free, inferred)
              end
            end
          end
        when ::Parfe::TypeChecker::Types::Union
          open = return_type.types.count { |member| opened?(member, free) }
          if open == 1
            closed = return_type.types.reject { |member| opened?(member, free) }
            rest = ::Parfe::TypeChecker::Types.union(members(expected).reject { |member| closed.any? { |closed_member| subtype?(member, closed_member) } })
            return_type.types.each do |member|
              if opened?(member, free)
                infer_expected(member, rest, free, inferred)
              end
            end
          end
        end
      end

      # The parameters of a block come from the function of the method, and its value decides the free type variables
      # of the return type. The variables the block assigns have their declared types after it.
      #
      # The block of a call. `in_use` is the instance variable of `unique T` whose object the method changes in place:
      # the method has the object while the block runs, so the instance variable has none in the block.
      private def used_block(node, function, escapes, free, inferred, breaks, locals, context, in_use, during)

        unless in_use && !escapes
          return block_node(node, function, escapes, free, inferred, breaks, locals, context, during)
        end
        block_node(node, function, escapes, free, inferred, breaks, locals.lend(in_use), context, during).return_lent(in_use)
      end

      # A block that does not escape raises its exceptions in the method, and collects the values of `break` in `breaks`.
      # An escaping block raises only the exceptions of its function, and cannot assign the variables outside it.
      #
      # The method calls the block where it has changed what `during` says, and goes on after it: a method that needs
      # the invariants of the class, which are proved before the call, has them where a round of the block ends.
      private def block_node(node, function, escapes, free, inferred, breaks, locals, context, during)

        parameter_types = function.parameters.map { |parameter| ::Parfe::TypeChecker::Types.substitute(parameter, inferred) }
        # A block runs any number of times: the variables and the instance variables that it assigns have unknown values
        # in it and after it. An escaping block runs after the method, which may have changed anything.
        assigned = assigned_names(node.body)
        fields = escapes ? ([].freeze) : assigned_fields(node.body, context)
        changes = escapes ? ::Parfe::TypeChecker::Changes.new(families: [].freeze, objects: [].freeze) : changes_of(node.body, assigned, locals, context)
        families = (changes.families + changes.objects.map { |family, _object| family }).uniq.freeze
        # A new object that a round gives is shared, and an escaping block has the new objects that it reads
        read = ::Array.new()
        collect_read(node.body, escapes, read)
        released = release(locals, read, nil)
        needed = !escapes && !during.nil? && during.keeps
        keeps = needed || (!escapes && keeps_invariants(node.body, locals, "before the block".freeze, node.location, context))
        running_families = during ? during.families : ([].freeze)
        unsettled = during ? during.unsettled : ([].freeze)
        inner = escapes ? escaped(released) : kept_invariants(forget_changes(released.havoc(assigned).havoc_fields(fields), changes).havoc_families(running_families), keeps, context, unsettled)
        unless escapes
          inner = held_rounds(inner, released, node, fields, during, context)
        end
        takes = escapes ? ([].freeze) : taken_names(node.body, context)
        parameters = node.parameters
        if parameters
          requireds = parameters.requireds
          first = parameter_types[0]
          # `|key, value|` takes the members of a tuple
          spread = requireds.size > 1 && parameter_types.size == 1 && first.is_a?(::Parfe::TypeChecker::Types::Tuple)
          types = spread && first.is_a?(::Parfe::TypeChecker::Types::Tuple) ? first.types : parameter_types
          requireds.each_with_index do |parameter, index|
            given = types[index] || nil_type
            parameter_type = closed_type(given, free)
            case parameter
            when ::Parfe::AST::RequiredParameterNode
              annotation = parameter.type
              declared = annotation ? resolve(annotation, context) : parameter_type
              inner = declare_local(parameter.name, :let, handed(declared), inner, parameter.name_location)
              if during && owned?(declared)
                inner = inner.held(parameter.name, during.given_from)
              end
              # What the method gives a member of a tuple is of a parameter that takes the member, and not the tuple
              said = during ? during.given[index] : nil
              known = said && said.member == spread ? said : nil
              local = inner.get(parameter.name)
              if known && local && local.value
                inner = inner.assume(known.fact ? ::Parfe::TypeChecker::SMT.conjunction([known.fact, ::Parfe::TypeChecker::SMT.equality(local.value, known.term)].freeze) : ::Parfe::TypeChecker::SMT.equality(local.value, known.term))
              end
            when ::Parfe::AST::MultiTargetNode
              inner = declare_targets(parameter, :let, parameter_type, inner)
            end
          end
        end
        return_type = ::Parfe::TypeChecker::Types.substitute(function.return_type, inferred)
        open = ::Parfe::TypeChecker::Types.variables(return_type).any? { |variable| free.include?(variable) }
        closed = !open && !return_type.is_a?(::Parfe::TypeChecker::Types::Void)
        nexts = ::Parfe::Shared::Log.new()
        raised = ::Parfe::Shared::Log.new()
        block_context =
          if escapes
            context.with(
              raised: raised, breaks: nil, nexts: nexts, next_type: closed ? return_type : nil, escaping: :block,
              outer: locals.variables.keys, frame: nil, writer: writing_frame(context), rescues: [].freeze, cleanup: [].freeze, round_cleanup: [].freeze,
              loop_invariants: nil, loop_decreasing: nil, keeping: [].freeze, held: context.held + locals.variables.keys, takes: [].freeze, keeps: false, unending: false
            )
          else
            # The code that leaves the block leaves the method that runs it
            leaving = during ? during.leaving : nil
            left_keeping = leaving ? keeping_round(node, fields, families, inner, context, leaving.kept) : ([].freeze)
            running =
              if during && (needed || leaving || !during.families.empty?)
                [::Parfe::TypeChecker::Running.new(context: context, families: during.families, keeps: needed, leaving: leaving, keeping: left_keeping, unsettled: unsettled)].freeze
              else
                [].freeze
              end
            context.with(
              breaks: breaks, nexts: nexts, next_type: closed ? return_type : nil, cleanup: context.cleanup + running, round_cleanup: [].freeze,
              loop_invariants: nil, loop_decreasing: nil, keeping: keeping_round(node, fields, families, inner, context, during ? during.kept : [].freeze),
              held: context.held + locals.variables.keys, takes: takes, keeps: keeps, unsettled: unsettled
            )
          end
        raised_count = context.raised.size
        body = body_statements(node.body, inner, block_context, closed ? return_type : nil)
        unless escapes
          # An exception leaves the block through the method that calls it
          leave_call(context.raised, raised_count, during, context)
        end
        unless body.type.is_a?(::Parfe::TypeChecker::Types::Bottom)
          check_round(body.locals, block_context, "at the end of the block".freeze, node.location)
          check_keeping(body.locals, block_context.keeping, "at the end of the block".freeze, node.location)
        end
        if open
          last = node.body.is_a?(::Parfe::AST::StatementsNode) ? node.body.body.last : nil
          if last
            check_enclosed(last, body.type, body.locals, context)
          end
          infer(return_type, widen(::Parfe::TypeChecker::Types.union([body.type].freeze + nexts.to_a)), free, inferred)
        end
        raised.to_a.each do |exception|
          unless function.raises.any? { |declared| subtype?(exception.type, declared) }
            error("`#{exception.type}` can be raised in the escaping block, but `#{function}` does not raise it", exception.location)
          end
        end
        after = kept_invariants(forget_changes(released.reset(assigned).havoc_fields(fields), changes), keeps, context, unsettled)
        escapes ? after : kept_after(after, released, during)
      end

      # What the block of a call keeps is as it was before the call after its rounds, as each round keeps it
      private def kept_after(after, before, during)
        unless during
          return after
        end
        during.kept.reduce(after) do |current, keeping|
          kept_state(keeping.bound, before).reduce(current) do |state, (family, object)|
            state.assume(::Parfe::TypeChecker::SMT.equality(state.read(family, object), before.read(family, object)))
          end
        end
      end

      # The free variables that are not inferred yet are `unknown`
      private def closed_type(subject, free)
        mapping = ::Hash.new()
        ::Parfe::TypeChecker::Types.variables(subject).each do |variable|
          if free.include?(variable)
            mapping[variable] = unknown_type
          end
        end
        ::Parfe::TypeChecker::Types.substitute(subject, mapping)
      end

      # The method of the receiver type, searched in the ancestors
      private def lookup(receiver_type, name, depth = 2)

        if depth <= 0
          return nil
        end
        case receiver_type
        when ::Parfe::TypeChecker::Types::ClassInstance
          @subtyping.ancestors(receiver_type).each do |ancestor|
            definition = @definitions.class_definition(ancestor.name)
            method = definition ? definition.methods[name] : nil
            if definition && method
              return ::Parfe::TypeChecker::Found.new(method: method, mapping: @subtyping.mapping(definition.type_parameters, ancestor.arguments))
            end
          end
          nil
        when ::Parfe::TypeChecker::Types::ClassSingleton
          singleton_lookup(receiver_type.name, name) || lookup(class_type(:Class), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Interface
          definition = @definitions.class_definition(receiver_type.name)
          method = definition ? definition.methods[name] : nil
          if definition && method
            ::Parfe::TypeChecker::Found.new(method: method, mapping: @subtyping.mapping(definition.type_parameters, receiver_type.arguments))
          else
            lookup(class_type(:Object), name, depth - 1)
          end
        when ::Parfe::TypeChecker::Types::Nil
          lookup(class_type(:NilClass), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Literal
          lookup(@subtyping.literal_class(receiver_type), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Bool
          lookup(class_type(:TrueClass), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Tuple
          lookup(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [::Parfe::TypeChecker::Types.union(receiver_type.types)].freeze), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Record
          lookup(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [class_type(:Symbol), ::Parfe::TypeChecker::Types.union(receiver_type.types)].freeze), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Function
          function_method(receiver_type, name) || lookup(class_type(:Proc), name, depth - 1)
        when ::Parfe::TypeChecker::Types::Variable
          lookup(class_type(:Object), name, depth - 1)
        else
          nil
        end
      end

      # The singleton methods of a class and its superclasses
      private def singleton_lookup(class_name, name)
        current = (class_name.dup.freeze).freeze
        seen = ::Array.new()
        steps = ::Parfe::TypeChecker::Checker::DEPTH
        while steps > 0 && current && !seen.include?(current)

          steps -= 1
          seen << current
          definition = @definitions.class_definition(current)
          method = definition ? definition.singleton_methods[name] : nil
          if method
            return ::Parfe::TypeChecker::Found.new(method: method, mapping: {}.freeze)
          end
          superclass = definition ? definition.superclass : nil
          current = superclass ? superclass.name : nil
        end
        nil
      end

      # Whether `self` is an object of the module, which a protected method of it is called in
      private def protected_caller?(owner, context)
        self_type = context.self_type
        if self_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @subtyping.ancestors(self_type).any? { |ancestor| ancestor.name == owner }
          return true
        end
        opened = @subtyping.opened(self_type)
        !opened.empty? && opened.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @subtyping.ancestors(member).any? { |ancestor| ancestor.name == owner } }
      end

      # `call` of a function value
      private def function_method(function, name)
        unless name == :call || name == :[] || name == :===
          return nil
        end
        parameters = ::Parfe::TypeChecker::Parameters.new(
          requireds: function.parameters, optionals: [].freeze, rest: nil, required_keywords: {}.freeze, optional_keywords: {}.freeze, keyword_rest: nil
        )
        method_type = ::Parfe::TypeChecker::MethodType.new(type_parameters: [].freeze, parameters: parameters, block: nil, return_type: function.return_type, raises: function.raises)
        ::Parfe::TypeChecker::Found.new(method: ::Parfe::TypeChecker::MethodDefinition.new(name: name, owner: [:Proc].freeze, singleton: false, visibility: :public, overloads: [method_type].freeze, node: nil), mapping: {}.freeze)
      end

      # Whether the method is the call of a function value
      private def function_call?(method)
        method.node.nil? && method.owner == [:Proc].freeze
      end

      private def function?(subject)
        members(subject).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Function) }
      end

      # A lambda or an escaping block is called there. That it ends is not proved, as it can call itself through the
      # variable or the object that keeps it, so the method that calls it is taken to end, unless it says itself that it
      # may not, or that it is trusted to.
      private def trust_function(location, context)
        unless diverging?(context) || trusting?(context)
          @trusted_functions << location
        end
      end

      # `new C(...)` calls `initialize`. The type arguments of the class are inferred from the arguments when they are
      # not written.
      private def new_instance(node, locals, context, expected)

        type_node = node.type
        instance_type = nil
        case type_node
        when ::Parfe::AST::Types::Self
          self_type = context.self_type
          instance_type = self_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? @definitions.class_definition(self_type.name)&.self_type : (self_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? self_type : nil)
        else
          resolved = resolve(type_node, context)
          if resolved.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            instance_type = resolved
          else
            unless resolved.is_a?(::Parfe::TypeChecker::Types::Invalid)
              error("`new` needs a class, but `#{resolved}`", type_node.location)
            end
          end
        end
        resolved_instance = instance_type
        definition = resolved_instance ? @definitions.class_definition(resolved_instance.name) : nil
        unless resolved_instance && definition
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, node.block, locals, context))
        end
        arguments = node.positional && definition.kind == :data ? named_fields(node, definition) : node.arguments
        if definition.kind == :module || definition.kind == :interface
          error("`#{resolved_instance}` is a #{definition.kind}, which has no instances", type_node.location)
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(arguments, node.block, locals, context))
        end
        if resolved_instance.name == [:Ractor].freeze
          error("a Ractor is created by `ractor […] { … }`, whose body sees only the variables that it lists".freeze, type_node.location)
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(arguments, node.block, locals, context))
        end
        if definition.private_new && context.class_name != definition.name
          error("`#{resolved_instance}` has `private new`, and is created only in its methods", type_node.location)
        end
        if stop_iteration?(resolved_instance)
          error("`#{resolved_instance}` is not created: `loop` ends where its block raises a `StopIteration`, which the proofs read as stopping the program, so leave a loop by `break`", type_node.location)
        end
        abstract_names = abstract_methods(resolved_instance)
        unless abstract_names.empty?
          error("`#{resolved_instance}` has abstract methods, and cannot be created: #{abstract_names.map { |name| "`#{name}`" }.join(", ".freeze)}", type_node.location)
        end
        # The type arguments that are not written are inferred as the type parameters of `initialize`
        receiver = resolved_instance
        inferring = ::Array.new()
        if resolved_instance.arguments.empty? && !definition.type_parameters.empty?
          definition.type_parameters.each { |parameter| inferring << parameter }
          receiver = ::Parfe::TypeChecker::Types::ClassInstance.new(name: resolved_instance.name, arguments: definition.type_parameters.map { |parameter| ::Parfe::TypeChecker::Types::Variable.new(name: parameter.name) })
        end
        # The object is of the type as it is written, with its `own`, which is not the representation of another object
        # that the caller reads: it is of the type with the type parameters only where they are inferred
        created = inferring.empty? ? ::Parfe::TypeChecker::Types::SelfType.new() : receiver
        found = lookup(receiver, :initialize)
        if type_node.is_a?(::Parfe::AST::Types::Self)
          check_initializers(definition, found, type_node.location, context)
        end
        unless found
          # What `new` of a class of `extern` takes is not known until its `initialize` is declared
          undeclared = undeclared_initialize(receiver)
          if undeclared
            error("`#{undeclared.join("::".freeze)}` does not declare `initialize`, which `new` calls: declare it in `extern`", type_node.location)
            return ::Parfe::TypeChecker::Typed.new(type: receiver.with(ownership: :fresh), locals: synthesize_arguments(arguments, node.block, locals, context))
          end
          # A class without `initialize` has the one of `BasicObject`, which takes no arguments
          parameters = ::Parfe::TypeChecker::Parameters.new(requireds: [].freeze, optionals: [].freeze, rest: nil, required_keywords: {}.freeze, optional_keywords: {}.freeze, keyword_rest: nil)
          implicit = ::Parfe::TypeChecker::MethodType.new(type_parameters: inferring, parameters: parameters, block: nil, return_type: created, raises: [].freeze)
          called = check_arguments(:new, implicit, {}.freeze, receiver, arguments, nil, node.block, type_node.location, node.location, locals, context, expected, true, true)
          called_type = called.type
          created_type = called_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? called_type.with(ownership: :fresh) : called_type
          name = @values.fresh("new".freeze, created_type)
          unless definition.kind == :data
            @values.declare_created(name)
          end
          return ::Parfe::TypeChecker::Typed.new(type: created_type, locals: called.locals.created(name), value: ::Parfe::TypeChecker::SMT.named(name))
        end
        overload = found.method.overloads.fetch(0)
        constructor = overload.with(type_parameters: overload.type_parameters + inferring, return_type: created)
        # The block runs while `initialize` does
        during = node.block ? during_call([[receiver, found.method].freeze].freeze, nil, nil, locals, context).with(keeps: creation_reads_self?(found.method, context)) : nil
        called = check_arguments(
          :new, constructor, found.mapping, receiver, arguments, nil, node.block, type_node.location, node.location, locals,
          during ? context.with(during: during) : context, expected, true, true, freezing: freezing_method?(found.method)
        )
        new_object(
          found.method, definition, arguments, called.values, ::Parfe::TypeChecker::Typed.new(type: called.type, locals: called.locals), called.entry, type_node.location, locals, context,
          dispatch: type_node.is_a?(::Parfe::AST::Types::Self), call: node.location
        )
      end

      # The values of the fields of a `data` in their order, as the keywords that `new` takes
      private def named_fields(node, definition)
        fields = definition.fields
        # The formula has the error of another number of them
        if node.arguments.size != fields.size || fields.empty?
          return (node.arguments).freeze
        end
        elements = node.arguments.zip(fields).filter_map do |argument, field|
          field ? ::Parfe::AST::AssocNode.new(key: ::Parfe::AST::SymbolNode.new(value: field.name, location: argument.location), value: argument, location: argument.location) : nil
        end
        [::Parfe::AST::KeywordHashNode.new(elements: elements, location: node.location)].freeze
      end

      # `ractor [n, xs] { ... }` runs its body in another Ractor, which shares no object with this one: Ruby gives it a
      # copy of each variable, or the object itself where it does not change, as a frozen value, and runs it with the
      # Ractor as `self`. The body is read as an escaping block whose variables are those copies, of the types of the
      # variables: it changes only the objects that it creates, calls only the methods of the others that change nothing,
      # as `send` of a `Ractor::Port`, and `puts` and the other methods of `Kernel` on `self`, and raises no checked
      # exception, which `value` would give as a `Ractor::RemoteError`. The object is a `Ractor⟨T⟩` of what the body
      # returns, which `value` waits for, and so `diverges`: the body may not end, as it can wait for messages, which a code
      # that ends does not wait for.
      private def ractor_node(node, locals, context, expected)

        listed = ::Array.new()
        node.variables.each do |variable|
          if listed.any? { |name, _type| name == variable.name }
            error("`#{variable.name}` is listed twice", variable.location)
            next
          end
          read = local_read(variable, locals)
          if function?(read.type)
            error("a lambda is not given to `ractor`: Ruby copies the variables into the other Ractor, and does not copy a lambda".freeze, variable.location)
          end
          listed << [variable.name, copied(read.type)].freeze
        end
        given = ractor_result(expected)
        # The variables of the body are its own: it uses none of those outside it, which Ruby would not copy
        names = listed.map { |name, _type| name }
        found = ::Array.new()
        outer_variables(node.body, locals.variables.keys, names, found)
        outside = ::Array.new()
        found.each do |variable|
          unless outside.any? { |known| known.name == variable.name }
            outside << variable
          end
        end
        outside.each do |variable|
          error("the body of `ractor` runs in another Ractor, and cannot use `#{variable.name}`, which is outside it: list it in `ractor […]`", variable.location)
        end
        # The Ractor is `self`, an object of its own, on which the body calls the methods of `Kernel`
        receiver = @values.fresh("ractor".freeze, class_type(:Object))
        @values.declare_created(receiver)
        inner = locals.with(
          variables: {}.freeze, heap: {}.freeze, facts: [].freeze, fresh: [receiver].freeze, receiver: receiver, owner: nil, taken: [].freeze, lent: [].freeze, written: [].freeze,
          unassigned: [].freeze, began: nil
        )
        listed.each { |name, ty| inner = inner.declare(name, :let, ty) }
        # A variable from outside is read as one with an error, which the body does not declare again
        outside.each do |variable|
          unless variable.is_a?(::Parfe::AST::LocalVariableTargetNode)
            inner = inner.declare(variable.name, :var, invalid)
          end
        end
        nexts = ::Parfe::Shared::Log.new()
        raised = ::Parfe::Shared::Log.new()
        body_context = context.with(
          class_name: nil, self_type: class_type(:Object), method_name: nil, return_type: nil, block: nil, raised: raised,
          rescued: nil, breaks: nil, nexts: nexts, next_type: given, escaping: :block, outer: [].freeze, frame: nil, writer: nil, rescues: [].freeze,
          cleanup: [].freeze, round_cleanup: [].freeze, loop_invariants: nil, loop_decreasing: nil, held: [].freeze, takes: [].freeze, in_use: nil,
          keeps: false, during: nil, isolated: true, unending: true
        )
        body = body_statements(node.body, inner, body_context, given)
        raised.to_a.each do |exception|
          error("`#{exception.type}` can be raised in the body of `ractor`, which `value` would give as a `Ractor::RemoteError`: rescue it there", exception.location)
        end
        value_type = given || widen(::Parfe::TypeChecker::Types.union([body.type].freeze + nexts.to_a))
        created_type = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Ractor].freeze, arguments: [value_type].freeze, ownership: :fresh)
        name = @values.fresh("ractor".freeze, created_type)
        @values.declare_created(name)
        ::Parfe::TypeChecker::Typed.new(type: created_type, locals: locals.created(name), value: ::Parfe::TypeChecker::SMT.named(name))
      end

      # What the body of `ractor` is given for a variable of the type: a copy, which nothing else has, or the object
      # itself where it does not change. Its variable is of the type, shared, or frozen where the variable is.
      private def copied(subject)
        ::Parfe::TypeChecker::Types.union(members(subject).map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership != :frozen ? member.with(ownership: nil) : member
        end)
      end

      # The type of what the body of `ractor` returns, where the expected type says it
      private def ractor_result(expected)
        unless expected
          return nil
        end
        ractor_type = members(expected).find { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:Ractor].freeze }
        ractor_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? ractor_type.arguments[0] : nil
      end

      # The names of the parameters of a block or a lambda
      private def block_parameter_names(parameters)
        names = ::Array.new()
        collect_parameter_names(parameters, names)
        names.dup
      end

      private def collect_parameter_names(value, names, depth = ::Parfe::TypeChecker::Checker::DEPTH)


        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::RequiredParameterNode, ::Parfe::AST::OptionalParameterNode, ::Parfe::AST::RestParameterNode, ::Parfe::AST::RequiredKeywordParameterNode,
          ::Parfe::AST::OptionalKeywordParameterNode, ::Parfe::AST::KeywordRestParameterNode, ::Parfe::AST::BlockParameterNode, ::Parfe::AST::LocalVariableTargetNode
          names << value.name
        when ::Parfe::AST::ParametersNode, ::Parfe::AST::MultiTargetNode
          value.to_h.each_value { |field| collect_parameter_names(field, names, depth - 1) }
        when ::Array
          value.dup.freeze.each { |element| collect_parameter_names(element, names, depth - 1) }
        end
      end

      # The variables of `outer` that the code reads or assigns, without the parameters of the blocks and the lambdas in
      # it, which are their own
      private def outer_variables(value, outer, shadowed, found, depth = ::Parfe::TypeChecker::Checker::DEPTH)


        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::LocalVariableReadNode, ::Parfe::AST::LocalVariableWriteNode, ::Parfe::AST::LocalVariableTargetNode
          if outer.include?(value.name) && !shadowed.include?(value.name)
            found << value
          end
          if value.is_a?(::Parfe::AST::LocalVariableWriteNode)
            outer_variables(value.value, outer, shadowed, found, depth - 1)
          end
        when ::Parfe::AST::BlockNode, ::Parfe::AST::LambdaNode
          inner = shadowed + block_parameter_names(value.parameters)
          value.to_h.each_value { |field| outer_variables(field, outer, inner, found, depth - 1) }
        when ::Parfe::AST::RactorNode
          outer_variables(value.variables, outer, shadowed, found, depth - 1)
          outer_variables(value.body, outer, shadowed + value.variables.map { |variable| variable.name }, found, depth - 1)
        when ::Array
          value.dup.freeze.each { |element| outer_variables(element, outer, shadowed, found, depth - 1) }
        when ::Parfe::Location
          nil
        when ::Data
          value.to_h.each_value { |field| outer_variables(field, outer, shadowed, found, depth - 1) }
        end
      end

      # `new self` creates an object of the class of `self`, which can be a class of the program that inherits the class,
      # and runs the `initialize` of that class. That one takes the place of the `initialize` that the call reads, as a
      # method that overrides another does: it takes the arguments of that one, needs no more, changes no more, and
      # ensures what that one does, of the object as its own callers know it. Each `initialize` that a class that
      # inherits the class declares, or inherits from a class between them, is compared once. A class without
      # `initialize` has the one of `BasicObject`, which takes nothing and says nothing.
      private def check_initializers(definition, found, location, context)

        parent = found ? found.method : implicit_initialize
        parent_name = "#{parent.owner.join("::".freeze)}#initialize"
        compared = ::Array.new()
        @definitions.class_definitions.freeze.each do |other|
          running = inherits?(other, definition.name) ? lookup(other.self_type, :initialize) : nil
          owner = running ? running.method.owner : nil
          if owner.nil? || owner == parent.owner || compared.include?(owner)
            next
          end
          compared << owner
          method = running.method
          # The `initialize` that the call reads, with the type arguments that the class of the object gives it
          ancestor = @subtyping.ancestors(other.self_type).find { |found_ancestor| found_ancestor.name == definition.name }
          seen = found && ancestor ? lookup(ancestor, :initialize) : nil
          prefix = "`new self` can run `#{owner.join("::".freeze)}#initialize`, which is not compatible with `#{parent_name}`"
          reason = incompatibility(method.overloads.fetch(0), running.mapping, parent.overloads.fetch(0), seen ? seen.mapping : {}.freeze)
          if reason
            error("#{prefix}: #{reason}", location)
          else
            owner_definition = @definitions.class_definition(owner)
            if owner_definition
              check_contract(owner_definition, method, parent, prefix, location, method.type_context || type_context(context))
            end
          end
        end
      end

      # The `initialize` of `BasicObject`, which a class without one has
      private def implicit_initialize
        parameters = ::Parfe::TypeChecker::Parameters.new(requireds: [].freeze, optionals: [].freeze, rest: nil, required_keywords: {}.freeze, optional_keywords: {}.freeze, keyword_rest: nil)
        method_type = ::Parfe::TypeChecker::MethodType.new(type_parameters: [].freeze, parameters: parameters, block: nil, return_type: ::Parfe::TypeChecker::Types::Void.new(), raises: [].freeze)
        ::Parfe::TypeChecker::MethodDefinition.new(name: :initialize, owner: [:BasicObject].freeze, singleton: false, visibility: :private, overloads: [method_type].freeze)
      end

      # The first class of `extern` among the class and its superclasses, which declare no `initialize`: what its
      # `initialize` takes is not known. `Object` and `BasicObject` have the one without parameters.
      private def undeclared_initialize(receiver)
        @subtyping.ancestors(receiver).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          declaration = @definitions.environment.declaration(ancestor.name)
          if definition && declaration && definition.kind == :class && declaration.extern && ancestor.name != [:Object].freeze && ancestor.name != [:BasicObject].freeze
            return ancestor.name
          end
        end
        nil
      end

      # A new object, whose `var` instance variables `initialize` assigns, with its postconditions. The fields of a
      # `data` are the values of its keywords. `entry` is the state where `initialize` begins, before its block.
      #
      # `dispatch` is whether the class of the object is that of `self`, which can be a class that inherits the class and
      # runs its own `initialize`, and `call` the location of `new`.
      private def new_object(method, definition, arguments, values, created, entry, location, before, context, dispatch: false, call: nil)

        # `initialize` with `modifies` changes the objects that it is given, which can be `self` or have it, as another
        # method, and one that takes an object can change it where it reads `self`. Without them, it changes only the
        # new object and what it creates.
        trust(method, context)
        declaration = @definitions.environment.declaration(method.owner)
        initializer = method.node
        changing = initializer.nil? || initializer.contract.any? { |clause| clause.is_a?(::Parfe::AST::ModifiesNode) }
        signature = method.overloads.fetch(0).parameters
        declared = signature.requireds + signature.optionals + signature.required_keywords.values + signature.optional_keywords.values
        declared += [signature.rest, signature.keyword_rest].freeze.filter_map { |parameter| parameter }
        if (changing || declared.any? { |parameter| takes?(parameter) }) && definition.kind != :data && !(declaration && declaration.extern)
          check_taken(created.locals, "before `new` of `#{definition.name.join("::".freeze)}`, whose `initialize` has `modifies` or takes an object", location)
        end
        created_type = created.type
        typed = created_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? created.with(type: created_type.with(ownership: :fresh)) : created
        name = @values.fresh("new".freeze, typed.type)
        # Two values of a `data` with the same fields are equal, and the proofs do not tell them apart
        unless definition.kind == :data
          @values.declare_created(name)
        end
        object = ::Parfe::TypeChecker::SMT.named(name)
        # The code of `initialize` can read `self` with the invariants of its class, as that of a call does
        frame = context.frame
        if frame && creation_reads_self?(method, context)
          check_invariants(frame, entry, "before `new` of `#{definition.name.join("::".freeze)}`", location)
        end
        pre = entry.created(name)
        bound = ::Parfe::TypeChecker::Bound.new(term: object, type: typed.type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? typed.type : definition.self_type)
        parameters = parameter_bounds(method, arguments, before, values)
        check_requires(method, bound, parameters, pre, location)
        check_call_decreases(method, bound, bound.type, arguments, values, before, pre, dispatch, call || location, context)
        current = typed.locals.created(name)
        definition.instance_variables.each do |field_name, variable|
          family = @verifier.instance_family(definition.name, field_name)
          if family && variable.kind == :var
            current = current.update(family, object, variable.type)
          end
        end
        last = arguments[-1]
        if definition.kind == :data && (arguments.empty? || last.is_a?(::Parfe::AST::KeywordHashNode))
          elements = last.is_a?(::Parfe::AST::KeywordHashNode) ? last.elements : ([].freeze)
          given = ::Array.new()
          elements.each do |element|
            key = element.is_a?(::Parfe::AST::AssocNode) ? element.key : nil
            if key.is_a?(::Parfe::AST::SymbolNode)
              given << key.value
            end
            value = element.is_a?(::Parfe::AST::AssocNode) ? (key.is_a?(::Parfe::AST::SymbolNode) ? values[key.value] : nil) || simple_value(element.value, before) : nil
            field = key.is_a?(::Parfe::AST::SymbolNode) ? @verifier.accessor(bound.type, key.value) : nil
            if field && value
              current = current.assume(::Parfe::TypeChecker::SMT.equality(current.read(field.family, object), field_contents(definition, key, value)))
            end
          end
          # A field that `new` does not give has its default value, or nil
          if elements.all? { |element| element.is_a?(::Parfe::AST::AssocNode) && element.key.is_a?(::Parfe::AST::SymbolNode) }
            definition.fields.each do |data_field|
              unless given.include?(data_field.name)
                default = data_field.default
                value =
                  if default
                    simple_value(default, before)
                  elsif data_field.optional
                    @verifier.nil_value
                  end
                field = @verifier.accessor(bound.type, data_field.name)
                if field && value
                  current = current.assume(::Parfe::TypeChecker::SMT.equality(current.read(field.family, object), @verifier.contents(value, data_field.type)))
                end
              end
            end
          end
        end
        check_data_invariants(definition, bound, current, "new".freeze, location)
        # The methods of `self` that `initialize` runs leave it with its invariants, and `initialize` can then have changed
        # the objects that it is given, which `self` can own
        ran = frame ? creation_reads_self?(method, context) : !method.node.nil? && !extern_method?(method)
        if ran && untracked?(context)
          current = restored(current, context)
        end
        current = initialized(method, bound, parameters, pre, current, location, context)
        # An exception leaves `initialize` without its postconditions
        current = call_exits(method, bound, parameters, pre, current, location, context, true)
        node = method.node
        type_context = method.type_context
        if node && type_context
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: bound, state: pre, post: current, result: nil, type_context: type_context, narrowed: {}.freeze)
          node.contract.each do |clause|
            if clause.is_a?(::Parfe::AST::EnsuresNode)
              known_postcondition(clause, scope, pre).freeze.each { |term| current = current.assume(term) }
            end
          end
        end
        ::Parfe::TypeChecker::Typed.new(type: typed.type, locals: current, value: object)
      end

      # The value that the field of the `data` of the keyword has where `new` or `with` is given the value: that of the
      # elements of a frozen array or a frozen set
      private def field_contents(definition, key, value)

        field = key.is_a?(::Parfe::AST::SymbolNode) ? definition.fields.find { |found| found.name == key.value } : nil
        field ? @verifier.contents(value, field.type) : value
      end

      # Whether `new` runs code that can read `self` with the invariants of its class: an `initialize` of the program,
      # which calls the methods that read the objects that it reaches. No other object has `self` in an `initialize` that
      # does not give it, and the invariants hold all through a method that changes nothing.
      private def creation_reads_self?(method, context)
        frame = context.frame
        frame && method.node && !extern_method?(method) ? open_self?(frame, context) : false
      end

      # The state after `initialize` has changed the objects of its `modifies`, which are those that it is given: the
      # method that creates the object changes them, as with a call
      private def initialized(method, created, parameters, pre, locals, location, context); parameters.freeze

        frame = context.frame
        current = locals
        changes = footprint(method, created, parameters, pre).reject { |_family, changed| changed == created.term }
        wholes = changed_objects(method, created, parameters, pre).reject { |whole| whole.term == created.term }
        outside = (changes.map { |_family, changed| changed } + wholes.map { |whole| whole.term }).reject do |changed|
          changed.is_a?(::Parfe::TypeChecker::SMT::Name) && pre.fresh.include?(changed.name)
        end
        place = context.escaping
        owner = method.owner.join("::".freeze)
        if place && !outside.empty?
          error("#{escaping_place(context)} cannot create `#{owner}`, whose `initialize` changes what it is given", location)
        end
        checked = frame && place.nil?
        changes.each do |family, changed|
          if frame && checked
            check_covered(frame, current, family, changed, method, location)
          end
          found = @values.family(family)
          current = current.update(family, changed, found ? found.type : unknown_type)
        end
        wholes.each do |whole|
          whole_families = owned_families(whole.type)
          unless whole_families.empty?
            if frame && checked
              check_object_covered(frame, current, whole.term, method, location)
            end
            current = current.forget_families(whole_families, @verifier.kept(whole.term, false, holds_owned?(whole.type), current))
          end
        end
        forget_handed(parameters, current)
      end

      # The state after a call that takes objects for `unique T` and `fresh T`, which it can store in its receiver, and
      # change where they are: the caller has given them up, and does not know them
      private def forget_handed(parameters, locals)

        handed_parameters(parameters).freeze.reduce(locals) do |current, parameter|
          changed = object_changes(parameter.type, parameter.term).reduce(current) do |state, (family, object)|
            found = @values.family(family)
            state.update(family, object, found ? found.type : unknown_type)
          end
          changed.forget_families(owned_families(parameter.type), @verifier.kept(parameter.term, false, holds_owned?(parameter.type), changed))
        end
      end

      # The parameters that take an object from the caller, which is of `unique T` or `fresh T`
      private def handed_parameters(parameters)
        parameters.values.select do |parameter|
          spelled(parameter.type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sole?(member.ownership) && !@subtyping.immutable?(member.name) }
        end
      end

      # The fields that change of the objects that a call takes from the caller
      private def handed_families(parameters)
        handed_parameters(parameters).flat_map do |parameter|
          object_changes(parameter.type, parameter.term).map { |family, _object| family } + owned_families(parameter.type)
        end
      end

      private def super_node(node, locals, context)

        class_name = context.class_name
        method_name = context.method_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        superclass = definition ? definition.superclass : nil
        found = nil
        if superclass && method_name
          # `super` of a method of the class calls the method of the superclass, not one of its objects
          found = context.self_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? singleton_lookup(superclass.name, method_name) : lookup(superclass, method_name)
        end
        unless found && method_name
          error("`super` has no method to call".freeze, node.location)
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, node.block, locals, context))
        end
        block = node.block || given_block(found.method, node, context)
        # The block runs while the method of the superclass does
        during = block ? during_call([[context.self_type, found.method].freeze].freeze, nil, nil, locals, context) : nil
        called = call_overloads(context.self_type, found, node.arguments, nil, block, node.location, node.location, locals, during ? context.with(during: during) : context, nil)
        # The method of the superclass is called on `self`, with its contract
        chosen = found.method.overload(called.overload)
        contracted = call_contract(
          chosen, nil, context.self_type, nil, node.arguments, called.values, ::Parfe::TypeChecker::Typed.new(type: called.type, locals: called.locals), called.entry, node.location,
          locals, context, true, called.block, unknown_return?(called, chosen), exact: true, inferred: called.type_arguments,
          argument_types: called.argument_types
        )
        unless method_name == :initialize
          return ::Parfe::TypeChecker::Typed.new(type: contracted.type, locals: contracted.locals, value: contracted.value)
        end
        # The `initialize` of the superclass can call the methods of `self` that the class overrides, which read its
        # instance variables
        fields = called.locals.unassigned.reject { |name| name == :super }
        overriding = definition.methods.values.find { |method| method.owner == class_name && !method.singleton && method.node && [:override, :redefine].freeze.include?(method.node.modifier) }
        if !fields.empty? && overriding && !extern_method?(found.method)
          error("`super` is called before `initialize` #{unassigned_text(fields)}, which `#{overriding.name}` can read when the superclass calls it", node.location)
        end
        ::Parfe::TypeChecker::Typed.new(type: contracted.type, locals: contracted.locals.assigned(:super), value: contracted.value)
      end

      # `super` without a block gives the method of the superclass the block of the method, as Ruby does: it is
      # `super(&blk)` where both methods have a block parameter
      private def given_block(method, node, context)
        own_block = context.block
        unless own_block && method.overloads.fetch(0).block
          return nil
        end
        # A block that does not escape is not given after the method
        if context.escaping && !own_block.escaping
          error("`super` gives the block of the method, which does not escape, and cannot be used in an escaping block or a lambda".freeze, node.location)
        end
        frame = context.frame
        parameters = frame ? frame.node.parameters : nil
        parameter = parameters ? parameters.block : nil
        unless parameter
          return nil
        end
        ::Parfe::AST::BlockArgumentNode.new(
          expression: ::Parfe::AST::LocalVariableReadNode.new(name: parameter.name, location: node.location), location: node.location
        )
      end

      # --- Overriding

      # `override` overrides a method of an ancestor that can be overridden, with a compatible type, and a method that
      # overrides one needs `override`. `initialize` and the methods of `extern` are not checked.
      private def check_override(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        declaration = class_name ? @definitions.environment.declaration(class_name) : nil
        if definition.nil? || node.name == :initialize || (declaration && declaration.extern)
          return
        end
        if node.modifier == :redefine
          check_redefine(node, definition)
          return
        end
        if node.singleton
          check_class_override(node, definition, context)
          return
        end
        parent = inherited_method(definition, node.name)
        unless parent
          if node.modifier == :override
            error("`#{node.name}` overrides no method: remove `override`", node.name_location)
          end
          return
        end
        parent_name = "#{parent.method.owner.join("::".freeze)}##{node.name}"
        unless overridable?(parent.method)
          error("`#{parent_name}` cannot be overridden", node.name_location)
          return
        end
        unless node.modifier == :override
          error("`#{node.name}` overrides `#{parent_name}`: write `override`", node.name_location)
          return
        end
        method = definition.methods[node.name]
        if method
          # The types are compared with the type parameters of the method
          scope(context, method.overloads.fetch(0).type_parameters)
          reason = incompatibility(method.overloads.fetch(0), {}.freeze, parent.method.overloads.fetch(0), parent.mapping)
          prefix = "`#{node.name}` is not compatible with `#{parent_name}`"
          if reason
            error("#{prefix}: #{reason}", node.name_location)
          else
            check_contract(definition, method, parent.method, prefix, node.name_location, type_context(context))
          end
        end
      end

      # `redefine` makes the class not a subtype of its superclass, where it takes the place of a method that the methods
      # that it inherits call, which the proofs trust: a method of a module that the class mixes in, whose objects the
      # class is still, is overridden instead
      private def check_redefine(node, definition)
        parent = node.singleton ? nil : inherited_method(definition, node.name)
        owner = parent ? parent.method.owner : nil
        if owner && @subtyping.supertypes(definition.self_type).any? { |ancestor| ancestor.name == owner }
          error("`#{node.name}` redefines `#{owner.join("::".freeze)}##{node.name}`, but `#{definition.name.join("::".freeze)}` is still a `#{owner.join("::".freeze)}`: write `override`", node.name_location)
        end
      end

      # A method of a class with the name of one of a superclass takes its place where a method of the superclass calls
      # it on `self`, which is the class that the method is called on: `Sub.build` runs `make` of `Sub` in the `build`
      # that `Sub` inherits. So it overrides that method as a method of the objects overrides another: the method of
      # the superclass is one that can be overridden, it is written with `override`, and its type and its contract are
      # those that the callers of that method can call it with.
      private def check_class_override(node, definition, context)

        if node.modifier == :abstract
          # No object is of a class with an `abstract` method, but the class itself is there, and is called
          error("`self.#{node.name}` is a method of the class, which is not `abstract`", node.name_location)
          return
        end
        superclass = definition.superclass
        parent = superclass ? singleton_lookup(superclass.name, node.name) : nil
        # The class is a `Class`, and the module a `Module`: a method of it takes the place of their public method of the
        # name, which is called on a value of `Class` or `Module` too
        object = parent ? nil : lookup(class_type(definition.kind == :module ? :Module : :Class), node.name)
        if object && object.method.visibility != :private
          parent = object
        end
        unless parent
          if node.modifier == :override
            error("`self.#{node.name}` overrides no method: remove `override`", node.name_location)
          end
          return
        end
        parent_name = "#{parent.method.owner.join("::".freeze)}#{parent.method.singleton ? ".".freeze : "#".freeze}#{node.name}"
        unless overridable?(parent.method)
          error("`#{parent_name}` cannot be overridden", node.name_location)
          return
        end
        unless node.modifier == :override
          error("`self.#{node.name}` overrides `#{parent_name}`: write `override`", node.name_location)
          return
        end
        method = definition.singleton_methods[node.name]
        if method
          scope(context, method.overloads.fetch(0).type_parameters)
          reason = incompatibility(method.overloads.fetch(0), {}.freeze, parent.method.overloads.fetch(0), parent.mapping)
          prefix = "`self.#{node.name}` is not compatible with `#{parent_name}`"
          if reason
            error("#{prefix}: #{reason}", node.name_location)
          else
            check_contract(definition, method, parent.method, prefix, node.name_location, type_context(context))
          end
        end
      end

      # The methods of a module that a class mixes in take the place of the methods that the class has from the
      # ancestors after the module, its superclass and its other modules, as the methods that override them do: such a
      # method is one that can be overridden, and the method of the module has a compatible type and contract, for the
      # objects of the class. An `abstract def` of the module is checked so too, as the method that implements it is
      # checked with its contract only. Of the modules that the module mixes in itself, the first method of a name is
      # the one that takes the place. A method of `extern` that takes the place of one of `extern` is trusted.
      private def check_mixin(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        mixed = resolve(node.type, context)
        unless definition && mixed.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return
        end
        mixer = @subtyping.mixer(mixed, true)
        if mixer && !subtype?(definition.self_type, mixer)
          hint = definition.kind == :module ? ": write `self :: #{mixer}`" : "".freeze
          error("`#{mixed}` is mixed in by the objects of `#{mixer}`, which `#{definition.self_type}` is not#{hint}", node.location)
        end
        ancestors = @subtyping.ancestors(definition.self_type)
        brought = @subtyping.ancestors(mixed).map { |ancestor| ancestor.name }
        seen = [:initialize].freeze.dup
        ancestors.each_with_index do |ancestor, index|
          module_definition = brought.include?(ancestor.name) ? @definitions.class_definition(ancestor.name) : nil
          methods = module_definition ? module_definition.methods.values.freeze : ([].freeze)
          later = ancestors.drop(index + 1).reject { |other| brought.include?(other.name) }
          methods.each do |method|
            parent = seen.include?(method.name) ? nil : method_of(later, method.name)
            seen << method.name
            if module_definition && parent && !(extern_method?(method) && extern_method?(parent.method))
              mapping = @subtyping.mapping(module_definition.type_parameters, ancestor.arguments)
              check_replaced(definition, ::Parfe::TypeChecker::Found.new(method: method, mapping: mapping), parent, node.location, context)
            end
          end
        end
      end

      # The reader or the writer of an attribute with the name of a method of an ancestor takes the place of that
      # method, as a method that overrides it does, without `override`
      private def check_attributes(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        if definition.nil? || node.name == :private_constant
          return
        end
        node.arguments.each do |argument|
          names = argument.is_a?(::Parfe::AST::SymbolNode) ? [argument.value, :"#{argument.value}="].freeze : ([].freeze)
          names.each do |name|
            method = definition.methods[name]
            parent = method && method.attribute ? inherited_method(definition, name) : nil
            if method && parent
              check_replaced(definition, ::Parfe::TypeChecker::Found.new(method: method, mapping: {}.freeze), parent, argument.location, context)
            end
          end
        end
      end

      # The method of a module, or of an attribute, takes the place of `parent` in the objects of the class
      private def check_replaced(definition, found, parent, location, context)

        method = found.method
        name = "`#{method.name}` of `#{method.owner.join("::".freeze)}`"
        parent_name = "#{parent.method.owner.join("::".freeze)}##{method.name}"
        unless overridable?(parent.method)
          error("#{name} overrides `#{parent_name}`, which cannot be overridden", location)
          return
        end
        scope(context, method.overloads.fetch(0).type_parameters)
        reason = incompatibility(method.overloads.fetch(0), found.mapping, parent.method.overloads.fetch(0), parent.mapping)
        prefix = "#{name} is not compatible with `#{parent_name}`"
        if reason
          error("#{prefix}: #{reason}", location)
        else
          check_contract(definition, method, parent.method, prefix, location, type_context(context))
        end
      end

      # The first method of the name in the ancestors
      private def method_of(ancestors, name)
        ancestors.each do |ancestor|
          ancestor_definition = @definitions.class_definition(ancestor.name)
          method = ancestor_definition ? ancestor_definition.methods[name] : nil
          if ancestor_definition && method
            return ::Parfe::TypeChecker::Found.new(method: method, mapping: @subtyping.mapping(ancestor_definition.type_parameters, ancestor.arguments))
          end
        end
        nil
      end

      # The method of the ancestors after the class, which the method of the class overrides
      private def inherited_method(definition, name)
        ancestors = @subtyping.ancestors(definition.self_type)
        index = ancestors.index { |ancestor| ancestor.name == definition.name } || 0
        method_of(ancestors.drop(index + 1), name)
      end

      # A method of `extern` can be overridden unless it is `final`, and a method of Parfe when it is `overridable`,
      # `abstract`, or `override`
      private def overridable?(method)
        node = method.node
        declaration = @definitions.environment.declaration(method.owner)
        if declaration && declaration.extern
          return !(node && node.final)
        end
        node ? [:overridable, :abstract, :override].freeze.include?(node.modifier) : false
      end

      # Why a method of `child` cannot be used as one of `parent`, or nil when it can: it takes the same parameters, which
      # accept the types of the parent's, it returns the parent's type, and it raises the parent's exceptions.
      private def incompatibility(child, child_mapping, parent, parent_mapping)
        if child.type_parameters.size != parent.type_parameters.size
          return "the type parameters are different".freeze
        end
        renaming = parent_mapping.dup
        parent.type_parameters.each_with_index do |parameter, index|
          renaming[parameter.name] = ::Parfe::TypeChecker::Types::Variable.new(name: child.type_parameters.fetch(index).name)
        end
        parent.type_parameters.each_with_index do |parameter, index|
          parent_bound = parameter.upper_bound
          child_bound = child.type_parameters.fetch(index).upper_bound
          expected_bound = parent_bound ? ::Parfe::TypeChecker::Types.substitute(parent_bound, renaming) : nil
          if (child_bound ? ::Parfe::TypeChecker::Types.substitute(child_bound, child_mapping) : nil) != expected_bound
            return "the upper bounds of the type parameters are different".freeze
          end
        end
        parent_parameters = parent.parameters
        child_parameters = child.parameters
        parent_positional = parent_parameters.requireds + parent_parameters.optionals
        child_positional = child_parameters.requireds + child_parameters.optionals
        # An override can take optional parameters after those of the parent, which the callers of the parent do not give
        more = child_positional.size > parent_positional.size && parent_parameters.rest.nil?
        if child_parameters.requireds.size != parent_parameters.requireds.size || (child_positional.size != parent_positional.size && !more) ||
            child_parameters.rest.nil? != parent_parameters.rest.nil? ||
            child_parameters.required_keywords.keys.sort != parent_parameters.required_keywords.keys.sort
          return "the parameters are different".freeze
        end
        reasons = ::Array.new()
        parent_positional.each_with_index do |parameter, index|
          parent_type = ::Parfe::TypeChecker::Types.substitute(parameter, renaming)
          child_type = ::Parfe::TypeChecker::Types.substitute(child_positional.fetch(index), child_mapping)
          if !subtype?(parent_type, child_type)
            reasons << "the parameter #{index + 1} takes `#{child_type}`, not `#{parent_type}`"
          elsif freezes?(parent_type) && !freezes?(child_type)
            reasons << "the parameter #{index + 1} is `#{child_type}`, which does not freeze what the callers give as `#{parent_type}`"
          end
        end
        parent_keywords = parent_parameters.required_keywords.merge(parent_parameters.optional_keywords)
        child_keywords = child_parameters.required_keywords.merge(child_parameters.optional_keywords)
        parent_keywords.each do |keyword, parameter|
          child_keyword = child_keywords[keyword]
          if child_keyword.nil?
            reasons << "it has no keyword `#{keyword}`"
          else
            parent_type = ::Parfe::TypeChecker::Types.substitute(parameter, renaming)
            child_type = ::Parfe::TypeChecker::Types.substitute(child_keyword, child_mapping)
            if !subtype?(parent_type, child_type)
              reasons << "the keyword `#{keyword}` takes `#{child_type}`, not `#{parent_type}`"
            elsif freezes?(parent_type) && !freezes?(child_type)
              reasons << "the keyword `#{keyword}` is `#{child_type}`, which does not freeze what the callers give as `#{parent_type}`"
            end
          end
        end
        parent_return = ::Parfe::TypeChecker::Types.substitute(parent.return_type, renaming)
        child_return = ::Parfe::TypeChecker::Types.substitute(child.return_type, child_mapping)
        unless subtype?(child_return, parent_return)
          reasons << "it returns `#{child_return}`, not `#{parent_return}`"
        end
        child.raises.each do |exception|
          child_exception = ::Parfe::TypeChecker::Types.substitute(exception, child_mapping)
          unless parent.raises.any? { |parent_exception| subtype?(child_exception, ::Parfe::TypeChecker::Types.substitute(parent_exception, renaming)) }
            reasons << "it raises `#{child_exception}`, which the parent does not"
          end
        end
        reasons.concat(block_incompatibility(child.block, child_mapping, parent.block, renaming))
        reasons.empty? ? nil : reasons.join(", ".freeze)
      end

      # Why the method of the block `child` cannot be given the block of a call of the method of the block `parent`: it
      # needs a block where the call can have none, it calls the block as a function that the block is not, or it keeps
      # the block, which the caller wrote as one that runs while the method does
      private def block_incompatibility(child, child_mapping, parent, renaming)
        child_function = child ? child.function : nil
        parent_function = parent ? parent.function : nil
        unless child && child_function
          return [].freeze
        end
        unless parent && parent_function
          return (child.required ? ["it needs a block, which the parent does not take".freeze].freeze : [].freeze).freeze
        end
        reasons = ::Array.new()
        given = ::Parfe::TypeChecker::Types.substitute(parent_function, renaming)
        taken = ::Parfe::TypeChecker::Types.substitute(child_function, child_mapping)
        unless subtype?(given, taken)
          reasons << "its block is `#{taken}`, not `#{given}`"
        end
        if child.required && !parent.required
          reasons << "it needs a block, which the parent does not".freeze
        end
        if child.escaping && !parent.escaping
          reasons << "its block is `escaping`, which the block of the parent is not".freeze
        end
        # The callers of the parent give it a block that keeps what the parent says only
        child.kept.each do |object|
          unless parent.kept.any? { |found| object.index ? object.index == found.index : found.index.nil? && found.name == object.name }
            reasons << "its block keeps `#{object.name}`, which the block of the parent does not"
          end
        end
        # They show that the block keeps it where it leaves only where the parent says what holds there
        if child.leaves && !parent.leaves
          reasons << "it says what holds where its block leaves it, which the parent does not".freeze
        end
        (reasons.dup).freeze
      end

      # A method that overrides or implements `other` is called where `other` is, by a caller that reads the contract of
      # `other` and has an object of the class. So its preconditions hold where those of
      # `other` do; what its `modifies` says that a call changes is what that of `other` says; and the postconditions
      # of `other` hold after a call of it as its callers know the call, with its `modifies` and its postconditions,
      # where the block that it takes, the code of the caller, has changed any field before. The invariants of the class
      # hold where the method begins and where it returns. A field of `self` that the class of `other` does not have is
      # not one that the `modifies` of `other` can name.
      private def check_contract(definition, method, other, prefix, location, types)

        # A method of the class is called on the class, which has no invariants and no constraints
        self_type = method.singleton ? ::Parfe::TypeChecker::Types::ClassSingleton.new(name: definition.name) : definition.self_type
        invariants = method.singleton || definition.kind == :data ? ([].freeze) : definition.invariants
        if diverges?(method) && !diverges?(other)
          error("#{prefix}: it `diverges`, which the parent does not", location)
          return
        end
        bound = ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh("object".freeze, self_type), type: self_type)
        # `initialize` makes the object, which has the invariants where it returns
        before = assume_class_invariants(method.name == :initialize ? ([].freeze) : invariants, bound, ::Parfe::TypeChecker::Locals.empty(@values), types)
        given = parameter_bounds(other, nil, before, {}.freeze)
        pre = assume_requires(other, bound, given, before)
        parameters = same_parameters(method, other, given, pre)
        node = method.node
        method_types = method.type_context
        if node && method_types
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: bound, state: pre, post: nil, result: nil, type_context: method_types, narrowed: {}.freeze)
          node.contract.each do |clause|
            if clause.is_a?(::Parfe::AST::RequiresNode)
              prove_compatible(pre, clause.formula, scope, "#{prefix}: it requires `#{text_of(clause.formula)}`, which the parent does not", location)
            end
          end
        end
        check_modified(method, other, bound, parameters, given, pre, prefix, location)
        block = method.overloads.fetch(0).block
        changed = block && block.function ? pre.havoc_families(@verifier.changing_families) : pre
        # The method is proved to keep the constraints of its own class, which bind it
        constraints = [].freeze
        if constrained?(method)
          ancestor = @subtyping.ancestors(definition.self_type).find { |found| found.name == method.owner } || definition.self_type
          constraints = class_constraints(ancestor)
        end
        call = called(method, constraints, bound, parameters, pre, changed)
        returned = assume_class_invariants(invariants, bound, call.returned, types)
        other_node = other.node
        other_types = other.type_context
        unless other_node && other_types
          return
        end
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: given, receiver: bound, state: pre, post: returned, result: call.result, type_context: other_types, narrowed: {}.freeze)
        other_node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::EnsuresNode) && clause.variables.empty?
            prove_compatible(returned, clause.formula, scope, "#{prefix}: it does not ensure `#{text_of(clause.formula)}`, which the parent does", location)
          end
        end
      end

      # Reports `message` unless the facts imply the formula. A formula that is not read here, as one of the block of a
      # method of `extern`, is not known to hold.
      private def prove_compatible(locals, node, scope, message, location)

        labels = ::Parfe::Shared::Table.new()
        term = translate(node, scope, labels, false)
        if term
          @verifier.report(@verifier.prove(locals.facts, term, labels), message, location, labels)
        else
          error(message.dup, location)
        end
      end

      # What the `modifies` of the method says that a call changes is what that of `other`, which it overrides, says: the
      # callers of `other` know nothing else to change. An instance variable of `self` that the class of `other` does not
      # have is one that `modifies self` of `other` says, with every other one.
      private def check_modified(method, other, bound, parameters, given, pre, prefix, location); parameters.freeze; given.freeze
        allowed = footprint(other, bound, given, pre)
        node = method.node
        attribute = method.attribute
        unless node
          # A writer assigns its instance variable
          unless attribute.nil? || footprint(method, bound, parameters, pre).all? { |change| allowed.include?(change) }
            error("#{prefix}: it modifies `#{attribute}`, which the parent does not", location)
          end
          return
        end
        changed_wholes = changed_objects(other, bound, given, pre)
        # The object changes as a whole with what it owns
        bound_type = bound.type
        parts = bound_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && changed_wholes.any? { |whole| whole.term == bound.term } ? owned_parts(bound_type, bound.term, pre) : ::Array.new()
        wholes = changed_wholes.map { |whole| whole.term } + parts
        modifies_targets(node).each do |written|
          changes = target_changes(written, method, bound, parameters, pre)
          objects = target_objects(written, method, bound, parameters, pre)
          unless changes.all? { |change| allowed.include?(change) || parts.include?(change.fetch(1)) } && objects.all? { |whole| wholes.include?(whole.term) }
            error("#{prefix}: it modifies `#{written.location.text}`, which the parent does not", location)
          end
        end
      end

      # The values of the parameters of the method, which are those of the parameters of `other`, which it overrides: by
      # the order of the parameters, and by the names of the keywords
      private def same_parameters(method, other, given, locals)
        own_parameters = parameter_bounds(method, nil, locals, {}.freeze)
        names = positional_names(method)
        other_names = positional_names(other)
        shared = ::Hash.new()
        own_parameters.each do |name, parameter|
          index = names.index(name)
          other_name = index ? other_names[index] : name
          value = other_name ? given[other_name] : nil
          shared[name] = value ? parameter.with(term: value.term) : parameter
        end
        shared
      end

      # The names of the parameters of the method that are given by their order, with nil for one without a name
      private def positional_names(method)
        node = method.node
        parameters = node ? node.parameters : nil
        unless parameters
          return ::Array.new()
        end
        requireds = parameters.requireds.map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name : nil }
        requireds + parameters.optionals.map { |parameter| parameter.name }
      end

      # The state with the invariants of a class for the object
      private def assume_class_invariants(invariants, bound, locals, types)

        current = locals
        invariants.dup.freeze.each do |invariant_definition|
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: bound, state: current, post: nil, result: nil, type_context: types, narrowed: {}.freeze)
          term = translate(invariant_definition.node.formula, scope, ::Parfe::Shared::Table.new(), false)
          if term
            current = current.assume(term)
          end
        end
        current
      end

      # The abstract methods that the class does not implement
      private def abstract_methods(subject)
        seen = ::Array.new()
        abstract_names = ::Array.new()
        @subtyping.ancestors(subject).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          if definition
            definition.methods.each_value do |method|
              unless seen.include?(method.name)
                seen << method.name
                node = method.node
                if node && node.modifier == :abstract && node.body.nil?
                  abstract_names << method.name
                end
              end
            end
          end
        end
        abstract_names.dup
      end

      # `implements I` needs the methods of the interface, with compatible types
      private def check_implements(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        implemented = resolve(node.type, context)
        interface_definition = implemented.is_a?(::Parfe::TypeChecker::Types::Interface) ? @definitions.class_definition(implemented.name) : nil
        unless definition && interface_definition && implemented.is_a?(::Parfe::TypeChecker::Types::Interface)
          return
        end
        mapping = @subtyping.mapping(interface_definition.type_parameters, implemented.arguments)
        interface_definition.methods.each_value do |required|
          found = lookup(definition.self_type, required.name)
          if found
            reason = incompatibility(found.method.overloads.fetch(0), found.mapping, required.overloads.fetch(0), mapping)
            prefix = "`#{required.name}` is not compatible with `#{implemented}`"
            if reason
              error("#{prefix}: #{reason}", node.location)
            else
              check_contract(definition, found.method, required, prefix, node.location, type_context(context))
            end
          else
            error("`#{definition.name.join("::".freeze)}` needs `#{required.name}` of `#{implemented}`", node.location)
          end
        end
      end

      # `yield` calls the block of the method
      private def yield_node(node, locals, context)

        block = context.block
        if block.nil? && context.isolated
          error("the body of `ractor` runs in another Ractor, which does not have the block of the method".freeze, node.location)
        elsif block.nil?
          error("`yield` needs a block parameter in the method".freeze, node.location)
        end
        unless block
          return ::Parfe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, nil, locals, context))
        end
        # A block that does not escape is not called after the method, as the block parameter is not
        if context.escaping && !block.escaping
          error("`yield` calls the block of the method, which does not escape, and cannot be used in an escaping block or a lambda".freeze, node.location)
        end
        function = block.function
        found = function_method(function, :call)
        unless found
          return ::Parfe::TypeChecker::Typed.new(type: unknown_type, locals: locals)
        end
        called = check_arguments(:yield, found.method.overloads.fetch(0), {}.freeze, function, node.arguments, nil, nil, node.location, node.location, locals, context, nil)
        if block.escaping
          trust_function(node.location, context)
        end
        frame = context.frame
        if frame
          prove_given(frame, called.values, called.locals, node.location)
          check_invariants(frame, called.locals, "before `yield`".freeze, node.location)
        end
        check_taken(called.locals, "before `yield`".freeze, node.location)
        after = after_block(called.locals, node.location, context)
        function.raises.each do |exception|
          if exception.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && checked?(exception)
            exceptional_exit(exception, after, node.location, context)
          end
        end
        ::Parfe::TypeChecker::Typed.new(type: called.type, locals: after)
      end

      # The state after the block of the method has run. A block that does not escape is the code of the caller, which
      # changes what the caller can: the fields of any object, of `self` and of what it owns too, as the block can call
      # the methods of `self`. The invariants of the class, which hold before the block is called, hold after it: the
      # methods that the block calls keep them, and a block that assigns the fields of `self` is given to a call of a
      # method of the program or of `new`, where each round of the block ends with them, however it ends. The block can
      # leave the method too, by an exception, `break`, or `return` of the caller: the `ensure` clauses run then, from
      # the state after the block, and the method is left with the invariants after them, and with what it says of that
      # state, `blk leaves ensures φ`. `during` is what the method of a call that is given the block does while it runs.
      private def after_block(locals, location, context, during = nil)

        held = held_state(locals, context)
        forgotten = held.reduce(locals.call_block(@verifier.changing_families)) do |current, (family, object, value)|
          current.assume(::Parfe::TypeChecker::SMT.equality(current.read(family, object), value))
        end
        frame = context.frame
        after = frame ? assume_invariants(frame, forgotten) : forgotten
        clauses = frame ? leaves_clauses(frame.node) : ([].freeze)
        if !clauses.empty? || context.cleanup.any? { |cleanup| cleanup.is_a?(::Parfe::TypeChecker::Cleanup) || !cleanup.leaving.nil? }
          left = after_cleanup(block_left(locals, !clauses.empty?, during, context), context.cleanup, "the block of the method leaves it".freeze, location)
          if left && frame
            check_invariants(frame, left, "when the block of `#{frame.method.name}` leaves it", location)
            scope = exit_scope(frame, left, nil)
            known = leaving(frame, left)
            clauses.each do |clause|
              prove_left(frame, known, clause.formula, scope, "`#{text_of(clause.formula)}` does not hold when the block of `#{frame.method.name}` leaves it", location)
            end
          end
        end
        after
      end

      # The state where the block of the method leaves it. The callers show that the block keeps what the method says
      # there too where the method has `blk leaves`, `keeping`, and only where its rounds end elsewhere. A method that
      # the block is given to, as `during` says, has changed what it changes before it calls the block.
      private def block_left(locals, keeping, during, context)

        changed = during ? during.families : ([].freeze)
        held = keeping ? held_state(locals, context).reject { |family, _object, _value| changed.include?(family) } : ::Array.new()
        forgotten = held.reduce(locals.call_block(@verifier.changing_families)) do |current, (family, object, value)|
          current.assume(::Parfe::TypeChecker::SMT.equality(current.read(family, object), value))
        end
        left = method_left(forgotten, [].freeze, during ? during.leaving : nil)
        frame = context.frame
        frame ? assume_invariants(frame, left) : left
      end

      private def leaves_clauses(node)
        (node.contract.filter_map { |clause| clause.is_a?(::Parfe::AST::LeavesNode) ? clause : nil }).freeze
      end

      # A call of a method with `blk leaves`, whose names are those of its contract
      private def leaving_call(method, during, receiver_type, arguments, values, locals)
        receiver = during.receiver
        unless receiver
          return nil
        end
        ::Parfe::TypeChecker::Leaving.new(
          method: method, receiver: ::Parfe::TypeChecker::Bound.new(term: receiver.bound.term, type: receiver_type), parameters: parameter_bounds(method, arguments, locals, values),
          entry: locals, kept: during.kept, known: during.single && exact?(method)
        )
      end

      # A method that gives its block to one with `blk leaves` says `blk leaves` too, so that its callers show that the
      # block keeps what that one says where the block leaves
      private def check_leaving_given(during, callee, given, context, location)
        leaving = during.leaving
        frame = context.frame
        if leaving && !leaving.kept.empty? && frame && leaves_clauses(frame.node).empty?
          error("`#{given}` is given to `#{callee}`, which says what holds where its block leaves it, so `#{frame.method.name}` says it too: `#{given} leaves ensures φ`", location)
        end
      end

      # `blk takes` of a method of the program, as `blk takes nodes`, says what the method gives its block, of the
      # state where it begins, which is proved where `yield` gives it: so the method calls its block only by `yield`,
      # and does not give it to a call, as `&blk` and `super` without a block do, or call it as a value
      private def check_takes_clause(frame)

        clause = takes_clause(frame.node)
        body = frame.node.body
        unless clause && body
          return
        end
        scope = condition_scope(frame)
        clause.targets.each do |target|
          unless unsaid?(target)
            @verifier.check_callback_target(target, scope)
          end
        end
        if gives_block?(body, clause.block)
          error("`#{clause.block} takes` of `#{frame.method.name}` is proved where `yield` calls the block, so the method calls it only by `yield`", clause.location)
        end
      end

      # That `yield` gives the block of the method what `blk takes` says, of the state where the method begins
      private def prove_given(frame, values, locals, location)

        clause = takes_clause(frame.node)
        unless clause
          return
        end
        scope = condition_scope(frame)
        clause.targets.each_with_index do |target, index|
          # A `yield` without the value is an error of its arguments
          given = values[index]
          unless given && !unsaid?(target)
            next
          end
          goal = @verifier.given_goal(target, scope, given)
          if goal
            labels = ::Parfe::Shared::Table.new()
            message = "`yield` gives the block of `#{frame.method.name}` a value that is not of `#{target.location.text}`, as `#{clause.block} takes` says"
            @verifier.report(@verifier.prove(locals.facts, goal, labels), message, location, labels)
          end
        end
      end

      # `_` of `blk takes _, entries`, in the place of a parameter of the block of which the method says nothing
      private def unsaid?(target)
        target.is_a?(::Parfe::AST::Spec::Variable) && target.name == :_
      end

      private def takes_clause(node)
        found = node.contract.find { |clause| clause.is_a?(::Parfe::AST::TakesNode) }
        found.is_a?(::Parfe::AST::TakesNode) ? found : nil
      end

      # Whether the code gives the block of the method to a call, or reads it as a value: the block parameter, and
      # `super` without a block, which gives the method of the superclass the block of the method
      private def gives_block?(value, name, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::LocalVariableReadNode
          value.name == name
        when ::Parfe::AST::SuperNode
          value.block.nil? || value.to_h.values.freeze.any? { |field| gives_block?(field, name, depth - 1) }
        when ::Array
          value.dup.freeze.any? { |element| gives_block?(element, name, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          false
        when ::Data
          value.to_h.values.freeze.any? { |field| gives_block?(field, name, depth - 1) }
        else
          false
        end
      end

      # Whether the code calls the block of the method: by `yield`, or with the block parameter, which it calls or
      # gives to a call, as `super` without a block does
      private def calls_block?(value, locals, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::YieldNode
          true
        when ::Parfe::AST::LocalVariableReadNode
          noescape_local?(value, locals)
        when ::Parfe::AST::SuperNode
          # `super` without a block gives the method of the superclass the block of the method
          given = value.block.nil? && locals.variables.values.any? { |local| local.noescape }
          given || value.to_h.values.freeze.any? { |field| calls_block?(field, locals, depth - 1) }
        when ::Array
          value.dup.freeze.any? { |element| calls_block?(element, locals, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          false
        when ::Data
          value.to_h.values.freeze.any? { |field| calls_block?(field, locals, depth - 1) }
        else
          false
        end
      end

      # --- Contracts
      #
      # The facts in the state are proved by Z3. A method assumes its precondition and the invariants of its class at
      # its entry, and proves its postconditions and the invariants where it returns or raises. A call proves the
      # precondition of the method and assumes its postconditions, and the fields in its `modifies` change. The calls
      # of the methods of `extern` on `self` are assumed not to change the instance variables of `self`.

      # The state at the entry of a method: `self`, whose `var` instance variables are nil in `initialize`
      private def entry_fields(definition, node, self_type)
        empty = ::Parfe::TypeChecker::Locals.empty(@values)
        if node.singleton
          # `self` is the class, whose methods with formulas the contracts call
          return empty.with(owner: definition.name)
        end
        receiver = @values.fresh("self".freeze, self_type)
        @values.declare_entry(receiver)
        current = empty.with(receiver: receiver, owner: definition.name)
        definition.instance_variables.each do |name, variable|
          family = @verifier.instance_family(definition.name, name)
          if family && node.name == :initialize && variable.kind == :var
            current = current.assign_field(name, @verifier.nil_value, nil_type)
          end
        end
        current
      end

      # The locations in `modifies`: the `var` instance variables of `self`, and the objects and their instance
      # variables of the parameters and of the instance variables. `whole` is of `modifies self`: every instance
      # variable of `self`, those of the classes that inherit the class too.
      private def declared_modifies(node, definition, locals)
        fields = ::Array.new()
        objects = ::Array.new()
        object_fields = ::Array.new()
        field_paths = ::Array.new()
        held = ::Array.new()
        whole = false
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::ModifiesNode)
            clause.targets.each do |written|
              target = model_target(written, definition.name, locals)
              case target
              when ::Parfe::AST::Spec::Self
                if node.singleton
                  error("`self` is the class in a method of the class, which `modifies` does not name".freeze, target.location)
                else
                  whole = true
                end
              when ::Parfe::AST::Spec::Call
                object = target.receiver
                arrow = model_target(target.with(model: true), definition.name, locals).is_a?(::Parfe::AST::Spec::InstanceVariable)
                hint = arrow && object ? ": write `#{object.location.text}->#{target.name}`" : "".freeze
                error("`#{target.location.text}` is not a model of a parameter#{hint}", target.location)
              when ::Parfe::AST::Spec::InstanceVariable
                receiver = target.receiver
                case receiver
                when nil
                  # A `var` instance variable is assigned, and the object in a `let` instance variable is changed. One
                  # of a superclass is changed by its methods.
                  variable = inherited_instance_variable(definition, target.name)
                  if variable.nil?
                    error("`#{target.name}` is not declared in the class", target.location)
                  elsif variable.untracked
                    error("`#{target.name}` is `untracked`, which `modifies` does not say", target.location)
                  elsif variable.kind == :var
                    fields << target.name
                  elsif changeable?(variable.type)
                    held << target.name
                  else
                    error("`#{target.name}` is `let`, which `modifies` does not need", target.location)
                  end
                when ::Parfe::AST::Spec::Variable
                  local = locals.get(receiver.name)
                  if local && var_field?(@subtyping.bounded(local.declared), target.name)
                    object_fields << [receiver.name, target.name].freeze
                  else
                    error("`#{target.location.text}` is not a `var` instance variable of a parameter", target.location)
                  end
                when ::Parfe::AST::Spec::InstanceVariable
                  variable = definition.instance_variables[receiver.name]
                  if variable && var_field?(variable.type, target.name)
                    field_paths << [receiver.name, target.name].freeze
                  else
                    error("`#{target.location.text}` is not a `var` instance variable of an instance variable", target.location)
                  end
                end
              when ::Parfe::AST::Spec::Variable
                local = locals.get(target.name)
                if local && named?(@subtyping.bounded(local.declared))
                  objects << target.name
                else
                  error("`#{target.name}` is not a parameter of a class", target.location)
                end
              end
            end
          end
        end
        # Every method changes the `untracked` instance variables
        instance_fields(definition).each do |field|
          if field.variable.untracked && !node.singleton
            field.variable.kind == :var ? fields << field.name : held << field.name
          end
        end
        ::Parfe::TypeChecker::Footprint.new(fields: fields.dup, objects: objects.dup, object_fields: object_fields.dup, field_paths: field_paths.dup, held: held.dup, whole: whole)
      end

      # The names of the parameters of the method, which are not its models
      private def parameter_names(node)
        parameters = node.parameters
        unless parameters
          return ::Array.new()
        end
        requireds = parameters.requireds.filter_map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name : nil }
        others = ([parameters.rest, parameters.keyword_rest, parameters.block].freeze)
        requireds + parameters.optionals.map { |parameter| parameter.name } + parameters.keywords.map { |parameter| parameter.name } +
          others.filter_map { |parameter| parameter ? parameter.name : nil }
      end

      private def local_type(locals, name)
        local = locals.get(name)
        local ? @subtyping.bounded(local.declared) : nil
      end

      private def parameter_type(parameters, name); parameters.freeze
        parameter = parameters[name]
        parameter ? parameter.type : nil
      end

      # The target of `modifies` with a model as its instance variable: `state` is `@state` of the class at `owner`, and
      # `cart->state` is `cart.@state`. `names` gives the types of the parameters: the state of the method, or the values
      # of its parameters.
      private def model_target(target, owner, names); names.freeze
        case target
        when ::Parfe::AST::Spec::Variable
          variable = name_type(names, target.name).nil? ? @definitions.model_variable(owner, target.name) : nil
          variable ? ::Parfe::AST::Spec::InstanceVariable.new(receiver: nil, name: variable, location: target.location) : target
        when ::Parfe::AST::Spec::Call
          receiver = target.receiver
          receiver_type = target.model && receiver.is_a?(::Parfe::AST::Spec::Variable) ? name_type(names, receiver.name) : nil
          variable = receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @definitions.model_variable(receiver_type.name, target.name) : nil
          variable && receiver.is_a?(::Parfe::AST::Spec::Variable) ? ::Parfe::AST::Spec::InstanceVariable.new(receiver: receiver, name: variable, location: target.location) : target
        else
          target
        end
      end

      # The type of a parameter, of the state of the method, of the values of its parameters, or of its names, which
      # are of any type, or nil
      private def name_type(names, name); names.freeze
        case names
        when ::Parfe::TypeChecker::Locals
          local_type(names, name)
        when ::Hash
          parameter_type(names, name)
        else
          names.include?(name) ? ::Parfe::TypeChecker::Types::Unknown.new() : nil
        end
      end

      # Whether the objects of the type have fields or a state that change, or own objects that have
      private def changeable?(subject)
        members(subject).any? do |member|
          (member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || member.is_a?(::Parfe::TypeChecker::Types::Interface)) && !(object_families(member.name).empty? && represented(member.name).empty?)
        end
      end

      # Whether the objects of the type have the `var` instance variable
      private def var_field?(subject, name)
        definition = subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @definitions.class_definition(subject.name) : nil
        variable = definition ? definition.instance_variables[name] : nil
        variable ? variable.kind == :var && !variable.untracked : false
      end

      # The state at the entry of the method, with its precondition and the invariants. The formulas of the contract
      # are read here, which reports their errors once.
      private def enter(frame, locals)

        current = locals
        entry_scope = state_scope(locals, frame.type_context)
        returned = ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh("result".freeze, frame.return_type), type: @subtyping.bounded(frame.return_type))
        @verifier.check_method_formula(frame.method, entry_scope, returned.type)
        check_untracked_contract(frame)
        frame.node.contract.each do |clause|
          case clause
          when ::Parfe::AST::RequiresNode
            term = translate(clause.formula, entry_scope, ::Parfe::Shared::Table.new(), true)
            if term
              current = current.assume(term)
            end
          when ::Parfe::AST::EnsuresNode
            translate(clause.formula, exit_scope(frame, locals, returned), ::Parfe::Shared::Table.new(), true)
          when ::Parfe::AST::RaisesNode
            formula = clause.formula
            if formula
              translate(formula, exit_scope(frame, locals, nil), ::Parfe::Shared::Table.new(), true)
            end
            # The condition of `raises … when` is of the state where the method begins
            condition = clause.condition
            if condition
              translate(condition, entry_scope, ::Parfe::Shared::Table.new(), true)
            end
          when ::Parfe::AST::LeavesNode
            translate(clause.formula, exit_scope(frame, locals, nil), ::Parfe::Shared::Table.new(), true)
          end
        end
        frame.initializer ? assume_subclass_invariants(frame, current, true) : assume_invariants(frame, current)
      end

      # The postconditions and the invariants hold where the method returns
      private def check_exit(frame, current, value, location)

        returned = ::Parfe::TypeChecker::Bound.new(term: value || @verifier.fresh("result".freeze, frame.return_type), type: @subtyping.bounded(frame.return_type))
        scope = exit_scope(frame, current, returned)
        left = leaving(frame, current)
        # The result is what the formula of the method is
        defined = @verifier.result_formula(frame.node, returned.type)
        formula = frame.node.formula
        if defined && formula
          prove_left(frame, left, defined, scope, "`#{frame.method.name}` does not return `#{text_of(formula)}`", location)
        end
        frame.node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::EnsuresNode)
            prove_left(frame, left, clause.formula, scope, "the postcondition `#{text_of(clause.formula)}` of `#{frame.method.name}` does not hold", location)
          end
          # A method raises when the condition of `raises … when` holds where it begins, so it returns without it
          condition = clause.is_a?(::Parfe::AST::RaisesNode) ? clause.condition : nil
          if condition
            labels = ::Parfe::Shared::Table.new()
            raised = clause.types.map { |declared| "`#{declared.location.text}`" }.join(", ".freeze)
            message = "`#{frame.method.name}` returns when `#{text_of(condition)}`, and it raises #{raised} then"
            term = read_formula(condition, condition_scope(frame), labels, message, location, false)
            if term
              @verifier.report(@verifier.prove(current.facts, ::Parfe::TypeChecker::SMT.negation(term), labels), message, location, labels)
            end
          end
        end
        check_left_invariants(frame, current, "when `#{frame.method.name}` returns", location)
        check_constraints(frame, current, "when `#{frame.method.name}` returns", location)
        check_taken(current, "when `#{frame.method.name}` returns", location)
        unless current.unassigned.empty?
          error("`initialize` returns before it #{unassigned_text(current.unassigned)}", location)
        end
      end

      # A checked exception leaves through the `ensure` clauses inside the `rescue` clause that takes it. One that leaves
      # the method keeps the postconditions of its `raises` and the invariants, after the clauses, unless one of them
      # leaves.
      private def exceptional_exit(exception, locals, location, context)

        current = after_cleanup(locals, left_through(exception, context), "`#{exception}` is raised", location)
        frame = context.frame
        if current.nil? || frame.nil? || context.escaping || context.rescues.any? { |rescued| subtype?(exception, rescued) }
          return
        end
        scope = exit_scope(frame, current, nil)
        left = leaving(frame, current)
        frame.node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::RaisesNode)
            formula = clause.formula
            declared_here = clause.types.any? { |declared| subtype?(exception, @definitions.resolve(declared, frame.type_context)) }
            if formula && declared_here
              prove_left(frame, left, formula, scope, "the postcondition `#{text_of(formula)}` of `#{frame.method.name}` does not hold when it raises `#{exception}`", location)
            end
            condition = clause.condition
            if condition && declared_here
              prove_formula(current, condition, condition_scope(frame), "`#{frame.method.name}` raises `#{exception}` only when `#{text_of(condition)}`", location)
              check_unchanged(frame, current, exception, location)
            end
          end
        end
        check_left_invariants(frame, current, "when `#{frame.method.name}` raises `#{exception}`", location)
        check_constraints(frame, current, "when `#{frame.method.name}` raises `#{exception}`", location)
        check_taken(current, "when `#{frame.method.name}` raises `#{exception}`", location)
      end

      # A method that raises by `raises … when` has changed nothing that was there where it began: a caller reads the
      # state before the call after it. The fields that the method changed have the values that they had, and the
      # objects that it created are its own.
      private def check_unchanged(frame, locals, exception, location)

        entry = frame.entry
        own_receiver = locals.receiver
        untracked = own_receiver ? untracked_state(frame.method.owner, own_receiver, locals) : ::Array.new()
        (locals.written - entry.written).freeze.each do |family, object|
          if object.is_a?(::Parfe::TypeChecker::SMT::Name) && (locals.fresh.include?(object.name) || (frame.initializer && object.name == own_receiver))
            next
          end
          if untracked.include?([family, object].freeze)
            next
          end
          path, name = family.split("@".freeze, 2)
          changed =
            if family == "yield".freeze
              "what its block changes".freeze
            else
              name ? "`@#{name}`" : "an object of `#{path.delete_suffix("#".freeze)}`"
            end
          message = "`#{frame.method.name}` changes #{changed} before it raises `#{exception}`, and `raises … when` is of a method that changes nothing where it raises"
          if object.nil?
            error(message, location)
          else
            same = ::Parfe::TypeChecker::SMT.equality(locals.read(family, object), entry.read(family, object))
            @verifier.report(@verifier.prove(locals.facts, same), message, location)
          end
        end
      end

      # The names of the condition of `raises … when`: the parameters and the state at the entry
      private def condition_scope(frame)
        ::Parfe::TypeChecker::SpecScope.new(
          variables: variable_bounds(frame.entry), receiver: receiver_bound(frame.entry), state: frame.entry, post: nil, result: nil,
          type_context: frame.type_context,
          narrowed: {}.freeze
        )
      end

      # The last statement of the body, or the name of the method
      private def exit_location(node, body)
        statements = body.is_a?(::Parfe::AST::BeginNode) ? body.statements : body
        last = statements.body[-1]
        last ? last.location : node.name_location
      end

      # The names of the postconditions: the parameters and the state at the entry, and the state and `result` after
      # the method
      private def exit_scope(frame, locals, returned)
        ::Parfe::TypeChecker::SpecScope.new(
          variables: variable_bounds(frame.entry), receiver: receiver_bound(frame.entry), state: began(frame, locals), post: locals, result: returned,
          type_context: frame.type_context,
          narrowed: {}.freeze
        )
      end

      # The fields that have changed since the method began
      private def changed_since(frame, locals)
        entry = frame.entry
        locals.heap.keys.select { |family| locals.version(family) != entry.version(family) }
      end

      # The state where the method began, as the formulas of the state where it leaves with `locals` read it without
      # `′`. An object that the method creates is not there where it begins: its state is read as it is where the method
      # leaves, which is what a caller reads of it after the call. So a field that has changed since is read by the
      # object, as `Locals#read` says: the others have the values that they had for every object.
      private def began(frame, locals)
        entry = frame.entry
        unknowns = ::Hash.new()
        left = ::Hash.new()
        changed_since(frame, locals).each do |family|
          before = @values.version(entry.version(family))
          after = @values.version(locals.version(family))
          unknowns[family] = @values.old_version(family, ::Parfe::TypeChecker::Types.union([before, after].freeze.filter_map { |version| version ? version.type : nil }))
          left[family] = locals.version(family)
        end
        entry.with(began: ::Parfe::TypeChecker::Began.new(unknown: unknowns.dup, left: left.dup, making: frame.initializer))
      end

      # The state where the method leaves, with what the versions of `began` for the objects that are not known are: a
      # proof finds that such an object is one that was there, or one that the method created, by what it is equal to
      private def leaving(frame, locals)
        entry = frame.entry
        beginning = began(frame, locals).began
        current = locals
        if beginning
          beginning.unknown.each do |family, unknown_function|
            versions = [unknown_function, entry.version(family), locals.version(family)].freeze
            current = current.assume(::Parfe::TypeChecker::SMT.apply("=old".freeze, versions.map { |version| ::Parfe::TypeChecker::SMT.named(version) }))
          end
        end
        current
      end

      # The invariants hold where the code calls what can read `self` with them: those of the class of the method, and of
      # an object of a class that inherits it those of that class too, as the methods of that class are what a call can
      # run, and they begin with them. Where the method returns or raises, the invariants of those classes are proved of
      # its contract, where they are written.
      #
      # `making` is where `super` calls the `initialize` of the superclass, on an object that is being made: of the
      # classes that inherit the class, those with an `initialize` of their own have their invariants there, as that
      # `initialize` proved them before its `super`, and the others get theirs from the `initialize` that they inherit.
      #
      # `unsettled` are the fields that a call is changing, as `During` says: the invariants that read them are not proved.
      private def check_invariants(frame, locals, place, location, making = false, unsettled = [].freeze); unsettled.freeze

        check_own_invariants(frame, locals, place, location, unsettled)
        receiver = locals.receiver
        unless receiver
          return
        end
        frame.subclass_invariants.each do |invariant_definition, definition|
          if making && !definition.methods.key?(:initialize)
            next
          end
          bound = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: definition.self_type)
          inside = locals.assume(@verifier.instance_of(definition.name, bound.term))
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: bound, state: inside, post: nil, result: nil, type_context: invariant_definition.type_context, narrowed: {}.freeze)
          formula = invariant_definition.node.formula
          unless reads_none?(formula, scope, unsettled)
            next
          end
          message = "the invariant `#{text_of(formula)}` of `#{definition.name.join("::".freeze)}` does not hold #{place}"
          prove_formula(inside, formula, scope, message, location)
        end
      end

      # The invariants where the method leaves. The contract of the method shows that it keeps those of the classes that
      # inherit the class, where it is written, but not of an `untracked` instance variable of one of them, which another
      # method can have changed where the state was not that where the method leaves.
      private def check_left_invariants(frame, locals, place, location)

        if !frame.subclass_invariants.empty? && !untracked_fields(frame.method.owner).empty?
          check_invariants(frame, locals, place, location, frame.initializer)
        else
          check_own_invariants(frame, locals, place, location)
        end
      end

      # Whether the invariant reads none of the fields, as its term says: one that calls a measure that calls itself, a sum,
      # or a comprehension, whose terms are not in it, can read any
      private def reads_none?(formula, scope, unsettled); unsettled.freeze

        if unsettled.empty?
          return true
        end
        term = translate(formula, scope, ::Parfe::Shared::Table.new(), false)
        term.nil? || !reads_any?(term, unsettled)
      end

      private def reads_any?(term, families)
        functions = ::Hash.new()
        ::Parfe::TypeChecker::SMT.functions(term, functions)
        functions.keys.any? { |name| name.match?(/\A(?:rec|map|sum)\.\d/) || families.include?(name.sub(/\.\d+\z/, "".freeze)) }
      end

      private def check_own_invariants(frame, locals, place, location, unsettled = [].freeze); unsettled.freeze

        frame.invariants.each do |invariant_definition|
          formula = invariant_definition.node.formula
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: receiver_bound(locals), state: locals, post: nil, result: nil, type_context: frame.type_context, narrowed: {}.freeze)
          if reads_none?(formula, scope, unsettled)
            prove_formula(locals, formula, scope, "the invariant `#{text_of(formula)}` does not hold #{place}", location)
          end
        end
      end

      # The invariants of the classes of the program that inherit the class, or that mix the module in, each with its class:
      # an object of the class can be one of theirs
      private def subclass_invariants(definition)
        known = @subclass_invariants[definition.name]
        if known
          return (known).freeze
        end
        found = ::Array.new()
        @definitions.class_definitions.freeze.each do |other|
          if other.name != definition.name && @subtyping.ancestors(other.self_type).any? { |ancestor| ancestor.name == definition.name }
            other.invariants.each { |invariant_definition| found << [invariant_definition, other].freeze }
          end
        end
        invariants = found.dup.freeze
        @subclass_invariants[definition.name] = invariants
        (invariants).freeze
      end

      # Whether the class has the other among its superclasses
      private def inherits?(definition, path)
        current = definition.superclass
        seen = ::Array.new()
        steps = ::Parfe::TypeChecker::Checker::DEPTH
        while steps > 0 && current && !seen.include?(current.name)

          steps -= 1
          if current.name == path
            return true
          end
          seen << current.name
          found = @definitions.class_definition(current.name)
          current = found ? found.superclass : nil
        end
        false
      end

      private def check_loop_invariants(invariants, locals, place, context)

        invariants.dup.freeze.each do |clause|
          prove_formula(locals, clause.formula, state_scope(locals, type_context(context)), "the loop invariant `#{text_of(clause.formula)}` does not hold #{place}", clause.location)
        end
      end

      # The state with the facts of the invariants of the class, but those that read `unsettled`
      private def assume_invariants(frame, locals, unsettled = [].freeze); unsettled.freeze

        current = locals
        frame.invariants.each do |invariant_definition|
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: receiver_bound(current), state: current, post: nil, result: nil, type_context: frame.type_context, narrowed: {}.freeze)
          term = translate(invariant_definition.node.formula, scope, ::Parfe::Shared::Table.new(), false)
          if term && (unsettled.empty? || !reads_any?(term, unsettled))
            current = current.assume(term)
          end
        end
        assume_subclass_invariants(frame, current, false, unsettled)
      end

      # The state with the invariants of the classes that inherit the class, each of an object of its class. `making` is
      # where `initialize` begins: they hold of the classes with an `initialize` of their own, which calls this one by
      # `super`, with its invariants.
      private def assume_subclass_invariants(frame, locals, making, unsettled = [].freeze); unsettled.freeze

        current = locals
        receiver = current.receiver
        unless receiver
          return current
        end
        frame.subclass_invariants.each do |invariant_definition, definition|
          if making && !definition.methods.key?(:initialize)
            next
          end
          bound = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: definition.self_type)
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: bound, state: current, post: nil, result: nil, type_context: invariant_definition.type_context, narrowed: {}.freeze)
          term = translate(invariant_definition.node.formula, scope, ::Parfe::Shared::Table.new(), false)
          if term && (unsettled.empty? || !reads_any?(term, unsettled))
            current = current.assume(::Parfe::TypeChecker::SMT.implication(@verifier.instance_of(definition.name, bound.term), term))
          end
        end
        current
      end

      # An invariant in a class body or in a `data` is read once, which reports its errors. That of a `data` holds of
      # every value of the `data`, as the values do not change: `new` and `with` prove it of the values that they make.
      # So it reads the fields, and the state of the objects in them that do not change, as a frozen array: the
      # value does not see what other code does to an object that changes, as an array that it is given and keeps.
      private def check_invariant_formula(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        unless definition && (definition.kind == :class || definition.kind == :data)
          error("an invariant is in the body of a class or a `data`".freeze, node.location)
          return
        end
        # An invariant of a class that inherits the class would not be known where the methods of the class change it
        untracked_reads(node.formula, definition).each do |variable|
          unless definition.instance_variables.key?(variable.name)
            error("`#{variable.name}` is `untracked` in a superclass, and an invariant of that class only reads it", variable.location)
          end
        end
        state = ::Parfe::TypeChecker::Locals.empty(@values).with(receiver: @values.fresh("self".freeze, definition.self_type), owner: definition.name)
        types = type_context(context)
        term = translate(node.formula, state_scope(state, types), ::Parfe::Shared::Table.new(), true)
        unless term
          return
        end
        if definition.kind == :class
          check_invariant_reads(node, definition, state, term)
          check_inherited_invariant(node, definition, types, term)
          check_created_invariant(node, definition, types)
        elsif @verifier.changing?(term)
          error("the invariant `#{text_of(node.formula)}` of a `data` reads an object that can change after the value is made: write its field `frozen T`", node.formula.location)
        end
      end

      # An invariant of a class reads what the methods of the class change only, `self` and the objects that it owns, and
      # what does not change: no method of the class proves it where other code changes another object
      private def check_invariant_reads(node, definition, state, term)

        receiver = state.receiver
        read = receiver ? @verifier.invariant_read(term, receiver, definition.self_type, steady_states) : nil
        unless read
          return
        end
        name = read.path.join("::".freeze)
        reason =
          if read.given
            "`self` owns, but whose methods give it to other objects, which can change it".freeze
          else
            "`self` does not own, which other code can change: write its type `own T` or `frozen T`".freeze
          end
        error("the invariant `#{text_of(node.formula)}` reads the state of an object of `#{name}` that #{reason}", node.formula.location)
      end

      # The fields of the states of the classes of `extern` that no method of `extern` says it changes: a state is what the
      # contracts say of it, so one of a class without such a method, as a table that is only read, does not change
      private def steady_states

        known = @steady
        if known
          return (known).freeze
        end
        changed = ::Hash.new()
        @definitions.class_definitions.freeze.each do |definition|
          (definition.methods.values + definition.singleton_methods.values).freeze.each do |method|
            if extern_method?(method) && !method.unchanging?
              changed_by(definition, method).each { |family| changed[family] = true }
            end
          end
        end
        steady = @definitions.observed_classes.map { |path| @verifier.state_family(path) }.reject { |family| changed.key?(family) }.freeze
        @steady = (steady).freeze
        (steady).freeze
      end

      # An object of a class without an `initialize` of the program, which `new` makes with the `initialize` of
      # `extern`, of `BasicObject` or of a class of the core as `StandardError`, has nil in all its instance variables,
      # and the methods of the class begin with the invariant: it holds there. An object of a class that inherits the
      # class has nil in those of the class too, as its code does not assign them.
      private def check_created_invariant(node, definition, types)

        if program_initialize?(definition)
          return
        end
        receiver = @values.fresh("self".freeze, definition.self_type)
        object = ::Parfe::TypeChecker::SMT.named(receiver)
        state = ::Parfe::TypeChecker::Locals.empty(@values).with(receiver: receiver, owner: definition.name)
        @subtyping.ancestors(definition.self_type).each do |ancestor|
          found = @definitions.class_definition(ancestor.name)
          if found
            found.instance_variables.each_key do |name|
              family = @verifier.instance_family(definition.name, name)
              if family
                state = state.assume(::Parfe::TypeChecker::SMT.equality(state.read(family, object), @verifier.nil_value))
              end
            end
          end
        end
        formula = node.formula
        place = "the invariant `#{text_of(formula)}` does not hold of the object that `new` makes, as no `initialize` of `#{definition.name.join("::".freeze)}` or of a superclass assigns its instance variables"
        prove_formula(state, formula, state_scope(state, types), place, node.location)
      end

      # The invariants of a `data` hold of the value that `new` or `with` makes, with the values of its fields where
      # it is made. The facts of the value do not say them until they are proved.
      private def check_data_invariants(definition, bound, locals, maker, location)

        if definition.kind != :data || definition.invariants.empty?
          return
        end
        object = bound.term
        name = object.is_a?(::Parfe::TypeChecker::SMT::Name) ? object.name : nil
        if name
          @verifier.proving(name)
        end
        definition.invariants.each do |invariant_definition|
          formula = invariant_definition.node.formula
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: bound, state: locals, post: nil, result: nil, type_context: invariant_definition.type_context, narrowed: {}.freeze)
          message = "the invariant `#{text_of(formula)}` of `#{definition.name.join("::".freeze)}` does not hold of the value that `#{maker}` makes"
          prove_formula(locals, formula, scope, message, location)
        end
        if name
          @verifier.proved(name)
        end
      end

      private def data_with_invariants?(name); name.freeze
        definition = @definitions.class_definition(name)
        definition ? definition.kind == :data && !definition.invariants.empty? : false
      end

      # The value that `with` of a `data` makes has the fields that the call gives and those of the receiver for the
      # others, of which the invariants of the `data` are proved
      private def copied_data(definition, receiver, arguments, values, copy, location)

        copy_type = copy.type
        unless copy_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return copy
        end
        object = copy.value || ::Parfe::TypeChecker::SMT.named(@values.fresh("with".freeze, copy_type))
        last = arguments[-1]
        elements = last.is_a?(::Parfe::AST::KeywordHashNode) ? last.elements : ([].freeze)
        # The fields that `**options` gives are not known
        named = elements.all? { |element| element.is_a?(::Parfe::AST::AssocNode) && element.key.is_a?(::Parfe::AST::SymbolNode) }
        current = copy.locals
        definition.fields.each do |data_field|
          field = @verifier.accessor(copy_type, data_field.name)
          if field && named
            given = elements.any? { |element| element.is_a?(::Parfe::AST::AssocNode) && element.key.is_a?(::Parfe::AST::SymbolNode) && element.key.value == data_field.name }
            value = given ? values[data_field.name] : current.read(field.family, receiver)
            if value
              current = current.assume(::Parfe::TypeChecker::SMT.equality(current.read(field.family, object), @verifier.contents(value, data_field.type)))
            end
          end
        end
        check_data_invariants(definition, ::Parfe::TypeChecker::Bound.new(term: object, type: copy_type), current, "with".freeze, location)
        copy.with(locals: current, value: object)
      end

      # The methods that the class inherits keep the invariant by their contracts, as they keep a constraint: their bodies
      # are proved with the invariants of their own classes, and a method of the class or of a class that inherits it
      # calls them on `self`. The `initialize` that the class inherits gives the object its first state. A method of
      # `extern`, as `<<` of a class that inherits `Array`, which any code calls on the object, changes its state, which the
      # invariant can read: `term` is its formula.
      private def check_inherited_invariant(node, definition, types, term)

        seen = ::Array.new()
        @subtyping.ancestors(definition.self_type).each do |ancestor|
          inherited = @definitions.class_definition(ancestor.name)
          methods = inherited ? inherited.methods : ({}.freeze)
          stated = @verifier.observed?(ancestor.name) && reads_any?(term, [@verifier.state_family(ancestor.name)].freeze)
          methods.each do |name, method|
            changing = changing?(method) || (stated && name != :initialize && !method.singleton && !method.unchanging?)
            if !seen.include?(name) && ancestor.name != definition.name && changing
              check_invariant_after(node, definition, method, ancestor, types)
            end
            seen << name
          end
        end
      end

      private def check_invariant_after(node, definition, method, ancestor, types)

        receiver = @values.fresh("self".freeze, definition.self_type)
        bound = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: definition.self_type)
        before = ::Parfe::TypeChecker::Locals.empty(@values).with(receiver: receiver, owner: definition.name)
        created = method.name == :initialize
        unless created
          # The invariants of the class hold where the method begins
          definition.invariants.each do |invariant_definition|
            term = translate(invariant_definition.node.formula, state_scope(before, types), ::Parfe::Shared::Table.new(), false)
            if term
              before = before.assume(term)
            end
          end
        end
        call = inherited_call(method, ancestor, bound, before)
        formula = node.formula
        place = "the invariant `#{text_of(formula)}` does not hold after `#{method.name}`, which `#{definition.name.join("::".freeze)}` inherits from `#{ancestor.name.join("::".freeze)}`"
        prove_formula(call.returned, formula, state_scope(call.returned, types), place, node.location)
        unless created
          call.raised.each do |exception, raising|
            prove_formula(raising, formula, state_scope(raising, types), "#{place}, where it raises `#{exception}`", node.location)
          end
        end
      end

      # Whether a call of the method can change what an invariant reads: a method of the objects that changes
      # something. The methods of `extern` read and assign no instance variable of the program.
      private def changing?(method)
        !method.singleton && !method.unchanging? && !extern_method?(method)
      end

      # A constraint reads the state where a method begins, and with `′` the state where it leaves. It holds of a method
      # that changes nothing, so the methods without `modifies`, which it does not bind, keep it.
      private def check_constraint_formula(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        unless definition && definition.kind == :class
          error("a constraint is in the body of a class".freeze, node.location)
          return
        end
        state = ::Parfe::TypeChecker::Locals.empty(@values).with(receiver: @values.fresh("self".freeze, definition.self_type), owner: definition.name)
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: receiver_bound(state), state: state, post: state, result: nil, type_context: type_context(context), narrowed: {}.freeze)
        labels = ::Parfe::Shared::Table.new()
        term = translate(node.formula, scope, labels, true)
        if term
          message = "the constraint `#{text_of(node.formula)}` does not hold of a method that changes nothing"
          @verifier.report(@verifier.prove(state.facts, term, labels), message, node.location, labels)
          check_inherited(node, definition, type_context(context))
        end
      end

      # The methods that the class inherits, from its superclasses and its modules, keep the constraint by their
      # contracts, which is what a method that calls one knows: the state after a call of it on an object of the class
      # has what its `modifies` says it changed and what the object owns changed, and what the constraints of its own
      # class and its postconditions say, where it returns and where it raises
      private def check_inherited(node, definition, types)

        seen = ::Array.new()
        @subtyping.ancestors(definition.self_type).each do |ancestor|
          inherited = @definitions.class_definition(ancestor.name)
          methods = inherited ? inherited.methods : ({}.freeze)
          methods.each do |name, method|
            if !seen.include?(name) && ancestor.name != definition.name && constrained?(method)
              check_inherited_method(node, definition, method, ancestor, types)
            end
            seen << name
          end
        end
      end

      private def check_inherited_method(node, definition, method, ancestor, types)

        self_type = definition.self_type
        object = @verifier.fresh("object".freeze, self_type)
        bound = ::Parfe::TypeChecker::Bound.new(term: object, type: self_type)
        call = inherited_call(method, ancestor, bound, ::Parfe::TypeChecker::Locals.empty(@values))
        formula = node.formula
        place = "the constraint `#{text_of(formula)}` does not hold of `#{method.name}`, which `#{definition.name.join("::".freeze)}` inherits from `#{ancestor.name.join("::".freeze)}`"
        prove_formula(call.returned, formula, ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: bound, state: call.pre, post: call.returned, result: nil, type_context: types, narrowed: {}.freeze), place, node.location)
        call.raised.each do |exception, raising|
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: {}.freeze, receiver: bound, state: call.pre, post: raising, result: nil, type_context: types, narrowed: {}.freeze)
          prove_formula(raising, formula, scope, "#{place}, where it raises `#{exception}`", node.location)
        end
      end

      # The states of a call of the method of the ancestor on the object, as a method that calls it knows them: the state
      # where it begins, `before` with its preconditions, the state where it returns, and the states where it raises the
      # exceptions that it declares without a condition. A method that raises by `raises … when` has changed nothing.
      private def inherited_call(method, ancestor, bound, before)

        parameters = parameter_bounds(method, nil, before, {}.freeze)
        pre = assume_requires(method, bound, parameters, before)
        called(method, class_constraints(ancestor), bound, parameters, pre, pre)
      end

      # The state with the preconditions of the method, for the object and the values of the parameters
      private def assume_requires(method, bound, parameters, locals); parameters.freeze

        node = method.node
        method_types = method.type_context
        unless node && method_types
          return locals
        end
        current = locals
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: bound, state: locals, post: nil, result: nil, type_context: method_types, narrowed: {}.freeze)
        node.contract.each do |clause|
          term = clause.is_a?(::Parfe::AST::RequiresNode) ? translate(clause.formula, scope, ::Parfe::Shared::Table.new(), false) : nil
          if term
            current = current.assume(term)
          end
        end
        current
      end

      # The states of a call of the method that begins in `pre`, on the object and with the values of the parameters.
      # From `changed`, which is `pre` or what the block of the call has made of it, what the `modifies` of the method
      # says has changed, and the objects that it is given for good; and the result is what the constraints,
      # those of the class of the method that it is proved to keep, and its postconditions say, and the field of a
      # reader.
      private def called(method, constraints, bound, parameters, pre, changed); parameters.freeze

        object = bound.term
        node = method.node
        contract = node ? node.contract : ([].freeze)
        method_types = method.type_context
        method_type = method.overloads.fetch(0)
        current = changed
        footprint(method, bound, parameters, pre).freeze.each do |family, written|
          found = @values.family(family)
          current = current.update(family, written, found ? found.type : unknown_type)
        end
        changed_objects(method, bound, parameters, pre).freeze.each do |whole|
          current = current.forget_families(owned_families(whole.type), @verifier.kept(whole.term, false, holds_owned?(whole.type), current))
        end
        bound_type = bound.type
        if changes_whole?(method) && (bound_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || bound_type.is_a?(::Parfe::TypeChecker::Types::Interface))
          current = current.forget_families(represented(bound_type.name), @verifier.kept(object, false, false, current))
        end
        current = forget_handed(parameters, current)
        constraints.dup.freeze.each do |constraint_definition, constraint_type|
          kept_scope = ::Parfe::TypeChecker::SpecScope.new(
            variables: {}.freeze, receiver: ::Parfe::TypeChecker::Bound.new(term: object, type: constraint_type), state: pre, post: current, result: nil,
            type_context: constraint_definition.type_context,
            narrowed: {}.freeze
          )
          term = translate(constraint_definition.node.formula, kept_scope, ::Parfe::Shared::Table.new(), false)
          if term
            current = current.assume(term)
          end
        end
        returned = current
        read = parameters.empty? ? @verifier.accessor(bound.type, method.name) : nil
        value = read ? read.read(current, object) : @verifier.fresh(method.name.to_s, method_type.return_type)
        result_bound = ::Parfe::TypeChecker::Bound.new(term: value, type: @subtyping.bounded(method_type.return_type))
        if method_types
          scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: bound, state: pre, post: current, result: result_bound, type_context: method_types, narrowed: {}.freeze)
          contract.each do |clause|
            if clause.is_a?(::Parfe::AST::EnsuresNode)
              known_postcondition(clause, scope, pre).freeze.each { |term| returned = returned.assume(term) }
            end
          end
        end
        raised = ::Array.new()
        contract.each do |clause|
          if clause.is_a?(::Parfe::AST::RaisesNode) && clause.condition.nil? && method_types
            clause.types.each do |declared|
              exception = @definitions.resolve(declared, method_types)
              if exception.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && checked?(exception)
                raised << [exception, raise_postconditions(method, bound, parameters, pre, current, exception)].freeze
              end
            end
          end
        end
        ::Parfe::TypeChecker::InheritedCall.new(pre: pre, returned: returned, raised: raised.dup, result: result_bound)
      end

      # Whether the constraints of its class bind the method: one of the objects that has `modifies` and is not private or
      # `initialize`, whose object has no state before it
      private def constrained?(method)
        !method.singleton && method.name != :initialize && method.visibility != :private && !method.unchanging?
      end

      # The constraints of the class of the type and of its ancestors, each with the type of `self` that its formula
      # reads
      private def class_constraints(receiver_type)
        found = ::Array.new()
        @subtyping.ancestors(receiver_type).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          if definition
            definition.constraints.each { |constraint_definition| found << [constraint_definition, ancestor].freeze }
          end
        end
        found.dup
      end

      # The constraints hold of the state where the method began and the state where it leaves
      private def check_constraints(frame, locals, place, location)

        receiver = locals.receiver
        unless receiver
          return
        end
        old = began(frame, locals)
        left = leaving(frame, locals)
        frame.constraints.each do |constraint_definition, self_type|
          scope = ::Parfe::TypeChecker::SpecScope.new(
            variables: {}.freeze, receiver: ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: self_type), state: old, post: locals, result: nil,
            type_context: constraint_definition.type_context,
            narrowed: {}.freeze
          )
          formula = constraint_definition.node.formula
          prove_left(frame, left, formula, scope, "the constraint `#{text_of(formula)}` does not hold #{place}", location)
        end
      end

      # The state after a call of a method that the constraints of the class of the object bind, where it returns and
      # where it raises
      private def assume_constraints(method, object, object_type, pre, current)

        unless constrained?(method)
          return current
        end
        after = current
        class_constraints(object_type).freeze.each do |constraint_definition, self_type|
          scope = ::Parfe::TypeChecker::SpecScope.new(
            variables: {}.freeze, receiver: ::Parfe::TypeChecker::Bound.new(term: object, type: self_type), state: pre, post: current, result: nil,
            type_context: constraint_definition.type_context,
            narrowed: {}.freeze
          )
          term = keeps?(method, self_type) ? translate(constraint_definition.node.formula, scope, ::Parfe::Shared::Table.new(), false) : nil
          if term
            after = after.assume(term)
          end
        end
        after
      end

      # Whether the body of the method is proved to keep the constraints that the class declares: a method of the class
      # or of a class that inherits it. What the class inherits says what it keeps by its contract, and a method of a
      # module of a class that inherits the class is not proved to keep them.
      private def keeps?(method, declaring)
        owner = @definitions.class_definition(method.owner)
        !owner.nil? && @subtyping.ancestors(owner.self_type).any? { |ancestor| ancestor.name == declaring.name }
      end

      # An attribute writer that is not private assigns any value of the type of its instance variable where the
      # invariants hold: the invariants and the constraints of the class hold after it
      private def check_writers(node, context)

        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        unless definition && definition.kind == :class && (node.name == :attr_writer || node.name == :attr_accessor)
          return
        end
        constraints = class_constraints(definition.self_type).freeze
        if definition.invariants.empty? && constraints.empty?
          return
        end
        types = type_context(context)
        node.arguments.each do |argument|
          writer = argument.is_a?(::Parfe::AST::SymbolNode) ? definition.methods[:"#{argument.value}="] : nil
          if argument.is_a?(::Parfe::AST::SymbolNode) && writer && writer.visibility != :private
            field = :"@#{argument.value}"
            receiver = @values.fresh("self".freeze, definition.self_type)
            before = ::Parfe::TypeChecker::Locals.empty(@values).with(receiver: receiver, owner: definition.name)
            definition.invariants.each do |invariant_definition|
              term = translate(invariant_definition.node.formula, state_scope(before, types), ::Parfe::Shared::Table.new(), false)
              if term
                before = before.assume(term)
              end
            end
            after = before.havoc_fields([field].freeze)
            place = "after `#{argument.value}=`, which assigns any value of its type to `#{field}`"
            definition.invariants.each do |invariant_definition|
              formula = invariant_definition.node.formula
              prove_formula(after, formula, state_scope(after, types), "the invariant `#{text_of(formula)}` does not hold #{place}", argument.location)
            end
            constraints.each do |constraint_definition, self_type|
              scope = ::Parfe::TypeChecker::SpecScope.new(
                variables: {}.freeze, receiver: ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: self_type), state: before, post: after, result: nil,
                type_context: constraint_definition.type_context,
                narrowed: {}.freeze
              )
              formula = constraint_definition.node.formula
              prove_formula(after, formula, scope, "the constraint `#{text_of(formula)}` does not hold #{place}", argument.location)
            end
          end
        end
      end

      # The invariant before a call that changes something or that runs a method of the program, the precondition, the
      # fields in the `modifies` of the method, and the postconditions, whose `result` is the value of the call. The
      # value of a reader is its field. `known` is whether the method is the one that the call runs: a receiver of a
      # union runs one of several, whose preconditions are proved before, and what each can change is not known after
      # the call.
      #
      # `entry` is the state where the method begins, after the arguments and before the block of the call, which the
      # method calls: the invariant and the precondition are proved there, and it is what the postconditions read
      # without `′`. `typed` has the state after the block, which the changes of the method are made to.
      #
      # `call` is the location of the whole call, and `exact` whether it runs the method, as `super` does, and not one
      # that the class of the receiver chooses.
      private def call_contract(
        method, receiver, receiver_type, receiver_value, arguments, values, typed, entry, location, before, context, known = true, block = nil, broken = false,
        call: nil, exact: false, inferred: {}.freeze, argument_types: {}.freeze
      )

        frame = context.frame
        trust(method, context)
        # `blk.call` of the block of the method is `yield`, which runs the code of the caller
        yielding = function_call?(method) && receiver.is_a?(::Parfe::AST::LocalVariableReadNode) && noescape_local?(receiver, before)
        if function_call?(method) && !yielding
          trust_function(call || location, context)
        end
        current = typed.locals
        reads = unchanging_call?(method, receiver_type) && !yielding
        self_value = current.receiver
        on_self = receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode)
        needed = needs_invariants?(method, receiver, receiver_type, receiver_value, entry, context)
        closed = needed && known && !on_self && closed_call?(method, receiver_type, arguments, block, argument_types)
        if frame && needed && !closed
          # A call of `initialize` is `super` of an `initialize`
          check_invariants(frame, entry, "before calling `#{method.name}`", location, frame.initializer && method.name == :initialize)
        end
        unless reads
          check_taken(current, "before calling `#{method.name}`", location)
        end
        object =
          if on_self && self_value
            ::Parfe::TypeChecker::SMT.named(self_value)
          else
            receiver_value || @verifier.fresh("receiver".freeze, receiver_type)
          end
        # The class of the receiver, also of a refinement, with its ownership
        receiver_classes = members(receiver_type).select { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) }
        only_class = receiver_classes.map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member.with(ownership: nil) : member }.uniq.size == 1 ? receiver_classes[0] : nil
        object_type = only_class.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? only_class : ::Parfe::TypeChecker::Types::ClassInstance.new(name: method.owner, arguments: [].freeze)
        bound = ::Parfe::TypeChecker::Bound.new(term: object, type: method.singleton ? ::Parfe::TypeChecker::Types::ClassSingleton.new(name: method.owner) : object_type)
        parameters = parameter_bounds(method, arguments, before, values)
        count = @called_back.value
        if known
          check_requires(method, bound, parameters, entry, location)
          # A method of a class that its constant names is that of the class itself
          named = (receiver.is_a?(::Parfe::AST::ConstantReadNode) || receiver.is_a?(::Parfe::AST::ConstantPathNode)) && receiver_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
          check_call_decreases(method, bound, receiver_type, arguments, values, before, entry, !exact && !named, call || location, context)
          check_callbacks(method, bound, arguments, values, before, entry, call || location, context, inferred, argument_types: argument_types)
          if !needed || closed
            check_called_back(count, method.name, entry, location, context)
          end
        end
        # Whether the call runs a method of the program that can change the `untracked` instance variables of `self`
        program = frame ? needed && !closed : function_call?(method) || (!method.node.nil? && !extern_method?(method))
        ran = untracked?(context) && (program || called_back?(count, context))
        # A call that changes an object that `self` owns, as one of `[]=` of a hash of it, which calls `hash` of the key,
        # does not leave `self` with its invariants, but the methods of `self` that it runs do: what they change is
        # known by the invariants before what the call changes. `super` runs the method of the superclass, which does not
        # prove the invariants of this class.
        before_change = ran && !reads && (exact || changes_owned?(method, receiver, receiver_type, context))
        # The block runs while the method does, so its state is not that where the method begins
        plain = block.nil? && arguments.none? { |argument| argument.is_a?(::Parfe::AST::BlockArgumentNode) }
        pre = before_change && plain ? restored(entry, context) : entry
        if before_change
          current = plain ? pre : restored(current, context)
        end
        changes = footprint(method, bound, parameters, pre)
        # The methods of `extern` on `self` do not change its instance variables, but its state, of a class that inherits
        # one of `extern` that has one. Those of a superclass change the instance variables of the superclass, and keep
        # the invariants of that class only.
        other_class = on_self && method.owner != context.class_name && extern_method?(method)
        inherited = on_self && method.owner != context.class_name
        owned = members(receiver_type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (member.ownership == :own || member.ownership == :view || member.ownership == :frozen) }
        # The object of an instance variable of `unique T` is of the representation while it is there
        handed_in = !handing_variable(receiver, context).nil?
        owned ||= handed_in
        # An object of the representation of `self`, which the method changes with its instance variable
        represents = !on_self && (handed_in || members(receiver_type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :own })
        # What another object owns changes with it, as the object of the model in its `modifies`, which the `modifies`
        # of the caller says of the object below
        parts = on_self ? ([].freeze) : owned_parts(object_type, object, pre)
        # `modifies self` of the method is of its receiver as a whole, with the instance variables of the classes
        # that inherit its class, which the method of the call says of the object as a whole too
        whole = !other_class && modifies_self?(method)
        # The objects in the `modifies` of the method as wholes change with what they own
        wholes = other_class ? ([].freeze) : changed_objects(method, bound, parameters, pre).reject { |changed| whole && changed.term == object }.freeze
        unless reads
          check_changing_call(method, receiver_type, object, parts, changes, wholes, current, location, context)
        end
        if whole && frame && !owned
          check_whole_covered(frame, current, object, method, location)
        end
        # Whether the method changes what its receiver owns, which its `modifies` says
        reaches = changes.any? { |_family, changed| parts.include?(changed) } || wholes.any? { |changed| parts.include?(changed.term) && !owned_families(changed.type).empty? }
        if frame && represents
          touched = (whole && changeable?(receiver_type)) || reaches || changes.any? { |_family, changed| changed == object }
          if touched
            check_represented(frame, current, receiver, object, receiver_type, method, location)
          end
        end
        changes.each do |family, changed|
          # The representation of `self` changes with `self`, and a view, which is reported, is not changed
          if frame && !(owned && changed == object) && !(whole && changed == object) && !parts.include?(changed)
            given = parameters.values.find { |parameter| parameter.term == changed && owned?(parameter.type) }
            if given
              check_represented(frame, current, nil, changed, given.type, method, location)
            else
              check_covered(frame, pre, family, changed, method, location)
            end
          end
        end
        # A receiver that is `self`, of its representation, or new does not own `self`
        inside = on_self || sole_owned?(receiver_type)
        # A shared receiver changes with what it owns, which the `modifies` of the caller says
        if frame && reaches && !inside && !owned && !whole
          check_object_covered(frame, pre, object, method, location)
        end
        wholes.each do |changed|
          # What the receiver owns changes with the receiver, as above
          if frame && !parts.include?(changed.term) && !owned_families(changed.type).empty?
            given = parameters.values.find { |parameter| parameter.term == changed.term && owned?(parameter.type) }
            if given
              check_represented(frame, pre, nil, changed.term, given.type, method, location)
            else
              check_object_covered(frame, pre, changed.term, method, location)
            end
          end
        end
        owned_objects = on_self ? owned_parts(object_type, object, pre) : parts
        changes.each do |family, changed|
          found = @values.family(family)
          changed_type = found ? found.type : unknown_type
          current =
            if owned_objects.include?(changed)
              current.update_owned(family, changed, changed_type, @verifier.kept(object, inside, false, current))
            else
              current.update(family, changed, changed_type)
            end
        end
        wholes.each do |changed|
          # An object of the representation, or new, does not own `self`, and one of an object that is shared can
          apart = sole_owned?(changed.type) && (inside || !parts.include?(changed.term))
          current = current.forget_families(owned_families(changed.type), @verifier.kept(changed.term, apart, holds_owned?(changed.type), current))
        end
        unless reads
          current = forget_handed(parameters, current)
        end
        # A method with `modifies self` can change all that its receiver owns, and no object that the receiver does not
        # own. A method of a class itself changes no object of the class.
        if !method.singleton && !other_class && changes_whole?(method)
          current = current.forget_families(represented(object_type.name), @verifier.kept(object, inside, false, current))
        end
        if frame && on_self && !inherited && (!changes.empty? || !reads)
          # The method keeps the invariants, which hold before it: also one that changes only what `self` owns, which
          # is not known after it
          current = assume_invariants(frame, current)
        end
        # The receiver can be `self` where it is not an object that `self` owns, and its method then leaves `self` with its
        # invariants
        apart = on_self || represents || method.singleton || members(receiver_type).none? { |member| !context.class_name.nil? && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && related_classes(member.name).include?(context.class_name) }
        if before_change && !apart
          current = disturbed(current, context)
        end
        if ran && !before_change
          current = restored(current, context)
        end
        # A method raises by `raises … when` with its condition, before it changes anything: the state where the
        # exception leaves is the state before the call, a call without the condition does not raise, and one that
        # returns did not have it
        # A `break` in the block leaves the method where it calls the block: the method has not returned, so what it
        # says of the state where it returns is not known, as after a method that is not the one that the call runs.
        # `broken` says so, and of a method of `extern` whose block changes what its contract can read too.
        returns = known && !broken
        if returns
          # The method keeps the constraints of its class, where it returns and where it raises
          current = assume_constraints(method, object, object_type, pre, current)
        end
        current = call_exits(method, bound, parameters, pre, current, location, context, returns, ran)
        unless returns
          known_leaving = known && !extern_method?(method) && exact?(method)
          return typed.with(locals: known_leaving ? broken_state(method, bound, parameters, pre, current, typed.type) : current)
        end
        read = arguments.empty? ? @verifier.accessor(object_type, method.name) : nil
        if read
          return typed.with(locals: current, value: read.read(current, object))
        end
        unless postconditions?(method, typed.type)
          return typed.with(locals: current)
        end
        returned = @verifier.fresh(method.name.to_s, typed.type)
        current = created_state(method, returned, typed.type, pre, current)
        postcondition_terms(method, bound, object_type, parameters, pre, current, returned, typed.type, block, reads, context).each do |term|
          current = current.assume(term)
        end
        typed.with(locals: current, value: returned)
      end

      # The postconditions of the method, with what its formula says of its result
      private def postconditions(method, result_type)
        node = method.node
        written = node ? node.contract.filter_map { |clause| clause.is_a?(::Parfe::AST::EnsuresNode) && clause.variables.empty? ? clause.formula : nil }.freeze : ([].freeze)
        # The result of a method with a formula is what its formula is
        defined = node ? @verifier.result_formula(node, @subtyping.bounded(result_type)) : nil
        defined ? ((([defined].freeze) + written).freeze).freeze : (written).freeze
      end

      # Whether a call of the method knows something by its postconditions
      private def postconditions?(method, result_type)
        node = method.node
        !method.type_context.nil? && (!postconditions(method, result_type).empty? || (!node.nil? && node.contract.any? { |clause| clause.is_a?(::Parfe::AST::EnsuresNode) }))
      end

      # What the postconditions of the method say of a call whose value is `returned`: of the state where the method
      # begins, `pre`, and of the state after it, `post`
      private def postcondition_terms(
        method, bound, object_type, parameters, pre, post,
        returned, result_type, block, reads, context
      ); parameters.freeze

        terms = ::Array.new()
        type_context = method.type_context
        unless type_context
          return terms
        end
        scope = ::Parfe::TypeChecker::SpecScope.new(
          variables: parameters, receiver: bound, state: pre, post: post, result: ::Parfe::TypeChecker::Bound.new(term: returned, type: @subtyping.bounded(result_type)),
          type_context: type_context,
          narrowed: {}.freeze,
          blocks: block_functions(method, block, reads, pre, context)
        )
        # The type arguments of the receiver, for the type parameters of the class of the method
        owner = @subtyping.ancestors(object_type).find { |ancestor| ancestor.name == method.owner }
        owner_definition = @definitions.class_definition(method.owner)
        arguments_of = owner && owner_definition ? @subtyping.mapping(owner_definition.type_parameters, owner.arguments) : ({}.freeze)
        postconditions(method, result_type).each do |postcondition|
          compared = @verifier.block_compared.size
          hashed = @verifier.hash_keys.size
          valued = @verifier.hash_values.size
          term = translate_given(postcondition, scope)
          # The formula of a block says what the block gives where `=` is `==` of what it compares, and a contract of
          # `extern` says what the entries of a `Hash` are where its keys are compared by identity, and what its keys
          # are where its values are not nil
          keyed = !extern_method?(method) ||
            (@verifier.hash_keys.drop(hashed).all? { |key| hashed_by_identity?(::Parfe::TypeChecker::Types.substitute(key, arguments_of)) } &&
              @verifier.hash_values.drop(valued).all? { |item| !can_be_nil?(::Parfe::TypeChecker::Types.substitute(item, arguments_of)) })
          if term && keyed && @verifier.block_compared.drop(compared).none? { |left, right| run_equality(left, right) }
            terms << term
          end
        end
        # A postcondition with `∀` is known of the values that the call has
        node = method.node
        if node && !extern_method?(method)
          node.contract.each do |clause|
            if clause.is_a?(::Parfe::AST::EnsuresNode) && !clause.variables.empty?
              universal_scopes(clause, scope, pre).each do |inner|
                term = translate_given(clause.formula, inner)
                if term
                  terms << term
                end
              end
            end
          end
        end
        terms
      end

      # The state after a call that a `break` in its block can leave, of a method that says what holds there, as
      # `blk leaves ensures φ`: the method has returned, with its postconditions, or its block has left it, with φ
      private def broken_state(method, receiver, parameters, pre, current, result_type); parameters.freeze

        node = method.node
        type_context = method.type_context
        unless node && type_context && !leaves_clauses(node).empty?
          return current
        end
        returned = ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh(method.name.to_s, result_type), type: @subtyping.bounded(result_type))
        left_scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: receiver, state: pre, post: current, result: nil, type_context: type_context, narrowed: {}.freeze)
        left = ::Array.new()
        after = ::Array.new()
        node.contract.each do |clause|
          case clause
          when ::Parfe::AST::EnsuresNode
            after.concat(known_postcondition(clause, left_scope.with(result: returned), pre))
          when ::Parfe::AST::LeavesNode
            term = translate(clause.formula, left_scope, ::Parfe::Shared::Table.new(), false)
            if term
              left << term
            end
          end
        end
        current.assume(::Parfe::TypeChecker::SMT.disjunction([::Parfe::TypeChecker::SMT.conjunction(left), ::Parfe::TypeChecker::SMT.conjunction(after)].freeze))
      end

      # The result of a method that returns `fresh T` is an object that the method created, which was not there before
      # the call: what the postconditions read of it without `′` is its state where the method returned, as the proof
      # of the method reads it. So the fields that the call changed have for it, in the state before the call, the
      # values that they have after it.
      private def created_state(method, returned, returned_type, pre, current)
        declared = method.overloads.fetch(0).return_type
        unless declared.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && declared.ownership == :fresh
          return current
        end
        after = current
        members(returned_type).each do |member|
          state_families(member).each do |family|
            after = after.assume(::Parfe::TypeChecker::SMT.equality(current.read(family, returned), pre.read(family, returned)))
          end
        end
        after
      end

      # The fields of the objects of the type that change: the state of an object of a class of `extern` that has one,
      # and the `var` instance variables of a class of the program
      private def state_families(subject)
        unless subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return ([].freeze).freeze
        end
        if @verifier.observed?(subject.name)
          return [@verifier.state_family(subject.name)].freeze
        end
        definition = @definitions.class_definition(subject.name)
        fields = definition ? instance_fields(definition) : ([].freeze)
        (fields.select { |field| field.variable.kind == :var }.map { |field| field.family }.freeze).freeze
      end

      # A method of `extern` that the body of a method calls is one that its proof trusts. The code at the top of a file
      # has no specification, and what it calls is not for a proof of one.
      private def trust(method, context)
        node = method.node
        declaration = @definitions.environment.declaration(method.owner)
        if node && context.frame && declaration && declaration.extern
          @trusted[::Parfe::AST.key(node)] = method
        end
      end

      # The block of a call for the postconditions of a method of `extern`, which call it by the name of the parameter,
      # `blk(x)`. A block of one expression that a formula says too is that formula, in the state of the call, where a
      # method that changes nothing calls it. Another block is not known, so what the postconditions say with
      # it is not either. It is nil for a method that declares no block, or that is not of `extern`.
      private def block_functions(method, block, unchanging, locals, context)
        function = block_declaration(method)
        unless function
          return (nil).freeze
        end
        node = method.node
        parameters = node ? node.parameters : nil
        declared = parameters ? parameters.block : nil
        unless declared
          return (nil).freeze
        end
        names = block && unchanging ? ::Parfe::TypeChecker::BlockFormula.parameters(block) : nil
        read = names ? ::Parfe::TypeChecker::BlockFormula.new(locals.variables.keys + names) : nil
        statements = block ? block.body : nil
        body = read && statements.is_a?(::Parfe::AST::StatementsNode) ? read.term(statements) : nil
        text = read && statements.is_a?(::Parfe::AST::StatementsNode) ? read.text(statements) : nil
        unless names && (body || text) && context
          return { declared.name => ::Parfe::TypeChecker::BlockFunction.new(type: function) }.freeze
        end
        { declared.name => ::Parfe::TypeChecker::BlockFunction.new(type: function, parameters: names, body: body, text: text, scope: state_scope(locals, type_context(context))) }.freeze
      end

      # The type of the block of a method of `extern`, as it is declared, whose contract calls the block, or nil
      private def block_declaration(method)
        declaration = @definitions.environment.declaration(method.owner)
        block = method.overloads.fetch(0).block
        function = block ? block.function : nil
        declaration && declaration.extern && function.is_a?(::Parfe::TypeChecker::Types::Function) ? function : nil
      end

      # The exceptions of the method leave the method that calls it, where they are not rescued: one of
      # `raises … when` with the state before the call and its condition, and another with the state after it. The
      # state after a call that returns is `current` without the conditions. A `rescue` clause starts with the state
      # where the exception leaves the method that the call runs, which is `method` when no class overrides it.
      private def call_exits(method, receiver, parameters, pre, current, location, context, known, ran = false); parameters.freeze

        conditional = known ? raise_conditions(method, receiver, parameters, pre).freeze : ([].freeze)
        exact = known && exact?(method)
        after = current
        conditional.each do |exception, condition|
          if @verifier.prove(pre.facts, ::Parfe::TypeChecker::SMT.negation(condition)).status == :unsat
            recorded = recorded_exception(exception, location, context)
            if recorded
              context.raised.delete_at(recorded)
            end
          else
            raised = pre.assume(condition)
            raising = ran ? restored(raised, context) : raised
            exceptional_exit(exception, raising, location, context)
            raise_state(exception, raising, location, context)
          end
          after = after.assume(::Parfe::TypeChecker::SMT.negation(condition))
        end
        method.overloads.fetch(0).raises.each do |exception|
          if exception.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && checked?(exception) && conditional.none? { |raised, _| raised == exception }
            raising = exact ? raise_postconditions(method, receiver, parameters, pre, current, exception) : current
            exceptional_exit(exception, raising, location, context)
            if exact
              raise_state(exception, raising, location, context)
            end
          end
        end
        after
      end

      # The exception of the call at the location is raised with the state
      private def raise_state(exception, locals, location, context)
        recorded = recorded_exception(exception, location, context)
        if recorded
          context.raised.replace(recorded, context.raised.fetch(recorded).with(locals: locals))
        end
      end

      # The index of the exception that the call at the location has recorded last, without its state yet: two calls
      # have the same location in `a.b += 1`, which reads and writes
      private def recorded_exception(exception, location, context)
        context.raised.to_a.rindex { |raised| raised.location.equal?(location) && raised.type == exception && raised.locals.nil? }
      end

      # The state after a call that raises the exception, with what `raises … ensures` of the method says of it
      private def raise_postconditions(method, receiver, parameters, pre, current, exception); parameters.freeze

        node = method.node
        type_context = method.type_context
        unless node && type_context
          return current
        end
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: receiver, state: pre, post: current, result: nil, type_context: type_context, narrowed: {}.freeze)
        raising = current
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::RaisesNode)
            formula = clause.formula
            if formula && clause.types.any? { |declared| subtype?(exception, @definitions.resolve(declared, type_context)) }
              term = translate(formula, scope, ::Parfe::Shared::Table.new(), false)
              if term
                raising = raising.assume(term)
              end
            end
          end
        end
        raising
      end

      # Whether the method is the one that a call of it runs: one of the program or of `extern` that no class overrides
      private def exact?(method)
        node = method.node
        !node.nil? && !method.type_context.nil? && node.modifier != :overridable && node.modifier != :abstract && node.modifier != :override
      end

      # The checked exceptions that the method raises by `raises … when` only, each with its condition at the call
      private def raise_conditions(method, receiver, parameters, locals); parameters.freeze

        node = method.node
        type_context = method.type_context
        unless node && type_context
          return ::Array.new()
        end
        # The method that a call runs is the one that it finds when no class overrides it
        if node.modifier == :overridable || node.modifier == :abstract || node.modifier == :override
          return ::Array.new()
        end
        clauses = node.contract.filter_map { |clause| clause.is_a?(::Parfe::AST::RaisesNode) ? clause : nil }.freeze
        # An exception of a `raises` without a condition can be raised anywhere
        always = clauses.reject { |clause| clause.condition }.flat_map { |clause| clause.types.map { |declared| @definitions.resolve(declared, type_context) } }.freeze
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: receiver, state: locals, post: nil, result: nil, type_context: type_context, narrowed: {}.freeze)
        conditions = ::Array.new()
        clauses.each do |clause|
          condition = clause.condition
          term = condition ? translate(condition, scope, ::Parfe::Shared::Table.new(), false) : nil
          if term
            clause.types.each do |declared|
              exception = @definitions.resolve(declared, type_context)
              if exception.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && checked?(exception) && always.none? { |other| subtype?(exception, other) || subtype?(other, exception) }
                conditions << [exception, term].freeze
              end
            end
          end
        end
        conditions.dup
      end

      # A view is only read, and a frozen object and a tuple or a record, which the Ruby freezes, do not change, so a method
      # whose `modifies` has something of its receiver is not called on one. A lambda and an escaping block run later,
      # where no `modifies` says what they change: they change only the objects that they create. `changes` and `wholes`
      # are what the `modifies` of the called method says that it changes, and `parts` what its receiver, `object`, owns.
      private def check_changing_call(method, receiver_type, object, parts, changes, wholes, locals, location, context)
        read_only = members(receiver_type).find do |member|
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance
            (member.ownership == :view || member.ownership == :frozen) && !@subtyping.immutable?(member.name)
          when ::Parfe::TypeChecker::Types::Tuple, ::Parfe::TypeChecker::Types::Record
            true
          else
            false
          end
        end
        if read_only && changes_receiver?(method)
          reason = read_only.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && read_only.ownership == :view ? "which is only read".freeze : "which does not change".freeze
          error("`#{method.name}` changes its receiver, and cannot be called on `#{receiver_type}`, #{reason}", location)
          return
        end
        if context.escaping
          changed = changes.map { |_family, term| term } + wholes.map { |whole| whole.term }
          unless changed.all? { |term| locals.created?(term) || (parts.include?(term) && locals.created?(object)) }
            error("#{escaping_place(context)} cannot call `#{method.name}`, which changes an object that was there before", location)
          end
        end
      end

      # Whether the method can change its receiver or what the receiver has: the writer of an attribute, `initialize`, and
      # a method whose `modifies` has more than its parameters
      private def changes_receiver?(method)
        node = method.node
        unless node && method.name != :initialize
          return true
        end
        parameters = named_parameters(method)
        modifies_targets(node).any? do |written|
          target = model_target(written, method.owner, parameters)
          named = target.is_a?(::Parfe::AST::Spec::InstanceVariable) ? target.receiver : target
          !(named.is_a?(::Parfe::AST::Spec::Variable) && parameters.key?(named.name))
        end
      end

      # The fields of the objects that the objects of the class own, which change when the object changes
      private def represented(path, depth = ::Parfe::TypeChecker::Checker::DEPTH); path.freeze

        known = @represented[path]
        if known
          return (known).freeze
        end
        if depth <= 0
          return ([].freeze).freeze
        end
        @represented[path] = [].freeze
        families = ::Array.new()
        field_classes(path).each do |related|
          definition = @definitions.class_definition(related)
          if definition
            definition.instance_variables.each do |name, variable|
              owned_classes(variable.type).each do |owned_path|
                # The object can be of a class that inherits the class of the type
                families.concat(object_families(owned_path))
                families.concat(represented(owned_path, depth - 1))
              end
            end
          end
        end
        result_families = families.uniq.freeze
        @represented[path] = result_families
        (result_families).freeze
      end

      # Whether a call of the method can change all that its receiver owns: `modifies self` says it, and `initialize`,
      # which `super` calls, makes what the object owns
      private def changes_whole?(method)
        modifies_self?(method) || (method.name == :initialize && !method.singleton)
      end

      # The fields of the objects that an object of the type owns, of a class, a module, or an interface, and of those
      # that a collection has, as the counters of `own Array⟨own Counter⟩`
      private def owned_families(subject)
        families = ::Array.new()
        members(subject).each do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || member.is_a?(::Parfe::TypeChecker::Types::Interface)
            families.concat(represented(member.name))
          end
        end
        contained_classes(subject).each do |path|
          families.concat(object_families(path))
          families.concat(represented(path))
        end
        families.uniq
      end

      # Whether an object of the type has objects of the representation as its elements, by its type arguments: one that
      # a local variable of `own T` has can be one of them
      private def holds_owned?(subject)
        !contained_classes(subject).empty?
      end

      # The classes that the type arguments of the type have `own` or `unique` of
      private def contained_classes(subject)
        members(subject).flat_map do |member|
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Interface
            member.arguments.flat_map { |argument| owned_classes(argument) }
          else
            owned_classes(member)
          end
        end
      end

      # Whether each object of the type is of the representation or one that nothing else changes
      private def sole_owned?(subject)
        classes = members(subject).select { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || member.is_a?(::Parfe::TypeChecker::Types::Interface) }
        !classes.empty? && classes.all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (member.ownership == :own || sole?(member.ownership)) }
      end

      # The class with its ancestors and the classes that inherit it, and an interface with the classes that implement
      # it and those that inherit them: an object of the type is of one of them
      private def related_classes(path); path.freeze
        known = @related[path]
        if known
          return (known).freeze
        end
        related = @subtyping.ancestors(::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [].freeze)).map { |ancestor| ancestor.name }
        @definitions.class_definitions.freeze.each do |definition|
          if !related.include?(definition.name) && @subtyping.ancestors(definition.self_type).any? { |ancestor| ancestor.name == path || implements?(ancestor.name, path) }
            related << definition.name
          end
        end
        classes = related.freeze
        @related[path] = classes
        (classes).freeze
      end

      # Whether the class says `implements` of the interface
      private def implements?(path, interface_name)
        definition = @definitions.class_definition(path)
        definition ? definition.implements.any? { |implemented| implemented.is_a?(::Parfe::TypeChecker::Types::Interface) && implemented.name == interface_name } : false
      end

      # The classes whose instance variables an object of the class, the module, or the interface can have: those of
      # `related_classes`, with the superclasses of each, which a class that mixes a module or implements an interface
      # has too
      private def field_classes(path); path.freeze
        known = @field_classes[path]
        if known
          return (known).freeze
        end
        classes = ::Array.new()
        related_classes(path).each do |related|
          current = (related).freeze
          steps = ::Parfe::TypeChecker::Checker::DEPTH
          while steps > 0 && current && !classes.include?(current)

            steps -= 1
            classes << current
            definition = @definitions.class_definition(current)
            superclass = definition ? definition.superclass : nil
            current = superclass.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? superclass.name : nil
          end
        end
        found = classes.freeze
        @field_classes[path] = found
        (found).freeze
      end

      # The fields that change of an object of the class, the module, or the interface: its state, of a class of
      # `extern` that has one, and the `var` instance variables that it can have
      private def object_families(path)
        families = ::Array.new()
        field_classes(path.dup.freeze).each do |related|
          if @verifier.observed?(related)
            families << @verifier.state_family(related)
          end
          definition = @definitions.class_definition(related)
          if definition
            definition.instance_variables.each do |name, variable|
              family = variable.kind == :var ? @verifier.instance_family(related, name) : nil
              if family
                families << family
              end
            end
          end
        end
        families.uniq
      end

      # Whether a value of the type can be an object of the representation: of `own T` or `unique T`, and not of a
      # `data`, whose objects have no owners
      private def owned?(subject)
        members(subject).any? do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (member.ownership == :own || member.ownership == :unique) && !@subtyping.immutable?(member.name)
        end
      end

      # Whether a parameter of the type can take an object that nothing else changes: one of `fresh T`, `unique T`, or
      # `own T`, or of a type parameter, which can be one of them
      private def takes?(subject)
        spelled(subject).any? do |member|
          member.is_a?(::Parfe::TypeChecker::Types::Variable) || (member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && [:fresh, :unique, :own].freeze.include?(member.ownership))
        end
      end

      # The classes that the type has `own` or `unique` of
      private def owned_classes(subject)
        (spelled(subject).flat_map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (member.ownership == :own || member.ownership == :unique) ? [member.name].freeze : ([].freeze)
        end).freeze
      end

      # The types that the type is written with, those of the type arguments, the tuples, the records, and the type
      # aliases, whose names can hide `own`, but not those of the functions, which keep no object
      private def spelled(subject, expanded = [].freeze, depth = ::Parfe::TypeChecker::Checker::DEPTH); expanded.freeze

        if depth <= 0
          return [subject].freeze
        end
        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Interface
          found = ::Array.new()
          found << subject
          subject.arguments.each { |argument| found.concat(spelled(argument, expanded, depth - 1)) }
          (found).freeze
        when ::Parfe::TypeChecker::Types::Alias
          if expanded.include?(subject)
            [].freeze
          else
            (spelled(@definitions.expand(subject), [*expanded, subject].freeze, depth - 1)).freeze
          end
        when ::Parfe::TypeChecker::Types::Union
          (subject.types.flat_map { |member| spelled(member, expanded, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Tuple
          (subject.types.flat_map { |member| spelled(member, expanded, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Record
          (subject.fields.flat_map { |field| spelled(field.type, expanded, depth - 1) }).freeze
        when ::Parfe::TypeChecker::Types::Refinement
          (spelled(subject.base, expanded, depth - 1)).freeze
        else
          [subject].freeze
        end
      end

      # --- Untracked instance variables
      #
      # `untracked var @total :: Integer?` is an instance variable that any method of the class changes without saying it
      # in `modifies`, as a kept value or a table. So no contract reads it, its object of the representation is not given
      # to another object, which could keep what it knows of it over a call that changes nothing else, and it is not known
      # after a call that can run a method of `self`: the invariants of the class are proved before the call, and are what
      # is known of it after the call.

      # The `untracked` instance variables that an object of the class can have, those of the classes that inherit it too
      private def untracked_fields(path); path.freeze
        known = @untracked[path]
        if known
          return (known).freeze
        end
        found = ::Array.new()
        field_classes(path).each do |related|
          definition = @definitions.class_definition(related)
          if definition
            definition.instance_variables.each do |name, variable|
              family = variable.untracked ? @verifier.instance_family(related, name) : nil
              if family
                found << ::Parfe::TypeChecker::InstanceField.new(name: name, variable: variable, family: family)
              end
            end
          end
        end
        fields = found.dup.freeze
        @untracked[path] = fields
        (fields).freeze
      end

      # Whether `self` can have `untracked` instance variables where the code is
      private def untracked?(context)
        class_name = context.class_name
        frame = context.frame
        if class_name.nil? || (frame && frame.method.singleton)
          return false
        end
        !untracked_fields(class_name).empty?
      end

      # The fields of the `untracked` instance variables of the object, and of their objects of the representation
      private def untracked_state(path, receiver, locals); path.freeze; receiver.freeze
        object = ::Parfe::TypeChecker::SMT.named(receiver)
        pairs = ::Array.new()
        untracked_fields(path).each do |field|
          pairs << [field.family, object].freeze
          if owned?(field.variable.type)
            pairs.concat(object_changes(field.variable.type, locals.read(field.family, object)))
          end
        end
        pairs
      end

      # The state after code that can run a method of `self`: the `untracked` instance variables have unknown values, and
      # so have their objects of the representation
      private def disturbed(locals, context)

        class_name = context.class_name
        receiver = locals.receiver
        unless class_name && receiver && untracked?(context)
          return locals
        end
        object = ::Parfe::TypeChecker::SMT.named(receiver)
        untracked_fields(class_name).reduce(locals) do |current, field|
          ty = field.variable.type
          changed = current
          if owned?(ty)
            held = changed.read(field.family, object)
            object_changes(ty, held).each do |family, part|
              found = @values.family(family)
              changed = changed.update(family, part, found ? found.type : unknown_type)
            end
            changed = changed.forget_families(owned_families(ty), @verifier.kept(held, true, holds_owned?(ty), changed))
          end
          field.variable.kind == :var ? changed.update(field.family, object, ty) : changed
        end
      end

      # The state after code that can run a method of `self`, where the invariants of the class hold
      private def restored(locals, context, unsettled = [].freeze); unsettled.freeze

        current = disturbed(locals, context)
        frame = context.frame
        frame ? assume_invariants(frame, current, unsettled) : current
      end

      # Whether a call since `count` has run a method of the program, which can change the `untracked` instance variables
      # of `self`
      private def called_back?(count, context)
        frame = context.frame
        @called_back.value != count && untracked?(context) && (frame.nil? || open_self?(frame, context))
      end

      # Whether the code, which runs any number of times or stops midway, can run a method of `self` that changes the
      # `untracked` instance variables
      private def disturbs?(node, context)
        frame = context.frame
        untracked?(context) && (frame.nil? || open_self?(frame, context)) && runs_program?(node, context)
      end

      # Whether the code can run a method of the program, by the names of the methods that it calls
      private def runs_program?(value, context, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode, ::Parfe::AST::AssertNode, ::Parfe::Location
          return false
        when ::Parfe::AST::CheckNode
          return calls_formula?(value.formula, ::Parfe::TypeChecker::Checker::DEPTH)
        when ::Parfe::AST::YieldNode, ::Parfe::AST::SuperNode
          return true
        when ::Parfe::AST::NewNode
          type_node = value.type
          created = type_node.is_a?(::Parfe::AST::Types::Self) ? context.self_type : @definitions.resolve(type_node, type_context(context))
          class_name = created.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || created.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? created.name : nil
          definition = class_name ? @definitions.class_definition(class_name) : nil
          found = definition ? lookup(definition.self_type, :initialize) : nil
          if found && !extern_method?(found.method)
            return true
          end
        when ::Parfe::AST::CallNode, ::Parfe::AST::CallTargetNode
          if running_name?(value.name) || running_name?(:"#{value.name}=")
            return true
          end
        when ::Parfe::AST::IndexTargetNode
          if running_name?(:[]) || running_name?(:[]=)
            return true
          end
        when ::Parfe::AST::BlockArgumentNode
          given = value.expression
          if !given.is_a?(::Parfe::AST::SymbolNode) || running_name?(given.value)
            return true
          end
        when ::Parfe::AST::EmbeddedStatementsNode
          if running_name?(:to_s)
            return true
          end
        when ::Parfe::AST::CaseNode
          if running_name?(:===) || running_name?(:==)
            return true
          end
        when ::Parfe::AST::HashNode, ::Parfe::AST::SetNode
          if running_name?(:hash) || running_name?(:eql?)
            return true
          end
        when ::Parfe::AST::RangeNode
          if running_name?(:<=>)
            return true
          end
        end
        case value
        when ::Array
          value.any? { |element| runs_program?(element, context, depth - 1) }
        when ::Data
          value.to_h.values.any? { |field| runs_program?(field, context, depth - 1) }
        else
          false
        end
      end

      # Whether the formula of `check!` calls a method with a formula, which the Ruby runs
      private def calls_formula?(value, depth)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::Spec::Call
          running_name?(value.name) || value.to_h.values.any? { |field| calls_formula?(field, depth - 1) }
        when ::Array
          value.any? { |element| calls_formula?(element, depth - 1) }
        when ::Parfe::Location
          false
        when ::Data
          value.to_h.values.any? { |field| calls_formula?(field, depth - 1) }
        else
          false
        end
      end

      # Whether a call of the name can run a method of the program: a method of a class of the program has the name, or
      # one of `extern` that calls the methods of such a name of what it is given, as `calls` says. A call of a lambda
      # runs any.
      private def running_name?(name, depth = 4)

        if name == :call || depth <= 0
          return true
        end
        known = @running[name]
        unless known.nil?
          return known
        end
        named = name == :!= ? ([:!=, :==].freeze) : ([name].freeze)
        running = @definitions.class_definitions.any? do |definition|
          named.any? do |called|
            runs_program_method?(definition.methods[called], name, depth) || runs_program_method?(definition.singleton_methods[called], name, depth)
          end
        end
        @running[name] = running
        running
      end

      # Whether a call of the method, which `name` names, runs a method of the program
      private def runs_program_method?(method, name, depth)

        if method.nil?
          return false
        end
        if depth <= 0
          return true
        end
        if extern_method?(method)
          return called_names(method).any? { |called| called != name && running_name?(called, depth - 1) }
        end
        !method.node.nil?
      end

      # The names of the methods that the method of `extern` calls of what it is given
      private def called_names(method)
        names = ::Array.new()
        (method.overload_nodes || [method.node].freeze).each do |node|
          contract = node ? node.contract : ([].freeze)
          contract.each do |clause|
            if clause.is_a?(::Parfe::AST::CallsNode)
              names.concat(clause.names)
            end
          end
        end
        names.uniq
      end

      # An `untracked` instance variable changes, itself or by its object, which is of `own T` then. The objects that the
      # object owns are not given by it either, as `check_enclosed` says in the methods of its class.
      private def check_untracked_variable(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        variable = definition ? definition.instance_variables[node.name] : nil
        unless definition && variable && variable.untracked
          return
        end
        modelled = definition.models.values.find { |declared| declared.variable == node.name }
        if modelled
          error("`#{node.name}` is `untracked`, which no contract reads, and is the model `#{modelled.name}`", node.location)
        end
        if variable.kind == :let && !owned?(variable.type)
          error("`#{node.name}` is `let`, and does not change: write `untracked var`, or `untracked let` of `own T`, whose object changes", node.location)
          return
        end
        if handing?(variable.type) || !contained_classes(variable.type).empty?
          error("`#{node.name}` is `untracked`, and its type has no `unique`, and no `own` in its type arguments: `#{variable.type}`", node.location)
          return
        end
        seen = ::Array.new()
        owned_classes(variable.type).each { |path| check_untracked_class(node, path, seen, ::Parfe::TypeChecker::Checker::DEPTH) }
      end

      # The object of an `untracked` instance variable gives no object that it owns, and not itself: the methods of its
      # class give `self` to no other object, and its instance variables of `unique T`, and those with `own` in their
      # type arguments, whose elements its methods can give, are not supported
      private def check_untracked_class(node, path, seen, depth); path.freeze


        if depth <= 0 || seen.include?(path)
          return
        end
        seen << path
        field_classes(path).each do |related|
          definition = @definitions.class_definition(related)
          declaration = @definitions.environment.declaration(related)
          if definition.nil? || declaration.nil? || declaration.extern
            next
          end
          if @definitions.self_givers.include?(related)
            error("`#{node.name}` is `untracked`, and the methods of `#{related.join("::".freeze)}` give `self`, which another object can keep", node.location)
          end
          definition.instance_variables.each do |name, variable|
            if handing?(variable.type) || !contained_classes(variable.type).empty?
              error("`#{node.name}` is `untracked`, and `#{name}` of `#{related.join("::".freeze)}` has `unique`, or `own` in its type arguments", node.location)
            end
            if owned?(variable.type) && definition.methods.values.any? { |method| method.attribute == name }
              error("`#{node.name}` is `untracked`, and an attribute of `#{related.join("::".freeze)}` gives or takes the object of `#{name}`", node.location)
            end
            owned_classes(variable.type).each { |owned| check_untracked_class(node, owned, seen, depth - 1) }
          end
        end
      end

      # Whether an object of the class is in an `untracked` instance variable, or of the representation of one that is
      private def enclosed?(path); path.freeze
        if @enclosed.empty?
          @enclosed[[].freeze] = true
          @definitions.class_definitions.each do |definition|
            definition.instance_variables.each do |_name, variable|
              if variable.untracked
                owned_classes(variable.type).each { |owned| enclose(owned, ::Parfe::TypeChecker::Checker::DEPTH) }
              end
            end
          end
        end
        @enclosed.key?(path)
      end

      private def enclose(path, depth); path.freeze

        if depth <= 0
          return
        end
        field_classes(path).each do |related|
          unless @enclosed.key?(related)
            @enclosed[related] = true
            definition = @definitions.class_definition(related)
            if definition
              definition.instance_variables.each do |_name, variable|
                owned_classes(variable.type).each { |owned| enclose(owned, depth - 1) }
              end
            end
          end
        end
      end

      # The method changes the instance variables, or the objects in them: `parfe review` lists the changes of those that
      # are `untracked`, but not in `initialize`, whose object is new
      private def record_changes(frame, names, location)
        definition = @definitions.class_definition(frame.method.owner)
        if definition && !frame.initializer
          instance_fields(definition).each do |field|
            if field.variable.untracked && names.include?(field.name)
              @untracked_changes << ::Parfe::Review::Change.new(field: field.family, location: location)
            end
          end
        end
      end

      # A value that goes to a place other than the receiver of a call is not the object of an `untracked` instance
      # variable of `own T`, or one of the representation of such an object: what another object, or a view, knows of
      # it would not be forgotten where a method that says nothing in `modifies` changes it
      private def check_enclosed(node, subject, locals, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        unless class_name && definition && owned?(subject)
          return
        end
        inside = enclosed?(class_name)
        fields = instance_fields(definition).select { |field| owned?(field.variable.type) && (inside || field.variable.untracked) }
        if fields.empty?
          return
        end
        paths = member_classes(subject)
        frame = context.frame
        holders = frame ? holder_of(frame, locals, node, paths) : (node.is_a?(::Parfe::AST::InstanceVariableReadNode) ? [node.name].freeze : nil)
        given = fields.find do |field|
          holders ? holders.include?(field.name) : owned_classes(field.variable.type).any? { |path| paths.include?(path) }
        end
        if given && given.variable.untracked
          error("`#{given.name}` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given", node.location)
        elsif given
          error("`#{given.name}` is not given, not even as a `view`: an object of `#{class_name.join("::".freeze)}` is in an `untracked` instance variable, and changes where no `modifies` says it", node.location)
        end
      end

      # The object of an `untracked` instance variable of `own T`, and one of the representation of such an object, is one
      # that nothing has read before: it is made where it is assigned. A new object in a variable, or one that a method of
      # the program gives, can be known by another object as a `view`, which it is given before it is stored.
      private def check_written_object(variable, value, context)
        class_name = context.class_name
        unless class_name && owned?(variable.type) && (variable.untracked || enclosed?(class_name))
          return
        end
        written = value.is_a?(::Parfe::AST::NilNode) || value.is_a?(::Parfe::AST::NewNode) || (value.is_a?(::Parfe::AST::CallNode) && !defined_name?(value.name))
        unless written
          place = variable.untracked ? "is `untracked`".freeze : "is of an object in an `untracked` instance variable".freeze
          error("`#{variable.name}` #{place}, and takes only an object that is made here, as by `new` or `.dup`: another object can have a `view` of this one", value.location)
        end
      end

      # Whether a method of the program has the name, or the name calls a function
      private def defined_name?(name)
        name == :call || @definitions.class_definitions.any? { |definition| defined_method?(definition.methods[name]) || defined_method?(definition.singleton_methods[name]) }
      end

      private def defined_method?(method)
        method ? !method.node.nil? && !extern_method?(method) : false
      end

      # The `untracked` instance variables of the objects of the class that the syntax of a contract reads
      private def untracked_reads(value, definition, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return ::Array.new()
        end
        case value
        when ::Parfe::AST::Spec::InstanceVariable
          variable = inherited_instance_variable(definition, value.name)
          found = ::Array.new()
          if variable && variable.untracked && value.receiver.nil?
            found << value
          end
          found
        when ::Array
          value.flat_map { |element| untracked_reads(element, definition, depth - 1) }
        when ::Parfe::Location
          ::Array.new()
        when ::Data
          value.to_h.values.flat_map { |field| untracked_reads(field, definition, depth - 1) }
        else
          ::Array.new()
        end
      end

      private def check_untracked_reads(value, place, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        if definition
          untracked_reads(value, definition).each { |variable| report_untracked(variable, place) }
        end
      end

      private def report_untracked(variable, place)
        error("`#{variable.name}` is `untracked`, which #{place} does not read: its value can change where no `modifies` says it", variable.location)
      end

      # The contract of the method reads no `untracked` instance variable: its callers would not know when it changes
      private def check_untracked_contract(frame)
        definition = @definitions.class_definition(frame.method.owner)
        unless definition
          return
        end
        untracked_reads(frame.node.formula, definition).each { |variable| report_untracked(variable, "a formula".freeze) }
        frame.node.contract.each do |clause|
          # `modifies` has its own error
          unless clause.is_a?(::Parfe::AST::ModifiesNode)
            untracked_reads(clause, definition).each { |variable| report_untracked(variable, "a contract".freeze) }
          end
        end
      end


      # The precondition of the called method holds
      private def check_requires(method, receiver, parameters, locals, location); parameters.freeze

        node = method.node
        type_context = method.type_context
        unless node && type_context
          return
        end
        scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: receiver, state: locals, post: nil, result: nil, type_context: type_context, narrowed: {}.freeze)
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::RequiresNode)
            prove_formula(locals, clause.formula, scope, "the precondition `#{text_of(clause.formula)}` of `#{method.name}` does not hold", location, node.body.nil?)
          end
        end
      end

      # --- Termination
      #
      # A method that calls itself, directly or through other methods, through the blocks of its calls, or through the
      # methods that take the place of those it calls, says in `decreases` what each of those calls makes smaller, as a
      # measure does: of `decreases a, b`, a call makes `a` smaller, or keeps it and makes `b` smaller. A term is an
      # integer, which is not negative where the method begins, a set, of which a smaller one is a subset that is not
      # the set, or a value of a `data`, of which a smaller one is the value of a field of it, as `Verifier` says. The
      # terms of the method that is called are read where it begins, with the arguments, and those of the method that
      # calls where it began.

      # `decreases` of the method where it begins
      private def method_decreasing(frame)

        clauses = frame.node.contract.filter_map { |clause| clause.is_a?(::Parfe::AST::DecreasesNode) ? clause : nil }
        if clauses.size > 1
          error("a method has one `decreases`".freeze, clauses.fetch(1).location)
        end
        clause = clauses[0]
        unless clause && !clause.trusted && !diverges?(frame.method)
          return nil
        end
        labels = ::Parfe::Shared::Table.new()
        terms = @verifier.decreases_terms(clause.terms, condition_scope(frame), "a method".freeze, labels)
        terms ? ::Parfe::TypeChecker::Decreasing.new(clause: clause, terms: terms, labels: labels) : nil
      end

      # The first `decreases` of the method
      private def decreases_clause(node)
        unless node
          return nil
        end
        found = node.contract.find { |clause| clause.is_a?(::Parfe::AST::DecreasesNode) }
        found.is_a?(::Parfe::AST::DecreasesNode) ? found : nil
      end

      # Whether the method says `decreases trusted`: that it ends is not proved. Its calls that make it call itself and
      # the loops of its body, without a lambda or an escaping block, which end, are taken to end.
      private def trusted_end?(method)
        ::Parfe::TypeChecker::MethodCalls.trusted_end?(method)
      end

      # Whether the code is of a method that says `decreases trusted`, and not of a lambda or an escaping block in it
      private def trusting?(context)
        frame = context.frame
        frame && context.escaping.nil? ? trusted_end?(frame.method) : false
      end

      # The method whose calls the calls of the code are: the one whose body has it, also in a lambda or an escaping block,
      # and nil of the code outside the methods and in the body of `ractor`, which another Ractor runs
      private def writing_frame(context)
        context.frame || context.writer
      end

      # A call in a method, or in a block, a lambda, or an escaping block there, is of the method: it calls the methods of the program that it
      # can run, and where the two have `decreases`, that the call makes it smaller is proved, which is reported where
      # they call each other. `dispatch` is whether the class of the receiver chooses the method that runs, and `call`
      # is the location of the call, whose text the error says.
      #
      # `running` is the methods that a method of `extern` calls back, as its `calls` says, of the receiver.
      private def check_call_decreases(method, receiver, receiver_type, arguments, values, before, state, dispatch, call, context, running: nil)

        if method
          check_diverging_call(method, call, context)
        end
        if running
          running.each { |callback| check_diverging_call(callback, call, context) }
        end
        frame = writing_frame(context)
        unless frame
          return
        end
        decreasing = frame.decreasing
        candidates = (running ? running.dup : (method ? running_methods(method, receiver_type, dispatch) : ::Array.new())).freeze
        candidates.each do |candidate|
          diagnostics = [].freeze
          clause = decreases_clause(candidate.node)
          # The calls of a method that is written by its formula are those of the formula, which is checked itself
          checked = frame.node.body.is_a?(::Parfe::AST::DefinitionNode) && @verifier.formulas_call_each_other?(frame.method, candidate)
          # A method that says `decreases trusted` is taken to end, and so are the calls of it
          if decreasing && clause && !clause.trusted && clause.terms.size == decreasing.terms.size && candidate.type_context && !checked
            owner = @definitions.class_definition(candidate.owner)
            # A method of a class that inherits the class of the receiver reads its object as one of its own class
            object = owner && !candidate.singleton && !(method && candidate.node.equal?(method.node)) ? receiver.with(type: owner.self_type) : receiver
            parameters = parameter_bounds(candidate, arguments, before, values)
            scope = ::Parfe::TypeChecker::SpecScope.new(variables: parameters, receiver: object, state: state, post: nil, result: nil, type_context: candidate.type_context, narrowed: {}.freeze, called: true)
            # The values shown are of the method that calls
            labels = decreasing.labels
            count = @diagnostics.size
            called = @verifier.decreases_terms(clause.terms, scope, "a method".freeze)
            # The errors of the terms are reported where they are written
            @diagnostics.truncate(count)
            terms = decreasing.clause.terms.map { |term| term.location.text }.join(", ".freeze)
            runs = method && candidate.node.equal?(method.node) ? "".freeze : ", which can run `#{method_label(candidate)}`"
            text = call.text.gsub(/\s+/, " ".freeze).gsub("( ".freeze, "(".freeze).gsub(" )".freeze, ")".freeze)
            message = "`decreases #{terms}` of `#{frame.node.name}` does not decrease at the call `#{text}`#{runs}"
            goal = called ? @verifier.decreasing(called, decreasing.terms) : nil
            if goal
              @verifier.report(@verifier.prove(state.facts, goal, labels), message, call, labels)
            elsif called
              other = clause.terms.map { |term| term.location.text }.join(", ".freeze)
              error("`decreases #{terms}` of `#{frame.node.name}` and `decreases #{other}` of `#{method_label(candidate)}` have terms of different kinds, at the call `#{text}`", call)
            else
              error("#{message}: `decreases` of `#{method_label(candidate)}` is not read there", call)
            end
            diagnostics = @diagnostics.truncate(count).freeze
          end
          @method_calls.add(frame.method, candidate, diagnostics)
        end
      end

      # The methods of the program with bodies that a call of the method can run: the method, and where the class of the
      # receiver chooses, those of its name that the classes that inherit the class of the receiver, mix its module in,
      # or implement its interface run in its place, as an override or a method that redefines it
      private def running_methods(method, receiver_type, dispatch)
        found = ::Array.new()
        node = method.node
        if node && node.body
          found << method
        end
        unless dispatch
          return found
        end
        paths = members(receiver_type).flat_map { |member| receiver_paths(member) }
        if paths.empty?
          paths = [method.owner].freeze
        end
        paths.uniq.each do |path|
          dispatched(method, path).each do |running|
            unless found.any? { |known| known.node.equal?(running.node) }
              found << running
            end
          end
        end
        found.dup
      end

      # The classes of the values of a member of the type of a receiver, which choose the method that runs. nil, a
      # boolean, and a literal are of classes of the core, which no class of the program inherits.
      private def receiver_paths(member)
        case member
        when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Interface, ::Parfe::TypeChecker::Types::ClassSingleton
          [member.name].freeze
        when ::Parfe::TypeChecker::Types::Nil
          [[:NilClass].freeze].freeze
        when ::Parfe::TypeChecker::Types::Bool
          [[:TrueClass].freeze, [:FalseClass].freeze].freeze
        when ::Parfe::TypeChecker::Types::Literal
          [::Parfe::TypeChecker::Types.literal_class(member).name].freeze
        else
          [].freeze
        end
      end

      # The methods of the program with bodies of the name of the method that the class or the module of the path, and
      # the classes that inherit it, mix it in, or implement it, run
      private def dispatched(method, path); path.freeze
        (dispatched_name(method.name, method.singleton, path)).freeze
      end

      private def dispatched_name(name, singleton, path); path.freeze
        key = [name, singleton, path].freeze
        known = @dispatched[key]
        if known
          return (known).freeze
        end
        found = ::Array.new()
        dispatching_classes(singleton, path).each do |definition|
          running = singleton ? singleton_lookup(definition.name, name) : lookup(definition.self_type, name)
          node = running ? running.method.node : nil
          if node && node.body && found.none? { |other| other.node.equal?(node) }
            found << running.method
          end
        end
        methods = found.freeze
        @dispatched[key] = methods
        (methods).freeze
      end

      # The classes whose objects a value of the class, the module, or the interface can be, or of whose singletons
      # with `singleton`: those that inherit it, mix it in, or implement it, and itself
      private def dispatching_classes(singleton, path); path.freeze
        key = [singleton, path].freeze
        memos = @definitions.memos
        known = memos.dispatching[key]
        if known
          return (known).freeze
        end
        found = @definitions.class_definitions.select do |definition|
          if singleton
            definition.name == path || inherits?(definition, path)
          else
            @subtyping.ancestors(definition.self_type).any? { |ancestor| ancestor.name == path || implements?(ancestor.name, path) }
          end
        end
        classes = found.freeze
        memos.dispatching[key] = classes
        (classes).freeze
      end

      # The methods of the program with bodies of the name that a method of `extern` calls of a value of the type: those
      # of the classes of its members and of the classes that inherit them, mix them in, or implement them, and those of
      # every class of a value that can be any object
      private def callback_methods(name, subject, having = nil)
        paths = ::Array.new()
        members(subject).each do |member|
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Interface
            paths << [member.name, false].freeze
          when ::Parfe::TypeChecker::Types::ClassSingleton
            paths << [member.name, true].freeze
          when ::Parfe::TypeChecker::Types::Unknown, ::Parfe::TypeChecker::Types::Variable
            paths << [[:Object].freeze, false].freeze
          end
        end
        found = ::Array.new()
        paths.uniq.each do |path, singleton|
          dispatched_name(name, singleton, path).each do |method|
            if (having.nil? || responding?(method.owner, having)) && found.none? { |known| known.node.equal?(method.node) }
              found << method
            end
          end
        end
        found.dup
      end

      # Whether an object of the class, of the module, or of a class that inherits it or mixes it in has the method:
      # `with to_str` of `calls`
      private def responding?(path, name); path.freeze
        related_classes(path).any? do |related|
          definition = @definitions.class_definition(related)
          if definition
            below = related == path || @subtyping.ancestors(definition.self_type).any? { |ancestor| ancestor.name == path }
            below && !lookup(definition.self_type, name).nil?
          else
            false
          end
        end
      end

      # The calls of the methods of the program that a method of `extern` makes, as its `calls` says, from the state where
      # it begins: of each element of a sequence, of each member of a set, of each value of a map, of the value of
      # another term, and of the values of a type. `==`, `eql?`, `hash`, `inspect`, and `to_s` of a `data` that does not
      # define them call those of its fields, `inspect` for `to_s`, and `inspect` of `Object` calls those of the instance
      # variables of an object of the program.
      #
      # `inferred` has the type arguments of the method that the call takes, as the type of what its block gives.
      private def check_callbacks(method, receiver, arguments, values, before, state, call, context, inferred, depth = 0, argument_types: {}.freeze)


        (data_fields(method.name, receiver) + object_fields(method, receiver)).freeze.each do |name, field|
          callback(name, field, before, state, call, context, depth)
        end
        node = method.node
        clauses = node && extern_method?(method) ? node.contract.filter_map { |clause| clause.is_a?(::Parfe::AST::CallsNode) ? clause : nil }.freeze : ([].freeze)
        type_context = method.type_context
        if clauses.empty? || type_context.nil?
          return
        end
        scope = ::Parfe::TypeChecker::SpecScope.new(
          variables: parameter_bounds(method, arguments, before, values), receiver: receiver, state: state, post: nil, result: nil,
          type_context: type_context, narrowed: {}.freeze, called: true
        )
        clauses.each do |clause|
          clause_type = clause.type
          target = clause.target
          given = clause_type ? callback_type(method, clause_type, receiver.type, inferred) : block_values(method, target)
          if given
            given = ::Parfe::TypeChecker::Types.substitute(given, inferred)
          end
          rest = given ? nil : rest_arguments(method, target, arguments, values, argument_types)
          receivers =
            if given
              [[given, @verifier.fresh("given".freeze, given), nil].freeze].freeze
            elsif rest
              rest
            else
              # The errors of the term are reported where it is written
              count = @diagnostics.size
              found = target ? @verifier.callback_receiver(target, scope) : nil
              @diagnostics.truncate(count)
              found ? [found].freeze : ([].freeze)
            end
          receivers.dup.freeze.each do |subject, term, fact|
            known = fact ? state.assume(fact) : state
            clause.names.each { |name| callback(name, ::Parfe::TypeChecker::Bound.new(term: term, type: subject), before, known, call, context, depth, clause.having) }
          end
        end
      end

      # What a method gives its block, as `blk takes elements, object` says, by the indexes of the parameters of the
      # block: of the state where it begins, which is the state after the arguments, an element of a sequence, a
      # member of a set, a value of a map, or the value of another term. A method of `extern` says what the block
      # keeps, as `blk keeps self`, so that they are of each round, and a method of the program is proved to give them
      # where it calls its block, by `yield`. A method of `extern` that does not say what its block keeps, as
      # `Hash#each`, whose block can change the values of the hash, gives them of a receiver that is frozen only, which
      # does not change.
      private def given_values(method, during, receiver_type, arguments, values, locals)

        node = method.node
        found_clause = node ? node.contract.find { |found| found.is_a?(::Parfe::AST::TakesNode) } : nil
        clause = found_clause.is_a?(::Parfe::AST::TakesNode) ? found_clause : nil
        type_context = method.type_context
        kept_receiver = during.receiver
        declared = method.overloads.fetch(0).block
        declaration = @definitions.environment.declaration(method.owner)
        steady = !(declaration && declaration.extern) || (declared && !declared.kept.empty?) ||
          members(receiver_type).all? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :frozen }
        unless clause && type_context && kept_receiver && declared && steady
          return ::Hash.new()
        end
        first = declared.function.parameters[0]
        member = declared.function.parameters.size == 1 && first.is_a?(::Parfe::TypeChecker::Types::Tuple)
        receiver = ::Parfe::TypeChecker::Bound.new(term: kept_receiver.bound.term, type: receiver_type)
        scope = ::Parfe::TypeChecker::SpecScope.new(
          variables: parameter_bounds(method, arguments, locals, values), receiver: receiver, state: locals, post: nil, result: nil,
          type_context: type_context, narrowed: {}.freeze, called: true
        )
        given = ::Hash.new()
        clause.targets.each_with_index do |target, index|
          if unsaid?(target)
            next
          end
          # The errors of the term are reported where it is written
          count = @diagnostics.size
          found = @verifier.callback_receiver(target, scope)
          @diagnostics.truncate(count)
          if found
            _type, term, fact = found
            # A value that a method of `extern` gives of a map is that of a key, or nil, which is the value of a key
            # that the map does not have, as `Hash#each_value` gives one of a hash with nil values
            unsure = !declaration.nil? && declaration.extern && term.is_a?(::Parfe::TypeChecker::SMT::Apply) && term.function == "select".freeze
            given[index] = ::Parfe::TypeChecker::Given.new(term: term, fact: unsure ? nil : fact, member: member)
          end
        end
        given
      end

      # The methods that a call of `name` of the value can run, which a method of `extern` or the syntax calls: those of
      # the program, and those that a method of `extern` or of a `data` that it runs calls in turn, to a depth
      private def callback(name, bound, before, state, call, context, depth, having = nil)

        running = callback_methods(name, bound.type, having)
        unless running.empty? && depth < 3
          @called_back.count_up
        end
        running.each do |found|
          unless found.unchanging?
            error("the call runs `#{method_label(found)}`, which has `modifies`: what it changes is not known after the call", call)
          end
        end
        unless running.empty?
          check_call_decreases(nil, bound, bound.type, [].freeze, {}.freeze, before, state, false, call, context, running: running)
        end
        unless depth < 3
          return
        end
        members(bound.type).each do |member|
          found = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (having.nil? || !lookup(member, having).nil?) ? lookup(member, name) : nil
          if found && found.method.node && found.method.node.body.nil?
            check_callbacks(found.method, bound.with(type: member), [].freeze, {}.freeze, before, state, call, context, {}.freeze, depth + 1)
          end
        end
      end

      # A call that runs methods of the program, which `callback` has counted since `count`, needs the invariants of the
      # class where it begins, as those methods can read `self`
      private def check_called_back(count, name, locals, location, context)

        frame = context.frame
        if frame && @called_back.value != count && open_self?(frame, context)
          check_invariants(frame, locals, "before calling `#{name}`", location)
        end
      end

      # The methods of a `data` that call those of its fields, by the names of what they call
      DATA_CALLBACKS = ({ "==": :==, "!=": :==, eql?: :eql?, hash: :hash, inspect: :inspect, to_s: :inspect }.freeze).freeze

      # The fields of a value of a `data`, with the methods that the method of the name calls of them, where the `data`
      # does not define it
      private def data_fields(name, receiver)

        called = ::Parfe::TypeChecker::Checker::DATA_CALLBACKS[name]
        unless called
          return ::Array.new()
        end
        found = ::Array.new()
        members(receiver.type).each do |member|
          unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            next
          end
          definition = @definitions.class_definition(member.name)
          defined = definition ? lookup(member, name) : nil
          unless definition && definition.kind == :data && (defined.nil? || defined.method.node.nil? || defined.method.node.body.nil?)
            next
          end
          mapping = @subtyping.mapping(definition.type_parameters, member.arguments)
          definition.fields.each do |field|
            subject = ::Parfe::TypeChecker::Types.substitute(field.type, mapping)
            reader = @verifier.accessor(member, field.name)
            term = reader ? reader.read(::Parfe::TypeChecker::Locals.empty(@values), receiver.term) : @verifier.fresh(field.name.to_s, subject)
            found << [called, ::Parfe::TypeChecker::Bound.new(term: term, type: subject)].freeze
          end
        end
        found.dup
      end

      # The instance variables of an object of the program whose `inspect` is that of `Object`, which calls `inspect` of
      # each: those of the class of the receiver and of the classes that inherit it without an `inspect` of their own, with
      # the type arguments of the receiver, and unknown ones of those classes
      private def object_fields(method, receiver)
        unless method.name == :inspect && method.owner == [:Object].freeze && !method.singleton && receiver
          return ::Array.new()
        end
        found = ::Array.new()
        members(receiver.type).each do |member|
          unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            next
          end
          related_classes(member.name).each do |related|
            definition = @definitions.class_definition(related)
            below = definition && (related == member.name || @subtyping.ancestors(definition.self_type).any? { |ancestor| ancestor.name == member.name })
            instance_type = related == member.name ? member : (definition ? definition.self_type : nil)
            inspected = below && instance_type ? lookup(instance_type, :inspect) : nil
            unless inspected && instance_type && inspected.method.owner == [:Object].freeze
              next
            end
            unknowns = related == member.name || definition.nil? ? ({}.freeze) : @subtyping.mapping(definition.type_parameters, [].freeze)
            @subtyping.ancestors(instance_type).each do |ancestor|
              declared = @definitions.class_definition(ancestor.name)
              mapping = declared ? @subtyping.mapping(declared.type_parameters, ancestor.arguments) : ({}.freeze)
              (declared ? declared.instance_variables.values : ([].freeze)).each do |variable|
                subject = ::Parfe::TypeChecker::Types.substitute(::Parfe::TypeChecker::Types.substitute(variable.type, mapping), unknowns)
                unless found.any? { |_, field| field.type == subject }
                  found << [:inspect, ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh(variable.name.to_s.delete_prefix("@".freeze), subject), type: subject)].freeze
                end
              end
            end
          end
        end
        found.dup
      end

      # The type of the values of `calls m of T`, with the type arguments of the receiver and of the call
      private def callback_type(method, ty, receiver_type, inferred)
        type_context = method.type_context
        subject = ::Parfe::TypeChecker::Types.substitute(type_context ? @definitions.resolve(ty, type_context) : unknown_type, inferred)
        definition = @definitions.class_definition(method.owner)
        unless definition
          return subject
        end
        owner = members(receiver_type).filter_map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @subtyping.ancestors(member).find { |ancestor| ancestor.name == method.owner } : nil
        end.first
        ::Parfe::TypeChecker::Types.substitute(subject, @subtyping.mapping(definition.type_parameters, owner ? owner.arguments : [].freeze))
      end

      # The arguments of a call that the rest parameter of the method takes, where `calls m of objects->elements` names
      # its elements: those after the parameters before it, and those of a splat, which can be of any parameter
      private def rest_arguments(method, target, arguments, values, argument_types)
        node = method.node
        rest = node && node.parameters ? node.parameters.rest : nil
        variable = target.is_a?(::Parfe::AST::Spec::Call) && target.model && target.name == :elements ? target.receiver : nil
        unless rest.is_a?(::Parfe::AST::RestParameterNode) && variable.is_a?(::Parfe::AST::Spec::Variable) && variable.name == rest.name
          return nil
        end
        before = node.parameters.requireds.size + node.parameters.optionals.size
        positional = arguments.reject { |argument| argument.is_a?(::Parfe::AST::KeywordHashNode) || argument.is_a?(::Parfe::AST::BlockArgumentNode) }
        spread = positional.index { |argument| argument.is_a?(::Parfe::AST::SplatNode) }
        found = ::Array.new()
        positional.each_with_index do |_argument, index|
          if index >= before || (spread && index >= spread)
            subject = argument_types[index] || unknown_type
            found << [subject, values[index] || @verifier.fresh("argument".freeze, subject), nil].freeze
          end
        end
        found.dup
      end

      # The type of the values that the block of the method gives, where `calls m of blk` names the block
      private def block_values(method, target)
        node = method.node
        parameter = node && node.parameters ? node.parameters.block : nil
        block = method.overloads.fetch(0).block
        function = block ? block.function : nil
        if parameter && function.is_a?(::Parfe::TypeChecker::Types::Function) && target.is_a?(::Parfe::AST::Spec::Variable) && target.name == parameter.name
          function.return_type
        end
      end

      # `Cart#add`, or `Cart.create` of a method of the class
      private def method_label(method)
        "#{method.owner.join("::".freeze)}#{method.singleton ? ".".freeze : "#".freeze}#{method.name}"
      end

      # Whether the method may not end: `diverges`
      private def diverges?(method)
        ::Parfe::TypeChecker::MethodCalls.diverges?(method)
      end

      # Whether the code may not end: a method that `diverges`, the code at the top of a file or in the body of a class,
      # which runs where the program is loaded, and the body of `ractor`, which no code waits for but by `value`, which
      # `diverges`, and the blocks of the calls there, but not a lambda or an escaping block, which another method calls
      # and takes to end
      private def diverging?(context)
        frame = context.frame
        context.unending || (context.escaping.nil? && (frame.nil? || diverges?(frame.method)))
      end

      # A method that `diverges` has one `diverges`, and no `decreases`, and a method with a formula ends
      private def check_divergence(method)
        node = method.node
        unless node
          return
        end
        clauses = node.contract.select { |clause| clause.is_a?(::Parfe::AST::DivergesNode) }
        if clauses.empty?
          return
        end
        if clauses.size > 1
          error("a method has one `diverges`".freeze, clauses.fetch(1).location)
        end
        decreasing = decreases_clause(node)
        if decreasing
          error("`#{node.name}` `diverges`, and has no `decreases`", decreasing.location)
        end
        if node.formula
          error("`#{node.name}` has a formula, which it returns, so it ends and is not `diverges`", clauses.fetch(0).location)
        end
      end

      # A method of `Range` with a block calls it for each element, which does not end where the range has no end, as
      # `1..` and `1..n` of an `Integer?`, whose type argument has nil. Whether it reports so.
      private def check_endless(member, method, location, context)
        unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.name == [:Range].freeze && extern_method?(method) && !method.overloads.fetch(0).block.nil?
          return false
        end
        argument = member.arguments[0]
        unless argument && subtype?(nil_type, argument) && !diverging?(context)
          return false
        end
        frame = context.frame
        diverges_hint = frame && context.escaping.nil? ? ", or say `diverges` of `#{frame.node.name}`" : "".freeze
        error("`#{method.name}` of a range without an end does not end: give it an end that is not nil#{diverges_hint}", location)
        true
      end

      # A method of `extern` that calls `succ` of the values of a type until it reaches the end, as `each` of a range does,
      # may not end where `succ` is of a class of the program, which is not known to reach it, or of a value that is not
      # known. The classes of the core with `succ`, `Integer`, `String`, and `Symbol`, reach it, and the others raise.
      private def check_succeeding(member, method, location, context)
        node = method.node
        unless node && extern_method?(method) && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && !diverging?(context)
          return
        end
        node.contract.each do |clause|
          clause_type = clause.is_a?(::Parfe::AST::CallsNode) ? clause.type : nil
          unless clause.is_a?(::Parfe::AST::CallsNode) && clause_type && clause.names.include?(:succ)
            next
          end
          subject = callback_type(method, clause_type, member, {}.freeze)
          unknown_function = members(subject).find do |value|
            case value
            when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Literal, ::Parfe::TypeChecker::Types::Bool, ::Parfe::TypeChecker::Types::Bottom
              false
            when ::Parfe::TypeChecker::Types::ClassInstance
              declaration = @definitions.environment.declaration(value.name)
              !(declaration && declaration.extern)
            else
              true
            end
          end
          if unknown_function
            frame = context.frame
            diverges_hint = frame && context.escaping.nil? ? ", or say `diverges` of `#{frame.node.name}`" : "".freeze
            error("`#{method.name}` of `#{member}` calls `succ` of `#{unknown_function}` until it reaches the end, which is not known to come#{diverges_hint}", location)
            return
          end
        end
      end

      # The objects that the block of a call keeps, as the method says: the receiver, and the arguments of the
      # parameters, of the types of the parameters
      private def keeping_targets(name, kept, during, positional, keywords, parameters, values, splat, locals, typing)
        positional_parameters = parameters.requireds + parameters.optionals
        kept.filter_map do |object|
          if object.name == :self
            receiver = during ? during.receiver : nil
            next receiver ? receiver.with(method_name: name) : nil
          end
          argument = nil
          if object.index
            declared = positional_parameters[object.index]
            argument = splat ? nil : positional[object.index]
          else
            declared = parameters.required_keywords[object.name] || parameters.optional_keywords[object.name]
            if keywords
              keywords.elements.each do |element|
                key = element.is_a?(::Parfe::AST::AssocNode) ? element.key : nil
                if key.is_a?(::Parfe::AST::SymbolNode) && key.value == object.name
                  argument = element.value
                end
              end
            end
          end
          ty = declared ? prepared(declared, typing) : unknown_type
          term = argument ? values[object.index || object.name] || simple_value(argument, locals) : nil
          ::Parfe::TypeChecker::Keeping.new(
            bound: ::Parfe::TypeChecker::Bound.new(term: term || @verifier.fresh(object.name.to_s, ty), type: ty),
            label: argument ? "`#{text_of(argument)}`" : "`#{object.name}`", method_name: name
          )
        end
      end

      # The objects that the block keeps, with their states where a round begins, where it changes a field or calls a
      # method that can. The block of the method, which the block can call, keeps what the method says only.
      private def keeping_round(node, fields, families, locals, context, kept)
        unless !kept.empty? && (!fields.empty? || !families.empty? || disturbs?(node.body, context))
          return ::Array.new()
        end
        hint = "".freeze
        frame = context.frame
        parameter = frame && frame.node.parameters ? frame.node.parameters.block : nil
        if frame && parameter && calls_block?(node.body, locals)
          hint = ": it calls the block of `#{frame.method.name}`, which keeps what `#{frame.method.name}` says, as `#{parameter.name} keeps self`".freeze
        end
        kept.map do |keeping|
          pairs = kept_state(keeping.bound, locals).map { |family, object| ([family, object, locals.read(family, object)].freeze) }
          keeping.with(pairs: pairs, hint: hint)
        end
      end

      # The fields and the states of an object that a block keeps: its state, of a class of `extern` that has one, its
      # `var` instance variables, and those of the objects in its instance variables of `own T` and `unique T`, which
      # are of its representation, to a depth that does not depend on the classes, so that a caller keeps what a method
      # of a class that inherits the class of its receiver reads. An enumerator, as that of `each_with_index`, reads an
      # array that is not known, and a frozen object does not change.
      private def kept_state(bound, locals, depth = 2)

        pairs = ::Array.new()
        members(bound.type).each do |member|
          # A frozen object does not change
          named = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? (member.ownership == :frozen ? nil : member) : (member.is_a?(::Parfe::TypeChecker::Types::Interface) ? member : nil)
          unless named
            next
          end
          if [[:Enumerator].freeze, [:IndexedEnumerator].freeze].freeze.include?(named.name)
            array = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [unknown_type].freeze)
            pairs << [@verifier.state_family([:Array].freeze), @verifier.fresh("array".freeze, array)].freeze
            next
          end
          # What the methods change without saying it is not kept, and no contract reads it
          changing = untracked_fields(named.name).map { |field| field.family }
          (object_families(named.name) - changing).each { |family| pairs << [family, bound.term].freeze }
          unless depth > 0
            next
          end
          field_classes(named.name).each do |related|
            definition = @definitions.class_definition(related)
            unless definition
              next
            end
            definition.instance_variables.each do |name, variable|
              family = @verifier.instance_family(related, name)
              if family && owned?(variable.type) && !variable.untracked
                pairs.concat(kept_state(::Parfe::TypeChecker::Bound.new(term: locals.read(family, bound.term), type: variable.type), locals, depth - 1))
              end
            end
          end
        end
        pairs.uniq
      end

      # That a round of the block has not changed the objects that the method of its call says it keeps, where the
      # round ends, at `next`, and, where the method says `blk leaves`, where the block leaves it
      private def check_keeping(locals, kept, place, location); kept.freeze

        kept.each do |keeping|
          if keeping.pairs.empty?
            next
          end
          goal = ::Parfe::TypeChecker::SMT.conjunction(keeping.pairs.map { |family, object, start| ::Parfe::TypeChecker::SMT.equality(locals.read(family, object), start) })
          @verifier.report(
            @verifier.prove(locals.facts, goal),
            "the block of `#{keeping.method_name}` can change #{keeping.label} #{place}, and `#{keeping.method_name}` says that its block keeps it#{keeping.hint}",
            location
          )
        end
      end

      # What the block of the method keeps where it is called, as `blk keeps self` says, with the values in the state:
      # it is the code of the caller, which shows that it does not change them
      private def held_state(locals, context)
        frame = context.frame
        block = frame ? frame.method.overloads.fetch(0).block : nil
        unless block
          return ::Array.new()
        end
        state = ::Array.new()
        block.kept.each do |object|
          bound = held_object(object, frame, context)
          if bound
            kept_state(bound, locals).each { |family, term| state << [family, term, locals.read(family, term)].freeze }
          end
        end
        state.dup
      end

      # Where a round of a block that calls the block of the method begins, what the method keeps is as it was before
      # the call, where the rounds before changed it only by the block of the method, which keeps it
      private def held_rounds(inner, before, node, fields, during, context)

        held = held_state(before, context)
        if held.empty? || !calls_block?(node.body, before)
          return inner
        end
        changed = changed_families(node.body, before, context, false) + fields.filter_map { |field| before.own_family(field) }
        if during
          changed += during.families
        end
        held.reduce(inner) do |current, (family, object, value)|
          changed.include?(family) ? current : current.assume(::Parfe::TypeChecker::SMT.equality(current.read(family, object), value))
        end
      end

      # The object of `self` or of a parameter of the method, as it was where the method began
      private def held_object(object, frame, context)
        entry = frame.entry
        if object.name == :self
          return entry.receiver ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(entry.receiver), type: context.self_type) : nil
        end
        local = entry.variables[object.name]
        local && local.value ? ::Parfe::TypeChecker::Bound.new(term: local.value, type: local.declared || local.current) : nil
      end

      # A block of the method given to a call whose method keeps objects keeps them only where the method says that its
      # block keeps them too
      private def check_kept_given(targets, callee, given, locals, context, location)

        held = held_state(locals, context)
        frame = context.frame
        targets.dup.freeze.each do |target|
          pairs = kept_state(target.bound, locals)
          if pairs.empty?
            next
          end
          goal = ::Parfe::TypeChecker::SMT.conjunction(pairs.map do |family, object|
            matching = held.filter_map { |held_family, held_object, _value| held_family == family ? ::Parfe::TypeChecker::SMT.equality(object, held_object) : nil }
            ::Parfe::TypeChecker::SMT.disjunction(matching)
          end)
          described = frame ? "`#{frame.method.name}` does not say that `#{given}` keeps it" : "nothing says that `#{given}` keeps it"
          @verifier.report(
            @verifier.prove(locals.facts, goal), "`#{given}` is given to `#{callee}`, whose block keeps #{target.label}, and #{described}", location
          )
        end
      end

      # A method that `diverges` is called where the code may not end
      private def check_diverging_call(method, call, context)
        unless diverges?(method) && !diverging?(context)
          return
        end
        frame = context.frame
        text = "`#{method_label(method)}` may not end (`diverges`)"
        if frame && context.escaping.nil?
          error("#{text}, so `#{frame.node.name}`, which calls it, says `diverges` too", call)
        else
          error("#{text}, and a lambda or an escaping block ends", call)
        end
      end

      # The terms of `decreases` of a loop where a round begins, which the round makes smaller. A loop without one may
      # not end, where the code may not.
      private def loop_decreasing(contract, round, location, context)

        clauses = contract.filter_map { |clause| clause.is_a?(::Parfe::AST::DecreasesNode) ? clause : nil }
        if clauses.size > 1
          error("a loop has one `decreases`".freeze, clauses.fetch(1).location)
        end
        clause = clauses[0]
        frame = context.frame
        unless clause
          if frame && trusting?(context)
            # A round is read as a call of the method itself, which its `decreases trusted` takes to end
            @method_calls.add(frame.method, frame.method, [].freeze)
          elsif !diverging?(context)
            if frame && context.escaping.nil?
              error("the loop may not end: write `decreases` with what each round makes smaller, or say `diverges` of `#{frame.node.name}`", location)
            else
              error("the loop may not end: write `decreases` with what each round makes smaller, as a lambda or an escaping block ends".freeze, location)
            end
          end
          return nil
        end
        if clause.trusted
          @trusted_loops << location
          return nil
        end
        terms = @verifier.decreases_terms(clause.terms, state_scope(round, type_context(context)), "a loop".freeze)
        terms ? ::Parfe::TypeChecker::Decreasing.new(clause: clause, terms: terms, labels: ::Parfe::Shared::Table.new()) : nil
      end

      # That the round of a loop has made its terms of `decreases` smaller, where it ends and at `next`
      private def check_loop_decreases(locals, context, place)

        decreasing = context.loop_decreasing
        unless decreasing
          return
        end
        clause = decreasing.clause
        labels = ::Parfe::Shared::Table.new()
        count = @diagnostics.size
        terms = @verifier.decreases_terms(clause.terms, state_scope(locals, type_context(context)), "a loop".freeze, labels)
        # The errors of the terms are reported where the round begins
        @diagnostics.truncate(count)
        goal = terms ? @verifier.decreasing(terms, decreasing.terms) : nil
        if goal
          text = clause.terms.map { |term| term.location.text }.join(", ".freeze)
          @verifier.report(@verifier.prove(locals.facts, goal, labels), "`decreases #{text}` of the loop does not decrease #{place}", clause.location, labels)
        end
      end

      # The methods that call each other have `decreases`, with as many terms, which each call between them makes
      # smaller, and a method that does not call itself has no `decreases`. The calls are those that the checks of the
      # tasks have read, in `outcomes`, in the order of the tasks.
      #
      # A method that says `decreases trusted` is taken to end: the calls through it are not of methods that call each
      # other. It calls itself, or has a loop without `decreases`, whose rounds are read as calls of itself.
      def check_terminations(outcomes)

        outcomes.dup.freeze.each { |outcome| @method_calls.read(outcome.calls) }
        all_grouped, all_alone = @method_calls.groups
        all_alone.each do |method|
          written = decreases_clause(method.node)
          if written && written.trusted && !diverges?(method)
            error(
              "`#{method_label(method)}` does not call itself, and has no loop without `decreases`, so it has no `decreases trusted`",
              written.location
            )
          end
        end
        trusting = all_grouped.flat_map { |group| group.select { |method| trusted_end?(method) } }.freeze
        grouped, alone = @method_calls.groups(trusting)
        grouped.each do |group|
          # A method that does not diverge and calls one that does is an error at the call, so a group with one is
          # left to them
          if group.any? { |method| diverges?(method) }
            next
          end
          clauses = group.map { |method| decreases_clause(method.node) }
          group.each_with_index do |method, index|
            clause = clauses.fetch(index)
            node = method.node
            unless clause
              others = group.reject { |member| member.node.equal?(node) }.map { |member| "`#{method_label(member)}`" }
              through = others.empty? ? "".freeze : " through #{others.join(", ".freeze)}"
              if node
                error("`#{method_label(method)}` calls itself#{through}: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller", node.name_location)
              end
              next
            end
            if clauses.any? { |other| other && other.terms.size != clause.terms.size }
              error("the methods that call each other have as many terms in `decreases`".freeze, clause.location)
            end
          end
          @method_calls.sites(group).each do |site|
            (site.diagnostics || ([].freeze)).each do |diagnostic|
              unless @diagnostics.include?(diagnostic)
                @diagnostics << diagnostic
              end
            end
          end
        end
        alone.each do |method|
          clause = decreases_clause(method.node)
          unless clause && !clause.trusted && !diverges?(method)
            next
          end
          # What the calls in the formula of the method make smaller, whatever its body calls
          if @verifier.formula_calls_itself?(method)
            next
          end
          # It calls itself only through methods that are taken to end
          identity = ::Parfe::TypeChecker::MethodCalls.identity(method)
          group = all_grouped.find { |members| members.any? { |member| ::Parfe::TypeChecker::MethodCalls.identity(member) == identity } }
          through = group ? group.select { |member| trusted_end?(member) } : ::Array.new()
          if through.empty?
            error("`#{method_label(method)}` does not call itself, and has no `decreases`", clause.location)
          else
            names = through.map { |member| "`#{method_label(member)}`" }.join(", ".freeze)
            error("`#{method_label(method)}` calls itself only through #{names}, which `decreases trusted` takes to end, so it has no `decreases`", clause.location)
          end
        end
      end

      # The fields and the objects that a call of the method changes: those of its `modifies`, and the one of a writer
      private def footprint(method, receiver, parameters, locals); parameters.freeze
        changes = ::Array.new()
        attribute = method.attribute
        if attribute && method.name.to_s.end_with?("=".freeze)
          # The instance variable is of the class that declares the writer, which the class of the receiver can inherit
          family = @verifier.instance_family(method.owner, attribute)
          if family
            changes << [family, receiver.term].freeze
          end
          return changes
        end
        node = method.node
        unless node
          return changes
        end
        # `initialize`, which `super` calls, assigns the `var` instance variables of its class
        definition = method.name == :initialize && !method.singleton ? @definitions.class_definition(method.owner) : nil
        if definition
          definition.instance_variables.each do |name, variable|
            family = variable.kind == :var ? @verifier.instance_family(method.owner, name) : nil
            if family
              changes << [family, receiver.term].freeze
            end
          end
        end
        # That of a class of `extern`, which `super` of a class that inherits it calls, makes the state
        if method.name == :initialize && !method.singleton
          changed_states(method.owner, receiver.type).each { |family| changes << [family, receiver.term].freeze }
        end
        modifies_targets(node).each { |written| changes.concat(target_changes(written, method, receiver, parameters, locals)) }
        changes
      end

      # Whether the target of `modifies` of a method of `extern` is the state of its receiver: `self`, or a model of its
      # class
      private def state_target?(written, method, parameters)
        unless extern_method?(method) && !method.singleton
          return false
        end
        written.is_a?(::Parfe::AST::Spec::Self) || (written.is_a?(::Parfe::AST::Spec::Variable) && !parameters.include?(written.name))
      end

      # The states of an object of the type that a method of `owner`, a class of `extern`, with `modifies self` or of a
      # model changes: the contracts of the class do not say what the method does to the models of the classes that
      # inherit it, as `IO#puts` to one of a class of sockets, which an `IO` can be
      private def changed_states(owner, subject)
        families = ::Array.new()
        declaration = @definitions.environment.declaration(owner)
        unless declaration && declaration.extern
          return families
        end
        if @verifier.observed?(owner)
          families << @verifier.state_family(owner)
        end
        members(subject).each do |member|
          if member.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            field_classes(member.name).each do |related|
              if @verifier.observed?(related) && @definitions.supertype_names(related).include?(owner)
                families << @verifier.state_family(related)
              end
            end
          end
        end
        families.uniq
      end

      # What the `modifies` of the method names
      private def modifies_targets(node)
        node.contract.flat_map { |clause| clause.is_a?(::Parfe::AST::ModifiesNode) ? clause.targets : ([].freeze) }
      end

      # Whether the method says `modifies self`: it changes its receiver as a whole. A method of `extern` changes the state
      # of its receiver only, and not the instance variables that the classes that inherit its class have.
      private def modifies_self?(method)
        node = method.node
        node && !extern_method?(method) ? modifies_targets(node).any? { |target| target.is_a?(::Parfe::AST::Spec::Self) } : false
      end

      # The fields and the objects that change by one target of the `modifies` of the method
      private def target_changes(written, method, receiver, parameters, locals); parameters.freeze
        changes = ::Array.new()
        if state_target?(written, method, parameters.keys)
          changed_states(method.owner, receiver.type).each { |family| changes << [family, receiver.term].freeze }
          return changes
        end
        target = model_target(written, method.owner, parameters)
        case target
        when ::Parfe::AST::Spec::Self
          # Every field of the receiver, which is an object of its class or of one that inherits it
          changes.concat(object_changes(receiver.type, receiver.term))
        when ::Parfe::AST::Spec::InstanceVariable
          target_receiver = target.receiver
          case target_receiver
          when nil
            family = @verifier.instance_family(method.owner, target.name)
            found = family ? @values.family(family) : nil
            if family && found
              # A `var` instance variable is assigned, and the object in a `let` one changes, and so does the object of
              # the representation in a `var` one
              if !found.mutable || owned?(found.type)
                changes.concat(object_changes(found.type, locals.read(family, receiver.term)))
              end
              if found.mutable
                changes << [family, receiver.term].freeze
              end
            end
          when ::Parfe::AST::Spec::Variable
            parameter = parameters[target_receiver.name]
            parameter_type = parameter ? parameter.type : nil
            family = parameter_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @verifier.instance_family(parameter_type.name, target.name) : nil
            if parameter && family
              changes << [family, parameter.term].freeze
            end
          when ::Parfe::AST::Spec::InstanceVariable
            holder = @verifier.instance_family(method.owner, target_receiver.name)
            found = holder ? @values.family(holder) : nil
            held_type = found ? found.type : nil
            family = held_type.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @verifier.instance_family(held_type.name, target.name) : nil
            if holder && family
              changes << [family, locals.read(holder, receiver.term)].freeze
            end
          end
        when ::Parfe::AST::Spec::Variable
          parameter = parameters[target.name]
          if parameter
            changes.concat(object_changes(parameter.type, parameter.term))
          end
        end
        changes
      end

      # The fields of an object of the type, or its state, which change when the object changes: those of its class,
      # of the classes that the class inherits, and of the classes that inherit it, which the object can be of
      private def object_changes(subject, object)
        changes = ::Array.new()
        members(subject).each do |member|
          case member
          when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Interface
            object_families(member.name).each { |family| changes << [family, object].freeze }
          end
        end
        changes.uniq
      end

      # The objects that a call of the method changes as wholes, with what they own: the parameters, the objects in the
      # `let` instance variables, and those of the representation in the `var` ones that its `modifies` names, and the
      # receiver of `modifies self`
      private def changed_objects(method, receiver, parameters, locals); parameters.freeze
        node = method.node
        unless node
          return ::Array.new()
        end
        modifies_targets(node).flat_map { |written| target_objects(written, method, receiver, parameters, locals) }
      end

      # The object that changes as a whole by one target of the `modifies` of the method
      private def target_objects(written, method, receiver, parameters, locals); parameters.freeze
        objects = ::Array.new()
        if state_target?(written, method, parameters.keys)
          return objects
        end
        target = model_target(written, method.owner, parameters)
        case target
        when ::Parfe::AST::Spec::Self
          objects << receiver
        when ::Parfe::AST::Spec::InstanceVariable
          family = target.receiver.nil? ? @verifier.instance_family(method.owner, target.name) : nil
          found = family ? @values.family(family) : nil
          if family && found && (!found.mutable || !owned_classes(found.type).empty?)
            objects << ::Parfe::TypeChecker::Bound.new(term: locals.read(family, receiver.term), type: found.type)
          end
        when ::Parfe::AST::Spec::Variable
          parameter = parameters[target.name]
          if parameter
            objects << parameter
          end
        end
        objects
      end

      # A method changes what a shared object owns only when it creates the object, or has it in its `modifies` as a
      # whole: a parameter, the object in a `let` instance variable, or `self`
      private def check_object_covered(frame, locals, object, method, location)
        described = uncovered_object(frame, locals, object)
        owned_field = described ? representation_field(frame, locals, object) : nil
        if owned_field
          report_represented(frame, [owned_field].freeze, method, location)
        elsif described
          error("`#{method.name}` changes what #{described} owns, which is not in the `modifies` of `#{frame.method.name}`", location)
        end
      end

      # A method calls a method with `modifies self` on `self` only when it says `modifies self` too, as the call
      # changes the instance variables that the classes that inherit its class have, and on a shared object only when
      # it creates the object, or has it in its `modifies` as a whole
      private def check_whole_covered(frame, locals, object, method, location)
        self_value = frame.entry.receiver
        if self_value && object == ::Parfe::TypeChecker::SMT.named(self_value)
          unless frame.footprint.whole
            error("`#{method.name}` modifies `self`: add `modifies self` to `#{frame.method.name}`", location)
          end
          return
        end
        described = uncovered_object(frame, locals, object)
        if described
          error("`#{method.name}` changes #{described}, which is not in the `modifies` of `#{frame.method.name}`", location)
        end
      end

      # A method changes an object of the representation of `self` only when it has the instance variable of the object in
      # its `modifies`, or `self` as a whole. `initialize` makes the representation.
      private def check_represented(frame, locals, receiver, object, object_type, method, location)
        if frame.initializer
          return
        end
        paths = member_classes(object_type)
        holders = (receiver ? holder_of(frame, locals, receiver, paths) : nil) || exact_holder(frame, locals, object) || possible_holders(frame, paths)
        record_changes(frame, holders, location)
        missing = holders.reject { |name| frame.footprint.objects.include?(name) || represented_in?(frame, name) }
        unless missing.empty?
          report_represented(frame, missing, method, location)
        end
      end

      private def report_represented(frame, names, method, location)
        error("`#{method.name}` changes what `self` owns: add `modifies #{names.map { |name| name.to_s }.join(", ".freeze)}` to `#{frame.method.name}`", location)
      end

      # The instance variable of `self` whose object of the representation is the object
      private def representation_field(frame, locals, object)
        self_value = frame.entry.receiver
        definition = self_value ? @definitions.class_definition(frame.method.owner) : nil
        unless self_value && definition
          return nil
        end
        receiver = ::Parfe::TypeChecker::SMT.named(self_value)
        found = instance_fields(definition).find { |field| owned?(field.variable.type) && object == locals.read(field.family, receiver) }
        found ? found.name : nil
      end

      # Whether the `modifies` of the method has the object in the instance variable, with what it owns
      private def represented_in?(frame, name)
        frame.footprint.whole || frame.footprint.held.include?(name) || frame.footprint.fields.include?(name)
      end

      # The instance variable or the parameter that has the object which the code gives, as `@rows` of
      # `@rows.fetch(i)`, none for one in an object that the method creates, or nil where the code does not say. The
      # arguments of a call can give the object too, as `default` of `@rows.fetch(i, default)`.
      private def holder_of(frame, locals, node, paths)

        case node
        when ::Parfe::AST::InstanceVariableReadNode
          [node.name].freeze
        when ::Parfe::AST::LocalVariableReadNode
          local = locals.get(node.name)
          unless local
            return (nil).freeze
          end
          current = local.current
          if current.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sole?(current.ownership)
            return ([].freeze).freeze
          end
          (exact_holder(frame, locals, local.value) || local.holders).freeze
        when ::Parfe::AST::CallNode
          receiver = node.receiver
          if receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode) || node.block || !node.arguments.all? { |argument| gives_none?(argument, locals, paths) }
            return (nil).freeze
          end
          (holder_of(frame, locals, receiver, paths)).freeze
        end
      end

      # The instance variables and the parameters that the objects which the block of a call is given are of, those of the
      # receiver, where no argument has an object of the representation
      private def block_holders(receiver, arguments, locals, context)
        frame = context.frame
        if frame.nil? || receiver.is_a?(::Parfe::AST::SelfNode) || !arguments.all? { |argument| gives_none?(argument, locals, nil) }
          return (nil).freeze
        end
        (holder_of(frame, locals, receiver, [].freeze)).freeze
      end

      # Whether the argument is a literal or a variable that has no object of the representation, of the classes where
      # they are given
      private def gives_none?(argument, locals, paths)
        case argument
        when ::Parfe::AST::IntegerNode, ::Parfe::AST::SymbolNode, ::Parfe::AST::StringNode, ::Parfe::AST::NilNode
          true
        when ::Parfe::AST::LocalVariableReadNode
          local = locals.get(argument.name)
          !local.nil? && owned_classes(local.current).none? { |path| paths.nil? || paths.include?(path) }
        else
          false
        end
      end

      # The parameter whose value is the object, or the instance variable of `self`
      private def exact_holder(frame, locals, object)
        frame.entry.variables.each do |name, local|
          if local.value == object
            return [name].freeze
          end
        end
        self_value = frame.entry.receiver
        definition = @definitions.class_definition(frame.method.owner)
        unless self_value && definition
          return (nil).freeze
        end
        field = instance_fields(definition).find { |found| object == locals.read(found.family, ::Parfe::TypeChecker::SMT.named(self_value)) }
        field ? [field.name].freeze : (nil).freeze
      end

      # The instance variables of `self` and the parameters that can have an object of the classes in the representation:
      # the object is of one of them, or of an object that the method creates
      private def possible_holders(frame, paths)
        names = ::Array.new()
        definition = frame.entry.receiver ? @definitions.class_definition(frame.method.owner) : nil
        if definition
          instance_fields(definition).each do |field|
            if owned_classes(field.variable.type).any? { |path| paths.include?(path) }
              names << field.name
            end
          end
        end
        frame.entry.variables.each do |name, local|
          if owned_classes(local.declared).any? { |path| paths.include?(path) }
            names << name
          end
        end
        (names.uniq).freeze
      end

      # The words for a shared object that the method does not change as a whole, or nil for one that it does: one
      # that it creates, or that it has in its `modifies` as a whole, a parameter, the object in a `let` instance
      # variable, or `self`
      private def uncovered_object(frame, locals, object)
        if object.is_a?(::Parfe::TypeChecker::SMT::Name) && locals.fresh.include?(object.name)
          return nil
        end
        entry = frame.entry
        footprint = frame.footprint
        own_receiver = entry.receiver
        if own_receiver && object == ::Parfe::TypeChecker::SMT.named(own_receiver) && footprint.whole
          return nil
        end
        named = (nil).freeze
        entry.variables.each do |variable, local|
          if local.value == object
            if footprint.objects.include?(variable)
              return nil
            end
            named = named || variable.to_s
          end
        end
        self_value = entry.receiver
        definition = @definitions.class_definition(frame.method.owner)
        if self_value && definition
          instance_fields(definition).each do |field|
            represents = !owned_classes(field.variable.type).empty?
            in_field = object == entry.read(field.family, ::Parfe::TypeChecker::SMT.named(self_value)) || (represents && object == locals.read(field.family, ::Parfe::TypeChecker::SMT.named(self_value)))
            if in_field && (represents || field.variable.kind == :let)
              if footprint.held.include?(field.name) || (represents && (frame.initializer || footprint.whole || footprint.fields.include?(field.name)))
                return nil
              end
              named = named || field.name.to_s
            end
          end
        end
        named ? "`#{named}`" : "a shared object".freeze
      end

      # The method changes only `self`, the objects created in it, and the objects in its `modifies`
      private def check_covered(frame, locals, family, object, method, location)
        state = @verifier.state_class(family)
        field_name = family.split("@".freeze).fetch(-1)
        name = :"@#{field_name}"
        entry = frame.entry
        self_value = entry.receiver
        if self_value && object == ::Parfe::TypeChecker::SMT.named(self_value) && frame.footprint.whole
          return
        end
        if state.nil? && self_value && object == ::Parfe::TypeChecker::SMT.named(self_value)
          owner = @definitions.class_definition(frame.method.owner)
          declared = owner ? instance_fields(owner).any? { |field| field.family == family } : false
          if declared && (frame.initializer || frame.footprint.fields.any? { |field| @verifier.instance_family(frame.method.owner, field) == family })
            return
          end
          if declared
            error("`#{method.name}` modifies `#{name}`: add `modifies #{name}` to `#{frame.method.name}`", location)
          else
            # An instance variable of a class that inherits the class of the method
            error("`#{method.name}` modifies `self`: add `modifies self` to `#{frame.method.name}`", location)
          end
          return
        end
        if state && self_value && object == ::Parfe::TypeChecker::SMT.named(self_value)
          # The state of an object of a class that inherits one of `extern`, as `class Stack < Array⟨Integer⟩`
          unless frame.initializer
            error("`#{method.name}` modifies `self`: add `modifies self` to `#{frame.method.name}`", location)
          end
          return
        end
        if object.is_a?(::Parfe::TypeChecker::SMT::Name) && locals.fresh.include?(object.name)
          return
        end
        footprint = frame.footprint
        entry.variables.each do |variable, local|
          if local.value == object && (footprint.objects.include?(variable) || (state.nil? && footprint.object_fields.include?([variable, name].freeze)))
            return
          end
        end
        footprint.field_paths.each do |holder, held|
          holder_family = entry.own_family(holder)
          if state.nil? && self_value && holder_family && held == name && object == entry.read(holder_family, ::Parfe::TypeChecker::SMT.named(self_value))
            return
          end
        end
        class_name = frame.method.owner
        definition = @definitions.class_definition(class_name)
        if self_value && definition
          receiver = ::Parfe::TypeChecker::SMT.named(self_value)
          covered = instance_fields(definition).any? do |field|
            in_field = object == entry.read(field.family, receiver) || object == locals.read(field.family, receiver)
            # The object in an instance variable of `modifies`, or of the representation that `initialize` makes
            in_field && (footprint.held.include?(field.name) || (owned?(field.variable.type) && (frame.initializer || footprint.whole || footprint.fields.include?(field.name))))
          end
          if covered
            return
          end
        end
        part = representation_field(frame, locals, object)
        if part
          report_represented(frame, [part].freeze, method, location)
          return
        end
        # The parameter or the instance variable of `self` that has the object, which `modifies` can name
        named = (nil).freeze
        entry.variables.each do |variable, local|
          if named.nil? && local.value == object && local.declared.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            named = variable.to_s
          end
        end
        if named.nil? && self_value && definition
          instance_fields(definition).each do |field|
            if named.nil? && field.variable.kind == :let && object == entry.read(field.family, ::Parfe::TypeChecker::SMT.named(self_value))
              named = field.name.to_s
            end
          end
        end
        if state
          described = named ? "`#{named}`" : "an object of `#{state.join("::".freeze)}`"
          error("`#{method.name}` changes #{described}, which is not in the `modifies` of `#{frame.method.name}`", location)
        else
          error("`#{method.name}` modifies `#{name}` of an object that is not in the `modifies` of `#{frame.method.name}`", location)
        end
      end

      # The objects in the instance variables of the object that are of its representation
      private def owned_parts(subject, object, locals)
        parts = ::Array.new()
        related_classes(subject.name).each do |related|
          definition = @definitions.class_definition(related)
          if definition
            definition.instance_variables.each do |name, variable|
              family = @verifier.instance_family(related, name)
              if family && (sole_owned?(variable.type) || !contained_classes(variable.type).empty?)
                parts << locals.read(family, object)
              end
            end
          end
        end
        parts.dup
      end

      # The instance variables of the objects of the class, each with its field: those that the class declares, and those
      # of its superclasses, whose methods the objects have, or, of a module that says `self :: T`, those of `T`
      private def instance_fields(definition)
        fields = ::Array.new()
        seen = ::Array.new()
        current = definition
        steps = ::Parfe::TypeChecker::Checker::DEPTH
        while steps > 0 && current && !seen.include?(current.name)

          steps -= 1
          here = current
          seen << here.name
          here.instance_variables.each do |name, variable|
            family = @verifier.instance_family(here.name, name)
            if family
              fields << ::Parfe::TypeChecker::InstanceField.new(name: name, variable: variable, family: family)
            end
          end
          superclass = here.source
          current = superclass ? @definitions.class_definition(superclass.name) : nil
        end
        fields.dup
      end

      # Whether a call of the method needs the invariants of the class where it begins: one that changes something, or
      # that can run a method of `self`
      private def needs_invariants?(method, receiver, receiver_type, receiver_value, locals, context)
        frame = context.frame
        unless frame
          return false
        end
        unless unchanging_call?(method, receiver_type)
          return true
        end
        # A method of the program can take the place of one of `extern`
        if extern_method?(method) && open_self?(frame, context) && !callback_methods(method.name, receiver_type).empty?
          return true
        end
        self_value = locals.receiver
        on_self = receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode) || (!self_value.nil? && receiver_value == ::Parfe::TypeChecker::SMT.named(self_value))
        reads_self?(method, on_self, frame, context)
      end

      # Whether the only methods of the program that the call can run are those that `calls` of the method says: one of
      # `extern`, on an object of a class that no class of the program inherits, whose methods it could call, and which is
      # given no block and no function
      private def closed_call?(method, receiver_type, arguments, block, argument_types)
        unless extern_method?(method) && !method.singleton && block.nil? && arguments.none? { |argument| argument.is_a?(::Parfe::AST::BlockArgumentNode) }
          return false
        end
        if argument_types.values.any? { |given| members(given).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Function) } }
          return false
        end
        members(receiver_type).all? do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && related_classes(member.name).all? do |related|
            declaration = @definitions.environment.declaration(related)
            !declaration.nil? && declaration.extern
          end
        end
      end

      # What the methods that a call with a block can run do while the block runs: the fields that a call of them can
      # change, as `changed_by` says, and whether one of them needs the invariants of the class
      private def during_call(found, receiver, receiver_value, locals, context)
        families = ::Array.new()
        unsettled = ::Array.new()
        keeps = false
        found.each do |member, method|
          # What the receiver owns is of its class, which can inherit the method
          definition = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @definitions.class_definition(member.name) : nil
          definition ||= @definitions.class_definition(method.owner)
          if definition
            families.concat(changed_by(definition, method))
          end
          keeps ||= needs_invariants?(method, receiver, member, receiver_value, locals, context)
          if definition && changes_owned?(method, receiver, member, context)
            unsettled.concat(changed_by(definition, method))
          end
        end
        types = found.map { |member, method| member }
        self_value = receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode) ? locals.receiver : nil
        term = receiver_value || (self_value ? ::Parfe::TypeChecker::SMT.named(self_value) : nil)
        bound = ::Parfe::TypeChecker::Bound.new(term: term || @verifier.fresh("receiver".freeze, ::Parfe::TypeChecker::Types.union(types)), type: ::Parfe::TypeChecker::Types.union(types))
        label = receiver ? "`#{text_of(receiver)}`" : "`self`".freeze
        _first_type, first_method = found.fetch(0)
        ::Parfe::TypeChecker::During.new(
          families: families.uniq, keeps: keeps, receiver: ::Parfe::TypeChecker::Keeping.new(bound: bound, label: label), callee: method_label(first_method),
          single: found.all? { |_, method| method.owner == first_method.owner && method.singleton == first_method.singleton },
          blocks: found.filter_map { |_, method| method.overloads.fetch(0).block }, unsettled: unsettled.uniq
        )
      end

      # Whether the method can change an object that `self` owns, or the state of `self`, itself, and not by a method of
      # `self`, which leaves `self` with its invariants: a method of an object of the representation, one that is given one, and
      # one of `extern` on `self`
      private def changes_owned?(method, receiver, receiver_type, context)
        if unchanging_call?(method, receiver_type)
          return false
        end
        if receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode)
          return extern_method?(method)
        end
        owned = members(receiver_type).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership == :own }
        parameters = method.overloads.fetch(0).parameters
        taken = parameters.requireds + parameters.optionals + parameters.required_keywords.values + parameters.optional_keywords.values
        rest = [parameters.rest, parameters.keyword_rest].freeze.filter_map { |parameter| parameter }
        owned || !handing_variable(receiver, context).nil? || (taken + rest).any? { |parameter| owned?(parameter) }
      end

      # Whether the call of the method that changes nothing can run a method of `self`, which reads the fields with the
      # invariants, as every method does where it begins: a lambda, a method of the program, which reads `self` from any
      # object that has it, and one without a body too, as an `abstract def` and a method of an interface, whose bodies
      # are in other classes. No other object has `self` in an `initialize` that does not give it, where it is a method of
      # `self` only. The invariants hold all through a method that is checked and changes nothing.
      private def reads_self?(method, on_self, frame, context)
        unless function_call?(method) || (method.node && !extern_method?(method))
          return false
        end
        (frame.initializer && on_self) || open_self?(frame, context)
      end

      # Whether another method can read `self` where its invariants do not hold: in a method that changes something, as any
      # method of a class with `untracked` instance variables can, and in an `initialize` that gives `self` to another
      # object
      private def open_self?(frame, context)
        if frame.initializer
          return gives_self?(frame.node, context)
        end
        !frame.method.unchanging? || untracked?(context)
      end

      # Whether `initialize` can give `self` to another object, which is known once for its body
      private def gives_self?(node, context)
        key = ::Parfe::AST.key(node)
        unless @giving.key?(key)
          class_name = context.class_name
          definition = class_name ? @definitions.class_definition(class_name) : nil
          @giving[key] = definition ? given?(node.body, definition.self_type) : true
        end
        @giving.fetch(key)
      end

      # Whether the code reads `self` as a value, calls a method of `self` that is of the program or that returns `self`,
      # calls `super`, or has a block or a lambda, which reads `self` where it runs
      private def given?(value, self_type, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::SelfNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::BlockNode, ::Parfe::AST::BlockArgumentNode, ::Parfe::AST::SuperNode, ::Parfe::AST::YieldNode
          true
        when ::Parfe::AST::CallNode
          if value.receiver.nil?
            found = lookup(self_type, value.name)
            method = found ? found.method : nil
            declaration = method ? @definitions.environment.declaration(method.owner) : nil
            # A reader, a writer, and a method of the core that returns another value, as `puts`, keep `self`
            kept = method && (method.attribute || (declaration && declaration.extern && method.overloads.none? { |overload| overload.return_type.is_a?(::Parfe::TypeChecker::Types::SelfType) }))
            unless kept
              return true
            end
          end
          value.to_h.values.freeze.any? { |field| given?(field, self_type, depth - 1) }
        when ::Array
          value.dup.freeze.any? { |element| given?(element, self_type, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::RactorNode
          # The body of `ractor` has the Ractor as `self`
          false
        when ::Data
          value.to_h.values.freeze.any? { |field| given?(field, self_type, depth - 1) }
        else
          false
        end
      end

      private def unchanging_call?(method, receiver_type)
        # A lambda changes only what it creates
        if method.unchanging? || function_call?(method)
          return true
        end
        # `with` of `data` creates an object
        if method.name == :with && @subtyping.immutable?(method.owner)
          return true
        end
        members(receiver_type).all? do |member|
          case member
          when ::Parfe::TypeChecker::Types::Nil, ::Parfe::TypeChecker::Types::Bool, ::Parfe::TypeChecker::Types::Literal
            true
          when ::Parfe::TypeChecker::Types::ClassInstance
            [[:Integer].freeze, [:Float].freeze, [:Symbol].freeze, [:NilClass].freeze, [:TrueClass].freeze, [:FalseClass].freeze].freeze.include?(member.name)
          else
            false
          end
        end
      end

      # The parameters of the method as names that no query has, to read the fields that its `modifies` names. They are not
      # new values, whose numbers would be of the calls of a loop: Z3 can answer a query with other numbers later, or
      # not at all, so a proof before a call would be found, or not, by what is after it.
      private def named_parameters(method)
        bounds = ::Hash.new()
        node = method.node
        parameters = node ? node.parameters : nil
        unless parameters
          return (bounds).freeze
        end
        method_type = method.overloads.fetch(0)
        method_parameters = method_type.parameters
        owner = @definitions.class_definition(method.owner)
        upper_bounds = @subtyping.bounds(owner ? owner.type_parameters : [].freeze, method_type.type_parameters)
        types = method_parameters.requireds + method_parameters.optionals
        names = parameters.requireds.map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name : nil } + parameters.optionals.map { |parameter| parameter.name }
        names.each_with_index do |name, index|
          if name
            bounds[name] = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?#{name}"), type: @subtyping.bounded_by(types[index] || unknown_type, upper_bounds))
          end
        end
        rest = parameters.rest
        rest_name = rest.is_a?(::Parfe::AST::RestParameterNode) ? rest.name : nil
        if rest_name
          array = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [@subtyping.bounded_by(method_parameters.rest || unknown_type, upper_bounds)].freeze)
          bounds[rest_name] = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?#{rest_name}"), type: array)
        end
        parameters.keywords.each do |parameter|
          declared = method_parameters.required_keywords[parameter.name] || method_parameters.optional_keywords[parameter.name] || unknown_type
          bounds[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?#{parameter.name}"), type: @subtyping.bounded_by(declared, upper_bounds))
        end
        (bounds.dup).freeze
      end

      # The values of the parameters of the method: the values of the arguments that the checker knows, and new values
      # of the types of the others. The arguments are those of a call, or nil where the method is read without one, of
      # any arguments. A call that does not give an optional parameter gives it its default value, which is known where
      # it is a literal of nil, a boolean, a symbol, or an integer.
      private def parameter_bounds(method, arguments, locals, values)
        bounds = ::Hash.new()
        node = method.node
        parameters = node ? node.parameters : nil
        unless parameters
          return (bounds).freeze
        end
        method_type = method.overloads.fetch(0)
        method_parameters = method_type.parameters
        # The contract reads a value of a type parameter of the method or its class as one of its upper bound
        owner = @definitions.class_definition(method.owner)
        upper_bounds = @subtyping.bounds(owner ? owner.type_parameters : [].freeze, method_type.type_parameters)
        given = arguments || ([].freeze)
        last = given[-1]
        keywords = last.is_a?(::Parfe::AST::KeywordHashNode) ? last : nil
        positional = keywords ? given.take(given.size - 1) : given
        splat = positional.any? { |argument| argument.is_a?(::Parfe::AST::SplatNode) }
        types = method_parameters.requireds + method_parameters.optionals
        names = ::Array.new()
        parameters.requireds.each { |parameter| names << (parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name : nil) }
        defaults = ::Hash.new()
        parameters.optionals.each do |parameter|
          names << parameter.name
          defaults[parameter.name] = parameter.value
        end
        names.each_with_index do |name, index|
          if name
            declared = @subtyping.bounded_by(types[index] || unknown_type, upper_bounds)
            argument = splat ? nil : positional[index]
            value = nil
            if argument
              value = values[index] || simple_value(argument, locals)
            end
            if arguments && !splat && index >= positional.size
              value = literal_term(defaults[name])
            end
            bounds[name] = ::Parfe::TypeChecker::Bound.new(term: value || @verifier.fresh(name.to_s, declared), type: declared)
          end
        end
        # An array of the arguments after those, which is not known
        rest = parameters.rest
        if rest.is_a?(::Parfe::AST::RestParameterNode) && rest.name
          array = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [@subtyping.bounded_by(method_parameters.rest || unknown_type, upper_bounds)].freeze)
          bounds[rest.name] = ::Parfe::TypeChecker::Bound.new(term: @verifier.fresh(rest.name.to_s, array), type: array)
        end
        # A keyword that `**options` can give is not known to be left out
        spread = keywords ? keywords.elements.any? { |element| !element.is_a?(::Parfe::AST::AssocNode) } : false
        parameters.keywords.each do |parameter|
          declared = @subtyping.bounded_by(method_parameters.required_keywords[parameter.name] || method_parameters.optional_keywords[parameter.name] || unknown_type, upper_bounds)
          value = nil
          written = false
          if keywords
            keywords.elements.each do |element|
              key = element.is_a?(::Parfe::AST::AssocNode) ? element.key : nil
              if element.is_a?(::Parfe::AST::AssocNode) && key.is_a?(::Parfe::AST::SymbolNode) && key.value == parameter.name
                value = values[parameter.name] || simple_value(element.value, locals)
                written = true
              end
            end
          end
          if arguments && !written && !spread && parameter.is_a?(::Parfe::AST::OptionalKeywordParameterNode)
            value = literal_term(parameter.value)
          end
          bounds[parameter.name] = ::Parfe::TypeChecker::Bound.new(term: value || @verifier.fresh(parameter.name.to_s, declared), type: declared)
        end
        (bounds.dup).freeze
      end

      # The term of a literal of nil, a boolean, a symbol, or an integer, which does not depend on the state where it is
      # written, and nil of another expression
      private def literal_term(node)
        case node
        when ::Parfe::AST::NilNode, ::Parfe::AST::TrueNode, ::Parfe::AST::FalseNode, ::Parfe::AST::SymbolNode, ::Parfe::AST::IntegerNode
          simple_value(node, ::Parfe::TypeChecker::Locals.empty(@values))
        end
      end

      # `self` of the state, whose instance variables `@x` are, or the class in a method of the class
      private def receiver_bound(locals)
        receiver = locals.receiver
        owner = locals.owner
        if owner && receiver.nil?
          return @verifier.class_object(owner)
        end
        definition = owner ? @definitions.class_definition(owner) : nil
        # `self` of a class with type parameters is of the class with them, so that a model of `T` is read as `T`
        self_type = definition ? definition.self_type : nil
        receiver && self_type ? ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named(receiver), type: self_type) : nil
      end

      private def variable_bounds(locals)
        bounds = ::Hash.new()
        # A variable of the code is nearer than one of `∀` of a postcondition
        locals.ghosts.each do |name, local|
          bounds[name] = ::Parfe::TypeChecker::Bound.new(term: local.value, type: @subtyping.bounded(local.current))
        end
        locals.variables.each do |name, local|
          # The contract reads a value of a type parameter as one of its upper bound
          bounds[name] = ::Parfe::TypeChecker::Bound.new(term: local.value, type: @subtyping.bounded(local.current))
        end
        bounds
      end

      private def type_context(context)
        ::Parfe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: context.variables)
      end

      # The names of a formula in the code: the variables, `self`, and the state there
      private def state_scope(locals, type_context)
        ::Parfe::TypeChecker::SpecScope.new(variables: variable_bounds(locals), receiver: receiver_bound(locals), state: locals, post: nil, result: nil, type_context: type_context, narrowed: {}.freeze)
      end

      # The term of a formula. With `report`, its errors are reported, and without it, a formula with errors is nil:
      # its errors are reported where it is read first, and it can be one that is read for a call.
      private def translate(node, scope, labels, report)

        count = @diagnostics.size
        term = @verifier.formula(node, report ? scope : scope.with(called: true), labels)
        if !report && @diagnostics.size > count
          @diagnostics.truncate(count)
          return nil
        end
        term
      end

      # The term of a postcondition of a method after a call of it, where it is a fact: it says what is known of the
      # strings that the block of the call gives. A formula with errors is nil, as they are reported where it is declared.
      private def translate_given(node, scope)

        count = @diagnostics.size
        term = @verifier.given_formula(node, scope.with(called: true), ::Parfe::Shared::Table.new())
        if @diagnostics.size > count
          @diagnostics.truncate(count)
          return nil
        end
        term
      end

      # Reports `message` unless the facts imply the formula. `tolerant` is whether the formula is of a method without a
      # body, whose products of two parameters are not errors where it is declared.
      private def prove_formula(locals, node, scope, message, location, tolerant = false)

        labels = ::Parfe::Shared::Table.new()
        term = read_formula(node, scope, labels, message, location, tolerant)
        if term
          @verifier.report(@verifier.prove(locals.facts, term, labels), message, location, labels)
        end
      end

      # The term of a formula that is to be proved. One that is not read is not proved, so its errors are reported: they
      # are those of the formula where it is written, which are reported once, or, where the formula has none there,
      # the error is that of the proof.
      private def read_formula(node, scope, labels, message, location, tolerant)

        count = @diagnostics.size
        called = scope.with(called: true)
        term = @verifier.formula(node, called, labels)
        if @diagnostics.size == count
          return term
        end
        errors = @diagnostics.truncate(count).freeze
        first = errors.first
        if tolerant && first
          @verifier.check_declared_formula(node, called)
          if @diagnostics.truncate(count).empty?
            error("#{message}: #{first.message}", location)
            return nil
          end
        end
        errors.each { |found| error(found.message, found.location) }
        nil
      end

      # Reports `message` unless the facts where the method leaves imply the formula of the two states. What the formula
      # reads without `′` of an object that is not known to have been there where the method began, or to be created by
      # it, is not known: the message says it.
      private def prove_left(frame, left, node, scope, message, location)

        labels = ::Parfe::Shared::Table.new()
        term = read_formula(node, scope, labels, message, location, false)
        if term
          answer = @verifier.prove(left.facts, term, labels)
          reads = answer.status == :unsat ? ([].freeze) : @verifier.unknown_reads(labels)
          unsettled = reads.dup.freeze.find { |_, read| !settled?(left, scope.state, read) }
          hint = unsettled ? "`#{unsettled.fetch(0)}` without `′` is not known, as its object is not known to be there where `#{frame.method.name}` begins, or to be created by it" : nil
          @verifier.report(answer, hint ? "#{message}: #{hint}" : message, location, labels)
        end
      end

      # Whether the facts where the method leaves say what the field of `read` was for its object in `old`, the state
      # where the method began as `began` gives it: the object is equal to one that is known, in each case of the facts
      private def settled?(left, old, read)

        version = @values.version(read.function)
        beginning = old.began
        object = read.arguments[0]
        unless version && beginning && object
          return true
        end
        left_version = beginning.left[version.family]
        versions = left_version ? [old.version(version.family), left_version].freeze : [old.version(version.family)].freeze
        known = ::Parfe::TypeChecker::SMT.disjunction(versions.map { |found| ::Parfe::TypeChecker::SMT.equality(read, ::Parfe::TypeChecker::SMT.apply(found, [object].freeze)) })
        @verifier.prove(left.facts, known).status == :unsat
      end

      private def text_of(node)
        node.location.text.gsub(/\s+/, " ".freeze)
      end

      # `assert φ` and `assert φ by L(a)` in the code, where `φ` is proved, with what the lemma states, and holds after
      private def assert_node(node, locals, context)

        term = @verifier.assertion(node, locals.facts, state_scope(locals, type_context(context)), ::Parfe::Shared::Table.new(), nil)
        ::Parfe::TypeChecker::Typed.new(type: nil_type, locals: term ? locals.assume(term) : locals)
      end

      # The instance variables of `self` that the code assigns, also by calling the methods of the class on `self`
      private def assigned_fields(node, context)
        names = ::Array.new()
        collect_fields(node, names, context)
        names.uniq
      end

      private def collect_fields(value, names, context, depth = ::Parfe::TypeChecker::Checker::DEPTH)


        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::InstanceVariableWriteNode
          names << value.name
          collect_fields(value.value, names, context, depth - 1)
        when ::Parfe::AST::OperatorWriteNode
          target = value.target
          if target.is_a?(::Parfe::AST::InstanceVariableTargetNode)
            names << target.name
          end
          collect_fields(value.value, names, context, depth - 1)
        when ::Parfe::AST::CallNode
          receiver = value.receiver
          class_name = context.class_name
          definition = class_name ? @definitions.class_definition(class_name) : nil
          method = definition ? definition.methods[value.name] : nil
          if (receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode)) && method
            names.concat(own_modifies(method))
          end
          value.to_h.each_value { |field| collect_fields(field, names, context, depth - 1) }
        when ::Array
          value.dup.freeze.each { |element| collect_fields(element, names, context, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          nil
        when ::Data
          value.to_h.each_value { |field| collect_fields(field, names, context, depth - 1) }
        end
      end

      # The instance variables of `self` that a method of the class modifies
      private def own_modifies(method)
        attribute = method.attribute
        if attribute && method.name.to_s.end_with?("=".freeze)
          return [attribute].freeze.dup
        end
        node = method.node
        names = ::Array.new()
        if node
          parameters = parameter_names(node).freeze
          node.contract.each do |clause|
            if clause.is_a?(::Parfe::AST::ModifiesNode)
              clause.targets.each do |written|
                target = model_target(written, method.owner, parameters)
                if target.is_a?(::Parfe::AST::Spec::InstanceVariable) && target.receiver.nil?
                  names << target.name
                end
              end
            end
          end
        end
        names.dup
      end

      # The fields of the other objects that the calls in the code can change: those of the methods with the names,
      # and every field where the code calls the block of the method, unless `with_block` is false
      private def changed_families(node, locals, context, with_block = true)

        # The block of the method changes any field
        if with_block && calls_block?(node, locals)
          return @verifier.changing_families
        end
        called_families(called_methods(node, [].freeze, context), context).dup
      end

      # The state after the changes, of the code that `changes_of` reads
      private def forget_changes(locals, changes)
        changes.objects.reduce(locals.havoc_families(changes.families)) do |current, (family, object)|
          found = @values.family(family)
          found ? current.update(family, object, found.type) : current
        end
      end

      # What the calls in the code can change, which runs any number of times: the fields of any object, as
      # `changed_families` says, but where each call that changes a field is of a method that changes only its receiver,
      # or of a method of `self` or of a constant that changes only its arguments, and those are local variables that the
      # code does not assign, the field of those objects only. `assigned` are the variables that the code assigns.
      private def changes_of(node, assigned, locals, context)

        if calls_block?(node, locals)
          return ::Parfe::TypeChecker::Changes.new(families: @verifier.changing_families, objects: [].freeze)
        end
        steady = ::Hash.new()
        locals.variables.each do |name, local|
          unless assigned.include?(name)
            steady[name] = ::Parfe::TypeChecker::Bound.new(term: local.value, type: local.current)
          end
        end
        called = called_methods(node, steady.keys, context)
        others = ::Array.new()
        objects = ::Array.new()
        called.apart.uniq.each do |variable, name|
          receiver = steady[variable]
          changed = receiver ? receiver_families(receiver, name) : nil
          if receiver && changed
            changed.each { |family| objects << [family, receiver.term].freeze }
          else
            others << name
          end
        end
        anywhere = called_families(called.with(names: called.names + others), context)
        called.given.each do |call|
          changed_fields(call, context).each do |changed|
            argument = given_variable(call, changed.position)
            bound = argument ? steady[argument] : nil
            if bound
              objects << [changed.family, bound.term].freeze
            else
              anywhere << changed.family
            end
          end
        end
        families = anywhere.uniq.freeze
        ::Parfe::TypeChecker::Changes.new(families: families, objects: objects.reject { |family, _object| families.include?(family) }.uniq)
      end

      # The fields of the receiver that the method changes, or nil where it can change those of another object
      private def receiver_families(receiver, name)
        found_members = members(receiver.type)
        only = found_members.size == 1 ? found_members[0] : nil
        found = only.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? lookup(only, name) : nil
        unless only.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && found
          return (nil).freeze
        end
        method = found.method
        parameters = named_parameters(method)
        changes = footprint(method, receiver, parameters, ::Parfe::TypeChecker::Locals.empty(@values))
        wholes = changed_objects(method, receiver, parameters, ::Parfe::TypeChecker::Locals.empty(@values))
        owned = wholes.flat_map { |whole| owned_families(whole.type) } + (changes_whole?(method) ? represented(only.name) : [].freeze) +
          handed_families(parameters)
        if owned.empty? && changes.all? { |_family, changed| changed == receiver.term }
          (changes.map { |family, _changed| family }).freeze
        end
      end

      # The methods that the code calls. `variables` are the local variables whose calls are apart from the others.
      private def called_methods(node, variables, context)
        calls = ::Parfe::TypeChecker::Calls.new(
          names: ::Parfe::Shared::Log.new(), self_names: ::Parfe::Shared::Log.new(), apart: ::Parfe::Shared::Log.new(),
          given: ::Parfe::Shared::Log.new(), creations: ::Parfe::Shared::Log.new()
        )
        collect_called(node, calls, variables, context.method_name)
        ::Parfe::TypeChecker::CalledMethods.new(names: calls.names.to_a, self_names: calls.self_names.to_a, apart: calls.apart.to_a, given: calls.given.to_a, creations: calls.creations.to_a)
      end

      # The fields that calls of the methods can change, of any object
      private def called_families(called, context)
        families = ::Array.new()
        called.creations.each { |creation| families.concat(creation_families(creation, context)) }
        called.names.uniq.each { |name| families.concat(changed_anywhere(changes_by_name(name))) }
        called.self_names.uniq.each { |name| families.concat(changed_anywhere(changes_on_self(name, context))) }
        families.uniq
      end

      private def changed_anywhere(changes); changes.freeze
        changes.map { |changed| changed.family }
      end

      # The fields that the call, which is on `self` or on a constant, can change
      private def changed_fields(call, context)
        receiver = call.receiver
        receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode) ? (changes_on_self(call.name, context)).freeze : (changes_by_name(call.name)).freeze
      end

      # The local variable that the call gives as the argument at the position, where the arguments before it are given
      # one by one. A parameter that the call does not give has its default value, which can be another argument.
      private def given_variable(call, position)
        unless position
          return nil
        end
        argument = call.arguments[position]
        spread = call.arguments.first(position).any? { |given| given.is_a?(::Parfe::AST::SplatNode) }
        argument.is_a?(::Parfe::AST::LocalVariableReadNode) && !spread ? argument.name : nil
      end

      # The fields that a call of the name on an object of any class, or on any class, can change
      private def changes_by_name(name)
        known = @called[name]
        if known
          return (known).freeze
        end
        changes = ::Array.new()
        @definitions.class_definitions.freeze.each do |definition|
          changes.concat(method_changes(definition, definition.methods[name]))
          changes.concat(method_changes(definition, definition.singleton_methods[name]))
        end
        found = changes.uniq.freeze
        @called[name] = found
        (found).freeze
      end

      # The fields that a call of the name on `self` can change. In a method of a class or of a module, `self` is the
      # class, or one that inherits it, whose methods are those of `def self.` and those of `Class`. Elsewhere it is an
      # object of a class that inherits the class of the code, mixes it in, or implements it, whose ancestors can have
      # the method where the class of the code does not, as where a module says `self :: T`. At the top of a file, it is
      # an `Object`.
      private def changes_on_self(name, context)
        singleton = context.self_type.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
        class_name = context.class_name
        key = [name, singleton, class_name].freeze
        known = @self_called[key]
        if known
          return (known).freeze
        end
        changes = ::Array.new()
        running = class_name ? dispatching_classes(singleton, class_name) : ([].freeze)
        if singleton
          running.each do |definition|
            method = singleton_lookup(definition.name, name)
            changes.concat(method_changes(definition, method ? method.method : nil))
          end
        end
        objects =
          if singleton
            [class_type(:Class)].freeze
          elsif class_name
            running.map { |definition| definition.self_type }
          else
            [class_type(:Object)].freeze
          end
        objects.flat_map { |object| @subtyping.ancestors(object).map { |ancestor| ancestor.name } }.uniq.each do |path|
          definition = @definitions.class_definition(path)
          if definition
            changes.concat(method_changes(definition, definition.methods[name]))
          end
        end
        found = changes.uniq.freeze
        @self_called[key] = found
        (found).freeze
      end

      # The fields that a call of the method of the class can change, with the arguments whose fields they are
      private def method_changes(definition, method)
        unless method
          return ::Array.new()
        end
        node = method.node
        parameters = node ? node.parameters : nil
        positions = ::Hash.new()
        if parameters
          requireds = parameters.requireds.map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name : nil }
          (requireds + parameters.optionals.map { |parameter| parameter.name }).each_with_index do |name, index|
            if name
              positions[::Parfe::TypeChecker::SMT.named("?#{name}")] = index
            end
          end
        end
        receiver = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?self".freeze), type: definition.self_type)
        changes = footprint(method, receiver, named_parameters(method), ::Parfe::TypeChecker::Locals.empty(@values)).map do |family, changed|
          ::Parfe::TypeChecker::ChangedField.new(family: family, position: positions[changed])
        end
        owned_changes(definition, method).each { |family| changes << ::Parfe::TypeChecker::ChangedField.new(family: family, position: nil) }
        changes.dup
      end

      # The fields that a call of the method, which is of the class or one that the class inherits, can change: those of
      # its `modifies`, and those of what its receiver and the objects in its `modifies` own
      private def changed_by(definition, method)
        receiver = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?self".freeze), type: definition.self_type)
        footprint(method, receiver, named_parameters(method), ::Parfe::TypeChecker::Locals.empty(@values)).map { |family, _changed| family } + owned_changes(definition, method)
      end

      # The fields of what the receiver of a call of the method, the objects in its `modifies`, and those that it takes
      # own, with the fields of those that it takes
      private def owned_changes(definition, method)
        families = ::Array.new()
        receiver = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?self".freeze), type: definition.self_type)
        parameters = named_parameters(method)
        if changes_whole?(method)
          families.concat(represented(definition.name))
        end
        families.concat(handed_families(parameters))
        changed_objects(method, receiver, parameters, ::Parfe::TypeChecker::Locals.empty(@values)).each do |whole|
          families.concat(owned_families(whole.type))
        end
        families.dup
      end

      # The fields of the objects that were there that `new` can change: those of the `modifies` of `initialize`, without
      # the fields of the new object. `new self` runs the `initialize` of a class that inherits the class of `self`,
      # which changes no more than that of the class.
      private def creation_families(node, context)
        families = ::Array.new()
        type_node = node.type
        created = type_node.is_a?(::Parfe::AST::Types::Self) ? context.self_type : @definitions.resolve(type_node, type_context(context))
        class_name = created.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || created.is_a?(::Parfe::TypeChecker::Types::ClassSingleton) ? created.name : nil
        definition = class_name ? @definitions.class_definition(class_name) : nil
        found = definition ? lookup(definition.self_type, :initialize) : nil
        if definition.nil? || found.nil?
          return families
        end
        method = found.method
        object = ::Parfe::TypeChecker::Bound.new(term: ::Parfe::TypeChecker::SMT.named("?self".freeze), type: definition.self_type)
        parameters = named_parameters(method)
        footprint(method, object, parameters, ::Parfe::TypeChecker::Locals.empty(@values)).each do |family, changed|
          unless changed == object.term
            families << family
          end
        end
        changed_objects(method, object, parameters, ::Parfe::TypeChecker::Locals.empty(@values)).each do |whole|
          unless whole.term == object.term
            families.concat(owned_families(whole.type))
          end
        end
        families.concat(handed_families(parameters))
        families.dup
      end

      # Collects the methods that the code calls: `super` calls the method of the name, of the superclass, on `self`;
      # `a.b += 1` and `xs[i] ||= v` call the methods that read and write; and `&:name` calls the method of the name
      private def collect_called(value, calls, variables, method_name, depth = ::Parfe::TypeChecker::Checker::DEPTH)

        if depth <= 0
          return
        end
        case value
        when ::Parfe::AST::CallNode
          receiver = value.receiver
          named = receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode) || receiver.is_a?(::Parfe::AST::ConstantReadNode) || receiver.is_a?(::Parfe::AST::ConstantPathNode)
          if named && value.arguments.any? { |argument| argument.is_a?(::Parfe::AST::LocalVariableReadNode) && variables.include?(argument.name) }
            calls.given << value
          else
            add_call(receiver, value.name, calls, variables)
          end
        when ::Parfe::AST::SuperNode
          if method_name
            calls.self_names << method_name
          end
        when ::Parfe::AST::CallTargetNode
          add_call(value.receiver, value.name, calls, variables)
          add_call(value.receiver, :"#{value.name}=", calls, variables)
        when ::Parfe::AST::IndexTargetNode
          add_call(value.receiver, :[], calls, variables)
          add_call(value.receiver, :[]=, calls, variables)
        when ::Parfe::AST::BlockArgumentNode
          given = value.expression
          if given.is_a?(::Parfe::AST::SymbolNode)
            calls.names << given.value
          end
        when ::Parfe::AST::NewNode
          calls.creations << value
        end
        case value
        when ::Array
          value.dup.freeze.each { |element| collect_called(element, calls, variables, method_name, depth - 1) }
        when ::Parfe::Location, ::Parfe::AST::DefNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
          nil
        when ::Data
          value.to_h.each_value { |field| collect_called(field, calls, variables, method_name, depth - 1) }
        end
      end

      private def add_call(receiver, name, calls, variables)
        if receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode)
          calls.self_names << name
        elsif receiver.is_a?(::Parfe::AST::LocalVariableReadNode) && variables.include?(receiver.name)
          calls.apart << [receiver.name, name].freeze
        else
          calls.names << name
        end
      end

      # An escaping block and a lambda run after the method, which may have changed the `var` variables and the
      # fields: they start without the facts
      private def escaped(locals)
        changed = ::Array.new()
        locals.variables.each do |name, local|
          if local.kind == :var
            changed << name
          end
        end
        locals.with(facts: [].freeze, heap: {}.freeze, fresh: [].freeze, taken: [].freeze, lent: [].freeze).havoc(changed)
      end
    end
  end
end
