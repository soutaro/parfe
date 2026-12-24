# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What the queries say of `s - t`, the sequence `s` without the members of the set `t`, as the keys of a `Hash` are
    # after `delete`. Z3 does not read it: it is of a sequence of any size.
    #
    # `(seq.minus s t)` stands for it, a function of the sequence and of the set, so two of them are equal where their
    # sequences and their sets are. A query says what it is of the sequences that it is written with, for each set that
    # it has: the sequence without elements of that one, `(seq.unit x)` or the one without elements of `(seq.unit x)`,
    # as `x` is a member of the set or not, and what it is of the parts, joined, of `(seq.++ s t)`. What is written so
    # has other sequences, so this is repeated, `ROUNDS` times. It says of each `s - t` too that it is not longer
    # than `s`.
    #
    # Each of the facts is true of all sequences and sets, so `:unsat` for what is written is `:unsat` for the
    # assertions, and `:sat` can be for what is not written.
    module Removals
      FUNCTION = "seq.minus".freeze

      ROUNDS = 2

      # The most facts that a query says
      LIMIT = 400

      # What `s - t` is of the sequences that the assertions are written with, for the sets that they remove
      def self.facts(assertions)
        removals = ::Hash.new
        sequences = ::Hash.new
        assertions.each { |assertion| collect(assertion, removals, sequences) }
        return ::Array.new if removals.empty?
        facts = ::Array.new
        sequences[::Parfe::TypeChecker::SMT.empty_sequence.to_s.freeze] = ::Parfe::TypeChecker::SMT.empty_sequence
        defined = ::Hash.new
        rounds = ::Parfe::TypeChecker::Removals::ROUNDS
        round = 0
        while round < rounds

          sets = removals.values.map { |removal| removal.arguments.fetch(1) }.uniq.freeze
          written = sequences.values.freeze
          sets.each do |set|
            written.each do |sequence|
              removal = ::Parfe::TypeChecker::SMT.apply(::Parfe::TypeChecker::Removals::FUNCTION, [sequence, set].freeze)
              key = removal.to_s.freeze
              next if defined.key?(key) || defined.size >= ::Parfe::TypeChecker::Removals::LIMIT
              defined[key] = true
              fact = ::Parfe::TypeChecker::SMT.equality(removal, definition(sequence, set))
              facts << fact
              collect(fact, removals, sequences)
            end
          end
          round += 1
        end
        removals.each_value do |removal|
          facts << ::Parfe::TypeChecker::SMT.apply(
            "<=".freeze,
            [::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [removal].freeze), ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [removal.arguments.fetch(0)].freeze)].freeze
          )
        end
        facts.dup
      end

      # What the sequence, which is written with its elements or its parts, is without the members of the set
      private_class_method def self.definition(sequence, set)
        return ::Parfe::TypeChecker::SMT.empty_sequence unless sequence.is_a?(::Parfe::TypeChecker::SMT::Apply)
        if sequence.function == "seq.unit".freeze
          return ::Parfe::TypeChecker::SMT.apply(
            "ite".freeze,
            [::Parfe::TypeChecker::SMT.apply("select".freeze, [set, sequence.arguments.fetch(0)].freeze), ::Parfe::TypeChecker::SMT.empty_sequence, sequence].freeze
          )
        end
        ::Parfe::TypeChecker::SMT.apply("seq.++".freeze, sequence.arguments.map { |part| ::Parfe::TypeChecker::SMT.apply(::Parfe::TypeChecker::Removals::FUNCTION, [part, set].freeze) })
      end

      # The removals in the term, and its sequences that are written with their elements or their parts, by their terms,
      # without those that have the variable of a quantifier or of a sum
      private_class_method def self.collect(
        subject,
        removals,
        sequences
      )


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          joined = subject.function == "seq.unit".freeze || (subject.function == "seq.++".freeze && subject.arguments.size > 1)
          if (joined || subject.function == ::Parfe::TypeChecker::Removals::FUNCTION) && !::Parfe::TypeChecker::SMT.bound?(subject)
            if joined
              sequences[subject.to_s.freeze] = subject
            else
              removals[subject.to_s.freeze] = subject
            end
          end
          subject.arguments.each { |argument| collect(argument, removals, sequences) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          collect(low, removals, sequences) if low
          collect(high, removals, sequences) if high
          collect(set, removals, sequences) if set
          collect(subject.body, removals, sequences)
        when ::Parfe::TypeChecker::SMT::Sum
          collect(subject.sequence, removals, sequences)
          collect(subject.body, removals, sequences)
        end
      end
    end
  end
end
