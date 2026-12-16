# shareable_constant_value: literal

module Roupe
  module AST
    # The syntax of types
    module Types
      # `Integer`, `::Shop::Order`, `Array⟨T⟩`, `cents`, and type variables. `path` is the Symbols of the names, and
      # `ownership` is `:own`, `:view`, `:fresh`, `:unique`, or `:frozen` of `own Counter`, `view ClassDefinition`,
      # `fresh Definitions`, `unique Buffer`, and `frozen Array⟨Symbol⟩`.
      Name = ::Data.define(:path, :absolute, :arguments, :ownership, :location)

      # `String?`
      Optional = ::Data.define(:type, :location)

      # `Circle | Rect`
      Union = ::Data.define(:types, :location)

      # `ty ∖ (Union | Bottom)`: the members of `type` without those of `removed`
      Difference = ::Data.define(:type, :removed, :location)

      # `[A, B]`
      Tuple = ::Data.define(:types, :location)

      # `{ name: String, age: Integer }`
      Record = ::Data.define(:fields, :location)

      # `name: String` in a record type
      RecordField = ::Data.define(:name, :type, :location)

      # `{ n :: Integer where n ≥ 0 }`, the values of `type` of which `formula` holds. `@balance :: Integer where
      # @balance ≥ 0` of an instance variable and `price :: Integer where price ≥ 0` of a field of `data` have the
      # refinement as their type, whose `name` is the instance variable or the field.
      Refinement = ::Data.define(:name, :type, :formula, :location)

      # `λ(T, U) → V`, `λ(T) [self: B] → V`, `λ(T) → U raises E`
      Function = ::Data.define(:parameters, :self_type, :return_type, :raises, :location)

      # `:paid`, `"foo"`, `1`, `true`, `false`
      Literal = ::Data.define(:value, :location)

      Bool = ::Data.define(:location)
      Void = ::Data.define(:location)
      Unknown = ::Data.define(:location)
      Nil = ::Data.define(:location)
      Self = ::Data.define(:location)
      Instance = ::Data.define(:location)

      # Whether `frozen` is written in the type, of a class, of a member of a union, or of the base of a refinement,
      # without its aliases: a parameter, an instance variable, a field, the value of a method, or an annotation of the
      # type freezes what it takes, which the emitter writes and the type checker reads
      def self.frozen?(type)
        case type
        when ::Roupe::AST::Types::Name
          type.ownership == :frozen
        when ::Roupe::AST::Types::Optional
          frozen?(type.type)
        when ::Roupe::AST::Types::Union
          type.types.any? { |member| frozen?(member) }
        when ::Roupe::AST::Types::Refinement
          frozen?(type.type)
        else
          false
        end
      end

      # Whether the type has nil as it is written, without its aliases, which the emitter does not read: a field of a
      # `data` of such a type takes nil where `new` does not give it
      def self.nilable?(type)
        case type
        when ::Roupe::AST::Types::Optional, ::Roupe::AST::Types::Nil
          true
        when ::Roupe::AST::Types::Union
          type.types.any? { |member| nilable?(member) }
        when ::Roupe::AST::Types::Refinement
          nilable?(type.type)
        when ::Roupe::AST::Types::Difference
          nilable?(type.type) && !nilable?(type.removed)
        else
          false
        end
      end
    end
  end
end
