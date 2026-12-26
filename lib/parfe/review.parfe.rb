# shareable_constant_value: literal

module Parfe
  # What a person reads to review a project, which `parfe review` prints: the specifications; what their proofs trust,
  # the methods of `extern` that the bodies of the methods call, with their contracts, the `redefine` methods, which the
  # methods that their classes inherit call unchecked, the methods and the loops with `decreases trusted`, and the calls
  # of the lambdas and of the `escaping` blocks, whose end is not proved; the `untracked` instance variables, with the
  # methods that change them, whose `modifies` does not say so; the public methods of the specifications that say nothing
  # of what they return or change; and the code without a specification, at the top of the files.
  #
  # The report leaves out no method of the files that the proofs trust, no `untracked` instance variable, and no file
  # with code at the top: it has each method and each instance variable that is written so in a class, a module, a
  # `data`, or an interface of the files, as deep as it is, which is where one is declared, and nothing else. The methods
  # of `extern`, the loops, the calls of the lambdas, and the changes of the `untracked` instance variables are those
  # that the type checker says, and the report has them all. What is `thin` is not said here, and neither is the method
  # of a loop, of a call, or of a change, or that the lines show what the report has.
  module Review
    # --- The methods that the proofs trust

    # Why the proofs trust a method: `:redefine` of a `redefine` method, and `:decreases` of one with
    # `decreases trusted`


    # `decreases trusted`


    # The proofs trust the method for the reason




    # The class, the module, the `data`, or the interface `name`, which is in `outer`, or at the top of a file
    ::Parfe::Review::Namespace = ::Data.define(:outer, :name); class ::Parfe::Review::Namespace; def initialize(outer: nil, name:) = super(outer: outer, name: name)
    end

    # A method of `namespace`
    ::Parfe::Review::Declared = ::Data.define(:namespace, :node); class ::Parfe::Review::Declared; def initialize(namespace: nil, node:) = super(namespace: namespace, node: node)
    end

    # The methods of the statements, which are in `namespace`, that the proofs trust for the reason, in their order





    # The statement, where it is a method that the proofs trust for the reason, or those of its body, where it is a
    # class, a module, a `data`, or an interface








    # The methods of the files that the proofs trust for the reason





    # --- The `untracked` instance variables

    # An `untracked` instance variable of the class or the module `namespace`
    ::Parfe::Review::Untracked = ::Data.define(:namespace, :node); class ::Parfe::Review::Untracked; def initialize(namespace: nil, node:) = super(namespace: namespace, node: node)
    end

    # The `untracked` instance variables that the statements, which are in `namespace`, declare, in their order




    # The statement, where it declares one, or those of its body, where it is a class, a module, a `data`, or an
    # interface








    # Those of the files





    # A place where a method changes an `untracked` instance variable, or the object in it, which its `modifies` does not
    # say. `field` is the instance variable with its class, as `Shop::Cart@total`.
    ::Parfe::Review::Change = ::Data.define(:field, :location); class ::Parfe::Review::Change; def initialize(field:, location:) = super(field: field.freeze, location: location)
    end

    # A change, and the method whose body has it, or nil of one in the code outside the methods
    ::Parfe::Review::Changed = ::Data.define(:change, :place); class ::Parfe::Review::Changed; def initialize(change:, place: nil) = super(change: change, place: place)
    end

    # --- The code without a specification

    # The statements at the top of a file that are not code





    # One of the statements is code




    # The files with code at the top, in their order





    # --- The report

    # A loop with `decreases trusted`, or a call of a lambda or of an `escaping` block, and the method whose body has it, or
    # nil of one in the code outside the methods
    ::Parfe::Review::Placed = ::Data.define(:location, :place); class ::Parfe::Review::Placed; def initialize(location:, place: nil) = super(location: location, place: place)
    end

    # A method of `extern` that the body of a method calls, of the class at `owner`: the proofs take its contract as it
    # is declared
    ::Parfe::Review::Called = ::Data.define(:owner, :node); class ::Parfe::Review::Called; def initialize(owner:, node:) = super(owner: owner.freeze, node: node)
    end

    # What a person reads: the specifications; the methods of the files that the proofs trust, the `redefine` methods,
    # which are `redefined`, and those with `decreases trusted`, which are `decreasing`, the loops with it, the calls of
    # the lambdas and of the `escaping` blocks, which are `functions`, and the methods of `extern` that the bodies call;
    # the `untracked` instance variables, and their changes; the public methods of the specifications that say nothing,
    # which are `thin`; and the implementations with code at the top
    ::Parfe::Review::Report = ::Data.define(:specifications, :redefined, :decreasing, :loops, :functions, :called, :untracked, :changes, :thin, :unspecified); class ::Parfe::Review::Report; def initialize(specifications:, redefined:, decreasing:, loops:, functions:, called:, untracked:, changes:, thin:, unspecified:) = super(specifications: specifications.freeze, redefined: redefined.freeze, decreasing: decreasing.freeze, loops: loops.freeze, functions: functions.freeze, called: called.freeze, untracked: untracked.freeze, changes: changes.freeze, thin: thin.freeze, unspecified: unspecified.freeze)











    end

    # The report of the files. `called` are the methods of `extern` that the bodies of the methods call, `loops` the
    # loops with `decreases trusted`, `functions` the calls of the lambdas and of the `escaping` blocks, and `changes` the
    # changes of the `untracked` instance variables, as the type checker gives them.


















    # The lines of the report, with the paths of the files as the project shows them

  end
end
