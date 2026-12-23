# shareable_constant_value: literal

module Parfe
  # The syntax tree of a file, and the locations of its comments
  ::Parfe::ParseResult = ::Data.define(:program, :comments); class ::Parfe::ParseResult; def initialize(program:, comments:) = super(program: program, comments: comments.freeze)
  end

  # Reads a file of Parfe, a specification (`.parfe`) or an implementation (`.parfeb`), into its syntax tree
  class Parser
    # The source that the parser reads


    # The statements that a specification has: the declarations, with the methods without bodies


    # The program of the source, which spans it. A `specification` is a `.parfe` file, which has no code.









    # The program of the source, which spans it





  end
end
