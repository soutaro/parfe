require_relative "test_helper"

# The Ractors that check read the constants of the library
class RactorTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  # Each file of the compiler says that its constants are frozen with what they have: Ruby does not load a file with
  # one that is not, which a Ractor would not read
  def test_constants_are_shareable
    paths = ::Dir.glob(::File.join(ROOT, "src", "**", "*.parfeb"))
    refute_empty paths
    paths.each do |path|
      assert ::File.read(path).start_with?("# shareable_constant_value: literal\n"), path
    end
  end
end
