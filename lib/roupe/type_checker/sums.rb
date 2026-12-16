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
      VARIABLE = "?.0"

      # The function of the sums of a term: `body` is the term, with `VARIABLE` for the element
      Summand = Data.define(:function, :body)

      def initialize
        # The functions, by their terms
        @summands = {}
        # The sequences that the functions are written for, by their terms
        @sequences = {}
        # The functions and the sequences that are written
        @defined = {}
        @origins = []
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
        unless assertions.any? { |assertion| SMT.summed?(assertion) }
          return assertions
        end
        written = assertions.map { |assertion| replace(assertion) }
        pending = written
        round = 0
        until pending.empty? || round >= ROUNDS
          pending.each { |assertion| collect_sequences(assertion) }
          pending = []
          @summands.values.each do |summand|
            @sequences.to_a.each do |key, sequence|
              defined = "#{summand.function} #{key}"
              if @defined.key?(defined) || @count >= LIMIT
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
        when SMT::Sum
          SMT.apply(function_of(subject), [replace(subject.sequence)])
        when SMT::Apply
          SMT.summed?(subject) ? SMT.apply(subject.function, subject.arguments.map { |argument| replace(argument) }) : subject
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
          summand = Summand.new(function: "sum.#{@summands.size}", body: body)
          @summands[key] = summand
          @sequences[SMT.empty_sequence.to_s] = SMT.empty_sequence
        end
        summand.function
      end

      # The term with the variables of its sums named by how deep they are, from `depth`
      private def normalize(subject, depth)
        case subject
        when SMT::Sum
          variable = SMT.name("?.#{depth}")
          body = SMT.substitute(subject.body, subject.variable.name, variable, [])
          SMT::Sum.new(variable: variable, sequence: normalize(subject.sequence, depth), body: normalize(body, depth + 1))
        when SMT::Apply
          SMT.summed?(subject) ? SMT.apply(subject.function, subject.arguments.map { |argument| normalize(argument, depth) }) : subject
        else
          subject
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(summand, sequence)
        applied = SMT.apply(summand.function, [sequence])
        unless sequence.is_a?(SMT::Apply)
          return SMT.equality(applied, SMT.number(0))
        end
        if sequence.function == "seq.unit"
          return SMT.equality(applied, SMT.substitute(summand.body, VARIABLE, sequence.arguments.fetch(0), @origins))
        end
        SMT.equality(applied, SMT.apply("+", sequence.arguments.map { |part| SMT.apply(summand.function, [part]) }))
      end

      # The sequences in the term that are written with their elements or their parts
      private def collect_sequences(subject)
        unless subject.is_a?(SMT::Apply)
          return
        end
        if subject.function == "seq.unit" || (subject.function == "seq.++" && subject.arguments.size > 1)
          @sequences[subject.to_s] = subject
        end
        subject.arguments.each { |argument| collect_sequences(argument) }
      end
    end
  end
end
