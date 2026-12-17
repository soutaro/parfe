# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The terms of SMT-LIB that the checker gives Z3. A formula is a term of the sort `Bool`, and the values of Ruby are
    # of the sort `Value`. An integer is the `Value` of `(v.int n)`, whose number `(int.of x)` is of the sort `Int`, and
    # a sequence of the specifications is the `Value` of `(v.seq s)`, whose elements `(seq.of x)` are of the sort
    # `(Seq Value)`. A text of the specifications is the `Value` of `(v.text t)`, whose characters `(text.of x)` are of
    # the sort `String`, and a map is the `Value` of `(v.map a)`, whose values `(map.of x)` are of the sort
    # `(Array Value Value)`. A set is the `Value` of `(v.set a)`, whose members `(set.of x)` are of the sort
    # `(Array Value Bool)`.
    #
    # A term is a `Name`, an `Apply`, a `Number`, a `Characters`, a `Quantifier`, or a `Sum`.
    module SMT
      # A symbol, of any name: `quote` writes it as a symbol of SMT-LIB
      Name = Data.define(:name) do
        def to_s
          SMT.quote(name)
        end
      end

      # `(f a b)`
      Apply = Data.define(:function, :arguments) do
        def to_s
          SMT.write(self, +"")
        end
      end

      # A number of the sort `Int`
      Number = Data.define(:value) do
        def to_s
          value < 0 ? "(- #{-value})" : value.to_s
        end
      end

      # The characters of a text, of the sort `String`, as a literal of SMT-LIB: `"` is written twice, and `\` and the
      # characters that are not printable ones of ASCII as `\u{…}` with their numbers, so that the literal is on one
      # line, of ASCII, and Z3 reads no escape that the text does not have
      Characters = Data.define(:value) do
        def to_s
          parts = value.each_char.map do |character|
            number = character.ord
            if character == "\""
              "\"\""
            elsif number < 32 || number > 126 || character == "\\"
              "\\u{#{number.to_s(16)}}"
            else
              character
            end
          end
          "\"#{parts.join}\""
        end
      end

      # `∀ i. low ≤ i < high ⇒ body` and `∃ i. low ≤ i < high ∧ body`, of the numbers between the two. `kind` is
      # `:forall` or `:exists`, and `variable` is the `Name` of the number in `body`, which is of the sort `Int`. Of a
      # set, `set` is its members, of the sort `(Array Value Bool)`, and the variable is of the sort `Value`, without
      # `low` and `high`: `∀ x. (select set x) ⇒ body`. A query is written without it, with the numbers and the values
      # that it has for the variable, so Z3 does not read it.
      Quantifier = Data.define(:kind, :variable, :low, :high, :body, :set) do
        def initialize(**fields)
          super(low: nil, high: nil, set: nil, **fields)
        end

        def to_s
          set ? "(#{kind} #{variable} #{set} #{body})" : "(#{kind} #{variable} #{low} #{high} #{body})"
        end
      end

      # `Σ x ∈ s. t`: the numbers `body`, of the sort `Int`, of the elements of `sequence`, of the sort `(Seq Value)`,
      # added up, which is of the sort `Int`. `variable` is the `Name` of the element in `body`, which is of the sort
      # `Value`. A query is written without it, with a function of the sequences for `body`, so Z3 does not read it.
      Sum = Data.define(:variable, :sequence, :body) do
        def to_s
          "(sum #{variable} #{sequence} #{body})"
        end
      end

      # Adds the term to the text, as `to_s` writes it: the text of an application is written once, without the texts
      # of its arguments on their own, which are in it
      def self.write(subject, text)
        unless subject.is_a?(Apply)
          return text << subject.to_s
        end
        text << "(" << quote(subject.function)
        subject.arguments.each do |argument|
          text << " "
          write(argument, text)
        end
        text << ")"
      end

      # The text of the term, where an application that is in it more than once, as the same object, is written once,
      # with a name in `let`: a query has the same terms in many places, as the arguments of a measure in its term
      def self.shared_text(subject)
        counts = {}.compare_by_identity
        order = []
        count_terms(subject, counts, order)
        shared = order.select { |term| counts[term] > 1 && term.arguments.any? { |argument| argument.is_a?(Apply) } }
        names = {}.compare_by_identity
        text = +""
        shared.each_with_index do |term, index|
          name = "|shared #{index}|"
          text << "(let ((" << name << " "
          write_named(term, text, names)
          text << ")) "
          names[term] = name
        end
        write_named(subject, text, names)
        text << (")" * shared.size)
      end

      # The applications in the term, after those in their arguments, with how many times each is in it
      def self.count_terms(subject, counts, order)
        unless subject.is_a?(Apply)
          return
        end
        if counts.key?(subject)
          counts[subject] += 1
          return
        end
        counts[subject] = 1
        subject.arguments.each { |argument| count_terms(argument, counts, order) }
        order << subject
      end

      # Adds the term to the text, with the names of the terms that have them
      def self.write_named(subject, text, names)
        name = names[subject]
        if name
          return text << name
        end
        unless subject.is_a?(Apply)
          return text << subject.to_s
        end
        text << "(" << quote(subject.function)
        subject.arguments.each do |argument|
          text << " "
          write_named(argument, text, names)
        end
        text << ")"
      end

      # The symbol of SMT-LIB of the name, which is in `| |` when it is not a simple symbol. Different names are
      # different symbols, and a symbol is on one line, as the answers of Z3 are read by the line.
      def self.quote(name)
        escaped = escape(name)
        escaped.match?(/\A[A-Za-z~!@$%^&*_+=<>.?\/-][A-Za-z0-9~!@$%^&*_+=<>.?\/-]*\z/) ? escaped : "|#{escaped}|"
      end

      # The name with `%` and two hexadecimal digits for each byte that a symbol in `| |` cannot have: `|`, `\`, and
      # what is not a printable character of ASCII, as a line break. `%` is written so too, to tell it from them.
      def self.escape(name)
        if name.match?(/\A[ -$&-\[\]-{}~]*\z/)
          return name
        end
        parts = name.bytes.map do |byte|
          plain = 32 <= byte && byte <= 126 && byte != 37 && byte != 92 && byte != 124
          plain ? byte.chr : "%#{byte.to_s(16).upcase.rjust(2, "0")}"
        end
        parts.join
      end

      def self.name(name)
        Name.new(name: name)
      end

      def self.apply(function, arguments)
        Apply.new(function: function, arguments: arguments)
      end

      def self.number(value)
        Number.new(value: value)
      end

      # The `Value` of the number
      def self.integer(number)
        apply("v.int", [number])
      end

      # The number of the `Value`, which is an integer
      def self.number_of(value)
        if value.is_a?(Apply) && value.function == "v.int"
          return value.arguments.fetch(0)
        end
        apply("int.of", [value])
      end

      # The `Value` of the sequence, which is of the sort `(Seq Value)`
      def self.sequence(elements)
        apply("v.seq", [elements])
      end

      # The sequence of the `Value`, which is a sequence
      def self.sequence_of(value)
        if value.is_a?(Apply) && value.function == "v.seq"
          return value.arguments.fetch(0)
        end
        apply("seq.of", [value])
      end

      # The characters of a text that is written
      def self.characters(value)
        Characters.new(value: value)
      end

      # The `Value` of the text, whose characters are of the sort `String`
      def self.text(characters)
        apply("v.text", [characters])
      end

      # The characters of the `Value`, which is a text
      def self.text_of(value)
        if value.is_a?(Apply) && value.function == "v.text"
          return value.arguments.fetch(0)
        end
        apply("text.of", [value])
      end

      # The sequence without elements
      def self.empty_sequence
        name("seq.none")
      end

      # The `Value` of the map, which is of the sort `(Array Value Value)`, of `v.nil` where it has no key
      def self.map(array)
        apply("v.map", [array])
      end

      # The array of the `Value`, which is a map
      def self.map_of(value)
        if value.is_a?(Apply) && value.function == "v.map"
          return value.arguments.fetch(0)
        end
        apply("map.of", [value])
      end

      # The map without keys
      def self.empty_map
        name("map.none")
      end

      # The `Value` of the set, which is of the sort `(Array Value Bool)`, true of its members
      def self.set(members)
        apply("v.set", [members])
      end

      # The members of the `Value`, which is a set
      def self.set_of(value)
        if value.is_a?(Apply) && value.function == "v.set"
          return value.arguments.fetch(0)
        end
        apply("set.of", [value])
      end

      # The set without members
      def self.empty_set
        name("set.none")
      end

      def self.truth
        name("true")
      end

      def self.falsity
        name("false")
      end

      def self.true?(subject)
        subject.is_a?(Name) && subject.name == "true"
      end

      def self.false?(subject)
        subject.is_a?(Name) && subject.name == "false"
      end

      # `(and a b)`, without `true`
      def self.conjunction(terms)
        operands = terms.flat_map { |operand| operand.is_a?(Apply) && operand.function == "and" ? operand.arguments : [operand] }.reject { |operand| true?(operand) }
        if operands.any? { |operand| false?(operand) }
          return falsity
        end
        case operands.size
        when 0
          truth
        when 1
          operands.fetch(0)
        else
          apply("and", operands)
        end
      end

      # `(or a b)`, without `false`
      def self.disjunction(terms)
        operands = terms.flat_map { |operand| operand.is_a?(Apply) && operand.function == "or" ? operand.arguments : [operand] }.reject { |operand| false?(operand) }
        if operands.any? { |operand| true?(operand) }
          return truth
        end
        case operands.size
        when 0
          falsity
        when 1
          operands.fetch(0)
        else
          apply("or", operands)
        end
      end

      def self.negation(subject)
        if true?(subject)
          return falsity
        end
        if false?(subject)
          return truth
        end
        if subject.is_a?(Apply) && subject.function == "not"
          return subject.arguments.fetch(0)
        end
        apply("not", [subject])
      end

      def self.implication(premise, conclusion)
        disjunction([negation(premise), conclusion])
      end

      def self.equality(left, right)
        left == right ? truth : apply("=", [left, right])
      end

      def self.condition(test, then_term, else_term)
        apply("ite", [test, then_term, else_term])
      end

      # The names in the term
      def self.names(subject, found)
        case subject
        when Name
          found[subject.name] = true
        when Apply
          subject.arguments.each { |argument| names(argument, found) }
        when Quantifier
          [subject.low, subject.high, subject.set].compact.each { |part| names(part, found) }
          names(subject.body, found)
        when Sum
          names(subject.sequence, found)
          names(subject.body, found)
        end
      end

      # The functions in the term
      def self.functions(subject, found)
        case subject
        when Apply
          found[subject.function] = true
          subject.arguments.each { |argument| functions(argument, found) }
        when Quantifier
          [subject.low, subject.high, subject.set].compact.each { |part| functions(part, found) }
          functions(subject.body, found)
        when Sum
          functions(subject.sequence, found)
          functions(subject.body, found)
        end
      end

      # Whether the term has a quantifier
      def self.quantified?(subject)
        case subject
        when Quantifier
          true
        when Apply
          subject.arguments.any? { |argument| quantified?(argument) }
        when Sum
          quantified?(subject.sequence) || quantified?(subject.body)
        else
          false
        end
      end

      # Whether the term has a sum
      def self.summed?(subject)
        case subject
        when Sum
          true
        when Apply
          subject.arguments.any? { |argument| summed?(argument) }
        when Quantifier
          [subject.low, subject.high, subject.set, subject.body].compact.any? { |part| summed?(part) }
        else
          false
        end
      end

      # The term with `value` for the variable of a quantifier or of a sum, which is a name. `origins` takes the
      # elements `(seq.nth s i)` that are written so, as pairs of the two terms in SMT-LIB: the new one and the one it
      # is written for.
      def self.substitute(subject, variable, value, origins)
        case subject
        when Name
          subject.name == variable ? value : subject
        when Apply
          replaced = apply(subject.function, subject.arguments.map { |argument| substitute(argument, variable, value, origins) })
          if subject.function == "seq.nth" && replaced != subject
            origins << [replaced.to_s, subject.to_s]
          end
          replaced
        when Quantifier
          # The variable of a quantifier is its own in its body
          subject.with(
            low: subject.low && substitute(subject.low, variable, value, origins),
            high: subject.high && substitute(subject.high, variable, value, origins),
            set: subject.set && substitute(subject.set, variable, value, origins),
            body: subject.variable.name == variable ? subject.body : substitute(subject.body, variable, value, origins)
          )
        when Sum
          subject.with(
            sequence: substitute(subject.sequence, variable, value, origins),
            body: subject.variable.name == variable ? subject.body : substitute(subject.body, variable, value, origins)
          )
        else
          subject
        end
      end

      # What Z3 answers to `(check-sat)`, and the values of the terms asked when it is `:sat`. It is `:rejected` when
      # Z3 answers another thing to the query, as an error of a command, and `:failed` when Z3 does not run: `message`
      # has what it answers, or why it does not run.
      Answer = Data.define(:status, :values, :message) do
        def initialize(**fields)
          super(message: nil, **fields)
        end
      end

      # `z3 -in`, which starts at the first query and runs until `close`. A query is between `(push 1)` and `(pop 1)`,
      # so that it does not see the others. Z3 answers the easy ones at once so, and takes several times as long for a
      # hard one, as the counterexample of a proof over sequences, after the queries before it as it takes for it at
      # the start. So a query that it does not answer with `LIMIT` of its resources, which it counts the same on every
      # machine, is given to it again after `(reset)`, as at the start. When Z3 cannot start, or stops, the queries
      # after it fail without it.
      class Solver
        OPTIONS = "(set-option :produce-models true)\n(set-option :random-seed 0)\n(set-option :timeout 10000)\n"

        # The resources of Z3, as its `rlimit` counts them, for a query after the others: about a third of a second
        LIMIT = 2_000_000

        # What `z3 --version` prints, as `Z3 version 4.13.0 - 64 bit`, or nil when Z3 does not run
        def self.version
          text = IO.popen(["z3", "--version"], err: File::NULL) { |io| io.read }
          text.start_with?("Z3 version") ? text.strip : nil
        rescue SystemCallError
          nil
        end

        def initialize(limit: LIMIT)
          @limit = limit
          @io = nil
          @failure = nil
          # Whether Z3 has answered a query since it started or forgot the ones before
          @asked = false
        end

        # Whether the commands, the declarations and the assertions, are satisfiable, with the values of the terms,
        # written in SMT-LIB, when they are
        def check(commands, terms)
          io = start
          unless io
            return Answer.new(status: :failed, values: {}, message: @failure)
          end
          begin
            problem = "(push 1)\n#{commands.join("\n")}\n"
            lines = []
            # The limit is of `(check-sat)` only: Z3 has it for each command, and for those after `(reset)` too
            unless ask(io, "#{problem}(set-option :rlimit #{@limit})\n(check-sat)\n(set-option :rlimit 0)\n", lines)
              return stopped(io, lines.join("\n"))
            end
            status = status_of(lines)
            again = status == :unknown
            if again
              lines = []
              unless ask(io, "(reset)\n#{OPTIONS}#{problem}(check-sat)\n", lines)
                return stopped(io, lines.join("\n"))
              end
              status = status_of(lines)
            end
            values = {}
            if status == :sat
              terms.each do |term|
                answered = []
                unless ask(io, "(get-value (#{term}))\n", answered)
                  return stopped(io, answered.join("\n"))
                end
                values[term] = answered.join(" ").strip.delete_prefix("((#{term} ").delete_suffix("))").strip
              end
            end
            io.write(again ? "(reset)\n#{OPTIONS}" : "(pop 1)\n")
            io.flush
            @asked = !again
            Answer.new(status: status, values: values, message: status == :rejected ? lines.join("\n") : nil)
          rescue SystemCallError => error
            stopped(io, error.message)
          end
        end

        # Has Z3 forget the queries that it has answered, so that it answers the next ones as when it has just started,
        # whatever those before them were
        def forget
          io = @io
          if io && @asked
            @asked = false
            begin
              io.write("(reset)\n#{OPTIONS}")
            rescue SystemCallError => error
              stopped(io, error.message)
            end
          end
        end

        def close
          io = @io
          @io = nil
          if io
            begin
              io.write("(exit)\n")
              io.flush
              io.close
            rescue SystemCallError
              # Z3 has stopped
              nil
            end
          end
        end

        private def start
          current = @io
          if current || @failure
            return current
          end
          begin
            io = IO.popen(["z3", "-in"], "r+")
            io.write(OPTIONS)
            @io = io
            @asked = false
            io
          rescue SystemCallError => error
            @failure = "cannot run `z3 -in`: #{error.message}"
            nil
          end
        end

        # Z3 does not answer any more, after `output`
        private def stopped(io, output)
          @io = nil
          failure = output.empty? ? "`z3 -in` stopped" : "`z3 -in` stopped: #{output}"
          @failure = failure
          begin
            io.close
          rescue SystemCallError
            nil
          end
          Answer.new(status: :failed, values: {}, message: failure)
        end

        # The answer to `(check-sat)` is one line. Z3 writes the errors of the commands before it.
        private def status_of(lines)
          unless lines.size == 1
            return :rejected
          end
          case lines.fetch(0).strip
          when "sat" then :sat
          when "unsat" then :unsat
          when "unknown" then :unknown
          else :rejected
          end
        end

        # Gives the commands to Z3 and reads what it answers into `lines`. It is false when Z3 stops before the end.
        private def ask(io, commands, lines)
          io.write("#{commands}(echo \"end\")\n")
          io.flush
          read_lines(io, lines)
        end

        # Reads the lines until `end` into `lines`. It is false when Z3 stops before it.
        private def read_lines(io, lines)
          line = io.gets
          while line && line.chomp != "end"
            lines << line.chomp
            line = io.gets
          end
          !line.nil?
        end
      end
    end
  end
end
