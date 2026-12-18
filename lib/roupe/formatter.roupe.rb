# shareable_constant_value: literal

module Roupe
  # Prints a syntax tree as Roupe source in one canonical layout, with the comments of its source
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
      ::Roupe::Formatter::Doc::Text = ::Data.define(:text, :hard); class ::Roupe::Formatter::Doc::Text; def initialize(text:, hard:) = super(text: text.freeze, hard: hard)
      end

      # `kind` is `:space` (a space or a line break), `:soft` (nothing or a line break), or `:hard` (a line break)
      ::Roupe::Formatter::Doc::Line = ::Data.define(:kind, :hard); class ::Roupe::Formatter::Doc::Line

      end

      # The parts, one after another
      ::Roupe::Formatter::Doc::Concat = ::Data.define(:parts, :hard); class ::Roupe::Formatter::Doc::Concat; def initialize(parts:, hard:) = super(parts: parts.freeze, hard: hard)

      end

      # The document, whose lines after its line breaks are indented by `indent` more
      ::Roupe::Formatter::Doc::Nest = ::Data.define(:indent, :doc, :hard); class ::Roupe::Formatter::Doc::Nest

      end

      # Its lines break together, if the document does not fit in the rest of the line
      ::Roupe::Formatter::Doc::Group = ::Data.define(:doc, :hard); class ::Roupe::Formatter::Doc::Group

      end

      # `flat` without line breaks if it fits in the rest of the line, and `broken` otherwise
      ::Roupe::Formatter::Doc::Choice = ::Data.define(:flat, :broken, :hard); class ::Roupe::Formatter::Doc::Choice

      end

      # `<<~EOS`, whose `lines` and `EOS` are printed after the line where it is, indented from the line
      ::Roupe::Formatter::Doc::Heredoc = ::Data.define(:opening, :identifier, :lines, :hard); class ::Roupe::Formatter::Doc::Heredoc; def initialize(opening:, identifier:, lines:, hard:) = super(opening: opening.freeze, identifier: identifier.freeze, lines: lines.freeze, hard: hard)






      end
















      # The document, indented by two spaces more













      # The documents with `separator` between each two

    end
  end
end
