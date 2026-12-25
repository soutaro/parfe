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
    assert_equal ["spec/calendar.parfe", "src/calendar.parfeb"], FILES.keys
    in_project(FILES) do |dir|
      assert_equal CHECKS.fetch(0), parfe(dir, "check", "--no-cache")
    end
  end

  # The change of the body that the README tells of, which goes back to the end of a booking that is within another one
  def files_with_the_bug
    path = "src/calendar.parfeb"
    condition = " if booking.finish > time"
    assert_equal 1, FILES.fetch(path).scan(condition).size
    FILES.merge(path => FILES.fetch(path).sub(condition, ""))
  end

  # Builds the files, and returns what the program of the README prints with them
  def run_program(files)
    program = BLOCKS.find { |block| block.start_with?("require_relative") }
    in_project(files) do |dir|
      parfe(dir, "build")
      ::File.write(::File.join(dir, "main.rb"), program.sub(/^(Calendar\..*) # => \d+$/, 'puts \1'))
      output, status = ::Open3.capture2e(::RbConfig.ruby, ::File.join(dir, "main.rb"))
      assert status.success?, output
      output
    end
  end

  def test_example_with_the_bug_is_rejected
    in_project(files_with_the_bug) do |dir|
      assert_equal without_values(CHECKS.fetch(1)), without_values(parfe(dir, "check", "--no-cache"))
    end
  end

  def test_ruby_of_the_example_runs
    assert_equal "720\n", run_program(FILES)
    assert_includes BLOCKS.last, "# => 720\n"
    assert_equal "660\n", run_program(files_with_the_bug)
  end
end
