# frozen_string_literal: true

# Takes the place of `rbs/ast/type_param` of the gem: the class of the port, with what the callers of the gem expect of
# it and Parfe does not write

require_relative "../substitution"

module RBS
  module AST
    class TypeParam
      # `TypeParam.new` of the gem takes the bounds as `upper_bound` and `lower_bound`, and any value as `unchecked`.
      # The extension calls `initialize`, and not `new`.
      module Bounds
        def initialize(name:, variance:, location:, upper_bound: nil, lower_bound: nil, upper_bound_type: upper_bound, lower_bound_type: lower_bound, default_type: nil, unchecked: false)
          super(
            name: name,
            variance: variance,
            upper_bound_type: upper_bound_type,
            lower_bound_type: lower_bound_type,
            default_type: default_type,
            location: location,
            unchecked: unchecked ? true : false
          )
        end
      end

      prepend Bounds

      # `unchecked!` of the gem takes any value
      module Unchecked
        def unchecked!(value = true)
          super(value ? true : false)
        end
      end

      prepend Unchecked

      def to_json(state = nil)
        {
          name: name,
          variance: variance,
          unchecked: unchecked?,
          location: location,
          upper_bound: upper_bound_type,
          lower_bound: lower_bound_type,
          default_type: default_type
        }.to_json(state)
      end
    end
  end
end
