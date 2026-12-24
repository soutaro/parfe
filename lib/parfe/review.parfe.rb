# shareable_constant_value: literal

module Parfe
  # What a person reads to review a project, which `parfe review` prints: the specifications; what their proofs trust,
  # the methods of `extern` that the bodies of the methods call, with their contracts, the `trusted` methods, whose
  # changes are not checked, the `redefine` methods, which the methods that their classes inherit call unchecked, and the
  # methods and the loops with `decreases trusted`, and the calls of the lambdas and of the `escaping` blocks, whose end is
  # not proved; the public methods of the specifications
  # that say nothing of what they return or change; and the code without a specification, at the top of the files.
  #
  # The report leaves out no method of the files that the proofs trust, and no file with code at the top: it has each
  # method that is written so in a class, a module, a `data`, or an interface of the files, as deep as it is, which is
  # where a method is declared, and nothing else. The methods of `extern`, the loops, and the calls of the lambdas are
  # those that the type checker says, and the report has them all. What is `thin` is not said here, and neither is the
  # method of a loop or of a call, or that the lines show what the report has.
  module Review
    # --- The methods that the proofs trust

    # Why the proofs trust a method: `:trusted` of a `trusted` method, `:redefine` of a `redefine` method, and
    # `:decreases` of one with `decreases trusted`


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

    # What a person reads: the specifications; the methods of the files that the proofs trust, the `trusted` methods,
    # the `redefine` methods, which are `redefined`, and those with `decreases trusted`, which are `decreasing`, the
    # loops with it, the calls of the lambdas and of the `escaping` blocks, which are `functions`, and the methods of
    # `extern` that the bodies call; the public methods of the specifications that
    # say nothing, which are `thin`; and the implementations with code at the top
    ::Parfe::Review::Report = ::Data.define(:specifications, :trusted, :redefined, :decreasing, :loops, :functions, :called, :thin, :unspecified); class ::Parfe::Review::Report; def initialize(specifications:, trusted:, redefined:, decreasing:, loops:, functions:, called:, thin:, unspecified:) = super(specifications: specifications.freeze, trusted: trusted.freeze, redefined: redefined.freeze, decreasing: decreasing.freeze, loops: loops.freeze, functions: functions.freeze, called: called.freeze, thin: thin.freeze, unspecified: unspecified.freeze)










    end

    # The report of the files. `called` are the methods of `extern` that the bodies of the methods call, and `loops` the
    # loops with `decreases trusted` and `functions` the calls of the lambdas and of the `escaping` blocks, as the type
    # checker gives them.
















    # The lines of the report, with the paths of the files as the project shows them

  end
end
