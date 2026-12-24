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

  # The resolver takes the contexts and the aliases of the gem, and gives its results
  def test_resolver
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      ::Foo::Bar ::Bar ::Bar
      ::Foo::Bar::_Each
      [::Foo::t, [::Foo, ::Foo::t]] true true true
      [nil, [::Foo, ::Foo::Nope, ::Nope]]
      false nil ::Foo::Bar::_Each
      RuntimeError: Type name must be a class name: _Each
      RuntimeError true
      RuntimeError: The namespace is not of a class or a module: foo::
      ArgumentError: An alias of a declared name: ::Foo
    OUTPUT
      require "rbs/resolver/type_name_resolver"
      include RBS

      name = ->(string) { TypeName.parse(string) }
      names = Set[name.("::Foo"), name.("::Bar"), name.("::Foo::Bar"), name.("::Foo::Bar::_Each"), name.("::Foo::t")]
      foo = [nil, name.("::Foo")]
      aliases = {
        name.("::Foo::Baz") => [name.("Bar"), foo],
        name.("::Loop") => [name.("Loop2"), nil],
        name.("::Loop2") => [name.("Loop"), nil]
      }
      resolver = Resolver::TypeNameResolver.new(names, aliases)

      # The innermost module that has the name, through the modules that RBS does not declare, and the alias
      puts [[foo, false], nil].map { |context| resolver.resolve(name.("Bar"), context: context) }.push(
        resolver.resolve(name.("Bar"), context: [[nil, name.("::Bar")], false])
      ).join(" ")
      puts resolver.resolve(name.("Baz::_Each"), context: foo)

      # The result with the names that it depends on is frozen, and is one object for a name in an equal context
      found = resolver.resolve_with_dependencies(name.("t"), context: foo)
      again = resolver.resolve_with_dependencies(name.("t"), context: [nil, name.("::Foo")])
      puts "[#{found[0]}, [#{found[1].join(", ")}]] #{found.frozen?} #{found[1].frozen?} #{found.equal?(again)}"
      missing = resolver.resolve_with_dependencies(name.("Nope"), context: foo)
      puts "[#{missing[0].inspect}, [#{missing[1].join(", ")}]]"

      # `false` for an alias that leads to itself, also after `resolve` of it, and nil for a name that is not found
      resolver.resolve(name.("Loop"), context: nil)
      puts [name.("Loop"), name.("Nope"), name.("::Foo::Bar::_Each")].map { |n| resolver.resolve_namespace(n, context: nil) || resolver.resolve_namespace(n, context: nil).inspect }.join(" ")
      begin
        resolver.resolve_namespace(name.("_Each"), context: nil)
      rescue RuntimeError => error
        puts "#{error.class}: #{error.message}"
      end
      begin
        resolver.resolve(name.("Bar"), context: [nil, name.("::Nope")])
      rescue RuntimeError => error
        puts "#{error.class} #{error.message.start_with?("Context must be normalized: ")}"
      end
      begin
        resolver.resolve(name.("foo::Bar"), context: nil)
      rescue RuntimeError => error
        puts "#{error.class}: #{error.message}"
      end
      begin
        Resolver::TypeNameResolver.new(names, { name.("::Foo") => [name.("Bar"), nil] })
      rescue ArgumentError => error
        puts "#{error.class}: #{error.message}"
      end
    RUBY
  end

  # The names that the clauses of `use` give, with the directives and the table as the callers of the gem make them
  def test_use_map
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      ::Foo:: Set ["::Foo::M", "::Foo::_I"]
      ::Foo::M:: Set ["::Foo::M::t"]
      true true true
      false
      ::Foo::M ::Foo::M::t ::Foo::M ::Foo::_I nil nil nil
      ::Foo::_I Top
      nil
      ::Foo::N
    OUTPUT
      require "rbs/environment/use_map"
      require "rbs/ast/directives"
      include RBS

      Use = AST::Directives::Use
      name = ->(string) { TypeName.parse(string) }
      table = Environment::UseMap::Table.new
      table.known_types.merge(%w[::Foo ::Foo::M ::Foo::_I ::Foo::M::t ::Top].map(&name))
      table.compute_children

      # The type names of each namespace but the root, as the sets of the gem
      puts table.children.map { |namespace, names| "#{namespace} #{names.class} #{names.map(&:to_s).sort}" }.sort

      # The directives are made with the keywords of the gem, and are equal by their fields
      use = Use.new(
        clauses: [
          Use::SingleClause.new(type_name: name.("Foo::M"), new_name: :FM, location: nil),
          Use::WildcardClause.new(namespace: Namespace.parse("Foo::"), location: nil)
        ],
        location: nil
      )
      puts "#{use.frozen?} #{use.clauses.frozen?} #{use == Use.new(clauses: use.clauses.dup, location: nil)}"
      puts AST::Directives::ResolveTypeNames.new(value: false, location: nil).value

      map = Environment::UseMap.new(table: table)
      use.clauses.each { |clause| map.build_map(clause) }
      puts %w[FM FM::t M _I Top ::M Bar::M].map { |string| map.resolve?(name.(string)) || "nil" }.join(" ")
      puts %w[_I Top].map { |string| map.resolve(name.(string)) }.join(" ")

      # The names that are added to the table after `compute_children` are not in its namespaces
      table.known_types << name.("::Foo::N")
      puts map.build_map(use.clauses[1]).resolve?(name.("N")).inspect
      table.compute_children
      puts map.build_map(use.clauses[1]).resolve?(name.("N"))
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
