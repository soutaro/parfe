# shareable_constant_value: literal

module Parfe
  # Links the methods of the specifications, the `.parfe` files, to their bodies in the implementations, the `.parfeb`
  # files.
  #
  # A class of a specification and its implementation are the declarations of the same constant. The implementation
  # of a method writes the names of its parameters and its body, and the types and the contract are of the
  # specification, so a method of the implementation here is the two together: the declaration of the specification,
  # the clauses that the implementation adds for the proof, and the body.
  #
  # A class that only the implementations declare is internal, and its methods are written with their types.
  class Linker
    # --- What the files declare

    # The path of a method of the class at `namespace`: `Cart#add` is `[:Cart, :instance, :add]`, and `Cart.build` is
    # `[:Cart, :self, :build]`



    # The declarations with the one of the path, which is the first of the path



    # The classes, the modules, the `data`, the methods, the models, the lemmas, and the attributes that the files declare,
    # by their paths. That of `:count` of `attr_reader :count` in the class `Cart` is `[:Cart, :attr_reader, :count]`.




    # The ones `before` the statements, and those of the statements, which are in `namespace`




    # The ones `before` the statement, and those of the statement












    # The ones `before` the arguments of `attr_reader`, `attr_writer`, or `attr_accessor`, and those of the arguments











    # The statements that have others in a namespace of their own


    # --- What the implementations add

    # `method` is the declaration with the body of `written`, which is the method as the implementation writes it, and
    # with clauses for the proof after the contract of the declaration








    # The clauses that the implementation of a method can add



    # `proven` is the lemma of the declaration with the proof of `written`, and with the `decreases` of the proof where the
    # declaration has none





    # `statements` are the ones of an implementation, `written`, linked to the declarations of the specifications: each of
    # them, in their order





    # `node` is `source`, a statement of an implementation, linked to the declarations of the specifications. A method
    # that they declare implements its declaration. One that they do not is as it is written: it is not `trusted`, and it
    # is not public where they declare its class. The superclass and the other members of such a class that its users
    # read are not written in the implementation, and neither is `extern`.

















    # The class, the module, or the `data` is `source`, with other statements in it














    # A class without a superclass and without type parameters, as an implementation opens it



    # The members that the users of a class read, which are in its specification



    # The methods that `attr_reader` and `attr_accessor` define are declared




    # Whether the specifications declare a method at the path that an implementation has to have: one that is not
    # abstract, and is not written by its formula



    # --- The links

    # A method or a lemma of the specifications, `declaration`, with the one that implements it, as it is `written`, and
    # as the type checker reads it, `linked`
    ::Parfe::Linker::Link = ::Data.define(:declaration, :written, :linked); class ::Parfe::Linker::Link

    end

    # The method `name` of the class at `namespace` that `argument` of `definer`, one of `attr_reader`, `attr_writer`, and
    # `attr_accessor`, defines. The name of a writer, `count=` of `:count`, is not said, as a formula does not make a
    # symbol.
    ::Parfe::Linker::Attribute = ::Data.define(:namespace, :name, :definer, :argument); class ::Parfe::Linker::Attribute; def initialize(namespace:, name:, definer:, argument:) = super(namespace: namespace.freeze, name: name, definer: definer, argument: argument)


    end

    # The attribute defines the method of the path, and its argument is one of those that the implementations have,
    # whose declarations are `written`




    # The attribute is as the declaration of its method says: `attr_reader` and the others prove no contract and no
    # formula, their methods are public, and a writer changes its object, as its name says. The type checker compares the types.




    # What the type checker and the emitter read of the links: the methods and the lemmas of the specifications that are
    # implemented, by their paths, and the attributes, which define the other methods
    ::Parfe::Linker::Linkage = ::Data.define(:links, :attributes); class ::Parfe::Linker::Linkage; def initialize(links: {}.freeze, attributes: {}.freeze) = super(links: links.freeze, attributes: attributes.freeze)



      # The declarations of the methods and the lemmas by the keys (`AST.key`) of those that implement them

    end

    # The declarations of the specifications and those of the implementations, by their paths, the implementations with
    # their methods linked to the specifications, the links, and the errors
    ::Parfe::Linker::Result = ::Data.define(:declared, :written, :implementations, :linkage, :diagnostics); class ::Parfe::Linker::Result; def initialize(declared:, written:, implementations:, linkage:, diagnostics:) = super(declared: declared.freeze, written: written.freeze, implementations: implementations.freeze, linkage: linkage, diagnostics: diagnostics.freeze)






    end

    # The implementations, linked to the specifications: a program for each, in their order, which spans its source.
    # Where there is no error, no statement of them is left out, and no method of the specifications is without its
    # implementation.













  end
end
