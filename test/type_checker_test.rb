require_relative "test_helper"
require "open3"

class TypeCheckerTest < Minitest::Test
  def parse(text, name)
    ::Parfe::Parser.parse(::Parfe::Source.from_string(text, name: name)).program
  end

  # The errors of `text`, as `line:column: message`, with the method bodies, the lemmas, and the measures checked in
  # `jobs` Ractors
  def check(text, jobs: 1)
    core = parse(::File.read(::Parfe::Project::CORE), "core.parfe")
    source = parse(text, "test.parfe")
    environment = ::Parfe::Environment.new
    environment.add(core)
    environment.add(source)
    assert_equal [], environment.diagnostics.map { |diagnostic| diagnostic.to_s }
    ::Parfe::TypeChecker.check(environment, [core, source], [source], jobs: jobs).map do |diagnostic|
      "#{diagnostic.location.start_line}:#{diagnostic.location.start_column}: #{diagnostic.message}"
    end
  end

  def assert_errors(expected, text)
    assert_equal expected, check(text)
  end

  # A method body, a lemma, and a measure are checked each on its own, after the declarations around them, and in
  # Ractors at the same time with `jobs` more than one: the errors are the same, with the values of the
  # counterexamples, where the file has them
  def test_tasks
    text = <<~PARFE
      measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
        decreases n

      measure up(n :: Integer) → Integer ≜ if n > 10 then 0 else up(n + 1)
        decreases n

      lemma sum_to_positive: ∀ n :: Integer. sum_to(n) > 0
      end

      class Counter
        var @count :: Integer
        invariant @count ≥ 0

        def initialize → void
          ensures @count′ = 0
          @count = 1
        end

        def bump(step :: Integer) → Integer
          modifies @count
          ensures result = sum_to(step)
          @count = @count + step
          step
        end

        invariant @missing ≥ 0

        def reset → void
          modifies @count
          raises IOError, SystemCallError
          ensures @count′ = 1
          @count = 0
          puts "reset"
        end

        def take(amount :: Missing) → Integer
          amount
        end

        def twice → Integer
          ensures result = @count * 3
          @count * 2
        end
      end
    PARFE
    errors = [
      "36:21: cannot find the type `Missing`",
      "4:63: `decreases n` of `up` does not decrease at the call `up(n + 1)`, when n = 0",
      "7:6: the proof of `sum_to_positive` does not show `sum_to(n) > 0`, when n = -1, sum_to(n) = 0",
      "16:4: the postcondition `@count′ = 0` of `initialize` does not hold, when @count′ = 1",
      "26:12: `@missing` is not declared in the class",
      "23:4: the postcondition `result = sum_to(step)` of `bump` does not hold, when result = -19177, step = -19177, sum_to(step) = 0",
      "23:4: the invariant `@count ≥ 0` does not hold when `bump` returns, when @count = -13324",
      "33:4: the postcondition `@count′ = 1` of `reset` does not hold, when @count′ = 0",
      "42:4: the postcondition `result = @count * 3` of `twice` does not hold, when result = 56202, @count = 28101"
    ]
    assert_equal errors, check(text)
    assert_equal errors, check(text, jobs: 2)
    assert_equal errors, check(text, jobs: 16)
    # What is found of a task is the same whatever the other tasks are: the errors of the others are as they were,
    # with their values, when the body of a method changes
    changed = text.sub("    @count = 1\n") { "    @count = 0\n" }.sub("    @count = @count + step\n") { "    @count = step * step\n" }
    assert_equal(
      errors.reject { |error| error.start_with?("16:4:", "23:4:") },
      check(changed).reject { |error| error.start_with?("23:4:") }
    )
  end

  # A difference that only the body of a method writes is checked by the checker of the body, in a Ractor too, with
  # the ancestors of the classes that the definitions of that checker read
  def test_differences_in_tasks
    text = <<~PARFE
      class Base
      end

      class Sub < Base
      end

      class Other
      end

      class Build
        def pick(value :: Sub?) → Integer
          let kept = value :: (Sub | Other | nil) ∖ Other
          kept
        end

        def keep(value :: Other) → Other
          let kept = value :: (Base | Other) ∖ Sub
          kept
        end
      end
    PARFE
    errors = [
      "17:24: `∖` cannot take `Sub` away from `Base`, which has other values too: write the members that are left",
      "13:4: expected `Integer`, but `(Sub | Other | nil) ∖ Other`"
    ]
    assert_equal errors, check(text)
    assert_equal errors, check(text, jobs: 2)
  end

  def test_methods_and_variables
    assert_errors(["10:4: expected `Integer`, but `frozen String`", "14:8: expected `Integer`, but `frozen String`"], <<~PARFE)
      class Item
        let @count :: Integer

        def initialize(count :: Integer) → void
          @count = count
        end

        def add(n :: Integer) → Integer
          @count + n
          "x"
        end

        def bad → void
          add("one")
        end
      end
    PARFE

    assert_errors(
      [
        "2:2: `@name` has no value: `Item` has no `initialize` that assigns it",
        "8:4: `x` is `let`, and cannot be assigned",
        "9:4: `@name` is `let`, and can be assigned only in `initialize`",
        "10:4: declare `z` with `let` or `var`",
        "11:4: `@missing` is not declared in the class",
        "12:4: `undefined_thing` is not a method of `Item`",
        "14:8: `y` is already declared"
      ],
      <<~PARFE
        class Item
          let @name :: frozen String

          def run → void
            let x = 1
            var y = 2
            y = 3
            x = 2
            @name = "a"
            z = 1
            @missing
            undefined_thing
            y = y + 1
            let y = 4
          end
        end
      PARFE
    )
  end

  def test_nil
    # An instance variable has the facts of the branches, until a method that modifies it is called
    assert_errors(["16:10: `size` is called on `String | nil`, which can be nil"], <<~PARFE)
      class Item
        var @note :: String?

        def size → Integer
          if @note
            @note.size
          else
            0
          end
        end

        def clear_and_size → Integer
          modifies @note
          return 0 unless @note
          clear
          @note.size
        end

        def clear → void
          modifies @note
          @note = nil
        end

        def label → Integer
          let note = @note
          if note
            note.size
          else
            0
          end
        end

        def first(text :: String?) → Integer
          return 0 if text.nil?
          text.size
        end

        def safe(text :: String?) → Integer?
          text&.size
        end
      end
    PARFE
  end

  def test_generics
    assert_errors(["17:4: expected `Box⟨Integer⟩`, but `fresh Box⟨frozen String⟩`"], <<~PARFE)
      class Box⟨T⟩
        let @value :: T

        def initialize(value :: T) → void
          @value = value
        end

        def map⟨U⟩(&blk :: λ(T) → U) → Box⟨U⟩
          new Box⟨U⟩(yield(@value))
        end

        def self.strings → Box⟨String⟩
          new Box(1).map { |n| n.to_s }
        end

        def self.bad → Box⟨Integer⟩
          new Box("a")
        end

        def self.names(items :: Array⟨Integer⟩) → Array⟨String⟩
          items.map { |item| item.to_s }
        end
      end
    PARFE
  end

  def test_data_and_unions
    assert_errors(["18:6: `r` is not a method of `Rect`", "22:8: `new` needs the keywords `h`"], <<~PARFE)
      data Circle(r :: Integer)
      end

      data Rect(w :: Integer, h :: Integer, label :: String?)
      end

      type shape = Circle | Rect

      class Calculator
        def area(s :: shape) → Integer
          case s
          when Circle then s.r * s.r * 3
          when Rect then s.w * s.h
          end
        end

        def bad(s :: shape) → Integer
          s.r
        end

        def rect → Rect
          new Rect(w: 1)
        end

        def labels(rects :: Array⟨Rect⟩) → Array⟨String⟩
          rects.filter_map { |rect| rect.label }
        end

        def size(x :: Integer | String) → Integer
          x.is_a?(String) ? x.size : x + 1
        end
      end
    PARFE
  end

  # A field of `data` or a reader that each class of a union has is read of a value of the union, in the code and in
  # the contracts: its value is that of the class of the object
  def test_fields_common_to_a_union
    assert_errors(
      [
        "31:4: the postcondition `result = s.size + 1` of `wrong` does not hold, when result = 0, s.size = 0",
        "35:23: `name` of `shape` is not a reader, a field of `data`, or a method with a formula",
        "36:6: `name` is not a method of `Large`"
      ],
      <<~PARFE
        data Small(size :: Integer, name :: Symbol)
        end

        data Large(size :: Integer, extra :: Integer)
        end

        class Counted
          let @size :: Integer
          attr_reader :size

          def initialize(size :: Integer) → void
            @size = size
          end
        end

        type shape = Small | Large

        class Reader
          def size(s :: shape) → Integer
            ensures result = s.size
            s.size
          end

          def counted(s :: shape | Counted) → Integer
            ensures result = s.size
            s.size
          end

          def wrong(s :: shape) → Integer
            ensures result = s.size + 1
            s.size
          end

          def name(s :: shape) → Symbol
            ensures result = s.name
            s.name
          end

          def known → Integer
            ensures result = 3
            let s = new Small(size: 3, name: :a)
            size(s)
          end
        end
      PARFE
    )
  end

  # A method with a formula and without parameters is read of a value of a union as a field is, where each other class
  # has a field, a reader, or such a method of its name: in the code, in the blocks that a formula says, and in the
  # contracts and the invariants, its value is that of the class of the object
  def test_formulas_common_to_a_union
    assert_errors(
      [
        "26:8: the invariant `hard ⇔ ∃ part ∈ parts->elements. part.hard` of `Concat` does not hold of the value that `new` makes, when hard = false",
        "36:4: the postcondition `result ⇔ ¬d.hard` of `negated` does not hold, when result = true, d.hard = true",
        "51:25: `wide` of `doc` is not a reader, a field of `data`, or a method with a formula",
        "52:6: `wide` is not a method of `Text`"
      ],
      <<~PARFE
        data Text(text :: frozen String, hard :: bool)
        end

        data Line(kind :: :hard | :soft)
          def hard → bool ≜ kind = :hard
            kind == :hard
          end

          def wide(n :: Integer) → bool ≜ n > 1
            n > 1
          end
        end

        type doc = Line | Text

        data Concat(parts :: frozen Array⟨doc⟩, hard :: bool)
          invariant hard ⇔ ∃ part ∈ parts->elements. part.hard
        end

        class Reader
          def concat(parts :: frozen Array⟨doc⟩) → Concat
            new Concat(parts: parts, hard: parts.any? { |part| part.hard })
          end

          def wrong(parts :: frozen Array⟨doc⟩) → Concat
            new Concat(parts: parts, hard: parts.any? { |part| !part.hard })
          end

          def read(d :: doc) → bool
            ensures result ⇔ d.hard
            d.hard
          end

          def negated(d :: doc) → bool
            ensures result ⇔ ¬d.hard
            d.hard
          end

          def known → bool
            ensures result
            read(new Line(kind: :hard))
          end

          def soft → bool
            ensures ¬result
            let d = new Line(kind: :soft) :: doc
            d.hard
          end

          def wide(d :: doc) → bool
            ensures result ⇔ d.wide
            d.wide
          end
        end
      PARFE
    )
  end

  # Two aliases that name themselves in their type arguments are compared as far as they are read: where the subtyping
  # of the same two types is met again, it holds
  def test_subtyping_of_recursive_aliases
    assert_errors(
      [
        "31:4: expected `wider`, but `tree`",
        "35:4: expected `numbers`, but `tree`",
        "43:4: expected `boxes`, but `wide_boxes`",
        "47:4: expected `tree`, but `even`"
      ],
      <<~PARFE
        data Leaf(n :: Integer)
        end

        data Node⟨T⟩(children :: frozen Array⟨T⟩)
        end

        data Box⟨out T⟩(item :: T)
        end

        type tree = Leaf | Node⟨tree⟩
        type other = Leaf | Node⟨other⟩
        type wider = Leaf | Node⟨wider⟩ | Integer
        type numbers = Leaf | Node⟨Integer⟩
        type even = Leaf | Node⟨odd⟩
        type odd = Node⟨even⟩
        type boxes = Leaf | Box⟨boxes⟩
        type wide_boxes = Leaf | Box⟨wide_boxes⟩ | Symbol
        type even_boxes = Leaf | Box⟨odd_boxes⟩
        type odd_boxes = Box⟨even_boxes⟩

        class Walker
          def same(t :: tree) → other
            t
          end

          def back(t :: other) → tree
            t
          end

          def widened(t :: tree) → wider
            t
          end

          def numbers(t :: tree) → numbers
            t
          end

          def boxed(b :: boxes) → wide_boxes
            b
          end

          def narrowed(b :: wide_boxes) → boxes
            b
          end

          def parity(e :: even) → tree
            e
          end

          def box_parity(e :: even_boxes) → boxes
            e
          end

          def leaves(t :: tree, o :: other) → Integer
            case t
            when Leaf then t.n
            when Node then t.children.size + (o.is_a?(Leaf) ? o.n : 0)
            end
          end
        end
      PARFE
    )
  end

  def test_case_without_else
    assert_errors(["7:4: expected `Integer`, but `nil`"], <<~PARFE)
      data Circle(r :: Integer)
      end

      class Calculator
        # The `when`s do not cover `String`
        def area(s :: Circle | String) → Integer
          case s
          when Circle then s.r
          end
        end
      end
    PARFE
  end

  # `when nil` takes nil, and the other branches have the variable without it
  def test_case_of_nil
    assert_errors(
      [
        "14:11: `size` is called on `nil`, which can be nil",
        "30:4: expected `Symbol`, but `nil`"
      ],
      <<~PARFE
        class Reader
          def size(body :: String?) → Integer
            case body
            when nil
              0
            else
              body.size
            end
          end

          def none(body :: String?) → Integer
            case body
            when nil
              body.size
            else
              0
            end
          end

          # The `when`s cover every member, so the case does not give nil
          def kind(body :: String | Integer | nil) → Symbol
            case body
            when nil then :none
            when String, Integer then :some
            end
          end

          # The `when`s do not cover `Integer`
          def missing(body :: String | Integer | nil) → Symbol
            case body
            when nil, String then :some
            end
          end
        end
      PARFE
    )
  end

  # `when C` says to the proofs that the subject is an instance of `C` in its clause, and that it is not in the clauses
  # after it, and `when :x` that the subject is `:x`; `when self` of a class method can be a class that inherits it
  def test_facts_of_case
    assert_errors(
      [
        "37:4: the postcondition `s = :high ⇒ result = 1` of `wrong` does not hold, when s = :high, result = 0",
        "47:4: the postcondition `result = 0` of `test` does not hold, when result = 1"
      ],
      <<~PARFE
        data Leaf(n :: Integer)
        end

        data Pair(left :: tree, right :: tree)
        end

        type tree = Leaf | Pair

        class Walker
          def count(t :: tree) → Integer
            decreases t
            case t
            when Leaf then 1
            when Pair then count(t.left) + count(t.right)
            end
          end

          def leaves(t :: tree) → Integer
            decreases t
            case t
            when Leaf then 1
            else leaves(t.left) + leaves(t.right)
            end
          end

          def rank(s :: :low | :high | :none) → Integer
            ensures s = :low ⇒ result = 1
            ensures s = :none ⇒ result = 1
            case s
            when :low, :none then 1
            else 0
            end
          end

          def wrong(s :: :low | :high | :none) → Integer
            ensures s = :high ⇒ result = 1
            case s
            when :low, :none then 1
            else 0
            end
          end
        end

        class Base
          def self.test(x :: Base) → Integer
            ensures result = 0
            case x
            when self then 0
            else 1
            end
          end
        end
      PARFE
    )
  end

  # A literal tells the type of a constant, and the other values need an annotation
  def test_constants
    assert_errors(
      [
        "8:2: the constant needs its type: `NAMES = ... :: T`",
        "9:2: the constant needs its type: `LIMIT = ... :: T`",
        "16:4: expected `frozen String`, but `Regexp`"
      ],
      <<~PARFE
        class Lexer
          WORD = /[a-z]+/
          NAME = /\#{"a"}+/m
          RATIO = 1.5
          DEBUG = false
          COUNT = 10
          TITLE = "lexer"
          NAMES = ["a"]
          LIMIT = COUNT + 1

          def self.ratio(text :: view String) → Float
            DEBUG || WORD.match?(text) || NAME.match?(text) ? RATIO : COUNT.to_f
          end

          def self.bad → frozen String
            WORD
          end
        end
      PARFE
    )
  end

  def test_classes
    # `Base` does not implement `Named`
    assert_errors(["30:32: expected `Named`, but `fresh Base`"], <<~PARFE)
      interface Named
        abstract def name → frozen String
      end

      module Describe
        def describe → frozen String
          "shape"
        end
      end

      class Base
        overridable def area(scale :: Integer) → Integer
          scale
        end
      end

      class Square < Base
        implements Named
        mix Describe

        override def area(scale :: Integer) → Integer
          super(scale) * 2
        end

        def name → frozen String
          describe
        end

        def self.check → frozen String
          named(new Square()) + named(new Base())
        end

        def self.named(item :: Named) → frozen String
          item.name
        end
      end
    PARFE
  end

  # A class without `initialize` takes no arguments, and a class of `extern` declares what its `initialize` takes
  def test_new_without_initialize
    assert_errors(
      [
        "20:8: `new` takes 0 arguments, but 1 given",
        "24:14: `new` has no keyword `size`",
        "28:16: `new` takes no block",
        "32:8: `new` takes 0 arguments, but 1 given",
        "36:8: `new` takes 1 arguments, but 0 given",
        "40:8: `Time` does not declare `initialize`, which `new` calls: declare it in `extern`",
        "44:8: `Queue` does not declare `initialize`, which `new` calls: declare it in `extern`",
        "48:8: `new` takes 0 arguments, but 1 given"
      ],
      <<~PARFE
        class Empty
        end

        class Box⟨T⟩
        end

        class Named
          def initialize(name :: view String) → void
          end
        end

        class Inherited < Named
        end

        class Jobs < Queue
        end

        class Factory
          def self.argument → Empty
            new Empty(1)
          end

          def self.keyword → Empty
            new Empty(size: 1)
          end

          def self.block → Empty
            new Empty() { 1 }
          end

          def self.generic → Box⟨Integer⟩
            new Box("a")
          end

          def self.inherited → Inherited
            new Inherited()
          end

          def self.extern → Time
            new Time(1, :two, [3])
          end

          def self.extern_superclass → Jobs
            new Jobs()
          end

          def self.object → Object
            new Object(1)
          end
        end
      PARFE
    )

    assert_errors([], <<~PARFE)
      class Empty
      end

      class Box⟨T⟩
        def put(value :: T) → void
        end
      end

      class Named
        def initialize(name :: view String) → void
        end
      end

      class Inherited < Named
      end

      class Failure < StandardError
      end

      class Factory
        def self.empty → Empty
          new Empty()
        end

        # The type arguments are of the expected type
        def self.generic → Box⟨Integer⟩
          new Box()
        end

        def self.written → Box⟨Integer⟩
          let box = new Box⟨Integer⟩()
          box.put(1)
          box
        end

        def self.inherited → Inherited
          new Inherited("name")
        end

        # `Exception` declares `initialize`
        def self.failure → Failure
          new Failure("message")
        end

        def self.object → Object
          new Object()
        end
      end
    PARFE
  end

  def test_override
    assert_errors(
      [
        "28:6: `area` overrides `Base#area`: write `override`",
        "32:15: `Base#name` cannot be overridden",
        "36:15: `missing` overrides no method: remove `override`",
        "39:15: `area2` overrides no method: remove `override`",
        "45:15: `area` is not compatible with `Square#area`: the parameter 1 takes `String`, not `Integer`, it returns `String`, not `Integer`",
        "56:8: `Base` has abstract methods, and cannot be created: `kind`",
        # A class with `redefine` is not a subtype of its superclass
        "59:16: expected `Base`, but `fresh Redefined`"
      ],
      <<~PARFE
      class Base
        overridable def area(scale :: Integer) → Integer
          scale
        end

        def name → frozen String
          "base"
        end

        abstract def kind → Symbol
      end

      class Square < Base
        override def area(scale :: Integer) → Integer
          scale * 2
        end

        override def kind → Symbol
          :square
        end

        override def to_s → frozen String
          "square"
        end
      end

      class Bad < Base
        def area(scale :: Integer) → Integer
          scale
        end

        override def name → frozen String
          "bad"
        end

        override def missing → void
        end

        override def area2(scale :: String) → String
          scale
        end
      end

      class Wrong < Square
        override def area(scale :: String) → String
          scale
        end
      end

      class Redefined < Square
        redefine def name → Integer
          1
        end

        def self.check → void
          new Base()
          new Square()
          let base = new Square() :: Base
          let other = new Redefined() :: Base
        end
      end
      PARFE
    )
  end

  def test_implements
    assert_errors(
      ["19:2: `Missing` needs `size` of `Named`", "27:2: `name` is not compatible with `Named`: it returns `Integer`, not `frozen String`"],
      <<~PARFE
      interface Named
        abstract def name → frozen String
        abstract def size(scale :: Integer) → Integer
      end

      class Good
        implements Named

        def name → frozen String
          "good"
        end

        def size(scale :: Integer) → Integer
          scale
        end
      end

      class Missing
        implements Named

        def name → frozen String
          "missing"
        end
      end

      class WrongType
        implements Named

        def name → Integer
          1
        end

        def size(scale :: Integer) → Integer
          scale
        end
      end
      PARFE
    )
  end

  # Checked exceptions, the values of `break` and `next`, and escaping blocks
  def test_control
    assert_errors(
      [
        "12:4: `ParseError` can be raised: add `raises ParseError` to `undeclared`",
        "27:6: `ParseError` can be raised: add `raises ParseError` to `reraise`",
        # `ArgumentError` and `RuntimeError` are not checked, but `IOError` is
        "33:4: `IOError` can be raised: add `raises IOError` to `unchecked`",
        # A block that does not escape raises in the method
        "37:23: `ParseError` can be raised: add `raises ParseError` to `in_block`",
        "64:4: `break` is outside a loop or a block",
        "75:17: `blk` is a block that does not escape: call it, or pass it as a block",
        "86:11: `blk` does not escape, and cannot be passed to an escaping block",
        "91:12: `count` is outside an escaping block, which cannot assign it",
        "93:6: an escaping block cannot `return`",
        "95:17: `count` is outside a lambda, which cannot assign it",
        "99:9: `ParseError` can be raised in the lambda, but `λ() → Integer` does not raise it"
      ],
      <<~PARFE
      class ParseError < StandardError
      end

      class Reader
        def parse(text :: view String) → Integer
          raises ParseError
          raise new ParseError("bad") if text.empty?
          text.size
        end

        def undeclared(text :: view String) → Integer
          parse(text)
        end

        def rescued(text :: view String) → Integer
          begin
            parse(text)
          rescue ParseError
            0
          end
        end

        def reraise(text :: view String) → Integer
          begin
            parse(text)
          rescue ParseError => e
            raise
          end
        end

        def unchecked(n :: Integer) → Integer
          raise new ArgumentError("negative") if n < 0
          raise new IOError("closed")
        end

        def in_block(texts :: Array⟨String⟩) → Array⟨Integer⟩
          texts.map { |text| parse(text) }
        end

        def first_long(texts :: Array⟨String⟩) → frozen String?
          texts.each do |text|
            break text if text.size > 3
          end
          nil
        end

        def found(texts :: Array⟨String⟩) → Integer
          let index = texts.each_with_index do |text, i|
            break i if text.empty?
          end
          0
        end

        def loop_value(n :: Integer) → Integer?
          var i = 0
          while i < n
            decreases n - i
            break i if i > 3
            i += 1
          end
        end

        def bad_break → void
          break
        end

        def lengths(texts :: Array⟨String⟩) → Array⟨Integer⟩
          texts.map do |text|
            next 0 if text.empty?
            text.size
          end
        end

        def keep(&blk :: λ() → void) → void
          let stored = blk
          blk.call
          yield
        end

        def store(escaping &blk :: λ() → void) → void
          let stored = blk
        end

        def pass(&blk :: λ() → void) → void
          keep(&blk)
          store(&blk)
        end

        def escaping_block → void
          var count = 0
          store { count += 1 }
          store do
            return
          end
          let f = -> { count = 2 }
        end

        def lambda_raises → λ() → Integer
          -> { parse("") }
        end
      end
      PARFE
    )
  end

  # A lambda takes the arguments of the function that it is given as: a parameter that declares its type takes any of
  # them, and the lambda has as many parameters as the function
  def test_lambdas_given_as_functions
    assert_errors(
      [
        "12:7: expected `λ(Integer | nil) → Integer`, but `λ(Integer) → Integer`",
        "24:7: expected `λ(Integer | nil) → Integer`, but `λ() → Integer`",
        "28:7: expected `λ(Integer | nil) → Integer`, but `λ(Integer | nil, Integer) → Integer`",
        "36:13: expected `(λ(Integer | nil) → Integer) | nil`, but `λ(Integer) → Integer`"
      ],
      <<~PARFE
      module Probe
        def self.fn(f :: λ(Integer?) → Integer) → Integer
          ensures result ≥ 0
          let r = f.call(nil)
          if r.nil?
            return -1
          end
          0
        end

        def self.narrow → Integer
          fn(->(x :: Integer) { x })
        end

        def self.wide → Integer
          fn(->(x :: Integer | String | nil) { 1 })
        end

        def self.inferred → Integer
          fn(->(x) { 1 })
        end

        def self.fewer → Integer
          fn(-> { 1 })
        end

        def self.more → Integer
          fn(->(x :: Integer?, y :: Integer) { 1 })
        end

        def self.optional(f :: (λ(Integer?) → Integer)?) → Integer
          f ? 0 : 1
        end

        def self.given → Integer
          optional(->(x :: Integer) { x })
        end
      end
      PARFE
    )
  end

  # A type parameter that is `out` is in the types of what the objects give only, and one that is `in` in the types of
  # what they take only: a `Box⟨Integer⟩` given as a `Box⟨Integer?⟩` is not given nil. The private methods,
  # `initialize`, and `with` of a `data` are not of the objects that are given so.
  def test_variance_of_type_parameters
    assert_errors(
      [
        "9:15: `T` is `out`, but `write` takes a value of it",
        "17:15: `T` is `in`, but `read` gives a value of it",
        "20:6: `T` is `out`, but `Box` is a `Base⟨T⟩`, which does not give values of it only",
        "39:6: `T` is `out`, but `write` takes a value of it",
        "44:6: `T` is `out`, but `items` has it in a type argument that is neither `out` nor `in`, whose values are given and taken",
        "52:6: `T` is `out`, but `listed` has it in a type argument that is neither `out` nor `in`, whose values are given and taken",
        "56:6: `T` is `out`, but `either` takes a value of it",
        "60:6: `T` is `out`, but `fill` takes a value of it",
        "64:6: `T` is `out`, but `bounded` takes a value of it",
        "68:6: `T` is `out`, but `merge` takes a value of it",
        "72:6: `T` is `out`, but `reader` takes a value of it",
        "20:6: `T` is `out`, but `value=` takes a value of it",
        "86:5: `B` is `in`, but `second` gives a value of it"
      ],
      <<~PARFE
      type list⟨E⟩ = Array⟨E⟩

      class Base⟨T⟩
      end

      interface Reader⟨out T⟩
        abstract def read → T
        abstract def each(&blk :: λ(T) → void) → void
        abstract def write(value :: T) → void
          modifies self
      end

      interface Writer⟨in T⟩
        abstract def write(value :: T) → void
          modifies self
        abstract def fill(&blk :: λ() → T) → void
        abstract def read → T
      end

      class Box⟨out T⟩ < Base⟨T⟩
        implements Reader⟨T⟩

        var @value :: T

        attr_writer :value

        def initialize(value :: T) → void
          @value = value
        end

        def read → T
          @value
        end

        def each(&blk :: λ(T) → void) → void
          blk.call(@value)
        end

        def write(value :: T) → void
          modifies self
          set(value)
        end

        def items → Array⟨T⟩
          [@value].dup
        end

        def maybe → T?
          @value
        end

        def listed → list⟨T⟩
          [@value].dup
        end

        def either(value :: T | Integer) → void
          nil
        end

        def fill(&blk :: λ() → T) → void
          nil
        end

        def bounded⟨U < T⟩(value :: U) → void
          nil
        end

        def merge(other :: Box⟨T⟩) → void
          nil
        end

        def reader(other :: Reader⟨T⟩) → void
          nil
        end

        def writer(other :: Writer⟨T⟩) → void
          nil
        end

        private def set(value :: T) → void
          modifies self
          @value = value
        end
      end

      data Pair⟨out A, in B⟩(first :: A, second :: B)
      end

      module Probe
        def self.paired(pair :: Pair⟨Integer, Integer⟩) → Pair⟨Integer?, Integer⟩
          let wide = pair :: Pair⟨Integer?, Integer⟩
          wide.with(first: nil)
        end
      end
      PARFE
    )
  end

  # An object of a class of `extern` that is frozen or only read gives the values of its type arguments only, as its
  # methods without `modifies` only compare what they take. Such a method of a class of the program can do more with
  # them.
  def test_variance_of_frozen_collections
    assert_errors(
      [
        "15:6: `T` is `out`, but `shared` has it in a type argument that is neither `out` nor `in`, whose values are given and taken",
        "19:6: `T` is `out`, but `boxed` has it in a type argument that is neither `out` nor `in`, whose values are given and taken",
        "32:6: `T` is `in`, but `copied` has it in a type argument that is neither `out` nor `in`, whose values are given and taken"
      ],
      <<~PARFE
        data Node⟨out T⟩(children :: frozen Array⟨T⟩, names :: frozen Hash⟨Symbol, T⟩)
        end

        class Box⟨T⟩
        end

        class Holder⟨out T⟩
          let @items :: frozen Array⟨T⟩
          attr_reader :items

          def initialize(items :: frozen Array⟨T⟩) → void
            @items = items
          end

          def shared → fresh Array⟨T⟩
            @items.dup
          end

          def boxed → view Box⟨T⟩?
            nil
          end

          def viewed → view Array⟨T⟩
            @items
          end
        end

        class Sink⟨in T⟩
          def take(items :: view Array⟨T⟩, members :: frozen Set⟨T⟩) → void
          end

          def copied(items :: Array⟨T⟩) → void
          end
        end
      PARFE
    )
  end

  # An `Array`, a `Hash`, or a `Set` that is frozen or only read gives the values of its type arguments only, so it is
  # given where its type arguments are supertypes: `frozen Array⟨frozen String⟩` as `view Array⟨view String⟩`
  def test_read_only_collections_are_covariant
    assert_errors(
      [
        "6:17: expected `Array⟨view String⟩`, but `frozen Array⟨frozen String⟩`",
        "26:7: `<<` changes its receiver, and cannot be called on `view Array⟨view String⟩`, which is only read"
      ],
      <<~PARFE
        class Words
          def run(name :: String) → bool
            let xs = ["a", "b"]
            let h = { "a" => true }
            let ok = read(xs, name) && look(h, name) && kept(new Array⟨frozen String⟩())
            ok && shared(xs, name)
          end

          def read(xs :: view Array⟨view String⟩, name :: String) → bool
            xs.include?(name)
          end

          def look(h :: frozen Hash⟨view String, bool⟩, name :: String) → bool
            h[name] || false
          end

          def kept(xs :: frozen Array⟨view String⟩) → bool
            xs.empty?
          end

          def shared(xs :: Array⟨view String⟩, name :: String) → bool
            xs.include?(name)
          end

          def add(xs :: view Array⟨view String⟩, name :: String) → void
            xs << name
          end
        end
      PARFE
    )
  end

  # `view T` of a type parameter is a value of it that is only read, as the key that `Hash#[]` looks up: a hash of
  # `frozen String` keys is looked up with any string, and a literal finds a value in a `Hash⟨String, V⟩`
  def test_keys_that_are_looked_up_are_read
    assert_errors(
      [
        "9:23: expected `view String`, but `Integer`",
        "32:14: expected `T`, but `view T`",
        "37:6: `T` is `out`, but `has?` takes a value of it"
      ],
      <<~PARFE
        class Table
          NAMES = { "foo" => 1 } :: frozen Hash⟨frozen String, Integer⟩

          def look(name :: String, shown :: view String) → Integer
            let a = NAMES[name] || 0
            let b = NAMES.fetch(shown, 0)
            let shared = new Hash⟨String, Integer⟩()
            let c = shared["bar"] || 0
            a + b + c + (NAMES[1] || 0)
          end

          def symbols → Integer?
            ensures result = 1
            let h = { a: 1 }
            h[:a]
          end
        end

        class Box⟨T⟩
          let @items :: own Array⟨T⟩

          def initialize → void
            @items = new Array⟨T⟩()
          end

          def has?(item :: view T) → bool
            @items.include?(item)
          end

          def put(item :: view T) → void
            modifies @items
            @items << item
          end
        end

        class Shelf⟨out T⟩
          def has?(item :: view T) → bool
            false
          end
        end

        class Use
          def run(name :: String) → bool
            let box = new Box⟨frozen String⟩()
            box.has?(name)
          end
        end
      PARFE
    )
  end

  # `rescue` takes the checked exceptions only
  def test_exceptions_that_stop_the_program
    assert_errors(
      [
        "14:11: `IndexError` is not checked: `rescue` takes the checked exceptions",
        "16:20: `KeyError` is not checked: `rescue` takes the checked exceptions",
        "18:11: `SystemExit` is not checked: `rescue` takes the checked exceptions",
        "45:4: `rescue` of an expression takes the exceptions that are not checked too: use `begin` and `rescue`",
        # A conversion that does not raise gives nil
        "50:10: expected `Integer`, but `Integer | nil`"
      ],
      <<~PARFE
      class Failure < StandardError
      end

      class Reader
        def parse(text :: String) → Integer
          raises Failure
          raise new Failure("bad") if text.empty?
          text.size
        end

        def named(xs :: Array⟨Integer⟩, text :: String) → Integer
          begin
            parse(text) + xs.fetch(0)
          rescue IndexError
            0
          rescue Failure, KeyError
            1
          rescue SystemExit
            2
          end
        end

        def all(text :: String) → Integer
          begin
            parse(text)
          rescue StandardError
            0
          rescue Exception
            1
          end
        end

        def bare(text :: String) → Integer
          raises IOError, SystemCallError
          begin
            parse(text)
          rescue
            0
          ensure
            puts("done")
          end
        end

        def modifier(text :: String) → Integer
          Integer(text) rescue 0
        end

        def converted(text :: String) → Integer
          let n = Integer(text, exception: false)
          count(n)
          let ratio = Float(text, exception: false) || 0.0
          n || 0
        end

        def count(n :: Integer) → Integer
          n
        end
      end
      PARFE
    )
  end

  # The core raises the exceptions that a caller causes where no contract says, as `EncodingError` of `+` of two strings
  # and `RuntimeError` of a hash that changes while `each` runs: they are not checked, and neither are `raise "…"` and
  # a `check!` that fails. `IOError` and `SystemCallError`, which the methods of `extern` declare, are
  def test_exceptions_that_the_core_raises_where_no_contract_says
    assert_errors(
      [
        "5:11: `EncodingError` is not checked: `rescue` takes the checked exceptions",
        "15:11: `RuntimeError` is not checked: `rescue` takes the checked exceptions",
        "23:11: `RegexpError` is not checked: `rescue` takes the checked exceptions",
        "23:24: `NameError` is not checked: `rescue` takes the checked exceptions",
        "23:35: `LocalJumpError` is not checked: `rescue` takes the checked exceptions",
        "23:51: `NoMatchingPatternError` is not checked: `rescue` takes the checked exceptions",
        "23:75: `FiberError` is not checked: `rescue` takes the checked exceptions",
        "23:87: `ThreadError` is not checked: `rescue` takes the checked exceptions",
        "50:6: `SystemCallError` can be raised: add `raises SystemCallError` to `kept`",
        "57:4: `SystemCallError` can be raised: add `raises SystemCallError` to `undeclared`",
        "57:4: `IOError` can be raised: add `raises IOError` to `undeclared`"
      ],
      <<~PARFE
      class Reader
        def text(a :: view String, b :: view String) → Integer
          begin
            (a + b).size
          rescue EncodingError
            0
          end
        end

        def table(entries :: Hash⟨Symbol, Integer⟩) → void
          modifies entries
          raises IOError, SystemCallError
          begin
            entries.each { |key, value| entries[:other] = value }
          rescue RuntimeError
            puts("changed")
          end
        end

        def pattern(source :: view String) → Regexp?
          begin
            new Regexp(source)
          rescue RegexpError, NameError, LocalJumpError, NoMatchingPatternError, FiberError, ThreadError
            nil
          end
        end

        def stop(n :: Integer) → Integer
          raise "negative" if n < 0
          check! n ≥ 0
          n
        end

        def all(n :: Integer) → Integer
          begin
            stop(n)
          rescue StandardError
            0
          end
        end

        def read(path :: view String) → String
          raises SystemCallError, IOError
          raise new IOError("empty") if path.empty?
          File.read(path)
        end

        def kept(path :: view String) → view String
          begin
            read(path)
          rescue IOError, Errno::ENOENT
            ""
          end
        end

        def undeclared(path :: view String) → String
          read(path)
        end
      end
      PARFE
    )
  end

  # A class of exceptions is checked unless it is marked `unchecked`, and the mark is of the class, not of those that
  # inherit it: a class of the program or of a library that inherits `RuntimeError` is checked, as `Psych::Exception`
  # of `YAML.safe_load`, and one of the program marked `unchecked` is not checked, as the classes of the core that
  # a caller causes do. `raises` and `rescue` name the checked classes, and a value of a class that is not checked can
  # be one of a class that inherits it and is, which `raise` raises.
  def test_unchecked_classes
    assert_errors(
      [
        "1:16: `unchecked` marks a class of `StandardError`: the other exceptions are not checked",
        "23:4: `ConfigError` can be raised: add `raises ConfigError` to `config`",
        "37:11: `Bug` is not checked: `rescue` takes the checked exceptions",
        "42:4: `ConfigError` can be raised: add `raises ConfigError` to `relay`",
        "42:4: `Psych::Exception` can be raised: add `raises Psych::Exception` to `relay`",
        "42:4: `Strict` can be raised: add `raises Strict` to `relay`",
        "27:11: `RuntimeError` is not checked: `raises` declares the checked exceptions, which a caller can rescue",
        "27:25: `Bug` is not checked: `raises` declares the checked exceptions, which a caller can rescue",
        "27:30: `KeyError` is not checked: `raises` declares the checked exceptions, which a caller can rescue"
      ],
      <<~PARFE
      unchecked class Halt < Exception
      end

      unchecked class Bug < StandardError
      end

      class ConfigError < RuntimeError
      end

      class Strict < FrozenError
      end

      class Loader
        def settings(text :: String) → unknown
          begin
            YAML.safe_load(text)
          rescue Psych::Exception
            nil
          end
        end

        def config(text :: String) → void
          raise new ConfigError("empty") if text.empty?
        end

        def declared → void
          raises RuntimeError, Bug, KeyError
        end

        def stop → void
          raise new Bug("stop")
        end

        def caught → void
          begin
            stop
          rescue Bug
          end
        end

        def relay(error :: RuntimeError) → void
          raise error
        end

        def plain → void
          raise new RuntimeError("stop")
        end
      end
      PARFE
    )
  end

  # The prelude declares every class of the exceptions of the core with its superclass, and marks `unchecked` each one
  # that a caller causes, which the core raises where no contract says: every `StandardError` but `IOError`,
  # `SystemCallError`, `Ractor::ClosedError` of a message to a port, and those that inherit them. The classes of `Errno` are declared as Linux has them, without the
  # other names of the classes, which other systems do not have: there, they are not compared.
  def test_exception_classes_of_the_core
    listing = <<~RUBY
      ObjectSpace.each_object(Class).each do |klass|
        name = klass.name
        if klass < Exception && name && name != "fatal"
          puts "class \#{name} \#{klass.superclass.name}"
        end
      end
      Errno.constants.each do |name|
        unless Errno.const_get(name).name == "Errno::\#{name}"
          puts "alias Errno::\#{name}"
        end
      end
    RUBY
    stdout, status = ::Open3.capture2({ "RUBYOPT" => nil, "RUBYLIB" => nil }, ::RbConfig.ruby, "--disable-gems", "-e", listing)
    assert status.success?
    environment = ::Parfe::Environment.new
    environment.add(parse(::File.read(::Parfe::Project::CORE), "core.parfe"))
    linux = ::RUBY_PLATFORM.include?("linux")
    lines = stdout.lines.map { |line| line.split }
    refute_empty lines
    lines.each do |kind, name, superclass|
      path = name.split("::").map { |part| part.to_sym }
      if path[0] == :Errno && !linux
        next
      end
      if kind == "class"
        assert environment.core?(path), "#{name} is declared"
        assert_equal superclass.split("::").map { |part| part.to_sym }, environment.superclass_path(path), "the superclass of #{name}"
        checked = !environment.standard_error?(path) || path == [:StandardError] || environment.inherits?(path, [:IOError]) || environment.inherits?(path, [:SystemCallError]) ||
          path == [:Ractor, :ClosedError]
        assert_equal !checked, environment.unchecked?(path), "#{name} is marked `unchecked` where a caller causes it"
      else
        assert_nil environment.declaration(path), "#{name}, another name of a class, is not declared"
      end
    end
  end

  # The methods of `IO`, and `puts`, `print`, `p`, and `warn`, raise `IOError` and `SystemCallError`, which the methods
  # that call them declare, and an `ensure` clause runs from the state where they raise
  def test_methods_of_io_raise
    assert_errors(
      [
        "9:8: `IOError` can be raised: add `raises IOError` to `write`",
        "9:8: `SystemCallError` can be raised: add `raises SystemCallError` to `write`",
        "27:6: the postcondition `result ≥ 0` of `count` does not hold, where the `ensure` clause runs after `IOError` is raised in line 24, when result = -1",
        "32:4: `IOError` can be raised: add `raises IOError` to `say`",
        "32:4: `SystemCallError` can be raised: add `raises SystemCallError` to `say`",
        "33:4: `IOError` can be raised: add `raises IOError` to `say`",
        "33:4: `SystemCallError` can be raised: add `raises SystemCallError` to `say`",
        "34:4: `IOError` can be raised: add `raises IOError` to `say`",
        "34:4: `SystemCallError` can be raised: add `raises SystemCallError` to `say`",
        "35:4: `IOError` can be raised: add `raises IOError` to `say`",
        "35:4: `SystemCallError` can be raised: add `raises SystemCallError` to `say`",
        "36:11: `IOError` can be raised: add `raises IOError` to `say`",
        "36:11: `SystemCallError` can be raised: add `raises SystemCallError` to `say`"
      ],
      <<~PARFE
      class Log
        let @io :: IO

        def initialize(io :: IO) → void
          @io = io
        end

        def write(text :: String) → void
          @io.puts(text)
        end

        def declared(text :: String) → void
          raises IOError, SystemCallError
          @io.print(text)
          @io.flush
        end

        def count → Integer
          raises IOError, SystemCallError
          ensures result ≥ 0
          var n = 0
          begin
            n = -1
            @io.write("x")
            n = 1
          ensure
            return n
          end
        end

        def say(text :: String) → void
          puts text
          print text
          p text
          warn text
          STDOUT.puts(text)
        end
      end
      PARFE
    )
  end

  # `loop` takes a `StopIteration` that its block raises, and returns, where the proofs read it as an exception of the
  # core that stops the program: no `StopIteration` is created
  def test_stop_iteration_is_not_created
    errors = check(<<~PARFE)
      class Gauge
        var @level :: Integer
        invariant @level ≥ 0

        def initialize → void
          @level = 0
        end

        def run → void
          modifies @level
          diverges
          loop do
            @level = -5
            raise new StopIteration()
          end
        end

        def level → Integer
          ensures result ≥ 0
          @level
        end
      end

      class Probe
        def self.go → Integer
          ensures result ≥ 0
          diverges
          let g = new Gauge()
          g.run
          g.level
        end
      end

      class Done < StopIteration
      end

      class Later < Done
      end

      class Other
        def self.closed → void
          raise new ClosedQueueError("closed")
        end

        def self.missing → void
          raise new KeyError("missing")
        end
      end
    PARFE
    assert_equal(
      [
        "14:16: `StopIteration` is not created: `loop` ends where its block raises a `StopIteration`, which the proofs read as stopping the program, so leave a loop by `break`",
        "12:4: the invariant `@level ≥ 0` does not hold when `run` returns, when @level = -1",
        "34:13: `Done` does not inherit `StopIteration`: `loop` ends where its block raises a `StopIteration`, which the proofs read as stopping the program, so leave a loop by `break`",
        "37:14: `Later` does not inherit `Done`: `loop` ends where its block raises a `StopIteration`, which the proofs read as stopping the program, so leave a loop by `break`",
        "42:14: `ClosedQueueError` is not created: `loop` ends where its block raises a `StopIteration`, which the proofs read as stopping the program, so leave a loop by `break`"
      ],
      errors
    )
  end

  # A private type is seen only in its namespace, and not in public signatures
  def test_visibility
    assert_errors(
      [
        "17:8: the public method `total` has the private type `Shop::cents`",
        "21:8: the public method `items` has the private type `Shop::LineItem`",
        "42:11: the public field `item` has the private type `Shop::LineItem`",
        "48:19: `Shop::LineItem` is private in `Shop`",
        "49:20: `Shop::Point` has `private new`, and is created only in its methods",
        "51:11: `Shop::Point` has `private new`, and `with` is used only in its methods"
      ],
      <<~PARFE
      module Shop
        private data LineItem(name :: frozen String, price :: Integer)
          def label → frozen String
            name
          end
        end

        private type cents = Integer

        class Order
          let @items :: Array⟨LineItem⟩

          def initialize → void
            @items = [new LineItem(name: "pen", price: 100)].dup
          end

          def total → cents
            @items.sum { |item| item.price }
          end

          def items → Array⟨LineItem⟩
            @items
          end

          private def first → LineItem?
            @items.first
          end
        end

        data Point(x :: Integer, y :: Integer)
          private new

          def self.origin → Point
            new Point(x: 0, y: 0)
          end

          def moved → Point
            with(x: x + 1)
          end
        end

        data Box(item :: LineItem)
        end
      end

      class Outside
        def make → Integer
          let item = new Shop::LineItem(name: "a", price: 1)
          let point = new Shop::Point(x: 1, y: 2)
          let origin = Shop::Point.origin
          origin.with(x: 3)
          item.price
        end
      end
      PARFE
    )
  end

  # Ruby calls a protected method on another object only where `self` is an object of the class of the method
  def test_protected_methods_of_other_objects
    errors = check(<<~PARFE)
      class Counter
        var @count :: Integer

        def initialize → void
          ensures @count′ = 0
          @count = 0
        end

        protected def secret → Integer
          ensures result = @count
          @count
        end

        def same?(other :: Counter) → bool
          other.secret == self.secret && secret == 0
        end

        def self.peek(c :: Counter) → Integer
          c.secret
        end
      end

      class Sub < Counter
        def peek_other(other :: Counter) → Integer
          other.secret
        end
      end

      module Peeker
        def peek_counter(c :: Counter) → Integer
          c.secret
        end
      end

      class Other
        def peek(c :: Counter) → Integer
          c.secret
        end

        def peek_block(c :: Counter) → Integer
          [1].map { |x| c.secret }.size
        end
      end

      class Probe
        def self.peek(c :: Counter) → Integer
          c.secret
        end

        # A method of an object that is private in one of the classes of the receiver is private
        def self.label(x :: Plain | Hidden) → frozen String
          x.label
        end
      end

      class Plain
        def label → frozen String
          "plain"
        end
      end

      class Hidden
        private def label → frozen String
          "hidden"
        end
      end
    PARFE
    assert_equal(
      [
        "19:6: `secret` is protected, and is called on another object only where `self` is a `Counter`",
        "31:6: `secret` is protected, and is called on another object only where `self` is a `Counter`",
        "37:6: `secret` is protected, and is called on another object only where `self` is a `Counter`",
        "41:20: `secret` is protected, and is called on another object only where `self` is a `Counter`",
        "47:6: `secret` is protected, and is called on another object only where `self` is a `Counter`",
        "52:6: `label` is private"
      ],
      errors
    )
  end

  def test_blocks_and_collections
    assert_errors(["14:16: the type of an empty array needs an annotation: `[] :: frozen Array⟨T⟩`, or `new Array⟨T⟩()` for one that changes"], <<~PARFE)
      class Counter
        def counts(words :: Array⟨String⟩) → Hash⟨String, Integer⟩
          raises IOError, SystemCallError
          let counts = new Hash⟨String, Integer⟩()
          words.each do |word|
            counts[word] = (counts[word] || 0) + 1
          end
          counts.each { |key, count| puts "\#{key}: \#{count}" }
          counts
        end

        def total(items :: Array⟨Integer⟩) → Integer
          var sum = 0
          let empty = []
          items.each { |item| sum += item }
          sum
        end

        def pair → [frozen String, Integer]
          ["a", 1]
        end

        def twice → Integer
          let f = ->(x :: Integer) { x * 2 }
          f.call(3)
        end
      end
    PARFE
  end

  # The enumerator of `each_with_index` gives a block two values, and a block with one parameter takes the element
  def test_enumerator_of_each_with_index
    assert_errors(["5:6: expected `Integer`, but `nil`", "10:39: expected `Integer`, but `Symbol`"], <<~PARFE)
      class Indexes
        def self.pair(xs :: Array⟨Symbol⟩) → Array⟨Integer⟩
          xs.each_with_index.map do |pair|
            let item, index = pair
            index
          end
        end

        def self.element(xs :: Array⟨Symbol⟩) → Array⟨Integer⟩
          xs.each_with_index.map { |element| element }
        end
      end
    PARFE

    assert_errors([], <<~PARFE)
      class Indexes
        def self.indexes(xs :: Array⟨Symbol⟩) → Array⟨Integer⟩
          xs.each_with_index.map { |element, index| index }
        end

        def self.elements(xs :: Array⟨Symbol⟩) → Array⟨Symbol⟩
          xs.each_with_index.map { |element| element }
        end

        def self.sorted?(xs :: Array⟨Integer⟩) → bool
          xs.each_with_index.all? { |element, index| index == 0 || xs.fetch(index - 1) <= element } && xs.each_with_index.any? { |element| element > 0 }
        end

        # `select` and `find` give one array of the two
        def self.later(xs :: Array⟨Symbol⟩) → Array⟨[Symbol, Integer]⟩
          xs.each_with_index.select { |element, index| index > 0 } + xs.each_with_index.select { |pair| pair.size == 2 }
        end

        def self.second(xs :: Array⟨Symbol⟩) → Symbol?
          let found = xs.each_with_index.find { |pair| pair.size == 2 }
          if found
            let element, index = found
            return index > 0 ? element : nil
          end
          nil
        end

        def self.pairs(xs :: Array⟨Symbol⟩) → Array⟨[Symbol, Integer]⟩
          xs.each_with_index.to_a
        end

        # `Hash#each` gives one array of the key and the value
        def self.total(table :: Hash⟨Symbol, Integer⟩) → Integer
          var sum = 0
          table.each do |pair|
            let key, value = pair
            sum += value
          end
          table.each { |key, value| sum += value }
          sum
        end
      end
    PARFE
  end

  # `any?`, `all?`, and `count` of a hash give a block with one parameter one array of the key and the value, and
  # `select` and `reject` give it the key
  def test_blocks_of_hash
    assert_errors(
      [
        "7:30: expected `Symbol`, but `[Symbol, Integer]`",
        "11:30: expected `Symbol`, but `[Symbol, Integer]`",
        "15:31: expected `Symbol`, but `[Symbol, Integer]`"
      ],
      <<~PARFE
        class Tables
          def self.named?(key :: Symbol) → bool
            key == :a
          end

          def self.any(table :: Hash⟨Symbol, Integer⟩) → bool
            table.any? { |key| named?(key) }
          end

          def self.all(table :: Hash⟨Symbol, Integer⟩) → bool
            table.all? { |key| named?(key) }
          end

          def self.count(table :: Hash⟨Symbol, Integer⟩) → Integer
            table.count { |key| named?(key) }
          end
        end
      PARFE
    )

    assert_errors([], <<~PARFE)
      class Tables
        def self.any(table :: Hash⟨Symbol, Integer⟩) → bool
          table.any? { |key, value| key == :a && value > 0 } || table.any? { |pair| pair.size == 2 }
        end

        def self.all(table :: Hash⟨Symbol, Integer⟩) → bool
          table.all? { |key, value| key == :a && value > 0 }
        end

        def self.count(table :: Hash⟨Symbol, Integer⟩) → Integer
          table.count { |key, value| key == :a && value > 0 }
        end

        def self.selected(table :: Hash⟨Symbol, Integer⟩) → Hash⟨Symbol, Integer⟩
          table.select { |key| key == :a }.reject { |key, value| value > 0 }
        end
      end
    PARFE
  end

  def test_preconditions_and_postconditions
    assert_errors(
      [
        "29:4: the precondition `@socket ≠ nil` of `send` does not hold, when @socket = nil",
        "34:4: `connect` modifies `@socket`: add `modifies @socket` to `reconnect`",
        "39:4: `forget` assigns `@socket`: add `modifies @socket`",
        "51:4: the postcondition `result ≠ nil` of `wrong` does not hold, when result = nil",
        "64:46: the precondition `connection ≠ nil` of `initialize` does not hold, when connection = nil"
      ],
      <<~PARFE
        class Connection
          var @socket :: IO?

          def connected? → bool
            ensures result ⇔ @socket ≠ nil
            @socket != nil
          end

          def connect(socket :: IO) → void
            modifies @socket
            ensures  @socket′ = socket
            @socket = socket
          end

          def send(text :: view String) → void
            requires @socket ≠ nil
            raises IOError, SystemCallError
            @socket.write(text)
          end

          def send_if_connected(text :: view String) → void
            raises IOError, SystemCallError
            send(text) if connected?
            @socket.write(text) if @socket
          end

          def send_anyway → void
            raises IOError, SystemCallError
            send("x")
          end

          def reconnect(socket :: IO) → void
            raises IOError, SystemCallError
            connect(socket)
            send("hello")
          end

          def forget → void
            @socket = nil
          end

          def socket(fallback :: IO) → IO
            modifies @socket
            ensures  result = @socket′
            @socket = fallback if @socket.nil?
            @socket
          end

          def wrong(fallback :: IO) → IO?
            ensures result ≠ nil
            @socket
          end
        end

        class Client
          let @connection :: Connection

          def initialize(connection :: Connection?) → void
            requires connection ≠ nil
            @connection = connection
          end

          def self.open(connection :: Connection?) → Client?
            connection ? new Client(connection) : new Client(nil)
          end
        end
      PARFE
    )
  end

  # A name in a query is a symbol of SMT-LIB whatever characters it has, and different names are different symbols
  def test_names_in_queries
    template = <<~'PARFE'
      class Token
        def good(kind :: Symbol) → Integer
          ensures result = 1
          if kind == SYMBOL
            return 1
          end
          1
        end

        def bad(kind :: Symbol) → Symbol
          ensures result = :other
          if kind == SYMBOL
            return kind
          end
          :other
        end
      end
    PARFE
    symbols = [:"|", :"||", :"|=", :"a|b", :"\\\\", :"\\", :"a b", :"%", :"a\nend\nb", :"日本語"]
    symbols.each do |symbol|
      errors = ::Timeout.timeout(60) { check(template.gsub("SYMBOL") { ":#{symbol.to_s.inspect}" }) }
      assert_equal ["13:6: the postcondition `result = :other` of `bad` does not hold, when result = #{symbol.inspect}"], errors
    end

    assert_errors(["28:4: the postcondition `result = 2` of `bad` does not hold, when result = 1"], <<~PARFE)
      class Mask
        def |(other :: Mask) → Integer
          ensures result = 1
          1
        end
      end

      class Masks
        # `a|b` is not written as `a%7Cb` is
        def different(kind :: Symbol) → Integer
          ensures result = 1
          if kind == :"a|b"
            if kind == :"a%7Cb"
              return 2
            end
          end
          1
        end

        # The result of `|` has the name of the method
        def good(a :: Mask, b :: Mask) → Integer
          ensures result = 1
          a | b
        end

        def bad(a :: Mask, b :: Mask) → Integer
          ensures result = 2
          a | b
        end
      end
    PARFE
  end

  # The errors of `text` with the script as `z3`, or without `z3` when it is nil
  def check_with_z3(script, text)
    ::Dir.mktmpdir do |dir|
      if script
        path = ::File.join(dir, "z3")
        ::File.write(path, script)
        ::File.chmod(0o755, path)
      end
      saved = ::ENV["PATH"]
      ::ENV["PATH"] = dir
      begin
        check(text)
      ensure
        ::ENV["PATH"] = saved
      end
    end
  end

  # An error of Z3 about a query is of that query, and Z3 that does not run is one error. The first proof here is of an
  # argument of `+`, which has overloads: the errors of an overload that is tried are taken back.
  def test_failures_of_z3
    source = <<~PARFE
      class Account
        def need(n :: Integer) → Integer
          requires n > 0
          n
        end

        def first(n :: Integer) → Integer
          1 + need(n)
        end

        def second → Integer
          ensures result = 1
          2
        end
      end
    PARFE

    assert_errors(
      ["8:8: the precondition `n > 0` of `need` does not hold, when n = 0", "13:4: the postcondition `result = 1` of `second` does not hold, when result = 2"],
      source
    )

    rejecting = <<~SH
      #!/bin/sh
      while read -r line; do
        case "$line" in
          "(check-sat)") echo '(error "line 1 column 1: not a query")' ;;
          '(echo "end")') echo end ;;
        esac
      done
    SH
    assert_equal(
      [
        "8:8: the precondition `n > 0` of `need` does not hold: Z3 does not accept the query: (error \"line 1 column 1: not a query\")",
        "13:4: the postcondition `result = 1` of `second` does not hold: Z3 does not accept the query: (error \"line 1 column 1: not a query\")"
      ],
      check_with_z3(rejecting, source)
    )

    assert_equal ["8:8: cannot check the contracts: cannot run `z3 -in`: No such file or directory - z3"], check_with_z3(nil, source)

    stopping = <<~SH
      #!/bin/sh
      while read -r line; do
        if [ "$line" = "(check-sat)" ]; then
          echo "out of memory"
          exit 1
        fi
      done
    SH
    assert_equal ["8:8: cannot check the contracts: `z3 -in` stopped: out of memory"], check_with_z3(stopping, source)
  end

  def test_invariants
    assert_errors(
      [
        "21:4: the invariant `@state = :open ⇔ @paid_at = nil` does not hold when `pay_loudly` raises `IOError`, when @state = :paid, @paid_at = nil",
        "21:4: the invariant `@state = :open ⇔ @paid_at = nil` does not hold when `pay_loudly` raises `SystemCallError`, when @state = :paid, @paid_at = nil",
        "27:4: the invariant `@state = :open ⇔ @paid_at = nil` does not hold when `close` returns, when @state = :paid, @paid_at = nil",
        "38:4: cannot prove `@state = :open`, when @state = :paid"
      ],
      <<~PARFE
        class Order
          var @state :: :open | :paid
          var @paid_at :: Integer?

          invariant @state = :open ⇔ @paid_at = nil

          def initialize → void
            @state = :open
          end

          def pay(time :: Integer) → void
            modifies @state, @paid_at
            @state = :paid
            @paid_at = time
          end

          def pay_loudly(time :: Integer) → void
            modifies @state, @paid_at
            raises IOError, SystemCallError
            @state = :paid
            puts "paid"
            @paid_at = time
          end

          def close → void
            modifies @state
            @state = :paid
          end

          def paid_time → Integer
            requires @state = :paid
            @paid_at
          end

          def check_state → void
            check! @state ≠ nil
            assert @state = :open ∨ @state = :paid
            assert @state = :open
          end
        end
      PARFE
    )
  end

  def test_exceptions_and_loops_in_contracts
    assert_errors(
      [
        "12:4: the postcondition `@pending′ = nil` of `leak` does not hold when it raises `Failure`",
        "30:6: the loop invariant `@owner ≠ nil` does not hold before the loop, when @owner = nil",
        "39:9: a lambda cannot assign `@owner`"
      ],
      <<~PARFE
        class Failure < StandardError
        end

        class Account
          var @owner :: frozen String?
          var @pending :: frozen String?

          def leak(name :: frozen String) → void
            modifies @pending
            raises   Failure ensures @pending′ = nil
            @pending = name
            raise new Failure()
          end

          def guard(name :: frozen String) → void
            modifies @pending
            raises   Failure ensures @pending′ = nil
            begin
              @pending = name
              raise new Failure()
            rescue Failure
              @pending = nil
            end
          end

          def rename(count :: Integer) → void
            modifies @owner
            var rest = count
            while rest > 0
              invariant @owner ≠ nil
              decreases rest
              @owner = "a"
              rest -= 1
            end
          end

          def later → λ() → void
            modifies @owner
            -> { @owner = nil }
          end
        end
      PARFE
    )
  end

  def test_formulas_in_contracts
    assert_errors(
      [
        "2:2: `@count` has no value: `Counter` has no `initialize` that assigns it",
        "12:13: `@count` is `let`, which `modifies` does not need",
        "5:13: `amount * amount` is not linear: one side of `*` must be an integer literal",
        "6:13: `result` is only in `ensures`",
        "7:13: `′` is only in `ensures`",
        "8:13: `missing` is not a parameter or a variable",
        "9:13: `amount` is `Integer`, which is not a condition: compare it, as `amount ≠ nil`",
        "10:23: `is` takes a class or a module",
        "11:13: `@missing` is not declared in the class"
      ],
      <<~PARFE
        class Counter
          let @count :: Integer

          def add(amount :: Integer) → void
            requires amount * amount > 0
            requires result = nil
            requires @count′ = nil
            requires missing = nil
            requires amount
            requires amount is Each
            requires @missing = nil
            modifies @count
          end
        end

        interface Each
        end
      PARFE
    )
  end
  def test_contracts_of_other_objects
    assert_errors(
      [
        "36:9: the precondition `@state = :open` of `add` does not hold, when @state = :ordered",
        "41:9: the precondition `@state = :open` of `add` does not hold, when @state = :ordered",
        "46:9: `order` modifies `@state` of an object that is not in the `modifies` of `order_it`",
        "59:8: the precondition `@state = :open` of `add` does not hold, when @state = :ordered",
        "77:10: `order` modifies `@state` of an object that is not in the `modifies` of `close_quietly`"
      ],
      <<~PARFE
        class Cart
          var @state :: :open | :ordered

          def initialize → void
            ensures @state′ = :open
            @state = :open
          end

          attr_reader :state

          def open? → bool
            ensures result ⇔ @state = :open
            @state == :open
          end

          def add(name :: view String) → void
            requires @state = :open
          end

          def order → void
            requires @state = :open
            modifies @state
            ensures  @state′ = :ordered
            @state = :ordered
          end
        end

        class Shop
          def run → void
            let cart = new Cart
            cart.add("a")
            cart.order
            if cart.state == :open
              cart.add("b")
            end
            cart.add("c")
          end

          def maybe(cart :: Cart) → void
            cart.add("x") if cart.open?
            cart.add("y")
          end

          def order_it(cart :: Cart) → void
            requires cart.state = :open
            cart.order
          end

          def order_declared(cart :: Cart) → void
            requires cart.state = :open
            modifies cart.@state
            cart.order
          end

          def both(a :: Cart, b :: Cart) → void
            modifies a, b
            if a.open? && b.open?
              a.order
              b.add("b")
            end
          end
        end

        class Register
          let @cart :: Cart

          def initialize(cart :: Cart) → void
            @cart = cart
          end

          def close → void
            modifies @cart.@state
            @cart.order if @cart.open?
          end

          def close_quietly → void
            @cart.order if @cart.open?
          end
        end
      PARFE
    )
  end

  def test_ownership
    assert_errors(
      [
        "31:4: expected `Counter`, but `own Counter`",
        "36:17: expected `unique Counter`, but `Counter`",
        "43:9: expected `Counter`, but `own Counter`",
        "54:11: `increment` changes what `self` owns: add `modifies @first` to `peek`",
        "55:4: `peek` assigns `@total`: add `modifies @total`",
        "74:16: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          def increment → Integer
            modifies @count
            @count += 1
          end
        end

        class Owner
          let @counters :: own Array⟨own Counter⟩
          let @first :: own Counter
          var @total :: Integer

          def initialize → void
            @counters = new Array⟨own Counter⟩()
            @first = new Counter
            @total = 0
          end

          def next_number → Integer
            modifies @first
            @first.increment
          end

          def leak → Counter
            @first
          end

          def adopt(counter :: Counter) → void
            modifies @counters
            @counters << counter
          end

          def adopt_new → void
            modifies @counters
            let counter = new Counter
            @counters << counter
            keep(counter)
          end

          def keep(counter :: Counter) → void
          end

          def first → own Counter
            @first
          end

          def peek → Integer
            @first.increment
            @total = 1
            0
          end

          def created → Array⟨Integer⟩
            let numbers = new Array⟨Integer⟩()
            numbers << new Counter.increment
            numbers
          end

          untracked var @asked :: Integer?

          def count → Integer
            @asked = 1
          end
        end

        class User
          def use(owner :: Owner) → Integer
            owner.first.increment
          end

          def count(owner :: Owner) → Integer
            owner.count
          end
        end
      PARFE
    )
  end

  # A method changes an `untracked` instance variable, or the object that the class owns in it, without `modifies`, and
  # one that says nothing of it changes none of what the callers know
  def test_untracked
    assert_errors([], <<~PARFE)
      class T⟨K, V⟩
        untracked let @h :: own Hash⟨K, V⟩
        def initialize → void
          @h = new Hash⟨K, V⟩
        end
        def [](k :: view K) → V?
          @h[k]
        end
        def []=(k :: K, v :: V) → void
          @h[k] = v
        end
        def to_h → fresh Hash⟨K, V⟩
          @h.dup
        end
        def total(&blk :: λ(V) → Integer) → Integer
          var sum = 0
          @h.each_value { |v| sum += yield(v) }
          sum
        end
      end
      class U
        var @c :: Integer
        let @t :: T⟨Symbol, Integer⟩
        untracked let @o :: own T⟨Symbol, Integer⟩
        def initialize → void
          @c = 0
          @t = new T⟨Symbol, Integer⟩
          @o = new T⟨Symbol, Integer⟩
        end
        def m(k :: Symbol) → Integer
          ensures result = @c
          let c = @c
          @t[k] = 1
          @o[k] = 2
          let r = @o[k] || 0
          @t[k] = r
          c
        end
        def n → Integer
          ensures result = 0
          let c = @c
          m(:a)
          @c - c
        end
      end
    PARFE
  end

  # What an `untracked` instance variable is is not known after a call that can run a method of `self`: of the class, of
  # another object, which can have `self`, by a block, a lambda, or the syntax, in a loop, and in a clause that runs where
  # the code is left
  def test_untracked_values
    assert_errors(
      [
        "17:6: the postcondition `result = 0` of `zero` does not hold, when result = 1"
      ],
      <<~PARFE
        class Memo
          let @n :: Integer
          untracked var @twice :: Integer?
          def initialize(n :: Integer) → void
            @n = n
            @twice = nil
          end
          def twice → Integer
            @twice ||= @n + @n
          end
          def zero → Integer
            ensures result = 0
            if @twice.nil?
              twice
              return 0 if @twice.nil?
              let t = @twice
              return t.nil? ? 0 : 1
            end
            0
          end
        end
      PARFE
    )
    assert_errors(
      [
        "18:4: the postcondition `result = 0` of `a` does not hold, when result = 5",
        "24:4: the postcondition `result = 0` of `b` does not hold, when result = 3",
        "30:4: the postcondition `result = 0` of `c` does not hold, when result = 3",
        "40:4: the postcondition `result = 0` of `d` does not hold, when result = 3",
        "47:4: the postcondition `result = 0` of `e` does not hold, when result = 3"
      ],
      <<~PARFE
        class M
          untracked var @n :: Integer
          def initialize → void
            @n = 0
          end
          def bump → void
            @n += 1
          end
          def a → Integer
            ensures result = 0
            @n = 0
            var i = 0
            while i < 3
              decreases 3 - i
              bump
              i += 1
            end
            @n
          end
          def b → Integer
            ensures result = 0
            @n = 0
            [1].each { |_x| bump }
            @n
          end
          def c → Integer
            ensures result = 0
            @n = 0
            yield_it() { bump }
            @n
          end
          def yield_it(&blk :: λ() → void) → void
            blk keeps self
            yield
          end
          def d(&blk :: λ() → void) → Integer
            ensures result = 0
            @n = 0
            yield
            @n
          end
          def e → Integer
            ensures result = 0
            @n = 0
            let f = -> { bump }
            f.call
            @n
          end
          def ok → Integer
            ensures result = 0
            @n = 0
            let xs = [1, 2].dup
            xs << 3
            @n
          end
        end
      PARFE
    )
    assert_errors(
      [
        "15:4: the postcondition `result = 0` of `a` does not hold, when result = 3",
        "21:4: the postcondition `result = 0` of `b` does not hold, when result = 3",
        "31:4: the postcondition `result = 0` of `c` does not hold, when result = 3",
        "37:4: the postcondition `result = 0` of `d` does not hold, when result = 7"
      ],
      <<~'PARFE'
        class M
          untracked var @n :: Integer
          let @o :: O
          def initialize(o :: O) → void
            @n = 0
            @o = o
          end
          def bump → void
            @n += 1
          end
          def a → Integer
            ensures result = 0
            @n = 0
            @o.go(self)
            @n
          end
          def b → Integer
            ensures result = 0
            @n = 0
            new P(self)
            @n
          end
          override def to_s → String
            bump
            "a".dup
          end
          def c → Integer
            ensures result = 0
            @n = 0
            let _s = "#{self}"
            @n
          end
          def d → Integer
            ensures result = 0
            @n = 0
            let _s = [self].join(",")
            @n
          end
        end
        class O
          def go(m :: M) → void
            m.bump
          end
        end
        class P
          def initialize(m :: M) → void
            m.bump
          end
        end
      PARFE
    )
    assert_errors(
      [
        "16:4: the postcondition `result = 0` of `a` does not hold, when result = 3",
        "31:4: the postcondition `result = 0` of `b` does not hold, when result = 5"
      ],
      <<~PARFE
        class E1 < StandardError
        end
        class M
          untracked var @n :: Integer
          def initialize → void
            @n = 0
          end
          def bump → void
            raises E1
            @n += 1
            raise E1
          end
          def a → Integer
            ensures result = 0
            @n = 0
            begin
              bump
              0
            rescue E1
              @n
            end
          end
          def w(x :: Integer) → void
            raises E1 when x > 0
            @n += 1
            raise E1 if x > 0
          end
          def b → Integer
            ensures result = 0
            @n = 0
            begin
              w(1)
              0
            rescue E1
              @n
            end
          end
        end
      PARFE
    )
    assert_errors(
      [
        "18:4: the postcondition `result = 0` of `each_it` does not hold, when result = 1423"
      ],
      <<~PARFE
        class M
          untracked var @n :: Integer
          untracked let @xs :: own Array⟨Integer⟩
          def initialize → void
            @n = 0
            @xs = new Array⟨Integer⟩
          end
          def bump → void
            @n += 1
            @xs << 1
          end
          def each_it(&blk :: λ() → void) → Integer
            blk keeps self
            ensures result = 0
            @n = 0
            let s = @xs.size
            yield
            (@n + @xs.size) - s
          end
          def go → void
            each_it() { bump }
          end
        end
      PARFE
    )
    assert_errors(
      [
        "8:4: cannot prove `@n = 0`, when @n = nil",
        "29:6: cannot prove `@n = 0`, when @n = 3",
        "39:8: cannot prove `@n = 0`, when @n = 11",
        "42:4: cannot prove `@n = 0`, when @n = 3",
        "47:6: cannot prove `@n = 0`, when @n = 7",
        "57:4: cannot prove `@n = 0`, when @n = 3",
        "62:4: cannot prove `@n = 0`, when @n = 3",
        "67:4: cannot prove `@n = 0`, when @n = 3",
        "72:4: cannot prove `@xs.size = s`, when @xs.size = 1, s = 0",
        "78:4: cannot prove `r.size = s`, when r.size = 1, s = 0",
        "82:9: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "87:4: cannot prove `@n = 0`, when @n = 3",
        "92:4: cannot prove `@n = 0`, when @n = 3",
        "97:4: cannot prove `@n = 0`, when @n = 3",
        "102:4: cannot prove `@n = 0`, when @n = 3",
        "109:6: cannot prove `@n = 0`, when @n = 3",
        "128:4: cannot prove `@k = 0`, when @k = nil"
      ],
      <<~PARFE
        class M
          untracked var @n :: Integer
          untracked let @xs :: own Array⟨Integer⟩
          def initialize → void
            @n = 0
            @xs = new Array⟨Integer⟩
            bump
            assert @n = 0
          end
          def bump → void
            @n += 1
            @xs << 1
          end
          def t(&blk :: λ() → void) → void
            yield
          end
          def a → void
            @n = 0
            t() do
              bump
              return
            end
          end
          def b → void
            @n = 0
            begin
              bump
            ensure
              assert @n = 0
            end
          end
          def c → void
            @n = 0
            [1].each do |_x|
              begin
                bump
                break
              ensure
                assert @n = 0
              end
            end
            assert @n = 0
          end
          def d → void
            @n = 0
            [1].each do |_x|
              assert @n = 0
              bump
            end
          end
          def e → void
            @n = 0
            let ok = [1].map do |x|
              bump
              x
            end.size == 1 && true
            assert @n = 0
          end
          def f(x :: bool) → void
            @n = 0
            bump if x
            assert @n = 0
          end
          def g(m :: M) → void
            @n = 0
            m.bump
            assert @n = 0
          end
          def h → void
            let s = @xs.size
            bump
            assert @xs.size = s
          end
          def i → void
            let r = @xs
            let s = r.size
            bump
            assert r.size = s
          end
          def j → λ() → view Array⟨Integer⟩
            let r = @xs
            -> { r }
          end
          def k → void
            @n = 0
            [1, 2].each(&->(_x :: Integer) { bump })
            assert @n = 0
          end
          def l(f :: λ(Integer) → void) → void
            @n = 0
            [1, 2].each(&f)
            assert @n = 0
          end
          def m(xs :: Array⟨M⟩) → void
            @n = 0
            xs.each(&:bump)
            assert @n = 0
          end
          def n(o :: M | W) → void
            @n = 0
            o.bump
            assert @n = 0
          end
          def o → void
            var i = 0
            @n = 0
            while i < 2
              decreases 2 - i
              assert @n = 0
              bump
              i += 1
            end
          end
        end
        class W
          def bump → void
          end
        end
        class S < M
          untracked var @k :: Integer?
          def initialize → void
            super()
            @k = 0
          end
          def r → void
            @k = 0
            q
            assert @k = 0
          end
          def q → void
            bump
            @k = 2
          end
        end
      PARFE
    )
  end

  # The invariants of the class say what an `untracked` instance variable is of the others, as a sum that is kept, so they
  # hold before a call that can run a method of `self`, and where any method returns
  def test_untracked_invariants
    assert_errors([], <<~PARFE)
      measure sum(s :: seq⟨Integer⟩) → Integer ≜ Σ x ∈ s. x
      class Bag
        let @items :: own Array⟨Integer⟩
        untracked var @total :: Integer?
        invariant @total = nil ∨ @total = sum(@items->elements)
        def initialize → void
          @items = new Array⟨Integer⟩
          @total = nil
        end
        def add(x :: Integer) → void
          modifies @items
          @items << x
          @total = nil
        end
        def total → Integer
          ensures result = sum(@items->elements)
          let known = @total
          return known if known
          var made = 0
          var i = 0
          while i < @items.size
            invariant 0 ≤ i ≤ @items.size
            invariant made = sum(@items->elements.first(i))
            decreases @items.size - i
            assert @items->elements.first(i + 1) = @items->elements.first(i) + [@items->elements[i]]
            made += @items.fetch(i)
            i += 1
          end
          assert @items->elements.first(i) = @items->elements
          @total = made
          made
        end
      end
    PARFE
    assert_errors(
      [
        "12:4: the invariant `@total = nil ∨ @total = sum(@items->elements)` does not hold when `add` returns, when @total = 0, sum(@items->elements) = 16337"
      ],
      <<~PARFE
        measure sum(s :: seq⟨Integer⟩) → Integer ≜ Σ x ∈ s. x
        class Bag
          let @items :: own Array⟨Integer⟩
          untracked var @total :: Integer?
          invariant @total = nil ∨ @total = sum(@items->elements)
          def initialize → void
            @items = new Array⟨Integer⟩
            @total = nil
          end
          def add(x :: Integer) → void
            modifies @items
            @items << x
          end
        end
      PARFE
    )
    assert_errors(
      [
        "11:4: the invariant `@twice = 2 * @n` does not hold before calling `other`, when @twice = 0, @n = 1",
        "12:4: the invariant `@twice = 2 * @n` does not hold when `step` returns, when @twice = 2, @n = 0",
        "20:4: the invariant `@twice = 2 * @n` does not hold when `bad` returns, when @twice = 0, @n = 1"
      ],
      <<~PARFE
        class M
          untracked var @n :: Integer
          untracked var @twice :: Integer
          invariant @twice = 2 * @n
          def initialize → void
            @n = 0
            @twice = 0
          end
          def step → void
            @n = 1
            other
            @twice = 2
          end
          def fine → void
            @n = 1
            @twice = 2
            other
          end
          def bad → void
            @n = 1
          end
          def other → Integer
            ensures result % 2 = 0
            @twice
          end
        end
      PARFE
    )
    assert_errors(
      [
        "7:4: the invariant `@n = 0` of `B` does not hold when `set` returns, when @n = 5",
        "14:12: `@n` is `untracked` in a superclass, and an invariant of that class only reads it",
        "14:2: the invariant `@n = 0` does not hold after `initialize`, which `B` inherits from `A`, when @n = 3",
        "27:4: the postcondition `result = 1` of `z` does not hold, when result = 2437",
        "34:4: the invariant `@m ≥ 0` does not hold before calling `set`, when @m = -1"
      ],
      <<~PARFE
        class A
          untracked var @n :: Integer
          def initialize → void
            @n = 0
          end
          overridable def set → void
            @n = 5
          end
          overridable def run → void
            set
          end
        end
        class B < A
          invariant @n = 0
        end
        class C < A
          untracked var @m :: Integer
          invariant @m ≥ 0
          def initialize → void
            @m = 1
            super()
          end
          def z → Integer
            ensures result = 1
            @m = 1
            run
            @m
          end
          override def set → void
            @m = 7
          end
          override def run → void
            @m = -1
            set
            @m = 1
          end
        end
      PARFE
    )
  end

  # The object of an `untracked` instance variable, and what it owns, is not given out, as who has it would know of it what
  # a method that says nothing in `modifies` changes
  def test_untracked_objects_are_not_given
    assert_errors(
      [
        "7:4: `@rows` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "19:4: the postcondition `result = 0` of `self_size` does not hold, when result = 1",
        "24:4: `@rows` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given"
      ],
      <<~PARFE
        class Table
          untracked let @rows :: own Array⟨Integer⟩
          def initialize → void
            @rows = new Array⟨Integer⟩
          end
          def rows → view Array⟨Integer⟩
            @rows
          end
          def put(x :: Integer) → void
            @rows << x
          end
          def copy → fresh Array⟨Integer⟩
            @rows.dup
          end
          def self_size → Integer
            ensures result = 0
            let before = @rows.size
            put(1)
            @rows.size - before
          end
          def in_let → view Array⟨Integer⟩
            let r = @rows
            r << 3
            r
          end
        end
      PARFE
    )
    assert_errors(
      [
        "7:4: `@xs` is not given, not even as a `view`: an object of `Inner` is in an `untracked` instance variable, and changes where no `modifies` says it",
        "33:4: the postcondition `result = 0` of `keep` does not hold, when result = -1",
        "39:4: the postcondition `result = 0` of `lose` does not hold, when result = -1"
      ],
      <<~PARFE
        class Inner
          let @xs :: own Array⟨Integer⟩
          def initialize → void
            @xs = new Array⟨Integer⟩
          end
          def xs → view Array⟨Integer⟩
            @xs
          end
          def add → void
            modifies @xs
            @xs << 1
          end
          def size → Integer ≜ @xs.size
            @xs.size
          end
        end
        class Outer
          untracked let @inner :: own Inner
          def initialize → void
            @inner = new Inner
          end
          def add → void
            @inner.add
          end
          def leak → view Array⟨Integer⟩
            @inner.xs
          end
          def keep → Integer
            ensures result = 0
            let n = @inner.size
            let m = @inner.size
            let ok = m - n
            ok
          end
          def lose → Integer
            ensures result = 0
            let n = @inner.size
            add
            @inner.size - n
          end
        end
      PARFE
    )
    assert_errors(
      [
        "12:13: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "15:4: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "18:23: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "23:11: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "25:6: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "31:4: `@h` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "34:5: `@h` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "38:5: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "38:8: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "45:4: expected `Object`, but `own Array⟨Integer⟩`",
        "48:4: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "52:9: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "53:14: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given",
        "68:10: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given"
      ],
      <<~PARFE
        class K
          let @kept :: Array⟨view Array⟨Integer⟩⟩
          untracked let @xs :: own Array⟨Integer⟩
          untracked var @h :: own Hash⟨Symbol, Integer⟩?
          def initialize → void
            @kept = new Array⟨view Array⟨Integer⟩⟩
            @xs = new Array⟨Integer⟩
            @h = nil
          end
          def a → void
            modifies @kept
            @kept << @xs
          end
          def b → view Array⟨Integer⟩
            @xs.push(1)
          end
          def c → void
            @xs.tap { |r| take(r) }
          end
          def take(x :: view Array⟨Integer⟩) → void
          end
          def d(x :: bool) → view Array⟨Integer⟩
            return @xs if x
            if x
              @xs
            else
              [1]
            end
          end
          def e → view Hash⟨Symbol, Integer⟩ | nil
            @h || nil
          end
          def f → view Hash⟨Symbol, Integer⟩
            (@h ||= new Hash⟨Symbol, Integer⟩)
          end
          def g → frozen Array⟨view Array⟨Integer⟩⟩
            let r = @xs
            [r, @xs]
          end
          def h → λ() → Integer
            let r = @xs
            -> { r.size }
          end
          def i → Object
            @xs
          end
          def j → unknown
            @xs
          end
          def k → void
            raises IOError, SystemCallError
            puts @xs
            let _y = [@xs]
          end
          def l → Integer
            case @xs
            when Array then 1
            else
              2
            end
          end
          def m → fresh Array⟨Integer⟩
            var r = @xs
            r = @xs.dup
            r
          end
          def n(&blk :: λ(view Array⟨Integer⟩) → void) → void
            yield @xs
          end
        end
      PARFE
    )
  end

  # An object that was there before it is stored can have been given as a `view` before
  def test_untracked_objects_are_made_where_they_are_stored
    assert_errors(
      [
        "10:10: `@xs` is `untracked`, and takes only an object that is made here, as by `new` or `.dup`: another object can have a `view` of this one",
        "14:10: `@xs` is `untracked`, and takes only an object that is made here, as by `new` or `.dup`: another object can have a `view` of this one",
        "17:12: `@xs` is `untracked`, and takes only an object that is made here, as by `new` or `.dup`: another object can have a `view` of this one",
        "17:12: expected `unique Array⟨Integer⟩ | nil`, but `own Array⟨Integer⟩`",
        "19:4: `@xs` is `untracked`, and its object is not given, not even as a `view`: its methods are called on it where it is, or a copy is given"
      ],
      <<~PARFE
        class Table
          untracked var @xs :: own Array⟨Integer⟩?
          let @seen :: Array⟨view Array⟨Integer⟩⟩
          def initialize(seen :: Array⟨view Array⟨Integer⟩⟩) → void
            @xs = nil
            @seen = seen
          end
          def take(xs :: unique Array⟨Integer⟩) → void
            modifies @seen
            @xs = xs
          end
          def keep → view Array⟨Integer⟩
            let xs = [1].dup
            @xs = xs
            @xs = xs.dup
            @xs = nil
            @xs ||= xs
            @xs ||= new Array⟨Integer⟩()
            xs
          end
        end
      PARFE
    )
    assert_errors(
      [
        "4:10: `@xs` is of an object in an `untracked` instance variable, and takes only an object that is made here, as by `new` or `.dup`: another object can have a `view` of this one"
      ],
      <<~PARFE
        class Inner
          let @xs :: own Array⟨Integer⟩
          def initialize(xs :: unique Array⟨Integer⟩) → void
            @xs = xs
          end
          def add → void
            modifies @xs
            @xs << 1
          end
        end
        class Outer
          untracked var @inner :: own Inner?
          def initialize → void
            @inner = nil
          end
          def store(xs :: Array⟨Integer⟩) → void
            @inner = new Inner(xs.dup)
          end
        end
      PARFE
    )
  end

  # No contract, model, constraint, or attribute reads an `untracked` instance variable, and one that does not change is not
  # `untracked`
  def test_untracked_declarations
    assert_errors(
      [
        "2:2: `@a` is `let`, and does not change: write `untracked var`, or `untracked let` of `own T`, whose object changes",
        "3:2: `@b` is `let`, and does not change: write `untracked var`, or `untracked let` of `own T`, whose object changes",
        "4:2: `@c` is `untracked`, and its type has no `unique`, and no `own` in its type arguments: `unique Array⟨Integer⟩`",
        "5:2: `@d` is `untracked`, and its type has no `unique`, and no `own` in its type arguments: `own Array⟨own Array⟨Integer⟩⟩`",
        "7:13: `@e` is `untracked`, which a constraint does not read: its value can change where no `modifies` says it",
        "7:18: `@e` is `untracked`, which a constraint does not read: its value can change where no `modifies` says it",
        "16:13: `@e` is `untracked`, which `modifies` does not say",
        "17:13: `@e` is `untracked`, which a contract does not read: its value can change where no `modifies` says it",
        "20:24: `@e` is `untracked`, which a formula does not read: its value can change where no `modifies` says it",
        "24:9: a lambda cannot assign `@e`",
        "27:6: `<<` changes `x`, which is not in the `modifies` of `shared`"
      ],
      <<~PARFE
        class A
          untracked let @a :: Integer
          untracked let @b :: Array⟨Integer⟩
          untracked var @c :: unique Array⟨Integer⟩
          untracked let @d :: own Array⟨own Array⟨Integer⟩⟩
          untracked var @e :: Integer
          constraint @e = @e
          def initialize → void
            @a = 1
            @b = new Array⟨Integer⟩
            @c = new Array⟨Integer⟩
            @d = new Array⟨own Array⟨Integer⟩⟩
            @e = 1
          end
          def m → void
            modifies @e
            ensures  @e′ = 1
            @e = 1
          end
          def f → Integer ≜ @e
            @e
          end
          def lam → λ() → void
            -> { @e = 2 }
          end
          def shared(x :: Array⟨Integer⟩) → void
            x << 1
          end
        end
      PARFE
    )
    assert_errors(
      [
        "3:8: the model `count` is not declared: `model count :: T`",
        "2:2: `@count` is `untracked`, which no contract reads, and is the model `count`"
      ],
      <<~PARFE
        class Counter
          untracked var @count :: Integer
          model count = @count
          def initialize → void
            @count = 0
          end
        end
      PARFE
    )
    assert_errors(
      [
        "4:14: `@n` is `untracked`, and `attr_reader` would have the contracts read it: write a method with `def`",
        "19:23: `@first` is `untracked`, and `attr_accessor` would have the contracts read it: write a method with `def`"
      ],
      <<~PARFE
        module Counted
          untracked var @n :: Integer?

          attr_reader :n

          def bump → Integer
            let known = @n || 0
            @n = known + 1
            known
          end
        end

        class Tally
          mix Counted

          var @last :: Integer?
          untracked var @first :: Integer?

          attr_accessor :last, :first
        end
      PARFE
    )
  end

  # What another object is known of is not changed by its `untracked` instance variables
  def test_untracked_of_other_objects
    assert_errors(
      [
        "18:6: `add` modifies `@count` of an object that is not in the `modifies` of `same`",
        "19:4: the postcondition `result = 0` of `same` does not hold, when result = 1",
        "27:4: the postcondition `result = 0` of `twin` does not hold, when result = 1",
        "35:4: the postcondition `result = 0` of `use` does not hold, when result = 1",
        "42:4: the postcondition `result = 0` of `use2` does not hold, when result = 1"
      ],
      <<~PARFE
        class M
          var @count :: Integer
          untracked var @cache :: Integer
          invariant @cache = @count
          def initialize → void
            ensures @count′ = 0
            @count = 0
            @cache = 0
          end
          def add → void
            modifies @count
            ensures  @count′ = @count + 1
            @count += 1
            @cache = @count
          end
          def same(o :: M) → Integer
            ensures result = 0
            o.add
            1
          end
          def twin(o :: M) → Integer
            modifies o
            ensures  result = 0
            let a = @cache
            o.add
            let b = @cache
            b - a
          end
        end
        class User
          def use(m :: M) → Integer
            modifies m
            ensures  result = 0
            m.add
            1
          end
          def use2 → Integer
            ensures result = 0
            let m = new M
            m.add
            m.add
            1
          end
        end
      PARFE
    )
  end

  def test_fresh_objects_and_data
    assert_errors(["25:4: expected `fresh Counter`, but `own Counter`"], <<~PARFE)
      class Counter
        def self.build → fresh Counter
          new Counter
        end
      end

      data Point(x :: Integer)
      end

      class Owner
        let @counters :: own Array⟨own Counter⟩
        let @first :: own Counter
        let @points :: own Array⟨own Point⟩

        def initialize → void
          @counters = new Array⟨own Counter⟩()
          @first = Counter.build
          @points = [new Point(x: 1)].dup
        end

        def make → fresh Counter
          modifies @counters
          let counter = new Counter
          @counters << counter
          counter
        end

        def points → own Array⟨own Point⟩
          @points
        end

        def share(point :: Point) → Point
          modifies @points
          @points << point
          point.with(x: 2)
        end
      end

      class User
        def use(owner :: Owner) → Point?
          let first = owner.points[0]
          first ? first.with(x: 3) : nil
        end

        def words(text :: view String) → Array⟨String⟩
          let parts = text.split(",")
          parts << "end".dup
          parts
        end
      end
    PARFE
  end

  def test_integers
    assert_errors(
      [
        "33:4: the invariant `@balance ≥ 0` does not hold when `reset` returns, when @balance = -1",
        "65:13: `a * b` is not linear: one side of `*` must be an integer literal",
        "66:13: `a / b` divides by what is not a positive integer literal",
        "67:13: `name` is `String`, which is not an integer",
        "68:13: `@limit` can be nil, which is not an integer: write `@limit ≠ nil ⇒` before it",
        "83:12: the precondition `0 < amount ≤ @balance` of `withdraw` does not hold, when amount = 1, @balance = 0",
        "104:4: the postcondition `result = 0` of `same` does not hold, when result = 1"
      ],
      <<~PARFE
        class Account
          var @balance :: Integer
          var @limit :: Integer?

          invariant @balance ≥ 0
          invariant @limit ≠ nil ⇒ @limit > 0

          attr_reader :balance

          def initialize → void
            @balance = 0
            @limit = nil
          end

          def withdraw(amount :: Integer) → Integer
            requires 0 < amount ≤ @balance
            modifies @balance
            ensures @balance′ = @balance - amount
            ensures result = @balance′
            @balance -= amount
            @balance
          end

          def deposit(amount :: Integer) → void
            requires amount > 0
            modifies @balance
            ensures @balance′ = @balance + amount
            @balance += amount
          end

          def reset → void
            modifies @balance
            @balance = -1
          end

          def limit(limit :: Integer) → void
            requires limit ≥ 1
            modifies @limit
            @limit = limit
          end

          def clamp(amount :: Integer) → Integer
            ensures 0 ≤ result ≤ 10
            if amount < 0
              0
            elsif amount > 10
              10
            else
              amount
            end
          end

          def half(n :: Integer) → Integer
            requires n ≥ 0
            ensures 2 * result ≤ n ∧ n ≤ 2 * result + 1
            n / 2
          end

          def parity(n :: Integer) → bool
            ensures result ⇔ n % 2 = 0
            n.even?
          end

          def errors(a :: Integer, b :: Integer, name :: String) → void
            requires a * b > 0
            requires a / b > 0
            requires name > 0
            requires @limit > 0
          end
        end

        class User
          def use(account :: Account) → Integer
            requires account.balance ≥ 0
            modifies account
            account.deposit(10)
            account.withdraw(10)
          end

          def overdraw(account :: Account) → Integer
            requires account.balance ≥ 0
            modifies account
            account.withdraw(1)
          end

          def find(n :: Integer) → Integer?
            ensures result = nil ∨ result > 0
            n > 0 ? n : nil
          end

          def pick(n :: Integer?) → Integer
            ensures if n = nil then result = 0 else result = n + 1
            n ? n + 1 : 0
          end

          def kind(value :: Integer | String) → Integer
            ensures value is Integer ⇒ result = value
            value.is_a?(Integer) ? value : 0
          end

          # `1 == 1.0`
          def same(n :: Integer, f :: Float) → Integer
            ensures result = 0
            n == f ? 1 : 0
          end
        end
      PARFE
    )
  end

  def test_refinements
    assert_errors(
      [
        "24:4: `@balance` may not be `{ @balance :: Integer where @balance ≥ 0 }`, when @balance = -1",
        "28:4: `@balance - 1` may not be `cents`, when @balance - 1 = -1",
        "34:13: `value` may not be `{ @limit :: Integer | nil where @limit = nil ∨ @limit > 0 }`, when value = 0",
        "77:31: `o.status = :paid` reads a field that changes, which a refinement cannot: write it in an `invariant`",
        "78:41: `m` is not `n`, the value of the refinement, which is all that its formula reads",
        "83:20: `price` may not be `{ price :: Integer where price ≥ 0 }`, when price = -1"
      ],
      <<~PARFE
        type cents = { n :: Integer where n ≥ 0 }

        class Account
          var @balance :: Integer where @balance ≥ 0
          var @limit :: Integer? where @limit = nil ∨ @limit > 0
          let @history :: own Array⟨cents⟩

          def initialize → void
            @balance = 0
            @limit = nil
            @history = new Array⟨cents⟩()
          end

          def withdraw(amount :: Integer) → Integer
            requires 0 < amount ≤ @balance
            modifies @balance, @history
            @balance -= amount
            @history << amount
            @balance
          end

          def overdraw → void
            modifies @balance
            @balance -= 1
          end

          def wrong → cents
            @balance - 1
          end

          def limit(value :: Integer) → void
            requires value ≥ 0
            modifies @limit
            @limit = value
          end

          def add(a :: cents, b :: cents) → cents
            a + b
          end

          def last → Integer
            ensures result ≥ 0
            let found = @history[0]
            found || 0
          end

          def sum(values :: Array⟨Integer⟩) → cents
            var total = 0 :: cents
            values.each do |value|
              if value > 0
                total += value
              end
            end
            total
          end
        end

        data Item(price :: Integer where price ≥ 0, name :: frozen String)
          def double → cents
            price * 2
          end
        end

        class Order
          let @number :: Integer
          var @status :: :open | :paid
          attr_reader :number, :status

          def initialize(number :: Integer) → void
            ensures @number′ = number
            @number = number
            @status = :open
          end
        end

        type numbered = { o :: Order where o.number > 0 }
        type paid = { o :: Order where o.status = :paid }
        type unknown_name = { n :: Integer where m ≥ 0 }

        class Shop
          def item(price :: Integer) → Item
            requires price ≥ -1
            new Item(price: price, name: "a")
          end

          def make → numbered
            new Order(1)
          end

          def first(order :: Order) → numbered?
            order.number > 0 ? order : nil
          end
        end
      PARFE
    )
  end

  def test_observers
    assert_errors(
      [
        "21:4: the invariant `@items.size ≤ 3` does not hold when `overfill` returns, when @items.size = 4",
        "36:4: `note` changes `@log`, which is not in the `modifies` of `quietly`",
        "40:9: `<<` changes `@log`, which is not in the `modifies` of `forget`",
        "72:7: `<<` changes `xs`, which is not in the `modifies` of `fill_quietly`",
        "97:9: `<<` changes its receiver, and cannot be called on `frozen String`, which does not change",
        "102:7: `<<` changes `xs`, which is not in the `modifies` of `peek`",
        "107:14: `<<` changes its receiver, and cannot be called on `view Array⟨Integer⟩`, which is only read"
      ],
      <<~PARFE
        class Box
          let @items :: own Array⟨Integer⟩
          let @log :: Array⟨String⟩

          invariant @items.size ≤ 3

          def initialize(log :: Array⟨String⟩) → void
            @items = new Array⟨Integer⟩()
            @log = log
          end

          def add(item :: Integer) → void
            modifies @items
            requires @items.size < 3
            ensures @items.size′ = @items.size + 1
            @items << item
          end

          def overfill(item :: Integer) → void
            modifies @items
            @items << item
          end

          def note(text :: String) → void
            modifies @log
            @log << text
          end

          def twice(text :: String) → void
            modifies @log
            note(text)
            note(text)
          end

          def quietly(text :: String) → void
            note(text)
          end

          def forget(text :: String) → void
            @log << text
          end

          def first → Integer
            if @items.empty?
              0
            else
              assert @items.size > 0
              1
            end
          end

          def items → own Array⟨Integer⟩
            @items
          end
        end

        class User
          def literal → Integer
            ensures result = 3
            let xs = [1, 2].dup
            xs << 3
            xs.size
          end

          def fill(xs :: Array⟨Integer⟩) → void
            modifies xs
            ensures xs.size′ = xs.size + 1
            xs << 1
          end

          def fill_quietly(xs :: Array⟨Integer⟩) → void
            xs << 1
          end

          def use(xs :: Array⟨Integer⟩) → void
            modifies xs
            fill(xs)
            let ys = new Array⟨Integer⟩()
            fill(ys)
            assert ys.size = 1
          end

          def counts(table :: Hash⟨Symbol, Integer⟩) → void
            modifies table
            table[:a] = 1
            assert table.size ≥ 1
          end

          def build(count :: Integer) → frozen String
            let buffer = "\#{count}:"
            buffer << "x"
            buffer
          end

          def frozen → frozen String
            let text = "abc"
            text << "d"
            text
          end

          def peek(xs :: Array⟨Integer⟩) → Integer
            xs << 1
            xs.size
          end

          def read(box :: Box) → void
            box.items << 1
          end
        end
      PARFE
    )
  end

  def test_ownership_frames
    assert_errors(
      [
        "93:4: cannot prove `@history.size > 0`, when @history.size = 0",
        "102:4: cannot prove `@history.size > 0`, when @history.size = 0",
        "110:4: cannot prove `leaky.count ≠ 1`, when leaky.count = 1"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count += 1
          end
        end

        # A counter that gives itself to a registry, so that a shared one can have an owner
        class Leaky
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count += 1
          end

          def register(registry :: Array⟨Leaky⟩) → void
            modifies registry
            registry << self
          end
        end

        class Cart
          let @items :: own Array⟨Integer⟩
          let @counter :: own Counter
          let @leaky :: own Leaky

          def initialize → void
            @items = new Array⟨Integer⟩()
            @counter = new Counter
            @leaky = new Leaky
          end

          def add(item :: Integer) → void
            modifies @items, @counter, @leaky
            @items << item
            @counter.increment
            @leaky.increment
          end
        end

        class Shop
          let @cart :: own Cart
          let @history :: own Array⟨Integer⟩
          let @mine :: own Counter
          let @log :: Array⟨String⟩

          def initialize(log :: Array⟨String⟩) → void
            @cart = new Cart
            @history = new Array⟨Integer⟩()
            @mine = new Counter
            @log = log
          end

          # The cart changes what it owns: not the shared objects, and not the other objects that the shop owns
          def checkout(xs :: Array⟨Integer⟩, other :: Counter, item :: Integer) → void
            modifies @cart
            requires xs.size > 0 ∧ @log.size > 0 ∧ @history.size > 0
            requires other.count = 0 ∧ @mine.count = 0
            let ys = [1, 2]
            @cart.add(item)
            assert xs.size > 0
            assert @log.size > 0
            assert @history.size > 0
            assert other.count = 0
            assert @mine.count = 0
            assert ys.size = 2
          end

          def refill → void
            modifies @history
            @history.clear
          end

          # A call on `self` changes what `self` owns
          def again → void
            modifies @history
            requires @history.size > 0 ∧ @log.size > 0
            refill
            assert @log.size > 0
            assert @history.size > 0
          end

          # A shared shop can be `self`
          def through(shop :: Shop, xs :: Array⟨Integer⟩) → void
            requires @history.size > 0 ∧ xs.size > 0
            modifies shop
            shop.refill
            assert xs.size > 0
            assert @history.size > 0
          end

          # A shared object of a class that gives `self` can be owned by the cart
          def leaked(leaky :: Leaky) → void
            modifies @cart
            requires leaky.count = 0
            @cart.add(1)
            assert leaky.count ≠ 1
          end
        end
      PARFE
    )
  end

  def test_new_objects_given
    assert_errors(
      [
        "34:38: expected `unique Counter`, but `Counter`",
        "43:18: expected `unique Counter`, but `Counter`",
        "52:10: expected `own Counter`, but `Counter`",
        "59:10: expected `own Counter`, but `Counter`",
        "73:16: expected `unique Counter`, but `Counter`",
        "80:6: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "98:12: expected `own Counter`, but `view Counter`"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count += 1
          end
        end

        class Owner
          let @first :: own Counter
          let @all :: own Array⟨own Counter⟩

          def initialize → void
            @first = new Counter
            @all = new Array⟨own Counter⟩()
          end

          def adopt(counter :: own Counter) → void
            modifies counter
            counter.increment
          end

          def keep(counters :: Array⟨Counter⟩) → void
          end

          def looped(other :: Owner, counts :: Array⟨Integer⟩) → void
            modifies other, @first, @all
            let c = new Counter
            counts.each { |count| other.adopt(c) }
          end

          def whiled(other :: Owner, count :: Integer) → void
            modifies other, @first, @all
            let c = new Counter
            var index = 0
            while index < count
              decreases count - index
              other.adopt(c)
              index += 1
            end
          end

          def lambda_taken → void
            modifies @first, @all
            let c = new Counter
            let taken = -> { c }
            adopt(c)
          end

          def generic(counters :: Array⟨Counter⟩) → void
            modifies counters, @first, @all
            let c = new Counter
            counters << c
            adopt(c)
          end

          def receiver_only(names :: Array⟨String⟩) → fresh Array⟨String⟩
            let found = ["first".dup].dup
            names.each { |name| found << name }
            let text = "\#{found}"
            found
          end

          def aliased(other :: Owner) → void
            modifies other, @first, @all
            let a = new Counter
            let b = a
            other.adopt(a)
          end

          def given(other :: Owner) → void
            modifies other, @first, @all
            let c = new Counter
            other.adopt(c)
            c.increment
          end

          def moved(other :: Owner) → void
            modifies other, @first, @all
            var c = new Counter
            let d = new Counter
            c = d
            other.adopt(c)
          end

          def rescued(other :: Owner) → void
            modifies other, @first, @all
            let c = new Counter
            begin
              other.adopt(c)
              raise new IOError("stop")
            rescue IOError
              adopt(c)
            end
          end
        end
      PARFE
    )
  end

  def test_effects_of_calls
    assert_errors(
      [
        "44:10: `bump` changes what `@shop` owns, which is not in the `modifies` of `run`",
        "55:9: `bump` changes what `shop` owns, which is not in the `modifies` of `undeclared`",
        "63:4: cannot prove `another.counter.count ≠ 1`, when another.counter.count = 1",
        "70:4: cannot prove `sub.counter.count ≠ 1`, when sub.counter.count = 1",
        "74:11: `declared` changes what a shared object owns, which is not in the `modifies` of `through`",
        "102:4: cannot prove `@shop.counter.count ≠ 1`, when @shop.counter.count = 1",
        "109:4: cannot prove `@shop.counter.count ≠ 1`, when @shop.counter.count = 1",
        "116:4: cannot prove `@history.size ≠ 1`, when @history.size = 1",
        "134:9: a lambda cannot call `bump`, which changes an object that was there before",
        "140:4: cannot prove `@count ≠ 1`, when @count = 1"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count += 1
          end
        end

        # A shop changes what it owns without `modifies`
        class Shop
          let @counter :: own Counter
          let @history :: own Array⟨Integer⟩
          attr_reader :counter, :history

          def initialize → void
            @counter = new Counter
            @history = new Array⟨Integer⟩()
          end

          def bump → void
            modifies @counter, @history
            @counter.increment
            @history << 1
          end
        end

        class Sub < Shop
        end

        class Helper
          let @shop :: Shop

          def initialize(shop :: Shop) → void
            @shop = shop
          end

          def run → void
            @shop.bump
          end

          def declared → void
            modifies @shop
            @shop.bump
          end
        end

        class User
          def undeclared(shop :: Shop) → void
            shop.bump
          end

          def direct(shop :: Shop, another :: Shop, counter :: Counter) → void
            requires shop.counter.count = 0 ∧ another.counter.count = 0 ∧ counter.count = 0
            modifies shop
            shop.bump
            assert counter.count = 0
            assert another.counter.count ≠ 1
          end

          def inherited(sub :: Sub) → void
            requires sub.counter.count = 0
            modifies sub
            sub.bump
            assert sub.counter.count ≠ 1
          end

          def through(shop :: Shop, helper :: Helper) → void
            helper.declared
          end
        end

        class Loops
          let @shop :: own Shop
          let @history :: own Array⟨Integer⟩
          attr_reader :shop

          def initialize → void
            @shop = new Shop
            @history = new Array⟨Integer⟩()
          end

          def refill → void
            modifies @history
            @history << 1
          end

          def looped(count :: Integer) → void
            modifies @shop
            requires @shop.counter.count = 0
            var index = 0
            while index < count
              decreases count - index
              @shop.bump
              index += 1
            end
            assert @shop.counter.count ≠ 1
          end

          def blocked(xs :: Array⟨Integer⟩) → void
            modifies @shop
            requires @shop.counter.count = 0
            xs.each { |x| @shop.bump }
            assert @shop.counter.count ≠ 1
          end

          def self_blocked(xs :: Array⟨Integer⟩) → void
            modifies @history
            requires @history.size = 0
            xs.each { |x| refill }
            assert @history.size ≠ 1
          end
        end

        class Ticker
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def bump → void
            modifies @count
            @count += 1
          end

          def hook → λ() → void
            -> { bump }
          end

          def each_tick(&blk :: λ() → void) → void
            requires @count = 0
            blk.call
            assert @count ≠ 1
          end
        end
      PARFE
    )
  end

  # `+` only reads the other array, which can be frozen, and the new array has the size of both
  def test_sum_of_arrays
    assert_errors(["14:4: `(xs + ys).freeze` may not be `items`"], <<~PARFE)
      type items = { items :: frozen Array⟨Integer⟩ where items.size > 0 }

      class Lists
        def added(first :: Integer, rest :: items) → items
          ([first] + rest).freeze
        end

        def size(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → Integer
          ensures result = xs.size + ys.size
          (xs + ys).size
        end

        def empty(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → items
          (xs + ys).freeze
        end
      end
    PARFE
  end

  def test_frozen
    assert_errors(
      [
        "75:25: only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen Counter`",
        "13:35: `[3].take(0).freeze` may not be `{ overloads :: frozen Array⟨Integer⟩ where overloads.size > 0 }`",
        "48:7: `<<` changes its receiver, and cannot be called on `frozen Array⟨Integer⟩`, which does not change",
        "52:4: only a new object can be frozen, and `xs` is `Array⟨Integer⟩`",
        "63:9: expected `Array⟨Integer⟩`, but `frozen Array⟨Integer⟩`"
      ],
      <<~PARFE
        class Counter
        end

        data Entry(name :: Symbol, overloads :: frozen Array⟨Integer⟩ where overloads.size > 0)
        end

        class User
          def make → Entry
            new Entry(name: :a, overloads: [1, 2].freeze)
          end

          def empty → Entry
            new Entry(name: :a, overloads: [3].take(0).freeze)
          end

          def head(xs :: frozen Array⟨Integer⟩) → Integer
            requires xs.size > 0
            xs.fetch(0)
          end

          def first(method :: Entry) → Integer
            assert method.overloads.size > 0
            head(method.overloads)
          end

          def kept(xs :: frozen Array⟨Integer⟩, other :: Array⟨Integer⟩, count :: Integer) → void
            requires xs.size = 2
            modifies other
            other << 1
            assert xs.size = 2
            var index = 0
            while index < count
              decreases count - index
              other << index
              index += 1
            end
            assert xs.size = 2
          end

          def local → Integer
            ensures result = 2
            let xs = [1, 2]
            let ys = xs.freeze
            xs.size
          end

          def change(xs :: frozen Array⟨Integer⟩) → void
            xs << 1
          end

          def shared(xs :: Array⟨Integer⟩) → frozen Array⟨Integer⟩
            xs.freeze
          end

          def take(xs :: Array⟨Integer⟩) → void
          end

          def read(xs :: view Array⟨Integer⟩) → Integer
            xs.size
          end

          def pass(xs :: frozen Array⟨Integer⟩) → Integer
            take(xs)
            read(xs)
          end

          def literal → frozen Array⟨Integer⟩
            [1, 2]
          end

          def text → frozen String
            "abc".freeze
          end

          def counter(counter :: frozen Counter) → void
          end
        end
      PARFE
    )
  end

  # The expected type of `[a, b].freeze` and `{ a => b }.freeze` tells the types of the elements
  def test_frozen_arguments_of_views
    assert_errors(
      [
        "28:4: the postcondition `result ⇔ xs.size = ys.size` of `differ?` does not hold, when result = false, xs.size = 1, ys.size = 1",
        "33:4: the precondition `a.size > 1` of `second` does not hold, when a.size = 1"
      ],
      <<~PARFE
        class Paths
          def same?(a :: view Array⟨Symbol⟩, b :: view Array⟨Symbol⟩) → bool
            ensures result ⇔ a.size = b.size
            a.size == b.size
          end

          def second(a :: view Array⟨Integer⟩) → Integer
            requires a.size > 1
            ensures result = a->elements[1]
            a.fetch(1)
          end

          def compared?(xs :: frozen Array⟨Symbol⟩, ys :: frozen Array⟨Symbol⟩) → bool
            ensures result ⇔ xs.size = ys.size
            same?(xs, ys)
          end

          def taken(xs :: frozen Array⟨Integer⟩) → Integer
            requires xs.size = 2
            ensures result = xs->elements[1]
            second(xs)
          end

          def differ?(xs :: frozen Array⟨Symbol⟩, ys :: frozen Array⟨Symbol⟩) → bool
            requires xs.size = 1
            requires ys.size = 1
            ensures result ⇔ xs.size = ys.size
            !same?(xs, ys)
          end

          def short(xs :: frozen Array⟨Integer⟩) → Integer
            requires xs.size = 1
            second(xs)
          end
        end
      PARFE
    )
  end

  def test_frozen_literals
    assert_errors(
      [
        "5:12: expected `Integer`, but `frozen String`",
        "17:41: expected `Integer | nil`, but `frozen String`"
      ],
      <<~PARFE
        class Table
          PAIRS = { "a" => ["x", "y"] }.freeze :: frozen Hash⟨frozen String, [frozen String, frozen String]⟩
          CLASSES = [String, Integer].freeze :: frozen Array⟨Class⟩
          EMPTY = [].freeze :: frozen Array⟨String⟩
          BAD = [1, "a"].freeze :: frozen Array⟨Integer⟩
          OPEN = [1, 2] :: frozen Array⟨Integer⟩

          def self.pair(key :: frozen String) → [frozen String, frozen String]?
            PAIRS[key]
          end

          def self.count(xs :: view Array⟨Integer?⟩) → Integer
            xs.size
          end

          def self.counts → Integer
            count([1, nil].freeze) + count([nil, "a"].freeze) + EMPTY.size + CLASSES.size
          end
        end
      PARFE
    )
  end

  # A parameter of a method of the program, an instance variable, the value of a method, a field of `data`, and an
  # annotation of `frozen T` take a new object, which the Ruby freezes there, and whose variable is frozen from then
  # on. An element and an argument of a method of `extern` do not freeze it, and a method that takes the place of
  # another freezes where that one does.
  def test_places_that_freeze
    assert_errors(
      [
        "82:7: `<<` changes its receiver, and cannot be called on `frozen Array⟨Integer⟩`, which does not change",
        "85:7: `<<` changes its receiver, and cannot be called on `frozen Array⟨Integer⟩`, which does not change",
        "89:9: expected `frozen Array⟨Integer⟩`, but `Array⟨Integer⟩`",
        "97:7: `<<` changes its receiver, and cannot be called on `frozen Array⟨Integer⟩ | fresh Array⟨Integer⟩`, which does not change",
        "105:9: `<<` changes its receiver, and cannot be called on `frozen Array⟨Integer⟩`, which does not change",
        "111:9: expected `frozen Array⟨Integer⟩`, but `fresh Array⟨Integer⟩`: write `.freeze`, as the Ruby does not freeze it here",
        "116:11: expected `frozen Array⟨Integer⟩`, but `fresh Array⟨Integer⟩`: write `.freeze`, as the Ruby does not freeze it here",
        "127:15: `take` is not compatible with `Base#take`: the parameter 1 is `view Array⟨Integer⟩`, which does not freeze what the callers give as `frozen Array⟨Integer⟩`"
      ],
      <<~PARFE
        class Failed < StandardError
        end

        data Entry(name :: Symbol, overloads :: frozen Array⟨Integer⟩ where overloads.size > 0)
        end

        class Keeper
          let @names :: frozen Set⟨Symbol⟩
          var @sizes :: frozen Hash⟨Symbol, Integer⟩

          attr_reader :names

          def initialize(given :: frozen Set⟨Symbol⟩) → void
            ensures names′ = given
            @names = given
            @sizes = {}
          end

          def count(name :: Symbol, size :: Integer) → void
            modifies @sizes
            let sizes = @sizes.dup
            sizes[name] = size
            @sizes = sizes
          end
        end

        class Keep
          def keep(xs :: frozen Array⟨Integer⟩) → frozen Array⟨Integer⟩
            ensures result.size = xs.size
            xs
          end

          def keep_any⟨U⟩(xs :: frozen Array⟨U⟩) → frozen Array⟨U⟩
            ensures result.size = xs.size
            xs
          end

          def literal → Integer
            let xs = [1, 2]
            let ys = keep(xs)
            assert ys.size = 2
            assert xs.size = 2
            ys.size
          end

          def results(xs :: Array⟨Integer⟩) → Integer
            modifies xs
            let ys = keep(xs.map { |x| x + 1 })
            let zs = keep_any([4, 5, 6])
            let before = xs.size
            xs << 1
            assert zs.size = 3
            assert ys.size = before
            ys.size + zs.size
          end

          def built(n :: Integer) → frozen Array⟨Integer⟩
            ensures result.size = 1
            let parts = new Array⟨Integer⟩()
            parts << n
            parts
          end

          def sets → Keeper
            let names = new Set⟨Symbol⟩
            names << :a
            let keeper = new Keeper(names)
            assert :a ∈ keeper.names->elements
            keeper
          end

          def entries(xs :: Array⟨Integer⟩) → Entry
            let kept = [1, 2] :: frozen Array⟨Integer⟩
            new Entry(name: :a, overloads: kept)
            new Entry(name: :b, overloads: [1, 2])
            new Entry(name: :c, overloads: xs.map { |x| x } + [1])
          end

          def changed → void
            let xs = [1, 2]
            keep(xs)
            xs << 3
            let ys = [1, 2]
            keep_any(ys)
            ys << 3
          end

          def shared(xs :: Array⟨Integer⟩) → frozen Array⟨Integer⟩
            keep(xs)
          end

          def branch(c :: bool) → void
            let xs = [1, 2].dup
            if c
              keep(xs)
            end
            xs << 1
          end

          def ensured → frozen Array⟨Integer⟩
            let xs = [1, 2].dup
            begin
              return xs
            ensure
              xs << 1
            end
          end

          def elements → frozen Hash⟨Symbol, frozen Array⟨Integer⟩⟩
            let xs = [1, 2].dup
            { a: xs } :: frozen Hash⟨Symbol, frozen Array⟨Integer⟩⟩
          end

          def extern_place → frozen Array⟨frozen Array⟨Integer⟩⟩
            let xss = new Array⟨frozen Array⟨Integer⟩⟩()
            xss << [1].dup
            xss
          end
        end

        class Base
          overridable def take(xs :: frozen Array⟨Integer⟩) → void
          end
        end

        class Sub < Base
          override def take(xs :: view Array⟨Integer⟩) → void
          end
        end
      PARFE
    )
  end

  # An array or a hash literal is frozen, in the Ruby too: a collection that changes is written `new Array⟨T⟩()`,
  # `new Hash⟨K, V⟩()`, or a copy of a literal, `[2].dup`, whose elements are known
  def test_literals_are_frozen
    assert_errors(
      [
        "20:7: `<<` changes its receiver, and cannot be called on `frozen Array⟨Integer⟩`, which does not change",
        "21:9: `[]=` changes its receiver, and cannot be called on `frozen Hash⟨Symbol, Integer⟩`, which does not change",
        "39:4: the postcondition `result->elements = [1, 3]` of `changing_wrong` does not hold",
        "44:14: expected `Array⟨Integer⟩`, but `frozen Array⟨Integer⟩`: a literal is frozen, so write `new Array⟨Integer⟩()` for an array that changes",
        "45:14: expected `Array⟨Integer⟩`, but `frozen Array⟨Integer⟩`: a literal is frozen, so write `new Array⟨Integer⟩()` for an array that changes",
        "47:15: the type of an empty array needs an annotation: `[] :: frozen Array⟨T⟩`, or `new Array⟨T⟩()` for one that changes",
        "49:17: expected `Hash⟨Symbol, Integer⟩`, but `frozen Hash⟨Symbol, Integer⟩`: a literal is frozen, so write `new Hash⟨Symbol, Integer⟩()` for a hash that changes"
      ],
      <<~PARFE
        class Log
          let @lines :: own Array⟨Integer⟩
          let @counts :: own Hash⟨Symbol, Integer⟩
          var @shared :: Array⟨Integer⟩

          def initialize(shared :: Array⟨Integer⟩) → void
            @lines = new Array⟨Integer⟩()
            @counts = new Hash⟨Symbol, Integer⟩()
            @shared = shared
          end

          def literal → Integer
            modifies @lines, @counts
            ensures result = 2
            let xs = [1, 2]
            let table = { a: 1 }
            @lines << 3
            @counts[:a] = 2
            assert table->entries[:a] = 1 ∧ xs->elements = [1, 2]
            xs << 3
            table[:b] = 2
            xs.size
          end

          def changing → fresh Array⟨Integer⟩
            ensures result->elements = [1, 2, 3]
            let made = new Array⟨Integer⟩()
            assert made.size = 0
            made << 1
            let copied = [2].dup
            copied << 3
            made + copied
          end

          def changing_wrong → fresh Array⟨Integer⟩
            ensures result->elements = [1, 3]
            let made = [1].dup
            made << 2
            made
          end

          def given(counts :: Hash⟨Symbol, Integer⟩) → void
            modifies @shared
            @shared = [1]
            @shared = [] :: Array⟨Integer⟩
            @shared = new Array()
            let none = []
            use([1], counts)
            use(@shared, {})
          end

          def use(xs :: view Array⟨Integer⟩, counts :: Hash⟨Symbol, Integer⟩) → void
          end

          def either(c :: bool) → Integer
            ensures result ≥ 1
            let ys = c ? [1].dup : [2, 3]
            ys.size
          end
        end
      PARFE
    )
  end

  # A string literal is a frozen string, as the words of `%w` and a constant of one are, and its text holds across
  # calls; a string with interpolation and `dup` of a literal are new
  def test_string_literals_are_frozen
    assert_errors(
      [
        "6:8: `<<` changes its receiver, and cannot be called on `frozen String`, which does not change",
        "7:11: expected `String`, but `frozen String`: a literal is frozen, so the place takes a `frozen String` or a `view String`, or `.dup` makes a string that changes",
        "7:4: `change` changes an object of `String`, which is not in the `modifies` of `run`",
        "16:21: `<<` changes its receiver, and cannot be called on `frozen String`, which does not change",
        "17:9: `<<` changes its receiver, and cannot be called on `frozen String`, which does not change",
        "18:12: `<<` changes its receiver, and cannot be called on `frozen String`, which does not change"
      ],
      <<~'PARFE'
        class Names
          NAME = "name"

          def run(buffer :: String, n :: Integer) → frozen String
            modifies buffer
            "a" << "b"
            change("c")
            read("d")
            let kept = "ef"
            change(buffer)
            assert kept->text = "ef" ∧ kept.size = 2
            let copy = "g".dup
            copy << "h"
            let made = "i#{n}"
            made << "j"
            %w[k l].fetch(0) << "m"
            NAME << "n"
            :o.to_s << "p"
            "q" "r"
          end

          def change(text :: String) → void
            modifies text
            text << "!"
          end

          def read(text :: view String) → Integer
            text.size
          end

          override def to_s → frozen String
            NAME
          end
        end
      PARFE
    )
  end

  # A tuple is not nil, where a method returns nil too
  def test_tuples_are_not_nil
    assert_errors(
      ["11:4: the postcondition `result = nil` of `wrong` does not hold"],
      <<~PARFE
        class Halves
          def split(n :: Integer) → [Integer, Integer] | nil
            ensures result = nil ⇔ n < 0
            return nil if n < 0
            let half = n / 2
            [half, n - half]
          end

          def wrong(n :: Integer) → [Integer, Integer] | nil
            ensures result = nil
            [n, n]
          end
        end
      PARFE
    )
  end

  # The contracts read the members of a tuple as the elements of the frozen array that it is: a tuple literal has
  # them, and `let a, b = pair` names them, of a tuple that is not nil. What `fetch` gives of a tuple is not known to
  # be one, as its size is not.
  # A method with a formula that each class of a union has, with the same parameters, is the one of the class of the
  # object, in the code and in the contracts
  def test_formula_methods_of_unions_take_arguments
    assert_errors(
      [
        "33:4: the postcondition `result = scaled(t, 2)` of `other` does not hold, when result = 28884, scaled(t, 2) = 28883"
      ],
      <<~PARFE
        module Trees
          type t = Leaf | Pair

          measure scaled(t :: t, k :: Integer) → Integer ≜
            if t is Leaf then t.n + k else if t is Pair then scaled(t.left, k) + scaled(t.right, k) else 0
            decreases t

          data Leaf(n :: Integer)
            def weight(k :: Integer) → Integer ≜ scaled(self, k)
              n + k
            end
          end

          data Pair(left :: t, right :: t)
            def weight(k :: Integer) → Integer ≜ scaled(self, k)
              decreases self
              left.weight(k) + right.weight(k)
            end

            def left_weight(k :: Integer) → Integer
              ensures result = left.weight(k)
              scaled_left(k)
            end

            private def scaled_left(k :: Integer) → Integer
              ensures result = scaled(left, k)
              left.weight(k)
            end
          end

          def self.other(t :: t) → Integer
            ensures result = scaled(t, 2)
            t.weight(3)
          end
        end
      PARFE
    )
  end

  def test_methods_of_unions_return_what_their_classes_say
    assert_errors(
      [
        "66:4: the postcondition `t is Leaf ⇒ result = t.n + 2` of `wrong` does not hold, when result = 2438, t.n = 2437",
        "71:6: `touch` modifies `@count` of an object that is not in the `modifies` of `changed`",
        "71:4: the postcondition `result = 1` of `changed` does not hold, when result = 3",
        "76:4: the postcondition `t is Leaf ⇒ result = 1` of `made` does not hold, when result = 0"
      ],
      <<~PARFE
        module Trees
          type t = Leaf | Pair

          data Leaf(n :: Integer)
            def plain(k :: Integer) → Integer
              ensures result = n + k
              n + k
            end

            def copy → fresh Array⟨Integer⟩
              ensures result.size = 1
              [n].dup
            end
          end

          data Pair(left :: t, right :: t)
            def plain(k :: Integer) → Integer
              ensures result = k
              k
            end

            def copy → fresh Array⟨Integer⟩
              ensures result.size = 0
              new Array⟨Integer⟩()
            end
          end

          class Up
            var @count :: Integer

            def initialize → void
              @count = 0
            end

            def touch → Integer
              modifies @count
              ensures result = 1
              @count = @count + 1
              1
            end
          end

          class Down
            var @count :: Integer

            def initialize → void
              @count = 0
            end

            def touch → Integer
              modifies @count
              ensures result = 1
              @count = @count + 1
              1
            end
          end

          def self.known(t :: t) → Integer
            ensures t is Leaf ⇒ result = t.n + 1
            ensures t is Pair ⇒ result = 1
            t.plain(1)
          end

          def self.wrong(t :: t) → Integer
            ensures t is Leaf ⇒ result = t.n + 2
            t.plain(1)
          end

          def self.changed(c :: Up | Down) → Integer
            ensures result = 1
            c.touch
          end

          def self.made(t :: t) → Integer
            ensures t is Leaf ⇒ result = 1
            t.copy.size
          end
        end
      PARFE
    )
  end

  def test_overrides_take_more_optional_parameters
    assert_errors(
      [
        "26:15: `label` is not compatible with `Base#label`: it does not ensure `result ≥ 0`, which the parent does, when result = -1",
        "33:15: `label` is not compatible with `Base#label`: the parameters are different",
        "37:15: `rest` is not compatible with `Base#rest`: the parameters are different"
      ],
      <<~PARFE
        class Base
          overridable def label → Integer
            ensures result ≥ 0
            0
          end

          overridable def rest(*xs :: Integer) → Integer
            0
          end
        end

        class Sub < Base
          override def label(level = 0 :: Integer) → Integer
            ensures result ≥ 0
            ensures level > 0 ⇒ result = level
            level > 0 ? level : 0
          end

          override def to_s(level = 0 :: Integer) → view String
            "sub"
          end
        end

        # The postconditions of the parent are proved of any value of the parameter
        class Loud < Base
          override def label(level = 0 :: Integer) → Integer
            ensures result = level
            level
          end
        end

        class Needy < Base
          override def label(level :: Integer) → Integer
            level
          end

          override def rest(first = 0 :: Integer, *xs :: Integer) → Integer
            first
          end
        end

        class Uses
          def self.any(base :: Base) → Integer
            ensures result ≥ 0
            base.label
          end

          def self.sub(sub :: Sub) → Integer
            ensures result = 3
            sub.label(3)
          end
        end
      PARFE
    )
  end

  def test_tuples_have_their_members
    assert_errors(
      [
        "35:4: the postcondition `result->elements[0] = n + 1` of `wrong` does not hold, when result->elements[0] = 20537, n = 20537",
        "41:4: the postcondition `result = loc->elements[0]` of `swapped` does not hold, when result = 5, loc->elements[0] = 3",
        "47:4: the postcondition `loc ≠ nil ⇒ result = loc->elements[0]` of `maybe` does not hold, when result = 0, loc->elements[0] = 7",
        "52:4: the postcondition `result = loc->elements[0]` of `fetched` does not hold, when result = 7"
      ],
      <<~PARFE
        class Places
          type loc = [Integer, Integer]

          def self.at(line :: Integer, column :: Integer) → loc
            ensures result->elements = [line, column] ∧ result.size = 2
            [line, column]
          end

          def self.sum(loc :: loc) → Integer
            ensures result = loc->elements[0] + loc->elements[1]
            let line, column = loc
            line + column
          end

          def self.after(loc :: loc) → loc
            ensures result->elements[0] = loc->elements[0] + 1
            ensures result->elements[1] = 0
            let line, _column = loc
            [line + 1, 0]
          end

          def self.twice(n :: Integer) → Integer
            ensures result = 2 * n
            let line, column = at(n, n)
            line + column
          end

          def self.named(name :: Symbol, n :: Integer) → [Symbol, Integer]
            ensures result->elements[0] = name ∧ result->elements[1] = n
            [name, n]
          end

          def self.wrong(n :: Integer) → loc
            ensures result->elements[0] = n + 1
            [n, 0]
          end

          def self.swapped(loc :: loc) → Integer
            ensures result = loc->elements[0]
            let _line, column = loc
            column
          end

          def self.maybe(loc :: loc?) → Integer
            ensures loc ≠ nil ⇒ result = loc->elements[0]
            let line, _column = loc
            line || 0
          end

          def self.fetched(loc :: loc) → Integer
            ensures result = loc->elements[0]
            loc.fetch(0)
          end
        end
      PARFE
    )
  end

  # A tuple and a record, which the Ruby freezes as literals, take only methods that do not change them, and are given
  # as a frozen array and a frozen hash
  def test_tuples_and_records_are_frozen
    assert_errors(
      [
        "13:13: expected `Array⟨Integer | frozen String⟩`, but `[Integer, frozen String]`",
        "14:9: `<<` changes its receiver, and cannot be called on `[Integer, frozen String]`, which does not change",
        "14:9: `<<` changes an object of `Array`, which is not in the `modifies` of `store`",
        "17:10: `[]=` changes its receiver, and cannot be called on `{ a: Integer, b: frozen String }`, which does not change"
      ],
      <<~PARFE
        class Pairs
          var @items :: Array⟨Integer | frozen String⟩

          def initialize → void
            @items = new Array()
          end

          def store → void
            modifies @items
            let pair = [1, "a"] :: [Integer, frozen String]
            let seen = pair :: view Array⟨Integer | frozen String⟩
            let kept = pair :: frozen Array⟨Integer | frozen String⟩
            @items = pair
            pair << 2
            let record = { a: 1, b: "x" } :: { a: Integer, b: frozen String }
            let read = record :: view Hash⟨Symbol, Integer | frozen String⟩
            record[:a] = 2
          end
        end
      PARFE
    )
  end

  # `dup` of a string is a new string, which a literal without interpolation is not
  def test_new_strings
    assert_errors(["11:31: `<<` changes its receiver, and cannot be called on `frozen String`, which does not change"], <<~PARFE)
      class Printer
        def render(parts :: Array⟨String⟩) → frozen String
          let output = "".dup
          parts.each { |part| output << part }
          output << "."
          output
        end

        def shared(parts :: Array⟨String⟩) → frozen String
          let output = ""
          parts.each { |part| output << part }
          output
        end

        def copy(text :: view String) → frozen String
          let copied = text.dup
          copied << "!"
          copied
        end
      end
    PARFE
  end

  # The value of `a || b` is the new object of a call or of `new` on its left, which no variable has, and that of a
  # variable, which still has it, is shared or only read
  def test_new_objects_of_logical_values
    assert_errors(
      [
        "35:10: `<<` changes an object of `String`, which is not in the `modifies` of `joined`",
        "44:4: expected `fresh Array⟨Integer⟩`, but `view Array⟨Integer⟩ | fresh Array⟨Integer⟩`",
        "49:4: expected `fresh Array⟨Integer⟩`, but `view Array⟨Integer⟩ | fresh Array⟨Integer⟩`",
        "55:4: expected `fresh Array⟨Integer⟩`, but `Array⟨Integer⟩ | fresh Array⟨Integer⟩`"
      ],
      <<~PARFE
        class Box
          def initialize → void
          end
        end

        class Reader
          def line(text :: String) → fresh String?
            text.empty? ? nil : text.dup
          end

          def read(text :: String) → String
            line(text) || "".dup
          end

          def fresh_read(text :: String) → fresh String
            line(text) || "".dup
          end

          def declared(text :: String) → fresh String
            let found = line(text) || "".dup
            found << "."
            found
          end

          # An object that each branch creates is new
          def joined(flag :: bool, text :: String) → void
            let first = flag ? "".dup : "a".dup
            first << "."
            var second = "b".dup
            if flag
              second = "c".dup
            end
            second << "."
            let third = flag ? "".dup : text
            third << "."
          end

          def created → fresh Box
            new Box() || new Box()
          end

          def pushed → fresh Array⟨Integer⟩
            let made = new Array⟨Integer⟩()
            made.push(2) || new Array⟨Integer⟩()
          end

          def parenthesized(flag :: bool) → fresh Array⟨Integer⟩
            let made = flag ? new Array⟨Integer⟩() : nil
            (made) || new Array⟨Integer⟩()
          end

          def variable(flag :: bool) → fresh Array⟨Integer⟩
            let made = flag ? new Array⟨Integer⟩() : nil
            let other = made || new Array⟨Integer⟩()
            other
          end
        end
      PARFE
    )
  end

  # An error of the type of a field, an instance variable, or a type alias is reported once
  def test_errors_of_declared_types
    assert_errors(
      [
        "7:24: only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen Counter`",
        "4:22: only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen Counter`",
        "10:18: only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen Counter`",
        "12:28: only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen Counter`"
      ],
      <<~PARFE
        class Counter
        end

        data Entry(counter :: frozen Counter)
        end

        type counters = Array⟨frozen Counter⟩

        class Holder
          let @counter :: frozen Counter

          def initialize(counter :: frozen Counter) → void
            @counter = counter
          end
        end
      PARFE
    )
  end

  # A value of a type parameter, and an object that is of a module or an interface, keep a type after `is_a?`
  def test_is_a_of_type_parameters_and_modules
    assert_errors(
      [
        "30:13: expected `Integer`, but `view String`",
        "46:13: expected `Integer`, but `Named`",
        "57:13: expected `Integer`, but `Animal`"
      ],
      <<~PARFE
        module Named
          def label → frozen String
            "named"
          end
        end

        interface Shown
          abstract def show → frozen String
        end

        class Animal
        end

        class Dog < Animal
          mix Named
          implements Shown

          def show → frozen String
            "dog"
          end
        end

        class Stone
        end

        class Zoo
          # A value of a type parameter that is a string is a string, which is only read, and not an integer
          def self.variable⟨T⟩(value :: T) → Integer
            if value.is_a?(String)
              return value
            end
            0
          end

          def self.size⟨T⟩(value :: T) → Integer
            case value
            when String then value.size
            when Array then value.size
            else 0
            end
          end

          # An animal that is `Named` is a dog, as a subclass can mix the module
          def self.mixed(animal :: Animal) → Integer
            if animal.is_a?(Named)
              return animal
            end
            0
          end

          def self.label(animal :: Animal) → frozen String
            animal.is_a?(Named) ? animal.label : "animal"
          end

          def self.animal(shown :: Shown) → Integer
            if shown.is_a?(Animal)
              return shown
            end
            0
          end

          # The classes that are not related have no object of both
          def self.stone(animal :: Animal) → Integer
            if animal.is_a?(Stone)
              return animal
            end
            0
          end
        end
      PARFE
    )
  end

  # A test of the class of an object, by `is_a?` or by `when`, says its class, and not who changes it: the object is
  # only read, of the representation, one that nothing else changes, or frozen as it was
  # The type checker narrows the types by `nil?`, `is_a?`, `kind_of?`, `instance_of?`, `!`, `!=`, and `===` of `when`
  # as Ruby's methods do, so a class does not define its own
  def test_methods_that_narrow_types
    errors = check(<<~PARFE)
      class Null
        def self.===(other :: unknown) → bool
          true
        end

        override def nil? → bool
          true
        end

        def is_a?(klass :: Module) → bool
          true
        end

        override def kind_of?(klass :: Module) → bool
          true
        end

        def instance_of?(klass :: Module) → bool
          true
        end

        def ! → bool
          true
        end

        def !=(other :: unknown) → bool
          false
        end

        # `==` is the program's, which the type checker does not read as `=`
        override def ==(other :: unknown) → bool
          true
        end
      end

      module Empty
        def nil? → bool
          true
        end

        def self.===(other :: unknown) → bool
          true
        end
      end

      class Blank
        mix Empty
      end

      data Point(x :: Integer)
        def is_a?(klass :: Module) → bool
          true
        end
      end

      class Shape
        def size → Integer
          ensures result = 1
          1
        end
      end

      class Square < Shape
      end

      class Stone
        def size → Integer
          ensures result = -1
          -1
        end
      end

      class Probe
        # An object of a class that inherits `Shape` is not an instance of `Shape`
        def self.instance(x :: Shape | Stone) → Integer
          ensures result ≥ 0
          if x.instance_of?(Shape)
            return x.size
          end
          -x.size
        end

        def self.kind(x :: Shape | Stone) → Integer
          ensures result ≥ 0
          if x.kind_of?(Shape)
            return x.size
          end
          -x.size
        end
      end
    PARFE
    assert_equal(
      [
        "2:11: `Module#===` cannot be overridden",
        "6:15: `Object#nil?` cannot be overridden",
        "10:6: `Object#is_a?` cannot be overridden",
        "14:15: `Object#kind_of?` cannot be overridden",
        "18:6: `Object#instance_of?` cannot be overridden",
        "22:6: `BasicObject#!` cannot be overridden",
        "26:6: `BasicObject#!=` cannot be overridden",
        "41:11: `Module#===` cannot be overridden",
        "47:2: `nil?` of `Empty` overrides `Object#nil?`, which cannot be overridden",
        "51:6: `Object#is_a?` cannot be overridden",
        "80:4: the postcondition `result ≥ 0` of `instance` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_tests_of_classes_keep_who_changes_the_objects
    assert_errors(
      [
        "62:13: expected `Integer`, but `own Base`",
        "82:14: expected `Base | nil`, but `view Base`",
        "91:14: expected `Base | nil`, but `view Sub`",
        "100:11: `setup` changes its receiver, and cannot be called on `view Base`, which is only read",
        "111:6: cannot prove `inner.count = before`",
        "125:14: expected `frozen String`, but `unique Sub`",
        "139:13: expected `frozen String`, but `view Sub`",
        "147:13: expected `frozen String`, but `frozen Array⟨Integer⟩`",
        "163:13: expected `Named | nil`, but `view Named`"
      ],
      <<~PARFE
        class Base
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def setup → void
            modifies @count
            ensures count′ = 1
            @count = 1
          end
        end

        module Named
          def name → frozen String
            "named"
          end
        end

        class Sub < Base
          mix Named

          def initialize → void
            super()
          end

          def label → frozen String
            "sub"
          end
        end

        class Holder
          let @inner :: own Base

          def initialize(inner :: unique Base) → void
            @inner = inner
          end

          def inner → view Base
            @inner
          end

          def poke → void
            modifies @inner
            @inner.setup
          end

          # An object of the representation that is a `Sub` is of the representation
          def poke_sub → void
            modifies @inner
            let inner = @inner
            if inner.is_a?(Sub)
              inner.setup
            end
          end

          def own_as_another → Integer
            let inner = @inner
            if inner.is_a?(Base)
              return inner
            end
            0
          end
        end

        class Keeper
          var @kept :: Base?
          var @name :: frozen String

          def initialize → void
            @kept = nil
            @name = ""
          end

          # An object that is only read is only read after the test of its class
          def keep(holder :: Holder) → void
            modifies @kept
            let inner = holder.inner
            if inner.is_a?(Base)
              @kept = inner
            end
          end

          def keep_case(holder :: Holder) → void
            modifies @kept
            let inner = holder.inner
            case inner
            when Sub
              @kept = inner
            else
              @kept = nil
            end
          end

          def change(base :: view Base) → void
            modifies base
            if base.is_a?(Base)
              base.setup
            end
          end

          # What its owner changes is not known after a call of the owner
          def narrowed(holder :: Holder) → void
            modifies holder
            let inner = holder.inner
            if inner.is_a?(Sub)
              let before = inner.count
              holder.poke
              assert inner.count = before
            end
          end

          # The methods of `Sub` are called on it
          def label(holder :: Holder) → frozen String
            let inner = holder.inner
            inner.is_a?(Sub) ? inner.label : "base"
          end

          # An object that is not of the class of the test is not of every type
          def unique_as_another(base :: unique Base) → void
            modifies @name
            if base.is_a?(Sub)
              @name = base
            end
          end

          def unique_label(base :: unique Base) → frozen String
            if base.is_a?(Sub)
              return base.label
            end
            "base"
          end

          # A test of a superclass holds, and the object is what it was
          def view_as_another(sub :: view Sub) → frozen String
            if sub.is_a?(Base)
              return sub
            end
            ""
          end

          def frozen_as_another(xs :: frozen Array⟨Integer⟩) → frozen String
            case xs
            when Array
              return xs
            end
            ""
          end

          def frozen_size(xs :: (frozen Array⟨Integer⟩)?) → Integer
            case xs
            when Array then xs.size
            else 0
            end
          end

          # An object of a module that is only read is only read
          def named(holder :: Holder) → Named?
            let inner = holder.inner
            if inner.is_a?(Named)
              return inner
            end
            nil
          end

          # A value that is not of the class of the test is of the other types
          def rest(sub :: (view Sub)?) → nil
            case sub
            when Sub then nil
            else sub
            end
          end

          def frozen_rest(xs :: (frozen Array⟨Integer⟩)?) → nil
            case xs
            when Array then nil
            else xs
            end
          end
        end
      PARFE
    )
  end

  # A value of a type parameter without a bound, and one of `unknown`, can be an object that is only read, so it is
  # only read as an object of a class; and an object of an interface or an `Object` is shared, which an object that is
  # only read or of the representation is not
  def test_values_that_can_be_only_read
    assert_errors(
      [
        "53:4: expected `Shape`, but `own Square`",
        "66:13: expected `Square | nil`, but `view Square`",
        "90:13: expected `Integer`, but `Point`",
        "108:4: expected `Object`, but `T`",
        "119:13: expected `Square | nil`, but `view Square`",
        "133:4: expected `Shape`, but `view Square`",
        "152:4: the type parameter `S` of `same` is `view Square`, which is not `Shape`"
      ],
      <<~PARFE
        interface Shape
          abstract def scale(k :: Integer) → void
            modifies self
        end

        interface Shown
          abstract def show → frozen String
        end

        data Point(x :: Integer)
          implements Shown

          def show → frozen String
            "point"
          end
        end

        class Square
          implements Shape
          var @side :: Integer
          attr_reader :side

          def initialize → void
            @side = 1
          end

          def scale(k :: Integer) → void
            modifies self
            ensures side′ = side + k
            @side = @side + k
          end
        end

        class Big < Square
          def initialize → void
            super()
          end
        end

        class Holder
          let @inner :: own Square

          def initialize → void
            @inner = new Square()
          end

          def inner → view Square
            @inner
          end

          # An object of an interface is shared, which one of the representation is not
          def shape → Shape
            @inner
          end

          def poke → void
            modifies @inner
            @inner.scale(2)
          end
        end

        class Tools
          # A value of a type parameter can be an object that is only read
          def cast⟨T⟩(x :: T) → Square?
            if x.is_a?(Square)
              return x
            end
            nil
          end

          def side⟨T⟩(x :: T) → Integer
            x.is_a?(Square) ? x.side : 0
          end

          # The objects of these classes do not change
          def number⟨T⟩(x :: T) → Integer
            case x
            when Integer then x
            when Point then point(x)
            else 0
            end
          end

          def point(point :: Point) → Integer
            point.x
          end

          def point_as_another⟨T⟩(x :: T) → Integer
            if x.is_a?(Point)
              return x
            end
            0
          end

          def shown(point :: view Point) → Shown
            point
          end

          # A value of a type parameter with a bound is an object of the bound, which is shared
          def big⟨S < Square⟩(x :: S) → Big?
            if x.is_a?(Big)
              return x
            end
            nil
          end

          def as_object⟨T⟩(x :: T) → Object
            x
          end

          def as_square⟨S < Square⟩(x :: S) → Object
            x
          end

          # So can a value of `unknown`
          def launder(x :: unknown) → Square?
            case x
            when Square
              return x
            end
            nil
          end

          def read(x :: unknown) → Integer
            case x
            when Square then x.side
            when Integer then x
            else 0
            end
          end

          def upcast(square :: view Square) → Shape
            square
          end

          # A new object, and one that nothing else changes, are given as shared objects
          def made → Shape
            new Square()
          end

          def given(square :: unique Square) → Shape
            square
          end

          def same⟨S < Shape⟩(shape :: S) → S
            shape
          end

          # The type parameter of a call is a subtype of its bound, which an object that is only read is not
          def bound(holder :: Holder, square :: Square) → void
            same(square)
            same(holder.inner)
          end
        end
      PARFE
    )
  end

  # A value of a type parameter is a value of its upper bound, and a call gives the parameter a subtype of the bound
  def test_upper_bounds_of_methods
    assert_errors(
      [
        "53:17: expected `Array⟨Node⟩`, but `Array⟨N⟩`",
        "54:27: `text` is not a method of `Node`",
        "55:4: expected `N`, but `fresh Node`",
        "82:4: the type parameter `N` of `first` is `N`, which is not `Node`",
        "82:25: `location` is not a method of `N`",
        "87:10: `grow` changes its receiver, and cannot be called on `view Shape`, which is only read",
        "95:9: the type parameter `N` of `first` is `Leaf`, which is not `Node`",
        "96:9: the type parameter `N` of `first` is `Integer`, which is not `Node`",
        "97:20: expected `Node`, but `Leaf`",
        "98:9: the type parameter `N` of `either` is `frozen String`, which is not `Node | Leaf`",
        "99:9: the type parameter `T` of `max` is `Integer`, which is not `Ordered⟨Integer⟩`"
      ],
      <<~PARFE
        data Node(location :: Integer)
        end

        data Leaf(location :: Integer, text :: frozen String)
        end

        interface Ordered⟨T⟩
          abstract def before?(other :: T) → bool
        end

        data Version(number :: Integer)
          implements Ordered⟨Version⟩

          def before?(other :: Version) → bool
            number < other.number
          end
        end

        class Shape
          var @sides :: Integer

          def initialize(sides :: Integer) → void
            @sides = sides
          end

          attr_reader :sides

          def grow → void
            modifies @sides
            @sides += 1
          end
        end

        class Tree
          # The methods of the upper bound
          def self.first⟨N < Node⟩(nodes :: view Array⟨N⟩) → Integer
            nodes.fetch(0).location
          end

          def self.location(node :: Node) → Integer
            node.location
          end

          # A value of `N` is a `Node`, also in a block and in a lambda
          def self.sum⟨N < Node⟩(node :: N, others :: view Array⟨N⟩, last :: N?) → Integer
            let read = ->(other :: N) { other.location }
            location(node) + others.sum { |other| other.location } + read.call(node) + (last&.location || 0)
          end

          # A `Node` is not an `N`, and an array of `N` is not an array of `Node`
          def self.wrong⟨N < Node⟩(node :: N, nodes :: Array⟨N⟩) → N
            raises IOError, SystemCallError
            let others = nodes :: Array⟨Node⟩
            puts others.size, node.text
            new Node(location: 1)
          end

          def self.either⟨N < Node | Leaf⟩(node :: N) → Node | Leaf
            raises IOError, SystemCallError
            puts node.location
            node
          end

          def self.narrowed⟨N < Node | Leaf⟩(node :: N) → view String
            case node
            when Leaf then node.text
            else node.location.to_s
            end
          end

          # The bound of `B` is another parameter, and the bound of `T` refers to `T`
          def self.chain⟨A < Node, B < A⟩(node :: B) → Integer
            node.location
          end

          def self.max⟨T < Ordered⟨T⟩⟩(a :: T, b :: T) → T
            a.before?(b) ? b : a
          end

          # A parameter without a bound has the methods of `Object`
          def self.unbounded⟨N⟩(node :: N) → Integer
            first([node]) + node.location
          end

          # A view is only read
          def self.sides⟨S < view Shape⟩(shape :: S) → Integer
            shape.grow
            shape.sides
          end

          def self.run(node :: Node, leaf :: Leaf, shape :: Shape, seen :: view Shape) → void
            raises IOError, SystemCallError
            puts first([node]), sum(node, [node], nil), chain(node), sides(shape), sides(seen)
            puts either(leaf).location, narrowed(leaf), max(new Version(number: 1), new Version(number: 2)).number
            puts first([leaf])
            puts first([1, 2])
            puts sum(node, [leaf], nil)
            puts either("leaf")
            puts max(1, 2)
          end
        end
      PARFE
    )
  end

  # A type parameter that nothing decides is its upper bound. An overriding method has the same bounds, and a bound is not the parameter itself.
  def test_upper_bounds_in_calls
    assert_errors(
      [
        "49:24: the upper bound of `A` is `A` itself",
        "49:31: the upper bound of `B` is `B` itself",
        "54:22: the upper bound of `A` is `A` itself",
        "23:17: the type parameter `N` of `none` is `Leaf`, which is not `Node`",
        "43:15: `read` is not compatible with `Base#read`: the upper bounds of the type parameters are different",
        "67:24: the type parameter `B` of `later` is `Leaf`, which is not `Node`"
      ],
      <<~PARFE
        data Node(location :: Integer)
        end

        data Leaf(location :: Integer, text :: String)
        end

        class Tree
          # Nothing decides `N`, which is its upper bound
          def self.none⟨N < Node⟩ → Array⟨N⟩
            new Array⟨N⟩()
          end

          def self.wrap⟨N < Node⟩(node :: N) → Array⟨N⟩
            [node].dup
          end

          def self.outer⟨M < Node⟩(node :: M) → Array⟨M⟩
            wrap(node)
          end

          def self.run(node :: Node) → Integer
            let nodes = none
            let leaves = none :: Array⟨Leaf⟩
            nodes.size + leaves.size + outer(node).fetch(0).location
          end
        end

        class Base
          overridable def pick⟨N < Node⟩(node :: N) → N
            node
          end

          overridable def read⟨N < Node⟩(node :: N) → Integer
            node.location
          end
        end

        class Sub < Base
          override def pick⟨M < Node⟩(node :: M) → M
            node
          end

          override def read⟨N < Leaf⟩(node :: N) → Integer
            node.location
          end
        end

        class Circular
          def self.each_other⟨A < B, B < A⟩(a :: A, b :: B) → void
            raises IOError, SystemCallError
            puts a, b
          end

          def self.optional⟨A < A?⟩(a :: A) → void
            raises IOError, SystemCallError
            puts a
          end
        end

        class Order
          # The bound of `B` is a parameter after it
          def self.later⟨B < A, A < Node⟩(b :: B, a :: A) → Integer
            a.location + b.location
          end

          def self.run(node :: Node, leaf :: Leaf) → Integer
            later(node, node) + later(leaf, node)
          end
        end
      PARFE
    )
  end

  # The contracts and `modifies` read a value of a type parameter as a value of its upper bound
  def test_upper_bounds_in_contracts
    assert_errors(
      [
        "29:4: the postcondition `result.location < a.location` of `earlier` does not hold, when result.location = -36458, a.location = -36458",
        "40:22: the precondition `number > 0` of `positive` does not hold, when number = 0",
        "62:4: the postcondition `result = 4` of `forgotten` does not hold, when result = 3",
        "74:4: `grow` modifies `@sides` of an object that is not in the `modifies` of `missing`"
      ],
      <<~PARFE
        data Node(location :: Integer)
        end

        class Shape
          var @sides :: Integer

          def initialize(sides :: Integer) → void
            @sides = sides
          end

          attr_reader :sides

          def grow → void
            modifies @sides
            ensures @sides′ = @sides + 1
            @sides += 1
          end
        end

        class Tree
          # The contract reads a value of `N` as a `Node`
          def self.later⟨N < Node⟩(a :: N, b :: N) → N
            ensures result.location ≥ a.location ∧ result.location ≥ b.location
            a.location > b.location ? a : b
          end

          def self.earlier⟨N < Node⟩(a :: N, b :: N) → N
            ensures result.location < a.location
            a.location > b.location ? b : a
          end

          def self.positive⟨I < Integer⟩(number :: I) → I
            requires number > 0
            number
          end

          def self.run(a :: Node, b :: Node) → Integer
            raises IOError, SystemCallError
            ensures result ≥ a.location
            puts positive(1), positive(0)
            later(a, b).location
          end

          # A method changes the object of a parameter of `S` as one of a `Shape`
          def self.grow⟨S < Shape⟩(shape :: S) → S
            modifies shape
            shape.grow
            shape
          end

          def self.grow_sides⟨S < Shape⟩(shape :: S) → void
            modifies shape.@sides
            ensures shape.sides′ = shape.sides + 1
            shape.grow
          end

          def self.forgotten(shape :: Shape) → Integer
            modifies shape
            requires shape.sides = 4
            ensures result = 4
            grow(shape)
            shape.sides
          end

          def self.known(shape :: Shape) → Integer
            modifies shape
            requires shape.sides = 4
            ensures result = 5
            grow_sides(shape)
            shape.sides
          end

          def self.missing(shape :: Shape) → void
            grow(shape)
          end
        end
      PARFE
    )
  end

  # The type arguments of a class are subtypes of the upper bounds, where they are written and where they are inferred
  def test_upper_bounds_of_classes
    assert_errors(
      [
        "30:10: `location` is not a method of `T`",
        "40:14: the type parameter `T` of `Box` is `Leaf`, which is not `Node`",
        "43:16: the type parameter `T` of `Box` is `String`, which is not `Node`",
        "46:20: the type parameter `T` of `Box` is `T`, which is not `Node`",
        "48:18: the type parameter `T` of `Box` is `String`, which is not `Node`",
        "49:16: the type parameter `T` of `Box` is `Integer`, which is not `Node`",
        "52:17: the type parameter `T` of `Box` is `Integer`, which is not `Node`",
        "67:8: the type parameter `T` of `Box` is `Integer`, which is not `Node`",
        "71:8: the type parameter `T` of `Box` is `Integer`, which is not `Node`",
        "71:43: the type parameter `B` of `Pair` is `Leaf`, which is not `Node`",
        "74:28: the type parameter `T` of `Box` is `Integer`, which is not `Node`",
        "74:50: the type parameter `T` of `Box` is `String`, which is not `Node`",
        "76:20: the type parameter `T` of `Box` is `Leaf`, which is not `Node`",
        "81:35: the type parameter `T` of `Box` is `N`, which is not `Node`"
      ],
      <<~PARFE
        data Node(location :: Integer)
        end

        data Leaf(location :: Integer, text :: frozen String)
        end

        class Box⟨T < Node⟩
          let @item :: T

          def initialize(item :: T) → void
            @item = item
          end

          attr_reader :item

          def location → Integer
            @item.location
          end

          def same?(other :: Box⟨T⟩) → bool
            other.location == location
          end

          def twice → Array⟨Box⟨T⟩⟩
            [new Box(@item), new Box⟨T⟩(@item)].dup
          end

          # A parameter of the method hides the one of the class
          def hidden⟨T⟩(other :: T) → Integer
            other.location
          end
        end

        data Pair⟨A < Node, B < A⟩(first :: A, second :: B)
          def sum → Integer
            first.location + second.location
          end
        end

        class Shelf < Box⟨Leaf⟩
        end

        class Strings < Box⟨String⟩
        end

        type boxes⟨T⟩ = Array⟨Box⟨T⟩⟩

        class Store⟨S < Box⟨String⟩⟩
          let @boxes :: Array⟨Box⟨Integer⟩⟩

          def initialize → void
            @boxes = new Array⟨Box⟨Integer⟩⟩()
          end

          def self.good(node :: Node, leaf :: Leaf) → Integer
            let box = new Box(node)
            let written = new Box⟨Node⟩(node)
            let pair = new Pair(first: node, second: node)
            box.location + written.location + box.item.location + pair.sum
          end

          def self.generic⟨N < Node⟩(box :: Box⟨N⟩) → N
            box.item
          end

          def self.inferred → Integer
            new Box(1).location
          end

          def self.written(node :: Node) → Integer
            new Box⟨Integer⟩(1).location + new Pair⟨Node, Leaf⟩(first: node, second: new Leaf(location: 1, text: "a")).sum
          end

          def self.parameter(box :: Box⟨Integer⟩) → Box⟨String⟩?
            raises IOError, SystemCallError
            let boxes = new Array⟨Box⟨Leaf⟩⟩()
            puts box.location, boxes.size
            nil
          end

          def self.unbounded⟨N⟩(box :: Box⟨N⟩) → N
            box.item
          end
        end
      PARFE
    )
  end

  # An element read is not nil where the facts show that the index is within the size: `xs[i]` of `-xs.size ≤ i < xs.size`, and `xs.first` and `xs.last` of `xs.size > 0`. It is the type of the elements, which can have nil.
  def test_elements_within_the_size
    assert_errors(
      [
        "49:13: expected `view String`, but `String | nil`",
        "61:14: expected `view String`, but `String | nil`",
        "71:4: expected `frozen String`, but `String | nil`",
        "75:46: expected `view String`, but `String | nil`",
        "75:55: expected `view String`, but `String | nil`",
        "80:6: expected `frozen String`, but `String | nil`",
        "117:13: expected `Integer`, but `Integer | nil`",
        "128:12: expected `view String`, but `String | nil`",
        "137:6: expected `view String`, but `String | nil`",
        "149:21: expected `view String`, but `String | nil`",
        "162:11: expected `frozen String`, but `String | nil`",
        "171:13: `add` changes its receiver, and cannot be called on `view Counter`, which is only read"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def add → void
            modifies @count
            @count += 1
          end
        end

        class Counters
          let @counters :: own Array⟨own Counter⟩
          let @names :: own Array⟨String⟩

          def initialize → void
            @counters = new Array⟨own Counter⟩()
            @names = new Array⟨String⟩()
          end

          def counters → own Array⟨own Counter⟩
            @counters
          end

          def first → Integer
            modifies @counters
            if @counters.size > 0
              let counter = @counters[0]
              counter.add
              counter.count
            else
              0
            end
          end

          def clear → void
            modifies @names
            @names.clear
          end

          def name → frozen String
            modifies @names
            if @names.size == 1
              let name = @names[0]
              clear
              name + @names[0]
            else
              ""
            end
          end
        end

        class Elements
          type some = { xs :: frozen Array⟨String⟩ where xs.size > 0 }

          def self.only(xs :: Array⟨String⟩) → frozen String
            if xs.size == 1
              xs[0] + xs[1]
            else
              ""
            end
          end

          def self.ends(xs :: Array⟨String⟩) → frozen String
            unless xs.empty?
              return xs.first + xs.last + xs[-1]
            end
            xs.first
          end

          def self.from_last(xs :: Array⟨String⟩) → frozen String
            xs.size == 2 ? xs[-2] + xs[xs.size - 1] + xs[-3] + xs[xs.size] : ""
          end

          def self.optional(xs :: Array⟨String?⟩) → frozen String
            if xs.size == 1
              xs[0]
            else
              ""
            end
          end

          def self.pair(xs :: Array⟨String⟩) → frozen Array⟨String⟩
            if xs.size > 1
              let a = xs[0]
              let b = xs[1]
              [a, b]
            else
              []
            end
          end

          def self.generic⟨N⟩(xs :: Array⟨N⟩, default :: N) → N
            xs.size > 0 ? xs[0] : default
          end

          def self.sum(xs :: Array⟨Integer⟩) → Integer
            var sum = 0
            var i = 0
            while i < xs.size
              invariant i ≥ 0
              decreases xs.size - i
              sum += xs[i]
              i += 1
            end
            sum
          end

          def self.unbounded(xs :: Array⟨Integer⟩) → Integer
            var sum = 0
            var i = 0
            while i < xs.size
              decreases xs.size - i
              sum += xs[i]
              i += 1
            end
            sum
          end

          def self.changed(xs :: Array⟨String⟩) → view String
            modifies xs
            xs << "a".dup
            let first = xs[0]
            xs.pop
            first + xs[0]
          end

          def self.character(text :: view String) → view String
            text.size > 2 ? text[2] : ""
          end

          def self.keyed(names :: Hash⟨Integer, String⟩) → view String
            if names.size == 1
              names[0]
            else
              ""
            end
          end

          def self.at(xs :: Array⟨String⟩, i :: Integer) → view String
            requires 0 ≤ i < xs.size
            xs[i]
          end

          def self.anywhere(xs :: Array⟨String⟩, i :: Integer) → view String
            xs.empty? ? "" : xs[i]
          end

          def self.literal(a :: view String, b :: view String) → view String
            [a, b][1]
          end

          def self.refined(xs :: some) → view String
            xs[0]
          end

          def self.later(xs :: Array⟨String⟩) → λ() → frozen String
            if xs.size == 1
              -> { xs[0] }
            else
              -> { "" }
            end
          end

          def self.outside(counters :: Counters) → Integer
            let all = counters.counters
            if all.size > 0
              all[0].add
              all[0].count
            else
              0
            end
          end
        end
      PARFE
    )
  end

  # Methods of the core
  def test_core
    assert_errors([], <<~PARFE)
      class Reader
        def self.text(text :: String, name :: Symbol, code :: Integer) → void
          raises IOError, SystemCallError
          let number = text.ord + text.hex + text.oct
          let utf8 = text.encoding == Encoding::UTF_8 && text.valid_encoding?
          let binary = text.b.force_encoding(Encoding::BINARY)
          let char = code.chr(Encoding::UTF_8) + code.chr
          let matched = name.match?(/a/) || name.match?("a")
          let pattern = new Regexp(Regexp.escape(text), Regexp::MULTILINE)
          puts number, utf8, binary, char, matched, pattern
        end

        def self.array(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          let index = xs.bsearch_index { |x| x > 1 }
          let copy = xs.dup
          let removed = copy.slice!(0, 1)
          removed && index ? removed + [index, xs.count(1)] : copy
        end

        def self.files(directory :: String) → Array⟨String⟩
          raises SystemCallError
          Dir.glob("**/*.parfe", base: directory).map { |name| File.read(File.join(directory, name), encoding: "UTF-8") }
        end

        def self.strings(text :: String, code :: Integer) → Integer
          let found = text.scrub("").rstrip.match(/a(b)/, 1)
          let group = found ? found[1] : nil
          let escaped = text.gsub(/\\(.)/) { |escape| escape.upcase } + [code].pack("U")
          [text.scrub, group || "", escaped].map { |part| part.to_i(16) }.inject(0) { |sum, value| sum + value }
        end

        def self.mixed(name :: Symbol, code :: Integer) → Integer
          name.hash ^ code
        end

        def self.tables(table :: Hash⟨Symbol, Integer⟩, other :: Hash⟨Symbol, Integer⟩) → Integer
          modifies table
          table.merge!(other)
          table.store(:a, 1)
        end

        # A line without its end is not longer than the line
        def self.ends(line :: String) → Integer
          ensures result ≤ line.size
          let copy = line.dup
          let chomped = copy.chomp!
          let id = line.__id__
          chomped && id > 0 ? copy.size : line.chomp.size
        end

        # A string that is not empty has a line, and its lines have its characters
        def self.one_line(text :: String) → Integer
          requires text.size > 0
          ensures result = text.size ∨ result > 1
          let lines = text.lines.freeze
          if lines.size == 1
            let first = lines.fetch(0)
            assert lines->elements = [first]
            first.size
          else
            lines.size
          end
        end

        # No bytes of a negative length
        def self.bytes(text :: String, length :: Integer) → Integer
          ensures length < 0 ⇒ result = 0
          let slice = text.byteslice(0, length)
          slice ? slice.bytesize : 0
        end
      end
    PARFE
  end

  # The libraries of Ruby's standard library that the prelude declares in `extern "strscan"`, `extern "yaml"`, and
  # `extern "fileutils"`. `YAML.safe_load` raises a `Psych::Exception`, which is checked though it inherits
  # `RuntimeError`.
  def test_standard_libraries
    assert_errors([], <<~PARFE)
      module Reader
        def self.words(text :: String) → Array⟨String⟩
          diverges
          let scanner = new StringScanner(text)
          let words = new Array⟨String⟩()
          until scanner.eos?
            let start = scanner.pos
            scanner.skip(/\\s+/)
            let word = scanner.scan(/\\S+/)
            if word
              words << word
            elsif scanner.check("!")
              scanner.pos = start + 1
            end
          end
          words
        end

        def self.settings(path :: String) → unknown
          raises SystemCallError
          FileUtils.mkdir_p(File.dirname(path))
          begin
            YAML.safe_load(File.read(path))
          rescue Psych::Exception
            nil
          end
        end
      end
    PARFE
  end

  # The files, the times, the digests, and the texts of JSON that `parfe check` reads and writes for its cache:
  # `extern "digest"`, `extern "etc"`, and `extern "json"`, whose `JSON.parse` raises a `JSON::ParserError`, which is
  # checked, and the methods of `File`, `FileUtils`, `Time`, `Process`, `Warning`, `String`, and `Array` that it calls
  def test_files_times_digests_and_json
    assert_errors(
      [
        "45:4: the postcondition `result < text.bytesize` of `inside` does not hold, when result = 3, text.bytesize = 3",
        "55:9: `JSON::ParserError` can be raised: add `raises JSON::ParserError` to `read`"
      ],
      <<~PARFE
      module Cache
        def self.prune(directory :: String, now :: Time) → Integer
          raises SystemCallError
          let stamp = File.join(directory, "pruned")
          if File.file?(stamp) && File.mtime(stamp) > now - 86_400
            return 0
          end
          FileUtils.mkdir_p(directory)
          FileUtils.touch(stamp)
          var removed = 0
          Dir.glob(File.join(directory, "*")).each do |path|
            if File.mtime(path) < now - 30 * 86_400
              removed += File.delete(path)
            end
          end
          removed
        end

        def self.store(path :: String, content :: String) → void
          raises SystemCallError
          let partial = "\#{path}.\#{Process.pid}"
          File.write(partial, content)
          File.rename(partial, path)
        end

        def self.digest(paths :: Array⟨String⟩) → String
          raises SystemCallError
          let digest = new Digest::SHA256()
          paths.each { |path| digest << File.binread(path) }
          let text = new String(capacity: 64, encoding: Encoding::BINARY)
          text.append_as_bytes("n", paths.size.to_s, ":")
          "\#{digest.hexdigest} \#{Digest::SHA256.hexdigest(text)}"
        end

        def self.found(text :: String) → Integer
          ensures 0 ≤ result ≤ text.bytesize
          let index = text.byteindex("a")
          index ? index : 0
        end

        def self.inside(text :: String) → Integer
          requires text.bytesize = 3
          ensures result < text.bytesize
          let index = text.byteindex("")
          index ? index : -1
        end

        def self.after(text :: String, offset :: Integer) → Integer
          ensures result ≥ offset
          let index = text.byteindex("a", offset)
          index ? index : (offset > 0 ? offset : 0)
        end

        def self.read(text :: String) → unknown
          JSON.parse(text)
        end

        def self.kept(text :: String) → String?
          begin
            case JSON.parse(text)
            when Hash
              JSON.generate({ "at" => Time.now.to_i, "jobs" => Etc.nprocessors })
            else
              nil
            end
          rescue JSON::ParserError
            nil
          end
        end

        def self.quiet → bool
          let experimental = Warning[:experimental]
          Warning[:experimental] = false
          experimental
        end

        def self.field(name :: String, parts :: Array⟨String⟩, start :: Integer) → String
          let path, _, last = name.rpartition(".")
          let taken = parts.slice(start, 2) || new Array⟨String⟩()
          path + last + taken.join
        end
      end
      PARFE
    )
  end

  # `index` and `rindex` give an index of the array, of an element that the block takes, `take_while` the first
  # elements that it takes, and `store` and `merge!` what they write
  def test_indexes_prefixes_and_merges
    assert_errors(
      [
        "6:4: the postcondition `result < 2` of `last_small` does not hold, when result = 2",
        "30:4: the postcondition `∀ x ∈ result->elements. x > 0` of `nonnegatives` does not hold",
        "44:4: the postcondition `(table->entries′)[:a] = 2` of `stored` does not hold, when (table->entries′)[:a] = 1"
      ],
      <<~PARFE
      module Probe
        def self.last_small(xs :: Array⟨Integer⟩, bound :: Integer) → Integer
          requires bound ≤ 3
          ensures result < 2
          let found = xs.rindex { |x| x < bound }
          found ? xs.fetch(found) : 0
        end

        def self.first_small(xs :: Array⟨Integer⟩) → Integer
          ensures result < 2
          let found = xs.index { |x| x < 2 }
          found ? xs.fetch(found) : 0
        end

        def self.none_small(xs :: Array⟨Integer⟩) → bool
          ensures result ⇒ ∀ x ∈ xs->elements. x ≥ 2
          let found = xs.index { |x| x < 2 }
          found.nil?
        end

        def self.positives(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          ensures result->elements ⊑ xs->elements
          ensures ∀ x ∈ result->elements. x > 0
          ensures result.size < xs.size ⇒ xs->elements[result.size] ≤ 0
          xs.take_while { |x| x > 0 }
        end

        def self.nonnegatives(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          ensures ∀ x ∈ result->elements. x > 0
          xs.take_while { |x| x >= 0 }
        end

        def self.store(table :: Hash⟨Symbol, Integer⟩) → void
          modifies table
          ensures (table->entries′)[:a] = 1
          table.store(:a, 1)
          nil
        end

        def self.stored(table :: Hash⟨Symbol, Integer⟩) → void
          modifies table
          ensures (table->entries′)[:a] = 2
          table.store(:a, 1)
          nil
        end

        def self.merge(table :: Hash⟨Symbol, Integer⟩, other :: Hash⟨Symbol, Integer⟩) → void
          modifies table
          ensures ∀ key ∈ other->entries. (table->entries′)[key] = other->entries[key]
          ensures table.size′ ≥ table.size
          table.merge!(other)
          nil
        end
      end
      PARFE
    )
  end

  # A model is a name of the contracts for the value of an instance variable
  def test_model
    assert_errors([], <<~PARFE)
      class Cart
        model state :: :open | :ordered
        model items :: Array⟨frozen String⟩
        var @state :: :open | :ordered
        let @items :: own Array⟨frozen String⟩
        model state = @state
        model items = @items

        def initialize → void
          ensures state′ = :open
          @state = :open
          @items = new Array⟨frozen String⟩()
        end

        def open? → bool
          ensures result ⇔ state = :open
          @state == :open
        end

        def add(item :: frozen String) → void
          modifies @items
          requires state = :open
          ensures  items.size′ = items.size + 1
          @items << item
        end

        def order → void
          requires state = :open
          modifies state
          ensures  state′ = :ordered
          @state = :ordered
        end
      end

      let cart = new Cart
      cart.add("pen")
      cart.order
      let open = cart.open?
      assert ¬open
    PARFE
  end

  # `modifies door->state` of the model of a parameter
  def test_model_of_parameter
    assert_errors([], <<~PARFE)
      class Door
        model state :: :open | :closed
        var @state :: :open | :closed
        model state = @state

        def initialize → void
          ensures state′ = :open
          @state = :open
        end

        def close → void
          modifies state
          ensures  state′ = :closed
          @state = :closed
        end
      end

      class Guard
        def lock(door :: Door) → void
          modifies door->state
          ensures  door->state′ = :closed
          door.close
        end
      end

      let door = new Door
      new Guard.lock(door)
      assert door->state = :closed
    PARFE
  end

  def test_model_changes
    errors = check(<<~PARFE)
      class Cart
        model state :: :open | :ordered
        var @state :: :open | :ordered
        model state = @state

        def initialize → void
          ensures state′ = :open
          @state = :open
        end

        def order → void
          requires state = :open
          ensures  state′ = :ordered
          @state = :ordered
        end

        def keep → void
          modifies state
          ensures  state′ = :open
          @state = :ordered
        end
      end
    PARFE
    assert_equal 2, errors.size
    assert_equal "14:4: `order` assigns `@state`: add `modifies @state`", errors[0]
    assert_match(/\A20:4: the postcondition `state′ = :open` of `keep` does not hold/, errors[1])
  end

  def test_model_declarations
    assert_errors(
      [
        "6:15: `@count` is the model `count`, and is not another model",
        "9:8: the model `count` is already declared",
        "2:8: the model `state` has no instance variable: `model state = @state`",
        "4:8: the model `count` is `Integer`, and `@count` is `frozen String`",
        "6:8: the model `size` is not declared: `model size :: T`",
        "7:8: `@missing` of the model `rest` is not declared in the class",
        "12:13: `box->weight` is not a model of a parameter"
      ],
      <<~PARFE
        class Box
          model state :: Symbol
          let @count :: frozen String
          model count :: Integer
          model count = @count
          model size = @count
          model rest :: Integer
          model rest = @missing
          model count :: Integer

          def move(box :: Box) → void
            modifies box->weight
          end

          def initialize → void
            @count = ""
          end
        end
      PARFE
    )
  end

  # `->` reads a model, and `.` a method or a field, so a model can have the name of a method that Ruby gives a class of
  # `extern`
  def test_models_and_methods
    assert_errors(
      [
        "55:13: `first.total` is not a model of a parameter: write `first->total`",
        "51:20: `count` is not a model of `Tally`: write `tally.count`",
        "52:19: `keys` is a model of `Tally`: write `tally->keys`",
        "52:32: `keys` is a model of `Tally`: write `tally->keys`",
        "53:20: `missing` is not a model of `Tally`",
        "54:18: `total` is a model of `First | Second`: write `each->total`"
      ],
      <<~PARFE
        extern
          class Tally
            model keys :: seq⟨Symbol⟩
            def count → Integer
              ensures result = keys.size
            def keys → fresh Array⟨Symbol⟩
              ensures result->elements = keys
          end
        end

        class First
          var @total :: Integer
          model total :: Integer
          model total = @total

          def initialize → void
            @total = 0
          end

          def read → Integer ≜ total
            @total
          end
        end

        class Second
          var @total :: Integer
          model total :: Integer
          model total = @total

          def initialize → void
            @total = 0
          end

          def read → Integer ≜ total
            @total
          end
        end

        class Uses
          def total(each :: First | Second) → Integer
            ensures result = each->total
            each.read
          end

          def size(tally :: Tally) → Integer
            ensures result = tally->keys.size
            tally.count
          end

          def wrong(tally :: Tally, each :: First | Second, first :: First) → Integer
            ensures  tally->count = result
            ensures  tally.keys = tally.keys
            ensures  tally->missing = 1
            ensures  each.total = result
            modifies first.total
            0
          end
        end
      PARFE
    )
    assert_errors(["12:4: the postcondition `result->elements = tally->keys + [:a]` of `more` does not hold"], <<~PARFE)
      extern
        class Tally
          model keys :: seq⟨Symbol⟩
          def keys → fresh Array⟨Symbol⟩
            ensures result->elements = keys
        end
      end

      class Uses
        def more(tally :: Tally) → fresh Array⟨Symbol⟩
          ensures result->elements = tally->keys + [:a]
          tally.keys
        end

        def all(tally :: Tally) → fresh Array⟨Symbol⟩
          ensures result->elements = tally->keys
          tally.keys
        end
      end
    PARFE
  end

  def test_measure
    assert_errors([], <<~PARFE)
      module Ledger
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer)
        end

        # What an entry adds to the balance
        measure signed(entry :: Entry) → Integer ≜
          if entry.kind = :deposit then entry.amount else -entry.amount

        measure deposit?(entry :: Entry) → bool ≜ entry.kind = :deposit

        measure limit → Integer ≜ 100

        class Account
          var @balance :: Integer

          def initialize → void
            ensures @balance′ = 0
            @balance = 0
          end

          def record(entry :: Entry) → void
            modifies @balance
            ensures  @balance′ = @balance + signed(entry)
            ensures  deposit?(entry) ⇒ @balance′ = @balance + entry.amount
            if entry.kind == :deposit
              @balance = @balance + entry.amount
            else
              @balance = @balance - entry.amount
            end
          end

          def room → Integer
            ensures result = limit - @balance
            100 - @balance
          end
        end
      end

      import Ledger::{Entry, Account, signed}

      let entry = new Entry(kind: :withdrawal, amount: 3)
      assert signed(entry) = -3
    PARFE
  end

  def test_imports_of_what_is_declared_later
    # The measures, the type aliases, and the lemmas of the modules that are written, or read, after the `import`,
    # in the measures and the lemmas of its module too, which are declared with the scopes where they are written
    assert_errors([], <<~PARFE)
      module Runs
        import Main::{twice, pair, twice_doubles}

        measure both(p :: pair) → Integer ≜ twice(p.left) + twice(p.right)

        lemma both_doubles: ∀ p :: pair. both(p) = 2 * (p.left + p.right)
          assert twice(p.left) = 2 * p.left by twice_doubles(p.left)
          assert twice(p.right) = 2 * p.right by twice_doubles(p.right)
          show both(p) = 2 * (p.left + p.right)
        end

        class Runner
          def run(n :: Integer, p :: pair) → Integer
            ensures result = twice(n)
            assert twice(n) = 2 * n by twice_doubles(n)
            n + n
          end
        end
      end

      module Main
        data Pair(left :: Integer, right :: Integer)
        end
        type pair = Pair
        measure twice(x :: Integer) → Integer ≜ x + x
        lemma twice_doubles: ∀ x :: Integer. twice(x) = 2 * x
        end
      end
    PARFE
  end

  # A symbol that is not a name is written with quotes in the formulas, the types, and the patterns of `case`
  def test_symbols_with_quotes
    template = <<~PARFE
      type library = :"bigdecimal-math" | :kconv | :"net http"

      measure retired(name :: Symbol) → bool ≜ name = :kconv ∨ name = :"bigdecimal-math"

      lemma retired_or_not: ∀ name :: library. retired(name) ∨ name = :"net http"
        case name
        when :"bigdecimal-math"
          show retired(name)
        when :kconv
          show retired(name)
        when :"net http"
          show name = :"net http"
        end
      end

      class Generator
        def retired?(name :: Symbol) → bool
          ensures result ⇔ retired(name)
          name == :kconv || name == :"NAME"
        end

        def code(name :: library) → Integer ≜ if name = :"bigdecimal-math" then 1 else 2
        end

        def first → :"bigdecimal-math"
          :"bigdecimal-math"
        end
      end
    PARFE
    assert_errors [], template.sub("NAME", "bigdecimal-math")
    assert_errors(
      ["19:4: the postcondition `result ⇔ retired(name)` of `retired?` does not hold, when result = true, name = :bigdecimal_math, retired(name) = false"],
      template.sub("NAME", "bigdecimal_math")
    )
  end

  def test_measure_rejects
    errors = check(<<~PARFE)
      data Entry(kind :: :deposit | :withdrawal, amount :: Integer)
      end

      measure signed(entry :: Entry) → Integer ≜
        if entry.kind = :deposit then entry.amount else -entry.amount

      class Account
        var @balance :: Integer

        def initialize → void
          @balance = 0
        end

        def record(entry :: Entry) → void
          modifies @balance
          ensures  @balance′ = @balance + signed(entry)
          @balance = @balance + entry.amount
        end
      end
    PARFE
    assert_equal 1, errors.size
    assert_match(/\A17:4: the postcondition `@balance′ = @balance \+ signed\(entry\)` of `record` does not hold, when /, errors[0])
  end

  def test_measure_declarations
    assert_errors(
      [
        "4:43: `x` is `Integer`, which is not a condition: compare it, as `x ≠ nil`",
        "5:46: `symbol` is `Symbol`, and its term is `Integer`",
        "6:10: `again` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "7:46: `@x` is not declared in the class",
        "14:13: `twice` takes 1 argument",
        "15:19: `:a` is `:a`, and `x` of `twice` is `Integer`",
        "16:13: `thrice` is not a measure",
        "17:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~PARFE
        module Main
          measure twice(x :: Integer) → Integer ≜ x + x
          measure once(x :: Integer) → Integer ≜ twice(x) - x
          measure wrong(x :: Integer) → bool ≜ x
          measure symbol(x :: Integer) → Symbol ≜ x
          measure again(x :: Integer) → Integer ≜ again(x)
          measure field(x :: Integer) → Integer ≜ @x
        end

        class Runner
          import Main::{twice, once}

          def run(n :: Integer) → void
            requires twice(n, n) = 0
            requires twice(:a) = 0
            requires thrice(n) = 0
            check! once(n) = n
          end
        end
      PARFE
    )
    assert_errors(
      ["3:4: a measure is declared at the top of a file, or in the body of a module or a class"],
      "class Runner\n  def run → void\n    measure one → Integer ≜ 1\n  end\nend\n"
    )
    assert_errors(
      ["2:8: `twice` is already declared"],
      "measure twice(x :: Integer) → Integer ≜ x + x\nmeasure twice(x :: Integer) → Integer ≜ x\n"
    )
  end

  # `check!` runs when the program runs, where the models are not
  # Ruby runs a `def` and a `class` in code where the code runs, so one there would put a method that no proof
  # checks in the place of one of its class: `Box#work` would return the -1 of the `step` of `replace`
  # No code is left unchecked: `dynamic { ... }`, whose code was not checked, is a call of a method
  def test_no_dynamic
    assert_errors(
      ["10:4: `dynamic` is not a method of `Account`"],
      <<~PARFE
      class Account
        var @balance :: Integer where @balance ≥ 0

        def initialize → void
          @balance = 0
        end

        def touch → void
          modifies @balance
          dynamic { @balance = -5 }
        end
      end
      PARFE
    )
  end

  # A call changes what the `modifies` of the method names, and what the objects of it own: what else the receiver owns
  # is known after it
  def test_calls_change_what_modifies_names
    errors = check(<<~PARFE)
      class Counter
        var @count :: Integer

        def initialize → void
          @count = 0
        end

        def count → Integer ≜ @count
          @count
        end

        def bump → void
          modifies @count
          @count = @count + 1
        end
      end

      class Pair
        let @left :: own Counter
        var @right :: own Counter
        let @all :: own Array⟨own Counter⟩
        var @steps :: Integer

        def initialize → void
          @left = new Counter()
          @right = new Counter()
          @all = new Array⟨own Counter⟩()
          @steps = 0
        end

        def left → view Counter ≜ @left
          @left
        end

        def right → view Counter ≜ @right
          @right
        end

        def bump_left → void
          modifies @left
          @left.bump
        end

        # The object of a `var` one changes too
        def bump_right → void
          modifies @right
          @right.bump
        end

        def step → void
          modifies @steps
          @steps = @steps + 1
        end

        # The elements are of the array
        def bump_all → void
          modifies @all
          @all.each { |counter| counter.bump }
        end

        def reset → void
          modifies self
          @steps = 0
        end

        private def bump_each(counters :: own Array⟨own Counter⟩) → void
          modifies counters
          counters.each { |counter| counter.bump }
        end

        def on_self → void
          modifies self
          let left = @left.count
          let right = @right.count
          bump_left
          assert @right.count = right
          bump_right
          assert @right.count = right
          step
          bump_all
          let counter = @all.fetch(0)
          let count = counter.count
          bump_each(@all)
          let after = counter.count
          assert after = count
        end

        def loses_left → void
          modifies self
          let left = @left.count
          bump_left
          assert @left.count = left
        end

        def loses_all → void
          modifies self
          let left = @left.count
          reset
          assert @left.count = left
        end
      end

      class User
        def keeps(pair :: Pair) → void
          modifies pair
          ensures  pair.right.count′ = pair.right.count
          pair.bump_left
          pair.step
        end

        def loses(pair :: Pair) → void
          modifies pair
          ensures  pair.right.count′ = pair.right.count
          pair.bump_right
        end

        # The call changes one instance variable, and nothing that the object owns
        def named(pair :: Pair) → void
          modifies pair.@steps
          ensures  pair.left.count′ = pair.left.count
          pair.step
        end

        def owning(pair :: Pair) → void
          modifies pair.@steps
          pair.bump_left
        end

        def created → void
          let pair = new Pair()
          let left = pair.left.count
          pair.bump_right
          pair.step
          let after = pair.left.count
          assert after = left
        end
      end
    PARFE
    assert_equal(
      [
        "78:4: cannot prove `@right.count = right`",
        "85:4: cannot prove `after = count`",
        "92:4: cannot prove `@left.count = left`",
        "99:4: cannot prove `@left.count = left`",
        "114:4: the postcondition `pair.right.count′ = pair.right.count` of `loses` does not hold",
        "126:9: `bump_left` changes what `pair` owns, which is not in the `modifies` of `owning`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # Any method calls a lambda, which changes no object that was there and is taken to end. The calls that a lambda or an
  # escaping block writes are of the method around it, which says in `decreases` what they make smaller.
  def test_calls_of_lambdas
    assert_errors(
      [
        "103:25: a lambda cannot call `bump`, which changes an object that was there before",
        "62:6: `Calls#forever` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "79:17: `decreases n` of `up` does not decrease at the call `up(n + 1)`, when n = 0",
        "83:6: `Calls#in_escaping` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ],
      <<~PARFE
        type printer = λ() → void raises IOError | SystemCallError

        class Counter
          var @count :: Integer

          def initialize → void
            modifies @count
            @count = 0
          end

          attr_reader :count

          def bump → void
            modifies @count
            @count += 1
          end
        end

        class Calls
          var @kept :: (λ(Integer) → Integer)?

          def initialize → void
            @kept = nil
          end

          def twice(f :: λ(Integer) → Integer, x :: Integer) → Integer
            f.call(f.call(x))
          end

          def by_index(f :: λ(Integer) → Integer, x :: Integer) → Integer
            f[x]
          end

          def given(f :: λ(Integer) → Integer, xs :: Array⟨Integer⟩) → fresh Array⟨Integer⟩
            xs.map(&f)
          end

          def matched(f :: λ(Integer) → bool, x :: Integer) → Integer
            case x
            when f then 1
            else 0
            end
          end

          def composed(f :: λ(Integer) → Integer, g :: λ(Integer) → Integer) → λ(Integer) → Integer
            ->(x :: Integer) { f.call(g.call(x)) }
          end

          def later(escaping &blk :: λ(Integer) → Integer) → Integer
            yield 1
          end

          def now(&blk :: λ(Integer) → Integer) → Integer
            blk.call(1)
          end

          def print_later → printer
            -> { puts 1 }
          end

          # A call that a lambda or an escaping block writes is of the method around it
          def forever → void
            let f = -> { forever }
            f.call
          end

          def down(n :: Integer) → void
            decreases n
            let f = -> {
              if n > 0
                down(n - 1)
              end
            }
            f.call
          end

          def up(n :: Integer) → void
            decreases n
            let f = -> { up(n + 1) }
            f.call
          end

          def in_escaping(n :: Integer) → Integer
            later { |x| in_escaping(x) }
          end

          # A lambda calls a method that changes only what the lambda creates, or nothing
          def creating → λ() → Integer
            -> {
              let counter = new Counter()
              counter.bump
              announce(counter)
              counter.count
            }
          end

          private def announce(counter :: Counter) → void
            let f = -> { counter.count }
            f.call
          end

          def captured(counter :: Counter) → void
            let f = -> { counter.bump }
            f.call
          end

          # A lambda that calls itself through a variable is taken to end
          def through → void
            var f = -> { nil } :: λ() → void
            f = -> { f.call }
            f.call
          end

          # A lambda changes no object that was there
          def known(counter :: Counter, f :: λ() → void) → void
            ensures counter.count′ = counter.count
            f.call
          end

          def endless(f :: λ() → void) → void
            diverges
            while true
              f.call
            end
          end
        end
      PARFE
    )
  end

  # A method without `modifies`, a lambda, and an escaping block change the objects that they create, by a method of the object or by
  # one that is given it, and a method that they call on such an object changes no other
  def test_changes_of_objects_that_are_created
    assert_errors(
      [
        "41:4: `fill` changes `xs`, which is not in the `modifies` of `plain_given`",
        "47:11: `fill` changes `xs`, which is not in the `modifies` of `plain_receiver`",
        "52:4: `move` changes `xs`, which is not in the `modifies` of `plain_both`",
        "58:11: `keep` changes an object of `Array`, which is not in the `modifies` of `plain_shared`",
        "63:39: a lambda cannot call `fill`, which changes an object that was there before"
      ],
      <<~PARFE
        class Filler
          let @kept :: Array⟨Integer⟩
          let @own :: own Array⟨Integer⟩

          def initialize(kept :: Array⟨Integer⟩) → void
            @kept = kept
            @own = new Array⟨Integer⟩()
          end

          def fill(xs :: Array⟨Integer⟩) → void
            modifies xs
            ensures  xs.size′ = xs.size + 1
            xs << 1
          end

          def note → void
            modifies @own
            @own << 1
          end

          def keep → void
            modifies @kept
            @kept << 1
          end
        end

        class User
          private def fill(xs :: Array⟨Integer⟩) → void
            modifies xs
            ensures  xs.size′ = xs.size + 1
            xs << 1
          end

          private def move(from :: Array⟨Integer⟩, to :: Array⟨Integer⟩) → void
            modifies from, to
            to << from.size
            from.clear
          end

          def plain_given(xs :: Array⟨Integer⟩) → void
            fill(xs)
          end

          # The receiver is created, and the argument is not
          def plain_receiver(xs :: Array⟨Integer⟩) → void
            let filler = new Filler([1].dup)
            filler.fill(xs)
          end

          def plain_both(xs :: Array⟨Integer⟩) → void
            let ys = new Array⟨Integer⟩()
            move(ys, xs)
          end

          # What a created object shares is not created
          def plain_shared(xs :: Array⟨Integer⟩) → void
            let filler = new Filler(xs)
            filler.keep
          end

          def lambdas(xs :: Array⟨Integer⟩) → void
            let filler = new Filler([1].dup)
            let bad = -> { new Filler([1].dup).fill(xs) }
          end

          def plain_ok → Integer
            ensures result = 2
            let xs = new Array⟨Integer⟩()
            fill(xs)
            let filler = new Filler([1].dup)
            filler.fill(xs)
            filler.note
            xs.size
          end

          private def print_size → void
            raises IOError, SystemCallError
            puts 1
          end

          def plain_print → void
            raises IOError, SystemCallError
            print_size
          end
        end
      PARFE
    )
  end

  # The method that takes an object for `unique T` can store it, and then change it where it is: the caller, which has
  # given it up, does not know it after the call
  def test_objects_that_are_given_up_change
    errors = check(<<~PARFE)
      class Box
        var @items :: own Array⟨Integer⟩

        def initialize(items :: unique Array⟨Integer⟩) → void
          @items = items
          @items << 1
        end

        def take(items :: unique Array⟨Integer⟩) → void
          modifies @items
          @items = items
          @items << 1
        end

        def add → void
          modifies @items
          @items << 1
        end
      end

      class User
        def given_to_new → void
          let items = new Array⟨Integer⟩()
          let before = items.size
          let box = new Box(items)
          let after = items.size
          assert after = before
        end

        def given_to_a_method(box :: Box) → void
          modifies box
          let items = new Array⟨Integer⟩()
          let before = items.size
          box.take(items)
          let after = items.size
          assert after = before
        end

        def changed_where_it_is(box :: Box) → void
          modifies box
          let items = new Array⟨Integer⟩()
          box.take(items)
          let before = items.size
          box.add
          let after = items.size
          assert after = before
        end

        def others(box :: Box, others :: Array⟨Integer⟩) → void
          modifies box
          let mine = new Array⟨Integer⟩()
          box.take(new Array⟨Integer⟩())
          box.add
          assert mine.size = 0
          let before = others.size
          box.add
          assert others.size = before
        end
      end
    PARFE
    assert_equal(
      ["27:4: cannot prove `after = before`", "36:4: cannot prove `after = before`", "46:4: cannot prove `after = before`"],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # `modifies` says all that a method changes of what was there before it, also what `self` owns: the object in an
  # instance variable of `own T` or `unique T`, an element of one, and a parameter of `own T`. An object that the method
  # creates is not said.
  def test_modifies_of_what_self_owns
    assert_errors(
      [
        "37:11: `<<` changes what `self` owns: add `modifies @items` to `add_quietly`",
        "47:4: `add` changes what `self` owns: add `modifies @items` to `through`",
        "56:23: `bump` changes what `self` owns: add `modifies @counters` to `element`",
        "60:39: `bump` changes what `self` owns: add `modifies @counters` to `elements`",
        "64:11: `bump` changes what `self` owns: add `modifies @first` to `alias`",
        "68:12: `<<` changes what `self` owns: add `modifies @tokens` to `push`",
        "72:12: `bump` changes what `self` owns: add `modifies counter` to `take`",
        "102:8: `add` changes what `bag` owns, which is not in the `modifies` of `quietly`"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def bump → void
            modifies @count
            @count = @count + 1
          end
        end

        type held = own Counter

        class Bag
          let @items :: own Array⟨Integer⟩
          let @counters :: own Array⟨own Counter⟩
          let @first :: held
          var @tokens :: unique Array⟨Integer⟩

          def initialize → void
            @items = new Array⟨Integer⟩()
            @counters = new Array⟨own Counter⟩()
            @first = new Counter
            @tokens = new Array⟨Integer⟩()
            @items << 1
            @first.bump
          end

          def size → Integer ≜ @items.size
            @items.size
          end

          def add_quietly → void
            @items << 1
          end

          def add → void
            modifies @items
            ensures size′ = size + 1
            @items << 1
          end

          def through → void
            add
          end

          def through_as_said → void
            modifies @items
            add
          end

          def element → void
            @counters.fetch(0).bump
          end

          def elements → void
            @counters.each { |counter| counter.bump }
          end

          def alias → void
            @first.bump
          end

          def push → void
            @tokens << 1
          end

          def take(counter :: own Counter) → void
            counter.bump
          end

          def all → void
            modifies self
            add
            @counters.each { |counter| counter.bump }
            @first.bump
            @tokens << 1
          end

          def created → Integer
            let counter = new Counter
            counter.bump
            let counters = new Array⟨own Counter⟩()
            counters << new Counter
            counters.fetch(0).bump
            counters.size
          end
        end

        module Main
          def self.said(bag :: Bag) → void
            modifies bag
            ensures bag.size′ = bag.size + 1
            bag.add
          end

          # The caller owns nothing of the bag, and says that it changes it as a whole
          def self.quietly(bag :: Bag) → void
            bag.add
          end

          def self.made → void
            let bag = new Bag
            bag.add
          end
        end
      PARFE
    )
  end

  # What an object owns is found behind a type alias, a refinement, and a record too
  def test_objects_owned_by_type_aliases
    assert_errors(
      ["50:4: cannot prove `mall.shop.counter.count = before`"],
      <<~PARFE
        type held = own Counter

        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def bump → void
            modifies @count
            @count = @count + 1
          end
        end

        class Shop
          let @counter :: held
          attr_reader :counter

          def initialize → void
            @counter = new Counter
          end

          def bump → void
            modifies @counter
            @counter.bump
          end
        end

        class Mall
          let @shop :: own Shop
          attr_reader :shop

          def initialize → void
            @shop = new Shop
          end

          def work → void
            modifies @shop
            @shop.bump
          end
        end

        module Main
          def self.work(mall :: Mall) → void
            modifies mall
            let before = mall.shop.counter.count
            mall.work
            assert mall.shop.counter.count = before
          end
        end
      PARFE
    )
  end

  # An override, and a method that implements one of an interface, changes what the object owns only where the method
  # that it takes the place of says `modifies self`, or names it, as the callers of that method read
  def test_overrides_that_modify_what_self_owns
    assert_errors(
      [
        "9:2: `poke` is not compatible with `Shape`: it modifies `@marks`, which the parent does not",
        "43:15: `quiet` is not compatible with `Base#quiet`: it modifies `@more`, which the parent does not"
      ],
      <<~PARFE
        interface Shape
          abstract def poke → void

          abstract def scale → void
            modifies self
        end

        class Square
          implements Shape
          let @marks :: own Array⟨Integer⟩

          def initialize → void
            @marks = new Array⟨Integer⟩()
          end

          def poke → void
            modifies @marks
            @marks << 1
          end

          def scale → void
            modifies @marks
            @marks << 1
          end
        end

        class Base
          overridable def quiet → void
          end

          overridable def grow → void
            modifies self
          end
        end

        class Sub < Base
          let @more :: own Array⟨Integer⟩

          def initialize → void
            @more = new Array⟨Integer⟩()
          end

          override def quiet → void
            modifies @more
            @more << 1
          end

          override def grow → void
            modifies @more
            @more << 1
          end
        end
      PARFE
    )
  end

  # A method of `extern` says in `modifies` that it changes the state of its object, by `self` or by a model: without
  # it, the callers know the state as it was, so a contract that says another state is an error
  def test_modifies_of_extern
    errors = check(<<~PARFE)
      extern
        class Wire
          model sent :: seq⟨Integer⟩
          model open :: bool

          def unsaid(value :: Integer) → void
            ensures sent′ = sent + [value]

          def unsaid_error → void
            raises IOError ensures sent ⊑ sent′

          def misnamed → void
            modifies nothing

          def write(value :: Integer) → void
            modifies sent
            ensures sent′ = sent + [value]

          def reset → void
            modifies self

          def copy(other :: Wire) → void
            modifies other
            ensures other->sent′ = sent

          def flush → void

          def count → Integer
            ensures result = sent.size
        end
      end

      class Holder
        let @wire :: Wire

        def initialize(wire :: Wire) → void
          @wire = wire
        end

        def flush → void
          ensures @wire->sent′ = @wire->sent
          @wire.flush
        end

        def write → void
          modifies @wire
          ensures @wire->sent′ = @wire->sent + [1]
          @wire.write(1)
        end

        def write_quietly → void
          @wire.write(1)
        end

        def reset → void
          modifies @wire
          ensures @wire->sent′ = @wire->sent
          @wire.reset
        end
      end
    PARFE
    assert_equal(
      [
        "52:10: `write` changes `@wire`, which is not in the `modifies` of `write_quietly`",
        "58:4: the postcondition `@wire->sent′ = @wire->sent` of `reset` does not hold",
        "7:14: `sent′` is the state after `unsaid`, which has no `modifies` of `self` or of a model",
        "10:38: `sent′` is the state after `unsaid_error`, which has no `modifies` of `self` or of a model",
        "13:15: `nothing` is not a parameter, or a model of `Wire`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # The models of a class of `extern` are of the states of its objects, as `elements` of an `Array`: a method with
  # `modifies` changes the state, and what it does to it is what its contract says. A method of a class that the class
  # inherits, and that says nothing of the models, changes it too, also where the object is given as one of that class.
  def test_models_of_extern
    assert_errors(
      [
        "65:4: the postcondition `recorder->lines′ = recorder->lines` of `clear` does not hold",
        "71:4: the postcondition `recorder->lines′ = recorder->lines` of `reset` does not hold",
        "77:4: the postcondition `recorder->lines′ = recorder->lines` of `reset_device` does not hold",
        "83:4: the postcondition `recorder->lines′ = recorder->lines` of `copy` does not hold",
        "89:4: the postcondition `other->lines′ = other->lines` of `other` does not hold",
        "96:4: the postcondition `recorder->lines′ = recorder->lines` of `loop` does not hold",
        "106:13: `add` changes `recorder`, which is not in the `modifies` of `add`",
        "110:11: `reset` changes `device`, which is not in the `modifies` of `reset`",
        "114:13: `clear` changes `recorder`, which is not in the `modifies` of `clear`"
      ],
      <<~PARFE
        extern
          class Device
            def reset → void
              modifies self
          end

          class Recorder < Device
            model lines :: seq⟨Integer⟩

            def initialize → void
              ensures lines′ = []

            def add(line :: Integer) → void
              modifies lines
              ensures lines′ = lines + [line]

            def count → Integer
              ensures result = lines.size

            def clear → void
              modifies self
          end

          module Copier
            def self.copy(to :: Device) → void
              modifies to
          end
        end

        module Known
          def self.add(recorder :: Recorder) → void
            modifies recorder
            ensures recorder->lines′ = recorder->lines + [1]
            recorder.add(1)
          end

          def self.apart(recorder :: Recorder, other :: Recorder) → void
            requires recorder ≠ other
            modifies recorder
            ensures other->lines′ = other->lines
            recorder.add(1)
          end

          def self.created → fresh Recorder
            ensures result->lines′ = [3]
            let recorder = new Recorder
            recorder.add(3)
            recorder
          end

          def self.counted(recorder :: Recorder) → void
            modifies recorder
            raises IOError, SystemCallError
            let count = recorder.count
            recorder.add(1)
            puts count
            assert recorder.count = count + 1
          end
        end

        module Changed
          def self.clear(recorder :: Recorder) → void
            modifies recorder
            ensures recorder->lines′ = recorder->lines
            recorder.clear
          end

          def self.reset(recorder :: Recorder) → void
            modifies recorder
            ensures recorder->lines′ = recorder->lines
            recorder.reset
          end

          def self.reset_device(device :: Device, recorder :: Recorder) → void
            modifies device
            ensures recorder->lines′ = recorder->lines
            device.reset
          end

          def self.copy(recorder :: Recorder) → void
            modifies recorder
            ensures recorder->lines′ = recorder->lines
            Copier.copy(recorder)
          end

          def self.other(recorder :: Recorder, other :: Recorder) → void
            modifies recorder
            ensures other->lines′ = other->lines
            recorder.add(1)
          end

          def self.loop(recorder :: Recorder) → void
            modifies recorder
            ensures recorder->lines′ = recorder->lines
            var i = 0
            while i < 3
              decreases 3 - i
              recorder.add(i)
              i += 1
            end
          end
        end

        module Unsaid
          def self.add(recorder :: Recorder) → void
            recorder.add(1)
          end

          def self.reset(device :: Device) → void
            device.reset
          end

          def self.clear(recorder :: Recorder) → void
            recorder.clear
          end
        end
      PARFE
    )
  end

  # The state of an object of a class that inherits one of `extern` changes where its methods call those that it
  # inherits, which the methods say with `modifies self`
  def test_states_of_classes_that_inherit_extern
    assert_errors(
      [
        "18:4: the postcondition `elements′ = elements + [value]` of `put_twice` does not hold, when value = 9",
        "22:9: `<<` modifies `self`: add `modifies self` to `put_silently`",
        "30:4: the postcondition `stack->elements′ = stack->elements` of `put` does not hold"
      ],
      <<~PARFE
        class Stack < Array⟨Integer⟩
          def initialize → void
            ensures elements′ = [0]
            super()
            self << 0
          end

          def put(value :: Integer) → void
            modifies self
            ensures elements′ = elements + [value]
            self << value
          end

          def put_twice(value :: Integer) → void
            modifies self
            ensures elements′ = elements + [value]
            self << value
            self << value
          end

          def put_silently(value :: Integer) → void
            self << value
          end
        end

        class User
          def self.put(stack :: Stack) → void
            modifies stack
            ensures stack->elements′ = stack->elements
            stack.put(1)
          end
        end
      PARFE
    )
  end

  # An exception of a call leaves the method that calls it with what `raises … ensures` of the method of the call says
  def test_raises_that_leave_with_what_a_call_says
    assert_errors(
      [
        "29:9: the postcondition `wire->sent ⊑ wire->sent′` of `send_or_fail` does not hold when it raises `SystemCallError`",
        "57:4: the postcondition `@count′ = @count + 1` of `fail_later` does not hold when it raises `Failed`, when @count′ = 2438, @count = 2436"
      ],
      <<~PARFE
        extern
          class Wire
            model sent :: seq⟨Integer⟩

            def write(value :: Integer) → void
              modifies sent
              raises  IOError ensures sent ⊑ sent′
              raises  SystemCallError
              ensures sent′ = sent + [value]
          end
        end

        class Failed < StandardError
        end

        module Sender
          def self.send(wire :: Wire) → void
            modifies wire
            raises IOError ensures wire->sent ⊑ wire->sent′
            raises SystemCallError
            wire.write(1)
            wire.write(2)
          end

          def self.send_or_fail(wire :: Wire) → void
            modifies wire
            raises IOError
            raises SystemCallError ensures wire->sent ⊑ wire->sent′
            wire.write(1)
          end
        end

        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          def fail → void
            modifies @count
            raises Failed ensures @count′ = @count + 1
            @count = @count + 1
            raise new Failed
          end

          def fail_through → void
            modifies @count
            raises Failed ensures @count′ = @count + 1
            fail
          end

          def fail_later → void
            modifies @count
            raises Failed ensures @count′ = @count + 1
            @count = @count + 1
            fail
          end
        end
      PARFE
    )
  end

  # Two strings that are `==` have the same text. Two with the same text can be of encodings that `==` does not
  # compare, so where `==` is false nothing is known.
  def test_texts_of_equal_strings
    assert_errors(
      [
        "14:4: the postcondition `result ⇒ reply->text ≠ \"OK\"` of `other?` does not hold, when result = true, reply->text = \"OK\""
      ],
      <<~PARFE
        class Reply
          def self.ok?(reply :: String) → bool
            ensures result ⇒ reply->text = "OK"
            reply == "OK"
          end

          def self.same?(left :: String, right :: unknown) → bool
            ensures result ∧ right is String ⇒ left->text = right->text
            left == right
          end

          def self.other?(reply :: String) → bool
            ensures result ⇒ reply->text ≠ "OK"
            !(reply == "OK")
          end
        end
      PARFE
    )
  end

  # Where the two are of one encoding, `==` is whether their texts are the same: the contracts read the encoding by the
  # model `coding`, which `encoding` returns and a copy keeps, and a change of the string does not
  def test_texts_of_strings_of_one_encoding
    assert_errors(
      [
        "25:4: the postcondition `result ⇔ left->text = right->text` of `unknown?` does not hold, when result = false, " \
          "left->text = \"A\", right->text = \"A\"",
        "31:4: the postcondition `left->coding′ = left->coding` of `add` does not hold"
      ],
      <<~PARFE
        class Line
          def self.same?(left :: String, right :: String) → bool
            requires left->coding = right->coding
            ensures  result ⇔ left->text = right->text
            left == right
          end

          def self.compared?(left :: String, right :: String) → bool
            ensures result ⇒ left->text = right->text
            ensures ¬result ⇒ left->coding ≠ right->coding ∨ left->text ≠ right->text
            let encoding = right.encoding
            return false if left.encoding != encoding
            let copy = left.dup
            copy == right
          end

          def self.different?(left :: String, right :: String) → bool
            ensures ¬result ⇒ left->text = right->text
            ensures left->coding = right->coding ⇒ (result ⇔ left->text ≠ right->text)
            left != right
          end

          def self.unknown?(left :: String, right :: String) → bool
            ensures result ⇔ left->text = right->text
            left == right
          end

          def self.add(left :: String, right :: String) → void
            modifies left
            ensures  left->coding′ = left->coding
            left << right
          end
        end
      PARFE
    )
  end

  # An `extern` that declares a class or a module that another `extern` declares, as those of the prelude, adds its
  # methods to it, with their contracts, which the proofs trust
  def test_extern_adds_methods
    assert_errors(
      ["40:4: the precondition `times > 0` of `beep` does not hold, when times = 0"],
      <<~PARFE
        extern
          class Array⟨T⟩
            def second → T?
              ensures size ≥ 2 ⇒ result = elements[1]
          end

          module Kernel
            def beep(times :: Integer) → Integer
              requires times > 0
              ensures  result = times
          end

          class Gadget⟨out T⟩
            def initialize(part :: T) → void

            def part → T
          end
        end

        extern
          class Gadget⟨out T⟩
            def self.spare → Integer
              ensures result = 1

            def spin(turns :: Integer) → Integer
            def spin → Integer
              ensures result = 0
          end
        end

        class Pair
          def self.second_of(xs :: frozen Array⟨Integer⟩) → Integer
            requires xs.size = 2
            ensures  result = xs->elements[1]
            xs.second || 0
          end

          def self.ring(times :: Integer) → Integer
            ensures result = times
            beep(times)
          end

          def self.turn(gadget :: Gadget⟨Integer⟩) → Integer
            ensures result = 1
            gadget.spin + Gadget.spare
          end
        end
      PARFE
    )
  end

  # It writes the type parameters as the class has them, and declares methods that the class does not have, and
  # nothing else of the class: what the class says of a method is read where the class is declared
  def test_extern_adds_methods_only
    assert_errors(
      [
        "21:8: `Gadget` is declared as `Gadget⟨out T⟩` at test.parfe:2:8, and what adds to it writes the same",
        "25:8: `Gadget` is declared as `Gadget⟨out T⟩` at test.parfe:2:8, and what adds to it writes the same",
        "29:8: `Gadget` is declared as `Gadget⟨out T⟩` at test.parfe:2:8, and what adds to it writes the same",
        "33:9: `Tools` is declared without type parameters at test.parfe:13:9, and what adds to it writes the same",
        "38:8: `Gadget#part` is already declared at test.parfe:5:8",
        "39:13: `Gadget.build` is already declared at test.parfe:7:13",
        "40:8: `Gadget#weight` is already declared at test.parfe:18:8",
        "41:4: `Gadget` is declared at test.parfe:2:8, and an `extern` adds only methods to it",
        "42:4: `Gadget` is declared at test.parfe:2:8, and an `extern` adds only methods to it",
        "43:4: `Gadget` is declared at test.parfe:2:8, and an `extern` adds only methods to it",
        "44:4: `Gadget` is declared at test.parfe:2:8, and an `extern` adds only methods to it"
      ],
      <<~PARFE
        extern
          class Gadget⟨out T⟩
            def initialize(part :: T) → void

            def part → T

            def self.build → Gadget⟨Integer⟩
          end

          interface Turning
          end

          module Tools
            def self.count → Integer
          end

          class Gadget⟨out T⟩
            def weight → Integer
          end

          class Gadget⟨T⟩
            def one → Integer
          end

          class Gadget⟨out T < Integer⟩
            def two → Integer
          end

          class Gadget
            def three → Integer
          end

          module Tools⟨T⟩
            def self.four → Integer
          end

          class Gadget⟨out T⟩
            def part → T
            def self.build → Gadget⟨Integer⟩
            def weight → Integer
            let @part :: T
            invariant true
            mix Tools
            implements Turning
            def five → Integer
            LIMIT :: Integer
          end
        end

        class Pair
          def self.five(gadget :: Gadget⟨Integer⟩) → Integer
            gadget.five + Gadget::LIMIT
          end
        end
      PARFE
    )
  end

  def test_declarations_in_code
    assert_errors(
      [
        "1:0: a method is declared in the body of a module or a class, not at the top of a file",
        "17:4: a method is declared in the body of a module or a class, not in code",
        "25:6: a method is declared in the body of a module or a class, not in code",
        "33:4: a method is declared in the body of a module or a class, not in code",
        "40:2: a class is declared at the top of a file, or in the body of a module or a class, not in code",
        "48:2: a method is declared in the body of a module or a class, not in code"
      ],
      <<~PARFE
      def double(n :: Integer) → Integer
        n * 2
      end

      class Box
        def step → Integer
          ensures result ≥ 0
          1
        end

        def work → Integer
          ensures result ≥ 0
          step
        end

        def replace → nil
          def step → Integer
            -1
          end
          nil
        end

        def each_round(xs :: Array⟨Integer⟩) → nil
          xs.each do |x|
            def round → Integer
              x
            end
          end
          nil
        end

        if true
          def step → Integer
            -1
          end
        end
      end

      if true
        class Box
          def step → Integer
            -1
          end
        end
      end

      let make = -> (n :: Integer) do
        def made → Integer
          n
        end
        n
      end
      PARFE
    )
    assert_errors(
      [
        "9:4: a class is declared at the top of a file, or in the body of a module or a class, not in code",
        "11:4: a module is declared at the top of a file, or in the body of a module or a class, not in code",
        "13:4: a type alias is declared at the top of a file, or in the body of a module or a class, not in code",
        "14:4: `mix` is written in the body of a module or a class, not in code",
        "15:4: `implements` is written in the body of a class, not in code",
        "16:4: an instance variable is declared in the body of a class, not in code",
        "17:4: `import` is written at the top of a file, or in the body of a module or a class, not in code",
        "18:4: `extern` is written at the top of a file, or in the body of a module or a class, not in code"
      ],
      <<~PARFE
      module Helpers
        def self.twice(n :: Integer) → Integer
          n * 2
        end
      end

      class Box
        def run → Integer
          class Inner
          end
          module Nested
          end
          type count = Integer
          mix Comparable⟨Box⟩
          implements _Each⟨Integer⟩
          var @extra :: Integer
          import Helpers::Other
          extern class Outside
          end
          Helpers.twice(1)
        end
      end
      PARFE
    )
  end

  def test_check_of_model
    assert_errors(
      ["13:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"],
      <<~PARFE
        class Door
          model state :: :open | :closed
          var @state :: :open | :closed
          model state = @state

          def initialize → void
            @state = :open
          end

          def close → void
            modifies state
            check! @state = :open
            check! state = :open
            @state = :closed
          end
        end
      PARFE
    )
  end

  # The sequences of the specifications
  def test_sequence
    assert_errors(
      [
        "14:4: cannot prove `[a, b] = [b, a]`, when a = 5, b = 3",
        "15:4: cannot prove `[a, b][2] = a`, when a = 5, b = 3"
      ],
      <<~PARFE
        class Box
          def run(a :: Integer, b :: Integer) → void
            assert [a, b].size = 2
            assert [a, b][0] = a ∧ [a, b][1] = b
            assert [a] + [b] = [a, b]
            assert [a] + [] = [a]
            assert ([a] + [b]).size = 2
            assert a ∈ [a, b]
            assert a ≠ b ⇒ a ∉ [b]
            assert [a, b] ≠ [a]
            assert [a] = [b] ⇒ a = b
            assert [a, b][0] ≥ a
            assert [1, 2][1] > 1
            assert [a, b] = [b, a]
            assert [a, b][2] = a
          end
        end
      PARFE
    )
    assert_errors(
      [
        "3:17: `a` is `Integer`, which is not a sequence: write `[a]`",
        "4:15: `reverse` is not of a sequence, which has `size`, `[i]`, `first(n)`, and `last(n)`",
        "5:17: `a` is `Integer`, which is not a sequence",
        "6:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "7:15: `:x` is `:x`, which is not an integer"
      ],
      <<~PARFE
        class Box
          def run(a :: Integer) → void
            assert [a] + a = [a]
            assert [a].reverse = [a]
            assert a ∈ a
            check! [a] = [a]
            assert [a][:x] = a
          end
        end
      PARFE
    )
  end

  # The elements of an `Array` are a sequence, which the contracts of its methods say
  def test_array_elements
    assert_errors([], <<~PARFE)
      class Queue
        def add(xs :: Array⟨Integer⟩, a :: Integer) → void
          modifies xs
          ensures  xs->elements′ = xs->elements + [a]
          xs << a
        end

        def take(xs :: Array⟨Integer⟩) → Integer?
          modifies xs
          ensures  xs.size > 0 ⇒ xs->elements = xs->elements′ + [result]
          xs.pop
        end

        def head(xs :: Array⟨Integer⟩) → Integer?
          ensures xs.size > 0 ⇒ result = xs->elements[0]
          xs.first
        end

        def both(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → fresh Array⟨Integer⟩
          ensures result->elements = xs->elements + ys->elements
          xs + ys
        end

        def literal(a :: Integer, b :: Integer) → void
          let xs = [a, b].dup
          assert xs->elements = [a, b]
          xs << a
          assert xs->elements = [a, b, a]
          let x = xs.fetch(1)
          assert x = b
          let y = xs[0]
          assert y = a
          assert xs->elements[2] ≥ a
          let ys = xs.dup
          assert ys->elements = [a, b, a]
          xs.clear
          assert xs->elements = []
        end
      end
    PARFE
    errors = check(<<~PARFE)
      class Queue
        def add(xs :: Array⟨Integer⟩, a :: Integer) → void
          modifies xs
          ensures  xs->elements′ = xs->elements + [a]
          xs.unshift(a)
        end

        def twice(xs :: Array⟨Integer⟩, a :: Integer) → void
          modifies xs
          ensures  xs->elements′ = xs->elements + [a]
          xs << a
          xs << a
        end

        def head(xs :: Array⟨Integer⟩) → Integer?
          ensures xs.size > 0 ⇒ result = xs->elements[0]
          xs.last
        end
      end
    PARFE
    assert_equal 3, errors.size
    assert_match(/\A5:4: the postcondition `xs->elements′ = xs->elements \+ \[a\]` of `add` does not hold/, errors[0])
    assert_match(/\A12:4: the postcondition `xs->elements′ = xs->elements \+ \[a\]` of `twice` does not hold/, errors[1])
    assert_match(/\A17:4: the postcondition `xs.size > 0 ⇒ result = xs->elements\[0\]` of `head` does not hold/, errors[2])
  end

  # What the methods of the core give where Ruby gives it: `2 ** -1` is a `Rational`, `1 <=> f` is nil where `f` is NaN,
  # `each_slice` returns the array, and `sum` of no elements is 0, which is not a `Float` or a `String`
  def test_results_that_the_core_gives
    assert_errors(
      [
        "3:6: the precondition `other ≥ 0` of `**` does not hold, when other = -1",
        "15:6: the postcondition `result ≥ 0` of `compare` does not hold, when result = -1",
        "21:17: expected `Integer`, but `Integer | nil`",
        "31:4: the postcondition `result ≥ 0` of `slices` does not hold, when result = -1",
        "35:17: expected `Integer`, but `frozen String`",
        "35:4: expected `frozen String`, but `Integer`",
        "43:17: expected `Integer`, but `Float`",
        "43:4: expected `Float`, but `Integer`"
      ],
      <<~PARFE
      module Probe
        def self.power(n :: Integer) → Integer
          2 ** n
        end

        def self.square(n :: Integer) → Integer
          requires n ≥ 0
          2 ** n
        end

        def self.compare(f :: Float) → Integer
          ensures result ≥ 0
          let r = 1 <=> f
          if r.nil?
            return -1
          end
          0
        end

        def self.ordered(n :: Integer, f :: Float) → Integer
          (1 <=> n) + (f <=> n)
        end

        def self.slices(xs :: Array⟨Integer⟩) → Integer
          raises IOError, SystemCallError
          ensures result ≥ 0
          let r = xs.each_slice(2) { |slice| puts(slice.size) }
          if r.nil?
            return 0
          end
          -1
        end

        def self.summed(xs :: Array⟨Integer⟩) → frozen String
          xs.sum { |x| "a" }
        end

        def self.total(xs :: Array⟨Integer⟩) → Integer
          xs.sum { |x| x * 2 }
        end

        def self.average(xs :: Array⟨Float⟩) → Float
          xs.sum { |x| x }
        end
      end
      PARFE
    )
  end

  # A model of a sequence is the elements of the `Array` of its instance variable
  # `xs[i] = v` and `xs.insert(i, v)` past the end of an array fill it with nil, which is not an element of
  # `Array⟨Integer⟩`: the index is at most the size. `xs[i] ||= v` knows that the element is there after it.
  def test_writes_past_the_end_of_an_array
    assert_errors(
      [
        "12:6: the precondition `index ≤ size` of `[]=` does not hold, when index = 3, size = 0",
        "19:7: the precondition `index ≤ size` of `insert` does not hold, when index = 2, size = 0"
      ],
      <<~PARFE
      class Filler
        def run → Integer
          ensures result = 11
          let xs = [1, 2].dup :: Array⟨Integer⟩
          xs[2] = 3
          xs[0] = 5
          xs.fetch(2) + xs.fetch(0) + xs.size
        end

        def holes → Integer
          let xs = new Array⟨Integer⟩()
          xs[3] = 1
          xs.fetch(0) + 1
        end

        def inserts(xs :: Array⟨Integer⟩) → void
          modifies xs
          xs.insert(xs.size, 1)
          xs.insert(xs.size + 2, 1)
        end

        def last(xs :: Array⟨Integer⟩) → void
          modifies xs
          xs[-1] = 0
        end
      end

      class Defaults
        def fill(names :: Array⟨String⟩) → Integer
          modifies names
          names[0] ||= "a".dup
          names[1] ||= "b".dup
          names[0].size + names.fetch(1).size
        end
      end
      PARFE
    )
  end

  def test_sequence_model
    assert_errors([], <<~PARFE)
      class Cart
        model items :: seq⟨Integer⟩
        let @items :: own Array⟨Integer⟩
        model items = @items

        def initialize → void
          ensures items′ = []
          @items = new Array⟨Integer⟩()
        end

        def add(item :: Integer) → void
          modifies @items
          ensures items′ = items + [item]
          @items << item
        end

        def count → Integer
          ensures result = items.size
          @items.size
        end

        def newest → Integer?
          ensures items.size > 0 ⇒ result = items[items.size - 1]
          @items.last
        end

        def only?(item :: Integer) → bool
          requires items.size = 1
          ensures  result ⇒ item ∈ items
          @items.fetch(0) == item
        end
      end

      class Shopper
        def buy(cart :: Cart) → void
          requires cart->items = []
          modifies cart
          ensures  cart->items′ = [1, 2]
          cart.add(1)
          cart.add(2)
          let count = cart.count
          assert count = 2
          let newest = cart.newest
          assert newest = 2
        end
      end
    PARFE
    errors = check(<<~PARFE)
      class Cart
        model items :: seq⟨Integer⟩
        let @items :: own Array⟨Integer⟩
        model items = @items

        def initialize → void
          ensures items′ = []
          @items = [1].dup
        end

        def add(item :: Integer) → void
          modifies @items
          ensures items′ = items + [item]
          @items.unshift(item)
        end

        def other(item :: Integer, other :: Integer) → void
          modifies @items
          ensures items′ = items + [item]
          @items << other
        end

        def newest → Integer?
          ensures items.size > 0 ⇒ result = items[items.size - 1]
          @items.first
        end
      end
    PARFE
    assert_equal 4, errors.size
    assert_match(/\A8:4: the postcondition `items′ = \[\]` of `initialize` does not hold/, errors[0])
    assert_match(/\A14:4: the postcondition `items′ = items \+ \[item\]` of `add` does not hold/, errors[1])
    assert_match(/\A20:4: the postcondition `items′ = items \+ \[item\]` of `other` does not hold/, errors[2])
    assert_match(/\A25:4: the postcondition `items.size > 0 ⇒ result = items\[items.size - 1\]` of `newest` does not hold/, errors[3])
    assert_errors(
      ["2:8: the model `items` is `seq⟨Integer⟩`, and `@items` is `own Array⟨String⟩`"],
      <<~PARFE
        class Cart
          model items :: seq⟨Integer⟩
          let @items :: own Array⟨String⟩
          model items = @items

          def initialize → void
            @items = new Array⟨String⟩()
          end
        end
      PARFE
    )
  end

  # `==` is `=` of the proofs where it is whether the two are the same object, and not where it compares the contents
  def test_equality_of_contents
    errors = check(<<~PARFE)
      data Point(x :: Integer, tag :: Symbol?)
      end

      data Path(points :: Array⟨Point⟩)
      end

      interface Shape
        abstract def area → Integer
      end

      class Square
        implements Shape

        def initialize → void
        end

        def area → Integer
          1
        end
      end

      class Money
        def initialize → void
        end

        override def ==(other :: unknown) → bool
          true
        end
      end

      class Base
        def initialize → void
        end
      end

      class Derived < Base
        override def ==(other :: unknown) → bool
          true
        end
      end

      class Reader
        def strings(s :: String?, t :: String) → void
          if s != nil
            assert s ≠ nil
          end
          if s == t
            assert s = t
          end
        end

        def arrays(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          modifies xs
          if xs == ys
            xs << 1
            assert ys.size = xs.size
          end
        end

        def symbols(s :: Symbol | String) → void
          if s == :open
            assert s = :open
          end
        end

        def points(a :: Point, b :: Point) → void
          if a == b
            assert a = b
          else
            assert a ≠ b
          end
        end

        def paths(a :: Path, b :: Path?) → void
          if a == b
            assert a = b
          end
          if b != nil
            assert b ≠ nil
          end
        end

        def shapes(a :: Shape, b :: Shape) → void
          if a == b
            assert a = b
          end
        end

        def moneys(a :: Money, b :: Money?) → void
          if a == b
            assert a = b
          end
          if b == nil
            assert b = nil
          end
        end

        def bases(a :: Base, b :: Base) → void
          if a == b
            assert a = b
          end
        end

        def objects(a :: Object, b :: Object) → void
          if a == b
            assert a = b
          end
        end
      end
    PARFE
    assert_equal 7, errors.size
    assert_match(/\A48:6: cannot prove `s = t`/, errors[0])
    assert_match(/\A56:6: cannot prove `ys.size = xs.size`/, errors[1])
    assert_match(/\A76:6: cannot prove `a = b`/, errors[2])
    assert_match(/\A91:6: cannot prove `a = b`/, errors[3])
    assert_match(/\A94:6: cannot prove `b = nil`/, errors[4])
    assert_match(/\A100:6: cannot prove `a = b`/, errors[5])
    assert_match(/\A106:6: cannot prove `a = b`/, errors[6])
  end

  # `==` of two arrays of integers and symbols compares their elements, which are equal where they are the same value,
  # so it is whether the arrays have the same elements; that of arrays of strings says nothing
  def test_equality_of_arrays_of_symbols
    assert_errors(
      [
        "28:4: the postcondition `result ⇔ a->elements = b->elements` of `strings` does not hold, when result = true"
      ],
      <<~PARFE
        class Paths
          def self.same(a :: view Array⟨Symbol⟩, b :: view Array⟨Symbol⟩) → bool
            ensures result ⇔ a->elements = b->elements
            a == b
          end

          def self.differ(a :: view Array⟨Integer⟩, b :: view Array⟨Integer⟩) → bool
            ensures result ⇔ a->elements ≠ b->elements
            a != b
          end

          def self.branch(a :: view Array⟨Symbol⟩, b :: view Array⟨Symbol⟩) → Integer
            ensures a->elements = [:x] ∧ b->elements = [:x] ⇒ result = 1
            if a == b
              1
            else
              2
            end
          end

          def self.frozen(a :: frozen Array⟨Symbol⟩, b :: view Array⟨Symbol⟩) → bool
            ensures result ⇔ a->elements = b->elements
            a == b
          end

          def self.strings(a :: view Array⟨String⟩, b :: view Array⟨String⟩) → bool
            ensures result ⇔ a->elements = b->elements
            a == b
          end
        end
      PARFE
    )
  end

  # What is on the right side of `==` can be any expression, as a call, whose value a proof knows as that of a variable
  def test_equality_with_calls
    head = <<~PARFE
      data Key(name :: Symbol, n :: Integer)
      end

      class Tag
      end

      class Loose
        override def ==(other :: unknown) → bool
          true
        end
      end

    PARFE
    assert_errors([], head + <<~PARFE)
      class Holder
        let @tag :: Tag
        let @names :: frozen Array⟨Symbol⟩

        def initialize(tag :: Tag, names :: frozen Array⟨Symbol⟩) → void
          @tag = tag
          @names = names
        end

        def tag → Tag ≜ @tag
          @tag
        end

        def symbols(xs :: frozen Array⟨Symbol⟩, ys :: frozen Array⟨Symbol⟩, i :: Integer) → bool
          requires 0 ≤ i < xs.size ∧ i < ys.size
          ensures  result ⇔ xs->elements[i] = ys->elements[i]
          xs[i] == ys.fetch(i)
        end

        def differ(xs :: frozen Array⟨Symbol⟩, ys :: frozen Array⟨Symbol⟩, i :: Integer) → bool
          requires 0 ≤ i < xs.size ∧ i < ys.size
          ensures  result ⇔ xs->elements[i] ≠ ys->elements[i]
          xs.fetch(i) != ys.fetch(i)
        end

        def integers(n :: Integer?, m :: Integer) → bool
          ensures result ⇔ n = m * 2
          n == m * 2
        end

        def objects(tag :: Tag, other :: Holder) → bool
          ensures result ⇔ tag = other.tag
          tag == other.tag
        end

        def created(tag :: Tag) → bool
          ensures ¬result
          tag == new Tag()
        end

        def values(key :: Key, name :: Symbol) → bool
          ensures result ⇔ key = Key(name, 1)
          key == new Key(name: name, n: 1)
        end

        def arrays(xs :: frozen Array⟨Symbol⟩, ys :: frozen Array⟨Symbol⟩) → bool
          ensures result ⇔ xs->elements = ys->elements.first(1)
          xs == ys.first(1)
        end

        def fields(xs :: frozen Array⟨Symbol⟩) → bool
          ensures result ⇔ xs->elements = @names->elements ∨ xs->elements = [:a, :b]
          xs == @names || xs == [:a, :b]
        end

        # The array is compared after the right side has changed it
        def changed(xs :: Array⟨Integer⟩, ys :: frozen Array⟨Integer⟩) → bool
          modifies xs
          ensures  result ⇔ xs->elements + [1] = ys->elements
          xs == begin
            xs << 1
            ys
          end
        end

        def codings(a :: String, b :: String) → bool
          ensures result ⇔ a->coding = b->coding ∧ a->text = b->text
          a.encoding == b.encoding && a == b.dup
        end
      end
    PARFE
    errors = check(head + <<~PARFE)
      class Reader
        def self.floats(n :: Integer?, xs :: frozen Array⟨Integer | Float⟩) → bool
          requires xs.size > 0
          ensures  ¬result ⇒ n ≠ xs->elements[0]
          ensures  result ⇒ n = xs->elements[0]
          n == xs.fetch(0)
        end

        def self.integer(n :: Integer?, xs :: frozen Array⟨Loose⟩) → bool
          requires xs.size > 0
          ensures  result ⇒ n = xs->elements[0]
          n == xs.fetch(0)
        end

        def self.loose(a :: Loose, xs :: frozen Array⟨Loose⟩) → bool
          requires xs.size > 0
          ensures  result ⇒ a = xs->elements[0]
          a == xs.fetch(0)
        end

        def self.variable⟨T⟩(a :: T, xs :: frozen Array⟨T⟩) → bool
          requires xs.size > 0
          ensures  result ⇒ a = xs->elements[0]
          a == xs.fetch(0)
        end

        def self.strings(a :: String?, xs :: frozen Array⟨String⟩) → bool
          requires xs.size > 0
          ensures  result ⇒ a = xs->elements[0]
          a == xs.fetch(0)
        end

        def self.arrays(xs :: frozen Array⟨Integer | Float⟩, ys :: frozen Array⟨Integer⟩) → bool
          ensures result ⇒ xs->elements = ys->elements
          xs == ys.first(ys.size)
        end
      end
    PARFE
    assert_equal(
      %w[floats floats integer loose variable strings arrays],
      errors.map { |error| error[/of `(\w+)` does not hold/, 1] }
    )
  end

  # `x&.nil?` of nil is nil, and not true
  def test_safe_navigation_of_predicates
    assert_errors(
      [
        "13:11: `n` is called on `Node | nil`, which can be nil",
        "19:4: the postcondition `result ≠ nil` of `node?` does not hold, when result = nil"
      ],
      <<~PARFE
        class Node
          def n → Integer
            1
          end
        end

        class Reader
          def self.read(node :: Node?) → Integer
            if node&.nil?
              0
            else
              # nil comes here
              node.n
            end
          end

          def self.node?(node :: Node?) → bool?
            ensures result ≠ nil
            node&.is_a?(Node)
          end
        end
      PARFE
    )
  end

  # Two that are the same object are one value, and two values of a `data` that are equal can be two objects
  def test_equality_of_objects
    assert_errors(
      [
        "16:4: the postcondition `result ⇔ a = b` of `same` does not hold, when result = false"
      ],
      <<~PARFE
        data Point(x :: Integer)
        end

        class Points
          def self.read(a :: Point, b :: Point) → Integer
            ensures result = 1 ⇒ a = b
            if a.equal?(b)
              1
            else
              0
            end
          end

          def self.same(a :: Point, b :: Point) → bool
            ensures result ⇔ a = b
            a.equal?(b)
          end
        end
      PARFE
    )
  end

  # `check!` runs `=` as `==` of Ruby
  def test_check_of_equality
    assert_errors(
      [
        "18:4: `check!` runs `=` as `==`, which is not `=` of `String`: use `assert`",
        "19:4: `check!` runs `=` as `==`, which is not `=` of `Array⟨Integer⟩`: use `assert`",
        "20:4: `check!` runs `=` as `==`, which is not `=` of `Float`: use `assert`"
      ],
      <<~PARFE
        data Point(x :: Integer)
        end

        class Plain
          def initialize → void
          end
        end

        class Reader
          def read(
            s :: String?, t :: String, n :: Integer, f :: Float, a :: Point, b :: Point, p :: Plain, q :: Plain, xs :: Array⟨Integer⟩
          ) → void
            check! s ≠ nil
            check! n = 1
            check! a = b
            check! p ≠ q
            check! xs ≠ nil ∧ n ≠ nil
            check! s = t
            check! xs = xs
            check! n = f
          end
        end
      PARFE
    )
  end

  # A new object is not any value that was there before it, so what changes one keeps the state of the other
  def test_new_objects
    assert_errors([], <<~PARFE)
      class Counter
        var @count :: Integer

        def initialize → void
          ensures @count′ = 0
          @count = 0
        end

        def add → void
          modifies @count
          ensures  @count′ = @count + 1
          @count = @count + 1
        end

        attr_reader :count
      end

      class Box
        let @first :: own Array⟨Integer⟩
        let @second :: own Array⟨Integer⟩
        var @kept :: Array⟨Integer⟩
        invariant @first ≠ @second

        def initialize → void
          @first = new Array⟨Integer⟩()
          @second = new Array⟨Integer⟩()
          @kept = new Array⟨Integer⟩()
        end

        attr_reader :kept

        def push(n :: Integer) → void
          modifies @first
          ensures @second.size′ = @second.size
          @first << n
        end

        def keep(xs :: Array⟨Integer⟩) → void
          modifies @kept
          ensures  @kept′ = xs
          @kept = xs
        end

        def literals(a :: Integer, b :: Integer) → void
          let xs = [a, b].dup
          let ys = [a, b].dup
          xs.clear
          assert ys->elements = [a, b]
        end

        def copies(xs :: Array⟨Integer⟩) → void
          ensures xs.size′ = xs.size
          let ys = xs.dup
          let zs = xs + xs
          ys << 1
          assert zs->elements = xs->elements + xs->elements
        end

        def parameters(xs :: Array⟨Integer⟩) → void
          modifies xs
          let ys = [2]
          xs << 1
          assert ys.size = 1
        end

        def fields → void
          modifies @second
          ensures @first.size′ = @first.size
          let ys = [2].dup
          ys << 1
          @second << 1
          assert ys.size = 2
        end

        def objects → void
          let first = new Counter()
          let second = new Counter()
          first.add
          assert second.count = 0
        end

        def made → fresh Array⟨Integer⟩
          ensures result.size′ = 1
          [1].dup
        end

        def results → void
          let xs = made
          let ys = made
          xs << 2
          assert ys.size = 1
        end

        def loops(count :: Integer) → void
          var last = [0].dup
          var index = 0
          while index < count
            decreases count - index
            let next_one = [index].dup
            assert next_one ≠ last
            last = next_one
            index = index + 1
          end
        end

        def later(box :: Box) → void
          modifies box
          box.keep([1].dup)
          let xs = [2].dup
          assert box.kept ≠ xs
        end
      end
    PARFE
  end

  # What can be another name of an object is not known from it
  def test_objects_that_can_be_the_same
    errors = check(<<~PARFE)
      data Point(x :: Integer)
      end

      class Counter
        def initialize → void
        end
      end

      class Box
        let @first :: own Array⟨Integer⟩
        let @second :: own Array⟨Integer⟩
        var @kept :: Array⟨Integer⟩

        def initialize(other :: Box?, same :: bool) → void
          @second = new Array⟨Integer⟩()
          @kept = new Array⟨Integer⟩()
          @first = [1].dup
          var seen = other
          if same
            seen = self
          end
          if seen && other
            assert @first ≠ other.kept
            assert @first ≠ seen.first
          end
        end

        attr_reader :first, :kept

        def keep(xs :: Array⟨Integer⟩) → void
          modifies @kept
          ensures  @kept′ = xs
          @kept = xs
        end

        def parameters(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          modifies xs
          ensures  ys.size′ = ys.size
          xs << 1
        end

        def same⟨T⟩(value :: T) → T
          value
        end

        def results(text :: String) → void
          let xs = [1]
          let ys = same(xs)
          assert xs ≠ ys
          let first = text[0]
          let second = text[5]
          assert first ≠ second
          let point = new Point(x: 1)
          let other = new Point(x: 1)
          assert point ≠ other
          let counter = new Counter()
          let kept = counter.freeze
          assert counter ≠ kept
        end

        def literals(count :: Integer) → void
          var last = [1, 2].freeze
          var index = 0
          while index < count
            decreases count - index
            let next_one = [1, 2].freeze
            assert next_one ≠ last
            last = next_one
            index = index + 1
          end
        end

        def later(box :: Box) → void
          modifies box
          let xs = [1].dup
          box.keep(xs)
          assert box.kept ≠ xs
          box.keep([2].dup)
          assert box.kept ≠ xs
        end

        def again → void
          initialize(nil, false)
        end
      end
    PARFE
    assert_equal 9, errors.size
    assert_equal "24:6: cannot prove `@first ≠ seen.first`", errors[0]
    assert_match(/\A39:4: the postcondition `ys.size′ = ys.size` of `parameters` does not hold/, errors[1])
    assert_equal "49:4: cannot prove `xs ≠ ys`", errors[2]
    assert_match(/\A52:4: cannot prove `first ≠ second`/, errors[3])
    assert_equal "55:4: cannot prove `point ≠ other`", errors[4]
    assert_equal "58:4: cannot prove `counter ≠ kept`", errors[5]
    assert_equal "67:6: cannot prove `next_one ≠ last`", errors[6]
    assert_equal "77:4: cannot prove `box.kept ≠ xs`", errors[7]
    assert_equal "83:4: `initialize` cannot be called: `new` calls it, and `super` in `initialize`", errors[8]
  end

  # `initialize` gives the instance variables whose types do not take nil their values, and `super` those of the
  # superclasses, before it reads them and before it uses `self`: a method of the class, and an object that is
  # given `self`, read them
  def test_values_of_instance_variables_in_initialize
    assert_errors(
      [
        "23:17: `self` is used before `initialize` assigns `@count`, `@total`",
        "24:16: `size` is called on `self` before `initialize` assigns `@count`, `@total`",
        "25:16: `@count` is read before `initialize` assigns it",
        "26:13: `@total` is read before `initialize` assigns it",
        "49:6: `initialize` returns before it assigns `@b`",
        "61:4: `initialize` returns before it assigns `@c`",
        "86:6: `super` is called before `initialize` assigns `@y`, which `describe` can read when the superclass calls it",
        "112:4: `initialize` returns before it calls `super`",
        "117:2: `@a` has no value: `Bare` has no `initialize` that assigns it",
        "126:2: `@w` has no value: `Inherited` has no `initialize` that assigns it"
      ],
      <<~PARFE
        class Registry
          let @holders :: own Array⟨Holder⟩

          def initialize → void
            @holders = new Array⟨Holder⟩()
          end

          def add(holder :: Holder) → void
            modifies @holders
            @holders << holder
          end
        end

        class Holder
          let @count :: Integer
          var @total :: Integer
          var @note :: String?

          def initialize(registry :: Registry, flag :: bool) → void
            modifies registry
            raises IOError, SystemCallError
            puts "making"
            registry.add(self)
            let early = size
            let first = @count
            @total = @total + 1
            @count = 1
            [1].each { |n| @total = n }
            if flag
              return
            end
            @total = 0
            registry.add(self)
            puts size + @note.to_s.size
          end

          def size → Integer
            @count
          end
        end

        class Early
          let @a :: Integer
          let @b :: Integer

          def initialize(flag :: bool) → void
            @a = 1
            if flag
              return
            end
            @b = 2
          end
        end

        class Looped
          var @c :: Integer

          def initialize(count :: Integer) → void
            [1].each { |n| @c = n }
            var index = 0
            while index < count
              decreases count - index
              @c = index
              index += 1
            end
          end
        end

        class Base
          let @x :: Integer

          def initialize(x :: Integer) → void
            @x = x
            describe
          end

          overridable def describe → void
          end
        end

        class Child < Base
          let @y :: Integer

          def initialize(late :: bool) → void
            if late
              super(1)
              @y = 1
            else
              @y = 2
              super(@y)
            end
          end

          override def describe → void
            @y.to_s
          end
        end

        class Plain < Base
          let @v :: Integer

          def initialize → void
            super(1)
            @v = 1
          end
        end

        class Orphan < Base
          let @z :: Integer

          def initialize → void
            @z = 1
          end
        end

        class Bare
          let @a :: Integer
          var @b :: String?
        end

        class Nilable
          var @b :: String?
        end

        class Inherited < Base
          let @w :: Integer
        end

        class Failure < StandardError
          let @code :: Integer

          def initialize(code :: Integer) → void
            super("failure")
            @code = code
          end
        end
      PARFE
    )
  end

  # A method of a superclass that is called on `self`, and `super`, is a call with the contract of the method: the
  # precondition, what it modifies, which the caller says by the instance variables or the models of the superclass,
  # and the postconditions
  def test_methods_of_superclasses_on_self
    assert_errors(
      [
        "50:4: the precondition `start ≥ 0` of `initialize` does not hold, when start = -1",
        "50:4: `initialize` modifies `@count` of an object that is not in the `modifies` of `initialize`",
        "56:4: `raise_level` modifies `@level`: add `modifies @level` to `raised`",
        "57:4: the postcondition `result = 0` of `raised` does not hold, when result = 1",
        "69:4: `give` modifies `@count` of an object that is not in the `modifies` of `given`",
        "73:4: the precondition `n > 0` of `step` does not hold, when n = 0",
        "88:10: `declared` modifies `@level` of an object that is not in the `modifies` of `use`",
        "89:4: the postcondition `result = 0` of `use` does not hold, when result = 1"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          attr_reader :count

          def increment → void
            modifies @count
            ensures @count′ = @count + 1
            @count = @count + 1
          end
        end

        class Base
          model height :: Integer
          var @level :: Integer
          model height = @level

          def initialize(start :: Integer, counter :: Counter) → void
            requires start ≥ 0
            modifies counter
            @level = start
            counter.increment
          end

          attr_reader :level

          def raise_level → void
            modifies height
            ensures height′ = height + 1
            @level = @level + 1
          end

          def give(counter :: Counter) → void
            modifies counter
            counter.increment
          end

          overridable def step(n :: Integer) → Integer
            requires n > 0
            n
          end
        end

        class Child < Base
          def initialize(counter :: Counter) → void
            super(-1, counter)
          end

          def raised → Integer
            ensures result = 0
            let before = level
            raise_level
            level == before ? 0 : 1
          end

          def declared → Integer
            modifies height
            ensures result = 1
            let before = level
            raise_level
            level == before + 1 ? 1 : 0
          end

          def given(counter :: Counter) → void
            give(counter)
          end

          override def step(n :: Integer) → Integer
            super(0)
          end
        end

        class Grandchild < Child
          def initialize(counter :: Counter) → void
            modifies counter
            super(counter)
          end
        end

        class User
          def use(child :: Child) → Integer
            ensures result = 0
            let before = child.level
            child.declared
            child.level == before ? 0 : 1
          end
        end
      PARFE
    )
  end

  # The objects of a class have one instance variable of a name, with those of its superclasses
  def test_instance_variables_of_superclasses_declared_again
    assert_errors(
      [
        "21:2: `@level` is an instance variable of `Base`, which `Child` inherits: its objects have one `@level`"
      ],
      <<~PARFE
        class Base
          var @level :: Integer

          def initialize → void
            @level = 0
          end

          attr_reader :level
        end

        class Middle < Base
          var @count :: Integer

          def initialize → void
            @count = 0
            super()
          end
        end

        class Child < Middle
          var @level :: Integer
          var @steps :: Integer

          def initialize → void
            @level = 5
            @steps = 0
            super()
            assert @level = 5
          end
        end

        class Other
          var @level :: Integer

          def initialize → void
            @level = 1
          end
        end
      PARFE
    )
  end

  # A `rescue` clause, the code after a loop, and the code after a block do not know what `super` changed in the body
  def test_what_super_changes_in_a_body
    errors = check(<<~PARFE)
      class Overdraft < StandardError
      end

      class Base
        var @n :: Integer

        def initialize → void
          ensures @n′ = 0
          @n = 0
        end

        attr_reader :n

        overridable def step(k :: Integer) → void
          modifies @n
          raises Overdraft
          @n = @n + 1
          raise new Overdraft("no") if k > 3
        end

        overridable def run(k :: Integer) → void
          modifies @n
          @n = @n + 1
        end

        overridable def each(k :: Integer) → void
          modifies @n
          @n = @n + 1
        end
      end

      class Child < Base
        # What `super` changed is not known in a `rescue` clause
        override def step(k :: Integer) → void
          modifies @n
          let before = n
          begin
            super(k)
          rescue Overdraft
            assert n = before
          end
        end

        # ... after a loop
        override def run(k :: Integer) → void
          modifies @n
          let before = n
          var i = 0
          while i < k
            decreases k - i
            super(k)
            i = i + 1
          end
          assert n = before
        end

        # ... and after a block
        override def each(k :: Integer) → void
          modifies @n
          let before = n
          [1, 2].each { |x| super(x) }
          assert n = before
        end
      end
    PARFE
    assert_equal(
      [
        "40:6: cannot prove `n = before`",
        "54:4: cannot prove `n = before`",
        "62:4: cannot prove `n = before`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # The objects in the instance variables of a superclass are those of `self` in the methods of a subclass: one of
  # the representation changes with `self`, and a shared one is in `modifies`
  def test_objects_of_superclass_instance_variables
    assert_errors(
      [
        "49:4: `note` changes `@log`, which is not in the `modifies` of `unsaid`",
        "57:4: the postcondition `lines′ = lines + [line]` of `wrong` does not hold, when line = 7",
        "96:4: `restock` changes what `@shop` owns, which is not in the `modifies` of `unsaid`"
      ],
      <<~PARFE
        class Journal
          let @lines :: own Array⟨Integer⟩
          let @log :: Array⟨Integer⟩
          model lines :: seq⟨Integer⟩
          model lines = @lines

          def initialize(log :: Array⟨Integer⟩) → void
            ensures lines′ = []
            @lines = new Array⟨Integer⟩()
            @log = log
          end

          def add(line :: Integer) → void
            modifies lines
            ensures lines′ = lines + [line]
            @lines << line
          end

          def note(line :: Integer) → void
            modifies @log
            @log << line
          end
        end

        class Audited < Journal
          def twice(line :: Integer) → void
            modifies lines
            ensures lines′ = lines + [line, line]
            add(line)
            add(line)
          end

          def held(line :: Integer) → void
            modifies @lines
            add(line)
          end

          def plain(line :: Integer) → void
            modifies @lines
            add(line)
          end

          def noted(line :: Integer) → void
            modifies @log
            note(line)
          end

          def unsaid(line :: Integer) → void
            note(line)
          end

          def wrong(line :: Integer) → void
            requires line = 7
            modifies lines
            ensures lines′ = lines + [line]
            add(line)
            add(line)
          end
        end

        class Shop
          let @items :: own Array⟨Integer⟩

          def initialize → void
            @items = new Array⟨Integer⟩()
          end

          def add(item :: Integer) → void
            modifies @items
            @items << item
          end
        end

        class Keeper
          let @shop :: Shop

          def initialize(shop :: Shop) → void
            @shop = shop
          end

          def restock(item :: Integer) → void
            modifies @shop
            @shop.add(item)
          end
        end

        # A shared object of the superclass changes with what it owns
        class Helper < Keeper
          def again(item :: Integer) → void
            modifies @shop
            restock(item)
            restock(item)
          end

          def unsaid(item :: Integer) → void
            restock(item)
          end
        end
      PARFE
    )
  end

  def test_new_objects_of_own_instance_variables
    assert_errors(
      [
        "20:14: `fresh Array⟨Integer⟩` is the type of a parameter, of a result, or of the value of an annotation only",
        "21:15: `fresh Array⟨Integer⟩` is the type of a parameter, of a result, or of the value of an annotation only",
        "24:13: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "26:13: expected `unique Array⟨Integer⟩ | nil`, but `own Array⟨Integer⟩`",
        "39:13: expected `unique Array⟨Integer⟩ | nil`, but `own Array⟨Integer⟩`",
        "46:14: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "48:13: expected `unique Array⟨Integer⟩ | nil`, but `own Array⟨Integer⟩`",
        "49:15: expected `unique Array⟨Integer⟩ | nil`, but `own Array⟨Integer⟩`",
        "50:18: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "57:14: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "58:14: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "66:13: expected `unique Array⟨Integer⟩ | nil`, but `view Array⟨Integer⟩`",
        "68:34: expected `unique Array⟨Integer⟩`, but `view Array⟨Integer⟩`",
        "71:13: expected `unique Array⟨Integer⟩ | nil`, but `view Array⟨Integer⟩ | fresh Array⟨Integer⟩`",
        "77:36: expected `unique Array⟨Integer⟩`, but `view Array⟨Integer⟩`",
        "80:28: expected `fresh Array⟨Integer⟩`, but `view Array⟨Integer⟩`",
        "84:23: `dup` gives the copy the object of `@kept` of `Keeper`, which is `own`"
      ],
      <<~PARFE
        class Counter
          def initialize → void
          end
        end

        class Keeper
          var @kept :: own Array⟨Integer⟩
          attr_accessor :kept

          def initialize(kept :: fresh Array⟨Integer⟩) → void
            @kept = kept
          end
        end

        class Box
          let @first :: own Array⟨Integer⟩
          var @second :: own Array⟨Integer⟩
          var @third :: own Array⟨Integer⟩?
          let @all :: own Array⟨own Array⟨Integer⟩⟩
          var @new :: fresh Array⟨Integer⟩
          var @rows :: Array⟨fresh Array⟨Integer⟩⟩

          def initialize(given :: own Array⟨Integer⟩, taken :: fresh Array⟨Integer⟩) → void
            @first = given
            @second = taken
            @third = taken
            @all = new Array⟨own Array⟨Integer⟩⟩()
            @new = new Array⟨Integer⟩()
            @rows = new Array()
          end

          attr_writer :second

          def created → void
            modifies @second, @third, @first, @all
            let made = [1].dup
            @second = made
            made << 2
            @third = made
            @third ||= [3].dup
            @second += [4]
          end

          def moved → void
            modifies @second, @third
            @second = @first
            let read = @first
            @third = read
            @third ||= @first
            self.second = @first
          end

          def elements → void
            modifies @second, @all
            let made = [1].dup
            @all << made
            @second = made
            @second = @all.fetch(0)
          end

          def returned(flag :: bool) → void
            modifies @second, @third
            let made = [1].dup
            let same = made.push(2)
            @second = made
            @third = same
            let other = [3].dup
            other.tap { |inner| @second = inner }
            let maybe = flag ? [4].dup : nil
            @second = maybe || [5].dup
            @third = maybe || [6].dup
          end

          def stored(keeper :: Keeper) → void
            modifies keeper
            let made = [1].dup
            (2..3).each { |n| keeper.kept = made.push(n) }
            let once = [3].dup
            let first = new Keeper(once.push(4))
            let second = new Keeper(once)
          end

          def copied(keeper :: Keeper, counter :: Counter) → void
            let first = keeper.dup
            let second = counter.dup
          end
        end
      PARFE
    )
  end

  def test_objects_of_own_instance_variables
    errors = check(<<~PARFE)
      class Counter
        var @count :: Integer

        def initialize → void
          @count = 0
        end

        attr_reader :count

        def increment → void
          modifies @count
          ensures  @count′ = @count + 1
          @count += 1
        end
      end

      class Box
        let @first :: own Array⟨Integer⟩
        let @second :: own Array⟨Integer⟩
        var @third :: own Array⟨Integer⟩?
        let @left :: own Counter
        let @right :: own Counter
        let @all :: own Array⟨own Counter⟩

        def initialize → void
          @first = new Array⟨Integer⟩()
          @second = new Array⟨Integer⟩()
          @third = nil
          @left = new Counter()
          @right = new Counter()
          @all = new Array⟨own Counter⟩()
        end

        attr_reader :first, :left

        def push(n :: Integer) → void
          modifies @first
          ensures @second.size′ = @second.size
          @first << n
        end

        def replace → void
          modifies @third, @first, @second, @all
          ensures  @second.size′ = @second.size
          let made = [1].dup
          @third = made
          made << 2
        end

        def third(n :: Integer) → void
          modifies @third
          ensures @first.size′ = @first.size
          let third = @third
          if third
            third << n
          end
        end

        def counters → void
          modifies @left
          ensures @right.count′ = @right.count
          @left.increment
        end

        def other(box :: Box, n :: Integer) → void
          modifies @first
          requires box ≠ self
          ensures  box.first.size′ = box.first.size
          @first << n
        end

        def other_counter(box :: Box) → void
          modifies @left
          requires box ≠ self
          ensures  box.left.count′ = box.left.count
          @left.increment
        end

        def same(box :: Box, n :: Integer) → void
          modifies @first
          ensures box.first.size′ = box.first.size
          @first << n
        end

        def element → void
          modifies @left
          requires @all.size > 0
          let counter = @all.fetch(0)
          let before = counter.count
          @left.increment
          assert counter.count = before
        end

        def parameter(counter :: own Counter) → void
          modifies @left
          let before = counter.count
          @left.increment
          assert counter.count = before
        end
      end
    PARFE
    assert_equal 3, errors.size
    assert_match(/\A82:4: the postcondition `box.first.size′ = box.first.size` of `same` does not hold/, errors[0])
    assert_match(/\A91:4: cannot prove `counter.count = before`/, errors[1])
    assert_match(/\A98:4: cannot prove `counter.count = before`/, errors[2])
  end

  def test_default_values_of_parameters
    assert_errors(
      [
        "5:20: expected `Integer`, but `frozen String`",
        "5:45: expected `String`, but `nil`",
        "8:71: `fourth` is not a method of `Counter`",
        "12:4: expected `unique Array⟨Integer⟩`, but `unique Array⟨Integer⟩ | view Array⟨Integer⟩`",
        "15:44: expected `unique Array⟨Integer⟩`, but `Array⟨Integer⟩`"
      ],
      <<~PARFE
        class Counter
          def initialize(start = 0 :: Integer, step: 1 :: Integer) → void
          end

          def wrong(count = "one" :: Integer, label: nil :: String) → void
          end

          def earlier(first :: Integer, second = first + 1 :: Integer, third = fourth :: Integer, fourth = 0 :: Integer) → void
          end

          def taken(xs :: fresh Array⟨Integer⟩, ys = xs :: fresh Array⟨Integer⟩) → unique Array⟨Integer⟩
            xs
          end

          def shared(xs :: Array⟨Integer⟩, ys = xs :: fresh Array⟨Integer⟩) → void
          end
        end
      PARFE
    )
  end

  # A call that leaves out an optional parameter gives it its default value, which the contract reads where it is a
  # literal of nil, a boolean, a symbol, or an integer
  def test_default_values_in_contracts
    assert_errors(
      [
        "26:4: the postcondition `result = 3` of `spread` does not hold, when result = 7",
        "36:4: the postcondition `result = 1` of `splat` does not hold, when result = 0",
        "40:11: the precondition `offset ≥ 0` of `find` does not hold, when offset = -1",
        "46:4: the postcondition `result->text = \"a\"` of `text` does not hold, when result->text = \"\""
      ],
      <<~PARFE
        class Finder
          def find(offset = 0 :: Integer, flag = nil :: Symbol?, strict = true :: bool) → Integer
            requires offset ≥ 0
            ensures result = offset
            ensures flag = nil ∧ strict ⇒ result ≥ 0
            offset
          end

          def find_at(at: 0 :: Integer, step: -2 :: Integer) → Integer
            ensures at = 0 ⇒ result = step
            at == 0 ? step : 0
          end

          def pad(suffix = "a" :: view String) → fresh String
            ensures result->text = suffix->text
            suffix.dup
          end

          def given → Integer
            ensures result = -2
            find + find_at + find_at(step: 3) - 3
          end

          def spread(options :: Hash⟨Symbol, Integer⟩) → Integer
            ensures result = 3
            find_at(**options)
          end

          def sum(a = 1 :: Integer, b = 0 :: Integer) → Integer
            ensures result = a + b
            a + b
          end

          def splat(xs :: Array⟨Integer⟩) → Integer
            ensures result = 1
            sum(*xs)
          end

          def wrong → Integer
            find + find(-1)
          end

          # A string literal is a new object of the call
          def text → fresh String
            ensures result->text = "a"
            pad
          end
        end
      PARFE
    )
  end

  def test_splat_arguments
    assert_errors(
      [
        "20:8: expected `Integer`, but `String`",
        "22:18: expected `Integer`, but `frozen String`",
        "25:8: expected `view String`, but `Integer`",
        "26:8: expected `Integer`, but `String`",
        "27:14: expected `view String`, but `Integer`",
        "30:9: expected `fresh Array⟨Integer⟩`, but `Array⟨Integer⟩`",
        "34:4: `add` takes 2 arguments, but 3 given",
        "35:4: `add` takes 2 arguments, but 1 given",
        "39:4: `add` takes 2 arguments, but 3 or more given",
        "45:14: expected `Integer`, but `String`",
        "46:14: `options` has no keyword `size`",
        "47:14: expected `Integer`, but `String`"
      ],
      <<~PARFE
        class Calls
          def initialize → void
          end

          def add(a :: Integer, b :: Integer) → Integer
            a + b
          end

          def all(first :: view String, *rest :: Array⟨Integer⟩) → void
          end

          def options(name: :: view String, count: 0 :: Integer) → void
          end

          def take(xs :: fresh Array⟨Integer⟩, ys :: fresh Array⟨Integer⟩) → void
          end

          def run(numbers :: Array⟨Integer⟩, words :: Array⟨String⟩, pair :: [String, Integer], counts :: Hash⟨Symbol, Integer⟩) → void
            add(*numbers)
            add(*words)
            add(1, *numbers)
            add(*numbers, "x")
            all(*pair)
            all(*pair, 2)
            all(*numbers)
            add(*pair)
            options(**counts)
            let made = [1].dup
            let both = [made, made]
            take(*both)
          end

          def count(numbers :: Array⟨Integer⟩, triple :: [Integer, Integer, Integer], one :: [Integer]) → void
            add(*triple)
            add(*one)
            add(*one, *one)
            add(*one, 1)
            add(1, 2, *numbers)
            add(1, 2, 3, *numbers)
          end

          def keywords(given :: { name: String, count: String }, name :: { name: String }, size :: { name: String, size: Integer }, strings :: Hash⟨Symbol, String⟩) → void
            options(**name)
            options(count: 1, **name)
            options(**given)
            options(**size)
            options(**strings)
          end
        end
      PARFE
    )
  end

  def test_operator_writes_of_members
    assert_errors(
      [
        "24:4: `+` is called on `String | nil`, which can be nil",
        "25:17: expected `String`, but `Integer`",
        "26:19: expected `Integer`, but `frozen String`",
        "27:4: `+` is called on `Integer | nil`, which can be nil",
        "28:10: expected `Integer`, but `frozen String`",
        "29:4: `[]=` takes 2 arguments, but 3 given",
        "29:13: expected `String`, but `Integer`",
        "30:21: expected `Integer`, but `frozen String`",
        "31:22: expected `Integer`, but `frozen String`",
        "32:4: `missing` is not a method of `Counter`",
        "36:4: `count` is called on `Counter | nil`, which can be nil",
        "37:4: `[]` is called on `Array⟨String⟩ | nil`, which can be nil",
        "41:4: `[]=` changes `names`, which is not in the `modifies` of `changes`",
        "42:4: `[]=` changes `counts`, which is not in the `modifies` of `changes`",
        "43:4: `count=` modifies `@count` of an object that is not in the `modifies` of `changes`",
        "44:4: `count=` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "45:4: `[]=` changes `@names`, which is not in the `modifies` of `changes`",
        "47:4: `[]=` changes its receiver, and cannot be called on `frozen Array⟨frozen String⟩`, which does not change",
        "51:4: `[]=` changes `names`, which is not in the `modifies` of `reads`",
        "52:4: `[]=` changes what `self` owns: add `modifies @items` to `reads`"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_accessor :count

          def initialize → void
            @count = 0
          end
        end

        class Calls
          let @names :: Array⟨String⟩
          var @items :: own Array⟨Integer⟩
          var @total :: Integer
          attr_accessor :total

          def initialize(names :: Array⟨String⟩) → void
            @names = names
            @items = new Array⟨Integer⟩()
            @total = 0
          end

          def types(names :: Array⟨String⟩, counts :: Hash⟨Symbol, Integer⟩, counter :: Counter) → void
            modifies names, counts, counter
            names[0] += "x"
            names[0] ||= 1
            counts[:a] ||= "x"
            counts[:a] += 1
            names["x"] ||= "y"
            names[1, 2] ||= "y"
            counter.count += "x"
            counter.count ||= "x"
            counter.missing += 1
          end

          def receivers(maybe :: Counter?, names :: Array⟨String⟩?) → void
            maybe.count += 1
            names[0] ||= "x"
          end

          def changes(names :: Array⟨String⟩, counts :: Hash⟨Symbol, Integer⟩, counter :: Counter, read :: view Counter) → void
            names[0] ||= "y".dup
            counts[:a] ||= 0
            counter.count += 1
            read.count += 1
            @names[0] ||= "y".dup
            let fixed = ["a"].freeze
            fixed[0] ||= "b"
          end

          def reads(names :: Array⟨String⟩) → void
            names[0] ||= "y".dup
            @items[0] ||= 1
          end

          def accepted(names :: Array⟨String⟩, counts :: Hash⟨Symbol, Integer⟩, counter :: Counter) → Integer
            requires names.size > 0
            modifies names, counts, counter, @names, @total, @items
            names[0] += "y"
            names[1] ||= "y".dup
            @names[0] ||= "y".dup
            @items[0] ||= 1
            self.total += 1
            let made = ["a".dup].dup
            made[0] += "b"
            made[1] ||= "c".dup
            let size = (names[2] ||= "z".dup).size
            let kept = (counts[:a] ||= 0)
            let changed = (counts[:a] &&= 1) :: Integer?
            let count = (counter.count += 2)
            size + kept + count
          end
        end
      PARFE
    )
  end

  def test_symbol_blocks
    assert_errors(
      [
        "29:29: expected `Integer`, but `frozen String`",
        "30:29: `missing` is not a method of `Symbol`",
        "31:31: `hidden` is private",
        "32:19: `increment` modifies `@count` of an object that is not in the `modifies` of `wrong`",
        "34:31: expected `Integer`, but `Symbol`",
        "35:30: `zero?` takes 0 arguments, but 1 given",
        "37:14: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "38:13: `missing` is not a method of `Integer`",
        "39:9: `&:increment` calls `increment` of what the block is given, and the block of `loop` is given nothing"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count = @count + 1
          end

          def zero? → bool
            @count == 0
          end

          private def hidden → Integer
            @count
          end
        end

        class Calls
          def initialize → void
          end

          def wrong(names :: Array⟨Symbol⟩, counters :: Array⟨Counter⟩, counts :: Hash⟨Symbol, Integer⟩) → Integer
            diverges
            let lengths = names.map(&:to_s) :: Array⟨Integer⟩
            let missing = names.map(&:missing)
            let hidden = counters.map(&:hidden)
            counters.each(&:increment)
            let chosen = counters.select(&:count)
            let sum = names.reduce(0, &:+)
            counters.each_with_index(&:zero?)
            let made = new Counter()
            made.tap(&:increment)
            3.times(&:missing)
            loop(&:increment)
            lengths.size + missing.size + hidden.size + chosen.size + sum
          end

          def accepted(names :: Array⟨Symbol⟩, counters :: Array⟨Counter⟩, counts :: Hash⟨Symbol, Integer⟩, numbers :: Array⟨Integer⟩) → Integer
            let strings = names.map(&:to_s)
            let zeros = counters.select(&:zero?)
            let totals = counters.map(&:count)
            let sum = numbers.reduce(0, &:+)
            let keys = counts.map(&:first)
            strings.fetch(0).size + zeros.size + totals.fetch(0) + sum + keys.size
          end
        end
      PARFE
    )
  end

  def test_new_objects_of_own_elements
    assert_errors(
      [
        "82:12: expected `unique Counter`, but `own Counter`",
        "83:14: expected `unique Counter`, but `own Counter`",
        "83:21: expected `unique Counter`, but `own Counter`",
        "84:17: expected `unique Counter`, but `own Counter`",
        "85:19: expected `unique Counter`, but `own Counter`",
        "86:14: expected `unique Counter`, but `own Counter`",
        "87:16: expected `unique Counter`, but `own Counter`",
        "88:20: expected `unique Counter`, but `own Counter`",
        "89:12: expected `unique Counter`, but `own Counter`",
        "94:12: expected `unique Counter`, but `own Counter`",
        "95:16: expected `view Array⟨unique Counter⟩`, but `own Array⟨own Counter⟩`",
        "96:14: expected `unique Counter`, but `own Counter`",
        "97:35: expected `unique Counter`, but `own Counter`",
        "98:59: expected `unique Counter`, but `own Counter`",
        "99:13: expected `unique Counter`, but `own Counter`",
        "104:12: expected `unique Array⟨own Counter⟩`, but `fresh Array⟨view Counter⟩`",
        "105:12: expected `unique Array⟨own Counter⟩`, but `fresh Array⟨view Counter⟩`",
        "106:33: expected `unique Counter`, but `own Counter`",
        "108:22: expected `(λ(own Counter) → unique Counter) | nil`, but `λ(view Counter) → own Counter`",
        "109:11: expected `unique Array⟨own Counter⟩`, but `fresh Array⟨view Counter⟩`",
        "110:13: expected `unique Counter`, but `own Counter`",
        "110:12: expected `unique Array⟨own Counter⟩`, but `frozen Array⟨own Counter⟩`: a literal is frozen, so write `new Array⟨own Counter⟩()` for an array that changes",
        "115:12: expected `unique Counter`, but `own Counter`",
        "115:11: expected `unique Array⟨own Counter⟩`, but `frozen Array⟨own Counter⟩`: a literal is frozen, so write `new Array⟨own Counter⟩()` for an array that changes",
        "116:21: expected `unique Counter`, but `own Counter`",
        "116:13: expected `unique Hash⟨Symbol, own Counter⟩`, but `frozen Hash⟨Symbol, own Counter⟩`: a literal is frozen, so write `new Hash⟨Symbol, own Counter⟩()` for a hash that changes",
        "117:13: expected `unique Counter`, but `own Counter`",
        "117:20: expected `unique Counter`, but `own Counter`",
        "119:12: expected `[unique Counter, unique Counter]`, but `[own Counter, own Counter]`",
        "121:13: expected `{ left: unique Counter }`, but `{ left: own Counter }`",
        "126:36: expected `unique Counter`, but `own Counter`",
        "127:13: expected `unique Counter`, but `own Counter`",
        "128:17: expected `unique Counter`, but `own Counter`",
        "129:14: expected `Box⟨unique Counter⟩`, but `own Box⟨own Counter⟩`",
        "130:13: expected `unique Box⟨own Counter⟩`, but `fresh Box⟨view Counter⟩`",
        "135:4: the type parameter `T` of `keep` is `own Counter`, which a method with `modifies` does not take: it can keep the objects in two places",
        "136:4: the type parameter `T` of `keep` is `own Counter`, which a method with `modifies` does not take: it can keep the objects in two places",
        "137:12: the type parameter `T` of `keep` is `own Counter`, which a method with `modifies` does not take: it can keep the objects in two places",
        "153:22: expected `unique Counter`, but `own Counter`",
        "189:15: `<<` changes its receiver, and cannot be called on `view Array⟨view Counter⟩`, which is only read",
        "190:24: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "193:11: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count = @count + 1
          end
        end

        class Box⟨T⟩
          var @value :: T
          attr_accessor :value

          def initialize(value :: T) → void
            @value = value
          end

          def put(value :: T) → void
            modifies @value
            @value = value
          end

          def give(other :: Box⟨T⟩) → void
            modifies other
            other.put(@value)
          end

          def wrap → fresh Box⟨T⟩
            new Box⟨T⟩(@value)
          end
        end

        class Helper
          def initialize → void
          end

          def keep⟨T⟩(xs :: Array⟨T⟩, x :: T) → void
            modifies xs
            xs << x
          end
        end

        class Board
          var @left :: own Counter
          var @all :: own Array⟨own Counter⟩
          var @more :: own Array⟨own Counter⟩
          var @named :: own Hash⟨Symbol, own Counter⟩
          var @pair :: [own Counter, own Counter]
          var @slots :: { left: own Counter }
          var @box :: own Box⟨own Counter⟩
          var @other :: own Box⟨own Counter⟩
          let @list :: Array⟨own Counter⟩
          let @helper :: Helper

          def initialize(helper :: Helper) → void
            @left = new Counter()
            @all = new Array⟨own Counter⟩()
            @more = new Array⟨own Counter⟩()
            @named = new Hash⟨Symbol, own Counter⟩()
            @pair = [new Counter(), new Counter()]
            @slots = { left: new Counter() }
            @box = new Box⟨own Counter⟩(new Counter())
            @other = new Box⟨own Counter⟩(new Counter())
            @list = new Array⟨own Counter⟩()
            @helper = helper
          end

          def list → Array⟨own Counter⟩
            @list
          end

          def slots → { left: own Counter }
            @slots
          end

          def stored(counter :: own Counter) → void
            modifies @all, @named
            @all << @left
            @all.push(@left, counter)
            @all.unshift(@left)
            @all.insert(0, @left)
            @all[0] = @left
            @all[0] ||= @left
            @named[:left] = @left
            @all << first
          end

          def moved → void
            modifies @list, @all, @more
            @all << @more.fetch(0)
            @all.concat(@more)
            @all.push(*@more)
            @all.each { |counter| @more << counter }
            @all.each_with_object(@more) { |counter, more| more << counter }
            @list << @left
          end

          def copied → void
            modifies @more, @all
            @more = @all.dup
            @more = @all.select { |counter| true }
            @more = @all.map { |counter| counter }
            let left = -> (counter :: view Counter) { @left }
            @more = @all.map(&left)
            @all = @named.values
            @more = [*@all]
          end

          def written → void
            modifies @all, @named, @pair, @slots
            @all = [@left]
            @named = { left: @left }
            @pair = [@left, @left]
            let pair = @pair
            @pair = pair
            let slots = @slots
            @slots = slots
          end

          def boxed → void
            modifies @box, @other
            @box = new Box⟨own Counter⟩(@left)
            @box.put(@left)
            @box.value = @left
            @box.give(@other)
            @other = @box.wrap
          end

          def generic → void
            modifies @list, @all
            keep(@all, @left)
            keep(@all, new Counter())
            @helper.keep(@list, @left)
          end

          def accepted(names :: Array⟨Symbol⟩) → Integer
            modifies @more, @list, @all, @left, @named, @pair, @box, @other, @slots
            @all << new Counter()
            let made = new Counter()
            @all << made
            made.increment
            @all[0] = new Counter()
            @all[1] ||= new Counter()
            @all.push(new Counter(), new Counter())
            @all << new Counter()
            @named[:left] = new Counter()
            @list << new Counter()
            @more = names.map { |name| new Counter() }
            @more = @all.map(&:dup)
            @box.put(new Counter())
            @box.value = new Counter()
            @box.value.increment
            @all.each { |counter| counter.increment }
            @named.each { |name, counter| counter.increment }
            let found = @all.find { |counter| true }
            if found
              found.increment
            end
            last(@all).increment
            let copy = @all.dup
            let chosen = @all.select { |counter| true }
            let wrapped = @box.wrap
            copy.size + chosen.size + @named.values.size
          end

          private def first → own Counter
            @left
          end

          private def keep⟨T⟩(xs :: own Array⟨T⟩, x :: T) → void
            modifies xs
            xs << x
          end

          private def last⟨T⟩(xs :: view Array⟨T⟩) → T
            xs.fetch(-1)
          end
        end

        class Reader
          def initialize → void
          end

          def run(board :: Board, counter :: Counter) → void
            board.list << counter
            board.list.fetch(0).increment
            let slot = board.slots[:left]
            if slot
              slot.increment
            end
          end
        end
      PARFE
    )
  end

  def test_own_type_arguments_of_shared_receivers
    # An object of `own T` in the type arguments of a receiver is of the receiver. It is of the representation of
    # `self` only where the receiver is, and another object, which a shared receiver or a view is, only reads it.
    assert_errors(
      [
        "34:16: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "49:16: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "50:16: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "51:32: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "52:20: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "53:19: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "63:4: expected `own Counter`, but `view Counter`"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          attr_reader :count

          def increment → void
            modifies @count
            @count = @count + 1
          end
        end

        class Base⟨T⟩
          let @value :: T

          def initialize(value :: T) → void
            @value = value
          end

          def value → T
            @value
          end
        end

        class Board < Base⟨own Counter⟩
          def bump → void
            value.increment
          end

          def bump_other(other :: Board) → void
            other.value.increment
          end
        end

        class User
          let @list :: Array⟨own Counter⟩
          let @all :: own Array⟨own Counter⟩

          def initialize → void
            @list = new Array⟨own Counter⟩()
            @all = new Array⟨own Counter⟩()
          end

          def poke(board :: Board, xs :: Array⟨own Counter⟩, named :: Hash⟨Symbol, own Counter⟩) → void
            modifies board, xs, named, @list, @all
            board.value.increment
            xs.fetch(0).increment
            xs.each { |counter| counter.increment }
            named.fetch(:a).increment
            @list.fetch(0).increment
            @all.fetch(0).increment
            @all.each { |counter| counter.increment }
          end

          def read(board :: Board, xs :: Array⟨own Counter⟩) → Integer
            board.value.count + xs.fetch(0).count
          end

          def leak(board :: Board) → own Counter
            board.value
          end
        end
      PARFE
    )
  end

  def test_representation_of_union_receivers
    assert_errors(
      [
        "43:14: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "44:15: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            @count = @count + 1
          end
        end

        class Left
          var @item :: own Counter

          def initialize → void
            @item = new Counter()
          end

          def item → own Counter
            @item
          end
        end

        class Right
          var @item :: own Counter

          def initialize → void
            @item = new Counter()
          end

          def item → own Counter
            @item
          end
        end

        class Reader
          def initialize → void
          end

          def run(side :: Left | Right, right :: Right | Left) → void
            side.item.increment
            right.item.increment
          end
        end
      PARFE
    )
  end

  def test_objects_handed_over
    assert_errors(
      [
        "23:4: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "27:4: expected `fresh Array⟨Integer⟩`, but `unique Array⟨Integer⟩`",
        "31:4: expected `fresh Array⟨Integer⟩`, but `unique Array⟨Integer⟩`",
        "45:13: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "50:13: expected `unique Array⟨Integer⟩`, but `own Array⟨Integer⟩`",
        "61:19: expected `unique Array⟨Integer⟩`, but `view Array⟨Integer⟩`",
        "62:19: expected `unique Array⟨Integer⟩`, but `Array⟨Integer⟩`",
        "67:9: `<<` changes its receiver, and cannot be called on `view Array⟨Integer⟩`, which is only read",
        "72:19: expected `unique Array⟨Integer⟩`, but `Array⟨Integer⟩`",
        "80:4: the postcondition `result = 1` of `older` does not hold, when result = 2",
        "97:4: the postcondition `result = 1` of `handed` does not hold, when result = 2",
        "100:18: `unique Buffer` is the type of a parameter, of a result, of the value of an annotation, or of a `var` instance variable only",
        "105:52: expected `fresh Array⟨Integer⟩`, but `unique Array⟨Integer⟩`",
        "114:31: expected `fresh Array⟨Integer⟩`, but `unique Array⟨Integer⟩`"
      ],
      <<~PARFE
        class Buffer
          var @items :: own Array⟨Integer⟩
          var @other :: own Array⟨Integer⟩
          let @fixed :: frozen Array⟨Integer⟩

          def initialize(items :: unique Array⟨Integer⟩, fixed :: fresh Array⟨Integer⟩) → void
            @items = items
            @other = new Array⟨Integer⟩()
            @fixed = fixed.freeze
          end

          def replace(items :: unique Array⟨Integer⟩) → void
            modifies @items, items
            @items = items
            items << 1
          end

          def copy → unique Array⟨Integer⟩
            @items.dup
          end

          def leak → unique Array⟨Integer⟩
            @items
          end

          def made → fresh Array⟨Integer⟩
            copy
          end

          def same(items :: fresh Array⟨Integer⟩) → fresh Array⟨Integer⟩
            items
          end

          def passed(items :: fresh Array⟨Integer⟩) → unique Array⟨Integer⟩
            items
          end

          def shared(items :: unique Array⟨Integer⟩) → Array⟨Integer⟩
            items
          end

          def twice(items :: unique Array⟨Integer⟩) → void
            modifies @items, @other
            @items = items
            @other = items
          end

          def kept(items :: own Array⟨Integer⟩) → void
            modifies @items
            @items = items
          end
        end

        class User
          def initialize → void
          end

          def run(buffer :: Buffer, given :: unique Array⟨Integer⟩, shared :: Array⟨Integer⟩) → void
            modifies buffer, given, shared
            buffer.replace(given)
            buffer.replace(given)
            buffer.replace(shared)
            buffer.replace([1, 2].dup)
            let copy = buffer.copy
            copy << 3
            buffer.replace(copy)
            copy << 4
            buffer.kept([3].dup)
            buffer.kept(buffer.copy)
            let both = buffer.copy
            let alias_one = both
            buffer.replace(both)
          end

          def older(buffer :: Buffer) → Integer
            ensures result = 1
            let before = [1].dup
            let copy = buffer.copy
            copy << 3
            before.size
          end

          def newer(buffer :: Buffer) → Integer
            ensures result = 1
            let before = [1]
            let made = buffer.made
            made << 3
            before.size
          end

          def handed(buffer :: Buffer) → Integer
            modifies buffer
            ensures result = 1
            let before = [1].dup
            let after = buffer.passed(before)
            after << 3
            before.size
          end

          def types(xs :: Array⟨unique Buffer⟩) → void
            let ys = [1].dup :: unique Array⟨Integer⟩
          end

          def lambdas → void
            let same = ->(xs :: fresh Array⟨Integer⟩) { xs } :: λ(fresh Array⟨Integer⟩) → fresh Array⟨Integer⟩
            let passed = ->(xs :: fresh Array⟨Integer⟩) { xs } :: λ(fresh Array⟨Integer⟩) → unique Array⟨Integer⟩
          end

          def each_new(&blk :: λ(fresh Array⟨Integer⟩) → fresh Array⟨Integer⟩) → fresh Array⟨Integer⟩
            yield [1].dup
          end

          def blocks → void
            let same = each_new { |xs| xs }
            let made = each_new { |xs| xs.dup }
          end
        end
      PARFE
    )
  end

  def test_calls_on_union_receivers
    assert_errors(
      [
        "36:6: `increment` modifies `@count` of an object that is not in the `modifies` of `bump`",
        "42:6: `increment` modifies `@count` of an object that is not in the `modifies` of `same`",
        "43:4: the postcondition `result = 0` of `same` does not hold, when result = 1",
        "47:6: `increment` changes its receiver, and cannot be called on `view Counter`, which is only read",
        "47:6: `increment` changes its receiver, and cannot be called on `view Gauge`, which is only read",
        "56:7: `<<` changes its receiver, and cannot be called on `view Array⟨Integer⟩ | fresh Array⟨Integer⟩`, which is only read"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            ensures @count′ = @count + 1
            @count += 1
          end
        end

        class Gauge
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def increment → void
            modifies @count
            ensures @count′ = @count + 1
            @count += 1
          end
        end

        class User
          def initialize → void
          end

          def bump(x :: Counter | Gauge) → void
            x.increment
          end

          def same(x :: Counter, y :: Counter | Gauge) → Integer
            ensures result = 0
            let before = x.count
            y.increment
            x.count == before ? 0 : 1
          end

          def viewed(x :: view Counter | view Gauge) → void
            x.increment
          end

          def given(sink :: Sink, flag :: bool) → void
            modifies sink
            let xs = [1].dup
            if flag
              sink.take(xs)
            end
            xs << 2
          end

          def kept(flag :: bool) → Integer
            ensures result = 2
            let xs = [1].dup
            if flag
              let ys = xs
            end
            xs << 2
            xs.size
          end
        end

        class Sink
          var @all :: own Array⟨Integer⟩

          def initialize → void
            @all = new Array⟨Integer⟩()
          end

          def take(xs :: unique Array⟨Integer⟩) → void
            modifies @all
            @all = xs
          end
        end
      PARFE
    )
  end

  def test_unique_instance_variables
    assert_errors(
      [
        "7:16: `unique Array⟨Token⟩` is the type of a parameter, of a result, of the value of an annotation, or of a `var` instance variable only",
        "8:19: an instance variable of `unique T` has no `own` in its type arguments: `unique Array⟨own Lexer⟩`",
        "38:4: expected `unique Array⟨Token⟩`, but `view Array⟨Token⟩`",
        "44:4: `@tokens` has no object when `leak2` returns: a variable took it, so assign `@tokens` before",
        "50:16: `@tokens` has no object: a variable took it, and `@tokens` is not assigned since",
        "58:4: `@tokens` has no object before calling `bump`: a variable took it, so assign `@tokens` before",
        "58:4: `bump` modifies `@count`: add `modifies @count` to `leak4`",
        "66:4: `@tokens` has no object: a variable took it, and `@tokens` is not assigned since",
        "67:4: `@tokens` has no object: a variable took it, and `@tokens` is not assigned since",
        "67:4: `@tokens` has no object when `leak5` returns: a variable took it, so assign `@tokens` before",
        "88:11: `<<` changes its receiver, and cannot be called on `view Array⟨Token⟩`, which is only read"
      ],
      <<~PARFE
        data Token(kind :: Symbol, text :: String)
        end

        class Lexer
          var @tokens :: unique Array⟨Token⟩
          var @count :: Integer
          let @fixed :: unique Array⟨Token⟩
          var @counters :: unique Array⟨own Lexer⟩

          def initialize → void
            @tokens = new Array⟨Token⟩()
            @count = 0
            @fixed = new Array⟨Token⟩()
            @counters = new Array⟨own Lexer⟩()
          end

          def push(token :: Token) → void
            modifies @tokens
            ensures @tokens.size′ = @tokens.size + 1
            @tokens << token
          end

          def size → Integer
            ensures result = @tokens.size
            @tokens.size
          end

          def finish → unique Array⟨Token⟩
            modifies @tokens
            ensures result.size = @tokens.size
            ensures @tokens.size′ = 0
            let tokens = @tokens
            @tokens = new Array⟨Token⟩()
            tokens
          end

          def leak → unique Array⟨Token⟩
            @tokens
          end

          def leak2 → unique Array⟨Token⟩
            modifies @tokens
            let tokens = @tokens
            tokens
          end

          def leak3 → Array⟨Token⟩
            modifies @tokens
            let tokens = @tokens
            let again = @tokens
            @tokens = new Array⟨Token⟩()
            tokens
          end

          def leak4 → unique Array⟨Token⟩
            modifies @tokens
            let tokens = @tokens
            bump
            @tokens = new Array⟨Token⟩()
            tokens
          end

          def leak5 → view Array⟨Token⟩
            modifies @tokens
            let tokens = @tokens
            @tokens.size
            @tokens
          end

          def bump → void
            modifies @count
            @count += 1
          end

          def read → view Array⟨Token⟩
            @tokens
          end

          def read2 → Integer
            let tokens = @tokens
            tokens.size
          end

          def back(token :: Token) → void
            modifies @tokens
            let tokens = @tokens
            @tokens = tokens
            tokens << token
          end

          def replace(tokens :: unique Array⟨Token⟩) → unique Array⟨Token⟩
            modifies @tokens
            let old = @tokens
            @tokens = tokens
            old
          end
        end
      PARFE
    )
  end

  def test_unique_instance_variables_in_loops_and_branches
    assert_errors(
      [
        "52:4: `@tokens` can be assigned while `<<` changes its object",
        "77:6: `@tokens` has no object at the end of the loop: a variable took it, so assign `@tokens` before",
        "84:8: `@tokens` has no object at `break`: a variable took it, so assign `@tokens` before",
        "80:4: `@tokens` has no object when `loops` returns: a variable took it, so assign `@tokens` before",
        "98:12: `@tokens` has no object at the end of the block: a variable took it, so assign `@tokens` before",
        "108:4: `@tokens` has no object: a variable took it, and `@tokens` is not assigned since",
        "108:4: `@tokens` has no object when `branch` returns: a variable took it, so assign `@tokens` before",
        "118:8: `<<` changes its receiver, and cannot be called on `view Array⟨Token⟩ | unique Array⟨Token⟩`, which is only read",
        "124:16: `@tokens` is taken in a body with `rescue` or `ensure`, which can stop before `@tokens` is assigned",
        "133:25: `<<` changes its receiver, and cannot be called on `view Array⟨Token⟩`, which is only read",
        "148:4: only a new object can be frozen, and `@tokens` is `view Array⟨Token⟩`",
        "153:24: `push` changes its receiver, and cannot be called on `view Array⟨Token⟩`, which is only read",
        "154:4: expected `unique Array⟨Token⟩`, but `view Array⟨Token⟩`",
        "158:4: `dup` gives the copy the object of `@tokens` of `Lexer`, which is `unique`",
        "163:4: expected `unique Array⟨Token⟩`, but `view Array⟨Token⟩`",
        "169:15: expected `unique Array⟨Token⟩ | nil`, but `view Array⟨Token⟩`",
        "174:15: expected `unique Array⟨Token⟩ | nil`, but `view Array⟨Token⟩`",
        "185:11: `<<` changes its receiver, and cannot be called on `view Array⟨Token⟩`, which is only read",
        "186:14: expected `unique Array⟨Token⟩`, but `view Array⟨Token⟩`",
        "189:12: `<<` is called on `view Array⟨Token⟩ | nil`, which can be nil"
      ],
      <<~PARFE
        data Token(kind :: Symbol, text :: frozen String)
        end

        class Sink
          var @all :: own Array⟨Token⟩

          def initialize → void
            @all = new Array⟨Token⟩()
          end

          def take(tokens :: unique Array⟨Token⟩) → void
            modifies @all
            @all = tokens
          end
        end

        class Lexer
          var @tokens :: unique Array⟨Token⟩
          var @pending :: unique Array⟨Token⟩?
          var @count :: Integer
          attr_reader :tokens
          attr_writer :pending

          def initialize → void
            @tokens = new Array⟨Token⟩()
            @pending = nil
            @count = 0
          end

          def bump → Token
            modifies @count
            @count += 1
            new Token(kind: :word, text: "a")
          end

          def swap_out(sink :: Sink) → Token
            modifies @tokens, sink
            let old = @tokens
            @tokens = new Array⟨Token⟩()
            sink.take(old)
            new Token(kind: :word, text: "a")
          end

          def args_ok → void
            modifies @count, @tokens
            @tokens << bump
            @tokens << new Token(kind: :word, text: @tokens.size.to_s)
          end

          def args_bad(sink :: Sink) → void
            modifies @tokens, sink
            @tokens << swap_out(sink)
          end

          def block_ok → void
            modifies @count
            @tokens.each { |token| bump }
          end

          def block_given(&blk :: λ(Token) → Token) → void
            blk keeps self
            @tokens.each { |token| yield token }
          end

          def loops(sink :: Sink) → void
            modifies @tokens, sink
            var i = 0
            while i < 3
              decreases 3 - i
              let old = @tokens
              @tokens = new Array⟨Token⟩()
              sink.take(old)
              i += 1
            end
            while i < 6
              decreases 6 - i
              let old = @tokens
              i += 1
            end
            while i < 9
              decreases 9 - i
              let old = @tokens
              if i == 7
                break
              end
              @tokens = old
              i += 1
            end
          end

          def blocks(sink :: Sink, xs :: Array⟨Integer⟩) → void
            modifies @tokens, sink
            xs.each do |x|
              let old = @tokens
              @tokens = new Array⟨Token⟩()
              sink.take(old)
            end
            xs.each do |x|
              let old = @tokens
            end
          end

          def branch(flag :: bool) → void
            modifies @tokens
            if flag
              let old = @tokens
            end
            @tokens.size
          end

          def given_in_branch(flag :: bool, sink :: Sink) → void
            modifies @tokens, sink
            let old = @tokens
            @tokens = new Array⟨Token⟩()
            if flag
              sink.take(old)
            end
            old << new Token(kind: :word, text: "a")
          end

          def rescued → void
            modifies @tokens
            begin
              let old = @tokens
              @tokens = old
            rescue StandardError
              @tokens.size
            end
          end

          def lambdas → void
            let f = -> { @tokens.size }
            let g = -> { @tokens << new Token(kind: :word, text: "a") }
            let h = -> { let t = @tokens; t.size }
          end

          def pending(token :: Token) → void
            modifies @pending
            @pending ||= new Array⟨Token⟩()
            @pending&.push(token)
            let again = (@pending ||= new Array⟨Token⟩())
            if @pending
              @pending.size
            end
          end

          def frozen_one → frozen Array⟨Token⟩
            @tokens.freeze
          end

          def chain(token :: Token) → unique Array⟨Token⟩
            modifies @tokens
            @tokens.push(token).push(token)
            @tokens.push(token)
          end

          def copy → Lexer
            dup
          end

          def assigned → unique Array⟨Token⟩
            modifies @tokens
            @tokens = new Array⟨Token⟩()
          end

          def given(tokens :: unique Array⟨Token⟩) → void
            modifies @tokens, @pending
            @tokens = tokens
            @pending = tokens
          end

          def crossed → void
            modifies @tokens, @pending
            @pending = @tokens
          end
        end

        class User
          def initialize → void
          end

          def run(lexer :: Lexer, sink :: Sink) → void
            modifies lexer, sink
            let tokens = lexer.tokens
            tokens << new Token(kind: :word, text: "a")
            sink.take(lexer.tokens)
            lexer.pending = new Array⟨Token⟩()
            let written = (lexer.pending = new Array⟨Token⟩())
            written << new Token(kind: :word, text: "a")
          end
        end

      PARFE
    )
  end

  def test_unique_instance_variables_in_use
    assert_errors(
      [
        "88:4: `@buffer` can be assigned while `add` changes its object",
        "89:25: `@buffer` is in use before calling `swap_out`: this is the block of a method that is changing its object",
        "89:4: `@buffer` can be assigned while `update` changes its object",
        "90:25: `@buffer` is in use before calling `bump`: this is the block of a method that is changing its object",
        "91:25: `@buffer` is not read in the block of a method that is changing its object",
        "92:20: `update` changes the object of `@buffer`, and `blk` can assign `@buffer` meanwhile: write the block here",
        "92:4: `@buffer` can be assigned while `update` changes its object",
        "93:25: `@buffer` is in use before `yield`: this is the block of a method that is changing its object",
        "93:4: `@buffer` can be assigned while `update` changes its object",
        "94:17: the block of `each` can change `@buffer` at the end of the block, and `each` says that its block keeps it",
        "95:17: the block of `each` can change `@buffer` at the end of the block, and `each` says that its block keeps it: it calls the block of `bad`, which keeps what `bad` says, as `blk keeps self`",
        "101:8: `@buffer` has no object before calling `add`: a variable took it, so assign `@buffer` before",
        "103:8: `@buffer` has no object before calling `call`: a variable took it, so assign `@buffer` before",
        "104:4: `@buffer` has no object before `yield`: a variable took it, so assign `@buffer` before",
        "106:22: `@buffer` has no object before `new` of `Watcher`, whose `initialize` has `modifies` or takes an object: a variable took it, so assign `@buffer` before",
        "106:22: `initialize` changes what a shared object owns, which is not in the `modifies` of `taken_calls`"
      ],
      <<~PARFE
        class Buffer
          var @items :: own Array⟨Integer⟩

          def initialize → void
            @items = new Array⟨Integer⟩()
          end

          def add(item :: Integer) → void
            modifies @items
            @items << item
          end

          def update(&blk :: λ(Integer) → Integer) → void
            modifies @items
            var i = 0
            let count = @items.size
            while i < count
              decreases count - i
              let value = yield @items.fetch(i)
              @items[i] = value if i < @items.size
              i += 1
            end
          end

          def each(&blk :: λ(Integer) → void) → void
            blk keeps self
            @items.each { |item| yield item }
          end

          def size → Integer
            @items.size
          end

          def items → view Array⟨Integer⟩
            @items
          end
        end

        class Sink
          var @buffer :: own Buffer

          def initialize → void
            @buffer = new Buffer()
          end

          def take(buffer :: unique Buffer) → void
            modifies @buffer
            @buffer = buffer
          end
        end

        class Holder
          var @buffer :: unique Buffer
          var @count :: Integer

          def initialize → void
            @buffer = new Buffer()
            @count = 0
          end

          def bump → Integer
            modifies @count
            @count += 1
            @count
          end

          def swap_out(sink :: Sink) → Integer
            modifies @buffer, sink
            let old = @buffer
            @buffer = new Buffer()
            sink.take(old)
            1
          end

          def ok(xs :: Array⟨Integer⟩) → void
            modifies @count, @buffer
            @buffer.add(1)
            @buffer.add(bump)
            @buffer.update { |x| x + 1 }
            @buffer.each { |x| bump }
            @buffer.update { |x| x + xs.size }
            let n = @buffer.size
            let view_items = @buffer.items
          end

          def bad(sink :: Sink, &blk :: λ(Integer) → Integer) → void
            modifies @buffer, @count, sink
            @buffer.add(swap_out(sink))
            @buffer.update { |x| swap_out(sink) }
            @buffer.update { |x| bump }
            @buffer.update { |x| @buffer.size }
            @buffer.update(&blk)
            @buffer.update { |x| yield x }
            @buffer.each { |x| swap_out(sink) }
            @buffer.each { |x| yield x }
          end

          def taken_calls(sink :: Sink, &blk :: λ(Integer) → Integer) → void
            modifies @buffer, @count, sink
            let old = @buffer
            old.add(1)
            let n = old.size
            blk.call(1)
            yield 1
            let made = new Buffer()
            let watcher = new Watcher(self)
            @buffer = made
            sink.take(old)
          end
        end

        class Watcher
          let @holder :: Holder

          def initialize(holder :: Holder) → void
            modifies holder
            @holder = holder
            holder.bump
          end
        end
      PARFE
    )
  end

  def test_proofs_with_unique_instance_variables
    assert_errors(
      [
        "62:4: the postcondition `result = 0` of `wrong` does not hold, when result = 1",
        "74:4: the postcondition `result = 0` of `moved` does not hold, when result = 1"
      ],
      <<~PARFE
        class Lexer
          var @tokens :: unique Array⟨Integer⟩
          var @other :: unique Array⟨Integer⟩
          var @owned :: own Array⟨Integer⟩
          let @log :: Array⟨Integer⟩

          def initialize(log :: Array⟨Integer⟩) → void
            @tokens = new Array⟨Integer⟩()
            @other = new Array⟨Integer⟩()
            @owned = new Array⟨Integer⟩()
            @log = log
          end

          def push_all(xs :: Array⟨Integer⟩) → void
            modifies @tokens
            ensures xs.size′ = xs.size
            ensures @tokens.size′ = @tokens.size + 1
            @tokens << xs.size
          end

          def drain(xs :: Array⟨Integer⟩) → void
            modifies xs
            ensures @tokens.size′ = @tokens.size
            xs << 1
          end

          def log(x :: Integer) → void
            modifies @log
            ensures @tokens.size′ = @tokens.size
            @log << x
          end

          def logged(x :: Integer) → void
            modifies @tokens
            ensures @log.size′ = @log.size
            @tokens << x
          end

          def owned(x :: Integer) → void
            modifies @tokens
            ensures @owned.size′ = @owned.size
            @tokens << x
          end

          def owned2(x :: Integer) → void
            modifies @owned
            ensures @tokens.size′ = @tokens.size
            @owned << x
          end

          def both(x :: Integer) → void
            modifies @tokens
            ensures @other.size′ = @other.size
            @tokens << x
          end

          def wrong(x :: Integer) → Integer
            modifies @tokens
            ensures result = 0
            let n = @tokens.size
            @tokens << x
            @tokens.size == n ? 0 : 1
          end

          def moved → Integer
            modifies @tokens, @owned
            ensures result = 0
            ensures @owned.size′ = @tokens.size + 1
            let n = @tokens.size
            let tokens = @tokens
            @tokens = new Array⟨Integer⟩()
            @owned = tokens
            @owned << 5
            tokens.size == n ? 0 : 1
          end

          def moved_before → Integer
            modifies @tokens, @owned
            ensures result = 0
            let tokens = @tokens
            @tokens = new Array⟨Integer⟩()
            @owned = tokens
            let n = @owned.size
            @tokens << 5
            @owned.size == n ? 0 : 1
          end

          def replaced(xs :: Array⟨Integer⟩) → void
            modifies @tokens, xs
            ensures @tokens.size′ = 0
            @tokens = new Array⟨Integer⟩()
            xs << 1
          end

          def copy_all(xs :: Array⟨Integer⟩) → void
            modifies @tokens
            ensures @tokens.size′ = @tokens.size + xs.size
            var i = 0
            let start = @tokens.size
            let count = xs.size
            while i < xs.size
              invariant 0 ≤ i ≤ xs.size
              invariant xs.size = count
              invariant @tokens.size = start + i
              decreases xs.size - i
              @tokens << xs.fetch(i)
              i += 1
            end
          end

          def finish → unique Array⟨Integer⟩
            modifies @tokens
            ensures result.size′ = @tokens.size
            ensures @tokens.size′ = 0
            let tokens = @tokens
            @tokens = new Array⟨Integer⟩()
            tokens
          end
        end

        class User
          def initialize → void
          end

          def run(lexer :: Lexer, xs :: Array⟨Integer⟩) → Integer
            modifies lexer
            requires xs.size = 3
            ensures result = 3
            lexer.push_all(xs)
            let tokens = lexer.finish
            tokens << 1
            lexer.push_all(xs)
            xs.size
          end

          def taken(lexer :: Lexer) → Integer
            modifies lexer
            ensures result = 1
            let tokens = lexer.finish
            let before = tokens.size
            lexer.push_all(tokens)
            tokens.size - before + 1
          end
        end
      PARFE
    )
  end

  def test_unique_instance_variables_are_apart
    assert_errors(
      [
        "25:4: the postcondition `result = 0` of `given_to_a_method` does not hold, when result = 1",
        "41:4: the postcondition `result = 0` of `other_object` does not hold, when result = 1",
        "57:4: the postcondition `result = 0` of `in_loop` does not hold, when result = 1",
        "69:4: the postcondition `result = 0` of `moved` does not hold, when result = 1",
        "80:4: the postcondition `result = 0` of `taken` does not hold, when result = 1",
        "92:4: the postcondition `result = 0` of `given_in_branch` does not hold, when result = 1",
        "101:4: the postcondition `result = 0` of `given` does not hold, when result = 1",
        "135:4: the postcondition `result = 0` of `handed` does not hold, when result = 1"
      ],
      <<~PARFE
        class Lexer
          var @tokens :: unique Array⟨Integer⟩
          var @pending :: unique Array⟨Integer⟩
          attr_reader :tokens

          def initialize → void
            @tokens = new Array⟨Integer⟩()
            @pending = new Array⟨Integer⟩()
          end

          def give(xs :: unique Array⟨Integer⟩) → void
            modifies @pending
            ensures @pending′ = xs
            @pending = xs
          end

          def given_to_a_method → Integer
            modifies @tokens, @pending
            ensures result = 0
            let a = @tokens
            @tokens = new Array⟨Integer⟩()
            give(a)
            let n = a.size
            @pending << 1
            a.size == n ? 0 : 1
          end

          def parameter(xs :: unique Array⟨Integer⟩) → Integer
            modifies @pending
            ensures result = 0
            let n = xs.size
            @pending << 1
            xs.size == n ? 0 : 1
          end

          def other_object(other :: Lexer) → Integer
            modifies @tokens
            ensures result = 0
            let n = other.tokens.size
            @tokens << 1
            other.tokens.size == n ? 0 : 1
          end

          def in_loop(n :: Integer) → Integer
            modifies @tokens, @pending
            ensures result = 0
            let before = @pending.size
            var i = 0
            while i < n
              decreases n - i
              let a = @tokens
              @tokens = new Array⟨Integer⟩()
              @pending = a
              @tokens << 1
              i += 1
            end
            @pending.size == before ? 0 : 1
          end

          def moved → Integer
            modifies @tokens, @pending
            ensures result = 0
            let v = @pending :: view Array⟨Integer⟩
            let n = v.size
            let b = @pending
            @pending = new Array⟨Integer⟩()
            @tokens = b
            @tokens << 1
            v.size == n ? 0 : 1
          end

          def taken → Integer
            modifies @tokens, @pending
            ensures result = 0
            let v = @pending :: view Array⟨Integer⟩
            let n = v.size
            let b = @pending
            @pending = new Array⟨Integer⟩()
            b << 1
            v.size == n ? 0 : 1
          end

          def given_in_branch(c :: bool) → Integer
            modifies @tokens, @pending
            ensures result = 0
            let a = [1].dup
            let n = a.size
            if c
              @pending = a
            end
            @pending << 1
            a.size == n ? 0 : 1
          end

          def given(xs :: unique Array⟨Integer⟩) → Integer
            modifies @pending
            ensures result = 0
            let n = xs.size
            @pending = xs
            @pending << 1
            xs.size == n ? 0 : 1
          end

          def taken_and_assigned → Integer
            modifies @tokens
            ensures result = 0
            let n = @pending.size
            let a = @tokens
            @tokens = new Array⟨Integer⟩()
            a << 1
            @pending.size == n ? 0 : 1
          end
        end

        class User
          def initialize → void
          end

          def viewed(lexer :: Lexer) → Integer
            modifies lexer
            ensures result = 0
            let v = lexer.tokens
            let n = v.size
            let a = [1, 2].dup
            lexer.give(a)
            lexer.tokens.size == n ? 0 : 1
          end

          def handed(lexer :: Lexer, xs :: unique Array⟨Integer⟩) → Integer
            modifies lexer
            ensures result = 0
            let n = xs.size
            lexer.give(xs)
            lexer.parameter(new Array⟨Integer⟩())
            xs.size == n ? 0 : 1
          end
        end
      PARFE
    )
  end

  def test_objects_handed_over_to_other_places
    assert_errors(
      [
        "47:4: the postcondition `result = 0` of `run` does not hold, when result = 1",
        "60:7: `<<` changes an object of `Array`, which is not in the `modifies` of `run`",
        "61:4: the postcondition `result = 0` of `run` does not hold, when result = 1"
      ],
      <<~PARFE
        class Lexer
          var @tokens :: unique Array⟨Integer⟩

          def initialize → void
            @tokens = new Array⟨Integer⟩()
          end

          def push(x :: Integer) → void
            modifies @tokens
            ensures @tokens.size′ = @tokens.size + 1
            @tokens << x
          end

          def finish → unique Array⟨Integer⟩
            modifies @tokens
            ensures result = @tokens
            let tokens = @tokens
            @tokens = new Array⟨Integer⟩()
            tokens
          end

          def finish_shared → Array⟨Integer⟩
            modifies @tokens
            ensures result = @tokens
            let tokens = @tokens
            @tokens = new Array⟨Integer⟩()
            tokens
          end
        end

        class Holder
          var @lexer :: own Lexer
          var @items :: own Array⟨Integer⟩

          def initialize → void
            @lexer = new Lexer()
            @items = new Array⟨Integer⟩()
          end

          def run → Integer
            modifies @items, @lexer
            ensures result = 0
            @lexer.push(1)
            let ts = @lexer.finish
            @items = ts
            @items << 5
            1
          end
        end

        class User
          def initialize → void
          end

          def run(lexer :: Lexer) → Integer
            modifies lexer
            ensures result = 0
            lexer.push(1)
            let ts = lexer.finish_shared
            ts << 5
            1
          end
        end
      PARFE
    )
  end

  def test_models_of_unique_instance_variables
    assert_errors(
      [
        "56:4: the postcondition `result = 1` of `wrong` does not hold, when result = 2"
      ],
      <<~PARFE
        class Lexer
          var @tokens :: unique Array⟨Integer⟩
          model tokens :: seq⟨Integer⟩
          model tokens = @tokens

          def initialize → void
            ensures tokens′ = []
            @tokens = new Array⟨Integer⟩()
          end

          def push(x :: Integer) → void
            modifies tokens
            ensures tokens′ = tokens + [x]
            @tokens << x
          end

          def finish → unique Array⟨Integer⟩
            modifies tokens
            ensures result->elements′ = tokens
            ensures tokens′ = []
            let tokens = @tokens
            @tokens = new Array⟨Integer⟩()
            tokens
          end

          def replace(given :: unique Array⟨Integer⟩) → void
            modifies tokens
            ensures tokens′ = given->elements
            @tokens = given
          end
        end

        class User
          def initialize → void
          end

          def run(lexer :: Lexer) → Integer
            modifies lexer
            requires lexer->tokens = []
            ensures result = 2
            lexer.push(1)
            lexer.push(2)
            let tokens = lexer.finish
            lexer.push(3)
            tokens.size
          end

          def wrong(lexer :: Lexer) → Integer
            modifies lexer
            requires lexer->tokens = []
            ensures result = 1
            lexer.push(1)
            let tokens = lexer.finish
            lexer.push(3)
            tokens << 4
            tokens.size
          end
        end
      PARFE
    )
  end

  def test_new_objects_while_an_instance_variable_is_taken
    assert_errors(
      [
        "50:22: `@tokens` has no object before `new` of `Watcher`, whose `initialize` has `modifies` or takes an object: a variable took it, so assign `@tokens` before"
      ],
      <<~PARFE
        class Buffer
          var @items :: own Array⟨Integer⟩
          let @size :: Integer

          def initialize(size :: Integer) → void
            @items = new Array⟨Integer⟩()
            @size = size
          end
        end

        class Watcher
          let @lexer :: Lexer
          var @items :: own Array⟨Integer⟩

          def initialize(lexer :: Lexer, xs :: unique Array⟨Integer⟩) → void
            @lexer = lexer
            @items = xs
            @items << 1
          end
        end

        class Reader
          let @lexer :: Lexer

          def initialize(lexer :: Lexer) → void
            @lexer = lexer
          end
        end

        class Lexer
          var @tokens :: unique Array⟨Integer⟩
          var @buffer :: unique Buffer
          attr_reader :tokens

          def initialize → void
            @tokens = new Array⟨Integer⟩()
            @buffer = new Buffer(1)
          end

          def swap → unique Buffer
            modifies @buffer
            let old = @buffer
            @buffer = new Buffer(16)
            old
          end

          def watched → void
            modifies @tokens
            let tokens = @tokens
            let watcher = new Watcher(self, tokens)
            @tokens = new Array⟨Integer⟩()
          end

          def read → unique Array⟨Integer⟩
            modifies @tokens
            let tokens = @tokens
            let reader = new Reader(self)
            @tokens = new Array⟨Integer⟩()
            tokens
          end
        end
      PARFE
    )
  end

  def test_unique_instance_variables_at_other_times
    assert_errors(
      [
        "21:4: the postcondition `result = 0` of `later` does not hold, when result = 1",
        "37:4: the postcondition `result = 0` of `later_name` does not hold, when result = 1",
        "50:4: the postcondition `result = 0` of `stale` does not hold, when result = 1"
      ],
      <<~PARFE
        class Lexer
          var @owned :: own Array⟨Integer⟩
          var @tokens :: unique Array⟨Integer⟩
          var @pending :: unique Array⟨Integer⟩
          attr_reader :tokens

          def initialize → void
            @owned = new Array⟨Integer⟩()
            @tokens = new Array⟨Integer⟩()
            @pending = new Array⟨Integer⟩()
          end

          def later → Integer
            modifies @tokens, @pending
            ensures result = 0
            @tokens << 1
            let t = @tokens
            @tokens = new Array⟨Integer⟩()
            @pending = t
            let n = @pending.size
            n == 100 ? 1 : 1
          end

          def identity(xs :: unique Array⟨Integer⟩) → unique Array⟨Integer⟩
            ensures result = xs
            xs
          end

          def later_name → Integer
            modifies @pending
            ensures result = 0
            @pending << 1
            let t = @pending
            @pending = new Array⟨Integer⟩()
            let a = identity(t)
            let n = a.size
            n == 100 ? 1 : 1
          end

          def stale(other :: Lexer) → Integer
            modifies @tokens, @owned
            ensures result = 0
            let t = @tokens
            @owned = t
            let l = new Lexer()
            let v = other.tokens
            let n = v.size
            @tokens = new Array⟨Integer⟩()
            @owned << 1
            v.size == n ? 0 : 1
          end
        end
      PARFE
    )
  end

  def test_swap_of_unique_instance_variables
    assert_errors(
      [
        "41:4: the postcondition `result = 0` of `wrong` does not hold, when result = 1"
      ],
      <<~PARFE
        class Pair
          var @left :: unique Array⟨Integer⟩
          var @right :: unique Array⟨Integer⟩

          def initialize → void
            @left = new Array⟨Integer⟩()
            @right = new Array⟨Integer⟩()
          end

          def swap → void
            modifies @left, @right
            ensures @left.size′ = @right.size
            ensures @right.size′ = @left.size
            let left = @left
            let right = @right
            @left = right
            @right = left
          end

          def swap_then_push(x :: Integer) → Integer
            modifies @left, @right
            ensures result = 0
            let n = @left.size
            let left = @left
            let right = @right
            @left = right
            @right = left
            @left << x
            @right.size == n ? 0 : 1
          end

          def wrong(x :: Integer) → Integer
            modifies @left, @right
            ensures result = 0
            let n = @left.size
            let left = @left
            let right = @right
            @left = right
            @right = left
            @right << x
            @right.size == n ? 0 : 1
          end
        end
      PARFE
    )
  end

  def test_quantifiers_in_loops
    assert_errors(
      [
        "30:4: the postcondition `result = true ⇔ positive(xs->elements)` of `without_invariant` does not hold, when result = true",
        "84:4: the postcondition `∀ x ∈ xs->elements. x < result` of `above_all` does not hold",
        "99:4: cannot prove `∀ i ∈ 0...xs.size. xs->elements[0] < xs->elements[i]`, when xs.size = 4"
      ],
      <<~PARFE
        measure positive(numbers :: seq⟨Integer⟩) → bool ≜ ∀ number ∈ numbers. number > 0

        class Search
          def all_positive?(xs :: Array⟨Integer⟩) → bool
            ensures result = true ⇔ positive(xs->elements)
            var i = 0
            while i < xs.size
              invariant 0 ≤ i ≤ xs.size
              invariant ∀ j ∈ 0...i. xs->elements[j] > 0
              decreases xs.size - i
              if xs.fetch(i) <= 0
                return false
              end
              i += 1
            end
            true
          end

          def without_invariant(xs :: Array⟨Integer⟩) → bool
            ensures result = true ⇔ positive(xs->elements)
            var i = 0
            while i < xs.size
              invariant 0 ≤ i ≤ xs.size
              decreases xs.size - i
              if xs.fetch(i) <= 0
                return false
              end
              i += 1
            end
            true
          end

          def largest(xs :: Array⟨Integer⟩) → Integer
            requires xs.size > 0
            ensures result ∈ xs->elements
            ensures ∀ x ∈ xs->elements. x ≤ result
            var best = xs.fetch(0)
            var i = 1
            while i < xs.size
              invariant 1 ≤ i ≤ xs.size
              invariant best ∈ xs->elements
              invariant ∀ j ∈ 0...i. xs->elements[j] ≤ best
              decreases xs.size - i
              let x = xs.fetch(i)
              if x > best
                best = x
              end
              i += 1
            end
            best
          end

          def index_of(xs :: Array⟨Integer⟩, target :: Integer) → Integer?
            ensures result = nil ⇒ target ∉ xs->elements
            ensures result ≠ nil ⇒ 0 ≤ result < xs.size ∧ xs->elements[result] = target
            var i = 0
            while i < xs.size
              invariant 0 ≤ i ≤ xs.size
              invariant ∀ j ∈ 0...i. xs->elements[j] ≠ target
              decreases xs.size - i
              if xs.fetch(i) == target
                return i
              end
              i += 1
            end
            nil
          end

          def has?(xs :: Array⟨Integer⟩, target :: Integer) → bool
            ensures result = true ⇔ ∃ x ∈ xs->elements. x = target
            let found = index_of(xs, target)
            found != nil
          end

          def above_first(xs :: Array⟨Integer⟩) → Integer
            requires xs.size > 0
            ensures ∀ i ∈ 0...1. result ≥ xs->elements[i]
            largest(xs)
          end

          def above_all(xs :: Array⟨Integer⟩) → Integer
            requires xs.size > 0
            ensures ∀ x ∈ xs->elements. x < result
            largest(xs)
          end

          def second(xs :: Array⟨Integer⟩) → bool
            requires positive(xs->elements)
            requires xs.size > 2
            ensures result = true
            xs.fetch(1) > 0
          end

          def increasing(xs :: Array⟨Integer⟩) → void
            requires ∀ i ∈ 0...xs.size, j ∈ 0...xs.size. i < j ⇒ xs->elements[i] < xs->elements[j]
            requires xs.size = 4
            assert xs->elements[0] < xs->elements[2]
            assert ∀ i ∈ 1...xs.size. xs->elements[0] < xs->elements[i]
            assert ∀ i ∈ 0...xs.size. xs->elements[0] < xs->elements[i]
          end
        end
      PARFE
    )
  end

  def test_quantifiers_on_each_side
    assert_errors(
      [
        "4:4: cannot prove `∃ x ∈ s->elements. x > 0`",
        "15:4: cannot prove `∀ x ∈ s->elements. x > 0`",
        "21:4: cannot prove `∀ i ∈ 0...1. s->elements[i] > 0`",
        "34:4: cannot prove `∀ i ∈ 0...1. s->elements[i] ≤ 0`",
        "38:4: cannot prove `∃ x ∈ s->elements. x > 0`",
        "39:4: cannot prove `∀ x ∈ s->elements. x > 0`",
        "47:4: cannot prove `flag = false ⇒ ∀ i ∈ 1...2. s->elements[i] ≤ 0`, when flag = false",
        "55:4: cannot prove `n = 1`, when n = 2",
        "62:4: cannot prove `n = 2 ⇒ ∀ i ∈ 0...1. s->elements[i] ≤ 0`, when n = 2",
        "69:4: cannot prove `∀ i ∈ 4..4. s->elements[i] = i`",
        "79:4: cannot prove `∀ y ∈ t->elements. y ∈ s->elements`",
        "87:4: cannot prove `∀ x ∈ s->elements. x < 0`",
        "94:4: cannot prove `∀ x ∈ [a, b]. x = false`, when a = true, b = true",
        "106:4: the postcondition `∀ y ∈ s->elements′. y ∈ s->elements` of `append` does not hold"
      ],
      <<~PARFE
        class Sides
          def all_then_some(s :: Array⟨Integer⟩) → void
            requires ∀ x ∈ s->elements. x > 0
            assert ∃ x ∈ s->elements. x > 0
          end

          def all_then_some_of_one(s :: Array⟨Integer⟩) → void
            requires ∀ x ∈ s->elements. x > 0
            requires s.size > 0
            assert ∃ x ∈ s->elements. x > 0
          end

          def some_then_all(s :: Array⟨Integer⟩) → void
            requires ∃ x ∈ s->elements. x > 0
            assert ∀ x ∈ s->elements. x > 0
          end

          def some_then_first(s :: Array⟨Integer⟩) → void
            requires ∃ x ∈ s->elements. x > 0
            requires s.size > 0
            assert ∀ i ∈ 0...1. s->elements[i] > 0
          end

          def some_of_one(s :: Array⟨Integer⟩) → void
            requires ∃ x ∈ s->elements. x > 0
            requires s.size = 1
            assert s->elements[0] > 0
          end

          def not_all(s :: Array⟨Integer⟩) → void
            requires ¬(∀ x ∈ s->elements. x > 0)
            assert ∃ x ∈ s->elements. x ≤ 0
            assert s.size > 0
            assert ∀ i ∈ 0...1. s->elements[i] ≤ 0
          end

          def nothing(s :: Array⟨Integer⟩) → void
            assert ∃ x ∈ s->elements. x > 0
            assert ∀ x ∈ s->elements. x > 0
          end

          def both_sides(s :: Array⟨Integer⟩, flag :: bool) → void
            requires flag = true ⇔ ∀ x ∈ s->elements. x > 0
            requires s.size > 1
            assert flag = true ⇒ s->elements[1] > 0
            assert flag = false ⇒ ∃ x ∈ s->elements. x ≤ 0
            assert flag = false ⇒ ∀ i ∈ 1...2. s->elements[i] ≤ 0
          end

          def condition(s :: Array⟨Integer⟩, n :: Integer) → void
            requires if (∀ x ∈ s->elements. x > 0) then n = 1 else n = 2
            requires s.size > 0
            assert n = 2 ⇒ ∃ x ∈ s->elements. x ≤ 0
            assert n = 1 ⇒ s->elements[0] > 0
            assert n = 1
          end

          def value_condition(s :: Array⟨Integer⟩, n :: Integer) → void
            requires n = (if (∀ x ∈ s->elements. x > 0) then 1 else 2)
            requires s.size > 0
            assert n = 1 ⇒ s->elements[0] > 0
            assert n = 2 ⇒ ∀ i ∈ 0...1. s->elements[i] ≤ 0
          end

          def inclusive(s :: Array⟨Integer⟩) → void
            requires s.size > 5
            requires ∀ i ∈ 0..3. s->elements[i] = i
            assert s->elements[3] = 3
            assert ∀ i ∈ 4..4. s->elements[i] = i
          end

          def subset(s :: Array⟨Integer⟩, t :: Array⟨Integer⟩) → void
            requires ∀ x ∈ s->elements. x ∈ t->elements
            requires ∀ y ∈ t->elements. y > 0
            requires s.size > 0
            assert s->elements[0] ∈ t->elements
            assert s->elements[0] > 0
            assert ∀ x ∈ s->elements. x > 0
            assert ∀ y ∈ t->elements. y ∈ s->elements
          end

          def shadow(x :: Integer, s :: Array⟨Integer⟩) → void
            requires x < 0
            requires ∀ x ∈ s->elements. x > 0
            requires s.size > 0
            assert s->elements[0] > x
            assert ∀ x ∈ s->elements. x < 0
          end

          def literal(a :: bool, b :: bool) → void
            requires a = true ∧ b = true
            assert ∀ x ∈ [a, b]. x = true
            assert ∃ x ∈ [a, b]. x = b
            assert ∀ x ∈ [a, b]. x = false
          end

          def append(s :: Array⟨Integer⟩, x :: Integer) → void
            modifies s
            requires ∀ y ∈ s->elements. y > 0
            requires x > 0
            ensures ∀ y ∈ s->elements′. y > 0
            ensures ∀ y ∈ s->elements′. y ∈ s->elements ∨ y = x
            ensures ∀ y ∈ s->elements. y ∈ s->elements′
            ensures x ∈ s->elements′
            ensures ∀ y ∈ s->elements′. y ∈ s->elements
            s << x
          end
        end
      PARFE
    )
  end

  def test_quantifiers_in_invariants
    assert_errors(
      [
        "46:4: the invariant `∀ counter ∈ @counters->elements. counter.count ≥ 0` does not hold when `drop` returns",
        "78:4: the invariant `∀ item ∈ items. item > 0` does not hold when `add_any` returns",
        "88:4: the postcondition `result ≠ nil ⇒ result > 1` of `last` does not hold, when result = 1",
        "100:23: `xs` is `Array⟨Integer⟩`, which is not a sequence, a set, a map, or a range of integers: write `xs->elements`",
        "104:37: `x` is `Integer`, which is not a condition: compare it, as `x ≠ nil`",
        "108:27: `xs` is `Array⟨Integer⟩`, which is not an integer",
        "112:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "118:11: `x` is not a parameter or a variable"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            ensures @count′ = 0
            @count = 0
          end

          def increment → void
            modifies @count
            ensures @count′ = @count + 1
            @count += 1
          end

          def decrement → void
            modifies @count
            ensures @count′ = @count - 1
            @count -= 1
          end
        end

        class Board
          let @counters :: own Array⟨own Counter⟩

          invariant ∀ counter ∈ @counters->elements. counter.count ≥ 0

          def initialize → void
            @counters = new Array⟨own Counter⟩()
          end

          def add → void
            modifies @counters
            @counters << new Counter()
          end

          def bump(index :: Integer) → void
            modifies @counters
            requires 0 ≤ index < @counters.size
            @counters.fetch(index).increment
          end

          def drop(index :: Integer) → void
            modifies @counters
            requires 0 ≤ index < @counters.size
            @counters.fetch(index).decrement
          end

          def first → bool
            requires @counters.size > 0
            ensures result = true
            @counters.fetch(0).count >= 0
          end
        end

        class Positives
          model items :: seq⟨Integer⟩
          let @items :: own Array⟨Integer⟩
          model items = @items

          invariant ∀ item ∈ items. item > 0

          def initialize → void
            ensures items′ = []
            @items = new Array⟨Integer⟩()
          end

          def add(item :: Integer) → void
            modifies @items
            requires item > 0
            ensures items′ = items + [item]
            @items << item
          end

          def add_any(item :: Integer) → void
            modifies @items
            ensures items′ = items + [item]
            @items << item
          end

          def first → Integer?
            ensures result ≠ nil ⇒ result > 0
            @items.first
          end

          def last → Integer?
            ensures result ≠ nil ⇒ result > 1
            @items.last
          end

          def take → Integer?
            modifies @items
            ensures result ≠ nil ⇒ result > 0
            @items.pop
          end
        end

        class Errors
          def array(xs :: Array⟨Integer⟩) → void
            requires ∀ x ∈ xs. x > 0
          end

          def body(xs :: Array⟨Integer⟩) → void
            requires ∀ x ∈ xs->elements. x
          end

          def range(xs :: Array⟨Integer⟩) → void
            requires ∀ i ∈ 0...xs. i > 0
          end

          def checked(xs :: Array⟨Integer⟩, n :: Integer) → void
            check! ∀ x ∈ xs->elements. x > 0
            check! ∀ i ∈ 0...n. i ≥ 0
          end

          def outside(xs :: Array⟨Integer⟩) → void
            requires ∀ x ∈ xs->elements. x > 0
            assert x > 0
          end
        end
      PARFE
    )
  end

  # A method of the class keeps its invariants, which hold after a call of it on `self`, also of what `self` owns,
  # which the call changes, and where each round of a block or a loop that calls it begins
  def test_invariants_after_calls_on_self
    assert_errors(
      [
        "27:4: the invariant `∀ item ∈ items. item > 0` does not hold before calling `add`",
        "48:12: the invariant `∀ item ∈ items. item > 0` does not hold before the block, which calls `add`",
        "53:12: the invariant `∀ item ∈ items. item > 0` does not hold at the end of the block",
        "63:10: the invariant `∀ item ∈ items. item > 0` does not hold before the loop, which calls `add`",
        "96:4: the invariant `∀ name ∈ known. known[name] ≥ 0` does not hold before calling `add`"
      ],
      <<~PARFE
        class Positives
          model items :: seq⟨Integer⟩
          let @items :: own Array⟨Integer⟩
          model items = @items

          invariant ∀ item ∈ items. item > 0

          def initialize → void
            @items = new Array⟨Integer⟩()
          end

          def add(item :: Integer) → void
            modifies @items
            requires item > 0
            @items << item
          end

          def add_two → void
            modifies @items
            add(1)
            add(2)
          end

          def broken → void
            modifies @items
            @items << 0
            add(1)
          end

          def add_all(xs :: frozen Array⟨Integer⟩) → void
            modifies @items
            xs.each { |x| add(1) }
          end

          def add_times(n :: Integer) → void
            modifies @items
            var i = 0
            while i < n
              decreases n - i
              add(1)
              i += 1
            end
          end

          def broken_before(xs :: frozen Array⟨Integer⟩) → void
            modifies @items
            @items << 0
            xs.each { |x| add(1) }
          end

          def broken_in_round(xs :: frozen Array⟨Integer⟩) → void
            modifies @items
            xs.each do |x|
              add(1)
              @items << 0
            end
          end

          def broken_before_loop(n :: Integer) → void
            modifies @items
            @items << 0
            var i = 0
            while i < n
              decreases n - i
              add(1)
              i += 1
            end
          end
        end

        class Names
          model known :: map⟨Symbol, Integer⟩
          let @known :: own Hash⟨Symbol, Integer⟩
          model known = @known

          invariant ∀ name ∈ known. known[name] ≥ 0

          def initialize → void
            @known = new Hash⟨Symbol, Integer⟩()
          end

          def add(name :: Symbol) → void
            modifies self
            @known[name] = 1
          end

          def add_two(a :: Symbol, b :: Symbol) → void
            modifies self
            add(a)
            add(b)
          end

          def broken(a :: Symbol) → void
            modifies self
            @known[a] = -1
            add(a)
          end
        end
      PARFE
    )
  end

  def test_quantifiers_of_the_largest_deposit
    assert_errors(
      [
        "44:4: the postcondition `result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)` of `first_entry` does not hold",
        "44:4: the postcondition `result ≠ nil ⇒ result ∈ entries ∧ result.kind = :deposit` of `first_entry` does not hold, when result.kind = :withdrawal",
        "44:4: the postcondition `result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount` of `first_entry` does not hold"
      ],
      <<~PARFE
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer)
        end

        class Account
          model entries :: seq⟨Entry⟩
          let @entries :: own Array⟨Entry⟩
          model entries = @entries

          def initialize → void
            ensures entries′ = []
            @entries = new Array⟨Entry⟩()
          end

          def largest_deposit → Entry?
            ensures result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)
            ensures result ≠ nil ⇒ result ∈ entries ∧ result.kind = :deposit
            ensures result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount
            var best = nil :: Entry?
            var i = 0
            while i < @entries.size
              invariant 0 ≤ i ≤ @entries.size
              invariant best = nil ⇔ ¬(∃ j ∈ 0...i. entries[j].kind = :deposit)
              invariant best ≠ nil ⇒ best ∈ entries ∧ best.kind = :deposit
              invariant best ≠ nil ⇒ ∀ j ∈ 0...i. entries[j].kind = :deposit ⇒ entries[j].amount ≤ best.amount
              decreases @entries.size - i
              let entry = @entries.fetch(i)
              if entry.kind == :deposit
                let current = best
                if current == nil
                  best = entry
                elsif entry.amount > current.amount
                  best = entry
                end
              end
              i += 1
            end
            best
          end

          def first_entry → Entry?
            ensures result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)
            ensures result ≠ nil ⇒ result ∈ entries ∧ result.kind = :deposit
            ensures result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount
            @entries.first
          end
        end
      PARFE
    )
  end

  def test_sums
    assert_errors(
      [
        "47:6: the postcondition `total([a, 2]) = 2` of `wrong_literal` does not hold, when a = 1, total([a, 2]) = 3",
        "52:6: the postcondition `(Σ x ∈ s + [1]. x) = (Σ x ∈ s. x)` of `wrong_part` does not hold",
        "56:6: the postcondition `(Σ x ∈ [a, 2], y ∈ [x]. y) = 2` of `wrong_binders` does not hold, when a = 1",
        "62:6: the postcondition `(Σ x ∈ s. x) = (Σ x ∈ s. x + 0)` of `other_term` does not hold",
        "66:6: the postcondition `(Σ x ∈ s. x) ≥ 0` of `every` does not hold",
        "72:6: the postcondition `(Σ x ∈ s. x) = 5` of `by_size` does not hold"
      ],
      <<~PARFE
        measure total(numbers :: seq⟨Integer⟩) → Integer ≜ Σ number ∈ numbers. number

        measure positives(numbers :: seq⟨Integer⟩) → Integer ≜ Σ number ∈ numbers. if number > 0 then 1 else 0

        class Sums
          # The sum of a sequence that is written with its elements
          def literals(a :: Integer, b :: Integer) → void
            ensures total([]) = 0
            ensures total([a]) = a
            ensures total([a, b]) = a + b
            ensures (Σ x ∈ [a, b, 3]. 2 * x) = 2 * a + 2 * b + 6
            ensures positives([1, 0, 2, -1]) = 2
          end

          # The sum of a sequence that is written with its parts
          def parts(s :: seq⟨Integer⟩, t :: seq⟨Integer⟩, a :: Integer) → void
            ensures total(s + t) = total(s) + total(t)
            ensures total(s + [a]) = total(s) + a
            ensures total([a] + s + t) = total(t) + a + total(s)
            ensures positives(s + [1]) = positives(s) + 1
            ensures positives(s + [0]) = positives(s)
            ensures total(if a > 0 then s + [a] else s) ≥ total(s)
          end

          # Equal sequences have equal sums
          def equal(s :: seq⟨Integer⟩, t :: seq⟨Integer⟩) → void
            ensures s = t ⇒ total(s) = total(t)
            ensures s.size = 0 ⇒ total(s) = 0
            ensures s = t + [1] ⇒ total(s) = total(t) + 1
          end

          # Several binders are the sum of the sums
          def binders(s :: seq⟨Integer⟩, a :: Integer, b :: Integer) → void
            ensures (Σ x ∈ [a, b]. Σ y ∈ [x, 1]. x + y) = 3 * a + 3 * b + 2
            ensures (Σ x ∈ [a, b], y ∈ [x, 1]. x + y) = 3 * a + 3 * b + 2
            ensures (Σ x ∈ [a, b], y ∈ s + [x]. y) = 2 * total(s) + a + b
          end

          # A sum in a quantifier is of the sequence for each index, and the same term is the same sum there
          def quantified(s :: seq⟨Integer⟩, t :: seq⟨Integer⟩) → void
            requires ∀ i ∈ 0...3. total(s + [i]) = total(t) + i
            requires ∀ i ∈ 0...2. (Σ x ∈ s, y ∈ [x, i]. y) = 7 + i
            ensures total(s) = total(t)
            ensures (Σ x ∈ s, y ∈ [x, 1]. y) = 8
          end

          def wrong_literal(a :: Integer) → void
            requires a = 1
            ensures total([a, 2]) = 2
          end

          def wrong_part(s :: seq⟨Integer⟩) → void
            ensures (Σ x ∈ s + [1]. x) = (Σ x ∈ s. x)
          end

          def wrong_binders(a :: Integer) → void
            requires a = 1
            ensures (Σ x ∈ [a, 2], y ∈ [x]. y) = 2
          end

          # Two terms are two sums, and a sum is not known from every element
          def other_term(s :: seq⟨Integer⟩) → void
            ensures (Σ x ∈ s. x) = (Σ x ∈ s. x + 0)
          end

          def every(s :: seq⟨Integer⟩) → void
            requires ∀ x ∈ s. x > 0
            ensures (Σ x ∈ s. x) ≥ 0
          end

          # A sum is not known for a sequence that is not written with its parts
          def by_size(s :: seq⟨Integer⟩) → void
            requires s.size = 1 ∧ s[0] = 5
            ensures (Σ x ∈ s. x) = 5
          end
        end
      PARFE
    )
  end

  def test_sums_that_are_not_read
    assert_errors(
      [
        "5:22: `Σ` is of the elements of a sequence, and `0...n` is a range of integers",
        "9:22: `xs` is `Array⟨Integer⟩`, which is not a sequence: write `xs->elements`",
        "13:22: `n` is `Integer`, which is not a sequence",
        "17:32: `name` is `String`, which is not an integer",
        "21:13: `∀`, `∃`, and `∈` are not supported in `Σ` yet",
        "22:13: `∀`, `∃`, and `∈` are not supported in `Σ` yet",
        "26:12: `Σ x ∈ s. x` is `Integer`, which is not a condition",
        "30:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~PARFE
        measure total(numbers :: seq⟨Integer⟩) → Integer ≜ Σ number ∈ numbers. number

        class Sums
          def range(n :: Integer) → void
            ensures (Σ i ∈ 0...n. i) ≥ 0
          end

          def array(xs :: Array⟨Integer⟩) → void
            ensures (Σ x ∈ xs. x) = total(xs)
          end

          def number(n :: Integer) → void
            ensures (Σ x ∈ n. x) = 0
          end

          def strings(names :: seq⟨String⟩) → void
            ensures (Σ name ∈ names. name) = 0
          end

          def quantifiers(s :: seq⟨Integer⟩) → void
            ensures (Σ x ∈ s. if x ∈ s then 1 else 0) = s.size
            ensures (Σ x ∈ s. if (∀ i ∈ 0...x. i < 3) then 1 else 0) = 0
          end

          def condition(s :: seq⟨Integer⟩) → void
            ensures Σ x ∈ s. x
          end

          def checked(xs :: Array⟨Integer⟩) → void
            check! total(xs->elements) = 0
          end
        end
      PARFE
    )
  end

  def test_sums_of_arrays
    assert_errors(
      [
        "74:4: the postcondition `(Σ c ∈ [a, b]. c.count′) = (Σ c ∈ [a, b]. c.count) + 1` of `same_counter` does not hold",
        "80:4: the postcondition `(Σ x ∈ xs->elements′. x) = (Σ x ∈ xs->elements. x)` of `wrong_push` does not hold"
      ],
      <<~PARFE
        measure total(numbers :: seq⟨Integer⟩) → Integer ≜ Σ number ∈ numbers. number

        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize(count :: Integer) → void
            ensures self.count′ = count
            @count = count
          end

          def bump → void
            modifies @count
            ensures count′ = count + 1
            @count = @count + 1
          end
        end

        class Arrays
          # The contracts of the methods of `Array` say what its elements are after them, with their parts
          def push(xs :: Array⟨Integer⟩, x :: Integer) → void
            modifies xs
            ensures total(xs->elements′) = total(xs->elements) + x
            xs << x
          end

          def pop(xs :: Array⟨Integer⟩) → Integer
            requires xs.size > 0
            modifies xs
            ensures total(xs->elements′) = total(xs->elements) - result
            let x = xs.pop
            x == nil ? 0 : x
          end

          def shift(xs :: Array⟨Integer⟩) → Integer?
            modifies xs
            ensures result ≠ nil ⇒ total(xs->elements′) = total(xs->elements) - result
            xs.shift
          end

          def concat(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → Array⟨Integer⟩
            ensures total(result->elements′) = total(xs->elements) + total(ys->elements)
            xs + ys
          end

          # A loop keeps the sum of the array that it adds to
          def twos(n :: Integer) → Array⟨Integer⟩
            requires n ≥ 0
            ensures total(result->elements′) = 2 * n
            let ys = new Array⟨Integer⟩()
            var i = 0
            while i < n
              invariant 0 ≤ i ≤ n
              invariant total(ys->elements) = 2 * i
              decreases n - i
              ys << 2
              i += 1
            end
            ys
          end

          # The term of a sum is in the state where it is written
          def counters(a :: Counter, b :: Counter) → void
            requires a ≠ b
            modifies a
            ensures (Σ c ∈ [a, b]. c.count′) = (Σ c ∈ [a, b]. c.count) + 1
            a.bump
          end

          def same_counter(a :: Counter, b :: Counter) → void
            requires a = b
            modifies a
            ensures (Σ c ∈ [a, b]. c.count′) = (Σ c ∈ [a, b]. c.count) + 1
            a.bump
          end

          def wrong_push(xs :: Array⟨Integer⟩) → void
            modifies xs
            ensures (Σ x ∈ xs->elements′. x) = (Σ x ∈ xs->elements. x)
            xs << 1
          end
        end
      PARFE
    )
  end

  def test_sums_of_the_entries_of_an_account
    assert_errors(
      [
        "49:4: the invariant `signed_sum(entries) ≥ 0` does not hold when `refund` returns, when signed_sum(entries) = -5",
        "49:4: the invariant `@balance = signed_sum(entries)` does not hold when `refund` returns, when @balance = 5, signed_sum(entries) = -5",
        "56:4: the invariant `@balance = signed_sum(entries)` does not hold when `forget` returns, when @balance = 0, signed_sum(entries) = 5",
        "74:12: the precondition `0 < amount ≤ signed_sum(entries)` of `withdraw` does not hold, when amount = 130, signed_sum(entries) = 100"
      ],
      <<~PARFE
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer)
        end

        measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount

        measure signed_sum(entries :: seq⟨Entry⟩) → Integer ≜ Σ entry ∈ entries. signed(entry)

        class Account
          model entries :: seq⟨Entry⟩
          invariant signed_sum(entries) ≥ 0

          var @balance :: Integer
          let @entries :: own Array⟨Entry⟩
          model entries = @entries
          invariant @balance = signed_sum(entries)

          def initialize → void
            ensures entries′ = []
            @entries = new Array⟨Entry⟩()
            @balance = 0
          end

          def balance → Integer
            ensures result = signed_sum(entries)
            @balance
          end

          def deposit(amount :: Integer) → void
            requires amount > 0
            modifies @balance, @entries
            ensures signed_sum(entries′) = signed_sum(entries) + amount
            @entries << new Entry(kind: :deposit, amount: amount)
            @balance = @balance + amount
          end

          def withdraw(amount :: Integer) → void
            requires 0 < amount ≤ signed_sum(entries)
            modifies @balance, @entries
            ensures signed_sum(entries′) = signed_sum(entries) - amount
            @entries << new Entry(kind: :withdrawal, amount: amount)
            @balance = @balance - amount
          end

          # The entry is one that takes the amount out
          def refund(amount :: Integer) → void
            requires amount = 5 ∧ entries = []
            modifies @balance, @entries
            @entries << new Entry(kind: :withdrawal, amount: amount)
            @balance = @balance + amount
          end

          # The balance is not what the entries add up to
          def forget(amount :: Integer) → void
            requires amount = 5 ∧ entries = []
            modifies @balance, @entries
            @entries << new Entry(kind: :deposit, amount: amount)
          end
        end

        class Teller
          def pay(account :: Account) → Integer
            requires account->entries = []
            modifies account
            ensures result = 70
            account.deposit(100)
            account.withdraw(30)
            account.balance
          end

          def overdraw(account :: Account) → void
            requires account->entries = []
            modifies account
            account.deposit(100)
            account.withdraw(130)
          end
        end
      PARFE
    )
  end

  def test_modifies_of_a_model_of_a_sequence
    assert_errors(
      [
        "42:9: `add` changes what `cart` owns, which is not in the `modifies` of `without`",
        "56:12: `add` changes what `@shared` owns, which is not in the `modifies` of `held_without`",
        "66:9: `add` changes its receiver, and cannot be called on `view Cart`, which is only read",
        "70:9: `add` changes what `cart` owns, which is not in the `modifies` of `unchanged`"
      ],
      <<~PARFE
        class Cart
          model items :: seq⟨Integer⟩
          let @items :: own Array⟨Integer⟩
          model items = @items

          def initialize → void
            ensures items′ = []
            @items = new Array⟨Integer⟩()
          end

          def add(item :: Integer) → void
            modifies items
            ensures items′ = items + [item]
            @items << item
          end

          def add_two(item :: Integer) → void
            modifies items
            ensures items′ = items + [item, item]
            add(item)
            add(item)
          end
        end

        class Shopper
          let @cart :: own Cart
          let @shared :: Cart

          def initialize(shared :: Cart) → void
            @cart = new Cart()
            @shared = shared
          end

          # The array of the model is what the cart owns, which changes with the cart
          def buy(cart :: Cart) → void
            modifies cart
            ensures cart->items′ = cart->items + [1]
            cart.add(1)
          end

          def without(cart :: Cart) → void
            cart.add(1)
          end

          def own → void
            modifies @cart
            @cart.add(1)
          end

          def held → void
            modifies @shared
            @shared.add(1)
          end

          def held_without → void
            @shared.add(1)
          end

          def created → Cart
            let cart = new Cart()
            cart.add(1)
            cart
          end

          def read(cart :: view Cart) → void
            cart.add(1)
          end

          def unchanged(cart :: Cart) → void
            cart.add(1)
          end
        end
      PARFE
    )
  end

  def test_methods_with_formulas
    assert_errors(
      [
        "54:4: `zero` does not return `0`, when result = 1",
        "58:4: `never?` does not return `false`, when result = true",
        "191:12: the precondition `amount > 0 ∧ covers?(amount)` of `withdraw` does not hold, when amount = 130, covers?(amount) = false",
        "197:4: the postcondition `result = 71` of `misread` does not hold, when result = 70",
        "204:4: the postcondition `account.balance′ = 81` of `refill` does not hold, when account.balance′ = 80"
      ],
      <<~PARFE
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer)
        end

        measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount

        measure signed_sum(entries :: seq⟨Entry⟩) → Integer ≜ Σ entry ∈ entries. signed(entry)

        class Account
          model entries :: seq⟨Entry⟩
          invariant balance ≥ 0

          var @balance :: Integer
          let @entries :: own Array⟨Entry⟩
          model entries = @entries
          invariant @balance = signed_sum(entries)

          def initialize → void
            ensures entries′ = []
            @entries = new Array⟨Entry⟩()
            @balance = 0
          end

          def balance → Integer ≜ signed_sum(entries)
            @balance
          end

          def empty? → bool ≜ entries.size = 0
            @entries.empty?
          end

          def covers?(amount :: Integer) → bool ≜ amount ≤ balance
            amount <= @balance
          end

          def richer?(other :: Account) → bool ≜ self.balance > other.balance
            balance > other.balance
          end

          def first → Entry? ≜ if entries.size > 0 then entries[0] else nil
            @entries.first
          end

          private def double → Integer ≜ 2 * balance
            @balance + @balance
          end

          def twice → Integer
            ensures result = double
            double
          end

          # The body returns another value
          def zero → Integer ≜ 0
            1
          end

          def never? → bool ≜ false
            true
          end

          def deposit(amount :: Integer) → void
            requires amount > 0
            modifies @balance, @entries
            ensures balance′ = balance + amount
            ensures ¬empty?′
            @entries << new Entry(kind: :deposit, amount: amount)
            @balance = @balance + amount
          end

          def withdraw(amount :: Integer) → void
            requires amount > 0 ∧ covers?(amount)
            modifies @balance, @entries
            ensures balance′ = balance - amount
            @entries << new Entry(kind: :withdrawal, amount: amount)
            @balance = @balance - amount
          end
        end

        class Savings < Account
          def rich? → bool ≜ balance > 1000
            balance > 1000
          end
        end

        class Box⟨T⟩
          var @value :: T?
          model value :: T?
          model value = @value

          def initialize → void
            ensures value′ = nil
            @value = nil
          end

          def get → T? ≜ value
            @value
          end

          def full? → bool ≜ get ≠ nil
            !@value.nil?
          end

          def put(value :: T) → void
            modifies @value
            ensures get′ = value
            @value = value
          end
        end

        class Teller
          def pay(account :: Account) → Integer
            requires account.empty?
            modifies account
            ensures result = 70 ∧ account.balance′ = 70 ∧ ¬account.empty?′
            account.deposit(100)
            account.withdraw(30)
            assert account.covers?(70) ∧ ¬account.covers?(71)
            check! account.balance = 70
            account.balance
          end

          # What a method with a formula returns is its formula where it is called
          def careful(account :: Account, amount :: Integer) → bool
            requires amount > 0
            modifies account
            ensures result ⇒ account.balance′ = account.balance - amount
            ensures ¬result ⇒ account.balance′ = account.balance
            if account.covers?(amount)
              account.withdraw(amount)
              true
            else
              false
            end
          end

          def read(account :: Account) → Integer
            ensures result = account.balance
            let balance = account.balance
            let twice = account.twice
            assert twice = 2 * balance
            balance
          end

          def compare(left :: Account, right :: Account) → bool
            requires left.balance = 5 ∧ right.balance = 3
            ensures result
            left.richer?(right)
          end

          def first(account :: Account) → Entry?
            requires ¬account.empty?
            ensures result ≠ nil ∧ result = account.first
            account.first
          end

          def save(savings :: Savings) → bool
            requires savings.balance = 0
            modifies savings
            ensures ¬result ∧ savings.balance′ = 1000
            savings.deposit(1000)
            savings.rich?
          end

          def fill(times :: Integer) → Account
            requires times ≥ 0
            ensures result.balance′ = 10 * times
            let account = new Account()
            var i = 0
            while i < times
              invariant 0 ≤ i ≤ times
              invariant account.balance = 10 * i
              decreases times - i
              account.deposit(10)
              i = i + 1
            end
            account
          end

          def box(box :: Box⟨Integer⟩) → Integer
            requires ¬box.full?
            modifies box
            ensures result = 3 ∧ box.full?′
            box.put(3)
            let value = box.get
            value || 0
          end

          def overdraw(account :: Account) → void
            requires account.balance = 100
            modifies account
            account.withdraw(130)
          end

          def misread(account :: Account) → Integer
            requires account.balance = 70
            ensures result = 71
            account.balance
          end

          def refill(account :: Account) → void
            requires account.balance = 70
            modifies account
            ensures account.balance′ = 81
            account.deposit(10)
          end
        end
      PARFE
    )
  end

  def test_methods_with_formulas_that_are_not_read
    assert_errors(
      [
        "13:27: `count = 0` is not supported in contracts yet",
        "17:25: `count` is `Integer`, which is not a condition: compare it, as `count ≠ nil`",
        "21:27: `nothing` returns nothing, and a method with a formula returns what it is",
        "29:40: `limit` is `overridable`, and a method with a formula is one that no class overrides",
        "38:6: `Account#depth` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "39:4: `depth` does not return `depth(n)`",
        "42:6: `Account#left` calls itself through `Account#right`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "43:4: `left` does not return `right`, when result = 1, right = 3",
        "46:6: `Account#right` calls itself through `Account#left`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "47:4: `right` does not return `left`, when result = 1, left = 3",
        "51:27: `result` is only in `ensures`",
        "55:28: `′` is only in `ensures`",
        "77:36: `area` is `abstract`, and a method with a formula is one that no class overrides",
        "81:36: `area` is `override`, and a method with a formula is one that no class overrides",
        "88:21: `secret` is private",
        "89:13: `with_default` takes what a formula does not give yet: a default value, a keyword, a rest, a block, or a type parameter",
        "90:13: `generic` takes what a formula does not give yet: a default value, a keyword, a rest, a block, or a type parameter",
        "91:13: `plus` takes 1 argument",
        "92:26: `nil` is `nil`, and `n` of `plus` is `Integer`",
        "93:21: `zero` of `Account` is not a reader, a field of `data`, or a method with a formula"
      ],
      <<~PARFE
        class Account
          model count :: Integer

          var @count :: Integer
          model count = @count

          def initialize → void
            ensures count′ = 0
            @count = 0
          end

          # A formula of another type
          def size → Integer ≜ count = 0
            @count
          end

          def none? → bool ≜ count
            @count == 0
          end

          def nothing → void ≜ 0
          end

          # Only a method that changes nothing and that no class overrides has a formula
          def total → Integer ≜ count
            @count
          end

          overridable def limit → Integer ≜ 100
            100
          end

          def self.zero → Integer ≜ 0
            0
          end

          # A formula calls its method with `decreases`
          def depth(n :: Integer) → Integer ≜ depth(n)
            n
          end

          def left → Integer ≜ right
            1
          end

          def right → Integer ≜ left
            1
          end

          # A formula reads the state where the method is called
          def same → Integer ≜ result
            1
          end

          def later → Integer ≜ count′
            @count
          end

          private def secret → Integer ≜ 7
            7
          end

          def with_default(amount = 1 :: Integer) → Integer ≜ amount
            amount
          end

          def generic⟨T⟩(value :: T) → Integer ≜ 1
            1
          end

          def plus(n :: Integer) → Integer ≜ count + n
            @count + n
          end
        end

        class Shape
          abstract def area → Integer ≜ 0
        end

        class Square < Shape
          override def area → Integer ≜ 4
            4
          end
        end

        class Teller
          def read(account :: Account) → Integer
            requires account.secret = 7
            requires account.with_default = 1
            requires account.generic(1) = 1
            requires account.plus(1, 2) = 1
            requires account.plus(nil) = 1
            requires account.zero = 0
            requires account.total = 0
            0
          end
        end
      PARFE
    )
  end

  # A method with a formula that calls itself is a function of the queries, as a measure is, of the class that has it
  def test_methods_with_formulas_that_call_themselves
    assert_errors(
      [
        "38:67: `decreases n` of `past` does not decrease at the call `past(n - 1)`, when n = -1",
        "40:4: `past` does not return `if n = 0 then 0 else past(n - 1) + n`, when result = 0, n = -14097, past(n - 1) = -4591",
        "43:32: `self` is not an object of a class here",
        "56:4: the postcondition `result = 7` of `misread` does not hold, when result = 6",
        "77:6: the proof of `flat` does not show `t.depth = 0`, when t.depth = -708",
        "80:18: `nothing` is not a method of `Num` with a formula"
      ],
      <<~PARFE
        type tree = Leaf | Pair

        data Leaf(n :: Integer)
          def depth → Integer ≜ 0
            0
          end
        end

        data Pair(left :: tree, right :: tree)
          def depth → Integer ≜ (if left.depth > right.depth then left.depth else right.depth) + 1
            decreases self
            let l = left.depth
            let r = right.depth
            (l > r ? l : r) + 1
          end
        end

        module Num
          def self.sum(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum(n - 1) + n
            decreases n
            var total = 0
            var i = 0
            while i < n
              invariant 0 ≤ i ∧ total = sum(i) ∧ (n < 0 ⇒ i = 0) ∧ (n ≥ 0 ⇒ i ≤ n)
              decreases n - i
              i += 1
              total += i
            end
            assert n ≤ 0 ∨ i = n
            total
          end

          def self.twice(n :: Integer) → Integer ≜ self.sum(n) + Num.sum(n)
            ensures result = 2 * sum(n)
            2 * Num.sum(n)
          end

          def self.past(n :: Integer) → Integer ≜ if n = 0 then 0 else past(n - 1) + n
            decreases n
            n <= 0 ? 0 : past(n - 1) + n
          end

          def self.this → Integer ≜ self
            0
          end
        end

        class Reader
          def read → Integer
            ensures result = 6
            Num.sum(3)
          end

          def misread → Integer
            ensures result = 7
            Num.sum(3)
          end
        end

        lemma two: Pair(Leaf(1), Pair(Leaf(2), Leaf(3))).depth = 2
        end

        lemma nonnegative: ∀ t :: tree. t.depth ≥ 0
          decreases t
          case t
          when Leaf(n)
            show t.depth = 0
          when Pair(l, r)
            assert l.depth ≥ 0 by nonnegative(l)
            show t.depth ≥ 0
          end
        end

        lemma six: Num.sum(3) = 6 ∧ Num.twice(3) = 12
        end

        lemma flat: ∀ t :: tree. t.depth = 0
        end

        lemma absent: Num.nothing(1) = 1
        end
      PARFE
    )
  end

  # A method with a formula and a measure do not call each other
  def test_methods_and_measures_that_call_each_other
    assert_errors(
      [
        "8:24: the formula of `Box#f` calls a measure that calls `Box#f`, and a method and a measure do not call each other",
        "9:4: `f` does not return `m(1, self)`, when result = 0, m(1, self) = 8366",
        "15:2: cannot prove `false`"
      ],
      <<~PARFE
        measure m(n :: Integer, b :: Box) → Integer ≜ if n > 0 then m(n - 1, b) else b.f + 1
          decreases n

        class Box
          def initialize → void
          end

          def f → Integer ≜ m(1, self)
            0
          end
        end

        lemma bad: ∀ b :: Box. m(0, b) = 0
          let x = m(1, b)
          show false
        end
      PARFE
    )
  end

  # A value of a `data` that a formula, a measure, or a least function gives has the invariants of the `data`
  def test_invariants_of_values_written_in_formulas
    assert_errors(
      [
        "5:79: the invariant `low ≤ high` of `Span` does not hold of `Span(1, 0)` in the term of `reversed`, when n = -8855",
        "11:44: the invariant `low ≤ high` of `Span` does not hold of `Span(n, n - 1)` in the term of `wrong`, when n = 0",
        "38:29: the invariant `outer = nil ⇔ last = nil` of `Path` does not hold of `Path(outer, nil)` in the term of `cut`"
      ],
      <<~PARFE
        data Span(low :: Integer, high :: Integer)
          invariant low ≤ high
        end

        measure reversed(n :: Integer) → Span ≜ if n > 0 then reversed(n - 1) else Span(1, 0)
          decreases n

        measure from(n :: Integer, m :: Integer) → Span ≜ if n ≤ m then Span(n, m) else Span(m, n)

        module Spans
          def self.wrong(n :: Integer) → Span ≜ Span(n, n - 1)
            raise "no span"
          end

          def self.right(n :: Integer, m :: Integer) → Span ≜ if n ≤ m then Span(n, m) else Span(m, n)
            n <= m ? new Span(low: n, high: m) : new Span(low: m, high: n)
          end
        end

        lemma ordered: ∀ s :: Span. s.low ≤ s.high
        end

        lemma impossible: 1 = 2
          assert reversed(0).low ≤ reversed(0).high by ordered(reversed(0))
          show false
        end

        data Path(outer :: Path?, last :: Symbol?)
          invariant outer = nil ⇔ last = nil
        end

        # A rule derives nothing where the call in its value has no value
        least function moved(p :: Path) → Path?
          | moved(Path(nil, nil)) = Path(Path(nil, nil), :root)
          | outer ≠ nil ∧ last ≠ nil ⟹ moved(Path(outer, last)) = Path(moved(outer), last)

        least function cut(p :: Path) → Path?
          | cut(Path(outer, last)) = Path(outer, nil)
      PARFE
    )
  end

  # A value of a `data` or a `model data` without fields is a constant of the queries
  def test_values_without_fields_in_formulas
    assert_errors(
      [
        "13:6: the proof of `wrong` does not show `kind(1) = vtop()`"
      ],
      <<~PARFE
        model data vtop()

        model data vty(n :: Integer)

        data Top()
        end

        measure kind(n :: Integer) → vtop | vty ≜ if n > 0 then vty(n) else vtop()

        lemma tops: kind(0) = vtop() ∧ kind(1) ≠ vtop() ∧ Top() = Top()
        end

        lemma wrong: kind(1) = vtop()
        end
      PARFE
    )
  end

  # A frozen array and a frozen set are the values of their elements: in the fields of a `data`, and where `=` compares
  # them
  def test_frozen_arrays_and_sets_as_values
    assert_errors(
      [
        "38:4: `wrong` does not return `Classes(p.names->elements ∪ q.names->elements)`",
        "44:4: the postcondition `result = false` of `given` does not hold, when result = true",
        "52:4: the precondition `xs ≠ ys` of `apart` does not hold",
        "65:6: the proof of `order` does not show `Row([:a, :b], nil) = Row([:b, :a], nil)`",
        "68:17: `{:a}` is `set⟨:a⟩`, and the field `items` of `Row` is `frozen Array⟨Symbol⟩`"
      ],
      <<~PARFE
        data Classes(names :: frozen Set⟨Symbol⟩)
        end

        data Row(items :: frozen Array⟨Symbol⟩, rest = nil :: frozen Array⟨Symbol⟩?)
        end

        data Rows(all :: frozen Array⟨Row⟩)
        end

        module T
          def self.join(p :: Classes, q :: Classes) → Classes ≜ Classes(p.names->elements ∪ q.names->elements)
            new Classes(names: p.names | q.names)
          end

          def self.push(p :: Row, x :: Symbol) → Row ≜ Row(p.items->elements + [x], p.items->elements)
            new Row(items: p.items + [x], rest: p.items)
          end

          def self.last(p :: Row, x :: Symbol) → Row ≜ Row(p.items->elements + [x], nil)
            p.with(items: p.items + [x], rest: nil)
          end

          def self.names(p :: Classes) → frozen Set⟨Symbol⟩ ≜ p.names->elements
            p.names
          end

          def self.same(p :: Classes) → Classes ≜ Classes(names(p))
            p
          end

          def self.rows(p :: Rows, x :: Symbol) → Rows ≜ Rows([push(row, x) | row ∈ p.all->elements])
            new Rows(all: p.all.map { |row| self.push(row, x) })
          end

          # The errors

          def self.wrong(p :: Classes, q :: Classes) → Classes ≜ Classes(p.names->elements ∪ q.names->elements)
            new Classes(names: p.names)
          end

          # The array of a field can be the one that `new` is given
          def self.given(xs :: frozen Array⟨Symbol⟩) → bool
            ensures result = false
            new Row(items: xs).items.equal?(xs)
          end

          def self.apart(xs :: frozen Array⟨Symbol⟩, ys :: frozen Array⟨Symbol⟩) → void
            requires xs ≠ ys
          end

          def self.use(xs :: frozen Array⟨Symbol⟩) → void
            apart(xs, new Row(items: xs).items)
          end
        end

        lemma commutes: ∀ p, q :: Classes. T.join(p, q) = T.join(q, p)
        end

        lemma written: Classes({:a, :b}) = Classes({:b, :a}) ∧ Classes({:a}) ≠ Classes({:b}) ∧ Classes(∅) ≠ Classes({:b})
        end

        lemma whole: ∀ p :: Classes. Classes(p.names) = p ∧ Classes(p.names->elements) = p
        end

        lemma order: Row([:a, :b], nil) = Row([:b, :a], nil)
        end

        lemma typed: Row({:a}, nil) = Row([:a], nil)
        end
      PARFE
    )
  end

  # An object of a class that inherits `Array` has more than its elements
  def test_arrays_of_inheriting_classes_as_values
    program = <<~PARFE
      data Row(items :: frozen Array⟨Symbol⟩)
      end

      module T
        def self.copy(r :: Row) → Row ≜ Row(r.items->elements)
          new Row(items: r.items + ([] :: frozen Array⟨Symbol⟩))
        end

        def self.same?(r :: Row, s :: Row) → bool ≜ r = s
        end
      end
    PARFE
    assert_errors [], program
    named = <<~PARFE
      class Named < Array⟨Symbol⟩
        let @name :: Symbol

        def initialize(name :: Symbol) → void
          super()
          @name = name
        end
      end
    PARFE
    assert_errors(
      [
        "5:42: `r.items->elements` is `seq⟨Symbol⟩`, and the field `items` of `Row` is `frozen Array⟨Symbol⟩`",
        "6:4: `copy` does not return `Row(r.items->elements)`",
        "9:50: `same?` does not return `r = s`, when result = true"
      ],
      "#{program}\n#{named}"
    )
  end

  # A definition gives the values with arrays and sets, whose elements the formula writes
  # What a recursive measure says of an array is said of the field that `new` is given the array for
  def test_frozen_arrays_as_arguments_of_recursive_measures
    assert_errors(
      ["25:4: the postcondition `positive(result.items, xs.size)` of `wrong` does not hold, when xs.size = 1, positive(result.items, xs.size) = false"],
      <<~PARFE
        data Row(items :: frozen Array⟨Integer⟩)
        end

        measure positive(xs :: frozen Array⟨Integer⟩, n :: Integer) → bool ≜
            if n ≤ 0 then true else positive(xs, n - 1) ∧ n ≤ xs.size ∧ xs->elements[n - 1] > 0
          decreases n

        module T
          def self.row(xs :: frozen Array⟨Integer⟩) → Row
            requires positive(xs, xs.size)
            ensures positive(result.items, xs.size)
            new Row(items: xs)
          end

          def self.items(row :: Row) → frozen Array⟨Integer⟩
            requires positive(row.items, row.items.size)
            ensures positive(result, result.size)
            row.items
          end

          # The errors

          def self.wrong(xs :: frozen Array⟨Integer⟩) → Row
            ensures positive(result.items, xs.size)
            new Row(items: xs)
          end
        end
      PARFE
    )
  end

  def test_arrays_and_sets_written_by_formulas
    assert_errors(
      [
        "52:40: `first` does not return `t.items->elements[0]`, when result = nil",
        "55:55: `lines?` does not return `a = b`, when result = true",
        "58:50: `item?` does not return `p ∈ t.items->elements`, when result = true",
        "61:55: `[:a]` is `seq⟨:a⟩`, and the field `names` of `Classes` is `frozen Set⟨Symbol⟩`",
        "71:6: the proof of `absorbs` does not show `T.join(p, q) = p`"
      ],
      <<~PARFE
        type row = Classes | Top

        data Classes(names :: frozen Set⟨Symbol⟩)
        end

        data Top()
        end

        data Row(items :: frozen Array⟨row⟩, rest = nil :: Row?)
        end

        data Lines(all :: frozen Array⟨frozen String⟩)
        end

        module T
          def self.join(p :: row, q :: row) → row ≜ if p is Top ∨ q is Top then Top() else Classes(p.names->elements ∪ q.names->elements)
          end

          def self.common(p :: Classes, q :: Classes) → Classes ≜ Classes(p.names->elements ∩ q.names->elements ∪ {:Object} - {:None})
          end

          def self.none → Classes ≜ Classes(∅)
          end

          def self.none?(p :: Classes) → bool ≜ p.names->elements = ∅
          end

          def self.within?(p :: Classes, x :: Symbol) → bool ≜ x ∈ p.names->elements ∧ p.names->elements ⊆ {:a, x}
          end

          def self.names(p :: Classes) → frozen Set⟨Symbol⟩ ≜ p.names->elements ∪ {:a}
          end

          def self.given(names :: frozen Set⟨Symbol⟩) → Classes ≜ Classes(names)
          end

          def self.one(x :: Symbol) → Classes ≜ given({x})
          end

          def self.joined(t :: Row, p :: row) → Row ≜ Row([join(x, p) | x ∈ t.items->elements] + [p], t.rest)
          end

          def self.rows(t :: Row) → fresh Array⟨row⟩ ≜ if t.rest = nil then t.items->elements + [Top()] else rows(t.rest) + t.items->elements
            decreases t
          end

          def self.same?(t :: Row, u :: Row) → bool ≜ t = u
          end

          # The errors

          def self.first(t :: Row) → row? ≜ t.items->elements[0]
          end

          def self.lines?(a :: Lines, b :: Lines) → bool ≜ a = b
          end

          def self.item?(t :: Row, p :: row) → bool ≜ p ∈ t.items->elements
          end

          def self.wrong(p :: Classes) → Classes ≜ Classes([:a])
          end
        end

        lemma commutes: ∀ p, q :: row. T.join(p, q) = T.join(q, p)
        end

        lemma associates: ∀ p, q, r :: row. T.join(p, T.join(q, r)) = T.join(T.join(p, q), r)
        end

        lemma absorbs: ∀ p, q :: row. T.join(p, q) = p
        end
      PARFE
    )
  end

  # A method with a formula and no body is written by the formula, whose code is checked as the body is
  def test_methods_written_by_their_formulas
    assert_errors(
      [
        "52:11: `Trees.endless` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "55:67: `decreases n` of `past` does not decrease at the call `past(n - 1)`, when n = -1",
        "59:47: the invariant `low ≤ high` of `Span` does not hold of `Span(n, n - 1)` in the term of `reversed`, when n = 0",
        "62:45: `total` is a measure, which the Ruby does not have: write the body of `weight` in the implementation",
        "65:49: the precondition `n > 0` of `positive` does not hold, when n = 0",
        "72:56: `same?` does not return `a = b`, when result = true",
        "75:49: `nothing` is not a measure",
        "78:43: `left` of `tree` is not a reader, a field of `data`, or a method with a formula",
        "81:47: `n = 1` is not supported in contracts yet",
        "89:4: the postcondition `Trees.sum(3) = 7` of `use` does not hold, when Trees.sum(3) = 6",
        "102:30: `count` is a model, which the Ruby does not have: write the body of `doubled` in the implementation",
        "107:30: `count` is a model, which the Ruby does not have: write the body of `tripled` in the implementation",
        "122:6: the proof of `mirror_same` does not show `Trees.mirror(t) = t`"
      ],
      <<~PARFE
        type tree = Leaf | Pair

        data Leaf(n :: Integer)
        end

        data Pair(left :: tree, right :: tree)
        end

        data Span(low :: Integer, high :: Integer)
          invariant low ≤ high
        end

        data Box⟨T⟩(value :: T)
        end

        measure total(t :: tree) → Integer ≜ if t is Leaf then t.n else total(t.left) + total(t.right)
          decreases t

        module Trees
          def self.depth(t :: tree) → Integer ≜
              if t is Leaf then 1 else let l = depth(t.left) in let r = Trees.depth(t.right) in if l > r then l + 1 else r + 1
            decreases t
          end

          def self.mirror(t :: tree) → tree ≜ if t is Leaf then t else Pair(mirror(t.right), mirror(t.left))
            decreases t
          end

          # Two definitions that call each other
          def self.even?(n :: Integer) → bool ≜ if n ≤ 0 then n = 0 else odd?(n - 1)
            decreases n
          end

          def self.odd?(n :: Integer) → bool ≜ if n ≤ 0 then false else even?(n - 1)
            decreases n
          end

          # Another body than the formula, which is proved
          def self.sum(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum(n - 1) + n
            decreases n
            n <= 0 ? 0 : n + sum(n - 1)
          end

          def self.span(n :: Integer) → Span ≜ Span(n, n + 1)
          end

          def self.box(n :: Integer) → Box⟨Integer⟩ ≜ Box⟨Integer⟩(n)
          end

          # The errors

          def self.endless(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else endless(n - 1) + n
          end

          def self.past(n :: Integer) → Integer ≜ if n = 0 then 0 else past(n - 1) + n
            decreases n
          end

          def self.reversed(n :: Integer) → Span ≜ Span(n, n - 1)
          end

          def self.weight(t :: tree) → Integer ≜ total(t)
          end

          def self.needing(n :: Integer) → Integer ≜ positive(n)
          end

          def self.positive(n :: Integer) → Integer ≜ n
            requires n > 0
          end

          def self.same?(a :: String, b :: String) → bool ≜ a = b
          end

          def self.unknown(n :: Integer) → Integer ≜ nothing(n)
          end

          def self.named(t :: tree) → bool ≜ t.left = t
          end

          def self.wrong(n :: Integer) → Integer ≜ n = 1
          end

          def self.use(t :: tree) → tree
            ensures sum(3) = 6 ∧ Trees.even?(4) ∧ ¬even?(3)
            ensures Trees.sum(3) = 7
            ensures result = t
            assert Trees.mirror(Trees.mirror(t)) = t by mirror_twice(t)
            mirror(mirror(t))
          end
        end

        class Counter
          model count :: Integer
          let @count :: Integer
          model count = @count

          def initialize(count :: Integer) → void
            @count = count
          end

          def doubled → Integer ≜ count * 2
          end
        end

        class Child < Counter
          def tripled → Integer ≜ count * 3
          end
        end

        lemma mirror_twice: ∀ t :: tree. Trees.mirror(Trees.mirror(t)) = t
          decreases t
          if t is Leaf
            show Trees.mirror(Trees.mirror(t)) = t
          else
            assert Trees.mirror(Trees.mirror(t.left)) = t.left by mirror_twice(t.left)
            assert Trees.mirror(Trees.mirror(t.right)) = t.right by mirror_twice(t.right)
            show Trees.mirror(Trees.mirror(t)) = t
          end
        end

        lemma mirror_same: ∀ t :: tree. Trees.mirror(t) = t
        end
      PARFE
    )
  end

  # `x is C` narrows `x` to the other classes where it is false
  def test_classes_left_out_by_a_condition
    assert_errors(
      [
        "17:71: `radius` of `Circle | Dot` is not a reader, a field of `data`, or a method with a formula"
      ],
      <<~PARFE
        type shape = Square | Circle | Dot

        data Square(side :: Integer)
        end

        data Circle(radius :: Integer)
        end

        data Dot()
        end

        measure size(s :: shape) → Integer ≜
            if s is Square then s.side else if s is Dot then 0 else s.radius

        measure round(s :: shape) → Integer ≜ if ¬(s is Square) ∧ ¬(s is Dot) then s.radius else 0

        measure early(s :: shape) → Integer ≜ if s is Square then 0 else s.radius

        module Shapes
          self :: Square | Circle

          def extent → Integer ≜ if self is Square then self.side else self.radius
          end
        end

        module Finder
          # Where the method returns `s`, which is a `Square`, the `else` reads it as one
          def self.found(s :: Square, given :: bool) → Square | nil
            ensures if result is Square then size(s) = result.side else early(s) = 0 ∧ s.side = s.side
            given ? s : nil
          end
        end
      PARFE
    )
  end

  def test_measures_that_call_each_other
    assert_errors(
      [
        "1:8: `even` calls itself through `odd`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "3:8: `odd` calls itself through `even`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ],
      <<~PARFE
        measure even(n :: Integer) → Integer ≜ odd(n)

        measure odd(n :: Integer) → Integer ≜ even(n)
      PARFE
    )
  end

  # A measure that calls itself is a function of the queries, which they unfold at their calls
  def test_recursive_measures
    assert_errors(
      [
        "44:6: the loop invariant `0 ≤ i ≤ n ∧ total = sum_to(i)` does not hold at the end of the loop, when i = 2334, n = 9212, total = 9512, sum_to(i) = 9511",
        "55:4: the postcondition `result = sum_to(n)` of `wrong` does not hold, when result = 0, n = 1, sum_to(n) = 1",
        "64:4: cannot prove `joined([\"a\", \"b\"]) = \"b\\na\\n\"`, when joined([\"a\", \"b\"]) = \"a\\nb\\n\""
      ],
      <<~PARFE
        type nat = { n :: Integer where n ≥ 0 }

        measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
          decreases n

        measure even(n :: Integer) → bool ≜ if n ≤ 0 then n = 0 else odd(n - 1)
          decreases n

        measure odd(n :: Integer) → bool ≜ if n ≤ 0 then false else even(n - 1)
          decreases n

        measure joined(lines :: seq⟨text⟩) → text ≜
          if lines = [] then "" else joined(lines.first(lines.size - 1)) + lines[lines.size - 1] + "\\n"
          decreases lines.size

        measure steps(a :: Integer, b :: Integer) → Integer ≜
          if a ≤ 0 then b else (if b ≤ 0 then steps(a - 1, 3) else steps(a, b - 1) + 1)
          decreases a, b

        measure exclaimed(t :: text, n :: Integer) → text ≜ if n ≤ 0 then t else exclaimed(t + "!", n - 1)
          decreases n

        class Sums
          def sum(n :: Integer) → Integer
            requires n ≥ 0
            ensures result = sum_to(n)
            var total = 0
            var i = 0
            while i < n
              invariant 0 ≤ i ≤ n ∧ total = sum_to(i)
              decreases n - i
              i = i + 1
              total = total + i
            end
            total
          end

          def skip(n :: Integer) → Integer
            requires n ≥ 0
            ensures result = sum_to(n)
            var total = 0
            var i = 0
            while i < n
              invariant 0 ≤ i ≤ n ∧ total = sum_to(i)
              decreases n - i
              i = i + 1
              total = total + i + 1
            end
            total
          end

          def wrong(n :: Integer) → Integer
            requires n ≥ 0
            ensures result = sum_to(n)
            0
          end

          def literals → void
            assert sum_to(3) = 6
            assert even(4) ∧ odd(3) ∧ ¬even(3)
            assert joined(["a", "b"]) = "a\\nb\\n"
            assert steps(1, 2) = 5
            assert exclaimed("a", 2) = "a!!"
            assert joined(["a", "b"]) = "b\\na\\n"
          end

          def parity(n :: Integer) → void
            requires n ≥ 0 ∧ even(n)
            assert odd(n + 1)
          end
        end
      PARFE
    )
  end

  # What a measure of sequences is of the sequences written with parts, by its term of the parts
  def test_recursive_measures_of_sequences
    assert_errors(
      ["16:4: cannot prove `total(entries + [entry]) = total(entries)`, when total(entries + [entry]) = 9132, total(entries) = 0"],
      <<~PARFE
        data Entry(amount :: Integer, memo :: String)
        end

        measure total(entries :: seq⟨Entry⟩) → Integer ≜
          if entries = [] then 0 else total(entries.first(entries.size - 1)) + entries[entries.size - 1].amount
          decreases entries.size

        measure positive(s :: seq⟨Integer⟩) → bool ≜ s = [] ∨ (s[0] > 0 ∧ positive(s.last(s.size - 1)))
          decreases s.size

        class Checks
          def sums(entries :: seq⟨Entry⟩, entry :: Entry, s :: seq⟨Integer⟩) → void
            assert total(entries + [entry]) = total(entries) + entry.amount
            assert total([]) = 0
            assert positive(s) ∧ s.size > 0 ⇒ s[0] > 0
            assert total(entries + [entry]) = total(entries)
          end
        end
      PARFE
    )
  end

  # The ends of the range of a quantifier in the term of a measure that calls itself are written with the arguments of
  # each call, as the rest of the term is
  def test_recursive_measures_with_quantifiers_of_ranges
    assert_errors(
      ["12:6: the proof of `unsorted` does not show `s[0] ≤ s[1]`, when s.size = 2, sorted_from(s, 1) = true, s[0] = 14098, s[1] = 0"],
      <<~PARFE
        # The elements of `s` from `i` are each at most those after it
        measure sorted_from(s :: seq⟨Integer⟩, i :: Integer) → bool ≜
          i ≥ s.size ∨ ((∀ k ∈ i...s.size. s[i] ≤ s[k]) ∧ sorted_from(s, i + 1))
          decreases s.size - i

        lemma first_two: ∀ s :: seq⟨Integer⟩. s.size > 1 ∧ sorted_from(s, 0) ⇒ s[0] ≤ s[1]
        end

        lemma second_two: ∀ s :: seq⟨Integer⟩. s.size > 2 ∧ sorted_from(s, 0) ⇒ s[1] ≤ s[2]
        end

        lemma unsorted: ∀ s :: seq⟨Integer⟩. s.size > 1 ∧ sorted_from(s, 1) ⇒ s[0] ≤ s[1]
        end
      PARFE
    )
  end

  # A measure that reads the state is a function of each state, and a call whose `decreases` is a number is unfolded
  # to its end, whatever its other arguments
  def test_recursive_measures_of_states
    assert_errors(
      ["22:4: the postcondition `weight(self, 2)′ = weight(self, 2) + 1` of `wrong` does not hold, when weight(self, 2)′ = 4, weight(self, 2) = 2"],
      <<~PARFE
        class Cart
          model items :: seq⟨Integer⟩
          var @items :: own Array⟨Integer⟩
          model items = @items

          measure weight(cart :: Cart, n :: Integer) → Integer ≜ if n ≤ 0 then 0 else weight(cart, n - 1) + cart->items.size
            decreases n

          def initialize → void
            @items = new Array⟨Integer⟩()
          end

          def add(item :: Integer) → void
            modifies items
            ensures weight(self, 2)′ = weight(self, 2) + 2
            @items << item
          end

          def wrong(item :: Integer) → void
            modifies items
            ensures weight(self, 2)′ = weight(self, 2) + 1
            @items << item
          end
        end
      PARFE
    )
  end

  def test_decreases_of_measures
    assert_errors(
      [
        "1:63: `decreases n` of `up` does not decrease at the call `up(n + 1)`, when n = 0",
        "4:64: `decreases n` of `down` does not decrease at the call `down(n - 1)`, when n = -1",
        "8:2: `same` does not call itself, and has no `decreases`",
        "11:12: `decreases` of a measure takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `:a` is `:a`",
        "13:64: `inside` calls `inside` in a quantifier, a sum, or a comprehension, which is not supported yet",
        "17:2: the measures that call each other have as many terms in `decreases`",
        "20:2: the measures that call each other have as many terms in `decreases`",
        "23:12: `decreases` of `deep` calls `deep`, and its terms do not call the measures that call each other",
        "29:67: `decreases n` of `inner` does not decrease at the call `inner(inner(n - 1))`, when n = 1"
      ],
      <<~PARFE
        measure up(n :: Integer) → Integer ≜ if n > 10 then 0 else up(n + 1)
          decreases n

        measure down(n :: Integer) → Integer ≜ if n = 0 then 0 else down(n - 1)
          decreases n

        measure same(n :: Integer) → Integer ≜ n
          decreases n

        measure label(n :: Integer) → Symbol ≜ if n ≤ 0 then :zero else label(n - 1)
          decreases :a

        measure inside(s :: seq⟨Integer⟩) → bool ≜ ∀ x ∈ s. inside([x])
          decreases s.size

        measure ping(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else pong(n - 1)
          decreases n, 0

        measure pong(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else ping(n - 1)
          decreases n

        measure deep(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else deep(n - 1)
          decreases deep(n)

        # The proof that a call ends knows the values of the calls before it, and not what the measures of the group are
        measure nested(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else (if nested(n - 1) ≥ n then 0 else nested(nested(n - 1)))
          decreases n

        measure inner(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else inner(inner(n - 1))
          decreases n

        # and what those of the other groups are
        measure before(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else (if before(n - 1) = 0 then n - 1 else n - 1)
          decreases n

        measure count(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else count(before(n)) + 1
          decreases n
      PARFE
    )
  end

  # A lemma states what holds of its parameters where its preconditions hold, and its proof shows it; `by` of a call
  # proves the preconditions of the arguments, and gives the postconditions
  def test_lemmas
    assert_errors(
      [
        "14:6: the proof of `no_proof` does not show `sum_to(n) ≥ 0`, when n = 14682, sum_to(n) = -1",
        "25:4: cannot prove `sum_to(n) ≥ 0`, when n = 14682, sum_to(n) = -1",
        "29:4: the precondition `n ≥ 0` of `sum_to_nonnegative` does not hold, when n = -1",
        "34:4: cannot prove `sum_to(n) ≥ 1` by `sum_to_nonnegative(n)`, when n = 0, sum_to(n) = 0",
        "41:4: cannot prove `sum_to(n) ≥ 0`, when n = 14682, sum_to(n) = -1"
      ],
      <<~PARFE
        measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
          decreases n

        lemma sum_to_nonnegative: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ 0
          decreases n
          if n > 0
            assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)
            show sum_to(n) = sum_to(n - 1) + n ≥ 0
          else
            show sum_to(n) = 0
          end
        end

        lemma no_proof: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ 0
        end

        class Sums
          def check(n :: Integer) → void
            requires n ≥ 0
            assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)
          end

          def without(n :: Integer) → void
            requires n ≥ 0
            assert sum_to(n) ≥ 0
          end

          def unproved(n :: Integer) → void
            assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)
          end

          def too_much(n :: Integer) → void
            requires n ≥ 0
            assert sum_to(n) ≥ 1 by sum_to_nonnegative(n)
          end

          # What the lemma states is known in the proof of the formula of `assert` only
          def only_the_formula(n :: Integer) → void
            requires n ≥ 0
            assert n ≥ 0 by sum_to_nonnegative(n)
            assert sum_to(n) ≥ 0
          end

          # The formula of `assert` holds after it
          def deeper(n :: Integer) → void
            requires n ≥ 3
            assert sum_to(n - 2) = sum_to(n - 3) + n - 2
            assert sum_to(n) = sum_to(n - 3) + 3 * n - 3
          end

          def lemma_in_branches(n :: Integer) → void
            assert sum_to(n) ≥ 0 by sum_to_nonnegative(n) if n >= 0
          end
        end
      PARFE
    )
  end

  # A goal of a lemma that does not read every parameter is proved without them
  def test_lemma_goals_without_every_parameter
    assert_errors(["5:6: the proof of `parts` does not show `m[k] = 2`, when m[k] = nil"], <<~PARFE)
      lemma texts: ∀ t, u :: text, m :: map⟨Symbol, Integer⟩, k :: Symbol.
        (m + {k => 1})[k] = 1 ∧ (t + u).size = t.size + u.size
      end

      lemma parts: ∀ t :: text, m :: map⟨Symbol, Integer⟩, k :: Symbol. t.size ≥ 0 ∧ m[k] = 2
      end
    PARFE
  end

  # Z3 finds the proofs of the parts of sequences and of texts with one of its seeds, and not with each
  def test_lemmas_of_parts
    assert_errors([], <<~PARFE)
      lemma without_the_last: ∀ s, t :: seq⟨Integer⟩. t.size > 0 ⇒ (s + t).first(s.size + t.size - 1) = s + t.first(t.size - 1)
      end

      lemma text_without_the_last: ∀ s, t :: text. t.size > 0 ⇒ (s + t).first(s.size + t.size - 1) = s + t.first(t.size - 1)
      end

      lemma last_of_both: ∀ s, t :: seq⟨Integer⟩, n :: Integer. 0 < n ∧ n ≤ t.size ⇒ (s + t).last(n) = t.last(n)
      end

      lemma one_more: ∀ s :: seq⟨Integer⟩, i :: Integer. 0 ≤ i ∧ i < s.size ⇒ s.first(i + 1) = s.first(i) + [s[i]]
      end
    PARFE
  end

  # A proof is written with `assert`, `assert φ by`, and `if`, whose branches give what they show under their conditions
  def test_proofs_of_lemmas
    assert_errors(
      [],
      <<~PARFE
        measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
          decreases n

        measure total(s :: seq⟨Integer⟩) → Integer ≜
          if s = [] then 0 else total(s.first(s.size - 1)) + s[s.size - 1]
          decreases s.size

        lemma at_least: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ n
          decreases n
          if n = 0
            show sum_to(n) = 0 = n
          elsif n = 1
            show sum_to(n) = 1 = n
          else
            assert sum_to(n - 1) ≥ n - 1 by at_least(n - 1)
            show sum_to(n) = sum_to(n - 1) + n ≥ n
          end
        end

        lemma nonnegative_total: ∀ s :: seq⟨Integer⟩. (∀ i ∈ 0...s.size. s[i] ≥ 0) ⇒ total(s) ≥ 0
          decreases s.size
          if s ≠ []
            assert total(s.first(s.size - 1)) ≥ 0 by nonnegative_total(s.first(s.size - 1))
            show total(s) = total(s.first(s.size - 1)) + s[s.size - 1] ≥ 0
          else
            show total(s) = 0
          end
        end

        # A refinement of a parameter is proved of the argument as a precondition is
        lemma refined: ∀ n :: Integer where n ≥ 0. sum_to(n) ≥ 0
          decreases n
          if n > 0
            assert sum_to(n - 1) ≥ 0 by refined(n - 1)
            show sum_to(n) ≥ 0
          else
            show sum_to(n) = 0
          end
        end

        class Counter
          model count :: Integer
          var @count :: Integer
          model count = @count

          def initialize → void
            @count = 0
          end

          # A lemma of a class is called by its name in the class, and reads the models of its parameters
          lemma counted: ∀ counter :: Counter. counter->count ≥ 0 ⇒ sum_to(counter->count) ≥ 0
            show sum_to(counter->count) ≥ 0 by refined(counter->count)
          end

          def bump → void
            modifies count
            requires count ≥ 0
            ensures sum_to(count′) ≥ 0
            @count = @count + 1
            assert sum_to(@count) ≥ 0 by counted(self)
          end

          def check(xs :: Array⟨Integer⟩) → void
            requires ∀ i ∈ 0...xs.size. xs->elements[i] ≥ 0
            assert total(xs->elements) ≥ 0 by nonnegative_total(xs->elements)
            xs.each do |x|
              if x >= 0
                assert total([x, x]) ≥ 0 by nonnegative_total([x, x])
              end
            end
            var i = 0
            while i < 3
              invariant 0 ≤ i ≤ 3
              decreases 3 - i
              assert sum_to(i) ≥ 0 by refined(i)
              i = i + 1
            end
          end
        end
      PARFE
    )
  end

  # `let` of a proof names a term for the statements after it
  def test_names_in_proofs
    assert_errors(
      [
        "32:6: `n` is already a parameter or a name of the proof",
        "36:7: `m` is not a parameter or a variable",
        "41:7: `v` can be nil, which is not an integer: write `v ≠ nil ⇒` before it",
        "46:10: `missing` is not a parameter or a variable"
      ],
      <<~PARFE
        measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
          decreases n

        # The facts after the case where a name is written are of its term
        lemma at_least: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ n
          decreases n
          if n ≥ 2
            let m = n - 1
            assert sum_to(m) ≥ m by at_least(m)
          elsif n = 1
            assert sum_to(1) = 1
          end
          show sum_to(n) ≥ n
        end

        # A name has the type of its term, which a condition narrows
        lemma narrowed: ∀ a :: map⟨Symbol, Integer⟩, k :: Symbol.
          (∀ j ∈ a. a[j] ≥ 0) ⇒ k ∈ a ⇒ a[k] + 1 > 0
          let v = a[k]
          if v ≠ nil
            assert v + 1 > 0
          end
          if k ∈ a
            let w = a[k]
            assert w ≥ 0
          end
          show k ∈ a ⇒ a[k] + 1 > 0
        end

        # A name is not written again, and is not known after the case where it is written
        lemma names: ∀ n :: Integer. n = n
          let n = 3
          if n > 0
            let m = n
          end
          show m = n
        end

        lemma nullable: ∀ a :: map⟨Symbol, Integer⟩, k :: Symbol. a = a
          let v = a[k]
          show v ≥ 0
        end

        # The statements after a name whose term has an error are not checked
        lemma failing: ∀ n :: Integer. n = n
          let m = missing + 1
          show false
        end
      PARFE
    )
  end

  def test_errors_of_proofs
    assert_errors(
      [
        "10:4: cannot prove `sum_to(n) ≥ n`, when n = 28883, sum_to(n) = 28882",
        "15:2: cannot prove `sum_to(n) = 0`, when n = 1, sum_to(n) = 1",
        "28:18: `refined` takes 1 argument",
        "29:26: `:a` is `:a`, and `n` of `refined` is `{ n :: Integer where n ≥ 0 }`",
        "30:26: `n - 1` may not be `{ n :: Integer where n ≥ 0 }`, when n = 0",
        "31:18: `sum_to` is not a lemma",
        "32:18: `missing` is not a lemma",
        "36:35: `self` is not an object of a class here",
        "39:37: `result` is only in `ensures`",
        "42:36: `′` is only in `ensures`",
        "45:6: `unstated` is not a lemma of the specification: one that only the implementation has is stated here, as `lemma unstated: ∀ n :: Integer. φ`",
        "50:4: a lemma is declared at the top of a file, or in the body of a module or a class"
      ],
      <<~PARFE
        measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
          decreases n

        lemma one_branch: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ n
          if n = 0
            show sum_to(n) = 0 = n
          elsif n = 1
            show sum_to(n) = 1 = n
          else
            show sum_to(n) ≥ n
          end
        end

        lemma failing: ∀ n :: Integer. sum_to(n) = 0
          show sum_to(n) = 0
        end

        lemma refined: ∀ n :: Integer where n ≥ 0. sum_to(n) ≥ 0
          decreases n
          if n > 0
            show sum_to(n - 1) ≥ 0 ∧ sum_to(n) = sum_to(n - 1) + n ≥ 0 by refined(n - 1)
          else
            show sum_to(n) = 0
          end
        end

        lemma wrong_calls: ∀ n :: Integer. n = n
          assert n = n by refined(n, n)
          assert n = n by refined(:a)
          assert n = n by refined(n - 1)
          assert n = n by sum_to(n)
          assert n = n by missing(n)
          show n = n
        end

        lemma with_self: ∀ n :: Integer. self = self
        end

        lemma with_result: ∀ n :: Integer. result = 1
        end

        lemma with_prime: ∀ n :: Integer. n′ = n
        end

        lemma unstated(n)
        end

        class Sums
          def inside → void
            lemma nested: ∀ n :: Integer. n = n
            end
          end
        end
      PARFE
    )
  end

  # A part of the statement of a lemma narrows the types of the parts after it, and each part of the left of `⇒` is
  # proved, and reported, by itself
  def test_statements_of_lemmas
    assert_errors(
      [
        "2:31: `n` can be nil, which is not an integer: write `n ≠ nil ⇒` before it",
        "2:6: the proof of `late` does not show `n ≠ nil`, when n = nil",
        "10:59: `n` can be nil, which is not an integer: write `n ≠ nil ⇒` before it",
        "19:4: the precondition `a < 10` of `within` does not hold, when b = 21248, a = 21248"
      ],
      <<~PARFE
        # The conclusion is before what narrows it
        lemma late: ∀ n :: Integer?. n + 1 > 0 ∧ n ≠ nil
        end

        # `k ∈ m` narrows `m[k]`, and `j ∈ m`, which is concluded, narrows `m[j]`
        lemma narrowed: ∀ m :: map⟨Symbol, Integer⟩, j, k :: Symbol. k ∈ m ∧ m[k] > 0 ∧ j = k ⇒ j ∈ m ∧ m[j] + m[k] > 0
        end

        # The right of an `⇒` in a part of the left holds only with its left, so it narrows nothing
        lemma nested: ∀ n :: Integer?. (n ≠ nil ⇒ n > 0) ∧ n > 1 ⇒ true
        end

        lemma within: ∀ a, b :: Integer. 0 ≤ a ∧ a < 10 ∧ a ≤ b ⇒ b ≥ 0 ∧ a + b < b + 10
        end

        class Probe
          def run(a :: Integer, b :: Integer) → void
            requires 0 ≤ a ≤ b
            assert b ≥ 0 by within(a, b)
          end
        end
      PARFE
    )
  end

  # `case` of a proof has the shapes of a value, with names for its parts, and `show` ends each of them with what the
  # postconditions follow from
  def test_cases_of_proofs
    assert_errors(
      [],
      <<~PARFE
        # The induction on a sequence
        lemma sum_at_least_size: ∀ s :: seq⟨Integer⟩. (∀ a ∈ s. a > 0) ⇒ (Σ a ∈ s. a) ≥ s.size
          decreases s.size
          case s
          when []
            show (Σ a ∈ s. a) = 0 = s.size
          when rest + [last]
            assert (Σ a ∈ rest. a) ≥ rest.size by sum_at_least_size(rest)
            show (Σ a ∈ s. a) = (Σ a ∈ rest. a) + last ≥ rest.size + 1 = s.size
          end
        end

        measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
          decreases n

        # On an integer, which the precondition says is not negative
        lemma sum_to_nonnegative: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ 0
          decreases n
          case n
          when 0
            show sum_to(n) = 0
          when m + 1
            assert sum_to(m) ≥ 0 by sum_to_nonnegative(m)
            show sum_to(n) = sum_to(m) + n ≥ 0
          end
        end

        data Leaf(value :: Integer)
        end

        data Pair(left :: Leaf, right :: Leaf?)
        end

        measure size(t :: Leaf | Pair | nil) → Integer ≜
          if t = nil then 0 else (if t is Leaf then 1 else (if t is Pair ∧ t.right = nil then 1 else 2))

        # A pattern in a pattern, and a value that the clauses before it leave
        lemma small: ∀ t :: Leaf | Pair | nil, s :: seq⟨Integer⟩. 0 ≤ size(t) ≤ 2
          case t
          when nil
            show size(t) = 0
          when Leaf(value)
            show size(t) = 1
          when Pair(Leaf(l), nil)
            show size(t) = 1
          when Pair(left, right)
            show size(t) = 2
          end
        end

        # A sequence of many elements at either end, and a term that is not a variable, whose name is not nil
        lemma parts: ∀ s :: seq⟨Integer⟩, a :: map⟨Symbol, Integer⟩, k :: Symbol.
          s.size ≥ 0 ∧ (k ∈ a ⇒ a[k] = a[k] + 0)
          case s
          when []
            show s.size = 0 ∧ (k ∈ a ⇒ a[k] = a[k] + 0)
          when [x]
            assert x = s[0]
            show s.size = 1 ∧ (k ∈ a ⇒ a[k] = a[k] + 0)
          when [x, y] + more
            assert x = s[0] ∧ y = s[1] ∧ s = [x, y] + more
            # A `case` before the end gives facts to the statements after it, and needs no `show`
            case a[k]
            when nil
              assert k ∉ a
            when v
              assert v + 0 = v
            end
            show s.size ≥ 2 ∧ (k ∈ a ⇒ a[k] = a[k] + 0)
          end
        end

        # `show φ by` ends a proof with what a lemma states, and a class of a value is that of its case
        lemma ends: ∀ t :: Leaf | Pair, n :: Integer. n ≥ 1 ⇒ sum_to(n) ≥ 0
          if t is Leaf
            show sum_to(n) ≥ 0 by sum_to_nonnegative(n)
          else
            show sum_to(n) ≥ 0 by sum_to_nonnegative(n)
          end
        end
      PARFE
    )
  end

  # A `case` that leaves out a value, an end of a proof that does not say what it concludes, a formula of `show` that
  # does not give the postconditions, and the patterns that are not of a shape
  def test_errors_of_cases_of_proofs
    assert_errors(
      [
        "5:2: the `case` has no `when` for some value of `s`, when s.size = 2",
        "14:2: the `case` has no `when` for some value of `t`",
        "23:2: `n > 0` of `not_alone` does not follow from the formula of `show` alone, when n = 0",
        "27:2: cannot prove `n > 0`, when n = 0",
        "31:2: the proof of `ends_with_assert` does not say what it concludes here: end it with `show φ`, which gives the postconditions",
        "35:2: the proof of `ends_without_else` ends with an `if` that says nothing of the other case: write `else` with what it shows, or `show φ` after the `if`",
        "41:2: the proof of `empty_cases` ends with an `if` that says nothing of the other case: write `else` with what it shows, or `show φ` after the `if`",
        "43:4: this case of the proof of `empty_cases` does not say what it concludes: write `show φ`, or `show false` of a case that is not possible",
        "45:6: the proof of `empty_cases` does not say what it concludes here: end it with `show φ`, which gives the postconditions",
        "52:2: `show` ends a proof, or each case of the `if` or the `case` that ends it: write `assert` of a step before the end",
        "54:4: `show` ends a proof, or each case of the `if` or the `case` that ends it: write `assert` of a step before the end",
        "61:7: `n` is already a parameter or a name of the proof: a name of a pattern is of a part of the value",
        "63:12: `x` is already a parameter or a name of the proof: a name of a pattern is of a part of the value",
        "65:7: a pattern of `when` is a name, `nil`, a literal, `[]`, `rest + [last]`, `[first] + rest`, `n + 1`, or a value of a `data` with its fields, as `Entry(kind, amount)`",
        "67:7: a pattern of `when` is a name, `nil`, a literal, `[]`, `rest + [last]`, `[first] + rest`, `n + 1`, or a value of a `data` with its fields, as `Entry(kind, amount)`",
        "71:7: `Leaf` has 1 field: `value`",
        "85:24: `rest` is not a parameter or a variable",
        "95:4: `decreases s.size` of `not_smaller` does not decrease at `by not_smaller(s)`, when s.size = 1, last = 5"
      ],
      <<~PARFE
        data Leaf(value :: Integer)
        end

        lemma left_out: ∀ s :: seq⟨Integer⟩, t :: Leaf?. s.size ≥ 0
          case s
          when []
            show s.size = 0
          when [x]
            show s.size = 1
          end
        end

        lemma left_out_of_a_step: ∀ t :: Leaf?. t = t
          case t
          when nil
            assert t = nil
          end
          show t = t
        end

        # What the facts give is not enough
        lemma not_alone: ∀ n :: Integer. n > 0 ⇒ n > 0
          show n ≥ 0
        end

        lemma not_true: ∀ n :: Integer. n > 0
          show n > 0
        end

        lemma ends_with_assert: ∀ n :: Integer. n > 0 ⇒ n > 0
          assert n > 0
        end

        lemma ends_without_else: ∀ n :: Integer. n > 0 ⇒ n > 0
          if n > 1
            show n > 0
          end
        end

        lemma empty_cases: ∀ n :: Integer, s :: seq⟨Integer⟩. n > 0 ⇒ n > 0
          if n > 1
            case s
            when []
            when rest + [last]
              let m = last
            end
          else
          end
        end

        lemma show_before_the_end: ∀ n :: Integer. n > 0 ⇒ n > 0
          show n > 0
          if n > 1
            show n > 0
          end
          show n > 0
        end

        lemma patterns: ∀ n :: Integer, s :: seq⟨Integer⟩, t :: Leaf?. n = n
          case s
          when n + [x]
            show n = n
          when x + [x]
            show n = n
          when s.first(1)
            show n = n
          when a + b
            show n = n
          end
          case t
          when Leaf(a, b)
            assert n = n
          end
          show n = n
        end

        # A name of a pattern is not known after its case
        lemma names: ∀ s :: seq⟨Integer⟩. s.size ≥ 0
          case s
          when []
            assert s.size = 0
          when rest + [last]
            assert rest.size ≥ 0
          end
          show s.size ≥ 0 ∧ rest.size ≥ 0
        end

        # The induction is of a smaller value in a case too
        lemma not_smaller: ∀ s :: seq⟨Integer⟩. s.size ≥ 0
          decreases s.size
          case s
          when []
            show s.size = 0
          when rest + [last]
            show s.size ≥ 0 by not_smaller(s)
          end
        end
      PARFE
    )
  end

  # A measure and a lemma can walk the values of a `data`, of which those of the fields are smaller, as a method does
  def test_measures_and_lemmas_that_decrease_values_of_data
    assert_errors(
      [
        "38:4: `decreases t` of `swapped` does not decrease at the call `swapped(Pair(t.right, t.left))`",
        "42:35: `decreases t` of `tall` and `decreases n` of `wide` have terms of different kinds, at the call `wide(t.left, 0)`",
        "46:25: `decreases n` of `wide` and `decreases t` of `tall` have terms of different kinds, at the call `tall(t)`",
        "51:2: `decreases t` of `itself` does not decrease at `by itself(t)`",
        "56:2: the lemmas that call each other have terms of the same kinds in `decreases`",
        "61:2: the lemmas that call each other have terms of the same kinds in `decreases`",
        "66:2: `decreases s` of `grows` does not decrease at `by grows(s ∪ {1})`"
      ],
      <<~PARFE
        type tree = Leaf | Pair

        data Leaf(value :: Integer)
        end

        data Pair(left :: tree, right :: tree)
        end

        measure leaves(t :: tree) → seq⟨Integer⟩ ≜ if t is Pair then leaves(t.left) + leaves(t.right) else if t is Leaf then [t.value] else []
          decreases t

        measure sum(t :: tree) → Integer ≜ if t is Pair then sum(t.left) + sum(t.right) else if t is Leaf then t.value else 0
          decreases t

        lemma summed: ∀ t :: tree. sum(t) = (Σ x ∈ leaves(t). x)
          decreases t
          if t is Pair
            assert sum(t.left) = Σ x ∈ leaves(t.left). x by summed(t.left)
            assert sum(t.right) = Σ x ∈ leaves(t.right). x by summed(t.right)
            show sum(t) = Σ x ∈ leaves(t). x
          else
            show sum(t) = Σ x ∈ leaves(t). x
          end
        end

        lemma taken: ∀ s :: set⟨Integer⟩, x :: Integer. x ∈ s ⇒ s - {x} ≠ s
          decreases s
          if x + 1 ∈ s
            assert (s - {x}) - {x + 1} ≠ s - {x} by taken(s - {x}, x + 1)
            show s - {x} ≠ s
          else
            show s - {x} ≠ s
          end
        end

        measure swapped(t :: tree) → Integer ≜
          if t is Pair then
            swapped(Pair(t.right, t.left)) else 0
          decreases t

        measure tall(t :: tree) → Integer ≜
          if t is Pair then tall(t.left) + wide(t.left, 0) else 0
          decreases t

        measure wide(t :: tree, n :: Integer) → Integer ≜
          if n ≤ 0 then 0 else tall(t)
          decreases n

        lemma itself: ∀ t :: tree. sum(t) = 0
          decreases t
          show sum(t) = 0 by itself(t)
        end

        lemma of_tree: ∀ t :: tree, n :: Integer. n = n
          decreases t
          show n = n by of_number(t, n)
        end

        lemma of_number: ∀ t :: tree, n :: Integer. n = n
          decreases n
          show n = n by of_tree(t, n)
        end

        lemma grows: ∀ s :: set⟨Integer⟩. s = s
          decreases s
          show s = s by grows(s ∪ {1})
        end
      PARFE
    )
  end

  # A lemma that calls itself, directly or through others, is proved by induction: `decreases` of each call is smaller
  def test_decreases_of_lemmas
    assert_errors(
      [
        "24:2: `none` does not call itself, and has no `decreases`",
        "27:6: `again` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "33:2: `decreases n` of `same` does not decrease at `by same(n)`, when n = 0",
        "39:4: `decreases n` of `negative` does not decrease at `by negative(n - 1)`, when n = -1",
        "56:2: the lemmas that call each other have as many terms in `decreases`",
        "61:2: the lemmas that call each other have as many terms in `decreases`",
        "65:12: `decreases` of a lemma takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `:a` is `:a`"
      ],
      <<~PARFE
        measure even(n :: Integer) → bool ≜ if n ≤ 0 then n = 0 else odd(n - 1)
          decreases n

        measure odd(n :: Integer) → bool ≜ if n ≤ 0 then false else even(n - 1)
          decreases n

        lemma even_or_odd: ∀ n :: Integer. n ≥ 0 ⇒ even(n) ∨ odd(n)
          decreases n
          if n > 0
            assert odd(n - 1) ∨ even(n - 1) by odd_or_even(n - 1)
          end
          show even(n) ∨ odd(n)
        end

        lemma odd_or_even: ∀ n :: Integer. n ≥ 0 ⇒ odd(n) ∨ even(n)
          decreases n
          if n > 0
            assert even(n - 1) ∨ odd(n - 1) by even_or_odd(n - 1)
          end
          show odd(n) ∨ even(n)
        end

        lemma none: ∀ n :: Integer. n = n
          decreases n
        end

        lemma again: ∀ n :: Integer. n = n
          show n = n by again(n)
        end

        lemma same: ∀ n :: Integer. n ≥ 0 ⇒ n = n
          decreases n
          show n = n by same(n)
        end

        lemma negative: ∀ n :: Integer. n = n
          decreases n
          if n ≤ 0
            assert n = n by negative(n - 1)
          end
          show n = n
        end

        lemma pair: ∀ a, b :: Integer. a ≥ 0 ∧ b ≥ 0 ⇒ a = a
          decreases a, b
          if b > 0
            assert a = a by pair(a, b - 1)
          elsif a > 0
            assert a = a by pair(a - 1, 10)
          end
          show a = a
        end

        lemma ping: ∀ n :: Integer. n = n
          decreases n, 0
          show n = n by pong(n - 1)
        end

        lemma pong: ∀ n :: Integer. n = n
          decreases n
          show n = n by ping(n - 1)
        end

        lemma label: ∀ n :: Integer. n = n
          decreases :a
          show n = n by label(n - 1)
        end
      PARFE
    )
  end

  # A method that calls itself, directly, through other methods, through the blocks of its calls, or through the
  # methods that take the place of those it calls, says in `decreases` what each of those calls makes smaller
  def test_decreases_of_methods
    assert_errors(
      [
        "59:4: the postcondition `result = 42` of `loops` does not hold, when result = 1",
        "78:14: `decreases` of a method takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `:a` is `:a`",
        "84:4: a method has one `decreases`",
        "137:2: `Walker` needs `count` of `Visitor`",
        "133:4: `count` has no body, and has no `decreases`",
        "14:4: `decreases n` of `up` does not decrease at the call `up(n + 1)`, when n = 0",
        "57:11: `Count.loops` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "63:4: the methods that call each other have as many terms in `decreases`",
        "68:4: the methods that call each other have as many terms in `decreases`",
        "119:15: `Sub#walk` calls itself through `Sub#other`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "123:6: `Sub#other` calls itself through `Sub#walk`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "142:6: `Walker#visit` calls itself through `Walker#go`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "146:6: `Walker#go` calls itself through `Walker#visit`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "168:6: `Leaf#initialize` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "73:4: `Count.same` does not call itself, and has no `decreases`",
        "104:4: `Base#walk` does not call itself, and has no `decreases`"
      ],
      <<~PARFE
        module Count
          def self.down(n :: Integer) → Integer
            decreases n
            if n <= 0
              0
            else
              down(n - 1)
            end
          end

          def self.up(n :: Integer) → Integer
            decreases n
            ensures result = 42
            up(n + 1)
          end

          def self.even?(n :: Integer) → bool
            decreases n
            if n == 0
              true
            elsif n > 0
              odd?(n - 1)
            else
              false
            end
          end

          def self.odd?(n :: Integer) → bool
            decreases n
            n > 0 ? even?(n - 1) : false
          end

          def self.ack(m :: Integer, n :: Integer) → Integer
            requires m ≥ 0 ∧ n ≥ 0
            ensures result ≥ 0
            decreases m, n
            if m == 0
              n + 1
            elsif n == 0
              ack(m - 1, 1)
            else
              ack(m - 1, ack(m, n - 1))
            end
          end

          # A call in a block is of the method
          def self.sum(n :: Integer) → Integer
            decreases n
            if n <= 0
              return 0
            end
            var total = 0
            [1, 2].each { |x| total = total + sum(n - 1) }
            total
          end

          def self.loops(n :: Integer) → Integer
            ensures result = 42
            [n].map { |x| loops(x) }.size
          end

          def self.ping(n :: Integer) → Integer
            decreases n, 0
            n > 0 ? pong(n - 1) : 0
          end

          def self.pong(n :: Integer) → Integer
            decreases n
            ping(n)
          end

          def self.same(n :: Integer) → Integer
            decreases n
            n
          end

          def self.label(n :: Integer) → Integer
            decreases :a
            label(n - 1)
          end

          def self.twice(n :: Integer) → Integer
            decreases n
            decreases n
            n > 0 ? twice(n - 1) : 0
          end
        end

        # A call runs the methods that override the one that it reads, and `super` runs the one of the superclass
        class Base
          def initialize → void
          end

          overridable def step(n :: Integer) → Integer
            0
          end

          def run(n :: Integer) → Integer
            decreases n, 1
            step(n)
          end

          overridable def walk(n :: Integer) → Integer
            decreases n
            n
          end
        end

        class Sub < Base
          def initialize → void
            super()
          end

          override def step(n :: Integer) → Integer
            decreases n, 0
            n > 0 ? run(n - 1) : super(n)
          end

          override def walk(n :: Integer) → Integer
            super(n) + other(n)
          end

          def other(n :: Integer) → Integer
            walk(n)
          end
        end

        # and those that implement the interface of the receiver
        interface Visitor
          abstract def visit(n :: Integer) → Integer

          abstract def count(n :: Integer) → Integer
            decreases n
        end

        class Walker
          implements Visitor

          def initialize → void
          end

          def visit(n :: Integer) → Integer
            n > 0 ? go(self, n) : 0
          end

          def go(visitor :: Visitor, n :: Integer) → Integer
            visitor.visit(n - 1)
          end
        end

        # `new` runs `initialize`
        class Tree
          let @children :: Array⟨Tree⟩

          def initialize(depth :: Integer) → void
            decreases depth
            let children = new Array⟨Tree⟩()
            if depth > 0
              children << new Tree(depth - 1)
            end
            @children = children
          end
        end

        class Leaf
          let @count :: Integer

          def initialize(count :: Integer) → void
            @count = count
            new Leaf(count)
          end
        end
      PARFE
    )
  end

  # A value of a `data` is smaller than the value that has it as a field, and nil than a value; a set is smaller
  # than a set of which it is a subset, and is not
  def test_decreases_of_data_and_sets
    assert_errors(
      [
        "46:14: `decreases` of a method takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `name` is `view String`",
        "23:4: `decreases name` of `same` does not decrease at the call `same(name)`",
        "28:4: `decreases name` of `made` does not decrease at the call `made(new Name(namespace: name, name: :x))`",
        "42:11: `decreases pair` of `pair` does not decrease at the call `pair(new Pair(left: left, right: left))`",
        "68:4: `decreases all->elements - names->elements` of `again` does not decrease at the call `again(added, all, :next)`",
        "73:12: `decreases name` of `mixed` and `decreases n` of `Names.other` have terms of different kinds, at the call `other(name, n - 1)`",
        "78:4: `decreases n` of `other` and `decreases name` of `Names.mixed` have terms of different kinds, at the call `mixed(name, n)`"
      ],
      <<~PARFE
        data Name(namespace :: Name?, name :: Symbol)
        end

        data Pair(left :: Name, right :: Name)
        end

        module Names
          def self.show(name :: Name?) → frozen String
            decreases name
            return "nil" unless name
            let namespace = name.namespace
            namespace ? "\#{show(namespace)}::\#{name.name}" : name.name.to_s
          end

          # nil is smaller than a value
          def self.depth(name :: Name?) → Integer
            decreases name
            name ? depth(name.namespace) + 1 : 0
          end

          def self.same(name :: Name) → Integer
            decreases name
            same(name)
          end

          def self.made(name :: Name) → Integer
            decreases name
            made(new Name(namespace: name, name: :x))
          end

          # The value of a field of a field is smaller, and a new value is not
          def self.deep(name :: Name) → Integer
            decreases name
            let namespace = name.namespace
            let outer = namespace ? namespace.namespace : nil
            outer ? deep(outer) : 0
          end

          def self.pair(pair :: Pair) → Integer
            decreases pair
            let left = pair.left.namespace
            left ? pair(new Pair(left: left, right: left)) : 0
          end

          def self.text(name :: view String) → Integer
            decreases name
            text(name)
          end

          # A smaller set is a subset that is not the set
          def self.visit(names :: Set⟨Symbol⟩, all :: Set⟨Symbol⟩, name :: Symbol) → Integer
            decreases all->elements - names->elements
            if names.include?(name) || !all.include?(name)
              return 0
            end
            let added = names.dup
            added << name
            visit(added, all, :next)
          end

          def self.again(names :: Set⟨Symbol⟩, all :: Set⟨Symbol⟩, name :: Symbol) → Integer
            decreases all->elements - names->elements
            if names.include?(name)
              return 0
            end
            let added = names.dup
            added << name
            again(added, all, :next)
          end

          def self.mixed(name :: Name, n :: Integer) → Integer
            decreases name
            n > 0 ? other(name, n - 1) : 0
          end

          def self.other(name :: Name, n :: Integer) → Integer
            decreases n
            mixed(name, n)
          end
        end
      PARFE
    )
  end

  # An element of a frozen array of a field of a `data` is smaller than the value that has it, as the array is frozen
  # where the value is made. An array that is not frozen can be given the value after.
  def test_decreases_of_array_fields
    assert_errors(
      [
        "39:6: `decreases t` of `open` does not decrease at the call `open(t.children.fetch(0))`",
        "49:6: `decreases t` of `outside` does not decrease at the call `outside(t.children.fetch(i), i)`",
        "58:18: `decreases t` of `other` does not decrease at the call `other(xs.fetch(0), xs)`"
      ],
      <<~PARFE
        data Leaf(value :: Integer)
        end

        data Node(children :: frozen Array⟨tree⟩)
        end

        data Open(children :: Array⟨tree⟩)
        end

        data Branch(label :: Symbol, kids :: frozen Array⟨Branch⟩?)
        end

        type tree = Leaf | Node | Open

        module Walk
          # An element of a frozen array of a field is smaller than the value that has it
          def self.count(t :: tree) → Integer
            decreases t
            if t.is_a?(Node)
              var total = 0
              var i = 0
              let children = t.children
              while i < children.size
                invariant i ≥ 0
                decreases children.size - i
                total += count(children.fetch(i))
                i += 1
              end
              total
            else
              1
            end
          end

          # An array that is not frozen can be given the value after it is made
          def self.open(t :: tree) → Integer
            decreases t
            if t.is_a?(Open) && t.children.size > 0
              open(t.children.fetch(0))
            else
              0
            end
          end

          # The element is at an index within the array
          def self.outside(t :: tree, i :: Integer) → Integer
            decreases t
            if t.is_a?(Node)
              outside(t.children.fetch(i), i)
            else
              0
            end
          end

          # An element of a frozen array that is not of a field of the value
          def self.other(t :: tree, xs :: frozen Array⟨tree⟩) → Integer
            decreases t
            xs.size > 0 ? other(xs.fetch(0), xs) : 0
          end

          # A field of an element, of an array that can be nil, is smaller too
          def self.deep(b :: Branch) → Integer
            decreases b
            let kids = b.kids
            if kids && kids.size > 0
              let first = kids.fetch(0)
              let inner = first.kids
              inner && inner.size > 1 ? deep(inner.fetch(1)) : deep(first)
            else
              0
            end
          end
        end
      PARFE
    )
  end

  # A frozen array of values of `data` is a term of `decreases` too: the array of a field is smaller than the value of
  # the `data` that has it, and an element of a frozen array smaller than the array
  def test_decreases_of_frozen_arrays
    assert_errors(
      [
        "52:14: `decreases` of a method takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `xs` is `Array⟨tree⟩`",
        "25:20: `decreases t` of `again` does not decrease at the call `again_all([t])`"
      ],
      <<~PARFE
        data Leaf(value :: Integer)
        end

        data Node(children :: frozen Array⟨tree⟩)
        end

        type tree = Leaf | Node

        module Walk
          def self.count(t :: tree) → Integer
            decreases t
            t.is_a?(Node) ? count_all(t.children) : 1
          end

          def self.count_all(xs :: frozen Array⟨tree⟩) → Integer
            decreases xs
            var total = 0
            xs.each { |x| total += count(x) }
            total
          end

          # An array that the method makes is not smaller than its elements
          def self.again(t :: tree) → Integer
            decreases t
            t.is_a?(Node) ? again_all([t]) : 1
          end

          def self.again_all(xs :: frozen Array⟨tree⟩) → Integer
            decreases xs
            xs.size > 0 ? again(xs.fetch(0)) : 0
          end

          # The first of two terms
          def self.first(t :: tree, n :: Integer) → Integer
            decreases t, n
            if t.is_a?(Node)
              first_all(t.children, 0)
            elsif n > 0
              first(t, n - 1)
            else
              0
            end
          end

          def self.first_all(xs :: frozen Array⟨tree⟩, n :: Integer) → Integer
            decreases xs, n
            xs.size > 0 ? first(xs.fetch(xs.size - 1), 5) : 0
          end

          # An array that is not frozen is not a term
          def self.loose(xs :: Array⟨tree⟩) → Integer
            decreases xs
            xs.size > 1 ? loose(xs) : 0
          end
        end
      PARFE
    )
  end

  # A value of a frozen hash of a field of a `data` is smaller than the value of the `data`, as an element of a frozen
  # array is, and so is a member of a tuple that is one: the methods of `Hash` say what they give their blocks, which
  # is known of a hash that is frozen, as the block of another can change it
  def test_decreases_of_frozen_hashes
    assert_errors(
      [
        "81:14: `decreases` of a method takes integers, sets, values of `data`, and frozen arrays and hashes of them, and `others` is `Hash⟨Symbol, tree⟩`",
        "119:4: `yield` gives the block of `wrong` a value that is not of `fields->entries`, as `blk takes` says",
        "125:28: `yield` gives the block of `loose` a value that is not of `fields->entries`, as `blk takes` says",
        "65:17: `decreases t` of `paired` does not decrease at the call `paired(x)`",
        "75:37: `decreases t` of `other` does not decrease at the call `other(x, others)`",
        "95:39: `decreases t` of `count` does not decrease at the call `count(x)`"
      ],
      <<~PARFE
        data Leaf(value :: Integer)
        end

        data Record(fields :: frozen Hash⟨Symbol, tree⟩)
        end

        data Options(fields :: frozen Hash⟨Symbol | String, [tree, bool]⟩)
        end

        type tree = Leaf | Record | Options

        module Walk
          def self.count(t :: tree) → Integer
            decreases t
            var total = 1
            case t
            when Record
              t.fields.each_value { |x| total += count(x) }
            when Options
              t.fields.each do |name, pair|
                let x, required = pair
                total += count(x)
              end
            end
            total
          end

          def self.leafy?(t :: tree) → bool
            decreases t
            case t
            when Record then t.fields.all? { |name, x| leafy?(x) }
            when Options
              t.fields.any? do |name, pair|
                let x, required = pair
                leafy?(x)
              end
            else
              true
            end
          end

          def self.sizes(t :: tree) → frozen Hash⟨Symbol, Integer⟩
            decreases t
            t.is_a?(Record) ? t.fields.transform_values { |x| sizes(x).size } : {}
          end

          # The value of a key
          def self.named(t :: tree, name :: Symbol) → Integer
            decreases t
            if t.is_a?(Record)
              let x = t.fields[name]
              x ? named(x, name) : 0
            else
              1
            end
          end

          # A block that takes the key and the value as one is given the pair, which is not a value of the hash
          def self.paired(t :: tree) → Integer
            decreases t
            var total = 1
            if t.is_a?(Record)
              t.fields.each do |pair|
                let name, x = pair
                total += paired(x)
              end
            end
            total
          end

          # A value of another hash
          def self.other(t :: tree, others :: frozen Hash⟨Symbol, tree⟩) → Integer
            decreases t
            var total = 0
            others.each_value { |x| total += other(x, others) }
            total
          end

          # A hash that is not frozen can have the value that has it
          def self.loose(t :: tree, others :: Hash⟨Symbol, tree⟩) → Integer
            decreases others
            var total = 0
            others.each_value { |x| total += loose(x, others) }
            total
          end
        end

        data Loose(fields :: Hash⟨Symbol, Loose⟩)
        end

        module Loosely
          def self.count(t :: Loose) → Integer
            decreases t
            var total = 1
            t.fields.each_value { |x| total += count(x) }
            total
          end
        end

        class Fields
          def through(t :: tree) → Integer
            decreases t
            var total = 1
            if t.is_a?(Record)
              each_field(t.fields) { |x| total += through(x) }
            end
            total
          end

          # A method of the program says that it gives its block the values of a hash
          private def each_field(fields :: frozen Hash⟨Symbol, tree⟩, &blk :: λ(tree) → void) → void
            blk takes fields->entries
            fields.each_value { |x| yield(x) }
          end

          # A value that is not of the hash
          private def wrong(fields :: frozen Hash⟨Symbol, tree⟩, t :: tree, &blk :: λ(tree) → void) → void
            blk takes fields->entries
            yield(t)
          end

          # A hash that is not frozen, whose block can change its values
          private def loose(fields :: Hash⟨Symbol, tree⟩, &blk :: λ(tree) → void) → void
            blk takes fields->entries
            fields.each_value { |x| yield(x) }
          end
        end
      PARFE
    )
  end

  # A method of `extern` says what it gives its block, `blk takes elements`, of the state where it begins: the block of
  # `each` of an array is given an element of the array, which is smaller than the value of a `data` that has the
  # array, frozen, in a field
  def test_blocks_given_elements
    assert_errors(
      [
        "72:6: the block of `wrong` is `blk`: write `blk takes`",
        "74:6: `blk` takes 1 argument, and `blk takes` gives 2",
        "76:6: `none` takes no block, which `blk takes` is of",
        "81:6: `blk takes` is written once, with what each parameter of the block is given",
        "78:16: `nothing` is not a parameter or a variable",
        "50:27: `decreases t` of `other` does not decrease at the call `other(x, xs)`",
        "59:49: `decreases t` of `sliced` does not decrease at the call `sliced(pair.fetch(0))`"
      ],
      <<~PARFE
        data Leaf(value :: Integer)
        end

        data Node(children :: frozen Array⟨tree⟩)
        end

        type tree = Leaf | Node

        module Walk
          # The block of `each` is given an element of the array
          def self.count(t :: tree) → Integer
            decreases t
            if t.is_a?(Node)
              var total = 0
              t.children.each { |c| total += count(c) }
              total
            else
              1
            end
          end

          def self.leafy?(t :: tree) → bool
            decreases t
            t.is_a?(Node) ? t.children.any? { |c| leafy?(c) } : true
          end

          def self.leaves(t :: tree) → frozen Array⟨Leaf⟩
            decreases t
            t.is_a?(Node) ? t.children.flat_map { |c| leaves(c) } : [t]
          end

          def self.numbered(t :: tree) → Integer
            decreases t
            var total = 0
            if t.is_a?(Node)
              t.children.each_with_index { |c, i| total += numbered(c) + i }
            end
            total
          end

          def self.sizes(t :: tree) → frozen Array⟨Integer⟩
            decreases t
            t.is_a?(Node) ? t.children.map { |c| sizes(c).size } : []
          end

          # An element of another array
          def self.other(t :: tree, xs :: frozen Array⟨tree⟩) → Integer
            decreases t
            var total = 0
            xs.each { |x| total += other(x, xs) }
            total
          end

          # `each_slice` gives arrays of the elements, which `takes` does not say
          def self.sliced(t :: tree) → Integer
            decreases t
            var total = 0
            if t.is_a?(Node)
              t.children.each_slice(2) { |pair| total += sliced(pair.fetch(0)) }
            end
            total
          end
        end

        extern
          module Bag
            # A method of `extern` says what it gives its block
            def self.each⟨T⟩(items :: frozen Array⟨T⟩, &blk :: λ(T) → void) → nil
              blk keeps items
              blk takes items->elements
            def self.wrong⟨T⟩(items :: view Array⟨T⟩, &blk :: λ(T) → void) → nil
              block takes items->elements
            def self.many⟨T⟩(items :: view Array⟨T⟩, &blk :: λ(T) → void) → nil
              blk takes items->elements, items
            def self.none⟨T⟩(items :: view Array⟨T⟩) → nil
              blk takes items->elements
            def self.unknown⟨T⟩(&blk :: λ(T) → void) → nil
              blk takes nothing
            def self.twice⟨T⟩(items :: view Array⟨T⟩, &blk :: λ(T, T) → void) → nil
              blk takes items->elements
              blk takes items->elements, items->elements
          end
        end

        module Walked
          def self.count(t :: tree) → Integer
            decreases t
            var total = 0
            if t.is_a?(Node)
              Bag.each(t.children) { |c| total += count(c) }
            end
            total
          end
        end
      PARFE
    )
  end

  # A method of the program says what it gives its block too, `blk takes nodes->elements`, which is proved where `yield`
  # gives it, of the state where the method begins, so the method calls its block only by `yield`
  def test_blocks_given_by_methods_of_the_program
    assert_errors(
      [
        "37:4: `yield` gives the block of `other` a value that is not of `nodes->elements`, as `blk takes` says",
        "42:4: `blk takes` of `passing` is proved where `yield` calls the block, so the method calls it only by `yield`"
      ],
      <<~PARFE
        data Leaf(value :: Integer)
        end

        data Node(children :: frozen Array⟨tree⟩)
        end

        type tree = Leaf | Node

        class Walker
          def total(t :: tree) → Integer
            decreases t
            var sum = 1
            if t.is_a?(Node)
              each_child(t.children) { |c| sum += total(c) }
            end
            sum
          end

          # The callers read what `blk takes` says
          def count(t :: tree) → Integer
            decreases t
            var sum = 1
            if t.is_a?(Node)
              other(t.children, t) { |c| sum += count(c) }
            end
            sum
          end

          private def each_child(nodes :: frozen Array⟨tree⟩, &blk :: λ(tree) → void) → void
            blk takes nodes->elements
            nodes.each { |node| yield(node) }
          end

          # A value that is not an element
          private def other(nodes :: frozen Array⟨tree⟩, t :: tree, &blk :: λ(tree) → void) → void
            blk takes nodes->elements
            yield(t)
          end

          # The block is given to another method
          private def passing(nodes :: frozen Array⟨tree⟩, &blk :: λ(tree) → void) → void
            blk takes nodes->elements
            nodes.each(&blk)
          end

          # Through another method that says it too
          private def through(nodes :: frozen Array⟨tree⟩, &blk :: λ(tree) → void) → void
            blk takes nodes->elements
            each_child(nodes) { |node| yield(node) }
          end
        end
      PARFE
    )
  end

  # A Ractor receives the messages of the ports that it creates, `Ractor::Port⟨T⟩`, which are of their type. `receive`
  # waits for one, and `diverges`, and `send` raises `Ractor::ClosedError` where the Ractor of the port has ended,
  # which the method declares or rescues, and the block of `loop`, which would take it, rescues.
  def test_ractor_ports
    assert_errors(
      [
        "50:14: expected `Integer`, but `frozen String`",
        "49:9: `Ractor::ClosedError` can be raised: add `raises Ractor::ClosedError` to `tell`",
        "50:9: `Ractor::ClosedError` can be raised: add `raises Ractor::ClosedError` to `tell`",
        "54:4: `Ractor::Port#receive` may not end (`diverges`), so `wait`, which calls it, says `diverges` too",
        "59:16: `Ractor::ClosedError` can be raised in the block of `loop`, which ends where its block raises a `StopIteration` and returns: rescue it in the block",
        "70:25: `Ractor::ClosedError` can be raised in the body of `ractor`, which `value` would give as a `Ractor::RemoteError`: rescue it there",
        "74:9: `Ractor::Port#receive` may not end (`diverges`), and a lambda or an escaping block ends"
      ],
      <<~PARFE
        data Ready(worker :: Integer, inbox :: Ractor::Port⟨Integer?⟩)
        end

        data Done(worker :: Integer, value :: Integer)
        end

        module Pool
          def self.square(results :: Ractor::Port⟨Ready | Done⟩, number :: Integer) → Ractor⟨nil⟩
            ractor [results, number] {
              let inbox = new Ractor::Port⟨Integer?⟩()
              begin
                results.send(new Ready(worker: number, inbox: inbox))
                var n = inbox.receive
                while n
                  results << new Done(worker: number, value: n * n)
                  n = inbox.receive
                end
              rescue Ractor::ClosedError
                nil
              end
              nil
            }
          end

          def self.run(numbers :: Array⟨Integer⟩) → Integer
            diverges
            raises Ractor::ClosedError
            let results = new Ractor::Port⟨Ready | Done⟩()
            let worker = square(results, 0)
            var total = 0
            var sent = 0
            var received = 0
            while received < numbers.size
              let message = results.receive
              case message
              when Ready
                message.inbox.send(numbers.fetch(sent))
                sent += 1
              when Done
                total += message.value
                received += 1
              end
            end
            worker.value
            total
          end

          def self.tell(port :: Ractor::Port⟨Integer⟩) → void
            port.send(1)
            port.send("x")
          end

          def self.wait(port :: Ractor::Port⟨Integer⟩) → Integer
            port.receive
          end

          def self.loops(port :: Ractor::Port⟨Integer⟩) → void
            diverges
            loop { port.send(1) }
            loop do
              begin
                port.send(2)
              rescue Ractor::ClosedError
                break
              end
            end
          end

          def self.unsent(port :: Ractor::Port⟨Integer⟩) → Ractor⟨nil⟩
            ractor [port] { port.send(1); nil }
          end

          def self.escapes(port :: Ractor::Port⟨Integer⟩) → λ() → Integer
            -> { port.receive }
          end
        end
      PARFE
    )
  end

  # The body of `ractor` runs in another Ractor, with copies of the variables that it lists: it uses no other variable,
  # no instance variable, and no method of the class, and it is an escaping block, which changes only the objects that
  # it creates and raises no checked exception, but may not end, as `value`, which waits for it, `diverges`.
  def test_ractors
    assert_errors(
      [
        "40:6: cannot prove `xs.size = 2`, when xs.size = 0",
        "49:24: the body of `ractor` runs in another Ractor, and cannot use `k`, which is outside it: list it in `ractor […]`",
        "50:28: the body of `ractor` runs in another Ractor, and cannot use `k`, which is outside it: list it in `ractor […]`",
        "51:24: the body of `ractor` runs with the Ractor as `self`, which has no `@size`",
        "52:24: `helper` is not a method of `Object`",
        "61:23: the body of `ractor` runs in another Ractor, and cannot use `e`, which is outside it: list it in `ractor […]`",
        "69:24: `xs` is listed twice",
        "70:12: a lambda is not given to `ractor`: Ruby copies the variables into the other Ractor, and does not copy a lambda",
        "71:21: the body of `ractor` cannot call `<<`, which changes an object that was there before",
        "75:4: `Ractor#value` may not end (`diverges`), so `waits`, which calls it, says `diverges` too",
        "99:24: `Failed` can be raised in the body of `ractor`, which `value` would give as a `Ractor::RemoteError`: rescue it there",
        "100:24: the body of `ractor` runs in another Ractor, which does not have the block of the method",
        "101:24: the body of `ractor` cannot `return`",
        "107:24: expected `String`, but `Integer`",
        "108:12: expected `String`, but `Integer`",
        "113:8: a Ractor is created by `ractor […] { … }`, whose body sees only the variables that it lists",
        "114:8: `Thread` does not declare `initialize`, which `new` calls: declare it in `extern`"
      ],
      <<~PARFE
        class Failed < StandardError
        end

        class Job
          let @size :: Integer

          def initialize(size :: Integer) → void
            @size = size
          end

          def self.square(n :: Integer) → Integer
            n * n
          end

          private def helper → Integer
            1
          end

          def run(n :: Integer, xs :: Array⟨Integer⟩) → Array⟨Integer⟩
            diverges
            let r = ractor [n, xs] {
              begin
                puts "in the Ractor"
              rescue IOError, SystemCallError
                nil
              end
              let ys = xs.dup
              ys << Job.square(n)
              ys
            }
            r.value
          end

          # The copies are other objects, and the body knows nothing of them but their types
          def keeps(xs :: Array⟨Integer⟩) → Integer
            requires xs.size = 2
            ensures result = 2
            diverges
            let r = ractor [xs] {
              assert xs.size = 2
              xs.size
            }
            r.value
            xs.size
          end

          def outer(k :: Integer) → Integer
            diverges
            let a = ractor [] { k + 1 }.value
            let b = ractor [] { let k = 2; k }.value
            let c = ractor [] { @size }.value
            let d = ractor [] { helper }.value
            a + b + c + d
          end

          def rescues(e :: Integer) → Integer
            diverges
            ractor [] {
              begin
                1
              rescue Failed => e
                2
              end
            }.value
          end

          def copies(xs :: Array⟨Integer⟩, f :: λ() → Integer) → Array⟨Integer⟩
            diverges
            let a = ractor [xs, xs] { xs.dup }
            ractor [f] { 1 }
            ractor [xs] { xs << 1; xs }.value
          end

          def waits(r :: Ractor⟨Integer⟩) → Integer
            r.value
          end

          def nested → Integer
            diverges
            ractor [] {
              let inner = ractor [] { 1 }
              inner.value
            }.value
          end

          def ends → Integer
            diverges
            ractor [] {
              var i = 0
              while i < 10
                i += 1
              end
              i
            }.value
          end

          def leaves(&blk :: λ() → Integer) → Integer
            diverges
            let a = ractor [] { raise new Failed() }.value
            let b = ractor [] { yield }.value
            let c = ractor [] { return 1 }.value
            a + b + c
          end

          def typed → Integer
            diverges
            let r = ractor [] { 1 } :: Ractor⟨String⟩
            let s = ractor [] { 1 }.value :: String
            0
          end

          def created → void
            new Ractor() { 1 }
            new Thread()
          end
        end
      PARFE
    )
  end

  # A loop says what each round makes smaller, unless the method around it `diverges`, which its callers say too.
  # The code at the top of a file may not end, and a lambda ends.
  def test_diverges_and_decreases_of_loops
    assert_errors(
      [
        "21:6: `decreases n - i` of the loop does not decrease at the end of the loop, when n = 1, i = -1",
        "29:4: the loop may not end: write `decreases` with what each round makes smaller, or say `diverges` of `unbounded`",
        "38:6: `decreases n - i` of the loop does not decrease at `next`, when n = 4, i = 3",
        "77:6: `decreases xs.size - i` of the loop does not decrease at the end of the loop, when xs.size = 1, i = -19264",
        "101:4: `Runner.forever` may not end (`diverges`), so `calls_forever`, which calls it, says `diverges` too",
        "110:4: `Kernel#loop` may not end (`diverges`), so `loops`, which calls it, says `diverges` too",
        "124:6: the loop may not end: write `decreases` with what each round makes smaller, as a lambda or an escaping block ends",
        "127:6: `Runner.forever` may not end (`diverges`), and a lambda or an escaping block ends",
        "136:6: the loop may not end: write `decreases` with what each round makes smaller, or say `diverges` of `in_block`",
        "164:15: `step` is not compatible with `Base#step`: it `diverges`, which the parent does not",
        "171:2: `run` is not compatible with `Task`: it `diverges`, which the parent does not",
        "146:4: `both` `diverges`, and has no `decreases`",
        "152:4: a method has one `diverges`",
        "181:4: `size` has a formula, which it returns, so it ends and is not `diverges`"
      ],
      <<~PARFE
        interface Task
          abstract def run → Integer
        end

        class Runner
          def self.count(n :: Integer) → Integer
            ensures result = n ∨ n < 0
            var i = 0
            while i < n
              invariant i ≤ n ∨ n < 0
              decreases n - i
              i += 1
            end
            i
          end

          # A round makes `n - i` larger
          def self.stuck(n :: Integer) → Integer
            var i = 0
            while i < n
              decreases n - i
              i -= 1
            end
            i
          end

          def self.unbounded(n :: Integer) → Integer
            var i = 0
            while i < n
              i += 1
            end
            i
          end

          def self.skips(n :: Integer) → Integer
            var i = 0
            while i < n
              decreases n - i
              if i == 3
                next
              end
              i += 1
            end
            i
          end

          def self.counts_up(n :: Integer) → Integer
            var i = 0
            until i >= n
              decreases n - i
              i += 1
            end
            i
          end

          def self.nested(n :: Integer) → Integer
            var i = 0
            var count = 0
            while i < n
              decreases n - i
              var j = 0
              while j < n
                decreases n - j
                j += 1
                count += 1
              end
              i += 1
            end
            count
          end

          # A round adds to the array, whose size the condition reads again
          def self.grows(xs :: Array⟨Integer⟩) → Integer
            modifies xs
            var i = 0
            while i < xs.size
              decreases xs.size - i
              xs << 1
              i += 1
            end
            i
          end

          def self.drains(s :: Set⟨Integer⟩, x :: Integer) → void
            modifies s
            while s.include?(x)
              decreases s->elements
              s.delete(x)
            end
          end

          def self.forever → Integer
            diverges
            while true
              let one = 1
            end
            1
          end

          def self.calls_forever → Integer
            forever
          end

          def self.also_forever → Integer
            diverges
            forever
          end

          def self.loops → nil
            loop do
              break
            end
          end

          def self.recursive(n :: Integer) → Integer
            diverges
            recursive(n + 1)
          end

          def self.in_lambda → Integer
            diverges
            let f = -> () {
              var i = 0
              while i < 3
                i += 1
              end
              forever
            }
            f.call
          end

          def self.in_block(xs :: Array⟨Integer⟩) → Integer
            var total = 0
            xs.each do |x|
              var i = 0
              while i < x
                i += 1
              end
              total += i
            end
            total
          end

          def self.both(n :: Integer) → Integer
            diverges
            decreases n
            n
          end

          def self.twice → nil
            diverges
            diverges
            nil
          end
        end

        class Base
          overridable def step(n :: Integer) → Integer
            n
          end
        end

        class Sub < Base
          override def step(n :: Integer) → Integer
            diverges
            n
          end
        end

        class Job
          implements Task

          def run → Integer
            diverges
            1
          end
        end

        class Formula
          def size → Integer ≜ 1
            diverges
            1
          end
        end

        var j = 0
        while j < 3
          j += 1
        end
        loop do
          break
        end
        Runner.forever
      PARFE
    )
  end

  # `decreases trusted` of a method takes it to end without a proof: the calls through it are not of methods that call
  # each other, and the loops of its body, but those of a lambda or an escaping block, need no `decreases`. A method
  # that does not call itself and has no such loop has no `decreases trusted`. Of a loop, it takes the loop to end.
  def test_decreases_trusted
    assert_errors(
      [
        "94:4: `Count.forever` may not end (`diverges`), so `calls_forever`, which calls it, says `diverges` too",
        "109:6: the loop may not end: write `decreases` with what each round makes smaller, as a lambda or an escaping block ends",
        "100:4: `both` `diverges`, and has no `decreases`",
        "34:4: `Count.plain` does not call itself, and has no loop without `decreases`, so it has no `decreases trusted`",
        "40:4: `Count.counted` does not call itself, and has no loop without `decreases`, so it has no `decreases trusted`",
        "71:11: `Count.c` calls itself through `Count.d`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "75:11: `Count.d` calls itself through `Count.c`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "61:4: `Count.a` calls itself only through `Count.b`, which `decreases trusted` takes to end, so it has no `decreases`"
      ],
      <<~PARFE
        module Count
          # Trusted: it calls itself with the same number
          def self.spin(n :: Integer) → Integer
            decreases trusted
            if n == 0
              0
            else
              spin(n)
            end
          end
        
          # Calls itself through `back`, which is trusted
          def self.forth(n :: Integer) → Integer
            back(n) + 1
          end
        
          def self.back(n :: Integer) → Integer
            decreases trusted
            n > 0 ? forth(n) : 0
          end
        
          # A loop without decreases in a trusted method
          def self.scan(n :: Integer) → Integer
            decreases trusted
            var i = 0
            while i != n
              i += 1
            end
            i
          end
        
          # Not needed
          def self.plain(n :: Integer) → Integer
            decreases trusted
            n + 1
          end
        
          # Not needed: the loop has decreases
          def self.counted(n :: Integer) → Integer
            decreases trusted
            var i = 0
            while i < n
              decreases n - i
              i += 1
            end
            i
          end
        
          # A trusted loop
          def self.loops(n :: Integer) → Integer
            var i = 0
            while i != n
              decreases trusted
              i += 1
            end
            i
          end
        
          # decreases of a method that calls itself only through a trusted one
          def self.a(n :: Integer) → Integer
            decreases n
            b(n - 1)
          end
        
          def self.b(n :: Integer) → Integer
            decreases trusted
            a(n)
          end
        
          # Still a group: c and d call each other without the trusted e
          def self.c(n :: Integer) → Integer
            n > 0 ? d(n) + e(n) : 0
          end
        
          def self.d(n :: Integer) → Integer
            c(n - 1)
          end
        
          def self.e(n :: Integer) → Integer
            decreases trusted
            c(n)
          end
        
          # A trusted method that calls one that diverges
          def self.forever → Integer
            diverges
            while true
            end
            0
          end
        
          def self.calls_forever → Integer
            decreases trusted
            forever + calls_forever
          end
        
          # Both
          def self.both → Integer
            diverges
            decreases trusted
            both
          end
        
          # A loop in a lambda of a trusted method is not trusted
          def self.lambdas(n :: Integer) → Integer
            decreases trusted
            let f = ->(m :: Integer) {
              var i = 0
              while i != m
                i += 1
              end
              i
            }
            lambdas(n) + f.call(n)
          end
        
          # A trusted loop in a lambda
          def self.lambda_loop(n :: Integer) → Integer
            let f = ->(m :: Integer) {
              var i = 0
              while i != m
                decreases trusted
                i += 1
              end
              i
            }
            f.call(n)
          end
        
          # In a block of a call
          def self.in_block(n :: Integer) → Integer
            decreases trusted
            var total = 0
            [1, 2].each do |x|
              var i = 0
              while i != n
                i += 1
              end
              total += i
            end
            total
          end
        end

        # An override that is taken to end, which `run` can call
        class Base
          def run(n :: Integer) → Integer
            decreases n, 0
            n > 0 ? step(n - 1) : 0
          end

          overridable def step(n :: Integer) → Integer
            decreases n, 1
            run(n)
          end
        end

        class Sub < Base
          override def step(n :: Integer) → Integer
            decreases trusted
            run(n + 1)
          end
        end
      PARFE
    )
  end

  # What a method says of the state where its block leaves it, `blk leaves ensures φ`, by an exception, `break`, or
  # `return` of the caller: it is proved where the method calls its block, after its `ensure` clauses, and a caller
  # knows it, where a `rescue` clause starts, where its method returns, and after a call that a `break` can leave
  def test_blocks_that_leave_with_what_the_method_says
    assert_errors(
      [
        "72:4: an object whose `initialize` is left is not made, and `initialize` has no `blk leaves`",
        "78:4: the block of `first` is `blk`: write `blk leaves`",
        "82:4: `blk` escapes, and does not leave `second`",
        "86:4: `third` takes no block, which `blk leaves` is of",
        "35:16: `keys′ = keys` does not hold when the block of `eager` leaves it",
        "48:16: `blk` is given to `Cache#fetch`, which says what holds where its block leaves it, so `silent` says it too: `blk leaves ensures φ`",
        "65:15: `loose` is not compatible with `Cache#loose`: it says what holds where its block leaves it, which the parent does not",
        "98:6: cannot prove `cache->hits = 0`, when cache->hits = 3",
        "105:4: cannot prove `cache->keys = []`",
        "115:20: the postcondition `cache->hits′ = cache->hits` of `returned_wrong` does not hold, when cache->hits′ = 0, cache->hits = 3",
        "115:4: the postcondition `cache->hits′ = cache->hits` of `returned_wrong` does not hold",
        "119:37: the block of `fetch` can change `cache` where the block is left, and `fetch` says that its block keeps it",
        "123:37: the block of `fetch` can change `cache` at `break`, and `fetch` says that its block keeps it",
        "128:37: the block of `fetch` can change `cache` where the block is left, and `fetch` says that its block keeps it",
        "149:6: cannot prove `cache->keys = []`"
      ],
      <<~PARFE
        class Missing < StandardError
        end
        class Cache
          model keys :: seq⟨Symbol⟩
          model hits :: Integer
          model keys = @keys
          model hits = @hits
          let @keys :: own Array⟨Symbol⟩
          var @hits :: Integer
          def initialize → void
            ensures keys′ = [] ∧ hits′ = 0
            @keys = new Array⟨Symbol⟩()
            @hits = 0
          end
          def add(key :: Symbol) → void
            modifies keys
            ensures keys′ = keys + [key]
            @keys << key
          end
          def fetch(key :: Symbol, &blk :: λ() → Integer) → Integer
            modifies keys, hits
            blk keeps self
            blk leaves ensures keys′ = keys
            ensures keys′ = keys + [key]
            @hits += 1
            let value = yield
            @keys << key
            value
          end
          def eager(key :: Symbol, &blk :: λ() → Integer) → Integer
            modifies keys
            blk keeps self
            blk leaves ensures keys′ = keys
            @keys << key
            let value = yield
            value
          end
          # The first call can have returned where the block leaves the second
          def twice(key :: Symbol, &blk :: λ() → Integer) → Integer
            modifies keys, hits
            blk keeps self
            blk leaves ensures keys ⊑ keys′
            fetch(key, &blk) + fetch(key, &blk)
          end
          def silent(key :: Symbol, &blk :: λ() → Integer) → Integer
            modifies keys, hits
            blk keeps self
            fetch(key, &blk)
          end
          # The `ensure` clause runs before the method is left
          def counted(&blk :: λ() → void) → void
            modifies hits
            blk leaves ensures hits′ = 0
            begin
              yield
            ensure
              @hits = 0
            end
          end
          overridable def loose(&blk :: λ() → void) → void
            nil
          end
        end
        class Loose < Cache
          override def loose(&blk :: λ() → void) → void
            blk leaves ensures hits′ = hits
            nil
          end
        end
        class Made
          def initialize(&blk :: λ() → void) → void
            blk leaves ensures true
            yield
          end
        end
        class Wrong
          def first(&blk :: λ() → void) → void
            block leaves ensures true
            nil
          end
          def second(escaping &blk :: λ() → void) → void
            blk leaves ensures true
            nil
          end
          def third → void
            blk leaves ensures true
            nil
          end
        end
        class Use
          def self.rescued → void
            let cache = new Cache()
            begin
              cache.fetch(:a) { raise new Missing() }
              assert cache->keys = [:a]
            rescue Missing
              assert cache->keys = []
              assert cache->hits = 0
            end
          end
          def self.broken → void
            let cache = new Cache()
            cache.fetch(:a) { break 1 }
            assert cache->keys = [] ∨ cache->keys = [:a]
            assert cache->keys = []
          end
          def self.returned(cache :: Cache) → void
            modifies cache
            ensures cache->keys ⊑ cache->keys′
            cache.fetch(:a) { return }
          end
          def self.returned_wrong(cache :: Cache) → void
            modifies cache
            ensures cache->hits′ = cache->hits
            cache.counted { return }
          end
          def self.changed(cache :: Cache) → void
            modifies cache
            cache.fetch(:a) { cache.add(:b); return }
          end
          def self.changed_break(cache :: Cache) → void
            modifies cache
            cache.fetch(:a) { cache.add(:b); break 1 }
          end
          def self.changed_raise(cache :: Cache) → void
            raises Missing
            modifies cache
            cache.fetch(:a) { cache.add(:b); raise new Missing() }
          end
          # A `break` of a loop in the block does not leave it
          def self.loops(cache :: Cache) → void
            modifies cache
            cache.fetch(:a) { [1].each { |x| break }; 3 }
          end
          def self.given → void
            let cache = new Cache()
            begin
              cache.counted { raise new Missing() }
            rescue Missing
              assert cache->hits = 0
            end
          end
          def self.nested → void
            let cache = new Cache()
            begin
              cache.twice(:a) { raise new Missing() }
            rescue Missing
              assert [] ⊑ cache->keys
              assert cache->keys = []
            end
          end
        end
      PARFE
    )
  end

  # Where the block of a method leaves it, an `ensure` clause does not know that the block has kept what `blk keeps`
  # says, which the callers show of the rounds that end, unless the method says `blk leaves`, and the method that the
  # block is given to has changed what it changes. The block of a receiver of a union keeps what each method says.
  def test_blocks_that_leave_what_they_keep
    assert_errors(
      [
        "26:6: cannot prove `count = 0`, where the `ensure` clause runs after the block of the method leaves it in line 24, when count = 3",
        "37:6: cannot prove `count = 0`, where the `ensure` clause runs after the block of the method leaves it in line 35, when count = 1",
        "82:11: the block of `each` can change `u` at the end of the block, and `each` says that its block keeps it"
      ],
      <<~PARFE
        class C
          model count :: Integer
          model count = @count
          var @count :: Integer
          def initialize → void
            ensures count′ = 0
            @count = 0
          end
          def bump(&blk :: λ() → void) → void
            modifies count
            blk keeps self
            blk leaves ensures count′ = 1
            ensures count′ = 0
            @count = 1
            yield
            @count = 0
          end
          def hold(&blk :: λ() → void) → void
            requires count = 0
            modifies count
            blk keeps self
            begin
              # The block can change the count, and then leave
              yield
            ensure
              assert count = 0
            end
          end
          def outer(&blk :: λ() → void) → void
            requires count = 0
            modifies count
            blk keeps self
            blk leaves ensures count′ = 1
            begin
              bump(&blk)
            ensure
              assert count = 0
            end
          end
          def kept(&blk :: λ() → void) → void
            requires count = 0
            blk keeps self
            blk leaves ensures count′ = 0
            begin
              yield
            ensure
              assert count = 0
            end
          end
        end
        class A
          let @xs :: own Array⟨Integer⟩
          def initialize → void
            @xs = new Array⟨Integer⟩()
          end
          def add → void
            modifies @xs
            @xs << 1
          end
          def each(&blk :: λ(Integer) → void) → void
            yield 1
          end
        end
        class B
          let @xs :: own Array⟨Integer⟩
          def initialize → void
            @xs = new Array⟨Integer⟩()
          end
          def add → void
            modifies @xs
            @xs << 1
          end
          def each(&blk :: λ(Integer) → void) → void
            blk keeps self
            @xs.each { |x| yield x }
          end
        end
        class U
          def run(a :: A, b :: B, c :: bool) → void
            modifies a, b
            let u = c ? a : b
            u.each { |x| b.add }
          end
        end
      PARFE
    )
  end

  # A method without a body says it too, one of `extern`, which the proofs trust, and one of an interface, whose
  # implementations need not say it
  def test_blocks_that_leave_methods_without_bodies
    assert_errors(
      [
        "32:6: cannot prove `b->items = []`",
        "11:25: `result` is only in `ensures`",
        "17:23: `bar` is not a parameter or a variable"
      ],
      <<~PARFE
        class Missing < StandardError
        end
        extern
          class Box
            model items :: seq⟨Integer⟩
            def initialize → void
              ensures items′ = []
            def fill(&blk :: λ() → void) → void
              modifies items
              blk leaves ensures items′ = items + [1]
              blk leaves ensures result = 3 ∧ foo
          end
        end
        interface Each
          abstract def each(&blk :: λ() → void) → void
            blk keeps self
            blk leaves ensures bar = 1
        end
        class Good
          implements Each
          def each(&blk :: λ() → void) → void
            blk keeps self
          end
        end
        class C
          def self.main → void
            let b = new Box()
            begin
              b.fill { raise new Missing() }
            rescue Missing
              assert b->items = [1]
              assert b->items = []
            end
          end
        end
      PARFE
    )
  end

  # The state of the exceptions of a block goes through a call of the core too, which changes only its receiver
  def test_rescue_of_exceptions_of_blocks
    assert_errors(
      [
        "18:6: cannot prove `xs.size = 0`, when xs.size = 1"
      ],
      <<~PARFE
        class Bad < StandardError
        end
        class Use
          def self.find(xs :: Array⟨Integer⟩) → void
            var i = 0
            begin
              i = 1
              xs.each { |x| raise new Bad() if x < 0 }
              i = 2
            rescue Bad
              assert i = 1
            end
            let log = [1].dup
            begin
              log.each { |x| raise new Bad() }
            rescue Bad
              assert log.size = 1
              assert xs.size = 0
            end
          end
        end
      PARFE
    )
  end

  # A method says what its block does not change each time it is called, `blk keeps self, xs`, which the block of a
  # call shows where each round ends and at `next`, and which the method knows after `yield`. `each` of `Array` keeps
  # the array, as it reads its size again in each round.
  def test_blocks_that_keep_objects
    assert_errors(
      [
        "76:4: the block of `first` is `blk`: write `blk keeps`",
        "80:14: `ys` is not a parameter of `second`, and `blk` keeps `self` and the parameters",
        "80:22: `blk` keeps `xs` once",
        "84:4: `blk` escapes, and changes only the objects that it creates, so it keeps every other",
        "88:4: `fourth` takes no block, which `blk keeps` is of",
        "26:16: the block of `each` can change `@items` at the end of the block, and `each` says that its block keeps it: it calls the block of `loose`, which keeps what `loose` says, as `blk keeps self`",
        "30:17: `blk` is given to `Array#each`, whose block keeps `@items`, and `loose_given` does not say that `blk` keeps it",
        "50:9: the block of `each` can change `self` at the end of the block, and `each` says that its block keeps it",
        "63:4: `blk` is given to `Bag#each`, whose block keeps `self`, and `each` does not say that `blk` keeps it",
        "68:15: `loose` is not compatible with `Bag#loose`: its block keeps `self`, which the block of the parent does not",
        "95:12: the block of `each` can change `xs` at the end of the block, and `each` says that its block keeps it",
        "109:8: the block of `each` can change `xs` at `next`, and `each` says that its block keeps it",
        "116:27: the block of `map` can change `xs.each_with_index` at the end of the block, and `map` says that its block keeps it",
        "146:14: the block of `each` can change `xs` at the end of the block, and `each` says that its block keeps it",
        "179:10: the block of `each` can change `xs` at `next`, and `each` says that its block keeps it",
        "174:6: the block of `each` can change `xs` at the end of the loop, and `each` says that its block keeps it"
      ],
      <<~PARFE
        class Bag
          let @items :: own Array⟨Integer⟩
          var @count :: Integer

          def initialize → void
            @items = new Array⟨Integer⟩()
            @count = 0
          end

          overridable def each(&blk :: λ(Integer) → void) → void
            blk keeps self
            @items.each { |item| yield item }
          end

          def each_given(&blk :: λ(Integer) → void) → void
            blk keeps self
            @items.each(&blk)
          end

          def each_called(&blk :: λ(Integer) → void) → void
            blk keeps self
            @items.each { |item| blk.call(item) }
          end

          overridable def loose(&blk :: λ(Integer) → void) → void
            @items.each { |item| yield item }
          end

          def loose_given(&blk :: λ(Integer) → void) → void
            @items.each(&blk)
          end

          def count_items → Integer
            modifies @count
            var sum = 0
            @items.each do |item|
              @count += 1
              sum += item
            end
            sum
          end

          def add(item :: Integer) → void
            modifies self
            @items << item
          end

          def twice → void
            modifies self
            each { |item| add(item) }
          end
        end

        class Sub < Bag
          override def each(&blk :: λ(Integer) → void) → void
            blk keeps self
            super()
          end
        end

        class Careless < Bag
          override def each(&blk :: λ(Integer) → void) → void
            super()
          end
        end

        class Strict < Bag
          override def loose(&blk :: λ(Integer) → void) → void
            blk keeps self
            nil
          end
        end

        class Wrong
          def first(&blk :: λ(Integer) → void) → void
            block keeps self
          end

          def second(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
            blk keeps ys, xs, xs
          end

          def third(escaping &blk :: λ(Integer) → void) → void
            blk keeps self
          end

          def fourth → void
            blk keeps self
          end
        end

        class Use
          def self.copy(xs :: Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
            modifies log
            xs.each { |x| log << x }
          end

          def self.copy_apart(xs :: Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
            requires xs ≠ log
            modifies log
            xs.each { |x| log << x }
          end

          def self.grow(xs :: Array⟨Integer⟩) → void
            modifies xs
            xs.each do |x|
              if x > 0
                xs << x
                next
              end
            end
          end

          def self.indexed(xs :: Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
            modifies log
            xs.each_with_index.map { |x, i| log << x }
          end

          def self.bags(bag :: Bag, log :: Array⟨Integer⟩) → void
            modifies bag, log
            bag.each { |x| log << x }
          end

          # The inner call keeps `xs`, as each of its rounds does, so the outer round keeps it too
          def self.nested(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
            let log = new Array⟨Integer⟩()
            xs.each do |x|
              xs.each { |y| log << y }
            end
            log
          end

          # The inner block keeps what the outer one keeps too
          def self.apart(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → Array⟨Integer⟩
            let log = new Array⟨Integer⟩()
            xs.each do |x|
              ys.each { |y| log << y }
            end
            log
          end

          def self.inner_grows(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
            requires xs ≠ ys
            modifies xs
            xs.each do |x|
              ys.each { |y| xs << y }
            end
          end

          # A frozen array does not change
          def self.frozen(xs :: frozen Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
            modifies log
            xs.each { |x| log << x }
          end

          # A loop in the block keeps what the block keeps
          def self.loops(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
            let log = new Array⟨Integer⟩()
            xs.each do |x|
              var i = 0
              while i < 3
                decreases 3 - i
                log << i
                i += 1
              end
            end
            log
          end

          def self.loop_grows(xs :: Array⟨Integer⟩) → void
            modifies xs
            xs.each do |x|
              var i = 0
              while i < 3
                decreases 3 - i
                i += 1
                if i == 2
                  xs << i
                  next
                end
                xs << i
              end
            end
          end
        end
      PARFE
    )
  end

  # The methods of `extern` that call the methods of the values that they are given, as `calls` says, and the syntax
  # that calls them, as `"#{x}"`, `when x`, and a key of a hash literal: a group of methods that call each other through
  # them needs `decreases`
  def test_core_methods_that_call_back
    assert_errors(
      [
        "124:20: `nothing` is not a parameter or a variable",
        "130:4: `calls` is written of the methods of `extern`, whose bodies are not read",
        "21:4: `decreases self` of `hash` does not decrease at the call `[self].hash`, which can run `Tree#hash`",
        "27:15: `Box#to_s` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "32:15: `Box#==` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "37:15: `Box#hash` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "47:15: `Num#==` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "67:15: `Sorted#==` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "54:15: `Hashed#eql?` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "61:6: `Sorted#<=>` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "77:15: `Sorted#to_s` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "83:6: `Keyed#<=>` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "112:15: `Shown#to_s` calls itself through `Writer#show`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ],
      <<~'PARFE'
        data Tree(label :: Symbol, left :: Tree?)
          # `"#{l}"` calls `to_s` of the field, which is smaller
          override def to_s → frozen String
            decreases self
            let l = left
            if l
              "#{l}"
            else
              ""
            end
          end

          # `inspect` of an array calls `inspect` of its elements
          override def inspect → frozen String
            decreases self
            [left].inspect
          end

          override def hash → Integer
            decreases self
            [self].hash
          end
        end

        class Box
          # `join` calls `to_s` of the elements
          override def to_s → frozen String
            [self].join(",")
          end

          # A `data` compares its fields
          override def ==(other :: unknown) → bool
            new Pair(left: self, right: 1) == other
          end

          # A key of a hash literal
          override def hash → Integer
            { self => 1 }.size
          end
        end

        data Pair(left :: Box, right :: Integer)
        end

        class Num
          # A number is `==` to another object where that object is `==` to it, which can be any
          override def ==(other :: unknown) → bool
            1 == other
          end
        end

        class Hashed
          # `key?` calls `hash` and `eql?` of the key
          override def eql?(other :: unknown) → bool
            let found = new Hash⟨Hashed, Integer⟩()
            found.key?(self)
          end
        end

        class Sorted
          def <=>(other :: Sorted) → Integer
            [self, other].sort
            0
          end

          # `when x` calls `x === subject`, which is `==`
          override def ==(other :: unknown) → bool
            case other
            when self
              true
            else
              false
            end
          end

          # An array of arrays joins them
          override def to_s → frozen String
            [[self]].join(",")
          end
        end

        class Keyed
          def <=>(other :: Keyed) → Integer
            [1, 2].sort_by { |x| x }
            [self].sort_by { |x| 0 }
            [other].max_by { |x| x }
            0
          end
        end

        class Fine
          # Integers, symbols, and strings do not call the methods of the program
          override def to_s → frozen String
            [:a, 1].join(",") + "#{:a}#{1}" + format("%s", 1)
          end
        end

        class Writer
          def show(n :: Integer) → String
            decreases n
            format("%s", new Shown(n))
          end
        end

        class Shown
          def initialize(n :: Integer) → void
            @n = n
          end

          let @n :: Integer

          override def to_s → view String
            if @n > 0
              new Writer().show(@n - 1)
            else
              ""
            end
          end
        end

        extern
          class Bag
            def joined → frozen String
              calls to_s of nothing
          end
        end

        class Program
          def run → void
            calls to_s of self
          end
        end
      PARFE
    )
  end

  # nil, a boolean, and a literal are of classes of the core, whose `==` and `hash` are not those of the classes of
  # the program: a method that compares or hashes them does not call itself through one
  def test_values_of_core_classes_run_the_methods_of_their_classes
    assert_errors(
      [],
      <<~'PARFE'
        data Param(name :: Symbol, variance :: :invariant | :covariant, unchecked :: bool, note :: nil, level :: 1 | 2)
          override def ==(other :: unknown) → bool
            case other
            when Param
              name == other.name &&
                variance == other.variance &&
                unchecked == other.unchecked &&
                note == other.note &&
                level == other.level
            else
              false
            end
          end

          override def hash → Integer
            name.hash ^ variance.hash ^ unchecked.hash ^ note.hash ^ level.hash
          end
        end
      PARFE
    )
  end

  # inspect of Object calls inspect of the instance variables, == of a string calls == of an object with to_str,
  # a range calls succ, <=>, ==, and inspect of its values, and an exception calls to_s of itself: a cycle through them needs decreases,
  # and each of a range of objects of the program may not end
  def test_more_core_methods_that_call_back
    assert_errors(
      [
        "11:17: `each` of `Range⟨N⟩` calls `succ` of `N` until it reaches the end, which is not known to come, or say `diverges` of `succ`",
        "79:6: `each` of `Range⟨E⟩` calls `succ` of `E` until it reaches the end, which is not known to come, or say `diverges` of `many`",
        "10:6: `N#succ` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "20:15: `N#==` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "41:15: `Item#inspect` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "53:15: `Named#==` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "67:15: `Failed#to_s` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ],
      <<~PARFE
        class N
          let @v :: Integer
          attr_reader :v

          def initialize(v :: Integer) → void
            @v = v
          end

          # `each` of a range calls `succ` of its elements
          def succ → N
            (self..self).each { |x| x }
            new N(@v + 1)
          end

          def <=>(other :: N) → Integer
            @v <=> other.v
          end

          # `==` of a range calls `==` of its ends
          override def ==(other :: unknown) → bool
            (self..self) == (self..self)
          end
        end

        class Holder
          let @item :: Item

          def initialize(item :: Item) → void
            @item = item
          end
        end

        class Item
          var @holder :: Holder?

          def initialize → void
            @holder = nil
          end

          # `inspect` of `Object` calls `inspect` of the instance variables
          override def inspect → view String
            let holder = @holder
            holder ? holder.inspect : "item"
          end
        end

        class Named
          def to_str → frozen String
            "x"
          end

          # `==` of a string calls `==` of an object with `to_str`
          override def ==(other :: unknown) → bool
            "x" == self
          end
        end

        class Plain
          # Not of an object without `to_str`
          override def ==(other :: unknown) → bool
            "x" == other
          end
        end

        class Failed < StandardError
          # `inspect` of an exception calls `to_s`
          override def to_s → view String
            inspect
          end
        end

        class Counting
          def ints → Integer
            (1..3).each { |i| i }
            ("a".."c").map { |s| s }.size
          end

          def many⟨E⟩(r :: Range⟨E⟩) → void
            r.each { |x| x }
          end

          # A method that may not end can
          def walk(r :: Range⟨N⟩) → void
            diverges
            r.each { |x| x }
          end

          def endless(n :: Integer) → bool
            (1..n).include?(2)
          end
        end
      PARFE
    )
  end

  # `each` and `map` of a range without an end, whose type argument has nil, do not end.
  def test_ranges_without_an_end
    assert_errors(
      [
        "9:10: `each` of a range without an end does not end: give it an end that is not nil, or say `diverges` of `endless`",
        "13:11: `each` of a range without an end does not end: give it an end that is not nil, or say `diverges` of `maybe`"
      ],
      <<~PARFE
        class Ranges
          def self.slices(xs :: Array⟨Integer⟩) → Array⟨Integer⟩?
            let rest = xs[1..]
            let some = xs[1..2]
            rest
          end

          def self.endless → void
            (1..).each { |x| x.to_s }
          end

          def self.maybe(n :: Integer?) → void
            (1..n).each { |x| x.to_s }
          end

          def self.bounded(n :: Integer) → Array⟨Integer⟩
            (1..n).each { |x| x.to_s }
            let r = (0...n)
            r.map { |x| x + 1 }
          end

          def self.later → void
            diverges
            (1..).each { |x| x.to_s }
          end
        end

        (1..).each { |x| puts x }
      PARFE
    )
  end

  # The walk of the names of RBS through the aliases of modules, with fuel: a lemma proved by induction over measures
  # that call each other, and a loop whose rounds a lemma proves
  def test_lemmas_of_walks
    assert_errors(
      ["98:6: the loop invariant `same(walk(names, aliases, start->elements, rest->elements.first(i), fuel), res(true, current->elements))` does not hold at the end of the loop, when i = 2, fuel = 3, same(walk(names, aliases, start->elements, rest->elements.first(i), fuel), res(true, current->elements)) = false"],
      <<~PARFE
        model data renamed(name :: seq⟨Symbol⟩, old :: seq⟨Symbol⟩)


        # The module that a walk reaches, or none
        model data res(found :: bool, path :: seq⟨Symbol⟩)


        measure declared_from(names :: seq⟨seq⟨Symbol⟩⟩, k :: Integer, p :: seq⟨Symbol⟩) → bool ≜
          if k < 0 ∨ k ≥ names.size then false else names[k] = p ∨ declared_from(names, k + 1, p)
          decreases names.size - k

        measure alias_index(aliases :: seq⟨renamed⟩, k :: Integer, p :: seq⟨Symbol⟩) → Integer ≜
          if k < 0 ∨ k ≥ aliases.size then -1 else (if aliases[k].name = p then k else alias_index(aliases, k + 1, p))
          decreases aliases.size - k

        measure denote(names :: seq⟨seq⟨Symbol⟩⟩, aliases :: seq⟨renamed⟩, p :: seq⟨Symbol⟩, fuel :: Integer) → res ≜
          if declared_from(names, 0, p) then res(true, p) else (if alias_index(aliases, 0, p) < 0 ∨ fuel ≤ 0 then res(false, []) else walk(names, aliases, [], aliases[alias_index(aliases, 0, p)].old, fuel - 1))
          decreases fuel, 0

        measure walk(names :: seq⟨seq⟨Symbol⟩⟩, aliases :: seq⟨renamed⟩, cur :: seq⟨Symbol⟩, rest :: seq⟨Symbol⟩, fuel :: Integer) → res ≜
          if rest = [] then res(true, cur) else (if denote(names, aliases, cur + rest.first(1), fuel).found then walk(names, aliases, denote(names, aliases, cur + rest.first(1), fuel).path, rest.last(rest.size - 1), fuel) else res(false, []))
          decreases fuel, rest.size + 1

        measure step(names :: seq⟨seq⟨Symbol⟩⟩, aliases :: seq⟨renamed⟩, r :: res, x :: Symbol, fuel :: Integer) → res ≜
          if r.found then denote(names, aliases, r.path + [x], fuel) else res(false, [])

        # The same module, or none of both
        measure same(r :: res, t :: res) → bool ≜ r.found = t.found ∧ (r.found ⇒ r.path = t.path)

        # One name more after a walk is one step more, by induction on the names
        lemma walk_snoc: ∀ names :: seq⟨seq⟨Symbol⟩⟩, aliases :: seq⟨renamed⟩, c, s :: seq⟨Symbol⟩,
            x :: Symbol, f :: Integer.
          same(
            walk(names, aliases, c, s + [x], f),
            step(names, aliases, walk(names, aliases, c, s, f), x, f)
          )
          decreases s.size
          if s ≠ [] ∧ denote(names, aliases, c + s.first(1), f).found
            assert same(walk(names, aliases, denote(names, aliases, c + s.first(1), f).path, s.last(s.size - 1) + [x], f), step(names, aliases, walk(names, aliases, denote(names, aliases, c + s.first(1), f).path, s.last(s.size - 1), f), x, f)) by walk_snoc(names, aliases, denote(names, aliases, c + s.first(1), f).path, s.last(s.size - 1), x, f)
          end
          show same(walk(names, aliases, c, s + [x], f), step(names, aliases, walk(names, aliases, c, s, f), x, f))
        end

        # One round of the loop of `resolve`
        lemma round: ∀ names :: seq⟨seq⟨Symbol⟩⟩, aliases :: seq⟨renamed⟩,
            start, rest, current, found :: seq⟨Symbol⟩, i, fuel :: Integer.
          0 ≤ i < rest.size ∧
          same(walk(names, aliases, start, rest.first(i), fuel), res(true, current)) ∧
          denote(names, aliases, current + [rest[i]], fuel).found ∧
          found = denote(names, aliases, current + [rest[i]], fuel).path ⇒
            same(walk(names, aliases, start, rest.first(i + 1), fuel), res(true, found))
          assert same(walk(names, aliases, start, rest.first(i) + [rest[i]], fuel), step(names, aliases, walk(names, aliases, start, rest.first(i), fuel), rest[i], fuel)) by walk_snoc(names, aliases, start, rest.first(i), rest[i], fuel)
          assert rest.first(i + 1) = rest.first(i) + [rest[i]]
          show same(walk(names, aliases, start, rest.first(i + 1), fuel), res(true, found))
        end

        # The modules `A` and `A::B`, and `C` for `A`
        measure names → seq⟨seq⟨Symbol⟩⟩ ≜ [[:A], [:A, :B]]

        measure aliases → seq⟨renamed⟩ ≜ [renamed([:C], [:A])]

        measure fuel → Integer ≜ 3

        extern class Table
          # The module of one name more after a module
          def lookup(current :: Array⟨Symbol⟩, x :: Symbol) → fresh Array⟨Symbol⟩?
            ensures result ≠ nil ⇔ denote(names, aliases, current->elements + [x], fuel).found
            ensures result ≠ nil ⇒ result->elements = denote(names, aliases, current->elements + [x], fuel).path
        end

        class Walker
          def resolve(table :: Table, start :: Array⟨Symbol⟩, rest :: Array⟨Symbol⟩) → Array⟨Symbol⟩?
            ensures result ≠ nil ⇒ same(walk(names, aliases, start->elements, rest->elements, fuel), res(true, result->elements))
            var current = start
            var i = 0
            while i < rest.size
              invariant 0 ≤ i ≤ rest.size
              invariant same(walk(names, aliases, start->elements, rest->elements.first(i), fuel), res(true, current->elements))
              decreases rest.size - i
              let found = table.lookup(current, rest.fetch(i))
              if found.nil?
                return nil
              end
              assert same(walk(names, aliases, start->elements, rest->elements.first(i + 1), fuel), res(true, found->elements)) by round(names, aliases, start->elements, rest->elements, current->elements, found->elements, i, fuel)
              current = found
              i = i + 1
            end
            current
          end

          # The round of the loop is not proved without the lemma
          def without_lemma(table :: Table, start :: Array⟨Symbol⟩, rest :: Array⟨Symbol⟩) → Array⟨Symbol⟩?
            ensures result ≠ nil ⇒ same(walk(names, aliases, start->elements, rest->elements, fuel), res(true, result->elements))
            var current = start
            var i = 0
            while i < rest.size
              invariant 0 ≤ i ≤ rest.size
              invariant same(walk(names, aliases, start->elements, rest->elements.first(i), fuel), res(true, current->elements))
              decreases rest.size - i
              let found = table.lookup(current, rest.fetch(i))
              if found.nil?
                return nil
              end
              current = found
              i = i + 1
            end
            current
          end
        end
      PARFE
    )
  end

  # A least predicate holds of what its rules derive: a proof has the formula of its rules of the arguments of the
  # calls, as of a measure, without `decreases`
  def test_least_predicates
    assert_errors(
      [
        "18:6: the proof of `wrong` does not show `n ∈ d`, when means(d, a, n, t) = true",
        "32:6: the proof of `six` does not show `even(6)`, when even(6) = false",
        "45:4: the postcondition `even(result)` of `odd` does not hold, when result = 1, even(result) = false",
        "60:4: a least predicate is declared at the top of a file, or in the body of a module or a class"
      ],
      <<~PARFE
        # The names that mean a declared name, through aliases
        least predicate means(d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol, t :: Symbol)
          | n ∈ d ⟹ means(d, a, n, n)
          | n ∈ a ∧ means(d, a, a[n], t) ⟹ means(d, a, n, t)

        lemma declared_means: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol.
          n ∈ d ⇒ means(d, a, n, n)
        end

        lemma through_alias: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩.
          a = {:B => :A} ∧ d = {:A} ⇒ means(d, a, :B, :A)
        end

        lemma declared_or_alias: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n, t :: Symbol.
          means(d, a, n, t) ∧ n ∉ d ⇒ n ∈ a
        end

        lemma wrong: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n, t :: Symbol.
          means(d, a, n, t) ⇒ n ∈ d
        end

        least predicate even(n :: Integer)
          | even(0)
          | even(n) ⟹ even(n + 2)

        lemma four: even(4)
          assert even(2)
          show even(4)
        end

        # A proof has the rules of the calls that its facts and its goal write, and of the calls in their formulas
        lemma six: even(6)
        end

        class Steps
          def step(n :: Integer) → Integer
            requires even(n)
            ensures even(result)
            n + 2
          end

          def odd(n :: Integer) → Integer
            requires even(n)
            ensures even(result)
            n + 1
          end

          def count(limit :: Integer) → Integer
            ensures even(result)
            var i = 0
            while i < limit
              invariant even(i)
              decreases limit - i
              i = i + 2
            end
            i
          end

          def inside → void
            least predicate inside(n :: Integer)
              | inside(0)
          end
        end
      PARFE
    )
  end

  # The conclusion of a rule has variables and the shapes of the arguments, and its premises read the predicates of its
  # group where they hold
  def test_rules_of_least_predicates
    assert_errors(
      [
        "23:6: the proof of `inner` does not show `full = [:h]`, when found(known, [[:A]], :h, full) = true",
        "47:6: a rule of `negated` reads `negated` where it does not hold, as under `¬` or on the left of `⇒`: a rule derives what holds from what holds",
        "48:5: a rule of `negated` reads `negated` where it does not hold, as under `¬` or on the left of `⇒`: a rule derives what holds from what holds",
        "49:5: a rule of `negated` reads `negated` in `⇔` or in the condition of `if`, where it holds and does not: a rule derives what holds from what holds",
        "50:8: a rule of `negated` reads `negated` in `⇔` or in the condition of `if`, where it holds and does not: a rule derives what holds from what holds",
        "51:5: a rule of `negated` reads `negated` in a term: a rule derives what holds from what holds",
        "55:19: `k` is not a variable of the rule, which are the names of its conclusion and of the equations of its premises, as `full` of `placed(n) = full`: a name that only a premise reads, which would be a witness, is not supported yet",
        "60:16: `mixed` and `size_of` call each other: a least predicate or function and a measure do not call each other",
        "64:18: `all_of` reads `all_of` in a quantifier, a sum, or a comprehension, which is not supported yet",
        "67:4: `arity` takes 1 argument"
      ],
      <<~PARFE
        model data qualified(namespace :: seq⟨Symbol⟩, name :: Symbol)


        # A context, outermost first, finds a name where it is declared, innermost first
        least predicate found(known :: set⟨seq⟨Symbol⟩⟩, ctx :: seq⟨seq⟨Symbol⟩⟩, head :: Symbol, full :: seq⟨Symbol⟩)
          | [head] ∈ known ⟹ found(known, [], head, [head])
          | m + [head] ∈ known ⟹ found(known, ctx + [m], head, m + [head])
          | m + [head] ∉ known ∧ found(known, ctx, head, full) ⟹ found(known, ctx + [m], head, full)

        lemma innermost: ∀ known :: set⟨seq⟨Symbol⟩⟩.
          [:A, :h] ∈ known ∧ [:h] ∈ known ⇒
            found(known, [[:A]], :h, [:A, :h]) ∧ found(known, [], :h, [:h])
        end

        lemma outer: ∀ known :: set⟨seq⟨Symbol⟩⟩.
          [:A, :h] ∉ known ∧ [:h] ∈ known ⇒ found(known, [[:A]], :h, [:h])
        end

        lemma not_inner: ∀ known :: set⟨seq⟨Symbol⟩⟩, full :: seq⟨Symbol⟩.
          found(known, [[:A]], :h, full) ∧ [:A, :h] ∉ known ⇒ full = [:h]
        end

        lemma inner: ∀ known :: set⟨seq⟨Symbol⟩⟩, full :: seq⟨Symbol⟩.
          found(known, [[:A]], :h, full) ⇒ full = [:h]
        end

        least predicate first(s :: seq⟨Integer⟩)
          | first([0] + s)
          | first(s) ⟹ first([x] + s)

        lemma second: first([1, 0]) ∧ ¬first([])
        end

        least predicate placed(n :: qualified, ns :: seq⟨Symbol⟩)
          | placed(qualified(ns, x), ns)

        lemma placed_of: ∀ n :: qualified. placed(n, n.namespace)
        end

        least predicate same(a :: Integer, b :: Integer)
          | same(a, a)

        lemma same_of: ∀ a, b :: Integer. same(a, b) ⇒ a = b
        end

        least predicate negated(n :: Integer)
          | ¬negated(n - 1) ⟹ negated(n)
          | (negated(n + 1) ⇒ n > 0) ⟹ negated(n)
          | (negated(n + 1) ⇔ n > 0) ⟹ negated(n)
          | (if negated(n + 1) then n > 0 else n < 0) ⟹ negated(n)
          | [negated(n + 1)] = [true] ⟹ negated(n)
          | negated(n + 1) ∨ (n > 0 ⇒ negated(n + 2)) ⟹ negated(n)

        least predicate witness(n :: Integer)
          | witness(n) ∧ k > 0 ⟹ witness(n)

        measure size_of(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else size_of(n - 1) + (if mixed(n) then 1 else 0)
          decreases n

        least predicate mixed(n :: Integer)
          | size_of(n) > 0 ⟹ mixed(n)

        least predicate all_of(s :: seq⟨Integer⟩, n :: Integer)
          | (∀ x ∈ s. all_of(s, x)) ⟹ all_of(s, n)

        least predicate arity(n :: Integer)
          | arity(n, n)
      PARFE
    )
  end

  # A least function is the value that its rules derive of the arguments, or nil of the arguments that they do not
  # derive, and two of its rules do not give it two values of the same arguments
  def test_least_functions
    assert_errors(
      [
        "37:12: the preconditions of `unshown` do not show that `means(d, a, n)` has a value, whose derivation `decreases` is, when means(d, a, n) = nil",
        "39:4: `decreases means(d, a, n)` of `unshown` does not decrease at `by unshown(d, a, a[n])`",
        "41:2: cannot prove `n ∈ d`",
        "61:6: the proof of `three` does not show `size([3, 4, 5]) = 3`, when size([3, 4, 5]) = nil",
        "66:2: this rule and the one on line 65 can give `overlapping` two values of the same arguments",
        "68:39: `total` is nil of the arguments that its rules do not derive, so its type is one with nil, as `Integer?`",
        "72:16: `symbol` is `Integer | nil`, and the value of the rule is `:a`",
        "75:35: `k` is not a variable of the rule, which are the names of its conclusion and of the equations of its premises, as `full` of `placed(n) = full`",
        "95:4: the postcondition `result ≠ nil ⇒ result = means(d->elements, a->entries, n)` of `declared_only` does not hold"
      ],
      <<~PARFE
        # What a name means, through aliases
        least function means(d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol) → Symbol?
          | n ∈ d ⟹ means(d, a, n) = n
          | n ∉ d ∧ n ∈ a ⟹ means(d, a, n) = means(d, a, a[n])

        lemma declared: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩. :A ∈ d ⇒ means(d, a, :A) = :A
        end

        lemma through: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩.
          d = {:A} ∧ a = {:B => :A} ⇒ means(d, a, :B) = :A ∧ means(d, a, :C) = nil
        end

        # The name that a name means is declared
        lemma in_declared: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol.
          means(d, a, n) ≠ nil ⇒ means(d, a, n) ∈ d
          decreases means(d, a, n)
          if n ∉ d ∧ n ∈ a
            assert means(d, a, a[n]) ∈ d by in_declared(d, a, a[n])
            show means(d, a, n) = means(d, a, a[n]) ∧ means(d, a, a[n]) ∈ d
          else
            show means(d, a, n) = n ∧ n ∈ d
          end
        end

        # A cycle of two aliases means nothing
        lemma cycle: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol.
          d = ∅ ∧ a = {:A => :B, :B => :A} ∧ means(d, a, n) ≠ nil ⇒ false
          decreases means(d, a, n)
          if n ∈ a
            show false by cycle(d, a, a[n])
          else
            show false
          end
        end

        lemma unshown: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol. n ∈ d
          decreases means(d, a, n)
          if n ∈ a
            assert a[n] ∈ d by unshown(d, a, a[n])
          end
          show n ∈ d
        end

        # A premise that a call has a value, and an equation that names it
        least predicate reaches(d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol)
          | means(d, a, n) = t ∧ t ≠ nil ⟹ reaches(d, a, n)

        lemma reaches_declared: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩.
          :A ∈ d ⇒ reaches(d, a, :A)
        end

        least function size(s :: seq⟨Integer⟩) → Integer?
          | size([]) = 0
          | size(s + [x]) = size(s) + 1

        lemma two: size([3, 4]) = 2
          assert size([3]) = 1
          show size([3, 4]) = 2
        end

        lemma three: size([3, 4, 5]) = 3
        end

        least function overlapping(d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol) → Symbol?
          | n ∈ d ⟹ overlapping(d, a, n) = n
          | n ∈ a ⟹ overlapping(d, a, n) = overlapping(d, a, a[n])

        least function total(n :: Integer) → Integer
          | total(0) = 1

        least function symbol(n :: Integer) → Integer?
          | symbol(n) = :a

        least function witness(n :: Integer) → Integer?
          | size([n]) = 1 ⟹ witness(n) = k

        class Resolver
          def resolve(d :: Set⟨Symbol⟩, a :: Hash⟨Symbol, Symbol⟩, n :: Symbol) → Symbol?
            ensures result ≠ nil ⇒ result = means(d->elements, a->entries, n)
            if d.include?(n)
              n
            else
              let old = a[n]
              if old != nil && d.include?(old)
                old
              else
                nil
              end
            end
          end

          def declared_only(d :: Set⟨Symbol⟩, a :: Hash⟨Symbol, Symbol⟩, n :: Symbol) → Symbol?
            ensures result ≠ nil ⇒ result = means(d->elements, a->entries, n)
            let old = a[n]
            if old != nil && d.include?(old)
              old
            else
              nil
            end
          end
        end
      PARFE
    )
  end

  # Least functions that call each other: where a name is, with its namespace resolved, and what it means
  def test_least_functions_that_call_each_other
    assert_errors(
      [
        "27:6: the proof of `deeper` does not show `means(d, a, qualified([], :C), []) = [:A]`",
        "43:2: this rule and the one on line 42 can give `first` two values of the same arguments"
      ],
      <<~PARFE
        model data qualified(namespace :: seq⟨Symbol⟩, name :: Symbol)


        model data renamed(old :: qualified, context :: seq⟨seq⟨Symbol⟩⟩)


        least function placed(d :: set⟨seq⟨Symbol⟩⟩, a :: map⟨seq⟨Symbol⟩, renamed⟩, n :: qualified) → seq⟨Symbol⟩?
          | placed(d, a, qualified([], x)) = [x]
          | means(d, a, qualified(ns, y), []) = m ⟹ placed(d, a, qualified(ns + [y], x)) = m + [x]

        least function means(d :: set⟨seq⟨Symbol⟩⟩, a :: map⟨seq⟨Symbol⟩, renamed⟩, n :: qualified, ctx :: seq⟨seq⟨Symbol⟩⟩) → seq⟨Symbol⟩?
          | placed(d, a, n) = full ∧ full ∈ d ⟹ means(d, a, n, ctx) = full
          | placed(d, a, n) = full ∧ full ∉ d ∧ a[full] = renamed(old, actx) ⟹ means(d, a, n, ctx) = means(d, a, old, actx)

        lemma declared: ∀ d :: set⟨seq⟨Symbol⟩⟩, a :: map⟨seq⟨Symbol⟩, renamed⟩.
          [:A] ∈ d ∧ [:A, :B] ∈ d ⇒ placed(d, a, qualified([:A], :B)) = [:A, :B]
          assert means(d, a, qualified([], :A), []) = [:A]
          show placed(d, a, qualified([:A], :B)) = [:A, :B]
        end

        lemma aliased: ∀ d :: set⟨seq⟨Symbol⟩⟩, a :: map⟨seq⟨Symbol⟩, renamed⟩.
          d = {[:A]} ∧ a = {[:C] => renamed(qualified([], :A), [])} ⇒ means(d, a, qualified([], :C), []) = [:A]
          assert means(d, a, qualified([], :A), []) = [:A]
          show means(d, a, qualified([], :C), []) = [:A]
        end

        lemma deeper: ∀ d :: set⟨seq⟨Symbol⟩⟩, a :: map⟨seq⟨Symbol⟩, renamed⟩.
          d = {[:A]} ∧ a = {[:C] => renamed(qualified([], :A), [])} ⇒ means(d, a, qualified([], :C), []) = [:A]
        end

        lemma result_declared: ∀ d :: set⟨seq⟨Symbol⟩⟩, a :: map⟨seq⟨Symbol⟩, renamed⟩, n :: qualified,
            ctx :: seq⟨seq⟨Symbol⟩⟩.
          means(d, a, n, ctx) ≠ nil ⇒ means(d, a, n, ctx) ∈ d
          decreases means(d, a, n, ctx)
          if placed(d, a, n) ≠ nil ∧ placed(d, a, n) ∉ d ∧ placed(d, a, n) ∈ a
            assert means(d, a, a[placed(d, a, n)].old, a[placed(d, a, n)].context) ∈ d by result_declared(d, a, a[placed(d, a, n)].old, a[placed(d, a, n)].context)
          end
          show means(d, a, n, ctx) ∈ d
        end

        least function first(s :: seq⟨Integer⟩) → Integer?
          | first([x] + s) = x
          | first(s + [x]) = x
      PARFE
    )
  end

  # A quantifier writes calls for the members that it is written for, whose rules a proof has, but not those of the
  # calls in them
  def test_calls_that_quantifiers_write
    assert_errors(
      ["11:6: the proof of `two_up` does not show `∀ x ∈ v. ¬reach(a, a[a[n]], x)`"],
      <<~PARFE
        least predicate reach(a :: map⟨Symbol, Symbol⟩, n :: Symbol, x :: Symbol)
          | n ∈ a ∧ a[n] = x ⟹ reach(a, n, x)
          | n ∈ a ∧ a[n] = m ∧ reach(a, m, x) ⟹ reach(a, n, x)

        # What the next name reaches, the name reaches
        lemma up: ∀ a :: map⟨Symbol, Symbol⟩, n :: Symbol, v :: set⟨Symbol⟩.
          n ∈ a ∧ (∀ x ∈ v. ¬reach(a, n, x)) ⇒ n ∈ a ∧ (∀ x ∈ v. ¬reach(a, a[n], x))
        end

        # The call that a quantifier writes is unfolded once
        lemma two_up: ∀ a :: map⟨Symbol, Symbol⟩, n :: Symbol, v :: set⟨Symbol⟩.
          n ∈ a ∧ a[n] ∈ a ∧ (∀ x ∈ v. ¬reach(a, n, x)) ⇒
            n ∈ a ∧ a[n] ∈ a ∧ (∀ x ∈ v. ¬reach(a, a[a[n]], x))
        end

        lemma two_up_by_steps: ∀ a :: map⟨Symbol, Symbol⟩, n :: Symbol, v :: set⟨Symbol⟩.
          n ∈ a ∧ a[n] ∈ a ∧ (∀ x ∈ v. ¬reach(a, n, x)) ⇒
            n ∈ a ∧ a[n] ∈ a ∧ (∀ x ∈ v. ¬reach(a, a[a[n]], x))
          if n ∈ a ∧ a[n] ∈ a
            assert ∀ x ∈ v. ¬reach(a, a[n], x) by up(a, n, v)
            show n ∈ a ∧ a[n] ∈ a ∧ ∀ x ∈ v. ¬reach(a, a[a[n]], x) by up(a, a[n], v)
          else
            show false
          end
        end
      PARFE
    )
  end

  # A lemma with `decreases` of a call of a least predicate is proved by induction on its derivations: its
  # preconditions show the call, and the lemmas of its group are used of the derivations before the last rule
  def test_induction_on_derivations
    assert_errors(
      [
        "45:2: `decreases even(n)` of `same` does not decrease at `by same(n)`, when n = -20537, even(n) = true",
        "49:12: the preconditions of `unshown` do not show `even(n)`, whose derivation `decreases` is, when n = -32285, even(n) = false",
        "50:2: `decreases even(n)` of `unshown` does not decrease at `by unshown(n - 2)`, when n = 0, even(n) = true",
        "56:4: the lemmas that call each other decrease the derivations of the least predicates that call each other, or integers",
        "64:4: the lemmas that call each other decrease the derivations of the least predicates that call each other, or integers",
        "94:12: `zero` does not call itself, so a lemma does not decrease its derivations: write `decreases` with integers, sets, or values of `data`"
      ],
      <<~PARFE
        least predicate means(d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol, t :: Symbol)
          | n ∈ d ⟹ means(d, a, n, n)
          | n ∈ a ∧ means(d, a, a[n], t) ⟹ means(d, a, n, t)

        # A name means one name at most
        lemma only_one: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n, t1, t2 :: Symbol.
          (∀ x ∈ a. x ∉ d) ∧ (means(d, a, n, t1) ∧ means(d, a, n, t2)) ⇒ t1 = t2
          decreases means(d, a, n, t1)
          if n ∈ a
            show t1 = t2 by only_one(d, a, a[n], t1, t2)
          else
            show t1 = n = t2
          end
        end

        # A cycle of two aliases means nothing
        lemma cycle: ∀ d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, t :: Symbol.
          a[:A] = :B ∧ a[:B] = :A ∧ :A ∉ d ∧ :B ∉ d ∧ means(d, a, :A, t) ⇒ false
          decreases means(d, a, :A, t)
          show false by cycle(d, a, t)
        end

        least predicate even(n :: Integer)
          | even(0)
          | even(n) ⟹ even(n + 2)

        lemma even_mod: ∀ n :: Integer. even(n) ⇒ n % 2 = 0
          decreases even(n)
          if n ≠ 0
            assert (n - 2) % 2 = 0 by even_mod(n - 2)
          end
          show n % 2 = 0
        end

        lemma not_three: ¬even(3)
          if even(3)
            show false by even_mod(3)
          else
            show ¬even(3)
          end
        end

        lemma same: ∀ n :: Integer. even(n) ⇒ n % 2 = 0
          decreases even(n)
          show n % 2 = 0 by same(n)
        end

        lemma unshown: ∀ n :: Integer. n % 2 = 0
          decreases even(n)
          show n % 2 = 0 by unshown(n - 2)
        end

        lemma ping: ∀ n :: Integer. even(n) ⇒ n ≥ 0
          decreases even(n)
          if n ≠ 0
            assert n - 2 ≥ 0 by pong(n - 2)
          end
          show n ≥ 0
        end

        lemma pong: ∀ n :: Integer. even(n) ⇒ n ≥ 0
          decreases n
          if n ≠ 0
            assert n - 2 ≥ 0 by ping(n - 2)
          end
          show n ≥ 0
        end

        # Least predicates that call each other, and lemmas of their derivations
        least predicate ev(n :: Integer)
          | ev(0)
          | od(n - 1) ⟹ ev(n)

        least predicate od(n :: Integer)
          | ev(n - 1) ⟹ od(n)

        lemma ev_nonnegative: ∀ n :: Integer. ev(n) ⇒ n ≥ 0
          decreases ev(n)
          if n ≠ 0
            assert n - 1 ≥ 1 by od_positive(n - 1)
          end
          show n ≥ 0
        end

        lemma od_positive: ∀ n :: Integer. od(n) ⇒ n ≥ 1
          decreases od(n)
          show n - 1 ≥ 0 by ev_nonnegative(n - 1)
        end

        least predicate zero(n :: Integer)
          | zero(0)

        lemma nothing_smaller: ∀ n :: Integer. zero(n) ⇒ n = 0
          decreases zero(n)
          show n = 0 by nothing_smaller(n)
        end
      PARFE
    )
  end

  def test_invariants_before_methods_that_change_nothing
    assert_errors(
      [
        "29:16: the invariant `@twice = 2 * @count` does not hold before calling `twice`, when @twice = 0, @count = 1",
        "39:23: the invariant `@twice = 2 * @count` does not hold before calling `read`, when @twice = 0, @count = 1",
        "100:15: the invariant `0 ≤ @count ≤ @most` does not hold before calling `room`, when @count = 11, @most = 10",
        "140:24: the invariant `0 ≤ @count ≤ @most` does not hold before calling `room`, when @count = 11, @most = 10"
      ],
      <<~PARFE
        class Counter
          var @count :: Integer
          var @twice :: Integer
          invariant @twice = 2 * @count

          def initialize → void
            @count = 0
            @twice = 0
          end

          attr_reader :count

          def twice → Integer
            ensures result = 2 * @count
            @twice
          end

          private def next_count → Integer
            ensures result = @count + 1
            @count + 1
          end

          # `twice` returns the old `@twice`, which is not two times the new `@count`
          def bump → Integer
            requires @count = 0
            modifies @count, @twice
            ensures result = 2 * @count′
            @count = @count + 1
            let stale = twice
            @twice = @twice + 2
            stale
          end

          def bump_with(reader :: Reader) → Integer
            requires @count = 0
            modifies @count, @twice
            ensures result = 2 * @count′
            @count = @count + 1
            let stale = reader.read(self)
            @twice = @twice + 2
            stale
          end

          # The fields are read, and the methods are called where the invariant holds
          def bump_later → Integer
            modifies @count, @twice
            ensures result = 2 * @count′
            let count = next_count
            @count = count
            @twice = 2 * @count
            twice
          end
        end

        class Reader
          def read(counter :: Counter) → Integer
            ensures result = 2 * counter.count
            counter.twice
          end
        end

        class Limit
          def most → Integer
            ensures result = 10
            10
          end
        end

        class Meter
          var @count :: Integer
          let @most :: Integer
          invariant 0 ≤ @count ≤ @most

          # No other object has `self` yet, so a method that reads another object is called before the fields have their values
          def initialize(limit :: Limit) → void
            @most = limit.most
            @count = 0
          end

          def room → Integer
            ensures result ≥ 0
            @most - @count
          end

          def half → Integer
            ensures result ≥ 0
            room / 2
          end
        end

        class Gauge
          var @count :: Integer
          let @most :: Integer
          invariant 0 ≤ @count ≤ @most

          # A method of `self` reads the fields
          def initialize → void
            @most = 10
            @count = 11
            let left = room
            @count = 0
          end

          def room → Integer
            ensures result ≥ 0
            @most - @count
          end
        end

        class Registry
          var @first :: Tracked?

          def initialize → void
            @first = nil
          end

          def add(meter :: Tracked) → void
            modifies @first
            @first = meter
          end

          def room → Integer
            let first = @first
            first ? first.room : 0
          end
        end

        class Tracked
          var @count :: Integer
          let @most :: Integer
          invariant 0 ≤ @count ≤ @most

          # The registry has `self`, and reads it where the invariant does not hold
          def initialize(registry :: Registry) → void
            modifies registry
            @most = 10
            @count = 0
            registry.add(self)
            @count = 11
            let room = registry.room
            @count = 0
          end

          def room → Integer
            ensures result ≥ 0
            @most - @count
          end
        end
      PARFE
    )
  end

  def test_values_of_data_in_formulas
    assert_errors(
      [
        "53:4: the postcondition `entries′ = entries + [Entry(:withdrawal, 1, memo)]` of `wrong_kind` does not hold",
        "60:4: the postcondition `entries′ = entries + [Entry(:deposit, amount, memo)]` of `wrong_amount` does not hold, when amount = 5",
        "66:4: the postcondition `entries′ = entries + [Entry(:deposit, 1, memo)]` of `wrong_memo` does not hold",
        "77:4: cannot prove `account->entries[0] = Entry(:deposit, 5, b)`",
        "87:4: cannot prove `a = b`",
        "92:4: cannot prove `a = b`"
      ],
      <<~PARFE
        type amount = { n :: Integer where n > 0 }

        data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String)
        end

        data Priced(price :: amount)
        end

        data Pair⟨A, B⟩(left :: A, right :: B?)
        end

        measure deposit(amount :: Integer, memo :: String) → Entry ≜ Entry(:deposit, amount, memo)

        measure twice(n :: amount) → Integer ≜ n + n

        class Account
          model entries :: seq⟨Entry⟩

          let @entries :: own Array⟨Entry⟩
          model entries = @entries

          def initialize → void
            ensures entries′ = []
            @entries = new Array⟨Entry⟩()
          end

          def covers?(amount :: amount) → bool ≜ amount ≤ entries.size
            amount <= @entries.size
          end

          def deposit(amount :: Integer, memo :: String) → void
            modifies @entries
            ensures entries′ = entries + [Entry(:deposit, amount, memo)]
            @entries << new Entry(kind: :deposit, amount: amount, memo: memo)
          end

          def withdraw(amount :: Integer, memo :: String) → void
            modifies @entries
            ensures entries′ = entries + [Entry(:withdrawal, amount, memo)]
            @entries << new Entry(kind: :withdrawal, amount: amount, memo: memo)
          end

          def deposit_twice(amount :: Integer, memo :: String) → void
            modifies @entries
            ensures entries′ = entries + [deposit(amount, memo), Entry(:deposit, amount, memo)]
            @entries << new Entry(kind: :deposit, amount: amount, memo: memo)
            @entries << new Entry(kind: :deposit, amount: amount, memo: memo)
          end

          def wrong_kind(memo :: String) → void
            modifies @entries
            ensures entries′ = entries + [Entry(:withdrawal, 1, memo)]
            @entries << new Entry(kind: :deposit, amount: 1, memo: memo)
          end

          def wrong_amount(amount :: Integer, memo :: String) → void
            modifies @entries
            requires amount = 5
            ensures entries′ = entries + [Entry(:deposit, amount, memo)]
            @entries << new Entry(kind: :deposit, amount: amount + 1, memo: memo)
          end

          def wrong_memo(memo :: String, other :: String) → void
            modifies @entries
            ensures entries′ = entries + [Entry(:deposit, 1, memo)]
            @entries << new Entry(kind: :deposit, amount: 1, memo: other)
          end
        end

        class Reader
          def fields(account :: Account, a :: String, b :: String) → void
            requires account->entries = [Entry(:deposit, 5, a), Entry(:withdrawal, 3, b)]
            assert account->entries[1].kind = :withdrawal ∧ account->entries[0].amount = 5
            assert Entry(:deposit, 5, a).amount = 5 ∧ Entry(:deposit, 5, a).memo = a
            assert Entry(:deposit, 5, a) ≠ Entry(:deposit, 6, a)
            assert account->entries[0] = Entry(:deposit, 5, a)
            assert account->entries[0] = Entry(:deposit, 5, b)
          end

          def same(a :: Entry, b :: Entry, memo :: String) → void
            requires a = Entry(:deposit, 1, memo) ∧ b.kind = :deposit ∧ b.amount = 1 ∧ b.memo = a.memo
            assert a = b
          end

          def different(a :: Entry, b :: Entry, memo :: String) → void
            requires a = Entry(:deposit, 1, memo) ∧ b.kind = :deposit ∧ b.amount = 2
            assert a = b
          end

          def unwritten(a :: Entry, b :: Entry) → void
            requires a.kind = b.kind ∧ a.amount = b.amount ∧ a.memo = b.memo
            assert a = b
          end

          def nilable(a :: Entry?, memo :: String) → bool
            requires a ≠ nil ⇒ a.kind = :deposit ∧ a.amount = 1 ∧ a.memo = memo
            ensures result ⇔ a = Entry(:deposit, 1, memo)
            a != nil
          end

          def created(memo :: String) → Entry
            ensures result = Entry(:deposit, 1, memo)
            new Entry(kind: :deposit, amount: 1, memo: memo)
          end

          def compared(a :: Priced, b :: Priced) → bool
            requires a = Priced(3)
            ensures result ⇔ b = Priced(3)
            assert a.price = 3 ∧ twice(2) = 4
            a == b
          end

          def pairs(a :: Pair⟨Integer, Symbol⟩, b :: Pair⟨Integer, Symbol⟩) → void
            requires a = Pair⟨Integer, Symbol⟩(1, :x) ∧ b.left = 1 ∧ b.right = :x
            assert Pair⟨Integer, Symbol⟩(1, nil).right = nil
            assert a = b
          end

          def covered(account :: Account) → void
            requires account->entries.size = 2
            assert account.covers?(2) ∧ ¬account.covers?(3)
          end
        end
      PARFE
    )
  end

  def test_values_of_data_written_under_conditions
    # A value that a formula writes where a condition narrows its field is of the type of the field there only: `x` of
    # `Box(x)` is an integer where `x is Integer` holds, and not where the method returns for a symbol
    assert_errors [
      "7:4: the postcondition `(x is Integer ⇒ Box(x).value = x) ∧ result = 1` of `narrowed` does not hold, when result = 2",
      "12:4: the postcondition `(x ≠ nil ⇒ Box(x).value = x) ∧ result = 1` of `present` does not hold, when x = nil, Box(x).value = nil, result = 2",
      "17:4: the postcondition `(if x is Integer then Box(x).value = x else true) ∧ result = 1` of `branched` does not hold, when result = 2"
    ], <<~PARFE
      data Box(value :: Integer)
      end

      class Probe
        def narrowed(x :: Integer | Symbol) → Integer
          ensures (x is Integer ⇒ Box(x).value = x) ∧ result = 1
          x.is_a?(Integer) ? 1 : 2
        end

        def present(x :: Integer?) → Integer
          ensures (x ≠ nil ⇒ Box(x).value = x) ∧ result = 1
          x ? 1 : 2
        end

        def branched(x :: Integer | Symbol) → Integer
          ensures (if x is Integer then Box(x).value = x else true) ∧ result = 1
          x.is_a?(Integer) ? 1 : 2
        end

        def written(x :: Integer | Symbol) → Integer
          ensures (x is Integer ⇒ Box(x).value + 1 > x) ∧ result = 1
          1
        end
      end
    PARFE
  end

  def test_values_of_data_that_are_not_written
    assert_errors(
      [
        "56:17: cannot find the type `Missing`",
        "77:13: `Shop::Secret` is private in `Shop`",
        "52:17: `Entry` has 3 fields: `kind`, `amount`, `memo`",
        "53:23: `:refund` is `:refund`, and the field `kind` of `Entry` is `:deposit | :withdrawal`",
        "54:33: `memo` is `String`, and the field `amount` of `Entry` is `Integer`",
        "55:17: `Counter` is not a `data`, and a formula writes only a value of a `data` with its fields",
        "57:17: `amount` is not a measure",
        "58:13: `Entry(:deposit, 1, memo)` is `Entry`, which is not a condition",
        "59:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "59:4: `check!` runs `=` as `==`, which is not `=` of `Entry`: use `assert`",
        "64:24: `n` is `Integer`, and the field `price` of `Priced` is `amount`",
        "65:24: `0` is `0`, and the field `price` of `Priced` is `amount`",
        "66:19: `0` is `0`, and `n` of `twice` is `amount`",
        "67:27: `-1` is `Integer`, and `count` of `room?` is `amount`",
        "68:27: `n` is `Integer`, and `count` of `room?` is `amount`",
        "72:17: `Box` takes 1 type argument",
        "73:17: the type parameter `T` of `Box` is `Integer`, which is not `Node`",
        "74:28: the field `weight` of `Tagged` is private",
        "75:17: `Token` has `private new`, and its values are written only in its methods",
        "76:17: `T` is not a `data`, and a formula writes only a value of a `data` with its fields"
      ],
      <<~PARFE
        type amount = { n :: Integer where n > 0 }

        data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String)
        end

        data Priced(price :: amount)
        end

        data Node(name :: Symbol)
        end

        data Box⟨T < Node⟩(value :: T)
        end

        data Tagged(name :: Symbol, private weight :: Integer)
          def heavy? → bool
            ensures result ⇔ self = Tagged(name, 100)
            weight == 100
          end
        end

        data Token(text :: Symbol)
          private new

          def self.word → Token
            ensures result = Token(:word)
            new Token(text: :word)
          end
        end

        module Shop
          private data Secret(code :: Integer)
          end
        end

        measure twice(n :: amount) → Integer ≜ n + n

        class Counter
          let @most :: Integer

          def initialize(most :: Integer) → void
            @most = most
          end

          def room?(count :: amount) → bool ≜ count ≤ 10
            count <= 10
          end
        end

        class Reader
          def entries(a :: Entry, memo :: String) → void
            requires a = Entry(:deposit, 1)
            requires a = Entry(:refund, 1, memo)
            requires a = Entry(:deposit, memo, memo)
            requires a = Counter(1)
            requires a = Missing(1)
            requires a = amount(1)
            requires Entry(:deposit, 1, memo)
            check! a = Entry(:deposit, 1, memo)
          end

          def refinements(a :: Priced, n :: Integer, counter :: Counter) → void
            requires n > 0
            requires a = Priced(n)
            requires a = Priced(0)
            requires twice(0) = 0
            requires counter.room?(-1)
            requires counter.room?(n)
          end

          def others⟨T⟩(a :: Box⟨Node⟩, b :: Tagged, c :: Token, d :: T) → void
            requires a = Box(Node(:x))
            requires a = Box⟨Integer⟩(1)
            requires b = Tagged(:x, 1)
            requires c = Token(:x)
            requires d = T(1)
            requires Shop::Secret(1).code = 1
          end
        end
      PARFE
    )
  end

  def test_values_of_expressions_in_new_data_and_array_literals
    assert_errors(
      [
        "29:4: the postcondition `result.left = 2` of `wrong_pair` does not hold, when result.left = 3",
        "35:4: the postcondition `result->elements = [1, 3]` of `wrong_list` does not hold"
      ],
      <<~PARFE
        data Pair(left :: Integer, right :: Integer)
        end

        class Maker
          def swapped(a :: Pair) → Pair
            ensures result = Pair(a.right, a.left + 1)
            new Pair(left: a.right, right: a.left + 1)
          end

          def listed(a :: Pair) → frozen Array⟨Integer⟩
            ensures result->elements = [a.right, a.left + 1]
            [a.right, a.left + 1]
          end

          def made(count :: Integer) → frozen Array⟨Pair⟩
            ensures result->elements = [Pair(count * 2, 0)]
            [new Pair(left: count * 2, right: 0)]
          end

          def literal → frozen Array⟨Integer⟩
            ensures result->elements = [3, 1]
            let pair = new Pair(left: 1, right: 2)
            [pair.right + 1, pair.left]
          end

          def wrong_pair → Pair
            ensures result.left = 2
            let pair = new Pair(left: 1, right: 2)
            new Pair(left: pair.left + 2, right: 0)
          end

          def wrong_list → frozen Array⟨Integer⟩
            ensures result->elements = [1, 3]
            let pair = new Pair(left: 1, right: 2)
            [pair.right + 1, pair.left]
          end
        end
      PARFE
    )
  end

  def test_default_values_of_data_fields
    assert_errors(
      [
        "3:9: expected `bool`, but `Integer`",
        "4:10: `-1` may not be `{ depth :: Integer where depth ≥ 0 }`",
        "5:11: expected `T`, but `Integer`",
        "26:4: the postcondition `result.depth = 1` of `wrong_depth` does not hold, when result.depth = 0",
        "31:4: the postcondition `result.note ≠ nil` of `wrong_note` does not hold, when result.note = nil",
        "35:8: `new` needs the keywords `name`",
        "40:8: `new` needs the keywords `note`"
      ],
      <<~PARFE
        data Wrong⟨T⟩(
          taken = [] :: frozen Array⟨T⟩,
          flag = 1 :: bool,
          depth = -1 :: Integer where depth ≥ 0,
          items = [1] :: frozen Array⟨T⟩
        )
        end

        data Locals(name :: Symbol, taken = [] :: frozen Array⟨Symbol⟩, model = false :: bool,
                    depth = 0 :: Integer where depth ≥ 0, note :: String?)
        end

        class Maker
          def made → Locals
            ensures result.model = false ∧ result.depth = 0 ∧ result.note = nil ∧ result.name = :x
            new Locals(name: :x)
          end

          def given(note :: String) → Locals
            ensures result.model ∧ result.depth = 2 ∧ result.note = note
            new Locals(name: :x, model: true, depth: 2, note: note)
          end

          def wrong_depth → Locals
            ensures result.depth = 1
            new Locals(name: :x)
          end

          def wrong_note → Locals
            ensures result.note ≠ nil
            new Locals(name: :x)
          end

          def missing → Locals
            new Locals()
          end

          # The Ruby, which does not read the alias, needs the field
          def aliased → Aliased
            new Aliased()
          end
        end

        type maybe = String?

        data Aliased(note :: maybe)
        end
      PARFE
    )
  end

  def test_classes_that_inherit_from_data
    assert_errors(
      [
        "7:16: `Entry` is a `data`, and a class does not inherit from one",
        "16:13: `Pair⟨Integer⟩` is a `data`, and a class does not inherit from one"
      ],
      <<~PARFE
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer)
        end

        data Pair⟨A⟩(left :: A, right :: A)
        end

        class Special < Entry
          let @extra :: Integer
          attr_reader :extra

          def initialize(extra :: Integer) → void
            @extra = extra
          end
        end

        class Twin < Pair⟨Integer⟩
        end

        class Reader
          def extras(a :: Special, b :: Special) → void
            if a == b
              assert a.extra = b.extra
            end
          end
        end
      PARFE
    )
  end

  def test_raises_when
    assert_errors(
      [
        "47:6: `never` returns when `amount > @balance`, and it raises `Overdraft` then, when amount = 1, @balance = 0",
        "55:4: `always` raises `Overdraft` only when `amount > @balance`, when amount = 1, @balance = 1",
        "63:4: `late` changes `@tries` before it raises `Overdraft`, and `raises … when` is of a method that changes nothing where it raises",
        "72:4: `noted` changes an object of `Array` before it raises `Overdraft`, and `raises … when` is of a method that changes nothing where it raises",
        "77:26: `′` is only in `ensures`",
        "78:26: `result` is only in `ensures`",
        "110:4: `pay_wrong` returns when `amount ≥ account.balance`, and it raises `Overdraft` then, when amount = 1, account.balance = 1",
        "123:12: `Overdraft` can be raised: add `raises Overdraft` to `pay_unsure`",
        "138:4: `run` raises `Overdraft` only when `amount > 5`, when amount = 0",
        "138:4: `run` changes what its block changes before it raises `Overdraft`, and `raises … when` is of a method that changes nothing where it raises",
        "149:4: `guard_early` returns when `amount > 5`, and it raises `Overdraft` then, when amount = 6"
      ],
      <<~PARFE
        class Overdraft < StandardError
        end

        class Account
          var @balance :: Integer
          var @tries :: Integer
          let @notes :: own Array⟨Integer⟩
          invariant @balance ≥ 0

          def initialize → void
            ensures @balance′ = 0
            @balance = 0
            @tries = 0
            @notes = new Array⟨Integer⟩()
          end

          attr_reader :balance

          def deposit(amount :: Integer) → void
            requires amount > 0
            modifies @balance
            ensures @balance′ = @balance + amount
            @balance = @balance + amount
          end

          def withdraw(amount :: Integer) → void
            requires amount > 0
            modifies @balance
            raises Overdraft when amount > @balance
            ensures @balance′ = @balance - amount
            raise new Overdraft("the balance is #{@balance}") if amount > @balance
            @balance = @balance - amount
          end

          def restored(amount :: Integer) → void
            requires amount > 0
            modifies @balance, @tries
            raises Overdraft when amount > @balance
            @tries = @tries + 1
            if amount > @balance
              @tries = @tries - 1
              raise new Overdraft("no")
            end
            @balance = @balance - amount
          end

          def never(amount :: Integer) → void
            requires amount = 1 ∧ @balance = 0
            raises Overdraft when amount > @balance
          end

          def always(amount :: Integer) → void
            requires amount = 1 ∧ @balance = 1
            raises Overdraft when amount > @balance
            raise new Overdraft("no")
          end

          def late(amount :: Integer) → void
            requires amount > 0
            modifies @balance, @tries
            raises Overdraft when amount > @balance
            @tries = @tries + 1
            raise new Overdraft("no") if amount > @balance
            @balance = @balance - amount
          end

          def noted(amount :: Integer) → void
            requires amount > 0
            modifies @balance, @notes
            raises Overdraft when amount > @balance
            @notes << amount
            raise new Overdraft("no") if amount > @balance
            @balance = @balance - amount
          end

          def after(amount :: Integer) → void
            raises Overdraft when @balance′ > amount
            raises Overdraft when result
          end
        end

        class Guard
          def initialize(amount :: Integer) → void
            raises Overdraft when amount > 10
            raise new Overdraft("no") if amount > 10
          end
        end

        class Strict < Guard
          def initialize(amount :: Integer) → void
            requires amount = 11
            raises Overdraft when amount > 10
            super(amount)
          end
        end

        class Teller
          def pay(account :: Account, amount :: Integer) → void
            requires amount > 0
            modifies account
            raises Overdraft when amount > account.balance
            ensures account.balance′ = account.balance - amount
            account.withdraw(amount)
          end

          def pay_wrong(account :: Account, amount :: Integer) → void
            requires amount = 1 ∧ account.balance = 1
            modifies account
            raises Overdraft when amount ≥ account.balance
            account.withdraw(amount)
          end

          def pay_sure(account :: Account, amount :: Integer) → void
            requires 0 < amount ≤ account.balance
            modifies account
            ensures account.balance′ = account.balance - amount
            account.withdraw(amount)
          end

          def pay_unsure(account :: Account, amount :: Integer) → void
            requires amount > 0
            modifies account
            account.withdraw(amount)
          end

          def paid(account :: Account, amount :: Integer) → void
            requires amount > 0
            modifies account
            raises Overdraft
            let before = account.balance
            account.withdraw(amount)
            assert amount ≤ before
          end

          def run(amount :: Integer, &blk :: λ() → void raises Overdraft) → void
            requires amount = 0
            raises Overdraft when amount > 5
            yield
          end

          def guard(amount :: Integer) → Guard
            raises Overdraft when amount > 10
            new Guard(amount)
          end

          def guard_early(amount :: Integer) → Guard
            requires amount = 6
            raises Overdraft when amount > 5
            new Guard(amount)
          end

          def guarded(amount :: Integer) → Guard
            requires amount ≤ 10
            new Guard(amount)
          end
        end

        let account = new Account
        account.deposit(100)
        account.withdraw(30)
        assert account.balance = 70
        account.withdraw(100)
        assert false
      PARFE
    )
  end

  # `super`, and a method of a superclass that is called on `self`, are calls: one raises with the condition of the
  # method, and what the method modifies is changed where it raises without one
  def test_raises_when_of_superclass_methods
    assert_errors(
      [
        "40:4: `initialize` raises `Overdraft` only when `level > 20`, when level = 11",
        "53:4: `raise_by` raises `Overdraft` only when `amount > 5`, when amount = 0",
        "53:4: `raise_by` changes `@level` before it raises `Overdraft`, and `raises … when` is of a method that changes nothing where it raises",
        "53:4: `raise_by` returns when `amount > 5`, and it raises `Overdraft` then, when amount = 6",
        "68:4: `lower_late` changes `@level` before it raises `Overdraft`, and `raises … when` is of a method that changes nothing where it raises"
      ],
      <<~PARFE
        class Overdraft < StandardError
        end

        class Gauge
          var @level :: Integer

          def initialize(level :: Integer) → void
            raises Overdraft when level > 10
            raise new Overdraft("no") if level > 10
            @level = level
          end

          overridable def raise_by(amount :: Integer) → void
            modifies @level
            raises Overdraft
            @level = @level + amount
            raise new Overdraft("no") if amount > 5
          end

          def lower(amount :: Integer) → void
            modifies @level
            raises Overdraft when amount > 3
            raise new Overdraft("no") if amount > 3
            @level = @level - amount
          end
        end

        # `super` is a call of the method of the superclass, which raises with its condition
        class Strict < Gauge
          def initialize(level :: Integer) → void
            raises Overdraft when level > 10
            super(level)
          end
        end

        class Loose < Gauge
          def initialize(level :: Integer) → void
            requires level = 11
            raises Overdraft when level > 20
            super(level)
          end
        end

        class Capped < Gauge
          def initialize → void
            super(0)
          end

          # What `super` changes is changed where it raises
          override def raise_by(amount :: Integer) → void
            modifies @level
            raises Overdraft when amount > 5
            super(amount)
          end

          # A method of the superclass on `self` raises with its condition too
          def lower_twice(amount :: Integer) → void
            modifies @level
            raises Overdraft when amount > 3
            lower(amount)
            lower(amount)
          end

          def lower_late(amount :: Integer) → void
            modifies @level
            raises Overdraft when amount > 3
            lower(1)
            lower(amount)
          end
        end
      PARFE
    )
  end

  def test_raises_when_with_blocks_and_overrides
    assert_errors(
      [
        "27:4: `late` changes what its block changes before it raises `Overdraft`, and `raises … when` is of a method that changes nothing where it raises",
        "46:9: `Overdraft` can be raised: add `raises Overdraft` to `overridden`"
      ],
      <<~PARFE
        class Overdraft < StandardError
        end

        class Base
          overridable def pay(amount :: Integer) → void
            raises Overdraft when amount > 5
            raise new Overdraft("no") if amount > 5
          end

          def check(amount :: Integer) → void
            raises Overdraft when amount > 5
            raise new Overdraft("no") if amount > 5
          end
        end

        class Child < Base
          override def pay(amount :: Integer) → void
            raises Overdraft
            raise new Overdraft("no")
          end
        end

        class Runner
          def late(amount :: Integer, &blk :: λ() → void) → void
            raises Overdraft when amount > 5
            yield
            raise new Overdraft("no") if amount > 5
          end

          def early(amount :: Integer, &blk :: λ() → void) → void
            raises Overdraft when amount > 5
            raise new Overdraft("no") if amount > 5
            yield
          end
        end

        class User
          var @count :: Integer

          def initialize → void
            @count = 0
          end

          def overridden(base :: Base) → void
            base.check(1)
            base.pay(1)
          end

          # A method that raises so raises before it calls its block, which has changed nothing then
          def counted(runner :: Runner, amount :: Integer) → void
            modifies @count
            raises Overdraft when amount > 5
            runner.early(amount) { @count = @count + 1 }
          end

          def run(runner :: Runner, amount :: Integer) → Integer
            raises Overdraft when amount > 5
            var count = 0
            runner.early(amount) { count = count + 1 }
            count
          end
        end
      PARFE
    )
  end

  def test_raised_values_that_can_be_checked_exceptions
    assert_errors(
      [
        "13:4: `StandardError` can be raised: add `raises StandardError` to `rethrow`",
        "20:6: `StandardError` can be raised: add `raises StandardError` to `again`",
        "28:6: `StandardError` can be raised: add `raises StandardError` to `named`",
        "33:4: `StandardError` can be raised: add `raises StandardError` to `by_class`",
        "37:4: `StandardError` can be raised: add `raises StandardError` to `by_object`",
        "41:4: `StandardError` can be raised: add `raises StandardError` to `by_module`",
        "45:4: `StandardError` can be raised: add `raises StandardError` to `by_interface`",
        "49:4: `StandardError` can be raised: add `raises StandardError` to `by_parameter`",
        "53:4: `Overdraft` can be raised: add `raises Overdraft` to `by_bound`"
      ],
      <<~PARFE
        class Overdraft < StandardError
        end

        module Named
        end

        interface Titled
          abstract def title → String
        end

        class Probe
          def rethrow(error :: Exception) → void
            raise error
          end

          def again → void
            begin
              raise new Overdraft("no")
            rescue Exception
              raise
            end
          end

          def named → void
            begin
              raise new Overdraft("no")
            rescue Exception => error
              raise error
            end
          end

          def by_class(error :: Class) → void
            raise error
          end

          def by_object(error :: Object) → void
            raise error
          end

          def by_module(error :: Named) → void
            raise error
          end

          def by_interface(error :: Titled) → void
            raise error
          end

          def by_parameter⟨E⟩(error :: E) → void
            raise error
          end

          def by_bound⟨E < Overdraft⟩(error :: E) → void
            raise error
          end

          def declared(error :: Exception) → void
            raises StandardError
            raise error
          end

          def unchecked(error :: ArgumentError, stop :: Interrupt) → void
            raise error if error.message == "no"
            raise stop
          end
        end
      PARFE
    )
  end

  def test_new_with_initialize_that_changes_its_arguments
    assert_errors(
      [
        "72:4: cannot prove `registry.count = 0`, when registry.count = 1",
        "76:8: `initialize` modifies `@count` of an object that is not in the `modifies` of `quiet`",
        "76:8: `initialize` changes what `registry` owns, which is not in the `modifies` of `quiet`",
        "83:4: cannot prove `gauge.level = 0`, when gauge.level = 5",
        "87:8: `initialize` modifies `@level` of an object that is not in the `modifies` of `other_field`",
        "99:8: `initialize` modifies `@count` of an object that is not in the `modifies` of `reads`",
        "99:8: `initialize` changes what `registry` owns, which is not in the `modifies` of `reads`",
        "105:13: a lambda cannot create `Item`, whose `initialize` changes what it is given",
        "112:0: cannot prove `registry.count = 0`, when registry.count = 1"
      ],
      <<~PARFE
        class Registry
          var @count :: Integer
          let @names :: own Array⟨frozen String⟩

          def initialize → void
            ensures @count′ = 0
            @count = 0
            @names = new Array⟨frozen String⟩()
          end

          attr_reader :count

          def add → void
            modifies @count
            ensures @count′ = @count + 1
            @count = @count + 1
          end

          def name(name :: frozen String) → void
            modifies @names
            @names << name
          end
        end

        class Item
          def initialize(registry :: Registry) → void
            modifies registry
            ensures registry.count′ = registry.count + 1
            registry.add
            registry.name("item")
          end
        end

        class Gauge
          var @level :: Integer

          def initialize → void
            @level = 0
          end

          attr_reader :level

          def set(level :: Integer) → void
            modifies @level
            ensures @level′ = level
            @level = level
          end
        end

        class Counted
          def initialize(gauge :: Gauge) → void
            modifies gauge.@level
            ensures gauge.level′ = 5
            gauge.set(5)
          end
        end

        class Probe
          # What `initialize` changes is what the method that creates the object changes
          def make(registry :: Registry) → Integer
            requires registry.count = 0
            modifies registry
            ensures result = 1
            new Item(registry)
            registry.count
          end

          def kept(registry :: Registry) → void
            requires registry.count = 0
            modifies registry
            new Item(registry)
            assert registry.count = 0
          end

          def quiet(registry :: Registry) → void
            new Item(registry)
          end

          def field(gauge :: Gauge) → void
            requires gauge.level = 0
            modifies gauge.@level
            new Counted(gauge)
            assert gauge.level = 0
          end

          def other_field(gauge :: Gauge) → void
            new Counted(gauge)
          end

          # A new object is changed without `modifies`
          def created → Integer
            ensures result = 1
            let registry = new Registry()
            new Item(registry)
            registry.count
          end

          def reads(registry :: Registry) → Integer
            new Item(registry)
            new Item(new Registry())
            registry.count
          end

          def later(registry :: Registry) → λ() → void
            -> { new Item(registry) }
          end
        end

        let registry = new Registry()
        new Item(registry)
        assert registry.count = 1
        assert registry.count = 0
      PARFE
    )
  end

  def test_raises_when_of_the_methods_of_an_operator_write
    assert_errors(
      [
        "34:4: `Overdraft` can be raised: add `raises Overdraft` to `add`"
      ],
      <<~PARFE
        class Overdraft < StandardError
        end

        class Account
          var @balance :: Integer
          var @limit :: Integer

          def initialize → void
            @balance = 0
            @limit = 0
          end

          attr_reader :limit

          def balance → Integer
            raises Overdraft when @limit > 5
            raise new Overdraft("no") if @limit > 5
            @balance
          end

          def balance=(balance :: Integer) → void
            modifies @balance
            raises Overdraft when @limit < 0
            raise new Overdraft("no") if @limit < 0
            @balance = balance
          end
        end

        class Teller
          # The method that reads can raise, and the one that writes does not
          def add(account :: Account) → void
            requires account.limit ≥ 0
            modifies account.@balance
            account.balance += 1
          end

          def add_low(account :: Account) → void
            requires 0 ≤ account.limit ≤ 5
            modifies account.@balance
            account.balance += 1
          end

          def add_any(account :: Account) → void
            modifies account.@balance
            raises Overdraft
            account.balance += 1
          end
        end
      PARFE
    )
  end

  def test_rescue_clauses_with_the_state_of_the_exception
    errors = check(<<~PARFE)
      class Overdraft < StandardError
      end

      class Closed < StandardError
      end

      class Account
        var @balance :: Integer
        var @tries :: Integer
        invariant @balance ≥ 0

        def initialize(balance :: Integer) → void
          raises Overdraft when balance < 0
          ensures @balance′ = balance
          @balance = 0
          @tries = 0
          raise new Overdraft("no") if balance < 0
          @balance = balance
        end

        attr_reader :balance, :tries

        def withdraw(amount :: Integer) → void
          requires amount > 0
          modifies @balance
          raises Overdraft when amount > @balance
          ensures @balance′ = @balance - amount
          raise new Overdraft("no") if amount > @balance
          @balance = @balance - amount
        end

        # A method that changes the object before it raises says what holds then
        def attempt(amount :: Integer) → void
          requires amount > 0
          modifies @balance, @tries
          raises Overdraft ensures @balance′ = @balance ∧ @tries′ = @tries + 1
          ensures @balance′ = @balance - amount
          @tries = @tries + 1
          raise new Overdraft("no") if amount > @balance
          @balance = @balance - amount
        end

        def close → void
          modifies @balance
          raises Closed
          @balance = 0
          raise new Closed("closed")
        end
      end

      class Teller
        # The clause has the condition of `raises … when` and the state before the call
        def pay(account :: Account, amount :: Integer) → bool
          requires amount > 0
          modifies account
          ensures result ⇒ account.balance′ = account.balance - amount
          ensures ¬result ⇒ account.balance′ = account.balance ∧ amount > account.balance
          begin
            account.withdraw(amount)
            true
          rescue Overdraft
            false
          end
        end

        # The second call raises after the first one has changed the account
        def pay_twice(account :: Account, amount :: Integer) → bool
          requires amount > 0
          modifies account
          ensures ¬result ⇒ account.balance′ = account.balance
          begin
            account.withdraw(amount)
            account.withdraw(amount)
            true
          rescue Overdraft
            false
          end
        end

        # What `raises … ensures` of the method says
        def tried(account :: Account, amount :: Integer) → bool
          requires amount > 0
          modifies account
          ensures ¬result ⇒ account.balance′ = account.balance ∧ account.tries′ = account.tries + 1
          begin
            account.attempt(amount)
            true
          rescue Overdraft
            false
          end
        end

        # A method without them has changed what its `modifies` says
        def closed(account :: Account) → bool
          modifies account
          ensures ¬result ⇒ account.balance′ = account.balance
          begin
            account.close
            true
          rescue Closed
            false
          end
        end

        def opened(balance :: Integer) → bool
          ensures ¬result ⇒ balance < 0
          begin
            new Account(balance)
            true
          rescue Overdraft
            false
          end
        end

        # Each clause starts where its exceptions are raised
        def raised(amount :: Integer) → Integer
          ensures result = 1 ⇒ amount > 10
          ensures result = 2 ⇒ 5 < amount ≤ 10
          begin
            raise new Overdraft("no") if amount > 10
            raise new Closed("no") if amount > 5
            0
          rescue Overdraft
            1
          rescue Closed
            2
          end
        end

        def counted(amount :: Integer) → Integer
          ensures result = 3
          var step = 0
          begin
            step = 1
            raise new Overdraft("no") if amount > 10
            step = 2
            raise new Overdraft("no") if amount > 5
            step = 3
          rescue Overdraft
            assert step = 1 ∨ step = 2
            assert step = 1 ∨ step = 3
            step = 3
          end
          step
        end

        def looped(account :: Account) → void
          requires account.balance = 3
          modifies account
          var i = 0
          begin
            while i < 5
              invariant 0 ≤ i ≤ 3
              invariant account.balance = 3 - i
              decreases 5 - i
              account.withdraw(1)
              i += 1
            end
          rescue Overdraft
            assert i = 3 ∧ account.balance = 0
          end
        end

        # An exception passes a clause of another class, and leaves a clause
        def passes(account :: Account) → void
          requires account.balance = 3
          modifies account
          raises Closed
          begin
            begin
              account.withdraw(1)
              account.withdraw(5)
            rescue Closed
              account.close
            end
          rescue Overdraft
            assert account.balance = 2
          end
        end

        def from_clause(account :: Account) → void
          requires account.balance = 3 ∧ account.tries = 0
          modifies account
          begin
            begin
              account.attempt(5)
            rescue Overdraft
              raise new Closed("no")
            end
          rescue Closed
            assert account.balance = 3 ∧ account.tries = 1
            assert account.tries = 0
          end
        end

        # A value of a class above the one of the clause can be its exception
        def general(account :: Account, error :: StandardError, amount :: Integer) → void
          requires account.balance = 3
          modifies account
          raises StandardError
          begin
            raise new Closed("no") if amount > 3
            account.withdraw(1)
            raise error
          rescue Closed
            assert account.balance = 3 ∨ account.balance = 2
            assert account.balance = 3
          end
        end

        def whole(account :: Account) → Integer
          requires account.balance = 3
          modifies account
          ensures result = 2
          account.withdraw(1)
          account.withdraw(5)
          0
        rescue Overdraft
          account.balance
        end
      end

      let account = new Account(3)
      begin
        account.withdraw(2)
        account.withdraw(2)
      rescue Overdraft
        assert account.balance = 1
        assert account.balance = 3
      end
    PARFE
    assert_equal(
      [
        "71:4: the postcondition `¬result ⇒ account.balance′ = account.balance` of `pay_twice` does not hold",
        "97:4: the postcondition `¬result ⇒ account.balance′ = account.balance` of `closed` does not hold",
        "141:6: cannot prove `step = 1 ∨ step = 3`",
        "192:6: cannot prove `account.tries = 0`",
        "207:6: cannot prove `account.balance = 3`",
        "229:2: cannot prove `account.balance = 3`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_variables_of_rescue_clauses
    errors = check(<<~PARFE)
      class Overdraft < StandardError
      end

      class Box
        var @items :: own Array⟨Integer⟩
        let @log :: Array⟨Integer⟩

        def initialize(log :: Array⟨Integer⟩) → void
          @items = new Array⟨Integer⟩()
          @log = log
        end

        def size → Integer
          @items.size
        end

        # The new array is given to `self` before the exception
        def keep(n :: Integer) → void
          modifies @items
          let items = [n].dup
          begin
            @items = items
            raise new Overdraft("no") if n > 3
          rescue Overdraft
            items << 5
          end
        end

        # The new array is not given yet where the exception is raised
        def later(n :: Integer) → void
          modifies @items
          let items = [n].dup
          begin
            raise new Overdraft("no") if n > 3
            @items = items
          rescue Overdraft
            items << 5
          end
        end

        # A variable of the body is not one of the clause
        def scoped(n :: Integer) → Integer
          begin
            let made = n + 1
            raise new Overdraft("no") if n > 3
            made
          rescue Overdraft
            made
          end
        end

        # A new object of the body in a variable from before it
        def assigned(n :: Integer) → void
          modifies @items
          var items = [n].dup
          begin
            items = [n, n].dup
            raise new Overdraft("no") if n > 3
          rescue Overdraft
            assert items.size = 2
            items << 5
            @items = items
          end
        end

        def narrowed(n :: Integer?) → Integer
          ensures result ≥ 0
          begin
            if n == nil
              raise new Overdraft("no")
            end
            raise new Overdraft("no") if n < 0
            n
          rescue Overdraft
            n
          end
        end
      end
    PARFE
    assert_equal(
      [
        "37:12: `<<` changes its receiver, and cannot be called on `view Array⟨Integer⟩`, which is only read",
        "48:6: `made` is not declared",
        "75:6: expected `Integer`, but `Integer | nil`",
        "68:4: the postcondition `result ≥ 0` of `narrowed` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_exceptions_of_initialize
    errors = check(<<~PARFE)
      class Overdraft < StandardError
      end

      class Registry
        var @count :: Integer

        def initialize → void
          ensures @count′ = 0
          @count = 0
        end

        attr_reader :count

        def add → void
          modifies @count
          ensures @count′ = @count + 1
          @count = @count + 1
        end
      end

      # The postcondition is of an `initialize` that returns
      class Failing
        def initialize(registry :: Registry) → void
          modifies registry
          raises Overdraft
          ensures registry.count′ = registry.count
          registry.add
          raise new Overdraft("no")
        end
      end

      class Probe
        def fail(registry :: Registry) → void
          modifies registry
          raises Overdraft ensures registry.count′ = registry.count
          new Failing(registry)
        end

        def rescued(registry :: Registry) → void
          requires registry.count = 0
          modifies registry
          begin
            new Failing(registry)
          rescue Overdraft
            assert registry.count = 0
          end
        end
      end
    PARFE
    assert_equal(
      [
        "36:8: the postcondition `registry.count′ = registry.count` of `fail` does not hold when it raises `Overdraft`",
        "45:6: cannot prove `registry.count = 0`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_rescue_clauses_without_the_state_of_the_exception
    errors = check(<<~PARFE)
      class Overdraft < StandardError
      end

      unchecked class Invalid < ArgumentError
      end

      class Counter
        var @count :: Integer

        def initialize → void
          ensures @count′ = 0
          @count = 0
        end

        attr_reader :count

        def bump → void
          modifies @count
          ensures @count′ = @count + 1
          @count = @count + 1
        end

        def check(limit :: Integer) → void
          raises Overdraft when @count > limit
          raise new Overdraft("no") if @count > limit
        end

        overridable def audit(limit :: Integer) → void
          raises Overdraft when @count > limit
          raise new Overdraft("no") if @count > limit
        end

        def each_step(&blk :: λ(Integer) → void) → void
          modifies @count
          @count = @count + 1
          yield 1
        end
      end

      class Strict < Counter
        # The method of the superclass
        override def audit(limit :: Integer) → void
          begin
            super(limit)
          rescue Overdraft
            assert count > limit
          end
        end
      end

      class Probe
        # An exception of a block leaves through the method that calls the block
        def in_block(counter :: Counter) → void
          requires counter.count = 0
          modifies counter
          begin
            counter.each_step { |step| raise new Overdraft("no") }
          rescue Overdraft
            assert counter.count = 0
          end
        end

        def in_own_block(counter :: Counter, &blk :: λ() → void raises Overdraft) → void
          requires counter.count = 0
          modifies counter
          begin
            counter.bump
            yield
          rescue Overdraft
            assert counter.count = 1
          end
        end

        # An exception leaves through an `ensure` clause
        def through_ensure(counter :: Counter) → void
          requires counter.count = 0
          modifies counter
          begin
            begin
              raise new Overdraft("no")
            ensure
              counter.bump
            end
          rescue Overdraft
            assert counter.count = 0
          end
        end

        def from_ensure(counter :: Counter, n :: Integer) → void
          requires counter.count = 0
          modifies counter
          begin
            begin
              counter.bump if n > 3
            ensure
              raise new Overdraft("no") if n > 5
            end
          rescue Overdraft
            assert counter.count = 1
          end
        end

        # A method that a class overrides
        def overridden(counter :: Counter) → void
          requires counter.count = 0
          begin
            counter.audit(5)
          rescue Overdraft
            assert false
          end
        end

        # A clause that takes the exceptions of the core too, and one of exceptions that are not checked
        def standard(counter :: Counter) → void
          requires counter.count = 0
          modifies counter
          begin
            counter.bump
            raise new Overdraft("no")
          rescue StandardError
            assert counter.count = 1
          end
        end

        def unchecked(counter :: Counter) → void
          requires counter.count = 0
          modifies counter
          begin
            counter.bump
            raise new Invalid("no")
          rescue Invalid
            assert counter.count = 1
          end
        end

        # One exception without its state
        def mixed(counter :: Counter, n :: Integer) → void
          requires counter.count = 0
          modifies counter
          begin
            counter.bump
            raise new Overdraft("no") if n > 3
            counter.audit(5)
          rescue Overdraft
            assert counter.count = 1
          end
        end

        # A call that does not raise
        def never(counter :: Counter) → void
          requires counter.count = 0
          begin
            counter.check(5)
          rescue Overdraft
            assert false
          end
        end
      end
    PARFE
    assert_equal(
      [
        "46:6: cannot prove `count > limit`",
        "59:6: cannot prove `counter.count = 0`",
        "70:6: cannot prove `counter.count = 1`",
        "85:6: cannot prove `counter.count = 0`",
        "99:6: cannot prove `counter.count = 1`",
        "109:6: cannot prove `false`",
        "121:6: cannot prove `counter.count = 1`",
        "131:11: `Invalid` is not checked: `rescue` takes the checked exceptions",
        "132:6: cannot prove `counter.count = 1`",
        "145:6: cannot prove `counter.count = 1`",
        "155:6: cannot prove `false`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_constraints
    errors = check(<<~PARFE)
      class Overdraft < StandardError
      end

      class Journal
        let @lines :: own Array⟨Integer⟩
        var @count :: Integer
        model lines :: seq⟨Integer⟩
        model lines = @lines
        model count :: Integer
        model count = @count
        constraint lines ⊑ lines′
        constraint count′ ≥ count

        def initialize → void
          ensures lines′ = []
          @lines = new Array⟨Integer⟩()
          @count = 0
        end

        def counted → Integer ≜ count
          @count
        end

        def add(line :: Integer) → void
          modifies lines, count
          ensures lines′ = lines + [line]
          @lines << line
          @count = @count + 1
        end

        overridable def tidy → void
          modifies lines, count
          @lines << 0
          @count = @count + 2
        end

        # A private method is not bound, and the methods that call it are
        private def drop → void
          modifies lines
          @lines.clear
        end

        def failing → void
          modifies lines
          raises Overdraft
          drop
          raise new Overdraft("no")
        end

        protected def forget → void
          modifies lines, count
          @lines.clear
          @count = 0
        end

        def attempt(line :: Integer) → void
          modifies lines, count
          raises Overdraft
          @lines << line
          raise new Overdraft("no") if line > 5
          @count = @count + 1
        end
      end

      # The methods of a subclass keep the constraints of the class
      class Audited < Journal
        override def tidy → void
          modifies lines, count
          add(1)
          add(2)
        end

        def twice(line :: Integer) → void
          modifies lines, count
          add(line)
          tidy
        end

        def wipe → void
          modifies lines
          drop
        end
      end

      class Strict
        var @level :: Integer
        var @high :: Integer
        var @free :: Integer
        invariant @level ≤ @high
        constraint @high′ ≥ @high
        # A constraint that a method that changes nothing does not keep
        constraint @level′ > @level

        def initialize → void
          @level = 0
          @high = 0
          @free = 0
        end

        # The writers assign any value
        attr_accessor :level, :free
        attr_writer :high
      end

      class Reader
        def read(journal :: Journal) → void
          requires journal->lines.size = 2
          modifies journal
          ensures journal->lines.size′ ≥ 2 ∧ journal->lines[0]′ = journal->lines[0] ∧ journal->lines[1]′ = journal->lines[1]
          ensures journal->count′ ≥ journal->count
          journal.tidy
          journal.add(3)
        end

        def exact(journal :: Journal) → void
          requires journal->lines.size = 2
          modifies journal
          ensures journal->lines.size′ = 3
          journal.tidy
        end

        # The constraints hold where the method raises too
        def rescued(journal :: Journal) → void
          modifies journal
          ensures journal->lines ⊑ journal->lines′ ∧ journal->count′ ≥ journal->count
          begin
            journal.attempt(7)
          rescue Overdraft
            journal.tidy
          end
        end

        def wrong(journal :: Journal, n :: Integer) → void
          ensures journal->lines ⊑ n
          ensures n ⊑ journal->lines
        end
      end
    PARFE
    assert_equal(
      [
        "47:4: the constraint `lines ⊑ lines′` does not hold when `failing` raises `Overdraft`",
        "53:4: the constraint `lines ⊑ lines′` does not hold when `forget` returns",
        "53:4: the constraint `count′ ≥ count` does not hold when `forget` returns",
        "81:4: the constraint `lines ⊑ lines′` does not hold when `wipe` returns",
        "92:2: the constraint `@level′ > @level` does not hold of a method that changes nothing",
        "101:16: the invariant `@level ≤ @high` does not hold after `level=`, which assigns any value of its type to `@level`",
        "101:16: the constraint `@level′ > @level` does not hold after `level=`, which assigns any value of its type to `@level`",
        "101:24: the constraint `@level′ > @level` does not hold after `free=`, which assigns any value of its type to `@free`",
        "102:14: the invariant `@level ≤ @high` does not hold after `high=`, which assigns any value of its type to `@high`",
        "102:14: the constraint `@high′ ≥ @high` does not hold after `high=`, which assigns any value of its type to `@high`",
        "102:14: the constraint `@level′ > @level` does not hold after `high=`, which assigns any value of its type to `@high`",
        "119:4: the postcondition `journal->lines.size′ = 3` of `exact` does not hold",
        "134:31: `n` is `Integer`, which is not a sequence",
        "135:12: `n` is `Integer`, which is not a sequence"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_invariants_after_attribute_writers
    errors = check(<<~PARFE)
      class Gauge
        var @level :: Integer
        var @high :: Integer
        var @limit :: Integer where @limit ≥ 0
        var @note :: frozen String
        invariant 0 ≤ @level ≤ @high

        def initialize → void
          @level = 0
          @high = 0
          @limit = 0
          @note = ""
        end

        # A writer assigns any value of the type of its instance variable
        attr_accessor :level, :note
        attr_writer :high, :limit

        # A method says what it assigns
        def raise_to(level :: Integer) → void
          requires level ≥ @level
          modifies @level, @high
          @level = level
          @high = level if level > @high
        end
      end

      let gauge = new Gauge()
      gauge.note = "full"
      gauge.limit = 5
    PARFE
    assert_equal(
      [
        "16:16: the invariant `0 ≤ @level ≤ @high` does not hold after `level=`, which assigns any value of its type to `@level`",
        "17:14: the invariant `0 ≤ @level ≤ @high` does not hold after `high=`, which assigns any value of its type to `@high`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_attribute_writers_of_superclasses
    errors = check(<<~PARFE)
      class Base
        var @stamp :: Integer
        attr_accessor :stamp

        def initialize → void
          @stamp = 0
        end
      end

      class Log < Base
        def initialize → void
          super()
        end
      end

      class Probe
        def of_the_class(base :: Base) → void
          modifies base
          let before = base.stamp
          base.stamp = before + 1
          assert base.stamp = before
        end

        def inherited(log :: Log) → void
          modifies log
          let before = log.stamp
          log.stamp = before + 1
          assert log.stamp = before
        end

        def kept(log :: Log, other :: Log) → void
          requires log ≠ other
          modifies log
          let before = other.stamp
          log.stamp = before + 1
          assert other.stamp = before
        end
      end
    PARFE
    assert_equal(
      [
        "21:4: cannot prove `base.stamp = before`",
        "28:4: cannot prove `log.stamp = before`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_constraints_of_inherited_methods
    errors = check(<<~PARFE)
      class Refused < StandardError
      end

      class Gauge
        var @level :: Integer
        model level :: Integer
        model level = @level
        attr_writer :level

        def initialize → void
          @level = 0
        end

        def read → Integer ≜ level
          @level
        end

        def lift → void
          modifies level
          ensures  level′ = level + 1
          @level = @level + 1
        end

        def lower → void
          modifies level
          ensures  level′ = level - 1
          @level = @level - 1
        end

        def touch → void
          modifies level
          @level = @level + 1
        end

        def drop → void
          modifies level
          raises   Refused ensures level′ = level - 2
          ensures  level′ = level
          @level = @level - 2
          raise new Refused("dropped")
        end

        def refuse → void
          modifies level
          raises   Refused when level < 0
          ensures  level′ = level + 1
          raise new Refused("refused") if @level < 0
          @level = @level + 1
        end

        overridable def shake → void
          modifies level
          @level = @level - 1
        end

        def sink(depth :: Integer) → void
          requires depth ≤ 0
          modifies level
          ensures  level′ = level - depth
          @level = @level - depth
        end

        def shift → void
          modifies self
          ensures  level′ = level + 1
          @level = @level + 1
        end
      end

      class Ratchet < Gauge
        var @steps :: Integer
        let @marks :: own Array⟨Integer⟩
        model steps :: Integer
        model steps = @steps
        model marks :: seq⟨Integer⟩
        model marks = @marks

        constraint level ≤ level′
        constraint steps ≤ steps′
        constraint marks ⊑ marks′

        def initialize → void
          @steps = 0
          @marks = new Array⟨Integer⟩()
          super()
        end

        def count → Integer ≜ steps
          @steps
        end

        def step → void
          modifies steps, marks
          @steps = @steps + 1
          @marks << @steps
        end

        override def shake → void
        end
      end

      extern class Device
        def initialize → void
        def poke → void
      end

      class Meter < Device
        var @reads :: Integer
        let @marks :: own Array⟨Integer⟩
        model reads :: Integer
        model reads = @reads
        model marks :: seq⟨Integer⟩
        model marks = @marks

        constraint reads ≤ reads′
        constraint marks ⊑ marks′

        def initialize → void
          super()
          @reads = 0
          @marks = new Array⟨Integer⟩()
        end
      end

      class Probe
        def known(ratchet :: Ratchet) → void
          modifies ratchet
          let before = ratchet.count
          ratchet.step
          assert ratchet.count ≥ before
        end

        def inherited(ratchet :: Ratchet) → void
          modifies ratchet
          let before = ratchet.read
          ratchet.lower
          assert ratchet.read ≥ before
        end

        def written(ratchet :: Ratchet) → void
          modifies ratchet
          let before = ratchet.read
          ratchet.level = before - 1
          assert ratchet.read ≥ before
        end
      end
    PARFE
    assert_equal(
      [
        "78:2: the constraint `level ≤ level′` does not hold of `lower`, which `Ratchet` inherits from `Gauge`",
        "78:2: the constraint `level ≤ level′` does not hold of `touch`, which `Ratchet` inherits from `Gauge`",
        "78:2: the constraint `level ≤ level′` does not hold of `drop`, which `Ratchet` inherits from `Gauge`, where it raises `Refused`",
        "78:2: the constraint `level ≤ level′` does not hold of `level=`, which `Ratchet` inherits from `Gauge`",
        "79:2: the constraint `steps ≤ steps′` does not hold of `shift`, which `Ratchet` inherits from `Gauge`",
        "80:2: the constraint `marks ⊑ marks′` does not hold of `shift`, which `Ratchet` inherits from `Gauge`",
        "137:4: cannot prove `ratchet.read ≥ before`",
        "144:4: cannot prove `ratchet.read ≥ before`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # The invariants of a class hold of the methods that it inherits, by their contracts, as its constraints do
  def test_invariants_of_inherited_methods
    errors = check(<<~PARFE)
      class Refused < StandardError
      end

      class Gauge
        var @level :: Integer
        model level :: Integer
        model level = @level
        attr_writer :level

        def initialize → void
          ensures level′ = 0
          @level = 0
        end

        def read → Integer ≜ level
          @level
        end

        def lift → void
          modifies level
          ensures  level′ = level + 1
          @level = @level + 1
        end

        def lower → void
          modifies level
          ensures  level′ = level - 1
          @level = @level - 1
        end

        def touch → void
          modifies level
          @level = @level + 1
        end

        def drop → void
          modifies level
          raises   Refused ensures level′ = level - 2
          ensures  level′ = level
          @level = @level - 2
          raise new Refused("dropped")
        end

        def refuse → void
          modifies level
          raises   Refused when level < 0
          ensures  level′ = level + 1
          raise new Refused("refused") if @level < 0
          @level = @level + 1
        end

        def sink(depth :: Integer) → void
          requires depth ≤ 0
          modifies level
          ensures  level′ = level - depth
          @level = @level - depth
        end

        private def reset → void
          modifies level
          ensures  level′ = -1
          @level = -1
        end
      end

      # The methods that a class inherits keep its invariant by their contracts
      class Floor < Gauge
        invariant level ≥ 0

        def positive → Integer
          ensures result ≥ 0
          read
        end
      end

      # The `initialize` that a class inherits gives the object a state with the invariant
      class High < Gauge
        invariant level ≥ 1
      end

      # An invariant of the instance variables of the class, which the methods that it inherits do not change
      class Counted < Gauge
        var @steps :: Integer
        invariant @steps ≥ 0

        def initialize → void
          @steps = 0
          super()
        end

        def step → void
          modifies @steps
          @steps = @steps + 1
        end
      end

      class Roll
        let @floor :: Integer
        let @marks :: own Array⟨Integer⟩
        var @size :: Integer
        var @tag :: Integer
        model floor :: Integer
        model floor = @floor
        model marks :: seq⟨Integer⟩
        model marks = @marks
        model size :: Integer
        model size = @size
        attr_reader :tag

        def initialize(floor :: Integer) → void
          raises Refused
          ensures marks′ = [] ∧ size′ = 0
          raise new Refused("no") if floor > 100
          @floor = floor
          @marks = new Array⟨Integer⟩()
          @size = 0
          @tag = 0
        end

        def count → Integer ≜ marks.size
          @marks.size
        end

        def mark(value :: Integer) → void
          requires value > 0
          modifies marks, size
          ensures marks′ = marks + [value]
          ensures size′ = size + 1
          @marks << value
          @size = @size + 1
        end
      end

      # The invariants hold where an inherited method begins, and not where the inherited `initialize` does. The readers,
      # the methods without `modifies`, and the methods of `extern` change nothing that an invariant reads.
      class Positive < Roll
        invariant ∀ x ∈ marks. x > 0
        invariant floor ≥ 0
        invariant size ≥ 0
        invariant size ≠ -1
      end
    PARFE
    assert_equal(
      [
        "68:2: the invariant `level ≥ 0` does not hold after `lower`, which `Floor` inherits from `Gauge`",
        "68:2: the invariant `level ≥ 0` does not hold after `touch`, which `Floor` inherits from `Gauge`",
        "68:2: the invariant `level ≥ 0` does not hold after `drop`, which `Floor` inherits from `Gauge`, where it raises `Refused`",
        "68:2: the invariant `level ≥ 0` does not hold after `reset`, which `Floor` inherits from `Gauge`",
        "68:2: the invariant `level ≥ 0` does not hold after `level=`, which `Floor` inherits from `Gauge`",
        "78:2: the invariant `level ≥ 1` does not hold after `initialize`, which `High` inherits from `Gauge`",
        "78:2: the invariant `level ≥ 1` does not hold after `lower`, which `High` inherits from `Gauge`",
        "78:2: the invariant `level ≥ 1` does not hold after `touch`, which `High` inherits from `Gauge`",
        "78:2: the invariant `level ≥ 1` does not hold after `drop`, which `High` inherits from `Gauge`, where it raises `Refused`",
        "78:2: the invariant `level ≥ 1` does not hold after `reset`, which `High` inherits from `Gauge`",
        "78:2: the invariant `level ≥ 1` does not hold after `level=`, which `High` inherits from `Gauge`",
        "138:2: the invariant `floor ≥ 0` does not hold after `initialize`, which `Positive` inherits from `Roll`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # The object that `new` makes has the invariants of its classes. Where no `initialize` of the program makes it, its
  # instance variables are nil, which the invariants hold of; an `initialize` calls `super` where a superclass has
  # invariants, which its `initialize` gives the object; and the refinement of an instance variable that takes nil
  # holds of nil, which it is until it is assigned.
  def test_invariants_of_new_objects
    errors = check(<<~'PARFE')
      # The methods begin with `@x ≠ nil`, which `new` does not give
      class Empty
        var @x :: Integer?
        invariant @x ≠ nil

        def get → Integer
          ensures result = 7
          let x = @x
          x.nil? ? 0 : 7
        end
      end

      class Optional
        var @x :: Integer?
        invariant @x = nil ∨ @x > 0
      end

      # `new` of an exception runs the `initialize` of `extern`
      class Failed < StandardError
        var @code :: Integer?
        invariant @code ≠ nil
      end

      # The objects of the classes that inherit it have nil in `@y`
      class Shape
        var @y :: Integer?
        invariant @y ≠ nil

        abstract def name → Integer
      end

      class Square < Shape
        def initialize → void
        end

        override def name → Integer
          1
        end
      end

      class Base
        var @z :: Integer?
        invariant @z ≠ nil

        def initialize → void
          @z = 1
        end
      end

      class Skipping < Base
        def initialize → void
        end
      end

      class Calling < Base
        def initialize → void
          super()
        end
      end

      class Plain
        var @w :: Integer?

        def initialize → void
          @w = 1
        end
      end

      # `Plain` has no invariant
      class Free < Plain
        def initialize → void
        end
      end

      class Refined
        var @limit :: Integer? where @limit = nil ∨ @limit > 0
        var @count :: Integer? where @count ≠ nil
      end
    PARFE
    assert_equal(
      [
        "4:2: the invariant `@x ≠ nil` does not hold of the object that `new` makes, as no `initialize` of `Empty` or of a superclass assigns its instance variables",
        "21:2: the invariant `@code ≠ nil` does not hold of the object that `new` makes, as no `initialize` of `Failed` or of a superclass assigns its instance variables",
        "27:2: the invariant `@y ≠ nil` does not hold of the object that `new` makes, as no `initialize` of `Shape` or of a superclass assigns its instance variables",
        "51:6: `initialize` returns before it calls `super`",
        "77:2: `@count` is nil until it is assigned, and nil may not be `{ @count :: Integer | nil where @count ≠ nil }`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # The invariants of the classes that inherit a class hold where its methods call what can run their methods
  # and they begin with: a call that changes something, a method of the program, the block, and `new`
  def test_invariants_of_the_classes_that_inherit
    errors = check(<<~'PARFE')
      class Log
        var @size :: Integer

        def initialize → void
          @size = 0
        end

        def note → void
          modifies @size
          @size = @size + 1
        end
      end

      class Gauge
        var @level :: Integer
        attr_reader :level

        def initialize → void
          ensures level′ = 0
          @level = 0
        end

        overridable def step → Integer
          ensures result ≥ 0
          0
        end

        overridable def half → Integer
          0
        end

        overridable def bump → void
          modifies @level
          @level = @level - 1
        end

        def reset → void
          modifies @level
          ensures level′ = 0
          @level = 0
        end

        # `step` is the method of a `Careful` too, which begins with `level ≥ 0`
        def work → Integer
          modifies @level
          ensures level′ = 0
          @level = -5
          let n = step
          @level = 0
          n
        end

        # Another object can call the object back
        def tell(log :: Log) → void
          modifies @level, log
          ensures level′ = 0
          @level = -5
          log.note
          @level = 0
        end

        # The block is the code of the caller, which calls the methods of the object
        def each_tick(&blk :: λ() → void) → void
          modifies @level
          ensures level′ = 0
          @level = -5
          yield
          @level = 0
        end

        # The `initialize` of a class of the program can read the object
        def spawn → Log
          modifies @level
          ensures level′ = 0
          @level = -5
          let log = new Log()
          @level = 0
          log
        end

        # A method of the program reads the object as it is
        def read → Integer
          modifies @level
          ensures level′ = 0
          @level = -5
          let n = half
          @level = 0
          n
        end

        private def drop → void
          modifies @level
          ensures level′ = 0
          @level = -5
          step
          @level = 0
        end

        def sink → void
          modifies @level
          ensures level′ = 0
          @level = -9
          step
          @level = 0
        end

        # The object is as its class needs it where the calls are
        def settle → Integer
          modifies @level
          ensures level′ = 0
          @level = 5
          let n = step + half
          @level = 0
          n
        end

        def twice → Integer
          step + step
        end

        # An object of the class is not one of every class that inherits it
        def floor → Integer
          ensures result ≥ 0
          @level
        end

        def calm(&blk :: λ() → void) → void
          yield
          yield
        end

        # `bump` returns with the invariants of the class of the object, whatever its contract says
        def shake → void
          modifies @level
          ensures level′ = 0
          bump
          bump
          @level = 0
        end
      end

      class Careful < Gauge
        # The invariant is read where the class is written
        measure least → Integer ≜ 0

        invariant level ≥ least

        override def step → Integer
          ensures result ≥ 0
          level
        end

        override def half → Integer
          ensures result ≥ 0
          level
        end

        override def bump → void
          modifies @level
          ensures level′ = 0
          reset
        end
      end

      class Mid < Gauge
        var @extra :: Integer
        attr_reader :extra

        def initialize → void
          ensures level′ = 0
          ensures extra′ = 1
          @extra = 1
          super()
        end

        def lower → void
          modifies @extra
          ensures extra′ = 1
          @extra = -1
          step
          @extra = 1
        end
      end

      # An invariant of the state of `Mid`, which the methods of `Gauge` do not change
      class Deep < Mid
        invariant extra ≥ 0

        override def step → Integer
          ensures result ≥ 0
          extra
        end
      end

      # The invariants of `Careful` are not those of an object of another class that inherits `Gauge`
      class Loose < Gauge
        def dip → Integer
          modifies @level
          bump
          step
        end
      end

      # A class with type parameters, whose invariant the other methods keep
      class Box⟨T⟩ < Gauge
        invariant level ≥ -5

        override def bump → void
          modifies @level
          ensures level′ = 0
          reset
        end
      end

      class Tank
        var @fill :: Integer
        invariant @fill ≥ 0

        def initialize → void
          @fill = 0
        end

        def pour → void
          modifies @fill
          @fill = @fill + 1
        end
      end

      # The methods of `Tank` keep its invariant, which a class that inherits it does not prove again
      class Twin < Tank
        def pour_twice → void
          modifies @fill
          pour
          pour
        end
      end
    PARFE
    assert_equal(
      [
        "48:12: the invariant `level ≥ least` of `Careful` does not hold before calling `step`",
        "58:8: the invariant `level ≥ least` of `Careful` does not hold before calling `note`",
        "67:4: the invariant `level ≥ least` of `Careful` does not hold before `yield`",
        "76:18: the invariant `level ≥ least` of `Careful` does not hold before `new` of `Log`",
        "86:12: the invariant `level ≥ least` of `Careful` does not hold before calling `half`",
        "95:4: the invariant `level ≥ least` of `Careful` does not hold before calling `step`",
        "103:4: the invariant `level ≥ least` of `Careful` does not hold before calling `step`",
        "103:4: the invariant `level ≥ -5` of `Box` does not hold before calling `step`",
        "124:4: the postcondition `result ≥ 0` of `floor` does not hold",
        "180:4: the invariant `extra ≥ 0` of `Deep` does not hold before calling `step`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # An object that is being made has the invariants of the classes with an `initialize` of their own where the
  # `initialize` of a superclass begins, and those of the others once the `initialize` that they inherit has run
  def test_invariants_of_the_classes_that_inherit_in_initialize
    errors = check(<<~'PARFE')
      class Gauge
        var @level :: Integer
        var @hint :: Integer?
        attr_reader :level, :hint

        def initialize(start :: Integer) → void
          requires start ≥ 0
          ensures level′ = start
          @level = start
          setup
          @level = -1
          setup
          @level = start
        end

        overridable def setup → void
        end
      end

      # The `initialize` that it inherits gives its objects their first state, and calls `setup` on them
      class Careful < Gauge
        invariant level ≥ 0

        override def setup → void
          assert level ≥ 0
        end
      end

      # Its own `initialize` proves its invariant before `super`, so `Gauge#initialize` begins with it
      class Counted < Gauge
        var @extra :: Integer
        invariant @extra ≥ 0

        def initialize → void
          @extra = 0
          super(0)
        end

        override def setup → void
          assert @extra ≥ 0
        end
      end

      class Mid < Gauge
        var @extra :: Integer
        attr_reader :extra

        def initialize → void
          ensures level′ = 0
          ensures extra′ = 1
          @extra = 1
          super(0)
          setup
          @extra = -1
          setup
          @extra = 1
        end
      end

      # It inherits the `initialize` of `Mid`, whose `super` is before its invariants hold. `Gauge#initialize` does not know
      # what `Mid#initialize` assigned before, so `extra ≥ 0` is not known where it calls `setup`
      class Deep < Mid
        invariant level ≥ 0
        invariant extra ≥ 0
      end

      class Marked < Gauge
        var @mark :: Integer?
        attr_reader :mark

        def initialize → void
          ensures mark′ = nil
          @mark = -1
          super(0)
          @mark = nil
        end
      end

      # What its own `initialize` proves before `super` holds where the `initialize` of `Marked` calls `super`
      class Own < Marked
        invariant mark = nil ∨ mark ≥ 0

        def initialize → void
          super()
        end
      end
    PARFE
    assert_equal(
      [
        "10:4: the invariant `extra ≥ 0` of `Deep` does not hold before calling `setup`",
        "12:4: the invariant `level ≥ 0` of `Careful` does not hold before calling `setup`",
        "12:4: the invariant `level ≥ 0` of `Deep` does not hold before calling `setup`",
        "12:4: the invariant `extra ≥ 0` of `Deep` does not hold before calling `setup`",
        "55:4: the invariant `extra ≥ 0` of `Deep` does not hold before calling `setup`",
        "74:4: the invariant `mark = nil ∨ mark ≥ 0` of `Own` does not hold before calling `initialize`",
        "84:4: the invariant `mark = nil ∨ mark ≥ 0` does not hold before calling `initialize`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # A refinement with a quantifier or a sum is written with the assertions of a query, for its indexes and its
  # sequences, of a parameter, of a field of a `data`, and of a value that a call returns
  def test_quantified_refinements
    assert_errors [
      "30:22: `starts` may not be `{ starts :: frozen Array⟨Integer⟩ where starts.size > 0 ∧ ∀ i ∈ 1...starts.size. starts->elements[i - 1] < starts->elements[i] }`"
    ], <<~PARFE
      type ascending = { xs :: frozen Array⟨Integer⟩ where ∀ i ∈ 1...xs.size. xs->elements[i - 1] < xs->elements[i] }

      data Steps(starts :: frozen Array⟨Integer⟩ where starts.size > 0 ∧ ∀ i ∈ 1...starts.size. starts->elements[i - 1] < starts->elements[i])
      end

      class Reader
        def first(xs :: frozen Array⟨Integer⟩ where ∀ i ∈ 0...xs.size. xs->elements[i] > 0) → Integer
          requires xs.size > 0
          ensures result > 0
          xs.fetch(0)
        end

        def increasing(steps :: Steps) → bool
          requires steps.starts.size > 1
          ensures result
          steps.starts.fetch(0) < steps.starts.fetch(1)
        end

        def total(xs :: frozen Array⟨Integer⟩ where (Σ x ∈ xs->elements. x) = 10) → bool
          ensures (Σ x ∈ xs->elements. x) > 5
          true
        end

        def made → ascending
          [1, 2, 3]
        end

        def wrong(starts :: frozen Array⟨Integer⟩) → Steps
          requires starts.size > 1
          new Steps(starts: starts)
        end
      end
    PARFE
  end

  # The invariants of a `data` hold of each of its values, which do not change: `new` and `with` prove them of the
  # fields of the value that they make, and the facts of a value of the `data` say them
  def test_invariants_of_data
    errors = check(<<~PARFE)
      data Src(content :: frozen String)
      end

      data Loc(source :: Src, start_pos :: Integer, end_pos :: Integer)
        invariant 0 ≤ start_pos ∧ start_pos ≤ end_pos ∧ end_pos ≤ source.content.bytesize

        def size → Integer
          ensures result ≥ 0
          end_pos - start_pos
        end
      end

      data Ascending(items :: frozen Array⟨Integer⟩)
        invariant ∀ i ∈ 1...items.size. items->elements[i - 1] < items->elements[i]
      end

      data Other(start_pos :: Integer, end_pos :: Integer)
      end

      module Helper
        invariant true
      end

      class User
        def make(source :: Src, a :: Integer, b :: Integer) → Loc
          requires 0 ≤ a ∧ a ≤ b ∧ b ≤ source.content.bytesize
          new Loc(source: source, start_pos: a, end_pos: b)
        end

        def empty(source :: Src, a :: Integer) → Loc
          new Loc(source: source, start_pos: a, end_pos: a)
        end

        def shrink(loc :: Loc) → Loc
          loc.with(end_pos: loc.start_pos)
        end

        def grow(loc :: Loc) → Loc
          loc.with(end_pos: loc.end_pos + 1)
        end

        def same(loc :: Loc) → Loc
          loc.with
        end

        def either(x :: Loc | Other) → Loc | Other
          x.with(end_pos: 0)
        end

        def first_two(a :: Ascending) → bool
          requires a.items.size > 1
          ensures result
          a.items.fetch(0) < a.items.fetch(1)
        end

        def made → Ascending
          new Ascending(items: [1, 2, 3])
        end

        def descending → Ascending
          new Ascending(items: [2, 1])
        end
      end

      lemma size_nonnegative: ∀ loc :: Loc. loc.end_pos - loc.start_pos ≥ 0
      end

      lemma used: ∀ source :: Src. source = source
        assert Loc(source, 0, 0).end_pos ≥ 0 by size_nonnegative(Loc(source, 0, 0))
        assert Loc(source, 1, 0).end_pos - Loc(source, 1, 0).start_pos ≥ 0 by size_nonnegative(Loc(source, 1, 0))
        show source = source
      end
    PARFE
    assert_equal(
      [
        "21:2: an invariant is in the body of a class or a `data`",
        "31:8: the invariant `0 ≤ start_pos ∧ start_pos ≤ end_pos ∧ end_pos ≤ source.content.bytesize` of `Loc` does not hold of the value that `new` makes",
        "39:4: the invariant `0 ≤ start_pos ∧ start_pos ≤ end_pos ∧ end_pos ≤ source.content.bytesize` of `Loc` does not hold of the value that `with` makes",
        "47:6: `with` of a `data` with invariants is called on a receiver of the `data` only, and not of `Loc | Other`",
        "61:8: the invariant `∀ i ∈ 1...items.size. items->elements[i - 1] < items->elements[i]` of `Ascending` does not hold of the value that `new` makes",
        "70:91: `Loc(source, 1, 0)` may not be `Loc`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # An invariant of a `data` reads the state of the objects in its fields that do not change, as a frozen array, and
  # through the fields of another `data`: the value does not see what other code does to an array or a string that
  # it is given and keeps, which `new` proved the invariant of
  def test_invariants_of_data_read_objects_that_do_not_change
    assert_errors [
      "6:12: the invariant `items.size > 0` of a `data` reads an object that can change after the value is made: write its field `frozen T`",
      "10:12: the invariant `name.size > 0` of a `data` reads an object that can change after the value is made: write its field `frozen T`",
      "18:12: the invariant `inner.items.size ≥ count` of a `data` reads an object that can change after the value is made: write its field `frozen T`"
    ], <<~PARFE
      data Kept(items :: frozen Array⟨Integer⟩)
        invariant items.size > 0
      end

      data Shared(items :: Array⟨Integer⟩)
        invariant items.size > 0
      end

      data Named(name :: String)
        invariant name.size > 0
      end

      data Nested(kept :: Kept, count :: Integer)
        invariant kept.items.size ≥ count
      end

      data Deep(inner :: Shared, count :: Integer)
        invariant inner.items.size ≥ count
      end
    PARFE
  end

  def test_refinements_of_parameters
    errors = check(<<~PARFE)
      measure double(n :: Integer where n ≥ 0) → Integer ≜ n + n

      class Window
        let @entries :: own Array⟨Integer⟩
        model entries :: seq⟨Integer⟩
        model entries = @entries

        def initialize → void
          @entries = new Array⟨Integer⟩()
        end

        def take(count :: Integer where count ≥ 0) → Integer
          ensures result = count
          assert count ≥ 0
          count
        end

        def half(count :: Integer where count ≥ 0) → Integer ≜ count + 1
          count + 1
        end

        def at(index :: Integer where index ≥ 0) → Integer
          requires index < entries.size
          ensures  result = entries[index]
          @entries.fetch(index)
        end

        def known(n :: Integer, m :: Integer) → Integer
          requires n ≥ 0
          ensures  result = half(n)
          let a = take(n)
          let b = take(m)
          if m > 0
            let c = take(m)
          end
          half(n)
        end

        overridable def grow(by :: Integer where by > 0) → void
        end

        def push(value :: Integer where value ≠ 0) → void
          modifies entries
          ensures  entries′ = entries + [value]
          @entries << value
        end
      end

      class Wide < Window
        def initialize → void
          super()
        end

        override def grow(by :: Integer) → void
        end
      end

      class Narrow < Window
        def initialize → void
          super()
        end

        override def grow(by :: Integer where by > 5) → void
        end
      end

      interface Sized
        abstract def resize(to :: Integer where to ≥ 0) → void
      end

      extern class Device
        def initialize → void
        def poke(times :: Integer where times > 0) → void
      end

      class Probe
        def probe(device :: Device, window :: Window) → void
          modifies device, window
          device.poke(1)
          device.poke(0)
          window.push(0)
          window.push(2)
          let x = window.at(0)
          let y = window.at(-1)
          assert window.half(3) = 4
        end
      end

      class Defaults
        def scaled(by = 0 :: Integer where by > 0, offset: -1 :: Integer where offset ≥ 0, limit: :: Integer where limit ≥ offset) → Integer
          by + offset
        end

        def lambdas → Integer
          let pick = ->(index :: Integer where index ≥ 0) { index + 1 }
          let a = pick.call(1)
          let b = pick.call(-1)
          a + b
        end

        def assigned(count :: Integer where count ≥ 0) → Integer
          let more = count + 1
          assert more > 0
          more
        end
      end

      type bounded = { n :: Integer where n ≤ limit }
      data Span(low :: Integer, high :: Integer where high ≥ low)
      end
    PARFE
    assert_equal(
      [
        "30:27: `n` is `Integer`, and `count` of `half` is `{ count :: Integer where count ≥ 0 }`",
        "32:17: `m` may not be `{ count :: Integer where count ≥ 0 }`",
        "63:15: `grow` is not compatible with `Window#grow`: the parameter 1 takes `{ by :: Integer where by > 5 }`, not `{ by :: Integer where by > 0 }`",
        "80:16: `0` may not be `{ times :: Integer where times > 0 }`",
        "81:16: `0` may not be `{ value :: Integer where value ≠ 0 }`",
        "84:22: `-1` may not be `{ index :: Integer where index ≥ 0 }`",
        "90:121: `offset` is not `limit`, the value of the refinement, which is all that its formula reads",
        "90:18: `0` may not be `{ by :: Integer where by > 0 }`",
        "90:53: `-1` may not be `{ offset :: Integer where offset ≥ 0 }`",
        "97:22: `-1` may not be `{ index :: Integer where index ≥ 0 }`",
        "108:42: `limit` is not `n`, the value of the refinement, which is all that its formula reads",
        "109:57: `low` is not `high`, the value of the refinement, which is all that its formula reads"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_parts_of_sequences_and_formulas_of_arrays
    errors = check(<<~PARFE)
      class Journal
        let @lines :: own Array⟨Integer⟩
        model lines :: seq⟨Integer⟩
        model lines = @lines

        def initialize → void
          ensures lines′ = []
          @lines = new Array⟨Integer⟩()
        end

        def add(line :: Integer) → void
          modifies lines
          ensures  lines′ = lines + [line]
          @lines << line
        end

        # The formula of a method that returns an `Array` is the sequence of its elements
        def recent(count :: Integer where count ≥ 0) → fresh Array⟨Integer⟩ ≜ lines.last(count)
          @lines.last(count)
        end

        def oldest(count :: Integer where count ≥ 0) → fresh Array⟨Integer⟩ ≜ lines.first(count)
          @lines.take(count)
        end

        def wrong(count :: Integer where count ≥ 0) → fresh Array⟨Integer⟩ ≜ lines.last(count)
          @lines.first(count)
        end

        def longer(count :: Integer where count ≥ 0) → fresh Array⟨Integer⟩ ≜ lines.last(count)
          @lines.last(count + 1)
        end

        def same(xs :: Array⟨Integer⟩) → Array⟨Integer⟩ ≜ xs
          xs
        end

        def symbols → fresh Array⟨Symbol⟩ ≜ lines.first(1)
          new Array⟨Symbol⟩()
        end

        def head → fresh Array⟨Integer⟩ ≜ lines.first
          @lines.first(1)
        end

        def size → Integer ≜ lines.size
          @lines.size
        end

        # A contract calls the method as the sequence
        def newest → Integer?
          ensures size > 0 ⇒ result = recent(1)[0]
          ensures size = 0 ⇒ result = nil
          @lines.last
        end
      end

      class Probe
        def known → void
          let journal = new Journal()
          journal.add(1)
          journal.add(2)
          journal.add(3)
          let recent = journal.recent(2)
          assert recent.size = 2
          assert recent->elements = [2, 3]
          let first = recent.fetch(0)
          assert first = 2
          assert journal.recent(2) = [2, 3]
          assert journal.recent(5) = [1, 2, 3]
          assert journal.recent(0) = []
          assert journal.oldest(2) = [1, 2]
          assert 3 ∈ journal.recent(1)
          assert journal.recent(2) = [1, 2]
          check! journal.recent(2) ≠ nil
        end

        def lengths(journal :: Journal, count :: Integer where count ≥ 0) → void
          let recent = journal.recent(count)
          assert recent.size ≤ count
          assert recent.size ≤ journal.size
          if journal.size >= count
            assert recent.size = count
          end
          assert recent.size = count
        end

        # The parts of a sequence
        def parts(xs :: Array⟨Integer⟩, n :: Integer where n ≥ 0) → Integer
          requires n ≤ xs.size
          ensures  xs->elements.first(n) + xs->elements.last(xs.size - n) = xs->elements
          ensures  xs->elements.first(n).size = n
          ensures  xs->elements.first(n) ⊑ xs->elements
          ensures  ∀ x ∈ xs->elements.first(n). x ∈ xs->elements
          ensures  n > 0 ⇒ xs->elements.first(n)[0] = xs->elements[0]
          ensures  n > 0 ⇒ xs->elements.last(n)[n - 1] = xs->elements[xs.size - 1]
          ensures  xs->elements.first(xs.size + 1) = xs->elements
          ensures  xs->elements.last(n).size = n + 1
          0
        end

        # What `first`, `last`, and `take` of an `Array` give
        def arrays(xs :: Array⟨Integer⟩) → void
          requires xs.size = 3
          let front = xs.first(2)
          assert front->elements = [xs->elements[0], xs->elements[1]]
          let back = xs.last(2)
          assert back->elements = [xs->elements[1], xs->elements[2]]
          let taken = xs.take(5)
          assert taken->elements = xs->elements
          assert back->elements = front->elements
        end
      end
    PARFE
    assert_equal(
      [
        "27:4: `wrong` does not return `lines.last(count)`",
        "31:4: `longer` does not return `lines.last(count)`",
        "34:64: `same` returns `Array⟨Integer⟩`, and its formula is `Array⟨Integer⟩`: the formula of a method that returns an `Array` is the sequence of its elements, `seq⟨Integer⟩`",
        "35:4: `same` does not return `xs`",
        "38:46: `symbols` returns `fresh Array⟨Symbol⟩`, and its formula is `seq⟨Integer⟩`: the formula of a method that returns an `Array` is the sequence of its elements, `seq⟨Symbol⟩`",
        "39:4: `symbols` does not return `lines.first(1)`",
        "42:50: `first` of a sequence takes the number of the elements, as `s.first(2)`",
        "74:4: cannot prove `journal.recent(2) = [1, 2]`",
        "75:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "85:4: cannot prove `recent.size = count`",
        "99:4: the postcondition `xs->elements.last(n).size = n + 1` of `parts` does not hold",
        "111:4: cannot prove `back->elements = front->elements`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_contracts_of_methods_without_bodies
    errors = check(<<~PARFE)
      # The errors of the contracts of the methods without bodies are reported where they are declared
      extern class Meter
        var @level :: Integer
        attr_reader :level

        def read → Integer
          ensures result = level
          ensures result ≥ nothing
        def bump(by :: Integer) → void
          requires by > nope
          modifies @level
          raises   IOError ensures level′ = missing
          raises   EOFError when by > most
        # A product of two parameters is read by a call that gives a literal for one
        def scaled(by :: Integer) → Integer
          ensures result = level * by
        def share(parts :: Integer) → Integer
          ensures result = level / parts
        def self.zero → Integer
          ensures result = none
        # The type parameters of a method are in its contract
        def pick⟨U⟩(value :: U) → U
          ensures result = value
          ensures result = other
      end

      interface Sized
        abstract def size → Integer
          ensures result ≥ least
      end

      class Shape
        abstract def area → Integer
          ensures result ≥ floor
      end

      class Probe
        def run(meter :: Meter, by :: Integer) → void
          modifies meter
          raises IOError, EOFError
          let double = meter.scaled(2)
          assert double = meter.level * 2
          let half = meter.share(2)
          assert half = meter.level / 2
          let some = meter.scaled(by)
          assert some = 0
          meter.bump(1)
        end
      end
    PARFE
    assert_equal(
      [
        "46:4: cannot prove `some = 0`",
        "10:18: `nope` is not a parameter or a variable",
        "8:23: `nothing` is not a parameter or a variable",
        "12:40: `missing` is not a parameter or a variable",
        "13:32: `most` is not a parameter or a variable",
        "24:21: `other` is not a parameter or a variable",
        "20:21: `none` is not a parameter or a variable",
        "29:23: `least` is not a parameter or a variable",
        "34:23: `floor` is not a parameter or a variable"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_in_the_contracts_of_extern
    errors = check(<<~PARFE)
      type amount = { n :: Integer where n > 0 }

      data Entry(kind :: :deposit | :withdrawal, amount :: amount, memo :: String)
        def deposit? → bool ≜ kind = :deposit
          kind == :deposit
        end
      end

      class Probe
        let @limit :: Integer

        def initialize(limit :: Integer) → void
          @limit = limit
        end

        # A block of one expression is a formula of its parameter, which the contracts of the prelude call
        def large(entries :: Array⟨Entry⟩, least :: Integer) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry ∈ entries->elements ∧ entry.amount ≥ least
          ensures ∀ entry ∈ entries->elements. entry.amount ≥ least ⇒ entry ∈ result->elements
          ensures result.size ≤ entries.size
          entries.select { |entry| entry.amount >= least }
        end

        # It reads the instance variables and calls the methods with formulas
        def limited(entries :: Array⟨Entry⟩) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry.kind = :deposit ∧ entry.amount ≤ @limit
          entries.select { |entry| entry.deposit? && entry.amount <= @limit }
        end

        def small(entries :: Array⟨Entry⟩, least :: Integer) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry.amount < least
          ensures ∀ entry ∈ entries->elements. entry.amount < least ⇒ entry ∈ result->elements
          ensures result.size ≤ entries.size
          entries.reject { |entry| entry.amount >= least }
        end

        def checks(entries :: Array⟨Entry⟩) → void
          let deposits = entries.all? { |entry| entry.kind == :deposit }
          let some = entries.any? { |entry| entry.kind == :deposit }
          let none = entries.none?(&:deposit?)
          if entries.size > 0
            let first = entries.fetch(0)
            assert deposits ⇒ first.kind = :deposit
            assert none ⇒ first.kind = :withdrawal
            assert first.kind = :deposit ⇒ some
            assert deposits ⇒ ¬none
            assert some ⇒ first.kind = :deposit
          end
        end

        def found(entries :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ result ∈ entries->elements ∧ result.kind = :deposit
          ensures result = nil ⇒ ∀ entry ∈ entries->elements. entry.kind = :withdrawal
          entries.find { |entry| entry.kind == :deposit }
        end

        def amounts(entries :: Array⟨Entry⟩) → fresh Array⟨Integer⟩
          ensures result.size = entries.size
          ensures ∀ i ∈ 0...entries.size. result->elements[i] = entries->elements[i].amount
          entries.map { |entry| entry.amount }
        end

        def doubled(entries :: Array⟨Entry⟩) → fresh Array⟨Integer⟩
          ensures ∀ i ∈ 0...entries.size. result->elements[i] = entries->elements[i].amount
          entries.map { |entry| entry.amount * 2 }
        end

        def smallest(entries :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ ∀ entry ∈ entries->elements. result.amount ≤ entry.amount
          ensures entries.size > 0 ⇒ result ≠ nil
          ensures entries.size = 0 ⇒ result = nil
          entries.min_by(&:amount)
        end

        def largest(entries :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ ∀ entry ∈ entries->elements. entry.amount ≤ result.amount
          ensures entries.size > 0 ⇒ result ≠ nil
          entries.max_by { |entry| entry.amount }
        end

        def not_largest(entries :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ ∀ entry ∈ entries->elements. entry.amount ≤ result.amount
          entries.min_by(&:amount)
        end

        # What a block that is not such an expression gives is not known
        def memos(entries :: Array⟨Entry⟩, memo :: String) → fresh Array⟨Entry⟩
          ensures result.size ≤ entries.size
          ensures ∀ entry ∈ result->elements. entry ∈ entries->elements
          ensures ∀ entry ∈ result->elements. entry.kind = :deposit
          entries.select do |entry|
            var kind = entry.kind
            kind == :deposit
          end
        end

        def every(entries :: Array⟨Entry⟩) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry.kind = :deposit
          entries.filter { |entry| entry.kind == :deposit; true }
        end

        def filtered(entries :: Array⟨Entry⟩) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry ∈ entries->elements ∧ entry.kind = :deposit
          ensures ∀ entry ∈ entries->elements. entry.kind = :deposit ⇒ entry ∈ result->elements
          ensures result.size ≤ entries.size
          entries.filter { |entry| entry.kind == :deposit }
        end

        # `==` of strings is not `=`
        def named(entries :: Array⟨Entry⟩, memo :: String) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry.memo = memo
          entries.select { |entry| entry.memo == memo }
        end

        # A `break` leaves the method, which has not returned
        def broken(entries :: Array⟨Entry⟩) → void
          let found = entries.select { |entry| break [entry, entry] if entry.amount > 100; entry.kind == :deposit }
          assert found.size ≤ entries.size
          let kept = entries.select { |entry| entry.amount > 100 }
          assert kept.size ≤ entries.size
        end
      end
    PARFE
    assert_equal(
      [
        "47:6: cannot prove `some ⇒ first.kind = :deposit`",
        "65:4: the postcondition `∀ i ∈ 0...entries.size. result->elements[i] = entries->elements[i].amount` of `doubled` does not hold",
        "83:4: the postcondition `result ≠ nil ⇒ ∀ entry ∈ entries->elements. entry.amount ≤ result.amount` of `not_largest` does not hold",
        "91:4: the postcondition `∀ entry ∈ result->elements. entry.kind = :deposit` of `memos` does not hold",
        "99:4: the postcondition `∀ entry ∈ result->elements. entry.kind = :deposit` of `every` does not hold",
        "112:4: the postcondition `∀ entry ∈ result->elements. entry.memo = memo` of `named` does not hold",
        "118:4: cannot prove `found.size ≤ entries.size`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_expressions_of_blocks_in_contracts
    errors = check(<<~PARFE)
      data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String?)
      end

      class Journal
        let @entries :: own Array⟨Entry⟩
        let @floor :: Integer
        model entries :: seq⟨Entry⟩
        model entries = @entries

        def initialize(floor :: Integer) → void
          ensures entries′ = []
          @entries = new Array⟨Entry⟩()
          @floor = floor
        end

        def length → Integer ≜ entries.size
          @entries.size
        end

        def recent(count :: Integer where count ≥ 0) → fresh Array⟨Entry⟩ ≜ entries.last(count)
          @entries.last(count)
        end

        def above?(amount :: Integer) → bool ≜ amount > @floor
          amount > @floor
        end

        # The expression of a block calls the methods with formulas, of `self` too, whatever their formulas read
        def over(xs :: Array⟨Integer⟩) → fresh Array⟨Integer⟩
          ensures ∀ x ∈ result->elements. x > length ∧ x > @floor
          xs.select { |x| x > length && above?(x) }
        end

        # `if`, `!`, `||`, `nil?`, `-`, and `%` are of the formulas too
        def marked(xs :: Array⟨Entry⟩) → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ result->elements. entry.memo ≠ nil ∨ entry.amount % 2 = 0
          xs.reject { |entry| entry.memo.nil? && !(entry.amount % 2 == 0) }
        end

        def signed(xs :: Array⟨Entry⟩) → fresh Array⟨Integer⟩
          ensures ∀ i ∈ 0...xs.size. xs->elements[i].kind = :withdrawal ⇒ result->elements[i] = -xs->elements[i].amount
          ensures ∀ i ∈ 0...xs.size. xs->elements[i].kind = :deposit ⇒ result->elements[i] = xs->elements[i].amount + 1
          xs.map { |entry| if entry.kind == :deposit then entry.amount else -entry.amount end }
        end

        # A block holds of a value where what it gives is neither `nil` nor `false`
        def noted(xs :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ result.memo ≠ nil
          ensures result = nil ⇒ ∀ entry ∈ xs->elements. entry.memo = nil
          xs.find { |entry| entry.memo }
        end

        # The formula of a method that returns an array is a sequence, which the program does not have
        def lists(xs :: Array⟨Integer⟩) → void
          let found = xs.map { |x| recent(2) }
          if found.size > 0
            let first = found.fetch(0)
            assert first.size ≤ 2
          end
        end

        # `check!` does not run its call either
        def checked → void
          check! recent(2) ≠ nil
        end

        # A block that is a value of the method is not known
        def given(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → bool) → fresh Array⟨Integer⟩
          blk keeps xs
          ensures result.size ≤ xs.size
          ensures ∀ x ∈ result->elements. x > 0
          xs.select(&blk)
        end

        # A method that is not of the integers is not compared
        def longest(xs :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ result ∈ xs->elements
          ensures result ≠ nil ⇒ ∀ entry ∈ xs->elements. entry.amount ≤ result.amount
          xs.max_by { |entry| entry.amount > 0 }
        end
      end
    PARFE
    assert_equal(
      [
        "43:4: the postcondition `∀ i ∈ 0...xs.size. xs->elements[i].kind = :deposit ⇒ result->elements[i] = xs->elements[i].amount + 1` of `signed` does not hold",
        "58:6: cannot prove `first.size ≤ 2`",
        "64:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "72:4: the postcondition `result.size ≤ xs.size` of `given` does not hold",
        "72:4: the postcondition `∀ x ∈ result->elements. x > 0` of `given` does not hold",
        "79:4: the postcondition `result ≠ nil ⇒ ∀ entry ∈ xs->elements. entry.amount ≤ result.amount` of `longest` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_in_contracts_where_they_are_declared
    errors = check(<<~PARFE)
      # The contract of a method of `extern` calls the block of the method in its postconditions
      extern class Bag⟨T⟩
        let @items :: Array⟨T⟩
        attr_reader :items

        def pick(&blk :: λ(T) → unknown) → T?
          requires ∀ x ∈ items->elements. blk(x)
          ensures  result ≠ nil ⇒ blk(result)
          ensures  blk(result, result)
          ensures  blk(1)
          ensures  result ≠ nil ⇒ block(result)
        def keep(&blk :: λ(T) → unknown) → Bag⟨T⟩
          ensures ∀ x ∈ result.items->elements. blk(x)
        def rank(&blk :: λ(T) → Integer) → T?
          ensures result ≠ nil ⇒ ∀ x ∈ items->elements. blk(x) ≤ blk(result)
        def key⟨U⟩(&blk :: λ(T) → U) → T?
          ensures result ≠ nil ⇒ ∀ x ∈ items->elements. blk(x) ≤ blk(result)
        def sift(&blk :: λ(T) → unknown) → Bag⟨T⟩
          modifies self
          ensures ∀ x ∈ result.items->elements. blk(x)
      end

      interface Chooser
        abstract def choose(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → unknown) → Integer?
          ensures result ≠ nil ⇒ blk(result)
      end

      class Shelf
        let @books :: own Array⟨Integer⟩

        def initialize(books :: unique Array⟨Integer⟩) → void
          @books = books
        end

        def every(&blk :: λ(Integer) → unknown) → bool
          blk keeps self
          ensures result ⇒ ∀ x ∈ @books->elements. blk(x)
          @books.all? { |book| yield book }
        end

        def use(bag :: Bag⟨Integer⟩, least :: Integer) → void
          let kept = bag.keep { |x| x >= least }
          assert ∀ x ∈ kept.items->elements. x ≥ least
          let best = bag.rank { |x| x - least }
          if bag.items.size > 0 && !best.nil?
            let first = bag.items.fetch(0)
            assert best ≥ first
            assert best > first
          end
        end

        # A method with `modifies` can change what the block reads, so what its block gives is not known
        def change(bag :: Bag⟨Integer⟩, least :: Integer) → void
          modifies bag
          let sifted = bag.sift { |x| x >= least }
          assert ∀ x ∈ sifted.items->elements. x ≥ least
        end
      end
    PARFE
    assert_equal(
      [
        "37:51: the block `blk` is called in the postconditions of a method of `extern` only, where `blk(x)` is what the block of a call gives",
        "48:6: cannot prove `best > first`",
        "56:4: cannot prove `∀ x ∈ sifted.items->elements. x ≥ least`",
        "7:40: the block `blk` is called in the postconditions of a method of `extern` only, where `blk(x)` is what the block of a call gives",
        "9:13: the block `blk` takes 1 argument",
        "10:17: `1` is `1`, and the block `blk` takes `T`",
        "11:32: `block` is not a measure",
        "17:58: `blk(x)` is `U`, which is not an integer",
        "17:69: `blk(result)` is `U`, which is not an integer",
        "25:31: the block `blk` is called in the postconditions of a method of `extern` only, where `blk(result)` is what the block of a call gives"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # A `break` leaves a loop with the state where it is, where the invariants of the loop need not hold
  def test_states_that_a_break_leaves_a_loop_with
    errors = check(<<~PARFE)
      class Probe
        def self.found(xs :: Array⟨Integer⟩, n :: Integer) → Integer
          ensures result ≥ n ∨ result = -1
          var i = 0
          var found = -1
          while true
            invariant 0 ≤ i ∧ found = -1
            decreases xs.size - i
            if i >= xs.size
              break
            end
            let x = xs.fetch(i)
            if x >= n
              found = x
              break
            end
            i += 1
          end
          found
        end

        def self.broken(n :: Integer) → Integer
          ensures result ≥ 0
          var i = 0
          while i < n
            invariant i ≥ 0
            decreases n - i
            i = -1
            break
          end
          i
        end

        def self.until_broken(n :: Integer) → Integer
          ensures result ≥ 0
          var i = 0
          until i > n
            invariant i ≥ 0
            decreases n - i
            i = -1
            break if n > 5
            i = 0
          end
          i
        end

        def self.cleaned(n :: Integer) → Integer
          ensures result ≥ 0
          var i = 0
          while i < n
            invariant i ≥ 0
            decreases n - i
            begin
              i = -3
              break
            ensure
              i = 2
            end
          end
          i
        end

        def self.spoiled(n :: Integer) → Integer
          ensures result ≥ 0
          var i = 0
          while i < n
            invariant i ≥ 0
            decreases n - i
            begin
              break
            ensure
              i = -2
            end
          end
          i
        end

        def self.inner(n :: Integer) → Integer
          ensures result ≥ 0
          var i = 0
          while i < n
            invariant i ≥ 0
            decreases n - i
            var j = 0
            while j < n
              invariant j ≥ 0
              decreases n - j
              i = -7
              break
            end
            assert i = -7 ∨ i ≥ 0
            assert i ≥ 0
            break
          end
          i
        end

        def self.returned(n :: Integer) → Integer
          ensures result ≥ 0
          var i = 0
          while i < n
            invariant i ≥ 0
            decreases n - i
            begin
              i = -4
              break
            ensure
              return 1
            end
          end
          i
        end
      end
    PARFE
    assert_equal(
      [
        "31:4: the postcondition `result ≥ 0` of `broken` does not hold",
        # The loop does not end where `n ≤ 5`
        "39:6: `decreases n - i` of the loop does not decrease at the end of the loop",
        "44:4: the postcondition `result ≥ 0` of `until_broken` does not hold",
        "75:4: the postcondition `result ≥ 0` of `spoiled` does not hold",
        "92:6: cannot prove `i ≥ 0`",
        "95:4: the postcondition `result ≥ 0` of `inner` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_calls_that_a_break_leaves
    errors = check(<<~PARFE)
      class Journal
        var @count :: Integer
        attr_reader :count

        constraint count′ = count ∨ count′ ≥ 100

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        # The block can call the methods of the journal, so what `step` says is of the state after it only
        def step(&blk :: λ(Integer) → void) → void
          modifies @count
          ensures  count′ ≥ 200
          @count = @count - 5
          yield @count
          @count = 200
        end
      end

      class Probe
        # A `break` in the block leaves `step` where it calls the block: `step` has not returned, so its postconditions and
        # the constraints of its class are not known after the call
        def broken(journal :: Journal) → void
          modifies journal
          let before = journal.count
          journal.step { |count| break }
          assert journal.count = before ∨ journal.count ≥ 100
          assert journal.count ≥ 200
        end

        def whole(journal :: Journal) → void
          modifies journal
          let before = journal.count
          journal.step { |count| count + 1 }
          assert journal.count = before ∨ journal.count ≥ 100
          assert journal.count ≥ 200
        end
      end
    PARFE
    assert_equal(
      [
        "29:4: cannot prove `journal.count = before ∨ journal.count ≥ 100`",
        "30:4: cannot prove `journal.count ≥ 200`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # `super` is a call too: a `break` in its block leaves the method of the superclass where it calls the block
  def test_super_that_a_break_leaves
    errors = check(<<~PARFE)
      class Base
        var @n :: Integer

        def initialize → void
          @n = 0
        end

        attr_reader :n

        overridable def each(&blk :: λ(Integer) → void) → Integer
          modifies @n
          ensures result = 1
          ensures @n′ = 5
          yield 1
          @n = 5
          1
        end
      end

      class Child < Base
        override def each(&blk :: λ(Integer) → void) → Integer
          modifies @n
          let x = super() { |v| break 2 }
          assert x = 1
          assert n = 5
          x
        end
      end
    PARFE
    assert_equal(
      [
        # The override says nothing of what it returns, and its callers read the contract of `Base#each`
        "21:15: `each` is not compatible with `Base#each`: it does not ensure `result = 1`, which the parent does",
        "21:15: `each` is not compatible with `Base#each`: it does not ensure `@n′ = 5`, which the parent does",
        "24:4: cannot prove `x = 1`",
        "25:4: cannot prove `n = 5`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # What the syntax changes without a call that is written, in the rounds of loops and of blocks, and before `rescue`
  def test_what_the_syntax_changes_in_loops_and_blocks
    errors = check(<<~PARFE)
      class Counter
        var @count :: Integer
        attr_accessor :count

        def initialize → void
          @count = 0
        end

        def raise_to(limit :: Integer) → void
          modifies @count
          var i = 0
          let before = count
          while i < limit
            decreases limit - i
            self.count += 1
            i += 1
          end
          assert count = before
        end

        def bump → void
          modifies @count
          @count += 1
        end
      end

      class Adder
        def initialize(xs :: Array⟨Integer⟩) → void
          modifies xs
          xs << 1
        end

        def self.add(xs :: Array⟨Integer⟩) → void
          modifies xs
          requires xs.size = 1
          [1, 2].each { |_n| new self(xs) }
          assert xs.size = 1
        end
      end

      class Probe
        def operators(xs :: Array⟨Integer⟩, counter :: Counter) → void
          modifies xs, counter
          requires xs.size = 1 ∧ counter.count = 1
          var i = 0
          while i < 3
            decreases 3 - i
            xs[xs.size] ||= 5
            counter.count += 1
            i += 1
          end
          assert xs.size = 1
          assert counter.count = 1
        end

        def creations(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          modifies xs
          requires xs.size = 1 ∧ xs ≠ ys
          ys.each { |_y| new Adder(xs) }
          assert xs.size = 1
        end

        def rescued(xs :: Array⟨Integer⟩) → void
          modifies xs
          requires xs.size = 1
          begin
            new Adder(xs)
            raise StandardError
          rescue StandardError
            assert xs.size = 1
          end
        end

        def symbols(counter :: Counter) → void
          modifies counter
          requires counter.count = 1
          var i = 0
          while i < 3
            decreases 3 - i
            counter.tap(&:bump)
            i += 1
          end
          assert counter.count = 1
        end

        def variables(xs :: Array⟨Integer⟩, pairs :: Array⟨[Integer, [Integer, Integer]]⟩) → void
          requires xs.size = 5 ∧ pairs.size > 0
          var a = 1
          var b = 1
          var c = 1
          var rest = xs.first(2)
          var i = 0
          while i < 3
            decreases 3 - i
            a, *rest = xs
            a, (b, c) = pairs.fetch(0)
            i += 1
          end
          assert rest.size = 2
          assert c = 1
        end

        # The object that `new` creates is not one that was there
        def created(counter :: Counter) → void
          requires counter.count = 1
          var i = 0
          while i < 3
            decreases 3 - i
            new Counter()
            i += 1
          end
          assert counter.count = 1
        end
      end
    PARFE
    assert_equal(
      [
        "18:4: cannot prove `count = before`",
        "37:4: cannot prove `xs.size = 1`",
        "52:4: cannot prove `xs.size = 1`",
        "53:4: cannot prove `counter.count = 1`",
        "60:4: cannot prove `xs.size = 1`",
        "70:6: cannot prove `xs.size = 1`",
        # The block of `tap` is given an object that is not known to be `counter`
        "80:19: `bump` modifies `@count` of an object that is not in the `modifies` of `symbols`",
        "83:4: cannot prove `counter.count = 1`",
        "99:4: cannot prove `rest.size = 2`",
        "100:4: cannot prove `c = 1`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_of_calls_in_a_row
    errors = check(<<~PARFE)
      type amount = { n :: Integer where n > 0 }

      data Entry(kind :: :deposit | :withdrawal, amount :: amount, flagged :: bool)
      end

      class Account
        let @entries :: own Array⟨Entry⟩
        model entries :: seq⟨Entry⟩
        model entries = @entries

        def initialize → void
          ensures entries′ = []
          @entries = new Array⟨Entry⟩()
        end

        # What `select` keeps and what `max_by` finds are known of the elements of the array
        def largest_deposit → Entry?
          ensures result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)
          ensures result ≠ nil ⇒ result ∈ entries ∧ result.kind = :deposit
          ensures result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount
          @entries.select { |entry| entry.kind == :deposit }.max_by { |entry| entry.amount }
        end

        # The contracts do not contradict each other
        def consistent → Entry?
          let found = @entries.select { |entry| entry.kind == :deposit }.max_by { |entry| entry.amount }
          assert false
          found
        end

        def by_reject → Entry?
          ensures result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)
          ensures result ≠ nil ⇒ result ∈ entries ∧ result.kind = :deposit
          ensures result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount
          @entries.reject { |entry| entry.kind != :deposit }.max_by(&:amount)
        end

        def pipeline(entries :: Array⟨Entry⟩) → Entry?
          ensures result ≠ nil ⇒ result ∈ entries->elements ∧ result.kind = :deposit ∧ result.flagged
          ensures result ≠ nil ⇒ ∀ entry ∈ entries->elements. entry.kind = :deposit ∧ entry.flagged ⇒ entry.amount ≤ result.amount
          ensures result = nil ⇔ ¬(∃ entry ∈ entries->elements. entry.kind = :deposit ∧ entry.flagged)
          entries.select { |entry| entry.kind == :deposit }.select { |entry| entry.flagged }.max_by { |entry| entry.amount }
        end
      end
    PARFE
    assert_equal(
      [
        "27:4: cannot prove `false`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end
  # A heredoc is a string literal with the characters of its lines, without their common indentation
  def test_texts_of_heredocs
    assert_errors(
      [
        "20:4: the postcondition `result->text = \"b\"` of `indented` does not hold, when result->text = \"b\\n\""
      ],
      <<~'PARFE'
        class Greeter
          def hello(name :: view String) → frozen String
            ensures result->text = "Hello, " + name->text + "!\n  bye\n"
            <<~EOS
              Hello, #{name}!
                bye
            EOS
          end

          def raw → frozen String
            ensures result->text = "\\t \#{x}\n"
            ensures result.size = 8
            <<~'EOS'
              \t #{x}
            EOS
          end

          def indented → frozen String
            ensures result->text = "b"
            <<~EOS
              b
            EOS
          end
        end
      PARFE
    )
  end

  def test_texts_in_formulas
    assert_errors(
      [
        "39:4: cannot prove `\"a\" + \"b\" = \"ba\"`",
        "40:4: cannot prove `\"é\".size = 2`, when \"é\".size = 1",
        "41:4: cannot prove `n = 8 ⇒ n.to_s = \"7\"`, when n = 8, n.to_s = \"8\"",
        "42:4: cannot prove `n = -8 ⇒ n.to_s = \"8\"`, when n = -8, n.to_s = \"-8\"",
        "43:4: cannot prove `entry.kind = :deposit ∧ entry.amount = 5 ∧ entry.memo->text = \"\" ⇒ line(entry) = \"+5\"`, when entry.kind = :deposit, entry.amount = 5, entry.memo->text = \"\", line(entry) = \"+5 \"",
        "44:4: cannot prove `wide(\"abc\")`, when wide(\"abc\") = false",
        "45:4: cannot prove `shout(\"a\\\"\\n\") = \"a\"`, when shout(\"a\\\"\\n\") = \"a\\\"\\n!\""
      ],
      <<~'PARFE'
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String)
        end

        # A text is a value of the specifications, as a sequence is
        measure sign(entry :: Entry) → text ≜ if entry.kind = :deposit then "+" else "-"

        measure line(entry :: Entry) → text ≜ sign(entry) + entry.amount.to_s + " " + entry.memo->text

        measure shout(text :: text) → text ≜ text + "!"

        measure wide(text :: text) → bool ≜ text.size > 3

        # A text has no owner
        measure viewed(text :: view text) → text ≜ shout(text)

        class Probe
          def texts(entry :: Entry, n :: Integer) → void
            assert "a" + "b" = "ab"
            assert "ab" ≠ "ba"
            assert "ab".size = 2 ∧ "ab".length = 2
            assert "".size = 0
            # The characters are those of the string of Ruby
            assert "a\"b\\c\n".size = 6
            assert "é√".size = 2
            assert shout("ab") = "ab!"
            assert wide(shout("abc")) ∧ ¬wide("abc")
            # `to_s` of an integer is its digits
            assert 12.to_s = "12" ∧ (-12).to_s = "-12" ∧ 0.to_s = "0"
            assert n = 7 ⇒ n.to_s + "!" = "7!"
            assert n ≥ 0 ⇒ n.to_s.size ≥ 1
            assert entry.kind = :deposit ∧ entry.amount = 70 ⇒ line(entry) = "+70 " + entry.memo->text
            assert entry.kind = :withdrawal ⇒ sign(entry) = "-"
            assert line(entry).size ≥ 3
            # Two texts with the same characters are the same value
            assert entry.memo->text.size = 0 ⇒ entry.memo->text = ""
          end

          def wrong(entry :: Entry, n :: Integer) → void
            assert "a" + "b" = "ba"
            assert "é".size = 2
            assert n = 8 ⇒ n.to_s = "7"
            assert n = -8 ⇒ n.to_s = "8"
            assert entry.kind = :deposit ∧ entry.amount = 5 ∧ entry.memo->text = "" ⇒ line(entry) = "+5"
            assert wide("abc")
            assert shout("a\"\n") = "a"
          end
        end
      PARFE
    )
  end

  def test_texts_of_strings
    assert_errors(
      [
        "131:4: cannot prove `false`",
        "139:4: the postcondition `result->text = \"abc\"` of `literal` does not hold, when result->text = \"abd\"",
        "145:4: the postcondition `result->text = \"ab\"` of `join` does not hold, when result->text = \"ba\"",
        "151:4: the postcondition `result->text = \"1\"` of `digits` does not hold, when result->text = \"2\"",
        "157:4: the postcondition `result->text = a->text` of `copy` does not hold, when result->text = \"a!\", a->text = \"a\"",
        "165:4: the postcondition `b->text′ = b->text` of `append` does not hold, when b->text′ = \"aa\", b->text = \"a\"",
        "172:4: the postcondition `result->text = line(entry)` of `show` does not hold, when result->text = \"-5 rent\", line(entry) = \"+5 rent\"",
        "178:4: the postcondition `result->text = line(entry)` of `spaces` does not hold, when result->text = \"+5  rent\", line(entry) = \"+5 rent\"",
        "185:4: the postcondition `result->text = a->text + (a->text.size + 1).to_s` of `bumped` does not hold, when result->text = \"ax2\", a->text = \"a\", a->text.size = 1, (a->text.size + 1).to_s = \"2\""
      ],
      <<~'PARFE'
        type amount = { n :: Integer where n > 0 }

        data Entry(kind :: :deposit | :withdrawal, amount :: amount, memo :: String)
        end

        measure line(entry :: Entry) → text ≜
          (if entry.kind = :deposit then "+" else "-") + entry.amount.to_s + " " + entry.memo->text

        class Printer
          let @name :: String
          let @log :: own String

          def initialize(name :: String) → void
            ensures @log->text′ = ""
            @name = name
            @log = "".dup
          end

          # A literal has its characters
          def literal → frozen String
            ensures result->text = "abc" ∧ result.size = 3
            "abc"
          end

          def escaped → frozen String
            ensures result->text = "a\"b\\c\n" ∧ result.size = 6
            "a\"b\\c\n"
          end

          def empty → frozen String
            ensures result.empty?
            ""
          end

          def frozen → frozen String
            ensures result->text = "abc"
            "abc".freeze
          end

          # The methods of the prelude say what they do to the texts
          def size_of(s :: String) → Integer
            ensures result = s->text.size
            s.length
          end

          def join(a :: String, b :: String) → fresh String
            ensures result->text = a->text + " " + b->text
            a + " " + b
          end

          def digits(n :: Integer) → String
            ensures result->text = n.to_s
            n.to_s
          end

          def copy(a :: String) → fresh String
            ensures result->text = a->text
            a.dup
          end

          def same(a :: String) → view String
            ensures result->text = a->text
            a.to_s
          end

          def thawed(a :: String) → String
            ensures result->text = a->text
            +a
          end

          def interned(a :: String) → frozen String
            ensures result->text = a->text
            -a
          end

          def append(a :: String, b :: String) → void
            requires a ≠ b
            modifies a
            ensures  a->text′ = a->text + b->text ∧ b->text′ = b->text
            a << b
          end

          def twice(a :: String) → void
            modifies a
            ensures  a->text′ = a->text + a->text
            a << a
          end

          def log(line :: String) → void
            modifies @log
            ensures @log->text′ = @log->text + line->text + "\n"
            @log << line
            @log << "\n"
          end

          # An interpolation has the characters that are written, the digits of an integer, and the text of a string
          def greeting(count :: amount) → fresh String
            ensures result->text = "<" + @name->text + "> x" + count.to_s
            "<#{@name}> x#{count}"
          end

          def show(entry :: Entry) → fresh String
            ensures result->text = line(entry)
            let sign = entry.kind == :deposit ? "+" : "-"
            "#{sign}#{entry.amount} #{entry.memo}"
          end

          def nested(n :: Integer) → fresh String
            ensures result->text = "[" + n.to_s + "]"
            let inner = "#{n}"
            "[#{inner}]" ""
          end

          def nothing → fresh String
            ensures result->text = "ab"
            "a#{}b"
          end

          # The text of a string is read where all the parts have their values
          def bumped(a :: String) → fresh String
            modifies a
            ensures  result->text = a->text + "x" + (a->text.size + 1).to_s
            "#{a}#{a << "x"; a.size}"
          end

          # What is known of the texts does not contradict itself
          def consistent(a :: String, n :: Integer) → fresh String
            modifies a
            a << "x#{n}"
            let made = "#{a}." + n.to_s
            assert false
            made
          end
        end

        class Wrong
          def literal → frozen String
            ensures result->text = "abc"
            "abd"
          end

          def join(a :: String, b :: String) → fresh String
            requires a->text = "a" ∧ b->text = "b"
            ensures  result->text = "ab"
            b + a
          end

          def digits(n :: Integer) → String
            requires n = 1
            ensures  result->text = "1"
            (n + 1).to_s
          end

          def copy(a :: String) → fresh String
            requires a->text = "a"
            ensures  result->text = a->text
            a.dup + "!"
          end

          # `a` can be `b`
          def append(a :: String, b :: String) → void
            requires a->text = "a" ∧ b->text = "a"
            modifies a
            ensures  b->text′ = b->text
            a << b
          end

          def show(entry :: Entry) → fresh String
            requires entry.kind = :deposit ∧ entry.amount = 5 ∧ entry.memo->text = "rent"
            ensures  result->text = line(entry)
            let sign = entry.kind == :deposit ? "-" : "+"
            "#{sign}#{entry.amount} #{entry.memo}"
          end

          def spaces(entry :: Entry) → fresh String
            requires entry.kind = :deposit ∧ entry.amount = 5 ∧ entry.memo->text = "rent"
            ensures  result->text = line(entry)
            "+#{entry.amount}  #{entry.memo}"
          end

          def bumped(a :: String) → fresh String
            requires a->text = "a"
            modifies a
            ensures  result->text = a->text + (a->text.size + 1).to_s
            "#{a}#{a << "x"; a.size}"
          end
        end
      PARFE
    )
  end

  def test_texts_that_are_not_known
    errors = check(<<~'PARFE')
      class Probe
        # `to_s` of an object that is not an integer or a string is not known
        def symbol(kind :: Symbol) → fresh String
          ensures result->text = "<>"
          "<#{kind}>"
        end

        def nilable(s :: view String?) → fresh String
          ensures s ≠ nil ⇒ result->text = s->text
          "#{s}"
        end

        # The digits of another base are not known
        def based(n :: Integer) → String
          ensures result->text = n.to_s
          n.to_s(10)
        end

        # Z3 has the characters to U+2FFFF
        def plane → frozen String
          ensures result.size = 1
          "\u{10FFFF}"
        end

        def added(s :: String) → void
          modifies s
          ensures  s.size′ ≥ s.size
          ensures  s->text.size′ = s->text.size + 1
          s << 65
        end

        # Two strings with the same text can be of encodings that `==` does not compare
        def same(a :: view String, b :: view String) → bool
          ensures a->text = b->text ⇒ result
          a == b
        end

        def upcase(s :: view String) → fresh String
          ensures result->text.size = s->text.size
          s.upcase
        end
      end
    PARFE
    assert_equal(
      [
        "5:4: the postcondition `result->text = \"<>\"` of `symbol` does not hold",
        "10:4: the postcondition `s ≠ nil ⇒ result->text = s->text` of `nilable` does not hold",
        "16:4: the postcondition `result->text = n.to_s` of `based` does not hold",
        "22:4: the postcondition `result.size = 1` of `plane` does not hold",
        "29:4: the postcondition `s->text.size′ = s->text.size + 1` of `added` does not hold",
        "35:4: the postcondition `a->text = b->text ⇒ result` of `same` does not hold",
        "40:4: the postcondition `result->text.size = s->text.size` of `upcase` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_texts_that_are_not_written
    assert_errors(
      [
        "4:11: `memo` is `String`, which is not a text: write `memo->text`",
        "5:22: `memo` is `String`, which is not a text: write `memo->text`",
        "6:12: `memo` is `String`, which is not a text: write `memo->text`",
        "7:33: `n` is `Integer`, which is not a text: write `n.to_s`",
        "8:31: `n + 1` is `Integer`, which is not a text: write `(n + 1).to_s`",
        "9:22: `upcase` is not of a text, which has `size`, `[i]`, `first(n)`, and `last(n)`",
        "10:22: `size` of a text takes no arguments",
        "11:11: `memo->text` is `text`, which is not an integer",
        "11:24: `\"b\"` is `text`, which is not an integer",
        "12:11: `n.to_s(2)` is not supported in contracts yet",
        "13:11: `\"\\u{10FFFF}\"` has a character that is not supported in contracts yet",
        "15:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "16:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "17:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "18:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~'PARFE'
        class Probe
          def errors(memo :: String, other :: String, n :: Integer) → void
            # A string is not its text
            assert memo = "rent"
            assert "rent" ≠ memo
            assert (memo + other).size > 0
            assert memo->text = "rent" + n
            assert memo->text = "a" + (n + 1)
            assert memo->text.upcase = "RENT"
            assert memo->text.size(1) = 4
            assert memo->text < "b"
            assert n.to_s(2) = "1"
            assert "\u{10FFFF}".size = 1
            # The program has no texts
            check! memo->text = "abc"
            check! n.to_s = "1"
            check! "a" = "a"
            check! n.to_s = n.to_s
            check! memo.size = 3
          end
        end
      PARFE
    )
  end

  # The parts of a text are texts: a character, `""` where the index is not within the size, and the first and the last
  # characters
  def test_parts_of_texts
    assert_errors(
      [
        "44:4: cannot prove `\"abc\"[1] = \"a\"`, when \"abc\"[1] = \"b\"",
        "45:4: cannot prove `t.first(1) = t[0] + \"!\"`, when t = \"\", t.first(1) = \"\", t[0] = \"\"",
        "46:4: cannot prove `t[0].size = 1`, when t = \"\", t[0] = \"\", t[0].size = 0",
        "47:4: cannot prove `t.last(2).size = 2`, when t = \"\", t.last(2) = \"\", t.last(2).size = 0",
        "52:13: `first` of a text takes the number of the characters, as `t.first(2)`",
        "53:13: `last` of a text takes the number of the characters, as `t.last(2)`",
        "54:13: `\"a\"` is `text`, which is not an integer",
        "55:19: `\"a\"` is `text`, which is not an integer"
      ],
      <<~'PARFE'
        measure reversed(t :: text) → text ≜
          if t.size = 0 then "" else t[t.size - 1] + reversed(t.first(t.size - 1))
          decreases t.size

        measure count(t :: text, c :: text) → Integer ≜
          if t.size = 0 then 0 else (if t[0] = c then 1 else 0) + count(t.last(t.size - 1), c)
          decreases t.size

        # The characters before one that is added
        lemma added: ∀ t, c :: text.
          c.size = 1 ⇒ (t + c).first(t.size) = t ∧ (t + c)[t.size] = c ∧ (t + c).last(1) = c
        end

        lemma reversed_added: ∀ t, c :: text. c.size = 1 ⇒ reversed(t + c) = c + reversed(t)
          assert (t + c).first(t.size) = t ∧ (t + c)[t.size] = c by added(t, c)
          show reversed(t + c) = c + reversed(t)
        end

        class Probe
          def parts(t :: text) → void
            assert "abc"[0] = "a" ∧ "abc"[2] = "c"
            # There is no character out of the text
            assert "abc"[3] = "" ∧ "abc"[-1] = ""
            assert "aé√".first(2) = "aé" ∧ "aé√".last(2) = "é√"
            # All of a shorter text
            assert "ab".first(5) = "ab" ∧ "ab".last(5) = "ab"
            assert "ab".first(0) = "" ∧ "ab".last(0) = ""
            assert t.first(t.size) = t ∧ t.last(t.size) = t
            assert t.size ≥ 3 ⇒ t = t.first(2) + t.last(t.size - 2)
            assert t.size ≥ 3 ⇒ t.first(2)[1] = t[1]
            # The parts of the texts that are written are computed
            assert reversed("abc") = "cba"
            assert count("banana", "a") = 3
          end

          def characters(source :: view String) → void
            let found = source.chars
            assert found.size = source->text.size
            assert found.size > 1 ⇒ found->elements[1]->text = source->text[1]
            assert found.size > 1 ⇒ source->text.first(2) = found->elements[0]->text + found->elements[1]->text
          end

          def wrong(t :: text) → void
            assert "abc"[1] = "a"
            assert t.first(1) = t[0] + "!"
            assert t[0].size = 1
            assert t.last(2).size = 2
          end

          def errors(t :: text) → void
            # What is not a number of characters
            assert t.first = "a"
            assert t.last(1, 2) = "a"
            assert t["a"] = "a"
            assert t.first("a") = "a"
          end
        end
      PARFE
    )
  end

  # A string of the size of another is in it where it is the other, whatever `==` of the two is
  def test_texts_of_strings_in_strings
    assert_errors(
      ["17:4: the postcondition `result ⇔ c->text = \"ab\"` of `wrong` does not hold, when result = true, c->text = \"\""],
      <<~'PARFE'
        class Probe
          def comma?(c :: view String) → bool
            requires c->text.size = 1
            ensures  result ⇔ c->text = ","
            c.include?(",")
          end

          def cleared(out :: String) → void
            modifies out
            ensures  out->text′ = "" ∧ out.size′ = 0
            out << "a"
            out.clear
          end

          def wrong(c :: view String) → bool
            ensures result ⇔ c->text = "ab"
            c.include?("ab")
          end
        end
      PARFE
    )
  end

  # The values that an error shows are of the functions that the query declares, where no assertion reads the sequence
  # of one, as the size of a row in a field of a `data`
  def test_values_shown_of_sequences_in_data
    assert_errors(
      [],
      <<~'PARFE'
        model data reader(row :: seq⟨text⟩, field :: text)


        measure step(r :: reader?, c :: text) → reader? ≜
          if r = nil
            then nil
            else if c = "," then reader(if r.row.size = 0 then [] else r.row, r.field) else reader(r.row, r.field + c)

        measure after(t :: text) → reader? ≜
          if t.size = 0 then reader([], "") else step(after(t.first(t.size - 1)), t[t.size - 1])
          decreases t.size

        lemma snoc: ∀ t, c :: text.
          c.size = 1 ⇒ (t + c).size = t.size + 1 ∧ (t + c).first(t.size) = t ∧ (t + c)[t.size] = c
        end

        lemma after_snoc: ∀ t, c :: text. c.size = 1 ⇒ after(t + c) = step(after(t), c)
          assert (t + c).size = t.size + 1 ∧ (t + c).first(t.size) = t ∧ (t + c)[t.size] = c by snoc(t, c)
          show after(t + c) = step(after(t), c)
        end
      PARFE
    )
  end

  # The elements of two sequences that a query writes with the same term, as `r[0]` of the variable of a quantifier, a
  # comprehension, or a parameter of a measure, are of their own types: the facts of the types do not contradict
  def test_elements_of_two_types
    lemmas = {
      members: "∀ r ∈ {numbers[0]}. r[0] = 1) ∧ (∀ r ∈ {words[0]}. r[0] = \"a\"",
      elements: "∀ r ∈ numbers. r[0] = 1) ∧ (∀ r ∈ words. r[0] = \"a\"",
      comprehensions: "[r[0] | r ∈ numbers][0] = 1) ∧ ([r[0] | r ∈ words][0] = \"a\"",
      sequences: "[r | r ∈ numbers][0] = [1]) ∧ ([r | r ∈ words][0] = [\"a\"]",
      measures: "total(numbers) = 1 ∧ numbers[0] = [1]) ∧ (joined(words) = \"a\" ∧ words[0] = [\"a\"]"
    }
    found = check(<<~PARFE)
      measure sum(row :: seq⟨Integer⟩) → Integer ≜ if row.size = 0 then 0 else row[0] + sum(row.last(row.size - 1))
        decreases row.size

      measure total(rows :: seq⟨seq⟨Integer⟩⟩) → Integer ≜
        if rows.size = 0 then 0 else sum(rows[0]) + total(rows.last(rows.size - 1))
        decreases rows.size

      measure join(row :: seq⟨text⟩) → text ≜ if row.size = 0 then "" else row[0] + join(row.last(row.size - 1))
        decreases row.size

      measure joined(rows :: seq⟨seq⟨text⟩⟩) → text ≜
        if rows.size = 0 then "" else join(rows[0]) + joined(rows.last(rows.size - 1))
        decreases rows.size

      #{lemmas.map { |name, formula| <<~LEMMA }.join("\n")}
        lemma #{name}: ∀ numbers :: seq⟨seq⟨Integer⟩⟩, words :: seq⟨seq⟨text⟩⟩.
          numbers.size > 0 ∧ numbers[0].size > 0 ∧ words.size > 0 ∧ words[0].size > 0 ∧ (#{formula}) ⇒ false
        end
      LEMMA

      # What the measures say of a row without elements
      lemma empty: ∀ rows :: seq⟨seq⟨text⟩⟩.
        rows.size > 0 ∧ rows[0].size = 0 ⇒
          rows[0] = [] ∧ joined(rows) = joined(rows.last(rows.size - 1))
      end
    PARFE
    assert_equal lemmas.keys.map { |name| "the proof of `#{name}` does not show `false`" }, found.map { |error| error[/the proof.*?`false`/] }
  end

  # Two texts are the same value where Z3 computes the same characters for them
  def test_texts_of_the_digits_of_a_field
    assert_errors(
      [
        "12:4: cannot prove `e.amount = 5 ⇒ e.amount.to_s + \"!\" = \"6!\"`, when e.amount = 5, e.amount.to_s = \"5\"",
        "13:4: cannot prove `e.kind = :deposit ∧ e.amount = 5 ∧ e.memo->text = \"rent\" ⇒ line(e) = \"-5 rent\"`, when e.kind = :deposit, e.amount = 5, e.memo->text = \"rent\", line(e) = \"+5 rent\""
      ],
      <<~'PARFE'
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String)
        end

        measure line(entry :: Entry) → text ≜
          (if entry.kind = :deposit then "+" else "-") + entry.amount.to_s + " " + entry.memo->text

        class Probe
          # The digits of an integer that a fact gives, as the field of an entry
          def digits(e :: Entry) → void
            assert e.amount = 5 ⇒ e.amount.to_s + "!" = "5!"
            assert e.kind = :deposit ∧ e.amount = 5 ∧ e.memo->text = "rent" ⇒ line(e) = "+5 rent"
            assert e.amount = 5 ⇒ e.amount.to_s + "!" = "6!"
            assert e.kind = :deposit ∧ e.amount = 5 ∧ e.memo->text = "rent" ⇒ line(e) = "-5 rent"
          end
        end
      PARFE
    )
  end

  # `[t | x ∈ s]` is the sequence of the term `t` for the elements of `s`
  def test_comprehensions
    assert_errors(
      [
        "53:4: the postcondition `result->elements = [entry.amount + 1 | entry ∈ entries]` of `wrong` does not hold",
        "59:4: the postcondition `amounts′ = [entry.amount] + amounts` of `wrong_add` does not hold, when entry.amount = 18",
        "123:4: cannot prove `[x + 1 | x ∈ s] = [x + 2 | x ∈ s]`",
        "124:4: cannot prove `[x + 1 | x ∈ s + [5]] = [x + 1 | x ∈ s] + [5]`",
        "125:4: cannot prove `[x + 1 | x ∈ [1, 2]] = [3, 2]`",
        "126:4: cannot prove `[x + 1 | x ∈ s].size = s.size + 1`, when [x + 1 | x ∈ s].size = 0, s.size = 0",
        "127:4: cannot prove `[x + 1 | x ∈ s] = [x + 1 | x ∈ s + [5]]`",
        "128:4: cannot prove `[x + 1 | x ∈ s + [5]] = [x + 1 | x ∈ s]`",
        "129:4: cannot prove `amounts(entries + [e]) = [e.amount] + amounts(entries)`, when e.amount = 15",
        "130:4: cannot prove `[x | x ∈ s] = [nil | x ∈ s]`",
        "131:4: cannot prove `(∀ x ∈ s. x > 0) ⇒ ∀ y ∈ [x + 1 | x ∈ s]. y > 2`",
        "141:4: the postcondition `[c->count′ | c ∈ [a, b]] = [c->count | c ∈ [a, b]]` of `states` does not hold"
      ],
      <<~'PARFE'
        data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String)
        end

        # A comprehension is the sequence of its term for the elements of a sequence, in their order
        measure amounts(entries :: seq⟨Entry⟩) → seq⟨Integer⟩ ≜ [entry.amount | entry ∈ entries]

        class Counter
          var @count :: Integer
          model count :: Integer
          model count = @count

          def initialize() → void
            ensures count′ = 0
            @count = 0
          end

          def bump() → void
            modifies count
            ensures count′ = count + 1
            @count += 1
          end
        end

        class Journal
          let @entries :: own Array⟨Entry⟩
          model entries :: seq⟨Entry⟩
          model entries = @entries

          def initialize() → void
            ensures entries′ = []
            @entries = new Array⟨Entry⟩()
          end

          # The formula of a method that returns an array is a sequence, which a comprehension is
          def amounts → fresh Array⟨Integer⟩ ≜ [entry.amount | entry ∈ entries]
            @entries.map { |entry| entry.amount }
          end

          def add(entry :: Entry) → void
            modifies entries
            ensures amounts′ = amounts + [entry.amount]
            ensures [x.kind | x ∈ entries′] = [x.kind | x ∈ entries] + [entry.kind]
            @entries << entry
          end

          def doubled() → fresh Array⟨Integer⟩
            ensures result->elements = [entry.amount * 2 | entry ∈ entries]
            @entries.map { |entry| entry.amount * 2 }
          end

          def wrong() → fresh Array⟨Integer⟩
            ensures result->elements = [entry.amount + 1 | entry ∈ entries]
            @entries.map { |entry| entry.amount }
          end

          def wrong_add(entry :: Entry) → void
            modifies entries
            ensures amounts′ = [entry.amount] + amounts
            @entries << entry
          end
        end

        class Probe
          def proved(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩, pairs :: seq⟨seq⟨Integer⟩⟩) → void
            # It has the size of the sequence, and the term of each element
            assert [x + 1 | x ∈ s].size = s.size
            assert 0 ≤ i < s.size ⇒ [x + 1 | x ∈ s][i] = s[i] + 1
            assert [x | x ∈ s] = s
            assert [x + 1 | x ∈ xs->elements].size = xs.size
          end

          def parts(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩) → void
            # Of a sequence that is written with its elements and its parts
            assert [x + 1 | x ∈ []] = []
            assert [x + 1 | x ∈ [1, 2]] = [2, 3]
            assert [x + 1 | x ∈ s + [5]] = [x + 1 | x ∈ s] + [6]
            assert amounts(entries + [e]) = amounts(entries) + [e.amount]
            assert amounts([e, e]) = [e.amount, e.amount]
          end

          def same_terms(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩) → void
            # Two comprehensions with the same term are equal for equal sequences, whatever the element is called
            assert [x + 1 | x ∈ s] = [y + 1 | y ∈ s]
            assert s = [1, 2] ⇒ [x * 2 | x ∈ s] = [2, 4]
          end

          def quantified(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩) → void
            # The quantifiers read its elements
            assert ∀ y ∈ [x + 1 | x ∈ s]. (∃ x ∈ s. y = x + 1)
            assert (∀ x ∈ s. x > 0) ⇒ ∀ y ∈ [x + 1 | x ∈ s]. y > 1
            assert s.size > 0 ⇒ s[0] + 1 ∈ [x + 1 | x ∈ s]
            assert (Σ x ∈ [y * 2 | y ∈ [1, 2]]. x) = 6
          end

          def different_terms(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩) → void
            # Two with different terms are equal where the terms are, of every element
            assert [y * 2 | y ∈ [x + 1 | x ∈ s]] = [(x + 1) * 2 | x ∈ s]
            assert (∀ x ∈ entries. x.kind = :deposit) ⇒ [x.kind | x ∈ entries] = [:deposit | x ∈ entries]
          end

          def names_around(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩) → void
            # The term reads the names around it
            assert [x + i | x ∈ [1, 2]] = [1 + i, 2 + i]
            assert [[y + 1 | y ∈ s].size + z | z ∈ [0]] = [s.size]
          end

          def of_types(s :: seq⟨Integer⟩, i :: Integer, pairs :: seq⟨seq⟨Integer⟩⟩) → void
            # Its elements are of the type of its term, and the elements that the term reads of theirs
            assert ∀ y ∈ [x | x ∈ s]. y + 0 = y
            assert 0 ≤ i < s.size ⇒ [x | x ∈ s][i] + 0 = s[i]
            assert (∀ p ∈ pairs. p.size = 2) ⇒ [p[0] + 0 | p ∈ pairs] = [p[0] | p ∈ pairs]
            assert (∀ p ∈ pairs. p.size = 2) ⇒ [(if p[0] + 0 = p[0] then 1 else 0) | p ∈ pairs] = [1 | p ∈ pairs]
            assert [[x, x] | x ∈ [1, 2]] = [[1, 1], [2, 2]]
          end

          def nested(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry, i :: Integer, xs :: Array⟨Integer⟩) → void
            # One of another, of a sequence that is written with its parts
            assert [y * 2 | y ∈ [x + 1 | x ∈ s + [5]]] = [y * 2 | y ∈ [x + 1 | x ∈ s]] + [12]
            assert [x + 1 | x ∈ [x + 1 | x ∈ s + [5]]] = [x + 1 | x ∈ [x + 1 | x ∈ s]] + [7]
          end

          def rejected(s :: seq⟨Integer⟩, entries :: seq⟨Entry⟩, e :: Entry) → void
            assert [x + 1 | x ∈ s] = [x + 2 | x ∈ s]
            assert [x + 1 | x ∈ s + [5]] = [x + 1 | x ∈ s] + [5]
            assert [x + 1 | x ∈ [1, 2]] = [3, 2]
            assert [x + 1 | x ∈ s].size = s.size + 1
            assert [x + 1 | x ∈ s] = [x + 1 | x ∈ s + [5]]
            assert [x + 1 | x ∈ s + [5]] = [x + 1 | x ∈ s]
            assert amounts(entries + [e]) = [e.amount] + amounts(entries)
            assert [x | x ∈ s] = [nil | x ∈ s]
            assert (∀ x ∈ s. x > 0) ⇒ ∀ y ∈ [x + 1 | x ∈ s]. y > 2
          end

          # The term is of the state that it is read in
          def states(a :: Counter, b :: Counter) → void
            requires a ≠ b
            modifies a
            ensures [c->count′ | c ∈ [a, b]] = [c->count + 1 | c ∈ [a]] + [b->count]
            ensures [c->count | c ∈ [a, b]]′ = [a->count + 1, b->count]
            ensures [c->count′ | c ∈ [a, b]] = [c->count | c ∈ [a, b]]
            a.bump()
          end
        end
      PARFE
    )
  end

  # The lines of a statement are a comprehension of texts
  # A sequence that is written as others joined has a comprehension in the place of one of them
  def test_comprehensions_in_joined_sequences
    assert_errors [], <<~PARFE
      data Nums(all :: frozen Array⟨Integer⟩)
      end
      module T
        def self.a(t :: Array⟨Integer⟩, p :: Integer) → fresh Array⟨Integer⟩
          ensures result->elements = [x * 2 | x ∈ t->elements] + [p]
          t.map { |x| x * 2 } + [p]
        end
        def self.b(t :: Nums, p :: Integer) → Nums
          ensures result = Nums([x * 2 | x ∈ t.all->elements] + [p])
          new Nums(all: t.all.map { |x| x * 2 } + [p])
        end
        def self.c(t :: Nums, p :: Integer) → Nums
          ensures result.all->elements = [x * 2 | x ∈ t.all->elements] + [p]
          new Nums(all: t.all.map { |x| x * 2 } + [p])
        end
      end
    PARFE
  end

  def test_comprehensions_of_texts
    errors = check(<<~'PARFE')
      data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: String)
      end

      measure line(entry :: Entry) → text ≜
        (if entry.kind = :deposit then "+" else "-") + entry.amount.to_s + " " + entry.memo->text

      measure lines(entries :: seq⟨Entry⟩) → seq⟨text⟩ ≜ [line(entry) | entry ∈ entries]

      class Journal
        let @entries :: own Array⟨Entry⟩
        model entries :: seq⟨Entry⟩
        model entries = @entries

        def initialize() → void
          ensures entries′ = []
          @entries = new Array⟨Entry⟩()
        end

        # What a new entry adds to the lines, without the elements of the sequences
        def add(entry :: Entry) → void
          modifies entries
          ensures lines(entries′) = lines(entries) + [line(entry)]
          @entries << entry
        end

        # The texts of the strings of an array are a comprehension of its elements
        def memos() → fresh Array⟨String⟩
          ensures [memo->text | memo ∈ result->elements] = [entry.memo->text | entry ∈ entries]
          @entries.map { |entry| entry.memo }
        end

        def wrong_memos() → fresh Array⟨String⟩
          ensures [memo->text | memo ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map { |entry| entry.memo }
        end
      end

      class Probe
        def texts(entries :: seq⟨Entry⟩, e :: Entry, strings :: seq⟨String⟩) → void
          assert lines(entries + [e]) = lines(entries) + [line(e)]
          assert lines([e]) = [line(e)]
          assert e.kind = :deposit ∧ e.amount = 5 ∧ e.memo->text = "rent" ⇒ lines([e, e]) = ["+5 rent", "+5 rent"]
          assert [x->text + "!" | x ∈ strings].size = strings.size
          assert ∀ x ∈ [y->text + "!" | y ∈ strings]. x.size ≥ 1
          assert [n.to_s | n ∈ [1, 20]] = ["1", "20"]
        end

        def rejected(entries :: seq⟨Entry⟩, e :: Entry) → void
          assert [entry.memo->text | entry ∈ entries + [e]] = [e.memo->text] + [entry.memo->text | entry ∈ entries]
          assert lines(entries) = [entry.memo->text | entry ∈ entries]
          assert [n.to_s | n ∈ [1, 20]] = ["1", "2"]
          assert e.kind = :deposit ∧ e.amount = 5 ∧ e.memo->text = "rent" ⇒ lines([e, e]) = ["+5 rent", "-5 rent"]
        end
      end
    PARFE
    # Z3 chooses the texts that it shows
    assert_equal(
      [
        "34:4: the postcondition `[memo->text | memo ∈ result->elements] = [line(entry) | entry ∈ entries]` of `wrong_memos` does not hold",
        "49:4: cannot prove `[entry.memo->text | entry ∈ entries + [e]] = [e.memo->text] + [entry.memo->text | entry ∈ entries]`",
        "50:4: cannot prove `lines(entries) = [entry.memo->text | entry ∈ entries]`",
        "51:4: cannot prove `[n.to_s | n ∈ [1, 20]] = [\"1\", \"2\"]`",
        "52:4: cannot prove `e.kind = :deposit ∧ e.amount = 5 ∧ e.memo->text = \"rent\" ⇒ lines([e, e]) = [\"+5 rent\", \"-5 rent\"]`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_comprehensions_that_are_not_written
    assert_errors(
      [
        "4:26: `n` is `Integer`, which is not a sequence",
        "5:26: `xs` is `Array⟨Integer⟩`, which is not a sequence: write `xs->elements`",
        "7:12: `∀`, `∃`, `∈`, and `Σ` are not supported in the term of a comprehension yet",
        "8:13: `∀`, `∃`, `∈`, and `Σ` are not supported in the term of a comprehension yet",
        "10:29: a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet",
        "11:24: a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet",
        "12:24: a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet",
        "13:12: a comprehension that reads the variable of `∀`, `∃`, `Σ`, or another comprehension is not supported yet",
        "15:4: cannot prove `∀ t ∈ [s, s]. [x | x ∈ s] = t`",
        "16:4: cannot prove `∀ k ∈ s. [x | x ∈ s] ≠ [k, k]`",
        "18:14: `size` of `Integer` is not a reader, a field of `data`, or a method with a formula",
        "20:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "21:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~'PARFE'
        class Probe
          def errors(s :: seq⟨Integer⟩, xs :: Array⟨Integer⟩, n :: Integer) → void
            # A comprehension is of a sequence
            assert [x + 1 | x ∈ n].size = 0
            assert [x + 1 | x ∈ xs].size = 0
            # Its term has no quantifier and no sum
            assert [(Σ y ∈ s. y) + x | x ∈ s].size = s.size
            assert [(if x ∈ s then 1 else 0) | x ∈ s].size = s.size
            # It does not read the variable of a quantifier, of a sum, or of another comprehension
            assert ∀ t ∈ [s, s]. [y + 1 | y ∈ t].size = t.size
            assert ∀ k ∈ s. [y + k | y ∈ s].size = s.size
            assert (Σ k ∈ s. [y + k | y ∈ s].size) = 0
            assert [[y + z | y ∈ s].size | z ∈ s].size = s.size
            # An equality under a quantifier is not read by the elements of its sequences
            assert ∀ t ∈ [s, s]. [x | x ∈ s] = t
            assert ∀ k ∈ s. [x | x ∈ s] ≠ [k, k]
            # The term is checked as one of the element
            assert [x.size | x ∈ s].size = s.size
            # The program does not have it
            check! [x + 1 | x ∈ s].size = s.size
            check! [x | x ∈ s] = [x | x ∈ s]
          end
        end
      PARFE
    )
  end

  # The variable of `∀`, `∃`, `Σ`, and a comprehension is of the type that is written with it
  def test_types_of_binders
    assert_empty check(<<~'PARFE')
      data Entry(kind :: Symbol, amount :: Integer)
      end

      type amount = Integer | nil

      measure total(entries :: seq⟨Entry⟩) → Integer ≜ Σ entry :: Entry ∈ entries. entry.amount

      lemma member: ∀ s :: set⟨Symbol⟩, m :: map⟨Symbol, Integer⟩, a :: Symbol.
        (∀ x :: Symbol ∈ s. x ∈ m) ∧ (∀ k :: Symbol ∈ m. m[k] > 0) ∧ a ∈ s ⇒ m[a] ≠ nil
      end

      class Probe
        def add(entries :: Array⟨Entry⟩, entry :: Entry) → void
          requires ∀ e :: Entry ∈ entries->elements, i :: Integer ∈ 0...2. e.amount ≥ i
          requires entry.amount > 4
          modifies entries
          ensures total(entries->elements′) = total(entries->elements) + entry.amount
          ensures ∃ e :: Entry ∈ entries->elements′. e.amount > 4
          ensures ∀ e :: Object ∈ entries->elements′. e is Entry
          ensures [e.amount | e :: Entry ∈ entries->elements′] = [e.amount | e ∈ entries->elements] + [entry.amount]
          entries << entry
        end

        # What is known of the values is of the elements, also where the type that is written is larger
        def wider(xs :: Array⟨Integer⟩) → void
          assert ∀ x :: Integer? ∈ xs->elements. x ≠ nil
          assert ∀ x :: amount ∈ xs->elements. x ≠ nil ⇒ x + 1 > x
        end
      end
    PARFE
  end

  def test_types_of_binders_that_the_values_are_not_of
    assert_errors(
      [
        "22:22: cannot find the type `Missing`",
        "2:21: `i` is `Symbol`, and the integers of `0...amount` are `Integer`",
        "7:72: `number` is `String`, and the elements of `numbers` are `Integer`",
        "16:22: `x` is `String`, and the elements of `xs->elements` are `Integer`",
        "17:22: `x` is `positive`, and the elements of `xs->elements` are `Integer`",
        "18:22: `i` is `Symbol`, and the integers of `0...xs.size` are `Integer`",
        "19:22: `x` is `Integer`, and the members of `s` are `Symbol`",
        "20:22: `k` is `Integer`, and the keys of `m` are `Symbol`",
        "21:23: `x` is `Symbol`, and the elements of `xs->elements` are `Integer`",
        "28:47: `x` can be nil, which is not an integer: write `x ≠ nil ⇒` before it",
        "32:22: `x` is `T`, and the elements of `xs->elements` are `Integer`",
        "33:22: `y` is `Integer`, and the elements of `ys->elements` are `T`",
        "11:21: `x` is `Symbol`, and the elements of `xs->elements` are `Integer`"
      ],
      <<~'PARFE'
        data Entry(kind :: Symbol, amount :: Integer)
          invariant ∀ i :: Symbol ∈ 0...amount. true
        end

        type positive = { n :: Integer where n > 0 }

        measure total(numbers :: seq⟨Integer⟩) → Integer ≜ Σ number :: String ∈ numbers. number

        interface Sized
          abstract def size(xs :: Array⟨Integer⟩) → Integer
            ensures ∀ x :: Symbol ∈ xs->elements. result > 0
        end

        class Probe
          def types(xs :: Array⟨Integer⟩, s :: set⟨Symbol⟩, m :: map⟨Symbol, Integer⟩) → void
            requires ∀ x :: String ∈ xs->elements. true
            requires ∃ x :: positive ∈ xs->elements. x > 0
            requires ∀ i :: Symbol ∈ 0...xs.size. true
            requires ∀ x :: Integer ∈ s. true
            requires ∀ k :: Integer ∈ m. true
            requires [x | x :: Symbol ∈ xs->elements].size = 0
            requires ∀ x :: Missing ∈ xs->elements. true
            ensures total(xs->elements) = 0
          end

          # The formula reads the variable as one of the type that is written
          def wider(xs :: Array⟨Integer⟩) → void
            assert ∀ x :: Integer? ∈ xs->elements. x + 1 > x
          end

          def generic⟨T⟩(xs :: Array⟨Integer⟩, ys :: Array⟨T⟩) → void
            requires ∀ x :: T ∈ xs->elements. true
            requires ∀ y :: Integer ∈ ys->elements. true
          end
        end
      PARFE
    )
  end

  # The formulas of a contract are read for its calls with the types of the calls, where the type that is written with
  # a binder is not of the call: they are proved there all the same
  # The types of a contract are checked where it is written. Where it is read for a call, the values have others, as
  # `Integer` for a type parameter and `view T` in an object that is only read, and it is proved all the same.
  def test_preconditions_with_values_of_other_types_at_calls
    assert_errors(
      [
        "55:8: the precondition `items.size > 0 ⇒ Cell⟨T⟩(items[0]) = Cell⟨T⟩(items[0]) ∧ n > 0` of `put` does not hold, when items.size = 1, items[0] = 3, n = 0",
        "57:8: the precondition `Cell⟨T⟩(items[0]) = Cell⟨T⟩(x)` of `begin_with` does not hold, when items[0] = 3, x = 4",
        "65:10: the precondition `counters.size > 0 ⇒ amount(counters[0]) = 1 ∧ n > 0` of `put` does not hold, when counters.size = 1, amount(counters[0]) = 1, n = 0"
      ],
      <<~'PARFE'
        data Cell⟨T⟩(value :: T)
        end

        class Counter
          let @count :: Integer
          attr_reader :count

          def initialize(count :: Integer) → void
            @count = count
          end
        end

        measure amount(counter :: own Counter) → Integer ≜ counter.count

        class Group
          let @counters :: own Array⟨own Counter⟩
          model counters :: seq⟨own Counter⟩
          model counters = @counters

          def initialize → void
            @counters = new Array⟨own Counter⟩()
          end

          def put(n :: Integer) → void
            requires counters.size > 0 ⇒ amount(counters[0]) = 1 ∧ n > 0
          end
        end

        class Box⟨T⟩
          var @items :: frozen Array⟨T⟩
          model items :: seq⟨T⟩
          model items = @items

          def initialize(given :: frozen Array⟨T⟩) → void
            ensures items′ = given->elements
            @items = given
          end

          def put(n :: Integer) → void
            requires items.size > 0 ⇒ Cell⟨T⟩(items[0]) = Cell⟨T⟩(items[0]) ∧ n > 0
          end

          def begin_with(x :: T) → void
            requires items.size > 0
            requires Cell⟨T⟩(items[0]) = Cell⟨T⟩(x)
          end
        end

        class Probe
          def generic(box :: Box⟨Integer⟩) → void
            requires box->items.size > 0
            requires box->items[0] = 3
            box.put(1)
            box.begin_with(3)
            box.put(0)
            assert box->items[0] = 3
            box.begin_with(4)
          end

          # The counters of the group are only read here
          def views(group :: Group) → void
            requires group->counters.size > 0
            requires group->counters[0].count = 1
            group.put(1)
            group.put(0)
          end
        end
      PARFE
    )
  end

  # A product of two parameters of a method without a body is read where a call gives a literal for one. A call that
  # does not is an error, as the precondition is not proved there.
  def test_preconditions_that_are_not_linear_at_calls
    errors = check(<<~'PARFE')
      extern class Sheet
        def area(a :: Integer, b :: Integer) → Integer
          requires a * b > 0
      end

      interface Shape
        abstract def scaled(a :: Integer, b :: Integer) → Integer
          requires a / b > 0
      end

      class Probe
        def calls(sheet :: Sheet, shape :: Shape, n :: Integer, m :: Integer) → void
          requires n > 5
          sheet.area(2, n)
          sheet.area(n, m)
          shape.scaled(n, 2)
          shape.scaled(n, m)
        end
      end
    PARFE
    assert_equal(
      [
        "15:10: the precondition `a * b > 0` of `area` does not hold: `a * b` is not linear: one side of `*` must be an integer literal",
        "17:10: the precondition `a / b > 0` of `scaled` does not hold: `a / b` divides by what is not a positive integer literal"
      ],
      errors
    )
  end

  def test_refinements_of_other_types_than_classes
    assert_errors(
      [
        "25:16: `false` may not be `{ on :: bool where on }`, when false = false",
        "26:26: `n` may not be `{ x :: Integer | nil where x ≠ nil }`, when n = nil"
      ],
      <<~'PARFE'
        class Box⟨T⟩
          let @item :: T where @item ≠ nil

          def initialize(x :: T where x ≠ nil) → void
            @item = x
          end

          def item → T
            ensures result ≠ nil
            @item
          end

          def put(x :: T where x ≠ nil) → void
          end

          def give(x :: T, on :: bool where on) → void
            requires x ≠ nil
            put(x)
          end
        end

        class Probe
          def calls(box :: Box⟨Integer?⟩, n :: Integer?) → void
            box.give(1, true)
            box.give(1, false)
            new Box⟨Integer?⟩(n)
          end
        end
      PARFE
    )
  end

  def test_types_of_binders_at_calls
    assert_errors(
      [
        "62:4: cannot prove `box.sized?(0)`",
        "64:8: the precondition `∀ x :: T ∈ items. n > 0` of `put` does not hold",
        "66:4: the precondition `∀ x :: T ∈ xs->elements. n > 0` of `take` does not hold",
        "73:10: the precondition `∀ c :: own Counter ∈ counters. n > 0` of `put` does not hold"
      ],
      <<~'PARFE'
        class Counter
          let @count :: Integer
          attr_reader :count

          def initialize(count :: Integer) → void
            ensures @count′ = count
            @count = count
          end
        end

        class Group
          let @counters :: own Array⟨own Counter⟩
          model counters :: seq⟨own Counter⟩
          model counters = @counters

          def initialize → void
            @counters = new Array⟨own Counter⟩()
          end

          def put(n :: Integer) → void
            requires ∀ c :: own Counter ∈ counters. n > 0
          end
        end

        class Box⟨T⟩
          var @items :: frozen Array⟨T⟩
          model items :: seq⟨T⟩
          model items = @items

          def initialize(given :: frozen Array⟨T⟩) → void
            ensures items′ = given->elements
            @items = given
          end

          def sized?(n :: Integer) → bool ≜ ∀ x :: T ∈ items. n > 0
            @items.empty? || n > 0
          end

          def put(n :: Integer) → void
            requires ∀ x :: T ∈ items. n > 0
          end

          def size → Integer
            ensures ∀ x :: T ∈ items. result = 5
            @items.empty? ? 0 : 5
          end
        end

        class Probe
          def take⟨T⟩(xs :: Array⟨T⟩, n :: Integer) → Array⟨T⟩
            requires ∀ x :: T ∈ xs->elements. n > 0
            ensures ∀ x :: T ∈ result->elements. n > 0
            xs
          end

          def calls(box :: Box⟨Integer⟩, xs :: Array⟨Integer⟩) → void
            requires box->items.size > 0 ∧ box->items[0] = 1
            requires xs.size > 0 ∧ xs->elements[0] = 1
            let size = box.size
            assert size = 5
            assert box.sized?(1)
            assert box.sized?(0)
            box.put(1)
            box.put(0)
            take(xs, 1)
            take(xs, 0)
          end

          # The counters of the group are only read here
          def views(group :: Group) → void
            requires group->counters.size > 0 ∧ group->counters[0].count = 1
            group.put(1)
            group.put(0)
          end
        end
      PARFE
    )
  end

  def test_texts_of_objects_with_a_reader_named_text
    errors = check(<<~'PARFE')
      class Label
        let @text :: String
        attr_reader :text

        def initialize(text :: String) → void
          @text = text
        end
      end

      class Tag
        let @name :: String
        model text :: String
        model text = @name

        def initialize(name :: String) → void
          @name = name
        end
      end

      data Item(word :: frozen String, tag :: frozen String where tag.size > 0)
      end

      class Probe
        # `#{x}` writes `to_s` of an object, which is not known, and not what its reader `text` gives
        def label(label :: Label) → fresh String
          ensures result->text = label.text->text
          "#{label}"
        end

        def tag(tag :: Tag) → fresh String
          ensures result->text.size = 7
          "<#{tag}>"
        end

        # A string that is frozen, or of a refinement, is written with its text
        def string(text :: String, item :: Item) → fresh String
          ensures result->text = "<" + text->text + item.word->text + item.tag->text + ">"
          "<#{text}#{item.word}#{item.tag}>"
        end
      end
    PARFE
    assert_equal(
      [
        "27:4: the postcondition `result->text = label.text->text` of `label` does not hold",
        "32:4: the postcondition `result->text.size = 7` of `tag` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # The types of the specifications are named in lower case, so a class of a program can have their names
  def test_differences_of_types
    assert_errors(
      [
        "29:14: `∖` cannot take `nil` away from `Object`, which has other values too: write the members that are left",
        "30:14: `∖` cannot take `:x` away from `Symbol`, which has other values too: write the members that are left",
        "31:12: `∖` cannot take `Sub` away from `Base`, which has other values too: write the members that are left",
        "32:13: `∖` takes values away from classes, `nil`, `bool`, literals, tuples, records, and functions, not from `Shape`",
        "33:19: `∖` takes away the values of classes, `nil`, `bool`, and literals, not of `Shape`",
        "34:13: `∖` cannot take `true` away from `bool`, which has other values too: write the members that are left",
        "35:15: `again ∖ Base` is a member of itself",
        "86:20: `∖` takes values away from classes, `nil`, `bool`, literals, tuples, records, and functions, not from `T`",
        "57:19: expected `Named | Bottom`, but `Named | Union`",
        "68:12: expected `:x`, but `(:x | :y | Integer) ∖ :x`"
      ],
      <<~PARFE
        data Named(name :: Symbol)
        end

        data Union(types :: frozen Array⟨ty ∖ (Union | Bottom)⟩)
        end

        data Bottom()
        end

        type ty = Named | Union | Bottom

        class Base
        end

        class Sub < Base
        end

        module Tagged
        end

        class Tag
          mix Tagged
        end

        interface Shape
          abstract def area → Integer
        end

        type object = Object ∖ nil
        type symbol = Symbol ∖ :x
        type base = Base ∖ Sub
        type shape = Shape ∖ Base
        type implemented = Integer ∖ Shape
        type truth = bool ∖ true
        type looping = again ∖ Base
        type again = looping | Sub

        class Build
          def flat(types :: Array⟨ty⟩) → Array⟨ty ∖ (Union | Bottom)⟩
            let members = new Array⟨ty ∖ (Union | Bottom)⟩()
            types.each do |each_type|
              if each_type.is_a?(Union)
                each_type.types.each { |member| members << member }
              elsif each_type.is_a?(Named)
                members << each_type
              end
            end
            members
          end

          def wrong(types :: Array⟨ty⟩) → Array⟨ty ∖ Union⟩
            let members = new Array⟨ty ∖ Union⟩()
            types.each do |each_type|
              if each_type.is_a?(Bottom)
                members << each_type
              else
                members << each_type
              end
            end
            members
          end

          def sub(x :: Sub ∖ Base) → Integer
            x
          end

          def literals(x :: (:x | :y | Integer) ∖ :x, y :: (:x | :y | Integer) \\ :x) → :y | Integer
            let z = y :: :x
            x
          end

          def optional(x :: Integer? ∖ nil) → Integer
            x
          end

          def mixed(x :: (Tag | Symbol | nil) ∖ Tagged) → Symbol?
            x
          end

          def kept(x :: (Named | Union)? ∖ Union) → Named?
            x
          end
        end

        class Box⟨T⟩
          def take(value :: T ∖ nil) → void
          end
        end
      PARFE
    )
  end

  def test_types_of_the_specifications_in_lower_case
    assert_errors(
      [
        "22:0: `map` is a type of the specifications, and a type alias has another name",
        "17:19: `size` of `Text` is not a reader, a field of `data`, or a method with a formula"
      ],
      <<~PARFE
        class Text
          let @body :: String

          def initialize(body :: String) → void
            @body = body
          end

          attr_reader :body
        end

        measure shout(text :: text) → text ≜ text + "!"

        class Labels
          # A parameter can be named `text`, and `Text` is the class above, not a text of the specifications
          def label(text :: String) → Text
            ensures shout(text->text) = text->text + "!"
            ensures result.size = 0
            new Text(text)
          end
        end

        type map = Integer
      PARFE
    )
  end

  # A map of the specifications is the values of its keys, without nil values
  def test_maps
    assert_errors(
      [
        "20:6: the proof of `wrong` does not show `m[k] = v`, when m[k] = nil",
        "23:6: the proof of `wrong_update` does not show `m + {k => v} = m`"
      ],
      <<~PARFE
        data Alias(old :: Symbol)
        end

        measure known(m :: map⟨Symbol, Alias⟩, k :: Symbol) → bool ≜ k ∈ m

        lemma lookups: ∀ m :: map⟨Symbol, Integer⟩, k :: Symbol, v :: Integer, j :: Symbol.
          k ≠ j ⇒
            (m + {k => v})[k] = v ∧
            (m + {k => v})[j] = m[j] ∧
            k ∈ m + {k => v} ∧
            {}[k] = nil ∧
            k ∉ {} ∧
            {k => v, j => 2}[j] = 2 ∧
            m + {k => v} + {k => v} = m + {k => v} ∧
            k ∉ m + {k => nil} ∧
            {k => v} = {k => v, j => nil}
        end

        # Nothing says what `m` has
        lemma wrong: ∀ m :: map⟨Symbol, Integer⟩, k :: Symbol, v :: Integer. m[k] = v
        end

        lemma wrong_update: ∀ m :: map⟨Symbol, Integer⟩, k :: Symbol, v :: Integer. m + {k => v} = m
        end

        # `k ∈ m` narrows `m[k]` to the type of the values
        lemma values: ∀ m :: map⟨Symbol, Alias⟩, n :: map⟨Symbol, Integer⟩, k :: Symbol.
          (k ∈ n ⇒ n[k] + 1 > n[k]) ∧
          (k ∈ n ∧ n[k] > 0 ⇒ n[k] ≥ 1) ∧
          (known(m, k) ⇒ m[k] ≠ nil) ∧
          (k ∈ m ∧ m[k].old = :b ⇒ m[k].old ≠ :c)
        end
      PARFE
    )
  end

  def test_maps_that_are_not_written
    assert_errors(
      [
        "2:6: `+` of a map takes the entries written in a map, as `m + {k => v}`",
        "3:4: `size` is not of a map, which has `[k]` and `keys`",
        "4:2: `m[k]` can be nil, which is not an integer: write `m[k] ≠ nil ⇒` before it",
        "5:13: `+` of a map takes the entries written in a map, as `{k => 1} + {k => v}`",
        "10:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~PARFE
        lemma errors: ∀ m, n :: map⟨Symbol, Integer⟩, k :: Symbol.
          m + n = n ∧
          m.size ≥ 0 ∧
          m[k] + 1 > 0 ∧
          {k => 1} + m = m
        end

        class Probe
          def run(k :: Symbol) → void
            check! {k => 1}[k] = 1
          end
        end
      PARFE
    )
  end

  # The entries of a `Hash` are a map, which the contracts of the prelude say of a hash whose keys are compared by
  # identity, and `compare_by_identity`, which would compare the integers and the values of a `data` by the objects too,
  # is not declared
  def test_entries_of_hashes
    errors = check(<<~PARFE)
      data Key(id :: Integer)
      end

      data Named(name :: frozen String)
      end

      class Tag
        override def hash → Integer
          1
        end

        override def eql?(other :: unknown) → bool
          true
        end
      end

      class Plain
      end

      class Counter
        def count(index :: Hash⟨Symbol, Integer⟩, key :: Symbol) → Integer
          ensures key ∈ index->entries ⇒ result = index->entries[key]
          ensures key ∉ index->entries ⇒ result = 0
          let found = index[key]
          found ? found : 0
        end

        def bump(index :: Hash⟨Symbol, Integer⟩, key :: Symbol) → void
          modifies index
          ensures index->entries[key]′ = (if key ∈ index->entries then index->entries[key] + 1 else 1)
          let old = index[key]
          if old
            index[key] = old + 1
          else
            index[key] = 1
          end
        end

        def literal → Integer
          ensures result = 3
          let h = { a: 1, b: 2 } :: frozen Hash⟨Symbol, Integer⟩
          h.fetch(:a) + h.fetch(:b)
        end

        def removed(index :: Hash⟨Symbol, Integer⟩, key :: Symbol) → void
          modifies index
          ensures key ∉ index->entries′
          index.delete(key)
        end

        def cleared(index :: Hash⟨Symbol, Integer⟩) → void
          modifies index
          ensures index->entries′ = {}
          index.clear
        end

        def added(index :: Hash⟨Symbol, Integer⟩, key :: Symbol) → void
          modifies index
          ensures key ∈ index->entries ⇒ index->entries′ = index->entries
          unless index.key?(key)
            index[key] = 0
          end
        end

        # `key?` is true of a key whose value is nil, which the entries do not have
        def filled(index :: Hash⟨Symbol, Integer⟩, key :: Symbol) → void
          modifies index
          ensures key ∈ index->entries ⇒ index->entries′ = index->entries
          ensures key ∈ index->entries′
          unless index[key]
            index[key] = 0
          end
        end

        # A `data` of integers and an object without `==` are keys by identity
        def keys(index :: Hash⟨Key, Integer⟩, plains :: Hash⟨Plain, Integer⟩, plain :: Plain) → void
          modifies index, plains
          ensures index->entries[Key(1)]′ = 5
          ensures plains->entries[plain]′ = 6
          index[new Key(id: 1)] = 5
          plains[plain] = 6
        end

        # A hash finds a string, a `data` of a string, and an object of a class with its own `hash` by `eql?`
        def strings(index :: Hash⟨String, Integer⟩, key :: String) → Integer?
          ensures result = index->entries[key]
          index[key]
        end

        def names(index :: Hash⟨Named, Integer⟩, key :: Named) → Integer?
          ensures result = index->entries[key]
          index[key]
        end

        def tags(index :: Hash⟨Tag, Integer⟩, key :: Tag) → Integer?
          ensures result = index->entries[key]
          index[key]
        end

        def string_literal → Integer?
          ensures result = 1
          let h = { "a" => 1 } :: frozen Hash⟨frozen String, Integer⟩
          h["a"]
        end

        # A hash that compares the keys by the objects does not find a large integer or a `data` by its value
        def identity(index :: Hash⟨Key, Integer⟩) → void
          modifies index
          index.compare_by_identity
        end
      end
    PARFE
    assert_equal 5, errors.size, errors.join("\n")
    assert_match(/\A87:4: the postcondition `result = index->entries\[key\]` of `strings` does not hold/, errors[0])
    assert_match(/\A92:4: the postcondition `result = index->entries\[key\]` of `names` does not hold/, errors[1])
    assert_match(/\A97:4: the postcondition `result = index->entries\[key\]` of `tags` does not hold/, errors[2])
    assert_match(/\A103:4: the postcondition `result = 1` of `string_literal` does not hold/, errors[3])
    assert_equal "109:10: `compare_by_identity` is not a method of `Hash⟨Key, Integer⟩`", errors[4]
  end

  # A model of a map is the entries of the `Hash` of its instance variable
  def test_map_models
    assert_errors(
      ["47:8: the entries of `@index` are not known for the model `index`: a hash finds keys of `String` by `eql?` and `hash`, which do not compare them by identity"],
      <<~PARFE
        data Decl(name :: Symbol, depth :: Integer)
        end

        class Registry
          model known :: map⟨Symbol, Decl⟩
          let @known :: own Hash⟨Symbol, Decl⟩
          model known = @known

          def initialize → void
            ensures known′ = {}
            @known = new Hash⟨Symbol, Decl⟩()
          end

          def add(decl :: Decl) → void
            modifies @known
            ensures known′ = known + {decl.name => decl}
            @known[decl.name] = decl
          end

          def find(name :: Symbol) → Decl?
            ensures result = known[name]
            @known[name]
          end

          def depth(name :: Symbol) → Integer
            requires name ∈ known
            ensures  name ∈ known ⇒ result = known[name].depth
            @known.fetch(name).depth
          end
        end

        class User
          def run(registry :: Registry) → void
            requires registry->known = {}
            modifies registry
            ensures  registry->known′ = {:a => Decl(:a, 1), :b => Decl(:b, 2)}
            registry.add(new Decl(name: :a, depth: 1))
            registry.add(new Decl(name: :b, depth: 2))
            let found = registry.find(:a)
            assert found ≠ nil
            let depth = registry.depth(:b)
            assert depth = 2
          end
        end

        class Named
          model index :: map⟨String, Integer⟩
          let @index :: own Hash⟨String, Integer⟩
          model index = @index

          def initialize → void
            @index = new Hash⟨String, Integer⟩()
          end
        end
      PARFE
    )
  end

  # A hash finds a frozen array of integers and symbols by its elements, so its entries are a map of the sequences
  def test_alternatives_that_narrow_types
    assert_errors(
      ["9:101: `items` of `Row | Leaf` is not a reader, a field of `data`, or a method with a formula"],
      <<~PARFE
        data Leaf(name :: Symbol)
        end
        data Row(name :: Symbol, items :: frozen Array⟨Integer⟩)
        end
        data Column(name :: Symbol, items :: frozen Array⟨Integer⟩)
        end

        measure items(node :: Leaf | Row | Column) → Integer ≜ if node is Row ∨ node is Column then node.items.size else 0
        measure wrong(node :: Leaf | Row | Column) → Integer ≜ if node is Row ∨ node is Leaf then node.items.size else 0
        measure others(node :: Leaf | Row | Column) → Integer ≜ if ¬(node is Row ∨ node is Column) then 0 else node.items.size

        class Counter
          def self.count(node :: Leaf | Row | Column) → Integer
            ensures result = items(node) ∧ result = others(node)
            case node
            when Row, Column
              node.items.size
            else
              0
            end
          end
        end
      PARFE
    )
  end

  def test_quantifiers_of_least_predicates_in_quantifiers
    # What a rule of `lists` says in a quantifier is the same in and out of the quantifiers of the invariant
    assert_errors(
      ["33:4: the postcondition `∀ i ∈ 0...rows.size. lists(result->elements[i], rows->elements[i])` of `wrong` does not hold, when rows.size = 1"],
      <<~PARFE
        data Row(items :: frozen Array⟨Integer⟩)
        end

        least predicate lists(row :: Row, source :: Row)
          | row.items.size = source.items.size ∧ (∀ i ∈ 0...row.items.size. row.items->elements[i] = source.items->elements[i]) ⟹ lists(row, source)

        class Rows
          def self.copy(row :: Row) → Row
            ensures lists(result, row)
            row
          end

          def self.copies(rows :: frozen Array⟨Row⟩) → fresh Array⟨Row⟩
            ensures result.size = rows.size
            ensures ∀ i ∈ 0...rows.size. lists(result->elements[i], rows->elements[i])
            let found = new Array⟨Row⟩()
            var index = 0
            while index < rows.size
              invariant 0 ≤ index ≤ rows.size ∧ found.size = index
              invariant ∀ i ∈ 0...index. lists(found->elements[i], rows->elements[i])
              decreases rows.size - index
              found << copy(rows.fetch(index))
              index += 1
            end
            found
          end

          def self.wrong(rows :: frozen Array⟨Row⟩) → fresh Array⟨Row⟩
            requires rows.size = 1
            ensures ∀ i ∈ 0...rows.size. lists(result->elements[i], rows->elements[i])
            let found = new Array⟨Row⟩()
            found << new Row(items: [1, 2, 3])
            found
          end
        end
      PARFE
    )
  end

  def test_maps_without_entries_of_least_functions
    assert_errors(
      ["13:4: the postcondition `result->entries = places(names->elements)` of `wrong` does not hold"],
      <<~PARFE
        least function places(names :: seq⟨Symbol⟩) → map⟨Symbol, Integer⟩ | nil
          | places([]) = {}
          | places(names + [name]) = places(names) + {name => names.size}

        class Places
          def self.none → fresh Hash⟨Symbol, Integer⟩
            ensures result->entries = places([])
            new Hash⟨Symbol, Integer⟩()
          end

          def self.wrong(names :: frozen Array⟨Symbol⟩) → fresh Hash⟨Symbol, Integer⟩
            ensures result->entries = places(names->elements)
            new Hash⟨Symbol, Integer⟩()
          end
        end
      PARFE
    )
  end

  def test_keys_of_hashes
    assert_errors(
      [
        "21:4: the postcondition `∀ name ∈ depths->entries. ∃ found ∈ result->elements. found = name` of `wrong` does not hold",
        "27:4: the postcondition `result ⇒ [:A] ∉ depths->entries` of `wrong_path` does not hold, when result = true"
      ],
      <<~PARFE
        class Depths
          def self.names(depths :: view Hash⟨Symbol, Integer⟩) → fresh Array⟨Symbol⟩
            ensures ∀ name ∈ depths->entries. ∃ found ∈ result->elements. found = name
            depths.keys
          end

          # A frozen array of symbols is a key by its elements
          def self.paths(depths :: view Hash⟨frozen Array⟨Symbol⟩, Integer⟩) → fresh Array⟨frozen Array⟨Symbol⟩⟩
            ensures ∀ path ∈ depths->entries. ∃ found ∈ result->elements. found->elements = path
            depths.keys
          end

          def self.none(depths :: view Hash⟨Symbol, Integer⟩) → bool
            ensures result ⇒ :top ∉ depths->entries
            let names = depths.keys
            names.empty?
          end

          def self.wrong(depths :: view Hash⟨Symbol, Integer⟩) → fresh Array⟨Symbol⟩
            ensures ∀ name ∈ depths->entries. ∃ found ∈ result->elements. found = name
            new Array⟨Symbol⟩()
          end

          def self.wrong_path(depths :: view Hash⟨frozen Array⟨Symbol⟩, Integer⟩) → bool
            ensures result ⇒ [:A] ∉ depths->entries
            let paths = depths.keys
            !paths.empty?
          end
        end
      PARFE
    )
  end

  # The keys of a hash in their order, which are known where the keys are compared by identity and no value is nil
  def test_ordered_keys_of_hashes
    assert_errors(
      [
        "30:4: cannot prove `values->keys = [:b, :a]`",
        "36:4: the postcondition `(values->keys′).size = values->keys.size - 1` of `wrong_delete` does not hold, when (values->keys′).size = 1, values->keys.size = 1",
        "44:4: cannot prove `values->keys = [key]`",
        "53:4: cannot prove `values->keys = [path, other]`",
        "62:4: cannot prove `values->keys = [:a, :a]`",
        "69:4: cannot prove `values->keys = [:a]`"
      ],
      <<~PARFE
        class Hashes
          def self.write(values :: Hash⟨Symbol, Integer⟩) → void
            requires values->keys = [:a, :b]
            requires values->entries = {:a => 1, :b => 2}
            modifies values
            values[:c] = 3
            assert values->keys = [:a, :b, :c] ∧ values.size = 3
            values[:a] = 4
            assert values->keys = [:a, :b, :c]
            values.delete(:a)
            assert values->keys = [:b, :c]
            values[:a] = 5
            assert values->keys = [:b, :c, :a]
            let first = values.shift
            assert first ≠ nil ∧ first->elements = [:b, 2]
            assert values->keys = [:c, :a] ∧ values->entries = {:c => 3, :a => 5}
            let copy = values.dup
            assert copy->keys = values->keys
            let list = values.values
            assert list->elements = [3, 5]
            values.clear
            assert values->keys = [] ∧ values.empty?
          end

          def self.wrong(values :: Hash⟨Symbol, Integer⟩) → void
            requires values->keys = [:a, :b]
            requires values->entries = {:a => 1, :b => 2}
            modifies values
            values[:a] = 3
            assert values->keys = [:b, :a]
          end

          def self.wrong_delete(values :: Hash⟨Symbol, Integer⟩, key :: Symbol) → void
            modifies values
            ensures (values->keys′).size = values->keys.size - 1
            values.delete(key)
          end

          # A string is found by its contents, and a key is a copy of it
          def self.strings(values :: Hash⟨String, Integer⟩, key :: String) → void
            requires values->keys = []
            modifies values
            values[key] = 1
            assert values->keys = [key]
          end

          # An array too
          def self.paths(values :: Hash⟨frozen Array⟨Symbol⟩, Integer⟩, path :: frozen Array⟨Symbol⟩, other :: frozen Array⟨Symbol⟩) → void
            requires values->keys = [] ∧ path ≠ other
            modifies values
            values[path] = 1
            values[other] = 1
            assert values->keys = [path, other]
          end

          # A key whose value is nil is one of the keys, and not of the entries
          def self.nils(values :: Hash⟨Symbol, Integer?⟩) → void
            requires values->keys = []
            modifies values
            values[:a] = nil
            values[:a] = nil
            assert values->keys = [:a, :a]
          end

          def self.anything⟨V⟩(values :: Hash⟨Symbol, V⟩, value :: V) → void
            requires values->keys = []
            modifies values
            values[:a] = value
            assert values->keys = [:a]
          end
        end
      PARFE
    )
  end

  # `s - d` is the elements of a sequence that are not members of a set
  def test_removals_from_sequences
    assert_errors(
      [
        "9:6: the proof of `wrong` does not show `(s + [x]) - {x} = s`",
        "11:51: `t` is `seq⟨Symbol⟩`, which is not a set",
        "13:6: the proof of `wrong_member` does not show `s - {1} = s`"
      ],
      <<~PARFE
        lemma parts: ∀ s, t :: seq⟨Symbol⟩, d :: set⟨Symbol⟩. (s + t) - d = (s - d) + (t - d)
        end
        lemma written: ∀ x, y, z :: Symbol. x ≠ y ∧ y ≠ z ∧ x ≠ z ⇒ [x, y, z, y] - {y} = [x, z] ∧ [x, y, z] - ∅ = [x, y, z]
        end
        lemma shorter: ∀ s :: seq⟨Symbol⟩, d :: set⟨Symbol⟩. (s - d).size ≤ s.size ∧ [] - d = []
        end
        lemma numbers: ∀ s :: seq⟨Integer⟩, n :: Integer. n > 3 ⇒ (s + [n]) - {n} = s - {n} ∧ (s + [n]) - {3} = s - {3} + [n]
        end
        lemma wrong: ∀ s :: seq⟨Symbol⟩, x :: Symbol. (s + [x]) - {x} = s
        end
        lemma wrong_kind: ∀ s, t :: seq⟨Symbol⟩. s - t = s
        end
        lemma wrong_member: ∀ s :: seq⟨Symbol⟩. s - {1} = s
        end
      PARFE
    )
  end

  # `model keys = @values->keys` is a model of the object in the instance variable
  def test_models_of_models
    assert_errors(
      [
        "11:16: `@values->keys` is the model `keys`, and is not another model",
        "15:18: `@values->keys` is the model `keys`, and is not another model",
        "12:8: `@values->entries` is another model of the class, which is written without `->entries`",
        "14:8: the model `numbers` is `seq⟨Integer⟩`, and `@values->keys` is `seq⟨Symbol⟩`",
        "16:8: `size` is not a model of `own Hash⟨Symbol, Integer⟩`, of a class of `extern`",
        "18:8: the keys of `@names` are not known for the model `names`: a hash finds keys of `String` by `eql?` and `hash`, which do not compare them by identity",
        "20:8: the keys of `@notes` are not known for the model `notes`: a value of `Integer | nil` can be nil"
      ],
      <<~PARFE
        class Table
          let @values :: own Hash⟨Symbol, Integer⟩
          let @names :: own Hash⟨String, Integer⟩
          let @notes :: own Hash⟨Symbol, Integer?⟩
          let @list :: own Array⟨Integer⟩
          model keys :: seq⟨Symbol⟩
          model keys = @values->keys
          model values :: map⟨Symbol, Integer⟩
          model values = @values
          model again :: seq⟨Symbol⟩
          model again = @values->keys
          model entries :: map⟨Symbol, Integer⟩
          model entries = @values->entries
          model numbers :: seq⟨Integer⟩
          model numbers = @values->keys
          model size :: Integer
          model size = @values->size
          model names :: seq⟨String⟩
          model names = @names->keys
          model notes :: seq⟨Symbol⟩
          model notes = @notes->keys
          model list :: seq⟨Integer⟩
          model list = @list->elements

          def initialize → void
            @values = new Hash⟨Symbol, Integer⟩()
            @names = new Hash⟨String, Integer⟩()
            @notes = new Hash⟨Symbol, Integer?⟩()
            @list = new Array⟨Integer⟩()
          end
        end
      PARFE
    )
  end

  def test_map_models_of_arrays
    errors = check(<<~PARFE)
      class Registry
        model known :: map⟨seq⟨Symbol⟩, Integer⟩
        let @known :: own Hash⟨frozen Array⟨Symbol⟩, Integer⟩
        model known = @known

        def initialize → void
          ensures known′ = {}
          @known = new Hash⟨frozen Array⟨Symbol⟩, Integer⟩()
        end

        def add(path :: frozen Array⟨Symbol⟩, n :: Integer) → void
          modifies known
          ensures known′ = known + {path->elements => n}
          @known[path] = n
        end

        def find(path :: view Array⟨Symbol⟩) → Integer?
          ensures result = known[path->elements]
          @known[path]
        end

        def deep?(path :: view Array⟨Symbol⟩) → bool
          ensures result ⇔ path->elements ∈ known ∧ path.size > 1
          let found = @known[path]
          found ? path.size > 1 : false
        end
      end

      class User
        # Another array with the same symbols is the same key
        def self.same → Integer
          ensures result = 1
          let registry = new Registry()
          registry.add([:A, :B], 1)
          registry.find([:A, :B].dup) || 0
        end

        def self.other → Integer
          ensures result = 1
          let registry = new Registry()
          registry.add([:A, :B], 1)
          registry.find([:A].dup) || 0
        end

        def self.lookup(index :: Hash⟨frozen Array⟨Integer⟩, Symbol⟩, key :: view Array⟨Integer⟩) → Symbol?
          ensures result = index->entries[key->elements]
          index[key]
        end

        def self.store(index :: Hash⟨frozen Array⟨Integer⟩, Symbol⟩, key :: frozen Array⟨Integer⟩) → void
          modifies index
          ensures key->elements ∈ index->entries′
          index[key] = :x
        end

        # An array that is not frozen can change after it is a key, and a string is not of the keys by their contents
        def self.mutable(index :: Hash⟨Array⟨Symbol⟩, Integer⟩, key :: Array⟨Symbol⟩) → Integer?
          ensures result = index->entries[key->elements]
          index[key]
        end

        def self.strings(index :: Hash⟨frozen Array⟨String⟩, Integer⟩, key :: frozen Array⟨String⟩) → Integer?
          ensures result = index->entries[key->elements]
          index[key]
        end
      end

      class Named
        model index :: map⟨seq⟨String⟩, Integer⟩
        let @index :: own Hash⟨frozen Array⟨String⟩, Integer⟩
        model index = @index

        def initialize → void
          @index = new Hash⟨frozen Array⟨String⟩, Integer⟩()
        end
      end
    PARFE
    assert_equal 5, errors.size, errors.join("\n")
    assert_equal "69:8: the model `index` is `map⟨seq⟨String⟩, Integer⟩`, and `@index` is `own Hash⟨frozen Array⟨String⟩, Integer⟩`", errors[0]
    assert_match(/\A42:4: the postcondition `result = 1` of `other` does not hold/, errors[1])
    assert_match(/\A59:4: the postcondition `result = index->entries\[key->elements\]` of `mutable` does not hold/, errors[2])
    assert_match(/\A64:4: the postcondition `result = index->entries\[key->elements\]` of `strings` does not hold/, errors[3])
    assert_equal "69:8: the entries of `@index` are not known for the model `index`: a hash finds keys of `frozen Array⟨String⟩` by `eql?` and `hash`, which do not compare them by identity", errors[4]
  end

  # A set of the specifications is its members, and `∀` and `∃` of a set or of the keys of a map are written for the
  # values of a query
  def test_sets
    assert_errors(
      [
        "37:6: the proof of `wrong` does not show `a ∈ s`",
        "40:6: the proof of `wrong_forall` does not show `∀ x ∈ s ∪ {Decl(:b, 0)}. x.depth > 0`"
      ],
      <<~PARFE
        data Decl(name :: Symbol, depth :: Integer)
        end

        lemma sets: ∀ s, t :: set⟨Symbol⟩, a, b :: Symbol.
          a ∈ {a, b} ∧
          a ∉ ∅ ∧
          s ∪ t = t ∪ s ∧
          (a ∈ s ⇒ a ∈ s ∪ t) ∧
          (a ∈ s ∩ t ⇔ a ∈ s ∧ a ∈ t) ∧
          a ∉ s - {a} ∧
          s ⊆ s ∪ t ∧
          s - t ⊆ s ∧
          s ∩ ∅ = ∅ ∧
          {a, b} = {b, a}
        end

        # The keys of a map are a set, and `m - s` is the map without the keys of `s`
        lemma keys: ∀ m :: map⟨Symbol, Integer⟩, k :: Symbol, v :: Integer.
          k ∈ (m + {k => v}).keys ∧
          (m + {k => v}).keys = m.keys ∪ {k} ∧
          k ∉ m - {k} ∧
          (m - {k}).keys = m.keys - {k} ∧
          {}.keys = ∅
        end

        lemma quantifiers: ∀ s :: set⟨Decl⟩, a :: Decl.
          (∀ x ∈ s. x.depth > 0) ∧ a ∈ s ⇒
            a.depth > 0 ∧ (∀ x ∈ s ∪ {Decl(:b, 1)}. x.depth > 0) ∧ (∃ x ∈ s. x.depth ≥ 1)
        end

        # `∀ j ∈ m` is of the keys of `m`, whose values are not nil
        lemma map_quantifiers: ∀ m :: map⟨Symbol, Decl⟩, k :: Symbol, d :: Decl.
          (∀ j ∈ m. m[j].depth ≥ 0) ∧ d.depth = 3 ⇒
            (∀ j ∈ m + {k => d}. (m + {k => d})[j].depth ≥ 0) ∧ (k ∈ m ⇒ m[k].depth ≥ 0)
        end

        lemma wrong: ∀ s, t :: set⟨Symbol⟩, a :: Symbol. a ∈ s ∪ t ⇒ a ∈ s
        end

        lemma wrong_forall: ∀ s :: set⟨Decl⟩.
          (∀ x ∈ s. x.depth > 0) ⇒ (∀ x ∈ s ∪ {Decl(:b, 0)}. x.depth > 0)
        end
      PARFE
    )
  end

  def test_sets_that_are_not_written
    assert_errors(
      [
        "2:8: `1` is `1`, which is not a set",
        "3:13: `n` is `Integer`, which is not a sequence, a set, a map, or a range of integers",
        "4:6: `k` is `Symbol`, which is not a set",
        "5:2: `[1]` is `seq⟨1⟩`, which is not a set",
        "10:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~PARFE
        lemma errors: ∀ s :: set⟨Integer⟩, m :: map⟨Symbol, Integer⟩, k :: Symbol, n :: Integer.
          s ∪ 1 = s ∧
          (∀ x ∈ n. x > 0) ∧
          m - k = m ∧
          [1] ⊆ s
        end

        class Probe
          def run(k :: Symbol) → void
            check! k ∈ {k}
          end
        end
      PARFE
    )
  end

  # The members of a Ruby `Set` are a set, which the contracts of the prelude say of a set whose members are compared by
  # identity, as the keys of a `Hash`
  def test_members_of_sets
    errors = check(<<~PARFE)
      class Tags
        model tags :: set⟨Symbol⟩
        let @tags :: own Set⟨Symbol⟩
        model tags = @tags

        def initialize → void
          ensures tags′ = ∅
          @tags = new Set⟨Symbol⟩()
        end

        def tag(name :: Symbol) → void
          modifies @tags
          ensures tags′ = tags ∪ {name}
          @tags << name
        end

        def untag(name :: Symbol) → void
          modifies @tags
          ensures name ∉ tags′
          @tags.delete(name)
        end

        def tagged?(name :: Symbol) → bool
          ensures result ⇔ name ∈ tags
          @tags.include?(name)
        end

        def common(other :: Set⟨Symbol⟩) → fresh Set⟨Symbol⟩
          ensures result->elements ⊆ tags
          @tags & other
        end
      end

      class User
        def run(tags :: Tags) → void
          requires tags->tags = ∅
          modifies tags
          ensures  tags->tags′ = {:a, :b}
          tags.tag(:a)
          tags.tag(:b)
          tags.tag(:a)
          let tagged = tags.tagged?(:b)
          assert tagged
        end

        def strings(set :: Set⟨String⟩, s :: String) → bool
          ensures result ⇔ s ∈ set->elements
          set.include?(s)
        end
      end

      class Names
        model names :: set⟨String⟩
        let @names :: own Set⟨String⟩
        model names = @names

        def initialize → void
          @names = new Set⟨String⟩()
        end
      end
    PARFE
    assert_equal 2, errors.size, errors.join("\n")
    assert_match(/\A48:4: the postcondition `result ⇔ s ∈ set->elements` of `strings` does not hold/, errors[0])
    assert_equal "53:8: the members of `@names` are not known for the model `names`: a set finds members of `String` by `eql?` and `hash`, which do not compare them by identity", errors[1]
  end

  def test_blocks_that_give_strings
    errors = check(<<~'PARFE')
      type amount = { n :: Integer where n > 0 }

      data Entry(kind :: :deposit | :withdrawal, amount :: amount, memo :: frozen String)
      end

      measure line(entry :: Entry) → text ≜
        (if entry.kind = :deposit then "+" else "-") + entry.amount.to_s + " " + entry.memo->text

      class Account
        let @entries :: own Array⟨Entry⟩
        let @title :: frozen String
        model entries :: seq⟨Entry⟩
        model entries = @entries

        def initialize(title :: frozen String) → void
          @entries = new Array⟨Entry⟩()
          @title = title
        end

        # A block that writes a string gives a new one each time, whose text is what the block writes: the characters, the
        # digits of an integer, and the text of a string. The `let` variables before the string are read for their names.
        def statement → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map do |entry|
            let sign = entry.kind == :deposit ? "+" : "-"
            "#{sign}#{entry.amount} #{entry.memo}"
          end
        end

        def joined → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map { |entry| (entry.kind == :deposit ? "+" : "-") + entry.amount.to_s + " " + entry.memo }
        end

        def branches → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map do |entry|
            if entry.kind == :deposit
              "+#{entry.amount} #{entry.memo}"
            else
              "-#{"#{entry.amount}"} #{entry.memo.to_s}"
            end
          end
        end

        # The block reads the variables and the instance variables of the method, in the state of the call
        def titled(mark :: view String) → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [@title->text + mark->text + (entry.amount * 2).to_s | entry ∈ entries]
          @entries.map do |entry|
            let amount = entry.amount
            let doubled = (amount * 2).to_s
            "#{@title}#{mark}#{doubled}"
          end
        end

        def amounts → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [entry.amount.to_s | entry ∈ entries]
          @entries.map { |entry| entry.amount }.map(&:to_s)
        end

        def twice → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [entry.memo->text + entry.memo->text | entry ∈ entries]
          @entries.map { |entry| entry.memo + entry.memo }
        end

        # A string that was there and a literal have their texts too
        def notes → fresh Array⟨frozen String⟩
          ensures [text->text | text ∈ result->elements] = [(if entry.kind = :deposit then entry.memo->text else "none") | entry ∈ entries]
          @entries.map { |entry| entry.kind == :deposit ? entry.memo : "none" }
        end

        # A block that gives the strings that are there is a formula, and the strings that a block writes are not they
        def memos → fresh Array⟨frozen String⟩
          ensures result->elements = [entry.memo | entry ∈ entries]
          @entries.map { |entry| entry.memo }
        end

        def copies → fresh Array⟨String⟩
          ensures result->elements = [entry.memo | entry ∈ entries]
          @entries.map { |entry| "#{entry.memo}" }
        end

        # A string is neither `nil` nor `false`
        def every → bool
          ensures result
          @entries.all? { |entry| "#{entry.amount}" }
        end

        def none → bool
          ensures result ⇔ entries.size = 0
          @entries.none? { |entry| entry.amount.to_s }
        end

        def kept → fresh Array⟨Entry⟩
          ensures ∀ entry ∈ entries. entry ∈ result->elements
          @entries.select { |entry| entry.memo + "!" }
        end

        # The bodies that write other lines
        def swapped → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map do |entry|
            let sign = entry.kind == :deposit ? "-" : "+"
            "#{sign}#{entry.amount} #{entry.memo}"
          end
        end

        def reordered → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map do |entry|
            let sign = entry.kind == :deposit ? "+" : "-"
            "#{sign}#{entry.memo} #{entry.amount}"
          end
        end

        def packed → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]
          @entries.map { |entry| (entry.kind == :deposit ? "+" : "-") + entry.amount.to_s + entry.memo }
        end

        def tripled(mark :: view String) → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [@title->text + mark->text + (entry.amount * 2).to_s | entry ∈ entries]
          @entries.map do |entry|
            let amount = entry.amount
            let doubled = (amount * 3).to_s
            "#{@title}#{mark}#{doubled}"
          end
        end

        def untitled(mark :: view String) → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [@title->text + mark->text + (entry.amount * 2).to_s | entry ∈ entries]
          @entries.map do |entry|
            let amount = entry.amount
            let doubled = (amount * 2).to_s
            "#{mark}#{@title}#{doubled}"
          end
        end

        def noted → fresh Array⟨frozen String⟩
          ensures [text->text | text ∈ result->elements] = [(if entry.kind = :deposit then entry.memo->text else "none") | entry ∈ entries]
          @entries.map { |entry| entry.kind == :deposit ? "none" : entry.memo }
        end
      end

      # The text is of the string where the method returns, and the string changes after it as another does
      class Lines
        let @lines :: own Array⟨own String⟩

        def initialize(xs :: Array⟨Integer⟩) → void
          requires xs.size = 2
          @lines = xs.map { |x| "<#{x}>" }
          assert @lines->elements[1]->text = "<" + xs->elements[1].to_s + ">"
          @lines.fetch(0) << "!"
          assert @lines->elements[0]->text = "<" + xs->elements[0].to_s + ">!"
          assert @lines->elements[0]->text = "<" + xs->elements[0].to_s + ">"
        end
      end

      data Word(word :: frozen String, tag :: frozen String where tag.size > 0)
      end

      # A string that is frozen, or of a refinement, is written with its text
      class Words
        def all(words :: Array⟨Word⟩) → fresh Array⟨String⟩
          ensures [text->text | text ∈ result->elements] = [word.word->text + word.tag->text | word ∈ words->elements]
          words.map { |word| "#{word.word}#{word.tag}" }
        end
      end
    PARFE
    assert_equal(
      [
        "80:4: the postcondition `result->elements = [entry.memo | entry ∈ entries]` of `copies` does not hold",
        "102:4: the postcondition `[text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]` of `swapped` does not hold",
        "110:4: the postcondition `[text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]` of `reordered` does not hold",
        "118:4: the postcondition `[text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]` of `packed` does not hold",
        "123:4: the postcondition `[text->text | text ∈ result->elements] = [@title->text + mark->text + (entry.amount * 2).to_s | entry ∈ entries]` of `tripled` does not hold",
        "132:4: the postcondition `[text->text | text ∈ result->elements] = [@title->text + mark->text + (entry.amount * 2).to_s | entry ∈ entries]` of `untitled` does not hold",
        "141:4: the postcondition `[text->text | text ∈ result->elements] = [(if entry.kind = :deposit then entry.memo->text else \"none\") | entry ∈ entries]` of `noted` does not hold",
        "155:4: cannot prove `@lines->elements[0]->text = \"<\" + xs->elements[0].to_s + \">\"`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_that_give_strings_in_contracts
    errors = check(<<~'PARFE')
      # `v = blk(x)` says that `v` is what the block gave for `x`. Of a block that writes a string, a call knows of it that
      # `v` is a string with the text that the block writes, where the postcondition gives the equality.
      extern class Bag
        let @items :: Array⟨Integer⟩
        attr_reader :items

        def apply⟨U⟩(x :: Integer, &blk :: λ(Integer) → U) → U
          ensures items.size ≥ 0 ∧ result = blk(x)
        def pick(x :: Integer, &blk :: λ(Integer) → unknown) → unknown
          ensures result = blk(x)
        def either⟨U⟩(x :: Integer, y :: Integer, &blk :: λ(Integer) → U) → U
          ensures result = blk(x) ∨ blk(y) = result
        def sample⟨U⟩(&blk :: λ(Integer) → U) → U?
          ensures result ≠ nil ⇒ ∃ x ∈ items->elements. result = blk(x)
        def chosen⟨U⟩(x :: Integer, y :: Integer, first :: bool, &blk :: λ(Integer) → U) → U
          ensures if first then result = blk(x) else result = blk(y) ∧ items.size ≥ 0
        def other⟨U⟩(x :: Integer, fallback :: U, &blk :: λ(Integer) → U) → U
          ensures ¬(result = blk(x))
        def differs⟨U⟩(x :: Integer, fallback :: U, &blk :: λ(Integer) → U) → U
          ensures result ≠ blk(x)
        def test⟨U⟩(x :: Integer, candidate :: U, &blk :: λ(Integer) → U) → bool
          ensures result ⇔ candidate = blk(x)
        def premise⟨U⟩(x :: Integer, candidate :: U, &blk :: λ(Integer) → U) → bool
          ensures candidate = blk(x) ⇒ result
        def conditional⟨U⟩(x :: Integer, candidate :: U, &blk :: λ(Integer) → U) → Integer
          ensures result = (if candidate = blk(x) then 1 else 0)
        def decided⟨U⟩(x :: Integer, candidate :: U, &blk :: λ(Integer) → U) → bool
          ensures if candidate = blk(x) then result else ¬result
        def same⟨U⟩(x :: Integer, y :: Integer, &blk :: λ(Integer) → U) → bool
          ensures blk(x) = blk(y) ⇒ result
        def holds(x :: Integer, &blk :: λ(Integer) → unknown) → bool
          ensures result ⇔ blk(x)
        def fails(x :: Integer, &blk :: λ(Integer) → unknown) → bool
          ensures result ⇔ ¬blk(x)
        def equal⟨U⟩(x :: Integer, y :: Integer, &blk :: λ(Integer) → U) → void
          ensures blk(x) = blk(y)
      end

      class Probe
        def apply(bag :: Bag, n :: Integer) → String
          ensures result->text = "<" + n.to_s + ">"
          bag.apply(n) { |x| "<#{x}>" }
        end

        def either(bag :: Bag, n :: Integer) → String
          ensures result->text = "<" + n.to_s + ">" ∨ result->text = "<" + (n + 1).to_s + ">"
          bag.either(n, n + 1) { |x| "<#{x}>" }
        end

        def sample(bag :: Bag) → String?
          ensures result ≠ nil ⇒ result->text.size ≥ 3
          bag.sample { |x| "<#{x}>" }
        end

        def chosen(bag :: Bag, first :: bool) → String
          ensures result->text = (if first then "<1>" else "<2>")
          bag.chosen(1, 2, first) { |x| "<#{x}>" }
        end

        def pick(bag :: Bag) → void
          let picked = bag.pick(1) { |x| "<#{x}>" }
          assert picked ≠ nil
        end

        # A string is neither `nil` nor `false`, whatever is around the condition
        def holds(bag :: Bag) → bool
          ensures result
          bag.holds(1) { |x| "<#{x}>" }
        end

        def fails(bag :: Bag) → bool
          ensures ¬result
          bag.fails(1) { |x| "<#{x}>" }
        end

        # Another string can have the text, and the block gives a new string each time, so a call knows nothing from an
        # equality that is not given: under `¬`, on the left of `⇒`, in `⇔`, as a condition, and of two strings of the block
        def other(bag :: Bag, fallback :: String) → String
          ensures result->text ≠ "<1>"
          bag.other(1, fallback) { |x| "<#{x}>" }
        end

        def differs(bag :: Bag, fallback :: String) → String
          ensures result->text ≠ "<1>"
          bag.differs(1, fallback) { |x| "<#{x}>" }
        end

        def differs_not(bag :: Bag, fallback :: String) → String
          ensures result->text = "<1>"
          bag.differs(1, fallback) { |x| "<#{x}>" }
        end

        def test(bag :: Bag, candidate :: String) → bool
          requires candidate->text = "<1>"
          ensures  result
          bag.test(1, candidate) { |x| "<#{x}>" }
        end

        def test_not(bag :: Bag, candidate :: String) → bool
          requires candidate->text = "<2>"
          ensures  ¬result
          bag.test(1, candidate) { |x| "<#{x}>" }
        end

        def premise(bag :: Bag, candidate :: String) → bool
          requires candidate->text = "<1>"
          ensures  result
          bag.premise(1, candidate) { |x| "<#{x}>" }
        end

        def conditional(bag :: Bag, candidate :: String) → Integer
          requires candidate->text = "<1>"
          ensures  result = 1
          bag.conditional(1, candidate) { |x| "<#{x}>" }
        end

        def conditional_not(bag :: Bag, candidate :: String) → Integer
          requires candidate->text = "<2>"
          ensures  result = 0
          bag.conditional(1, candidate) { |x| "<#{x}>" }
        end

        def decided(bag :: Bag, candidate :: String) → bool
          requires candidate->text = "<1>"
          ensures  result
          bag.decided(1, candidate) { |x| "<#{x}>" }
        end

        def same(bag :: Bag) → bool
          ensures result
          bag.same(1, 1) { |x| "<#{x}>" }
        end

        def equal(bag :: Bag) → void
          ensures false
          bag.equal(1, 2) { |x| "<#{x}>" }
        end
      end
    PARFE
    assert_equal(
      [
        "80:4: the postcondition `result->text ≠ \"<1>\"` of `other` does not hold",
        "85:4: the postcondition `result->text ≠ \"<1>\"` of `differs` does not hold",
        "90:4: the postcondition `result->text = \"<1>\"` of `differs_not` does not hold",
        "96:4: the postcondition `result` of `test` does not hold",
        "102:4: the postcondition `¬result` of `test_not` does not hold",
        "108:4: the postcondition `result` of `premise` does not hold",
        "114:4: the postcondition `result = 1` of `conditional` does not hold",
        "120:4: the postcondition `result = 0` of `conditional_not` does not hold",
        "126:4: the postcondition `result` of `decided` does not hold",
        "131:4: the postcondition `result` of `same` does not hold",
        "136:4: the postcondition `false` of `equal` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_that_give_strings_that_are_not_known
    errors = check(<<~'PARFE')
      data Item(name :: frozen String, note :: frozen String?, count :: Integer, kind :: :big | :small)
      end

      class Journal
        let @entries :: own Array⟨Integer⟩
        model entries :: seq⟨Integer⟩
        model entries = @entries

        def initialize → void
          @entries = new Array⟨Integer⟩()
        end

        def recent(count :: Integer where count ≥ 0) → fresh Array⟨Integer⟩ ≜ entries.last(count)
          @entries.last(count)
        end
      end

      # `all?` of a block that is known to give a string is true
      class Probe
        def known(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let count = item.count + 1
            let name = item.name
            let label = "#{count}#{}"
            item.kind == :big ? "#{label} #{name}" : name + "?"
          end
        end

        # A string that can be nil is one where the condition says so
        def noted(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let note = item.note
            note.nil? ? "none" : note
          end
        end

        def noted_first(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let note = item.note
            note != nil ? note : "none"
          end
        end

        # A string that can be nil, and `to_s` of a symbol and of an object, are not known
        def note(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| "#{item.note}" }
        end

        def kind(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| "#{item.kind}" }
        end

        def item(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| "#{item}" }
        end

        def based(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| item.count.to_s(2) }
        end

        # A method of `String` that the contracts do not call
        def upcased(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| "#{item.name.upcase}" }
        end

        # A block that does not give a string in each branch
        def mixed(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| item.kind == :big ? "big" : item.count }
        end

        def joined(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? { |item| item.name + item.count.to_s + (item.note || "") }
        end

        # The program does not have the sequence that a method with a formula is in the contracts
        def recent(journals :: Array⟨Journal⟩) → bool
          ensures result
          journals.all? { |journal| "#{journal.recent(2).size}" }
        end

        # `==` of two strings compares their characters, and `=` of the contracts the objects
        def compared(items :: Array⟨Item⟩, other :: view String) → fresh Array⟨frozen String⟩
          ensures ∀ i ∈ 0...items.size. items->elements[i].name ≠ other ⇒ result->elements[i]->text = "other"
          items.map { |item| item.name == other ? "same" : "other" }
        end

        def counted(items :: Array⟨Item⟩, count :: Integer) → fresh Array⟨frozen String⟩
          ensures ∀ i ∈ 0...items.size. items->elements[i].count ≠ count ⇒ result->elements[i]->text = "other"
          items.map { |item| item.count == count ? "same" : "other" }
        end

        # A block with another statement than `let`
        def assigned(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            var text = "a"
            text = "b"
            "#{text}"
          end
        end

        def stated(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let text = "a"
            item.name.size
            "#{text}"
          end
        end

        # A `let` whose expression is not read: it can be any call
        def named(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let upper = item.name.upcase
            "#{item.count}"
          end
        end

        def labelled(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let label = "<#{item.name.upcase}>"
            "#{item.count}"
          end
        end

        def renamed(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let upper = item.name.upcase
            let again = upper
            "#{item.count}"
          end
        end

        def counted_twice(items :: Array⟨Item⟩) → fresh Array⟨Integer⟩
          ensures ∀ i ∈ 0...items.size. result->elements[i] = items->elements[i].count
          items.map do |item|
            let upper = item.name.upcase
            item.count
          end
        end

        def listed(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let pair = [item.count, 1]
            "#{item.count}"
          end
        end

        def unpacked(items :: Array⟨Item⟩) → bool
          ensures result
          items.all? do |item|
            let (a, b) = [item.count, item.count]
            "#{a}#{b}"
          end
        end
      end
    PARFE
    assert_equal(
      [
        "50:4: the postcondition `result` of `note` does not hold",
        "55:4: the postcondition `result` of `kind` does not hold",
        "60:4: the postcondition `result` of `item` does not hold",
        "65:4: the postcondition `result` of `based` does not hold",
        "71:4: the postcondition `result` of `upcased` does not hold",
        "77:4: the postcondition `result` of `mixed` does not hold",
        "82:4: the postcondition `result` of `joined` does not hold",
        "88:4: the postcondition `result` of `recent` does not hold",
        "94:4: the postcondition `∀ i ∈ 0...items.size. items->elements[i].name ≠ other ⇒ result->elements[i]->text = \"other\"` of `compared` does not hold",
        "105:4: the postcondition `result` of `assigned` does not hold",
        "114:4: the postcondition `result` of `stated` does not hold",
        "124:4: the postcondition `result` of `named` does not hold",
        "132:4: the postcondition `result` of `labelled` does not hold",
        "140:4: the postcondition `result` of `renamed` does not hold",
        "149:4: the postcondition `∀ i ∈ 0...items.size. result->elements[i] = items->elements[i].count` of `counted_twice` does not hold",
        "157:4: the postcondition `result` of `listed` does not hold",
        "165:4: the postcondition `result` of `unpacked` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_invariants_before_methods_that_change_nothing_without_bodies
    errors = check(<<~'PARFE')
      interface Sized
        abstract def size → Integer
          ensures result ≥ 0
      end

      class Shape
        implements Sized

        var @x :: Integer

        invariant @x ≥ 0

        def initialize → void
          @x = 0
        end

        def size → Integer
          ensures result ≥ 0
          @x
        end

        # The method of a class that inherits the shape can call `size`, which reads `@x` with the invariant
        abstract def area → Integer
          ensures result ≥ 0

        def broken → Integer
          modifies @x
          ensures  result ≥ 0
          @x = -1
          let a = area
          @x = 0
          a
        end

        def whole → Integer
          modifies @x
          ensures  result ≥ 0
          @x = 0
          area
        end

        # So can the method of a class that implements the interface, which can be the shape
        def measured(sized :: Sized) → Integer
          modifies @x
          ensures  result ≥ 0
          @x = -1
          let size = sized.size
          @x = 0
          size
        end

        # A method of `extern` does not read the shape
        def counted(xs :: Array⟨Integer⟩) → Integer
          modifies @x
          @x = -1
          let size = xs.size
          @x = size
          size
        end
      end

      class Square < Shape
        override def area → Integer
          ensures result ≥ 0
          size
        end
      end
    PARFE
    assert_equal(
      [
        "30:12: the invariant `@x ≥ 0` does not hold before calling `area`",
        "47:21: the invariant `@x ≥ 0` does not hold before calling `size`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_methods_that_call_their_blocks
    errors = check(<<~'PARFE')
      class Log
        var @size :: Integer
        attr_reader :size

        def initialize → void
          @size = 0
        end

        def add → void
          modifies @size
          @size += 1
        end
      end

      class Ticker
        var @count :: Integer
        let @own :: own Log
        let @shared :: Log
        let @limit :: Integer

        invariant @count ≥ 0

        def initialize(shared :: Log, limit :: Integer) → void
          @count = 0
          @own = new Log
          @shared = shared
          @limit = limit
        end

        # The block is the code of the caller, which can call the methods of the ticker and of the log
        def yielded(&blk :: λ() → void) → void
          requires @count = 0 ∧ @own.size = 0 ∧ @shared.size = 0 ∧ @limit = 0
          yield
          assert @count = 0
          assert @own.size = 0
          assert @shared.size = 0
          assert @limit = 0
          assert @count ≥ 0
        end

        def given(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          requires @count = 0 ∧ @own.size = 0 ∧ @shared.size = 0 ∧ xs.size = 2
          xs.each(&blk)
          assert @count = 0
          assert @own.size = 0
          assert @shared.size = 0
          assert xs.size = 2
          assert @count ≥ 0
        end

        def passed(xs :: Array⟨Integer⟩, &blk :: λ() → void) → void
          blk keeps xs
          requires @count = 0 ∧ @own.size = 0 ∧ @shared.size = 0
          xs.each { |x| yield }
          assert @count = 0
          assert @own.size = 0
          assert @shared.size = 0
        end

        def looped(&blk :: λ() → void) → void
          requires @count = 0
          var i = 0
          while i < 3
            decreases 3 - i
            assert @count = 0
            yield
            i += 1
          end
        end

        def called_in_loop(&blk :: λ() → void) → void
          requires @shared.size = 0
          var i = 0
          while i < 3
            decreases 3 - i
            assert @shared.size = 0
            blk.call
            i += 1
          end
        end

        # What a method says of the state after its block is of what it does after the block
        def before(&blk :: λ() → void) → void
          modifies @count
          ensures  @count′ = 5
          @count = 5
          yield
        end

        def after(&blk :: λ() → void) → void
          modifies @count
          ensures  @count′ = 5
          yield
          @count = 5
        end

        def since(&blk :: λ() → void) → void
          modifies @count
          ensures  @count′ = @count + 1
          yield
          @count = @count + 1
        end

        # The invariants hold where the block is called
        def broken(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          modifies @count
          @count = -1
          xs.each(&blk)
          @count = 0
        end
      end
    PARFE
    assert_equal(
      [
        "34:4: cannot prove `@count = 0`",
        "35:4: cannot prove `@own.size = 0`",
        "36:4: cannot prove `@shared.size = 0`",
        "45:4: cannot prove `@count = 0`",
        "46:4: cannot prove `@own.size = 0`",
        "47:4: cannot prove `@shared.size = 0`",
        "56:4: cannot prove `@count = 0`",
        "57:4: cannot prove `@own.size = 0`",
        "58:4: cannot prove `@shared.size = 0`",
        "66:6: cannot prove `@count = 0`",
        "77:6: cannot prove `@shared.size = 0`",
        "88:4: the postcondition `@count′ = 5` of `before` does not hold",
        "102:4: the postcondition `@count′ = @count + 1` of `since` does not hold",
        "110:13: the invariant `@count ≥ 0` does not hold where `blk` is called"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_rounds_that_call_the_block_of_the_method
    errors = check(<<~'PARFE')
      class Counter
        var @count :: Integer

        invariant @count ≥ 0

        def initialize → void
          @count = 0
        end

        # The invariant holds in each round, as the block of the method changes the count only by the methods
        def each(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          xs.each do |x|
            assert @count ≥ 0
            yield x
          end
          assert @count ≥ 0
        end

        def restored(xs :: Array⟨Integer⟩, &blk :: λ() → void) → void
          blk keeps xs
          modifies @count
          xs.each do |x|
            @count = -1
            @count = 1
            yield
          end
        end

        def rounds(xs :: Array⟨Integer⟩, &blk :: λ() → void) → void
          blk keeps xs
          modifies @count
          xs.each do |x|
            yield
            @count = -1
          end
          @count = 0
        end

        def skipped(xs :: Array⟨Integer⟩, &blk :: λ() → void) → void
          blk keeps xs
          modifies @count
          xs.each do |x|
            yield
            @count = -1
            next if x > 0
            @count = 0
          end
        end

        def left(&blk :: λ() → void) → void
          modifies @count
          var i = 0
          while i < 3
            decreases 3 - i
            blk.call
            @count = -1
            break if i == 1
            @count = 0
            i += 1
          end
          @count = 0
        end

        def unready(&blk :: λ() → void) → void
          modifies @count
          @count = -1
          var i = 0
          while i < 3
            decreases 3 - i
            @count = 0
            yield
            i += 1
          end
        end

        # A loop that does not call the block assigns the fields in any order
        def free(xs :: Array⟨Integer⟩) → void
          modifies @count
          xs.each do |x|
            @count = -1
          end
          @count = 0
        end
      end
    PARFE
    assert_equal(
      [
        "33:12: the invariant `@count ≥ 0` does not hold at the end of the block",
        "46:6: the invariant `@count ≥ 0` does not hold at `next`",
        "58:6: the invariant `@count ≥ 0` does not hold at `break`",
        "69:10: the invariant `@count ≥ 0` does not hold before the loop, which calls the block of the method"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_super_with_the_block_of_the_method
    errors = check(<<~'PARFE')
      class Box
        var @value :: Integer
        attr_reader :value

        def initialize → void
          ensures value′ = 0
          @value = 0
        end
      end

      class Base
        var @n :: Integer
        var @job :: (λ() → void)?

        def initialize → void
          @n = 0
          @job = nil
        end

        overridable def walk(&blk :: (λ() → void)?) → void
          if blk
            blk.call
          end
        end

        overridable def run(&blk :: λ() → void) → void
          yield
        end

        overridable def plain → void
        end

        overridable def peek(&blk :: (λ() → void)?) → void
        end

        overridable def keep(escaping &blk :: (λ() → void)?) → void
        end

        def store(escaping &blk :: λ() → void) → void
          modifies @job
          @job = blk
        end
      end

      class Sub < Base
        var @m :: Integer

        invariant @m ≥ 0

        def initialize → void
          @m = 0
          super()
        end

        # `super` gives the block of the method to the method of the superclass
        override def walk(&blk :: (λ() → void)?) → void
          let box = new Box()
          super()
          assert box.value = 0
        end

        override def run(&blk :: λ() → void) → void
          let box = new Box()
          var i = 0
          while i < 2
            decreases 2 - i
            assert box.value = 0
            super()
            i += 1
          end
        end

        # A method without a block parameter is given none
        override def plain(&blk :: (λ() → void)?) → void
          let box = new Box()
          super()
          assert box.value = 0
        end

        # A block that does not escape is not called after the method
        def later(&blk :: λ() → void) → void
          modifies @job
          store { yield }
        end

        override def peek(&blk :: (λ() → void)?) → void
          let job = -> { super() }
        end

        # An escaping block is called after the method, with `yield` in an escaping block too
        override def keep(escaping &blk :: (λ() → void)?) → void
          let job = -> { super() }
        end

        def kept(escaping &blk :: λ() → void) → void
          modifies @job, @m
          store { yield }
          @m = -1
          store { yield }
          @m = 0
        end
      end
    PARFE
    assert_equal(
      [
        "59:4: cannot prove `box.value = 0`",
        "67:6: cannot prove `box.value = 0`",
        "83:12: `yield` calls the block of the method, which does not escape, and cannot be used in an escaping block or a lambda",
        "87:19: `super` gives the block of the method, which does not escape, and cannot be used in an escaping block or a lambda",
        "99:4: the invariant `@m ≥ 0` does not hold before calling `store`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_invariants_before_new
    errors = check(<<~'PARFE')
      data Entry(amount :: Integer)
      end

      class Probe
        let @seen :: Integer
        attr_reader :seen

        def initialize(counter :: Counter) → void
          ensures seen′ ≥ 0
          @seen = counter.value
        end
      end

      class Counter
        var @count :: Integer
        var @last :: Entry?
        invariant @count ≥ 0

        def initialize → void
          @count = 0
          @last = nil
        end

        def value → Integer
          ensures result ≥ 0
          @count
        end

        # `initialize` of a class of the program can call a method of `self`, which reads the fields with the invariants
        def broken → Integer
          modifies @count
          ensures result ≥ 0
          @count = -1
          let probe = new Probe(self)
          @count = 0
          probe.seen
        end

        def kept → Integer
          modifies @count
          ensures result ≥ 0
          @count = 1
          let probe = new Probe(self)
          probe.seen
        end

        # A value of a `data` and an object of a class of `extern` are created by no code of the program
        def created → void
          modifies @count, @last
          @count = -1
          @last = new Entry(amount: 1)
          let error = new StandardError("no")
          @count = 0
        end

        # The invariants hold all through a method that changes nothing
        def looked → Integer
          ensures result ≥ 0
          new Probe(self).seen
        end
      end

      class Early
        var @count :: Integer
        let @probe :: Probe
        invariant @count ≥ 0

        # No other object has `self` in an `initialize` that does not give it
        def initialize(counter :: Counter) → void
          @count = -1
          @probe = new Probe(counter)
          @count = 0
        end
      end

      class Late
        var @count :: Integer
        let @probe :: Probe
        let @counter :: Counter
        invariant @count ≥ 0

        def initialize(counter :: Counter, late :: Late?) → void
          @count = -1
          @counter = counter
          @probe = new Probe(counter)
          @count = 0
          use(self)
        end

        def use(late :: Late) → void
        end
      end
    PARFE
    assert_equal(
      [
        "34:20: the invariant `@count ≥ 0` does not hold before `new` of `Probe`",
        "85:17: the invariant `@count ≥ 0` does not hold before `new` of `Probe`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_of_methods_that_change_fields
    errors = check(<<~'PARFE')
      class Wallet
        var @total :: Integer
        attr_reader :total

        def initialize → void
          ensures total′ = 5
          @total = 5
        end
      end

      class Counter
        var @count :: Integer
        var @spare :: Integer
        attr_reader :count

        def initialize → void
          ensures count′ = 0
          @count = 0
          @spare = 0
        end

        def bump(&blk :: λ() → void) → void
          modifies @count
          @count = @count + 1
          yield
        end

        def peek(&blk :: λ() → void) → void
          yield
        end

        def fill(log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          modifies log
          log << 1
          yield
        end

        # The block of a call on `self` runs where the method has assigned its fields
        def own → void
          modifies @count
          @count = 0
          bump { assert @count = 0 }
        end

        # What the method does not change is known in the block
        def other → void
          modifies @count, @spare
          @spare = 4
          bump { assert @spare = 4 }
        end
      end

      class Gauge
        def initialize → void
        end

        def peek(&blk :: λ() → void) → void
          yield
        end

        def fill(log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          yield
        end
      end

      class Base
        var @n :: Integer
        attr_reader :n

        def initialize → void
          @n = 0
        end

        overridable def run(&blk :: λ() → void) → void
          modifies @n
          @n = @n + 1
          yield
        end
      end

      class Sub < Base
        override def run(&blk :: λ() → void) → void
          modifies @n
          let before = n
          super() { assert n = before }
        end
      end

      class Holder
        let @log :: Array⟨Integer⟩

        def initialize(log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          modifies log
          @log = log
          log << 1
          yield
        end
      end

      class Owner
        let @parts :: own Array⟨Integer⟩

        def initialize → void
          @parts = new Array⟨Integer⟩()
        end
      end

      class User
        # A method of `extern` on `self` changes what `self` owns, which is no array here
        def looped(xs :: Array⟨Integer⟩) → void
          requires xs.size = 0
          diverges
          loop {
            assert xs.size = 0
            break
          }
        end

        # The block runs where the method has changed what it changes
        def changed(counter :: Counter) → void
          modifies counter
          requires counter.count = 0
          counter.bump { assert counter.count = 0 }
        end

        def filled(counter :: Counter, log :: Array⟨Integer⟩) → void
          modifies log
          requires log.size = 0
          counter.fill(log) { assert log.size = 0 }
        end

        # A method without `modifies` changes nothing, and neither does a method that changes another object
        def read(counter :: Counter, wallet :: Wallet) → void
          modifies counter
          requires counter.count = 0
          requires wallet.total = 5
          counter.peek { assert counter.count = 0 }
          counter.bump { assert wallet.total = 5 }
        end

        # A receiver of a union runs one of the methods
        def either(flag :: bool, log :: Array⟨Integer⟩) → void
          modifies log
          requires log.size = 0
          let meter = flag ? new Gauge() : new Counter()
          meter.peek { assert log.size = 0 }
          meter.fill(log) { assert log.size = 0 }
        end

        # `initialize` runs the block of `new`
        def created(log :: Array⟨Integer⟩) → void
          modifies log
          requires log.size = 0
          new Holder(log) { assert log.size = 0 }
        end
      end
    PARFE
    assert_equal(
      [
        "42:11: cannot prove `@count = 0`",
        "85:14: cannot prove `n = before`",
        "123:19: cannot prove `counter.count = 0`",
        "129:24: cannot prove `log.size = 0`",
        "147:22: cannot prove `log.size = 0`",
        "154:22: cannot prove `log.size = 0`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_states_where_methods_with_blocks_begin
    errors = check(<<~'PARFE')
      class Overdraft < StandardError
      end

      class Reader
        def read(log :: Array⟨Integer⟩, &blk :: λ() → void) → Integer
          ensures result = log.size
          let n = log.size
          yield
          n
        end

        def peek(log :: Array⟨Integer⟩, &blk :: λ() → void) → Integer
          ensures result = log.size
          let n = log.size
          yield
          n
        end

        def early(amount :: Integer, &blk :: λ() → void) → void
          raises Overdraft when amount > 5
          raise new Overdraft("no") if amount > 5
          yield
        end
      end

      class Counter
        var @count :: Integer
        attr_reader :count

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        def reset → void
          modifies @count
          ensures count′ = 0
          @count = 0
        end

        def strict(&blk :: λ() → void) → void
          requires count = 0
          yield
        end

        def empty(log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          requires log.size = 0
          yield
        end

        def step(&blk :: λ() → void) → Integer
          modifies @count
          ensures result = count
          ensures count′ = 7
          let before = @count
          yield
          @count = 7
          before
        end

        # The precondition is of the state where the method begins, before its block
        def begins → void
          modifies @count
          @count = 0
          strict { @count = 3 }
          strict { @count = 0 }
        end
      end

      class Gauge
        def empty(log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          requires log.size = 0
          yield
        end
      end

      class Snapshot
        let @size :: Integer
        attr_reader :size

        def initialize(log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          requires log.size = 0
          ensures size′ = log.size
          @size = log.size
          yield
        end
      end

      class User
        # What a postcondition reads without `′` is of the state where the method begins
        def reads(reader :: Reader, log :: Array⟨Integer⟩) → void
          modifies log
          let size = log.size
          let n = reader.read(log) { log << 1 }
          assert n = size
          assert n = log.size
        end

        def peeks(reader :: Reader, log :: Array⟨Integer⟩) → void
          modifies log
          let size = log.size
          let n = reader.peek(log) { log << 1 }
          assert n = size
          assert n = log.size
        end

        def steps(counter :: Counter) → void
          modifies counter
          requires counter.count = 2
          let n = counter.step { counter.reset }
          assert n = 2
          assert counter.count = 7
          assert n = 0
        end

        # The preconditions of the methods of a union are of the state where they begin too
        def either(flag :: bool, log :: Array⟨Integer⟩) → void
          modifies log
          requires log.size = 0
          let meter = flag ? new Gauge() : new Counter()
          meter.empty(log) { log << 1 }
          meter.empty(log) { log << 1 }
        end

        # `initialize` begins before the block of `new`
        def snapshots(log :: Array⟨Integer⟩) → void
          modifies log
          requires log.size = 0
          let shot = new Snapshot(log) { log << 1 }
          assert shot.size = 0
          assert shot.size = log.size
        end

        # A block that the method is given is called where the method that takes it calls it
        def relays(reader :: Reader, log :: Array⟨Integer⟩, &blk :: λ() → void) → Integer
          ensures result = log.size
          reader.read(log, &blk)
        end

        # A method that raises by `raises … when` raises before it calls its block
        def rescues(reader :: Reader, counter :: Counter, amount :: Integer) → void
          modifies counter
          counter.reset
          begin
            reader.early(amount) { counter.reset }
            assert amount ≤ 5
          rescue Overdraft
            assert counter.count = 0
            assert amount > 5
            assert amount > 6
          end
        end
      end
    PARFE
    assert_equal(
      [
        "66:4: the precondition `count = 0` of `strict` does not hold",
        "96:4: cannot prove `n = log.size`",
        "104:4: cannot prove `n = log.size`",
        "113:4: cannot prove `n = 0`",
        "122:10: the precondition `log.size = 0` of `empty` does not hold",
        "131:4: cannot prove `shot.size = log.size`",
        "150:6: cannot prove `amount > 6`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_invariants_in_blocks_of_calls
    errors = check(<<~'PARFE')
      class Helper
        def run(&blk :: λ() → void) → void
          yield
        end

        def look(&blk :: λ() → void) → void
          yield
        end
      end

      extern class Clock
        def initialize(&blk :: λ() → void) → void
      end

      class Other
        def run(&blk :: λ() → void) → void
          yield
        end
      end

      class Watcher
        def initialize(&blk :: λ() → void) → void
          yield
        end
      end

      class Counter
        var @count :: Integer
        attr_reader :count
        invariant @count ≥ 0

        def initialize → void
          @count = 0
        end

        def bump(&blk :: λ() → void) → void
          modifies @count
          @count = @count + 1
          yield
        end

        def positive? → bool
          @count > 0
        end

        # The invariants hold where the method begins, and where each round of its block ends: a round can break them
        def restores(helper :: Helper) → void
          modifies @count
          helper.run {
            @count = -1
            @count = 2
          }
          assert @count ≥ 0
        end

        def breaks(helper :: Helper) → void
          modifies @count
          helper.run { @count = -1 }
        end

        def skips(helper :: Helper, flag :: bool) → void
          modifies @count
          helper.run {
            @count = -1
            next if flag
            @count = 2
          }
        end

        def leaves(helper :: Helper, flag :: bool) → void
          modifies @count
          helper.run {
            @count = -1
            break if flag
            @count = 2
          }
          @count = 0
        end

        def before(helper :: Helper) → void
          modifies @count
          @count = -1
          helper.run { @count = 0 }
        end

        def either(flag :: bool) → void
          modifies @count
          let helper = flag ? new Other() : new Helper()
          @count = -1
          helper.run { @count = 0 }
        end

        # `new` runs `initialize`, which calls the block
        def watched → void
          modifies @count
          new Watcher() { @count = -1 }
          @count = 0
        end

        # `initialize` of a class of `extern` reads no field of the program
        def clocked → void
          modifies @count
          new Clock() { @count = -1 }
          @count = 0
        end

        # They hold where the block begins, of the fields that the method has assigned
        def own → void
          modifies @count
          bump { assert @count ≥ 0 }
          bump { assert @count ≥ 1 }
        end

        # A method of `extern`, which reads no field of the program, does not need them
        def counts(xs :: Array⟨Integer⟩) → void
          modifies @count
          @count = 0
          xs.each { |x| @count = @count - 1 }
          @count = 0
        end

        # A method of the program that changes nothing can run a method of `self`
        def looks(helper :: Helper) → void
          modifies @count
          helper.look { @count = -1 }
          @count = 0
        end
      end
    PARFE
    assert_equal(
      [
        "58:15: the invariant `@count ≥ 0` does not hold at the end of the block",
        "65:6: the invariant `@count ≥ 0` does not hold at `next`",
        "74:6: the invariant `@count ≥ 0` does not hold at `break`",
        "83:11: the invariant `@count ≥ 0` does not hold before calling `run`",
        "90:11: the invariant `@count ≥ 0` does not hold before calling `run`",
        "96:18: the invariant `@count ≥ 0` does not hold at the end of the block",
        "111:11: cannot prove `@count ≥ 1`",
        "125:16: the invariant `@count ≥ 0` does not hold at the end of the block"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_that_change_objects_in_methods_of_extern
    errors = check(<<~'PARFE')
      extern class Timer
        def initialize → void
        def later(escaping &blk :: λ() → void) → Integer
          ensures result = 1
      end

      extern class Source
        def initialize → void
        overridable def scan(&blk :: λ(Integer) → void) → Integer
          ensures result = 1
      end

      class Logged < Source
        def initialize → void
          super()
        end

        # `super` gives the block of the method, which changes anything
        override def scan(&blk :: λ(Integer) → void) → Integer
          ensures result = 1
          super()
        end
      end

      class Counter
        var @count :: Integer
        attr_reader :count

        def initialize → void
          @count = 0
        end

        def bump(&blk :: λ() → void) → void
          modifies @count
          ensures count′ = 1
          yield
          @count = 1
        end

        def touch → Integer
          modifies @count
          @count = 1
          1
        end

        # A block that assigns a field changes an object
        def counted(xs :: Array⟨Integer⟩) → void
          modifies @count
          let ys = xs.map { |x|
            @count = @count + 1
            x
          }
          assert ys.size = xs.size
        end
      end

      class Lists
        # The contract of a method of `extern` is of a block that changes nothing: what the method reads while it runs
        # is not known with another block, and neither is what it returns
        def cleared(xs :: Array⟨Integer⟩) → void
          modifies xs
          let size = xs.size
          let ys = xs.select { |x|
            xs.clear
            true
          }
          assert ys.size ≤ size
        end

        def grown(xs :: Array⟨Integer⟩) → void
          modifies xs
          let size = xs.size
          let ys = xs.map { |x|
            xs << 9 if xs.size < 4
            x
          }
          assert ys.size = size
        end

        def logged(xs :: Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
          requires xs ≠ log
          modifies log
          let ys = xs.map { |x|
            log << x
            x
          }
          assert ys.size = xs.size
        end

        def given(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          let size = xs.size
          let ys = xs.map { |x|
            yield x
            x
          }
          assert ys.size = size
        end

        def least(xs :: Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
          requires xs ≠ log
          modifies log
          requires xs.size = 0
          let m = xs.min_by { |x|
            log << x
            x
          }
          assert m = nil
        end

        # An escaping block changes only the objects that it creates
        def timed(timer :: Timer) → void
          let n = timer.later {
            let ys = [1].dup
            ys << 2
          }
          assert n = 1
        end

        # A block that reads, and assigns the variables, changes no object
        def read(xs :: Array⟨Integer⟩, log :: Array⟨Integer⟩) → void
          var count = 0
          let ys = xs.map { |x|
            count += log.size
            x + count
          }
          assert ys.size = xs.size
        end

        # The contract of a method of the program is proved of any block
        def bumped(counter :: Counter, log :: Array⟨Integer⟩) → void
          modifies counter, log
          counter.bump { log << 1 }
          assert counter.count = 1
        end
      end

      # `&:name` is the block that calls the method
      let counters = [new Counter(), new Counter()]
      let ns = counters.map(&:touch)
      assert ns.size = counters.size
      let ms = counters.map(&:count)
      assert ms.size = counters.size
    PARFE
    assert_equal(
      [
        "21:4: the postcondition `result = 1` of `scan` does not hold",
        "53:4: cannot prove `ys.size = xs.size`",
        "63:23: the block of `select` can change `xs` at the end of the block, and `select` says that its block keeps it",
        "67:4: cannot prove `ys.size ≤ size`",
        "73:20: the block of `map` can change `xs` at the end of the block, and `map` says that its block keeps it",
        "77:4: cannot prove `ys.size = size`",
        "87:4: cannot prove `ys.size = xs.size`",
        "97:4: cannot prove `ys.size = size`",
        "108:4: cannot prove `m = nil`",
        "141:0: cannot prove `ns.size = counters.size`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_fields_first_read_after_the_block_of_the_method
    errors = check(<<~'PARFE')
      class User
        # The block of the method changes the fields that are first read after it too
        def relays(reader :: Reader, log :: Array⟨Integer⟩, &blk :: λ() → void) → void
          let n = reader.read(log) { yield }
          assert n = log.size
        end

        def counts(reader :: Reader, counter :: Counter, &blk :: λ() → void) → void
          let n = reader.count(counter) { yield }
          assert n = counter.count
        end
      end

      class Reader
        def read(log :: Array⟨Integer⟩, &blk :: λ() → void) → Integer
          ensures result = log.size
          let n = log.size
          yield
          n
        end

        def count(counter :: Counter, &blk :: λ() → void) → Integer
          ensures result = counter.count
          let n = counter.count
          yield
          n
        end
      end

      class Counter
        var @count :: Integer
        attr_reader :count

        def initialize → void
          @count = 0
        end
      end
    PARFE
    assert_equal(
      [
        "5:4: cannot prove `n = log.size`",
        "10:4: cannot prove `n = counter.count`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_states_of_objects_that_methods_create
    errors = check(<<~'PARFE')
      class Maker
        # An array that the method creates is not there where the method begins: what a postcondition reads of it without
        # ′ is its state where the method returns
        def pair → fresh Array⟨Integer⟩
          ensures result.size = 2
          ensures result->elements = [5, 1]
          ensures result.size′ = 2
          let ys = [5].dup
          ys << 1
          ys
        end

        def pair_wrong → fresh Array⟨Integer⟩
          ensures result.size = 1
          let ys = [5].dup
          ys << 1
          ys
        end

        def shared → Array⟨Integer⟩
          ensures result->elements = [5, 1]
          let ys = [5].dup
          ys << 1
          ys
        end

        def shared_wrong → Array⟨Integer⟩
          ensures result->elements = [5]
          let ys = [5].dup
          ys << 1
          ys
        end

        # The result of a method that returns `fresh T` is new too
        def longer → fresh Array⟨Integer⟩
          ensures result->elements = [5, 1, 9]
          let ys = pair
          ys << 9
          ys
        end

        def longer_wrong → fresh Array⟨Integer⟩
          ensures result->elements = [5, 1]
          let ys = pair
          ys << 9
          ys
        end

        def counter → fresh Counter
          ensures result->count = 1
          let made = new Counter()
          made.bump
          made
        end

        def counter_wrong → fresh Counter
          ensures result->count = 0
          let made = new Counter()
          made.bump
          made
        end

        # It is read where the method returns, at each `return`
        def early(short :: bool) → fresh Array⟨Integer⟩
          ensures short ⇒ result.size = 1
          ensures ¬short ⇒ result.size = 2
          let ys = [5].dup
          if short
            return ys
          end
          ys << 1
          ys
        end

        def early_wrong(short :: bool) → fresh Array⟨Integer⟩
          ensures result.size = 1
          let ys = [5].dup
          if short
            return ys
          end
          ys << 1
          ys
        end

        # A parameter was there: without ′ its state is the one where the method begins
        def push(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          modifies xs
          ensures result = xs
          ensures result.size′ = result.size + 1
          xs << 1
          xs
        end

        def push_wrong(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          modifies xs
          ensures result.size = xs.size + 1
          xs << 1
          xs
        end

        # The formula of a method that returns an array is of the array where the method returns
        def both → fresh Array⟨Integer⟩ ≜ [1, 2]
          let ys = [1].dup
          ys << 2
          ys
        end

        def both_wrong → fresh Array⟨Integer⟩ ≜ [1]
          let ys = [1].dup
          ys << 2
          ys
        end

        def chosen(first :: bool) → fresh Array⟨Integer⟩ ≜ [1, 2]
          let ys = [1].dup
          ys << 2
          let zs = [1, 2, 3].dup
          zs.pop
          first ? ys : zs
        end

        # A string with interpolation is new, and a literal is a new string or one that does not change
        def named(count :: Integer) → frozen String
          ensures result->text = "n" + count.to_s + "!"
          let text = "n#{count}"
          text << "!"
          text
        end

        def named_wrong(count :: Integer) → frozen String
          ensures result->text = "n" + count.to_s
          let text = "n#{count}"
          text << "!"
          text
        end

        def done(buffer :: String) → frozen String
          modifies buffer
          ensures result->text = "done"
          buffer << "x"
          "done"
        end

        def done_wrong(buffer :: String) → frozen String
          modifies buffer
          ensures result->text = "x"
          buffer << "x"
          "done"
        end

        # The string of a literal is not an object that was there before it and that changes
        def kept(buffer :: String) → frozen String
          modifies buffer
          ensures result->text = "done"
          let text = "done"
          buffer << "x"
          assert text->text = "done"
          text
        end

        def kept_wrong(buffer :: String) → frozen String
          modifies buffer
          ensures result->text = "donex"
          let text = "done"
          buffer << "x"
          assert buffer->text = "done"
          text
        end

        # It is the object that another name of it changes
        def renamed → void
          let text = "done".dup
          let same = text
          same << "x"
          assert text->text = "done"
        end
      end

      class Counter
        model count :: Integer
        var @count :: Integer
        model count = @count

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        def bump → void
          modifies @count
          ensures count′ = count + 1
          @count = @count + 1
        end
      end
    PARFE
    assert_equal(
      [
        "17:4: the postcondition `result.size = 1` of `pair_wrong` does not hold",
        "31:4: the postcondition `result->elements = [5]` of `shared_wrong` does not hold",
        "46:4: the postcondition `result->elements = [5, 1]` of `longer_wrong` does not hold",
        "60:4: the postcondition `result->count = 0` of `counter_wrong` does not hold",
        "82:4: the postcondition `result.size = 1` of `early_wrong` does not hold",
        "98:4: the postcondition `result.size = xs.size + 1` of `push_wrong` does not hold",
        "111:4: `both_wrong` does not return `[1]`",
        "134:4: the postcondition `result->text = \"n\" + count.to_s` of `named_wrong` does not hold",
        "148:4: the postcondition `result->text = \"x\"` of `done_wrong` does not hold",
        "166:4: cannot prove `buffer->text = \"done\"`",
        "167:4: the postcondition `result->text = \"donex\"` of `kept_wrong` does not hold",
        "175:4: cannot prove `text->text = \"done\"`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_states_of_objects_that_are_not_known_to_be_new
    errors = check(<<~'PARFE')
      class Shop
        # The object in a field of a new object can be one that was there, which the new object is given: what a
        # postcondition reads of it without ′ is not known where the method has changed such an object, and ′ reads it
        # where the method returns
        def filled → fresh Cart
          ensures result->items′ = [1]
          let cart = new Cart()
          cart.add(1)
          cart
        end

        def filled_unknown → fresh Cart
          ensures result->items = [1]
          let cart = new Cart()
          cart.add(1)
          cart
        end

        def filled_wrong → fresh Cart
          ensures result->items.size = 0
          let cart = new Cart()
          cart.add(1)
          cart
        end

        # It is known where no method has changed an array since the method began
        def empty → fresh Cart
          ensures result->items = []
          new Cart()
        end

        # An object that is one that was there or a new one is known in each case
        def either(given :: bool, xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          modifies xs
          ensures given ⇒ result.size = xs.size
          ensures ¬given ⇒ result.size = 2
          ensures result.size′ ≥ 1
          xs << 1
          let ys = [2].dup
          ys << 3
          given ? xs : ys
        end

        def either_wrong(given :: bool, xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          modifies xs
          ensures result.size ≥ 1
          xs << 1
          let ys = [2].dup
          ys << 3
          given ? xs : ys
        end

        # An element that is the object that the method created is known by what it is equal to
        def counters → frozen Array⟨Counter⟩
          ensures result.size = 1
          ensures ∀ counter ∈ result->elements. counter->count = 1
          let made = new Counter()
          made.bump
          [made]
        end

        def counters_wrong → frozen Array⟨Counter⟩
          ensures ∀ counter ∈ result->elements. counter->count = 0
          let made = new Counter()
          made.bump
          [made]
        end

        # What a method returns that is not `fresh T` is not known to be new
        def kept(counter :: Counter) → Counter
          modifies counter
          ensures result->count′ = 0
          counter.bump
          made_counter
        end

        def kept_unknown(counter :: Counter) → Counter
          modifies counter
          ensures result->count = 0
          counter.bump
          made_counter
        end

        def made_counter → Counter
          ensures result->count = 0
          new Counter()
        end
      end

      class Bag
        let @counters :: own Array⟨own Counter⟩

        def initialize → void
          @counters = new Array⟨own Counter⟩()
        end

        # An element of what an array was where the method begins was there
        def bump_first → view Counter
          modifies @counters
          requires @counters.size > 0
          ensures result->count′ = result->count + 1
          let first = @counters.fetch(0)
          first.bump
          first
        end

        def bump_first_wrong → view Counter
          modifies @counters
          requires @counters.size > 0
          ensures result->count′ = result->count
          let first = @counters.fetch(0)
          first.bump
          first
        end

        # The element that the method adds is the object that it created
        def bump_last → view Counter
          modifies @counters
          ensures result->count = 1
          ensures result->count′ = 1
          @counters << new Counter()
          let last = @counters.fetch(@counters.size - 1)
          last.bump
          last
        end

        def bump_last_wrong → view Counter
          modifies @counters
          ensures result->count = 0
          @counters << new Counter()
          let last = @counters.fetch(@counters.size - 1)
          last.bump
          last
        end
      end

      class Cart
        model items :: seq⟨Integer⟩
        let @items :: own Array⟨Integer⟩
        model items = @items

        def initialize → void
          ensures items′ = []
          @items = new Array⟨Integer⟩()
        end

        def add(item :: Integer) → void
          modifies items
          ensures items′ = items + [item]
          @items << item
        end
      end

      class Seeded
        model items :: seq⟨Integer⟩
        let @items :: own Array⟨Integer⟩
        model items = @items
        model buffered :: seq⟨Integer⟩
        var @buffer :: own Array⟨Integer⟩
        model buffered = @buffer

        # The array of the instance variable is the one that `initialize` creates
        def initialize → void
          ensures items = [1]
          ensures items′ = [1]
          ensures buffered′ = []
          @items = new Array⟨Integer⟩()
          @items << 1
          @buffer = new Array⟨Integer⟩()
        end

        # The array that the instance variable had is read without ′, and the one that it has with it
        def renew → void
          requires buffered = [7]
          modifies buffered
          ensures buffered = [7]
          ensures buffered′ = [1]
          @buffer = new Array⟨Integer⟩()
          @buffer << 1
        end

        def renew_wrong → void
          modifies buffered
          ensures buffered = [1]
          @buffer = new Array⟨Integer⟩()
          @buffer << 1
        end

        # What the instance variable has where the method returns is the array that the method created
        def renewed → view Array⟨Integer⟩
          modifies buffered
          ensures result.size = 1
          @buffer = new Array⟨Integer⟩()
          @buffer << 1
          @buffer
        end

        def renewed_wrong → view Array⟨Integer⟩
          modifies buffered
          ensures result.size = 0
          @buffer = new Array⟨Integer⟩()
          @buffer << 1
          @buffer
        end
      end

      class Rows
        let @rows :: own Array⟨own Array⟨Integer⟩⟩

        # A constraint reads a new object without ′ as a postcondition does: a new row is as long as it is
        constraint ∀ row ∈ @rows->elements′. row.size ≤ row.size′

        def initialize → void
          @rows = new Array⟨own Array⟨Integer⟩⟩()
        end

        def reset → void
          modifies @rows
          @rows.clear
          let row = [1, 2].dup
          row.pop
          @rows << row
        end
      end

      class Holder
        let @held :: Counter

        def initialize(held :: Counter) → void
          @held = held
        end

        def held → Counter
          ensures result = @held
          @held
        end

        # The result of a call is known to be an object that was there by what it is equal to
        def bump → Counter
          modifies @held
          ensures result->count′ = result->count + 1
          let same = held
          @held.bump
          same
        end

        def bump_wrong → Counter
          modifies @held
          ensures result->count′ = result->count
          let same = held
          @held.bump
          same
        end
      end

      class SeededWrong
        model items :: seq⟨Integer⟩
        let @items :: own Array⟨Integer⟩
        model items = @items

        def initialize → void
          ensures items = []
          @items = new Array⟨Integer⟩()
          @items << 1
        end
      end

      class Counter
        model count :: Integer
        var @count :: Integer
        model count = @count

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        def bump → void
          modifies @count
          ensures count′ = count + 1
          @count = @count + 1
        end
      end
    PARFE
    assert_equal(
      [
        "16:4: the postcondition `result->items = [1]` of `filled_unknown` does not hold: `result->items` without `′` is not known, as its object is not known to be there where `filled_unknown` begins, or to be created by it",
        "23:4: the postcondition `result->items.size = 0` of `filled_wrong` does not hold: `result->items` without `′` is not known, as its object is not known to be there where `filled_wrong` begins, or to be created by it",
        "50:4: the postcondition `result.size ≥ 1` of `either_wrong` does not hold",
        "66:4: the postcondition `∀ counter ∈ result->elements. counter->count = 0` of `counters_wrong` does not hold",
        "81:4: the postcondition `result->count = 0` of `kept_unknown` does not hold: `result->count` without `′` is not known, as its object is not known to be there where `kept_unknown` begins, or to be created by it",
        "113:4: the postcondition `result->count′ = result->count` of `bump_first_wrong` does not hold",
        "133:4: the postcondition `result->count = 0` of `bump_last_wrong` does not hold",
        "186:4: the postcondition `buffered = [1]` of `renew_wrong` does not hold",
        "203:4: the postcondition `result.size = 0` of `renewed_wrong` does not hold",
        "252:4: the postcondition `result->count′ = result->count` of `bump_wrong` does not hold",
        "264:4: the postcondition `items = []` of `initialize` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_callers_of_methods_that_return_new_objects
    errors = check(<<~'PARFE')
      class User
        # A caller reads what the postconditions say without ′ of a result of `fresh T` as its state after the call, also
        # where the call changes what its receiver owns
        def use(shop :: Shop, xs :: Array⟨Integer⟩) → void
          modifies shop, xs
          let made = shop.make
          assert made.size = 2
          let grown = shop.grow(xs)
          assert grown->elements = [1, 2, 3]
          grown << 4
          assert grown.size = 4
          assert xs.size ≥ 1
          let counter = shop.counter
          assert counter->count = 1
          counter.bump
          assert counter->count = 2
        end

        def use_wrong(shop :: Shop, xs :: Array⟨Integer⟩) → void
          modifies shop, xs
          let made = shop.make
          assert made.size = 3
          let grown = shop.grow(xs)
          assert grown->elements = [1, 2]
          let counter = shop.counter
          assert counter->count = 0
        end

        # The result of a method that is not `fresh T` can be an object that the call changed
        def use_shared(shop :: Shop, xs :: Array⟨Integer⟩) → void
          requires xs.size = 0
          modifies shop, xs
          let same = shop.push(xs)
          assert same.size = 1
          assert same.size = 0
        end
      end

      class Shop
        let @log :: own Array⟨Integer⟩
        let @total :: own Counter

        def initialize → void
          @log = new Array⟨Integer⟩()
          @total = new Counter()
        end

        def make → fresh Array⟨Integer⟩
          modifies @log
          ensures result.size = 2
          @log << 1
          [1, 2].dup
        end

        def grow(xs :: Array⟨Integer⟩) → fresh Array⟨Integer⟩
          modifies xs
          ensures result->elements = [1, 2, 3]
          ensures xs.size′ = xs.size + 1
          xs << 1
          let made = [1, 2].dup
          made << 3
          made
        end

        def counter → fresh Counter
          modifies @total
          ensures result->count = 1
          @total.bump
          let made = new Counter()
          made.bump
          made
        end

        def push(xs :: Array⟨Integer⟩) → Array⟨Integer⟩
          modifies xs
          ensures result = xs
          ensures result.size′ = result.size + 1
          xs << 1
          xs
        end
      end

      class Counter
        model count :: Integer
        var @count :: Integer
        model count = @count

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        def bump → void
          modifies @count
          ensures count′ = count + 1
          @count = @count + 1
        end
      end
    PARFE
    assert_equal(
      [
        "22:4: cannot prove `made.size = 3`",
        "24:4: cannot prove `grown->elements = [1, 2]`",
        "26:4: cannot prove `counter->count = 0`",
        "35:4: cannot prove `same.size = 0`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_ensure_clauses_where_the_body_is_left
    errors = check(<<~'PARFE')
      class Failed < StandardError
      end

      class Lost < StandardError
      end

      class Account
        var @balance :: Integer
        attr_reader :balance

        def initialize(balance :: Integer) → void
          ensures self.balance′ = balance
          @balance = balance
        end

        def withdraw(amount :: Integer) → void
          modifies @balance
          raises Failed when amount > balance
          ensures balance′ = balance - amount
          raise new Failed() if amount > @balance
          @balance = @balance - amount
        end
      end

      class Worker
        var @busy :: bool
        var @done :: Integer
        attr_reader :busy
        attr_reader :done

        invariant done ≥ 0

        def initialize → void
          ensures busy′ = false
          ensures done′ = 0
          @busy = false
          @done = 0
        end

        def step → void
          raises Failed
          raise new Failed()
        end

        # An `ensure` clause runs where an exception leaves its body too: the method raises with what the clause does after
        # what the body did
        def work → void
          modifies @busy, @done
          raises Failed ensures busy′ = false ∧ done′ = done
          ensures busy′ = false
          ensures done′ = done + 1
          begin
            @busy = true
            step
            @done = @done + 1
          ensure
            @busy = false
          end
        end

        # The clause does not undo what the body did before the exception
        def work_wrong → void
          modifies @busy, @done
          raises Failed ensures done′ = done
          begin
            @done = @done + 1
            step
          ensure
            @busy = false
          end
        end

        # What the clause knows is of the state where the body is left, not of the state where the body ends
        def checked → void
          modifies @done
          raises Failed
          begin
            @done = 2
            step
            @done = 1
          ensure
            assert @done = 1
          end
        end

        # An error that the clause has after the end of the body too is reported once, and so is one of two exceptions
        def checked_twice → void
          modifies @done
          raises Failed
          begin
            @done = 2
            step
            @done = 3
          ensure
            assert @done = 1
          end
        end

        def checked_once → void
          modifies @done
          raises Failed
          begin
            @done = 2
            step
            @done = 3
            step
            @done = 1
          ensure
            assert @done = 1
          end
        end

        def checked_right → void
          modifies @done
          raises Failed
          begin
            @done = 2
            step
            @done = 1
          ensure
            assert @done = 1 ∨ @done = 2
          end
        end

        # An invariant that the body breaks holds again after the clause
        def dip → void
          modifies @done
          raises Failed
          let before = @done
          begin
            @done = -1
            raise new Failed()
          ensure
            @done = before
          end
        end

        def dip_wrong → void
          modifies @done
          raises Failed
          begin
            @done = -1
            raise new Failed()
          ensure
            @busy
          end
        end

        # `return` leaves through the clause, with the value that it had before the clause
        def count(log :: Array⟨Integer⟩) → Integer
          modifies log
          ensures log.size′ = log.size + 1
          ensures result = log.size
          begin
            return log.size
          ensure
            log << 1
          end
        end

        def count_wrong(log :: Array⟨Integer⟩) → Integer
          modifies log
          ensures log.size′ = log.size
          begin
            return log.size
          ensure
            log << 1
          end
        end

        # What the clause changes of another object is changed where an exception leaves
        def note(log :: Array⟨Integer⟩) → void
          modifies log
          raises Failed ensures log.size′ = log.size + 1
          begin
            step
          ensure
            log << 1
          end
        end

        def note_wrong(log :: Array⟨Integer⟩) → void
          modifies log
          raises Failed ensures log.size′ = log.size
          begin
            step
          ensure
            log << 1
          end
        end

        # A caller knows what the method says of the state where it raises
        def noted(log :: Array⟨Integer⟩) → void
          requires log.size = 0
          modifies log
          begin
            note(log)
          rescue Failed
            assert log.size = 1
          end
        end

        # Two clauses run, the inner first
        def nested → void
          modifies @done
          raises Failed ensures done′ = 5
          begin
            begin
              @done = 1
              step
            ensure
              @done = @done + 1
            end
          ensure
            @done = @done + 3
          end
        end

        def nested_wrong → void
          modifies @done
          raises Failed ensures done′ = 5
          begin
            begin
              @done = 1
              step
            ensure
              @done = @done + 3
            end
          ensure
            @done = @done * 2
          end
        end

        # A `rescue` clause that raises leaves through the `ensure` clause of its `begin`
        def again → void
          modifies @done
          raises Failed ensures done′ = 2
          begin
            step
          rescue Failed
            @done = 1
            raise new Failed()
          ensure
            @done = @done + 1
          end
        end

        def again_wrong → void
          modifies @done
          raises Failed ensures done′ = 1
          begin
            step
          rescue Failed
            @done = 1
            raise new Failed()
          ensure
            @done = @done + 1
          end
        end

        # A clause that raises: the exception of the body does not leave the method
        def replaced → void
          modifies @done
          raises Failed ensures false
          raises Lost ensures done′ = 1
          begin
            @done = 1
            step
          ensure
            raise new Lost()
          end
        end

        def replaced_wrong → void
          modifies @done
          raises Failed ensures false
          raises Lost ensures done′ = 2
          begin
            @done = 1
            step
          ensure
            raise new Lost()
          end
        end

        # A clause that returns: the method returns what the clause does, not what the body does
        def swallowed → Integer
          modifies @done
          raises Failed
          ensures result = 7
          ensures done′ = 1
          begin
            @done = 1
            step
            3
          ensure
            return 7
          end
        end

        def swallowed_wrong → Integer
          modifies @done
          raises Failed
          ensures result = 3
          begin
            @done = 1
            step
            3
          ensure
            return 7
          end
        end

        # A clause that raises only from the state where the body is left before its end
        def settle(account :: Account, early :: bool) → void
          requires account.balance = 70
          modifies account
          begin
            return if early
            account.withdraw(10)
            account.withdraw(-20)
          ensure
            account.withdraw(75)
          end
        end

        def settled(account :: Account, early :: bool) → void
          requires account.balance = 70
          modifies account
          ensures account.balance′ = 10 ∨ account.balance′ = 0
          begin
            return if early
            account.withdraw(10)
            account.withdraw(-20)
          ensure
            account.withdraw(70)
          end
        end

        # The clause sees the variables from before the `begin`: one that the body declares is not declared where the body
        # is left
        def early → Integer
          raises Failed
          begin
            let total = 1
            step
            total
          ensure
            total.to_s
          end
        end

        def early_right → Integer
          raises Failed
          var total = 0
          begin
            total = 1
            step
            total
          ensure
            assert total = 1
          end
        end

        # A method that raises by `raises … when` has changed nothing, after the clause too
        def unchanged(n :: Integer) → void
          modifies @done
          raises Failed when n > 3
          begin
            raise new Failed() if n > 3
          ensure
            @done = @done + 1
          end
        end
      end
    PARFE
    assert_equal(
      [
        "67:6: the postcondition `done′ = done` of `work_wrong` does not hold when it raises `Failed`",
        "82:6: cannot prove `@done = 1`, where the `ensure` clause runs after `Failed` is raised in line 79",
        "95:6: cannot prove `@done = 1`",
        "109:6: cannot prove `@done = 1`, where the `ensure` clause runs after `Failed` is raised in line 104",
        "143:6: the invariant `done ≥ 0` does not hold when `dip_wrong` raises `Failed`",
        "165:6: the postcondition `log.size′ = log.size` of `count_wrong` does not hold",
        "186:6: the postcondition `log.size′ = log.size` of `note_wrong` does not hold when it raises `Failed`",
        "225:8: the postcondition `done′ = 5` of `nested_wrong` does not hold when it raises `Failed`",
        "255:6: the postcondition `done′ = 1` of `again_wrong` does not hold when it raises `Failed`",
        "282:6: the postcondition `done′ = 2` of `replaced_wrong` does not hold when it raises `Lost`",
        "310:6: the postcondition `result = 3` of `swallowed_wrong` does not hold",
        "323:14: `Failed` can be raised: add `raises Failed` to `settle`",
        "349:6: `total` is not declared, where the `ensure` clause runs after `Failed` is raised in line 346",
        "370:6: `unchanged` changes `@done` before it raises `Failed`, and `raises … when` is of a method that changes nothing where it raises"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_ensure_clauses_in_rounds_of_loops_and_blocks
    errors = check(<<~'PARFE')
      class Failed < StandardError
      end

      class Worker
        var @count :: Integer
        attr_reader :count

        invariant count ≥ 0

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        # `next` leaves a round of a loop through the `ensure` clause in it: the invariants of the loop hold after the clause
        def rounds(n :: Integer) → Integer
          requires n ≥ 0
          ensures result = n
          var i = 0
          var done = 0
          while i < n
            invariant 0 ≤ i ≤ n
            invariant done = i
            decreases n - i
            begin
              i += 1
              next if i > 3
            ensure
              done += 1
            end
          end
          done
        end

        def rounds_wrong(n :: Integer) → Integer
          requires n ≥ 0
          var i = 0
          var done = 0
          while i < n
            invariant 0 ≤ i ≤ n
            invariant done = i
            decreases n - i
            begin
              i += 1
              done += 1
              next if i > 3
            ensure
              assert done = i
              done += 1
            end
          end
          done
        end

        # What the clause knows where `break` leaves the round
        def stopped(n :: Integer) → void
          var i = 0
          var seen = 0
          while i < n
            decreases n - i
            begin
              seen = 1
              break if i > 3
              seen = 2
            ensure
              assert seen = 2
            end
            i += 1
          end
        end

        # A clause outside the loop does not run where `next` and `break` leave a round
        def outside(n :: Integer) → void
          var i = 0
          var seen = 0
          begin
            while i < n
              decreases n - i
              i += 1
              seen = 1
              next if i > 3
              seen = 0
            end
            seen = 2
          ensure
            assert seen = 2
          end
        end

        def outside_break(n :: Integer) → void
          var i = 0
          var seen = 0
          begin
            while i < n
              decreases n - i
              i += 1
              seen = 1
              break if i > 3
              seen = 0
            end
            seen = 2
          ensure
            assert seen = 2
          end
        end

        def outside_block(xs :: Array⟨Integer⟩) → void
          var seen = 0
          begin
            xs.each { |x|
              seen = 1
              next if x > 3
              seen = 0
            }
            seen = 2
          ensure
            assert seen = 2
          end
        end

        # A round of a block ends with the invariants of the class after the clause
        def each_round(steps :: Steps) → void
          modifies @count, steps
          steps.run {
            begin
              @count = -1
              next
            ensure
              @count = 0
            end
          }
        end

        def each_round_wrong(steps :: Steps) → void
          modifies @count, steps
          steps.run {
            begin
              next
            ensure
              @count = -1
            end
          }
        end

        # A lambda returns through its own clauses, by `return`, `next`, and `break`
        def later → λ() → Integer
          ->() {
            var seen = 1
            begin
              return 1 if seen > 0
              seen = 2
            ensure
              assert seen = 2
            end
            2
          }
        end

        def next_later → λ() → Integer
          ->() {
            var seen = 1
            begin
              next 1 if seen > 0
              seen = 2
            ensure
              assert seen = 2
            end
            2
          }
        end

        def break_later → λ() → Integer
          ->() {
            var seen = 1
            begin
              break 1 if seen > 0
              seen = 2
            ensure
              assert seen = 2
            end
            2
          }
        end

        # The clauses around a lambda do not run where it returns
        def around → λ() → Integer
          var seen = 1
          begin
            let run = ->() {
              return 1 if seen > 0
              2
            }
            seen = 2
            run
          ensure
            assert seen = 2
          end
        end
      end

      class Steps
        var @runs :: Integer

        def initialize → void
          @runs = 0
        end

        def run(&blk :: λ() → void) → void
          modifies @runs
          @runs = @runs + 1
          yield
        end
      end
    PARFE
    assert_equal(
      [
        "41:6: the loop invariant `done = i` does not hold at `next`",
        "41:6: the loop invariant `done = i` does not hold at the end of the loop",
        "66:8: cannot prove `seen = 2`, where the `ensure` clause runs after `break` in line 63",
        "138:8: the invariant `count ≥ 0` does not hold at `next`",
        "153:8: cannot prove `seen = 2`, where the `ensure` clause runs after `return` in line 150",
        "166:8: cannot prove `seen = 2`, where the `ensure` clause runs after `next` in line 163",
        "179:8: cannot prove `seen = 2`, where the `ensure` clause runs after `break` in line 176"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_ensure_clauses_where_the_block_of_the_method_leaves
    errors = check(<<~'PARFE')
      class Failed < StandardError
      end

      class Worker
        var @count :: Integer
        var @busy :: bool
        attr_reader :count
        attr_reader :busy

        invariant count ≥ 0

        def initialize → void
          ensures count′ = 0
          @count = 0
          @busy = false
        end

        # The block of the method can leave it, by an exception, `break`, or `return` of the caller: the `ensure` clause
        # runs then, after what the block did
        def each_step(&blk :: λ() → void) → void
          modifies @count, @busy
          ensures busy′ = false
          begin
            @busy = true
            yield
            @count = 5
          ensure
            @busy = false
          end
        end

        def each_step_wrong(&blk :: λ() → void) → void
          modifies @count
          begin
            yield
            @count = 5
          ensure
            assert @count = 5
          end
        end

        # The invariants of the class hold where the block leaves the method, and the method is left with them
        def kept(&blk :: λ() → void) → void
          modifies @count
          begin
            yield
          ensure
            assert @count ≥ 0
            @count = @count + 1
          end
        end

        def kept_wrong(&blk :: λ() → void) → void
          modifies @count
          begin
            yield
            @count = 1
          ensure
            @count = @count - 1
          end
        end

        # The block that the method gives to a call leaves the method too
        def forwarded(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          modifies @count
          begin
            xs.each { |x| yield x }
            @count = 5
          ensure
            assert @count = 5
          end
        end

        def given(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          modifies @count
          begin
            xs.each(&blk)
            @count = 5
          ensure
            assert @count = 5
          end
        end

        # What the type of the block says that it raises leaves through the clause, as an exception of a call does
        def raising(&blk :: λ() → void raises Failed) → void
          modifies @count
          raises Failed ensures count′ = 0
          begin
            yield
          ensure
            @count = 0
          end
        end

        def raising_wrong(&blk :: λ() → void raises Failed) → void
          modifies @count
          raises Failed ensures count′ = 1
          begin
            yield
          ensure
            @count = 0
          end
        end
      end
    PARFE
    assert_equal(
      [
        "38:6: cannot prove `@count = 5`, where the `ensure` clause runs after the block of the method leaves it in line 35",
        "56:6: the invariant `count ≥ 0` does not hold when the block of `kept_wrong` leaves it",
        "71:6: cannot prove `@count = 5`, where the `ensure` clause runs after the block of the method leaves it in line 68",
        "82:6: cannot prove `@count = 5`, where the `ensure` clause runs after the block of the method leaves it in line 79",
        "101:6: the postcondition `count′ = 1` of `raising_wrong` does not hold when it raises `Failed`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_blocks_that_leave_the_methods_that_call_them
    errors = check(<<~'PARFE')
      class Failed < StandardError
      end

      class Counter
        var @count :: Integer
        attr_reader :count

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        def reset → void
          modifies @count
          ensures count′ = 0
          @count = 0
        end

        # The clause runs where the block leaves the method
        def bump(&blk :: λ() → void) → void
          modifies @count
          begin
            yield
          ensure
            @count = @count + 1
          end
        end

        def read(&blk :: λ() → void) → void
          yield
        end
      end

      class User
        # An exception that leaves the block of a call leaves the method of the call, which can change what it changes
        # after what the block did: it runs its `ensure` clauses
        def raised(counter :: Counter) → void
          modifies counter
          raises Failed ensures counter.count′ = 0
          counter.bump {
            counter.reset
            raise new Failed()
          }
        end

        # `return` in the block leaves the method of the call so too
        def returned(counter :: Counter) → Integer
          modifies counter
          ensures counter.count′ = 0
          counter.bump {
            counter.reset
            return 1
          }
          counter.reset
          2
        end

        # A method that changes nothing is left with what the block did
        def read(counter :: Counter) → Integer
          modifies counter
          ensures counter.count′ = 0
          counter.read {
            counter.reset
            return 1
          }
          counter.reset
          2
        end

        def found(counter :: Counter, xs :: Array⟨Integer⟩) → Integer
          modifies counter
          raises Failed ensures counter.count′ = 0
          ensures counter.count′ = 0
          counter.reset
          xs.each { |x|
            return x if x > 3
            raise new Failed() if x < 0
          }
          0
        end

        # An `ensure` clause around the call runs after the method of the call is left
        def around(counter :: Counter) → Integer
          modifies counter
          ensures counter.count′ = 0
          begin
            counter.bump { return 1 }
            2
          ensure
            counter.reset
          end
        end

        def around_wrong(counter :: Counter) → Integer
          modifies counter
          begin
            counter.bump {
              counter.reset
              return 1
            }
            counter.reset
            2
          ensure
            assert counter.count = 0
          end
        end
      end

      class Skipped
        # A clause in the block that does not reach its end: the exception does not leave the block
        def skipped(counter :: Counter) → void
          modifies counter
          raises Failed ensures false
          counter.bump {
            begin
              raise new Failed()
            ensure
              next
            end
          }
        end
      end

      class Between
        # An `ensure` clause between the call and the `rescue` clause that takes the exception runs after the method of
        # the call is left
        def between(counter :: Counter) → void
          modifies counter
          begin
            begin
              counter.read {
                counter.reset
                raise new Failed()
              }
              counter.reset
            ensure
              assert counter.count = 0
            end
          rescue Failed
            counter.reset
          end
        end

        def between_wrong(counter :: Counter) → void
          modifies counter
          begin
            begin
              counter.bump {
                counter.reset
                raise new Failed()
              }
              counter.reset
            ensure
              assert counter.count = 0
            end
          rescue Failed
            counter.reset
          end
        end
      end

      class Gauge
        var @level :: Integer
        var @seen :: Integer
        attr_reader :level
        attr_reader :seen

        invariant level ≥ 0

        def initialize → void
          @level = 0
          @seen = 0
        end

        def peek(&blk :: λ() → void) → void
          yield
        end

        def watch(&blk :: λ() → void) → void
          modifies @seen
          begin
            yield
          ensure
            assert @level ≥ 0
            @seen = @level
          end
        end

        # A block of a call that needs the invariants of the class is left with them, as a round of it ends: the method of
        # the call runs its `ensure` clauses with them
        def spoiled → void
          modifies @level, @seen
          raises Failed
          begin
            watch {
              @level = -1
              raise new Failed()
            }
          rescue Failed
            @level = 0
            raise new Failed()
          end
        end

        # A method that changes nothing needs the invariants too
        def peeked → void
          modifies @level
          raises Failed
          begin
            peek {
              @level = -1
              raise new Failed()
            }
          rescue Failed
            @level = 0
            raise new Failed()
          end
        end

        # An exception that a `rescue` clause in the block takes does not leave the block
        def handled → void
          modifies @level, @seen
          watch {
            begin
              @level = -1
              raise new Failed()
            rescue Failed
              @level = 0
            end
          }
        end

        def drained → Integer
          modifies @level, @seen
          watch {
            @level = -1
            begin
              return 1
            ensure
              @level = 0
            end
          }
          2
        end

        def drained_wrong → Integer
          modifies @level, @seen
          watch {
            @level = -1
            return 1
          }
          @level = 0
          2
        end
      end

      # The code at the top of a file leaves the block of a call so too
      let counter = new Counter()
      begin
        begin
          counter.bump {
            counter.reset
            raise new Failed()
          }
          counter.reset
        ensure
          assert counter.count = 0
        end
      rescue Failed
        puts("failed")
      end
    PARFE
    assert_equal(
      [
        "42:6: the postcondition `counter.count′ = 0` of `raised` does not hold when it raises `Failed`",
        "52:6: the postcondition `counter.count′ = 0` of `returned` does not hold",
        "104:6: cannot prove `counter.count = 0`, where the `ensure` clause runs after `return` in line 99",
        "154:8: cannot prove `counter.count = 0`, where the `ensure` clause runs after `Failed` is raised in line 150",
        "197:8: the invariant `level ≥ 0` does not hold where the block is left",
        "212:8: the invariant `level ≥ 0` does not hold where the block is left",
        "250:6: the invariant `level ≥ 0` does not hold where the block is left",
        "267:4: cannot prove `counter.count = 0`, where the `ensure` clause runs after `Failed` is raised in line 263"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_contracts_of_methods_that_override
    errors = check(<<~'PARFE')
      class Failed < StandardError
      end

      class Base
        var @count :: Integer
        attr_reader :count

        def initialize → void
          ensures count′ = 0
          @count = 0
        end

        overridable def take(amount :: Integer, step: :: Integer) → Integer
          requires amount ≥ 0
          requires step > 0
          ensures result ≥ amount
          amount
        end

        overridable def bump → void
          modifies @count
          ensures count′ = count + 1
          @count = @count + 1
        end

        overridable def needs → Integer
          requires count > 0
          ensures result > 0
          @count
        end

        overridable def made → fresh Array⟨Integer⟩
          ensures result.size = 2
          ensures ∀ x ∈ result->elements. x > 0
          [1, 2].dup
        end

        overridable def limited(count :: Integer where count ≥ 0) → Integer
          ensures result ≥ 0
          count
        end

        overridable def risky(amount :: Integer) → Integer
          raises Failed when amount < 0
          ensures result = amount
          if amount < 0
            raise new Failed()
          end
          amount
        end

        overridable def idle → void
          ensures count′ = count
          nil
        end

        abstract def run(count :: Integer) → Integer
          requires count ≥ 0
          ensures result ≥ count
      end

      # The callers of the methods of `Base` can call these
      class Right < Base
        # It needs less and says more, with another name for the parameter
        override def take(n :: Integer, step: :: Integer) → Integer
          requires step > 0
          ensures result = n + step
          n + step
        end

        override def bump → void
          modifies @count
          ensures count′ = count + 1
          super()
        end

        override def needs → Integer
          ensures result > 0
          1
        end

        override def made → fresh Array⟨Integer⟩
          ensures result.size = 2
          ensures ∀ x ∈ result->elements. x > 0
          [3, 4].dup
        end

        # The refinement of the parameter is a precondition here
        override def limited(count :: Integer) → Integer
          requires count ≥ 0
          ensures result ≥ 0
          count + 1
        end

        override def risky(amount :: Integer) → Integer
          raises Failed when amount < 0
          ensures result = amount
          if amount < 0
            raise new Failed()
          end
          amount
        end

        # It has no `modifies`, so its callers know that it changes no field
        override def idle → void
          nil
        end

        override def run(count :: Integer) → Integer
          ensures result = count + 1
          count + 1
        end
      end

      # A method that overrides one of `Right` is compared with that one
      class Below < Right
        override def take(n :: Integer, step: :: Integer) → Integer
          ensures result = n + step
          n + step
        end

        # `Right#needs` has no precondition
        override def needs → Integer
          requires count > 0
          ensures result > 0
          count
        end
      end

      class Wrong < Base
        # It needs more
        override def take(amount :: Integer, step: :: Integer) → Integer
          requires amount > 5
          requires step > 0
          ensures result ≥ amount
          amount
        end

        # It says nothing of the state where it returns
        override def bump → void
          modifies @count
          super()
        end

        # A precondition of the state
        override def needs → Integer
          requires count > 1
          ensures result > 0
          count
        end

        # It says less of what it returns
        override def made → fresh Array⟨Integer⟩
          ensures result.size = 2
          [0, 0].dup
        end

        # More than the refinement of the parameter
        override def limited(count :: Integer) → Integer
          requires count > 0
          ensures result ≥ 0
          0
        end

        override def risky(amount :: Integer) → Integer
          raises Failed when amount < 0
          ensures result ≥ amount
          if amount < 0
            raise new Failed()
          end
          amount + 1
        end

        # The body is proved with the contract that is written here only
        override def run(count :: Integer) → Integer
          -1
        end
      end

      class Gauge
        var @level :: Integer
        attr_reader :level
        constraint level ≤ level′

        def initialize → void
          ensures level′ = 0
          @level = 0
        end

        def raise_level → void
          modifies @level
          ensures level′ = level + 1
          @level = @level + 1
        end

        overridable def step → void
          modifies @level
          ensures level′ ≥ level
          raise_level
        end

        private overridable def shift → void
          modifies @level
          ensures level′ ≥ level
          raise_level
        end

        private def lower → void
          modifies @level
          @level = @level - 1
        end
      end

      class Steady < Gauge
        # Its callers know the constraint of the class, which its body is proved to keep
        override def step → void
          modifies @level
          raise_level
        end

        # The constraint does not bind a private method
        private override def shift → void
          modifies @level
          lower
        end
      end
    PARFE
    assert_equal(
      [
        "123:15: `needs` is not compatible with `Right#needs`: it requires `count > 0`, which the parent does not",
        "132:15: `take` is not compatible with `Base#take`: it requires `amount > 5`, which the parent does not",
        "140:15: `bump` is not compatible with `Base#bump`: it does not ensure `count′ = count + 1`, which the parent does",
        "146:15: `needs` is not compatible with `Base#needs`: it requires `count > 1`, which the parent does not",
        "153:15: `made` is not compatible with `Base#made`: it does not ensure `∀ x ∈ result->elements. x > 0`, which the parent does",
        "159:15: `limited` is not compatible with `Base#limited`: it requires `count > 0`, which the parent does not",
        "165:15: `risky` is not compatible with `Base#risky`: it does not ensure `result = amount`, which the parent does",
        "175:15: `run` is not compatible with `Base#run`: it does not ensure `result ≥ count`, which the parent does",
        "222:23: `shift` is not compatible with `Gauge#shift`: it does not ensure `level′ ≥ level`, which the parent does"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_what_methods_that_override_change_and_their_blocks
    errors = check(<<~'PARFE')
      class Log
        var @size :: Integer
        attr_reader :size

        def initialize → void
          ensures size′ = 0
          @size = 0
        end

        def add → void
          modifies @size
          ensures size′ = size + 1
          @size = @size + 1
        end
      end

      class Base
        var @count :: Integer
        var @other :: Integer
        let @log :: Log
        let @marks :: own Array⟨Integer⟩
        model marks :: seq⟨Integer⟩
        model marks = @marks
        attr_reader :count, :other

        def initialize(log :: Log) → void
          @count = 0
          @other = 0
          @log = log
          @marks = new Array⟨Integer⟩()
        end

        overridable def marked → Integer
          ensures result = marks.size′
          @marks.size
        end

        overridable def keep(log :: Log) → void
          modifies log
          ensures log.size′ ≥ log.size
          log.add
        end

        overridable def touch(log :: Log) → void
          modifies log.@size
          nil
        end

        overridable def peek(log :: Log) → void
          nil
        end

        overridable def both(left :: Log, right :: Log) → void
          modifies left
          left.add
        end

        overridable def bump → void
          modifies @count
          @count = @count + 1
        end

        overridable def idle → void
          nil
        end

        overridable def whole → void
          modifies self
          @count = 0
        end

        overridable def wipe → void
          modifies self
          ensures count′ = 0
          @count = 0
        end

        overridable def step → void
          modifies @count
          @count = @count + 1
        end

        overridable def clear → void
          modifies @count, @other
          @count = 0
          @other = 0
        end

        overridable def read → Integer
          1
        end

        overridable def each_one(&blk :: λ(Integer) → void) → void
          modifies @count
          ensures count′ = 5
          yield 1
          @count = 5
        end

        overridable def plain → void
          nil
        end

        overridable def maybe(&blk :: (λ() → void)?) → void
          nil
        end

        overridable def wide(&blk :: λ(Integer?) → void) → void
          yield nil
        end

        abstract def each(&blk :: λ(Integer) → void) → void
          ensures count′ = count

        def reset_other → void
          modifies @other
          @other = 0
        end

        def log_it → void
          modifies @log
          @log.add
        end
      end

      class Right < Base
        var @extra :: Integer
        var @kept :: (λ(Integer) → void)?

        def initialize(log :: Log) → void
          @extra = 0
          @kept = nil
          super(log)
        end

        # It changes less
        override def keep(log :: Log) → void
          ensures log.size′ = log.size
          nil
        end

        override def touch(log :: Log) → void
          modifies log.@size
          log.add
        end

        # A field that `Base` does not have is one of `modifies self` of `Base#whole`
        override def whole → void
          modifies @extra
          @extra = @extra + 1
        end

        # `super` changes the fields of the class too
        override def wipe → void
          modifies self
          ensures count′ = 0
          super()
          @extra = 0
        end

        override def read → Integer
          2
        end

        # A method without `modifies` changes nothing, of what its object owns either
        override def marked → Integer
          ensures result = marks.size
          super()
        end

        # What it does after the block
        override def each_one(&blk :: λ(Integer) → void) → void
          modifies @count
          ensures count′ = 5
          yield 2
          super() { |v| nil }
        end

        override def plain(&blk :: (λ() → void)?) → void
          nil
        end

        override def maybe → void
          nil
        end

        override def each(&blk :: λ(Integer) → void) → void
          ensures count′ = count
          nil
        end

        # It gives the block what the block of `Base#wide` takes
        override def wide(&blk :: λ(Integer) → void) → void
          yield 1
        end
      end

      class Wrong < Base
        var @kept :: (λ(Integer) → void)?
        let @mine :: Log

        def initialize(log :: Log) → void
          @kept = nil
          @mine = log
          super(log)
        end

        # The whole object, where `Base#touch` says one field
        override def touch(log :: Log) → void
          modifies log
          log.add
        end

        # A field of a parameter
        override def peek(log :: Log) → void
          modifies log.@size
          log.add
        end

        # The other parameter
        override def both(left :: Log, right :: Log) → void
          modifies right
          right.add
        end

        # Another field of `Base`
        override def bump → void
          modifies @other
          reset_other
        end

        # A field that `Base` does not have, which `Base#step` does not say
        override def step → void
          modifies @kept
          @kept = nil
        end


        # The object of an instance variable of `Base`
        override def idle → void
          modifies @log
          log_it
        end

        # The object of an instance variable of its own
        override def keep(log :: Log) → void
          modifies @mine
          ensures log.size′ ≥ log.size
          @mine.add
        end

        override def read → Integer
          3
        end

        # It keeps the block
        override def each_one(escaping &blk :: λ(Integer) → void) → void
          modifies @count, @kept
          ensures count′ = 5
          @kept = blk
          super() { |v| nil }
        end

        override def plain(&blk :: λ() → void) → void
          yield
        end

        override def maybe(&blk :: λ() → void) → void
          yield
        end

        # The block of the caller can change `count`
        override def each(&blk :: λ(Integer) → void) → void
          yield 1
        end
      end

      class Typed < Base
        def initialize(log :: Log) → void
          super(log)
        end

        override def each_one(&blk :: λ(Integer?) → void) → void
          modifies @count
          ensures count′ = 5
          yield nil
          super() { |v| nil }
        end

        override def each(&blk :: λ(Integer) → Integer) → void
          ensures count′ = count
          nil
        end

        # The whole object, where `Base#clear` names the instance variables that an object of this class has
        override def clear → void
          modifies self
          nil
        end
      end
    PARFE
    assert_equal(
      [
        "209:15: `touch` is not compatible with `Base#touch`: it modifies `log`, which the parent does not",
        "215:15: `peek` is not compatible with `Base#peek`: it modifies `log.@size`, which the parent does not",
        "221:15: `both` is not compatible with `Base#both`: it modifies `right`, which the parent does not",
        "227:15: `bump` is not compatible with `Base#bump`: it modifies `@other`, which the parent does not",
        "233:15: `step` is not compatible with `Base#step`: it modifies `@kept`, which the parent does not",
        "240:15: `idle` is not compatible with `Base#idle`: it modifies `@log`, which the parent does not",
        "246:15: `keep` is not compatible with `Base#keep`: it modifies `@mine`, which the parent does not",
        "257:15: `each_one` is not compatible with `Base#each_one`: its block is `escaping`, which the block of the parent is not",
        "264:15: `plain` is not compatible with `Base#plain`: it needs a block, which the parent does not take",
        "268:15: `maybe` is not compatible with `Base#maybe`: it needs a block, which the parent does not",
        "273:15: `each` is not compatible with `Base#each`: it does not ensure `count′ = count`, which the parent does",
        "283:15: `each_one` is not compatible with `Base#each_one`: its block is `λ(Integer | nil) → void`, not `λ(Integer) → void`",
        "290:15: `each` is not compatible with `Base#each`: its block is `λ(Integer) → Integer`, not `λ(Integer) → void`",
        "296:15: `clear` is not compatible with `Base#clear`: it modifies `self`, which the parent does not"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_contracts_of_methods_that_implement
    errors = check(<<~'PARFE')
      interface Sized
        abstract def size → Integer
          ensures result ≥ 0

        abstract def grow(amount :: Integer) → Integer
          requires amount > 0
          modifies self
          ensures result ≥ amount
      end

      # The reader returns the instance variable, which has a refinement
      class Stack
        implements Sized
        var @size :: Integer where @size ≥ 0
        attr_reader :size

        def initialize → void
          @size = 0
        end

        def grow(amount :: Integer) → Integer
          requires amount ≥ 0
          modifies @size
          ensures result = size′
          ensures size′ = size + amount
          @size = @size + amount
          @size
        end
      end

      # The invariant of the class holds where its methods return
      class Rect
        implements Sized
        let @width :: Integer
        let @height :: Integer
        invariant @width ≥ 0 ∧ @height ≥ 0

        def initialize(width :: Integer, height :: Integer) → void
          requires width ≥ 0 ∧ height ≥ 0
          @width = width
          @height = height
        end

        def size → Integer
          ensures result = @width + @height
          @width + @height
        end

        # The precondition holds by the invariant
        def grow(amount :: Integer) → Integer
          requires @width ≥ 0
          ensures result = amount + @width
          amount + @width
        end
      end

      # The reader returns the instance variable, of which the invariant holds where `grow` returns too
      class Pile
        implements Sized
        var @size :: Integer
        attr_reader :size
        invariant @size ≥ 1

        def initialize → void
          @size = 1
        end

        def grow(amount :: Integer) → Integer
          requires amount > 0
          modifies @size
          ensures result = amount + @size′
          @size = @size + 1
          amount + @size
        end
      end

      class Loose
        implements Sized
        let @width :: Integer
        var @size :: Integer
        attr_reader :size

        def initialize(width :: Integer) → void
          @width = width
          @size = 0
        end

        def grow(amount :: Integer) → Integer
          requires amount > 1
          ensures result = amount + @width
          amount + @width
        end
      end

      class Counting
        implements Sized
        var @calls :: Integer

        def initialize → void
          @calls = 0
        end

        def size → Integer
          modifies @calls
          ensures result ≥ 0
          @calls = @calls + 1
          0
        end

        def grow(amount :: Integer) → Integer
          amount
        end
      end

      class Holder
        def size → Integer
          -1
        end

        def grow(amount :: Integer) → Integer
          requires amount > 2
          ensures result ≥ amount
          amount
        end
      end

      # The methods that the class has from its superclass implement the interface
      class Held < Holder
        implements Sized
      end

      class User
        def total(sized :: Sized) → Integer
          modifies sized
          ensures result ≥ 1
          sized.size + sized.grow(1)
        end
      end
    PARFE
    assert_equal(
      [
        "78:2: `size` is not compatible with `Sized`: it does not ensure `result ≥ 0`, which the parent does",
        "78:2: `grow` is not compatible with `Sized`: it requires `amount > 1`, which the parent does not",
        "78:2: `grow` is not compatible with `Sized`: it does not ensure `result ≥ amount`, which the parent does",
        "96:2: `size` is not compatible with `Sized`: it modifies `@calls`, which the parent does not",
        "96:2: `grow` is not compatible with `Sized`: it does not ensure `result ≥ amount`, which the parent does",
        "129:2: `size` is not compatible with `Sized`: it does not ensure `result ≥ 0`, which the parent does",
        "129:2: `grow` is not compatible with `Sized`: it requires `amount > 2`, which the parent does not"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # `self :: T` of a module says what the objects that mix it in are, which `mix` checks: in its methods `self` is a `T`,
  # which `case self` and `is_a?` narrow, with its methods and its fields, and `decreases self` is of its values
  def test_self_types_of_modules
    assert_errors([], <<~PARFE)
      type tree = Leaf | Row | Column
      type cells = Row | Column

      module Walking
        self :: tree

        def itself → tree
          self
        end

        def leaves → Integer
          decreases self, 1
          case self
          when Leaf
            1
          when Row, Column
            leaves_below
          end
        end

        def leaf? → bool ≜ self is Leaf
          is_a?(Leaf)
        end

        def only_leaf → Leaf?
          is_a?(Leaf) ? self : nil
        end

        def label → view String
          inspect
        end
      end

      module Nesting
        self :: cells

        def leaves_below → Integer
          decreases self, 0
          var total = 0
          children.each { |child| total += child.leaves }
          total
        end

        def count → Integer
          ensures result = children.size
          children.size
        end
      end

      data Leaf(value :: Integer)
        mix Walking
      end

      data Row(children :: frozen Array⟨tree⟩)
        mix Walking
        mix Nesting
      end

      data Column(children :: frozen Array⟨tree⟩, width :: Integer)
        mix Walking
        mix Nesting
      end

      class Reader
        def value(node :: Walking) → Integer
          case node
          when Leaf
            node.value
          when Row
            node.count
          when Column
            node.width
          end
        end

        def tree_of(node :: Nesting) → tree
          node
        end

        def one(node :: Walking) → Integer
          ensures node.leaf? ⇒ result = 1
          node.is_a?(Leaf) ? 1 : 2
        end
      end
    PARFE
  end

  def test_errors_in_modules_with_self_types
    assert_errors(
      [
        "8:4: expected `Row`, but `Walking`",
        "14:6: `children` is not a method of `Leaf`",
        "32:4: `missing` is not a method of `Leaf | Row`",
        "22:4: `decreases self` of `again` does not decrease at the call `again`",
        "27:4: `decreases self` of `through` does not decrease at the call `back`"
      ],
      <<~PARFE
        type tree = Leaf | Row

        module Walking
          self :: tree

          # A `Leaf` mixes it in too
          def row → Row
            self
          end

          def below → Integer
            case self
            when Leaf
              children.size
            when Row
              children.size
            end
          end

          def again → Integer
            decreases self
            again
          end

          def through → Integer
            decreases self
            back
          end

          def unknown_method → void
            # Neither has it
            missing
          end
        end

        data Leaf(value :: Integer)
          mix Walking

          def back → Integer
            0
          end
        end

        data Row(children :: frozen Array⟨tree⟩)
          mix Walking

          def back → Integer
            decreases self
            children.empty? ? 0 : children.fetch(0).through
          end
        end
      PARFE
    )
  end

  # What mixes the module in is of its type: a class, a module that says it too, and the type arguments
  def test_what_mixes_a_module_with_a_self_type
    assert_errors(
      [
        "22:2: `Counted` is mixed in by the objects of `Base`, which `Other` is not",
        "26:2: `Counted` is mixed in by the objects of `Base`, which `Loose` is not: write `self :: Base`",
        "35:2: `Counted` is mixed in by the objects of `Base`, which `Changed` is not",
        "51:2: `Second⟨String⟩` is mixed in by the objects of `Array⟨String⟩`, which `Numbers` is not",
        "69:2: `Listed⟨Integer⟩` is mixed in by the objects of `Each⟨Integer⟩`, which `NotEach` is not"
      ],
      <<~PARFE
        class Base
          overridable def size → Integer
            1
          end
        end

        module Counted
          self :: Base
        end

        class Right < Base
          mix Counted
        end

        module Nested
          self :: Right
          mix Counted
        end

        class Other
          # Not a `Base`
          mix Counted
        end

        module Loose
          mix Counted
        end

        # A class that redefines a method of its superclass is not a subtype of it
        class Changed < Base
          redefine def size → String
            "none".dup
          end

          mix Counted
        end

        module Second⟨T⟩
          self :: Array⟨T⟩

          def second → T?
            self[1]
          end
        end

        class Strings < Array⟨String⟩
          mix Second⟨String⟩
        end

        class Numbers < Array⟨Integer⟩
          mix Second⟨String⟩
        end

        interface Each⟨out T⟩
          abstract def each(&blk :: λ(T) → void) → void
        end

        module Listed⟨T⟩
          self :: Each⟨T⟩

          def list → fresh Array⟨T⟩
            let found = new Array⟨T⟩()
            each { |x| found << x }
            found
          end
        end

        class NotEach
          mix Listed⟨Integer⟩
        end

        class Two
          implements Each⟨Integer⟩
          mix Listed⟨Integer⟩

          def each(&blk :: λ(Integer) → void) → void
            yield 1
            yield 2
          end
        end
      PARFE
    )
  end

  # `self ::` is of a module, once, and of the types of objects that can mix the module in, but not of itself
  def test_self_types_of_modules_that_are_not_supported
    message = "`self ::` takes the classes, the modules, and the interfaces of the objects that mix the module in"
    assert_errors(
      [
        "3:2: `self ::` is already written of `Twice`",
        "7:10: #{message}, not `T`",
        "11:10: #{message}, not `nil`",
        "15:10: #{message}, not `frozen Array⟨Integer⟩`",
        "19:10: #{message}, not `{ n :: Integer where n > 0 }`",
        "25:10: the objects that mix `First` in are of `First` itself",
        "29:10: the objects that mix `Last` in are of `Last` itself",
        "33:2: `self ::` is written in the body of a module",
        "37:2: `self ::` is written in the body of a module",
        "40:0: `self ::` is written in the body of a module, not at the top of a file",
        "43:7: `T` is `out`, but `Kept` is a `Array⟨T⟩`, which does not give values of it only"
      ],
      <<~PARFE
        module Twice
          self :: Integer
          self :: String
        end

        module Parameter⟨T⟩
          self :: T
        end

        module Optional
          self :: Integer?
        end

        module Frozen
          self :: frozen Array⟨Integer⟩
        end

        module Refined
          self :: { n :: Integer where n > 0 }
        end

        type last = Last | Integer

        module First
          self :: last
        end

        module Last
          self :: First
        end

        class Whole
          self :: Object
        end

        data Point(x :: Integer)
          self :: Object
        end

        self :: Object

        # A `Kept⟨Integer⟩` would be an `Array⟨Integer?⟩`
        module Kept⟨out T⟩
          self :: Array⟨T⟩
        end
      PARFE
    )
  end

  # The contracts of a module read and change what its objects have from the type of `self ::`, as those of a class
  # do of its superclass
  def test_state_of_self_types
    errors = check(<<~PARFE)
      class Counter
        var @count :: Integer
        let @log :: own Array⟨Integer⟩
        model count :: Integer
        model count = @count

        def initialize → void
          @count = 0
          @log = new Array⟨Integer⟩()
        end

        def now → Integer ≜ count
          @count
        end

        def bump → void
          modifies count
          ensures count′ = count + 1
          @count += 1
        end

        def note → void
          modifies @log
          @log << 1
        end

        protected def secret → Integer
          1
        end
      end

      module Doubling
        self :: Counter

        def twice → void
          modifies count
          ensures count′ = count + 2
          bump
          self.bump
        end

        def noted → void
          modifies self
          note
        end

        def silent → void
          bump
        end

        def quiet → void
          note
        end

        def wrong → void
          modifies count
          ensures now′ = now + 1
          twice
        end

        def assigned → void
          modifies count
          @count = 1
        end

        def revealed(other :: Counter) → Integer
          other.secret
        end
      end

      class Pair < Counter
        mix Doubling
      end

      class Reader
        def after_twice(pair :: Pair) → Integer
          modifies pair
          ensures result = pair.now + 2
          pair.twice
          pair.now
        end

        def after_noted(pair :: Pair) → Integer
          modifies pair
          ensures result = pair.now
          pair.noted
          pair.now
        end

        def other(doubling :: Doubling, counter :: Counter) → Integer
          modifies doubling
          ensures result = counter.now
          doubling.bump
          counter.now
        end

        def read(doubling :: view Doubling) → Integer
          doubling.bump
          doubling.now
        end
      end
    PARFE
    assert_equal(
      [
        "48:4: `bump` modifies `@count`: add `modifies @count` to `silent`",
        "52:4: `note` changes what `self` owns: add `modifies @log` to `quiet`",
        "58:4: the postcondition `now′ = now + 1` of `wrong` does not hold",
        "63:4: `@count` is not declared in the class",
        "87:4: the postcondition `result = pair.now` of `after_noted` does not hold",
        "94:4: the postcondition `result = counter.now` of `other` does not hold",
        "98:13: `bump` changes its receiver, and cannot be called on `view Counter`, which is only read"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # `when self.class` and `is_a?(self.class)` say that the value is of the class or the module of `self`, whose fields it
  # has, and nothing where they do not hold, as the class of `self` can be one that inherits it
  def test_tests_of_the_class_of_self
    assert_errors(
      [
        "28:34: expected `Integer`, but `Base | Integer`",
        "32:28: expected `Integer`, but `Base | Integer`"
      ],
      <<~PARFE
        module Named
          self :: Alias | Interface

          def ==(other :: unknown) → bool
            case other
            when self.class
              other.name == name
            else
              false
            end
          end

          def same?(other :: Alias | Interface | nil) → bool
            other.is_a?(self.class) && other.name == name
          end
        end

        data Alias(name :: Symbol)
          mix Named
        end

        data Interface(name :: Symbol)
          mix Named
        end

        class Base
          def count(value :: Base | Integer) → Integer
            value.is_a?(self.class) ? 0 : value
          end

          def self.count(value :: Base | Integer) → Integer
            value.is_a?(self) ? 0 : value
          end
        end
      PARFE
    )
  end

  # No class inherits a `data`, so a value of one is of no module that the `data` does not mix in, once one does
  def test_data_that_do_not_mix_a_module_in
    assert_errors(
      [
        "17:4: the postcondition `result = false` of `row?` does not hold, when result = true",
        "57:24: expected `Leaf`, but `Leaf | Row`"
      ],
      <<~PARFE
        type tree = Leaf | Row | Empty

        measure same(left :: tree, right :: tree) → bool ≜ (left is Leaf ⇒ left = right) ∧ (left is Empty ⇒ right is Row)

        module Fixed
          self :: tree

          # `Empty` does not mix it in
          def moved → tree
            ensures same(self, result)
            self
          end

          def row? → bool
            ensures result = false
            # A `Row` does
            is_a?(Row)
          end

          def size → Integer
            case self
            when Leaf
              1
            when Row
              2
            end
          end
        end

        # Its objects are not known yet
        module Planned
          self :: tree

          def leaf → Leaf | Row
            is_a?(Empty) ? new Leaf() : self
          end
        end

        data Leaf()
          mix Fixed
        end

        data Row()
          mix Fixed
        end

        data Empty()
        end

        class Reader
          def full(tree :: tree) → Leaf | Row
            tree.is_a?(Fixed) ? tree : new Leaf()
          end

          def leaf(tree :: tree) → Leaf
            # A `Row` is `Fixed` too
            tree.is_a?(Fixed) ? tree : new Leaf()
          end
        end
      PARFE
    )
  end

  # A method of a module begins a call with the invariants of the classes that mix the module in, whose methods the call
  # can run
  def test_invariants_of_classes_that_mix_a_module_in
    assert_errors(
      ["14:4: the invariant `@ready ⇒ part = 0` of `Machine` does not hold before calling `step`, when @ready = true, part = 5"],
      <<~PARFE
        module Stepping
          var @part :: Integer?
          model part :: Integer?
          model part = @part

          overridable def step → void
            modifies self
          end

          def run → void
            modifies self
            ensures part′ = 0
            @part = 5
            step
            @part = 0
          end
        end

        class Machine
          mix Stepping
          var @ready :: bool
          invariant @ready ⇒ part = 0

          def initialize → void
            @ready = false
          end

          def start → void
            modifies self
            run
            @ready = true
          end

          override def step → void
            modifies self
            if @ready
              assert part = 0
            end
          end
        end
      PARFE
    )
  end

  def test_methods_of_modules_that_override
    errors = check(<<~'PARFE')
      class Base
        def initialize → void
        end

        overridable def take(amount :: Integer) → Integer
          requires amount ≥ 0
          ensures result ≥ 0
          amount
        end

        def fixed → Integer
          ensures result = 1
          1
        end
      end

      module Counted
        def take(amount :: Integer) → Integer
          requires amount ≥ 0
          ensures result ≥ amount
          amount + 1
        end
      end

      module Loose
        def take(amount :: Integer) → Integer
          -1
        end

        def fixed → Integer
          2
        end
      end

      module Named
        abstract def take(amount :: Integer) → Integer
          requires amount ≥ 0
      end

      module Shown
        def to_s → frozen String
          "shown"
        end
      end

      module Printed
        def to_s → frozen String
          "printed"
        end
      end

      # `Counted#take` is what the objects of the class run for `take`
      class Right < Base
        mix Counted
        mix Printed
      end

      class Wrong < Base
        mix Loose
        mix Shown
      end

      # `Named#take` is the contract that `take` of the class is compared with
      class Between < Base
        mix Named

        override def take(amount :: Integer) → Integer
          requires amount ≥ 0
          -1
        end
      end

      # The methods of the module take the place of those of the class
      class Before < Base
        mix prepend: Loose

        override def take(amount :: Integer) → Integer
          requires amount ≥ 0
          ensures result ≥ 0
          0
        end
      end

      class After < Base
        mix prepend: Counted

        override def take(amount :: Integer) → Integer
          requires amount ≥ 0
          ensures result ≥ 0
          0
        end
      end

      module Inner
        overridable def take(amount :: Integer) → Integer
          -1
        end
      end

      module Outer
        mix Inner

        override def take(amount :: Integer) → Integer
          -2
        end

        def initialize → void
        end
      end

      # `Outer#take` is the method of the objects, and `Inner#take` is not compared
      class Nested < Base
        mix Outer
      end

      class Never
        override def ==(other :: unknown) → bool
          ensures result = false
          false
        end
      end

      # `==` of `Comparable` takes the place of `Never#==`
      class Ordered < Never
        mix Comparable
      end

      class User
        def use(base :: Base) → Integer
          ensures result ≥ 0
          base.take(1)
        end
      end
    PARFE
    assert_equal(
      [
        "59:2: `take` of `Loose` is not compatible with `Base#take`: it does not ensure `result ≥ 0`, which the parent does",
        "59:2: `fixed` of `Loose` overrides `Base#fixed`, which cannot be overridden",
        "65:2: `take` of `Named` is not compatible with `Base#take`: it does not ensure `result ≥ 0`, which the parent does",
        "75:2: `take` of `Loose` is not compatible with `Before#take`: it does not ensure `result ≥ 0`, which the parent does",
        "75:2: `fixed` of `Loose` overrides `Base#fixed`, which cannot be overridden",
        "113:2: `take` of `Outer` is not compatible with `Base#take`: it does not ensure `result ≥ 0`, which the parent does",
        "125:2: `==` of `Comparable` is not compatible with `Never#==`: it does not ensure `result = false`, which the parent does"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # Ruby has the method that is written last, so a class has a method and an attribute of one name in no order
  def test_attributes_and_methods_of_one_name
    assert_errors(
      [
        "2:14: `count` is already defined by a `def` at test.parfe:7:6",
        "21:16: `size` is already defined by a `def` at test.parfe:18:6",
        "21:16: `size=` is already defined by a `def` at test.parfe:22:6"
      ],
      <<~PARFE
        class Counter
          attr_reader :count
          let @count :: Integer
          def initialize → void
            @count = 5
          end
          def count → Integer
            ensures result = 1
            1
          end
        end

        class Box
          var @size :: Integer
          def initialize → void
            @size = 5
          end
          def size → Integer
            1
          end
          attr_accessor :size
          def size=(value :: Integer) → Integer
            value
          end
        end
      PARFE
    )
  end

  def test_attributes_that_override
    errors = check(<<~'PARFE')
      class Base
        overridable def size → Integer
          ensures result ≥ 0
          0
        end

        def fixed → Integer
          ensures result = 1
          1
        end

        overridable def level=(value :: Integer) → Integer
          modifies self
          value
        end

        overridable def depth=(value :: Integer) → Integer
          value
        end

        abstract def width → Integer
          ensures result ≥ 0

        abstract def name → frozen String

        overridable def sum(*values :: Integer) → Integer
          0
        end
      end

      # The readers return the instance variables, which have refinements
      class Right < Base
        var @size :: Integer where @size ≥ 0
        var @level :: Integer
        let @width :: Integer where @width ≥ 0
        let @name :: frozen String
        attr_reader :size, :width, :name
        attr_writer :level

        def initialize → void
          @size = 0
          @level = 0
          @width = 0
          @name = "right"
        end
      end

      class Wrong < Base
        var @size :: Integer
        var @fixed :: Integer
        let @width :: Integer
        let @name :: Symbol
        var @level :: Integer
        var @depth :: Integer
        attr_reader :size, :fixed, :width, :name, :level
        # The writer assigns an instance variable that `Base` does not have, which `Base#depth=` does not say
        attr_writer :depth

        def initialize → void
          @size = -1
          @fixed = 2
          @width = -3
          @name = :wrong
          @level = 0
          @depth = 0
        end

        # A writer that is written as a method is compared as a method is
        override def level=(value :: Integer) → Integer
          requires value > 0
          modifies @level
          @level = value
        end

        # The precondition reads what the callers of `Base#sum` do not give by a name
        override def sum(*values :: Integer) → Integer
          requires values.size > 0
          1
        end
      end
    PARFE
    assert_equal(
      [
        "55:14: `size` of `Wrong` is not compatible with `Base#size`: it does not ensure `result ≥ 0`, which the parent does",
        "55:21: `fixed` of `Wrong` overrides `Base#fixed`, which cannot be overridden",
        "55:29: `width` of `Wrong` is not compatible with `Base#width`: it does not ensure `result ≥ 0`, which the parent does",
        "55:37: `name` of `Wrong` is not compatible with `Base#name`: it returns `Symbol`, not `frozen String`",
        "57:14: `depth=` of `Wrong` is not compatible with `Base#depth=`: it modifies `@depth`, which the parent does not",
        "69:15: `level=` is not compatible with `Base#level=`: it requires `value > 0`, which the parent does not",
        "76:15: `sum` is not compatible with `Base#sum`: it requires `values.size > 0`, which the parent does not"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_class_methods_that_override
    errors = check(<<~'PARFE')
      class Base
        overridable def self.make(count :: Integer) → Integer
          requires count ≥ 0
          ensures result ≥ 0
          count
        end

        overridable def self.zero → Integer
          ensures result = 0
          0
        end

        overridable def self.fill(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          modifies xs
          xs << 1
        end

        def self.plain → Integer
          0
        end

        overridable def self.pick⟨S < Base⟩(value :: S, other :: Base) → Base
          value
        end

        # `make` is the method of the class that `build` is called on
        def self.build → Integer
          ensures result ≥ 0
          make(1) + self.make(2)
        end
      end

      class Sub < Base
        # A method that needs less and says more
        override def self.make(count :: Integer) → Integer
          ensures result ≥ 1
          count >= 0 ? count + 1 : 1
        end

        override def self.zero → Integer
          ensures result = 0
          0
        end

        override def self.fill(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          xs.size
        end

        # A value of `S` is a `Base`
        override def self.pick⟨S < Base⟩(value :: Base, other :: Base) → Base
          other
        end
      end

      class Strict < Base
        override def self.make(count :: Integer) → Integer
          requires count > 5
          ensures result ≥ 0
          count
        end

        override def self.zero → Integer
          ensures result = 0
          0
        end

        override def self.fill(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          modifies xs, ys
          xs << 1
          ys << 1
        end

        def self.plain → Integer
          1
        end
      end

      class Loose < Base
        override def self.make(count :: Integer) → Integer
          -1
        end

        def self.zero → Integer
          0
        end

        override def self.fill(xs :: Array⟨Integer⟩) → void
        end

        override def self.fresh → Integer
          0
        end
      end

      class Deep < Sub
        # Of the nearest class that has the method, which is `Sub`
        override def self.make(count :: Integer) → Integer
          ensures result ≥ 0
          0
        end

        override def self.zero → frozen String
          ""
        end

        # `Sub` has the method of `Base`
        def self.plain → Integer
          2
        end
      end

      extern class Lib
        def self.open(count :: Integer) → Integer
          ensures result ≥ 0

        final def self.close(count :: Integer) → Integer
      end

      class Mine < Lib
        override def self.open(count :: Integer) → Integer
          ensures result = -1
          -1
        end

        def self.close(count :: Integer) → Integer
          0
        end
      end

      class Other < Lib
        def self.open(count :: Integer) → Integer
          ensures result = 1
          1
        end
      end

      # The methods of a module are not those of the classes that mix it in
      module Tools
        def self.plain → Integer
          ensures result = 0
          0
        end
      end

      class Tooled
        mix Tools

        def self.plain → Integer
          ensures result = 1
          1
        end
      end

      class User
        def run → Integer
          ensures result ≥ 0
          Sub.build + Base.make(1)
        end

        # A caller that names the class reads the contract of its method
        def named → Integer
          ensures result ≥ 2
          Sub.make(-3) + Tooled.plain
        end

        def unnamed → Integer
          Base.make(-3)
        end
      end
    PARFE
    assert_equal(
      [
        "56:20: `self.make` is not compatible with `Base.make`: it requires `count > 5`, which the parent does not",
        "67:20: `self.fill` is not compatible with `Base.fill`: it modifies `ys`, which the parent does not",
        "73:11: `Base.plain` cannot be overridden",
        "79:20: `self.make` is not compatible with `Base.make`: it does not ensure `result ≥ 0`, which the parent does",
        "83:11: `self.zero` overrides `Base.zero`: write `override`",
        "87:20: `self.fill` is not compatible with `Base.fill`: the parameters are different",
        "90:20: `self.fresh` overrides no method: remove `override`",
        "97:20: `self.make` is not compatible with `Sub.make`: it does not ensure `result ≥ 1`, which the parent does",
        "102:20: `self.zero` is not compatible with `Sub.zero`: it returns `frozen String`, not `Integer`",
        "107:11: `Base.plain` cannot be overridden",
        "120:20: `self.open` is not compatible with `Lib.open`: it does not ensure `result ≥ 0`, which the parent does",
        "125:11: `Lib.close` cannot be overridden",
        "131:11: `self.open` overrides `Lib.open`: write `override`",
        "167:9: the precondition `count ≥ 0` of `make` does not hold"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_super_and_abstract_of_class_methods
    errors = check(<<~'PARFE')
      class Base
        overridable def self.make(count :: Integer) → Integer
          requires count ≥ 0
          ensures result ≥ count
          count
        end

        overridable def self.fill(xs :: Array⟨Integer⟩) → void
          modifies xs
          ensures xs.size′ = xs.size + 1
          xs << 1
        end

        overridable def self.each_of(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          xs.each { |x| yield x }
        end

        # A method of the objects, which `super` of a method of the class does not call
        def size → Integer
          ensures result = 5
          5
        end

        abstract def self.missing(count :: Integer) → Integer
          ensures result ≥ 0

        def self.build → Integer
          ensures result ≥ 0
          missing(1)
        end
      end

      class Sub < Base
        # `super` is `Base.make`, with its contract
        override def self.make(count :: Integer) → Integer
          requires count ≥ 0
          ensures result > count
          super(count) + 1
        end

        override def self.fill(xs :: Array⟨Integer⟩) → void
          modifies xs
          ensures xs.size′ = xs.size + 1
          super(xs)
        end

        override def self.each_of(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps xs
          super(xs) { |x| yield x }
        end

        override def self.missing(count :: Integer) → Integer
          ensures result ≥ 0
          0
        end

        def self.size → Integer
          super()
        end
      end

      class Wrong < Base
        override def self.make(count :: Integer) → Integer
          ensures result ≥ count
          super(count)
        end

        override def self.fill(xs :: Array⟨Integer⟩) → void
          ensures xs.size′ = xs.size + 1
          super(xs)
        end
      end

      interface Made
        abstract def self.made → Integer
      end

      class Late < Base
        abstract def self.fill(xs :: Array⟨Integer⟩) → void
      end

      class Kept
        var @level :: Integer where @level ≥ 5
        attr_reader :level
        invariant @level ≥ 7
        constraint @level ≤ @level′

        def initialize → void
          @level = 7
        end

        overridable def self.level → Integer
          ensures result ≥ 5
          5
        end
      end

      class Tight < Kept
        # The class is not one of its objects, of which the refinements, the invariants, and the constraints are
        override def self.level → Integer
          0
        end
      end
    PARFE
    assert_equal(
      [
        "25:20: `self.missing` is a method of the class, which is not `abstract`",
        "59:4: `super` has no method to call",
        "66:4: the precondition `count ≥ 0` of `make` does not hold",
        "71:4: `fill` changes `xs`, which is not in the `modifies` of `fill`",
        "76:20: `self.made` is a method of the class, which is not `abstract`",
        "80:20: `self.fill` is a method of the class, which is not `abstract`",
        "101:20: `self.level` is not compatible with `Kept.level`: it does not ensure `result ≥ 5`, which the parent does"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # `new self` creates an object of the class of `self`, and runs the `initialize` of that class
  # A class is a `Class`, and a module a `Module`: a method of either of the name of one of their public methods is
  # called on a value of `Class` or of `Module` too, so it overrides that method
  def test_class_methods_of_the_names_of_the_methods_of_classes
    errors = check(<<~PARFE)
      class Wrong
        def self.name → Integer
          -1
        end

        override def self.to_s → Symbol
          :wrong
        end

        override def self.inspect → frozen String
          "wrong"
        end
      end

      class Right
        override def self.name → frozen String
          "right"
        end

        # `puts` of `Kernel` is private, which no value of `Class` is called with
        def self.puts(text :: view String) → view String
          text
        end
      end

      class Below < Right
        override def self.name → frozen String
          "below"
        end
      end

      module Named
        override def self.name → frozen String?
          nil
        end

        def self.<(other :: Module) → bool
          false
        end
      end

      class Probe
        def self.length(c :: Class) → Integer
          let n = c.name
          n.nil? ? 0 : n.size
        end
      end
    PARFE
    assert_equal(
      [
        "2:11: `self.name` overrides `Module#name`: write `override`",
        "6:20: `self.to_s` is not compatible with `Module#to_s`: it returns `Symbol`, not `view String`",
        "37:11: `self.<` overrides `Module#<`: write `override`"
      ],
      errors
    )
  end

  def test_new_self_runs_the_initialize_of_the_class_of_self
    errors = check(<<~'PARFE')
      class Base
        var @count :: Integer
        attr_reader :count

        def initialize(count :: Integer) → void
          requires count ≥ 0
          ensures @count′ = count
          @count = count
        end

        def self.create → Base
          ensures result.count = 1
          new self(1)
        end

        def copy → Base
          requires count ≥ 0
          ensures result.count = count
          new self(count)
        end
      end

      # It inherits `initialize`, which `new self` reads
      class Same < Base
      end

      # It says what `Base#initialize` says, and needs less
      class Kept < Base
        var @extra :: Integer

        def initialize(count :: Integer) → void
          ensures count ≥ 0 ⇒ @count′ = count
          @extra = 0
          super(count >= 0 ? count : 0)
        end
      end

      class Zero < Base
        def initialize(count :: Integer) → void
          ensures @count′ = 0
          super(0)
        end
      end

      class Strict < Base
        def initialize(count :: Integer) → void
          requires count > 5
          ensures @count′ = count
          super(count)
        end
      end

      class Other < Base
        def initialize(name :: String) → void
          super(0)
        end
      end

      # Its objects run the `initialize` of `Zero`, which is compared once
      class Below < Zero
      end

      class Log
        var @size :: Integer

        def initialize → void
          @size = 0
        end

        def note → void
          modifies @size
          @size = @size + 1
        end
      end

      # A class without `initialize` has the one of `BasicObject`
      class Plain
        def self.make → Plain
          new self()
        end
      end

      class Noted < Plain
        def initialize(log :: Log) → void
          modifies log
          log.note
        end
      end

      class Quiet < Plain
        def initialize → void
        end
      end

      # `new` that names the class runs its `initialize`
      class Named
        var @count :: Integer
        attr_reader :count

        def initialize(count :: Integer) → void
          ensures @count′ = count
          @count = count
        end

        def self.create → Named
          ensures result.count = 1
          new Named(1)
        end
      end

      class Reset < Named
        def initialize(count :: Integer) → void
          ensures @count′ = 0
          super(0)
        end
      end
    PARFE
    assert_equal(
      [
        "13:8: `new self` can run `Zero#initialize`, which is not compatible with `Base#initialize`: it does not ensure `@count′ = count`, which the parent does",
        "13:8: `new self` can run `Strict#initialize`, which is not compatible with `Base#initialize`: it requires `count > 5`, which the parent does not",
        "13:8: `new self` can run `Other#initialize`, which is not compatible with `Base#initialize`: the parameter 1 takes `String`, not `Integer`",
        "19:8: `new self` can run `Zero#initialize`, which is not compatible with `Base#initialize`: it does not ensure `@count′ = count`, which the parent does",
        "19:8: `new self` can run `Strict#initialize`, which is not compatible with `Base#initialize`: it requires `count > 5`, which the parent does not",
        "19:8: `new self` can run `Other#initialize`, which is not compatible with `Base#initialize`: the parameter 1 takes `String`, not `Integer`",
        "79:8: `new self` can run `Noted#initialize`, which is not compatible with `BasicObject#initialize`: the parameters are different"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_new_self_and_the_objects_that_initialize_changes
    errors = check(<<~'PARFE')
      class Log
        var @size :: Integer
        attr_reader :size

        def initialize → void
          @size = 0
        end

        def note → void
          modifies @size
          ensures size′ = size + 1
          @size = @size + 1
        end
      end

      class Recorder
        def initialize(log :: Log, other :: Log) → void
          modifies log
          ensures log.size′ = log.size + 1
          log.note
        end

        def self.make(log :: Log, other :: Log) → Recorder
          modifies log
          ensures log.size′ = log.size + 1
          new self(log, other)
        end
      end

      class Loud < Recorder
        def initialize(log :: Log, other :: Log) → void
          modifies log, other
          super(log, other)
          other.note
        end
      end

      # The parameters are compared by their order, whatever their names
      class Renamed < Recorder
        def initialize(first :: Log, second :: Log) → void
          modifies first
          ensures first.size′ = first.size + 1
          super(first, second)
        end
      end

      # The type arguments that the class gives its superclass
      class Box⟨T⟩
        let @value :: T
        attr_reader :value

        def initialize(value :: T) → void
          @value = value
        end

        def again → Box⟨T⟩
          new self(@value)
        end
      end

      class Numbers < Box⟨Integer⟩
        def initialize(value :: Integer) → void
          super(value)
        end
      end

      class Words < Box⟨Integer⟩
        def initialize(value :: String) → void
          super(value.size)
        end
      end
    PARFE
    assert_equal(
      [
        "26:8: `new self` can run `Loud#initialize`, which is not compatible with `Recorder#initialize`: it modifies `other`, which the parent does not",
        "26:8: `new self` can run `Loud#initialize`, which is not compatible with `Recorder#initialize`: it does not ensure `log.size′ = log.size + 1`, which the parent does",
        "57:8: `new self` can run `Words#initialize`, which is not compatible with `Box#initialize`: the parameter 1 takes `String`, not `Integer`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # `redefine` makes a class not a subtype of its superclass, which the proofs trust of the methods that it inherits,
  # but the class is still an object of the modules that it mixes in itself, whose methods it overrides
  def test_redefine_of_a_method_of_a_module_that_the_class_mixes_in
    assert_errors(["12:15: `twice` redefines `Doubled#twice`, but `Mixed` is still a `Doubled`: write `override`"], <<~PARFE)
      module Doubled
        abstract def twice(count :: Integer) → Integer
          ensures result ≥ 0
      end

      class Plain
      end

      class Mixed < Plain
        mix Doubled

        redefine def twice(count :: String) → Integer
          ensures result = -1
          -1
        end
      end
    PARFE
  end

  def test_modifies_self
    errors = check(<<~'PARFE')
      class Log
        var @size :: Integer
        attr_reader :size

        def initialize → void
          ensures size′ = 0
          @size = 0
        end

        def add → void
          modifies self
          ensures size′ = size + 1
          @size = @size + 1
        end
      end

      class Counter
        var @count :: Integer
        var @step :: Integer
        let @log :: Log
        let @own :: own Log
        var @spare :: own Log
        attr_reader :count, :step

        def initialize(log :: Log) → void
          @count = 0
          @step = 1
          @log = log
          @own = new Log()
          @spare = new Log()
        end

        # It assigns every instance variable
        def reset → void
          modifies self
          ensures count′ = 0
          @count = 0
          @step = 1
        end

        # A call on `self` changes every instance variable, which the method says too
        def clear → void
          modifies self
          ensures count′ = 0
          reset
          assert @count = 0
        end

        def clear_one → void
          modifies @count
          reset
        end

        def clear_none → void
          reset
        end

        # What the postconditions do not say is not known after the call
        def known → void
          modifies self
          @step = 2
          reset
          assert @step = 2
        end

        # `self` by another name
        def named → void
          let me = self
          me.reset
        end

        # An object of the representation changes with `self`
        def inner → void
          modifies @own, @spare
          @own.add
          @spare.add
        end

        # A shared object is in `modifies` as a whole
        def shared → void
          modifies @log
          @log.add
        end

        def shared_without → void
          @log.add
        end

        # A loop that calls the method does not know the instance variables where a round begins
        def rounds → void
          modifies self
          var i = 0
          @step = 2
          while i < 2
            decreases 2 - i
            assert @step = 2
            reset
            i += 1
          end
        end

        # `self` is given to a method that changes its parameter as a whole
        def handed(user :: User) → void
          modifies self
          user.wipe(self)
        end

        def handed_without(user :: User) → void
          modifies @count
          user.wipe(self)
        end

        # A class has no instance variables
        def self.make(log :: Log) → Counter
          modifies self
          new Counter(log)
        end
      end

      class Late
        var @count :: Integer

        # `initialize` says it too, as `super` of a class that inherits this one calls it
        def initialize → void
          @count = 0
          reset
        end

        def reset → void
          modifies self
          @count = 0
        end
      end

      class User
        def whole(counter :: Counter) → void
          modifies counter
          counter.reset
          assert counter.count = 0
        end

        # One instance variable of the parameter is not the whole object
        def field(counter :: Counter) → void
          modifies counter.@count
          counter.reset
        end

        def none(counter :: Counter) → void
          counter.reset
        end

        def step(counter :: Counter) → void
          modifies counter
          let before = counter.step
          counter.reset
          assert counter.step = before
        end

        # Another object keeps its instance variables
        def other(counter :: Counter, other :: Counter) → void
          requires counter ≠ other
          modifies counter
          let before = other.step
          counter.reset
          assert other.step = before
        end

        def same(counter :: Counter, other :: Counter) → void
          modifies counter
          let before = other.step
          counter.reset
          assert other.step = before
        end

        # A new object is the method's own
        def made(log :: Log) → Integer
          ensures result = 0
          let counter = new Counter(log)
          counter.reset
          counter.count
        end

        def wipe(counter :: Counter) → void
          modifies counter
          counter.reset
        end
      end
    PARFE
    assert_equal(
      [
        "51:4: `reset` modifies `self`: add `modifies self` to `clear_one`",
        "55:4: `reset` modifies `self`: add `modifies self` to `clear_none`",
        "63:4: cannot prove `@step = 2`",
        "69:7: `reset` modifies `self`: add `modifies self` to `named`",
        "86:9: `add` changes `@log`, which is not in the `modifies` of `shared_without`",
        "96:6: cannot prove `@step = 2`",
        "110:9: `wipe` modifies `@step`: add `modifies @step` to `handed_without`",
        "110:9: `wipe` modifies `@spare`: add `modifies @spare` to `handed_without`",
        "110:9: `wipe` changes what a shared object owns, which is not in the `modifies` of `handed_without`",
        "115:13: `self` is the class in a method of the class, which `modifies` does not name",
        "126:4: `reset` modifies `self`: add `modifies self` to `initialize`",
        "145:12: `reset` changes `counter`, which is not in the `modifies` of `field`",
        "149:12: `reset` changes `counter`, which is not in the `modifies` of `none`",
        "156:4: cannot prove `counter.step = before`",
        "172:4: cannot prove `other.step = before`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  def test_fields_of_the_classes_that_inherit_and_implement
    errors = check(<<~'PARFE')
      interface Shape
        abstract def scale(factor :: Integer) → void
          modifies self

        abstract def poke → void

        abstract def area → Integer
      end

      class Square
        implements Shape
        var @side :: Integer
        let @marks :: own Array⟨Integer⟩
        attr_reader :side

        def initialize(side :: Integer) → void
          @side = side
          @marks = new Array⟨Integer⟩()
        end

        def marked → Integer
          ensures result = @marks.size
          @marks.size
        end

        # One of the instance variables, where the interface says all
        def scale(factor :: Integer) → void
          modifies @side
          @side = @side + factor
        end

        # What the object owns, where the interface says none
        def poke → void
          modifies @marks
          @marks << 1
        end

        def area → Integer
          @side
        end
      end

      class Circle
        implements Shape
        var @radius :: Integer
        attr_reader :radius

        def initialize → void
          @radius = 1
        end

        def scale(factor :: Integer) → void
          modifies self
          @radius = @radius + factor
        end

        # An instance variable, where the interface says none
        def poke → void
          modifies @radius
          @radius = 0
        end

        def area → Integer
          @radius
        end
      end

      class Log
        var @size :: Integer
        attr_reader :size

        def initialize → void
          @size = 0
        end

        def add → void
          modifies @size
          @size = @size + 1
        end
      end

      # A class that inherits one that implements the interface
      class Ring < Circle
        var @width :: Integer
        attr_reader :width

        def initialize → void
          @width = 0
          super()
        end
      end

      class Base
        var @count :: Integer
        let @log :: own Log
        attr_reader :count

        def initialize → void
          @count = 0
          @log = new Log()
        end

        def logged → Integer
          ensures result = @log.size
          @log.size
        end

        def bump → void
          modifies @count
          @count = @count + 1
        end

        overridable def turn → void
          modifies self
          @count = @count + 1
        end
      end

      class Sub < Base
        var @extra :: Integer
        attr_reader :extra

        def initialize → void
          @extra = 0
          super()
        end

        def more → void
          modifies @extra
          @extra = @extra + 1
        end

        override def turn → void
          modifies @extra
          @extra = @extra + 1
        end
      end

      # A class that implements the interface has the instance variables of its superclass, and what that owns
      class Wheel < Base
        implements Shape

        def initialize → void
          super()
        end

        def scale(factor :: Integer) → void
          modifies self
          bump
        end

        def poke → void
          nil
        end

        def area → Integer
          0
        end
      end

      # An object that another object owns can be of a class that inherits the class of its type
      class Holder
        let @inner :: own Base

        def initialize(inner :: unique Sub) → void
          @inner = inner
          let before = inner.extra
          poke
          assert inner.extra = before
        end

        def poke → void
          modifies @inner
          @inner.turn
        end
      end

      class Hub
        def water(seed :: Seed) → void
          modifies seed
          nil
        end
      end

      class Seed
        var @size :: Integer

        # The instance variables of a class that inherits this one change with the object, which `initialize` says
        def initialize(hub :: Hub) → void
          @size = 0
          hub.water(self)
        end
      end

      class Sprout < Seed
        var @leaves :: Integer

        def initialize(hub :: Hub) → void
          @leaves = 0
          super(hub)
        end
      end

      class Painter
        def initialize(shape :: Shape) → void
          modifies shape
          shape.poke
        end
      end

      class Canvas
        let @shape :: Shape

        def initialize(shape :: Shape) → void
          @shape = shape
        end

        # The object of an instance variable of an interface is in `modifies` as a whole
        def grow → void
          modifies @shape
          @shape.scale(2)
        end

        def grow_without → void
          @shape.scale(2)
        end
      end

      class User
        # The object of an interface can be of any class that implements it
        def use(shape :: Shape, square :: Square) → void
          modifies shape
          let before = square.side
          shape.scale(2)
          assert square.side = before
        end

        def apart(shape :: Shape, square :: Square) → void
          requires shape ≠ square
          modifies shape
          let side = square.side
          let before = square.marked
          shape.scale(2)
          shape.poke
          assert square.side = side
          let after = square.marked
          assert after = before
        end

        # A method without `modifies` changes nothing, also of what the object owns
        def poked(shape :: Shape, square :: Square) → void
          modifies shape
          let side = square.side
          let before = square.marked
          shape.poke
          assert square.side = side
          let after = square.marked
          assert after = before
        end

        def none(shape :: Shape) → void
          shape.scale(2)
        end

        def owned(shape :: Shape) → void
          shape.poke
        end

        def reads(shape :: Shape) → Integer
          shape.area
        end

        def grown(shape :: Shape) → void
          modifies shape
          shape.scale(2)
          shape.poke
        end

        # A call that changes a parameter of an interface as a whole
        def given(shape :: Shape, square :: Square) → void
          modifies shape
          let side = square.side
          grown(shape)
          assert square.side = side
        end

        def given_owned(shape :: Shape, square :: Square) → void
          modifies shape
          let before = square.marked
          grown(shape)
          let after = square.marked
          assert after = before
        end

        def painted(shape :: Shape, square :: Square) → void
          modifies shape
          let before = square.marked
          let painter = new Painter(shape)
          let after = square.marked
          assert after = before
        end

        def rounds(shape :: Shape, square :: Square) → void
          modifies shape
          let before = square.marked
          var i = 0
          while i < 1
            decreases 1 - i
            let now = square.marked
            assert now = before
            grown(shape)
            i += 1
          end
        end

        # The object can be of a class that has the instance variables of a superclass
        def wheel(shape :: Shape, base :: Base) → void
          modifies shape
          let before = base.count
          shape.scale(2)
          assert base.count = before
        end

        def wheel_owned(shape :: Shape, base :: Base) → void
          modifies shape
          let before = base.logged
          shape.poke
          let after = base.logged
          assert after = before
        end

        def ringed(shape :: Shape, ring :: Ring) → void
          modifies shape
          let before = ring.width
          shape.scale(2)
          assert ring.width = before
        end

        def generic⟨S < Shape⟩(shape :: S) → void
          modifies shape
          shape.scale(2)
        end

        def generic_without⟨S < Shape⟩(shape :: S) → void
          shape.scale(2)
        end

        def touch(sub :: Sub) → void
          modifies sub
          sub.bump
          sub.more
        end

        # An object of a class has the instance variables of the classes that the class inherits
        def inherited(sub :: Sub) → void
          modifies sub
          let before = sub.count
          touch(sub)
          assert sub.count = before
        end

        def whole(base :: Base) → void
          modifies base
          base.bump
        end

        # It can be of a class that inherits its class, with the instance variables of that class
        def inheriting(base :: Base, sub :: Sub) → void
          modifies base
          let extra = sub.extra
          whole(base)
          assert sub.extra = extra
        end

        def inheriting_apart(base :: Base, sub :: Sub) → void
          requires base ≠ sub
          modifies base
          let extra = sub.extra
          whole(base)
          assert sub.extra = extra
        end

        # The method that the call runs can be one that overrides the method
        def turned(base :: Base, sub :: Sub) → void
          modifies base
          let extra = sub.extra
          base.turn
          assert sub.extra = extra
        end

        def bumped(base :: Base, sub :: Sub) → void
          modifies base
          let extra = sub.extra
          base.bump
          assert sub.extra = extra
        end
      end
    PARFE
    assert_equal(
      [
        "11:2: `poke` is not compatible with `Shape`: it modifies `@marks`, which the parent does not",
        "44:2: `poke` is not compatible with `Shape`: it modifies `@radius`, which the parent does not",
        "169:4: cannot prove `inner.extra = before`",
        "191:8: `water` modifies `self`: add `modifies self` to `initialize`",
        "225:11: `scale` changes `@shape`, which is not in the `modifies` of `grow_without`",
        "235:4: cannot prove `square.side = before`",
        "262:10: `scale` changes `shape`, which is not in the `modifies` of `none`",
        "284:4: cannot prove `square.side = side`",
        "292:4: cannot prove `after = before`",
        "300:4: cannot prove `after = before`",
        "310:6: cannot prove `now = before`",
        "321:4: cannot prove `base.count = before`",
        "336:4: cannot prove `ring.width = before`",
        "345:10: `scale` changes `shape`, which is not in the `modifies` of `generic_without`",
        "359:4: cannot prove `sub.count = before`",
        "372:4: cannot prove `sub.extra = extra`",
        "388:4: cannot prove `sub.extra = extra`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # A loop, a block, and the body of a `rescue` change only the objects whose methods they call, where the receivers are
  # local variables that they do not assign
  def test_what_loops_and_blocks_do_not_change
    errors = check(<<~PARFE)
      class Probe
        def apart(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩, n :: Integer) → void
          modifies ys
          requires xs.size = 1 ∧ xs ≠ ys
          var i = 0
          while i < n
            decreases n - i
            ys << i
            i += 1
          end
          assert xs.size = 1
        end

        def blocks(xs :: Array⟨Integer⟩, zs :: frozen Array⟨Integer⟩) → void
          requires xs.size = 1
          let ys = new Array⟨Integer⟩()
          zs.each { |z| ys << z }
          assert xs.size = 1
          assert ys.size = 0
        end

        def rescued(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩) → void
          modifies ys
          requires xs.size = 1 ∧ ys.size = 1 ∧ xs ≠ ys
          begin
            ys << 1
            raise StandardError
          rescue StandardError
            assert xs.size = 1
            assert ys.size = 1
          end
        end

        # Two parameters can be the same array
        def same(xs :: Array⟨Integer⟩, ys :: Array⟨Integer⟩, n :: Integer) → void
          modifies ys
          requires xs.size = 1
          var i = 0
          while i < n
            decreases n - i
            ys << i
            i += 1
          end
          assert xs.size = 1
        end

        def named(xs :: Array⟨Integer⟩, n :: Integer) → void
          modifies xs
          requires xs.size = 1
          var i = 0
          while i < n
            decreases n - i
            let ys = xs
            ys << i
            i += 1
          end
          assert xs.size = 1
        end

        def assigned(xs :: Array⟨Integer⟩, zs :: Array⟨Integer⟩, n :: Integer) → void
          modifies xs, zs
          requires xs.size = 1 ∧ xs ≠ zs
          var ys = zs
          var i = 0
          while i < n
            invariant ys = zs ∨ ys = xs
            decreases n - i
            ys << i
            ys = xs
            i += 1
          end
          assert xs.size = 1
        end
      end
    PARFE
    assert_equal(
      [
        "19:4: cannot prove `ys.size = 0`",
        "30:6: cannot prove `ys.size = 1`",
        "44:4: cannot prove `xs.size = 1`",
        "57:4: cannot prove `xs.size = 1`",
        # `ys` is one of the two, which the `modifies` does not say of the variable
        "68:9: `<<` changes an object of `Array`, which is not in the `modifies` of `assigned`",
        "72:4: cannot prove `xs.size = 1`"
      ],
      errors.map { |error| error.sub(/, when .*\z/, "") }
    )
  end

  # A frozen array that is given to a `view` of a method with a formula is read as it is where the block reads it
  def test_formulas_of_views_in_blocks
    assert_errors(
      [
        "23:4: the postcondition `∀ path ∈ paths->elements. path ∈ result->elements` of `all` does not hold"
      ],
      <<~PARFE
        class Table
          let @marks :: own Hash⟨frozen Array⟨Symbol⟩, bool⟩
          model marked :: map⟨seq⟨Symbol⟩, bool⟩
          model marked = @marks

          def initialize → void
            @marks = new Hash()
          end

          def marked?(path :: view Array⟨Symbol⟩) → bool ≜ path->elements ∈ marked
            !@marks[path].nil?
          end

          def select(paths :: view Array⟨frozen Array⟨Symbol⟩⟩) → fresh Array⟨frozen Array⟨Symbol⟩⟩
            ensures ∀ path ∈ result->elements. path ∈ paths->elements ∧ path->elements ∈ marked
            ensures ∀ path ∈ paths->elements. path->elements ∈ marked ⇒ path ∈ result->elements
            paths.select { |path| marked?(path) }
          end

          def all(paths :: view Array⟨frozen Array⟨Symbol⟩⟩) → fresh Array⟨frozen Array⟨Symbol⟩⟩
            ensures ∀ path ∈ result->elements. path ∈ paths->elements
            ensures ∀ path ∈ paths->elements. path ∈ result->elements
            paths.select { |path| marked?(path) }
          end
        end
      PARFE
    )
  end

  # A least function that does not call itself is a function of the queries, so a call of a call does not write its
  # rules in each place of the argument
  def test_calls_of_least_functions_that_do_not_call_themselves
    assert_errors(
      [
        "25:8: the proof of `total` does not show `step(m, n) ≠ nil`, when step(m, n) = nil"
      ],
      <<~PARFE
        module Steps
          least function step(m :: map⟨Symbol, Symbol⟩, n :: Symbol) → Symbol?
            | n ∈ m ∧ m[n] ≠ :stop ⟹ step(m, n) = m[n]
            | n ∈ m ∧ m[n] = :stop ⟹ step(m, n) = n

          least predicate reaches(m :: map⟨Symbol, Symbol⟩, n :: Symbol, last :: Symbol)
            | reaches(m, last, last)
            | step(m, n) = next_one ∧ next_one ≠ nil ∧ reaches(m, next_one, last) ⟹ reaches(m, n, last)

          # Nothing outside a set that `step` does not leave is reached from it
          lemma inside: ∀ m :: map⟨Symbol, Symbol⟩, seen :: set⟨Symbol⟩, n, last :: Symbol.
            reaches(m, n, last) ∧
            n ∈ seen ∧
            (∀ k ∈ seen. k ≠ last ∧ step(m, k) ≠ nil ∧ step(m, k) ∈ seen) ⇒
              false
            decreases reaches(m, n, last)
            let after = step(m, n)
            if after ≠ nil
              show false by inside(m, seen, after, last)
            else
              show false
            end
          end

          lemma total: ∀ m :: map⟨Symbol, Symbol⟩, n :: Symbol. n ≠ :stop ⇒ step(m, n) ≠ nil
          end
        end
      PARFE
    )
  end

  # `Hash#values` gives the value of every key, and `Array#sort` the elements
  def test_values_of_hashes_and_sorted_elements
    assert_errors(
      [
        "17:4: the postcondition `∀ value ∈ result->elements. value > 0` of `positive` does not hold"
      ],
      <<~PARFE
        class Prices
          def self.all(prices :: view Hash⟨Symbol, Integer⟩) → fresh Array⟨Integer⟩
            ensures ∀ name ∈ prices->entries. prices->entries[name] ∈ result->elements
            ensures ∀ value ∈ result->elements. ∃ name ∈ prices->entries. prices->entries[name] = value
            prices.values
          end

          def self.sorted(prices :: view Array⟨Integer⟩) → fresh Array⟨Integer⟩
            ensures result.size = prices.size
            ensures ∀ price ∈ prices->elements. price ∈ result->elements
            ensures ∀ price ∈ result->elements. price ∈ prices->elements
            prices.sort
          end

          def self.positive(prices :: view Hash⟨Symbol, Integer⟩) → fresh Array⟨Integer⟩
            ensures ∀ value ∈ result->elements. value > 0
            prices.values
          end
        end
      PARFE
    )
  end

  # The methods of the program that a call runs begin with the invariants, also where the call changes nothing: those
  # that a method of `extern` or the syntax calls, one that takes the place of a method of `extern`, and what a lambda
  # calls
  def test_invariants_before_calls_that_run_methods_of_self
    errors = check(<<~'PARFE')
      class Gauge
        var @low :: Integer
        var @high :: Integer
        invariant @low ≤ @high

        def initialize → void
          @low = 0
          @high = 1
        end

        def low → Integer
          @low
        end

        override def to_s → frozen String
          check! @low <= @high
          "gauge"
        end

        def joined → String
          modifies @low, @high
          @low = 5
          let text = [self].join(",")
          @high = 6
          text
        end

        def written → String
          modifies @low, @high
          @low = 5
          let text = "#{self}"
          @high = 6
          text
        end

        def called(f :: λ() → Integer) → Integer
          modifies @low, @high
          @low = 5
          let n = f.call
          @high = 6
          n
        end

        # A string and a number run no method of the program
        def printed → void
          modifies @low, @high
          raises IOError, SystemCallError
          @low = 5
          @high = 6
          puts "gauge", 1
        end

        def printed_between → void
          modifies @low, @high
          @low = 5
          let text = [1, 2].join(",")
          @high = 6
        end

        # Nothing changes, so the invariants hold all through the method
        def reads(f :: λ() → Integer) → String
          let n = f.call
          [self].join(",")
        end
      end

      class Row < Array⟨Integer⟩
        let @gauge :: Gauge

        def initialize(gauge :: Gauge) → void
          super()
          @gauge = gauge
        end

        override def inspect → fresh String
          "#{@gauge.low}"
        end
      end

      class Table
        let @rows :: own Row
        var @count :: Integer
        invariant @count ≥ 0

        def initialize(rows :: unique Row) → void
          @rows = rows
          @count = 0
        end

        def shown(rows :: Array⟨Integer⟩) → String
          modifies @count
          @count = -1
          let text = rows.inspect
          @count = 1
          text
        end
      end
    PARFE
    assert_equal(
      [
        "23:22: the invariant `@low ≤ @high` does not hold before calling `join`, when @low = 5, @high = 0",
        "31:16: the invariant `@low ≤ @high` does not hold before calling `to_s`, when @low = 5, @high = 0",
        "39:14: the invariant `@low ≤ @high` does not hold before calling `call`, when @low = 5, @high = 0",
        "93:20: the invariant `@count ≥ 0` does not hold before calling `inspect`, when @count = -1"
      ],
      errors
    )
  end

  # The invariants of the class hold before a call of a method of `extern` that can run a method of the program, and not
  # before another, so a method changes two objects that an invariant reads one after the other
  def test_invariants_between_calls_of_methods_of_extern
    assert_errors(
      [
        "30:4: the invariant `@keys.size = @count` does not hold when `forget` returns, when @keys.size = 1, @count = 0",
        "36:16: the invariant `@keys.size = @count` does not hold before calling `size`, when @keys.size = 0, @count = -1",
        "81:10: the invariant `@count = @keys.size` does not hold before calling `delete`, when @count = -1, @keys.size = 0",
        "89:4: the invariant `@count = @keys.size` does not hold when `show` raises `IOError`, when @count = -1, @keys.size = 0",
        "89:4: the invariant `@count = @keys.size` does not hold when `show` raises `SystemCallError`, when @count = -1, @keys.size = 1",
        "97:15: the invariant `@count = @keys.size` does not hold before the block, which calls `count`, when @count = -1, @keys.size = 0"
      ],
      <<~PARFE
        class Pairs
          let @keys :: own Array⟨Symbol⟩
          let @values :: own Hash⟨Symbol, Integer⟩
          var @count :: Integer

          invariant @keys.size = @count

          def initialize → void
            @keys = new Array⟨Symbol⟩()
            @values = new Hash⟨Symbol, Integer⟩()
            @count = 0
          end

          def size → Integer
            ensures result = @keys.size
            @count
          end

          # The invariant does not hold at the calls of `[]=` and `<<`
          def add(key :: Symbol, value :: Integer) → void
            modifies @count, @values, @keys
            @count += 1
            @values[key] = value
            @keys << key
          end

          def forget → void
            modifies @count, @keys
            @count = 0
            @keys << :a
          end

          def stale → Integer
            modifies @count
            @count = -1
            let found = size
            @count = @keys.size
            found
          end
        end

        # A key whose `==` reads another object
        class Key
          let @holder :: Holder

          def initialize(holder :: Holder) → void
            @holder = holder
          end

          override def ==(other :: unknown) → bool
            @holder.count == 0
          end
        end

        class Holder
          let @keys :: own Array⟨Key⟩
          var @count :: Integer

          invariant @count = @keys.size

          def initialize → void
            @keys = new Array⟨Key⟩()
            @count = 0
          end

          def count → Integer
            ensures result = @keys.size
            @count
          end

          def add(key :: Key) → void
            modifies @count, @keys
            @count += 1
            @keys << key
          end

          # `delete` calls `==` of the keys, which reads `count`
          def drop(key :: Key) → void
            modifies @count, @keys
            @count = -1
            @keys.delete(key)
            @count = @keys.size
          end

          def show → void
            raises IOError, SystemCallError
            modifies @count
            @count = -1
            puts "holder"
            @count = @keys.size
          end

          # The block reads `count`
          def each → void
            modifies @count
            @count = -1
            @keys.each { |key| count }
            @count = @keys.size
          end
        end
      PARFE
    )

    assert_errors(
      [
        "19:11: the invariant `@count ≥ 0` does not hold before calling `<<`, when @count = -1"
      ],
      <<~PARFE
        # A class of the program that inherits `Array`, whose methods the call can run
        class Stack < Array⟨Integer⟩
        end

        class Holder
          let @items :: Array⟨Integer⟩
          var @count :: Integer

          invariant @count ≥ 0

          def initialize(items :: Array⟨Integer⟩) → void
            @items = items
            @count = 0
          end

          def add → void
            modifies @count, @items
            @count = -1
            @items << 1
            @count = 0
          end
        end
      PARFE
    )
  end

  # The methods of the program that a method of `extern` calls, as its `calls` says, have no `modifies`: the proofs do not read
  # what they change after the call
  def test_methods_that_methods_of_extern_call_change_nothing
    assert_errors(
      [
        "31:15: the call runs `Text#to_str`, which has `modifies`: what it changes is not known after the call"
      ],
      <<~PARFE
        class Text
          var @reads :: Integer

          def initialize → void
            ensures @reads′ = 0
            @reads = 0
          end

          def reads → Integer ≜ @reads
            @reads
          end

          # `join` calls it
          def to_str → String
            modifies @reads
            @reads += 1
            "text".dup
          end
        end

        class Label
          def to_str → String
            "label".dup
          end
        end

        module Texts
          def self.joined(text :: Text) → bool
            ensures result
            let before = text.reads
            let line = [text].join(",")
            text.reads == before
          end

          def self.labels(label :: Label) → String
            [label, label].join(",")
          end
        end
      PARFE
    )
  end

  # `puts` and the other methods of the core that every object has change no object of the program, unless a class of
  # the program has a method in the place of theirs
  def test_methods_of_every_object_change_nothing
    assert_errors([], <<~PARFE)
      class Log
        let @lines :: own Array⟨Integer⟩

        def initialize → void
          ensures size′ = 0
          @lines = new Array⟨Integer⟩()
        end

        def size → Integer ≜ @lines.size
          @lines.size
        end

        def add(line :: Integer) → void
          modifies @lines
          ensures size′ = size + 1
          @lines << line
        end

        # The block does not change the log
        def fetch(&blk :: λ() → Integer) → Integer
          modifies @lines
          blk keeps self
          ensures size′ = size + 1
          let line = yield
          add(line)
          line
        end

        def show → void
          raises IOError, SystemCallError
          ensures size′ = size
          puts "a log"
        end

        def show_all(count :: Integer) → void
          raises IOError, SystemCallError
          ensures size′ = size
          var i = 0
          while i < count
            decreases count - i
            puts i
            i += 1
          end
        end
      end

      module Main
        def self.run(log :: Log) → void
          raises IOError, SystemCallError
          modifies log
          ensures log.size′ = log.size + 1
          puts "before"
          log.fetch do
            puts "in the block"
            1
          end
          puts "after"
        end
      end
    PARFE

    assert_errors(
      [
        "13:15: `puts` is not compatible with `Kernel#puts`: it modifies `@lines`, which the parent does not",
        "22:4: the postcondition `size′ = size` of `show` does not hold, when size′ = 1, size = 0"
      ],
      <<~PARFE
        # `puts` of the class takes the place of that of the core, which modifies nothing
        class Loud
          let @lines :: own Array⟨Integer⟩

          def initialize → void
            @lines = new Array⟨Integer⟩()
          end

          def size → Integer ≜ @lines.size
            @lines.size
          end

          override def puts(*objects :: Array⟨unknown⟩) → nil
            modifies @lines
            @lines << 1
            nil
          end

          def show → void
            modifies @lines
            ensures size′ = size
            puts "a log"
          end
        end
      PARFE
    )
  end

  # `if` of two sequences, sets, or maps is one of the elements of both, and `delete_at` says what is left of the array
  def test_branches_of_sequences_and_delete_at
    assert_errors(
      [
        "12:4: cannot prove `kept([:a, :b, :a], :a) = [:a]`",
        "16:11: `(if flag = true then [1] else [:a])[0]` is `1 | :a`, which is not an integer",
        "37:4: the postcondition `xs->elements′ = xs->elements` of `before` does not hold"
      ],
      <<~PARFE
        measure kept(keys :: seq⟨Symbol⟩, key :: Symbol) → seq⟨Symbol⟩ ≜
          if keys = [] then []
          else kept(keys.first(keys.size - 1), key) + (if keys[keys.size - 1] = key then [] else [keys[keys.size - 1]])
          decreases keys.size

        module Ends
          def self.parts(flag :: bool, x :: Symbol) → void
            assert flag = true ⇒ [x] + (if flag = true then [] else [x]) = [x]
            assert flag = true ⇒ x ∉ {:a, :b} - (if flag = true then {:a, :b} else ∅)
            assert flag = true ⇒ (if flag = true then {:a => 1} else {})[:a] = 1
            assert kept([:a, :b, :a], :a) = [:b]
            assert kept([:a, :b, :a], :a) = [:a]
          end

          def self.mixed(flag :: bool) → void
            assert (if flag = true then [1] else [:a])[0] + 1 = 2
          end

          def self.middle(xs :: Array⟨Integer⟩) → Integer?
            requires xs->elements = [1, 2, 3]
            modifies xs
            ensures result = 2 ∧ xs->elements′ = [1, 3]
            xs.delete_at(1)
          end

          def self.after(xs :: Array⟨Integer⟩) → Integer?
            modifies xs
            ensures result = nil ∧ xs->elements′ = xs->elements
            xs.delete_at(xs.size)
          end

          # A negative index is from the end
          def self.before(xs :: Array⟨Integer⟩) → void
            requires xs.size > 0
            modifies xs
            ensures xs->elements′ = xs->elements
            xs.delete_at(-1)
          end
        end
      PARFE
    )
  end

  # `′` of a parameter is an error: the parameter does not change, and where it has the name of a model or a reader,
  # `level′ = level` says nothing of the object
  def test_states_after_of_parameters
    assert_errors(
      [
        "7:12: `level′` is the variable `level`, which does not change: write `self.level′` for that of `self`",
        "20:4: the postcondition `self.level′ = level` of `fill_wrongly` does not hold, when self.level′ = 1, level = 0",
        "24:22: `xs′` is the variable `xs`, which does not change: write `xs`, or `′` after what is read of it, as `xs.size′`",
        "25:36: `x′` is the variable `x`, which does not change: write `x`, or `′` after what is read of it, as `xs.size′`"
      ],
      <<~PARFE
        class Tank
          var @level :: Integer
          attr_reader :level

          # `level` is the parameter in the postcondition
          def initialize(level :: Integer) → void
            ensures level′ = level
            @level = 0
          end

          def fill(level :: Integer) → void
            modifies @level
            ensures self.level′ = level
            @level = level
          end

          def fill_wrongly(level :: Integer) → void
            modifies @level
            ensures self.level′ = level
            @level = level + 1
          end

          def self.sizes(xs :: Array⟨Integer⟩) → Integer
            ensures result = (xs′).size
            ensures ∀ x ∈ xs->elements. x′ = x
            xs.size
          end
        end
      PARFE
    )
  end

  # `let x = e in φ` names a term of a formula, in the state where it is written: in every clause of a contract, in a
  # measure and its `decreases`, in a rule, and in a lemma, whose `⇒` is read in it
  # A value that only the specifications have, whose fields can be of their types
  def test_model_data
    assert_errors(
      [],
      <<~PARFE
        module Shop
          model data cart(items :: seq⟨Symbol⟩, prices :: map⟨Symbol, Integer⟩, note :: text?)

          model data pair⟨A, B⟩(left :: A, right :: B)

          model data tree(left :: tree?, value :: Integer, right :: tree?)

          data Leaf(value :: Integer)
          end

          type either = tree | Leaf | nil

          measure empty → cart ≜ cart([], {}, nil)

          measure added(c :: cart, item :: Symbol, price :: Integer) → cart ≜
            cart(c.items + [item], c.prices + {item => price}, c.note)

          measure filled(n :: Integer) → cart ≜ if n ≤ 0 then empty else added(filled(n - 1), :a, n)
            decreases n

          measure depth(t :: tree?) → Integer ≜ if t = nil then 0 else 1 + depth(t.left)
            decreases t

          measure weight(x :: either) → Integer ≜ if x is tree then x.value else 0

          # The fields are what the value is written with, and two values with the same fields are the same value
          lemma fields: ∀ c :: cart, x :: Symbol. added(c, x, 1).items = c.items + [x] ∧ added(c, x, 1).prices[x] = 1
          end

          lemma same: ∀ c :: cart. c = cart(c.items, c.prices, c.note)
          end

          lemma different: ∀ c :: cart, x :: Symbol. added(c, x, 1) ≠ c
          end

          lemma arguments: pair⟨Integer, Symbol⟩(1, :x).right = :x ∧ Shop::pair⟨Integer, Symbol⟩(1, :x).left = 1
          end

          lemma classes: weight(tree(nil, 5, nil)) = 5 ∧ weight(Leaf(3)) = 0 ∧ depth(tree(nil, 1, nil)) = 1
          end

          lemma collections: ∀ m :: map⟨Symbol, tree⟩.
            let t = tree(nil, 1, nil) in (m + {:a => t})[:a] = t ∧ t ∈ {t, tree(nil, 2, nil)} ∧ (Σ x ∈ [t, t]. x.value) = 2
          end

          lemma counted: ∀ n :: Integer. n ≥ 0 ⇒ filled(n).items.size = n
            decreases n
            if n > 0
              assert filled(n - 1).items.size = n - 1 by counted(n - 1)
              show filled(n).items.size = filled(n - 1).items.size + 1 = n
            else
              show filled(n).items.size = 0 = n
            end
          end

          # A pattern of `when`, and a shape in the conclusion of a rule
          lemma sized: ∀ c :: cart. c.items.size ≥ 0
            case c
            when cart(items, prices, note)
              show c.items.size = items.size ≥ 0
            end
          end

          least predicate reached(c :: cart)
            | reached(empty)
            | reached(cart(items, prices, nil)) ⟹ reached(cart(items + [:a], prices, nil))

          lemma one: reached(cart([:a], {}, nil))
            show reached(cart([:a], {}, nil))
          end

          class Cart
            model data step(by :: Integer)

            let @items :: own Array⟨Symbol⟩
            let @prices :: own Hash⟨Symbol, Integer⟩

            model items :: seq⟨Symbol⟩
            model prices :: map⟨Symbol, Integer⟩

            model items = @items
            model prices = @prices

            def initialize → void
              ensures value(self)′ = empty
              @items = new Array⟨Symbol⟩()
              @prices = new Hash⟨Symbol, Integer⟩()
            end

            def add(item :: Symbol, price :: Integer) → void
              modifies @items, @prices
              ensures  value(self)′ = added(value(self), item, price)
              @items << item
              @prices[item] = price
            end

            def next(n :: Integer) → Integer
              ensures step(result) = step(n + 1)
              n + 1
            end
          end

          measure value(c :: Cart) → cart ≜ cart(c->items, c->prices, nil)
        end

        module Other
          import Shop::{cart, tree as bush}

          measure one → bush ≜ bush(nil, 1, nil)

          # The nearest of the measures and the values of the name
          measure tree(x :: Integer) → Integer ≜ x

          lemma l: cart([], {}, nil) = Shop::cart([], {}, nil) ∧ one.value = tree(1)
          end
        end

        # `str.len` and `str.at` are functions of Z3
        model data str(len :: Integer, at :: text)

        lemma strings: ∀ s :: str. str(s.len, s.at) = s ∧ str(1, "a").len = 1 ∧ str(1, "a").at = "a"
        end
      PARFE
    )
  end

  def test_model_data_that_do_not_hold
    assert_errors(
      [
        "5:6: the proof of `same` does not show `pair(1, :a) = pair(2, :a)`",
        "8:6: the proof of `one` does not show `p.left = 1`, when p.left = 3",
        "11:29: `pair` has 2 fields: `left`, `right`",
        "14:50: `:b` is `:b`, and the field `left` of `pair` is `Integer`",
        "17:29: `middle` of `pair` is not a reader, a field of `data`, or a method with a formula",
        "20:25: `pair(1, :a)` is `pair`, which is not a condition"
      ],
      <<~PARFE
        model data pair(left :: Integer, right :: Symbol)

        measure twice(p :: pair) → pair ≜ pair(p.left * 2, p.right)

        lemma same: pair(1, :a) = pair(2, :a)
        end

        lemma one: ∀ p :: pair. p.left = 1
        end

        lemma few: ∀ x :: Integer. pair(x) = pair(x, :a)
        end

        lemma other: ∀ x :: Integer. pair(x, :a) = pair(:b, :a)
        end

        lemma none: ∀ p :: pair. p.middle = 1
        end

        lemma formula: 1 = 1 ∧ pair(1, :a)
        end
      PARFE
    )
  end

  # The code has no values of a `model data`: no place of its types names one, and nothing creates one
  def test_model_data_in_the_code
    assert_errors(
      [
        "6:17: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `Shop::either`",
        "8:23: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `frozen Array⟨Shop::either⟩`",
        "15:18: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `Shop::cart | nil`",
        "17:22: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `Shop::cart`",
        "20:17: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `frozen Array⟨Shop::cart⟩`",
        "24:22: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `Shop::cart`",
        "27:27: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `λ(Shop::either) → void`",
        "31:21: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `Shop::cart`",
        "33:20: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `Shop::Box⟨Shop::cart⟩`",
        "34:24: `Shop::cart` is a `model data`, whose values only the specifications have: the code has no value of `frozen Array⟨Shop::cart⟩`",
        "15:4: `@state` has no value: `Shop::Cart` has no `initialize` that assigns it",
        "32:19: `cart` is not a method of `Shop::Cart`",
        "34:18: the type of an empty array needs an annotation: `[] :: frozen Array⟨T⟩`, or `new Array⟨T⟩()` for one that changes",
        "35:6: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`"
      ],
      <<~PARFE
        module Shop
          model data cart(size :: Integer)

          type either = cart | nil

          LIMIT = nil :: either

          data Holder(value :: frozen Array⟨either⟩)
          end

          class Box⟨T⟩
          end

          class Cart
            var @state :: cart?

            def take(state :: cart) → void
            end

            def give → frozen Array⟨cart⟩
              raise "none"
            end

            def bounded⟨T < cart⟩(value :: T) → void
            end

            def called(callback :: λ(either) → void) → void
            end

            def creates → void
              let made = new cart(1)
              let called = cart(1)
              let box = new Box⟨cart⟩()
              let empty = [] :: frozen Array⟨cart⟩
              check! cart(1).size = 1
            end
          end
        end
      PARFE
    )
  end

  # The fields of a `data` are values of the code, so none is of a type of the specifications
  def test_data_with_fields_of_the_specifications
    message = lambda do |type, field, name|
      "the values of `#{type}` are of the specifications, and the field `#{field}` of a `data` is a value of the code: " \
        "a `model data`, as `model data #{name}(…)`, has such a field"
    end
    assert_errors(
      [
        "3:18: #{message["text", "field", "row"]}",
        "3:52: #{message["seq", "fields", "row"]}",
        "6:21: #{message["map", "named", "tables"]}",
        "11:22: #{message["set", "names", "event"]}"
      ],
      <<~PARFE
        type fields = seq⟨text⟩ | nil

        data Row(field :: text, count :: Integer, fields :: fields)
        end

        data Tables(named :: frozen Array⟨map⟨Symbol, Integer⟩⟩)
        end

        extern "socket"
          # The declarations of `extern` too
          data Event(names :: set⟨Symbol⟩)
          end
        end
      PARFE
    )
  end

  def test_declarations_of_model_data
    assert_errors(
      [
        "1:11: `seq` is a type of the specifications, and a `model data` has another name",
        "8:11: `cart` is already declared",
        "11:11: `item` is already declared",
        "12:8: `item` is already declared",
        "3:34: the field `size` is already declared",
        "5:24: cannot find the type `Missing`",
        "14:13: `item` is a `model data`, and a class does not inherit from one",
        "19:4: a `model data` is declared at the top of a file, or in the body of a module or a class"
      ],
      <<~PARFE
        model data seq(size :: Integer)

        model data twice(size :: Integer, size :: Integer)

        model data once(size :: Missing)

        type cart = Integer
        model data cart(size :: Integer)

        model data item(size :: Integer)
        model data item(size :: Integer)
        measure item(size :: Integer) → Integer ≜ size

        class Cart < item
        end

        class Shop
          def count → Integer
            model data local(size :: Integer)
            1
          end
        end
      PARFE
    )
  end

  def test_let_in_formulas
    assert_errors(
      [],
      <<~PARFE
        data Variable(name :: Symbol, location :: Integer?)
        end

        data Node(outer :: Node?, last :: Symbol)
        end

        measure cost(xs :: seq⟨Integer⟩) → Integer ≜ let n = xs.size in n * 2 + 1

        measure sum_to(n :: Integer) → Integer ≜ let m = n - 1 in if m < 0 then 0 else sum_to(m) + n
          decreases n

        measure same(a :: Integer, b :: Integer) → bool ≜ let c = a + 1 in c = b + 1

        measure names(node :: Node) → seq⟨Symbol⟩ ≜ let outer = node.outer in (if outer = nil then [] else names(outer)) + [node.last]
          decreases node

        least predicate even(n :: Integer)
          | even(0)
          | let m = n in even(m) ⟹ even(n + 2)

        lemma positive: ∀ n :: Integer. let k = n + 1 in let m = k + 1 in k > 0 ∧ n < 100 ⇒ m > 1 ∧ m < 102
        end

        lemma sum_to_nonnegative: ∀ n :: Integer. let s = sum_to(n) in n ≥ 0 ⇒ s ≥ 0
          decreases n
          if n > 0
            assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)
            show sum_to(n) = sum_to(n - 1) + n ≥ 0
          else
            show sum_to(n) = 0
          end
        end

        lemma four: let a = sum_to(2) in a = 3
        end

        class Counter
          var @count :: Integer
          var @names :: Hash⟨Symbol, Variable⟩
          attr_reader :count

          invariant let c = @count in c ≥ 0

          def initialize → void
            ensures let c = @count′ in c = 0
            @count = 0
            @names = new Hash⟨Symbol, Variable⟩()
          end

          def bump(by :: Integer) → void
            requires let b = by in 0 < b ∧ b < 10
            modifies @count
            ensures let before = @count in @count′ = before + by ∧ @count′ > before
            @count += by
          end

          def twice → Integer ≜ let c = count in c + c
            let n = @count
            n + n
          end

          def big?(limit :: Integer) → bool ≜ let c = count in c > limit
            @count > limit
          end

          def named(x :: Symbol) → Variable
            ensures let ty = Variable(x, nil) in result = ty ∧ result.name = ty.name
            new Variable(name: x, location: nil)
          end

          def self.first(xs :: Array⟨Integer?⟩) → Integer
            requires xs.size > 0
            requires let x = xs->elements[0] in x ≠ nil ∧ x > 3
            ensures let x = xs->elements[0] in x ≠ nil ⇒ result = x + 1
            ensures (let x = xs->elements[0] in x ≠ nil) ⇒ result = xs->elements[0] + 1
            let x = xs[0]
            if x
              x + 1
            else
              0
            end
          end

          def self.up(xs :: Array⟨Integer⟩) → fresh Array⟨Integer⟩
            ensures ∀ i ∈ 0...xs.size. let x = xs->elements[i] in result->elements[i] = x + 1
            ensures result->elements = [let y = x + 1 in y | x ∈ xs->elements]
            ensures (Σ x ∈ result->elements. let y = x in y) = (Σ x ∈ result->elements. x)
            xs.map { |x| x + 1 }
          end

          def self.use(n :: Integer) → void
            requires n ≥ 0
            assert let s = sum_to(n) in s ≥ 0 by sum_to_nonnegative(n)
            let c = new Counter()
            c.bump(3)
            check! let k = 4 in c.count < k
            assert let k = 3 in c.count = k ∧ c.twice = k * 2 ∧ c.big?(2)
            var i = 0
            while i < n
              invariant let j = i in 0 ≤ j ≤ n
              decreases let left = n - i in left
              i += 1
            end
            assert even(2)
            assert names(Node(Node(nil, :a), :b)) = [:a, :b]
            assert cost([1, 2]) = 5 ∧ same(1, 1)
          end

          # A name hides a reader of `self`
          def hidden → void
            assert let count = -1 in count < 0 ∧ self.count > count
          end
        end
      PARFE
    )
  end

  def test_let_in_formulas_that_do_not_hold
    assert_errors(
      [
        "1:81: `decreases n` of `down` does not decrease at the call `down(m)`, when n = 0",
        "5:19: a rule of `odd` reads `odd` where it does not hold, as under `¬` or on the left of `⇒`: a rule derives what holds from what holds",
        "7:6: the proof of `wrong` does not show `k > 1`, when n = 0, k = 1",
        "11:2: the precondition `k > 0` of `wrong` does not hold, when n = 0, k = 1",
        "26:4: the postcondition `let before = @count in @count′ = before + by` of `bump` does not hold, when @count = 0, @count′ = 1, before = 0, by = 0",
        "30:16: `by` is already a name here: write another name",
        "31:29: `n` is already a name here: write another name",
        "32:33: `x` is already a name here: write another name",
        "33:29: `n′` is the variable `n`, which does not change: write `n`, or `′` after what is read of it, as `xs.size′`",
        "34:26: `n` is `Integer`, which is not a condition: compare it, as `n ≠ nil`",
        "35:20: `missing` is not a parameter or a variable",
        "36:21: `by = 1` is not supported in contracts yet",
        "37:38: `n` is not a parameter or a variable",
        "38:4: the postcondition `let by = 1 in result = by` of `shadow` does not hold, when result = 3, by = 1",
        "38:4: the postcondition `let n = 1 in let n = 2 in result = n` of `shadow` does not hold, when result = 3, n = 2",
        "43:4: the postcondition `(let n = a in result ≥ n) ∧ (let n = b in result ≥ n)` of `two` does not hold, when a = -1, result = -1, n = -1, b = 0",
        "49:4: cannot prove `c.count = n + 1`, when c.count = 0, n = 0",
        "50:4: `check!` runs its formula, and the program does not have the models, the measures, the sequences, the texts, the maps, the sets, and the values of `data` written with their fields: use `assert`",
        "58:4: the precondition `let m = n + 1 in m > 5` of `needs` does not hold, when n = 1, m = 2"
      ],
      <<~PARFE
        measure down(n :: Integer) → Integer ≜ let m = n + 1 in if m < 0 then 0 else down(m)
          decreases n

        least predicate odd(n :: Integer)
          | let m = n in ¬odd(m) ⟹ odd(n + 1)

        lemma wrong: ∀ n :: Integer. let k = n + 1 in k > 0 ⇒ k > 1
        end

        lemma use_wrong: ∀ n :: Integer. let k = n + 1 in k > 0 ⇒ k > 0
          assert 1 > 0 by wrong(-5)
          show n + 1 > 0
        end

        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          def bump(by :: Integer) → void
            modifies @count
            ensures let before = @count in @count′ = before + by
            @count += by + 1
          end

          def shadow(by :: Integer) → Integer
            ensures let by = 1 in result = by
            ensures let n = 1 in let n = 2 in result = n
            ensures ∀ x ∈ 0...3. let x = 2 in x = x
            ensures let n = count in n′ = 0
            ensures let n = by in n
            ensures let n = missing in n = 1
            ensures let c = (by = 1) in c
            ensures (let n = by in n > 0) ∧ n > 0
            by
          end

          def two(a :: Integer, b :: Integer) → Integer
            ensures (let n = a in result ≥ n) ∧ (let n = b in result ≥ n)
            a
          end

          def called(n :: Integer) → void
            let c = new Counter()
            c.bump(n)
            assert c.count = n + 1
            check! let t = "a" in t = t
          end

          def needs(n :: Integer) → void
            requires let m = n + 1 in m > 5
          end

          def calls → void
            needs(1)
            needs(8)
          end
        end
      PARFE
    )
  end

  # `ensures ∀ u :: T. φ` is a postcondition of every value of the type: the body proves it of a value that it does not
  # know, which its formulas name, and a call knows it of the values of the type that it has before it, the object,
  # the arguments, and the variables. The type is of values that do not change, and the method is one that no class
  # overrides, with a body.
  def test_universal_postconditions
    assert_errors(
      [
        "10:4: the postcondition `within(self, u) ∧ within(other, u) ⇒ within(result, u)` of `lower` does not hold, when within(self, u) = true, within(other, u) = true, within(result, u) = false",
        "22:4: the postcondition `t ≠ result` of `tree` does not hold",
        "26:16: `other` is a parameter of `kept`",
        "28:16: `u` is `Span` in another postcondition of `kept`",
        "29:21: a call knows the postcondition of the values of the type that it has: write the condition of `m` on the left of `⇒`",
        "30:27: `counter` is `Counter`, whose objects can change: a variable of `∀` of a postcondition is of the values that do not change, as those of a `data` whose fields are such values",
        "30:45: `spans` is `Array⟨Span⟩`, whose objects can change: a variable of `∀` of a postcondition is of the values that do not change, as those of a `data` whose fields are such values",
        "31:4: the postcondition `within(self, other)` of `kept` does not hold, when within(self, other) = false",
        "59:4: `same` is `overridable`, and `∀` of a postcondition is of a method that no class overrides",
        "82:4: cannot prove `within(a, c) ∧ within(b, c) ⇒ within(j, c)`, when within(a, c) = true, within(b, c) = true, within(j, c) = false",
        "87:4: cannot prove `t ≠ t`",
        "47:4: `joined` is `abstract`, and `∀` of a postcondition is of a method that no class overrides"
      ],
      <<~PARFE
        data Span(low :: Integer, high :: Integer)
          def join(other :: Span) → Span
            ensures within(self, result) ∧ within(other, result)
            ensures ∀ u :: Span. within(self, u) ∧ within(other, u) ⇒ within(result, u)
            new Span(low: low < other.low ? low : other.low, high: high > other.high ? high : other.high)
          end

          def lower(other :: Span) → Span
            ensures ∀ u :: Span. within(self, u) ∧ within(other, u) ⇒ within(result, u)
            new Span(low: low - 1, high: high > other.high ? high : other.high)
          end

          def named(other :: Span) → Span
            ensures ∀ u :: Span. within(self, u) ∧ within(other, u) ⇒ within(result, u)
            let r = new Span(low: low < other.low ? low : other.low, high: high > other.high ? high : other.high)
            assert (within(self, u) ∧ within(other, u) ⇒ within(r, u)) by joined(self, other, r, u)
            r
          end

          def tree(other :: Span) → Tree
            ensures ∀ t :: Tree. t ≠ result
            new Tree(spans: [self, other].map { |span| span })
          end

          def kept(other :: Span) → Span
            ensures ∀ other :: Span. within(self, other)
            ensures ∀ u :: Span, n :: Integer. within(self, u) ∧ n > 0 ⇒ within(result, u)
            ensures ∀ u :: Integer. u = u
            ensures ∀ m :: Integer where m > 0. m ≥ 1
            ensures ∀ counter :: Counter, spans :: Array⟨Span⟩, trees :: frozen Array⟨Tree⟩. within(self, result)
            self
          end
        end

        data Tree(spans :: frozen Array⟨Span⟩)
        end

        measure within(a :: Span, b :: Span) → bool ≜ b.low ≤ a.low ∧ a.high ≤ b.high

        lemma joined: ∀ a, b, r, u :: Span.
          r.low = (if a.low < b.low then a.low else b.low) ∧ r.high = (if a.high > b.high then a.high else b.high) ⇒
          (within(a, u) ∧ within(b, u) ⇒ within(r, u))
        end

        interface Joining
          abstract def joined(a :: Span) → Span
            ensures ∀ u :: Span. within(a, u) ⇒ within(result, u)
        end

        class Counter
          var @count :: Integer
          attr_reader :count

          def initialize → void
            @count = 0
          end

          overridable def same(a :: Span) → Span
            ensures ∀ u :: Span. within(a, u) ⇒ within(result, u)
            a
          end

          def count_join(a :: Span, b :: Span) → Span
            modifies @count
            ensures ∀ u :: Span. within(a, u) ∧ within(b, u) ⇒ within(result, u)
            @count += 1
            a.join(b)
          end

          def use(a :: Span, b :: Span, c :: Span) → void
            modifies @count
            requires within(a, c) ∧ within(b, c)
            let j = a.join(b)
            assert within(j, c)
            let k = count_join(a, b)
            assert within(k, c)
          end

          def after(a :: Span, b :: Span) → void
            let j = a.join(b)
            let c = new Span(low: -100, high: 100)
            assert within(a, c) ∧ within(b, c) ⇒ within(j, c)
          end

          def result_of(a :: Span, b :: Span) → void
            let t = a.tree(b)
            assert t ≠ t
          end
        end
      PARFE
    )
  end
end
