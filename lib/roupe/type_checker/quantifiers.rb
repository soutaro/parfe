# shareable_constant_value: literal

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
    # `x ∈ s` that is true has a new name for where `x` is in `s`. Where `x` is `(seq.nth r k)`, and `k` is the name for
    # where an element `(seq.nth s j)` of `s` is in `r`, it is in `s` at `j`, which is an index already: nothing is
    # written for the new name, which the quantifiers of two sequences that are in each other, as `s` and
    # `s.select { ... }`, would otherwise make in every round.
    #
    # A quantifier of the members of a set is written so for the values in the query: those that the assertions look up
    # in a set or a map, `(select a x)`, those that a set or a map is written with, `x` of `(store a x v)`, and the new
    # names, which are the members that `∃` that is true and `∀` that is false say.
    #
    # What is written for an index or a member has calls of the measures that call themselves for it, whose terms the
    # query does not have yet: `expand` is given what to write with it, a `Recursions::Unfolding`.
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
        # The new names of the members of the sets, by their terms
        @members = {}
        # The sequence and the element of `x ∈ s` that each new name is for, as `[s, x]`, by the term of the name
        @witnesses = {}
        # The new names that nothing is written for, by their terms
        @inert = {}
        @origins = []
        @count = 0
        @unfolding = nil
      end

      # The elements `(seq.nth s i)` that were written for the ones of the quantifiers, as pairs of the two terms in
      # SMT-LIB: the new one and the one it is written for
      attr_reader :origins

      # The assertions without quantifiers. `unfolding`, a `Recursions::Unfolding`, gives the assertions to write with
      # what is written for an index or a member.
      def expand(assertions, unfolding = nil)
        unless assertions.any? { |assertion| SMT.quantified?(assertion) }
          return assertions
        end
        @unfolding = unfolding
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
            members = @members.dup
            written.each do |assertion|
              collect_indexes(assertion, indexes)
              collect_members(assertion, members)
            end
            # The quantifiers have indexes too, which are not of their variables, and the first and the last of their
            # ranges are indexes: a range that is not empty has them
            @universals.each do |universal|
              quantifier = universal.quantifier
              low = quantifier.low
              high = quantifier.high
              if low && high
                last = high.is_a?(SMT::Number) ? SMT.number(high.value - 1) : SMT.apply("-", [high, SMT.number(1)])
                indexes[low.to_s] = low
                indexes[last.to_s] = last
                collect_indexes(low, indexes)
                collect_indexes(high, indexes)
              end
              collect_indexes(quantifier.body, indexes)
              collect_members(quantifier.body, members)
            end
            known = indexes.reject { |key, index| variable?(index) || @inert.key?(key) }
            known_members = members.reject { |_, member| variable?(member) }
            @universals.each { |universal| instantiate(universal, universal.quantifier.set ? known_members : known) }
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
        if quantifier.set
          # A member of the set, whose type the query says of the members of its set
          found = SMT.name(@values.fresh("member", Types::Unknown.new))
          @members[found.to_s] = found
          within, matter = instance(quantifier, holds, found)
          guard = holds ? SMT.negation(atom) : atom
          add(SMT.disjunction([guard, SMT.conjunction([within, matter])]))
          return
        end
        integer = Types::ClassInstance.new(name: [:Integer], arguments: [])
        index = SMT.apply("int.of", [SMT.name(@values.fresh("index", integer))])
        @indexes[index.to_s] = index
        member = holds ? membership(quantifier) : nil
        if member
          @witnesses[index.to_s] = member
          if found?(member.fetch(0), member.fetch(1))
            @inert[index.to_s] = true
          end
        end
        within, matter = instance(quantifier, holds, index)
        guard = holds ? SMT.negation(atom) : atom
        add(SMT.disjunction([guard, SMT.conjunction([within, matter])]))
      end

      # Writes what a quantifier says of an index or a member, with what the unfolding gives of it
      private def add(written)
        @pending << written
        if @unfolding
          @pending.concat(@unfolding.unfold(written))
        end
      end

      # The sequence and the element of `x ∈ s`, which is `∃ i ∈ 0...s.size. s[i] = x`, or nil for another quantifier
      private def membership(quantifier)
        body = quantifier.body
        unless quantifier.kind == :exists && body.is_a?(SMT::Apply) && body.function == "=" && body.arguments.size == 2
          return nil
        end
        read = body.arguments.fetch(0)
        element = body.arguments.fetch(1)
        unless read.is_a?(SMT::Apply) && read.function == "seq.nth" && read.arguments[1] == quantifier.variable && !variable?(element)
          return nil
        end
        [read.arguments.fetch(0), element]
      end

      # Whether the element is one of the sequence by what the names say: it is `(seq.nth r k)`, where `k` is the name
      # for where an element of the sequence is in `r`
      private def found?(sequence, element)
        unless element.is_a?(SMT::Apply) && element.function == "seq.nth" && element.arguments.size == 2
          return false
        end
        source = @witnesses[element.arguments.fetch(1).to_s]
        unless source && source.fetch(0) == element.arguments.fetch(0)
          return false
        end
        origin = source.fetch(1)
        origin.is_a?(SMT::Apply) && origin.function == "seq.nth" && origin.arguments[0] == sequence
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
          add(SMT.disjunction([guard, SMT.negation(within), matter]))
        end
        @used[universal] = used
      end

      # That the index is in the range, or the value in the set, and the body for it, or what negates the body where the
      # quantifier does not hold
      private def instance(quantifier, holds, index)
        set = quantifier.set
        within =
          if set
            SMT.apply("select", [set, index])
          else
            SMT.conjunction([SMT.apply("<=", [quantifier.low, index]), SMT.apply("<", [index, quantifier.high])])
          end
        body = SMT.substitute(quantifier.body, quantifier.variable.name, index, @origins)
        [within, holds ? body : SMT.negation(body)]
      end

      # Whether the term has the variable of a quantifier, which `Verifier` names `?0`, `?1`, and so on
      private def variable?(subject)
        names = {}
        SMT.names(subject, names)
        names.keys.any? { |name| name.start_with?("?") }
      end

      # The values in the term that a set or a map is looked up with, or written with, by their terms
      private def collect_members(subject, found)
        unless subject.is_a?(SMT::Apply)
          return
        end
        arguments = subject.arguments
        key = arguments[1]
        if key && ((subject.function == "select" && arguments.size == 2) || (subject.function == "store" && arguments.size == 3))
          found[key.to_s] = key
        end
        arguments.each { |argument| collect_members(argument, found) }
      end

      # The indexes in the term, by their terms: of the elements it reads, and of the elements that its sequences are
      # written with
      private def collect_indexes(subject, found)
        if subject.is_a?(SMT::Sum)
          collect_indexes(subject.sequence, found)
          collect_indexes(subject.body, found)
        end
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
