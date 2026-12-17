# shareable_constant_value: literal

module Roupe
  # Checks the types of Roupe programs
  module TypeChecker
    # What the check of the files gives: the errors, and the methods of `extern` that the bodies of the methods call,
    # whose types and contracts the proofs take as they are declared. `loops` are the locations of the loops with
    # `decreases trusted`, which are taken to end, by their files and their places. `tasks` is the number of the method
    # bodies, the lemmas, and the measures, and `known` the number of those that the cache had as proved, which were not
    # checked.
    ::Roupe::TypeChecker::Checked = ::Data.define(:diagnostics, :trusted, :loops, :tasks, :known); class ::Roupe::TypeChecker::Checked; def initialize(diagnostics:, trusted:, loops:, tasks:, known:) = super(diagnostics: diagnostics.freeze, trusted: trusted.freeze, loops: loops.freeze, tasks: tasks, known: known)






    end

    # The directory of the files of the checker, which a digest is of
    LIBRARY = (::File.dirname(__dir__ || ".".freeze).freeze).freeze

    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files, the specifications before the implementations. `linkage` has the methods of the implementations for
    # their declarations in the specifications. Returns the errors. The method bodies, the lemmas, and the measures
    # are checked in `jobs` Ractors at the same time, or one after another with one: the errors are the same. The
    # syntax trees do not change, and the Ractors read them where they are.
    #
    # With `cache`, a `Cache`, a task that it has as proved is not checked, and a task that is checked with no error is
    # kept in it as proved, with the calls of the methods of the program in its body, which tell the methods that call
    # each other.
    def self.check(environment, programs, sources, linkage = ::Roupe::Linker::Linkage.new(), jobs: 1, cache: nil)

      (run(environment, programs, sources, linkage, jobs: jobs, cache: cache).diagnostics).freeze
    end

    # Checks the files as `check` does, and returns what the proofs trusted with the errors. With a cache, the methods
    # that the bodies of the tasks that it has call, and their loops, are not among them.
    def self.run(environment, programs, sources, linkage, jobs: 1, cache: nil)

      definitions = ::Roupe::TypeChecker::Definitions.build(environment, programs, linkage)
      solver = ::Roupe::TypeChecker::SMT::Solver.new()
      checker = ::Roupe::TypeChecker::Checker.new(definitions, solver)
      sources.dup.freeze.each { |source| checker.check_program(source) }
      checker.check_declared_contracts
      checker.check_hashed_models
      tasks = checker.tasks
      # A task is checked with the declarations and its own code only
      declared = definitions.outline
      keys = cache ? task_keys(declared, tasks) : nil
      # What is found of a task that the cache has as proved is what the cache has kept of it
      restored_outcomes = (0...tasks.size).map { |index| keys && cache ? restored(cache.read(keys.fetch(index)), declared) : nil }
      left = (0...tasks.size).to_a.select { |index| restored_outcomes.fetch(index).nil? }
      found = ::Hash.new()
      checked(declared, tasks, left, jobs, solver).each_with_index { |outcome, position| found[left.fetch(position)] = outcome }
      first = (0...tasks.size).map { |index| restored_outcomes.fetch(index) || found.fetch(index) }.freeze
      if keys && cache
        left.each do |index|
          kept = kept(first.fetch(index), declared)
          if kept
            cache.store(keys.fetch(index), kept)
          end
        end
        cache.prune(::Time.now)
      end
      # The errors of a call are reported when it is of methods that call each other, which the calls of all the tasks
      # tell, and the cache does not keep them: a task that it has with such a call is checked for them
      again = unread(first)
      rechecked = ::Hash.new()
      checked(declared, tasks, again, jobs, solver).each_with_index { |outcome, position| rechecked[again.fetch(position)] = outcome }
      outcomes = (0...tasks.size).map { |index| rechecked[index] || first.fetch(index) }.freeze
      solver.close
      # The methods that call each other are known when the calls of all the bodies are read
      checker.check_terminations(outcomes)
      merged(checker.outcome, tasks, outcomes).with(known: tasks.size - left.size - again.size)
    end

    # What is found of the tasks of the numbers `indexes`, in their order: they are checked in `jobs` Ractors at the
    # same time, or by `solver` one after another
    def self.checked(declared, tasks, indexes, jobs, solver)

      pending = indexes.map { |index| tasks.fetch(index) }.freeze
      count = jobs < pending.size ? jobs : pending.size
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
    # nil when Z3 does not run, or when the files of the checker cannot be read.
    def self.task_keys(declared, tasks)
      solver = ::Roupe::TypeChecker::SMT::Solver.version
      library = library_digest
      unless solver && library
        return nil
      end
      environment = declared.environment
      declarations = ::Roupe::TypeChecker::Fingerprint.new(environment, false)
      declarations.write([library, ::RUBY_DESCRIPTION, solver].freeze)
      declarations.write(declared)
      base = declarations.digest
      tasks.map do |task|
        fingerprint = ::Roupe::TypeChecker::Fingerprint.new(environment, true)
        fingerprint.write(base)
        fingerprint.write(task.node)
        fingerprint.write(task.context)
        fingerprint.write(task.group)
        fingerprint.digest
      end
    end

    # The digest of the files of the checker, with the declarations of the core, by their names, or nil when they
    # cannot be read
    def self.library_digest
      digest = ::Digest::SHA256.new()
      begin
        ::Dir.glob(::File.join("**".freeze, "*".freeze), base: ::Roupe::TypeChecker::LIBRARY).sort.each do |name|
          path = ::File.join(::Roupe::TypeChecker::LIBRARY, name)
          if ::File.file?(path)
            content = ::File.binread(path)
            digest << "#{name.bytesize}:#{name}#{content.bytesize}:" << content
          end
        end
      rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
        return nil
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
        found && found.node.equal?(method.node) ? [method.owner.map { |name| name.to_s }, method.name.to_s, method.singleton].freeze : nil
      end
      sites = outcome.calls.sites.map do |site|
        caller = methods.index { |method| method.node.equal?(site.caller.node) }
        callee = methods.index { |method| method.node.equal?(site.callee.node) }
        # A call whose errors are not read has errors
        diagnostics = site.diagnostics
        caller && callee ? [caller, callee, diagnostics.nil? || !diagnostics.empty?].freeze : nil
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
      case read
      when ::Hash
        restored_calls(read["methods".freeze], read["sites".freeze], declared)
      else
        nil
      end
    end

    # What is found of a task of which `kept` wrote the methods and the calls, or nil of other values
    def self.restored_calls(names, sites, declared)
      case names
      when ::Array
        case sites
        when ::Array
          methods = names.filter_map { |name| named_method(declared, name) }.freeze
          calls = sites.filter_map { |site| restored_site(site, methods) }
          if methods.size != names.size || calls.size != sites.size
            return nil
          end
          ::Roupe::TypeChecker::Outcome.new(declared: [].freeze, reported: [].freeze, trusted: [].freeze, unavailable: nil, calls: ::Roupe::TypeChecker::MethodCalls::Calls.new(methods: methods, sites: calls))
        else
          nil
        end
      else
        nil
      end
    end

    # The call that `kept` wrote as `site`, by the numbers of its methods and whether it has errors, or nil
    def self.restored_site(site, methods)
      case site
      when ::Array
        unless site.size == 3
          return nil
        end
        caller = method_at(site[0], methods)
        callee = method_at(site[1], methods)
        errors = site[2]
        unless caller && callee && (true == errors || false == errors)
          return nil
        end
        ::Roupe::TypeChecker::MethodCalls::Site.new(caller: caller, callee: callee, diagnostics: true == errors ? nil : [].freeze)
      else
        nil
      end
    end

    # The method of the number, or nil of another value
    def self.method_at(number, methods)
      case number
      when ::Integer
        number >= 0 ? methods[number] : nil
      else
        nil
      end
    end

    # The method that `kept` wrote as `name`, the names of its owner, its name, and whether it is of the class, or nil
    def self.named_method(declared, name)
      case name
      when ::Array
        unless name.size == 3
          return nil
        end
        owner = owner_names(name[0])
        method_name = name[1]
        singleton = name[2]
        unless owner && (true == singleton || false == singleton)
          return nil
        end
        case method_name
        when ::String
          declared_method(declared, owner, method_name.to_sym, true == singleton)
        else
          nil
        end
      else
        nil
      end
    end

    # The names of the owner of a method that `kept` wrote, or nil
    def self.owner_names(owner)
      case owner
      when ::Array
        names = owner.filter_map do |part|
          case part
          when ::String
            part.to_sym
          else
            nil
          end
        end
        names.size == owner.size ? names : nil
      else
        nil
      end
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
    def self.unread(outcomes); outcomes.freeze
      calls = ::Roupe::TypeChecker::MethodCalls.new()
      outcomes.each { |outcome| calls.read(outcome.calls) }
      # The groups whose calls `Checker#check_terminations` reports: of the calls that do not go through a method that
      # `decreases trusted` takes to end, without the groups with a method that `diverges`
      all_grouped, _all_alone = calls.groups
      trusting = all_grouped.flat_map { |group| group.select { |method| ::Roupe::TypeChecker::MethodCalls.trusted_end?(method) } }.freeze
      grouped, _alone = calls.groups(trusting)
      # The calls by the methods that make them and that they call
      reported = ::Hash.new()
      grouped.each do |group|
        if group.any? { |method| ::Roupe::TypeChecker::MethodCalls.diverges?(method) }
          next
        end
        calls.sites(group).each do |site|
          if site.diagnostics.nil?
            reported[[::Roupe::TypeChecker::MethodCalls.identity(site.caller), ::Roupe::TypeChecker::MethodCalls.identity(site.callee)].freeze] = true
          end
        end
      end
      (0...outcomes.size).to_a.select do |index|
        outcomes.fetch(index).calls.sites.any? do |site|
          site.diagnostics.nil? && reported.key?([::Roupe::TypeChecker::MethodCalls.identity(site.caller), ::Roupe::TypeChecker::MethodCalls.identity(site.callee)].freeze)
        end
      end
    end

    # What is found of the code around the tasks, with what is found of each task where the files have the task
    def self.merged(around, tasks, outcomes)
      declared = spliced(around.declared, tasks.map { |task| task.declared }, outcomes.map { |outcome| outcome.declared })
      reported = spliced(around.reported, tasks.map { |task| task.reported }, outcomes.map { |outcome| outcome.reported })
      called = spliced(around.trusted, tasks.map { |task| task.trusted }, outcomes.map { |outcome| outcome.trusted })
      # A method is trusted once, where it is called first: the methods are found by the keys of their declarations
      # (`AST.key`). One without a declaration is not written in a file.
      trusted_methods = ::Hash.new()
      called.each do |method|
        node = method.node
        if node
          trusted_methods[::Roupe::AST.key(node)] = method
        end
      end
      # Z3 did not run: one error says so, after the others
      unavailable = ([around].freeze + outcomes).filter_map { |outcome| outcome.unavailable }.first(1)
      # A loop is read again where the rounds of a loop around it are
      loops = ::Array.new()
      seen = ::Hash.new()
      ([around].freeze + outcomes).each do |outcome|
        outcome.loops.each do |location|
          key = ([location.source.name, location.start_pos].freeze)
          unless seen.key?(key)
            seen[key] = true
            loops << location
          end
        end
      end
      sorted = loops.sort_by { |location| ([location.source.name, location.start_pos].freeze) }
      # An error of a measure or of the formula of a method is read where it is declared and where it is called, and
      # an error of a type by each task that reads the type
      ::Roupe::TypeChecker::Checked.new(
        diagnostics: (declared + reported + unavailable).uniq, trusted: trusted_methods.values, loops: sorted, tasks: tasks.size, known: 0
      )
    end

    # The elements of `around` with those of each of `parts` where its task is: `places` are the numbers of the
    # elements of `around` that are before the tasks, which do not decrease
    def self.spliced(around, places, parts)
      merged = ::Array.new()
      taken = 0
      places.each_with_index do |place, index|
        merged.concat(around.slice(taken, place - taken) || ::Array.new())
        merged.concat(parts.fetch(index))
        taken = place
      end
      merged.concat(around.drop(taken))
      merged
    end
  end
end
