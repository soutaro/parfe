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
      # A term of SMT-LIB


      # A symbol, of any name: `quote` writes it as a symbol of SMT-LIB
      ::Roupe::TypeChecker::SMT::Name = ::Data.define(:name); class ::Roupe::TypeChecker::SMT::Name; def initialize(**fields); super(**fields, name: fields.fetch(:name).freeze); end
        def to_s
          ::Roupe::TypeChecker::SMT.quote(name)
        end
      end

      # `(f a b)`
      ::Roupe::TypeChecker::SMT::Apply = ::Data.define(:function, :arguments); class ::Roupe::TypeChecker::SMT::Apply; def initialize(**fields); super(**fields, function: fields.fetch(:function).freeze, arguments: fields.fetch(:arguments).freeze); end
        def to_s
          ::Roupe::TypeChecker::SMT.write(self, +"".freeze)
        end
      end

      # A number of the sort `Int`
      ::Roupe::TypeChecker::SMT::Number = ::Data.define(:value); class ::Roupe::TypeChecker::SMT::Number
        def to_s
          value < 0 ? "(- #{-value})" : value.to_s
        end
      end

      # The characters of a text, of the sort `String`, as a literal of SMT-LIB: `"` is written twice, and `\` and the
      # characters that are not printable ones of ASCII as `\u{…}` with their numbers, so that the literal is on one
      # line, of ASCII, and Z3 reads no escape that the text does not have
      ::Roupe::TypeChecker::SMT::Characters = ::Data.define(:value); class ::Roupe::TypeChecker::SMT::Characters; def initialize(**fields); super(**fields, value: fields.fetch(:value).freeze); end
        def to_s
          parts = value.each_char.map do |character|
            number = character.ord
            if character == "\"".freeze
              "\"\"".freeze
            elsif number < 32 || number > 126 || character == "\\".freeze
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
      ::Roupe::TypeChecker::SMT::Quantifier = ::Data.define(:kind, :variable, :low, :high, :body, :set); class ::Roupe::TypeChecker::SMT::Quantifier; def initialize(**fields) = super(low: nil, high: nil, set: nil, **fields)








        def to_s
          set ? "(#{kind} #{variable} #{set} #{body})" : "(#{kind} #{variable} #{low} #{high} #{body})"
        end
      end

      # `Σ x ∈ s. t`: the numbers `body`, of the sort `Int`, of the elements of `sequence`, of the sort `(Seq Value)`,
      # added up, which is of the sort `Int`. `variable` is the `Name` of the element in `body`, which is of the sort
      # `Value`. A query is written without it, with a function of the sequences for `body`, so Z3 does not read it.
      ::Roupe::TypeChecker::SMT::Sum = ::Data.define(:variable, :sequence, :body); class ::Roupe::TypeChecker::SMT::Sum
        def to_s
          "(sum #{variable} #{sequence} #{body})"
        end
      end

      # Adds the term to the text, as `to_s` writes it: the text of an application is written once, without the texts
      # of its arguments on their own, which are in it
      def self.write(subject, text)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return text << subject.to_s
        end
        text << "(".freeze << quote(subject.function)
        subject.arguments.each do |argument|
          text << " ".freeze
          write(argument, text)
        end
        text << ")".freeze
      end

      # The text of the term, where an application that is in it more than once, as the same object, is written once,
      # with a name in `let`: a query has the same terms in many places, as the arguments of a measure in its term
      def self.shared_text(subject)
        counts = ::Hash.new().compare_by_identity
        order = ::Array.new()
        count_terms(subject, counts, order)
        shared = order.select { |term| counts[term] > 1 && term.arguments.any? { |argument| argument.is_a?(::Roupe::TypeChecker::SMT::Apply) } }
        names = ::Hash.new().compare_by_identity
        text = +"".freeze
        shared.each_with_index do |term, index|
          name = "|shared #{index}|"
          text << "(let ((".freeze << name << " ".freeze
          write_named(term, text, names)
          text << ")) ".freeze
          names[term] = name
        end
        write_named(subject, text, names)
        text << (")".freeze * shared.size)
      end

      # The applications in the term, after those in their arguments, with how many times each is in it
      def self.count_terms(subject, counts, order)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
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
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return text << subject.to_s
        end
        text << "(".freeze << quote(subject.function)
        subject.arguments.each do |argument|
          text << " ".freeze
          write_named(argument, text, names)
        end
        text << ")".freeze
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
          plain ? byte.chr : "%#{byte.to_s(16).upcase.rjust(2, "0".freeze)}"
        end
        parts.join
      end

      def self.name(name)
        ::Roupe::TypeChecker::SMT::Name.new(name: name)
      end

      def self.apply(function, arguments)
        ::Roupe::TypeChecker::SMT::Apply.new(function: function, arguments: arguments)
      end

      def self.number(value)
        ::Roupe::TypeChecker::SMT::Number.new(value: value)
      end

      # The `Value` of the number
      def self.integer(number)
        apply("v.int".freeze, [number].freeze)
      end

      # The number of the `Value`, which is an integer
      def self.number_of(value)
        if value.is_a?(::Roupe::TypeChecker::SMT::Apply) && value.function == "v.int".freeze
          return value.arguments.fetch(0)
        end
        apply("int.of".freeze, [value].freeze)
      end

      # The `Value` of the sequence, which is of the sort `(Seq Value)`
      def self.sequence(elements)
        apply("v.seq".freeze, [elements].freeze)
      end

      # The sequence of the `Value`, which is a sequence
      def self.sequence_of(value)
        if value.is_a?(::Roupe::TypeChecker::SMT::Apply) && value.function == "v.seq".freeze
          return value.arguments.fetch(0)
        end
        apply("seq.of".freeze, [value].freeze)
      end

      # The characters of a text that is written
      def self.characters(value)
        ::Roupe::TypeChecker::SMT::Characters.new(value: value)
      end

      # The `Value` of the text, whose characters are of the sort `String`
      def self.text(characters)
        apply("v.text".freeze, [characters].freeze)
      end

      # The characters of the `Value`, which is a text
      def self.text_of(value)
        if value.is_a?(::Roupe::TypeChecker::SMT::Apply) && value.function == "v.text".freeze
          return value.arguments.fetch(0)
        end
        apply("text.of".freeze, [value].freeze)
      end

      # The sequence without elements
      def self.empty_sequence
        name("seq.none".freeze)
      end

      # The `Value` of the map, which is of the sort `(Array Value Value)`, of `v.nil` where it has no key
      def self.map(array)
        apply("v.map".freeze, [array].freeze)
      end

      # The array of the `Value`, which is a map
      def self.map_of(value)
        if value.is_a?(::Roupe::TypeChecker::SMT::Apply) && value.function == "v.map".freeze
          return value.arguments.fetch(0)
        end
        apply("map.of".freeze, [value].freeze)
      end

      # The map without keys
      def self.empty_map
        name("map.none".freeze)
      end

      # The `Value` of the set, which is of the sort `(Array Value Bool)`, true of its members
      def self.set(members)
        apply("v.set".freeze, [members].freeze)
      end

      # The members of the `Value`, which is a set
      def self.set_of(value)
        if value.is_a?(::Roupe::TypeChecker::SMT::Apply) && value.function == "v.set".freeze
          return value.arguments.fetch(0)
        end
        apply("set.of".freeze, [value].freeze)
      end

      # The set without members
      def self.empty_set
        name("set.none".freeze)
      end

      def self.truth
        name("true".freeze)
      end

      def self.falsity
        name("false".freeze)
      end

      def self.true?(subject)
        subject.is_a?(::Roupe::TypeChecker::SMT::Name) && subject.name == "true".freeze
      end

      def self.false?(subject)
        subject.is_a?(::Roupe::TypeChecker::SMT::Name) && subject.name == "false".freeze
      end

      # `(and a b)`, without `true`
      def self.conjunction(terms)
        operands = terms.flat_map { |operand| operand.is_a?(::Roupe::TypeChecker::SMT::Apply) && operand.function == "and".freeze ? operand.arguments : [operand].freeze }.reject { |operand| true?(operand) }
        if operands.any? { |operand| false?(operand) }
          return falsity
        end
        case operands.size
        when 0
          truth
        when 1
          operands.fetch(0)
        else
          apply("and".freeze, operands)
        end
      end

      # `(or a b)`, without `false`
      def self.disjunction(terms)
        operands = terms.flat_map { |operand| operand.is_a?(::Roupe::TypeChecker::SMT::Apply) && operand.function == "or".freeze ? operand.arguments : [operand].freeze }.reject { |operand| false?(operand) }
        if operands.any? { |operand| true?(operand) }
          return truth
        end
        case operands.size
        when 0
          falsity
        when 1
          operands.fetch(0)
        else
          apply("or".freeze, operands)
        end
      end

      def self.negation(subject)
        if true?(subject)
          return falsity
        end
        if false?(subject)
          return truth
        end
        if subject.is_a?(::Roupe::TypeChecker::SMT::Apply) && subject.function == "not".freeze
          return subject.arguments.fetch(0)
        end
        apply("not".freeze, [subject].freeze)
      end

      def self.implication(premise, conclusion)
        disjunction([negation(premise), conclusion].freeze)
      end

      def self.equality(left, right)
        left == right ? truth : apply("=".freeze, [left, right].freeze)
      end

      def self.condition(test, then_term, else_term)
        apply("ite".freeze, [test, then_term, else_term].freeze)
      end

      # The names in the term
      def self.names(subject, found)
        case subject
        when ::Roupe::TypeChecker::SMT::Name
          found[subject.name] = true
        when ::Roupe::TypeChecker::SMT::Apply
          subject.arguments.each { |argument| names(argument, found) }
        when ::Roupe::TypeChecker::SMT::Quantifier
          [subject.low, subject.high, subject.set].freeze.compact.each { |part| names(part, found) }
          names(subject.body, found)
        when ::Roupe::TypeChecker::SMT::Sum
          names(subject.sequence, found)
          names(subject.body, found)
        end
      end

      # The functions in the term
      def self.functions(subject, found)
        case subject
        when ::Roupe::TypeChecker::SMT::Apply
          found[subject.function] = true
          subject.arguments.each { |argument| functions(argument, found) }
        when ::Roupe::TypeChecker::SMT::Quantifier
          [subject.low, subject.high, subject.set].freeze.compact.each { |part| functions(part, found) }
          functions(subject.body, found)
        when ::Roupe::TypeChecker::SMT::Sum
          functions(subject.sequence, found)
          functions(subject.body, found)
        end
      end

      # Whether the term has a quantifier
      def self.quantified?(subject)
        case subject
        when ::Roupe::TypeChecker::SMT::Quantifier
          true
        when ::Roupe::TypeChecker::SMT::Apply
          subject.arguments.any? { |argument| quantified?(argument) }
        when ::Roupe::TypeChecker::SMT::Sum
          quantified?(subject.sequence) || quantified?(subject.body)
        else
          false
        end
      end

      # Whether the term has a sum
      def self.summed?(subject)
        case subject
        when ::Roupe::TypeChecker::SMT::Sum
          true
        when ::Roupe::TypeChecker::SMT::Apply
          subject.arguments.any? { |argument| summed?(argument) }
        when ::Roupe::TypeChecker::SMT::Quantifier
          [subject.low, subject.high, subject.set, subject.body].freeze.compact.any? { |part| summed?(part) }
        else
          false
        end
      end

      # The term with `value` for the variable of a quantifier or of a sum, which is a name. `origins` takes the
      # elements `(seq.nth s i)` that are written so, as pairs of the two terms in SMT-LIB: the new one and the one it
      # is written for.
      def self.substitute(subject, variable, value, origins)
        case subject
        when ::Roupe::TypeChecker::SMT::Name
          subject.name == variable ? value : subject
        when ::Roupe::TypeChecker::SMT::Apply
          replaced = apply(subject.function, subject.arguments.map { |argument| substitute(argument, variable, value, origins) })
          if subject.function == "seq.nth".freeze && replaced != subject
            origins << [replaced.to_s, subject.to_s].freeze
          end
          replaced
        when ::Roupe::TypeChecker::SMT::Quantifier
          # The variable of a quantifier is its own in its body
          subject.with(
            low: subject.low && substitute(subject.low, variable, value, origins),
            high: subject.high && substitute(subject.high, variable, value, origins),
            set: subject.set && substitute(subject.set, variable, value, origins),
            body: subject.variable.name == variable ? subject.body : substitute(subject.body, variable, value, origins)
          )
        when ::Roupe::TypeChecker::SMT::Sum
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
      ::Roupe::TypeChecker::SMT::Answer = ::Data.define(:status, :values, :message); class ::Roupe::TypeChecker::SMT::Answer; def initialize(**fields); fields = { message: nil, **fields }; super(**fields, values: fields.fetch(:values).freeze, message: fields.fetch(:message).freeze); end




      end

      # `z3 -in`, which starts at the first query and runs until `close`. A query is between `(push 1)` and `(pop 1)`,
      # so that it does not see the others. Z3 answers the easy ones at once so, and takes several times as long for a
      # hard one, as the counterexample of a proof over sequences, after the queries before it as it takes for it at
      # the start. So a query that it does not answer with `LIMIT` of its resources, which it counts the same on every
      # machine, is given to it again after `(reset)`, as at the start. When Z3 cannot start, or stops, the queries
      # after it fail without it.
      class Solver





        OPTIONS = "(set-option :produce-models true)\n(set-option :random-seed 0)\n(set-option :timeout 10000)\n".freeze

        # The resources of Z3, as its `rlimit` counts them, for a query after the others: about a third of a second
        LIMIT = 2_000_000

        # What `z3 --version` prints, as `Z3 version 4.13.0 - 64 bit`, or nil when Z3 does not run
        def self.version
          text = ::IO.popen(["z3".freeze, "--version".freeze].freeze, err: ::File::NULL) { |io| io.read }
          text.start_with?("Z3 version".freeze) ? text.strip : nil
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
          nil
        end

        def initialize(limit: ::Roupe::TypeChecker::SMT::Solver::LIMIT)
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
            return ::Roupe::TypeChecker::SMT::Answer.new(status: :failed, values: {}.freeze, message: @failure)
          end
          begin
            problem = "(push 1)\n#{commands.join("\n".freeze)}\n"
            lines = ::Array.new()
            # The limit is of `(check-sat)` only: Z3 has it for each command, and for those after `(reset)` too
            unless ask(io, "#{problem}(set-option :rlimit #{@limit})\n(check-sat)\n(set-option :rlimit 0)\n", lines)
              return stopped(io, lines.join("\n".freeze))
            end
            status = status_of(lines)
            again = status == :unknown
            if again
              lines = ::Array.new()
              unless ask(io, "(reset)\n#{::Roupe::TypeChecker::SMT::Solver::OPTIONS}#{problem}(check-sat)\n", lines)
                return stopped(io, lines.join("\n".freeze))
              end
              status = status_of(lines)
            end
            values = ::Hash.new()
            if status == :sat
              terms.each do |term|
                answered = ::Array.new()
                unless ask(io, "(get-value (#{term}))\n", answered)
                  return stopped(io, answered.join("\n".freeze))
                end
                values[term] = answered.join(" ".freeze).strip.delete_prefix("((#{term} ").delete_suffix("))".freeze).strip
              end
            end
            io.write(again ? "(reset)\n#{::Roupe::TypeChecker::SMT::Solver::OPTIONS}" : "(pop 1)\n".freeze)
            io.flush
            @asked = !again
            ::Roupe::TypeChecker::SMT::Answer.new(status: status, values: values, message: status == :rejected ? lines.join("\n".freeze) : nil)
          rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError => error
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
              io.write("(reset)\n#{::Roupe::TypeChecker::SMT::Solver::OPTIONS}")
            rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError => error
              stopped(io, error.message)
            end
          end
        end

        def close
          io = @io
          @io = nil
          if io
            begin
              io.write("(exit)\n".freeze)
              io.flush
              io.close
            rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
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
            io = ::IO.popen(["z3".freeze, "-in".freeze].freeze, "r+".freeze)
            io.write(::Roupe::TypeChecker::SMT::Solver::OPTIONS)
            @io = io
            @asked = false
            io
          rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError => error
            @failure = "cannot run `z3 -in`: #{error.message}"
            nil
          end
        end

        # Z3 does not answer any more, after `output`
        private def stopped(io, output)
          @io = nil
          failure = output.empty? ? "`z3 -in` stopped".freeze : "`z3 -in` stopped: #{output}"
          @failure = failure
          begin
            io.close
          rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
            nil
          end
          ::Roupe::TypeChecker::SMT::Answer.new(status: :failed, values: {}.freeze, message: failure)
        end

        # The answer to `(check-sat)` is one line. Z3 writes the errors of the commands before it.
        private def status_of(lines)
          unless lines.size == 1
            return :rejected
          end
          case lines.fetch(0).strip
          when "sat".freeze then :sat
          when "unsat".freeze then :unsat
          when "unknown".freeze then :unknown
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
          while line && line.chomp != "end".freeze
            lines << line.chomp
            line = io.gets
          end
          !line.nil?
        end
      end
    end
  end
end
