# frozen_string_literal: true

# Takes the place of `rbs/sorter` of the gem: the sorter of the port, with the order of the names, and `run`, which
# reads a file and writes it again, as the gem does. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class Sorter
    include RBS::AST

    # The order of the names of the members, which the proofs trust to be of the two members only: a member is after
    # another where its name, as a text, is
    class ByName
      def after?(member, other) = name(member) > name(other)

      private

      def name(member) = (member.is_a?(AST::Members::Alias) ? member.new_name : member.name).to_s
    end

    module Port
      attr_reader :path, :stdout

      def initialize(path, stdout: $stdout)
        @path = path
        @stdout = stdout
        super(ByName.new)
      end

      def run
        stdout.puts "Opening #{path}..."

        buffer = Buffer.new(name: path, content: path.read)
        _, _, sigs = Parser.parse_signature(buffer)

        sigs = sigs.map { |decl| sort_decl(decl) }

        stdout.puts "Writing #{path}..."
        path.open("w") do |out|
          writer = RBS::Writer.new(out: out)
          writer.write(sigs)
        end
      end
    end

    prepend Port
  end
end
