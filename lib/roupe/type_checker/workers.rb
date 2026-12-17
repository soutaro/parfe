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
        checker = Checker.new(@definitions.fresh, @solver)
        checker.check_task(task)
        checker.outcome
      end
    end

    # Checks the tasks of a program in Ractors, which run at the same time: each is a worker with Z3 of its own, and
    # takes a task when it has checked another. A worker sends its messages to the port of the Ractor that checks the
    # tasks, which sends the numbers of the tasks to the port of the worker.
    class Workers
      # The worker of the number has started, and receives the numbers of the tasks at `inbox`
      Ready = Data.define(:worker, :inbox)
      # The task of the number is checked by the worker of the number, with the outcome
      Done = Data.define(:worker, :index, :outcome)
      # The worker of the number has stopped with the exception
      Failed = Data.define(:worker, :error)

      # `definitions` are of the declarations of the program, which are read. `count` is the number of the Ractors.
      def initialize(definitions, count)
        # The Ractors read the declarations, and report no error to these
        @definitions = Ractor.make_shareable(definitions.fresh)
        @count = count
      end

      # The outcomes of the tasks, in their order
      def check(tasks)
        results = Ractor::Port.new
        workers = start(tasks, results)
        # The tasks that take long are the first, so that the last ones that the workers take are small
        waiting = tasks.each_index.sort_by { |index| [-tasks.fetch(index).size, index] }
        inboxes = {}
        outcomes = {}
        # The workers that have not been sent nil, after which a worker stops Z3 and ends
        running = workers.size
        while running > 0
          message = results.receive
          case message
          when Ready
            inboxes[message.worker] = message.inbox
            task = waiting.shift
            give(message.inbox, task)
            running -= task ? 0 : 1
          when Done
            outcomes[message.index] = message.outcome
            task = waiting.shift
            give(inboxes.fetch(message.worker), task)
            running -= task ? 0 : 1
          when Failed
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
        inbox = Ractor::Port.new
        begin
          solver = SMT::Solver.new
          begin
            worker = Worker.new(definitions, solver)
            results.send(Ready.new(worker: number, inbox: inbox))
            index = inbox.receive
            while index
              results.send(Done.new(worker: number, index: index, outcome: worker.check(tasks.fetch(index))))
              index = inbox.receive
            end
          ensure
            solver.close
          end
        rescue Ractor::ClosedError
          # The Ractor that checks the tasks has ended
          nil
        rescue StandardError => error
          # The Ractor that checks the tasks raises it
          report(results, Failed.new(worker: number, error: error))
        end
      end

      # Sends that the worker has stopped, unless the Ractor that checks the tasks has ended
      def self.report(results, failed)
        begin
          results.send(failed)
        rescue Ractor::ClosedError
          nil
        end
      end

      # The Ractors of the workers
      private def start(tasks, results)
        # Ruby warns once that the Ractors are experimental, which is not about the program that is checked
        experimental = Warning[:experimental]
        Warning[:experimental] = false
        begin
          @count.times.map do |number|
            Ractor.new(@definitions, tasks, results, number) do |definitions, shared, port, index|
              Workers.work(definitions, shared, port, index)
            end
          end
        ensure
          Warning[:experimental] = experimental
        end
      end

      # Sends the number of a task to the worker, or nil, after which it ends, unless it has ended
      private def give(inbox, index)
        begin
          inbox.send(index)
        rescue Ractor::ClosedError
          nil
        end
      end
    end
  end
end
