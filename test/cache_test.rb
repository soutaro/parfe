require_relative "test_helper"

class CacheTest < Minitest::Test
  PROGRAM = <<~PARFE
    measure sum_to(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum_to(n - 1) + n
      decreases n

    lemma sum_to_nonnegative(n :: Integer)
      requires n ≥ 0
      ensures sum_to(n) ≥ 0
      decreases n
      if n > 0
        assert sum_to(n - 1) ≥ 0 by sum_to_nonnegative(n - 1)
        show sum_to(n) = sum_to(n - 1) + n ≥ 0
      else
        show sum_to(n) = 0
      end
    end

    lemma sum_to_small(n :: Integer)
      requires n ≥ 0
      ensures sum_to(n) ≥ 0
      show sum_to(n) ≥ 0 by sum_to_nonnegative(n)
    end

    class Counter
      var @count :: Integer
      invariant @count ≥ 0

      def initialize → void
        ensures @count′ = 0
        @count = 0
      end

      def bump(step :: Integer) → Integer
        requires step ≥ 0
        modifies @count
        ensures @count′ = @count + step
        @count = @count + step
        step
      end

      pure def twice → Integer
        ensures result = @count * 2
        @count * 2
      end
    end
  PARFE

  # The measure, the two lemmas, and the three method bodies of `PROGRAM`
  TASKS = 6

  def parse(text, name)
    ::Parfe::Parser.parse(::Parfe::Source.from_string(text, name: name)).program
  end

  # What the check of `text` gives with the cache of the directory
  def run_check(text, directory, name: "test.parfe")
    core = parse(::File.read(::Parfe::Project::CORE), "core.parfe")
    source = parse(text, name)
    environment = ::Parfe::Environment.new
    environment.add(core)
    environment.add(source)
    assert_equal [], environment.diagnostics.map { |diagnostic| diagnostic.to_s }
    cache = directory ? ::Parfe::TypeChecker::Cache.new(directory) : nil
    ::Parfe::TypeChecker.run(environment, [core, source], [source], ::Parfe::Linker::Linkage.new, cache: cache)
  end

  def errors(checked)
    checked.diagnostics.map { |diagnostic| "#{diagnostic.location.start_line}:#{diagnostic.location.start_column}: #{diagnostic.message}" }
  end

  # The numbers of the tasks of `text` and of those that the cache has, with the errors
  def assert_checked(tasks, known, expected, text, directory, name: "test.parfe")
    checked = run_check(text, directory, name: name)

    assert_equal expected, errors(checked)
    assert_equal [tasks, known], [checked.tasks, checked.known]
  end

  def changed(text, from, to)
    assert_equal 1, text.scan(from).size, from
    text.sub(from, to)
  end

  # A task that a check has proved is not checked by the checks after it, of any file with the same declarations
  def test_proved_tasks
    ::Dir.mktmpdir do |dir|
      assert_checked TASKS, 0, [], PROGRAM, dir
      assert_checked TASKS, TASKS, [], PROGRAM, dir
      assert_checked TASKS, TASKS, [], PROGRAM, dir, name: "other.parfe"

      # No cache, and another one
      assert_checked TASKS, 0, [], PROGRAM, nil
      ::Dir.mktmpdir { |other| assert_checked TASKS, 0, [], PROGRAM, other }
    end
  end

  # The key of a task is of what it says, and not of how it is written: the places, the spaces, and the comments
  def test_layout
    ::Dir.mktmpdir do |dir|
      assert_checked TASKS, 0, [], PROGRAM, dir
      text = "# A counter\n\n" + PROGRAM.gsub("    @count * 2\n", "    # Twice the count\n    @count *\n      2\n").gsub("\nclass", "\n\n\nclass")
      refute_equal PROGRAM, text

      assert_checked TASKS, TASKS, [], text, dir
    end
  end

  # A body or a proof that changes is checked, and the others are not, which do not read it
  def test_changed_body
    ::Dir.mktmpdir do |dir|
      assert_checked TASKS, 0, [], PROGRAM, dir

      assert_checked TASKS, TASKS - 1, [], changed(PROGRAM, "    @count * 2\n", "    @count + @count\n"), dir
      assert_checked TASKS, TASKS - 1, [], changed(PROGRAM, "  if n > 0\n", "  if n ≥ 1\n"), dir
      # What was proved is still in the cache
      assert_checked TASKS, TASKS, [], PROGRAM, dir
      assert_checked TASKS, TASKS, [], changed(PROGRAM, "    @count * 2\n", "    @count + @count\n"), dir
    end
  end

  # A task with an error is not kept: it is checked again, and the error is reported again
  def test_errors
    ::Dir.mktmpdir do |dir|
      text = changed(PROGRAM, "    @count * 2\n", "    @count * 3\n")
      expected = ["41:4: the postcondition `result = @count * 2` of `twice` does not hold, when result = 84303, @count = 28101"]

      assert_checked TASKS, 0, expected, text, dir
      assert_checked TASKS, TASKS - 1, expected, text, dir
      assert_checked TASKS, TASKS - 1, expected, text, dir
      assert_checked TASKS, TASKS - 1, [], PROGRAM, dir
    end
  end

  # Every task reads the declarations: a contract, an invariant, an instance variable, and a measure
  def test_changed_declarations
    ::Dir.mktmpdir do |dir|
      assert_checked TASKS, 0, [], PROGRAM, dir

      [
        ["    ensures @count′ = @count + step\n", "    ensures @count′ ≥ @count\n"],
        ["  invariant @count ≥ 0\n", "  invariant @count ≥ -1\n"],
        ["  var @count :: Integer\n", "  var @count :: Integer\n  var @other :: Integer?\n"],
        ["then 0 else sum_to(n - 1) + n\n", "then 0 else n + sum_to(n - 1)\n"],
        ["lemma sum_to_small(n :: Integer)\n  requires n ≥ 0\n", "lemma sum_to_small(n :: Integer)\n  requires n ≥ 1\n"]
      ].each do |from, to|
        assert_checked TASKS, 0, [], changed(PROGRAM, from, to), dir
      end
      assert_checked TASKS, TASKS, [], PROGRAM, dir
    end
  end

  # The lemmas that call each other are read from their proofs: a lemma whose proof is as it was is checked again
  # when another proof has it call itself, and is not proved by itself
  def test_lemmas_that_call_each_other
    ::Dir.mktmpdir do |dir|
      assert_checked TASKS, 0, [], PROGRAM, dir
      text = changed(PROGRAM, /  if n > 0\n.*?\n  end\n/m, "  show sum_to(n) ≥ 0 by sum_to_small(n)\n")
      expected = [
        "11:6: `sum_to_small` calls itself through `sum_to_nonnegative`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ]

      assert_checked TASKS, TASKS - 2, expected, text, dir
      # The proof that changed has no error of its own
      assert_checked TASKS, TASKS - 1, expected, text, dir
    end
  end

  # The classes whose methods give `self` are read from the bodies of the methods where the declarations are, and
  # every task reads them
  def test_methods_that_give_self
    ::Dir.mktmpdir do |dir|
      text = PROGRAM + <<~PARFE
        class Log
          var @last :: Counter?

          def initialize → void
            @last = nil
          end

          def keep(counter :: Counter) → void
            modifies @last
            @last = counter
          end

          def note(counter :: Counter) → void
            modifies self
            nil
          end
        end
      PARFE
      tasks = TASKS + 3

      assert_checked tasks, 0, [], text, dir
      assert_checked tasks, tasks, [], text, dir
      # `Log` gives no `self` either way
      assert_checked tasks, tasks - 1, [], changed(text, "    modifies self\n    nil\n", "    modifies self\n    keep(counter)\n"), dir
      assert_checked tasks, 0, [], changed(text, "    modifies self\n    nil\n", "    modifies self\n    let log = self\n    nil\n"), dir
    end
  end

  WALKER = <<~PARFE
    class Walker
      def down(n :: Integer) → Integer
        requires n ≥ 0
        decreases n
        if n == 0
          0
        else
          down(n - 1)
        end
      end

      def twice(n :: Integer) → Integer
        requires n ≥ 0
        decreases n
        if n == 0
          down(5)
        else
          twice(n - 1)
        end
      end

      def first(n :: Integer) → Integer
        second(n)
      end

      def second(n :: Integer) → Integer
        n
      end
    end
  PARFE

  # The methods that call each other are told by the calls of all the bodies, which the cache keeps of each task, so
  # the errors of a task that it has are reported when another body has its method call itself
  def test_methods_that_call_each_other
    ::Dir.mktmpdir do |dir|
      assert_checked 4, 0, [], WALKER, dir
      assert_checked 4, 4, [], WALKER, dir
      text = changed(WALKER, "    n\n  end\nend\n", "    first(n)\n  end\nend\n")
      expected = [
        "22:6: `Walker#first` calls itself through `Walker#second`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller",
        "26:6: `Walker#second` calls itself through `Walker#first`: write `decreases` with the integers, the sets, or the values of `data` that its calls make smaller"
      ]

      assert_equal expected, errors(run_check(text, nil))
      assert_checked 4, 3, expected, text, dir
      assert_checked 4, 4, expected, text, dir
    end
  end

  # The cache does not keep the errors of the calls that do not make `decreases` smaller, which are reported of the
  # methods that call each other only: a task that it has with such a call is checked when its method comes to call
  # itself through another body
  def test_calls_that_do_not_decrease
    ::Dir.mktmpdir do |dir|
      assert_checked 4, 0, [], WALKER, dir
      assert_checked 4, 4, [], WALKER, dir
      text = changed(WALKER, "      down(n - 1)\n", "      twice(n - 1)\n")
      expected = errors(run_check(text, nil))

      assert_equal 1, expected.size
      assert_match(/\A16:6: `decreases n` of `twice` does not decrease at the call `down\(5\)`, when n = 0/, expected.fetch(0))
      # `down` has changed, and `twice` is checked for the error of its call
      assert_checked 4, 2, expected, text, dir
      assert_checked 4, 3, expected, text, dir
      assert_checked 4, 4, [], WALKER, dir
    end
  end

  TRUSTING = <<~PARFE
    class Walker
      def down(n :: Integer) → Integer
        requires n ≥ 0
        decreases n
        if n == 0
          0
        else
          down(n - 1) + up(5)
        end
      end

      def up(n :: Integer) → Integer
        requires n ≥ 0
        decreases n
        if n == 0
          back(3)
        else
          up(n - 1)
        end
      end

      def back(n :: Integer) → Integer
        requires n ≥ 0
        decreases trusted
        down(n)
      end
    end
  PARFE

  # The calls through a method that `decreases trusted` takes to end do not make the methods call each other, so a
  # task whose call is of methods that call each other only through one, as `up(5)` in `down`, is not checked again
  # for the errors of its call, which are not reported
  def test_calls_through_trusted_ends
    ::Dir.mktmpdir do |dir|
      assert_checked 3, 0, [], TRUSTING, dir
      assert_checked 3, 3, [], TRUSTING, dir
    end
  end

  # What the cache keeps of a task is read as it was written, or not at all
  def test_kept_calls
    ::Dir.mktmpdir do |dir|
      assert_checked 4, 0, [], WALKER, dir
      paths = ::Dir.glob(::File.join(dir, "proved", "*", "*")).sort
      kept = paths.map { |path| ::JSON.parse(::File.read(path)) }

      assert_equal 4, paths.size
      assert_includes kept, { "methods" => [[["Walker"], "twice", false], [["Walker"], "down", false]], "sites" => [[0, 1, true], [0, 0, false]] }
      assert_includes kept, { "methods" => [[["Walker"], "second", false]], "sites" => [] }
      [
        "", "[]", "{}", "{\"methods\": [], \"sites\": [[0, 0, false]]}", "{\"methods\": [[[\"Walker\"], \"missing\", false]], \"sites\": []}",
        "{\"methods\": [[[\"Walker\"], \"down\", false]], \"sites\": [[0, -1, false]]}", "{\"methods\": [1], \"sites\": []}"
      ].each do |content|
        paths.each { |path| ::File.write(path, content) }

        assert_checked 4, 0, [], WALKER, dir
        assert_checked 4, 4, [], WALKER, dir
      end
    end
  end

  # Without Z3, nothing is proved, and nothing is read from the cache
  def test_without_z3
    ::Dir.mktmpdir do |dir|
      assert_checked TASKS, 0, [], PROGRAM, dir
      saved = ::ENV["PATH"]
      ::ENV["PATH"] = dir
      begin
        checked = run_check(PROGRAM, dir)
      ensure
        ::ENV["PATH"] = saved
      end

      assert_equal [TASKS, 0], [checked.tasks, checked.known]
      assert_equal 1, checked.diagnostics.size
      assert_match(/cannot run `z3 -in`/, checked.diagnostics.fetch(0).message)
    end
  end

  # The cache is the files of its directory, one for each key
  def test_store
    ::Dir.mktmpdir do |dir|
      cache = ::Parfe::TypeChecker::Cache.new(::File.join(dir, "parfe"))
      key = "ab" + "0" * 62

      assert_nil cache.read(key)
      cache.store(key, "kept")

      assert_equal "kept", cache.read(key)
      assert_nil cache.read("ab" + "1" * 62)
      assert_equal ["proved/ab/#{"0" * 62}"], ::Dir.glob("**/*", base: ::File.join(dir, "parfe")).select { |name| ::File.file?(::File.join(dir, "parfe", name)) }
      assert_equal "kept", ::Parfe::TypeChecker::Cache.new(::File.join(dir, "parfe")).read(key)
    end
  end

  # A cache that cannot be written keeps nothing, and the check goes on
  def test_store_that_fails
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "file")
      ::File.write(path, "")
      cache = ::Parfe::TypeChecker::Cache.new(::File.join(path, "parfe"))
      key = "ab" + "0" * 62

      cache.store(key, "kept")
      cache.prune(::Time.now)

      assert_nil cache.read(key)
      assert_checked TASKS, 0, [], PROGRAM, ::File.join(path, "parfe")
    end
  end

  # A proof that no check has read for 30 days is removed, once a day, and a check that reads one keeps it
  def test_prune
    ::Dir.mktmpdir do |dir|
      cache = ::Parfe::TypeChecker::Cache.new(dir)
      now = ::Time.now
      day = 86_400
      keys = ["aa", "bb", "cc"].map { |start| start + "0" * 62 }
      keys.each { |key| cache.store(key, "kept") }
      paths = keys.map { |key| ::File.join(dir, "proved", key[0, 2], key[2..]) }
      ::File.utime(now - 31 * day, now - 31 * day, paths.fetch(0))
      ::File.utime(now - 29 * day, now - 29 * day, paths.fetch(1))
      ::File.utime(now - 40 * day, now - 40 * day, paths.fetch(2))

      # A check reads the last one
      assert_equal "kept", cache.read(keys.fetch(2))
      cache.prune(now)

      assert_equal [false, true, true], paths.map { |path| ::File.file?(path) }

      # It is not done again in the day
      ::File.utime(now - 40 * day, now - 40 * day, paths.fetch(1))
      cache.prune(now + day / 2)

      assert_equal [false, true, true], paths.map { |path| ::File.file?(path) }
      cache.prune(now + 2 * day)

      assert_equal [false, false, true], paths.map { |path| ::File.file?(path) }
    end
  end

  # The digest of the declarations is of all that the definitions, their classes, and the environment have, but what
  # the comments of `contents` say
  def test_contents
    core = parse(::File.read(::Parfe::Project::CORE), "core.parfe")
    source = parse(PROGRAM, "test.parfe")
    environment = ::Parfe::Environment.new
    environment.add(core)
    environment.add(source)
    definitions = ::Parfe::TypeChecker::Definitions.build(environment, [core, source])
    # A class is a `data`, which is written with all its fields
    [
      [definitions, [:@linkage, :@alias_types, :@diagnostics, :@differences, :@supertype_names, :@subtype_names, :@memos, :@differences_checked]],
      [environment, [:@diagnostics, :@implementation, :@implementation_sources]]
    ].each do |subject, left|
      contents = subject.contents
      # A class has a reader of the name
      variables = ::Object.instance_method(:instance_variables).bind_call(subject)
      names = variables - left

      assert_equal variables.size - left.size, names.size, subject.class.name
      assert_equal names.size, contents.size, subject.class.name
      names.each do |name|
        value = subject.instance_variable_get(name)

        assert contents.any? { |content| content.equal?(value) }, "#{subject.class.name} #{name}"
      end
    end
  end

  # The declarations that the tasks are checked with have no body and no proof, and the digest of them stops at one
  def test_declarations_without_bodies
    core = parse(::File.read(::Parfe::Project::CORE), "core.parfe")
    source = parse(PROGRAM, "test.parfe")
    environment = ::Parfe::Environment.new
    environment.add(core)
    environment.add(source)
    definitions = ::Parfe::TypeChecker::Definitions.build(environment, [core, source])
    declared = definitions.outline
    twice = definitions.class_definition([:Counter]).methods.fetch(:twice)
    lemma = definitions.lemma_definition([:sum_to_nonnegative])

    assert_kind_of ::Parfe::AST::StatementsNode, twice.node.body
    assert_kind_of ::Parfe::AST::ElidedNode, declared.class_definition([:Counter]).methods.fetch(:twice).node.body
    assert_equal twice.node.contract, declared.class_definition([:Counter]).methods.fetch(:twice).node.contract
    assert_kind_of ::Array, lemma.node.body
    assert_kind_of ::Parfe::AST::ElidedNode, declared.lemma_definition([:sum_to_nonnegative]).node.body
    assert_raises(::RuntimeError) { declared.class_definition([:Counter]).methods.fetch(:twice).node.body.to_h }
    assert_match(/\A\h{64}\z/, ::Parfe::TypeChecker::Fingerprint.new(environment, false).write(declared).digest)
    assert_raises(::RuntimeError) { ::Parfe::TypeChecker::Fingerprint.new(environment, false).write(definitions) }
    assert_raises(::RuntimeError) { ::Parfe::TypeChecker::Fingerprint.new(environment, false).write(lemma) }
    assert_raises(::RuntimeError) { ::Parfe::TypeChecker::Fingerprint.new(environment, true).write(::Object.new) }
  end
end
