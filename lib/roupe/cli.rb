module Roupe
  class CLI
    USAGE = <<~TEXT
      Usage: roupe <command>

      Commands:
        version    Print the version
        help       Print this message
    TEXT

    def initialize(stdout:, stderr:)
      @stdout = stdout
      @stderr = stderr
    end

    def run(argv)
      case argv.first
      when "version", "--version"
        @stdout.puts "roupe #{::Roupe::VERSION}"
        0
      when nil, "help", "--help"
        @stdout.print ::Roupe::CLI::USAGE
        0
      else
        @stderr.puts "Unknown command: #{argv.first}"
        @stderr.print ::Roupe::CLI::USAGE
        1
      end
    end
  end
end
