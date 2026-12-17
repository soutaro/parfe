# shareable_constant_value: literal

module Roupe
  ::Roupe::Source = ::Data.define(:name, :content, :line_starts); class ::Roupe::Source; def initialize(**fields); super(**fields, name: fields.fetch(:name).freeze, content: fields.fetch(:content).freeze, line_starts: fields.fetch(:line_starts).freeze); end
    def self.from_string(content, name:); content.freeze; name.freeze
      line_starts = [0].freeze.dup
      index = content.byteindex("\n".freeze)
      while index

        line_starts << index + 1
        index = content.byteindex("\n".freeze, index + 1)
      end
      ::Roupe::Source.new(name: name, content: content, line_starts: line_starts)
    end

    # The 1-origin line number of the byte offset
    def line(pos)
      index = line_starts.bsearch_index { |start| start > pos }
      index || line_starts.size
    end

    # The 0-origin column of the byte offset, counted in characters
    def column(pos)
      start = line_starts.fetch(line(pos) - 1)
      slice(start, pos).length
    end

    # The text between two byte offsets
    def slice(start_pos, end_pos)
      text = content.byteslice(start_pos, end_pos - start_pos)
      unless text
        raise "#{name} has no bytes from #{start_pos} to #{end_pos}"
      end
      text
    end

    def inspect
      "#<Roupe::Source #{name}>"
    end
  end

  # Byte offsets in the source
  ::Roupe::Location = ::Data.define(:source, :start_pos, :end_pos); class ::Roupe::Location
    def text
      source.slice(start_pos, end_pos)
    end

    def start_line
      source.line(start_pos)
    end

    def start_column
      source.column(start_pos)
    end

    def end_line
      source.line(end_pos)
    end

    def end_column
      source.column(end_pos)
    end

    def to_s
      "#{source.name}:#{start_line}:#{start_column}"
    end

    def inspect
      "#<Roupe::Location #{source.name}:#{start_line}:#{start_column}-#{end_line}:#{end_column}>"
    end
  end
end
