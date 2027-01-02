# frozen_string_literal: true

# Takes the place of `rbs/subtractor` of the gem: the subtraction of the port, with the declarations, the environment,
# and the contexts as the callers of the gem give them. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class Subtractor
    # The names that Ruby makes of the name of an attribute, which the proofs trust to be of the name only
    class Symbols
      def writer(name) = :"#{name}="

      def variable(name) = :"@#{name}"
    end

    module Port
      def initialize(minuend, subtrahend)
        @minuend = minuend
        super(subtrahend.names, Symbols.new)
      end

      # A new array of the declarations that are left, as the gem gives. `context` is `[outer, name]` of the names that
      # are written of the classes and the modules around the declarations, or nil. The gem raises for what is not a
      # declaration of a file of RBS, which the port is not given.
      def call(minuend = @minuend, context: nil)
        minuend.each { |decl| raise "unknown decl: #{decl.class}" unless decl.is_a?(AST::Declarations::Base) }
        subtract(minuend.to_a.dup, Port.around(context)).dup
      end

      def self.around(context)
        context && Around.new(outer: around(context[0]), name: context[1] || raise)
      end
    end

    prepend Port
  end
end
