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
      ::Roupe::TypeChecker::Maps::Function = ::Data.define(:name, :body, :elements, :type, :origins); class ::Roupe::TypeChecker::Maps::Function; def initialize(**fields); super(**fields, name: fields.fetch(:name).freeze, origins: fields.fetch(:origins).freeze); end






      end

      # What is said of the functions: the assertions, the types of the elements `(seq.nth s i)` in them, as pairs of
      # the term in SMT-LIB and the type, and the elements that were written for the ones of the terms, as pairs of
      # the two terms in SMT-LIB, the new one and the one it is written for
      ::Roupe::TypeChecker::Maps::Described = ::Data.define(:facts, :elements, :origins); class ::Roupe::TypeChecker::Maps::Described; def initialize(**fields); super(**fields, facts: fields.fetch(:facts).freeze, elements: fields.fetch(:elements).freeze, origins: fields.fetch(:origins).freeze); end




      end

      def initialize
        # The functions, by their terms
        @functions = ::Hash.new()
        # The functions, by their names
        @named = ::Hash.new()
      end

      # The name of the function of the term `body` of the element `variable`, which is a name
      def function(variable, body, elements, ty)
        written = ::Roupe::TypeChecker::SMT.substituted(body, variable.name, ::Roupe::TypeChecker::SMT.named(::Roupe::TypeChecker::Maps::VARIABLE))
        term = written.term
        key = term.to_s.freeze
        known = @functions[key]
        if known
          return (known.name).freeze
        end
        found = ::Roupe::TypeChecker::Maps::Function.new(name: "map.#{@functions.size}", body: term, elements: elements, type: ty, origins: written.origins)
        @functions[key] = found
        @named[found.name] = found
        (found.name).freeze
      end

      # Whether the name is of a function of the comprehensions, which is of the sort `(Seq Value)` to itself
      def function?(name)
        @named.key?(name)
      end

      # What the functions are of the sequences that the assertions apply them to, and of those that this applies them
      # to, as the term of one comprehension can have another, and what the functions of the assertions are of the
      # sequences that the assertions are written with
      def describe(assertions)
        applications = ::Hash.new()
        sequences = ::Hash.new()
        sequences[::Roupe::TypeChecker::SMT.empty_sequence.to_s.freeze] = ::Roupe::TypeChecker::SMT.empty_sequence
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
        limit = ::Roupe::TypeChecker::Maps::LIMIT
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
          index = ::Roupe::TypeChecker::SMT.named(::Roupe::TypeChecker::Maps::INDEX)
          size = ::Roupe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)
          element = ::Roupe::TypeChecker::SMT.apply("seq.nth".freeze, [sequence, index].freeze)
          mapped = ::Roupe::TypeChecker::SMT.apply("seq.nth".freeze, [application, index].freeze)
          body = ::Roupe::TypeChecker::SMT.substitute(function.body, ::Roupe::TypeChecker::Maps::VARIABLE, element, origins)
          facts << ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply("seq.len".freeze, [application].freeze), size)
          facts << ::Roupe::TypeChecker::SMT::Quantifier.new(kind: :forall, variable: index, low: ::Roupe::TypeChecker::SMT.number(0), high: size, body: ::Roupe::TypeChecker::SMT.equality(mapped, body))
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
        rounds = ::Roupe::TypeChecker::Maps::ROUNDS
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
              facts << ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply(function.name, [sequence].freeze), mapped)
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
        ::Roupe::TypeChecker::Maps::Described.new(facts: facts.dup, elements: elements, origins: origins.dup)
      end

      # The equalities of the assertions with a comprehension, as pairs of the two values, which are sequences where
      # they are equal
      def equalities(assertions)
        found = ::Hash.new()
        assertions.each { |assertion| collect_equalities(assertion, found) }
        found.values
      end

      # The quantifier that says that the two sequences, of the sort `(Seq Value)`, have the same elements
      def self.same_elements(first, second)
        index = ::Roupe::TypeChecker::SMT.named(::Roupe::TypeChecker::Maps::INDEX)
        same = ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply("seq.nth".freeze, [first, index].freeze), ::Roupe::TypeChecker::SMT.apply("seq.nth".freeze, [second, index].freeze))
        ::Roupe::TypeChecker::SMT::Quantifier.new(kind: :forall, variable: index, low: ::Roupe::TypeChecker::SMT.number(0), high: ::Roupe::TypeChecker::SMT.apply("seq.len".freeze, [first].freeze), body: same)
      end

      # The applications of the functions in the term, by their terms, without those that have the variable of a
      # quantifier or of a sum, which a query does not say anything of
      private def collect(subject, found)


        case subject
        when ::Roupe::TypeChecker::SMT::Apply
          if @named.key?(subject.function) && !variable?(subject)
            found[subject.to_s.freeze] = subject
          end
          subject.arguments.each { |argument| collect(argument, found) }
        when ::Roupe::TypeChecker::SMT::Quantifier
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
        when ::Roupe::TypeChecker::SMT::Sum
          collect(subject.sequence, found)
          collect(subject.body, found)
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(function, sequence, origins)

        unless sequence.is_a?(::Roupe::TypeChecker::SMT::Apply)
          return ::Roupe::TypeChecker::SMT.empty_sequence
        end
        if sequence.function == "seq.unit".freeze
          return ::Roupe::TypeChecker::SMT.apply("seq.unit".freeze, [::Roupe::TypeChecker::SMT.substitute(function.body, ::Roupe::TypeChecker::Maps::VARIABLE, sequence.arguments.fetch(0), origins)].freeze)
        end
        ::Roupe::TypeChecker::SMT.apply("seq.++".freeze, sequence.arguments.map { |part| ::Roupe::TypeChecker::SMT.apply(function.name, [part].freeze) })
      end

      # Takes the function of the application as one that is applied to what another function is of, when it is: the
      # pairs are of the function and the one that it is applied to what it is of
      private def consume(application, consumed)

        sequence = application ? application.arguments[0] : nil
        if application && sequence.is_a?(::Roupe::TypeChecker::SMT::Apply) && @named.key?(sequence.function)
          consumed[[application.function, sequence.function].freeze] = true
        end
      end

      # The sequences in the term that are written with their elements or their parts, by their terms, without those
      # that have the variable of a quantifier or of a sum
      private def collect_sequences(subject, found)


        case subject
        when ::Roupe::TypeChecker::SMT::Apply
          if (subject.function == "seq.unit".freeze || (subject.function == "seq.++".freeze && subject.arguments.size > 1)) && !variable?(subject)
            found[subject.to_s.freeze] = subject
          end
          subject.arguments.each { |argument| collect_sequences(argument, found) }
        when ::Roupe::TypeChecker::SMT::Quantifier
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
        when ::Roupe::TypeChecker::SMT::Sum
          collect_sequences(subject.sequence, found)
          collect_sequences(subject.body, found)
        end
      end

      private def collect_equalities(subject, found)


        case subject
        when ::Roupe::TypeChecker::SMT::Apply
          arguments = subject.arguments
          left = arguments[0]
          right = arguments[1]
          if subject.function == "=".freeze && arguments.size == 2 && left && right && (comprehension?(left) || comprehension?(right)) && !variable?(subject)
            found[subject.to_s.freeze] = [left, right].freeze
          end
          arguments.each { |argument| collect_equalities(argument, found) }
        when ::Roupe::TypeChecker::SMT::Quantifier
          collect_equalities(subject.body, found)
        end
      end

      # Whether the value is a sequence that is written with a comprehension, as `(v.seq (seq.++ (map.0 s) t))`
      private def comprehension?(subject)
        unless subject.is_a?(::Roupe::TypeChecker::SMT::Apply) && subject.function == "v.seq".freeze
          return false
        end
        ::Roupe::TypeChecker::SMT.function_list(subject).any? { |name| @named.key?(name) }
      end

      # Whether the term has the variable of a quantifier or of a sum, which `Verifier` names `?0`, `?1`, and so on
      private def variable?(subject)
        ::Roupe::TypeChecker::SMT.bound?(subject)
      end
    end
  end
end
