require_relative "test_helper"
require "open3"
require "rbconfig"

# The example of the README has no errors, and does what the README says
class ReadmeTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  # The code blocks of the section of the example
  BLOCKS = ::File.read(::File.join(ROOT, "README.md"))[/^## Example\n.*?(?=^## )/m].scan(/^```\w+\n(.*?)^```$/m).flatten

  # The two files of the example, by their paths, which are the first lines of their blocks
  FILES = BLOCKS.to_h { |block| [block[/\A# (\S+\.parfeb?)$/, 1], block] }.except(nil)

  # What `parfe check` prints in the README, in its order
  CHECKS = BLOCKS.filter_map { |block| block[/\A\$ parfe check\n(.*)\z/m, 1] }

  CONFIG = <<~YAML
    spec:
      source: spec
    body:
      source: src
      output: build
  YAML

  def in_project(files)
    ::Dir.mktmpdir do |dir|
      files.merge("parfe.yml" => CONFIG).each do |path, source|
        ::FileUtils.mkdir_p(::File.dirname(::File.join(dir, path)))
        ::File.write(::File.join(dir, path), source)
      end
      yield dir
    end
  end

  def parfe(dir, *arguments)
    ::Open3.capture2e(::RbConfig.ruby, "-I", ::File.join(ROOT, "lib"), ::File.join(ROOT, "exe/parfe"), *arguments, chdir: dir).first
  end

  # The values of a counterexample are those that Z3 finds first, which another version of it can change
  def without_values(output)
    output.gsub(/ = -?\d+(?=,|$)/, " = _")
  end

  def test_example_is_proved
    assert_equal ["spec/account.parfe", "src/account.parfeb"], FILES.keys
    in_project(FILES) do |dir|
      assert_equal CHECKS.fetch(0), parfe(dir, "check", "--no-cache")
    end
  end

  def test_example_without_the_overdraft_is_rejected
    path = "src/account.parfeb"
    changed = FILES.fetch(path).lines.reject { |line| line.include?("raise new Overdraft") }.join
    refute_equal FILES.fetch(path), changed
    in_project(FILES.merge(path => changed)) do |dir|
      assert_equal without_values(CHECKS.fetch(1)), without_values(parfe(dir, "check", "--no-cache"))
    end
  end

  def test_ruby_of_the_example_runs
    program = BLOCKS.find { |block| block.start_with?("require_relative") }
    in_project(FILES) do |dir|
      parfe(dir, "build")
      ::File.write(::File.join(dir, "main.rb"), program.sub(/^(account\.balance) # => (\d+)$/, 'puts \1'))
      output, status = ::Open3.capture2e(::RbConfig.ruby, ::File.join(dir, "main.rb"))
      assert status.success?, output
      assert_equal program[/# => (.*\n)/, 1], output
    end
  end
end
