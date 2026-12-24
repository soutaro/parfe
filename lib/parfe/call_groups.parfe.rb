# shareable_constant_value: literal

module Parfe
  # The groups of the methods, the measures, or the lemmas of a program that call each other. They are numbered from
  # 0, and each has a rank: those of a cycle of calls have one rank, and the ranks of the calls between two of one
  # rank are told, so that a call of a cycle is known by the ranks of its caller and its callee.
  module CallGroups
    # `caller` calls `callee`
    ::Parfe::CallGroups::Call = ::Data.define(:caller, :callee); class ::Parfe::CallGroups::Call
    end

    # The rank of each, and the ranks that a call between two of one rank has
    ::Parfe::CallGroups::Groups = ::Data.define(:ranks, :recursive); class ::Parfe::CallGroups::Groups; def initialize(ranks:, recursive:) = super(ranks: ranks.freeze, recursive: recursive.freeze)
    end

    # The callers and the callees have ranks, and the rank of a callee is not above that of its caller



    # `recursive` has the rank of each call between two of one rank



    # Each of `path` calls the next, and the last calls the first





    # Those of a cycle have one rank, which `recursive` has








    # The ranks of those below `count`, which the calls are of, with the ranks of the calls between two of one rank




  end
end
