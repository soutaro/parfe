# shareable_constant_value: literal

module Parfe
  # Prints a syntax tree as Parfe source in one canonical layout, with the comments of its source
  class Formatter
    # Statements that can be the body of a modifier: `x if c`


    # Expressions that cannot be the first argument of a call without parentheses


    # The source of the program, with its comments




    # The source of the program, with the comments given to `initialize`



    # The documents of the pretty printer, after Wadler's "A prettier printer", which breaks the lines that are longer
    # than the width. `hard` tells whether the document breaks every group around it: it has a hard line break, or a
    # comment, which ends its line.
    module Doc


      # A text without a line break, which is `hard` where it is a comment
      ::Parfe::Formatter::Doc::Text = ::Data.define(:text, :hard); class ::Parfe::Formatter::Doc::Text; def initialize(text:, hard:) = super(text: text.freeze, hard: hard)
      end

      # `kind` is `:space` (a space or a line break), `:soft` (nothing or a line break), or `:hard` (a line break)
      ::Parfe::Formatter::Doc::Line = ::Data.define(:kind); class ::Parfe::Formatter::Doc::Line

      end

      # The parts, one after another
      ::Parfe::Formatter::Doc::Concat = ::Data.define(:parts, :hard); class ::Parfe::Formatter::Doc::Concat; def initialize(parts:, hard:) = super(parts: parts.freeze, hard: hard)

      end

      # The document, whose lines after its line breaks are indented by `indent` more
      ::Parfe::Formatter::Doc::Nest = ::Data.define(:indent, :doc, :hard); class ::Parfe::Formatter::Doc::Nest

      end

      # Its lines break together, if the document does not fit in the rest of the line
      ::Parfe::Formatter::Doc::Group = ::Data.define(:doc, :hard); class ::Parfe::Formatter::Doc::Group

      end

      # `flat` without line breaks if it fits in the rest of the line, and `broken` otherwise
      ::Parfe::Formatter::Doc::Choice = ::Data.define(:flat, :broken, :hard); class ::Parfe::Formatter::Doc::Choice

      end

      # `<<~EOS`, whose `lines` and `EOS` are printed after the line where it is, indented from the line
      ::Parfe::Formatter::Doc::Heredoc = ::Data.define(:opening, :identifier, :lines); class ::Parfe::Formatter::Doc::Heredoc; def initialize(opening:, identifier:, lines:) = super(opening: opening.freeze, identifier: identifier.freeze, lines: lines.freeze)





      end
















      # The document, indented by two spaces more













      # The documents with `separator` between each two

    end
  end
end
