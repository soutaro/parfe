# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What the queries say of the comprehensions, `[t | x ∈ s]`. Z3 does not read one: it is of a sequence of any size.
    #
    # A function of the sequences stands for the term of the comprehensions, `(map.0 s)` for `[t | x ∈ s]`: two
    # comprehensions with the same term, in the same state, are of one function, so they are equal for equal
    # sequences. A query says what the function is of each sequence that it applies it to: a sequence of the same
    # size, whose element at every index is the term of the element of the sequence there. That is a quantifier, which
    # `Quantifiers` writes for the indexes of the query.
    #
    # It says what the function is of the sequences that it is written with too, as `Sums` does: the sequence without
    # elements of that one, the term of `x` of `(seq.unit x)`, and what it is of the parts, joined, of `(seq.++ s t)`.
    # So what a comprehension is of `s + [x]` is known without the elements, which Z3 is slow to read of a sequence
    # that is written with its parts.
    #
    # Two sequences are equal where their sizes are equal and their elements are, at every index. Z3 knows it of its
    # sequences, and what it reads has the elements of a comprehension at the indexes of the query only: so a query
    # says it of each equality with a comprehension, with a quantifier too. Where the two are not equal, a new name is
    # an index where they differ, and the elements of the comprehensions are written for it.
    #
    # So `:unsat` for what is written is `:unsat` for the assertions, and `:sat` can be for what is not written.
    class Maps



      # The name of the element in the term of a function
      VARIABLE = "?.x".freeze

      # The name of the index in what is said of a function
      INDEX = "?.i".freeze

      # The most applications of the functions that a query says something of
      LIMIT = 200

      # The times that what the functions are of the sequences is written for the sequences that it has
      ROUNDS = 3

      # The function of the comprehensions of a term: `body` is the term, with `VARIABLE` for the element, `elements`
      # is the type of the elements of its sequences, `type` the type of the term, and `origins` the elements
      # `(seq.nth s i)` of the term, as `SMT.substitute` gives them
      ::Parfe::TypeChecker::Maps::Function = ::Data.define(:name, :body, :elements, :type, :origins); class ::Parfe::TypeChecker::Maps::Function; def initialize(name:, body:, elements:, type:, origins:) = super(name: name.freeze, body: body, elements: elements, type: type, origins: origins.freeze)






      end

      # What is said of the functions: the assertions, the types of the elements `(seq.nth s i)` in them, as pairs of
      # the term in SMT-LIB and the type, and the elements that were written for the ones of the terms, as pairs of
      # the two terms in SMT-LIB, the new one and the one it is written for
      ::Parfe::TypeChecker::Maps::Described = ::Data.define(:facts, :elements, :origins); class ::Parfe::TypeChecker::Maps::Described; def initialize(facts:, elements:, origins:) = super(facts: facts.freeze, elements: elements.freeze, origins: origins.freeze)




      end

      def initialize
        # The functions, by their terms
        @functions = ::Hash.new()
        # The functions, by their names
        @named = ::Hash.new()
      end

      # The name of the function of the term `body` of the element `variable`, which is a name. The comprehensions of a
      # term are of one function where their sequences are of different types too, as `[r[0] | r ∈ s]`, whose elements
      # are of one of them.
      def function(variable, body, elements, ty)

        written = ::Parfe::TypeChecker::SMT.substituted(body, variable.name, ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::VARIABLE))
        term = written.term
        key = term.to_s.freeze
        known = @functions[key]
        if known
          widened = known.with(elements: ::Parfe::TypeChecker::Types.union([known.elements, elements].freeze), type: ::Parfe::TypeChecker::Types.union([known.type, ty].freeze))
          @functions[key] = widened
          @named[known.name] = widened
          return (known.name).freeze
        end
        found = ::Parfe::TypeChecker::Maps::Function.new(name: "map.#{@functions.size}", body: term, elements: elements, type: ty, origins: written.origins)
        @functions[key] = found
        @named[found.name] = found
        (found.name).freeze
      end

      # Whether the name is of a function of the comprehensions, which is of the sort `(Seq Value)` to itself
      def function?(name)
        @named.key?(name)
      end

      # The function of the comprehensions of the name, or nil
      def named(name)
        @named[name]
      end

      # What the functions are of the sequences that the assertions apply them to, and of those that this applies them
      # to, as the term of one comprehension can have another, and what the functions of the assertions are of the
      # sequences that the assertions are written with
      def describe(assertions)
        applications = ::Hash.new()
        sequences = ::Hash.new()
        sequences[::Parfe::TypeChecker::SMT.empty_sequence.to_s.freeze] = ::Parfe::TypeChecker::SMT.empty_sequence
        assertions.each do |assertion|
          collect(assertion, applications)
          collect_sequences(assertion, sequences)
        end
        pending = applications.values
        described = ::Hash.new()
        used = ::Hash.new()
        facts = ::Array.new()
        elements = ::Array.new()
        origins = ::Array.new()
        limit = ::Parfe::TypeChecker::Maps::LIMIT
        count = 0
        until pending.empty? || count >= limit

          application = pending.shift
          if application.nil?
            next
          end
          function = @named[application.function]
          sequence = application.arguments[0]
          key = application.to_s.freeze
          if described.key?(key) || function.nil? || sequence.nil?
            next
          end
          described[key] = true
          count += 1
          unless used.key?(function.name)
            used[function.name] = function
            origins.concat(function.origins)
          end
          index = ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::INDEX)
          size = ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)
          element = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [sequence, index].freeze)
          mapped = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [application, index].freeze)
          body = ::Parfe::TypeChecker::SMT.substitute(function.body, ::Parfe::TypeChecker::Maps::VARIABLE, element, origins)
          facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [application].freeze), size)
          facts << ::Parfe::TypeChecker::SMT::Quantifier.new(kind: :forall, variable: index, low: ::Parfe::TypeChecker::SMT.number(0), high: size, body: ::Parfe::TypeChecker::SMT.equality(mapped, body))
          elements << [element.to_s.freeze, function.elements].freeze
          elements << [mapped.to_s.freeze, function.type].freeze
          inner = ::Hash.new()
          collect(body, inner)
          applications.merge!(inner)
          pending.concat(inner.values)
        end
        # What the functions are of the sequences that the assertions are written with, and then of the ones that this
        # writes so for a function, for the functions that are applied to what that one is of, as `g` of `(g (f s))`
        consumed = ::Hash.new()
        described.each_key { |key| consume(applications[key], consumed) }
        defined = ::Hash.new()
        rounds = ::Parfe::TypeChecker::Maps::ROUNDS
        round = 0
        first = ::Array.new()
        sequences.each_value { |sequence| first << [sequence, nil].freeze }
        written = (first.freeze).freeze
        until written.empty? || round >= rounds

          added = ::Array.new()
          written.each do |sequence, producer|
            used.each_value do |function|
              key = "#{function.name} #{sequence}".freeze
              unless producer.nil? || consumed.key?([function.name, producer].freeze)
                next
              end
              if defined.key?(key) || defined.size >= limit
                next
              end
              defined[key] = true
              mapped = definition(function, sequence, origins)
              facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(function.name, [sequence].freeze), mapped)
              found = ::Hash.new()
              collect(mapped, found)
              found.each_value { |application| consume(application, consumed) }
              parts = ::Hash.new()
              collect_sequences(mapped, parts)
              parts.each do |part_key, part|
                unless sequences.key?(part_key)
                  sequences[part_key] = part
                  added << [part, function.name].freeze
                end
              end
            end
          end
          written = added.dup.freeze
          round += 1
        end
        ::Parfe::TypeChecker::Maps::Described.new(facts: facts.dup, elements: elements, origins: origins.dup)
      end

      # The equalities of the assertions with a comprehension, as pairs of the two values, which are sequences where
      # they are equal. Two frozen arrays are compared by their elements, one of which is a comprehension, but an array
      # that a field has, which the assertions say the elements of only, is not where it is `shallow`.
      def equalities(assertions, shallow)
        found = ::Hash.new()
        contents = ::Hash.new()
        assertions.each do |assertion|
          collect_equalities(assertion, found)
          collect_contents(assertion, contents)
        end
        values = contents.values.freeze
        values.each_with_index do |left, index|
          values.drop(index + 1).each do |right|
            if (comprehension?(left) || comprehension?(right)) && !(shallow && (field_elements?(left) || field_elements?(right)))
              found["#{left} #{right}".freeze] = [left, right].freeze
            end
          end
        end
        pair_parts(assertions, found)
        found.values
      end

      # The parts of the sequences that are written as others joined, in the same place of as many: two such sequences
      # are equal where those are, which Z3 finds sooner than that they have the same elements, as `s + [x]` is
      # `[line(e) | e ∈ entries] + [x]` where `s` is the lines
      private def pair_parts(assertions, found)

        joined = ::Hash.new()
        assertions.each { |assertion| collect_joined(assertion, joined) }
        written = joined.values.freeze
        written.each do |described|
          if described.arguments.any? { |part| part.is_a?(::Parfe::TypeChecker::SMT::Apply) && @named.key?(part.function) }
            written.each do |other|
              if other.arguments.size == described.arguments.size
                described.arguments.each_with_index do |part, index|
                  opposite = other.arguments.fetch(index)
                  if part.is_a?(::Parfe::TypeChecker::SMT::Apply) && @named.key?(part.function) && opposite.is_a?(::Parfe::TypeChecker::SMT::Apply) && opposite.function == "seq.of".freeze
                    found["#{part} #{opposite}".freeze] = [opposite.arguments.fetch(0), ::Parfe::TypeChecker::SMT.sequence(part)].freeze
                  end
                end
              end
            end
          end
        end
      end

      # The sequences that are written as others joined in the term
      private def collect_joined(subject, found)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if subject.function == "seq.++".freeze && !variable?(subject)
            found[subject.to_s.freeze] = subject
          end
          subject.arguments.each { |argument| collect_joined(argument, found) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_joined(subject.body, found)
        end
      end

      # The quantifier that says that the two sequences, of the sort `(Seq Value)`, have the same elements
      def self.same_elements(first, second)
        index = ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::INDEX)
        same = ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [first, index].freeze), ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [second, index].freeze))
        ::Parfe::TypeChecker::SMT::Quantifier.new(kind: :forall, variable: index, low: ::Parfe::TypeChecker::SMT.number(0), high: ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [first].freeze), body: same)
      end

      # The applications of the functions in the term, by their terms, without those that have the variable of a
      # quantifier or of a sum, which a query does not say anything of
      private def collect(subject, found)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if @named.key?(subject.function) && !variable?(subject)
            found[subject.to_s.freeze] = subject
          end
          subject.arguments.each { |argument| collect(argument, found) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          if low
            collect(low, found)
          end
          if high
            collect(high, found)
          end
          if set
            collect(set, found)
          end
          collect(subject.body, found)
        when ::Parfe::TypeChecker::SMT::Sum
          collect(subject.sequence, found)
          collect(subject.body, found)
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(function, sequence, origins)

        unless sequence.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return ::Parfe::TypeChecker::SMT.empty_sequence
        end
        if sequence.function == "seq.unit".freeze
          return ::Parfe::TypeChecker::SMT.apply("seq.unit".freeze, [::Parfe::TypeChecker::SMT.substitute(function.body, ::Parfe::TypeChecker::Maps::VARIABLE, sequence.arguments.fetch(0), origins)].freeze)
        end
        ::Parfe::TypeChecker::SMT.apply("seq.++".freeze, sequence.arguments.map { |part| ::Parfe::TypeChecker::SMT.apply(function.name, [part].freeze) })
      end

      # Takes the function of the application as one that is applied to what another function is of, when it is: the
      # pairs are of the function and the one that it is applied to what it is of
      private def consume(application, consumed)

        sequence = application ? application.arguments[0] : nil
        if application && sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && @named.key?(sequence.function)
          consumed[[application.function, sequence.function].freeze] = true
        end
      end

      # The sequences in the term that are written with their elements or their parts, by their terms, without those
      # that have the variable of a quantifier or of a sum
      private def collect_sequences(subject, found)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if (subject.function == "seq.unit".freeze || (subject.function == "seq.++".freeze && subject.arguments.size > 1)) && !variable?(subject)
            found[subject.to_s.freeze] = subject
          end
          subject.arguments.each { |argument| collect_sequences(argument, found) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          if low
            collect_sequences(low, found)
          end
          if high
            collect_sequences(high, found)
          end
          if set
            collect_sequences(set, found)
          end
          collect_sequences(subject.body, found)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_sequences(subject.sequence, found)
          collect_sequences(subject.body, found)
        end
      end

      private def collect_equalities(subject, found)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          arguments = subject.arguments
          left = arguments[0]
          right = arguments[1]
          if subject.function == "=".freeze && arguments.size == 2 && left && right && (comprehension?(left) || comprehension?(right)) && !variable?(subject) && !own_elements?(left, right)
            found[subject.to_s.freeze] = [left, right].freeze
          end
          arguments.each { |argument| collect_equalities(argument, found) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_equalities(subject.body, found)
        end
      end

      # Whether the value is the elements of an array that a function reads, as a field of a `data`
      private def field_elements?(subject)
        state = subject.arguments[0]
        subject.function == "Array#elements".freeze && state.is_a?(::Parfe::TypeChecker::SMT::Apply) && state.arguments[0].is_a?(::Parfe::TypeChecker::SMT::Apply)
      end

      # Whether the equality is what a query says of the elements of `(frozen.Array s)`, which are `s`
      private def own_elements?(left, right)
        state = left.is_a?(::Parfe::TypeChecker::SMT::Apply) ? left.arguments[0] : nil
        array = state.is_a?(::Parfe::TypeChecker::SMT::Apply) ? state.arguments[0] : nil
        array.is_a?(::Parfe::TypeChecker::SMT::Apply) && array.function == "frozen.Array".freeze && array.arguments[0] == right
      end

      # The elements of the values `(frozen.Array s)` in the term
      private def collect_contents(subject, found)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          elements = subject.arguments[0]
          if subject.function == "frozen.Array".freeze && elements.is_a?(::Parfe::TypeChecker::SMT::Apply) && !variable?(subject)
            found[elements.to_s.freeze] = elements
          end
          subject.arguments.each { |argument| collect_contents(argument, found) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_contents(subject.body, found)
        end
      end

      # Whether the value is a sequence that is written with a comprehension, as `(v.seq (seq.++ (map.0 s) t))`
      private def comprehension?(subject)
        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && subject.function == "v.seq".freeze
          return false
        end
        ::Parfe::TypeChecker::SMT.function_list(subject).any? { |name| @named.key?(name) }
      end

      # Whether the term has the variable of a quantifier or of a sum, which `Verifier` names `?0`, `?1`, and so on
      private def variable?(subject)
        ::Parfe::TypeChecker::SMT.bound?(subject)
      end
    end
  end
end
