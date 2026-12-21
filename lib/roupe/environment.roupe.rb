# shareable_constant_value: literal

module Roupe
  # The constants that a program declares: the classes, the modules, the `data`, the interfaces, and the constants of
  # its files and of the `extern` declarations, and the type aliases, the measures, and the lemmas, which the Ruby does
  # not have.
  #
  # A class or a module can be opened in many places, but only one of them is its definition, which has the members:
  # the superclass, the methods, the instance variables, `mix`, and so on. The others only nest declarations in it.
  #
  # The definition of a class with a specification is in its `.roupe` file, and the `.roupeb` files that implement it
  # open it with the bodies of its methods. A class that only `.roupeb` files declare is internal: a specification
  # cannot name it.
  class Environment
    # The classes of `StandardError` marked `unchecked` whose superclasses are not, and those that are not whose
    # superclasses are


    # A declared constant. `path` is absolute, as `[:Shop, :Item]`. `extern` tells whether it is declared in `extern`,
    # whose `feature` is the name to `require` (nil for core). `definition` is false when the declaration only opens
    # the namespace.
    ::Roupe::Environment::Declaration = ::Data.define(:path, :kind, :extern, :feature, :definition, :location); class ::Roupe::Environment::Declaration; def initialize(path:, kind:, extern:, feature: nil, definition:, location:) = super(path: path.freeze, kind: kind, extern: extern, feature: feature.freeze, definition: definition, location: location)







    end

    # The namespace of a class or module body, with the names its `import`s add
    ::Roupe::Environment::Scope = ::Data.define(:namespace, :imports); class ::Roupe::Environment::Scope; def initialize(namespace:, imports:) = super(namespace: namespace.freeze, imports: imports.freeze)
    end

    # The declarations, by their absolute paths


    # A declaration is at its path


    # The paths of the classes and the constants that only the implementations declare


    # The paths of the type aliases, the measures, and the lemmas


    # The paths of the classes marked `unchecked`


    # The path of the constant that `names` names from `path`, with the names from `index` on: the path, where it
    # and each path with the names after it are declared, or nil




    # The path of the constant that `names` names in the scopes from `index` on, where the first name is looked up,
    # innermost first: in the namespace of a scope, where it is declared there, and then in the `import`s of the
    # scope; or nil, where no scope has it







    # The statements in a body that nest declarations, and are not members








    # The errors of the declarations




    # Adds the declarations of a specification, or of a file of `extern`



    # Adds the declarations of an implementation, after the specifications



    # The names of the files that implement the class at the absolute path


    # Whether only the implementations declare the constant at the absolute path



    # Whether the source is of an implementation, which can name what is internal


    # The declaration at the absolute path, or nil



    # Whether the constant at the absolute path is of the core: declared in `extern` without a feature, as the classes
    # of Ruby that every program has



    # Whether the class at the absolute path is marked `unchecked`, as `unchecked class FrozenError < RuntimeError`: its
    # exceptions are not checked, and stop the program. The mark is of the class, and not of those that inherit it.



    # The classes of `StandardError` where the mark changes from their superclasses: those marked `unchecked` whose
    # superclasses are not, and those that are not whose superclasses are, as `Psych::Exception` of `RuntimeError`. An
    # exception of a class that no file declares, as `Encoding::CompatibilityError`, is as the nearest of its ancestors
    # that a file declares, and so the nearest of these.


    # The classes that are not marked `unchecked` and whose superclasses are, which inherit the class at the path


    # Whether the class at the path inherits `StandardError`, or is it


    # Whether a type alias, a measure, or a lemma is at the absolute path, which the Ruby does not have



    # All that the environment has of the declarations, for a digest of them: not their errors, and not the names of
    # the files of the implementations, as the digest of a location is whether it is of one of them


    # The absolute path of the constant `names` (as `[:A, :B]` of `A::B`), or nil when it is not declared. The first
    # name is looked up in `scopes`, innermost first, unless the path is `absolute`.







    # Whether `ancestor` is the class at the path or one of its superclasses


    # The absolute path of the superclass of the class at the path, looked up from the namespaces around it

  end
end
