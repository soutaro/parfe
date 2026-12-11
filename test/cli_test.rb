require_relative "test_helper"

class CLITest < Minitest::Test
  def run_cli(*argv)
    stdout = StringIO.new
    stderr = StringIO.new
    status = ::Roupe::CLI.new(stdout: stdout, stderr: stderr).run(argv)
    [status, stdout.string, stderr.string]
  end

  def test_version
    status, stdout, _ = run_cli("--version")

    assert_equal 0, status
    assert_equal "roupe #{::Roupe::VERSION}\n", stdout
  end

  def test_help
    status, stdout, _ = run_cli

    assert_equal 0, status
    assert_equal ::Roupe::CLI::USAGE, stdout
  end

  def test_format
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "a.roupeb")
      ::File.write(path, "if a\n  foo(1)\nend\n")
      status, stdout, _ = run_cli("format", path)

      assert_equal 0, status
      assert_equal "foo(1) if a\n", stdout
    end
  end

  # A `.roupe` file is a specification, whose methods have no bodies
  def test_format_specification
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "a.roupe")
      ::File.write(path, "class A\n  def a  → Integer\n    ensures result > 0\n  def b → void\nend\n")
      status, stdout, _ = run_cli("format", path)

      assert_equal 0, status
      assert_equal "class A\n  def a → Integer\n    ensures result > 0\n  def b → void\nend\n", stdout

      ::File.write(path, "class A\n  def a → Integer\n    1\n  end\nend\n")
      status, _, stderr = run_cli("format", path)

      assert_equal 1, status
      assert_equal "#{path}:3:4: a specification has no code: write it in the implementation, the `.roupeb` file\n", stderr
    end
  end

  def test_format_syntax_error
    ::Dir.mktmpdir do |dir|
      path = ::File.join(dir, "a.roupe")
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
    assert_equal "Usage: roupe format FILE\n", stderr
  end

  def test_build
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "roupe.yml"), "source: src\noutput: build\n")
      ::Dir.mkdir(::File.join(dir, "src"))
      ::File.write(::File.join(dir, "src", "a.roupe"), "class A\n  def a → Integer\nend\n")
      ::File.write(::File.join(dir, "src", "a.roupeb"), "class A\n  def a\n    1\n  end\nend\n")
      status, stdout, _ = run_cli("build", ::File.join(dir, "roupe.yml"))

      assert_equal 0, status
      assert_equal "Wrote 3 files to build\n", stdout
      assert_equal "class A\n\nend\n", ::File.read(::File.join(dir, "build", "a.roupe.rb"))
      assert_equal "class A\n  def a\n    1\n  end\nend\n", ::File.read(::File.join(dir, "build", "a.roupeb.rb"))

      ::File.delete(::File.join(dir, "src", "a.roupeb"))
      ::File.write(::File.join(dir, "src", "a.roupe"), "class A < B\nend\n")
      status, _, stderr = run_cli("build", ::File.join(dir, "roupe.yml"))

      assert_equal 1, status
      assert_equal "src/a.roupe:1:10: cannot find `B`\n", stderr
    end
  end

  def test_check
    ::Dir.mktmpdir do |dir|
      ::File.write(::File.join(dir, "roupe.yml"), "source: src\noutput: build\n")
      ::Dir.mkdir(::File.join(dir, "src"))
      ::File.write(::File.join(dir, "src", "a.roupe"), "class A\n  def a → Integer\nend\n")
      ::File.write(::File.join(dir, "src", "a.roupeb"), "class A\n  def a\n    1\n  end\nend\n")
      status, stdout, _ = run_cli("check", ::File.join(dir, "roupe.yml"))

      assert_equal 0, status
      assert_equal "No errors\n", stdout

      ::File.write(::File.join(dir, "src", "a.roupeb"), "class A\n  def a\n    \"a\"\n  end\nend\n")
      status, stdout, stderr = run_cli("check", ::File.join(dir, "roupe.yml"))

      assert_equal 1, status
      assert_equal "1 error\n", stdout
      assert_equal "src/a.roupeb:3:4: expected `Integer`, but `String`\n", stderr
    end
  end

  def test_build_without_config
    ::Dir.mktmpdir do |dir|
      status, _, stderr = run_cli("build", ::File.join(dir, "roupe.yml"))

      assert_equal 1, status
      assert_match(/No such file or directory/, stderr)
    end
  end

  def test_unknown_command
    status, _, stderr = run_cli("frobnicate")

    assert_equal 1, status
    assert_match(/Unknown command: frobnicate/, stderr)
  end
end
