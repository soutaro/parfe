require_relative "test_helper"
require "roupe/compiled"
require "open3"
require "rbconfig"

# The examples have no errors, and print what they should
class ExamplesTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  # Checks the example, builds it in a temporary directory, and returns what it prints
  def run_example(name)
    project = ::Roupe::Project.load(::File.join(ROOT, "examples", name, "roupe.yml"))
    loaded = ::Roupe::Builder.new(project).load
    assert_equal [], loaded.diagnostics.map { |diagnostic| diagnostic.to_s }
    diagnostics = ::Roupe::TypeChecker.check(loaded.environment, loaded.programs, loaded.units.map { |unit| unit.program })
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
end
