require_relative "test_helper"

# The specifications (`.parfe`) and the implementations (`.parfeb`) of a project, linked and checked
class LinkerTest < Minitest::Test
  # The errors of the project of `files`, of the build and then of the type checker
  def check(files)
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
      files.each do |path, content|
        full_path = ::File.join(dir, path.end_with?(".parfe") ? "spec" : "src", path)
        ::FileUtils.mkdir_p(::File.dirname(full_path))
        ::File.write(full_path, content)
      end
      loaded = ::Parfe::Builder.new(::Parfe::Project.load(::File.join(dir, "parfe.yml"))).load
      diagnostics = loaded.diagnostics
      if diagnostics.empty?
        diagnostics = ::Parfe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage)
      end
      diagnostics.map { |diagnostic| diagnostic.to_s }
    end
  end

  SPECIFICATION = <<~PARFE
    class Account
      model funds :: Integer
      invariant funds ≥ 0
      def initialize → void
        ensures funds′ = 0

      def balance → Integer
        ensures result = funds

      def deposit(amount :: Integer, memo: "" :: frozen String) → void
        requires amount > 0
        modifies funds
        ensures  funds′ = funds + amount
    end
  PARFE

  IMPLEMENTATION = <<~PARFE
    class Account
      var @balance :: Integer
      let @memos :: own Array⟨frozen String⟩
      model funds = @balance
      def initialize
        @balance = 0
        @memos = new Array⟨frozen String⟩()
      end

      def balance
        @balance
      end

      def deposit(amount, memo: "")
        modifies @memos
        add(amount)
        @memos << memo
      end

      private def add(amount :: Integer) → void
        requires amount > 0
        modifies @balance
        ensures  @balance′ = @balance + amount
        @balance = @balance + amount
      end
    end
  PARFE

  MAIN = <<~PARFE
    let account = new Account
    account.deposit(10)
    let balance = account.balance
    assert balance = 10
  PARFE

  def files(specification: SPECIFICATION, implementation: IMPLEMENTATION, main: MAIN)
    { "account.parfe" => specification, "account.parfeb" => implementation, "main.parfeb" => main }
  end

  def test_linked
    assert_equal [], check(files)
  end

  # The body is checked against the contract of the specification
  def test_contract_of_the_specification
    implementation = IMPLEMENTATION.sub("add(amount)\n", "add(amount + 1)\n")
    errors = check(files(implementation: implementation))
    assert_equal 1, errors.size
    assert_match(/\Asrc\/account\.parfeb:17:4: the postcondition `funds′ = funds \+ amount` of `deposit` does not hold, when /, errors[0])
    implementation = IMPLEMENTATION.sub("    @balance\n", "    \"\"\n")
    assert_equal "src/account.parfeb:11:4: expected `Integer`, but `frozen String`", check(files(implementation: implementation))[0]
  end

  # The callers read the specification
  def test_callers
    assert_equal(
      ["src/main.parfeb:2:8: the precondition `amount > 0` of `deposit` does not hold, when amount = 0"],
      check(files(main: "let account = new Account\naccount.deposit(0)\n"))
    )
  end

  # A specification reads the models, and the implementation says which instance variable each is
  def test_models
    specification = SPECIFICATION.sub("ensures result = funds", "ensures result = @balance")
    assert_equal(
      ["spec/account.parfe:8:21: a specification does not read `@balance`, which is of the implementation: declare a `model`"],
      check(files(specification: specification))
    )
    specification = SPECIFICATION.sub("modifies funds", "modifies @balance")
    assert_equal(
      ["spec/account.parfe:12:13: a specification does not read `@balance`, which is of the implementation: declare a `model`"],
      check(files(specification: specification))
    )
    implementation = IMPLEMENTATION.sub("  model funds = @balance\n", "")
    assert_equal(
      ["spec/account.parfe:2:8: the model `funds` of `Account` has no instance variable: write `model funds = @funds` in the implementation"],
      check(files(implementation: implementation))
    )
    implementation = IMPLEMENTATION.sub("  model funds = @balance\n", "  model funds = @balance\n  model count :: Integer\n")
    assert_equal(
      ["src/account.parfeb:5:2: the model `count` is declared in the specification of `Account`"],
      check(files(implementation: implementation))
    )
    implementation = IMPLEMENTATION.sub("  model funds = @balance\n", "  model funds = @balance\n  model balance = @balance\n")
    assert_equal(
      [
        "src/account.parfeb:5:18: `@balance` is the model `funds`, and is not another model",
        "src/account.parfeb:5:8: `balance` is a method of `Account`, and a model has another name"
      ],
      check(files(implementation: implementation))
    )
    # `deposit` says `modifies funds`, and a model of `@balance` too would change with it
    specification = SPECIFICATION.sub("  model funds :: Integer\n", "  model funds :: Integer\n  model saved :: Integer\n")
    implementation = IMPLEMENTATION.sub("  model funds = @balance\n", "  model funds = @balance\n  model saved = @balance\n")
    assert_equal(
      ["src/account.parfeb:5:16: `@balance` is the model `funds`, and is not another model"],
      check(files(specification: specification, implementation: implementation))
    )
  end

  # The entries and the keys of one hash are two models, and an implementation names the instance variable of either
  def test_two_models_of_a_hash
    specification = <<~PARFE
      class Table
        model keys :: seq⟨Symbol⟩
        model values :: map⟨Symbol, Integer⟩

        def initialize → void
          ensures keys′ = [] ∧ values′ = {}

        def add(key :: Symbol, value :: Integer) → void
          requires key ∉ values
          modifies keys, values
          ensures  keys′ = keys + [key] ∧ values′ = values + {key => value}
      end
    PARFE
    implementation = <<~PARFE
      class Table
        var @values :: own Hash⟨Symbol, Integer⟩
        model keys = @values->keys
        model values = @values

        def initialize
          @values = new Hash⟨Symbol, Integer⟩()
        end

        def add(key, value)
          modifies @values
          @values[key] = value
        end
      end
    PARFE
    main = "let table = new Table()\ntable.add(:a, 1)\ntable.add(:b, 2)\nassert table->keys = [:a, :b]\n"
    assert_equal [], check({ "table.parfe" => specification, "table.parfeb" => implementation, "main.parfeb" => main })
    implementation = implementation.sub("    modifies @values\n", "")
    [["modifies keys, values", []], ["modifies values", []], ["modifies keys", []]].each do |modifies, errors|
      changed = specification.sub("modifies keys, values", modifies)
      assert_equal errors, check({ "table.parfe" => changed, "table.parfeb" => implementation, "main.parfeb" => main })
    end
  end

  # The callers read the models of the specification, and not the instance variables
  def test_models_of_callers
    assert_equal [], check(files(main: "let account = new Account\naccount.deposit(10)\nassert account->funds = 10\n"))
    errors = check(files(main: "let account = new Account\naccount.deposit(10)\nassert account->funds = 11\n"))
    assert_equal 1, errors.size
    assert_match(/\Asrc\/main\.parfeb:3:0: cannot prove `account->funds = 11`, when account->funds = 10\z/, errors[0])
    implementation = IMPLEMENTATION.sub("add(amount)\n", "add(amount)\n    let size = @memos.size + balance\n")
    assert_equal [], check(files(implementation: implementation))
  end

  # A measure of a specification is read by the specifications and the implementations, and one of an implementation
  # only by the implementations
  def test_measures
    measure = "# The balance after a deposit\nmeasure after(funds :: Integer, amount :: Integer) → Integer ≜\n  funds + amount\n\n"
    specification = measure + SPECIFICATION.sub("ensures  funds′ = funds + amount", "ensures  funds′ = after(funds, amount)")
    main = "let account = new Account\naccount.deposit(10)\nassert account->funds = after(0, 10)\n"
    assert_equal [], check(files(specification: specification, main: main))
    errors = check(files(specification: specification, implementation: IMPLEMENTATION.sub("add(amount)\n", "add(amount + 1)\n")))
    assert_equal 1, errors.size
    assert_match(/\Asrc\/account\.parfeb:17:4: the postcondition `funds′ = after\(funds, amount\)` of `deposit` does not hold, when /, errors[0])

    specification = SPECIFICATION.sub("ensures  funds′ = funds + amount", "ensures  funds′ = after(funds, amount)")
    assert_equal(
      ["spec/account.parfe:13:24: `after` is internal to the implementation, and a specification cannot name it"],
      check(files(specification: specification, implementation: measure + IMPLEMENTATION, main: ""))
    )
    implementation = measure + IMPLEMENTATION.sub("    add(amount)\n", "    add(amount)\n    assert @balance = after(0, @balance)\n")
    assert_equal [], check(files(implementation: implementation))
  end

  # A `model data` of an implementation is internal, as a measure of one is
  def test_model_data
    values = "# The funds\nmodel data wallet(funds :: Integer)\n\n"
    specification = SPECIFICATION.sub("ensures  funds′ = funds + amount", "ensures  wallet(funds′) = wallet(funds + amount)")
    main = "let account = new Account\naccount.deposit(10)\nassert wallet(account->funds) = wallet(10)\n"
    assert_equal [], check(files(specification: values + specification, main: main))
    implementation = IMPLEMENTATION.sub("    add(amount)\n", "    add(amount)\n    assert wallet(@balance).funds = @balance\n")
    assert_equal [], check(files(implementation: values + implementation))
    assert_equal(
      [
        "spec/account.parfe:1:18: `wallet` is internal to the implementation, and a specification cannot name it",
        "spec/account.parfe:15:13: `wallet` is internal to the implementation, and a specification cannot name it",
        "spec/account.parfe:15:32: `wallet` is internal to the implementation, and a specification cannot name it"
      ],
      check(files(specification: "measure size(w :: wallet) → Integer ≜ 1\n\n" + specification, implementation: values + IMPLEMENTATION, main: ""))
    )
  end

  # The specification says what a method changes. The implementation adds `modifies` of the instance variables that no
  # model is, which no contract reads, those that are `var` and those whose objects `self` owns, and of what the
  # specification names, and of nothing else, which the callers would read and the reader of the specification would not.
  def test_modifies_of_an_implementation
    counted = IMPLEMENTATION
      .sub("  let @memos :: own Array⟨frozen String⟩\n", "  let @memos :: own Array⟨frozen String⟩\n  var @deposits :: Integer\n")
      .sub("    @balance = 0\n", "    @balance = 0\n    @deposits = 0\n")
      .sub("    modifies @memos\n", "    modifies @memos, @deposits, @balance, funds\n    @deposits += 1\n")
    assert_equal [], check(files(implementation: counted))
    implementation = IMPLEMENTATION.sub("    modifies @memos\n", "    modifies self, memo\n")
    assert_equal(
      [
        "src/account.parfeb:15:13: `modifies self` of `Account#deposit` is not in its specification, which says what it changes: the implementation adds only the instance variables that no model is, and only those that are `var` or that `self` owns",
        "src/account.parfeb:15:19: `modifies memo` of `Account#deposit` is not in its specification, which says what it changes: the implementation adds only the instance variables that no model is, and only those that are `var` or that `self` owns"
      ],
      check(files(implementation: implementation))
    )
    # A method that the specification trusts, which `parfe review` lists, says what its body assigns
    specification = SPECIFICATION.sub("  def balance → Integer\n", "  trusted def balance → Integer\n")
    implementation = IMPLEMENTATION.sub("  def balance\n", "  def balance\n    modifies @balance\n")
    assert_equal [], check(files(specification: specification, implementation: implementation))
  end

  # A model of a sequence is the elements of an `Array` of the implementation, which the specification does not show
  def test_sequence_model
    specification = <<~PARFE
      class Log
        model lines :: seq⟨Integer⟩

        def initialize → void
          ensures lines′ = []

        def add(line :: Integer) → void
          modifies lines
          ensures lines′ = lines + [line]

        def last → Integer?
          ensures lines.size > 0 ⇒ result = lines[lines.size - 1]
      end
    PARFE
    implementation = <<~PARFE
      class Log
        let @lines :: own Array⟨Integer⟩
        model lines = @lines

        def initialize
          @lines = new Array⟨Integer⟩()
        end

        def add(line)
          @lines << line
        end

        def last
          @lines.last
        end
      end
    PARFE
    main = <<~PARFE
      let log = new Log
      log.add(1)
      log.add(2)
      assert log->lines = [1, 2]
      let last = log.last
      assert last = 2
    PARFE
    assert_equal [], check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main })
    errors = check({ "log.parfe" => specification, "log.parfeb" => implementation.sub("@lines << line", "@lines.unshift(line)"), "main.parfeb" => main })
    assert_equal 1, errors.size
    assert_match(/\Asrc\/log\.parfeb:10:4: the postcondition `lines′ = lines \+ \[line\]` of `add` does not hold/, errors[0])
    errors = check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main.sub("[1, 2]", "[2, 1]") })
    assert_equal ["src/main.parfeb:4:0: cannot prove `log->lines = [2, 1]`"], errors
  end

  # A sum over a model of a sequence is what the callers know of the state, and what the implementation keeps
  def test_sum_of_a_sequence_model
    specification = <<~PARFE
      measure total(lines :: seq⟨Integer⟩) → Integer ≜ Σ line ∈ lines. line

      class Log
        model lines :: seq⟨Integer⟩

        def initialize → void
          ensures lines′ = []

        def add(line :: Integer) → void
          modifies lines
          ensures lines′ = lines + [line]

        def sum → Integer
          ensures result = total(lines)
      end
    PARFE
    implementation = <<~PARFE
      class Log
        let @lines :: own Array⟨Integer⟩
        var @sum :: Integer
        model lines = @lines
        invariant @sum = total(lines)

        def initialize
          @lines = new Array⟨Integer⟩()
          @sum = 0
        end

        def add(line)
          modifies @sum
          @lines << line
          @sum = @sum + line
        end

        def sum
          @sum
        end
      end
    PARFE
    main = <<~PARFE
      let log = new Log
      log.add(1)
      log.add(2)
      let sum = log.sum
      assert sum = 3
    PARFE
    assert_equal [], check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main })
    assert_equal(
      ["src/log.parfeb:15:4: the invariant `@sum = total(lines)` does not hold when `add` returns"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation.sub("@sum = @sum + line", "@sum = @sum + 1"), "main.parfeb" => main }).map do |error|
        error.sub(/, when .*\z/, "")
      end
    )
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `sum = 4`, when sum = 3"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main.sub("sum = 3", "sum = 4") })
    )
    assert_equal(
      ["spec/log.parfe:14:34: a specification does not read `@lines`, which is of the implementation: declare a `model`"],
      check({ "log.parfe" => specification.sub("ensures result = total(lines)", "ensures result = (Σ line ∈ @lines. line)"), "log.parfeb" => implementation, "main.parfeb" => main })
    )
  end

  # A comprehension over a model of a sequence says what a method returns of every element
  def test_comprehension_of_a_sequence_model
    specification = <<~PARFE
      class Log
        model lines :: seq⟨Integer⟩

        def initialize → void
          ensures lines′ = []

        def add(line :: Integer) → void
          modifies lines
          ensures lines′ = lines + [line]

        def doubled → fresh Array⟨Integer⟩ ≜ [line * 2 | line ∈ lines]
      end
    PARFE
    implementation = <<~PARFE
      class Log
        let @lines :: own Array⟨Integer⟩
        model lines = @lines

        def initialize
          @lines = new Array⟨Integer⟩()
        end

        def add(line)
          @lines << line
        end

        def doubled
          @lines.map { |line| line * 2 }
        end
      end
    PARFE
    main = <<~PARFE
      let log = new Log
      log.add(1)
      log.add(2)
      let doubled = log.doubled
      assert doubled->elements = [2, 4]
    PARFE
    assert_equal [], check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main })
    assert_equal(
      ["src/log.parfeb:14:4: `doubled` does not return `[line * 2 | line ∈ lines]`"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation.sub("line * 2", "line + 2"), "main.parfeb" => main }).map do |error|
        error.sub(/, when .*\z/, "")
      end
    )
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `doubled->elements = [2, 5]`"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main.sub("[2, 4]", "[2, 5]") })
    )
    assert_equal(
      ["spec/log.parfe:11:68: a specification does not read `@lines`, which is of the implementation: declare a `model`"],
      check({ "log.parfe" => specification.sub("line ∈ lines]", "line ∈ @lines]"), "log.parfeb" => implementation, "main.parfeb" => main })
    )
    assert_equal(
      ["spec/log.parfe:11:55: a specification does not read `@lines`, which is of the implementation: declare a `model`"],
      check({ "log.parfe" => specification.sub("[line * 2 |", "[line * @lines.size |"), "log.parfeb" => implementation, "main.parfeb" => main })
    )
  end

  # `modifies` of a model of a sequence is of the array that the object owns, which a caller says with the object
  def test_modifies_of_a_sequence_model
    specification = <<~PARFE
      class Log
        model lines :: seq⟨Integer⟩

        def initialize → void
          ensures lines′ = []

        def add(line :: Integer) → void
          modifies lines
          ensures lines′ = lines + [line]
      end
    PARFE
    implementation = <<~PARFE
      class Log
        let @lines :: own Array⟨Integer⟩
        model lines = @lines

        def initialize
          @lines = new Array⟨Integer⟩()
        end

        def add(line)
          @lines << line
        end
      end
    PARFE
    writer_specification = <<~PARFE
      class Writer
        def write(log :: Log) → void
          modifies log
          ensures log->lines′ = log->lines + [1, 2]
      end
    PARFE
    writer = <<~PARFE
      class Writer
        def write(log)
          log.add(1)
          log.add(2)
        end
      end
    PARFE
    main = <<~PARFE
      let log = new Log
      new Writer().write(log)
      assert log->lines = [1, 2]
    PARFE
    files = { "log.parfe" => specification, "log.parfeb" => implementation, "writer.parfe" => writer_specification, "writer.parfeb" => writer, "main.parfeb" => main }
    assert_equal [], check(files)
    assert_equal(
      ["src/writer.parfeb:3:8: `add` changes what `log` owns, which is not in the `modifies` of `write`", "src/writer.parfeb:4:8: `add` changes what `log` owns, which is not in the `modifies` of `write`"],
      check(files.merge({ "writer.parfe" => writer_specification.sub("    modifies log\n", "") }))
    )
  end

  # `modifies self` of a specification is of the object as a whole, which a caller says of the object too
  def test_modifies_self_of_a_specification
    specification = <<~PARFE
      interface Shape
        abstract def scale(factor :: Integer) → void
          modifies self
      end

      class Square
        implements Shape

        model side :: Integer

        def initialize(length :: Integer) → void
          ensures side′ = length

        def scale(factor :: Integer) → void
          modifies self
          ensures  side′ = side + factor
      end

      class Tools
        def double(shape :: Shape) → void
          modifies shape
      end
    PARFE
    implementation = <<~PARFE
      class Square
        var @side :: Integer
        model side = @side

        def initialize(length)
          @side = length
        end

        def scale(factor)
          @side = @side + factor
        end
      end

      class Tools
        def double(shape)
          shape.scale(2)
        end
      end
    PARFE
    main = <<~PARFE
      let square = new Square(2)
      square.scale(1)
      assert square->side = 3
      new Tools().double(square)
    PARFE
    files = { "shapes.parfe" => specification, "shapes.parfeb" => implementation, "main.parfeb" => main }
    assert_equal [], check(files)
    assert_equal(
      ["src/shapes.parfeb:10:4: `scale` assigns `@side`: add `modifies @side`"],
      check(files.merge({ "shapes.parfe" => specification.sub("    modifies self\n    ensures  side′", "    ensures  side′") }))
    )
    assert_equal(
      ["src/shapes.parfeb:16:10: `scale` changes `shape`, which is not in the `modifies` of `double`"],
      check(files.merge({ "shapes.parfe" => specification.sub("    modifies shape\n", "") }))
    )
  end

  # A method of a class of a specification overrides the one of the superclass with `override`, and is compared with
  # it where the specification declares it
  def test_class_methods_of_a_specification_that_override
    reader = <<~PARFE
      class Reader
        overridable def self.width(count :: Integer) → Integer
          requires count ≥ 0
          ensures  result ≥ count

        overridable def self.pick⟨S < Reader⟩(value :: S, other :: Reader) → Reader

        def self.build → Integer
          ensures result ≥ 1
      end
    PARFE
    reader_implementation = <<~PARFE
      class Reader
        def self.width(count)
          count
        end

        def self.pick(value, other)
          value
        end

        def self.build
          width(1)
        end
      end
    PARFE
    wide = <<~PARFE
      class Wide < Reader
        override def self.width(count :: Integer) → Integer
          requires count ≥ 0
          ensures  result > count

        override def self.pick⟨S < Reader⟩(value :: Reader, other :: Reader) → Reader
      end
    PARFE
    wide_implementation = <<~PARFE
      class Wide
        def self.width(count)
          super(count) + 1
        end

        def self.pick(value, other)
          other
        end
      end
    PARFE
    main = <<~PARFE
      let width = Wide.build
      assert width ≥ 1
    PARFE
    files = {
      "reader.parfe" => reader, "reader.parfeb" => reader_implementation, "wide.parfe" => wide, "wide.parfeb" => wide_implementation,
      "main.parfeb" => main
    }
    assert_equal [], check(files)
    assert_equal(
      [
        "spec/wide.parfe:2:11: `self.width` overrides `Reader.width`: write `override`",
        "src/wide.parfeb:2:11: `self.width` overrides `Reader.width`: write `override`"
      ],
      check(files.merge({ "wide.parfe" => wide.sub("  override def self.width", "  def self.width") }))
    )
    assert_equal(
      [
        "spec/wide.parfe:2:20: `self.width` is not compatible with `Reader.width`: it does not ensure `result ≥ count`, which the parent does",
        "src/wide.parfeb:2:11: `self.width` is not compatible with `Reader.width`: it does not ensure `result ≥ count`, which the parent does"
      ],
      check(files.merge({ "wide.parfe" => wide.sub("ensures  result > count", "ensures  result ≥ 0") })).map { |error| error.sub(/, when .*\z/, "") }
    )
    assert_equal(
      ["spec/reader.parfe:2:20: `self.width` is a method of the class, which is not `abstract`"],
      check(
        files.merge(
          {
            "reader.parfe" => reader.sub("  overridable def self.width", "  abstract def self.width"),
            "reader.parfeb" => reader_implementation.sub("  def self.width(count)\n    count\n  end\n\n", "")
          }
        )
      )
    )
  end

  def test_code_in_a_specification
    specification = SPECIFICATION.sub("    ensures result = funds\n", "    funds\n  end\n")
    assert_equal(
      ["spec/account.parfe:8:4: a specification has no code: write it in the implementation, the `.parfeb` file"],
      check(files(specification: specification))
    )
    specification = SPECIFICATION.sub("  invariant", "  var @balance :: Integer\n  invariant")
    assert_equal(
      ["spec/account.parfe:3:2: an instance variable is declared in the implementation, the `.parfeb` file"],
      check(files(specification: specification))
    )
    specification = SPECIFICATION.sub("  def balance", "  private def balance")
    assert_equal(
      ["spec/account.parfe:7:2: a private method is declared in the implementation, the `.parfeb` file"],
      check(files(specification: specification))
    )
  end

  def test_method_without_implementation
    implementation = IMPLEMENTATION.sub("  def balance\n    @balance\n  end\n", "")
    assert_equal ["spec/account.parfe:7:6: `Account#balance` has no implementation"], check(files(implementation: implementation, main: ""))
  end

  # A method with a formula that no implementation has is written by the formula, where the Ruby computes it
  def test_methods_written_by_their_formulas
    specification = <<~PARFE
      class Counter
        model count :: Integer

        def initialize(first :: Integer) → void
          ensures count′ = first

        def count_of → Integer ≜ count

        def sum(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum(n - 1) + n
          decreases n

        def self.six → bool ≜ new_sum(3) = 6

        def self.new_sum(n :: Integer) → Integer ≜ n + n
      end
    PARFE
    implementation = <<~PARFE
      class Counter
        let @count :: Integer
        model count = @count

        def initialize(first)
          @count = first
        end

        def count_of
          @count
        end
      end

      class Reader
        def read → Integer
          ensures result = 6
          new Counter(1).sum(3)
        end
      end
    PARFE
    project = ->(from = "", to = "") { { "counter.parfe" => specification, "counter.parfeb" => implementation.sub(from, to) } }
    assert_equal [], check(project.())
    assert_equal(
      ["spec/counter.parfe:7:6: `Counter#count_of` has no implementation, and the Ruby does not have the model `count` of its formula"],
      check(project.("  def count_of\n    @count\n  end\n", ""))
    )
    # An implementation can have another body, which is proved to return what the formula is
    other = "  def sum(n)\n    n <= 0 ? 0 : n + sum(n - 1)\n  end\nend\n\nclass Reader"
    assert_equal [], check(project.("end\n\nclass Reader", other))
    assert_equal(
      ["src/counter.parfeb:13:4: `sum` does not return `if n ≤ 0 then 0 else sum(n - 1) + n`"],
      check(project.("end\n\nclass Reader", other.sub(": n +", ": n + 1 +"))).map { |line| line.sub(/, when.*/, "") }
    )
    specification = specification.sub("≜ if n ≤ 0", "≜ if n.to_s = \"0\"")
    assert_equal(
      ["spec/counter.parfe:9:6: `Counter#sum` has no implementation, and the Ruby does not have `\"0\"` of its formula"], check(project.())
    )
  end

  def test_public_method_without_specification
    implementation = IMPLEMENTATION.sub("private def add", "def add")
    assert_equal(
      ["src/account.parfeb:20:6: `Account#add` is not in the specification of `Account`: declare it there, or make it `private`"],
      check(files(implementation: implementation))
    )
    implementation = IMPLEMENTATION.sub("  def initialize\n", "  attr_reader :memos\n  def initialize\n")
    assert_equal(
      ["src/account.parfeb:5:14: `Account#memos` is not in the specification of `Account`: declare it there, or do not define it"],
      check(files(implementation: implementation))
    )
  end

  # The types, the modifiers, and what the callers prove are written once, in the specification
  def test_written_in_the_specification
    implementation = IMPLEMENTATION.sub("def balance\n", "overridable def balance → Integer\n")
    assert_equal(
      [
        "src/account.parfeb:10:18: the modifiers of `Account#balance` are written in the specification",
        "src/account.parfeb:10:30: the return type of `Account#balance` is written in the specification"
      ],
      check(files(implementation: implementation, main: ""))
    )
    implementation = IMPLEMENTATION.sub("def deposit(amount, memo: \"\")\n", "def deposit(amount :: Integer, memo: \"\")\n    requires amount > 1\n")
    assert_equal(
      [
        "src/account.parfeb:15:4: `requires` of `Account#deposit` is written in the specification: an implementation cannot ask for more",
        "src/account.parfeb:14:13: the types of the parameters of `Account#deposit` are written in the specification"
      ],
      check(files(implementation: implementation, main: ""))
    )
    implementation = IMPLEMENTATION.sub("class Account\n", "class Account < Object\n  mix Comparable\n")
    assert_equal(
      [
        "src/account.parfeb:1:16: the superclass of `Account` is written in its specification",
        "src/account.parfeb:2:2: `mix Comparable` is written in the specification of `Account`"
      ],
      check(files(implementation: implementation))
    )
    assert_equal(
      ["src/counted.parfeb:2:2: `self :: Object` is written in the specification of `Counted`"],
      check({ "counted.parfe" => "module Counted\nend\n", "counted.parfeb" => "module Counted\n  self :: Object\nend\n" })
    )
  end

  # The contract reads the names of the parameters, and the callers the default values
  def test_parameters
    implementation = IMPLEMENTATION.sub("def deposit(amount, memo: \"\")", "def deposit(value, memo: \"\")").sub("add(amount)", "add(value)")
    assert_equal(
      ["src/account.parfeb:14:13: the parameters of `Account#deposit` are (amount, memo: …) in the specification"],
      check(files(implementation: implementation, main: ""))
    )
    implementation = IMPLEMENTATION.sub("memo: \"\")", "memo: \"none\")")
    assert_equal(
      ["src/account.parfeb:14:28: the default value of `memo` of `Account#deposit` is `\"\"` in the specification"],
      check(files(implementation: implementation, main: ""))
    )
  end

  def test_trusted
    implementation = IMPLEMENTATION.sub("private def add(amount :: Integer) → void", "private trusted def add(amount :: Integer) → void")
    assert_equal(
      ["src/account.parfeb:20:22: `trusted` is written in a specification, a `.parfe` file"],
      check(files(implementation: implementation))
    )
    assert_equal(
      ["src/main.parfeb:1:0: `extern` is written in a specification, a `.parfe` file"],
      check(files(main: "extern\n  class Other\n  end\nend\n"))
    )
  end

  # The specification of a class says whether its exceptions are checked, and an internal class says it itself
  def test_unchecked_classes
    specification = "class Failure < StandardError\nend\n"
    assert_equal(
      ["src/failure.parfeb:1:16: `unchecked` is written in the specification of `Failure`"],
      check({ "failure.parfe" => specification, "failure.parfeb" => "unchecked class Failure\nend\n" })
    )
    assert_equal [], check({ "failure.parfe" => specification, "main.parfeb" => "unchecked class Bug < StandardError\nend\n\nraise new Bug(\"stop\")\n" })
  end

  # A reader of the implementation has the type that the specification declares
  def test_attributes
    specification = "class Point\n  def initialize(x :: Integer) → void\n  def x → Integer\nend\n"
    implementation = "class Point\n  let @x :: Integer\n  attr_reader :x\n  def initialize(x)\n    @x = x\n  end\nend\n"
    main = "let point = new Point(1)\nlet x = point.x :: Integer\n"
    assert_equal [], check({ "point.parfe" => specification, "point.parfeb" => implementation, "main.parfeb" => main })
    assert_equal(
      ["src/point.parfeb:3:14: `x` is `def x → String` in the specification, and `:x` is not of this type"],
      check({ "point.parfe" => specification.sub("def x → Integer", "def x → String"), "point.parfeb" => implementation })
    )
  end

  # An attribute proves nothing, so it does not define a method whose specification says more than its type
  def test_attributes_of_methods_with_contracts
    specification = <<~PARFE
      class Counter
        def initialize → void
        def count → Integer
          ensures result = 1
        def total → Integer ≜ 1
        protected def hidden → Integer
        def limit=(value :: Integer) → Integer
        def level → Integer
        def level=(value :: Integer) → Integer
      end
    PARFE
    implementation = <<~PARFE
      class Counter
        let @count :: Integer
        let @total :: Integer
        let @hidden :: Integer
        var @limit :: Integer
        var @level :: Integer
        attr_reader :count, :total, :hidden
        attr_writer :limit
        attr_accessor :level
        def initialize
          @count = 5
          @total = 5
          @hidden = 5
          @limit = 5
          @level = 5
        end
      end
    PARFE
    assert_equal(
      [
        "src/counter.parfeb:7:14: `Counter#count` has a contract in the specification, which `attr_reader` does not prove: write the method with `def`",
        "src/counter.parfeb:7:22: `Counter#total` has a contract in the specification, which `attr_reader` does not prove: write the method with `def`",
        "src/counter.parfeb:7:30: `Counter#hidden` is `protected` in the specification, and `attr_reader` makes it public: write the method with `def`"
      ],
      check({ "counter.parfe" => specification, "counter.parfeb" => implementation })
    )
  end

  # Ruby has the method that is written last, so a class has a method and an attribute of one name in no order
  def test_attributes_of_implemented_methods
    specification = "class Point\n  def initialize → void\n  def x → Integer\nend\n"
    reader = "  attr_reader :x\n"
    method = "  def x\n    1\n  end\n"
    implementation = "class Point\n  let @x :: Integer\n  def initialize\n    @x = 5\n  end\nMEMBERS\nend\n"
    files = ->(members) { { "point.parfe" => specification, "point.parfeb" => implementation.sub("MEMBERS\n", members) } }
    assert_equal [], check(files.(reader))
    assert_equal [], check(files.(method))
    assert_equal ["src/point.parfeb:9:14: `Point#x` is already implemented"], check(files.(method + reader))
    assert_equal ["src/point.parfeb:7:6: `Point#x` is already implemented"], check(files.(reader + method))
    assert_equal ["src/point.parfeb:7:14: `Point#x` is already implemented"], check(files.(reader + reader))
    assert_equal ["src/point.parfeb:9:6: `Point#x` is already implemented"], check(files.(method + method))
  end

  # A class of an implementation alone is internal: the implementations use it, and the specifications do not see it
  def test_internal_class
    helper = <<~PARFE
      class Doubler
        def double(value :: Integer) → Integer
          ensures result = value * 2
          value * 2
        end
      end
    PARFE
    implementation = IMPLEMENTATION.sub("add(amount)\n", "let doubler = new Doubler\n    add(doubler.double(amount) - amount)\n")
    assert_equal [], check(files(implementation: implementation).merge("doubler.parfeb" => helper))
    specification = SPECIFICATION.sub("def balance → Integer", "def balance → Integer | Doubler")
    assert_equal(
      ["spec/account.parfe:7:28: `Doubler` is internal to the implementation, and a specification cannot name it"],
      check(files(specification: specification).merge("doubler.parfeb" => helper))
    )
  end

  # A type alias of an implementation is internal: one that it declares in a class takes the place of one of the top
  # level for the code of the class, and not for the specification, which would mean another type
  def test_type_aliases
    specification = <<~PARFE
      type small = { n :: Integer where n ≤ 10 }

      class Box
        def get → small
      end
    PARFE
    implementation = <<~PARFE
      class Box
        type large = { n :: Integer where n ≤ 100 }

        def get
          half(10)
        end

        private def half(n :: large) → large
          requires n ≥ 0
          ensures result ≤ n
          n / 2
        end
      end
    PARFE
    assert_equal [], check({ "box.parfe" => specification, "box.parfeb" => implementation })
    shadowing = implementation.sub("  type large = { n :: Integer where n ≤ 100 }\n", "  type small = Integer\n  type large = Integer\n")
    assert_equal(
      ["spec/box.parfe:4:14: `Box::small` is internal to the implementation, and a specification cannot name it"],
      check({ "box.parfe" => specification, "box.parfeb" => shadowing })
    )
    # So does the type of the variable of `∀`
    quantified = specification.sub("  def get → small\n", "  def get → small\n    ensures ∀ x :: large ∈ [result]. x ≤ 10\n")
    assert_equal(
      [
        "spec/box.parfe:5:21: `Box::large` is internal to the implementation, and a specification cannot name it",
        "spec/box.parfe:5:21: `x` is `Box::large`, and the elements of `[result]` are `small`"
      ],
      check({ "box.parfe" => quantified, "box.parfeb" => implementation })
    )
    assert_equal(
      ["src/box.parfeb:1:0: `small` is already declared"],
      check({ "box.parfe" => specification, "box.parfeb" => "type small = Integer\n\n" + implementation })
    )
  end

  # The methods of a `data` are implemented in a class of its name
  def test_data
    specification = "data Money(cents :: Integer)\n  def double → Money\nend\n"
    implementation = "class Money\n  def double\n    new Money(cents: cents * 2)\n  end\nend\n"
    main = "let money = new Money(cents: 2).double\nputs money.cents\n"
    assert_equal [], check({ "money.parfe" => specification, "money.parfeb" => implementation, "main.parfeb" => main })
  end

  # The types of a specification are read where it is written, and the body where it is written
  def test_imports
    specification = <<~PARFE
      module Shop
        module Prices
          data Price(cents :: Integer)
          end
        end

        class Item
          import Prices::{Price}

          def initialize(price :: Price) → void
          def price → Price
        end
      end
    PARFE
    implementation = <<~PARFE
      module Shop
        class Item
          let @price :: Prices::Price

          def initialize(price)
            @price = price
          end

          def price
            @price
          end
        end
      end
    PARFE
    assert_equal [], check({ "item.parfe" => specification, "item.parfeb" => implementation })
  end

  def test_methods_with_formulas
    specification = <<~PARFE
      measure total(lines :: seq⟨Integer⟩) → Integer ≜ Σ line ∈ lines. line

      class Log
        model lines :: seq⟨Integer⟩

        def initialize → void
          ensures lines′ = []

        def sum → Integer ≜ total(lines)

        def empty? → bool ≜ lines.size = 0

        def add(line :: Integer) → void
          modifies lines
          ensures sum′ = sum + line ∧ ¬empty?′
      end
    PARFE
    implementation = <<~PARFE
      class Log
        let @lines :: own Array⟨Integer⟩
        var @sum :: Integer
        model lines = @lines
        invariant @sum = total(lines)

        def initialize
          @lines = new Array⟨Integer⟩()
          @sum = 0
        end

        def sum
          @sum
        end

        def empty?
          @lines.empty?
        end

        def add(line)
          modifies @sum
          @lines << line
          @sum = @sum + line
        end
      end
    PARFE
    main = <<~PARFE
      let log = new Log
      assert log.empty?
      log.add(1)
      log.add(2)
      assert log.sum = 3 ∧ ¬log.empty?
      let sum = log.sum
      assert sum = 3
    PARFE
    assert_equal [], check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main })
    # The body returns what the formula of the specification is
    assert_equal(
      ["src/log.parfeb:13:4: `sum` does not return `total(lines)`"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation.sub("  @sum\n", "  @sum + 1\n"), "main.parfeb" => main }).map do |error|
        error.sub(/, when .*\z/, "")
      end
    )
    assert_equal(
      ["src/log.parfeb:17:4: `empty?` does not return `lines.size = 0`, when result = false, lines.size = 0"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation.sub("@lines.empty?", "false"), "main.parfeb" => "" })
    )
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `log.sum = 4 ∧ ¬log.empty?`, when log.sum = 3, log.empty? = false"],
      check({ "log.parfe" => specification, "log.parfeb" => implementation, "main.parfeb" => main.sub("log.sum = 3", "log.sum = 4") })
    )
    # The formula is of the specification, over the models
    assert_equal(
      [
        "src/log.parfeb:12:14: the return type of `Log#sum` is written in the specification",
        "src/log.parfeb:12:26: the formula of `Log#sum` is written in the specification"
      ],
      check({ "log.parfe" => specification, "log.parfeb" => implementation.sub("def sum\n", "def sum → Integer ≜ @sum\n"), "main.parfeb" => main })
    )
    assert_equal(
      ["spec/log.parfe:9:26: a specification does not read `@sum`, which is of the implementation: declare a `model`"],
      check({ "log.parfe" => specification.sub("≜ total(lines)", "≜ @sum"), "log.parfeb" => implementation, "main.parfeb" => main })
    )
    # A method with a formula of the implementation is internal
    cached = implementation.sub("  def sum\n", "  private def cached → Integer ≜ @sum\n    @sum\n  end\n\n  def sum\n    ensures result = cached\n")
    assert_equal [], check({ "log.parfe" => specification, "log.parfeb" => cached, "main.parfeb" => main })
    assert_equal(
      ["spec/log.parfe:9:26: `cached` is internal to the implementation, and a specification cannot name it"],
      check({ "log.parfe" => specification.sub("≜ total(lines)", "≜ cached"), "log.parfeb" => cached, "main.parfeb" => "" })
    )
  end

  def test_data_values
    specification = <<~PARFE
      data Entry(kind :: :deposit | :withdrawal, amount :: Integer, memo :: frozen String)
      end

      class Account
        model entries :: seq⟨Entry⟩

        def initialize → void
          ensures entries′ = []

        def deposit(amount :: Integer, memo :: frozen String) → void
          modifies entries
          ensures  entries′ = entries + [Entry(:deposit, amount, memo)]

        def last → Entry
          requires entries.size > 0
          ensures  result = entries[entries.size - 1]
      end
    PARFE
    implementation = <<~PARFE
      data Note(text :: Symbol)
      end

      class Account
        let @entries :: own Array⟨Entry⟩
        model entries = @entries

        def initialize
          @entries = new Array⟨Entry⟩()
        end

        def deposit(amount, memo)
          ensures Note(:added).text = :added
          @entries << new Entry(kind: :deposit, amount: amount, memo: memo)
        end

        def last
          @entries.fetch(@entries.size - 1)
        end
      end
    PARFE
    main = <<~PARFE
      let account = new Account
      let memo = "salary"
      account.deposit(100, memo)
      let last = account.last
      assert last = Entry(:deposit, 100, memo)
      assert last.amount = 100
    PARFE
    assert_equal [], check({ "ledger.parfe" => specification, "ledger.parfeb" => implementation, "main.parfeb" => main })
    # The body writes the value that the specification says, and the caller reads it
    assert_equal(
      ["src/ledger.parfeb:14:4: the postcondition `entries′ = entries + [Entry(:deposit, amount, memo)]` of `deposit` does not hold"],
      check({ "ledger.parfe" => specification, "ledger.parfeb" => implementation.sub("kind: :deposit", "kind: :withdrawal"), "main.parfeb" => main }).map do |error|
        error.sub(/, when .*\z/, "")
      end
    )
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `last = Entry(:deposit, 101, memo)`"],
      check({ "ledger.parfe" => specification, "ledger.parfeb" => implementation, "main.parfeb" => main.sub("Entry(:deposit, 100", "Entry(:deposit, 101") })
    )
    # A value of a specification is written with what the specification reads, and is of a `data` that it declares
    assert_equal(
      ["spec/ledger.parfe:12:53: a specification does not read `@count`, which is of the implementation: declare a `model`"],
      check({ "ledger.parfe" => specification.sub("amount, memo)]", "@count, memo)]"), "ledger.parfeb" => implementation, "main.parfeb" => main })
    )
    assert_equal(
      ["spec/ledger.parfe:16:13: `Note` is internal to the implementation, and a specification cannot name it"],
      check({
        "ledger.parfe" => specification.sub("ensures  result = entries[entries.size - 1]", "ensures  Note(:read).text = :read"),
        "ledger.parfeb" => implementation, "main.parfeb" => ""
      })
    )
  end

  def test_raises_when
    specification = <<~PARFE
      class Overdraft < StandardError
      end

      class Account
        model funds :: Integer
        invariant funds ≥ 0

        def initialize(opening :: Integer) → void
          requires opening ≥ 0
          ensures  funds′ = opening

        def balance → Integer ≜ funds

        def withdraw(amount :: Integer) → void
          requires amount > 0
          modifies funds
          raises   Overdraft when amount > balance
          ensures  balance′ = balance - amount
      end
    PARFE
    implementation = <<~PARFE
      class Account
        var @funds :: Integer
        model funds = @funds

        def initialize(opening)
          @funds = opening
        end

        def balance
          @funds
        end

        def withdraw(amount)
          raise new Overdraft("the balance is \#{@funds}") if amount > @funds
          @funds = @funds - amount
        end
      end
    PARFE
    main = <<~PARFE
      let account = new Account(100)
      account.withdraw(30)
      assert account.balance = 70
      account.withdraw(71)
      assert false
    PARFE
    assert_equal [], check({ "account.parfe" => specification, "account.parfeb" => implementation, "main.parfeb" => main })
    # The body raises with the condition of the specification, and only with it
    assert_equal(
      [
        "src/account.parfeb:15:4: `withdraw` returns when `amount > balance`, and it raises `Overdraft` then",
        "src/account.parfeb:15:4: the invariant `funds ≥ 0` does not hold when `withdraw` returns"
      ],
      check({
        "account.parfe" => specification, "account.parfeb" => implementation.sub("if amount > @funds", "if amount > @funds + 1"), "main.parfeb" => ""
      }).map { |error| error.sub(/, when .*\z/, "") }
    )
    assert_equal(
      ["src/account.parfeb:14:4: `withdraw` raises `Overdraft` only when `amount > balance`"],
      check({
        "account.parfe" => specification, "account.parfeb" => implementation.sub("if amount > @funds", "if amount >= @funds"), "main.parfeb" => ""
      }).map { |error| error.sub(/, when .*\z/, "") }
    )
    # A call that does not have the condition does not raise, and one that can have it is not known to return
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `false`"],
      check({ "account.parfe" => specification, "account.parfeb" => implementation, "main.parfeb" => main.sub("withdraw(71)", "withdraw(70)") })
    )
    # The condition is written in the specification
    assert_equal(
      ["src/account.parfeb:14:4: `raises` of `Account#withdraw` is written in the specification"],
      check({
        "account.parfe" => specification,
        "account.parfeb" => implementation.sub("def withdraw(amount)\n", "def withdraw(amount)\n    raises Overdraft when amount > @funds\n"),
        "main.parfeb" => main
      })
    )
    assert_equal(
      ["spec/account.parfe:17:37: a specification does not read `@funds`, which is of the implementation: declare a `model`"],
      check({ "account.parfe" => specification.sub("when amount > balance", "when amount > @funds"), "account.parfeb" => implementation, "main.parfeb" => main })
    )
  end

  # `diverges` is of the specification, which its callers read, and code at the top of a file may not end
  def test_diverges
    specification = <<~PARFE
      class Server
        def self.serve(port :: Integer) → void
          raises IOError, SystemCallError
          diverges

        def self.start → void
          raises IOError, SystemCallError

        def self.ping → Integer
      end
    PARFE
    implementation = <<~PARFE
      class Server
        def self.serve(port)
          while true
            puts port
            puts port + 1
          end
        end

        def self.start
          puts ping
        end

        def self.ping
          1
        end
      end
    PARFE
    main = <<~PARFE
      Server.start
      Server.serve(80)
    PARFE
    assert_equal [], check({ "server.parfe" => specification, "server.parfeb" => implementation, "main.parfeb" => main })
    assert_equal(
      ["src/server.parfeb:10:4: `Server.serve` may not end (`diverges`), so `start`, which calls it, says `diverges` too"],
      check({ "server.parfe" => specification, "server.parfeb" => implementation.sub("puts ping", "serve(ping)"), "main.parfeb" => main })
    )
    assert_equal(
      ["src/server.parfeb:14:4: `diverges` of `Server.ping` is written in the specification"],
      check({
        "server.parfe" => specification,
        "server.parfeb" => implementation.sub("def self.ping\n", "def self.ping\n    diverges\n"),
        "main.parfeb" => main
      })
    )
  end

  # `decreases trusted` is written in the specification or in the implementation, as `decreases` is
  def test_decreases_trusted
    specification = <<~PARFE
      class Reader
        def self.read(n :: Integer) → Integer
          decreases trusted

        def self.skip(n :: Integer) → Integer
      end
    PARFE
    implementation = <<~PARFE
      class Reader
        def self.read(n)
          n > 0 ? read(n) : 0
        end

        def self.skip(n)
          n > 0 ? skip(n) : 0
        end
      end
    PARFE
    main = <<~PARFE
      puts Reader.read(1) + Reader.skip(1)
    PARFE
    assert_equal(
      ["src/reader.parfeb:6:11: `Reader.skip` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"],
      check({ "reader.parfe" => specification, "reader.parfeb" => implementation, "main.parfeb" => main })
    )
    assert_equal(
      [],
      check({
        "reader.parfe" => specification,
        "reader.parfeb" => implementation.sub("def self.skip(n)\n", "def self.skip(n)\n    decreases trusted\n"),
        "main.parfeb" => main
      })
    )
    assert_equal(
      [
        "src/reader.parfeb:3:4: a method has one `decreases`",
        "src/reader.parfeb:7:11: `Reader.skip` calls itself: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ],
      check({
        "reader.parfe" => specification,
        "reader.parfeb" => implementation.sub("def self.read(n)\n", "def self.read(n)\n    decreases trusted\n"),
        "main.parfeb" => main
      })
    )
  end

  # `blk keeps self` is a clause of the specification: the block of a call does not change the bag, and `each` knows
  # its array after the block
  def test_keeps
    specification = <<~PARFE
      class Bag
        def initialize → void

        def each(&blk :: λ(Integer) → void) → void
          blk keeps self

        def add(item :: Integer) → void
          modifies self
      end
    PARFE
    implementation = <<~PARFE
      class Bag
        let @items :: own Array⟨Integer⟩

        def initialize
          @items = new Array⟨Integer⟩()
        end

        def each(&blk)
          @items.each { |item| yield item }
        end

        def add(item)
          @items << item
        end
      end
    PARFE
    main = <<~PARFE
      let bag = new Bag()
      bag.add(1)
      var total = 0
      bag.each { |item| total += item }
      puts total
    PARFE
    assert_equal [], check({ "bag.parfe" => specification, "bag.parfeb" => implementation, "main.parfeb" => main })
    assert_equal(
      ["src/main.parfeb:4:9: the block of `each` can change `bag` at the end of the block, and `each` says that its block keeps it"],
      check({ "bag.parfe" => specification, "bag.parfeb" => implementation, "main.parfeb" => main.sub("total += item", "bag.add(item)") })
    )
    assert_equal(
      ["src/bag.parfeb:9:4: `blk keeps` of `Bag#each` is written in the specification: an implementation cannot ask for more"],
      check({
        "bag.parfe" => specification,
        "bag.parfeb" => implementation.sub("def each(&blk)\n", "def each(&blk)\n    blk keeps self\n"),
        "main.parfeb" => main
      })
    )
    assert_equal(
      ["src/bag.parfeb:9:4: `blk leaves` of `Bag#each` is written in the specification, which its callers read"],
      check({
        "bag.parfe" => specification,
        "bag.parfeb" => implementation.sub("def each(&blk)\n", "def each(&blk)\n    blk leaves ensures true\n"),
        "main.parfeb" => main
      })
    )
  end

  # `calls` says what a method of `extern` calls, and a method with a body is read
  def test_calls
    specification = <<~PARFE
      class Bag
        def initialize → void

        def show → String

        def same(other :: unknown) → bool
          calls == of other
      end
    PARFE
    implementation = <<~PARFE
      class Bag
        def initialize
        end

        def show
          [self].join(",")
        end

        def same(other)
          true
        end
      end
    PARFE
    assert_equal(
      ["spec/bag.parfe:7:4: `calls` is written of the methods of `extern`, whose bodies are not read"],
      check({ "bag.parfe" => specification, "bag.parfeb" => implementation })
    )
    assert_equal(
      ["src/bag.parfeb:6:4: `calls` is written of the methods of `extern`, whose bodies are not read"],
      check({
        "bag.parfe" => specification.sub("\n      calls == of other", ""),
        "bag.parfeb" => implementation.sub("def show\n", "def show\n    calls to_s of self\n")
      })
    )
  end

  def test_constraints
    specification = <<~PARFE
      class Journal
        model lines :: seq⟨Integer⟩

        constraint lines ⊑ lines′

        def initialize → void
          ensures lines′ = []

        def add(line :: Integer) → void
          modifies lines
          ensures  lines′ = lines + [line]

        # Changes the lines somehow
        def tidy → void
          modifies lines
      end
    PARFE
    implementation = <<~PARFE
      class Journal
        let @lines :: own Array⟨Integer⟩
        var @count :: Integer
        model lines = @lines
        constraint @count′ ≥ @count

        def initialize
          @lines = new Array⟨Integer⟩()
          @count = 0
        end

        def add(line)
          modifies @count
          @lines << line
          @count = @count + 1
        end

        def tidy
          @lines << 0
        end
      end
    PARFE
    main = <<~PARFE
      let journal = new Journal()
      journal.add(5)
      journal.tidy
      assert journal->lines[0] = 5
      assert journal->lines.size = 1
    PARFE
    # A caller knows the constraint of the specification after a method that says nothing else
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `journal->lines.size = 1`"],
      check({ "journal.parfe" => specification, "journal.parfeb" => implementation, "main.parfeb" => main }).map { |error| error.sub(/, when .*\z/, "") }
    )
    # The bodies keep the constraint of the specification and the one of the implementation
    assert_equal(
      ["src/journal.parfeb:19:4: the constraint `lines ⊑ lines′` does not hold when `tidy` returns"],
      check({ "journal.parfe" => specification, "journal.parfeb" => implementation.sub("@lines << 0", "@lines.clear"), "main.parfeb" => "" })
    )
    assert_equal(
      ["src/journal.parfeb:15:4: the constraint `@count′ ≥ @count` does not hold when `add` returns"],
      check({
        "journal.parfe" => specification, "journal.parfeb" => implementation.sub("@count = @count + 1", "@count = @count - 1"), "main.parfeb" => ""
      }).map { |error| error.sub(/, when .*\z/, "") }
    )
    # A constraint of a specification reads the models
    assert_equal(
      ["spec/journal.parfe:4:13: a specification does not read `@lines`, which is of the implementation: declare a `model`"],
      check({
        "journal.parfe" => specification.sub("constraint lines ⊑ lines′", "constraint @lines->elements ⊑ lines′"), "journal.parfeb" => implementation, "main.parfeb" => ""
      })
    )
  end

  def test_refinements_of_parameters
    specification = <<~PARFE
      # The entries that a window shows
      class Window
        model entries :: seq⟨Integer⟩

        def initialize → void
          ensures entries′ = []

        def push(value :: Integer where value ≠ 0) → void
          modifies entries
          ensures  entries′ = entries + [value]

        # The entry at the index, counted from the first
        def at(index :: Integer where index ≥ 0) → Integer
          requires index < entries.size
          ensures  result = entries[index]

        # The sum of the two, each scaled
        def scaled(
          left :: Integer where left ≥ 0,
          by = 2 :: Integer where by > 0,
          offset: 0 :: Integer where offset ≥ 0,
          limit: :: Integer where limit > 0
        ) → Integer
          ensures result = left + by + offset
          ensures result ≥ 0
      end
    PARFE
    implementation = <<~PARFE
      class Window
        let @entries :: own Array⟨Integer⟩

        model entries = @entries

        def initialize
          @entries = new Array⟨Integer⟩()
        end

        def push(value)
          @entries << value
        end

        def at(index)
          @entries.fetch(index)
        end

        def scaled(
          left,
          by = 2,
          offset: 0,
          limit:
        )
          left + by + offset
        end
      end
    PARFE
    main = <<~PARFE
      let window = new Window()
      window.push(3)
      window.push(-4)
      let first = window.at(0)
      assert first = 3
      let total = window.scaled(first, 2, offset: 0, limit: 9)
      assert total = 5
      let more = window.scaled(first, 3, offset: 1, limit: 9)
      assert more = 7
      puts first
      puts total
      puts more
    PARFE
    assert_equal [], check({ "window.parfe" => specification, "window.parfeb" => implementation, "main.parfeb" => main })
    # A call proves the refinement of each parameter
    assert_equal(
      [
        "src/main.parfeb:3:12: `0` may not be `{ value :: Integer where value ≠ 0 }`",
        "src/main.parfeb:4:23: `-1` may not be `{ index :: Integer where index ≥ 0 }`",
        "src/main.parfeb:9:25: `-4` may not be `{ left :: Integer where left ≥ 0 }`",
        "src/main.parfeb:9:29: `0` may not be `{ by :: Integer where by > 0 }`",
        "src/main.parfeb:9:40: `-1` may not be `{ offset :: Integer where offset ≥ 0 }`",
        "src/main.parfeb:9:51: `0` may not be `{ limit :: Integer where limit > 0 }`"
      ],
      check({
        "window.parfe" => specification, "window.parfeb" => implementation,
        "main.parfeb" => main.sub("window.push(-4)\n", "window.push(0)\nlet second = window.at(-1)\n").sub("(first, 3, offset: 1, limit: 9)", "(-4, 0, offset: -1, limit: 0)")
      })
    )
    # The body has the refinements of the specification
    assert_equal(
      ["src/window.parfeb:24:4: the postcondition `result ≥ 0` of `scaled` does not hold"],
      check({ "window.parfe" => specification.sub("left :: Integer where left ≥ 0,", "left :: Integer,"), "window.parfeb" => implementation, "main.parfeb" => "" }).map do |error|
        error.sub(/, when .*\z/, "")
      end
    )
    assert_equal(
      ["spec/window.parfe:22:36: `offset` is not `limit`, the value of the refinement, which is all that its formula reads"],
      check({ "window.parfe" => specification.sub("where limit > 0", "where limit > offset"), "window.parfeb" => implementation, "main.parfeb" => "" })
    )
    # The implementation writes the names of the parameters only
    assert_equal(
      ["src/window.parfeb:14:8: the types of the parameters of `Window#at` are written in the specification"],
      check({
        "window.parfe" => specification, "window.parfeb" => implementation.sub("def at(index)", "def at(index :: Integer where index ≥ 0)"),
        "main.parfeb" => main
      })
    )
  end

  def test_formulas_of_methods_that_return_arrays
    specification = <<~PARFE
      class Journal
        model lines :: seq⟨Integer⟩

        def initialize → void
          ensures lines′ = []

        def add(line :: Integer) → void
          modifies lines
          ensures  lines′ = lines + [line]

        # The last `count` lines, oldest first
        def recent(count :: Integer where count ≥ 0) → fresh Array⟨Integer⟩ ≜ lines.last(count)
      end
    PARFE
    implementation = <<~PARFE
      class Journal
        let @lines :: own Array⟨Integer⟩

        model lines = @lines

        def initialize
          @lines = new Array⟨Integer⟩()
        end

        def add(line)
          @lines << line
        end

        def recent(count)
          @lines.last(count)
        end
      end
    PARFE
    main = <<~PARFE
      let journal = new Journal()
      journal.add(1)
      journal.add(2)
      journal.add(3)
      assert journal.recent(2) = [2, 3]
      let recent = journal.recent(2)
      let first = recent.fetch(0)
      assert first = 2
      puts first
    PARFE
    assert_equal [], check({ "journal.parfe" => specification, "journal.parfeb" => implementation, "main.parfeb" => main })
    assert_equal(
      ["src/journal.parfeb:15:4: `recent` does not return `lines.last(count)`"],
      check({ "journal.parfe" => specification, "journal.parfeb" => implementation.sub("@lines.last(count)", "@lines.first(count)"), "main.parfeb" => "" }).map do |error|
        error.sub(/, when .*\z/, "")
      end
    )
    assert_equal(
      ["src/main.parfeb:5:0: cannot prove `journal.recent(2) = [1, 2]`"],
      check({ "journal.parfe" => specification, "journal.parfeb" => implementation, "main.parfeb" => main.sub("= [2, 3]", "= [1, 2]") })
    )
  end

  LEMMA_SPECIFICATION = <<~PARFE
    # The sum of the numbers up to n
    measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
      decreases n

    # The sum is not negative
    lemma sum_to_nonnegative: ∀ n :: Integer. n ≥ 0 ⇒ sum_to(n) ≥ 0

    class Sums
      def initialize → void

      lemma sum_to_one: sum_to(1) = 1

      def sum(n :: Integer) → Integer
        requires n ≥ 0
        ensures result = sum_to(n) ∧ result ≥ 0
    end
  PARFE

  LEMMA_IMPLEMENTATION = <<~PARFE
    lemma sum_to_nonnegative(n)
      decreases n
      if n > 0
        assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)
        show sum_to(n) = sum_to(n - 1) + n ≥ 0
      else
        show sum_to(n) = 0
      end
    end

    class Sums
      def initialize
      end

      def sum(n)
        var total = 0
        var i = 0
        while i < n
          invariant 0 ≤ i ≤ n ∧ total = sum_to(i)
          decreases n - i
          i = i + 1
          total = total + i
        end
        assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)
        total
      end
    end
  PARFE

  # A lemma of a specification is stated there, and proved in the implementation, which can add `decreases`; one
  # without a proof is proved without statements, and one of an implementation is internal
  def test_lemmas
    lemma_files = ->(specification, implementation) { { "sums.parfe" => specification, "sums.parfeb" => implementation } }
    assert_equal [], check(lemma_files.call(LEMMA_SPECIFICATION, LEMMA_IMPLEMENTATION))
    assert_equal(
      ["src/sums.parfeb:24:4: the postcondition `result = sum_to(n) ∧ result ≥ 0` of `sum` does not hold, when result = -1, n = 15262, sum_to(n) = -1"],
      check(lemma_files.call(LEMMA_SPECIFICATION, LEMMA_IMPLEMENTATION.sub("    assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)\n", "")))
    )
    assert_equal(
      [
        "src/sums.parfeb:2:2: `sum_to_nonnegative` does not call itself, and has no `decreases`",
        "src/sums.parfeb:5:4: cannot prove `sum_to(n) = sum_to(n - 1) + n ≥ 0`, when n = 1326, sum_to(n) = -28882, sum_to(n - 1) = -30208"
      ],
      check(lemma_files.call(LEMMA_SPECIFICATION, LEMMA_IMPLEMENTATION.sub("assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)", "assert n > 0")))
    )
    assert_equal(
      ["spec/sums.parfe:6:6: the proof of `sum_to_nonnegative` does not show `sum_to(n) ≥ 0`, when n = 14682, sum_to(n) = -1"],
      check(lemma_files.call(LEMMA_SPECIFICATION, LEMMA_IMPLEMENTATION.sub(/\Alemma.*?^end\n/m, "")))
    )
    assert_equal(
      [
        "src/sums.parfeb:1:6: the statement of `sum_to_nonnegative` is written in the specification: write its proof after `lemma sum_to_nonnegative(n)`"
      ],
      check(lemma_files.call(LEMMA_SPECIFICATION, LEMMA_IMPLEMENTATION.sub("lemma sum_to_nonnegative(n)\n", "lemma sum_to_nonnegative: ∀ n :: Integer. n = n\n")))
    )
    assert_equal(
      ["src/sums.parfeb:2:2: `decreases` of `sum_to_nonnegative` is written in the specification"],
      check(lemma_files.call(LEMMA_SPECIFICATION.sub("⇒ sum_to(n) ≥ 0\n", "⇒ sum_to(n) ≥ 0\n  decreases n\n"), LEMMA_IMPLEMENTATION))
    )
    assert_equal [], check(lemma_files.call(LEMMA_SPECIFICATION.sub("⇒ sum_to(n) ≥ 0\n", "⇒ sum_to(n) ≥ 0\n  decreases n\n"), LEMMA_IMPLEMENTATION.sub("  decreases n\n", "")))
    assert_equal(
      ["src/sums.parfeb:1:6: the variables of `sum_to_nonnegative` are (n) in the specification"],
      check(lemma_files.call(LEMMA_SPECIFICATION, LEMMA_IMPLEMENTATION.sub("lemma sum_to_nonnegative(n)", "lemma sum_to_nonnegative(m)").gsub("(n - 1)", "(m - 1)")))
    )
    internal = "lemma positive: ∀ n :: Integer. n > 0 ⇒ sum_to(n) > 0\n  assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)\n  show sum_to(n) = sum_to(n - 1) + n > 0\nend\n\n"
    implementation = internal + LEMMA_IMPLEMENTATION.sub("    assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)\n", "    assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)\n    assert sum_to(n) > 0 by positive(n) if n > 0\n")
    assert_equal [], check(lemma_files.call(LEMMA_SPECIFICATION, implementation))
    assert_equal(
      ["spec/sums.parfe:7:2: a specification has no code: write it in the implementation, the `.parfeb` file"],
      check(lemma_files.call(LEMMA_SPECIFICATION.sub("⇒ sum_to(n) ≥ 0\n", "⇒ sum_to(n) ≥ 0\n  assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)\n"), LEMMA_IMPLEMENTATION))
    )
  end
end
