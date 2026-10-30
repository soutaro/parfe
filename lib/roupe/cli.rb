module Roupe
  class CLI
    USAGE = <<~TEXT
      Usage: roupe <command>

      Commands:
        format FILE  Print the formatted source of FILE
        version      Print the version
        help         Print this message
    TEXT

    def initialize(stdout:, stderr:)
      @stdout = stdout
      @stderr = stderr
    end

    def run(argv)
      case argv.first
      when "format"
        run_format(argv.drop(1))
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

    private def run_format(paths)
      unless paths.size == 1
        @stderr.puts "Usage: roupe format FILE"
        return 1
      end
      path = paths[0]
      content = ::File.read(path, encoding: "UTF-8")
      result = ::Roupe::Parser.parse(::Roupe::Source.from_string(content, name: path))
      @stdout.print ::Roupe::Formatter.format(result)
      0
    rescue ::SystemCallError => error
      @stderr.puts error.message
      1
    rescue ::Roupe::SyntaxError => error
      @stderr.puts "#{error.location}: #{error.message}"
      1
    end
  end
end
