# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # Writes the assertions of a query without their sums. Z3 does not read them: a sum is of a sequence of any size.
    #
    # A function of the sequences stands for the term of the sums, `(sum.0 s)` for `Σ x ∈ s. t`: two sums with the
    # same term, in the same state, are of one function, so they are equal for equal sequences. What the function is
    # is written for the sequences that the query is written with: it is 0 of the sequence without elements, the term
    # of `x` of `(seq.unit x)`, and what it is of the parts, added up, of `(seq.++ s t)`. A term that is written so
    # can have other sums and other sequences, so this is repeated, `ROUNDS` times.
    #
    # So `:unsat` for what is written is `:unsat` for the assertions, and `:sat` can be for what is not written: what
    # a sum is of a sequence that is not written with its parts, as one that is only known by its elements.
    class Sums



      # What a term is without sums




      ROUNDS = 3

      # The most definitions of the functions of a query
      LIMIT = 1000

      # The name of the element in the term of a function, and the names of the elements of the sums in the term,
      # `?.1`, `?.2`, and so on, by how deep they are: the variables of `Verifier`, `?0`, `?1`, and so on, are by where
      # a sum is written, and the same term is written in several places
      VARIABLE = "?.0".freeze

      # The function of the sums of a term: `body` is the term, with `VARIABLE` for the element
      ::Parfe::TypeChecker::Sums::Summand = ::Data.define(:function, :body); class ::Parfe::TypeChecker::Sums::Summand; def initialize(function:, body:) = super(function: function.freeze, body: body)
      end

      def initialize
        # The functions, by their terms
        @summands = ::Hash.new()
        # The sequences that the functions are written for
        @sequences = ::Hash.new()
        # The functions and the sequences that are written
        @defined = ::Hash.new()
        @replaced = ::Hash.new()
        @origins = ::Array.new()
        @count = 0
      end

      # The elements `(seq.nth s i)` that were written for the ones of the sums, as pairs of the two terms:
      # the new one and the one it is written for
      attr_reader :origins

      # The names of the functions, which are of the sort `(Seq Value)` to the sort `Int`
      def functions
        @summands.values.map { |summand| summand.function }
      end

      # The assertions without sums, and what their functions are
      def expand(assertions)

        unless assertions.any? { |assertion| ::Parfe::TypeChecker::SMT.summed?(assertion) }
          return assertions.dup
        end
        # The block changes the sums, which the assertions are not
        written = assertions.dup.freeze.map { |assertion| replace(assertion) }
        pending = (written.dup.freeze).freeze
        round = 0
        rounds = ::Parfe::TypeChecker::Sums::ROUNDS
        while !pending.empty? && round < rounds

          terms = pending
          read = ::Hash.new()
          terms.each { |assertion| collect_sequences(assertion, read) }
          found = ::Array.new()
          summands = @summands.values
          summands.each do |summand|
            sequences = @sequences.keys
            sequences.each do |sequence|
              if @defined.key?([summand.function, sequence].freeze) || @count >= ::Parfe::TypeChecker::Sums::LIMIT
                next
              end
              @defined[[summand.function, sequence].freeze] = true
              @count += 1
              found << replace(definition(summand, sequence))
            end
          end
          written.concat(found)
          pending = found.dup.freeze
          round += 1
        end
        # The variable is read in the loop, so it is not new there
        written.dup
      end

      # The term without sums
      def replace(subject)


        case subject
        when ::Parfe::TypeChecker::SMT::Sum
          ::Parfe::TypeChecker::SMT.apply(function_of(subject), [replace(subject.sequence)].freeze)
        when ::Parfe::TypeChecker::SMT::Apply
          unless subject.summed
            return subject
          end
          known = @replaced[subject]
          if known
            return known
          end
          written = ::Parfe::TypeChecker::SMT.apply(subject.function, subject.arguments.map { |argument| replace(argument) })
          @replaced[subject] = written
          written
        else
          subject
        end
      end

      # The name of the function of the term of the sum
      private def function_of(sum)

        normalized = normalize(sum, 0)
        unless normalized.is_a?(::Parfe::TypeChecker::SMT::Sum)
          raise "a sum is normalized to a sum".freeze
        end
        body = normalized.body
        summand = @summands[body]
        unless summand
          summand = ::Parfe::TypeChecker::Sums::Summand.new(function: "sum.#{@summands.size}", body: body)
          @summands[body] = summand
          @sequences[::Parfe::TypeChecker::SMT.empty_sequence] = true
        end
        (summand.function).freeze
      end

      # The term with the variables of its sums named by how deep they are, from `depth`: the inner sums are named
      # first, so that the variable of a sum is not the name of one in its body
      private def normalize(subject, depth)

        case subject
        when ::Parfe::TypeChecker::SMT::Sum
          variable = ::Parfe::TypeChecker::SMT.named("?.#{depth}")
          body = ::Parfe::TypeChecker::SMT.substitute(normalize(subject.body, depth + 1), subject.variable.name, variable, ::Array.new())
          ::Parfe::TypeChecker::SMT::Sum.new(variable: variable, sequence: normalize(subject.sequence, depth), body: body)
        when ::Parfe::TypeChecker::SMT::Apply
          ::Parfe::TypeChecker::SMT.summed?(subject) ? ::Parfe::TypeChecker::SMT.apply(subject.function, subject.arguments.map { |argument| normalize(argument, depth) }) : subject
        else
          subject
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(summand, sequence)

        applied = ::Parfe::TypeChecker::SMT.apply(summand.function, [sequence].freeze)
        unless sequence.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return ::Parfe::TypeChecker::SMT.equality(applied, ::Parfe::TypeChecker::SMT.number(0))
        end
        if sequence.function == "seq.unit".freeze
          origins = ::Array.new()
          body = ::Parfe::TypeChecker::SMT.substitute(summand.body, ::Parfe::TypeChecker::Sums::VARIABLE, sequence.arguments.fetch(0), origins)
          @origins.concat(origins)
          return ::Parfe::TypeChecker::SMT.equality(applied, body)
        end
        ::Parfe::TypeChecker::SMT.equality(applied, ::Parfe::TypeChecker::SMT.apply("+".freeze, sequence.arguments.map { |part| ::Parfe::TypeChecker::SMT.apply(summand.function, [part].freeze) }))
      end

      # The sequences in the term that are written with their elements or their parts. `read` has the terms that are
      # read.
      private def collect_sequences(subject, read)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        if read.key?(subject)
          return
        end
        read[subject] = true
        if subject.function == "seq.unit".freeze || (subject.function == "seq.++".freeze && subject.arguments.size > 1)
          @sequences[subject] = true
        end
        subject.arguments.each { |argument| collect_sequences(argument, read) }
      end
    end
  end
end
