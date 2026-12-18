# shareable_constant_value: literal

module Roupe
  # The syntax tree of a file, and the locations of its comments
  ::Roupe::ParseResult = ::Data.define(:program, :comments); class ::Roupe::ParseResult; def initialize(program:, comments:) = super(program: program, comments: comments.freeze)
  end

  # Reads a file of Roupe, a specification (`.roupe`) or an implementation (`.roupeb`), into its syntax tree
  class Parser
    # The source that the parser reads


    # The statements that a specification has: the declarations, with the methods without bodies


    # The program of the source, which spans it. A `specification` is a `.roupe` file, which has no code.









    # The program of the source, which spans it





  end
end
