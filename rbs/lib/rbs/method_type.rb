# frozen_string_literal: true

# Takes the place of `rbs/method_type` of the gem: the class of the port, with what the callers of the gem expect of it
# and Parfe does not write

require_relative "ast/type_param"

module RBS
  class MethodType
    prepend Types::NewSet

    # `each_type` without a block
    module Enumerator
      def each_type(&block)
        block ? super : enum_for(:each_type)
      end
    end

    prepend Enumerator

    # The method type with other values of the fields that are given
    def update(**fields)
      with(**fields)
    end

    def to_json(state = nil)
      { type_params: type_params, type: type, block: block, location: location }.to_json(state)
    end
  end
end
