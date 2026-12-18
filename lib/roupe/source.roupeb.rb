# shareable_constant_value: literal

module Roupe
  class Source
    def self.from_string(content, name:); content.freeze; name.freeze
      line_starts = [0].freeze.dup
      index = content.byteindex("\n".freeze)
      while index




        line_starts << index + 1
        # The offsets before the one added still ascend, which Z3 finds at once written from the first, and slowly
        # written as the invariant is

        index = content.byteindex("\n".freeze, index + 1)
      end
      ::Roupe::Source.new(name: name, content: content, line_starts: line_starts)
    end

    def line(pos)
      index = line_starts.bsearch_index { |start| start > pos }
      index || line_starts.size
    end

    def column(pos)
      start = line_starts.fetch(line(pos) - 1)
      slice(start, pos).length
    end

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

  class Location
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
