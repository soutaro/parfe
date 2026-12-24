# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What the elements of a sequence that is written as others joined are: `(seq.nth (seq.++ s t) i)` is `(seq.nth s i)`
    # of an index within `s`, and `(seq.nth t (- i (seq.len s)))` of one after it.
    #
    # Z3 knows it, but it takes seconds to find it among the facts of a loop that adds an element in each round, whose
    # invariant is of every element: the ones before the added one are elements of the sequence that it had. So it is
    # written of the elements of a query, and of those that this writes, `ROUNDS` times.
    #
    # Each of the facts is true of all sequences, so they change no answer.
    class Joins
      # The sequences joined that a value is equal to in the assertions, `(= v (v.seq (seq.++ s t)))`, by the value

      # The elements of the assertions, and those that are written, by their texts




      ROUNDS = 2

      # The most elements that the facts are written of
      LIMIT = 1000

      def initialize
        @joined = ::Hash.new()
        @elements = ::Hash.new()
        @visited = ::Hash.new()
        @origins = ::Array.new()
      end

      # The elements `(seq.nth s i)` that were written for others, as pairs of the two terms in SMT-LIB: the new one and
      # the one it is written for
      attr_reader :origins

      # What the elements of the assertions are, of the sequences that are written as others joined
      def facts(assertions)

        assertions.dup.freeze.each { |assertion| collect(assertion) }
        facts = ::Array.new()
        pending = (@elements.values.freeze).freeze
        round = 0
        rounds = ::Parfe::TypeChecker::Joins::ROUNDS
        while !pending.empty? && round < rounds

          found = pending.flat_map { |element| parts(element) }.freeze
          facts.concat(found.map { |part| part.fact })
          added = ::Array.new()
          found.each do |part|
            written = part.element
            if written && @elements.size < ::Parfe::TypeChecker::Joins::LIMIT
              key = written.to_s.freeze
              unless @elements.key?(key)
                @elements[key] = written
                added << written
              end
              @origins << [key, part.origin].freeze
            end
          end
          pending = added.dup.freeze
          round += 1
        end
        facts
      end

      # What an element is of one of the sequences joined, with the element of it, which is nil of a sequence that is
      # written with the value of its element, and the text of the element that the fact is of
      ::Parfe::TypeChecker::Joins::Part = ::Data.define(:fact, :element, :origin); class ::Parfe::TypeChecker::Joins::Part; def initialize(fact:, element: nil, origin:) = super(fact: fact, element: element, origin: origin.freeze)
      end

      private def parts(element)
        sequence = element.arguments.fetch(0)
        index = element.arguments.fetch(1)
        parts = ::Array.new()
        if sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && sequence.function == "seq.++".freeze
          parts.concat(parts_of(element, index, sequence, ::Parfe::TypeChecker::SMT.truth))
        elsif sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && sequence.function == "seq.of".freeze
          value = sequence.arguments.fetch(0)
          joined = @joined[value]
          if joined
            joined.each { |written| parts.concat(parts_of(element, index, written, ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.sequence(written)))) }
          end
        end
        parts
      end

      # What the element at the index is of the sequences `written` joined, where the condition holds
      private def parts_of(element, index, written, condition)
        parts = ::Array.new()
        sizes = ::Array.new()
        origin = element.to_s.freeze
        written.arguments.each do |sequence|
          place = sizes.empty? ? index : ::Parfe::TypeChecker::SMT.apply("-".freeze, [index].freeze + sizes)
          if sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && sequence.function == "seq.unit".freeze
            fact = ::Parfe::TypeChecker::SMT.implication(::Parfe::TypeChecker::SMT.conjunction([condition, ::Parfe::TypeChecker::SMT.equality(place, ::Parfe::TypeChecker::SMT.number(0))].freeze), ::Parfe::TypeChecker::SMT.equality(element, sequence.arguments.fetch(0)))
            parts << ::Parfe::TypeChecker::Joins::Part.new(fact: fact, element: nil, origin: origin)
            sizes << ::Parfe::TypeChecker::SMT.number(1)
          else
            size = ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)
            part = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [sequence, place].freeze)
            within = ::Parfe::TypeChecker::SMT.conjunction([condition, ::Parfe::TypeChecker::SMT.apply("<=".freeze, [::Parfe::TypeChecker::SMT.number(0), place].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [place, size].freeze)].freeze)
            parts << ::Parfe::TypeChecker::Joins::Part.new(fact: ::Parfe::TypeChecker::SMT.implication(within, ::Parfe::TypeChecker::SMT.equality(element, part)), element: part, origin: origin)
            sizes << size
          end
        end
        parts
      end

      private def collect(subject)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        if @visited[subject]
          return
        end
        @visited[subject] = true
        if subject.function == "seq.nth".freeze && @elements.size < ::Parfe::TypeChecker::Joins::LIMIT
          @elements[subject.to_s.freeze] = subject
        elsif subject.function == "=".freeze
          keep_joined(subject.arguments[0], subject.arguments[1])
          keep_joined(subject.arguments[1], subject.arguments[0])
        end
        subject.arguments.each { |argument| collect(argument) }
      end

      # Keeps the sequences joined that the value is equal to
      private def keep_joined(value, sequence)

        unless value && sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && sequence.function == "v.seq".freeze
          return
        end
        written = sequence.arguments.fetch(0)
        if written.is_a?(::Parfe::TypeChecker::SMT::Apply) && written.function == "seq.++".freeze
          known = @joined[value]
          if known
            known << written
          else
            found = ::Array.new()
            found << written
            @joined[value] = found
          end
        end
      end
    end
  end
end
