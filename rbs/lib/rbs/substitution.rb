# frozen_string_literal: true

# Takes the place of `rbs/substitution` of the gem: the class of the port, with the hash of the types and the block of
# `build`, which the callers of the gem expect

require_relative "types"

module RBS
  class Substitution
    attr_reader :mapping

    # `Substitution.build` of the gem gives its block each type, and takes what the block gives
    module Blocks
      def build(variables, types, instance_type: nil, class_type: nil, &block)
        super(variables, block ? types.map(&block) : types, instance_type: instance_type, class_type: class_type)
      end
    end

    singleton_class.prepend Blocks
  end
end
