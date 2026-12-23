require_relative "test_helper"

class CLITest < Minitest::Test
  def run_cli(*argv)
    stdout = StringIO.new
    stderr = StringIO.new
    status = ::Parfe::CLI.new(stdout: stdout, stderr: stderr).run(argv)
    [status, stdout.string, stderr.string]
  end

  # Runs the command with the directory where `check` keeps what it has proved
  def run_cli_with_cache(cache, *argv)
    stdout = StringIO.new
    stderr = StringIO.new
    status = ::Parfe::CLI.new(stdout: stdout, stderr: stderr, cache: cache).run(argv)
    [status, stdout.string, stderr.string]
  end

  def test_version
    status, stdout, _ = run_cli("--version")

    assert_equal 0, status
    assert_equal "parfe #{::Parfe::VERSION}\n", stdout
  end

  def test_help
    status, stdout, _ = run_cli

    assert_equal 0, status
    assert_equal ::Parfe::CLI::USAGE, stdout
  end

  def test_format
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "a.parfeb")
      ::File.write(path, "if a\n  foo(1)\nend\n")
      status, stdout, _ = run_cli("format", path)

      assert_equal 0, status
      assert_equal "foo(1) if a\n", stdout
    end
  end

  # A `.parfe` file is a specification, whose methods have no bodies
  def test_format_specification
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "a.parfe")
      ::File.write(path, "class A\n  def a  → Integer\n    ensures result > 0\n  def b → void\nend\n")
      status, stdout, _ = run_cli("format", path)

      assert_equal 0, status
      assert_equal "class A\n  def a → Integer\n    ensures result > 0\n  def b → void\nend\n", stdout

      ::File.write(path, "class A\n  def a → Integer\n    1\n  end\nend\n")
      status, _, stderr = run_cli("format", path)

      assert_equal 1, status
      assert_equal "#{path}:3:4: a specification has no code: write it in the implementation, the `.parfeb` file\n", stderr
    end
  end

  def test_format_syntax_error
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "a.parfe")
      ::File.write(path, "foo(\n")
      status, stdout, stderr = run_cli("format", path)

      assert_equal 1, status
      assert_equal "", stdout
      assert_equal "#{path}:2:0: unexpected end of file\n", stderr
    end
  end

  def test_format_without_file
    status, _, stderr = run_cli("format")

    assert_equal 1, status
    assert_equal "Usage: parfe format FILE\n", stderr
  end

  def test_build
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
      ::FileUtils.mkdir_p([::File.join(dir, "spec"), ::File.join(dir, "src")])
      ::File.write(::File.join(dir, "spec", "a.parfe"), "class A\n  def a → Integer\nend\n")
      ::File.write(::File.join(dir, "src", "a.parfeb"), "class A\n  def a\n    1\n  end\nend\n")
      status, stdout, _ = run_cli("build", ::File.join(dir, "parfe.yml"))

      assert_equal 0, status
      assert_equal "Wrote 3 files to build\n", stdout
      assert_equal "class A\n\nend\n", ::File.read(::File.join(dir, "build", "a.parfe.rb"))
      assert_equal "class A\n  def a\n    1\n  end\nend\n", ::File.read(::File.join(dir, "build", "a.parfeb.rb"))

      ::File.delete(::File.join(dir, "src", "a.parfeb"))
      ::File.write(::File.join(dir, "spec", "a.parfe"), "class A < B\nend\n")
      status, _, stderr = run_cli("build", ::File.join(dir, "parfe.yml"))

      assert_equal 1, status
      assert_equal "spec/a.parfe:1:10: cannot find `B`\n", stderr
    end
  end

  def test_check
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
      ::FileUtils.mkdir_p([::File.join(dir, "spec"), ::File.join(dir, "src")])
      ::File.write(::File.join(dir, "spec", "a.parfe"), "class A\n  def a → Integer\nend\n")
      ::File.write(::File.join(dir, "src", "a.parfeb"), "class A\n  def a\n    1\n  end\nend\n")
      status, stdout, _ = run_cli("check", ::File.join(dir, "parfe.yml"))

      assert_equal 0, status
      assert_equal "No errors\n", stdout

      ::File.write(::File.join(dir, "src", "a.parfeb"), "class A\n  def a\n    \"a\"\n  end\nend\n")
      status, stdout, stderr = run_cli("check", ::File.join(dir, "parfe.yml"))

      assert_equal 1, status
      assert_equal "1 error\n", stdout
      assert_equal "src/a.parfeb:3:4: expected `Integer`, but `frozen String`\n", stderr
    end
  end

  # `-j N` is the number of the method bodies, the lemmas, and the measures that are checked at the same time
  def test_check_with_jobs
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
      ::FileUtils.mkdir_p([::File.join(dir, "spec"), ::File.join(dir, "src")])
      ::File.write(::File.join(dir, "spec", "a.parfe"), "class A\n  def a → Integer\n  def b → Integer\n  def c → Integer\nend\n")
      ::File.write(::File.join(dir, "src", "a.parfeb"), <<~PARFE)
        class A
          def a
            "a"
          end

          def b
            2
          end

          def c
            :c
          end
        end
      PARFE
      errors = "src/a.parfeb:3:4: expected `Integer`, but `frozen String`\nsrc/a.parfeb:11:4: expected `Integer`, but `Symbol`\n"
      [["-j", "1"], ["-j", "2"], ["--jobs", "8"]].each do |options|
        status, stdout, stderr = run_cli("check", *options, ::File.join(dir, "parfe.yml"))

        assert_equal 1, status, options.inspect
        assert_equal "2 errors\n", stdout, options.inspect
        assert_equal errors, stderr, options.inspect
      end
      status, stdout, stderr = run_cli("check", ::File.join(dir, "parfe.yml"), "--jobs", "3")

      assert_equal 1, status
      assert_equal "2 errors\n", stdout
      assert_equal errors, stderr
    end
  end

  def test_check_usage
    [["a", "b"], ["-j"], ["-j", "0"], ["-j", "two"], ["--jobs", "-1"], ["-j", "1.5", "a"], ["--no-cache", "a", "b"]].each do |arguments|
      status, _, stderr = run_cli("check", *arguments)

      assert_equal 1, status, arguments.inspect
      assert_equal "Usage: parfe check [-j N] [--no-cache] [CONFIG]\n", stderr, arguments.inspect
    end
  end

  # The files of a project with two method bodies
  def write_cached_project(dir)
    ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
    ::FileUtils.mkdir_p([::File.join(dir, "spec"), ::File.join(dir, "src")])
    ::File.write(::File.join(dir, "spec", "a.parfe"), "class A\n  def a → Integer\n  def b → Integer\nend\n")
    ::File.write(::File.join(dir, "src", "a.parfeb"), "class A\n  def a\n    1\n  end\n\n  def b\n    2\n  end\nend\n")
  end

  # The files of the cache, with the times that they were read last
  def cached_proofs(cache)
    ::Dir.glob(::File.join(cache, "proved", "*", "*")).sort.map { |path| [path, ::File.mtime(path)] }
  end

  # `check` does not prove again what a check before has proved, with the directory of the cache: a method body that
  # changes is checked, and `--no-cache` has all of them checked
  def test_check_with_cache
    ::Dir.mktmpdir do |dir|
      write_cached_project(dir)
      config = ::File.join(dir, "parfe.yml")
      cache = ::File.join(dir, "cache", "parfe")

      assert_equal [0, "No errors\n", ""], run_cli_with_cache(cache, "check", config)
      assert_equal 2, cached_proofs(cache).size
      assert_equal [0, "Read 2 of 2 proofs from the cache\nNo errors\n", ""], run_cli_with_cache(cache, "check", config)
      assert_equal [0, "Read 2 of 2 proofs from the cache\nNo errors\n", ""], run_cli_with_cache(cache, "check", "-j", "2", config)
      assert_equal [0, "No errors\n", ""], run_cli_with_cache(cache, "check", "--no-cache", config)
      assert_equal [0, "No errors\n", ""], run_cli_with_cache(cache, "check", config, "--no-cache", "-j", "1")
      assert_equal [0, "No errors\n", ""], run_cli("check", config)

      path = ::File.join(dir, "src", "a.parfeb")
      ::File.write(path, ::File.read(path).sub("    2\n", "    :b\n"))
      2.times do
        status, stdout, stderr = run_cli_with_cache(cache, "check", config)

        assert_equal 1, status
        assert_equal "Read 1 of 2 proofs from the cache\n1 error\n", stdout
        assert_equal "src/a.parfeb:7:4: expected `Integer`, but `Symbol`\n", stderr
      end
      assert_equal 2, cached_proofs(cache).size
      ::File.write(path, ::File.read(path).sub("    :b\n", "    3\n"))

      assert_equal [0, "Read 1 of 2 proofs from the cache\nNo errors\n", ""], run_cli_with_cache(cache, "check", config)
      assert_equal 3, cached_proofs(cache).size
    end
  end

  # `review` proves everything, whatever the cache has: it reads no file of it, and keeps none
  def test_review_without_cache
    ::Dir.mktmpdir do |dir|
      write_cached_project(dir)
      config = ::File.join(dir, "parfe.yml")
      cache = ::File.join(dir, "cache", "parfe")
      status, stdout, _ = run_cli_with_cache(cache, "review", config)

      assert_equal 0, status
      assert_equal "Specifications (read these):\n", stdout.lines.fetch(0)
      assert_equal [], cached_proofs(cache)
      assert_equal [0, "No errors\n", ""], run_cli_with_cache(cache, "check", config)
      long_ago = ::Time.now - 3600
      cached_proofs(cache).each { |path, _| ::File.utime(long_ago, long_ago, path) }
      proofs = cached_proofs(cache)

      assert_equal 2, proofs.size
      assert_equal [0, stdout, ""], run_cli_with_cache(cache, "review", config)
      assert_equal proofs, cached_proofs(cache)

      # A check reads them
      assert_equal [0, "Read 2 of 2 proofs from the cache\nNo errors\n", ""], run_cli_with_cache(cache, "check", config)
      refute_equal proofs, cached_proofs(cache)
      assert_equal proofs.map { |path, _| path }, cached_proofs(cache).map { |path, _| path }
    end
  end

  def test_cache_directory
    assert_equal "/caches/parfe", ::Parfe::CLI.cache_directory({ "XDG_CACHE_HOME" => "/caches", "HOME" => "/home/user" })
    assert_equal "/home/user/.cache/parfe", ::Parfe::CLI.cache_directory({ "HOME" => "/home/user" })
    # A path that is not absolute is not read
    assert_equal "/home/user/.cache/parfe", ::Parfe::CLI.cache_directory({ "XDG_CACHE_HOME" => "caches", "HOME" => "/home/user" })
    assert_equal "/home/user/.cache/parfe", ::Parfe::CLI.cache_directory({ "XDG_CACHE_HOME" => "", "HOME" => "/home/user" })
    assert_nil ::Parfe::CLI.cache_directory({})
    assert_nil ::Parfe::CLI.cache_directory({ "HOME" => "" })
  end

  def test_build_without_config
    ::Dir.mktmpdir do |dir|
      status, _, stderr = run_cli("build", ::File.join(dir, "parfe.yml"))

      assert_equal 1, status
      assert_match(/No such file or directory/, stderr)
    end
  end

  def test_unknown_command
    status, _, stderr = run_cli("frobnicate")

    assert_equal 1, status
    assert_match(/Unknown command: frobnicate/, stderr)
  end

  # The files of a project for `parfe review`: a specification with methods that say nothing, a `trusted` method, a
  # class that only the implementation has, `extern` declarations, and code at the top of a file
  def write_review_project(dir)
    ::File.write(::File.join(dir, "parfe.yml"), <<~PARFE)
      spec:
        source: spec
      body:
        source: src
        output: build
      extern:
        - extern
    PARFE
    ::FileUtils.mkdir_p(::File.join(dir, "extern"))
    ::File.write(::File.join(dir, "extern/clock.parfe"), <<~PARFE)
      extern "clock"
        class Clock
          pure def self.now → Integer
            ensures result ≥ 0
          def self.wait(seconds :: Integer) → void
            requires seconds ≥ 0
          pure def self.unused → Integer
        end

        class Timer
          def initialize(seconds :: Integer) → void
        end
      end
    PARFE
    ::FileUtils.mkdir_p([::File.join(dir, "spec/shop"), ::File.join(dir, "src/shop")])
    ::File.write(::File.join(dir, "spec/shop/cart.parfe"), <<~PARFE)
      module Shop
        class Cart
          model total :: Integer

          def initialize → void
            ensures total′ = 0

          # Says what it changes
          def add(price :: Integer) → void
            requires price ≥ 0
            modifies total
            ensures  total′ = total + price

          # Says nothing of what it changes
          def clear → void
            modifies total

          # Says nothing of what it returns
          pure def stamp → Integer
            ensures total ≥ 0 ⇒ true

          pure def empty? → bool ≜ total = 0

          # Has nothing to say
          pure def check → void

          def pause(seconds :: Integer) → void
            requires seconds ≥ 0

          trusted pure def log(line :: String) → void
            raises IOError, SystemCallError

          protected def weight → Integer
        end
      end
    PARFE
    ::FileUtils.mkdir_p(::File.join(dir, "src/shop"))
    ::File.write(::File.join(dir, "src/shop/cart.parfeb"), <<~PARFE)
      import Shop::{Tally}

      module Shop
        class Cart
          var @total :: Integer
          model total = @total

          def initialize
            @total = 0
          end

          def add(price)
            modifies @total
            let tally = new Tally(@total)
            @total = tally.plus(price)
          end

          def clear
            modifies @total
            @total = 0
          end

          def stamp
            Clock.now
          end

          def empty?
            @total == 0
          end

          def check
          end

          def pause(seconds)
            let timer = new Timer(seconds)
            Clock.wait(seconds)
          end

          def log(line)
            puts line
          end

          def weight
            1
          end
        end
      end
    PARFE
    ::FileUtils.mkdir_p(::File.join(dir, "src/shop"))
    ::File.write(::File.join(dir, "src/shop/tally.parfeb"), <<~PARFE)
      module Shop
        # Internal to the implementation: no specification names it
        class Tally
          let @start :: Integer

          def initialize(start :: Integer) → void
            ensures @start′ = start
            @start = start
          end

          pure def plus(amount :: Integer) → Integer
            ensures result = @start + amount
            @start + amount
          end
        end
      end
    PARFE
    ::FileUtils.mkdir_p(::File.join(dir, "src"))
    ::File.write(::File.join(dir, "src/main.parfeb"), <<~PARFE)
      import Shop::{Cart}

      let cart = new Cart()
      cart.add(3)
      puts cart.empty?
      puts [1, 2].first
    PARFE
  end

  def test_review
    ::Dir.mktmpdir do |dir|
      write_review_project(dir)
      status, stdout, stderr = run_cli("review", ::File.join(dir, "parfe.yml"))

      assert_equal "", stderr
      assert_equal 0, status
      assert_equal <<~TEXT, stdout
        Specifications (read these):
          spec/shop/cart.parfe

        Trusted, used by the proofs:
          spec/shop/cart.parfe  Shop::Cart#log(line)       trusted pure, which is not checked
          extern/clock.parfe    Clock.now                  pure → Integer
                                                           ensures result ≥ 0
          extern/clock.parfe    Clock.wait(seconds)        → void
                                                           requires seconds ≥ 0
          extern/clock.parfe    Timer#initialize(seconds)  → void
          prelude               Integer#+(other)           pure → Integer
                                                           ensures result = self + other
          prelude               Integer#==(other)          pure → bool
                                                           ensures result ⇔ self = other
          prelude               Kernel#puts(*objects)      → nil
                                                           calls to_ary, to_s of objects.elements
                                                           raises IOError, SystemCallError

        Thin specifications:
          spec/shop/cart.parfe:15  Shop::Cart#clear
          spec/shop/cart.parfe:19  Shop::Cart#stamp
          spec/shop/cart.parfe:27  Shop::Cart#pause(seconds)

        Without a specification:
          src/main.parfeb  top-level code
      TEXT
    end
  end

  # The review of a project that is not proved says so, and fails
  def test_review_with_errors
    ::Dir.mktmpdir do |dir|
      write_review_project(dir)
      path = ::File.join(dir, "src", "shop", "cart.parfeb")
      ::File.write(path, ::File.read(path).sub("@total = tally.plus(price)", "@total = tally.plus(price) + 1"))
      ::File.delete(::File.join(dir, "src", "main.parfeb"))
      status, stdout, stderr = run_cli("review", ::File.join(dir, "parfe.yml"))

      assert_equal 1, status
      assert_match(/\Asrc\/shop\/cart\.parfeb:15:6: the postcondition `total′ = total \+ price` of `add` does not hold/, stderr)
      assert_equal "Not proved: 1 error\n\nSpecifications (read these):\n", stdout.lines.first(3).join
      assert_equal "Without a specification:\n  (none)\n", stdout.lines.last(2).join

      # A file that is not read has nothing to review
      ::File.write(path, "class")
      status, stdout, stderr = run_cli("review", ::File.join(dir, "parfe.yml"))

      assert_equal 1, status
      assert_match(/\A\d+ errors\n\z/, stdout)
      assert_match(/\Asrc\/shop\/cart\.parfeb:1:5: /, stderr)
    end
  end

  # A class with `redefine` is not a subtype of its superclass, but the methods that it inherits call the method that
  # it redefines, as `Base#work` calls `step`, which `Sub` makes return -1: the proofs trust it
  def test_review_of_redefine
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
      ::FileUtils.mkdir_p([::File.join(dir, "spec"), ::File.join(dir, "src")])
      ::File.write(::File.join(dir, "spec/base.parfe"), <<~PARFE)
        class Base
          def step(count :: Integer) → Integer
            ensures result ≥ 0

          def work → Integer
            ensures result ≥ 0
        end

        class Sub < Base
          redefine def step(count :: Integer) → Integer
            ensures result = -1
        end
      PARFE
      ::File.write(::File.join(dir, "src/base.parfeb"), <<~PARFE)
        class Base
          def step(count)
            0
          end

          def work
            step(1)
          end
        end

        class Sub
          def step(count)
            -1
          end
        end

        # Internal to the implementation
        class Quiet < Base
          redefine def step(count :: String) → Integer
            0
          end
        end
      PARFE
      status, stdout, stderr = run_cli("review", ::File.join(dir, "parfe.yml"))

      assert_equal "", stderr
      assert_equal 0, status
      assert_equal <<~TEXT, stdout
        Specifications (read these):
          spec/base.parfe

        Trusted, used by the proofs:
          spec/base.parfe  Sub#step(count)    redefine, which the methods that the class inherits call unchecked
          src/base.parfeb  Quiet#step(count)  redefine, which the methods that the class inherits call unchecked

        Thin specifications:
          (none)

        Without a specification:
          (none)
      TEXT
    end
  end

  # A method and a loop with `decreases trusted`, whose end is not proved, of the specification and of the
  # implementation, and of the code outside the methods
  def test_review_of_decreases_trusted
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "parfe.yml"), "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n")
      ::FileUtils.mkdir_p([::File.join(dir, "spec"), ::File.join(dir, "src")])
      ::File.write(::File.join(dir, "spec/reader.parfe"), <<~PARFE)
        class Reader
          def self.read(n :: Integer) → Integer
            decreases trusted

          def self.skip(n :: Integer) → Integer
        end
      PARFE
      ::File.write(::File.join(dir, "src/reader.parfeb"), <<~PARFE)
        class Reader
          def self.read(n)
            n > 0 ? read(n) : 0
          end

          def self.skip(n)
            var i = 0
            while i != n
              decreases trusted
              i += 1
            end
            i + Helper.walk(n)
          end
        end

        class Helper
          def self.walk(n :: Integer) → Integer
            decreases trusted
            var i = 0
            while i != n
              i += 1
            end
            i
          end
        end
      PARFE
      ::File.write(::File.join(dir, "src/main.parfeb"), <<~PARFE)
        var i = 0
        while i != 3
          decreases trusted
          i += 1
        end
        puts Reader.read(i) + Reader.skip(i)
      PARFE
      status, stdout, stderr = run_cli("review", ::File.join(dir, "parfe.yml"))

      assert_equal "", stderr
      assert_equal 0, status
      assert_equal <<~TEXT, stdout.gsub(/^  prelude .*\n(?: {10,}.*\n)*/, "")
        Specifications (read these):
          spec/reader.parfe

        Trusted, used by the proofs:
          spec/reader.parfe    Reader.read(n)            decreases trusted, whose end is not proved
          src/reader.parfeb    Helper.walk(n)            decreases trusted, whose end is not proved
          src/main.parfeb:2    code outside the methods  a loop with decreases trusted, whose end is not proved
          src/reader.parfeb:8  Reader.skip(n)            a loop with decreases trusted, whose end is not proved

        Thin specifications:
          spec/reader.parfe:2  Reader.read(n)
          spec/reader.parfe:5  Reader.skip(n)

        Without a specification:
          src/main.parfeb  top-level code
      TEXT
    end
  end

  def test_review_usage
    [["a", "b"], ["-j", "0"], ["--no-cache"], ["--no-cache", "a"]].each do |arguments|
      status, _, stderr = run_cli("review", *arguments)

      assert_equal 1, status, arguments.inspect
      assert_equal "Usage: parfe review [-j N] [CONFIG]\n", stderr, arguments.inspect
    end
  end
end
