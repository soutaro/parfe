# shareable_constant_value: literal

module Roupe
  # Links the methods of the specifications, the `.roupe` files, to their bodies in the implementations, the `.roupeb`
  # files.
  #
  # A class of a specification and its implementation are the declarations of the same constant. The implementation
  # of a method writes the names of its parameters and its body, and the types and the contract are of the
  # specification, so a method of the implementation here is the two together: the declaration of the specification
  # with the names, the clauses that the implementation adds for the proof, and the body.
  #
  # A class that only the implementations declare is internal, and its methods are written with their types.
  class Linker
    # The implementations with their methods linked, and what the type checker reads of the links: the method of an
    # implementation for its declaration in a specification
    ::Roupe::Linker::Result = ::Data.define(:implementations, :linkage, :diagnostics); class ::Roupe::Linker::Result; def initialize(implementations:, linkage:, diagnostics:) = super(implementations: implementations.freeze, linkage: linkage, diagnostics: diagnostics.freeze)




    end

    # The declarations of the methods in the specifications, with the methods that implement them. The nodes are
    # found by their keys (`AST.key`), and not by their fields, which a hash would read whole.
    class Linkage


      # `written` is the method as the implementation writes it, without the types


      # The declarations of the methods by the keys of the methods that implement them, which the emitter reads


      # The method that implements the declaration of a specification, or nil


      # Whether the method is of an implementation, with its declaration in a specification

    end

    # The implementations, linked to the specifications: a program for each, in their order, which spans its source







    # The implementations, linked to the specifications: a program for each, in their order, which spans its source





  end
end
