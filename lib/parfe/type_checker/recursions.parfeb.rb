# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What the queries say of the measures that call themselves, directly or through others, and of the least predicates
    # and functions. Z3 is not given what one is of every argument: a quantifier over the values, which Z3 would read as
    # often as it finds a call in what it reads, does not end.
    #
    # Each measure of a group, in a state, is a function of the queries, `(rec.0.sum_to n)`, whose term is the term of
    # the measure with the parameters `?r.sum_to.0`, `?r.sum_to.1`, and so on, and which calls the functions of the
    # group: the parameters of two measures have two names, as their elements are of two types. Two groups with the same
    # terms are one, as the terms of the measures that read nothing that changes are the same in every state, so a
    # measure is the same of the same arguments before and after a method. A query says what a function is of the
    # arguments that its assertions call it with: the term, with the arguments for the parameters. The term has other
    # calls, so this is repeated, `ROUNDS` times: the calls of the query, and the calls of their terms.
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
      # height, which it implies, or nil. `choosing` is whether the body has a quantifier of every value, as
      # `∃ y :: node. φ` of a rule.
      ::Parfe::TypeChecker::Recursions::Function = ::Data.define(:name, :parameters, :body, :sort, :type, :decreases, :link, :choosing); class ::Parfe::TypeChecker::Recursions::Function; def initialize(name:, parameters:, body:, sort:, type:, decreases: nil, link: nil, choosing: false) = super(name: name.freeze, parameters: parameters.freeze, body: body, sort: sort.freeze, type: type, decreases: decreases.freeze, link: link.freeze, choosing: choosing)









      end

      # A term of a measure of a group, with the names of the functions of the measures of its group in the calls,
      # before it has its own name
      ::Parfe::TypeChecker::Recursions::Template = ::Data.define(:measure, :parameters, :body, :sort, :type, :decreases, :link); class ::Parfe::TypeChecker::Recursions::Template; def initialize(measure:, parameters:, body:, sort:, type:, decreases: nil, link: nil) = super(measure: measure.freeze, parameters: parameters.freeze, body: body, sort: sort.freeze, type: type, decreases: decreases.freeze, link: link.freeze)








      end

      # A term of the query whose calls are unfolded, with the numbers of `decreases` of the call whose term it is
      ::Parfe::TypeChecker::Recursions::Pending = ::Data.define(:term, :numbers); class ::Parfe::TypeChecker::Recursions::Pending; def initialize(term:, numbers: nil) = super(term: term, numbers: numbers.freeze)
      end

      # The assertions with what the functions are of their calls, and the elements `(seq.nth s i)` that were written
      # for the ones of the terms, as pairs of the two terms: the new one and the one it is written for. `defined` has
      # the calls whose terms are written, `whole` is whether no call is left without its
      # term because of the rounds, and `left` is whether the assertions have calls that the goal does not have, which
      # are left without their terms.
      ::Parfe::TypeChecker::Recursions::Expanded = ::Data.define(:assertions, :origins, :defined, :whole, :left); class ::Parfe::TypeChecker::Recursions::Expanded; def initialize(assertions:, origins:, defined:, whole:, left:) = super(assertions: assertions.freeze, origins: origins.freeze, defined: defined.freeze, whole: whole, left: left)






      end

      # A term with the arguments for the parameters, with the elements `(seq.nth s i)` that are written so, as
      # `SMT.substitute` gives them
      ::Parfe::TypeChecker::Recursions::Substituted = ::Data.define(:term, :origins); class ::Parfe::TypeChecker::Recursions::Substituted; def initialize(term:, origins:) = super(term: term, origins: origins.freeze)
      end

      # What `unfold` writes of a term: the facts, the calls whose terms they have, and the elements that they
      # write, as `Expanded` has them
      ::Parfe::TypeChecker::Recursions::Unfolded = ::Data.define(:facts, :defined, :origins); class ::Parfe::TypeChecker::Recursions::Unfolded; def initialize(facts:, defined:, origins:) = super(facts: facts.freeze, defined: defined.freeze, origins: origins.freeze)




      end

      # What a quantifier writes for an element has what the measures that call themselves are of its calls:
      # `Quantifiers#expand` is given one, with the calls that a query has written, `defined` of `Recursions#expand`,
      # which it adds to
      ::Parfe::TypeChecker::Recursions::Unfolding = ::Data.define(:recursions, :ending, :defined); class ::Parfe::TypeChecker::Recursions::Unfolding; def initialize(recursions:, ending:, defined:) = super(recursions: recursions, ending: ending.freeze, defined: defined.freeze)
      end

      def initialize
        # The names of the functions of each group, by the terms of the group
        @groups = ::Hash.new()
        @functions = ::Hash.new()
      end

      # The name of the function of a measure in the calls of a term before it has one
      def self.placeholder(measure_name)
        ("rec?#{measure_name.join("::".freeze)}".freeze).freeze
      end

      # The names of the functions of the measures of a group that is defined, by the names of the measures
      def group(templates)
        (@groups[templates.dup.freeze]).freeze
      end

      # The names that the functions of the measures of the group that is defined next have, by their placeholders
      def names(templates)
        number = @groups.size
        found = ::Hash.new()
        templates.each { |template| found[::Parfe::TypeChecker::Recursions.placeholder(template.measure)] = "rec.#{number}.#{template.measure.join("::".freeze)}".freeze }
        found
      end

      # The names of the functions of the measures of a group, by the names of the measures, with the templates of its
      # terms
      #
      # The term of a comprehension of a template is a function, which calls the measures of the group by their
      # placeholders too: `renamed` is the names of `names`, with those of the functions of the same terms with the
      # names of the group for the functions of the comprehensions, which the terms of the functions are written with.
      def define(templates, renamed)

        key = templates.dup.freeze
        found = @groups[key]
        if found
          return (found).freeze
        end
        named = ::Hash.new()
        templates.each do |template|
          name = renamed.fetch(::Parfe::TypeChecker::Recursions.placeholder(template.measure))
          body = ::Parfe::TypeChecker::Recursions.rename(template.body, renamed)
          @functions[name] = ::Parfe::TypeChecker::Recursions::Function.new(
            name: name, parameters: template.parameters, body: body, sort: template.sort, type: template.type, decreases: template.decreases,
            link: template.link, choosing: ::Parfe::TypeChecker::SMT.chosen?(body)
          )
          named[template.measure] = name
        end
        defined = named.freeze
        @groups[key] = defined
        (defined).freeze
      end

      def function(name)
        @functions[name]
      end

      # What the functions are of the calls of the assertions, and of the calls of what this writes, `rounds` times,
      # and of the calls whose numbers of `decreases` are known and smaller until they end, except the functions of
      # `ending`. Where there is a `goal`, one of the assertions, the calls are those of it only.
      def expand(assertions, ending, rounds = ::Parfe::TypeChecker::Recursions::ROUNDS, goal = nil)
        origins = ::Array.new()
        written = ::Array.new()
        written.concat(assertions)
        subjects = ((goal ? [goal].freeze : assertions.dup.freeze)).freeze
        pending = (subjects.map { |subject| ::Parfe::TypeChecker::Recursions::Pending.new(term: subject, numbers: nil) }.freeze).freeze
        defined = ::Hash.new()
        round = 0
        whole = true
        # Each round but the last defines a call, and there are `LIMIT` of them at most
        fuel = ::Parfe::TypeChecker::Recursions::LIMIT + 1
        until pending.empty? || fuel <= 0

          fuel -= 1
          unfolded = ::Array.new()
          pending.each do |entry|
            calls_of(entry.term).each do |call|
              if defined.key?(call) || defined.size >= ::Parfe::TypeChecker::Recursions::LIMIT || ending.include?(call.function)
                next
              end
              numbers = (numbers(call)).freeze
              before = entry.numbers
              computed = numbers && (before.nil? || smaller?(numbers, before)) ? numbers : nil
              if round >= rounds && computed.nil?
                whole = false
                next
              end
              defined[call] = true
              definition = definition(call)
              origins.concat(definition.origins)
              unfolded << ::Parfe::TypeChecker::Recursions::Pending.new(term: definition.term, numbers: computed)
              function = @functions.fetch(call.function)
              link = function.link
              if link
                unfolded << ::Parfe::TypeChecker::Recursions::Pending.new(term: linked(link, function, call), numbers: nil)
              end
            end
          end
          unfolded.each { |entry| written << entry.term }
          pending = unfolded.dup.freeze
          round += 1
        end
        left = !goal.nil? && assertions.any? { |assertion| calls_of(assertion).any? { |call| !defined.key?(call) && !ending.include?(call.function) } }
        ::Parfe::TypeChecker::Recursions::Expanded.new(assertions: written + taller(written), origins: origins.dup, defined: defined.dup, whole: whole && !left, left: left)
      end

      # What the functions are of the calls of the term that are not in `defined` yet, except the functions of
      # `ending`: their terms, whose calls are not unfolded, of a term that a quantifier writes for an element.
      #
      # A term with `∃ y :: node. φ` gives a new value where the call holds, whose calls would give others: so a query is
      # given that the call holds where the term does, and not what the term is where the call holds. Of a term that a
      # quantifier of every value writes, `chosen`, it is given neither, as each value would ask for all the others.
      def unfold(term, ending, defined, chosen)
        facts = ::Array.new()
        added = ::Hash.new()
        origins = ::Array.new()
        calls_of(term).each do |call|
          if defined.key?(call) || added.key?(call) || defined.size + added.size >= ::Parfe::TypeChecker::Recursions::LIMIT || ending.include?(call.function)
            next
          end
          added[call] = true
          function = @functions.fetch(call.function)
          unless function.choosing && chosen
            definition = definition(call)
            whole = definition.term
            origins.concat(definition.origins)
            facts << (function.choosing && whole.is_a?(::Parfe::TypeChecker::SMT::Apply) && whole.function == "=".freeze ? ::Parfe::TypeChecker::SMT.implication(whole.arguments.fetch(1), whole.arguments.fetch(0)) : whole)
          end
          link = function.link
          if link
            facts << linked(link, function, call)
          end
        end
        ::Parfe::TypeChecker::Recursions::Unfolded.new(facts: facts, defined: added.keys, origins: origins)
      end

      # That the derivation of a height of the call is one of its least predicate, `link`, or that a least function
      # has the value of a derivation of a height
      private def linked(link, function, call); link.freeze
        whole = ::Parfe::TypeChecker::SMT.apply(link, call.arguments.drop(1))
        function.sort == "Bool".freeze ? ::Parfe::TypeChecker::SMT.implication(call, whole) : ::Parfe::TypeChecker::SMT.implication(derived(call), ::Parfe::TypeChecker::SMT.equality(whole, call))
      end

      # That a call of a least function has a value
      private def derived(call)
        ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(call, ::Parfe::TypeChecker::SMT.named("v.nil".freeze)))
      end

      # The most facts that a derivation of a height is one of a greater height too
      TALLER = 400

      # That the derivations of a least predicate of a height are of any greater height, of each two calls of the
      # function of the derivations of the same predicate in the assertions, whose arguments can be the same
      private def taller(assertions)
        calls = ::Array.new()
        assertions.each { |assertion| calls.concat(calls_of(assertion)) }
        derivations = calls.uniq.select { |call| !@functions.fetch(call.function).link.nil? }
        facts = ::Array.new()
        derivations.each do |lower|
          derivations.each do |higher|
            if facts.size >= ::Parfe::TypeChecker::Recursions::TALLER || lower.equal?(higher) || lower.function != higher.function
              next
            end
            same = ::Parfe::TypeChecker::Recursions.equalities(lower.arguments.drop(1), higher.arguments.drop(1))
            heights = ::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number_of(lower.arguments.fetch(0)), ::Parfe::TypeChecker::SMT.number_of(higher.arguments.fetch(0))].freeze)
            facts <<
              if @functions.fetch(lower.function).sort == "Bool".freeze
                ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction([heights].freeze + same + [lower].freeze), higher)
              else
                ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction([heights].freeze + same + [derived(lower)].freeze), ::Parfe::TypeChecker::SMT.equality(higher, lower))
              end
          end
        end
        facts.dup
      end

      # That each term of the first is the one of the second at its index
      def self.equalities(left, right)
        found = ::Array.new()
        index = 0
        while index < left.size && index < right.size

          found << ::Parfe::TypeChecker::SMT.equality(left.fetch(index), right.fetch(index))
          index += 1
        end
        found
      end

      # The integers of `decreases` of the call, which it computes of its arguments, or nil when one is not a number
      private def numbers(call)
        found = @functions.fetch(call.function)
        decreasing = found.decreases
        unless decreasing
          return nil
        end
        values = ::Array.new()
        all = true
        decreasing.each do |term|
          computed = compute(::Parfe::TypeChecker::Recursions.substituted(term, found.parameters, call.arguments).term, ::Hash.new())
          if computed.is_a?(::Parfe::TypeChecker::SMT::Number)
            values << computed.value
          else
            all = false
          end
        end
        all ? values : nil
      end

      # Whether the numbers are smaller than those of the call whose term has the call: one is smaller than the one of
      # the other that is not negative, after the same ones, as the decreases check of the measures proves of the
      # calls that are made
      private def smaller?(numbers, before)
        index = 0
        while index < numbers.size && index < before.size

          if numbers.first(index) == before.first(index) && before.fetch(index) >= 0 && numbers.fetch(index) < before.fetch(index)
            return true
          end
          index += 1
        end
        false
      end

      # The term with the arguments for the parameters, one after another, as `SMT.substitute` writes each
      def self.substituted(body, parameters, arguments)
        term = body
        origins = ::Array.new()
        index = 0
        while index < parameters.size && index < arguments.size

          term = ::Parfe::TypeChecker::SMT.substitute(term, parameters.fetch(index), arguments.fetch(index), origins)
          index += 1
        end
        ::Parfe::TypeChecker::Recursions::Substituted.new(term: term, origins: origins.dup)
      end

      # What the function is of the arguments of the call: its term, with what it computes of the literals
      private def definition(call)
        found = @functions.fetch(call.function)
        written = ::Parfe::TypeChecker::Recursions.substituted(found.body, found.parameters, call.arguments)
        ::Parfe::TypeChecker::Recursions::Substituted.new(term: ::Parfe::TypeChecker::SMT.equality(call, compute(written.term, ::Hash.new())), origins: written.origins)
      end

      # The constants that are distinct values, with those of the symbols, whose names begin with `v.:`
      CONSTANTS = ["v.nil".freeze, "v.true".freeze, "v.false".freeze].freeze

      # What a literal is, as a value that is the same of two literals of the same value and different of two of
      # different values: a number, the characters of a text, a constant, a sequence of them, or one of them as a
      # value, `v.int`, `v.text`, or `v.seq`, whose `text` is empty and whose `parts` has it
      ::Parfe::TypeChecker::Recursions::Literal = ::Data.define(:kind, :text, :parts); class ::Parfe::TypeChecker::Recursions::Literal; def initialize(kind:, text:, parts:) = super(kind: kind.freeze, text: text.freeze, parts: parts.freeze)
      end

      # What the literal is, whose parts are written in several ways, and nil of another term
      private def value_of(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Number
          ::Parfe::TypeChecker::Recursions::Literal.new(kind: "number".freeze, text: subject.value.to_s, parts: [].freeze)
        when ::Parfe::TypeChecker::SMT::Characters
          ::Parfe::TypeChecker::Recursions::Literal.new(kind: "characters".freeze, text: subject.value, parts: [].freeze)
        when ::Parfe::TypeChecker::SMT::Name
          if ::Parfe::TypeChecker::Recursions::CONSTANTS.include?(subject.name) || subject.name.start_with?("v.:".freeze)
            ::Parfe::TypeChecker::Recursions::Literal.new(kind: "constant".freeze, text: subject.name, parts: [].freeze)
          elsif subject.name == ::Parfe::TypeChecker::SMT.empty_sequence.name
            ::Parfe::TypeChecker::Recursions::Literal.new(kind: "sequence".freeze, text: "".freeze, parts: [].freeze)
          end
        when ::Parfe::TypeChecker::SMT::Apply
          case subject.function
          when "v.int".freeze, "v.text".freeze, "v.seq".freeze
            inner = subject.arguments.map { |argument| value_of(argument) }.first
            inner ? ::Parfe::TypeChecker::Recursions::Literal.new(kind: subject.function, text: "".freeze, parts: [inner].freeze) : nil
          when "seq.unit".freeze, "seq.++".freeze
            parts = sequence_values(subject)
            parts ? ::Parfe::TypeChecker::Recursions::Literal.new(kind: "sequence".freeze, text: "".freeze, parts: parts) : nil
          end
        end
      end

      # What the elements of a sequence that is written with them are, of `seq.none`, `seq.unit`, and `seq.++`, and nil
      # of another term or where one is not a literal
      private def sequence_values(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Name
          subject.name == ::Parfe::TypeChecker::SMT.empty_sequence.name ? ::Array.new() : nil
        when ::Parfe::TypeChecker::SMT::Apply
          case subject.function
          when "seq.unit".freeze
            value = subject.arguments.map { |argument| value_of(argument) }.first
            value ? [value].freeze.dup : nil
          when "seq.++".freeze
            values = ::Array.new()
            all = true
            subject.arguments.each do |argument|
              part = sequence_values(argument)
              if part
                values.concat(part)
              else
                all = false
              end
            end
            all ? values : nil
          end
        end
      end

      # The elements of a sequence that is written with them, of `seq.none`, `seq.unit`, and `seq.++`, and `nil` of
      # another term
      private def elements(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Name
          subject.name == ::Parfe::TypeChecker::SMT.empty_sequence.name ? ::Array.new() : nil
        when ::Parfe::TypeChecker::SMT::Apply
          case subject.function
          when "seq.unit".freeze
            [subject.arguments.fetch(0)].freeze.dup
          when "seq.++".freeze
            found = ::Array.new()
            all = true
            subject.arguments.each do |argument|
              part = elements(argument)
              if part
                found.concat(part)
              else
                all = false
              end
            end
            all ? found : nil
          end
        end
      end

      # The sequence of the elements
      private def sequence(found)
        case found.size
        when 0
          ::Parfe::TypeChecker::SMT.empty_sequence
        when 1
          ::Parfe::TypeChecker::SMT.apply("seq.unit".freeze, found.dup)
        else
          ::Parfe::TypeChecker::SMT.apply("seq.++".freeze, found.map { |element| ::Parfe::TypeChecker::SMT.apply("seq.unit".freeze, [element].freeze) })
        end
      end

      # The `count` characters from the offset, or those that the text has, as `str.substr` gives them: none where the
      # offset is not within the text or the count is not positive
      private def part(value, offset, count); value.freeze
        if offset < 0 || count <= 0
          return "".freeze
        end
        ((value[offset, count] || "".freeze).dup).freeze
      end

      # The digits of the number, as `str.from_int` writes them: none of a negative number
      private def digits(number)
        number >= 0 ? number.to_s : "".freeze.dup
      end

      # The numbers of the terms, or nil where one is not a number
      private def numbers_of(terms)
        values = ::Array.new()
        all = true
        terms.each do |term|
          if term.is_a?(::Parfe::TypeChecker::SMT::Number)
            values << term.value
          else
            all = false
          end
        end
        all ? values : nil
      end

      # The characters of the terms, or nil where one is not characters
      private def characters_of(terms)
        text = "".freeze.dup
        all = true
        terms.each do |term|
          if term.is_a?(::Parfe::TypeChecker::SMT::Characters)
            text << term.value
          else
            all = false
          end
        end
        all ? text : nil
      end

      # The term with what it computes of the literals: the numbers of the integers, `+`, `-`, `*`, and the comparisons
      # of numbers, `=` of literals, `¬`, `∧`, `∨`, the branch of `ite` whose condition is a literal, the size, the
      # elements, the parts, and the joining of sequences that are written with their elements, and the joining, the
      # size, and the digits of texts. `computed` has the terms that are computed.
      private def compute(subject, computed)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return subject
        end
        found = computed[subject]
        if found
          return found
        end
        arguments = subject.arguments.map { |argument| compute(argument, computed) }
        made = compute_applied(subject, arguments)
        computed[subject] = made
        made
      end

      # The application with the arguments, which are computed
      private def compute_applied(subject, arguments); arguments.freeze
        numbers = numbers_of(arguments)
        case subject.function
        when "ite".freeze
          condition = arguments.fetch(0)
          if ::Parfe::TypeChecker::SMT.true?(condition)
            return arguments.fetch(1)
          end
          if ::Parfe::TypeChecker::SMT.false?(condition)
            return arguments.fetch(2)
          end
        when "int.of".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Apply) && inner.function == "v.int".freeze
            return inner.arguments.fetch(0)
          end
        when "+".freeze, "*".freeze
          if numbers
            return ::Parfe::TypeChecker::SMT.number(subject.function == "+".freeze ? numbers.inject(0) { |total, value| total + value } : numbers.inject(1) { |product, value| product * value })
          end
        when "-".freeze
          if numbers && numbers.size > 0
            return ::Parfe::TypeChecker::SMT.number(numbers.size == 1 ? -numbers.fetch(0) : numbers.drop(1).inject(numbers.fetch(0)) { |difference, value| difference - value })
          end
        when "div".freeze, "mod".freeze
          # As Ruby divides, and as SMT-LIB does by a number that is positive
          if numbers && numbers.size == 2 && numbers.fetch(1) > 0
            left = numbers.fetch(0)
            right = numbers.fetch(1)
            return ::Parfe::TypeChecker::SMT.number(subject.function == "div".freeze ? left / right : left % right)
          end
        when "<".freeze, "<=".freeze, ">".freeze, ">=".freeze
          if numbers && numbers.size == 2
            left = numbers.fetch(0)
            right = numbers.fetch(1)
            held =
              case subject.function
              when "<".freeze then left < right
              when "<=".freeze then left <= right
              when ">".freeze then left > right
              else left >= right
              end
            return held ? ::Parfe::TypeChecker::SMT.truth : ::Parfe::TypeChecker::SMT.falsity
          end
        when "=".freeze
          if arguments.size == 2
            left = value_of(arguments.fetch(0))
            right = value_of(arguments.fetch(1))
            if left && right
              return left == right ? ::Parfe::TypeChecker::SMT.truth : ::Parfe::TypeChecker::SMT.falsity
            end
          end
        when "seq.of".freeze, "text.of".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Apply) && inner.function == (subject.function == "seq.of".freeze ? "v.seq".freeze : "v.text".freeze)
            return inner.arguments.fetch(0)
          end
        when "seq.len".freeze
          found = elements(arguments.fetch(0))
          if found
            return ::Parfe::TypeChecker::SMT.number(found.size)
          end
        when "seq.nth".freeze
          found = elements(arguments.fetch(0))
          index = arguments.fetch(1)
          if found && index.is_a?(::Parfe::TypeChecker::SMT::Number) && index.value >= 0 && index.value < found.size
            return found.fetch(index.value)
          end
        when "seq.extract".freeze
          found = elements(arguments.fetch(0))
          offset = arguments.fetch(1)
          count = arguments.fetch(2)
          if found && offset.is_a?(::Parfe::TypeChecker::SMT::Number) && count.is_a?(::Parfe::TypeChecker::SMT::Number)
            if offset.value < 0 || offset.value >= found.size || count.value <= 0
              return ::Parfe::TypeChecker::SMT.empty_sequence
            end
            return sequence(found.drop(offset.value).first(count.value))
          end
        when "seq.++".freeze
          found = elements(::Parfe::TypeChecker::SMT.apply("seq.++".freeze, arguments))
          if found
            return sequence(found)
          end
        when "str.++".freeze
          text = characters_of(arguments)
          if text
            return ::Parfe::TypeChecker::SMT.characters(text)
          end
        when "str.len".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Characters)
            return ::Parfe::TypeChecker::SMT.number(inner.value.size)
          end
        when "str.to_code".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Characters)
            return ::Parfe::TypeChecker::SMT.number(inner.value.size == 1 ? inner.value.ord : -1)
          end
        when "str.at".freeze
          inner = arguments.fetch(0)
          index = arguments.fetch(1)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Characters) && index.is_a?(::Parfe::TypeChecker::SMT::Number)
            return ::Parfe::TypeChecker::SMT.characters(part(inner.value, index.value, 1))
          end
        when "str.substr".freeze
          inner = arguments.fetch(0)
          offset = arguments.fetch(1)
          count = arguments.fetch(2)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Characters) && offset.is_a?(::Parfe::TypeChecker::SMT::Number) && count.is_a?(::Parfe::TypeChecker::SMT::Number)
            return ::Parfe::TypeChecker::SMT.characters(part(inner.value, offset.value, count.value))
          end
        when "str.from_int".freeze, "int.text".freeze
          inner = arguments.fetch(0)
          if inner.is_a?(::Parfe::TypeChecker::SMT::Number)
            return ::Parfe::TypeChecker::SMT.characters(subject.function == "int.text".freeze ? inner.value.to_s : digits(inner.value))
          end
        when "not".freeze
          return ::Parfe::TypeChecker::SMT.negation(arguments.fetch(0))
        when "and".freeze
          return ::Parfe::TypeChecker::SMT.conjunction(arguments)
        when "or".freeze
          return ::Parfe::TypeChecker::SMT.disjunction(arguments)
        end
        ::Parfe::TypeChecker::SMT.same_terms?(arguments, subject.arguments) ? subject : ::Parfe::TypeChecker::SMT.apply(subject.function, arguments)
      end

      # The calls of the functions in the term, each once, without those of the variables of a quantifier or a sum, each
      # after the calls in its arguments
      private def calls_of(subject)
        calls = ::Array.new()
        collect_calls(subject, calls, ::Hash.new())
        calls.dup
      end

      # `read` has the applications that are read
      private def collect_calls(subject, calls, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          subject.arguments.each { |argument| collect_calls(argument, calls, read) }
          if @functions.key?(subject.function) && !bound?(subject)
            calls << subject
          end
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          if low
            collect_calls(low, calls, read)
          end
          if high
            collect_calls(high, calls, read)
          end
          if set
            collect_calls(set, calls, read)
          end
          collect_calls(subject.body, calls, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_calls(subject.sequence, calls, read)
          collect_calls(subject.body, calls, read)
        end
      end

      # Whether the term has a variable of a quantifier, of a sum, or of the terms of the functions, whose names begin
      # with `?`
      private def bound?(subject)
        ::Parfe::TypeChecker::SMT.bound?(subject)
      end

      # The term with the calls of the functions made calls of the ones that `names` has for them, of the height and the
      # same arguments
      def self.lowered(subject, names, height)
        lowered_in(subject, names, height, ::Hash.new())
      end

      # `written` has the terms that are written so, by the terms
      private_class_method def self.lowered_in(subject, names, height, written)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          found = written[subject]
          if found
            return found
          end
          arguments = subject.arguments.map { |argument| lowered_in(argument, names, height, written) }
          name = names[subject.function]
          made = name ? ::Parfe::TypeChecker::SMT.apply(name, [height].freeze + arguments) : ::Parfe::TypeChecker::SMT.apply(subject.function, arguments)
          written[subject] = made
          made
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          subject.with(
            low: low ? lowered_in(low, names, height, written) : nil, high: high ? lowered_in(high, names, height, written) : nil,
            set: set ? lowered_in(set, names, height, written) : nil, body: lowered_in(subject.body, names, height, written)
          )
        when ::Parfe::TypeChecker::SMT::Sum
          subject.with(sequence: lowered_in(subject.sequence, names, height, written), body: lowered_in(subject.body, names, height, written))
        else
          subject
        end
      end

      # The term with the names of the functions for the placeholders
      def self.rename(subject, names)
        rename_in(subject, names, ::Hash.new())
      end

      # `written` has the terms that are written so, by the terms
      private_class_method def self.rename_in(subject, names, written)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          found = written[subject]
          if found
            return found
          end
          made = ::Parfe::TypeChecker::SMT.apply(names[subject.function] || subject.function, subject.arguments.map { |argument| rename_in(argument, names, written) })
          written[subject] = made
          made
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          subject.with(
            low: low ? rename_in(low, names, written) : nil, high: high ? rename_in(high, names, written) : nil, set: set ? rename_in(set, names, written) : nil,
            body: rename_in(subject.body, names, written)
          )
        when ::Parfe::TypeChecker::SMT::Sum
          subject.with(sequence: rename_in(subject.sequence, names, written), body: rename_in(subject.body, names, written))
        else
          subject
        end
      end
    end
  end
end
