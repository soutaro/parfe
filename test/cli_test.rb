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
      path = ::File.join(dir, "a.roupe")
      ::File.write(path, "if a\n  foo(1)\nend\n")
      status, stdout, _ = run_cli("format", path)

      assert_equal 0, status
      assert_equal "foo(1) if a\n", stdout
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

  def test_unknown_command
    status, _, stderr = run_cli("frobnicate")

    assert_equal 1, status
    assert_match(/Unknown command: frobnicate/, stderr)
  end
end
