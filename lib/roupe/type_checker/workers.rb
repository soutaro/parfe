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
    # takes a task when it has checked another
    class Workers
      # The task of the number is checked by the worker of the number, with the outcome
      Done = Data.define(:worker, :index, :outcome)

      # `definitions` are of the declarations of the program, which are read. `count` is the number of the Ractors.
      def initialize(definitions, count)
        # The Ractors read the declarations, and report no error to these
        @definitions = Ractor.make_shareable(definitions.fresh)
        @count = count
      end

      # The outcomes of the tasks, in their order
      def check(tasks)
        results = Ractor::Port.new
        ractors = start(tasks, results)
        # The tasks that take long are the first, so that the last ones that the workers take are small
        waiting = tasks.each_index.sort_by { |index| [-tasks.fetch(index).size, index] }
        ractors.each { |worker| worker.send(waiting.shift) }
        outcomes = {}
        while outcomes.size < tasks.size
          message = results.receive
          case message
          when Done
            outcomes[message.index] = message.outcome
            # Without a task, the worker ends
            ractors.fetch(message.worker).send(waiting.shift)
          else
            # A Ractor has ended, which the port is told as it monitors them
            worker, ending = message
            if ending == :aborted
              ractors.each { |other| stop(other) }
              # Raises the exception of the worker
              worker.value
            end
          end
        end
        # Each worker is sent nil after its last task, and stops Z3
        ractors.each { |worker| worker.join }
        tasks.each_index.map { |index| outcomes.fetch(index) }
      end

      # Checks the tasks of the numbers that the Ractor is sent, until it is sent nil, and sends each outcome to
      # `results`. A Ractor of `check` runs it.
      def self.work(definitions, tasks, results, number)
        solver = SMT::Solver.new
        begin
          worker = Worker.new(definitions, solver)
          index = Ractor.receive
          while index
            results.send(Done.new(worker: number, index: index, outcome: worker.check(tasks.fetch(index))))
            index = Ractor.receive
          end
        ensure
          solver.close
        end
      end

      # The Ractors of the workers, which `results` is told the ends of
      private def start(tasks, results)
        # Ruby warns once that the Ractors are experimental, which is not about the program that is checked
        experimental = Warning[:experimental]
        Warning[:experimental] = false
        begin
          @count.times.map do |number|
            worker = Ractor.new(@definitions, tasks, results, number) do |definitions, shared, port, index|
              Workers.work(definitions, shared, port, index)
            end
            worker.monitor(results)
            worker
          end
        ensure
          Warning[:experimental] = experimental
        end
      end

      # Has the worker end after the task that it checks, unless it has ended
      private def stop(worker)
        begin
          worker.send(nil)
        rescue Ractor::ClosedError
          nil
        end
      end
    end
  end
end
