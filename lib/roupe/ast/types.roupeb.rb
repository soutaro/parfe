# shareable_constant_value: literal

module Roupe
  module AST
    module Types
      def self.freezing?(ty)

        case ty
        when ::Roupe::AST::Types::Name
          ty.ownership == :frozen
        when ::Roupe::AST::Types::Optional
          freezing?(ty.type)
        when ::Roupe::AST::Types::Union
          ty.types.any? { |member| freezing?(member) }
        when ::Roupe::AST::Types::Refinement
          freezing?(ty.type)
        else
          false
        end
      end

      def self.nilable?(ty)

        case ty
        when ::Roupe::AST::Types::Optional, ::Roupe::AST::Types::Nil
          true
        when ::Roupe::AST::Types::Union
          ty.types.any? { |member| nilable?(member) }
        when ::Roupe::AST::Types::Refinement
          nilable?(ty.type)
        when ::Roupe::AST::Types::Difference
          nilable?(ty.type) && !nilable?(ty.removed)
        else
          false
        end
      end
    end
  end
end
