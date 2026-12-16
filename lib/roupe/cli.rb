# shareable_constant_value: literal

module Roupe
  class CLI
    USAGE = <<~TEXT
      Usage: roupe <command>

      Commands:
        build [CONFIG]  Compile the project of CONFIG (roupe.yml) into Ruby, without type checking
        check [CONFIG]  Check the types of the project of CONFIG (roupe.yml)
        format FILE     Print the formatted source of FILE, a specification (.roupe) or an implementation (.roupeb)
        review [CONFIG] Print what a person reads to review the project of CONFIG (roupe.yml), which it checks
        version         Print the version
        help            Print this message

      Options of check and review:
        -j, --jobs N    Check N method bodies, lemmas, or measures at the same time (default: the number of processors)
    TEXT

    # What `check` and `review` are given: the number of the Ractors that check, and the other arguments
    Checking = ::Data.define(:jobs, :paths)

    def initialize(stdout:, stderr:)
      @stdout = stdout
      @stderr = stderr
    end

    def run(argv)
      case argv.first
      when "build"
        run_build(argv.drop(1))
      when "check"
        run_check(argv.drop(1))
      when "format"
        run_format(argv.drop(1))
      when "review"
        run_review(argv.drop(1))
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

    private def run_build(arguments)
      unless arguments.size <= 1
        @stderr.puts "Usage: roupe build [CONFIG]"
        return 1
      end
      project = ::Roupe::Project.load(arguments[0] || "roupe.yml")
      result = ::Roupe::Builder.new(project).build
      result.diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
      unless result.diagnostics.empty?
        return 1
      end
      count = result.files.size
      @stdout.puts "Wrote #{count} #{count == 1 ? "file" : "files"} to #{project.relative(project.output)}"
      0
    rescue ::SystemCallError, ::Psych::SyntaxError, ::Roupe::Project::Error => error
      @stderr.puts error.message
      1
    end

    # The arguments of `check` and `review`: `-j N` or `--jobs N` is the number of the Ractors that check, which is the
    # number of the processors without it. It is nil when the number is not written or is not positive.
    private def checking(arguments)
      jobs = nil
      paths = []
      index = 0
      while index < arguments.size
        argument = arguments.fetch(index)
        if argument == "-j" || argument == "--jobs"
          number = arguments[index + 1]
          unless number && number.match?(/\A[1-9][0-9]*\z/)
            return nil
          end
          jobs = number.to_i
          index += 2
        else
          paths << argument
          index += 1
        end
      end
      ::Roupe::CLI::Checking.new(jobs: jobs || ::Etc.nprocessors, paths: paths)
    end

    private def run_check(arguments)
      checking = checking(arguments)
      unless checking && checking.paths.size <= 1
        @stderr.puts "Usage: roupe check [-j N] [CONFIG]"
        return 1
      end
      project = ::Roupe::Project.load(checking.paths[0] || "roupe.yml")
      loaded = ::Roupe::Builder.new(project).load
      diagnostics = loaded.diagnostics
      if diagnostics.empty?
        diagnostics = ::Roupe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: checking.jobs)
      end
      diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
      if diagnostics.empty?
        @stdout.puts "No errors"
        0
      else
        @stdout.puts "#{diagnostics.size} #{diagnostics.size == 1 ? "error" : "errors"}"
        1
      end
    rescue ::SystemCallError, ::Psych::SyntaxError, ::Roupe::Project::Error => error
      @stderr.puts error.message
      1
    end

    # The review is of the specifications as they are proved: the errors of the check are printed first, and with them
    # the command fails
    private def run_review(arguments)
      checking = checking(arguments)
      unless checking && checking.paths.size <= 1
        @stderr.puts "Usage: roupe review [-j N] [CONFIG]"
        return 1
      end
      project = ::Roupe::Project.load(checking.paths[0] || "roupe.yml")
      loaded = ::Roupe::Builder.new(project).load
      unless loaded.diagnostics.empty?
        loaded.diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
        @stdout.puts "#{loaded.diagnostics.size} #{loaded.diagnostics.size == 1 ? "error" : "errors"}"
        return 1
      end
      checked = ::Roupe::TypeChecker.run(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: checking.jobs)
      diagnostics = checked.diagnostics
      diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
      unless diagnostics.empty?
        @stdout.puts "Not proved: #{diagnostics.size} #{diagnostics.size == 1 ? "error" : "errors"}"
        @stdout.puts ""
      end
      ::Roupe::Review.new(project, loaded, checked).lines.each { |line| @stdout.puts line }
      diagnostics.empty? ? 0 : 1
    rescue ::SystemCallError, ::Psych::SyntaxError, ::Roupe::Project::Error => error
      @stderr.puts error.message
      1
    end

    private def run_format(paths)
      unless paths.size == 1
        @stderr.puts "Usage: roupe format FILE"
        return 1
      end
      path = paths[0]
      content = ::File.read(path, encoding: "UTF-8")
      result = ::Roupe::Parser.parse(::Roupe::Source.from_string(content, name: path), specification: path.end_with?(".roupe"))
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
