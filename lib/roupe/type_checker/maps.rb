# shareable_constant_value: literal

module Roupe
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
      VARIABLE = "?.x"

      # The name of the index in what is said of a function
      INDEX = "?.i"

      # The most applications of the functions that a query says something of
      LIMIT = 200

      # The times that what the functions are of the sequences is written for the sequences that it has
      ROUNDS = 3

      # The function of the comprehensions of a term: `body` is the term, with `VARIABLE` for the element, `elements`
      # is the type of the elements of its sequences, `type` the type of the term, and `origins` the elements
      # `(seq.nth s i)` of the term, as `SMT.substitute` gives them
      Function = Data.define(:name, :body, :elements, :type, :origins)

      # What is said of the functions: the assertions, the types of the elements `(seq.nth s i)` in them, as pairs of
      # the term in SMT-LIB and the type, and the elements that were written for the ones of the terms, as pairs of
      # the two terms in SMT-LIB, the new one and the one it is written for
      Described = Data.define(:facts, :elements, :origins)

      def initialize
        # The functions, by their terms
        @functions = {}
        # The functions, by their names
        @named = {}
      end

      # The name of the function of the term `body` of the element `variable`, which is a name
      def function(variable, body, elements, type)
        origins = []
        term = SMT.substitute(body, variable.name, SMT.name(VARIABLE), origins)
        key = term.to_s
        found = @functions[key]
        unless found
          found = Function.new(name: "map.#{@functions.size}", body: term, elements: elements, type: type, origins: origins)
          @functions[key] = found
          @named[found.name] = found
        end
        found.name
      end

      # Whether the name is of a function of the comprehensions, which is of the sort `(Seq Value)` to itself
      def function?(name)
        @named.key?(name)
      end

      # What the functions are of the sequences that the assertions apply them to, and of those that this applies them
      # to, as the term of one comprehension can have another, and what the functions of the assertions are of the
      # sequences that the assertions are written with
      def describe(assertions)
        applications = {}
        sequences = { SMT.empty_sequence.to_s => SMT.empty_sequence }
        assertions.each do |assertion|
          collect(assertion, applications)
          collect_sequences(assertion, sequences)
        end
        pending = applications.values
        described = {}
        used = {}
        facts = []
        elements = []
        origins = []
        until pending.empty? || described.size >= LIMIT
          application = pending.fetch(0)
          pending = pending.drop(1)
          function = @named[application.function]
          sequence = application.arguments[0]
          if described.key?(application.to_s) || function.nil? || sequence.nil?
            next
          end
          described[application.to_s] = true
          unless used.key?(function.name)
            used[function.name] = function
            origins.concat(function.origins)
          end
          index = SMT.name(INDEX)
          size = SMT.apply("seq.len", [sequence])
          element = SMT.apply("seq.nth", [sequence, index])
          mapped = SMT.apply("seq.nth", [application, index])
          body = SMT.substitute(function.body, VARIABLE, element, origins)
          facts << SMT.equality(SMT.apply("seq.len", [application]), size)
          facts << SMT::Quantifier.new(kind: :forall, variable: index, low: SMT.number(0), high: size, body: SMT.equality(mapped, body))
          elements << [element.to_s, function.elements]
          elements << [mapped.to_s, function.type]
          inner = {}
          collect(body, inner)
          applications.merge!(inner)
          pending += inner.values
        end
        # What the functions are of the sequences that the assertions are written with, and then of the ones that this
        # writes so for a function, for the functions that are applied to what that one is of, as `g` of `(g (f s))`
        consumed = {}
        described.each_key { |key| consume(applications[key], consumed) }
        defined = {}
        round = 0
        written = sequences.values.map { |sequence| [sequence, nil] }
        until written.empty? || round >= ROUNDS
          added = []
          written.each do |sequence, producer|
            used.each_value do |function|
              key = "#{function.name} #{sequence}"
              unless producer.nil? || consumed.fetch(function.name, {}).key?(producer)
                next
              end
              if defined.key?(key) || defined.size >= LIMIT
                next
              end
              defined[key] = true
              mapped = definition(function, sequence, origins)
              facts << SMT.equality(SMT.apply(function.name, [sequence]), mapped)
              found = {}
              collect(mapped, found)
              found.each_value { |application| consume(application, consumed) }
              parts = {}
              collect_sequences(mapped, parts)
              parts.each do |part_key, part|
                unless sequences.key?(part_key)
                  sequences[part_key] = part
                  added << [part, function.name]
                end
              end
            end
          end
          written = added
          round += 1
        end
        Described.new(facts: facts, elements: elements, origins: origins)
      end

      # The equalities of the assertions with a comprehension, as pairs of the two values, which are sequences where
      # they are equal
      def equalities(assertions)
        found = {}
        assertions.each { |assertion| collect_equalities(assertion, found) }
        found.values
      end

      # The quantifier that says that the two sequences, of the sort `(Seq Value)`, have the same elements
      def self.same_elements(first, second)
        index = SMT.name(INDEX)
        same = SMT.equality(SMT.apply("seq.nth", [first, index]), SMT.apply("seq.nth", [second, index]))
        SMT::Quantifier.new(kind: :forall, variable: index, low: SMT.number(0), high: SMT.apply("seq.len", [first]), body: same)
      end

      # The applications of the functions in the term, by their terms, without those that have the variable of a
      # quantifier or of a sum, which a query does not say anything of
      private def collect(subject, found)
        case subject
        when SMT::Apply
          if @named.key?(subject.function) && !variable?(subject)
            found[subject.to_s] = subject
          end
          subject.arguments.each { |argument| collect(argument, found) }
        when SMT::Quantifier
          [subject.low, subject.high, subject.set, subject.body].compact.each { |part| collect(part, found) }
        when SMT::Sum
          collect(subject.sequence, found)
          collect(subject.body, found)
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(function, sequence, origins)
        unless sequence.is_a?(SMT::Apply)
          return SMT.empty_sequence
        end
        if sequence.function == "seq.unit"
          return SMT.apply("seq.unit", [SMT.substitute(function.body, VARIABLE, sequence.arguments.fetch(0), origins)])
        end
        SMT.apply("seq.++", sequence.arguments.map { |part| SMT.apply(function.name, [part]) })
      end

      # Takes the function of the application as one that is applied to what another function is of, when it is
      private def consume(application, consumed)
        sequence = application.is_a?(SMT::Apply) ? application.arguments[0] : nil
        if sequence.is_a?(SMT::Apply) && @named.key?(sequence.function)
          functions = consumed[application.function] || {}
          functions[sequence.function] = true
          consumed[application.function] = functions
        end
      end

      # The sequences in the term that are written with their elements or their parts, by their terms, without those
      # that have the variable of a quantifier or of a sum
      private def collect_sequences(subject, found)
        case subject
        when SMT::Apply
          if (subject.function == "seq.unit" || (subject.function == "seq.++" && subject.arguments.size > 1)) && !variable?(subject)
            found[subject.to_s] = subject
          end
          subject.arguments.each { |argument| collect_sequences(argument, found) }
        when SMT::Quantifier
          [subject.low, subject.high, subject.set, subject.body].compact.each { |part| collect_sequences(part, found) }
        when SMT::Sum
          collect_sequences(subject.sequence, found)
          collect_sequences(subject.body, found)
        end
      end

      private def collect_equalities(subject, found)
        case subject
        when SMT::Apply
          arguments = subject.arguments
          left = arguments[0]
          right = arguments[1]
          if subject.function == "=" && arguments.size == 2 && left && right && (comprehension?(left) || comprehension?(right)) && !variable?(subject)
            found[subject.to_s] = [left, right]
          end
          arguments.each { |argument| collect_equalities(argument, found) }
        when SMT::Quantifier
          collect_equalities(subject.body, found)
        end
      end

      # Whether the value is a sequence that is written with a comprehension, as `(v.seq (seq.++ (map.0 s) t))`
      private def comprehension?(subject)
        unless subject.is_a?(SMT::Apply) && subject.function == "v.seq"
          return false
        end
        used = {}
        SMT.functions(subject, used)
        used.keys.any? { |name| @named.key?(name) }
      end

      # Whether the term has the variable of a quantifier or of a sum, which `Verifier` names `?0`, `?1`, and so on
      private def variable?(subject)
        names = {}
        SMT.names(subject, names)
        names.keys.any? { |name| name.start_with?("?") }
      end
    end
  end
end
