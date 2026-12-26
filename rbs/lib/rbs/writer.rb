# frozen_string_literal: true

# Takes the place of `rbs/writer` of the gem: the class of the port, with the output that the callers of the gem give
# it. The writer of the port keeps the lines that it writes, and this file gives each to the output where it is written,
# as the gem does. No proof reads this file.

require_relative "ast/declarations"
require_relative "ast/directives"

module RBS
  class Writer
    # The output of the writer, which is given each line that `put` writes
    module Output
      def initialize(out:)
        @out = out
        super()
      end

      def put(string = "")
        super
        while (line = take)
          if line.empty?
            @out.puts
          else
            @out.puts(line)
          end
        end
      end
    end

    prepend Output

    attr_reader :out

    def puts(string = "")
      put(string)
    end
  end
end
