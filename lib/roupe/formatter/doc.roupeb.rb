# shareable_constant_value: literal

module Roupe
  class Formatter
    module Doc
      class Line
        def hard
          kind == :hard
        end
      end

      class Heredoc
        def hard
          false
        end
      end

      # A document to print, with its indentation and whether its groups break, `:break` or `:flat`


      def self.text(text)
        ::Roupe::Formatter::Doc::Text.new(text: -text, hard: false)
      end

      def self.line
        ::Roupe::Formatter::Doc::Line.new(kind: :space)
      end

      def self.softline
        ::Roupe::Formatter::Doc::Line.new(kind: :soft)
      end

      def self.hardline
        ::Roupe::Formatter::Doc::Line.new(kind: :hard)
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
        ::Roupe::Formatter::Doc::Heredoc.new(opening: -opening, identifier: -identifier, lines: lines.map { |line| -line })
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
          # Each round takes a document of `doc` from the stack, which takes it once
          budget = ::Roupe::Formatter::Doc::Renderer.count(doc)

          until stack.empty?

            raise "check! failed: budget > 0" unless (budget > 0)
            budget -= 1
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
              if mode == :flat || (!current.hard && fits?([indent, :flat, current.doc].freeze, stack, @width - column, budget))
                stack.push([indent, :flat, current.doc].freeze)
              else
                stack.push([indent, :break, current.doc].freeze)
              end
            when ::Roupe::Formatter::Doc::Choice
              if mode == :flat || (!current.flat.hard && fits?([indent, :flat, current.flat].freeze, stack, @width - column, budget))
                stack.push([indent, :flat, current.flat].freeze)
              else
                stack.push([indent, :break, current.broken].freeze)
              end
            end
          end
          write_heredocs(output, heredocs)

          output
        end

        # The documents that `render` takes from its stack, at most, of a document and those in it: of a choice, those
        # of one of its two
        def self.count(current)

          case current
          when ::Roupe::Formatter::Doc::Concat
            current.parts.sum { |part| ::Roupe::Formatter::Doc::Renderer.count(part) } + 1
          when ::Roupe::Formatter::Doc::Nest
            ::Roupe::Formatter::Doc::Renderer.count(current.doc) + 1
          when ::Roupe::Formatter::Doc::Group
            ::Roupe::Formatter::Doc::Renderer.count(current.doc) + 1
          when ::Roupe::Formatter::Doc::Choice
            flat = ::Roupe::Formatter::Doc::Renderer.count(current.flat)
            broken = ::Roupe::Formatter::Doc::Renderer.count(current.broken)
            (flat > broken ? flat : broken) + 1
          else
            1
          end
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

        # Whether `item` and what follows it fit in `remaining` columns, up to the next line break. It reads at most
        # `budget` documents, those that `render` has still to take.
        private def fits?(first, rest, width, budget)
          remaining = width
          stack = ::Array.new()
          stack.push(first)
          rest_index = rest.size - 1
          left = budget
          while remaining >= 0

            if stack.empty?
              if rest_index < 0
                return true
              end
              stack.push(rest.fetch(rest_index))
              rest_index -= 1
            end
            raise "check! failed: left > 0" unless (left > 0)
            left -= 1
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
