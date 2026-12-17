# shareable_constant_value: literal

module Roupe
  module AST
    # The syntax of types
    module Types
      # A type



      # `Integer`, `::Shop::Order`, `Array⟨T⟩`, `cents`, and type variables. `path` is the Symbols of the names, and
      # `ownership` is `:own`, `:view`, `:fresh`, `:unique`, or `:frozen` of `own Counter`, `view ClassDefinition`,
      # `fresh Definitions`, `unique Buffer`, and `frozen Array⟨Symbol⟩`.
      ::Roupe::AST::Types::Name = ::Data.define(:path, :absolute, :arguments, :ownership, :location); class ::Roupe::AST::Types::Name; def initialize(path:, absolute:, arguments:, ownership: nil, location:) = super(path: path.freeze, absolute: absolute, arguments: arguments.freeze, ownership: ownership, location: location)






      end

      # `String?`
      ::Roupe::AST::Types::Optional = ::Data.define(:type, :location); class ::Roupe::AST::Types::Optional
      end

      # `Circle | Rect`
      ::Roupe::AST::Types::Union = ::Data.define(:types, :location); class ::Roupe::AST::Types::Union; def initialize(types:, location:) = super(types: types.freeze, location: location)
      end

      # `ty ∖ (Union | Bottom)`: the members of `type` without those of `removed`
      ::Roupe::AST::Types::Difference = ::Data.define(:type, :removed, :location); class ::Roupe::AST::Types::Difference
      end

      # `[A, B]`
      ::Roupe::AST::Types::Tuple = ::Data.define(:types, :location); class ::Roupe::AST::Types::Tuple; def initialize(types:, location:) = super(types: types.freeze, location: location)
      end

      # `{ name: String, age: Integer }`
      ::Roupe::AST::Types::Record = ::Data.define(:fields, :location); class ::Roupe::AST::Types::Record; def initialize(fields:, location:) = super(fields: fields.freeze, location: location)
      end

      # `name: String` in a record type
      ::Roupe::AST::Types::RecordField = ::Data.define(:name, :type, :location); class ::Roupe::AST::Types::RecordField
      end

      # `{ n :: Integer where n ≥ 0 }`, the values of `type` of which `formula` holds. `@balance :: Integer where
      # @balance ≥ 0` of an instance variable and `price :: Integer where price ≥ 0` of a field of `data` have the
      # refinement as their type, whose `name` is the instance variable or the field.
      ::Roupe::AST::Types::Refinement = ::Data.define(:name, :type, :formula, :location); class ::Roupe::AST::Types::Refinement





      end

      # `λ(T, U) → V`, `λ(T) [self: B] → V`, `λ(T) → U raises E`
      ::Roupe::AST::Types::Function = ::Data.define(:parameters, :self_type, :return_type, :raises, :location); class ::Roupe::AST::Types::Function; def initialize(parameters:, self_type: nil, return_type:, raises:, location:) = super(parameters: parameters.freeze, self_type: self_type, return_type: return_type, raises: raises.freeze, location: location)






      end

      # `:paid`, `"foo"`, `1`, `true`, `false`
      ::Roupe::AST::Types::Literal = ::Data.define(:value, :location); class ::Roupe::AST::Types::Literal; def initialize(value:, location:) = super(value: value.freeze, location: location)
      end

      ::Roupe::AST::Types::Bool = ::Data.define(:location); class ::Roupe::AST::Types::Bool
      end
      ::Roupe::AST::Types::Void = ::Data.define(:location); class ::Roupe::AST::Types::Void
      end
      ::Roupe::AST::Types::Unknown = ::Data.define(:location); class ::Roupe::AST::Types::Unknown
      end
      ::Roupe::AST::Types::Nil = ::Data.define(:location); class ::Roupe::AST::Types::Nil
      end
      ::Roupe::AST::Types::Self = ::Data.define(:location); class ::Roupe::AST::Types::Self
      end
      ::Roupe::AST::Types::Instance = ::Data.define(:location); class ::Roupe::AST::Types::Instance
      end

      # Whether `frozen` is written in the type, of a class, of a member of a union, or of the base of a refinement,
      # without its aliases: a parameter, an instance variable, a field, the value of a method, or an annotation of the
      # type freezes what it takes, which the emitter writes and the type checker reads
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

      # Whether the type has nil as it is written, without its aliases, which the emitter does not read: a field of a
      # `data` of such a type takes nil where `new` does not give it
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
