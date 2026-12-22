require_relative "test_helper"
require "prism"
require "open3"
require "rbconfig"

class EmitterTest < Minitest::Test
  def parse(text, name)
    ::Roupe::Parser.parse(::Roupe::Source.from_string(text, name: name)).program
  end

  # Emits `text` with the declarations of the core and `others`, and checks that the lines are kept
  def emit(text, others = [])
    environment = ::Roupe::Environment.new
    environment.add(parse(::File.read(::Roupe::Project::CORE), "core.roupe"))
    others.each_with_index { |other, index| environment.add(parse(other, "other#{index}.roupe")) }
    program = parse(text, "test.roupe")
    environment.add(program)
    assert_equal [], environment.diagnostics.map { |diagnostic| diagnostic.to_s }
    result = ::Roupe::Emitter.emit(environment, program)
    assert_equal text.count("\n"), result.ruby.count("\n")
    assert_equal [], ::Prism.parse(result.ruby).errors.map { |error| error.message }
    result
  end

  def assert_emit(expected, text, others = [])
    result = emit(text, others)
    assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
    assert_equal expected, result.ruby
  end

  def test_types_are_erased
    assert_emit(<<~RUBY, <<~ROUPE)
      class Box
        def map(f, count = 1, *rest, note: nil, key:, **opts, &blk)

          items = ::Array.new()
          total = 0
          xs.map { |x, y| x }
          xs.each(&blk)
          f = ->(x) { x + 1 }
          a, b = pair
        end
      end
    RUBY
      class Box⟨out T⟩
        def map⟨U⟩(f :: λ(T) → U, count = 1 :: Integer, *rest :: Array⟨String⟩, note: nil :: String?, key: :: Symbol, **opts :: Hash⟨Symbol, (String | Integer)⟩, escaping &blk :: λ() → void) → Box⟨U⟩
          raises IOError, EOFError
          let items = new Array⟨U⟩()
          var total = 0
          xs.map⟨Integer⟩ { |x :: Integer, y :: (A | B)?| x }
          xs.each(&blk)
          let f = ->(x :: Integer) { x + 1 }
          let a, b = pair
        end
      end
    ROUPE

    # The ASCII aliases
    assert_emit(<<~RUBY, <<~ROUPE)
      class Box
        def map(f)
          xs.map { |x| x }
        end
      end
    RUBY
      class Box<T>
        def map<U>(f :: ^(T) -> U) -> Box<U>
          xs.map::<Integer> { |x| x }
        end
      end
    ROUPE
  end

  def test_declarations_are_erased
    assert_emit(<<~RUBY, <<~ROUPE)
      module Shop
        class Order
          # The id


          attr_reader :id
        end




      end






    RUBY
      module Shop
        class Order
          # The id
          let @id :: Integer
          implements Each⟨Order⟩
          attr_reader :id
        end
        interface Each⟨T⟩
          abstract def each(&blk :: λ(T) → void) → void
        end
        type pair⟨A, B⟩ = [A, B]
      end
      extern "zlib"
        module Zlib
          VERSION :: String
          def self.crc32(text :: String) → Integer
        end
      end
    ROUPE
  end

  def test_constants
    assert_emit(<<~RUBY, <<~ROUPE, [<<~OTHER])
      module Shop
        class Item < ::Shop::Base

          def make
            [::Shop::Base::Part, ::Shop::Base::Part::MAX, ::Shop::Item::LIMIT, ::String, ::Errno::ENOENT, ::Shop::Base::Part].freeze
          end
          LIMIT = 10
        end
      end
    RUBY
      module Shop
        class Item < Base
          import Base::{Part, Part as P}
          def make → Array⟨unknown⟩
            [Part, P::MAX, LIMIT, String, ::Errno::ENOENT, Base::Part]
          end
          LIMIT = 10 :: Integer
        end
      end
    ROUPE
      module Shop
        class Base
          class Part
            MAX = 1 :: Integer
          end
        end
      end
    OTHER

    result = emit("module Shop\n  class Item\n    Missing\n    Each\n  end\n  interface Each\n  end\nend\n")
    assert_equal(
      ["test.roupe:3:4: cannot find `Missing`", "test.roupe:4:4: `Shop::Each` is an interface, which does not exist at runtime"],
      result.diagnostics.map { |diagnostic| diagnostic.to_s }
    )

    # A type alias, a measure, and a lemma are imported, and the Ruby does not have them
    result = emit(<<~ROUPE)
      module Shop
        type cents = Integer
        measure double(n :: Integer) → Integer ≜ n + n
        lemma positive(n :: Integer)
          ensures n = n
        end
      end
      import Shop::{cents, double, positive, missing}
    ROUPE
    assert_equal ["test.roupe:8:39: cannot find `Shop::missing`"], result.diagnostics.map { |diagnostic| diagnostic.to_s }

    # The superclass is outside the class, and does not see the class
    result = emit("class Item < Base\n  class Base\n  end\nend\n")
    assert_equal ["test.roupe:1:13: cannot find `Base`"], result.diagnostics.map { |diagnostic| diagnostic.to_s }
  end

  # A heredoc is kept, with the edits of the code in its interpolations, and its body stays in its lines
  def test_heredocs
    assert_emit(<<~'RUBY', <<~'ROUPE')
      class Item
        def show

          text = <<~EOS
            #{::Item.new().size} items
          EOS
          puts text, <<~'RAW'.freeze
            #{raw} \t
          RAW
          text
        end
      end
    RUBY
      class Item
        def show → String
          raises IOError
          let text = <<~EOS
            #{new Item().size} items
          EOS
          puts text, <<~'RAW'
            #{raw} \t
          RAW
          text
        end
      end
    ROUPE
  end

  def test_new
    assert_emit(<<~RUBY, <<~ROUPE)
      class Item
        def initialize(count)
        end

        def copy
          [self.class.new(1), ::Item.new(2) { |x| x }, ::Hash.new, ::Item.new].freeze
        end

        def self.make
          raise ::ArgumentError.new("bad".freeze) if false
          self.new(3)
        end
      end
    RUBY
      class Item
        overridable def initialize(count :: Integer) → void
        end

        def copy → Array⟨Item⟩
          [new self(1), new Item(2) { |x| x }, new Hash⟨String, Integer⟩, new Item]
        end

        def self.make → Item
          raise new ArgumentError("bad") if false
          new self(3)
        end
      end
    ROUPE
  end

  def test_methods
    assert_emit(<<~RUBY, <<~ROUPE)
      class Item
        private def a
        end
        protected def self.b
        end
        private_class_method def self.e
        end
        def c
        end
        def ==(other)
        end
        def d


          1
        end
      end
    RUBY
      class Item
        private overridable def a → void
        end
        protected def self.b → void
        end
        private def self.e → void
        end
        override def c → void
        end
        def ==(other :: Item) → bool
        end
        def d → Integer
          raises IOError
          raises EOFError
          1
        end
      end
    ROUPE
  end

  def test_contracts
    assert_emit(<<~RUBY, <<~ROUPE)
      class Account


        def withdraw(amount)




          nil if amount > 0

          @balance -= amount
          nil
        end
        def run(i)
          while i > 0


            i -= 1
          end
        end
      end
    RUBY
      class Account
        invariant @balance ≥ 0

        def withdraw(amount :: Integer) → Integer?
          requires amount > 0
          modifies @balance
          ensures  @balance′ = @balance - amount
          assert amount > 0
          assert true if amount > 0

          @balance -= amount
          assert @balance ≥ 0
        end
        def run(i :: Integer) → void
          while i > 0
            invariant i ≥ 0
            decreases i
            i -= 1
          end
        end
      end
    ROUPE
  end

  # A least predicate is erased, with its rules, as a measure is
  def test_least_predicates
    assert_emit(<<~RUBY, <<~ROUPE)




      class Steps
        def step(n)
          n + 2
        end
      end
    RUBY
      least predicate even(n :: Integer)
        | even(0)
        # More
        | even(n) ⟹ even(n + 2)
      class Steps
        def step(n :: Integer) → Integer
          n + 2
        end
      end
    ROUPE
  end

  # A lemma and `assert φ by` are erased, as the program does not run them
  def test_lemmas
    assert_emit(<<~RUBY, <<~ROUPE)











      class Sums
        def sum(n)

          total = n
          nil if n > 0
          total
        end
        def check(n)
          nil
        end
      end
    RUBY
      lemma sum_to_nonnegative(n :: Integer)
        requires n ≥ 0
        ensures sum_to(n) ≥ 0
        decreases n
        if n > 0
          assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)
        else
          assert n = 0
        end
      end

      class Sums
        def sum(n :: Integer) → Integer
          assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)
          total = n
          assert sum_to(n) ≥ 0 by sum_to_nonnegative(n) if n > 0
          total
        end
        def check(n :: Integer) → void
          assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)
        end
      end
    ROUPE
  end

  def test_check
    assert_emit(<<~RUBY, <<~ROUPE)
      raise "check! failed: x ≠ nil ∧ x is Integer" unless ((x != nil) && x.is_a?(::Integer))
      raise "check! failed: ∀ i ∈ 0...xs.size, j ∈ s. xs[i] ≤ j" unless (0...xs.size).all? { |i| s.all? { |j| (xs[i] <= j) } }
      raise "check! failed: ∃ i ∈ 1..n. i = 2" unless (1..n).any? { |i| (i == 2) }
      raise "check! failed: ∀ j :: Integer ∈ s. j ≤ 3" unless s.all? { |j| (j <= 3) }
      raise "check! failed: a ⇒ b ⇔ ¬c" unless ((!a || b) == !c)
      raise "check! failed: 0 ≤ i < n" unless (0 <= i && i < n)
      raise "check! failed: x ∈ s ∧ x ∉ t ∧ s ⊆ t ∪ u ∩ ∅" unless ((s.include?(x) && !t.include?(x)) && s.subset?((t | (u & ::Set[]))))
      raise "check! failed: (if x = nil then 0 else -x) = :a" unless (((x == nil) ? 0 : (-x)) == :a)
      raise "check! failed: let y = x + 1 in y > \\"a\\"" unless ->(y) { (y > "a") }.call((x + 1))
      raise "check! failed: xs[0].paid? ∧ ok(xs, true) ∧ self ≠ nil" unless ((xs[0].paid? && ok(xs, true)) && (self != nil))
      raise "check! failed: ⟦Integer === x⟧ ∧ ⟦xs.size + 1⟧ ≤ 3" unless ((::Integer === x) && ((xs.size + 1) <= 3))
      raise "check! failed: x ≠ nil ∧ y ≠ nil" unless ((x != nil) && (y != nil))

      raise "check! failed: x = 1" unless (x == 1) if y
    RUBY
      check! x ≠ nil ∧ x is Integer
      check! ∀ i ∈ 0...xs.size, j ∈ s. xs[i] ≤ j
      check! ∃ i ∈ 1..n. i = 2
      check! ∀ j :: Integer ∈ s. j ≤ 3
      check! a ⇒ b ⇔ ¬c
      check! 0 ≤ i < n
      check! x ∈ s ∧ x ∉ t ∧ s ⊆ t ∪ u ∩ ∅
      check! (if x = nil then 0 else -x) = :a
      check! let y = x + 1 in y > "a"
      check! xs[0].paid? ∧ ok(xs, true) ∧ self ≠ nil
      check! ⟦Integer === x⟧ ∧ ⟦xs.size + 1⟧ ≤ 3
      check! x ≠ nil ∧
        y ≠ nil
      check! x = 1 if y
    ROUPE
  end

  def test_check_errors
    result = emit("check! result = @x′\n")
    assert_equal(
      ["test.roupe:1:7: `result` cannot be checked when the program runs", "test.roupe:1:16: `@x′` cannot be checked when the program runs"],
      result.diagnostics.map { |diagnostic| diagnostic.to_s }
    )
    result = emit("check! Σ x ∈ xs. x\n")
    assert_equal ["test.roupe:1:7: `Σ x ∈ xs. x` cannot be checked when the program runs"], result.diagnostics.map { |diagnostic| diagnostic.to_s }
    result = emit("check! entry = Entry(:deposit, 1)\n")
    assert_equal(
      ["test.roupe:1:15: `Entry(:deposit, 1)` cannot be checked when the program runs"], result.diagnostics.map { |diagnostic| diagnostic.to_s }
    )
  end

  def test_data
    assert_emit(<<~RUBY, <<~ROUPE)
      module Shop
        ::Shop::Point = ::Data.define(:x, :y); class ::Shop::Point
          def sum
            x + y
          end
        end
        ::Shop::Line = ::Data.define(:from, :note, :to); class ::Shop::Line; def initialize(from:, note: nil, to: nil) = super(from: from, note: note, to: to); private :note; protected :to


        end
      end
    RUBY
      module Shop
        data Point(x :: Integer, y :: Integer)
          def sum → Integer
            x + y
          end
        end
        data Line⟨T⟩(from :: T, private note :: String?,
                     protected to :: T | nil)
          private new
        end
      end
    ROUPE
  end

  # A parameter of `frozen T` is frozen where the body begins, an instance variable where it is assigned, a method
  # freezes what it returns but in its lambdas, a field of `data` its value, and an annotation its expression
  def test_places_that_freeze
    assert_emit(<<~RUBY, <<~ROUPE)
      ::Entry = ::Data.define(:name, :tags, :notes); class ::Entry; def initialize(name:, tags:, notes: [].freeze) = super(name: name, tags: tags.freeze, notes: notes.freeze)
      end
      class Keeper



        def initialize(names, count, extra:); names.freeze; extra.freeze
          @names = (names).freeze
          @count = count
        end

        def labels(c)

          return [].freeze if c
          @count = 1
          if @count > 0
            (@names.map { |name| name.to_s }).freeze
          else
            xs = ["a".freeze].freeze
            c ? (xs).freeze : [].freeze
          end
        end

        def first
          @names.each { |name| return [name.to_s].freeze }
          f = -> () { return ::Array.new() }
          (f.call).freeze
        end

        def self.make
          @made = [:a].freeze
          ::Keeper.new([:a].freeze, 1, extra: {}.freeze)
        end
      end
    RUBY
      data Entry(name :: Symbol, tags :: frozen Array⟨Symbol⟩, notes = [] :: frozen Array⟨String⟩?)
      end
      class Keeper
        let @names :: frozen Array⟨Symbol⟩
        var @count :: Integer

        def initialize(names :: frozen Array⟨Symbol⟩, count :: Integer, extra: :: frozen Hash⟨Symbol, Integer⟩) → void
          @names = names
          @count = count
        end

        def labels(c :: bool) → frozen Array⟨String⟩
          modifies @count
          return [] if c
          @count = 1
          if @count > 0
            @names.map { |name| name.to_s }
          else
            let xs = ["a"] :: frozen Array⟨String⟩
            c ? xs : []
          end
        end

        def first → frozen Array⟨String⟩
          @names.each { |name| return [name.to_s] }
          let f = -> () { return new Array⟨String⟩() }
          f.call
        end

        def self.make → Keeper
          @made = [:a]
          new Keeper([:a], 1, extra: {})
        end
      end
    ROUPE
  end

  # An array or a hash literal is frozen where it is written, inside another literal too, and one that the code
  # freezes, or that a place of `frozen T` takes, is frozen once
  def test_literals_are_frozen
    assert_emit(<<~RUBY, <<~ROUPE)
      class Box
        def run(xs)
          a, b = [1, 2].freeze
          table = { k: [1].freeze, "l".freeze => { m: 2 }.freeze, **{ n: 3 }.freeze }.freeze
          rows = [[1].freeze, [{a: 1}.freeze].freeze, %w[x y].each(&:freeze).freeze, [*xs, 2].freeze].freeze
          copy = [1, 2].freeze.dup
          same = [3].freeze
          given = [4].freeze
          return [a, b].freeze if a > 0
          [b, 2].freeze
        end
      end
    RUBY
      class Box
        def run(xs :: view Array⟨Integer⟩) → frozen Array⟨Integer⟩
          let a, b = 1, 2
          let table = { k: [1], "l" => { m: 2 }, **{ n: 3 } }
          let rows = [[1], [a: 1], %w[x y], [*xs, 2]]
          let copy = [1, 2].dup
          let same = [3].freeze
          let given = [4] :: frozen Array⟨Integer⟩
          return [a, b] if a > 0
          [b, 2]
        end
      end
    ROUPE
  end

  # A string literal is frozen, as the words of `%w` and a heredoc without interpolation are, and a string with
  # interpolation is new
  def test_string_literals_are_frozen
    assert_emit(<<~'RUBY', <<~'ROUPE')
      class Box
        def run(n)
          a = "a".freeze
          b = 'b'.freeze
          c = "c#{n}d"
          d = "e" "f".freeze
          e = %w[g h].each(&:freeze).freeze
          f = %W[i j#{n}k l].each_with_index { |word, index| word.freeze if [0, 2].include?(index) }.freeze
          g = :"m#{n}"
          h = /o#{n}p/
          i = "q".freeze
          j = "r".freeze.dup
          k = <<~EOS.freeze
            text
          EOS
          puts(<<~EOS, "s".freeze)
            more #{n}
          EOS
          m = { "t".freeze => 1, "u": 2 }.freeze
          return "x".freeze if n > 0
          "y".freeze
        end
      end
    RUBY
      class Box
        def run(n :: Integer) → frozen String
          let a = "a"
          let b = 'b'
          let c = "c#{n}d"
          let d = "e" "f"
          let e = %w[g h]
          let f = %W[i j#{n}k l]
          let g = :"m#{n}"
          let h = /o#{n}p/
          let i = "q".freeze
          let j = "r".dup
          let k = <<~EOS
            text
          EOS
          puts(<<~EOS, "s")
            more #{n}
          EOS
          let m = { "t" => 1, "u": 2 }
          return "x" if n > 0
          "y"
        end
      end
    ROUPE
  end

  def test_default_values_of_data_fields
    assert_emit(<<~RUBY, <<~ROUPE)
      ::Locals = ::Data.define(:name, :taken, :model, :note, :table); class ::Locals; def initialize(name:, taken: [].freeze, model: false, note: nil, table: {
        a: [1].freeze,
      }.freeze) = super(name: name, taken: taken, model: model, note: note, table: table)

      end
    RUBY
      data Locals(name :: Symbol, taken = [] :: Array⟨Symbol⟩, model = false :: bool, note :: String?, table = {
        a: [1],
      } :: Hash⟨Symbol, Array⟨Integer⟩⟩
      )
      end
    ROUPE
  end

  def test_differences_of_types
    # A field whose type has nil after the difference takes nil, as the type checker reads it
    assert_emit(<<~RUBY, <<~ROUPE)
      ::Pair = ::Data.define(:left, :right); class ::Pair; def initialize(left: nil, right:) = super(left: left, right: right)
      end
      x = 1
    RUBY
      data Pair(left :: (Integer | Symbol)? ∖ Symbol, right :: Integer? ∖ nil)
      end
      let x = 1 :: Integer? \\ nil
    ROUPE
  end

  def test_mix_and_extension
    assert_emit(<<~RUBY, <<~ROUPE, [<<~OTHER])
      class Item
        include ::Comparable
        include ::Enumerable
        prepend ::Logging
      end
      class ::Item
        def size
          0
        end
      end



    RUBY
      class Item
        mix Comparable
        mix append: Enumerable⟨Integer⟩
        mix prepend: Logging
      end
      extension Item
        def size → Integer
          0
        end
      end
      extension Item where T < Comparable⟨T⟩
        implements Each⟨Item⟩
      end
    ROUPE
      module Logging
        def log → void
        end
      end
    OTHER
  end

  def test_dynamic
    assert_emit("x = begin obj.send(:foo)  end\ny = begin\n  1\nend\nz = begin end\n", "let x = dynamic { obj.send(:foo) }\nlet y = dynamic do\n  1\nend\nlet z = dynamic {}\n")
  end

  # The body of `ractor` is the block of `Ractor.new`, whose parameters are the copies of the variables, with the
  # standard streams of `loader.rb` and an exception that stops the program
  def test_ractor
    streams = "::Roupe::StandardStream.install($stdout, $stderr) if defined?(::Roupe::StandardStream)"
    stop = "$stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)"
    assert_emit(<<~RUBY, <<~ROUPE)
      n = 1
      r = ::Ractor.new(n) { |n| begin; #{streams}; begin; n + 1 ; end; rescue ::Exception; #{stop}; end }
      s = ::Ractor.new() do begin; #{streams}; begin;
        Integer("2".freeze)
      ; end; rescue ::Exception; #{stop}; end end
      t = ::Ractor.new(
        n,
        s,
      ) { |n, s| begin; #{streams}; begin; n ; end; rescue ::Exception; #{stop}; end }
      p r.value + s.value + t.value
    RUBY
      let n = 1
      let r = ractor [n] { n + 1 }
      let s = ractor [] do
        Integer("2")
      end
      let t = ractor [
        n,
        s,
      ] { n }
      p r.value + s.value + t.value
    ROUPE
  end

  # An exception that is not checked stops the program where a `rescue` or an `ensure` clause would take it: the
  # nearest of the ancestors of its class where the mark changes, `unchecked` or not, says whether it is checked
  def test_exceptions_that_stop_the_program
    unchecked = "::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), " \
      "::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, " \
      "::ThreadError, ::TypeError, ::ZeroDivisionError"
    marked = "#{unchecked}, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError"
    stop = "$stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)"
    stopping = "!$!.is_a?(::StandardError) || [#{unchecked}].include?($!.class.ancestors.find { |ancestor| [#{marked}].include?(ancestor) })"
    result = emit(<<~ROUPE)
      class Failure < StandardError
      end

      class Reader
        def read(xs :: Array⟨Integer⟩) → Integer
          begin
            raise new Failure("empty") if xs.empty?
            count(xs)
          rescue StandardError
            puts("rescued")
            0
          ensure
            puts("ensured")
          end
        end

        def count(xs :: Array⟨Integer⟩) → Integer
          xs.fetch(1)
        ensure
          puts("not printed")
        end

        def size(xs :: Array⟨Integer⟩) → Integer
          xs.fetch(1)
        rescue
          0
        end
      end

      let reader = new Reader()
      puts(reader.read([]))
      puts(reader.read([1]))
    ROUPE
    assert_equal(<<~RUBY, result.ruby)
      class Failure < ::StandardError
      end

      class Reader
        def read(xs)
          begin
            raise ::Failure.new("empty".freeze) if xs.empty?
            count(xs)
          rescue *((#{stopping}) ? [::Exception] : []); #{stop}; rescue ::StandardError
            puts("rescued".freeze)
            0
          ensure (#{stop}) if $! && (#{stopping});
            puts("ensured".freeze)
          end
        end

        def count(xs)
          xs.fetch(1)
        ensure (#{stop}) if $! && (#{stopping});
          puts("not printed".freeze)
        end

        def size(xs)
          xs.fetch(1)
        rescue *((#{stopping}) ? [::Exception] : []); #{stop}; rescue
          0
        end
      end

      reader = ::Reader.new()
      puts(reader.read([].freeze))
      puts(reader.read([1].freeze))
    RUBY
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "reader.rb")
      ::File.write(path, result.ruby)
      stdout, stderr, status = ::Open3.capture3(::RbConfig.ruby, path)
      assert_equal "rescued\nensured\n0\n", stdout
      assert_equal 1, status.exitstatus
      assert_match "(IndexError)", stderr
    end
  end

  # The core raises the exceptions that a caller causes where no contract says, and `raise "…"` and a `check!` that
  # fails raise a `RuntimeError`: they stop the program, as `rescue` and `ensure` would see the object that `work` left
  # midway
  def test_exceptions_of_the_core_stop_the_program
    result = emit(<<~ROUPE)
      class Gauge
        var @level :: Integer

        def initialize → void
          @level = 0
        end

        def work(kind :: Symbol) → void
          modifies self
          @level = -1
          if kind == :text
            puts("é" + 255.chr)
          elsif kind == :table
            let entries = { one: 1 }.dup
            entries.each { |key, value| entries[:other] = value }
          elsif kind == :check
            check! @level ≥ 0
          else
            raise "stop"
          end
          @level = 0
        end

        def level → Integer
          @level
        end
      end

      def run(kind :: Symbol) → Integer
        let gauge = new Gauge()
        begin
          gauge.work(kind)
        rescue StandardError
          puts("rescued")
        ensure
          puts("ensured")
        end
        gauge.level
      end
    ROUPE
    {
      text: "(Encoding::CompatibilityError)",
      table: "can't add a new key into hash during iteration (RuntimeError)",
      check: "check! failed: @level ≥ 0 (RuntimeError)",
      stop: "stop (RuntimeError)"
    }.each do |kind, message|
      ::Dir.mktmpdir do |dir|
        path = ::File.join(dir, "gauge.rb")
        ::File.write(path, "#{result.ruby}puts run(:#{kind})\n")
        stdout, stderr, status = ::Open3.capture3(::RbConfig.ruby, path)
        assert_equal "", stdout
        assert_equal 1, status.exitstatus
        assert_includes stderr, message
      end
    end
  end

  # A class of the program that inherits `RuntimeError`, one of a library, as `Psych::SyntaxError`, and one of `Errno`
  # are checked, and `rescue` and `ensure` take them. A class marked `unchecked`, of the program or of the core, stops
  # the program.
  def test_exceptions_marked_unchecked
    result = emit(<<~ROUPE)
      unchecked class Bug < StandardError
      end

      class ConfigError < RuntimeError
      end

      def run(kind :: Symbol) → String
        begin
          if kind == :config
            raise new ConfigError("config")
          elsif kind == :yaml
            YAML.safe_load("a: [")
          elsif kind == :bug
            raise new Bug("bug")
          elsif kind == :again
            raise Errno::EAGAIN
          else
            puts("é" + 255.chr)
          end
          "none"
        rescue StandardError => error
          error.class.name
        ensure
          puts("ensured")
        end
      end
    ROUPE
    {
      config: ["ensured\nConfigError\n", 0, ""],
      yaml: ["ensured\nPsych::SyntaxError\n", 0, ""],
      bug: ["", 1, "bug (Bug)"],
      again: ["ensured\nErrno::EAGAIN\n", 0, ""],
      text: ["", 1, "(Encoding::CompatibilityError)"]
    }.each do |kind, (output, code, message)|
      ::Dir.mktmpdir do |dir|
        path = ::File.join(dir, "run.rb")
        ::File.write(path, "require 'yaml'; #{result.ruby}puts run(:#{kind})\n")
        stdout, stderr, status = ::Open3.capture3(::RbConfig.ruby, path)
        assert_equal output, stdout, kind
        assert_equal code, status.exitstatus, kind
        assert_includes stderr, message, kind
      end
    end
  end

  # What a file needs when it is loaded: the namespaces it opens, the constants in the bodies outside methods, and the
  # superclasses and the mixins, which create the classes
  def test_references
    result = emit(<<~ROUPE, ["module Shop\n  class Base\n    def x → void\n    end\n  end\n  module Tags\n    def y → void\n    end\n  end\n  LIMIT = 1 :: Integer\n  class Part\n    def z → void\n    end\n  end\nend\n"])
      module Shop
        class Item < Base
          mix Tags
          MAX = LIMIT + 1 :: Integer
          def make → void
            new Part
          end
        end
      end
    ROUPE
    assert_equal [[:Shop], [:Shop, :Item]], result.namespaces
    assert_equal [[:Shop, :LIMIT]], result.load_references
    assert_equal [[[:Shop, :Item], [:Shop, :Base]], [[:Shop, :Item], [:Shop, :Tags]]], result.ancestors
    assert_equal [[:Shop, :Base], [:Shop, :Tags], [:Shop, :LIMIT], [:Shop, :Part]], result.references
  end

  def test_raises_when
    assert_emit(<<~RUBY, <<~ROUPE)
      class Account
        def withdraw(amount)



          raise "no".freeze if amount > @balance
          @balance = @balance - amount
        end
      end
    RUBY
      class Account
        def withdraw(amount :: Integer) → void
          modifies @balance
          raises   Overdraft when amount > @balance ∧
            amount > 0
          raise "no" if amount > @balance
          @balance = @balance - amount
        end
      end
    ROUPE
  end

  def test_methods_with_formulas
    assert_emit(<<~RUBY, <<~ROUPE)
      class Account
        def balance
          @balance
        end

        def covers?(amount)


          amount <= @balance
        end

        private def first # the oldest
          @entries.first
        end
      end

      raise "check! failed: account.balance = 70 ∧ account.covers?(70)" unless ((account.balance == 70) && account.covers?(70))
    RUBY
      class Account
        pure def balance → Integer ≜ signed_sum(entries)
          @balance
        end

        pure def covers?(amount :: Integer) → bool ≜
            amount ≤ balance
          requires amount > 0
          amount <= @balance
        end

        private pure def first → Entry? ≜ if entries.size > 0 then entries[0] else nil # the oldest
          @entries.first
        end
      end

      check! account.balance = 70 ∧ account.covers?(70)
    ROUPE
  end

  def test_constraints
    assert_emit(<<~RUBY, <<~ROUPE)
      class Journal

        def add(line)

          @lines << line
        end
      end
    RUBY
      class Journal
        constraint @lines.elements ⊑ @lines.elements′
        def add(line :: Integer) → void
          modifies @lines
          @lines << line
        end
      end
    ROUPE
  end

  def test_refinements_of_parameters
    assert_emit(<<~RUBY, <<~ROUPE)
      class Window
        def scaled(
          left,
          by = 2,
          offset: 0,
          limit:
        )

          left + by + offset
        end

        def take(count) = count
      end
    RUBY
      class Window
        pure def scaled(
          left :: Integer where left ≥ 0,
          by = 2 :: Integer where by > 0,
          offset: 0 :: Integer where offset ≥ 0,
          limit: :: Integer where limit > 0
        ) → Integer
          ensures result ≥ 0
          left + by + offset
        end

        pure def take(count :: Integer where count ≥ 0) → Integer = count
      end
    ROUPE
  end
end
