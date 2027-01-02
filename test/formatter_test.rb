require_relative "test_helper"

class FormatterTest < Minitest::Test
  def format_source(text)
    ::Parfe::Formatter.format(::Parfe::Parser.parse(::Parfe::Source.from_string(text, name: "test.parfe")))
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

  # The body of a heredoc is indented under the line where it is, and printed after that line
  def test_heredocs
    assert_format(<<~'EXPECTED', <<~'INPUT')
      def greet(name)
        puts <<~EOS
          Hello, #{name}!
            "Indented" \t\\ \#{not}
        EOS
        x = [<<~'A', <<~B.strip] # two
          raw \t #{a}

        A
          b
        B
        foo(
          <<~EOS,
            in a call
          EOS
          aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
        )

        x
      end
    EXPECTED
      def greet(name)
          puts <<~"EOS"
        Hello, #{name}!
          "Indented" \t\\ \#{not}
        EOS
        x = [<<~'A', <<~B.strip] # two
      raw \t #{a}

      A
      b
      B
        foo(<<~EOS, aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa)
                in a call
              EOS

        x
      end
    INPUT
    # A line that would be read as indentation or as the end starts with an escape, and a body of spaces is not indented
    assert_format("x = <<~EOS\n  \\s a\n   b\nEOS\n", "x = <<~EOS\n    \\s a\n    \\x20b\n EOS\n")
    assert_format("x = <<~EOS\n  \\u{45}OS\nEOS\n", "x = <<~EOS\n\\x45OS\nEOS\n")
    assert_formatted("x = <<~EOS\n   \nEOS\n")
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
    assert_format(<<~PARFE, "foo(aaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb, cccccccccccccccccccccccccccc, ddddddddddddddddddddddddd)")
      foo(
        aaaaaaaaaaaaaaaaaaaa,
        bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb,
        cccccccccccccccccccccccccccc,
        ddddddddddddddddddddddddd
      )
    PARFE

    # The elements of a keyword hash have their own lines
    assert_format(<<~PARFE, "x = Context.new(method_context: method_context, block_context: block_context, break_context: break_context)")
      x = Context.new(
        method_context: method_context,
        block_context: block_context,
        break_context: break_context
      )
    PARFE

    assert_format(<<~PARFE, "def long_method_name(argument_number_one :: String, argument_number_two :: Integer) → Hash⟨String, Integer⟩\n  1\nend")
      def long_method_name(
        argument_number_one :: String,
        argument_number_two :: Integer
      ) → Hash⟨String, Integer⟩
        1
      end
    PARFE
  end

  def test_blocks
    assert_format "xs.map { |x| x * 2 }\n", "xs.map do |x| x * 2 end"
    assert_format(<<~PARFE, "xs.each { |x|\n  puts x\n  puts x * 2\n}")
      xs.each do |x|
        puts x
        puts x * 2
      end
    PARFE
    assert_format "z = [1, 2].map { |x| x }.sum\n", "z = [1, 2].map do |x|\n  x\nend.sum"
    assert_formatted "xs.each {}\n"
    assert_formatted "f = ->(x :: Integer) { x + 1 }\n"
    assert_formatted "r = ractor [n, xs] { n + xs.size }\n"
    assert_format "r = ractor [] { 1 }\n", "r = ractor [ ] do 1 end"
    assert_format "r = ractor [n, xs] { 1 }\n", "r = ractor [\n  n,\n  xs\n] { 1 }"
    assert_formatted(<<~PARFE)
      r = ractor [n] do
        puts n
        n + 1
      end
    PARFE

    # `do` in the condition of `while` would be the `do` of `while`
    assert_formatted(<<~PARFE)
      while xs.any? { |x|
        foo(x)
        bar(x)
      }
        step
      end
    PARFE
  end

  def test_modifiers
    assert_format "foo(1) if a\n", "if a\n  foo(1)\nend"
    assert_format "step until done?\n", "until done?\n  step\nend"
    assert_formatted "return if done?\n"
    assert_formatted "x unless c\n"
    assert_format "y = (a if b)\n", "y = (if b then a end)"

    # The body would not fit in the line
    assert_formatted(<<~PARFE)
      if condition
        foo(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb)
      end
    PARFE

    # Moving the body across the assignment would change what `x` is in the body
    assert_formatted "process(x) while x = queue.pop\n"
    assert_format "while x = queue.pop\n  process(x)\nend\n", "while x = queue.pop do\n  process(x)\nend"
  end

  def test_if
    assert_format "y = a ? b : c\n", "y = if a then b else c end"
    assert_format "if a\n  b\nelse\n  c\nend\n", "a ? b : c"
    assert_formatted(<<~PARFE)
      if a
        b
      elsif c
        d
      else
        e
      end
    PARFE
    assert_formatted(<<~PARFE)
      unless c
        x
      else
        y
      end
    PARFE
  end

  def test_case
    assert_format(<<~PARFE, "case s\nwhen Circle then \"circle \#{s.r}\"\nwhen Rect, Square\n  \"rect\"\n  x\nelse \"?\"\nend")
      case s
      when Circle then "circle \#{s.r}"
      when Rect, Square
        "rect"
        x
      else
        "?"
      end
    PARFE
  end

  def test_begin
    assert_formatted(<<~PARFE)
      begin
        foo
      rescue IOError, *errors => e
        e
      else
        1
      ensure
        bar
      end
    PARFE
  end

  def test_assignments
    assert_formatted "a, *b, c = list\n"
    assert_format "let a, b = [1, 2]\n", "let a, b = 1, 2"
    assert_formatted "let items = [] :: Array⟨Item⟩\n"
    assert_formatted "var count = 0\n"
  end

  def test_blank_lines
    assert_format "x = 1\n\ny = 2\n", "\n\nx = 1\n\n\n\ny = 2\n\n"
    assert_format "class Foo\n  x\n\n  y\nend\n", "class Foo\n\n  x\n\n\n  y\n\nend"
  end

  def test_comments
    assert_formatted(<<~PARFE)
      # leading comment
      class Box⟨out T⟩ < Base⟨T⟩ # trailing
        let @value :: T

        # before def
        def initialize(value :: T) → void
          @value = value # assign
        end
        # end of class
      end
    PARFE

    assert_formatted(<<~PARFE)
      items.each do |item| # block
        # comment
        puts item
      end
    PARFE

    assert_formatted(<<~PARFE)
      if a # condition
        b
      elsif c # elsif
        d
      else # else
        e
      end
    PARFE

    assert_formatted(<<~PARFE)
      begin
        foo
      rescue IOError => e # rescue
        e
      end
    PARFE

    # The comments after `else` and `ensure` stay in their clauses
    assert_formatted(<<~PARFE)
      if a
        b
        # the end of then
      else
        # the start of else
        c
      end
    PARFE
    assert_formatted(<<~PARFE)
      begin
        foo
      ensure # ensure
        bar
      end
    PARFE
    assert_formatted(<<~PARFE)
      case x
      when 1 # one
        a
      else # else
        b
      end
    PARFE

    assert_formatted "class Foo\n  # only a comment\nend\n"
    assert_format "x = 1 # one\n", "x = 1          # one"
  end

  def test_comments_in_lists
    assert_format(<<~PARFE, "foo(1, # one\n    2)")
      foo(
        1, # one
        2
      )
    PARFE

    assert_format(<<~PARFE, "a = [\n  1, # one\n  # before two\n  2,\n  # at the end\n]")
      a = [
        1, # one
        # before two
        2
        # at the end
      ]
    PARFE

    assert_formatted(<<~PARFE)
      h = {
        # leading
        a: 1, # one
        b: 2
      }
    PARFE

    assert_formatted(<<~PARFE)
      x = Context.new(
        method_context: method_context,
        self_type: self_type, # steep:ignore ArgumentTypeMismatch
        type_env: type_env
      )
    PARFE

    assert_format(<<~PARFE, "def foo(a, # the first\n        b :: Integer) → Integer # header\n  a\nend")
      def foo(
        a, # the first
        b :: Integer
      ) → Integer # header
        a
      end
    PARFE

    assert_format(<<~PARFE, "data Point(x :: Integer, # x\n  y :: Integer) # header\nend")
      data Point(
        x :: Integer, # x
        y :: Integer
      ) # header
      end
    PARFE
  end

  def test_def
    assert_format(<<~PARFE, "private overridable def add⟨U⟩(sku :: String, count = 1 :: Integer, *tags :: Array<String>, note: nil :: String?, key: :: Symbol, **opts :: Hash<Symbol, String>, escaping &blk :: ^() -> void) -> Integer\n  raises Errno::ENOENT, ParseError\n  count\nend")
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
    PARFE

    assert_format "def foo → Integer\n  1\nend\n", "def foo() -> Integer\n  1\nend"
    assert_format "def foo\n  1\nend\n", "def foo = 1"
    assert_formatted "def self.parse(source :: String) → unknown\nend\n"
    assert_formatted "def map⟨U⟩(&blk :: λ(T) → U) → Box⟨U⟩\n  new Box(yield(@value))\nend\n"
  end

  def test_declarations
    assert_formatted("unchecked class Bug < StandardError\nend\n")
    assert_formatted(<<~PARFE)
      module Shop
        self :: Base
        mix Enumerable⟨Item⟩
        mix prepend: Logging
        import Shop::Base::{Item, Order as O}
        import Shop::Item
      end
    PARFE

    assert_formatted(<<~PARFE)
      interface Each⟨T⟩
        abstract def each(&blk :: λ(T) → void) → void
      end
    PARFE

    assert_formatted(<<~PARFE)
      data Point(x :: Integer, private y :: Integer)
        private new
        def sum → Integer
          x + y
        end
      end
    PARFE

    assert_formatted(<<~PARFE)
      class Order
        let @id :: Integer
        var @note :: String?
        VERSION :: String
      end
    PARFE
  end

  def test_extern
    assert_format(<<~PARFE, "extern \"json\"\n  module JSON\n    def self.parse(source :: String) -> unknown\n      raises ParserError\n    def size -> Integer\n  end\nend")
      extern "json"
        module JSON
          def self.parse(source :: String) → unknown
            raises ParserError
          def size → Integer
        end
      end
    PARFE

    assert_formatted(<<~PARFE)
      extern class Array⟨T⟩
        def first → T?
      end
    PARFE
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
    assert_formatted "type cents = { n :: Integer where n ≥ 0 }\n"
    assert_formatted "type names = frozen Array⟨Symbol⟩\n"
    assert_format "type t = :\"a b\" | :c | :\"日本語\"\n", "type t = :'a b' | :\"c\" | :'日本語'"
    # A union in a difference is in parentheses, and so is a difference in a union
    assert_format "type t = (A | B) ∖ (B | nil) ∖ :x\n", "type t = A | B \\ B | nil ∖ :x\n"
    assert_format "type t = A ∖ (B ∖ C)\n", "type t = A ∖ (B \\ C)\n"
    assert_formatted "type t = (A ∖ B) | C\n"
    assert_formatted "type t = Array⟨(ty ∖ Union)?⟩\n"
    assert_formatted "xs.each { |x :: A ∖ (B | C)| x }\n"
    assert_formatted "class A\n  var @balance :: Integer where @balance ≥ 0\nend\n"
    assert_formatted "data Item(price :: Integer where price ≥ 0, name :: String)\nend\n"
    assert_format(
      "data Locals(\n  taken = [] :: Array⟨Symbol⟩,\n  depth = 0 :: Integer where depth ≥ 0,\n  table = { a: [1] } :: Hash⟨Symbol, Array⟨Integer⟩⟩\n)\nend\n",
      "data Locals(taken=[] :: Array⟨Symbol⟩, depth =\n  0 :: Integer where depth ≥ 0, table = {a: [1]} :: Hash⟨Symbol, Array⟨Integer⟩⟩)\nend\n"
    )
  end

  def test_contracts
    # The keywords of the clauses are aligned, and an empty line before the body is kept
    assert_format(<<~PARFE, <<~INPUT)
      def withdraw(amount :: Integer) → Integer
        requires amount > 0 ∧ amount ≤ @balance
        modifies @balance, from.@balance
        raises   InsufficientFunds ensures @balance′ = @balance
        ensures  @balance′ = @balance - amount
        ensures  result = @balance′

        @balance -= amount
      end
    PARFE
      def withdraw(amount :: Integer) -> Integer
        requires amount > 0 && amount <= @balance
        modifies @balance, from.@balance
        raises InsufficientFunds ensures @balance' == @balance
        ensures @balance' == @balance - amount
        ensures result == @balance'

        @balance -= amount
      end
    INPUT
    assert_formatted(<<~PARFE)
      abstract def foo → Integer # a
        # b
        ensures result > 0 # c
      def bar → void
        begin
          x
        rescue
          y
        end
      end
    PARFE
    assert_formatted(<<~PARFE)
      def foo → void
        requires x
        x
      rescue
        y
      end
    PARFE
    assert_format(<<~PARFE, <<~INPUT)
      def add(item :: Integer) → void
        ensures items′ = items + [item, 1]
        ensures [item][0] = item ∧ [] ≠ [item] ∧ item ∈ [item]
      end
    PARFE
      def add(item :: Integer) → void
        ensures items′ = items + [ item,1 ]
        ensures [item][0] = item ∧ [  ] ≠ [
          item
        ] ∧ item ∈ [item]
      end
    INPUT
    assert_format(<<~PARFE, <<~INPUT)
      import Ledger::{Entry, signed as amount_of}

      measure signed(entry :: Entry, sign :: Integer) → Integer ≜ if sign > 0 then entry.amount else 0

      measure limit → Integer ≜ 100

      measure long_name_of_a_measure(first_parameter :: Integer, second_parameter :: Integer) → Integer ≜
        if first_parameter > second_parameter then first_parameter else second_parameter
    PARFE
      import Ledger::{Entry,signed as amount_of}

      measure signed(entry  ::  Entry,sign :: Integer) → Integer ≜
        if sign > 0 then entry.amount else 0

      measure limit  →  Integer  ≜  100

      measure long_name_of_a_measure(first_parameter :: Integer, second_parameter :: Integer) → Integer ≜ if first_parameter > second_parameter then first_parameter else second_parameter
    INPUT
    assert_format(<<~PARFE, <<~INPUT)
      class Cart
        model items :: Array⟨String⟩
        model items = @items
        model keys = @values->keys

        def move(cart :: Cart) → void
          modifies items, cart->state
        end
      end
    PARFE
      class Cart
        model  items  ::  Array⟨String⟩
        model items=@items
        model keys=@values->keys

        def move(cart :: Cart) → void
          modifies items,cart->state
        end
      end
    INPUT
    assert_format(<<~PARFE, <<~INPUT)
      class Account
        invariant @balance ≥ 0

        def run → void
          while i > 0
            invariant i ≥ 0
            decreases i
            i -= 1
          end
          assert i = 0
          check! @balance ≥ 0 if i == 0
        end
      end
    PARFE
      class Account
        invariant @balance >= 0

        def run → void
          while i > 0
            invariant i >= 0
            decreases i
            i -= 1
          end
          assert i == 0
          check! @balance >= 0 if i == 0
        end
      end
    INPUT
  end

  def test_ownership
    assert_formatted(<<~PARFE)
      class Definitions
        let @classes :: Hash⟨Symbol, own ClassDefinition⟩

        def first → view ClassDefinition?
          modifies @cart.@state, cart.@state, cart
        end

        def reset → void
          modifies self, cart
          ensures  count′ = 0
        end

        def count → Integer
          1
        end

        def replace(items :: unique Array⟨Integer⟩) → unique Array⟨Integer⟩
          items
        end
      end
    PARFE
  end

  # An `if` right after `return` would be its modifier
  def test_ternaries_of_jumps
    assert_formatted "return a ? b : c\n"
    name = "x" * 40
    assert_format <<~PARFE, "return #{name}a ? #{name}b : #{name}c\n"
      return (if #{name}a
        #{name}b
      else
        #{name}c
      end)
    PARFE
    assert_formatted <<~PARFE
      let y = if #{name}a
        #{name}b
      else
        #{name}c
      end
    PARFE
  end

  def test_formulas
    assert_format "assert a ⇔ b ⇒ c ⇒ d\n", "assert a <==> b ==> c ==> d"
    assert_formatted "assert (a ⇒ b) ⇒ c\n"
    assert_formatted "assert (a ⇔ b) ⇔ c\n"
    assert_format "assert ¬(x = nil) ∧ ¬¬y ∨ ¬z\n", "assert !x == nil && !!y || !z"
    assert_formatted "assert a ∧ (b ∨ c)\n"
    assert_formatted "assert 0 ≤ i < n ∧ -(a + b) * c = -1 ∧ a - (b - c) = 0\n"
    assert_format "assert x ∉ s ∪ t ∩ ∅ ∧ s ⊆ t\n", "assert x not in s union t inter ∅ && s subset t"
    assert_formatted "assert x is Shape::Circle ∧ xs[i].paid? ∧ sorted(xs, a) ∧ @items.size′ = :paid\n"
    # A prime ends a term, so a receiver with one keeps its parentheses
    assert_formatted "assert (entries′)[key] = (items′).size ∧ (entries′)[key].name = :paid\n"
    assert_format "assert ∀ i ∈ 0...xs.size, s ∈ shapes. xs[i] ≥ 0\n", "assert forall i in 0...xs.size, s in shapes. xs[i] >= 0"
    assert_format "assert ⟦price <= limit⟧ ∧ ⟦xs.size⟧ = 1\n", "assert [| price <= limit |] && [|xs.size|] == 1"
    assert_formatted "assert (if x = nil then 0 else x + 1) > 0 ∧ (let y = x in y > 0)\n"
    assert_formatted "assert a ∧ (∃ i ∈ 1..n. i = 2)\n"
    assert_format "assert x = :\"a b\" ∨ x = :c ∨ x = :\"日本語\"\n", "assert x = :'a b' ∨ x = :\"c\" ∨ x = :'日本語'"
    # `′` ends a term, so what is read of the state after it is after parentheses
    assert_format "assert (values′)[key] = (keys′).size ∧ keys.size′ = 1\n", "assert (values')[key] == (keys').size && (keys.size)' == 1"
    assert_format "assert total = (Σ x ∈ s + [a], y ∈ x. if y > 0 then y else -y)\n", "assert total == Σ x in s + [a], y in x. (if y > 0 then y else -y)"
    assert_formatted "assert (Σ x ∈ s. x) + 1 = -(Σ x ∈ s. 2 * x)\n"
    assert_format "assert [x + 1 | x ∈ s + [a]] = [(if y > 0 then y else -y) | y ∈ t]\n", "assert [ x+1|x in s + [a] ] == [(if y > 0 then y else -y) | y in t]"
    assert_formatted "assert [line(entry) | entry ∈ entries].size = (Σ x ∈ [y * 2 | y ∈ s]. x)\n"
    assert_format "assert {k => v + 1 | k => v ∈ m + {a => 1}} = {k => (if k = a then 1 else 2) | k :: Symbol ∈ s}\n", "assert {k=>v + 1|k=>v in m + {a => 1}} == { k => (if k == a then 1 else 2) | k :: Symbol in s }"
    assert_format "assert ∀ x :: Integer ∈ s, y :: Circle | Rect ∈ t. x > 0\n", "assert forall x ::  Integer in s, y :: Circle|Rect in t. x > 0"
    assert_formatted "assert (Σ entry :: Entry ∈ entries. entry.amount) = [x | x :: frozen Array⟨AST::node?⟩ ∈ s].size\n"
    assert_formatted "assert x = \"a\" ∧ y = false ∧ self ≠ nil\n"
    # A long formula breaks after the operators
    assert_format(<<~PARFE, "assert some_long_predicate_name(x) && another_long_predicate_name(x, x) && yet_another_one(x) && the_last(x)")
      assert some_long_predicate_name(x) ∧
        another_long_predicate_name(x, x) ∧
        yet_another_one(x) ∧
        the_last(x)
    PARFE
    assert_formatted(<<~PARFE)
      assert ∀ i ∈ 0...xs.size.
        ∃ j ∈ 0...xs.size. some_long_predicate_name(xs[i], xs[j]) ∧ another_long_predicate_name(xs[j])
    PARFE
    assert_formatted(<<~PARFE)
      measure signed_sum(entries :: seq⟨Entry⟩) → Integer ≜
        Σ entry ∈ entries. if entry.kind = :deposit then entry.amount else -entry.amount
    PARFE
  end

  # Formatting the memo's example keeps it, except the alignment of the comments and a short block
  def test_example
    assert_formatted(<<~PARFE)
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
    PARFE
  end

  def test_raises_when
    assert_format(<<~PARFE, <<~INPUT)
      class Account
        def withdraw(amount :: Integer, memo :: String) → void
          modifies entries
          raises   Overdraft when amount > balance
          ensures  entries′ = entries + [Entry(:withdrawal, amount, memo)]
          @entries << new Entry(kind: :withdrawal, amount: amount, memo: memo)
        end

        def close(amount :: Integer) → void
          raises Overdraft, Closed when amount > balance ∧ closed
          raises Other
          raises Third ensures balance′ = balance
          @closed = true
        end
      end
    PARFE
      class Account
        def withdraw(amount :: Integer, memo :: String) → void
          modifies entries
          raises Overdraft   when   amount>balance
          ensures entries′ = entries + [Entry(:withdrawal, amount, memo)]
          @entries << new Entry(kind: :withdrawal, amount: amount, memo: memo)
        end

        def close(amount :: Integer) → void
          raises Overdraft, Closed when amount > balance ∧
            closed
          raises Other
          raises Third ensures balance′ = balance
          @closed = true
        end
      end
    INPUT
  end

  def test_model_data
    assert_format(<<~PARFE, <<~INPUT)
      module Shop
        # The types of the names
        model data subst(types :: map⟨Symbol, Integer⟩, size :: Integer?) # Not in the Ruby

        model data pair⟨A, B⟩(left :: A, right :: B)

        model data place_of_the_reader(
          rows :: seq⟨seq⟨text⟩⟩, # The rows before
          row :: seq⟨text⟩
        )

        class Table
          model data unit()

          model types :: map⟨Symbol, Integer⟩
        end

        measure one → subst ≜ subst({}, pair⟨Integer, Symbol⟩(1, :x).left)
      end
    PARFE
      module Shop
        # The types of the names
        model   data subst( types :: map⟨Symbol,Integer⟩,size  ::  Integer? ) # Not in the Ruby

        model data pair⟨A,B⟩(
          left :: A, right :: B)

        model data place_of_the_reader(rows :: seq⟨seq⟨text⟩⟩, # The rows before
          row :: seq⟨text⟩)

        class Table
          model data unit( )

          model types :: map⟨Symbol, Integer⟩
        end

        measure one → subst ≜ subst({}, pair⟨Integer,Symbol⟩( 1, :x ).left)
      end
    INPUT
  end

  def test_data_values
    assert_format(<<~PARFE, <<~INPUT)
      module Ledger
        measure opening(memo :: String) → Entry ≜ Entry(:deposit, 0, memo)

        class Account
          def deposit(amount :: amount, memo :: String) → void
            modifies entries
            ensures  entries′ = entries + [Entry(:deposit, amount, memo)]
            @entries << new Entry(kind: :deposit, amount: amount, memo: memo)
          end

          def pair → Pair⟨Integer, Symbol⟩
            ensures result = ::Ledger::Pair⟨Integer, Symbol⟩(1, :x) ∧ Unit() = Unit()
            ensures Wrapped(Entry(:deposit, 1, memo), [Entry(:deposit, 2, memo)]).entry.amount = 1
            @pair
          end

          def last → Entry ≜
              Entry(
                :deposit,
                a_long_name_of_an_amount_of_the_entry,
                a_long_name_of_a_memo_of_the_entry_that_is_written
              )
            @last
          end
        end
      end
    PARFE
      module Ledger
        measure opening(memo :: String) → Entry ≜ Entry( :deposit , 0,memo )

        class Account
          def deposit(amount :: amount, memo :: String) → void
            modifies entries
            ensures entries′ = entries + [ Entry(:deposit, amount, memo) ]
            @entries << new Entry(kind: :deposit, amount: amount, memo: memo)
          end

          def pair → Pair⟨Integer, Symbol⟩
            ensures result = ::Ledger::Pair⟨Integer,Symbol⟩(1,:x) ∧ Unit( ) = Unit()
            ensures Wrapped(Entry(:deposit, 1, memo), [Entry(:deposit, 2, memo)]).entry.amount = 1
            @pair
          end

          def last → Entry ≜ Entry(:deposit, a_long_name_of_an_amount_of_the_entry, a_long_name_of_a_memo_of_the_entry_that_is_written)
            @last
          end
        end
      end
    INPUT
  end

  # A method that is written by its formula has an empty body in an implementation
  def test_methods_written_by_their_formulas
    assert_format(<<~PARFE, <<~INPUT)
      module Trees
        def self.depth(t :: tree) → Integer ≜ if t is Leaf then 1 else Trees.depth(t.left) + 1
          decreases t
        end

        def self.one → Integer ≜ 1
          # A comment
        end
      end
    PARFE
      module Trees
        def self.depth(t :: tree) → Integer ≜
          if t is Leaf then 1 else Trees.depth( t.left )+1
          decreases   t

        end

        def self.one → Integer ≜ 1
          # A comment
        end
      end
    INPUT
  end

  def test_methods_with_formulas
    assert_format(<<~PARFE, <<~INPUT)
      class Account
        def balance → Integer ≜ signed_sum(entries)
          @balance
        end

        def covers?(amount :: Integer) → bool ≜ amount ≤ balance
          requires amount > 0
          amount <= @balance
        end

        def larger_of_the_two(first_parameter :: Integer, second :: Integer) → Integer ≜
            if first_parameter > second then first_parameter else second
          [first_parameter, second].max
        end

        private def first → Entry? ≜ if entries.size > 0 then entries[0] else nil # the oldest
          @entries.first
        end

        def total → Integer ≜ Σ entry ∈ entries. signed(entry)
          @balance
        end
      end
    PARFE
      class Account
        def balance  →  Integer  ≜  signed_sum( entries )
          @balance
        end

        def covers?(amount :: Integer) → bool ≜
          amount ≤ balance
          requires amount > 0
          amount <= @balance
        end

        def larger_of_the_two(first_parameter :: Integer, second :: Integer) → Integer ≜ if first_parameter > second then first_parameter else second
          [first_parameter, second].max
        end

        private def first → Entry? ≜ if entries.size > 0 then entries[0] else nil # the oldest
          @entries.first
        end

        def total → Integer ≜ (Σ entry ∈ entries. signed(entry))
          @balance
        end
      end
    INPUT
  end

  def test_constraints
    assert_format(<<~PARFE, <<~INPUT)
      class Journal
        model lines :: seq⟨Integer⟩

        invariant lines.size ≥ 0
        constraint lines ⊑ lines′ ∧ (lines + [1] ⊑ lines′ ∨ lines′ = lines)
      end
    PARFE
      class Journal
        model lines :: seq⟨Integer⟩

        invariant   lines.size >= 0
        constraint  lines ⊑ lines′ && ((lines + [1]) ⊑ lines′ || lines′ == lines)
      end
    INPUT
  end

  # `diverges` is a clause of one word, which the others are aligned with
  def test_decreases_trusted
    assert_format(<<~PARFE, <<~INPUT)
      class Parser
        def parse(n :: Integer) → Integer
          requires  n ≥ 0
          decreases trusted
          var i = 0
          while i != n
            invariant i ≥ 0
            decreases trusted
            i += 1
          end
          parse(i)
        end
      end
    PARFE
      class Parser
        def parse(n :: Integer) → Integer
          requires n ≥ 0
            decreases    trusted
          var i = 0
          while i != n
            invariant i ≥ 0
              decreases trusted
            i += 1
          end
          parse(i)
        end
      end
    INPUT
  end

  def test_diverges
    assert_format(<<~PARFE, <<~INPUT)
      class Server
        def self.serve(port :: Integer) → void
          requires port > 0
          diverges
          while true
            puts port
            print port
          end
        end
      end
    PARFE
      class Server
        def self.serve(port :: Integer) → void
          requires port > 0
            diverges
          while true
            puts port
            print port
          end
        end
      end
    INPUT
  end

  # `blk keeps self` begins with the name of the block, and is not padded with the keywords of the other clauses
  def test_keeps
    assert_format(<<~PARFE, <<~INPUT)
      class Bag
        def visit(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk keeps self, xs
          requires xs.size > 0
          xs.each { |x| yield x }
        end
      end
    PARFE
      class Bag
        def visit(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk   keeps self,
            xs
          requires xs.size > 0
          xs.each { |x| yield x }
        end
      end
    INPUT
  end

  # `blk leaves ensures φ` begins with the name of the block, as `blk keeps self` does
  def test_leaves
    assert_format(<<~PARFE, <<~INPUT)
      class Bag
        def visit(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk leaves ensures xs.size′ = xs.size ∧ (∀ x ∈ xs->elements. x > 0)
          requires xs.size > 0
          xs.each { |x| yield x }
        end
      end
    PARFE
      class Bag
        def visit(xs :: Array⟨Integer⟩, &blk :: λ(Integer) → void) → void
          blk   leaves   ensures xs.size′ = xs.size  ∧
            (∀ x ∈ xs->elements. x > 0)
          requires xs.size > 0
          xs.each { |x| yield x }
        end
      end
    INPUT
  end

  # `blk takes elements` begins with the name of the block too
  def test_takes
    assert_format(<<~PARFE, <<~INPUT)
      extern
        class Bag⟨T⟩
          def each_with_object⟨U⟩(object :: U, items :: Array⟨T⟩, &blk :: λ(T, U) → void) → U
            blk keeps items
            blk takes items->elements, object
            ensures result = object
        end
      end
    PARFE
      extern
        class Bag⟨T⟩
          def each_with_object⟨U⟩(object :: U, items :: Array⟨T⟩, &blk :: λ(T, U) → void) → U
            blk keeps items
            blk   takes items->elements,
              object
            ensures result = object
        end
      end
    INPUT
  end

  def test_calls_clauses
    assert_format(<<~PARFE, <<~INPUT)
      extern
        class Bag⟨T⟩
          model elements :: seq⟨T⟩

          def joined(other :: Bag⟨T⟩) → String
            calls to_s, == of elements
            calls hash of other->elements
            requires other ≠ self
          def walk → void
            calls succ, <=> of T
            calls == of other with to_str
            calls inspect of Array⟨T⟩?
        end
      end
    PARFE
      extern
        class Bag⟨T⟩
          model elements :: seq⟨T⟩

          def joined(other :: Bag⟨T⟩) → String
            calls   to_s ,  == of  elements
            calls  hash  of other->elements
            requires other ≠ self
          def walk → void
            calls succ,<=> of   T
            calls == of  other   with  to_str
            calls inspect of Array⟨T⟩ ?
        end
      end
    INPUT
  end

  # `decreases` of a measure is in the line after its term
  def test_decreases_of_measures
    assert_formatted "measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n\n  decreases n\n"
    assert_format(<<~PARFE, <<~INPUT)
      module Steps
        measure steps(a :: Integer, b :: Integer) → Integer ≜
          if a ≤ 0 then b else if b ≤ 0 then steps(a - 1, 3) else steps(a, b - 1) + 1
          decreases a, b

        # The number of the elements
        measure count(s :: seq⟨Integer⟩) → Integer ≜ if s = [] then 0 else count(s.last(s.size - 1)) + 1
          decreases s.size
      end
    PARFE
      module Steps
        measure steps(a :: Integer, b :: Integer) → Integer ≜ if a ≤ 0 then b else (if b ≤ 0 then steps(a - 1, 3) else steps(a, b - 1) + 1)

            decreases  a,b

        # The number of the elements
        measure count(s :: seq⟨Integer⟩) → Integer ≜ if s = [] then 0 else count(s.last(s.size - 1)) + 1
        decreases s.size
      end
    INPUT
  end

  # A least predicate has its rules in the lines after it, each after `|`
  def test_least_predicates
    assert_format(<<~PARFE, <<~INPUT)
      # Names and what they mean
      least predicate means(d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol, t :: Symbol)
        # Declared
        | n ∈ d ⟹ means(d, a, n, n)

        | n ∈ a ∧ means(d, a, a[n], t) ∧ a[n] ≠ n ∧ a[n] ∉ d ∧ n ∉ d ∧ t ∈ d ⟹
          means(d, a, n, t) # an alias
        | means(d, a, :x, :x)

      module Names
        least predicate even(n :: Integer)
          | even(0)
          | even(n) ⟹ even(n + 2)

        least function size(s :: seq⟨Integer⟩) → Integer?
          | size([]) = 0
          # Longer
          | size(s) ≠ nil ⟹ size(s + [x]) = size(s) + 1
      end
    PARFE
      # Names and what they mean
      least predicate   means( d :: set⟨Symbol⟩, a :: map⟨Symbol, Symbol⟩, n :: Symbol, t :: Symbol )
        # Declared
        |   n ∈ d   ⟹   means(d, a, n, n)

        | n ∈ a ∧ means(d, a, a[n], t) ∧ a[n] ≠ n ∧ a[n] ∉ d ∧ n ∉ d ∧ t ∈ d ⟹ means(d, a, n, t) # an alias
        |means(d,a,:x,:x)

      module Names
        least predicate even(n :: Integer)
          | even(0)
          | even(n)⟹even(n+2)

        least function  size( s :: seq⟨Integer⟩ ) -> Integer?
          | size([])=0
          # Longer
          | size(s) != nil ⟹ size(s+[x])  =  size(s)+1
      end
    INPUT
  end

  # The variables of `∃` that are written before one type stay so, and `let` of a proof has the type of the value it names
  def test_witnesses
    assert_format(<<~PARFE, <<~INPUT)
      least predicate above(x :: node, z :: node)
        | ∃ y :: node. above(x, y) ∧ parent(y, z) ⟹ above(x, z)
        | ∃ y, w :: node, n :: Integer, m ∈ s. parent(x, y) ∧ parent(y, w) ⟹ above(x, w)
        | ∃ first_parent, second_parent :: node.
            parent(x, first_parent) ∧ parent(first_parent, second_parent) ∧ parent(second_parent, z) ⟹
          above(x, z)

      lemma top: ∀ x, z :: node. above(x, z) ⇒ x ≠ z
        # Between
        let y :: node where above(x, y) ∧ parent(y, z) # the parent
        show x ≠ z
      end
    PARFE
      least predicate above(x :: node, z :: node)
        | ∃ y :: node. above(x, y) ∧ parent(y, z)⟹above(x, z)
        | ∃ y ,w  ::  node,n :: Integer, m ∈ s. parent(x, y) ∧ parent(y, w) ⟹ above(x, w)
        | ∃ first_parent, second_parent :: node. parent(x, first_parent) ∧ parent(first_parent, second_parent) ∧ parent(second_parent, z) ⟹ above(x, z)

      lemma top: ∀ x, z :: node. above(x, z) ⇒ x ≠ z
        # Between
        let   y :: node   where
          above(x, y)∧parent(y, z) # the parent
        show x ≠ z
      end
    INPUT
  end

  # A lemma has `decreases` after its statement, and the statements of its proof
  def test_lemmas
    assert_format(<<~PARFE, <<~INPUT)
      # Sums are not negative
      lemma sum_to_nonnegative: ∀ n :: Integer where n ≥ 0. n ≥ 0 ⇒ sum_to(n) ≥ 0
        decreases n
        # The base case
        if n > 0
          let m = n - 1
          assert sum_to(m) ≥ 0 by sum_to_nonnegative(m)
        elsif n = 0 # zero
          assert sum_to(0) = 0
        else
          assert n < 0 by other(n)
        end
      end

      class Sums
        def check(n :: Integer) → void
          assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)
          assert sum_to(n) ≥ 0 by sum_to_nonnegative(n) if n >= 0
          assert sum_to(n + 1000000000000000000000000) ≥ sum_to(n + 1000000000000000000000000) - 1000000
            by sum_to_nonnegative(n)
        end
      end
    PARFE
      # Sums are not negative
      lemma   sum_to_nonnegative:   forall n :: Integer where n≥0.
          n >= 0 ==>
            sum_to(n)>=0
            decreases n
        # The base case
        if n>0 then
          let   m =
            n-1
          assert sum_to(m)>=0   by   sum_to_nonnegative( m )
        elsif n = 0   # zero
          assert sum_to(0)=0
        else
          assert n<0 by other( n )
        end
      end

      class Sums
        def check(n :: Integer) → void
          assert   sum_to(n) ≥ 0 by   sum_to_nonnegative(n)
          assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)   if n >= 0
          assert sum_to(n + 1000000000000000000000000) ≥ sum_to(n + 1000000000000000000000000) - 1000000 by sum_to_nonnegative(n)
        end
      end
    INPUT
    # The proof of a lemma of a specification has the names of its variables
    assert_format "lemma total(s, n)\n  decreases n\n  show n = n\nend\n", "lemma total( s,n )\n  decreases n\n  show n=n\nend\n"
    assert_format "lemma none\nend\n", "lemma none()\nend\n"
    specification = "lemma sum_to_nonnegative: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ 0 # of any `n`\n  # The sums before it\n  decreases n\n\nlemma none: sum_to(0) = 0\n"
    parsed = ::Parfe::Parser.parse(::Parfe::Source.from_string(specification, name: "sums.parfe"), specification: true)
    assert_equal specification, ::Parfe::Formatter.format(parsed)
  end

  # The statement of a lemma is in the line of its name, or breaks its lines after the variables, after `⇒`, and then
  # after `∧`, with what the lemma requires in one column and what it shows in another
  # Each `let` has a line in one column with the formula after them, where the lines break
  def test_let
    assert_formatted(<<~PARFE)
      lemma smaller: ∀ first_number :: Integer, second_number :: Integer.
        let total = first_number + second_number in
        let twice = total * 2 in
        first_number > 0 ∧ second_number > 0 ⇒ twice > first_number ∧ twice > second_number
      end

      class Cart
        def add(item :: Item) → void
          requires let price = item.price in 0 ≤ price ≤ limit
          ensures  ∀ x ∈ domain(result). let ty = Variable(x, nil) in result.apply(ty) = apply(ty)
          ensures  let mapping = outer(type_parameters, substitution->mapping) in
            substituted_function(self.type, result.type, mapping, substitution.instance_type) ∧
            substituted_block(block, result.block, mapping, substitution.instance_type)
        end
      end
    PARFE
  end

  # `∀` of a postcondition is written as that of a lemma: a long one breaks after the variables, and then after `⇒`
  # and `∧`
  def test_universal_postconditions
    assert_format(<<~PARFE, <<~INPUT)
      data Span(low :: Integer, high :: Integer)
        def join(other :: Span) → Span
          requires low ≤ high
          ensures  within(self, result) ∧ within(other, result)
          ensures  ∀ u :: Span. within(self, u) ∧ within(other, u) ⇒ within(result, u)
          ensures  ∀ x :: Integer ∈ [low, high]. result.low ≤ x
        end

        def longer(other :: Span) → Span
          ensures ∀ upper_bound, another_bound :: Span, count :: Integer.
            within(self, upper_bound) ∧
            within(other, upper_bound) ∧
            within(upper_bound, another_bound) ∧
            count > 0 ⇒
              within(result, upper_bound) ∧ within(result, another_bound)
        end
      end
    PARFE
      data Span(low :: Integer, high :: Integer)
        def join(other :: Span) → Span
          requires low ≤ high
          ensures within(self, result) ∧ within(other, result)
          ensures ∀ u :: Span.
            within(self, u) ∧ within(other, u) ⇒ within(result, u)
          ensures ∀ x :: Integer ∈ [low, high]. result.low ≤ x
        end

        def longer(other :: Span) → Span
          ensures ∀ upper_bound, another_bound :: Span, count :: Integer. within(self, upper_bound) ∧ within(other, upper_bound) ∧ within(upper_bound, another_bound) ∧ count > 0 ⇒ within(result, upper_bound) ∧ within(result, another_bound)
        end
      end
    INPUT
  end

  def test_statements_of_lemmas
    assert_format(<<~PARFE, <<~INPUT)
      lemma parsed: ∀ s :: seq⟨Integer⟩. decoded(parse(s, 0)) = s
      end

      lemma fewest: ∀ edits :: seq⟨edit⟩, a, b :: seq⟨text⟩.
        patched(edits, a) = b ⇒ distance(a, b, 0, 0) ≤ changes(edits)
      end

      lemma applied: ∀ edits :: seq⟨edit⟩, a :: seq⟨text⟩, j :: Integer, i :: Integer where i ≥ 0,
          made :: seq⟨text⟩, other :: map⟨Symbol, Integer⟩.
        0 ≤ j < edits.size ∧
        i = taken(edits.first(j)) ∧
        patched(edits.first(j), a.first(i)) = made ∧
        (edits[j] is Insert ∨ i < a.size ∧ a[i] = edits[j].line.text) ⇒
          taken(edits.first(j + 1)) = i + (if edits[j] is Insert then 0 else 1) ∧
          (patched(edits.first(j + 1), a.first(taken(edits.first(j + 1)))) = nil ⇒ other = {})
      end

      lemma chained: ∀ n :: Integer. n > 2 ⇒ n > 1 ⇒ n > 0
      end

      # The `∀` after the name of a lemma is of its variables
      lemma small: (∀ i ∈ 0...3. weights[i] ≥ 0)
      end

      lemma small_of: ∀ weights :: seq⟨Integer⟩. ∀ i ∈ 0...3. weights[i] = weights[i]
      end
    PARFE
      lemma parsed:
        ∀ s :: seq⟨Integer⟩.
        (decoded( parse(s,0) ) = s)
      end

      lemma fewest: ∀ edits :: seq⟨edit⟩,
        a,
        b :: seq⟨text⟩. (patched(edits, a) = b) ⇒ distance(a, b, 0, 0) ≤ changes(edits)
      end

      lemma applied: ∀ edits :: seq⟨edit⟩, a :: seq⟨text⟩, j :: Integer, i :: Integer where i ≥ 0, made :: seq⟨text⟩, other :: map⟨Symbol, Integer⟩.
        0 ≤ j < edits.size ∧ i = taken(edits.first(j)) ∧ patched(edits.first(j), a.first(i)) = made ∧ (edits[j] is Insert ∨ (i < a.size ∧ a[i] = edits[j].line.text)) ⇒
        (taken(edits.first(j + 1)) = i + (if edits[j] is Insert then 0 else 1) ∧ (patched(edits.first(j + 1), a.first(taken(edits.first(j + 1)))) = nil ⇒ other = {}))
      end

      lemma chained: ∀ n :: Integer. n > 2 ⇒ (n > 1 ⇒ n > 0)
      end

      # The `∀` after the name of a lemma is of its variables
      lemma small: (∀ i ∈ 0...3. weights[i] ≥ 0)
      end

      lemma small_of: ∀ weights :: seq⟨Integer⟩. (∀ i ∈ 0...3. weights[i] = weights[i])
      end
    INPUT
  end

  # `case` of a proof has the clauses at its column, and a long chain of `show` has a line for each of its steps
  def test_cases_of_proofs
    assert_format(<<~PARFE, <<~INPUT)
      lemma sum_at_least_size: ∀ s :: seq⟨Integer⟩. (Σ a ∈ s. a) ≥ s.size
        decreases s.size
        # The shapes of `s`
        case s # a sequence
        when [] # the base case
          show (Σ a ∈ s. a) = 0 = s.size
        when rest + [last]
          # The induction

          assert (Σ a ∈ rest. a) ≥ rest.size by sum_at_least_size(rest)
          show (Σ a ∈ s. a) = (Σ a ∈ rest. a) + last ≥ rest.size + 1 = s.size
        when Entry(kind, nil)
        when other
          # Nothing
        end
        show total_of_the_sequence(first_sequence, second_sequence) =
          total_of_the_sequence(first_sequence, []) + total_of_the_sequence([], second_sequence) ≥
          0
          by total_append(first_sequence, second_sequence)
      end
    PARFE
      lemma sum_at_least_size: ∀ s :: seq⟨Integer⟩. (Σ a ∈ s. a) ≥ s.size
        decreases s.size
        # The shapes of `s`
        case   s   # a sequence
          when   []   # the base case
          show   (Σ a ∈ s. a)=0=s.size
          when rest+[ last ] then
          # The induction

              assert (Σ a ∈ rest. a) >= rest.size by sum_at_least_size(rest)
              show (Σ a ∈ s. a) = (Σ a ∈ rest. a)+last >= rest.size+1 = s.size
        when Entry( kind,nil )
        when other
          # Nothing
        end
        show total_of_the_sequence(first_sequence, second_sequence) = total_of_the_sequence(first_sequence, []) + total_of_the_sequence([], second_sequence) ≥ 0 by total_append(first_sequence, second_sequence)
      end
    INPUT
  end

  # A map is written with `=>` between its keys and their values
  def test_maps
    assert_format(<<~PARFE, <<~INPUT)
      lemma update: ∀ m :: map⟨Symbol, Integer⟩, k :: Symbol.
        (m + {k => 1, :a => 2})[k] = 1 ∧ k ∉ {} ∧ {}[k] = nil
      end
    PARFE
      lemma update: ∀ m :: map⟨Symbol, Integer⟩, k :: Symbol.
        (m+{ k=>1 , :a=>2 })[k]=1 ∧ k ∉ { } ∧ {}[k]=nil
      end
    INPUT
  end

  # A set is written with its elements in braces, and the empty one as `∅`
  def test_sets
    assert_format(<<~PARFE, <<~INPUT)
      lemma members: ∀ s :: set⟨Symbol⟩, k :: Symbol, m :: map⟨Symbol, Integer⟩.
        {k, :a} ∪ s ∩ ∅ ⊆ s - {k} ∧ (∀ j ∈ m. (m - {k}).keys = m.keys - {k})
      end
    PARFE
      lemma members: ∀ s :: set⟨Symbol⟩, k :: Symbol, m :: map⟨Symbol, Integer⟩.
        { k,:a }∪s∩∅ ⊆ s-{ k } ∧ ∀ j ∈ m. (m-{k}).keys = m.keys-{k}
      end
    INPUT
  end

  def test_refinements_of_parameters
    assert_formatted "def take(count :: Integer where count ≥ 0, by = 1 :: Integer where by > 0) → Integer\n  count\nend\n"
    assert_formatted "def take(offset: 0 :: Integer where offset ≥ 0, limit: :: Integer where limit > 0) → Integer\n  limit\nend\n"
    assert_formatted "measure double(n :: Integer where n ≥ 0) → Integer ≜ n + n\n"
    assert_formatted "f = ->(index :: Integer where index ≥ 0) { index }\n"
    # A formula has `|`, which ends the parameters of a block
    assert_formatted "xs.each { |x :: { x :: Integer where x > 0 }| x }\n"
    # A refinement of the parameter is written without the braces, and one of another name with them
    assert_format(
      "def take(count :: Integer where count ≥ 0, other :: { n :: Integer where n ≥ 0 }) → void\nend\n",
      "def take(count :: { count :: Integer where count >= 0 }, other :: { n :: Integer where n >= 0 }) -> void\nend"
    )
    assert_format(<<~PARFE, <<~INPUT)
      class Window
        def scaled(
          left :: Integer where left ≥ 0,
          by = 2 :: Integer where by > 0,
          offset: 0 :: Integer where offset ≥ 0,
          limit: :: Integer where limit > 0
        ) → Integer
          ensures result ≥ 0
          left
        end
      end
    PARFE
      class Window
        def scaled(left :: Integer where left >= 0, by = 2 :: Integer where by > 0, offset: 0 :: Integer where offset >= 0, limit: :: Integer where limit > 0) -> Integer
          ensures result >= 0
          left
        end
      end
    INPUT
  end
end
