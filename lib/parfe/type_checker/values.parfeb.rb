# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # A field of the objects of a class, which is a function from the objects to the values: `Shop::Cart@state` of an
    # instance variable, and `Shop::Book.title` of a field of `data`. A field that does not change has one version, and
    # a `var` instance variable has a version for each change.
    ::Parfe::TypeChecker::Family = ::Data.define(:name, :type, :mutable); class ::Parfe::TypeChecker::Family; def initialize(name:, type:, mutable:) = super(name: name.freeze, type: type, mutable: mutable)
    end

    # A version of a field, whose values are of the type
    ::Parfe::TypeChecker::Version = ::Data.define(:family, :type); class ::Parfe::TypeChecker::Version; def initialize(family:, type:) = super(family: family.freeze, type: type)
    end

    # The SMT names of the values and of the fields in the checked code, with their types and the names in the source
    # that errors show. The objects of a check share it, and what it adds is not seen by the contracts: its tables
    # are shared tables, so its methods have no `modifies`.
    class Values















      def initialize
        @counter = ::Parfe::Shared::Counter.new()
        @types = ::Parfe::Shared::Table.new()
        @labels = ::Parfe::Shared::Table.new()
        @families = ::Parfe::Shared::Table.new()
        @versions = ::Parfe::Shared::Table.new()
        @observers = ::Parfe::Shared::Table.new()
        # The numbers of the names of the values and of the versions, in the order they are made, and the names of the
        # new objects
        @stamps = ::Parfe::Shared::Table.new()
        @created = ::Parfe::Shared::Table.new()
        @literals = ::Parfe::Shared::Table.new()
        # The names of `self` in `initialize`
        @initializing = ::Parfe::Shared::Table.new()
        # The numbers of the versions of each field, the number at the entry of the method that is checked, and the
        # fields that the values of the names are taken from
        @history = ::Parfe::Shared::Table.new()
        @entered = ::Parfe::Shared::Counter.new()
        @taken = ::Parfe::Shared::Table.new()
        # The versions that are made while a local variable has the object of their instance variable of `self`
        @stale = ::Parfe::Shared::Table.new()
      end

      # A method is checked from here: the names and the versions before are of other methods
      def enter
        @entered.set(@counter.value)
      end

      # The number of the last name
      def count
        @counter.value
      end

      # The names after the number are used no more, as those of a query that Z3 does not answer, and the next names
      # have their numbers
      def forget_after(number)
        @counter.set(number)
      end

      def declare_family(family)
        unless @families.key?(family.name)
          @families[family.name] = family
          @versions[base(family.name)] = ::Parfe::TypeChecker::Version.new(family: family.name, type: family.type)
          @stamps[base(family.name)] = 0
        end
      end

      def family(name)
        @families[name]
      end

      # The version of the states of the frozen objects of the class, which is one, as they do not change
      def frozen_version(family)
        version = "#{family}frozen".freeze
        unless @versions.key?(version)
          @versions[version] = ::Parfe::TypeChecker::Version.new(family: family.dup.freeze, type: ::Parfe::TypeChecker::Types::Unknown.new())
        end
        (version).freeze
      end

      def frozen_version?(name)
        name.end_with?("#frozen".freeze)
      end

      # The version of the field where a method began, as the formulas of the state where it leaves read it without
      # `′`: no fact is of it but what a proof of them is given. Its values are of the type.
      def old_version(family, subject)
        version = "#{family}.old".freeze
        @versions[version] = ::Parfe::TypeChecker::Version.new(family: family.dup.freeze, type: subject)
        (version).freeze
      end

      def old_version?(name)
        name.end_with?(".old".freeze)
      end

      # The fields that change
      def mutable_families
        @families.values.select { |family| family.mutable }.map { |family| family.name }
      end

      # An observer of the state of an object, as `Array#size`, which is a function from the states to the values of
      # the type
      def declare_observer(name, subject)
        @observers[name] = subject
      end

      def observer(name)
        @observers[name]
      end

      # The version of the field at the entry of a method, or the only one of a field that does not change
      def base(name)
        found = @families[name]
        found && !found.mutable ? (found.name).freeze : ("#{name}.0".freeze).freeze
      end

      # A new version of a field
      def fresh_version(name, subject)
        number = @counter.count_up
        version = "#{name}.#{number}".freeze
        @versions[version] = ::Parfe::TypeChecker::Version.new(family: name.dup.freeze, type: subject)
        @stamps[version] = number
        @history[name] = ((@history[name] || ([].freeze)) + [number].freeze).freeze
        (version).freeze
      end

      # Whether the version is the one of its field just before the version or the name of the number is made: it is
      # made before, and the code that is checked between them makes no other version of the field. The code is
      # checked in the order it runs, but for the branches, so it can be the one when this is false.
      def current?(name, time)
        found = @versions[name]
        made = @stamps[name]
        unless found && made
          return false
        end
        entered = @entered.value
        from = made > entered ? made : entered
        stamps = @history[found.family] || ([].freeze)
        made < time && stamps.none? { |stamp| from < stamp && stamp < time }
      end

      # The version is made while a local variable has the object of its instance variable of `self`, which the
      # instance variable does not have then: the local variable can have given it to another place
      def declare_stale(name)
        @stale[name] = true
      end

      def stale?(name)
        @stale.key?(name)
      end

      def version(name)
        @versions[name]
      end

      # A new name of a value of the type
      def fresh(label, subject)
        number = @counter.count_up
        name = "#{label}.#{number}".freeze
        @types[name] = subject
        @labels[name] = label.dup.freeze
        @stamps[name] = number
        (name).freeze
      end

      # The number of the name of a value or of a version, which is larger than the numbers of the names made before
      # it. The version of a field at the entry of a method, and the only one of a field that does not change, are 0.
      # It is nil for another name.
      def stamp(name)
        @stamps[name]
      end

      # The name is of a value that is there at the entry of the method, as the versions of the fields there: `self`
      # and the parameters
      def declare_entry(name)
        @stamps[name] = 0
      end

      # The name is of the object that a variable takes from the instance variable of `unique T` of the field
      def declare_taken(name, family)
        @taken[name] = family.dup.freeze
      end

      def taken_from(name)
        (@taken[name]).freeze
      end

      # The name is of a new object: one that the code creates where the name is made, which is not any value that was
      # there before it
      def declare_created(name)
        @created[name] = true
      end

      def created?(name)
        @created.key?(name)
      end

      # The object of the name can be one that was there before, as a literal that is frozen where it is written, which
      # Ruby makes once
      def forget_created(name)
        @created.delete(name)
      end

      # The name is of the string of a literal, which is a new object or one that does not change
      def declare_literal(name)
        @literals[name] = true
      end

      def literal?(name)
        @literals.key?(name)
      end

      # Whether the name is of an object that the method creates, or of one that has not changed since the method began:
      # its state where the method leaves is the one that a caller reads of it after the call
      def made?(name)
        @created.key?(name) || @literals.key?(name)
      end

      # Whether the value of the term was there where the method began, so that it is not an object that the method
      # creates: `self` and a parameter, what a field had then for such an object, as a field that does not change has,
      # and an element of what a sequence was then. `making` is whether the method is `initialize`, which gives the
      # fields that do not change their values.
      def old?(term, making)

        case term
        when ::Parfe::TypeChecker::SMT::Name
          @stamps[term.name] == 0
        when ::Parfe::TypeChecker::SMT::Apply
          inner = term.arguments[0]
          unless inner && old?(inner, making)
            return false
          end
          if term.function == "seq.nth".freeze || term.function == "seq.of".freeze
            return true
          end
          found = @versions[term.function]
          field = found ? @families[found.family] : nil
          if @observers.key?(term.function)
            true
          elsif found && field
            field.mutable ? @stamps[term.function] == 0 : !making
          else
            false
          end
        else
          false
        end
      end

      # The name is of `self` in `initialize`, which is making the object: its fields that do not change get their
      # values in the method
      def declare_initializing(name)
        @initializing[name] = true
      end

      def initializing?(name)
        @initializing.key?(name)
      end

      def type_of(name)
        @types[name]
      end

      def label(name)
        (@labels[name]).freeze
      end
    end
  end
end
