# frozen_string_literal: true

# Takes the place of `rbs/namespace` of the gem: the class of the port, and what the callers of the gem expect of it that
# Parfe does not write. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class Namespace
    # What the gem keeps of a namespace, so that it is not computed again
    module Memo
      attr_reader :path, :hash

      def initialize(outer:, last:, absolute:)
        @path = outer ? [*outer.path, last].freeze : [].freeze
        @hash = [outer, last, absolute].hash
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
      def new(absolute:, path: nil, outer: nil, last: nil)
        return self[path, absolute].dup if path
        return absolute ? ROOT : EMPTY unless outer
        found = INTERNED.dig(outer, last)
        return found if found
        outer = self[outer.path, outer.absolute]
        LOCK.synchronize { (INTERNED[outer] ||= {})[last] ||= super(outer: outer, last: last, absolute: absolute) }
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
    ROOT = new(outer: nil, last: nil, absolute: true)
    EMPTY = new(outer: nil, last: nil, absolute: false)
    # The namespaces by the ones around them, and then by their last names
    INTERNED = {}
    private_constant :ROOT, :EMPTY, :INTERNED
    singleton_class.prepend Interning
  end
end
