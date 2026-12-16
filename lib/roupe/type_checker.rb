# shareable_constant_value: literal

module Roupe
  # Checks the types of Roupe programs
  module TypeChecker
    # What the check of the files gives: the errors, and the methods of `extern` that the bodies of the methods call,
    # whose types and contracts the proofs take as they are declared
    Checked = Data.define(:diagnostics, :trusted)

    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files, the specifications before the implementations. `linkage` has the methods of the implementations for
    # their declarations in the specifications. Returns the errors. The method bodies, the lemmas, and the measures
    # are checked in `jobs` Ractors at the same time, or one after another with one: the errors are the same. The
    # environment, the programs, and the linkage are frozen, with all that they have.
    def self.check(environment, programs, sources, linkage = Linker::Linkage.new, jobs: 1)
      run(environment, programs, sources, linkage, jobs: jobs).diagnostics
    end

    # Checks the files as `check` does, and returns what the proofs trusted with the errors
    def self.run(environment, programs, sources, linkage, jobs: 1)
      # The tasks have the syntax trees themselves, in any Ractor
      Ractor.make_shareable(programs)
      Ractor.make_shareable(sources)
      definitions = Definitions.build(environment, programs, linkage)
      solver = SMT::Solver.new
      checker = Checker.new(definitions, solver)
      sources.each { |source| checker.check_program(source) }
      checker.check_declared_contracts
      checker.check_hashed_models
      tasks = checker.tasks
      count = [jobs, tasks.size].min
      outcomes =
        if count > 1
          # Each worker runs Z3 for itself
          solver.close
          Workers.new(definitions, count).check(tasks)
        else
          worker = Worker.new(definitions, solver)
          tasks.map { |task| worker.check(task) }
        end
      solver.close
      # The methods that call each other are known when the calls of all the bodies are read
      checker.check_terminations(outcomes)
      merged(checker.outcome, tasks, outcomes)
    end

    # What is found of the code around the tasks, with what is found of each task where the files have the task
    def self.merged(around, tasks, outcomes)
      declared = spliced(around.declared, tasks.map { |task| task.declared }, outcomes.map { |outcome| outcome.declared })
      reported = spliced(around.reported, tasks.map { |task| task.reported }, outcomes.map { |outcome| outcome.reported })
      called = spliced(around.trusted, tasks.map { |task| task.trusted }, outcomes.map { |outcome| outcome.trusted })
      # A method is trusted once, where it is called first
      trusted = {}
      trusted.compare_by_identity
      called.each { |method| trusted[method.node] = method }
      # Z3 did not run: one error says so, after the others
      unavailable = ([around] + outcomes).map { |outcome| outcome.unavailable }.compact.first(1)
      # An error of a measure or of the formula of a method is read where it is declared and where it is called, and
      # an error of a type by each task that reads the type
      Checked.new(diagnostics: (declared + reported + unavailable).uniq, trusted: trusted.values)
    end

    # The elements of `around` with those of each of `parts` where its task is: `places` are the numbers of the
    # elements of `around` that are before the tasks, which do not decrease
    def self.spliced(around, places, parts)
      merged = []
      taken = 0
      places.each_with_index do |place, index|
        merged.concat(around.slice(taken, place - taken) || [])
        merged.concat(parts.fetch(index))
        taken = place
      end
      merged.concat(around.drop(taken))
    end
  end
end
