# shareable_constant_value: literal

module Parfe
  class CLI




    USAGE = <<~TEXT.freeze
      Usage: parfe <command>

      Commands:
        build [CONFIG]  Compile the project of CONFIG (parfe.yml) into Ruby, without type checking, and the
                        specifications into RBS where CONFIG has the `output` of `spec`
        check [CONFIG]  Check the types of the project of CONFIG (parfe.yml)
        format FILE     Print the formatted source of FILE, a specification (.parfe) or an implementation (.parfeb)
        review [CONFIG] Print what a person reads to review the project of CONFIG (parfe.yml), which it checks
        version         Print the version
        help            Print this message

      Options of check and review:
        -j, --jobs N    Check N method bodies, lemmas, or measures at the same time (default: the number of processors)

      Options of check:
        --no-cache      Prove the method bodies, the lemmas, and the measures that an earlier check proved again
    TEXT

    # What `check` and `review` are given: the number of the Ractors that check, whether the proofs of the checks
    # before are read, and the other arguments
    ::Parfe::CLI::Checking = ::Data.define(:jobs, :cached, :paths); class ::Parfe::CLI::Checking; def initialize(jobs:, cached:, paths:) = super(jobs: jobs, cached: cached, paths: paths.freeze)
    end

    # The directory where `check` keeps what it has proved, for the checks after it: `parfe` in the directory of
    # `XDG_CACHE_HOME`, or in `.cache` of the home directory. `variables` are those of the environment. It is nil
    # without a home directory.
    def self.cache_directory(variables)
      caches = variables["XDG_CACHE_HOME".freeze]
      unless caches && caches.start_with?("/".freeze)
        home = variables["HOME".freeze]
        unless home && home.start_with?("/".freeze)
          return nil
        end
        caches = ::File.join(home, ".cache".freeze)
      end
      ::File.join(caches, "parfe".freeze)
    end

    # `cache` is the directory where `check` keeps what it has proved, and nil keeps nothing
    def initialize(stdout:, stderr:, cache: nil); cache.freeze
      @stdout = stdout
      @stderr = stderr
      @cache = (cache).freeze
    end

    def run(argv)


      case argv.first
      when "build".freeze
        run_build(argv.drop(1))
      when "check".freeze
        run_check(argv.drop(1))
      when "format".freeze
        run_format(argv.drop(1))
      when "review".freeze
        run_review(argv.drop(1))
      when "version".freeze, "--version".freeze
        @stdout.puts "parfe #{::Parfe::VERSION}"
        0
      when nil, "help".freeze, "--help".freeze
        @stdout.print ::Parfe::CLI::USAGE
        0
      else
        @stderr.puts "Unknown command: #{argv.first}"
        @stderr.print ::Parfe::CLI::USAGE
        1
      end
    end

    private def run_build(arguments)


      unless arguments.size <= 1
        @stderr.puts "Usage: parfe build [CONFIG]".freeze
        return 1
      end
      project = ::Parfe::Project.load(arguments[0] || "parfe.yml".freeze)
      built = ::Parfe::Builder.new(project).build
      built.diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
      unless built.diagnostics.empty?
        return 1
      end
      count = built.files.size
      @stdout.puts "Wrote #{count} #{count == 1 ? "file".freeze : "files".freeze} to #{project.relative(project.output)}"
      signatures = project.signatures
      if signatures
        written = built.signatures.size
        @stdout.puts "Wrote #{written} #{written == 1 ? "file".freeze : "files".freeze} to #{project.relative(signatures)}"
      end
      0
    rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ::Kernel.raise; rescue ::SystemCallError, ::Psych::Exception, ::Parfe::Project::Error => error
      @stderr.puts error.message
      1
    end

    # The arguments of `check` and `review`: `-j N` or `--jobs N` is the number of the Ractors that check, which is the
    # number of the processors without it, and `--no-cache` has the proofs of the checks before not read. It is nil
    # when the number is not written or is not positive.
    private def checking(arguments)
      jobs = nil
      cached = true
      paths = ::Array.new()
      index = 0
      while index < arguments.size

        argument = arguments.fetch(index)
        if argument == "-j".freeze || argument == "--jobs".freeze
          number = arguments[index + 1]
          unless number && number.match?(/\A[1-9][0-9]*\z/)
            return nil
          end
          jobs = number.to_i
          index += 2
        elsif argument == "--no-cache".freeze
          cached = false
          index += 1
        else
          paths << argument
          index += 1
        end
      end
      ::Parfe::CLI::Checking.new(jobs: jobs || ::Etc.nprocessors, cached: cached, paths: paths)
    end

    # A method body, a lemma, or a measure that a check before proved, with the same declarations, the same checker,
    # and the same Z3, is not proved again: what is proved is kept in the files of the directory of the cache
    private def run_check(arguments)


      checking = checking(arguments)
      unless checking && checking.paths.size <= 1
        @stderr.puts "Usage: parfe check [-j N] [--no-cache] [CONFIG]".freeze
        return 1
      end
      project = ::Parfe::Project.load(checking.paths[0] || "parfe.yml".freeze)
      loaded = ::Parfe::Builder.new(project).load
      diagnostics = loaded.diagnostics
      if diagnostics.empty?
        directory = checking.cached ? @cache : nil
        cache = directory ? ::Parfe::TypeChecker::Cache.new(directory) : nil
        checked = ::Parfe::TypeChecker.run(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: checking.jobs, cache: cache)
        diagnostics = checked.diagnostics
        if checked.known > 0
          @stdout.puts "Read #{checked.known} of #{checked.tasks} #{checked.tasks == 1 ? "proof".freeze : "proofs".freeze} from the cache"
        end
      end
      diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
      report_missing(project) unless diagnostics.empty?
      if diagnostics.empty?
        @stdout.puts "No errors".freeze
        0
      else
        @stdout.puts "#{diagnostics.size} #{diagnostics.size == 1 ? "error".freeze : "errors".freeze}"
        1
      end
    rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ::Kernel.raise; rescue ::SystemCallError, ::Psych::Exception, ::Parfe::Project::Error => error
      @stderr.puts error.message
      1
    end

    # The review is of the specifications as they are proved: the errors of the check are printed first, and with them
    # the command fails. It proves everything, and reads no proof of a check before, so what a person reviews is
    # proved whatever the files of the cache are.
    private def run_review(arguments)


      checking = checking(arguments)
      unless checking && checking.cached && checking.paths.size <= 1
        @stderr.puts "Usage: parfe review [-j N] [CONFIG]".freeze
        return 1
      end
      project = ::Parfe::Project.load(checking.paths[0] || "parfe.yml".freeze)
      loaded = ::Parfe::Builder.new(project).load
      unless loaded.diagnostics.empty?
        loaded.diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
        @stdout.puts "#{loaded.diagnostics.size} #{loaded.diagnostics.size == 1 ? "error".freeze : "errors".freeze}"
        return 1
      end
      checked = ::Parfe::TypeChecker.run(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: checking.jobs)
      diagnostics = checked.diagnostics
      diagnostics.each { |diagnostic| @stderr.puts diagnostic.to_s }
      unless diagnostics.empty?
        report_missing(project)
        @stdout.puts "Not proved: #{diagnostics.size} #{diagnostics.size == 1 ? "error".freeze : "errors".freeze}"
        @stdout.puts "".freeze
      end
      specifications = loaded.units.select { |unit| unit.name.end_with?(::Parfe::Builder::SPECIFICATION) }.map { |unit| unit.program }
      implementations = loaded.units.select { |unit| unit.name.end_with?(::Parfe::Builder::IMPLEMENTATION) }.map { |unit| unit.program }
      report = ::Parfe::Review.report(specifications, implementations, checked.trusted, checked.loops, checked.functions, checked.changes)
      ::Parfe::Review.lines(project, report).each { |line| @stdout.puts line }
      diagnostics.empty? ? 0 : 1
    rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ::Kernel.raise; rescue ::SystemCallError, ::Psych::Exception, ::Parfe::Project::Error => error
      @stderr.puts error.message
      1
    end

    # Says what else can be wrong where a check has errors: the directory of the specifications is not there, where
    # every method of the implementations is an error, as it has no types, or Z3 does not run. A project without
    # specifications, as a program of code at the top of a file, has no errors without the directory.
    private def report_missing(project)

      unless ::File.exist?(project.spec)
        @stderr.puts "The directory of `spec`, `#{project.relative(project.spec)}`, is not found"
      end
      unless ::Parfe::TypeChecker::SMT::Solver.version
        @stderr.puts "`z3` does not run: Parfe proves the contracts with Z3, which is installed apart from Parfe, as by `pip install z3-solver`, and is found on `PATH`".freeze
      end
    end

    private def run_format(paths)

      unless paths.size == 1
        @stderr.puts "Usage: parfe format FILE".freeze
        return 1
      end
      path = paths.fetch(0)
      content = ::File.read(path, encoding: "UTF-8".freeze)
      parsed = ::Parfe::Parser.parse(::Parfe::Source.from_string(content, name: path.dup), specification: path.end_with?(".parfe".freeze))
      @stdout.print ::Parfe::Formatter.format(parsed)
      0
    rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ::Kernel.raise; rescue ::SystemCallError => error
      @stderr.puts error.message
      1
    rescue ::Parfe::SyntaxError => error
      @stderr.puts "#{error.location}: #{error.message}"
      1
    end
  end
end
