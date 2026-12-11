module Roupe
  module TypeChecker
    # A field of the objects of a class, which is a function from the objects to the values: `Shop::Cart@state` of an
    # instance variable, and `Shop::Book.title` of a field of `data`. A field that does not change has one version, and
    # a `var` instance variable has a version for each change.
    Family = ::Data.define(:name, :type, :mutable)

    # A version of a field, whose values are of the type
    Version = ::Data.define(:family, :type)

    # The SMT names of the values and of the fields in the checked code, with their types and the names in the source
    # that errors show
    class Values
      def initialize
        @counter = 0
        @types = {}
        @labels = {}
        @families = {}
        @versions = {}
        @observers = {}
      end

      # The registry is shared, and what it adds is not seen by the contracts
      def declare_family(family)
        unless @families.key?(family.name)
          @families[family.name] = family
          @versions[base(family.name)] = ::Roupe::TypeChecker::Version.new(family: family.name, type: family.type)
        end
      end

      def family(name)
        @families[name]
      end

      # The version of the states of the frozen objects of the class, which is one, as they do not change
      def frozen_version(family)
        version = "#{family}frozen"
        unless @versions.key?(version)
          @versions[version] = ::Roupe::TypeChecker::Version.new(family: family, type: ::Roupe::TypeChecker::Types::Unknown.new)
        end
        version
      end

      def frozen_version?(name)
        name.end_with?("#frozen")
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
        found && !found.mutable ? name : "#{name}.0"
      end

      # A new version of a field
      def fresh_version(name, subject)
        version = "#{name}.#{@counter += 1}"
        @versions[version] = ::Roupe::TypeChecker::Version.new(family: name, type: subject)
        version
      end

      def version(name)
        @versions[name]
      end

      # A new name of a value of the type
      def fresh(label, subject)
        name = "#{label}.#{@counter += 1}"
        @types[name] = subject
        @labels[name] = label
        name
      end

      def type_of(name)
        @types[name]
      end

      def label(name)
        @labels[name]
      end
    end
  end
end
