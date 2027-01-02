# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What the queries say of the comprehensions, `[t | x ∈ s]`. Z3 does not read one: it is of a sequence of any size.
    #
    # A function of the sequences stands for the term of the comprehensions, `(map.0 s)` for `[t | x ∈ s]`: two
    # comprehensions with the same term, in the same state, are of one function, so they are equal for equal
    # sequences. A query says what the function is of each sequence that it applies it to: a sequence of the same
    # size, whose element at every index is the term of the element of the sequence there. That is a quantifier, which
    # `Quantifiers` writes for the indexes of the query.
    #
    # The term reads other values than the element, as `by` of `[replaced(x, by) | x ∈ s]`: the function is of the
    # sequence and of them, `(map.0 s by)`, and its term has its parameters for them. So the comprehensions of a term
    # are of one function whatever those values are, as the one of a contract and the one of the term of a measure
    # that calls itself or of a rule, whose values are the parameters of the definition, which a query writes the
    # arguments of a call for: they are equal for equal sequences and equal values.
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
    # The maps `{k => t | k ∈ s}` and `{k => t | k => v ∈ m}` are functions in the same way, of the sequence, the set, or
    # the map that the keys are of, `(entries.0 m)`. What a query says of one is its value of each key that the query
    # looks up in a map or a set: the term of the key where the key is one of `m`, and nil where it is not. Two maps, one
    # of which is written so, are equal where their values of every key are, which is said as it is of two sequences.
    #
    # So `:unsat` for what is written is `:unsat` for the assertions, and `:sat` can be for what is not written.
    class Maps



      # The name of the element in the term of a function
      VARIABLE = "?.x".freeze

      # The names of the parameters of a function in its term begin with this: `?.p0`, `?.p1`, and so on
      PARAMETER = "?.p".freeze

      # The name of the index in what is said of a function
      INDEX = "?.i".freeze

      # The name of the key in what is said of a map
      KEY = "?.k".freeze

      # The most applications of the functions that a query says something of
      LIMIT = 200

      # The times that what the functions are of the sequences is written for the sequences that it has
      ROUNDS = 3

      # The function of the comprehensions of a term: `body` is the term, with `VARIABLE` for the element and the names
      # of `PARAMETER` for the other values that it reads, as many as `parameters`, `elements` is the type of the
      # elements of its sequences, `type` the type of the term, and `origins` the elements `(seq.nth s i)` of the term,
      # as `SMT.substitute` gives them. `domain` is what the keys are of, where the function is of a map, whose
      # `elements` are the keys, and nil where it is of a sequence.
      ::Parfe::TypeChecker::Maps::Function = ::Data.define(:name, :body, :elements, :type, :origins, :parameters, :domain); class ::Parfe::TypeChecker::Maps::Function; def initialize(name:, body:, elements:, type:, origins:, parameters:, domain: nil) = super(name: name.freeze, body: body, elements: elements, type: type, origins: origins.freeze, parameters: parameters, domain: domain)








      end

      # What the keys of a map that a comprehension writes are: the elements of a sequence, the members of a set, or the
      # keys of a map


      # What is said of the functions: the assertions, the types of the elements `(seq.nth s i)` in them, as pairs of
      # the term and the type, and the elements that were written for the ones of the terms, as pairs of the two terms,
      # the new one and the one it is written for
      #
      # `values` are the types of the values `(select m k)` in them, as `elements`.
      ::Parfe::TypeChecker::Maps::Described = ::Data.define(:facts, :elements, :origins, :values); class ::Parfe::TypeChecker::Maps::Described; def initialize(facts:, elements:, origins:, values:) = super(facts: facts.freeze, elements: elements.freeze, origins: origins.freeze, values: values.freeze)





      end

      def initialize
        # The functions, by their terms
        @functions = ::Hash.new()
        # The functions, by their names
        @named = ::Hash.new()
      end

      # The comprehension of the term `body` of the element `variable`, which is a name, of the sequence: the function
      # of the term, of the sequence and of `captured`, the terms of the other values that the term reads, each of which
      # is a parameter of the function wherever the term has it. The comprehensions of a term are of one function where
      # their sequences are of different types too, as `[r[0] | r ∈ s]`, whose elements are of one of them. Where there is
      # a `domain`, `sequence` is the sequence, the set, or the map of the keys, and the application is of a map.
      def comprehension(variable, body, sequence, captured, elements, ty, domain = nil); captured.freeze

        parameters = ::Hash.new()
        values = ::Array.new()
        captured.each do |value|
          unless parameters.key?(value)
            parameters[value] = ::Parfe::TypeChecker::SMT.named("#{::Parfe::TypeChecker::Maps::PARAMETER}#{values.size}")
            values << value
          end
        end
        origins = ::Array.new()
        term = ::Parfe::TypeChecker::Maps.replaced(body, parameters, origins, ::Hash.new())
        written = ::Parfe::TypeChecker::SMT.substitute(term, variable.name, ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::VARIABLE), origins)
        name = function(written, origins.dup.freeze, elements, ty, values.size, domain)
        ::Parfe::TypeChecker::SMT.apply(name, [sequence].freeze + values)
      end

      # The term with the terms of the table for those that it has, which are not in a quantifier or a sum. `origins`
      # takes the elements `(seq.nth s i)` that are written so, as `SMT.substitute` gives them, and `written` the terms
      # that are written so, by the terms.
      def self.replaced(subject, table, origins, written)


        found = table[subject]
        if found
          return found
        end
        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return subject
        end
        known = written[subject]
        if known
          return known
        end
        arguments = subject.arguments.map { |argument| replaced(argument, table, origins, written) }
        made = ::Parfe::TypeChecker::SMT.same_terms?(arguments, subject.arguments) ? subject : ::Parfe::TypeChecker::SMT.apply(subject.function, arguments)
        if (subject.function == "seq.nth".freeze || subject.function == "select".freeze) && made != subject
          origins << ([made, subject].freeze)
        end
        written[subject] = made
        made
      end

      # The name of the function of the term, which has `VARIABLE` for the element and as many parameters
      private def function(term, origins, elements, ty, parameters, domain); origins.freeze

        key = [domain, term].freeze
        known = @functions[key]
        if known
          # The term of another comprehension is written with other names, whose elements are of the same types
          widened = known.with(
            elements: ::Parfe::TypeChecker::Types.union([known.elements, elements].freeze), type: ::Parfe::TypeChecker::Types.union([known.type, ty].freeze), origins: (known.origins + origins).uniq.freeze
          )
          @functions[key] = widened
          @named[known.name] = widened
          return (known.name).freeze
        end
        found = ::Parfe::TypeChecker::Maps::Function.new(
          name: "#{domain ? "entries".freeze : "map".freeze}.#{@functions.size}".freeze, body: term, elements: elements, type: ty, origins: origins,
          parameters: parameters, domain: domain
        )
        @functions[key] = found
        @named[found.name] = found
        (found.name).freeze
      end

      # The names with those of the functions whose terms call a function of the names, which are the placeholders of the
      # measures of a group with the functions of the group: each is the name of the function of the same term with the
      # functions of the group. So the comprehensions of the term of a measure that calls itself, whose term calls the
      # measure by its placeholder where it is read, are of the function of the measure in its state.
      def renamed(names)

        all = names.dup
        # A function whose term has another is after it
        @named.values.freeze.each do |function|
          used = ::Hash.new()
          ::Parfe::TypeChecker::SMT.functions(function.body, used)
          unless used.keys.any? { |name| all.key?(name) }
            next
          end
          body = ::Parfe::TypeChecker::Recursions.rename(function.body, all)
          known = @functions[[function.domain, body].freeze]
          if known
            all[function.name] = known.name
            next
          end
          # The elements of the term are those of the one with the placeholders, in their order
          written = ::Hash.new()
          ::Parfe::TypeChecker::Maps.pair_elements(function.body, body, written, ::Hash.new())
          origins = function.origins.map { |element, original| [written[element] || element, original].freeze }
          found = function.with(name: "#{function.domain ? "entries".freeze : "map".freeze}.#{@functions.size}".freeze, body: body, origins: origins)
          @functions[[function.domain, body].freeze] = found
          @named[found.name] = found
          all[function.name] = found.name
        end
        all.dup
      end

      # The elements `(seq.nth s i)` and the values `(select m k)` of the term, which has no quantifier or sum, each with
      # the one in its place in `other`, the term with the functions of other names. `read` has the terms that are read.
      def self.pair_elements(subject, other, found, read)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && other.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        if read.key?(subject)
          return
        end
        read[subject] = true
        if subject.function == "seq.nth".freeze || subject.function == "select".freeze
          found[subject] = other
        end
        subject.arguments.each_with_index do |argument, index|
          opposite = other.arguments[index]
          if opposite
            pair_elements(argument, opposite, found, read)
          end
        end
      end

      # Whether the name is of a function of the comprehensions, which is of the sort `(Seq Value)` to itself
      def function?(name)
        @named.key?(name)
      end

      # The function of the comprehensions of the name, or nil
      def named(name)
        @named[name]
      end

      # What the functions are of the sequences that the assertions apply them to, and of those that this applies them
      # to, as the term of one comprehension can have another, and what the functions of the assertions are of the
      # sequences that the assertions are written with
      def describe(assertions)
        applications = ::Hash.new()
        sequences = ::Hash.new()
        sequences[::Parfe::TypeChecker::SMT.empty_sequence] = true
        # The terms that they are read of
        collected = ::Hash.new()
        sequenced = ::Hash.new()
        assertions.each do |assertion|
          collect(assertion, applications, collected)
          collect_sequences(assertion, sequences, sequenced)
        end
        pending = applications.keys
        described = ::Hash.new()
        used = ::Hash.new()
        # The values of the parameters that each function is applied to
        given = ::Hash.new()
        facts = ::Array.new()
        elements = ::Array.new()
        origins = ::Array.new()
        values = ::Array.new()
        limit = ::Parfe::TypeChecker::Maps::LIMIT
        count = 0
        until pending.empty? || count >= limit

          application = pending.shift
          if application.nil?
            next
          end
          function = @named[application.function]
          sequence = application.arguments[0]
          if described.key?(application) || function.nil? || sequence.nil?
            next
          end
          described[application] = true
          count += 1
          domain = function.domain
          if domain
            origins.concat(function.origins)
            stated = entries_of(application, function, domain, sequence, origins, values)
            facts << stated
            held = ::Hash.new()
            collect(stated, held, ::Hash.new())
            pending.concat(held.keys)
            next
          end
          unless used.key?(function.name)
            used[function.name] = function
            origins.concat(function.origins)
          end
          parameters = application.arguments.drop(1).freeze
          given[[function.name, parameters].freeze] = true
          index = ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::INDEX)
          size = ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [sequence].freeze)
          element = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [sequence, index].freeze)
          mapped = ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [application, index].freeze)
          body = applied(function, element, parameters, origins)
          facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [application].freeze), size)
          facts << ::Parfe::TypeChecker::SMT::Quantifier.new(kind: :forall, variable: index, low: ::Parfe::TypeChecker::SMT.number(0), high: size, body: ::Parfe::TypeChecker::SMT.equality(mapped, body))
          elements << [element, function.elements].freeze
          elements << [mapped, function.type].freeze
          inner = ::Hash.new()
          collect(body, inner, ::Hash.new())
          pending.concat(inner.keys)
        end
        # What the functions are of the sequences that the assertions are written with, and then of the ones that this
        # writes so for a function, for the functions that are applied to what that one is of, as `g` of `(g (f s))`
        consumed = ::Hash.new()
        described.each_key { |application| consume(application, consumed) }
        defined = ::Hash.new()
        places = given.keys.freeze
        rounds = ::Parfe::TypeChecker::Maps::ROUNDS
        round = 0
        first = ::Array.new()
        sequences.each_key { |sequence| first << [sequence, nil].freeze }
        written = (first.freeze).freeze
        until written.empty? || round >= rounds

          added = ::Array.new()
          written.each do |sequence, producer|
            used.each_value do |function|
              unless producer.nil? || consumed.key?([function.name, producer].freeze)
                next
              end
              places.each do |place|
                name, parameters = place
                key = [function.name, sequence, parameters].freeze
                if name != function.name || defined.key?(key) || defined.size >= limit
                  next
                end
                defined[key] = true
                mapped = definition(function, sequence, parameters, origins)
                facts << ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply(function.name, [sequence].freeze + parameters), mapped)
                found = ::Hash.new()
                collect(mapped, found, ::Hash.new())
                found.each_key { |application| consume(application, consumed) }
                parts = ::Hash.new()
                collect_sequences(mapped, parts, ::Hash.new())
                parts.each_key do |part|
                  unless sequences.key?(part)
                    sequences[part] = true
                    added << [part, function.name].freeze
                  end
                end
              end
            end
          end
          written = added.dup.freeze
          round += 1
        end
        ::Parfe::TypeChecker::Maps::Described.new(facts: facts.dup, elements: elements, origins: origins.dup, values: values.dup)
      end

      # What the map of the application is: its value of every key that the query looks up
      private def entries_of(application, function, domain, keys, origins, values)

        key = ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::KEY)
        ::Parfe::TypeChecker::SMT::Quantifier.new(
          kind: :forall, variable: key, low: nil, high: nil, set: ::Parfe::TypeChecker::SMT.every_key,
          body: entry_of(application, function, domain, keys, key, origins, values)
        )
      end

      # What the value of the key is in the map of the application
      private def entry_of(application, function, domain, keys, key, origins, values)

        value = ::Parfe::TypeChecker::SMT.apply("select".freeze, [application, key].freeze)
        values << [value, function.type].freeze
        body = applied(function, key, application.arguments.drop(1).freeze, origins)
        ::Parfe::TypeChecker::SMT.equality(value, ::Parfe::TypeChecker::SMT.condition(::Parfe::TypeChecker::Maps.key_of(domain, keys, key), body, ::Parfe::TypeChecker::SMT.named("v.nil".freeze)))
      end

      # Two maps are equal where their values of every key are: where the two values are not equal, `key`, a new name, is
      # a key whose values in them are not. Where it is `SMT.difference?`, what the comprehensions are of it is said here
      # for those of the two maps, and those of `stated`, the maps that the query says that others are, and not for every
      # one of the query.
      def difference(left, right, stated, key)
        origins = ::Array.new()
        values = ::Array.new()
        first = ::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(left), key].freeze)
        second = ::Parfe::TypeChecker::SMT.apply("select".freeze, [::Parfe::TypeChecker::SMT.map_of(right), key].freeze)
        facts = ::Array.new()
        facts << ::Parfe::TypeChecker::SMT.disjunction([::Parfe::TypeChecker::SMT.equality(left, right), ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(first, second))].freeze)
        if ::Parfe::TypeChecker::SMT.difference?(key.name)
          applications = ::Hash.new()
          read = ::Hash.new()
          collect(left, applications, read)
          collect(right, applications, read)
          stated.each { |map| collect(map, applications, read) }
          applications.keys.freeze.each do |application|
            function = @named[application.function]
            domain = function ? function.domain : nil
            keys = application.arguments[0]
            if function && domain && keys
              facts << entry_of(application, function, domain, keys, key, origins, values)
            end
          end
        end
        ::Parfe::TypeChecker::Maps::Described.new(facts: facts.dup, elements: [].freeze, origins: origins.dup, values: values.dup)
      end

      # That the value is one of the keys that the sequence, the set, or the map gives
      def self.key_of(domain, keys, key)
        case domain
        when :sequence then ::Parfe::TypeChecker::SMT.apply("seq.contains".freeze, [keys, ::Parfe::TypeChecker::SMT.apply("seq.unit".freeze, [key].freeze)].freeze)
        when :set then ::Parfe::TypeChecker::SMT.apply("select".freeze, [keys, key].freeze)
        else ::Parfe::TypeChecker::SMT.negation(::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("select".freeze, [keys, key].freeze), ::Parfe::TypeChecker::SMT.named("v.nil".freeze)))
        end
      end

      # The equalities of the assertions with a map that a comprehension writes, as pairs of the two values, which are
      # maps where they are equal, and the entries of each two frozen hashes, one of which is such a map, as `equalities`.
      # The third of each is whether it is of two frozen hashes.
      def map_equalities(assertions, shallow)
        found = ::Hash.new()
        unless @named.values.any? { |function| !function.domain.nil? }
          return ::Array.new()
        end
        contents = ::Hash.new()
        read = ::Hash.new()
        assertions.each { |assertion| collect_maps(assertion, found, contents, read) }
        values = contents.keys.freeze
        values.each_with_index do |left, index|
          values.drop(index + 1).each do |right|
            if (written_map?(left) || written_map?(right)) && !(shallow && (field_entries?(left) || field_entries?(right)))
              found[[left, right, true].freeze] = true
            end
          end
        end
        found.keys.reject { |left, right, _| nil_value?(left) || nil_value?(right) }
      end

      # The equalities with a map that a comprehension writes in the term, and the entries of its frozen hashes
      # `read` has the terms that are read.
      private def collect_maps(subject, found, contents, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          arguments = subject.arguments
          left = arguments[0]
          right = arguments[1]
          if left && right && !variable?(subject)
            if subject.function == "=".freeze && (written_map?(left) || written_map?(right)) && !own_entries?(left, right)
              found[[left, right, false].freeze] = true
            end
          end
          if left && subject.function == "frozen.Hash".freeze && !variable?(subject)
            contents[left] = true
          end
          arguments.each { |argument| collect_maps(argument, found, contents, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_maps(subject.body, found, contents, read)
        end
      end

      # Whether the value is a map that is written with a comprehension
      private def written_map?(subject)
        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && subject.function == "v.map".freeze
          return false
        end
        used = ::Hash.new()
        ::Parfe::TypeChecker::SMT.functions(subject, used)
        used.keys.any? { |name| entries_function?(name) }
      end

      private def entries_function?(name); name.freeze
        function = @named[name]
        function ? !function.domain.nil? : false
      end

      # Whether the value is the entries of a hash that a function reads, as a field of a `data`
      private def field_entries?(subject)
        state = subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && subject.function == "Hash#entries".freeze ? subject.arguments[0] : nil
        state.is_a?(::Parfe::TypeChecker::SMT::Apply) && state.arguments[0].is_a?(::Parfe::TypeChecker::SMT::Apply)
      end

      # Whether the equality is what a query says of the entries of `(frozen.Hash m)`, which are `m`
      private def own_entries?(left, right)
        state = left.is_a?(::Parfe::TypeChecker::SMT::Apply) ? left.arguments[0] : nil
        hash = state.is_a?(::Parfe::TypeChecker::SMT::Apply) ? state.arguments[0] : nil
        hash.is_a?(::Parfe::TypeChecker::SMT::Apply) && hash.function == "frozen.Hash".freeze && hash.arguments[0] == right
      end

      # The equalities of the assertions with a comprehension, as pairs of the two values, which are sequences where
      # they are equal. Two frozen arrays are compared by their elements, one of which is a comprehension, but an array
      # that a field has, which the assertions say the elements of only, is not where it is `shallow`.
      def equalities(assertions, shallow)
        found = ::Hash.new()
        contents = ::Hash.new()
        # The terms that they are read of
        compared = ::Hash.new()
        read = ::Hash.new()
        assertions.each do |assertion|
          collect_equalities(assertion, found, compared)
          collect_contents(assertion, contents, read)
        end
        values = contents.keys.freeze
        values.each_with_index do |left, index|
          values.drop(index + 1).each do |right|
            if (comprehension?(left) || comprehension?(right)) && !(shallow && (field_elements?(left) || field_elements?(right)))
              found[[left, right].freeze] = true
            end
          end
        end
        pair_parts(assertions, found)
        # A comparison with nil is not one of two sequences
        found.keys.reject { |left, right| nil_value?(left) || nil_value?(right) }
      end

      private def nil_value?(subject)
        subject.is_a?(::Parfe::TypeChecker::SMT::Name) && subject.name == "v.nil".freeze
      end

      # The parts of the sequences that are written as others joined, in the same place of as many: two such sequences
      # are equal where those are, which Z3 finds sooner than that they have the same elements, as `s + [x]` is
      # `[line(e) | e ∈ entries] + [x]` where `s` is the lines
      private def pair_parts(assertions, found)

        joined = ::Hash.new()
        read = ::Hash.new()
        assertions.each { |assertion| collect_joined(assertion, joined, read) }
        written = joined.keys.freeze
        written.each do |described|
          if described.arguments.any? { |part| part.is_a?(::Parfe::TypeChecker::SMT::Apply) && @named.key?(part.function) }
            written.each do |other|
              if other.arguments.size == described.arguments.size
                described.arguments.each_with_index do |part, index|
                  opposite = other.arguments.fetch(index)
                  if part.is_a?(::Parfe::TypeChecker::SMT::Apply) && @named.key?(part.function) && opposite.is_a?(::Parfe::TypeChecker::SMT::Apply) && opposite.function == "seq.of".freeze
                    found[[opposite.arguments.fetch(0), ::Parfe::TypeChecker::SMT.sequence(part)].freeze] = true
                  end
                end
              end
            end
          end
        end
      end

      # The sequences that are written as others joined in the term
      # `read` has the terms that are read.
      private def collect_joined(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          if subject.function == "seq.++".freeze && !variable?(subject)
            found[subject] = true
          end
          subject.arguments.each { |argument| collect_joined(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_joined(subject.body, found, read)
        end
      end

      # The quantifier that says that the two sequences, of the sort `(Seq Value)`, have the same elements
      def self.same_elements(first, second)
        index = ::Parfe::TypeChecker::SMT.named(::Parfe::TypeChecker::Maps::INDEX)
        same = ::Parfe::TypeChecker::SMT.equality(::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [first, index].freeze), ::Parfe::TypeChecker::SMT.apply("seq.nth".freeze, [second, index].freeze))
        ::Parfe::TypeChecker::SMT::Quantifier.new(kind: :forall, variable: index, low: ::Parfe::TypeChecker::SMT.number(0), high: ::Parfe::TypeChecker::SMT.apply("seq.len".freeze, [first].freeze), body: same)
      end

      # The applications of the functions in the term, without those that have the variable of a
      # quantifier or of a sum, which a query does not say anything of
      # `read` has the terms that are read.
      private def collect(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          if @named.key?(subject.function) && !variable?(subject)
            found[subject] = true
          end
          subject.arguments.each { |argument| collect(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          if low
            collect(low, found, read)
          end
          if high
            collect(high, found, read)
          end
          if set
            collect(set, found, read)
          end
          collect(subject.body, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect(subject.sequence, found, read)
          collect(subject.body, found, read)
        end
      end

      # What the function is of the sequence, which is written with its elements or its parts
      private def definition(function, sequence, values, origins); values.freeze

        unless sequence.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return ::Parfe::TypeChecker::SMT.empty_sequence
        end
        if sequence.function == "seq.unit".freeze
          return ::Parfe::TypeChecker::SMT.apply("seq.unit".freeze, [applied(function, sequence.arguments.fetch(0), values, origins)].freeze)
        end
        ::Parfe::TypeChecker::SMT.apply("seq.++".freeze, sequence.arguments.map { |part| ::Parfe::TypeChecker::SMT.apply(function.name, [part].freeze + values) })
      end

      # The term of the function of the element, with the values of its parameters
      private def applied(function, element, values, origins); values.freeze

        body = ::Parfe::TypeChecker::SMT.substitute(function.body, ::Parfe::TypeChecker::Maps::VARIABLE, element, origins)
        values.each_with_index { |value, index| body = ::Parfe::TypeChecker::SMT.substitute(body, "#{::Parfe::TypeChecker::Maps::PARAMETER}#{index}", value, origins) }
        body
      end

      # Takes the function of the application as one that is applied to what another function is of, when it is: the
      # pairs are of the function and the one that it is applied to what it is of
      private def consume(application, consumed)

        sequence = application.arguments[0]
        if sequence.is_a?(::Parfe::TypeChecker::SMT::Apply) && @named.key?(sequence.function)
          consumed[[application.function, sequence.function].freeze] = true
        end
      end

      # The sequences in the term that are written with their elements or their parts, without those
      # that have the variable of a quantifier or of a sum
      # `read` has the terms that are read.
      private def collect_sequences(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          if (subject.function == "seq.unit".freeze || (subject.function == "seq.++".freeze && subject.arguments.size > 1)) && !variable?(subject)
            found[subject] = true
          end
          subject.arguments.each { |argument| collect_sequences(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          if low
            collect_sequences(low, found, read)
          end
          if high
            collect_sequences(high, found, read)
          end
          if set
            collect_sequences(set, found, read)
          end
          collect_sequences(subject.body, found, read)
        when ::Parfe::TypeChecker::SMT::Sum
          collect_sequences(subject.sequence, found, read)
          collect_sequences(subject.body, found, read)
        end
      end

      # `read` has the terms that are read.
      private def collect_equalities(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          arguments = subject.arguments
          left = arguments[0]
          right = arguments[1]
          if subject.function == "=".freeze && arguments.size == 2 && left && right && (comprehension?(left) || comprehension?(right)) && !variable?(subject) && !own_elements?(left, right)
            found[[left, right].freeze] = true
          end
          arguments.each { |argument| collect_equalities(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_equalities(subject.body, found, read)
        end
      end

      # Whether the value is the elements of an array that a function reads, as a field of a `data`
      private def field_elements?(subject)
        state = subject.arguments[0]
        subject.function == "Array#elements".freeze && state.is_a?(::Parfe::TypeChecker::SMT::Apply) && state.arguments[0].is_a?(::Parfe::TypeChecker::SMT::Apply)
      end

      # Whether the equality is what a query says of the elements of `(frozen.Array s)`, which are `s`
      private def own_elements?(left, right)
        state = left.is_a?(::Parfe::TypeChecker::SMT::Apply) ? left.arguments[0] : nil
        array = state.is_a?(::Parfe::TypeChecker::SMT::Apply) ? state.arguments[0] : nil
        array.is_a?(::Parfe::TypeChecker::SMT::Apply) && array.function == "frozen.Array".freeze && array.arguments[0] == right
      end

      # The elements of the values `(frozen.Array s)` in the term
      # `read` has the terms that are read.
      private def collect_contents(subject, found, read)


        case subject
        when ::Parfe::TypeChecker::SMT::Apply
          if read.key?(subject)
            return
          end
          read[subject] = true
          elements = subject.arguments[0]
          if subject.function == "frozen.Array".freeze && elements.is_a?(::Parfe::TypeChecker::SMT::Apply) && !variable?(subject)
            found[elements] = true
          end
          subject.arguments.each { |argument| collect_contents(argument, found, read) }
        when ::Parfe::TypeChecker::SMT::Quantifier
          collect_contents(subject.body, found, read)
        end
      end

      # Whether the value is a sequence that is written with a comprehension, as `(v.seq (seq.++ (map.0 s) t))`
      private def comprehension?(subject)
        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && subject.function == "v.seq".freeze
          return false
        end
        used = ::Hash.new()
        ::Parfe::TypeChecker::SMT.functions(subject, used)
        used.keys.any? { |name| @named.key?(name) }
      end

      # Whether the term has the variable of a quantifier or of a sum, which `Verifier` names `?0`, `?1`, and so on
      private def variable?(subject)
        ::Parfe::TypeChecker::SMT.bound?(subject)
      end
    end
  end
end
