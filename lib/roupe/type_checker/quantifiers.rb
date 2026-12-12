module Roupe
  module TypeChecker
    # Writes the assertions of a query without their quantifiers. Z3 does not read them: the facts that a query adds
    # are of the terms in it, and what Z3 answers for a quantifier over a sequence is not to rely on.
    #
    # A name stands for each quantifier, as the formula `(= q v.true)`, with what the query reads of it: that it is
    # true, that it is false, or both. Where it says that some number is one, `∃` that is true and `∀` that is false,
    # a new name is that number. Where it says that every number is one, `∀` that is true and `∃` that is false, it is
    # written for the indexes in the query: of the elements that the assertions read, `(seq.nth s i)`, of the elements
    # that a sequence is written with, as `(seq.len s)` of `x` in `(seq.++ s (seq.unit x))`, and the new names. What
    # is written so has other indexes, so this is repeated, `ROUNDS` times.
    #
    # So `:unsat` for what is written is `:unsat` for the assertions, and `:sat` can be for what is not written.
    class Quantifiers
      ROUNDS = 3

      # The most instances of the quantifiers of a query
      LIMIT = 1000

      # A quantifier that is written for the indexes: `atom` is the formula that stands for it, and `holds` whether it
      # is written where the atom is true, or where it is false
      Universal = Data.define(:atom, :quantifier, :holds)

      def initialize(values)
        @values = values
        # The names that stand for the quantifiers
        @atoms = {}
        # Whether each quantifier is written where it holds, and where it does not
        @sides = {}
        @universals = []
        # The indexes that each of them is written for
        @used = {}
        # The assertions that are not read yet
        @pending = []
        # The new names of the numbers, by their terms
        @indexes = {}
        @origins = []
        @count = 0
      end

      # The elements `(seq.nth s i)` that were written for the ones of the quantifiers, as pairs of the two terms in
      # SMT-LIB: the new one and the one it is written for
      attr_reader :origins

      # The assertions without quantifiers
      def expand(assertions)
        unless assertions.any? { |assertion| SMT.quantified?(assertion) }
          return assertions
        end
        written = []
        @pending = assertions.dup
        round = 0
        continue = true
        while continue
          until @pending.empty?
            written << replace(@pending.fetch(0), 1)
            @pending = @pending.drop(1)
          end
          if round < ROUNDS
            indexes = @indexes.dup
            written.each { |assertion| collect_indexes(assertion, indexes) }
            # The quantifiers have indexes too, which are not of their variables, and the first and the last of their
            # ranges are indexes: a range that is not empty has them
            @universals.each do |universal|
              quantifier = universal.quantifier
              low = quantifier.low
              high = quantifier.high
              last = high.is_a?(SMT::Number) ? SMT.number(high.value - 1) : SMT.apply("-", [high, SMT.number(1)])
              indexes[low.to_s] = low
              indexes[last.to_s] = last
              collect_indexes(low, indexes)
              collect_indexes(high, indexes)
              collect_indexes(quantifier.body, indexes)
            end
            known = indexes.reject { |_key, index| variable?(index) }
            @universals.each { |universal| instantiate(universal, known) }
          end
          round += 1
          continue = !@pending.empty?
        end
        written
      end

      # The term without quantifiers. `side` is 1 where the term is asserted, -1 where what it negates is, and 0 where
      # both are, as under `=`.
      private def replace(subject, side)
        case subject
        when SMT::Quantifier
          atom_of(subject, side)
        when SMT::Apply
          unless SMT.quantified?(subject)
            return subject
          end
          arguments = subject.arguments
          case subject.function
          when "and", "or"
            SMT.apply(subject.function, arguments.map { |argument| replace(argument, side) })
          when "not"
            SMT.apply("not", arguments.map { |argument| replace(argument, -side) })
          when "ite"
            replaced = []
            arguments.each_with_index { |argument, index| replaced << replace(argument, index == 0 ? 0 : side) }
            SMT.apply("ite", replaced)
          else
            SMT.apply(subject.function, arguments.map { |argument| replace(argument, 0) })
          end
        else
          subject
        end
      end

      # The formula that stands for the quantifier, which is written for the side that reads it
      private def atom_of(quantifier, side)
        name = @atoms[quantifier]
        unless name
          name = @values.fresh("quantifier", Types::Bool.new)
          @atoms[quantifier] = name
        end
        atom = SMT.equality(SMT.name(name), SMT.name("v.true"))
        sides = @sides[quantifier] || []
        needed = side == 0 ? [true, false] : [side > 0]
        needed.each do |holds|
          unless sides.include?(holds)
            sides += [holds]
            write(atom, quantifier, holds)
          end
        end
        @sides[quantifier] = sides
        atom
      end

      # What the quantifier says where it holds, or where it does not: for every index, which is written later, or for
      # a new one
      private def write(atom, quantifier, holds)
        if (quantifier.kind == :forall) == holds
          @universals << Universal.new(atom: atom, quantifier: quantifier, holds: holds)
          return
        end
        integer = Types::ClassInstance.new(name: [:Integer], arguments: [])
        index = SMT.apply("int.of", [SMT.name(@values.fresh("index", integer))])
        @indexes[index.to_s] = index
        within, matter = instance(quantifier, holds, index)
        guard = holds ? SMT.negation(atom) : atom
        @pending << SMT.disjunction([guard, SMT.conjunction([within, matter])])
      end

      # Writes the quantifier for the indexes that it is not written for yet
      private def instantiate(universal, indexes)
        used = @used[universal] || {}
        guard = universal.holds ? SMT.negation(universal.atom) : universal.atom
        indexes.each do |key, index|
          if used.key?(key) || @count >= LIMIT
            next
          end
          used[key] = true
          @count += 1
          within, matter = instance(universal.quantifier, universal.holds, index)
          @pending << SMT.disjunction([guard, SMT.negation(within), matter])
        end
        @used[universal] = used
      end

      # That the index is in the range, and the body for it, or what negates the body where the quantifier does not
      # hold
      private def instance(quantifier, holds, index)
        within = SMT.conjunction([SMT.apply("<=", [quantifier.low, index]), SMT.apply("<", [index, quantifier.high])])
        body = substitute(quantifier.body, quantifier.variable.name, index)
        [within, holds ? body : SMT.negation(body)]
      end

      # The term with the index for the variable
      private def substitute(subject, variable, index)
        case subject
        when SMT::Name
          subject.name == variable ? index : subject
        when SMT::Apply
          replaced = SMT.apply(subject.function, subject.arguments.map { |argument| substitute(argument, variable, index) })
          if subject.function == "seq.nth" && replaced != subject
            @origins << [replaced.to_s, subject.to_s]
          end
          replaced
        when SMT::Quantifier
          # The variable of a quantifier is its own in its body
          subject.with(
            low: substitute(subject.low, variable, index), high: substitute(subject.high, variable, index),
            body: subject.variable.name == variable ? subject.body : substitute(subject.body, variable, index)
          )
        else
          subject
        end
      end

      # Whether the term has the variable of a quantifier, which `Verifier` names `?0`, `?1`, and so on
      private def variable?(subject)
        names = {}
        SMT.names(subject, names)
        names.keys.any? { |name| name.start_with?("?") }
      end

      # The indexes in the term, by their terms: of the elements it reads, and of the elements that its sequences are
      # written with
      private def collect_indexes(subject, found)
        unless subject.is_a?(SMT::Apply)
          return
        end
        arguments = subject.arguments
        case subject.function
        when "seq.nth"
          index = arguments[1]
          if index
            found[index.to_s] = index
          end
        when "seq.unit"
          found["0"] = SMT.number(0)
        when "seq.++"
          count = 0
          lengths = []
          arguments.each do |argument|
            if argument.is_a?(SMT::Apply) && argument.function == "seq.unit"
              parts = count == 0 ? lengths.dup : lengths + [SMT.number(count)]
              first = parts[0]
              offset =
                if first.nil?
                  SMT.number(0)
                elsif parts.size == 1
                  first
                else
                  SMT.apply("+", parts)
                end
              found[offset.to_s] = offset
              count += 1
            else
              lengths << SMT.apply("seq.len", [argument])
            end
          end
        end
        arguments.each { |argument| collect_indexes(argument, found) }
      end
    end
  end
end
