# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # The terms of SMT-LIB that the checker gives Z3. A formula is a term of the sort `Bool`, and the values of Ruby are
    # of the sort `Value`. An integer is the `Value` of `(v.int n)`, whose number `(int.of x)` is of the sort `Int`, and
    # a sequence of the specifications is the `Value` of `(v.seq s)`, whose elements `(seq.of x)` are of the sort
    # `(Seq Value)`. A text of the specifications is the `Value` of `(v.text t)`, whose characters `(text.of x)` are of
    # the sort `String`, and a map is the `Value` of `(v.map a)`, whose values `(map.of x)` are of the sort
    # `(Array Value Value)`. A set is the `Value` of `(v.set a)`, whose members `(set.of x)` are of the sort
    # `(Array Value Bool)`.
    #
    # A term is a `Name`, an `Apply`, a `Number`, a `Characters`, a `Quantifier`, or a `Sum`.
    module SMT
      # A term of SMT-LIB


      # A symbol, of any name: `quote` writes it as a symbol of SMT-LIB
      ::Parfe::TypeChecker::SMT::Name = ::Data.define(:name); class ::Parfe::TypeChecker::SMT::Name; def initialize(name:) = super(name: name.freeze)
        def to_s
          ::Parfe::TypeChecker::SMT.text_of_term(self)
        end
      end

      # `(f a b)`. An application is compared by what it is written with, and is a key of the hashes of the terms that
      # a query has in many places, each of which is the same term wherever it is: `digest`, the hash of the function
      # and of the arguments, is computed where it is made, and is compared first, so that a hash finds it without
      # reading the terms in it.
      #
      # A term is a graph: the argument of a measure is one object in all the places where its term has it, so a term of
      # a few hundred applications can have more places for them than can be walked, and be written with more characters
      # than can be kept. So what reads a term reads an application once, and not where it is again: a walk takes a
      # table of those that it has read, and a table of terms is by the terms, and not by what they are written with.
      # `bound` is whether it has a variable, `quantified` whether it has a quantifier, and `summed` whether it has a
      # sum, which are computed where it is made too.
      ::Parfe::TypeChecker::SMT::Apply = ::Data.define(:digest, :function, :arguments, :bound, :quantified, :summed); class ::Parfe::TypeChecker::SMT::Apply; def initialize(digest:, function:, arguments:, bound:, quantified:, summed:) = super(digest: digest, function: function.freeze, arguments: arguments.freeze, bound: bound, quantified: quantified, summed: summed)









        def self.of(function, arguments); function.freeze; arguments.freeze
          digest = [function.hash, arguments.map { |argument| argument.hash }.hash].freeze.hash
          bound = false
          quantified = false
          summed = false
          arguments.each do |argument|
            if argument.is_a?(::Parfe::TypeChecker::SMT::Apply)
              bound ||= argument.bound
              quantified ||= argument.quantified
              summed ||= argument.summed
            elsif argument.is_a?(::Parfe::TypeChecker::SMT::Name)
              bound ||= argument.name.start_with?("?".freeze)
            elsif argument.is_a?(::Parfe::TypeChecker::SMT::Quantifier) || argument.is_a?(::Parfe::TypeChecker::SMT::Sum)
              bound ||= ::Parfe::TypeChecker::SMT.bound?(argument)
              quantified ||= ::Parfe::TypeChecker::SMT.quantified?(argument)
              summed ||= ::Parfe::TypeChecker::SMT.summed?(argument)
            end
          end
          ::Parfe::TypeChecker::SMT::Apply.new(digest: digest, function: function, arguments: arguments, bound: bound, quantified: quantified, summed: summed)
        end

        def hash
          digest
        end

        def ==(other)
          case other
          when ::Parfe::TypeChecker::SMT::Apply
            equal?(other) || (digest == other.digest && function == other.function &&
              (::Parfe::TypeChecker::SMT.same_terms?(arguments, other.arguments) || ::Parfe::TypeChecker::SMT.same?(self, other, ::Hash.new())))
          else
            false
          end
        end

        def eql?(other)
          self == other
        end

        def to_s
          ::Parfe::TypeChecker::SMT.text_of_term(self)
        end
      end

      # A number of the sort `Int`
      ::Parfe::TypeChecker::SMT::Number = ::Data.define(:value); class ::Parfe::TypeChecker::SMT::Number
        def to_s
          ::Parfe::TypeChecker::SMT.text_of_term(self)
        end
      end

      # The characters of a text, of the sort `String`, as a literal of SMT-LIB: `"` is written twice, and `\` and the
      # characters that are not printable ones of ASCII as `\u{…}` with their numbers, so that the literal is on one
      # line, of ASCII, and Z3 reads no escape that the text does not have
      ::Parfe::TypeChecker::SMT::Characters = ::Data.define(:value); class ::Parfe::TypeChecker::SMT::Characters; def initialize(value:) = super(value: value.freeze)
        def to_s
          ::Parfe::TypeChecker::SMT.text_of_term(self)
        end
      end

      # `∀ i. low ≤ i < high ⇒ body` and `∃ i. low ≤ i < high ∧ body`, of the numbers between the two. `kind` is
      # `:forall` or `:exists`, and `variable` is the `Name` of the number in `body`, which is of the sort `Int`. Of a
      # set, `set` is its members, of the sort `(Array Value Bool)`, and the variable is of the sort `Value`, without
      # `low` and `high`: `∀ x. (select set x) ⇒ body`. A query is written without it, with the numbers and the values
      # that it has for the variable, so Z3 does not read it. Of every value, whose variable is of the sort `Value`, it
      # has no `low`, `high`, or `set`: `body` says of which values it is.
      ::Parfe::TypeChecker::SMT::Quantifier = ::Data.define(:kind, :variable, :low, :high, :body, :set); class ::Parfe::TypeChecker::SMT::Quantifier; def initialize(kind:, variable:, low: nil, high: nil, body:, set: nil) = super(kind: kind, variable: variable, low: low, high: high, body: body, set: set)








        # Whether it is of every value
        def every?
          low.nil? && high.nil? && set.nil?
        end

        def to_s
          ::Parfe::TypeChecker::SMT.text_of_term(self)
        end
      end

      # `Σ x ∈ s. t`: the numbers `body`, of the sort `Int`, of the elements of `sequence`, of the sort `(Seq Value)`,
      # added up, which is of the sort `Int`. `variable` is the `Name` of the element in `body`, which is of the sort
      # `Value`. A query is written without it, with a function of the sequences for `body`, so Z3 does not read it.
      ::Parfe::TypeChecker::SMT::Sum = ::Data.define(:variable, :sequence, :body); class ::Parfe::TypeChecker::SMT::Sum
        def to_s
          ::Parfe::TypeChecker::SMT.text_of_term(self)
        end
      end

      # Whether the two are written the same. `read` has the applications that are found to be, by their digests, each
      # with the one of the other term: two terms that are made apart have the same applications in many places. It walks
      # the terms to their ends, which is not proved, as a hash is taken to call `eql?` of every class, which calls it.
      def self.same?(left, right, read)


        case left
        when nil
          right.nil?
        when ::Parfe::TypeChecker::SMT::Name
          right.is_a?(::Parfe::TypeChecker::SMT::Name) && left.name == right.name
        when ::Parfe::TypeChecker::SMT::Number
          right.is_a?(::Parfe::TypeChecker::SMT::Number) && left.value == right.value
        when ::Parfe::TypeChecker::SMT::Characters
          right.is_a?(::Parfe::TypeChecker::SMT::Characters) && left.value == right.value
        when ::Parfe::TypeChecker::SMT::Quantifier
          right.is_a?(::Parfe::TypeChecker::SMT::Quantifier) && left.kind == right.kind && left.variable.name == right.variable.name &&
            same?(left.low, right.low, read) && same?(left.high, right.high, read) && same?(left.set, right.set, read) &&
            same?(left.body, right.body, read)
        when ::Parfe::TypeChecker::SMT::Sum
          right.is_a?(::Parfe::TypeChecker::SMT::Sum) && left.variable.name == right.variable.name && same?(left.sequence, right.sequence, read) &&
            same?(left.body, right.body, read)
        when ::Parfe::TypeChecker::SMT::Apply
          if left.equal?(right)
            return true
          end
          unless right.is_a?(::Parfe::TypeChecker::SMT::Apply) && left.digest == right.digest && left.function == right.function && left.arguments.size == right.arguments.size
            return false
          end
          known = read[left.digest]
          if known
            first, second = known
            if first.equal?(left) && second.equal?(right)
              return true
            end
          end
          index = 0
          nested = false
          left.arguments.each do |argument|
            unless same?(argument, right.arguments[index], read)
              return false
            end
            nested ||= argument.is_a?(::Parfe::TypeChecker::SMT::Apply)
            index += 1
          end
          read[left.digest] = [left, right].freeze if nested
          true
        end
      end

      # Whether the terms are the objects of the others
      def self.same_terms?(terms, others)
        unless terms.size == others.size
          return false
        end
        index = 0
        while index < terms.size

          unless terms.fetch(index).equal?(others.fetch(index))
            return false
          end
          index += 1
        end
        true
      end

      # The text of the term in SMT-LIB: the text of an application has the texts of its arguments. A quantifier and a
      # sum are written as `to_s` shows them, which a query does not have.
      def self.text_of_term(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Name
          quote(subject.name).dup
        when ::Parfe::TypeChecker::SMT::Number
          value = subject.value
          value < 0 ? "(- #{-value})" : value.to_s
        when ::Parfe::TypeChecker::SMT::Characters
          characters_text(subject.value)
        when ::Parfe::TypeChecker::SMT::Apply
          # A function without arguments is written as a name, as `data.top` of a value of a `data` without fields
          if subject.arguments.empty?
            return quote(subject.function).dup
          end
          text = "(#{quote(subject.function)}"
          subject.arguments.each do |argument|
            text << " ".freeze
            text << text_of_term(argument)
          end
          text << ")".freeze
          text
        when ::Parfe::TypeChecker::SMT::Quantifier
          text = "(#{subject.kind} #{text_of_term(subject.variable)} "
          set = subject.set
          low = subject.low
          high = subject.high
          if set
            text << text_of_term(set)
          else
            if low
              text << text_of_term(low)
            end
            text << " ".freeze
            if high
              text << text_of_term(high)
            end
          end
          text << " ".freeze
          text << text_of_term(subject.body)
          text << ")".freeze
          text
        when ::Parfe::TypeChecker::SMT::Sum
          "(sum #{text_of_term(subject.variable)} #{text_of_term(subject.sequence)} #{text_of_term(subject.body)})"
        else
          "".freeze.dup
        end
      end

      # Adds the term to the text, as `to_s` writes it
      def self.write(subject, text)

        text << text_of_term(subject)
      end

      # The characters as a literal of SMT-LIB: `"` is written twice, and `\` and the characters that are not printable
      # ones of ASCII as `\u{…}` with their numbers, so that the literal is on one line, of ASCII, and Z3 reads no
      # escape that the text does not have
      def self.characters_text(value)
        text = "\"".freeze.dup
        value.each_char do |character|
          number = character.ord
          if character == "\"".freeze
            text << "\"\"".freeze
          elsif number < 32 || number > 126 || character == "\\".freeze
            text << "\\u{".freeze
            text << number.to_s(16)
            text << "}".freeze
          else
            text << character
          end
        end
        text << "\"".freeze
        text
      end

      # The text of the term, where an application that is in it more than once is written once, with a name in `let`:
      # a query has the same terms in many places, as the arguments of a measure in its term
      def self.shared_text(subject)
        counts = ::Hash.new()
        order = ::Array.new()
        count_terms(subject, counts, order)
        shared = order.select { |term| counts.fetch(term) > 1 && term.arguments.any? { |argument| argument.is_a?(::Parfe::TypeChecker::SMT::Apply) } }
        names = ::Hash.new()
        text = "".freeze.dup
        index = 0
        while index < shared.size

          term = shared.fetch(index)
          name = "|shared #{index}|".freeze
          text << "(let ((".freeze
          text << name
          text << " ".freeze
          write_named(term, text, names)
          text << ")) ".freeze
          names[term] = name
          index += 1
        end
        write_named(subject, text, names)
        text << (")".freeze * shared.size)
        text.dup
      end

      # The applications in the term, after those in their arguments, with how many times each is in it
      def self.count_terms(subject, counts, order)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          return
        end
        count = counts[subject]
        if count
          counts[subject] = count + 1
          return
        end
        counts[subject] = 1
        subject.arguments.each { |argument| count_terms(argument, counts, order) }
        order << subject
      end

      # Adds the term to the text, with the names of the terms that have them
      def self.write_named(subject, text, names)


        unless subject.is_a?(::Parfe::TypeChecker::SMT::Apply)
          write(subject, text)
          return
        end
        name = names[subject]
        if name
          text << name
          return
        end
        if subject.arguments.empty?
          text << quote(subject.function)
          return
        end
        text << "(".freeze
        text << quote(subject.function)
        subject.arguments.each do |argument|
          text << " ".freeze
          write_named(argument, text, names)
        end
        text << ")".freeze
      end

      # The symbol of SMT-LIB of the name, which is in `| |` when it is not a simple symbol. Different names are
      # different symbols, and a symbol is on one line, as the answers of Z3 are read by the line.
      def self.quote(name)
        escaped = escape(name)
        escaped.match?(/\A[A-Za-z~!@$%^&*_+=<>.?\/-][A-Za-z0-9~!@$%^&*_+=<>.?\/-]*\z/) ? escaped : "|#{escaped}|"
      end

      # The name with `%` and two hexadecimal digits for each byte that a symbol in `| |` cannot have: `|`, `\`, and
      # what is not a printable character of ASCII, as a line break. `%` is written so too, to tell it from them.
      def self.escape(name)
        if name.match?(/\A[ -$&-\[\]-{}~]*\z/)
          return name
        end
        parts = name.bytes.map do |byte|
          plain = 32 <= byte && byte <= 126 && byte != 37 && byte != 92 && byte != 124
          plain ? byte.chr : "%#{byte.to_s(16).upcase.rjust(2, "0".freeze)}"
        end
        parts.join
      end

      # `name` of a module is its name, which `named` does not take the place of
      def self.named(name); name.freeze
        ::Parfe::TypeChecker::SMT::Name.new(name: name)
      end

      def self.apply(function, arguments); function.freeze; arguments.freeze
        ::Parfe::TypeChecker::SMT::Apply.of(function, arguments)
      end

      def self.number(value)
        ::Parfe::TypeChecker::SMT::Number.new(value: value)
      end

      # The `Value` of the number
      def self.integer(number)
        apply("v.int".freeze, [number].freeze)
      end

      # The number of the `Value`, which is an integer
      def self.number_of(value)
        if value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function == "v.int".freeze
          return value.arguments.fetch(0)
        end
        apply("int.of".freeze, [value].freeze)
      end

      # The `Value` of the sequence, which is of the sort `(Seq Value)`
      def self.sequence(elements)
        apply("v.seq".freeze, [elements].freeze)
      end

      # The sequence of the `Value`, which is a sequence
      def self.sequence_of(value)
        if value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function == "v.seq".freeze
          return value.arguments.fetch(0)
        end
        apply("seq.of".freeze, [value].freeze)
      end

      # The characters of a text that is written
      def self.characters(value); value.freeze
        ::Parfe::TypeChecker::SMT::Characters.new(value: value)
      end

      # The `Value` of the text, whose characters are of the sort `String`
      def self.text(characters)
        apply("v.text".freeze, [characters].freeze)
      end

      # The characters of the `Value`, which is a text
      def self.text_of(value)
        if value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function == "v.text".freeze
          return value.arguments.fetch(0)
        end
        apply("text.of".freeze, [value].freeze)
      end

      # The sequence without elements
      def self.empty_sequence
        named("seq.none".freeze)
      end

      # The `Value` of the map, which is of the sort `(Array Value Value)`, of `v.nil` where it has no key
      def self.map(array)
        apply("v.map".freeze, [array].freeze)
      end

      # The array of the `Value`, which is a map
      def self.map_of(value)
        if value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function == "v.map".freeze
          return value.arguments.fetch(0)
        end
        apply("map.of".freeze, [value].freeze)
      end

      # The map without keys
      def self.empty_map
        named("map.none".freeze)
      end

      # The `Value` of the set, which is of the sort `(Array Value Bool)`, true of its members
      def self.set(members)
        apply("v.set".freeze, [members].freeze)
      end

      # The members of the `Value`, which is a set
      def self.set_of(value)
        if value.is_a?(::Parfe::TypeChecker::SMT::Apply) && value.function == "v.set".freeze
          return value.arguments.fetch(0)
        end
        apply("set.of".freeze, [value].freeze)
      end

      # The set without members
      def self.empty_set
        named("set.none".freeze)
      end

      # Whether the name is of a key whose values in two maps are not equal, where the maps are not
      def self.difference?(name)
        name.start_with?("differs.".freeze)
      end

      # The set of a quantifier of every value that a query looks up in a set or a map, which has all of them
      def self.every_key
        named("set.every".freeze)
      end

      def self.truth
        named("true".freeze)
      end

      def self.falsity
        named("false".freeze)
      end

      def self.true?(subject)
        subject.is_a?(::Parfe::TypeChecker::SMT::Name) && subject.name == "true".freeze
      end

      def self.false?(subject)
        subject.is_a?(::Parfe::TypeChecker::SMT::Name) && subject.name == "false".freeze
      end

      # `(and a b)`, without `true`
      def self.conjunction(terms)
        operands = terms.flat_map { |operand| operand.is_a?(::Parfe::TypeChecker::SMT::Apply) && operand.function == "and".freeze ? operand.arguments : [operand].freeze }.reject { |operand| true?(operand) }
        if operands.any? { |operand| false?(operand) }
          return falsity
        end
        case operands.size
        when 0
          truth
        when 1
          operands.fetch(0)
        else
          apply("and".freeze, operands)
        end
      end

      # The terms that `(and a b)` joins, or the term itself
      def self.conjuncts(joined)
        joined.is_a?(::Parfe::TypeChecker::SMT::Apply) && joined.function == "and".freeze ? joined.arguments.dup : [joined].freeze.dup
      end

      # `(or a b)`, without `false`
      def self.disjunction(terms)
        operands = terms.flat_map { |operand| operand.is_a?(::Parfe::TypeChecker::SMT::Apply) && operand.function == "or".freeze ? operand.arguments : [operand].freeze }.reject { |operand| false?(operand) }
        if operands.any? { |operand| true?(operand) }
          return truth
        end
        case operands.size
        when 0
          falsity
        when 1
          operands.fetch(0)
        else
          apply("or".freeze, operands)
        end
      end

      def self.negation(subject)
        if true?(subject)
          return falsity
        end
        if false?(subject)
          return truth
        end
        if subject.is_a?(::Parfe::TypeChecker::SMT::Apply) && subject.function == "not".freeze
          return subject.arguments.fetch(0)
        end
        apply("not".freeze, [subject].freeze)
      end

      def self.implication(premise, conclusion)
        disjunction([negation(premise), conclusion].freeze)
      end

      def self.equality(left, right)
        left == right ? truth : apply("=".freeze, [left, right].freeze)
      end

      def self.condition(test, then_term, else_term)
        apply("ite".freeze, [test, then_term, else_term].freeze)
      end

      # The names in the term
      def self.names(subject, found)

        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        survey.add(subject)
        survey.names.each_key { |name| found[name] = true }
      end

      # The functions in the term
      def self.functions(subject, found)

        survey = ::Parfe::TypeChecker::SMT::Survey.new()
        survey.add(subject)
        survey.functions.each_key { |function| found[function] = true }
      end

      # Whether the term has a variable of a quantifier, of a sum, or of the term of a function, whose names begin with
      # `?`, as `Verifier` and `Recursions` name them
      def self.bound?(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Name
          subject.name.start_with?("?".freeze)
        when ::Parfe::TypeChecker::SMT::Apply
          subject.bound
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          (low ? bound?(low) : false) || (high ? bound?(high) : false) || (set ? bound?(set) : false) || bound?(subject.body)
        when ::Parfe::TypeChecker::SMT::Sum
          bound?(subject.sequence) || bound?(subject.body)
        else
          false
        end
      end

      # Whether the term has a quantifier
      def self.quantified?(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Quantifier
          true
        when ::Parfe::TypeChecker::SMT::Apply
          subject.quantified
        when ::Parfe::TypeChecker::SMT::Sum
          quantified?(subject.sequence) || quantified?(subject.body)
        else
          false
        end
      end

      # Whether the term has a quantifier of every value
      def self.chosen?(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Quantifier
          subject.every? || chosen?(subject.body)
        when ::Parfe::TypeChecker::SMT::Apply
          subject.quantified && subject.arguments.any? { |argument| chosen?(argument) }
        else
          false
        end
      end

      # Whether the term has a sum
      def self.summed?(subject)

        case subject
        when ::Parfe::TypeChecker::SMT::Sum
          true
        when ::Parfe::TypeChecker::SMT::Apply
          subject.summed
        when ::Parfe::TypeChecker::SMT::Quantifier
          low = subject.low
          high = subject.high
          set = subject.set
          (low ? summed?(low) : false) || (high ? summed?(high) : false) || (set ? summed?(set) : false) || summed?(subject.body)
        else
          false
        end
      end

      # The names and the functions in the terms of a query, as `names` and `functions` find them, and the applications
      # in the terms, outside the quantifiers and the sums, each once, in the order that the terms have them first, an
      # application before those in its arguments. A query has the same terms in many places, and a walk of each of
      # its assertions reads a term as many times: this reads it once, and not again where another term has it.
      class Survey



        # The applications that are read, outside the quantifiers and the sums, and in them only



        def initialize
          @names = ::Hash.new()
          @functions = ::Hash.new()
          @applications = ::Array.new()
          @listed = ::Hash.new()
          @bound = ::Hash.new()
        end

        # Reads the term, after those that are read
        def add(subject)

          read(subject, false)
        end

        def names
          @names
        end

        def functions
          @functions
        end

        def applications
          @applications.dup
        end

        # `inside` is whether the term is in a quantifier or a sum
        private def read(subject, inside)


          case subject
          when ::Parfe::TypeChecker::SMT::Name
            @names[subject.name] = true
          when ::Parfe::TypeChecker::SMT::Apply
            # A term that a hash has leaves its size as it was
            if inside
              known = @bound.size
              if @listed.key?(subject)
                return
              end
              @bound[subject] = true
              if @bound.size == known
                return
              end
            else
              known = @listed.size
              @listed[subject] = true
              if @listed.size == known
                return
              end
              @applications << subject
            end
            @functions[subject.function] = true
            subject.arguments.each { |argument| read(argument, inside) }
          when ::Parfe::TypeChecker::SMT::Quantifier
            low = subject.low
            high = subject.high
            set = subject.set
            if low
              read(low, true)
            end
            if high
              read(high, true)
            end
            if set
              read(set, true)
            end
            read(subject.body, true)
          when ::Parfe::TypeChecker::SMT::Sum
            read(subject.sequence, true)
            read(subject.body, true)
          end
        end
      end

      # The term with `value` for the variable of a quantifier or of a sum, which is a name that begins with `?`.
      # `origins` takes the elements `(seq.nth s i)` that are written so, as pairs of the two terms: the new one and the
      # one it is written for.
      def self.substitute(subject, variable, value, origins)

        replaced(subject, variable, value, origins, ::Hash.new())
      end

      # `written` has the terms that are written so, by the terms. A term without variables is itself.
      private_class_method def self.replaced(subject, variable, value, origins, written)


        case subject
        when ::Parfe::TypeChecker::SMT::Name
          subject.name == variable ? value : subject
        when ::Parfe::TypeChecker::SMT::Apply
          unless subject.bound
            return subject
          end
          found = written[subject]
          if found
            return found
          end
          arguments = subject.arguments.map { |argument| replaced(argument, variable, value, origins, written) }
          if same_terms?(arguments, subject.arguments)
            written[subject] = subject
            return subject
          end
          made = apply(subject.function, arguments)
          if (subject.function == "seq.nth".freeze || subject.function == "select".freeze) && made != subject
            origins << ([made, subject].freeze)
          end
          written[subject] = made
          made
        when ::Parfe::TypeChecker::SMT::Quantifier
          # The variable of a quantifier is its own in its body, and not in its ends
          low = subject.low
          high = subject.high
          set = subject.set
          low_term = low ? replaced(low, variable, value, origins, written) : nil
          high_term = high ? replaced(high, variable, value, origins, written) : nil
          set_term = set ? replaced(set, variable, value, origins, written) : nil
          body = subject.variable.name == variable ? subject.body : replaced(subject.body, variable, value, origins, written)
          subject.with(low: low_term, high: high_term, set: set_term, body: body)
        when ::Parfe::TypeChecker::SMT::Sum
          sequence = replaced(subject.sequence, variable, value, origins, written)
          body = subject.variable.name == variable ? subject.body : replaced(subject.body, variable, value, origins, written)
          subject.with(sequence: sequence, body: body)
        else
          subject
        end
      end

      # What Z3 answers to `(check-sat)`, and the values of the terms asked when it is `:sat`. It is `:rejected` when
      # Z3 answers another thing to the query, as an error of a command, and `:failed` when Z3 does not run: `message`
      # has what it answers, or why it does not run. `values` are by the texts that are asked, and `term_values` those of
      # the terms of the query, by the terms, where the verifier asks it.
      ::Parfe::TypeChecker::SMT::Answer = ::Data.define(:status, :values, :term_values, :message); class ::Parfe::TypeChecker::SMT::Answer; def initialize(status:, values:, term_values: {}.freeze, message: nil) = super(status: status, values: values.freeze, term_values: term_values.freeze, message: message.freeze)





      end

      # `z3 -in`, which starts at the first query and runs until `close`. A query is between `(push 1)` and `(pop 1)`,
      # so that it does not see the others. Z3 answers the easy ones at once so, and takes several times as long for a
      # hard one, as the counterexample of a proof over sequences, after the queries before it as it takes for it at
      # the start. So a query that it does not answer with `LIMIT` of its resources, which it counts the same on every
      # machine, is given to it again after `(reset)`, as at the start: first without `(push 1)`, with that limit, as a
      # problem of its own, which Z3 simplifies before it solves it, as it does not the assertions after `(push 1)`, so
      # that it answers some that it does not answer after `(push 1)`, as a proof of the text of a string. Then it is
      # given with other seeds, in both ways, each with a shorter limit: whether Z3 finds a proof of the parts of
      # sequences or of texts, as `t.first(i + 1) = t.first(i) + t[i]`, depends on what it tries first, and it finds in a
      # tenth of a second with one of a few seeds what it does not find in ten seconds with another. The last time it is
      # given after `(push 1)` with no limit but the time, as a large query needs more than the limit. When Z3 cannot
      # start, or stops, the queries after it fail without it.
      class Solver



        # `(reset)` keeps the seed, and `:random-seed`, the option of SMT-LIB, does not change it
        OPTIONS = "(set-option :produce-models true)\n(set-option :smt.random_seed 0)\n(set-option :timeout 10000)\n".freeze

        # The resources of Z3, as its `rlimit` counts them, for a query after the others: about a third of a second
        LIMIT = 2_000_000

        # The resources of Z3 for a query that is asked again with more assertions where it does not answer, and for one
        # that is given with another seed: half of the proofs that a seed finds at all are found with it
        SHORT_LIMIT = 1_000_000

        # The other seeds that a query is given with
        SEEDS = 6

        # What `z3 --version` prints, as `Z3 version 4.13.0 - 64 bit`, or nil when Z3 does not run
        def self.version
          text = ::IO.popen(["z3".freeze, "--version".freeze].freeze, err: ::File::NULL) { |io| io.read }
          text.start_with?("Z3 version".freeze) ? text.strip : nil
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ::Kernel.raise; rescue ::IOError, ::SystemCallError
          nil
        end

        def initialize(limit: ::Parfe::TypeChecker::SMT::Solver::LIMIT)
          @limit = limit
          @pipe = ::Parfe::Shared::Pipe.new(["z3".freeze, "-in".freeze].freeze, ::Parfe::TypeChecker::SMT::Solver::OPTIONS)
        end

        # Whether the commands, the declarations and the assertions, are satisfiable, with the values of the terms,
        # written in SMT-LIB, when they are. Z3 is given the commands again, after `(reset)`, where it does not answer
        # within the limit of its resources, and where the caller is `patient`, with the other seeds, and then once more
        # without the limit, for the ten seconds of its timeout: one that only tries whether Z3 shows something, and goes
        # on without it where Z3 does not, is not patient, so what it finds is the same on a slower machine.
        def check(commands, terms, patient = true)
          problem = "#{commands.join("\n".freeze)}\n"
          start = "(reset)\n#{::Parfe::TypeChecker::SMT::Solver::OPTIONS}"
          first = answers_to("(push 1)\n#{problem}", @limit)
          unless first
            return failed
          end
          lines = first
          status = status_of(lines)
          again = status == :unknown
          if again
            second = answers_to("#{start}#{problem}", @limit)
            unless second
              return failed
            end
            lines = second
            status = status_of(lines)
          end
          # With `(push 1)` and without it in turn
          seed = ::Parfe::TypeChecker::SMT::Solver::SEEDS
          while status == :unknown && patient && seed > 0

            seeded = answers_to("#{start}(set-option :smt.random_seed #{seed})\n#{seed % 2 == 0 ? "(push 1)\n".freeze : "".freeze}#{problem}", ::Parfe::TypeChecker::SMT::Solver::SHORT_LIMIT)
            unless seeded
              return failed
            end
            lines = seeded
            status = status_of(lines)
            seed -= 1
          end
          if status == :unknown && patient
            last = answers_to("#{start}(push 1)\n#{problem}", 0)
            unless last
              return failed
            end
            lines = last
            status = status_of(lines)
          end
          values = ::Hash.new()
          if status == :sat
            asked = terms.dup.freeze
            asked.each do |term|
              answered = @pipe.ask("(get-value (#{term}))\n(echo \"end\")\n", "end".freeze)
              unless answered
                return failed
              end
              values[-term] = answered.join(" ".freeze).strip.delete_prefix("((#{term} ").delete_suffix("))".freeze).strip.freeze
            end
          end
          @pipe.tell(again ? start : "(pop 1)\n".freeze)
          ::Parfe::TypeChecker::SMT::Answer.new(status: status, values: values, message: status == :rejected ? lines.join("\n".freeze).freeze : nil)
        end

        # Whether Z3 finds soon that the commands are not satisfiable
        def refutes?(commands)
          lines = answers_to("(push 1)\n#{commands.join("\n".freeze)}\n", ::Parfe::TypeChecker::SMT::Solver::SHORT_LIMIT)
          unless lines
            return false
          end
          @pipe.tell("(pop 1)\n".freeze)
          status_of(lines) == :unsat
        end

        # Has Z3 forget the queries that it has answered, so that it answers the next ones as when it has just started,
        # whatever those before them were
        def forget
          @pipe.tell("(reset)\n#{::Parfe::TypeChecker::SMT::Solver::OPTIONS}")
        end

        def close
          @pipe.tell("(exit)\n".freeze)
          @pipe.close
        end

        # What Z3 writes for the commands and `(check-sat)`, or nil when it does not run. The limit of its resources is
        # of `(check-sat)` only, as Z3 has it for each command: 0 is no limit.
        private def answers_to(commands, limit)
          @pipe.ask("#{commands}(set-option :rlimit #{limit})\n(check-sat)\n(set-option :rlimit 0)\n(echo \"end\")\n", "end".freeze)
        end

        # Z3 does not run, or does not answer any more
        private def failed
          ::Parfe::TypeChecker::SMT::Answer.new(status: :failed, values: {}.freeze, message: @pipe.failure)
        end

        # The answer to `(check-sat)` is one line. Z3 writes the errors of the commands before it.
        private def status_of(lines)
          unless lines.size == 1
            return :rejected
          end
          case lines.fetch(0).strip
          when "sat".freeze then :sat
          when "unsat".freeze then :unsat
          when "unknown".freeze then :unknown
          else :rejected
          end
        end
      end
    end
  end
end
