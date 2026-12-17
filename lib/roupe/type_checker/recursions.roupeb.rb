# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # What the queries say of the measures that call themselves, directly or through others. Z3 is not given what one
    # is of every argument: a quantifier over the values, which Z3 would read as often as it finds a call in what it
    # reads, does not end.
    #
    # Each measure of a group, in a state, is a function of the queries, `(rec.0.sum_to n)`, whose term is the term of
    # the measure with the parameters `?r.0`, `?r.1`, and so on, and which calls the functions of the group. Two groups
    # with the same terms are one, as the terms of the measures that read nothing that changes are the same in every
    # state, so a measure is the same of the same arguments before and after a method. A query says what a function is
    # of the arguments that its assertions call it with: the term, with the arguments for the parameters. The term has
    # other calls, so this is repeated, `ROUNDS` times: the calls of the query, and the calls of their terms.
    #
    # The term is written with what it computes of the literals, as the branch of an `if` whose condition is a
    # literal. A call whose terms of `decreases` it computes to numbers, as `sum_to(3)` and `weight(cart, 2)` of
    # `decreases n`, is unfolded whatever the round, and so are the calls of its term whose numbers are smaller, as
    # the decreases checks of the measures say of the calls that are made: so it is computed to its end, or until the
    # query has `LIMIT` of them.
    #
    # A quantifier of the query is written later for the elements and the members of the query (`Quantifiers`), with
    # calls of the elements, as `(rec.0.reaches d x)` of `∀ x ∈ v. ¬reaches(d, x)`: what the function is of those that
    # the query does not have yet is written with them, its term, whose calls are not unfolded again (`unfold`).
    #
    # So `:unsat` for what is written is `:unsat` for the assertions, and `:sat` can be for what is not written: what a
    # measure is of a call that the terms of the calls do not reach in `ROUNDS`, or that a sum or a comprehension of the
    # query writes for an element, after this.
    class Recursions



      ROUNDS = 2

      # The most definitions of the functions in a query
      LIMIT = 200

      # The function of a measure of a group: `parameters` are the names of the parameters in `body`, `sort` is `Bool`
      # for a measure of `bool`, whose `body` is a formula, and `Value` for the others, `type` is the type of the
      # values of the others, and `decreases` the integers of its `decreases`, of the sort `Int`, or nil. `link` is
      # the function of a least predicate whose derivations of a height the function is, of its arguments after the
      # height, which it implies, or nil.
      ::Roupe::TypeChecker::Recursions::Function = ::Data.define(:name, :parameters, :body, :sort, :type, :decreases, :link); class ::Roupe::TypeChecker::Recursions::Function; def initialize(**fields); fields = { decreases: nil, link: nil, **fields }; super(**fields, name: fields.fetch(:name).freeze, parameters: fields.fetch(:parameters).freeze, sort: fields.fetch(:sort).freeze, decreases: fields.fetch(:decreases).freeze, link: fields.fetch(:link).freeze); end








      end

      # A term of a measure of a group, with the names of the functions of the measures of its group in the calls,
      # before it has its own name
      ::Roupe::TypeChecker::Recursions::Template = ::Data.define(:measure, :parameters, :body, :sort, :type, :decreases, :link); class ::Roupe::TypeChecker::Recursions::Template; def initialize(**fields); fields = { decreases: nil, link: nil, **fields }; super(**fields, measure: fields.fetch(:measure).freeze, parameters: fields.fetch(:parameters).freeze, sort: fields.fetch(:sort).freeze, decreases: fields.fetch(:decreases).freeze, link: fields.fetch(:link).freeze); end








      end

      # A term of the query whose calls are unfolded, with the numbers of `decreases` of the call whose term it is
      ::Roupe::TypeChecker::Recursions::Pending = ::Data.define(:term, :numbers); class ::Roupe::TypeChecker::Recursions::Pending; def initialize(**fields); fields = { numbers: nil, **fields }; super(**fields, numbers: fields.fetch(:numbers).freeze); end
      end

      # The assertions with what the functions are of their calls, and the elements `(seq.nth s i)` that were written
      # for the ones of the terms, as pairs of the two terms in SMT-LIB: the new one and the one it is written for.
      # `defined` has the calls whose terms are written, by their texts, which `unfold` adds to, as it adds to `origins`.
      ::Roupe::TypeChecker::Recursions::Expanded = ::Data.define(:assertions, :origins, :defined); class ::Roupe::TypeChecker::Recursions::Expanded; def initialize(**fields); super(**fields, assertions: fields.fetch(:assertions).freeze, origins: fields.fetch(:origins).freeze); end




      end

      def initialize
        # The names of the functions of each group, by the terms of the group
        @groups = ::Hash.new()
        @functions = ::Hash.new()
      end

      # The name of the function of a measure in the calls of a term before it has one
      def self.placeholder(measure_name)
        "rec?#{measure_name.join("::".freeze)}"
      end

      # The names of the functions of the measures of a group, by the names of the measures, with the templates of its
      # terms
      def define(templates)
        key = templates.map do |template|
          "#{template.measure.join("::".freeze)} #{template.parameters.join(" ".freeze)} #{template.body} #{(template.decreases || [].freeze).join(" ".freeze)} #{template.link}"
        end.join("\n".freeze)
        found = @groups[key]
        if found
          return found
        end
        number = @groups.size
        names = ::Hash.new()
        templates.each { |template| names[::Roupe::TypeChecker::Recursions.placeholder(template.measure)] = "rec.#{number}.#{template.measure.join("::".freeze)}" }
        templates.each do |template|
          name = names.fetch(::Roupe::TypeChecker::Recursions.placeholder(template.measure))
          body = rename(template.body, names)
          @functions[name] = ::Roupe::TypeChecker::Recursions::Function.new(
            name: name, parameters: template.parameters, body: body, sort: template.sort, type: template.type, decreases: template.decreases,
            link: template.link
          )
        end
        named = ::Hash.new()
        templates.each { |template| named[template.measure] = names.fetch(::Roupe::TypeChecker::Recursions.placeholder(template.measure)) }
        @groups[key] = named
        named
      end

      def function(name)
        @functions[name]
      end

      # What the functions are of the calls of the assertions, and of the calls of what this writes, `ROUNDS` times,
      # and of the calls whose numbers of `decreases` are known and smaller until they end, except the functions of
      # `ending`
      def expand(assertions, ending)
        origins = ::Array.new()
        written = assertions
        pending = assertions.map { |assertion| ::Roupe::TypeChecker::Recursions::Pending.new(term: assertion, numbers: nil) }
        defined = ::Hash.new()
        round = 0
        until pending.empty?
          unfolded = ::Array.new()
          pending.each do |entry|
            calls = ::Array.new()
            collect(entry.term, calls)
            calls.each do |call|
              key = call.to_s
              if defined.key?(key) || defined.size >= ::Roupe::TypeChecker::Recursions::LIMIT || ending.include?(call.function)
                next
              end
              numbers = numbers(call)
              computed = numbers && (entry.numbers.nil? || smaller?(numbers, entry.numbers))
              if round >= ::Roupe::TypeChecker::Recursions::ROUNDS && !computed
                next
              end
              defined[key] = true
              unfolded << ::Roupe::TypeChecker::Recursions::Pending.new(term: definition(call, origins), numbers: computed ? numbers : nil)
              function = @functions.fetch(call.function)
              if function.link
                unfolded << ::Roupe::TypeChecker::Recursions::Pending.new(term: linked(function, call), numbers: nil)
              end
            end
          end
          written += unfolded.map { |entry| entry.term }
          pending = unfolded
          round += 1
        end
        ::Roupe::TypeChecker::Recursions::Expanded.new(assertions: written + taller(written), origins: origins, defined: defined)
      end

      # What a quantifier writes for an element has what the measures that call themselves are of its calls:
      # `Quantifiers#expand` is given one, with the calls that a query has written, `defined`, and the terms that the
      # elements are written for, `origins`, of `Recursions#expand`, which it adds to
      class Unfolding





        def initialize(recursions, ending, defined, origins)
          @recursions = recursions
          @ending = ending
          @defined = defined
          @origins = origins
        end

        def unfold(term)
          @recursions.unfold(term, @ending, @defined, @origins)
        end
      end

      # What the functions are of the calls of the term that are not in `defined` yet, except the functions of
      # `ending`: their terms, whose calls are not unfolded, of a term that a quantifier writes for an element
      def unfold(term, ending, defined, origins)
        calls = ::Array.new()
        collect(term, calls)
        written = ::Array.new()
        calls.each do |call|
          key = call.to_s
          if defined.key?(key) || defined.size >= ::Roupe::TypeChecker::Recursions::LIMIT || ending.include?(call.function)
            next
          end
          defined[key] = true
          written << definition(call, origins)
          function = @functions.fetch(call.function)
          if function.link
            written << linked(function, call)
          end
        end
        written
      end

      # That the derivation of a height of the call is one of its least predicate, or that a least function has the
      # value of a derivation of a height
      private def linked(function, call)
        whole = ::Roupe::TypeChecker::SMT.apply(function.link, call.arguments.drop(1))
        function.sort == "Bool".freeze ? ::Roupe::TypeChecker::SMT.implication(call, whole) : ::Roupe::TypeChecker::SMT.implication(derived(call), ::Roupe::TypeChecker::SMT.equality(whole, call))
      end

      # That a call of a least function has a value
      private def derived(call)
        ::Roupe::TypeChecker::SMT.negation(::Roupe::TypeChecker::SMT.equality(call, ::Roupe::TypeChecker::SMT.named("v.nil".freeze)))
      end

      # The most facts that a derivation of a height is one of a greater height too
      TALLER = 400

      # That the derivations of a least predicate of a height are of any greater height, of each two calls of the
      # function of the derivations of the same predicate in the assertions, whose arguments can be the same
      private def taller(assertions)
        calls = ::Array.new()
        assertions.each { |assertion| collect(assertion, calls) }
        derivations = calls.uniq { |call| call.to_s }.select { |call| @functions.fetch(call.function).link }
        facts = ::Array.new()
        derivations.each do |lower|
          derivations.each do |higher|
            if facts.size >= ::Roupe::TypeChecker::Recursions::TALLER || lower.equal?(higher) || lower.function != higher.function
              next
            end
            same = lower.arguments.drop(1).zip(higher.arguments.drop(1)).map { |left, right| ::Roupe::TypeChecker::SMT.equality(left, right) }
            heights = ::Roupe::TypeChecker::SMT.apply("<=".freeze, [::Roupe::TypeChecker::SMT.number_of(lower.arguments.fetch(0)), ::Roupe::TypeChecker::SMT.number_of(higher.arguments.fetch(0))].freeze)
            facts <<
              if @functions.fetch(lower.function).sort == "Bool".freeze
                ::Roupe::TypeChecker::SMT.implication(::Roupe::TypeChecker::SMT.conjunction([heights].freeze + same + [lower].freeze), higher)
              else
                ::Roupe::TypeChecker::SMT.implication(::Roupe::TypeChecker::SMT.conjunction([heights].freeze + same + [derived(lower)].freeze), ::Roupe::TypeChecker::SMT.equality(higher, lower))
              end
          end
        end
        facts
      end

      # The integers of `decreases` of the call, which it computes of its arguments, or nil when one is not a number
      private def numbers(call)
        found = @functions.fetch(call.function)
        unless found.decreases
          return nil
        end
        numbers = found.decreases.map do |term|
          found.parameters.each_with_index do |parameter, index|
            term = ::Roupe::TypeChecker::SMT.substitute(term, parameter, call.arguments.fetch(index), [].freeze)
          end
          compute(term)
        end
        numbers.all? { |number| number.is_a?(::Roupe::TypeChecker::SMT::Number) } ? numbers.map { |number| number.value } : nil
      end

      # Whether the numbers are smaller than those of the call whose term has the call: one is smaller than the one of
      # the other that is not negative, after the same ones, as the decreases check of the measures proves of the
      # calls that are made
      private def smaller?(numbers, before)
        numbers.each_index.any? do |index|
          numbers.first(index) == before.first(index) && before.fetch(index) >= 0 && numbers.fetch(index) < before.fetch(index)
        end
      end

      # What the function is of the arguments of the call: its term, with what it computes of the literals
      private def definition(call, origins)
        found = @functions.fetch(call.function)
        body = found.body
        found.parameters.each_with_index do |parameter, index|
          body = ::Roupe::TypeChecker::SMT.substitute(body, parameter, call.arguments.fetch(index), origins)
        end
        ::Roupe::TypeChecker::SMT.equality(call, compute(body))
      end

      # The constants that are distinct values, with those of the symbols, whose names begin with `v.:`
      CONSTANTS = ["v.nil".freeze, "v.true".freeze, "v.false".freeze].freeze

      # What the literal is, as a value that is the same of two literals of the same value and different of two of
      # different values: a number, the characters of a text, a constant, an integer, a text, or a sequence of them,
      # whose parts are written in several ways, and `nil` of another term
      private def value_of(subject)
        case subject
        when ::Roupe::TypeChecker::SMT::Number
          [:number, subject.value].freeze
        when ::Roupe::TypeChecker::SMT::Characters
          [:characters, subject.value].freeze
        when ::Roupe::TypeChecker::SMT::Name
          if ::Roupe::TypeChecker::Recursions::CONSTANTS.include?(subject.name) || subject.name.start_with?("v.:".freeze)
            [:constant, subject.name].freeze
          elsif subject.name == ::Roupe::TypeChecker::SMT.empty_sequence.name
            [:sequence, [].freeze].freeze
          end
        when ::Roupe::TypeChecker::SMT::Apply
          case subject.function
          when "v.int".freeze, "v.text".freeze, "v.seq".freeze
            inner = value_of(subject.arguments.fetch(0))
            inner && [subject.function, inner].freeze
          when "seq.unit".freeze, "seq.++".freeze
            found = elements(subject)
            values = found && found.map { |element| value_of(element) }
            values && values.all? { |value| value } ? [:sequence, values].freeze : nil
          end
        end
      end

      # The elements of a sequence that is written with them, of `seq.none`, `seq.unit`, and `seq.++`, and `nil` of
      # another term
      private def elements(subject)
        case subject
        when ::Roupe::TypeChecker::SMT::Name
          subject.name == ::Roupe::TypeChecker::SMT.empty_sequence.name ? [].freeze : nil
        when ::Roupe::TypeChecker::SMT::Apply
          case subject.function
          when "seq.unit".freeze
            [subject.arguments.fetch(0)].freeze
          when "seq.++".freeze
            parts = subject.arguments.map { |argument| elements(argument) }
            parts.all? { |part| part } ? parts.flat_map { |part| part } : nil
          end
        end
      end

      # The sequence of the elements
      private def sequence(found)
        case found.size
        when 0
          ::Roupe::TypeChecker::SMT.empty_sequence
        when 1
          ::Roupe::TypeChecker::SMT.apply("seq.unit".freeze, found)
        else
          ::Roupe::TypeChecker::SMT.apply("seq.++".freeze, found.map { |element| ::Roupe::TypeChecker::SMT.apply("seq.unit".freeze, [element].freeze) })
        end
      end

      # The digits of the number, as `str.from_int` writes them: none of a negative number
      private def digits(number)
        number >= 0 ? number.to_s : "".freeze.dup
      end

      # The term with what it computes of the literals: the numbers of the integers, `+`, `-`, `*`, and the comparisons
      # of numbers, `=` of literals, `¬`, `∧`, `∨`, the branch of `ite` whose condition is a literal, the size, the
      # elements, the parts, and the joining of sequences that are written with their elements, and the joining, the
      # size, and the digits of texts
      private def compute(subject)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return subject
        end
        arguments = subject.arguments.map { |argument| compute(argument) }
        numbers = arguments.all? { |argument| argument.is_a?(::Roupe::TypeChecker::SMT::Number) }
        case subject.function
        when "ite".freeze
          condition = arguments.fetch(0)
          if ::Roupe::TypeChecker::SMT.true?(condition)
            return arguments.fetch(1)
          end
          if ::Roupe::TypeChecker::SMT.false?(condition)
            return arguments.fetch(2)
          end
        when "int.of".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Roupe::TypeChecker::SMT::Apply) && inner.function == "v.int".freeze
            return inner.arguments.fetch(0)
          end
        when "+".freeze, "*".freeze
          if numbers
            values = arguments.map { |argument| argument.value }
            return ::Roupe::TypeChecker::SMT.number(subject.function == "+".freeze ? values.sum : values.inject(1) { |product, value| product * value })
          end
        when "-".freeze
          if numbers
            values = arguments.map { |argument| argument.value }
            return ::Roupe::TypeChecker::SMT.number(values.size == 1 ? -values.fetch(0) : values.drop(1).inject(values.fetch(0)) { |difference, value| difference - value })
          end
        when "<".freeze, "<=".freeze, ">".freeze, ">=".freeze
          if numbers && arguments.size == 2
            left = arguments.fetch(0).value
            right = arguments.fetch(1).value
            held =
              case subject.function
              when "<".freeze then left < right
              when "<=".freeze then left <= right
              when ">".freeze then left > right
              else left >= right
              end
            return held ? ::Roupe::TypeChecker::SMT.truth : ::Roupe::TypeChecker::SMT.falsity
          end
        when "=".freeze
          values = arguments.map { |argument| value_of(argument) }
          if arguments.size == 2 && values.all? { |value| value }
            return values.fetch(0) == values.fetch(1) ? ::Roupe::TypeChecker::SMT.truth : ::Roupe::TypeChecker::SMT.falsity
          end
        when "seq.of".freeze, "text.of".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Roupe::TypeChecker::SMT::Apply) && inner.function == (subject.function == "seq.of".freeze ? "v.seq".freeze : "v.text".freeze)
            return inner.arguments.fetch(0)
          end
        when "seq.len".freeze
          found = elements(arguments.fetch(0))
          if found
            return ::Roupe::TypeChecker::SMT.number(found.size)
          end
        when "seq.nth".freeze
          found = elements(arguments.fetch(0))
          index = arguments.fetch(1)
          if found && index.is_a?(::Roupe::TypeChecker::SMT::Number) && index.value >= 0 && index.value < found.size
            return found.fetch(index.value)
          end
        when "seq.extract".freeze
          found = elements(arguments.fetch(0))
          offset = arguments.fetch(1)
          count = arguments.fetch(2)
          if found && offset.is_a?(::Roupe::TypeChecker::SMT::Number) && count.is_a?(::Roupe::TypeChecker::SMT::Number)
            if offset.value < 0 || offset.value >= found.size || count.value <= 0
              return ::Roupe::TypeChecker::SMT.empty_sequence
            end
            return sequence(found[offset.value, count.value])
          end
        when "seq.++".freeze
          found = elements(::Roupe::TypeChecker::SMT.apply("seq.++".freeze, arguments))
          if found
            return sequence(found)
          end
        when "str.++".freeze
          if arguments.all? { |argument| argument.is_a?(::Roupe::TypeChecker::SMT::Characters) }
            return ::Roupe::TypeChecker::SMT.characters(arguments.map { |argument| argument.value }.join)
          end
        when "str.len".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Roupe::TypeChecker::SMT::Characters)
            return ::Roupe::TypeChecker::SMT.number(inner.value.size)
          end
        when "str.from_int".freeze, "int.text".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Roupe::TypeChecker::SMT::Number)
            return ::Roupe::TypeChecker::SMT.characters(subject.function == "int.text".freeze ? inner.value.to_s : digits(inner.value))
          end
        when "not".freeze
          return ::Roupe::TypeChecker::SMT.negation(arguments.fetch(0))
        when "and".freeze
          return ::Roupe::TypeChecker::SMT.conjunction(arguments)
        when "or".freeze
          return ::Roupe::TypeChecker::SMT.disjunction(arguments)
        end
        ::Roupe::TypeChecker::SMT.apply(subject.function, arguments)
      end

      # The calls of the functions in the term, without those of the variables of a quantifier or a sum
      private def collect(subject, calls)
        case subject
        when ::Roupe::TypeChecker::SMT::Apply
          subject.arguments.each { |argument| collect(argument, calls) }
          if @functions.key?(subject.function) && !bound?(subject)
            calls << subject
          end
        when ::Roupe::TypeChecker::SMT::Quantifier
          [subject.low, subject.high, subject.set, subject.body].freeze.compact.each { |part| collect(part, calls) }
        when ::Roupe::TypeChecker::SMT::Sum
          collect(subject.sequence, calls)
          collect(subject.body, calls)
        end
      end

      # Whether the term has a variable of a quantifier, of a sum, or of the terms of the functions, whose names begin
      # with `?`
      private def bound?(subject)
        found = ::Hash.new()
        ::Roupe::TypeChecker::SMT.names(subject, found)
        found.keys.any? { |name| name.start_with?("?".freeze) }
      end

      # The term with the names of the functions for the placeholders
      private def rename(subject, names)
        case subject
        when ::Roupe::TypeChecker::SMT::Apply
          ::Roupe::TypeChecker::SMT.apply(names[subject.function] || subject.function, subject.arguments.map { |argument| rename(argument, names) })
        when ::Roupe::TypeChecker::SMT::Quantifier
          subject.with(
            low: subject.low && rename(subject.low, names), high: subject.high && rename(subject.high, names),
            set: subject.set && rename(subject.set, names), body: rename(subject.body, names)
          )
        when ::Roupe::TypeChecker::SMT::Sum
          subject.with(sequence: rename(subject.sequence, names), body: rename(subject.body, names))
        else
          subject
        end
      end
    end
  end
end
