# shareable_constant_value: literal

module Parfe
  module AST
    module Types
      def self.freezing?(ty)

        case ty
        when ::Parfe::AST::Types::Name
          ty.ownership == :frozen
        when ::Parfe::AST::Types::Optional
          freezing?(ty.type)
        when ::Parfe::AST::Types::Union
          ty.types.any? { |member| freezing?(member) }
        when ::Parfe::AST::Types::Refinement
          freezing?(ty.type)
        else
          false
        end
      end

      def self.nilable?(ty)

        case ty
        when ::Parfe::AST::Types::Optional, ::Parfe::AST::Types::Nil
          true
        when ::Parfe::AST::Types::Union
          ty.types.any? { |member| nilable?(member) }
        when ::Parfe::AST::Types::Refinement
          nilable?(ty.type)
        when ::Parfe::AST::Types::Difference
          nilable?(ty.type) && !nilable?(ty.removed)
        else
          false
        end
      end
    end
  end
end
