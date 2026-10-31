require_relative "test_helper"

class FormatterTest < Minitest::Test
  def format_source(text)
    ::Roupe::Formatter.format(::Roupe::Parser.parse(::Roupe::Source.from_string(text, name: "test.roupe")))
  end

  # Formats `input` into `expected`, and checks that formatting `expected` keeps it
  def assert_format(expected, input)
    assert_equal expected, format_source(input)
    assert_equal expected, format_source(expected)
  end

  # Checks that the text is already formatted
  def assert_formatted(text)
    assert_equal text, format_source(text)
  end

  def test_empty
    assert_equal "", format_source("")
    assert_equal "", format_source("\n\n")
  end

  def test_operators
    assert_format "x = 1 + 2 * 3\n", "x = 1 +  2*3"
    assert_formatted "(1 + 2) * 3\n"
    assert_formatted "a - (b - c)\n"
    assert_formatted "(a - b) - c\n"
    assert_formatted "2 ** 3 ** 4\n"
    assert_formatted "(2 ** 3) ** 4\n"
    assert_formatted "-2 ** 2\n"
    assert_formatted "-(2)\n"
    assert_format "!(a == b)\n", "not a == b"
    assert_format "(x = a) && b\n", "x = a and b"
    assert_format "a || b && c\n", "a or b && c"
    assert_formatted "x = y rescue z\n"
  end

  def test_literals
    assert_format "x = \"single\"\n", "x = 'single'"
    assert_formatted "s = \"a\\tb\#{x}\\n\"\n"
    assert_format "x = [\"a\", \"b\"]\n", "x = %w[a b]"
    assert_format "h = { a: 1, \"b\" => 2, \"c d\": 3 }\n", "h = {a: 1, \"b\" => 2, \"c d\": 3}"
    assert_formatted "h = {}\n"
    assert_formatted "r = %r{a/b}i\n"
    assert_formatted "r = /a\\/b/\n"
    assert_formatted "xs = 1..\n"
    assert_formatted "ys = (..5)\n"
    assert_formatted ":\"a b\"\n"
    assert_formatted ":\"@ivar\"\n"
    assert_format ":foo=\n", ":\"foo=\""
  end

  def test_calls
    assert_format "foo(x: x)\n", "foo x: x"
    assert_format "puts(xs.map { |x| x })\n", "puts xs.map { |x| x }"
    assert_formatted "attr_reader :id, :status\n"
    assert_formatted "raise new ArgumentError(\"bad\")\n"
    assert_formatted "foo()\n"
    assert_formatted "Integer(\"1\")\n"
    assert_formatted "x = foo&.bar\n"
    assert_formatted "a&.[](1)\n"
    assert_formatted "foo.bar&.baz[1] ||= 2\n"
    assert_format "xs.map⟨Integer⟩ { |x| x }\n", "xs.map::<Integer> { |x| x }"
    assert_format "x = new Item\n", "x = new Item()"
  end

  def test_long_lines
    assert_format(<<~ROUPE, "foo(aaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb, cccccccccccccccccccccccccccc, ddddddddddddddddddddddddd)")
      foo(
        aaaaaaaaaaaaaaaaaaaa,
        bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb,
        cccccccccccccccccccccccccccc,
        ddddddddddddddddddddddddd
      )
    ROUPE

    # The elements of a keyword hash have their own lines
    assert_format(<<~ROUPE, "x = Context.new(method_context: method_context, block_context: block_context, break_context: break_context)")
      x = Context.new(
        method_context: method_context,
        block_context: block_context,
        break_context: break_context
      )
    ROUPE

    assert_format(<<~ROUPE, "def long_method_name(argument_number_one :: String, argument_number_two :: Integer) → Hash⟨String, Integer⟩\n  1\nend")
      def long_method_name(
        argument_number_one :: String,
        argument_number_two :: Integer
      ) → Hash⟨String, Integer⟩
        1
      end
    ROUPE
  end

  # A line break in `#{ }` would be in the string, so the code in it stays in one line even if it is long
  def test_long_interpolations
    assert_formatted(<<~ROUPE)
      "λ(\#{parameters.map { |parameter| parameter.to_s }.join(", ")})\#{binding} → \#{return_type}\#{exceptions}"
    ROUPE
    assert_formatted(<<~ROUPE)
      x = "\#{xs.map { |x| x.to_s }.join(", ")} \#{aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa ? bbbbbbbbbbbbbbbbbbbbb : c}"
    ROUPE
    assert_formatted(<<~ROUPE)
      s = :"\#{foooooooooooooooooooooooooooooooooooooooooooooooooo(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbb)}"
    ROUPE
    assert_formatted(<<~ROUPE)
      r = /\#{foooooooooooooooooooooooooooooooooooooooooooooooooo(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbb)}/
    ROUPE

    # The code around the string still breaks
    assert_format(<<~ROUPE, "foo(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, \"\#{bar(bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb, cccccccccccccccccccccccccccc)}\", dddddddddddd)")
      foo(
        aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa,
        "\#{bar(bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb, cccccccccccccccccccccccccccc)}",
        dddddddddddd
      )
    ROUPE
  end

  def test_blocks
    assert_format "xs.map { |x| x * 2 }\n", "xs.map do |x| x * 2 end"
    assert_format(<<~ROUPE, "xs.each { |x|\n  puts x\n  puts x * 2\n}")
      xs.each do |x|
        puts x
        puts x * 2
      end
    ROUPE
    assert_format "z = [1, 2].map { |x| x }.sum\n", "z = [1, 2].map do |x|\n  x\nend.sum"
    assert_formatted "xs.each {}\n"
    assert_formatted "f = ->(x :: Integer) { x + 1 }\n"
    assert_formatted "dynamic { obj.send(:foo) }\n"

    # `do` in the condition of `while` would be the `do` of `while`
    assert_formatted(<<~ROUPE)
      while xs.any? { |x|
        foo(x)
        bar(x)
      }
        step
      end
    ROUPE
  end

  def test_modifiers
    assert_format "foo(1) if a\n", "if a\n  foo(1)\nend"
    assert_format "step until done?\n", "until done?\n  step\nend"
    assert_formatted "return if done?\n"
    assert_formatted "x unless c\n"
    assert_format "y = (a if b)\n", "y = (if b then a end)"

    # The body would not fit in the line
    assert_formatted(<<~ROUPE)
      if condition
        foo(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb)
      end
    ROUPE

    # Moving the body across the assignment would change what `x` is in the body
    assert_formatted "process(x) while x = queue.pop\n"
    assert_format "while x = queue.pop\n  process(x)\nend\n", "while x = queue.pop do\n  process(x)\nend"
  end

  def test_if
    assert_format "y = a ? b : c\n", "y = if a then b else c end"
    assert_format "if a\n  b\nelse\n  c\nend\n", "a ? b : c"
    assert_formatted(<<~ROUPE)
      if a
        b
      elsif c
        d
      else
        e
      end
    ROUPE
    assert_formatted(<<~ROUPE)
      unless c
        x
      else
        y
      end
    ROUPE

    # `return if` would be a modifier, so the value of `return` stays a ternary even if it is long
    assert_format(<<~ROUPE, "def foo\n  return body ? statements(body, locals, context, expected) : check_type(nil_type, expected, locals, location)\nend")
      def foo
        return body ? statements(body, locals, context, expected) : check_type(
          nil_type,
          expected,
          locals,
          location
        )
      end
    ROUPE
    assert_format(<<~ROUPE, "xs.each do |x|\n  next a ? # why\n    b : c\nend")
      xs.each do |x|
        next a ? b : c # why
      end
    ROUPE
  end

  def test_case
    assert_format(<<~ROUPE, "case s\nwhen Circle then \"circle \#{s.r}\"\nwhen Rect, Square\n  \"rect\"\n  x\nelse \"?\"\nend")
      case s
      when Circle then "circle \#{s.r}"
      when Rect, Square
        "rect"
        x
      else
        "?"
      end
    ROUPE
  end

  def test_begin
    assert_formatted(<<~ROUPE)
      begin
        foo
      rescue IOError, *errors => e
        e
      else
        1
      ensure
        bar
      end
    ROUPE
  end

  def test_assignments
    assert_formatted "a, *b, c = list\n"
    assert_format "let a, b = [1, 2]\n", "let a, b = 1, 2"
    assert_formatted "let items = [] :: Array⟨Item⟩\n"
    assert_formatted "var count = 0\n"
  end

  # A value that ends with `end` starts on the line after `=`, so that its `end` lines up with its keyword
  def test_assignments_of_conditionals
    assert_format(<<~ROUPE, "let exceptions = errors.empty? ? \"\" : \" raises \#{errors.map { |exception| exception.to_s }.join(\" | \")} and more\"")
      let exceptions =
        if errors.empty?
          ""
        else
          " raises \#{errors.map { |exception| exception.to_s }.join(" | ")} and more"
        end
    ROUPE
    assert_format "let x = a ? b : c\n", "let x = if a then b else c end"
    assert_format "x ||= a ? b : c\n", "x ||= if a then b else c end"
    assert_format "a, b = c ? [1, 2] : [3, 4]\n", "a, b = if c then [1, 2] else [3, 4] end"

    assert_format(<<~ROUPE, "x = if a then b end")
      x =
        if a
          b
        end
    ROUPE
    assert_format(<<~ROUPE, "inferred[name] = if existing.nil?\n  argument\nelsif subtype?(argument, existing)\n  existing\nelse\n  nil\nend")
      inferred[name] =
        if existing.nil?
          argument
        elsif subtype?(argument, existing)
          existing
        else
          nil
        end
    ROUPE
    assert_format(<<~ROUPE, "let name = case value\nwhen ::Integer then :Integer\nelse :Object\nend")
      let name =
        case value
        when ::Integer then :Integer
        else
          :Object
        end
    ROUPE
    assert_format(<<~ROUPE, "item.count = unless c then 1 else 2 end")
      item.count =
        unless c
          1
        else
          2
        end
    ROUPE
    assert_formatted(<<~ROUPE)
      @value =
        begin
          parse
        rescue ParseError
          nil
        end
    ROUPE
    assert_formatted(<<~ROUPE)
      x =
        if a # why
          b
        else
          c
        end
    ROUPE
    assert_format(<<~ROUPE, "foo(xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx = if aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa then bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb else c end)")
      foo(
        xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx =
          if aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
            bbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
          else
            c
          end
      )
    ROUPE
  end

  def test_blank_lines
    assert_format "x = 1\n\ny = 2\n", "\n\nx = 1\n\n\n\ny = 2\n\n"
    assert_format "class Foo\n  x\n\n  y\nend\n", "class Foo\n\n  x\n\n\n  y\n\nend"
  end

  def test_comments
    assert_formatted(<<~ROUPE)
      # leading comment
      class Box⟨out T⟩ < Base⟨T⟩ # trailing
        let @value :: T

        # before def
        def initialize(value :: T) → void
          @value = value # assign
        end
        # end of class
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      items.each do |item| # block
        # comment
        puts item
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      if a # condition
        b
      elsif c # elsif
        d
      else # else
        e
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      begin
        foo
      rescue IOError => e # rescue
        e
      end
    ROUPE

    # The comments after `else` and `ensure` stay in their clauses
    assert_formatted(<<~ROUPE)
      if a
        b
        # the end of then
      else
        # the start of else
        c
      end
    ROUPE
    assert_formatted(<<~ROUPE)
      begin
        foo
      ensure # ensure
        bar
      end
    ROUPE
    assert_formatted(<<~ROUPE)
      case x
      when 1 # one
        a
      else # else
        b
      end
    ROUPE

    assert_formatted "class Foo\n  # only a comment\nend\n"
    assert_format "x = 1 # one\n", "x = 1          # one"
  end

  def test_comments_in_lists
    assert_format(<<~ROUPE, "foo(1, # one\n    2)")
      foo(
        1, # one
        2
      )
    ROUPE

    assert_format(<<~ROUPE, "a = [\n  1, # one\n  # before two\n  2,\n  # at the end\n]")
      a = [
        1, # one
        # before two
        2
        # at the end
      ]
    ROUPE

    assert_formatted(<<~ROUPE)
      h = {
        # leading
        a: 1, # one
        b: 2
      }
    ROUPE

    assert_formatted(<<~ROUPE)
      x = Context.new(
        method_context: method_context,
        self_type: self_type, # steep:ignore ArgumentTypeMismatch
        type_env: type_env
      )
    ROUPE

    assert_format(<<~ROUPE, "def foo(a, # the first\n        b :: Integer) → Integer # header\n  a\nend")
      def foo(
        a, # the first
        b :: Integer
      ) → Integer # header
        a
      end
    ROUPE

    assert_format(<<~ROUPE, "data Point(x :: Integer, # x\n  y :: Integer) # header\nend")
      data Point(
        x :: Integer, # x
        y :: Integer
      ) # header
      end
    ROUPE
  end

  def test_def
    assert_format(<<~ROUPE, "private overridable def add⟨U⟩(sku :: String, count = 1 :: Integer, *tags :: Array<String>, note: nil :: String?, key: :: Symbol, **opts :: Hash<Symbol, String>, escaping &blk :: ^() -> void) -> Integer\n  raises Errno::ENOENT, ParseError\n  count\nend")
      private overridable def add⟨U⟩(
        sku :: String,
        count = 1 :: Integer,
        *tags :: Array⟨String⟩,
        note: nil :: String?,
        key: :: Symbol,
        **opts :: Hash⟨Symbol, String⟩,
        escaping &blk :: λ() → void
      ) → Integer
        raises Errno::ENOENT, ParseError
        count
      end
    ROUPE

    assert_format "def foo → Integer\n  1\nend\n", "def foo() -> Integer\n  1\nend"
    assert_format "def foo\n  1\nend\n", "def foo = 1"
    assert_formatted "def self.parse(source :: String) → unknown\nend\n"
    assert_formatted "def map⟨U⟩(&blk :: λ(T) → U) → Box⟨U⟩\n  new Box(yield(@value))\nend\n"
  end

  def test_declarations
    assert_formatted(<<~ROUPE)
      module Shop
        self :: Base
        mix Enumerable⟨Item⟩
        mix prepend: Logging
        import Shop::Base::{Item, Order as O}
        import Shop::Item
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      interface Each⟨T⟩
        abstract def each(&blk :: λ(T) → void) → void
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      extension Array⟨T⟩ where T < Comparable⟨T⟩
        implements Sortable⟨T⟩
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      data Point(x :: Integer, private y :: Integer)
        private new
        def sum → Integer
          x + y
        end
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      class Order
        let @id :: Integer
        var @note :: String?
        VERSION :: String
      end
    ROUPE
  end

  def test_extern
    assert_format(<<~ROUPE, "extern \"json\"\n  module JSON\n    def self.parse(source :: String) -> unknown\n      raises ParserError\n    pure def size -> Integer\n  end\nend")
      extern "json"
        module JSON
          def self.parse(source :: String) → unknown
            raises ParserError
          pure def size → Integer
        end
      end
    ROUPE

    assert_formatted(<<~ROUPE)
      extern class Array⟨T⟩
        def first → T?
      end
    ROUPE
  end

  def test_type_aliases
    assert_format "type shape = Circle | Rect\n", "type shape =\n  Circle\n  | Rect"
    long = (1..10).map { |index| "LongNodeName#{index}" }
    assert_format "type node =\n  #{long.join("\n  | ")}\n", "type node = #{long.join(" | ")}"
  end

  def test_types
    assert_format "type pair⟨A, B⟩ = [A, B] | { first: A, second: B }\n", "type pair<A, B> = [A, B] | { first: A, second: B }"
    assert_format "type f = (λ(A) [self: B] → void raises E) | nil\n", "type f = ^(A) [self: B] -> void raises E | nil"
    assert_formatted "type g = λ() → A | B\n"
    assert_formatted "type h = (A | B)?\n"
    assert_formatted "type t = ::Shop::Order | :paid | \"a\" | -1 | true | bool | void | unknown | self | instance\n"
    assert_formatted "xs.each { |x :: (A | B)| x }\n"
  end

  # Formatting the memo's example keeps it, except the alignment of the comments and a short block
  def test_example
    assert_formatted(<<~ROUPE)
      class Inventory
        var @stock :: Hash⟨String, Integer⟩

        def initialize(stock = {} :: Hash⟨String, Integer⟩) → void
          @stock = stock
        end

        def add(sku :: String, count :: Integer, note: nil :: String?) → Integer
          let current = @stock.fetch(sku, 0)
          @stock[sku] = current + count
        end

        def each_low_stock(threshold: 5 :: Integer, &blk :: λ(String, Integer) → void) → void
          @stock.each { |sku, count| yield sku, count if count < threshold }
        end

        private def normalize(sku :: String) → String
          sku.strip.upcase
        end
      end
    ROUPE
  end

  # The syntax tree without the locations
  def shape(value)
    case value
    when ::Roupe::Location
      nil
    when ::Array
      value.map { |element| shape(element) }
    when ::Data
      [value.class, value.to_h.transform_values { |element| shape(element) }]
    else
      value
    end
  end

  # Formatting the Roupe files of the repository keeps their trees and their comments, and formatting again keeps it
  def test_sources
    root = ::File.expand_path("..", __dir__)
    paths = ::Dir.glob(["src/**/*.roupe", "extern/**/*.roupe", "lib/**/*.roupe"], base: root).sort
    refute_empty paths
    paths.each do |path|
      original = ::Roupe::Parser.parse(::Roupe::Source.from_string(::File.read(::File.join(root, path)), name: path))
      formatted = ::Roupe::Formatter.format(original)
      result = ::Roupe::Parser.parse(::Roupe::Source.from_string(formatted, name: path))
      assert_equal shape(original.program), shape(result.program), path
      assert_equal original.comments.map { |comment| comment.text }, result.comments.map { |comment| comment.text }, path
      assert_equal formatted, ::Roupe::Formatter.format(result), path
    end
  end
end
