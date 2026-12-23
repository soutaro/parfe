# frozen_string_literal: true

# Takes the place of `rbs/namespace` and `rbs/type_name` of the gem: the classes of the port, and what the callers of
# the gem expect of them that Parfe does not write. A namespace has the type name of its module, and a type name its
# namespace, so the two are in one file. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class Namespace
    # What the gem keeps of a namespace, so that it is not computed again
    module Memo
      attr_reader :path, :hash

      def initialize(type_name:, absolute:)
        @path = type_name ? [*type_name.namespace.path, type_name.name].freeze : [].freeze
        @hash = [type_name, absolute].hash
        super
      end

      def ==(other)
        equal?(other) || (other.is_a?(Namespace) && hash == other.hash && super)
      end

      alias eql? ==

      # Without a block, an enumerator
      def ascend(&block)
        block ? super : enum_for(:ascend)
      end

      # `Marshal` does not load a frozen object with more than its fields
      def _dump(_level)
        Marshal.dump([path, absolute])
      end
    end

    # The namespaces are interned, as those of the gem are: `Namespace[]` gives one object for the same names, and so
    # does `new` with the fields of the port, which its methods call. The parser calls `Namespace[]` for each name that
    # it reads, so it looks in the tables first.
    module Interning
      LOCK = Mutex.new
      private_constant :LOCK

      # `Namespace.new(path:, absolute:)` of the gem makes an object of its own
      def new(absolute:, path: nil, type_name: nil)
        return self[path, absolute].dup if path
        return absolute ? ROOT : EMPTY unless type_name
        outer = type_name.namespace
        last = type_name.name
        found = INTERNED.dig(outer, last)
        return found if found
        type_name = TypeName[self[outer.path, outer.absolute], last]
        LOCK.synchronize do
          (INTERNED[type_name.namespace] ||= {})[last] ||= super(type_name: type_name, absolute: absolute)
        end
      end

      # Any value is whether it is absolute
      def [](path, absolute)
        namespace = absolute ? ROOT : EMPTY
        path.each { |name| namespace = INTERNED.dig(namespace, name) || (return super(path, absolute ? true : false)) }
        namespace
      end

      def _load(string)
        self[*Marshal.load(string)]
      end
    end

    prepend Memo
    ROOT = new(type_name: nil, absolute: true)
    EMPTY = new(type_name: nil, absolute: false)
    # The namespaces by the ones around them, and then by their last names
    INTERNED = {}
    private_constant :ROOT, :EMPTY, :INTERNED
    singleton_class.prepend Interning
  end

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
