require_relative "test_helper"
require "open3"
require "rbconfig"

# The examples have no errors, and print what they should
class ExamplesTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  # The examples are checked in Ractors, as many as the processors, and in two with one processor
  JOBS = [::Etc.nprocessors, 2].max

  # A change of a body of an example, of `from`, which the file has once, to `to`, and what the type checker says
  # first of the changed example, without the values that it shows
  Change = ::Data.define(:name, :from, :to, :error)

  DEPOSIT = "@entries << new Entry(kind: :deposit, amount: amount, memo: memo)"
  WITHDRAWAL = "@entries << new Entry(kind: :withdrawal, amount: amount, memo: memo)"
  OVERDRAFT = "raise new Overdraft(\"the balance is \#{@balance}\") if amount > @balance"
  LINE = "\"\#{sign}\#{entry.amount} \#{entry.memo}\""

  DEPOSITED = "the postcondition `entries′ = entries + [Entry(:deposit, amount, memo)]` of `deposit` does not hold"
  WITHDRAWN = "the postcondition `entries′ = entries + [Entry(:withdrawal, amount, memo)]` of `withdraw` does not hold"
  RECENT = "`recent` does not return `entries.last(count)`"
  LARGEST = "the postcondition `result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount` of `largest_deposit` does not hold"
  STATEMENT = "the postcondition `[text.text | text ∈ result.elements] = [line(entry) | entry ∈ entries]` of `statement` does not hold"

  # The changes of `src/ledger/account.roupeb` that the README of `examples/ledger` lists
  LEDGER_CHANGES = [
    Change.new(
      name: "deposit adds the amount twice",
      from: "@balance = @balance + amount",
      to: "@balance = @balance + amount + amount",
      error: "the invariant `@balance = signed_sum(entries)` does not hold when `deposit` returns"
    ),
    Change.new(name: "deposit records no entry", from: "      #{DEPOSIT}\n", to: "", error: DEPOSITED),
    Change.new(
      name: "deposit records a withdrawal",
      from: DEPOSIT,
      to: WITHDRAWAL,
      error: DEPOSITED
    ),
    Change.new(
      name: "deposit drops the memo",
      from: DEPOSIT,
      to: "@entries << new Entry(kind: :deposit, amount: amount, memo: \"\")",
      error: DEPOSITED
    ),
    Change.new(
      name: "deposit replaces the last entry",
      from: DEPOSIT,
      to: "@entries[@entries.size - 1] = new Entry(kind: :deposit, amount: amount, memo: memo)",
      error: DEPOSITED
    ),
    Change.new(
      name: "deposit inserts at the front",
      from: DEPOSIT,
      to: "@entries.unshift(new Entry(kind: :deposit, amount: amount, memo: memo))",
      error: DEPOSITED
    ),
    Change.new(
      name: "withdraw allows an overdraft",
      from: "      #{OVERDRAFT}\n",
      to: "",
      error: "`withdraw` returns when `amount > balance`, and it raises `Overdraft` then"
    ),
    Change.new(
      name: "withdraw raises after recording",
      from: "      #{OVERDRAFT}\n      #{WITHDRAWAL}\n",
      to: "      #{WITHDRAWAL}\n      #{OVERDRAFT}\n",
      error: "`withdraw` changes an object of `Array` before it raises `Ledger::Overdraft`, " \
        "and `raises … when` is of a method that changes nothing where it raises"
    ),
    Change.new(
      name: "withdraw records the wrong amount",
      from: WITHDRAWAL,
      to: "@entries << new Entry(kind: :withdrawal, amount: 1, memo: memo)",
      error: WITHDRAWN
    ),
    Change.new(
      name: "withdraw subtracts too little",
      from: "@balance = @balance - amount",
      to: "@balance = @balance - amount + 1",
      error: "the invariant `@balance = signed_sum(entries)` does not hold when `withdraw` returns"
    ),
    Change.new(
      name: "recent returns the first entries",
      from: "@entries.last(count)",
      to: "@entries.first(count)",
      error: RECENT
    ),
    Change.new(
      name: "recent returns one entry too few",
      from: "@entries.last(count)",
      to: "@entries.last(count > 0 ? count - 1 : 0)",
      error: RECENT
    ),
    Change.new(
      name: "recent returns the newest first",
      from: "@entries.last(count)",
      to: "@entries.last(count).reverse",
      error: RECENT
    ),
    Change.new(
      name: "largest_deposit takes withdrawals",
      from: "entry.kind == :deposit }",
      to: "entry.kind == :withdrawal }",
      error: "the postcondition `result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)` of `largest_deposit` does not hold"
    ),
    Change.new(name: "largest_deposit takes the smallest", from: "max_by", to: "min_by", error: LARGEST),
    Change.new(
      name: "largest_deposit takes the first",
      from: ".max_by { |entry| entry.amount }",
      to: ".first",
      error: LARGEST
    ),
    Change.new(
      name: "statement drops an entry",
      from: "@entries.map do |entry|",
      to: "@entries.drop(1).map do |entry|",
      error: STATEMENT
    ),
    Change.new(
      name: "statement swaps the signs",
      from: "entry.kind == :deposit ? \"+\" : \"-\"",
      to: "entry.kind == :deposit ? \"-\" : \"+\"",
      error: STATEMENT
    ),
    Change.new(
      name: "statement prints the memo before the amount",
      from: LINE,
      to: "\"\#{sign}\#{entry.memo} \#{entry.amount}\"",
      error: STATEMENT
    ),
    Change.new(
      name: "statement prints no space",
      from: LINE,
      to: "\"\#{sign}\#{entry.amount}\#{entry.memo}\"",
      error: STATEMENT
    ),
    Change.new(
      name: "statement prints the line of the first entry for each entry",
      from: "@entries.map do |entry|\n",
      to: "@entries.map do |each|\n        let entry = @entries.fetch(0)\n",
      error: STATEMENT
    )
  ]

  # Four of the changes of `src/rbs/type_name_resolver.roupeb` that the README of `examples/rbs_type_names` lists,
  # each of which takes about a minute to check
  RBS_CHANGES = [
    Change.new(
      name: "does not add the alias to the visited ones",
      from: "        added << type_name\n",
      to: "",
      error: "the postcondition `result.type_name = (if type_name ∈ visited.elements then nil else means_from(declared, aliases, rhs, " \
        "context, visited.elements ∪ {type_name}))` of `normalize_namespace` does not hold"
    ),
    Change.new(
      name: "takes a declared relative name as itself",
      from: "return type_name if type_name.absolute && @all_names.include?(type_name)\n        resolve0",
      to: "return type_name if @all_names.include?(type_name)\n        resolve0",
      error: "the postcondition `result = resolved(declared, aliases, type_name, context)` of `resolve` does not hold"
    ),
    Change.new(
      name: "stops at a module that RBS does not declare",
      from: "          return resolve_type_name(name, kind, context.outer, names)\n",
      to: "          return new Resolution(type_name: nil, names: names)\n",
      error: "the postcondition `result.type_name = found(declared, aliases, context, name, kind)` of `resolve_type_name` does not hold"
    ),
    Change.new(
      name: "does not record a name that a module of the context does not declare",
      from: "            return resolve_type_name(name, kind, context.outer, looked)\n",
      to: "            return resolve_type_name(name, kind, context.outer, names)\n",
      error: "the postcondition `found_within(declared, aliases, result.names.elements′, context, name, kind)` of `resolve_type_name` " \
        "does not hold"
    )
  ]

  # The changes of `src/lz77.roupeb` that the README of `examples/lz77` lists
  LZ77_CHANGES = [
    Change.new(
      name: "same? compares the byte after the one it should",
      from: "bytes.fetch(i + k - distance)",
      to: "bytes.fetch(i + k - distance + 1)",
      error: "the postcondition `result ⇔ repeats(bytes.elements, i, distance, i + length)` of `same?` does not hold"
    ),
    Change.new(
      name: "find looks before the first byte",
      from: "while distance <= 32768 && distance <= i",
      to: "while distance <= 32768",
      error: "the precondition `1 ≤ distance ≤ i ∧ 0 ≤ length ∧ i + length ≤ bytes.size` of `same?` does not hold"
    ),
    Change.new(
      name: "fewest_at takes the cost of the last copy, whatever it is",
      from: "cost = copy_cost if copy_cost < cost",
      to: "cost = copy_cost",
      error: "the loop invariant `cost ≤ rest(bytes.elements, i + 1) + 1` does not hold at the end of the loop"
    ),
    Change.new(
      name: "fewest_rests counts a token too few",
      from: "let cost = fewest_at(bytes, i, rests)",
      to: "let cost = fewest_at(bytes, i, rests) - 1",
      error: "the precondition `cost = rest(s, n - rests.size)` of `rests_snoc` does not hold"
    ),
    Change.new(
      name: "pick takes the longest copy, whatever tokens follow it",
      from: "if i + length <= n && rests.fetch(n - i - length) + 1 == fewest",
      to: "if i + length <= n",
      error: "the postcondition `parse(bytes.elements, i) = [result] + parse(bytes.elements, i + result.length)` of `pick` does not hold"
    ),
    Change.new(
      name: "pick prefers a byte to a copy that is followed by as few tokens",
      from: "rests.fetch(n - i - length) + 1 == fewest",
      to: "rests.fetch(n - i - length) + 1 == fewest && fewest < rests.fetch(n - i - 1) + 1",
      error: "the loop invariant `parse_from(bytes.elements, i, length) = parse(bytes.elements, i)` does not hold at the end of the loop"
    ),
    Change.new(
      name: "find skips the nearest distance",
      from: "var distance = 1",
      to: "var distance = 2",
      error: "the loop invariant `copyable(bytes.elements, i, length, 1) ⇔ copyable(bytes.elements, i, length, distance)` does not hold " \
        "before the loop"
    ),
    Change.new(
      name: "compress counts a copy as one byte",
      from: "position += token.length",
      to: "position += 1",
      error: "the loop invariant `decoded(tokens.elements) = bytes.elements.first(position)` does not hold at the end of the loop"
    ),
    Change.new(
      name: "decompress copies from a byte nearer",
      from: "bytes << bytes.fetch(bytes.size - distance)",
      to: "bytes << bytes.fetch(bytes.size - distance + 1)",
      error: "the loop invariant `copied(bytes.elements, distance, left) = decoded(tokens.elements.first(i + 1))` does not hold at the " \
        "end of the loop"
    ),
    Change.new(
      name: "decompress copies a byte too few",
      from: "while left > 0",
      to: "while left > 1",
      error: "cannot prove `decoded(tokens.elements.first(i + 1)) = bytes.elements`"
    )
  ]

  # Checks the example, builds it in a temporary directory, and returns what it prints
  def run_example(name)
    project = ::Roupe::Project.load(::File.join(ROOT, "examples", name, "roupe.yml"))
    loaded = ::Roupe::Builder.new(project).load
    assert_equal [], loaded.diagnostics.map { |diagnostic| diagnostic.to_s }
    diagnostics = ::Roupe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: JOBS)
    assert_equal [], diagnostics.map { |diagnostic| diagnostic.to_s }
    ::Dir.mktmpdir do |dir|
      result = ::Roupe::Builder.new(project.with(output: dir)).build
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      stdout, stderr, status = ::Open3.capture3(::RbConfig.ruby, ::File.join(dir, "loader.rb"))
      assert status.success?, stderr
      stdout
    end
  end

  def test_shop
    assert_equal(<<~OUTPUT, run_example("shop"))
      SICP (book), Bread (best before 11/03), Salt
      ordered #42
      the cart is ordered
      order #42: 54
    OUTPUT
  end

  # Checks the example with the change of the file, and returns what the type checker says first of it, without the
  # place and the values that it shows, or nil of a change that has no errors
  def first_error_of_changed_example(name, file, change)
    project = ::Roupe::Project.load(::File.join(ROOT, "examples", name, "roupe.yml"))
    ::Dir.mktmpdir do |dir|
      ::FileUtils.cp_r(project.source, dir)
      path = ::File.join(dir, file)
      source = ::File.read(path)
      assert_equal 1, source.scan(change.from).size, change.name
      ::File.write(path, source.sub(change.from) { change.to })
      changed = project.with(root: dir, source: ::File.join(dir, ::File.basename(project.source)))
      loaded = ::Roupe::Builder.new(changed).load
      assert_equal [], loaded.diagnostics.map { |diagnostic| diagnostic.to_s }
      diagnostics = ::Roupe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: JOBS)
      first = diagnostics.first
      first && first.to_s.delete_prefix("#{file}:").sub(/\A\d+:\d+: /, "").sub(/, when .*\z/m, "")
    end
  end

  def test_ledger
    assert_equal(<<~OUTPUT, run_example("ledger"))
      the balance is 75
      75
      +100 salary, -30 rent, +5 refund
      rent, refund
      salary
    OUTPUT
  end

  def test_rbs_type_names
    assert_equal(<<~OUTPUT, run_example("rbs_type_names"))
      ::Foo::Bar
      ::Foo::Bar
      ::Foo::_Each
      ::Foo::_Each
      ::Foo::_Each
      ::Foo::Bar::size
      nil
      nil
      ::Foo::_Each <- ::Foo::Bar, ::Foo::Bar::_Each, ::Foo, ::Foo::_Each
      nil <- ::Loop, ::Spin
    OUTPUT
  end

  # The rules of what a name means reject the bodies that resolve it otherwise
  def test_rbs_type_names_rejects_the_changes_of_the_bodies
    errors = RBS_CHANGES.to_h do |change|
      [change.name, first_error_of_changed_example("rbs_type_names", "src/rbs/type_name_resolver.roupeb", change)]
    end
    assert_equal(RBS_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_lz77
    assert_equal(<<~OUTPUT, run_example("lz77"))
      38 bytes, 12 tokens: abracad<7,4>, <13,24>!
      abracadabra, abracadabra, abracadabra!
    OUTPUT
  end

  # The specification of LZ77 rejects the bodies that write other tokens or bytes, the fewest tokens that `parse` does
  # not write too
  def test_lz77_rejects_the_changes_of_the_bodies
    errors = LZ77_CHANGES.to_h { |change| [change.name, first_error_of_changed_example("lz77", "src/lz77.roupeb", change)] }
    assert_equal(LZ77_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  # The specification of the account rejects the bodies that do something else
  def test_ledger_rejects_the_changes_of_the_bodies
    errors = LEDGER_CHANGES.to_h do |change|
      [change.name, first_error_of_changed_example("ledger", "src/ledger/account.roupeb", change)]
    end
    assert_equal(LEDGER_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end
end
