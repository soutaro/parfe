# shareable_constant_value: literal

module Roupe
  # Checks the types of Roupe programs
  module TypeChecker
    # What the check of the files gives: the errors, and the methods of `extern` that the bodies of the methods call,
    # whose types and contracts the proofs take as they are declared. `loops` are the locations of the loops with
    # `decreases trusted`, which are taken to end, by their files and their places. `tasks` is the number of the method bodies,
    # the lemmas, and the measures, and `known` the number of those that the cache had as proved, which were not
    # checked.
    Checked = ::Data.define(:diagnostics, :trusted, :loops, :tasks, :known)

    # The directory of the files of the checker, which a digest is of
    LIBRARY = ::File.dirname(__dir__).freeze

    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files, the specifications before the implementations. `linkage` has the methods of the implementations for
    # their declarations in the specifications. Returns the errors. The method bodies, the lemmas, and the measures
    # are checked in `jobs` Ractors at the same time, or one after another with one: the errors are the same. The
    # environment, the programs, and the linkage are frozen, with all that they have.
    #
    # With `cache`, a `Cache`, a task that it has as proved is not checked, and a task that is checked with no error is
    # kept in it as proved, with the calls of the methods of the program in its body, which tell the methods that call
    # each other.
    def self.check(environment, programs, sources, linkage = ::Roupe::Linker::Linkage.new, jobs: 1, cache: nil)
      run(environment, programs, sources, linkage, jobs: jobs, cache: cache).diagnostics
    end

    # Checks the files as `check` does, and returns what the proofs trusted with the errors. With a cache, the methods
    # that the bodies of the tasks that it has call, and their loops, are not among them.
    def self.run(environment, programs, sources, linkage, jobs: 1, cache: nil)
      # The tasks have the syntax trees themselves, in any Ractor
      ::Ractor.make_shareable(programs)
      ::Ractor.make_shareable(sources)
      definitions = ::Roupe::TypeChecker::Definitions.build(environment, programs, linkage)
      solver = ::Roupe::TypeChecker::SMT::Solver.new
      checker = ::Roupe::TypeChecker::Checker.new(definitions, solver)
      sources.each { |source| checker.check_program(source) }
      checker.check_declared_contracts
      checker.check_hashed_models
      tasks = checker.tasks
      # A task is checked with the declarations and its own code only
      declared = definitions.outline
      keys = cache ? task_keys(declared, tasks) : nil
      # What is found of a task that the cache has as proved is what the cache has kept of it
      outcomes = tasks.each_index.map { |index| keys && cache ? restored(cache.read(keys.fetch(index)), declared) : nil }
      left = tasks.each_index.select { |index| outcomes.fetch(index).nil? }
      checked(declared, tasks, left, jobs, solver).each_with_index { |outcome, position| outcomes[left.fetch(position)] = outcome }
      if keys && cache
        left.each do |index|
          kept = kept(outcomes.fetch(index), declared)
          if kept
            cache.store(keys.fetch(index), kept)
          end
        end
        cache.prune(::Time.now)
      end
      # The errors of a call are reported when it is of methods that call each other, which the calls of all the tasks
      # tell, and the cache does not keep them: a task that it has with such a call is checked for them
      again = unread(outcomes)
      checked(declared, tasks, again, jobs, solver).each_with_index { |outcome, position| outcomes[again.fetch(position)] = outcome }
      solver.close
      # The methods that call each other are known when the calls of all the bodies are read
      checker.check_terminations(outcomes)
      merged(checker.outcome, tasks, outcomes).with(known: tasks.size - left.size - again.size)
    end

    # What is found of the tasks of the numbers `indexes`, in their order: they are checked in `jobs` Ractors at the
    # same time, or by `solver` one after another
    def self.checked(declared, tasks, indexes, jobs, solver)
      pending = ::Ractor.make_shareable(indexes.map { |index| tasks.fetch(index) })
      count = [jobs, pending.size].freeze.min
      if count > 1
        # Each worker runs Z3 for itself
        solver.close
        ::Roupe::TypeChecker::Workers.new(declared, count).check(pending)
      else
        worker = ::Roupe::TypeChecker::Worker.new(declared, solver)
        pending.map { |task| worker.check(task) }
      end
    end

    # The keys of the tasks in a cache: each is the digest of all that the check of its task reads, which is the
    # checker, with the Ruby that runs it and the Z3 that it runs, the declarations, and the task, with its code. The
    # tasks of a key are proved or not together, so the cache has the proof of one for another, of another run. It is
    # nil when Z3 does not run.
    def self.task_keys(declared, tasks)
      solver = ::Roupe::TypeChecker::SMT::Solver.version
      unless solver
        return nil
      end
      environment = declared.environment
      base = ::Roupe::TypeChecker::Fingerprint.new(environment, false).write([library_digest, ::RUBY_DESCRIPTION, solver].freeze).write(declared).digest
      tasks.map do |task|
        ::Roupe::TypeChecker::Fingerprint.new(environment, true).write(base).write(task.node).write(task.context).write(task.group).digest
      end
    end

    # The digest of the files of the checker, with the declarations of the core, by their names
    def self.library_digest
      digest = ::Digest::SHA256.new
      ::Dir.glob(::File.join("**".freeze, "*".freeze), base: ::Roupe::TypeChecker::LIBRARY).sort.each do |name|
        path = ::File.join(::Roupe::TypeChecker::LIBRARY, name)
        if ::File.file?(path)
          content = ::File.binread(path)
          digest << "#{name.bytesize}:#{name}#{content.bytesize}:" << content
        end
      end
      digest.hexdigest
    end

    # What the cache keeps of a task that is checked with no error, which is all that is found of it but the errors
    # of its calls: the methods and the calls that its check read, the methods by their classes and their names, and
    # whether each call has errors. It is nil of a task with an error, which is not kept.
    def self.kept(outcome, declared)
      unless outcome.declared.empty? && outcome.reported.empty? && outcome.unavailable.nil?
        return nil
      end
      methods = outcome.calls.methods
      names = methods.map do |method|
        found = declared_method(declared, method.owner, method.name, method.singleton)
        found && found.node.equal?(method.node) ? [method.owner.map { |name| name.name }, method.name.name, method.singleton].freeze : nil
      end
      sites = outcome.calls.sites.map do |site|
        caller = methods.index { |method| method.node.equal?(site.caller.node) }
        callee = methods.index { |method| method.node.equal?(site.callee.node) }
        caller && callee ? [caller, callee, !site.diagnostics.empty?].freeze : nil
      end
      if names.include?(nil) || sites.include?(nil)
        return nil
      end
      ::JSON.generate({ "methods".freeze => names, "sites".freeze => sites }.freeze)
    end

    # What is found of a task that the cache has as proved, from what `kept` wrote of it: no error, and its calls,
    # without the errors of those that have them, which are nil. It is nil when the cache has nothing of the task, or
    # another text.
    def self.restored(text, declared)
      unless text
        return nil
      end
      begin
        read = ::JSON.parse(text)
      rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::JSON::ParserError
        return nil
      end
      names = read.is_a?(::Hash) ? read["methods".freeze] : nil
      sites = read.is_a?(::Hash) ? read["sites".freeze] : nil
      unless names.is_a?(::Array) && sites.is_a?(::Array)
        return nil
      end
      methods = names.map { |name| named_method(declared, name) }
      calls = sites.map do |site|
        unless site.is_a?(::Array) && site.size == 3
          next nil
        end
        caller = site[0].is_a?(::Integer) && site[0] >= 0 ? methods[site[0]] : nil
        callee = site[1].is_a?(::Integer) && site[1] >= 0 ? methods[site[1]] : nil
        unless caller && callee && (site[2] == true || site[2] == false)
          next nil
        end
        ::Roupe::TypeChecker::MethodCalls::Site.new(caller: caller, callee: callee, diagnostics: site[2] ? nil : [].freeze)
      end
      if methods.include?(nil) || calls.include?(nil)
        return nil
      end
      ::Roupe::TypeChecker::Outcome.new(declared: [].freeze, reported: [].freeze, trusted: [].freeze, unavailable: nil, calls: ::Roupe::TypeChecker::MethodCalls::Calls.new(methods: methods, sites: calls))
    end

    # The method that `kept` wrote as `name`, or nil
    def self.named_method(declared, name)
      unless name.is_a?(::Array) && name.size == 3
        return nil
      end
      owner = name[0]
      unless owner.is_a?(::Array) && owner.all? { |part| part.is_a?(::String) } && name[1].is_a?(::String) && (name[2] == true || name[2] == false)
        return nil
      end
      declared_method(declared, owner.map { |part| part.to_sym }, name[1].to_sym, name[2])
    end

    # The method of the name that the class or the module of the path declares, or nil
    def self.declared_method(declared, owner, name, singleton)
      definition = declared.class_definition(owner)
      unless definition
        return nil
      end
      singleton ? definition.singleton_methods[name] : definition.methods[name]
    end

    # The numbers of the tasks that are checked for the errors of their calls, which are not read: the cache has their
    # outcomes, without those errors, and the calls are of methods that call each other, of which they are reported
    def self.unread(outcomes)
      calls = ::Roupe::TypeChecker::MethodCalls.new
      outcomes.each { |outcome| calls.read(outcome.calls) }
      grouped, _ = calls.groups
      reported = grouped.flat_map { |group| calls.sites(group) }.select { |site| site.diagnostics.nil? }
      outcomes.each_index.select do |index|
        outcomes.fetch(index).calls.sites.any? do |site|
          site.diagnostics.nil? && reported.any? { |other| other.caller.node.equal?(site.caller.node) && other.callee.node.equal?(site.callee.node) }
        end
      end
    end

    # What is found of the code around the tasks, with what is found of each task where the files have the task
    def self.merged(around, tasks, outcomes)
      declared = spliced(around.declared, tasks.map { |task| task.declared }, outcomes.map { |outcome| outcome.declared })
      reported = spliced(around.reported, tasks.map { |task| task.reported }, outcomes.map { |outcome| outcome.reported })
      called = spliced(around.trusted, tasks.map { |task| task.trusted }, outcomes.map { |outcome| outcome.trusted })
      # A method is trusted once, where it is called first
      trusted_methods = ::Hash.new()
      trusted_methods.compare_by_identity
      called.each { |method| trusted_methods[method.node] = method }
      # Z3 did not run: one error says so, after the others
      unavailable = ([around].freeze + outcomes).map { |outcome| outcome.unavailable }.compact.first(1)
      # A loop is read again where the rounds of a loop around it are
      loops = ([around].freeze + outcomes).flat_map { |outcome| outcome.loops }
      loops = loops.uniq { |location| [location.source.name, location.start_pos].freeze }
      loops = loops.sort_by { |location| [location.source.name, location.start_pos].freeze }
      # An error of a measure or of the formula of a method is read where it is declared and where it is called, and
      # an error of a type by each task that reads the type
      ::Roupe::TypeChecker::Checked.new(
        diagnostics: (declared + reported + unavailable).uniq, trusted: trusted_methods.values, loops: loops, tasks: tasks.size, known: 0
      )
    end

    # The elements of `around` with those of each of `parts` where its task is: `places` are the numbers of the
    # elements of `around` that are before the tasks, which do not decrease
    def self.spliced(around, places, parts)
      merged = ::Array.new()
      taken = 0
      places.each_with_index do |place, index|
        merged.concat(around.slice(taken, place - taken) || [].freeze)
        merged.concat(parts.fetch(index))
        taken = place
      end
      merged.concat(around.drop(taken))
    end
  end
end
