require_relative "test_helper"
require "open3"
require "rbconfig"

class BuilderTest < Minitest::Test
  # Builds a project of `files` in a temporary directory
  def build(files)
    ::Dir.mktmpdir do |dir|
      files.each do |path, content|
        full_path = ::File.join(dir, path)
        ::FileUtils.mkdir_p(::File.dirname(full_path))
        ::File.write(full_path, content)
      end
      project = ::Parfe::Project.load(::File.join(dir, "parfe.yml"))
      yield project, ::Parfe::Builder.new(project).build
    end
  end

  # Runs `script` after requiring the loader, and returns what it prints
  def run_ruby(project, script)
    loader = ::File.join(project.output, "loader")
    stdout, stderr, status = ::Open3.capture3(::RbConfig.ruby, "-e", "require #{loader.inspect}\n#{script}")
    assert status.success?, stderr
    stdout
  end

  CONFIG = "spec:\n  source: spec\nbody:\n  source: src\n  output: build\nextern:\n  - extern\n"

  # The specifications and the implementations are in the directories of the settings, which can be the same, or one in
  # the other, and a file in the directory of the other kind is an error
  def test_directories
    specification = "class Counter\n  def count → Integer\nend\n"
    implementation = "class Counter\n  def count\n    1\n  end\nend\n"
    [["spec", "src"], ["spec", "spec"], ["spec", "spec/src"], ["src/spec", "src"], [".", "src"]].each do |spec, src|
      files = {
        "parfe.yml" => "spec:\n  source: #{spec}\nbody:\n  source: #{src}\n  output: build\n",
        "#{spec}/shop/counter.parfe" => specification,
        "#{src}/shop/counter.parfeb" => implementation
      }
      build(files) do |project, result|
        assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }, spec
        assert ::File.file?(::File.join(project.output, "shop/counter.parfe.rb")), spec
        assert ::File.file?(::File.join(project.output, "shop/counter.parfeb.rb")), spec
        assert_equal "1\n", run_ruby(project, "puts Counter.new.count")
      end
    end
  end

  # A method with a formula and no implementation is written in the file of the specification
  def test_methods_written_by_their_formulas
    files = {
      "parfe.yml" => "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n",
      "spec/tree.parfe" => <<~PARFE,
        type tree = Leaf | Pair

        data Leaf(n :: Integer)
          def size → Integer ≜ 1
        end

        data Pair(left :: tree, right :: tree, note = :none :: Symbol)
          def size → Integer ≜ left.size + right.size
            decreases self
        end

        module Trees
          def self.mirror(t :: tree) → tree ≜
              if t is Leaf then t else Pair(mirror(t.right), mirror(t.left), t.note)
            decreases t

          def self.depth(t :: tree) → Integer ≜
              if t is Leaf then 1 else let l = depth(t.left) in let r = depth(t.right) in if l > r then l + 1 else r + 1
            decreases t

          def self.sum(n :: Integer) → Integer ≜ if n ≤ 0 then 0 else sum(n - 1) + n
            decreases n

          def self.limit → Integer ≜ Limits.top + 1
        end
      PARFE
      "spec/limits.parfe" => "module Limits\n  def self.top → Integer ≜ 9\nend\n",
      "src/tree.parfeb" => "module Trees\n  def self.sum(n)\n    raise \"the implementation\"\n  end\nend\n"
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      script = <<~RUBY
        t = Pair.new(left: Leaf.new(n: 1), right: Pair.new(left: Leaf.new(n: 2), right: Leaf.new(n: 3), note: :inner))
        p t.size, Trees.depth(t), Trees.limit
        p Trees.mirror(t)
        begin
          Trees.sum(3)
        rescue => error
          puts error.message
        end
      RUBY
      leaf = ->(n) { "#<data Leaf n=#{n}>" }
      assert_equal(
        "3\n3\n10\n#<data Pair left=#<data Pair left=#{leaf.(3)}, right=#{leaf.(2)}, note=:inner>, right=#{leaf.(1)}, note=:none>\nthe implementation\n",
        run_ruby(project, script)
      )
    end
  end

  # The arrays and the sets that a definition writes are those that the Ruby gives
  def test_arrays_and_sets_written_by_formulas
    files = {
      "parfe.yml" => "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n",
      "spec/types.parfe" => <<~PARFE,
        type ty = Classes | Top

        data Classes(names :: frozen Set⟨Symbol⟩)
        end

        data Top()
        end

        data Parameters(required :: frozen Array⟨ty⟩, rest :: ty)
        end

        module Types
          def self.union(a :: ty, b :: ty) → ty ≜
              if a is Top ∨ b is Top then Top() else Classes(a.names->elements ∪ b.names->elements)

          def self.optional(p :: Parameters) → Parameters ≜
              Parameters([union(t, Classes({:nil})) | t ∈ p.required->elements] + [p.rest], Classes(∅))

          def self.accepts?(a :: ty, b :: ty) → bool ≜
              b is Top ∨ (a is Classes ∧ a.names->elements ⊆ b.names->elements)
        end
      PARFE
      "src/types.parfeb" => ""
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      script = <<~RUBY
        a = Classes.new(names: Set[:a])
        b = Classes.new(names: Set[:b])
        p Types.union(a, b) == Types.union(b, a), Types.union(a, b), Types.union(a, Top.new)
        p Types.accepts?(a, Types.union(a, b)), Types.accepts?(Types.union(a, b), a)
        optional = Types.optional(Parameters.new(required: [a, Top.new], rest: b))
        p optional, optional.required.frozen?, optional.rest.names.frozen?
      RUBY
      classes = ->(*names) { "#<data Classes names=#{Set.new(names).inspect}>" }
      assert_equal(
        <<~OUTPUT,
          true
          #{classes.(:a, :b)}
          #<data Top>
          true
          false
          #<data Parameters required=[#{classes.(:a, :nil)}, #<data Top>, #{classes.(:b)}], rest=#{classes.()}>
          true
          true
        OUTPUT
        run_ruby(project, script)
      )
    end
  end

  def test_misplaced_files
    files = {
      "parfe.yml" => "spec:\n  source: spec\nbody:\n  source: src\n  output: build\n",
      "src/shop/counter.parfe" => "class Counter\n  def count → Integer\nend\n",
      "spec/shop/counter.parfeb" => "class Counter\n  def count\n    1\n  end\nend\n"
    }
    build(files) do |project, result|
      assert_equal [
        "spec/shop/counter.parfeb:1:0: an implementation is written in `src`, the `source` of `body` in `parfe.yml`",
        "src/shop/counter.parfe:1:0: a specification is written in `spec`, the `source` of `spec` in `parfe.yml`"
      ], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      refute ::File.exist?(project.output)
    end
  end

  # Settings that are not of the shape are errors, as those with one directory for both kinds of files, which were read
  # before
  def test_settings_errors
    {
      "source: src\noutput: build\n" => "expected the settings of `spec` and `body`",
      "spec: spec\nbody: src\n" => "expected the settings of `spec` and `body`",
      "spec:\n  output: sig\nbody:\n  source: src\n  output: build\n" =>
        "`source` of `spec` is the name of a directory",
      "spec:\n  source: spec\n  output:\n    - sig\nbody:\n  source: src\n  output: build\n" =>
        "`output` of `spec` is the name of a directory",
      "spec:\n  source: spec\nbody:\n  source: src\n" =>
        "`source` and `output` of `body` are the names of directories"
    }.each do |settings, message|
      error = assert_raises(::Parfe::Project::Error) { build({ "parfe.yml" => settings }) }
      assert error.message.end_with?("parfe.yml: #{message}"), error.message
    end
  end

  # The RBS of the specifications is written to the `output` of `spec`, and only where the settings have it
  def test_signatures
    files = {
      "parfe.yml" => "spec:\n  source: spec\n  output: sig\nbody:\n  source: src\n  output: build\n",
      "spec/shop/counter.parfe" => "module Shop\n  # Counts\n  class Counter\n    def count → Integer\n  end\nend\n",
      "src/shop/counter.parfeb" => "module Shop\n  class Counter\n    def count\n      1\n    end\n  end\nend\n"
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal ["shop/counter.rbs"], result.signatures.map { |path| path.delete_prefix("#{project.signatures}/") }
      assert_equal <<~RBS, ::File.read(::File.join(project.signatures, "shop/counter.rbs"))
        # Generated by Parfe from spec/shop/counter.parfe

        module Shop
          # Counts
          class Counter
            def count: () -> Integer
          end
        end
      RBS
    end
    build(files.merge("parfe.yml" => CONFIG)) do |project, result|
      assert_nil project.signatures
      assert_equal [], result.signatures
      assert_equal [], ::Dir.glob("**/*.rbs", base: project.root)
    end

    # A type that is not found stops the build, which writes nothing
    build(files.merge("spec/shop/counter.parfe" => "module Shop\n  class Counter\n    def count → Missing\n  end\nend\n")) do |project, result|
      assert_equal ["spec/shop/counter.parfe:3:18: cannot find the type `Missing`"], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      refute ::File.exist?(project.output)
      refute ::File.exist?(project.signatures)
    end
  end

  def test_build_and_run
    files = {
      "parfe.yml" => CONFIG,
      "spec/shop/item.parfe" => <<~PARFE,
        module Shop
          class Item < Base
            import Tags::{Tag}
            mix Comparable

            def initialize(name :: String, tags :: Array⟨Tag⟩) → void

            def <=>(other :: Item) → Integer

            def describe → String

            def name → String
          end
        end
      PARFE
      "src/shop/item.parfeb" => <<~PARFE,
        module Shop
          class Item
            import Tags::{Tag}
            let @name :: String
            let @tags :: Array⟨Tag⟩

            def initialize(name, tags)
              @name = name
              @tags = tags
            end

            def <=>(other)
              @name <=> other.name
            end

            def describe
              let labels = @tags.map⟨String⟩ { |tag :: Tag| tag.label }
              "\#{kind}: \#{@name} [\#{labels.join(", ")}]"
            end

            attr_reader :name
          end
        end
      PARFE
      "spec/shop/base.parfe" => <<~PARFE,
        module Shop
          class Base
            overridable def kind → String
          end
        end
      PARFE
      "src/shop/base.parfeb" => <<~PARFE,
        module Shop
          class Base
            def kind
              "item"
            end
          end
        end
      PARFE
      "spec/shop/tags.parfe" => <<~PARFE
        module Shop
          module Tags
            data Tag(label :: String, note :: String?)
            end
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      # `Item` is created after `Base`, and its implementation after its specification and the methods of `Base`
      assert_equal(<<~RUBY, ::File.read(::File.join(project.output, "loader.rb")))
        # Generated by Parfe: requires the files, each after the ones it needs when it is loaded

        require_relative "shop/base.parfe.rb"
        require_relative "shop/item.parfe.rb"
        require_relative "shop/tags.parfe.rb"
        require_relative "shop/base.parfeb.rb"
        require_relative "shop/item.parfeb.rb"
      RUBY
      output = run_ruby(project, <<~RUBY)
        tags = [Shop::Tags::Tag.new(label: "new"), Shop::Tags::Tag.new(label: "sale", note: "50%")]
        items = [Shop::Item.new("pen", tags), Shop::Item.new("ink", [])]
        puts items.sort.map(&:describe)
        p tags[0].note
      RUBY
      assert_equal "item: ink []\nitem: pen [new, sale]\nnil\n", output
    end
  end

  def test_backtrace_points_at_the_source
    files = {
      "parfe.yml" => CONFIG,
      "spec/broken.parfe" => <<~PARFE,
        class Broken
          type count = Integer

          def initialize → void

          def run(x :: Integer) → Integer
            raises IOError
        end
      PARFE
      "src/broken.parfeb" => <<~PARFE
        class Broken
          let @count :: Integer
          type size = Integer

          def initialize
            @count = 0
          end

          def run(x)
            decreases x
            raise new ArgumentError("line 11")
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      output = run_ruby(project, <<~RUBY)
        begin
          Broken.new.run(1)
        rescue ArgumentError => error
          puts error.backtrace_locations[0].lineno
        end
      RUBY
      assert_equal "11\n", output
    end
  end

  def test_check
    files = {
      "parfe.yml" => CONFIG,
      "spec/account.parfe" => <<~PARFE,
        class Account
          model funds :: Integer
          invariant funds ≥ 0

          def initialize(balance :: Integer) → void

          def withdraw(amount :: Integer) → Integer
            requires amount > 0
            modifies funds
            ensures  funds′ = funds - amount
        end
      PARFE
      "src/account.parfeb" => <<~PARFE
        class Account
          var @balance :: Integer
          model funds = @balance
          def initialize(balance)
            @balance = balance
          end

          def withdraw(amount)
            modifies @balance

            check! amount ≤ @balance ∧
              amount is Integer
            @balance -= amount
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      output = run_ruby(project, <<~RUBY)
        account = Account.new(10)
        puts account.withdraw(3)
        begin
          account.withdraw(8)
        rescue => error
          puts error.class, error.message, error.backtrace_locations[0].lineno
        end
      RUBY
      assert_equal "7\nRuntimeError\ncheck! failed: amount ≤ @balance ∧ amount is Integer\n11\n", output
    end
  end

  # The places of `frozen T` freeze in the Ruby what they take: the parameters of the methods that the specification
  # declares, the instance variables, also where another file of the implementation assigns them, the values of the
  # methods, and the fields of `data`
  def test_places_that_freeze
    files = {
      "parfe.yml" => CONFIG,
      "spec/index.parfe" => <<~PARFE,
        data Entry(name :: Symbol, tags :: frozen Array⟨Symbol⟩)
        end

        class Index
          def initialize(names :: frozen Array⟨Symbol⟩, counts: :: frozen Hash⟨Symbol, Integer⟩) → void

          def names → frozen Array⟨Symbol⟩

          def kept → frozen Set⟨Symbol⟩

          def keep(name :: Symbol) → void
            modifies self

          def labels → frozen Array⟨String⟩

          def entry → Entry

          def reset → void
            modifies self
        end
      PARFE
      "src/index.parfeb" => <<~PARFE,
        class Index
          let @names :: frozen Array⟨Symbol⟩
          let @counts :: frozen Hash⟨Symbol, Integer⟩
          var @kept :: frozen Set⟨Symbol⟩

          def initialize(names, counts:)
            @names = names
            @counts = counts
            @kept = new Set⟨Symbol⟩
          end

          def names
            @names
          end

          def kept
            @kept
          end

          def keep(name)
            let added = @kept.dup
            added << name
            @kept = added
          end

          def labels
            @names.map { |name| name.to_s }
          end

          def entry
            new Entry(name: :a, tags: @names.select { |name| name != :b })
          end
        end
      PARFE
      "src/index_more.parfeb" => <<~PARFE
        class Index
          def reset
            @kept = new Set⟨Symbol⟩
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      output = run_ruby(project, <<~RUBY)
        names = [:a, :b, :c].map { |name| name }
        index = Index.new(names, counts: { a: 1 })
        index.keep(:x)
        p [names.frozen?, index.names.frozen?, index.kept.frozen?, index.labels.frozen?, index.entry.tags.frozen?]
        index.reset
        p [index.kept.frozen?, index.kept.size]
      RUBY
      assert_equal "[true, true, true, true, true]\n[true, 0]\n", output
    end
  end

  # A write to the standard output or the standard error that fails raises, as to a pipe whose reader is gone, which
  # `raises` says: a method that `puts` leaves midway is an error, and a program that is proved rescues the exception.
  # The standard streams are those of the program that requires `loader.rb`.
  def test_failed_writes_to_the_standard_streams
    files = {
      "parfe.yml" => CONFIG,
      "spec/owner.parfe" => <<~PARFE,
        class Helper
          model level :: Integer

          def initialize → void
            ensures level′ = 0

          def work → void
            modifies self
            raises SystemCallError ensures level′ = 5
            raises IOError ensures level′ = 5
            ensures level′ = 5

          def count → Integer
            ensures result = level
        end

        class Owner
          model helper :: own Helper

          invariant helper->level ≤ 10

          def initialize → void

          def run → void
            modifies self
            raises IOError, SystemCallError

          def small → Integer
            ensures result ≤ 10
        end
      PARFE
      "src/owner.parfeb" => <<~PARFE,
        class Helper
          var @level :: Integer

          model level = @level

          def initialize
            @level = 0
          end

          def work
            @level = 100
            @level = 5
            puts "working"
          end

          def count
            @level
          end
        end

        class Owner
          let @helper :: own Helper

          model helper = @helper

          def initialize
            @helper = new Helper()
          end

          def run
            @helper.work
          end

          def small
            @helper.count
          end
        end
      PARFE
      "src/main.parfeb" => <<~PARFE
        let owner = new Owner()
        begin
          owner.run
          warn "ran"
        rescue SystemCallError
          STDOUT.puts "rescued" if owner.small > 5
          warn "rescued"
        ensure
          warn owner.small
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal [], check(project)
      output, status = run_with_reader_gone(project, :out)
      assert_equal ["rescued\n5\n", 0], [output, status.exitstatus]
      assert_equal "working\ntrue\ntrue\n", run_ruby(project, "puts $stdout.equal?(STDOUT), $stderr.equal?(STDERR)")
    end

    midway = files["src/owner.parfeb"].sub("    @level = 5\n    puts \"working\"\n", "    puts \"working\"\n    @level = 5\n")
    build(files.merge("src/owner.parfeb" => midway)) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal(
        [
          "src/owner.parfeb:12:4: the postcondition `level′ = 5` of `work` does not hold when it raises `IOError`",
          "src/owner.parfeb:12:4: the postcondition `level′ = 5` of `work` does not hold when it raises `SystemCallError`"
        ],
        check(project).map { |error| error.sub(/, when level′.*\z/, "") }.sort
      )
    end
  end

  # An exception that leaves the body of `ractor` stops the program where what `puts` wrote before it does not reach the
  # standard output: what the write raises does not end the Ractor only
  def test_ractors_stop_the_program_where_the_output_fails
    files = {
      "parfe.yml" => CONFIG,
      "src/main.parfeb" => <<~PARFE
        let read = ractor [] {
          begin
            puts "reading"
            [1].fetch(5)
          rescue IOError, SystemCallError
            0
          end
        }
        begin
          warn read.value
        rescue IOError, SystemCallError
          nil
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal [], check(project)
      output, status = run_with_reader_gone(project, :out, sync: false)
      assert_equal 1, status.exitstatus, output
      assert_includes output, "(IndexError)"
      refute_includes output, "Ractor::RemoteError"
    end
  end

  # The Ractors send messages to the ports that the others create, and a message to the port of a Ractor that has
  # ended raises `Ractor::ClosedError`
  def test_ractor_ports
    files = {
      "parfe.yml" => CONFIG,
      "src/main.parfeb" => <<~PARFE
        data Ready(inbox :: Ractor::Port⟨Integer?⟩)
        end

        data Square(value :: Integer)
        end

        let results = new Ractor::Port⟨Ready | Square⟩()
        let worker = ractor [results] {
          let inbox = new Ractor::Port⟨Integer?⟩()
          begin
            results << new Ready(inbox: inbox)
            var n = inbox.receive
            while n
              results.send(new Square(value: n * n))
              n = inbox.receive
            end
          rescue Ractor::ClosedError
            nil
          end
          :done
        }
        begin
          let ready = results.receive
          if ready.is_a?(Ready)
            ready.inbox << 2
            ready.inbox << 3
            ready.inbox << nil
          end
        rescue Ractor::ClosedError
          puts "closed"
        end
        let a = results.receive
        let b = results.receive
        if a.is_a?(Square) && b.is_a?(Square)
          puts a.value + b.value
        end
        puts worker.value
        let port = ractor [] { new Ractor::Port⟨Integer⟩() }.value
        begin
          port << 1
        rescue Ractor::ClosedError
          puts "closed"
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal [], check(project)
      assert_equal "13\ndone\nclosed\n", run_ruby(project, "")
    end
  end

  # The body of `ractor` runs in another Ractor, with its own standard streams, where a write that fails raises too,
  # which the body rescues, and an exception that leaves it stops the program, and not that Ractor only
  def test_ractors_stop_the_program
    files = {
      "parfe.yml" => CONFIG,
      "src/main.parfeb" => <<~PARFE
        let n = 3
        let xs = [1, 2]
        puts ractor [n, xs] { xs.size + n }.value
        let written = ractor [] {
          begin
            warn "written"
            1
          rescue IOError, SystemCallError
            2
          end
        }
        puts written.value
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal [], check(project)
      assert_equal "5\n1\n", run_ruby(project, "")
      output, status = run_with_reader_gone(project, :err)
      assert_equal ["5\n2\n", 0], [output, status.exitstatus]
    end

    files = {
      "parfe.yml" => CONFIG,
      "src/main.parfeb" => <<~PARFE
        ractor [] { [1].fetch(5) }
        loop do
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal [], check(project)
      loader = ::File.join(project.output, "loader.rb")
      reader, writer = ::IO.pipe
      pid = ::Process.spawn(::RbConfig.ruby, "-e", "Warning[:experimental] = false\nload #{loader.inspect}", out: writer, err: writer)
      writer.close
      status = nil
      begin
        ::Timeout.timeout(30) { _, status = ::Process.wait2(pid) }
      rescue ::Timeout::Error
        ::Process.kill(:KILL, pid)
        ::Process.wait(pid)
        flunk "the program goes on after the exception in the Ractor"
      end
      output = reader.read
      reader.close
      assert_equal 1, status.exitstatus, output
      assert_includes output, "(IndexError)"
    end
  end

  # The errors of the check of the project
  def check(project)
    loaded = ::Parfe::Builder.new(project).load
    ::Parfe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage).map { |diagnostic| diagnostic.to_s }
  end

  # Runs the loader with the standard output or the standard error, as `stream` says, a pipe whose reader is gone, where
  # the writes reach the pipes as they are made, or the standard output at its next flush without `sync`, and returns what the other one has and the status
  def run_with_reader_gone(project, stream, sync: true)
    gone, broken = ::IO.pipe
    gone.close
    reader, writer = ::IO.pipe
    streams = stream == :out ? { out: broken, err: writer } : { out: writer, err: broken }
    # Without the warning that Ractors are experimental, which Ruby writes to the standard error
    script = "::STDOUT.sync = #{sync}\nWarning[:experimental] = false\nload #{::File.join(project.output, "loader.rb").inspect}"
    pid = ::Process.spawn(::RbConfig.ruby, "-e", script, **streams)
    broken.close
    writer.close
    output = reader.read
    reader.close
    _, status = ::Process.wait2(pid)
    [output, status]
  end

  # A measure is of the specifications, and the Ruby does not have it
  def test_measure
    files = {
      "parfe.yml" => CONFIG,
      "spec/doubler.parfe" => <<~PARFE,
        # Twice the number
        measure twice(x :: Integer) → Integer ≜
          x + x

        class Doubler
          def double(x :: Integer) → Integer
            ensures result = twice(x)
        end
      PARFE
      "src/doubler.parfeb" => <<~PARFE
        measure same(x :: Integer) → Integer ≜ x

        class Doubler
          def double(x)
            let y = x + x
            assert y = twice(same(x))
            y
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal "8\n", run_ruby(project, "puts Doubler.new.double(4)")
      refute_match(/twice|same/, ::File.read(::File.join(project.output, "doubler.parfe.rb")).delete_prefix("# Twice the number"))
      refute_match(/twice|same/, ::File.read(::File.join(project.output, "doubler.parfeb.rb")))
    end
  end

  # The Ruby and the RBS have no `model data`, and neither do the lines after it move
  def test_model_data
    files = {
      "parfe.yml" => CONFIG,
      "spec/tally.parfe" => <<~PARFE,
        module Tallies
          model data tally(
            total :: Integer,
            names :: set⟨Symbol⟩
          )

          measure added(t :: tally, name :: Symbol) → tally ≜ tally(t.total + 1, t.names ∪ {name})

          class Tally
            model total :: Integer
            model names :: set⟨Symbol⟩

            def initialize → void
              ensures value(self)′ = tally(0, ∅)

            def add(name :: Symbol) → Integer
              modifies total, names
              ensures  value(self)′ = added(value(self), name)
              ensures  result = total′
          end

          measure value(t :: Tally) → tally ≜ tally(t->total, t->names)
        end
      PARFE
      "spec/user.parfe" => <<~PARFE,
        import Tallies::{Tally, tally, value}

        class User
          def use(tally :: Tally) → Integer
            requires value(tally) = Tallies::tally(0, ∅)
            modifies tally
            ensures  result = 1
        end
      PARFE
      "src/user.parfeb" => <<~PARFE,
        class User
          def use(tally)
            tally.add(:a)
          end
        end
      PARFE
      "src/tally.parfeb" => <<~PARFE
        module Tallies
          model data step(by :: Integer)

          class Tally
            var @total :: Integer
            let @names :: own Set⟨Symbol⟩

            model total = @total
            model names = @names

            def initialize
              @total = 0
              @names = new Set⟨Symbol⟩()
            end

            def add(name)
              @names << name
              @total += 1
              assert @total = total + step(1).by
              @total
            end
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal "1\n", run_ruby(project, "puts User.new.use(Tallies::Tally.new)")
      specification = ::File.read(::File.join(project.output, "tally.parfe.rb"))
      assert_equal "  class Tally", specification.lines(chomp: true)[8]
      refute_match(/\btally|Data|added|value/, specification)
      refute_match(/step|Data/, ::File.read(::File.join(project.output, "tally.parfeb.rb")))
    end
  end

  # A private method of a class is loaded, and is called only in the class
  def test_private_class_method
    files = {
      "parfe.yml" => CONFIG,
      "spec/counter.parfe" => <<~PARFE,
        class Counter
          def self.call_helper → Integer
        end
      PARFE
      "src/counter.parfeb" => <<~PARFE
        class Counter
          private def self.helper(value :: Integer) → Integer
            value + 1
          end

          def self.call_helper
            helper(1)
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      output = run_ruby(project, <<~RUBY)
        puts Counter.call_helper
        begin
          Counter.helper(1)
        rescue NoMethodError => error
          puts error.message
        end
      RUBY
      assert_equal "2\nprivate method 'helper' called for class Counter\n", output
    end
  end

  def test_features_of_extern
    files = {
      "parfe.yml" => CONFIG,
      "extern/shellwords.parfe" => <<~PARFE,
        extern "shellwords"
          module Shellwords
            def self.escape(text :: String) → String
          end
        end
      PARFE
      "spec/report.parfe" => <<~PARFE,
        class Report
          def self.command → String
        end
      PARFE
      "src/report.parfeb" => <<~PARFE
        class Report
          def self.command
            "ls " + Shellwords.escape("a b")
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_includes ::File.read(::File.join(project.output, "loader.rb")), "\nrequire \"shellwords\"\n"
      assert_equal "ls a\\ b\n", run_ruby(project, "puts Report.command")
    end
  end

  # An `extern` adds methods to a class that another `extern` declares, as a library does to a class of the core.
  # A call of a method names no constant, so `loader.rb` requires the feature of such an `extern` whatever the
  # files name
  def test_extern_adds_to_a_class
    files = {
      "parfe.yml" => CONFIG,
      "extern/shellwords.parfe" => <<~PARFE,
        extern "shellwords"
          class String
            def shellescape → String
          end

          module Shellwords
            def self.escape(text :: String) → String
          end
        end

        extern
          module Kernel
          end
        end
      PARFE
      "spec/report.parfe" => <<~PARFE,
        class Report
          def self.command → String
        end
      PARFE
      "src/report.parfeb" => <<~PARFE
        class Report
          def self.command
            "ls " + "a b".shellescape
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_includes ::File.read(::File.join(project.output, "loader.rb")), "\nrequire \"shellwords\"\n"
      assert_equal "ls a\\ b\n", run_ruby(project, "puts Report.command")
    end
  end

  # What a class is, with its superclass and whether its exceptions are checked, is written where it is declared, and
  # only a class or a module of `extern` is added to
  def test_extern_adds_to_a_class_of_extern_only
    files = {
      "parfe.yml" => CONFIG,
      "extern/gadget.parfe" => <<~PARFE,
        extern
          class Gadget
            def spin → Integer
          end

          class Broken < StandardError
            def part → Integer
          end

          interface Turning
            def turn → Integer
          end
        end
      PARFE
      "extern/more.parfe" => <<~PARFE,
        extern
          class Gadget < Object
            def stop → Integer
          end

          unchecked class Broken
            def whole → Integer
          end

          interface Turning
            def back → Integer
          end
        end
      PARFE
      "spec/report.parfe" => <<~PARFE,
        class Report
          def self.command → String
        end
      PARFE
      "src/report.parfeb" => <<~PARFE
        class Report
          def self.command
            "ls"
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal(
        [
          "extern/more.parfe:2:17: the superclass of `Gadget` is written where it is declared, at extern/gadget.parfe:2:8",
          "extern/more.parfe:6:18: `unchecked` is written where `Broken` is declared, at extern/gadget.parfe:6:8",
          "extern/more.parfe:10:12: `Turning` is already defined at extern/gadget.parfe:10:12"
        ],
        result.diagnostics.map { |diagnostic| diagnostic.to_s }
      )
    end
  end

  # A class of `extern` can be in a module of the program, as a class of a gem that the program does not have yet: the
  # module that the `extern` writes around it, for the name only, is that of the program, which has implementations
  def test_extern_in_a_module_of_the_program
    files = {
      "parfe.yml" => CONFIG,
      "extern/till.parfe" => <<~PARFE,
        extern
          module Shop
            class Till
              def initialize → void
              def total → Integer
            end
          end
        end
      PARFE
      "spec/shop/report.parfe" => <<~PARFE,
        module Shop
          class Report
            def self.line(till :: Till) → String
          end
        end
      PARFE
      "src/shop/report.parfeb" => <<~'PARFE'
        module Shop
          class Report
            def self.line(till)
              "total: #{till.total}"
            end
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal "total: 3\n", run_ruby(project, <<~RUBY)
        class Shop::Till
          def total = 3
        end
        puts Shop::Report.line(Shop::Till.new)
      RUBY
    end
  end

  # The prelude declares libraries of Ruby's standard library, which `loader.rb` requires where a program uses them
  def test_libraries_of_the_prelude
    files = {
      "parfe.yml" => CONFIG,
      "spec/settings.parfe" => <<~PARFE,
        class Settings
          def self.first_word(text :: String) → String?
          def self.load(path :: String) → unknown
            raises SystemCallError
        end
      PARFE
      "src/settings.parfeb" => <<~PARFE
        class Settings
          def self.first_word(text)
            let scanner = new StringScanner(text)
            scanner.skip(/\\s+/)
            scanner.scan(/\\w+/)
          end

          def self.load(path)
            FileUtils.mkdir_p(File.dirname(path))
            YAML.safe_load(File.read(path))
          end
        end
      PARFE
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      loader = ::File.read(::File.join(project.output, "loader.rb"))
      assert_includes loader, "\nrequire \"fileutils\"\nrequire \"strscan\"\nrequire \"yaml\"\n"
      path = ::File.join(project.output, "settings", "parfe.yml")
      output = run_ruby(project, <<~RUBY)
        puts Settings.first_word("  source: src")
        ::FileUtils.rm_rf(#{::File.dirname(path).inspect})
        begin
          Settings.load(#{path.inspect})
        rescue ::Errno::ENOENT
          ::File.write(#{path.inspect}, "source: src\\n")
        end
        puts Settings.load(#{path.inspect}).inspect
      RUBY
      assert_equal "source\n{\"source\" => \"src\"}\n", output
    end
  end

  # A class is created after its superclass, whose methods it does not need until an object is called, so a class and
  # its subclass are written in one pair of files
  def test_class_and_subclass_in_one_pair_of_files
    files = {
      "parfe.yml" => CONFIG,
      "spec/shapes.parfe" => "class Base\n  def size → Integer\nend\n\nclass Sub < Base\n  def extra → Integer\nend\n",
      "src/shapes.parfeb" => "class Base\n  def size\n    1\n  end\nend\n\nclass Sub\n  def extra\n    2\n  end\nend\n"
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal "3\n", run_ruby(project, "puts Sub.new.size + Sub.new.extra")
    end
  end

  # The body of a class in an implementation runs when it is loaded, and can call the methods that the class has from
  # its superclass, so it is loaded after their implementation
  def test_bodies_that_call_the_methods_of_the_superclass
    files = {
      "parfe.yml" => CONFIG,
      "spec/a.parfe" => "class Sub < Base\n  def self.made → Integer\nend\n",
      "src/a.parfeb" => "class Sub\n  MADE = make :: Integer\n\n  def self.made\n    MADE\n  end\nend\n",
      "spec/b.parfe" => "class Base\n  def self.make → Integer\nend\n",
      "src/b.parfeb" => "class Base\n  def self.make\n    7\n  end\nend\n"
    }
    build(files) do |project, result|
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      assert_equal "7\n", run_ruby(project, "puts Sub.made")
    end
  end

  def test_cycle
    files = {
      "parfe.yml" => CONFIG,
      "spec/a.parfe" => "class A < B\n  X = 1 :: Integer\nend\n",
      "spec/b.parfe" => "class B\n  Y = A::X :: Integer\nend\n"
    }
    build(files) do |project, result|
      assert_equal(
        ["spec/a.parfe:1:0: the files need each other when they are loaded: spec/a.parfe → spec/b.parfe → spec/a.parfe"],
        result.diagnostics.map { |diagnostic| diagnostic.to_s }
      )
      refute ::File.exist?(project.output)
    end
  end

  def test_errors
    files = {
      "parfe.yml" => CONFIG,
      "spec/a.parfe" => "class A\n  def a → void\nend\n",
      "src/a.parfeb" => "class A\n  def a\n    Missing.new\n  end\nend\n",
      "spec/b.parfe" => "class A\n  def b → void\nend\n",
      "spec/c.parfe" => "class C\n  def c(\nend\n"
    }
    build(files) do |project, result|
      assert_equal(
        [
          "spec/c.parfe:3:0: expected a parameter name, but found `end`", "spec/b.parfe:1:6: `A` is already defined at spec/a.parfe:1:6",
          "spec/b.parfe:2:6: `A#b` has no implementation"
        ],
        result.diagnostics.map { |diagnostic| diagnostic.to_s }
      )
    end

    files.delete("spec/b.parfe")
    files.delete("spec/c.parfe")
    build(files) do |project, result|
      assert_equal ["src/a.parfeb:3:4: cannot find `Missing`"], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      refute ::File.exist?(project.output)
    end
  end
end
