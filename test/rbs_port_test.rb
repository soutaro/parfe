require_relative "test_helper"
require "open3"
require "rbconfig"

# The port of the rbs gem in `rbs/` has no errors, and its files give the callers of the gem what those of the gem do.
# `rbs/bin/test` runs the tests of the gem with them.
class RBSPortTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  def test_check
    output, status = run_parfe("check")
    assert_equal("No errors\n", output.lines.last)
    assert_predicate(status, :success?)
  end

  # What the files write in the place of those of the gem, in a process that has no other `RBS`
  def test_names
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      ::Foo::_Bar interface [:Foo] true
      "::Foo::_Bar"
      [["::A::B::", [:A, :B]], ["::A::", [:A]], ["::", []]]
      true true false true
      true true
      true true
    OUTPUT
      require "json"
      require "rbs/type_name"
      include RBS

      name = TypeName.parse("::Foo::_Bar")
      puts "#{name} #{name.kind} #{name.namespace.path} #{name.absolute?}"
      puts name.to_json
      p Namespace.parse("::A::B").ascend.map { |namespace| [namespace.to_s, namespace.path] }

      # The names are interned, and `new` of the gem makes an object of its own
      own = Namespace.new(path: [:Foo], absolute: true)
      made = TypeName.new(namespace: own, name: :_Bar)
      puts "#{Namespace[[:Foo], 1].equal?(name.namespace)} #{own == name.namespace} #{own.equal?(name.namespace)} #{TypeName[own, :_Bar].equal?(name)}"
      puts "#{made == name} #{{ name => true }[made]}"

      # An object that `Marshal` or `with` makes is equal to the interned one
      puts "#{Marshal.load(Marshal.dump(name)) == name} #{name.with(name: :_Baz) == TypeName.parse("::Foo::_Baz")}"
    RUBY
  end

  private

  def run_parfe(command)
    Open3.capture2e(RbConfig.ruby, ::File.join(ROOT, "exe/parfe"), command, ::File.join(ROOT, "rbs/parfe.yml"))
  end

  def run_port(program)
    lib = ::File.join(ROOT, "rbs/lib")
    output, = Open3.capture2e(RbConfig.ruby, "-I#{lib}", "-e", program)
    output
  end
end
