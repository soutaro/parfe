require_relative "test_helper"
require "open3"
require "rbconfig"

# The gem has all that the command needs where only the gem is installed
class GemTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  # Runs a command of Ruby without the environment of Bundler, which has the files of the repository
  def run_ruby(environment, *arguments, chdir:)
    output, status = ::Open3.capture2e(environment.merge("RUBYOPT" => nil, "RUBYLIB" => nil, "BUNDLE_GEMFILE" => nil), ::RbConfig.ruby, *arguments, chdir: chdir)
    assert status.success?, output
    output
  end

  def test_installed_gem
    ::Dir.mktmpdir do |dir|
      gems = ::File.join(dir, "gems")
      package = ::File.join(dir, "parfe.gem")
      environment = { "GEM_HOME" => gems, "GEM_PATH" => gems }
      run_ruby(environment, "-S", "gem", "build", "parfe.gemspec", "--output", package, chdir: ROOT)
      run_ruby(environment, "-S", "gem", "install", "--local", "--no-document", "--install-dir", gems, package, chdir: dir)
      parfe = ::File.join(gems, "bin", "parfe")

      assert_equal "parfe #{::Parfe::VERSION}\n", run_ruby(environment, parfe, "version", chdir: dir)

      project = ::File.join(dir, "shop")
      ::FileUtils.cp_r(::File.join(ROOT, "examples/shop"), project)
      ::FileUtils.rm_rf(::File.join(project, "build"))

      assert_equal "No errors\n", run_ruby(environment, parfe, "check", "--no-cache", chdir: project)
      run_ruby(environment, parfe, "build", chdir: project)

      assert_includes run_ruby({}, ::File.join(project, "build/loader.rb"), chdir: project), "the cart is ordered"
    end
  end

  # The version of Z3 that the README says is the one that the tests run with
  def test_version_of_z3_in_the_readme
    version = ::File.read(::File.join(ROOT, ".z3-version")).strip
    readme = ::File.read(::File.join(ROOT, "README.md"))

    assert_includes readme, "Parfe is tested with Z3 #{version}:"
    assert_includes readme, "z3-solver==#{version}.*"
  end
end
