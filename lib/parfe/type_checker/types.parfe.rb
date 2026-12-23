# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # Where a type is written: the namespaces for the names, and the type parameters
    ::Parfe::TypeChecker::TypeContext = ::Data.define(:scopes, :variables); class ::Parfe::TypeChecker::TypeContext; def initialize(scopes:, variables:) = super(scopes: scopes.freeze, variables: variables.freeze)
    end

    # The types the checker works on: the data in this module. The names of classes, interfaces, and type aliases are
    # absolute paths.
    module Types
      # A type



      # A member of a union: a type that is not a union, `bottom`, which a union does not have, or `unknown` or the
      # type of an error, which a union with one is


      # The ownership of a `ClassInstance`


      # `Array⟨Integer⟩`. `ownership` is nil for an object that may be shared, `:own` for one of the representation of
      # `self`, `:view` for one that is only read, `:fresh` for a new one, which can become any of them, as a method
      # that returns `fresh T` gives, `:unique` for one that nothing else changes, which is handed over and can be of
      # the representation or shared, and `:frozen` for one that does not change. `:freezing` is the type of a place
      # whose `frozen T` freezes what it takes, which is written `frozen` too: a parameter of a method of the program,
      # an instance variable, the value of a method, and an annotation. It takes a new object, which is frozen there.
      ::Parfe::TypeChecker::Types::ClassInstance = ::Data.define(:name, :arguments, :ownership); class ::Parfe::TypeChecker::Types::ClassInstance; def initialize(name:, arguments:, ownership: nil) = super(name: name.freeze, arguments: arguments.freeze, ownership: ownership)





      end

      # The class itself, as the value of the constant `Array`
      ::Parfe::TypeChecker::Types::ClassSingleton = ::Data.define(:name); class ::Parfe::TypeChecker::Types::ClassSingleton; def initialize(name:) = super(name: name.freeze)

      end

      # `Each⟨Integer⟩`
      ::Parfe::TypeChecker::Types::Interface = ::Data.define(:name, :arguments); class ::Parfe::TypeChecker::Types::Interface; def initialize(name:, arguments:) = super(name: name.freeze, arguments: arguments.freeze)

      end

      # A type alias, which is expanded where its structure matters. One named `DIFFERENCE` is `ty ∖ (Union | Bottom)`,
      # of its two arguments, which the definitions expand once they know the classes.
      ::Parfe::TypeChecker::Types::Alias = ::Data.define(:name, :arguments); class ::Parfe::TypeChecker::Types::Alias; def initialize(name:, arguments:) = super(name: name.freeze, arguments: arguments.freeze)

      end

      # `A | B`: two members or more, none of them a union, `bottom`, `unknown`, or the type of an error. `union`
      # makes it, and leaves out a member that is equal to one before it, which is not proved, as `==` of two types
      # compares their contents.
      ::Parfe::TypeChecker::Types::Union = ::Data.define(:types); class ::Parfe::TypeChecker::Types::Union; def initialize(types:) = super(types: types.freeze)



      end

      ::Parfe::TypeChecker::Types::Tuple = ::Data.define(:types); class ::Parfe::TypeChecker::Types::Tuple; def initialize(types:) = super(types: types.freeze)

      end

      # The fields in their order, each name once. They are an array, not a hash, so that the walks of the types
      # read each type of a field as smaller than the record.
      ::Parfe::TypeChecker::Types::Record = ::Data.define(:fields); class ::Parfe::TypeChecker::Types::Record; def initialize(fields:) = super(fields: fields.freeze)


        # The type of the field of the name





      end

      ::Parfe::TypeChecker::Types::RecordField = ::Data.define(:name, :type); class ::Parfe::TypeChecker::Types::RecordField
      end

      # `{ n :: Integer where n ≥ 0 }`: the values of `base` of which the formula holds, where `name` is the value. The
      # formula is read in `context`.
      ::Parfe::TypeChecker::Types::Refinement = ::Data.define(:base, :name, :formula, :context); class ::Parfe::TypeChecker::Types::Refinement






      end

      # `λ(T) [self: B] → U raises E`
      ::Parfe::TypeChecker::Types::Function = ::Data.define(:parameters, :self_type, :return_type, :raises); class ::Parfe::TypeChecker::Types::Function; def initialize(parameters:, self_type: nil, return_type:, raises:) = super(parameters: parameters.freeze, self_type: self_type, return_type: return_type, raises: raises.freeze)






      end

      # `:paid`, `"a"`, `1`, `true`
      ::Parfe::TypeChecker::Types::Literal = ::Data.define(:value); class ::Parfe::TypeChecker::Types::Literal; def initialize(value:) = super(value: value.freeze)

      end

      # A type parameter. `view T`, whose `ownership` is `:view`, is a value of `T` that is only read: of `T` where an
      # object of it is not of a class, and a view of the object where it is, as `view String` of a `frozen String`.
      ::Parfe::TypeChecker::Types::Variable = ::Data.define(:name, :ownership); class ::Parfe::TypeChecker::Types::Variable; def initialize(name:, ownership: nil) = super(name: name, ownership: ownership)

      end

      ::Parfe::TypeChecker::Types::Nil = ::Data.define(); class ::Parfe::TypeChecker::Types::Nil

      end

      ::Parfe::TypeChecker::Types::Bool = ::Data.define(); class ::Parfe::TypeChecker::Types::Bool

      end

      ::Parfe::TypeChecker::Types::Void = ::Data.define(); class ::Parfe::TypeChecker::Types::Void

      end

      # The top type, whose values must be narrowed before they are used
      ::Parfe::TypeChecker::Types::Unknown = ::Data.define(); class ::Parfe::TypeChecker::Types::Unknown

      end

      # The type of the expressions that do not return, as `return` and `raise`
      ::Parfe::TypeChecker::Types::Bottom = ::Data.define(); class ::Parfe::TypeChecker::Types::Bottom

      end

      # The type of an expression with an error, which is a subtype and a supertype of every type, so that one error
      # does not cause more
      ::Parfe::TypeChecker::Types::Invalid = ::Data.define(); class ::Parfe::TypeChecker::Types::Invalid

      end

      # The type of the receiver
      ::Parfe::TypeChecker::Types::SelfType = ::Data.define(); class ::Parfe::TypeChecker::Types::SelfType

      end

      # The instance of the class of the receiver
      ::Parfe::TypeChecker::Types::InstanceType = ::Data.define(); class ::Parfe::TypeChecker::Types::InstanceType

      end

      # The union of the types: the type of an error where one of them is, `unknown` where one of them is, and
      # `bottom` where all of them are, as where there are none. Another is a member of the types that is not
      # `bottom`, or a union of them, with those of a union for the union, each once: which members it has is not
      # proved.






      # `ty ∖ removed`, which the definitions expand



      # Whether the type is `ty ∖ removed`


      # The class of the values of a literal. A string literal is frozen.



      # Written without the leading `::`, as in the source


      # The class instance that a type of one is after a change of its parts, as a substitution



      # The type of the keys of the map of the specifications that has the entries of a `Hash` whose keys are of the
      # type, where the hash finds them by their contents, which do not change: `seq⟨T⟩` of a frozen array of integers
      # and symbols, as `frozen Array⟨Symbol⟩`, whose `eql?` and `hash` are those of its elements. A key of another type
      # is itself, or nil here.


      # The type of the elements of an array of integers and symbols, as `Array⟨Symbol⟩`, whose `==`, `eql?`, and `hash`
      # compare the elements, which are equal where they are the same value; or nil


      # The type, or nil


      # Replaces the type variables


      # `view T` of the type of `T`: the objects of the classes are views, whatever they are of, as only read, and a
      # type parameter is `view T` too. A type alias is not looked into, as `frozen` is not.


      # The place of a type that is written `frozen T`, as a member of a union or the base of a refinement, which
      # freezes what it takes. A type alias is not looked into, as Ruby freezes where `frozen` is written.


      # The type with the ownership `from` replaced with `to`, as another object sees it: a parameter of the
      # representation of the receiver takes a new object. `read` is what it sees of a result.


      # The type as one that only reads the representation sees it: an object of the representation is a view. So is
      # a shared object with one in a type argument, as `Array⟨own T⟩`: it would take a view as an element, which
      # the object that has it reads as one of its own.


      # Replaces the type variables in the type arguments of a type that is read, where an object of the
      # representation is in an object that does not have it: `Array⟨T⟩` of `own T` is `Array⟨view T⟩`, and an object
      # whose type arguments change so is a view, unless it is new. `kept` are the variables whose objects are new.


      # Replaces `self` and `instance` with the types of the receiver


      # The names of the classes, the interfaces, and the aliases in the type


      # The type variables in the type

    end
  end
end
