# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # A local variable: its declared type, the type it has where it is read, which branches narrow, and the SMT term of
    # its value. A block parameter that does not escape is `noescape`. `holders` are the instance variables of `self` and
    # the parameters of the method that the object of the representation in the variable is of, as `@rows` of
    # `let row = @rows.fetch(i)`, or nil where the code does not say.
    ::Parfe::TypeChecker::Local = ::Data.define(:kind, :declared, :current, :noescape, :value, :holders); class ::Parfe::TypeChecker::Local; def initialize(kind:, declared:, current:, noescape:, value:, holders: nil) = super(kind: kind, declared: declared, current: current, noescape: noescape, value: value, holders: holders.freeze)







    end

    # The fields that a method has changed where it leaves, by their names: `left` has the versions that they have
    # there, and `unknown` the versions of what they were where the method began for the objects that are not known to
    # have been there or to be created by the method. `making` is whether the method is `initialize`.
    ::Parfe::TypeChecker::Began = ::Data.define(:unknown, :left, :making); class ::Parfe::TypeChecker::Began; def initialize(unknown:, left:, making:) = super(unknown: unknown.freeze, left: left.freeze, making: making)




    end

    # The state at a point of a method: the local variables, the versions of the fields, and the facts that hold there.
    #
    # - `heap` has the current versions of the fields that changed: the others are at their `base` versions.
    # - `receiver` is the SMT name of `self`, whose instance variables are those of `owner`.
    # - `fresh` are the objects created in the method, which it can change without `modifies`.
    # - `taken` are the instance variables of `unique T` of `self` whose objects local variables took: they have no
    #   object until they are assigned. `lent` are those whose objects a method is changing in place, in its block.
    # - `written` are the fields that changed, each with the object that it changed for, or nil for any object.
    # - `unassigned` are the instance variables of `self` that `initialize` has not assigned yet, and `:super` until
    #   it calls `super`, which assigns those of the superclasses.
    # - `values` names the new values.
    # - `began` is of the state where a method began as the formulas of the state where it leaves read it, and nil of
    #   another state.
    # - `ghosts` are the variables of `∀` of the postconditions of the method, values that the body does not know, which
    #   only its formulas read.
    ::Parfe::TypeChecker::Locals = ::Data.define(:variables, :heap, :facts, :values, :receiver, :owner, :fresh, :taken, :lent, :written, :unassigned, :began, :ghosts); class ::Parfe::TypeChecker::Locals; def initialize(variables:, heap:, facts:, values:, receiver: nil, owner: nil, fresh:, taken: [].freeze, lent: [].freeze, written: [].freeze, unassigned: [].freeze, began: nil, ghosts: {}.freeze) = super(variables: variables.freeze, heap: heap.freeze, facts: facts.freeze, values: values, receiver: receiver.freeze, owner: owner.freeze, fresh: fresh.freeze, taken: taken.freeze, lent: lent.freeze, written: written.freeze, unassigned: unassigned.freeze, began: began, ghosts: ghosts.freeze)















      def self.empty(values)
        ::Parfe::TypeChecker::Locals.new(variables: {}.freeze, heap: {}.freeze, facts: [].freeze, values: values, receiver: nil, owner: nil, fresh: [].freeze)
      end

      def get(name)
        variables[name]
      end

      def declare(name, kind, declared)
        declare_value(name, kind, declared, ::Parfe::TypeChecker::SMT.named(values.fresh(name.to_s, declared)))
      end

      # A variable whose value is the term
      def declare_value(name, kind, declared, value)
        local = ::Parfe::TypeChecker::Local.new(kind: kind, declared: declared, current: declared, noescape: false, value: value)
        with(variables: variables.merge({ name => local }.freeze))
      end

      # A block parameter that does not escape
      def declare_block(name, declared)
        local = ::Parfe::TypeChecker::Local.new(kind: :let, declared: declared, current: declared, noescape: true, value: ::Parfe::TypeChecker::SMT.named(values.fresh(name.to_s, declared)))
        with(variables: variables.merge({ name => local }.freeze))
      end

      # The variable has `current` until it is assigned again
      def narrow(name, current)
        local = variables[name]
        local ? with(variables: variables.merge({ name => local.with(current: current) }.freeze)) : self
      end

      # The variable is assigned the value
      def assign(name, current, value)
        local = variables[name]
        local ? with(variables: variables.merge({ name => local.with(current: current, value: value, holders: nil) }.freeze)) : self
      end

      # The object of the representation in the variable is of the instance variables and the parameters
      def held(name, holders); holders.freeze
        local = variables[name]
        local && holders ? with(variables: variables.merge({ name => local.with(holders: holders) }.freeze)) : self
      end

      # The variables have their declared types and unknown values again, as after a loop or a block that can assign
      # them
      def reset(names)
        reset_variables = variables.dup
        names.each do |name|
          local = variables[name]
          if local
            reset_variables[name] = local.with(current: local.declared, value: ::Parfe::TypeChecker::SMT.named(values.fresh(name.to_s, local.declared)), holders: nil)
          end
        end
        with(variables: reset_variables)
      end

      # The variables have unknown values, and keep their types
      def havoc(names)
        havoced = variables.dup
        names.each do |name|
          local = variables[name]
          if local
            havoced[name] = local.with(value: ::Parfe::TypeChecker::SMT.named(values.fresh(name.to_s, local.current)), holders: nil)
          end
        end
        with(variables: havoced)
      end

      # The current version of the field
      def version(family)
        (heap[family] || values.base(family)).freeze
      end

      # The value of the field of the object. Where a method began, as the formulas of the state where it leaves read
      # it, a field that the method has changed has the value that it had for an object that was there, and the value
      # that it has where the method leaves for an object that the method created; for another object, which can be
      # either, it is of a version that no fact is of.
      def read(family, object)
        beginning = began
        unknown_function = beginning ? beginning.unknown[family] : nil
        left = beginning ? beginning.left[family] : nil
        if unknown_function.nil? || left.nil? || values.old?(object, beginning.making)
          ::Parfe::TypeChecker::SMT.apply(version(family), [object].freeze)
        elsif object.is_a?(::Parfe::TypeChecker::SMT::Name) && values.made?(object.name)
          ::Parfe::TypeChecker::SMT.apply(left, [object].freeze)
        else
          ::Parfe::TypeChecker::SMT.apply(unknown_function, [object].freeze)
        end
      end

      # The family of an instance variable of `self`
      def own_family(name)
        path = owner
        path ? ("#{path.join("::".freeze)}#{name}").freeze : (nil).freeze
      end

      # The value of an instance variable of `self`
      def field(name)
        family = own_family(name)
        object = receiver
        family && object ? read(family, ::Parfe::TypeChecker::SMT.named(object)) : nil
      end

      # A new version of the field, which changes only for the object when it is given, and for any object otherwise.
      # Its values are of the type, with the values of the version before it.
      def update(family, object, subject); family.freeze
        previous = version(family)
        found = values.version(previous)
        version_type = found ? ::Parfe::TypeChecker::Types.union([found.type, subject].freeze) : subject
        updated = values.fresh_version(family, version_type)
        if lacking?(family)
          values.declare_stale(updated)
        end
        present = written.any? { |written_family, written_object| written_family == family && written_object == object }
        changed = with(heap: heap.merge({ family => updated }.freeze), written: present ? written : written + [[family, object].freeze].freeze)
        object ? changed.assume(::Parfe::TypeChecker::SMT.apply("=frame".freeze, [::Parfe::TypeChecker::SMT.named(updated), ::Parfe::TypeChecker::SMT.named(previous), object].freeze)) : changed
      end

      # Whether the field is of an instance variable of `self` whose object a local variable took: what the versions
      # of the field that are made meanwhile have for `self` is not an object of the instance variable
      def lacking?(family)
        taken.any? { |name| own_family(name) == family }
      end

      # The instance variable of `self` is assigned the value
      def assign_field(name, value, subject)
        family = own_family(name)
        object = receiver
        unless family && object
          return self
        end
        found = values.family(family)
        updated = found && found.mutable ? update(family, ::Parfe::TypeChecker::SMT.named(object), subject) : self
        updated.assume(::Parfe::TypeChecker::SMT.equality(updated.read(family, ::Parfe::TypeChecker::SMT.named(object)), value))
      end

      # The instance variables of `self` have unknown values of their types
      def havoc_fields(names)
        current = self
        object = receiver
        names.each do |name|
          family = own_family(name)
          found = family ? values.family(family) : nil
          if family && object && found && found.mutable
            current = current.update(family, ::Parfe::TypeChecker::SMT.named(object), found.type)
          end
        end
        current
      end

      # The fields have unknown values for any object
      def havoc_families(names)
        current = self
        names.each do |name|
          found = values.family(name)
          if found && found.mutable
            current = current.update(name, nil, found.type)
          end
        end
        current
      end

      # The fields have unknown values for any object after the block of the method has run, which `written` says once
      def call_block(names)
        present = written.any? { |written_family, written_object| written_family == "yield".freeze && written_object.nil? }
        havoc_families(names).with(written: present ? written : written + [["yield".freeze, nil].freeze].freeze)
      end

      # The fields have unknown values for the objects that the receiver of a call can own, and keep them for the
      # others, which `kept` tells: the receiver and what the types at the call say about the owners of the objects
      def forget_families(names, kept)
        current = self
        names.each do |name|
          found = values.family(name)
          if found && found.mutable
            previous = current.version(name)
            forgotten = current.update(name, nil, found.type)
            versions = [::Parfe::TypeChecker::SMT.named(forgotten.version(name)), ::Parfe::TypeChecker::SMT.named(previous)].freeze
            current = forgotten.assume(::Parfe::TypeChecker::SMT.apply("=kept".freeze, versions + kept))
          end
        end
        current
      end

      # A new version of the field, which changes only for the object, one that the receiver of a call owns: the objects
      # that the receiver cannot own, which `kept` tells, keep the field also where they are not known from the object
      def update_owned(family, object, subject, kept); family.freeze
        updated = update(family, object, subject)
        versions = [::Parfe::TypeChecker::SMT.named(updated.version(family)), ::Parfe::TypeChecker::SMT.named(version(family))].freeze
        updated.assume(::Parfe::TypeChecker::SMT.apply("=kept".freeze, versions + kept))
      end

      def assume(fact)
        ::Parfe::TypeChecker::SMT.true?(fact) ? self : with(facts: facts + [fact].freeze)
      end

      def created(object); object.freeze
        with(fresh: self.fresh + [object].freeze)
      end

      # Whether the value is of an object that the method created, which it changes without `modifies`
      def created?(value)
        value.is_a?(::Parfe::TypeChecker::SMT::Name) && self.fresh.include?(value.name)
      end

      # A local variable takes the object of the instance variable
      def take(name)
        taken.include?(name) ? self : with(taken: taken + [name].freeze)
      end

      # The instance variable is assigned, and has an object again
      def give_back(name)
        taken.include?(name) ? with(taken: taken - [name].freeze) : self
      end

      # `initialize` has assigned the instance variable, or has called `super` for `:super`
      def assigned(name)
        unassigned.include?(name) ? with(unassigned: unassigned - [name].freeze) : self
      end

      # A method changes the object of the instance variable in place, and has it until it returns
      def lend(name)
        lent.include?(name) ? self : with(lent: lent + [name].freeze)
      end

      # The method that changes the object of the instance variable has returned
      def return_lent(name)
        lent.include?(name) ? with(lent: lent - [name].freeze) : self
      end

      # The variables of both, after two branches meet. A variable declared in one branch is gone. A variable or a field
      # with a different value in each branch has a new value, which is the value of the branch: the facts after the
      # branches are the facts before them, and the facts of one branch or the other. The value of an object that each
      # branch created is one that the method created. An instance variable whose object one branch took has no object,
      # and one that one branch did not assign is not assigned.
      def join(other)
        common = common_facts(other)
        mine = facts.drop(common)
        theirs = other.facts.drop(common)
        joined = ::Hash.new()
        created = ::Array.new()
        variables.each do |name, local|
          other_local = other.variables[name]
          if other_local
            # Most variables have the same type in both branches
            joined_type = local.current.equal?(other_local.current) ? local.current : ::Parfe::TypeChecker::Types.union([local.current, other_local.current].freeze)
            value = local.value
            if local.value != other_local.value
              merged = ::Parfe::TypeChecker::SMT.named(values.fresh(name.to_s, joined_type))
              mine << ::Parfe::TypeChecker::SMT.equality(merged, local.value)
              theirs << ::Parfe::TypeChecker::SMT.equality(merged, other_local.value)
              value = merged
              if created?(local.value) && other.created?(other_local.value)
                created << merged.name
              end
            end
            joined[name] = local.with(current: joined_type, value: value, holders: local.holders == other_local.holders ? local.holders : nil)
          end
        end
        joined_heap = ::Hash.new()
        (heap.keys + other.heap.keys).uniq.each do |family|
          version = version(family)
          other_version = other.version(family)
          if version == other_version
            joined_heap[family] = version
          else
            found = values.version(version)
            other_found = other.values.version(other_version)
            merged_type = ::Parfe::TypeChecker::Types.union([found ? found.type : ::Parfe::TypeChecker::Types::Unknown.new(), other_found ? other_found.type : ::Parfe::TypeChecker::Types::Unknown.new()].freeze)
            merged = values.fresh_version(family, merged_type)
            if lacking?(family) || other.lacking?(family)
              values.declare_stale(merged)
            end
            mine << ::Parfe::TypeChecker::SMT.apply("=same".freeze, [::Parfe::TypeChecker::SMT.named(merged), ::Parfe::TypeChecker::SMT.named(version)].freeze)
            theirs << ::Parfe::TypeChecker::SMT.apply("=same".freeze, [::Parfe::TypeChecker::SMT.named(merged), ::Parfe::TypeChecker::SMT.named(other_version)].freeze)
            joined_heap[family] = merged
          end
        end
        fact = ::Parfe::TypeChecker::SMT.disjunction([::Parfe::TypeChecker::SMT.conjunction(mine), ::Parfe::TypeChecker::SMT.conjunction(theirs)].freeze)
        with(
          variables: joined, heap: joined_heap, facts: facts.take(common) + (::Parfe::TypeChecker::SMT.true?(fact) ? [].freeze : [fact].freeze), fresh: (self.fresh + other.fresh + created).uniq,
          taken: (taken + other.taken).uniq, lent: (lent + other.lent).uniq, written: (written + other.written).uniq,
          unassigned: (unassigned + other.unassigned).uniq
        )
      end

      # The number of the facts that both have from before the branches
      private def common_facts(other)
        count = 0
        limit = [facts.size, other.facts.size].freeze.min || 0
        while count < limit && facts.fetch(count).equal?(other.facts.fetch(count))

          count += 1
        end
        count
      end
    end

    # The type of an expression, the variables after it, and the SMT term of its value when the checker knows it.
    # `variable` is the local variable of a new object that the value is: the variable where it is read, and the
    # result of a method that returns `self` of it, which is not another new object.
    ::Parfe::TypeChecker::Typed = ::Data.define(:type, :locals, :value, :variable); class ::Parfe::TypeChecker::Typed; def initialize(type:, locals:, value: nil, variable: nil) = super(type: type, locals: locals, value: value, variable: variable)
    end

    # The type of a condition, the variables after it is true and after it is false, and the SMT term of its value when
    # the checker knows it
    ::Parfe::TypeChecker::Condition = ::Data.define(:type, :truthy, :falsy, :value); class ::Parfe::TypeChecker::Condition; def initialize(type:, truthy:, falsy:, value: nil) = super(type: type, truthy: truthy, falsy: falsy, value: value)
    end

    # The parts of an interpolation, as `"a#{b}c"`: the variables after them, and for each part the characters that are
    # written or what the expression gives, nil of a part that is neither
    ::Parfe::TypeChecker::Interpolated = ::Data.define(:locals, :pieces); class ::Parfe::TypeChecker::Interpolated; def initialize(locals:, pieces:) = super(locals: locals, pieces: pieces.freeze)
    end
  end
end
