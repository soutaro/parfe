# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # Checks the tasks of a program one after another, with the definitions of its declarations and with Z3. A task is
    # checked by a checker of its own, with no error reported and no value named before it, and by Z3 as when it has
    # just started: what is found of it is what any worker finds of it, whatever the worker has checked before.
    class Worker



      def initialize(definitions, solver)
        @definitions = definitions
        @solver = solver
      end

      # What the check of the task finds
      def check(task)
        @solver.forget
        checker = ::Roupe::TypeChecker::Checker.new(@definitions.fresh, @solver)
        checker.check_task(task)
        checker.outcome
      end
    end

    # Checks the tasks of a program in Ractors, which run at the same time: each is a worker with Z3 of its own, and
    # takes a task when it has checked another. A worker sends its messages to the port of the Ractor that checks the
    # tasks, which sends the numbers of the tasks to the port of the worker.
    class Workers



      # The worker of the number has started, and receives the numbers of the tasks at `inbox`
      ::Roupe::TypeChecker::Workers::Ready = ::Data.define(:worker, :inbox); class ::Roupe::TypeChecker::Workers::Ready
      end
      # The task of the number is checked by the worker of the number, with the outcome
      ::Roupe::TypeChecker::Workers::Done = ::Data.define(:worker, :index, :outcome); class ::Roupe::TypeChecker::Workers::Done
      end
      # The worker of the number has stopped with the exception
      ::Roupe::TypeChecker::Workers::Failed = ::Data.define(:worker, :error); class ::Roupe::TypeChecker::Workers::Failed
      end

      # `definitions` are of the declarations of the program, which are read. `count` is the number of the Ractors.
      def initialize(definitions, count)
        # The Ractors read the declarations, and report no error to these
        @definitions = ::Ractor.make_shareable(definitions.fresh)
        @count = count
      end

      # The outcomes of the tasks, in their order
      def check(tasks)
        results = ::Ractor::Port.new()
        workers = start(tasks, results)
        # The tasks that take long are the first, so that the last ones that the workers take are small
        waiting = tasks.each_index.sort_by { |index| [-tasks.fetch(index).size, index].freeze }
        inboxes = ::Hash.new()
        outcomes = ::Hash.new()
        # The workers that have not been sent nil, after which a worker stops Z3 and ends
        running = workers.size
        while running > 0
          message = results.receive
          case message
          when ::Roupe::TypeChecker::Workers::Ready
            inboxes[message.worker] = message.inbox
            task = waiting.shift
            give(message.inbox, task)
            running -= task ? 0 : 1
          when ::Roupe::TypeChecker::Workers::Done
            outcomes[message.index] = message.outcome
            task = waiting.shift
            give(inboxes.fetch(message.worker), task)
            running -= task ? 0 : 1
          when ::Roupe::TypeChecker::Workers::Failed
            inboxes.each_value { |inbox| give(inbox, nil) }
            raise message.error
          end
        end
        workers.each { |worker| worker.value }
        tasks.each_index.map { |index| outcomes.fetch(index) }
      end

      # Checks the tasks of the numbers that the Ractor receives at a port of its own, which it sends to `results`
      # first, until it receives nil, and sends each outcome to `results`. A Ractor of `check` runs it.
      def self.work(definitions, tasks, results, number)
        inbox = ::Ractor::Port.new()
        begin
          solver = ::Roupe::TypeChecker::SMT::Solver.new()
          begin
            worker = ::Roupe::TypeChecker::Worker.new(definitions, solver)
            results.send(::Roupe::TypeChecker::Workers::Ready.new(worker: number, inbox: inbox))
            index = inbox.receive
            while index
              results.send(::Roupe::TypeChecker::Workers::Done.new(worker: number, index: index, outcome: worker.check(tasks.fetch(index))))
              index = inbox.receive
            end
          ensure ($stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)) if $! && (!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) }));
            solver.close
          end
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::Ractor::ClosedError
          # The Ractor that checks the tasks has ended
          nil
        rescue ::StandardError => error
          # The Ractor that checks the tasks raises it
          report(results, ::Roupe::TypeChecker::Workers::Failed.new(worker: number, error: error))
        end
      end

      # Sends that the worker has stopped, unless the Ractor that checks the tasks has ended
      def self.report(results, failed)
        begin
          results.send(failed)
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::Ractor::ClosedError
          nil
        end
      end

      # The Ractors of the workers
      private def start(tasks, results)
        # Ruby warns once that the Ractors are experimental, which is not about the program that is checked
        experimental = ::Warning[:experimental]
        ::Warning[:experimental] = false
        begin
          @count.times.map do |number|
            ::Ractor.new(@definitions, tasks, results, number) do |definitions, shared, port, index|
              ::Roupe::TypeChecker::Workers.work(definitions, shared, port, index)
            end
          end
        ensure ($stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)) if $! && (!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) }));
          ::Warning[:experimental] = experimental
        end
      end

      # Sends the number of a task to the worker, or nil, after which it ends, unless it has ended
      private def give(inbox, index)
        begin
          inbox.send(index)
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::Ractor::ClosedError
          nil
        end
      end
    end
  end
end
