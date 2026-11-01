require_relative "test_helper"
require "roupe/compiled"

class TypeCheckerTest < Minitest::Test
  def parse(text, name)
    ::Roupe::Parser.parse(::Roupe::Source.from_string(text, name: name)).program
  end

  # The errors of `text`, as `line:column: message`
  def check(text)
    core = parse(::File.read(::Roupe::Project::CORE), "core.roupe")
    source = parse(text, "test.roupe")
    environment = ::Roupe::Environment.new
    environment.add(core)
    environment.add(source)
    assert_equal [], environment.diagnostics.map { |diagnostic| diagnostic.to_s }
    ::Roupe::TypeChecker.check(environment, [core, source], [source]).map do |diagnostic|
      "#{diagnostic.location.start_line}:#{diagnostic.location.start_column}: #{diagnostic.message}"
    end
  end

  def assert_errors(expected, text)
    assert_equal expected, check(text)
  end

  def test_methods_and_variables
    assert_errors(["10:4: expected `Integer`, but `String`", "14:8: expected `Integer`, but `String`"], <<~ROUPE)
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
    ROUPE

    assert_errors(
      [
        "8:4: `x` is `let`, and cannot be assigned",
        "9:4: `@name` is `let`, and can be assigned only in `initialize`",
        "10:4: declare `z` with `let` or `var`",
        "11:4: `@missing` is not declared in the class",
        "12:4: `undefined_thing` is not a method of `Item`",
        "14:8: `y` is already declared"
      ],
      <<~ROUPE
        class Item
          let @name :: String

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
      ROUPE
    )
  end

  def test_nil
    assert_errors(["6:12: `size` is called on `String | nil`, which can be nil"], <<~ROUPE)
      class Item
        var @note :: String?

        def size → Integer
          if @note
            @note.size
          else
            0
          end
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
    ROUPE
  end

  def test_generics
    assert_errors(["17:4: expected `Box⟨Integer⟩`, but `Box⟨String⟩`"], <<~ROUPE)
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
    ROUPE
  end

  def test_data_and_unions
    assert_errors(["18:6: `r` is not a method of `Rect`", "22:8: `new` needs the keywords `h`"], <<~ROUPE)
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
    ROUPE
  end

  def test_case_without_else
    assert_errors(["7:4: expected `Integer`, but `nil`"], <<~ROUPE)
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
    ROUPE
  end

  def test_classes
    # `Base` does not implement `Named`
    assert_errors(["30:32: expected `Named`, but `Base`"], <<~ROUPE)
      interface Named
        abstract def name → String
      end

      module Describe
        def describe → String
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

        def name → String
          describe
        end

        def self.check → String
          named(new Square()) + named(new Base())
        end

        def self.named(item :: Named) → String
          item.name
        end
      end
    ROUPE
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
        "59:16: expected `Base`, but `Redefined`"
      ],
      <<~ROUPE
      class Base
        overridable def area(scale :: Integer) → Integer
          scale
        end

        def name → String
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

        override def to_s → String
          "square"
        end
      end

      class Bad < Base
        def area(scale :: Integer) → Integer
          scale
        end

        override def name → String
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
      ROUPE
    )
  end

  def test_implements
    assert_errors(
      ["19:2: `Missing` needs `size` of `Named`", "27:2: `name` is not compatible with `Named`: it returns `Integer`, not `String`"],
      <<~ROUPE
      interface Named
        abstract def name → String
        abstract def size(scale :: Integer) → Integer
      end

      class Good
        implements Named

        def name → String
          "good"
        end

        def size(scale :: Integer) → Integer
          scale
        end
      end

      class Missing
        implements Named

        def name → String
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
      ROUPE
    )
  end

  # Checked exceptions, the values of `break` and `next`, and escaping blocks
  def test_control
    assert_errors(
      [
        "12:4: `ParseError` can be raised: add `raises ParseError` to `undeclared`",
        "27:6: `ParseError` can be raised: add `raises ParseError` to `reraise`",
        # `ArgumentError` is not checked, but `RuntimeError` is
        "33:4: `RuntimeError` can be raised: add `raises RuntimeError` to `unchecked`",
        # A block that does not escape raises in the method
        "37:23: `ParseError` can be raised: add `raises ParseError` to `in_block`",
        "63:4: `break` is outside a loop or a block",
        "74:17: `blk` is a block that does not escape: call it, or pass it as a block",
        "85:11: `blk` does not escape, and cannot be passed to an escaping block",
        "90:12: `count` is outside an escaping block, which cannot assign it",
        "92:6: an escaping block cannot `return`",
        "94:17: `count` is outside a lambda, which cannot assign it",
        "98:9: `ParseError` can be raised in the lambda, but `λ() → Integer` does not raise it"
      ],
      <<~ROUPE
      class ParseError < StandardError
      end

      class Reader
        def parse(text :: String) → Integer
          raises ParseError
          raise new ParseError("bad") if text.empty?
          text.size
        end

        def undeclared(text :: String) → Integer
          parse(text)
        end

        def rescued(text :: String) → Integer
          begin
            parse(text)
          rescue ParseError
            0
          end
        end

        def reraise(text :: String) → Integer
          begin
            parse(text)
          rescue ParseError => e
            raise
          end
        end

        def unchecked(n :: Integer) → Integer
          raise new ArgumentError("negative") if n < 0
          raise "runtime"
        end

        def in_block(texts :: Array⟨String⟩) → Array⟨Integer⟩
          texts.map { |text| parse(text) }
        end

        def first_long(texts :: Array⟨String⟩) → String?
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
      ROUPE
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
      <<~ROUPE
      module Shop
        private data LineItem(name :: String, price :: Integer)
          def label → String
            name
          end
        end

        private type cents = Integer

        class Order
          let @items :: Array⟨LineItem⟩

          def initialize → void
            @items = [new LineItem(name: "pen", price: 100)]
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
      ROUPE
    )
  end

  # The type checker is written in Roupe, and checks itself
  def test_type_checker
    root = ::File.expand_path("..", __dir__)
    loaded = ::Roupe::Builder.new(::Roupe::Project.load(::File.join(root, "roupe.yml"))).load
    assert_equal [], loaded.diagnostics.map { |diagnostic| diagnostic.to_s }
    diagnostics = ::Roupe::TypeChecker.check(loaded.environment, loaded.programs, loaded.units.map { |unit| unit.program })
    assert_equal [], diagnostics.map { |diagnostic| diagnostic.to_s }
  end

  def test_blocks_and_collections
    assert_errors(["13:16: the type of an empty array needs an annotation: `[] :: Array⟨T⟩`"], <<~ROUPE)
      class Counter
        def counts(words :: Array⟨String⟩) → Hash⟨String, Integer⟩
          let counts = {} :: Hash⟨String, Integer⟩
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

        def pair → [String, Integer]
          ["a", 1]
        end

        def twice → Integer
          let f = ->(x :: Integer) { x * 2 }
          f.call(3)
        end
      end
    ROUPE
  end
end
