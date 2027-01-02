# shareable_constant_value: literal

module Parfe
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
    # A quantifier of every value, as `∃ y :: node. above(x, y) ∧ y ∈ s` where it does not hold, is written for the values
    # that the query has where the body has the variable: those that it gives to the same function at the same place,
    # as `b` of `above(a, b)`, that it looks up in a set or a map, and that the body compares the variable with. The new
    # names, of the values that `∃` that is true says, are of them, as the body has them.
    #
    # What is written for an index or a member has calls of the measures that call themselves for it, whose terms the
    # query does not have yet: `expand` is given what to write with it, a `Recursions::Unfolding`.
    #
    # So `:unsat` for what is written is `:unsat` for the assertions, and `:sat` can be for what is not written.
    class Quantifiers



      # What a term is without quantifiers, by the term and the side that it is asserted on














      ROUNDS = 3

      # The most instances of the quantifiers of a query
      LIMIT = 1000

      # The most assertions that are written without quantifiers: a quantifier that is written for a new name can have
      # another, whose term has other calls, which can have other quantifiers, so the assertions that are left after
      # these many are not written, and the query is of fewer assertions
      FUEL = 100000

      # A quantifier that is written for the indexes: `atom` is the formula that stands for it, and `holds` whether it
      # is written where the atom is true, or where it is false
      ::Parfe::TypeChecker::Quantifiers::Universal = ::Data.define(:atom, :quantifier, :holds); class ::Parfe::TypeChecker::Quantifiers::Universal
      end

      # A value that the query gives to a function at a place
      ::Parfe::TypeChecker::Quantifiers::Given = ::Data.define(:function, :index, :value); class ::Parfe::TypeChecker::Quantifiers::Given; def initialize(function:, index:, value:) = super(function: function.freeze, index: index, value: value)
      end

      # `rounds` are the times that the quantifiers are written for the indexes and the members
      def initialize(values, rounds = ::Parfe::TypeChecker::Quantifiers::ROUNDS)
        @values = values
        @rounds = rounds
        # The names that stand for the quantifiers
        @atoms = ::Hash.new()
        @replaced = ::Hash.new()
        # Whether each quantifier is written where it holds, and where it does not
        @sides = ::Hash.new()
        @universals = ::Array.new()
        # The indexes that each of them is written for
        @used = ::Hash.new()
        # The assertions that are not read yet
        @pending = ::Array.new()
        # The new names of the numbers
        @indexes = ::Hash.new()
        # The new names of the members of the sets
        @members = ::Hash.new()
        # The sequence and the element of `x ∈ s` that each new name is for, as `[s, x]`, by the name
        @witnesses = ::Hash.new()
        # The new names that nothing is written for
        @inert = ::Hash.new()
        @origins = ::Array.new()
        @count = 0
        @unfolding = nil
        # The calls whose terms are written
        @defined = ::Hash.new()
      end

      # The elements `(seq.nth s i)` that were written for the ones of the quantifiers, as pairs of the two terms:
      # the new one and the one it is written for
      attr_reader :origins

      # Whether the assertions have no quantifier that says something of every index or member, for which more rounds
      # can write more
      def whole?
        @universals.empty?
      end

      # The assertions without quantifiers. `unfolding`, a `Recursions::Unfolding`, gives the assertions to write with
      # what is written for an index or a member.
      def expand(assertions, unfolding = nil)

        unless assertions.any? { |assertion| ::Parfe::TypeChecker::SMT.quantified?(assertion) }
          return assertions.dup
        end
        @unfolding = unfolding
        if unfolding
          unfolding.defined.each_key { |key| @defined[key] = true }
        end
        written = ::Array.new()
        @pending.clear
        @pending.concat(assertions)
        round = 0
        rounds = @rounds
        fuel = ::Parfe::TypeChecker::Quantifiers::FUEL
        continue = true
        # The rounds after the last one that instantiates the quantifiers write what is pending, and add nothing
        while continue && fuel > 0 && round <= rounds

          until @pending.empty? || fuel <= 0

            fuel -= 1
            assertion = @pending.shift
            if assertion
              written << replace(assertion, 1)
            end
          end
          if round < rounds
            indexes = @indexes.dup
            members = @members.dup
            # The terms that they are read of
            indexed = ::Hash.new()
            looked = ::Hash.new()
            written.each do |assertion|
              collect_indexes(assertion, indexes, indexed)
              collect_members(assertion, members, looked)
            end
            # The quantifiers have indexes too, which are not of their variables, and the first and the last of their
            # ranges are indexes: a range that is not empty has them
            @universals.dup.freeze.each do |universal|
              quantifier = universal.quantifier
              low = quantifier.low
              high = quantifier.high
              if low && high
                last = high.is_a?(::Parfe::TypeChecker::SMT::Number) ? ::Parfe::TypeChecker::SMT.number(high.value - 1) : ::Parfe::TypeChecker::SMT.apply("-".freeze, [high, ::Parfe::TypeChecker::SMT.number(1)].freeze)
                indexes[low] = true
                indexes[last] = true
                collect_indexes(low, indexes, indexed)
                collect_indexes(high, indexes, indexed)
              end
              collect_indexes(quantifier.body, indexes, indexed)
              collect_members(quantifier.body, members, looked)
            end
            known = indexes.keys.reject { |index| ::Parfe::TypeChecker::SMT.bound?(index) || @inert.key?(index) }.freeze
            known_members = members.keys.reject { |member| ::Parfe::TypeChecker::SMT.bound?(member) }.freeze
            places = value_places
            given = given_values(written, places)
            @universals.dup.freeze.each do |universal|
              if universal.quantifier.every?
                instantiate(universal, values_of(universal.quantifier, given, known_members))
              else
                instantiate(universal, universal.quantifier.set ? known_members : known)
              end
            end
          end
          round += 1
          continue = !@pending.empty?
        end
        written.dup
      end

      # The term without quantifiers. `side` is 1 where the term is asserted, -1 where what it negates is, and 0 where
      # both are, as under `=`.
      private def replace(subject, side)


        case subject
        when ::Parfe::TypeChecker::SMT::Quantifier
          atom_of(subject, side)
        when ::Parfe::TypeChecker::SMT::Apply
          unless ::Parfe::TypeChecker::SMT.quantified?(subject)
            return subject
          end
          known = @replaced[[subject, side].freeze]
          if known
            return known
          end
          arguments = subject.arguments
          written =
            case subject.function
            when "and".freeze, "or".freeze
              ::Parfe::TypeChecker::SMT.apply(subject.function, arguments.map { |argument| replace(argument, side) })
            when "not".freeze
              ::Parfe::TypeChecker::SMT.apply("not".freeze, arguments.map { |argument| replace(argument, -side) })
            when "ite".freeze
              position = 0
              replaced = arguments.map do |argument|
                inner = replace(argument, position == 0 ? 0 : side)
                position += 1
                inner
              end
              ::Parfe::TypeChecker::SMT.apply("ite".freeze, replaced)
            else
              ::Parfe::TypeChecker::SMT.apply(subject.function, arguments.map { |argument| replace(argument, 0) })
            end
          @replaced[[subject, side].freeze] = written
          written
        else
          subject
        end
      end

      # The formula that stands for the quantifier, which is written for the side that reads it
      private def atom_of(quantifier, side)

        known = @atoms[quantifier]
        name = known || @values.fresh("quantifier".freeze, ::Parfe::TypeChecker::Types::Bool.new()).freeze
        @atoms[quantifier] = name
        atom = ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.named(name), ::Parfe::TypeChecker::SMT.named("v.true".freeze))
        sides = @sides[quantifier] || ([].freeze)
        needed = side == 0 ? [true, false].freeze : [side > 0].freeze
        needed.each do |holds|
          unless sides.include?(holds)
            sides = (sides + [holds].freeze).freeze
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
          @universals << ::Parfe::TypeChecker::Quantifiers::Universal.new(atom: atom, quantifier: quantifier, holds: holds)
          return
        end
        if quantifier.set || quantifier.every?
          # A member of the set, whose type the query says of the members of its set, or a value, whose type the body says
          found = ::Parfe::TypeChecker::SMT.named(@values.fresh("member".freeze, ::Parfe::TypeChecker::Types::Unknown.new()).freeze)
          @members[found] = true
          within, matter = instance(quantifier, holds, found)
          guard = holds ? ::Parfe::TypeChecker::SMT.negation(atom) : atom
          add(::Parfe::TypeChecker::SMT.disjunction([guard, ::Parfe::TypeChecker::SMT.conjunction([within, matter].freeze)].freeze), false)
          return
        end
        integer = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
        index = ::Parfe::TypeChecker::SMT.apply("int.of".freeze, [::Parfe::TypeChecker::SMT.named(@values.fresh("index".freeze, integer).freeze)].freeze)
        @indexes[index] = true
        member = holds ? membership(quantifier) : nil
        if member
          @witnesses[index] = member
          sequence, element = member
          if found?(sequence, element)
            @inert[index] = true
          end
        end
        within, matter = instance(quantifier, holds, index)
        guard = holds ? ::Parfe::TypeChecker::SMT.negation(atom) : atom
        add(::Parfe::TypeChecker::SMT.disjunction([guard, ::Parfe::TypeChecker::SMT.conjunction([within, matter].freeze)].freeze), false)
      end

      # Writes what a quantifier says of an index or a member, with what the unfolding gives of it. `chosen` is whether it
      # is what a quantifier of every value says of a value.
      private def add(written, chosen)

        @pending << written
        unfolding = @unfolding
        if unfolding
          unfolded = unfolding.recursions.unfold(written, unfolding.ending, @defined, chosen)
          unfolded.defined.each { |key| @defined[key] = true }
          @origins.concat(unfolded.origins)
          @pending.concat(unfolded.facts)
        end
      end

      # The sequence and the element of `x ∈ s`, which is `∃ i ∈ 0...s.size. s[i] = x`, or nil for another quantifier
      private def membership(quantifier)
        body = quantifier.body
        unless quantifier.kind == :exists && body.is_a?(::Parfe::TypeChecker::SMT::Apply) && body.function == "=".freeze && body.arguments.size == 2
          return nil
        end
        read = body.arguments.fetch(0)
        element = body.arguments.fetch(1)
        unless read.is_a?(::Parfe::TypeChecker::SMT::Apply) && read.function == "seq.nth".freeze && read.arguments[1] == quantifier.variable && !::Parfe::TypeChecker::SMT.bound?(element)
          return nil
        end
        [read.arguments.fetch(0), element].freeze
      end

      # Whether the element is one of the sequence by what the names say: it is `(seq.nth r k)`, where `k` is the name
      # for where an element of the sequence is in `r`
      private def found?(sequence, element)
        unless element.is_a?(::Parfe::TypeChecker::SMT::Apply) && element.function == "seq.nth".freeze && element.arguments.size == 2
          return false
        end
        source = @witnesses[element.arguments.fetch(1)]
        unless source
          return false
        end
        read, origin = source
        read == element.arguments.fetch(0) && origin.is_a?(::Parfe::TypeChecker::SMT::Apply) && origin.function == "seq.nth".freeze && origin.arguments[0] == sequence
      end

      # Writes the quantifier for the indexes that it is not written for yet
      private def instantiate(universal, indexes); indexes.freeze

        guard = universal.holds ? ::Parfe::TypeChecker::SMT.negation(universal.atom) : universal.atom
        indexes.each do |index|
          if @used.key?([universal, index].freeze) || @count >= ::Parfe::TypeChecker::Quantifiers::LIMIT
            next
          end
          # What a comprehension is of the key for which two maps differ is said where the key is named
          if index.is_a?(::Parfe::TypeChecker::SMT::Name) && ::Parfe::TypeChecker::SMT.difference?(index.name) && universal.quantifier.set == ::Parfe::TypeChecker::SMT.every_key
            next
          end
          @used[[universal, index].freeze] = true
          @count += 1
          within, matter = instance(universal.quantifier, universal.holds, index)
          add(::Parfe::TypeChecker::SMT.disjunction([guard, ::Parfe::TypeChecker::SMT.negation(within), matter].freeze), universal.quantifier.every?)
        end
      end

      # The places of the functions where the body of a quantifier of every value has its variable, as `[above, 1]` of
      # `above(x, y)`, without those of the tests of the classes
      private def value_places
        found = ::Hash.new()
        @universals.each do |universal|
          if universal.quantifier.every?
            collect_places(universal.quantifier.body, universal.quantifier.variable, found, ::Hash.new())
          end
        end
        found.dup
      end

      # `read` has the terms that are read, those with a variable
      private def collect_places(subject, variable, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if !subject.bound || read.key?(subject)
            return
          end
          read[subject] = true
          named = subject.function != "=".freeze && !subject.function.start_with?("is ".freeze)
          subject.arguments.each_with_index do |argument, index|
            if named && argument == variable
              found[[subject.function, index].freeze] = true
            end
          end
          subject.arguments.each { |argument| collect_places(argument, variable, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_places(subject.body, variable, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_places(subject.body, variable, found, read)
        end
      end

      # The values that the assertions, and the bodies of the quantifiers, have in the places
      private def given_values(written, places)
        found = ::Hash.new()
        if places.empty?
          return found.keys
        end
        read = ::Hash.new()
        written.each { |assertion| collect_given(assertion, places, found, read) }
        @universals.each { |universal| collect_given(universal.quantifier.body, places, found, read) }
        found.keys
      end

      # `read` has the terms that are read
      private def collect_given(subject, places, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          function = subject.function
          subject.arguments.each_with_index do |argument, index|
            if places.key?([function, index].freeze) && !::Parfe::TypeChecker::SMT.bound?(argument)
              found[::Parfe::TypeChecker::Quantifiers::Given.new(function: function, index: index, value: argument)] = true
            end
          end
          subject.arguments.each { |argument| collect_given(argument, places, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_given(subject.body, places, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_given(subject.body, places, found, read)
        end
      end

      # The values that a quantifier of every value is written for: those that the query has in the places of its variable,
      # and those that its body compares the variable with. Where the body has the variable in no place, as in the fields
      # of a value only, they are the members of the query.
      private def values_of(quantifier, given, members)
        places = ::Hash.new()
        collect_places(quantifier.body, quantifier.variable, places, ::Hash.new())
        found = ::Hash.new()
        looked = places.empty?
        places.each_key do |place|
          function, _index = place
          if function == "select".freeze || function == "store".freeze
            looked = true
          end
        end
        given.each do |value|
          if places.key?([value.function, value.index].freeze)
            found[value.value] = true
          end
        end
        if looked
          members.each { |value| found[value] = true }
        end
        collect_equal(quantifier.body, quantifier.variable, found, ::Hash.new())
        found.keys
      end

      # The terms that the body compares the variable with. `read` has the terms that are read, those with a variable.
      private def collect_equal(subject, variable, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if !subject.bound || read.key?(subject)
            return
          end
          read[subject] = true
          if subject.function == "=".freeze && subject.arguments.include?(variable)
            subject.arguments.each do |argument|
              if !::Parfe::TypeChecker::SMT.bound?(argument)
                found[argument] = true
              end
            end
          end
          subject.arguments.each { |argument| collect_equal(argument, variable, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_equal(subject.body, variable, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_equal(subject.body, variable, found, read)
        end
      end

      # That the index is in the range, or the value in the set, and the body for it, or what negates the body where the
      # quantifier does not hold
      private def instance(quantifier, holds, index)

        set = quantifier.set
        low = quantifier.low
        high = quantifier.high
        within =
          if set == ::Parfe::TypeChecker::SMT.every_key
            ::Parfe::TypeChecker::SMT.truth
          elsif set
            ::Parfe::TypeChecker::SMT.apply("select".freeze, [set, index].freeze)
          elsif low && high
            ::Parfe::TypeChecker::SMT.conjunction([::Parfe::TypeChecker::SMT.apply("<=".freeze, [low, index].freeze), ::Parfe::TypeChecker::SMT.apply("<".freeze, [index, high].freeze)].freeze)
          else
            ::Parfe::TypeChecker::SMT.truth
          end
        origins = ::Array.new()
        body = ::Parfe::TypeChecker::SMT.substitute(quantifier.body, quantifier.variable.name, index, origins)
        @origins.concat(origins)
        [within, holds ? body : ::Parfe::TypeChecker::SMT.negation(body)].freeze
      end

      # The values in the term that a set or a map is looked up with, or written with. `read` has the terms that are read.
      private def collect_members(subject, found, read)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        if read.key?(subject)
          return
        end
        read[subject] = true
        arguments = subject.arguments
        key = arguments[1]
        if key && ((subject.function == "select".freeze && arguments.size == 2) || (subject.function == "store".freeze && arguments.size == 3))
          found[key] = true
        end
        arguments.each { |argument| collect_members(argument, found, read) }
      end

      # The indexes in the term: of the elements it reads, and of the elements that its sequences are written with.
      # `read` has the terms that are read.
      private def collect_indexes(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Sum
          collect_indexes(subject.sequence, found, read)
          collect_indexes(subject.body, found, read)
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          arguments = subject.arguments
          case subject.function
          when "seq.nth".freeze
            index = arguments[1]
            if index
              found[index] = true
            end
          when "seq.unit".freeze
            found[::Parfe::TypeChecker::SMT.number(0)] = true
          when "seq.++".freeze
            count = 0
            lengths = ::Array.new()
            arguments.each do |argument|
              if argument.is_a?(::Parfe::TypeChecker::SMT::Apply) && argument.function == "seq.unit".freeze
                parts = count == 0 ? lengths.dup : lengths + [::Parfe::TypeChecker::SMT.number(count)].freeze
                first = parts[0]
                offset =
                  if first.nil?
                    ::Parfe::TypeChecker::SMT.number(0)
                  elsif parts.size == 1
                    first
                  else
                    ::Parfe::TypeChecker::SMT.apply("+".freeze, parts)
                  end
                found[offset] = true
                count += 1
              else
                lengths << ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [argument].freeze)
              end
            end
          end
          arguments.each { |argument| collect_indexes(argument, found, read) }
        end
      end
    end
  end
end
