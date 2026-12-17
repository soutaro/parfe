# shareable_constant_value: literal

module Roupe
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






      ROUNDS = 3

      # The most definitions of the functions of a query
      LIMIT = 1000

      # The name of the element in the term of a function, and the names of the elements of the sums in the term,
      # `?.1`, `?.2`, and so on, by how deep they are: the variables of `Verifier`, `?0`, `?1`, and so on, are by where
      # a sum is written, and the same term is written in several places
      VARIABLE = "?.0".freeze

      # The function of the sums of a term: `body` is the term, with `VARIABLE` for the element
      ::Roupe::TypeChecker::Sums::Summand = ::Data.define(:function, :body); class ::Roupe::TypeChecker::Sums::Summand; def initialize(**fields); super(**fields, function: fields.fetch(:function).freeze); end
      end

      def initialize
        # The functions, by their terms
        @summands = ::Hash.new()
        # The sequences that the functions are written for, by their terms
        @sequences = ::Hash.new()
        # The functions and the sequences that are written
        @defined = ::Hash.new()
        @origins = [].freeze
        @count = 0
      end

      # The elements `(seq.nth s i)` that were written for the ones of the sums, as pairs of the two terms in SMT-LIB:
      # the new one and the one it is written for
      attr_reader :origins

      # The names of the functions, which are of the sort `(Seq Value)` to the sort `Int`
      def functions
        @summands.values.map { |summand| summand.function }
      end

      # The assertions without sums, and what their functions are
      def expand(assertions)
        unless assertions.any? { |assertion| ::Roupe::TypeChecker::SMT.summed?(assertion) }
          return assertions
        end
        written = assertions.map { |assertion| replace(assertion) }
        pending = written
        round = 0
        until pending.empty? || round >= ::Roupe::TypeChecker::Sums::ROUNDS
          pending.each { |assertion| collect_sequences(assertion) }
          pending = ::Array.new()
          @summands.values.each do |summand|
            @sequences.to_a.each do |key, sequence|
              defined = "#{summand.function} #{key}"
              if @defined.key?(defined) || @count >= ::Roupe::TypeChecker::Sums::LIMIT
                next
              end
              @defined[defined] = true
              @count += 1
              pending << replace(definition(summand, sequence))
            end
          end
          written += pending
          round += 1
        end
        written
      end

      # The term without sums
      def replace(subject)
        case subject
        when ::Roupe::TypeChecker::SMT::Sum
          ::Roupe::TypeChecker::SMT.apply(function_of(subject), [replace(subject.sequence)].freeze)
        when ::Roupe::TypeChecker::SMT::Apply
          ::Roupe::TypeChecker::SMT.summed?(subject) ? ::Roupe::TypeChecker::SMT.apply(subject.function, subject.arguments.map { |argument| replace(argument) }) : subject
        else
          subject
        end
      end

      # The name of the function of the term of the sum
      private def function_of(sum)
        body = normalize(sum, 0).body
        key = body.to_s
        summand = @summands[key]
        unless summand
          summand = ::Roupe::TypeChecker::Sums::Summand.new(function: "sum.#{@summands.size}", body: body)
          @summands[key] = summand
          @sequences[::Roupe::TypeChecker::SMT.empty_sequence.to_s] = ::Roupe::TypeChecker::SMT.empty_sequence
        end
        summand.function
      end

      # The term with the variables of its sums named by how deep they are, from `depth`
      private def normalize(subject, depth)
        case subject
        when ::Roupe::TypeChecker::SMT::Sum
          variable = ::Roupe::TypeChecker::SMT.name("?.#{depth}")
          body = ::Roupe::TypeChecker::SMT.substitute(subject.body, subject.variable.name, variable, [].freeze)
          ::Roupe::TypeChecker::SMT::Sum.new(variable: variable, sequence: normalize(subject.sequence, depth), body: normalize(body, depth + 1))
        when ::Roupe::TypeChecker::SMT::Apply
          ::Roupe::TypeChecker::SMT.summed?(subject) ? ::Roupe::TypeChecker::SMT.apply(subject.function, subject.arguments.map { |argument| normalize(argument, depth) }) : subject
        else
          subject
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(summand, sequence)
        applied = ::Roupe::TypeChecker::SMT.apply(summand.function, [sequence].freeze)
        unless sequence.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return ::Roupe::TypeChecker::SMT.equality(applied, ::Roupe::TypeChecker::SMT.number(0))
        end
        if sequence.function == "seq.unit".freeze
          return ::Roupe::TypeChecker::SMT.equality(applied, ::Roupe::TypeChecker::SMT.substitute(summand.body, ::Roupe::TypeChecker::Sums::VARIABLE, sequence.arguments.fetch(0), @origins))
        end
        ::Roupe::TypeChecker::SMT.equality(applied, ::Roupe::TypeChecker::SMT.apply("+".freeze, sequence.arguments.map { |part| ::Roupe::TypeChecker::SMT.apply(summand.function, [part].freeze) }))
      end

      # The sequences in the term that are written with their elements or their parts
      private def collect_sequences(subject)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return
        end
        if subject.function == "seq.unit".freeze || (subject.function == "seq.++".freeze && subject.arguments.size > 1)
          @sequences[subject.to_s] = subject
        end
        subject.arguments.each { |argument| collect_sequences(argument) }
      end
    end
  end
end
