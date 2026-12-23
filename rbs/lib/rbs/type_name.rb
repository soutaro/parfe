# frozen_string_literal: true

# Takes the place of `rbs/type_name` of the gem, as `rbs/namespace` does of its own

require_relative "namespace"

module RBS
  class TypeName
    module Memo
      attr_reader :hash

      def initialize(namespace:, name:, kind:)
        @hash = [namespace, name].hash
        super
      end

      def ==(other)
        equal?(other) || (other.is_a?(TypeName) && hash == other.hash && super)
      end

      alias eql? ==

      def to_json(state = nil)
        to_s.to_json(state)
      end

      def _dump(_level)
        Marshal.dump([namespace, name])
      end
    end

    module Interning
      LOCK = Mutex.new
      private_constant :LOCK

      # `TypeName.new(namespace:, name:)` of the gem makes an object of its own
      def new(namespace:, name:, kind: nil)
        return self[namespace, name].dup unless kind
        found = INTERNED.dig(namespace, name)
        return found if found
        namespace = Namespace[namespace.path, namespace.absolute]
        LOCK.synchronize { (INTERNED[namespace] ||= {})[name] ||= super(namespace: namespace, name: name, kind: kind) }
      end

      def [](namespace, name)
        INTERNED.dig(namespace, name) || super
      end

      def _load(string)
        self[*Marshal.load(string)]
      end
    end

    # The type names by their namespaces, and then by their names
    INTERNED = {}
    private_constant :INTERNED
    prepend Memo
    singleton_class.prepend Interning
  end
end
