# shareable_constant_value: literal

module Roupe
  class Formatter
    # The documents of the pretty printer, after Wadler's "A prettier printer".
    #
    # `hard` tells whether the document has a hard line break, which breaks every group around it.
    module Doc


      # A document to print, with its indentation and whether its groups break, `:break` or `:flat`


      ::Roupe::Formatter::Doc::Text = ::Data.define(:text, :hard); class ::Roupe::Formatter::Doc::Text; def initialize(**fields); super(**fields, text: fields.fetch(:text).freeze); end
      end

      # `kind` is `:space` (a space or a line break), `:soft` (nothing or a line break), or `:hard` (a line break)
      ::Roupe::Formatter::Doc::Line = ::Data.define(:kind, :hard); class ::Roupe::Formatter::Doc::Line
      end

      ::Roupe::Formatter::Doc::Concat = ::Data.define(:parts, :hard); class ::Roupe::Formatter::Doc::Concat; def initialize(**fields); super(**fields, parts: fields.fetch(:parts).freeze); end
      end

      ::Roupe::Formatter::Doc::Nest = ::Data.define(:indent, :doc, :hard); class ::Roupe::Formatter::Doc::Nest
      end

      # Its lines break together, if the document does not fit in the rest of the line
      ::Roupe::Formatter::Doc::Group = ::Data.define(:doc, :hard); class ::Roupe::Formatter::Doc::Group
      end

      # `flat` without line breaks if it fits in the rest of the line, and `broken` otherwise
      ::Roupe::Formatter::Doc::Choice = ::Data.define(:flat, :broken, :hard); class ::Roupe::Formatter::Doc::Choice
      end

      # `<<~EOS`, whose `lines` and `EOS` are printed after the line where it is, indented from the line
      ::Roupe::Formatter::Doc::Heredoc = ::Data.define(:opening, :identifier, :lines, :hard); class ::Roupe::Formatter::Doc::Heredoc; def initialize(**fields); super(**fields, opening: fields.fetch(:opening).freeze, identifier: fields.fetch(:identifier).freeze, lines: fields.fetch(:lines).freeze); end





      end

      def self.text(text)
        ::Roupe::Formatter::Doc::Text.new(text: -text, hard: false)
      end

      def self.line
        ::Roupe::Formatter::Doc::Line.new(kind: :space, hard: false)
      end

      def self.softline
        ::Roupe::Formatter::Doc::Line.new(kind: :soft, hard: false)
      end

      def self.hardline
        ::Roupe::Formatter::Doc::Line.new(kind: :hard, hard: true)
      end

      def self.concat(parts); parts.freeze
        ::Roupe::Formatter::Doc::Concat.new(parts: parts, hard: parts.any? { |part| part.hard })
      end

      def self.nest(doc)
        ::Roupe::Formatter::Doc::Nest.new(indent: 2, doc: doc, hard: doc.hard)
      end

      def self.group(doc)
        ::Roupe::Formatter::Doc::Group.new(doc: doc, hard: doc.hard)
      end

      def self.choice(flat, broken)
        # When `flat` has a hard line break, `broken` is always taken
        ::Roupe::Formatter::Doc::Choice.new(flat: flat, broken: broken, hard: flat.hard && broken.hard)
      end

      def self.heredoc(opening, identifier, lines)
        ::Roupe::Formatter::Doc::Heredoc.new(opening: -opening, identifier: -identifier, lines: lines.map { |line| -line }, hard: false)
      end

      def self.join(docs, separator)
        parts = ::Array.new()
        docs.each_with_index do |doc, index|
          if index > 0
            parts << separator
          end
          parts << doc
        end
        ::Roupe::Formatter::Doc.concat(parts)
      end

      # Prints a document, breaking the lines longer than `width`
      class Renderer


        def initialize(width)
          @width = width
        end

        def render(doc)
          output = "".freeze.dup
          column = 0
          # The indentation is written with the next text, so that empty lines have no spaces
          pending_indent = nil
          # The indentation of the line, and the heredocs in it, whose bodies follow it
          line_indent = 0
          heredocs = ::Array.new()
          stack = ::Array.new()
          stack.push([0, :break, doc].freeze)

          until stack.empty?

            top = stack.pop
            unless top
              break
            end
            indent, mode, current = top
            case current
            when ::Roupe::Formatter::Doc::Text, ::Roupe::Formatter::Doc::Heredoc
              if pending_indent
                output << " ".freeze * pending_indent
                column = pending_indent
                line_indent = pending_indent
                pending_indent = nil
              end
              if current.is_a?(::Roupe::Formatter::Doc::Heredoc)
                output << current.opening
                column += current.opening.length
                heredocs << [line_indent, current].freeze
              else
                output << current.text
                column += current.text.length
              end
            when ::Roupe::Formatter::Doc::Line
              if mode == :flat && current.kind != :hard
                if current.kind == :space
                  output << " ".freeze
                  column += 1
                end
              else
                write_heredocs(output, heredocs)
                output << "\n".freeze
                pending_indent = indent
                column = indent
              end
            when ::Roupe::Formatter::Doc::Concat
              current.parts.reverse_each { |part| stack.push([indent, mode, part].freeze) }
            when ::Roupe::Formatter::Doc::Nest
              stack.push([indent + current.indent, mode, current.doc].freeze)
            when ::Roupe::Formatter::Doc::Group
              if mode == :flat || (!current.hard && fits?([indent, :flat, current.doc].freeze, stack, @width - column))
                stack.push([indent, :flat, current.doc].freeze)
              else
                stack.push([indent, :break, current.doc].freeze)
              end
            when ::Roupe::Formatter::Doc::Choice
              if mode == :flat || (!current.flat.hard && fits?([indent, :flat, current.flat].freeze, stack, @width - column))
                stack.push([indent, :flat, current.flat].freeze)
              else
                stack.push([indent, :break, current.broken].freeze)
              end
            end
          end
          write_heredocs(output, heredocs)

          output
        end

        # The bodies of the heredocs of the line, after it. Ruby removes the indentation of the lines that are not only
        # spaces and tabs, and does not indent a body without them.
        private def write_heredocs(output, heredocs)

          heredocs.each do |indent, heredoc|
            output << "\n".freeze
            indented = heredoc.lines.any? { |line| !line.match?(/\A[ \t]*\z/) }
            heredoc.lines.each do |line|
              if indented && !line.empty?
                output << " ".freeze * (indent + 2)
              end
              output << line
              output << "\n".freeze
            end
            output << " ".freeze * indent
            output << heredoc.identifier
          end
          heredocs.clear
        end

        # Whether `item` and what follows it fit in `remaining` columns, up to the next line break
        private def fits?(first, rest, width)
          remaining = width
          stack = ::Array.new()
          stack.push(first)
          rest_index = rest.size - 1
          while remaining >= 0

            if stack.empty?
              if rest_index < 0
                return true
              end
              stack.push(rest.fetch(rest_index))
              rest_index -= 1
            end
            top = stack.pop
            unless top
              return true
            end
            indent, mode, current = top
            case current
            when ::Roupe::Formatter::Doc::Text
              remaining -= current.text.length
            when ::Roupe::Formatter::Doc::Heredoc
              remaining -= current.opening.length
            when ::Roupe::Formatter::Doc::Line
              if mode == :flat && current.kind != :hard
                if current.kind == :space
                  remaining -= 1
                end
              else
                return true
              end
            when ::Roupe::Formatter::Doc::Concat
              current.parts.reverse_each { |part| stack.push([indent, mode, part].freeze) }
            when ::Roupe::Formatter::Doc::Nest
              stack.push([indent, mode, current.doc].freeze)
            when ::Roupe::Formatter::Doc::Group
              stack.push([indent, current.hard ? :break : mode, current.doc].freeze)
            when ::Roupe::Formatter::Doc::Choice
              stack.push([indent, mode, mode == :flat ? current.flat : current.broken].freeze)
            end
          end
          false
        end
      end
    end
  end
end
