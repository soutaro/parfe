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
      RBS::AST::Directives::Base false false false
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

      # The directives are made with the keywords of the gem, and are objects of `Base` that are not frozen, as its are
      use = Use.new(
        clauses: [
          Use::SingleClause.new(type_name: name.("Foo::M"), new_name: :FM, location: nil),
          Use::WildcardClause.new(namespace: Namespace.parse("Foo::"), location: nil)
        ],
        location: nil
      )
      puts "#{Use.superclass} #{use.frozen?} #{use.clauses.frozen?} #{use == Use.new(clauses: use.clauses, location: nil)}"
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

  # The lines of a buffer, and the positions of a buffer of lines of another, as the gem gives them
  def test_buffer
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      [0...3, 4...7, 9...10, 11...11] ["abc", "déf", "x", ""] 4 11
      [[1, 0], [1, 3], [2, 0], [3, -1], [3, 0], [4, 0], [5, 0]]
      [0, 5, 11, 11, 9]
      "bc\\néf" a.rbs 1 [1, 6, nil] [1, 6, nil] true
      [0, 5, 6, 11] [0, 5, 6, 11]
      #<RBS::Buffer @name=a.rbs, @content=6 bytes, @lines=2 lines,>
      RuntimeError: Line 1 cannot contain newline character.
    OUTPUT
      require "rbs/buffer"

      buffer = RBS::Buffer.new(name: "a.rbs", content: "abc\ndéf\r\nx\n")
      puts "#{buffer.ranges} #{buffer.lines} #{buffer.line_count} #{buffer.last_position}"
      # A position after the end of a line is of the next line, and one after the last line of a line after it
      p [0, 3, 4, 8, 9, 11, 12].map { |pos| buffer.pos_to_loc(pos) }
      p [[1, 0], [2, 1], [4, 0], [5, 3], [0, -2]].map { |loc| buffer.loc_to_pos(loc) }

      # A buffer of lines of the buffer, whose positions are those of the buffer
      sub = buffer.sub_buffer(lines: [1...3, 5...7])
      positions = [0, 4, 6]
      puts "#{sub.content.inspect} #{sub.name} #{sub.depth} #{positions.map { |pos| sub.parent_position(pos) }} " \
           "#{positions.map { |pos| sub.absolute_position(pos) }} #{sub.top_buffer.equal?(buffer) && sub.parent[0].equal?(buffer)}"

      # The offsets in characters of the offsets in bytes of the top buffer, in any order
      offsets = [0, 5, 7, 12]
      puts "#{offsets.reverse.map { |offset| sub.character_offset(offset) }.reverse} #{offsets.map { |offset| buffer.character_offset(offset) }}"

      puts sub.detach.inspect.sub(/:\d+ /, " ")
      begin
        buffer.sub_buffer(lines: [2..5])
      rescue => error
        puts "#{error.class}: #{error.message}"
      end
    RUBY
  end

  # The types, with the substitutions, as the gem gives them, and what the port adds to make a function
  def test_types
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      Array[T] | { name: String, ?age: Integer } | ^(Integer x, ?String, *untyped, key: bool) { (T) -> void } -> [ self, instance, class ]?
      Array[::Integer] | { name: String, ?age: Integer } | ^(Integer x, ?String, *untyped, key: bool) { (::Integer) -> void } -> [ self, ::Foo, class ]?
      true [:T] []
      true true false
      "here" (::Integer) -> void
      true true true 1 false true
      RBS::Types::ClassInstance RBS::Types::Record RBS::Types::Proc
      ::Array[T] | { name: ::String, ?age: ::Integer } | ^(::Integer x, ?::String, *untyped, key: bool) { (T) -> void } -> [ self, instance, class ]?
      bool | { name: String, ?age: Integer } | ^(Integer x, ?String, *untyped, key: bool) { (T) -> void } -> [ self, instance, class ]?
      {"class":"optional","type":{"class":"tuple","types":[{"class":"literal","literal":":a","location":null},{"class":"variable","name":"T","location":null}],"location":null},"location":null}
      { a: Integer } [:a] {} true
      ["A", "B"] true
      Integer x, ?String, key: bool, void, Integer x
      (Integer x) -> void, (Integer x, *untyped rest, key: bool) -> void
      FrozenError
      Integer x, ?String, *untyped, key: bool, ?size: Integer, ?at: String | Integer x, ?String, *untyped, key: bool, ?at: String, ?size: Integer | [:key] [:size, :at]
      true true false true
      key size? at?
    OUTPUT
      require "json"
      require "rbs/types"
      require "rbs/substitution"
      include RBS

      name = ->(string) { TypeName.parse(string) }
      instance = ->(string, *args) { Types::ClassInstance.new(name: name.(string), args: args, location: nil) }
      param = ->(type, name = nil) { Types::Function::Param.new(type: type, name: name) }
      variable = Types::Variable.new(name: :T, location: nil)
      function = Types::Function.new(
        required_positionals: [param.(instance.("Integer"), :x)],
        optional_positionals: [param.(instance.("String"))],
        rest_positionals: param.(Types::Bases::Any.new(location: nil)),
        trailing_positionals: [],
        required_keywords: { key: param.(Types::Bases::Bool.new(location: nil)) },
        optional_keywords: {},
        rest_keywords: nil,
        return_type: Types::Optional.new(
          type: Types::Tuple.new(
            types: [Types::Bases::Self.new(location: nil), Types::Bases::Instance.new(location: nil), Types::Bases::Class.new(location: nil)],
            location: nil
          ),
          location: nil
        )
      )
      block = Types::Block.new(
        type: Types::Function.empty(Types::Bases::Void.new(location: nil)).update(required_positionals: [param.(variable)]),
        required: true
      )
      type = Types::Union.new(
        types: [
          instance.("Array", variable),
          Types::Record.new(all_fields: { name: [instance.("String"), true], age: [instance.("Integer"), false] }, location: nil),
          Types::Proc.new(type: function, block: block, location: nil)
        ],
        location: nil
      )
      puts type

      # The types of a substitution take the places of the variables, and of `instance` and `class`
      subst = Substitution.build([:T], [instance.("::Integer")], instance_type: instance.("::Foo"))
      puts type.sub(subst)
      puts "#{type.sub(Substitution.new).equal?(type)} #{type.free_variables.to_a} #{type.sub(subst).free_variables.to_a}"
      puts "#{type.has_self_type?} #{type.has_classish_type?} #{type.with_nonreturn_void?}"

      # A block keeps its location, which that of the gem loses
      placed = Types::Block.new(type: block.type, required: true, location: "here").sub(subst)
      puts "#{placed.location.inspect} (#{placed.type.param_to_s}) -> #{placed.type.return_to_s}"

      # Two types are equal wherever they are written, and are the keys of a hash
      again = type.map_type_name { |type_name, _, _| TypeName.new(namespace: type_name.namespace, name: type_name.name) }
      elsewhere = Types::Variable.new(name: :T, location: "elsewhere")
      puts "#{type == again} #{type.eql?(again)} #{type.hash == again.hash} #{{ type => 1 }[again]} #{type == type.sub(subst)} #{variable == elsewhere}"

      # The methods that take a block give an enumerator without one, as those of the gem do
      puts type.each_type.map(&:class).join(" ")
      puts type.map_type_name { |type_name, _, _| type_name.absolute! }
      puts type.map_type.with_index { |ty, index| index.zero? ? Types::Bases::Bool.new(location: nil) : ty }
      puts Types::Optional.new(type: Types::Tuple.new(types: [Types::Literal.new(literal: :a, location: nil), variable], location: nil), location: nil).to_json

      # What `lib/` adds: a record of its fields, the variables that are new, and the functions with other fields
      record = Types::Record.new(fields: { a: instance.("Integer") }, location: nil)
      puts "#{record} #{record.fields.keys} #{record.optional_fields} #{record == Types::Record.new(all_fields: { a: [instance.("Integer"), true] }, location: nil)}"
      puts "#{Types::Variable.build([:A, :B]).map(&:to_s)} #{Types::Variable.fresh(:U).name.to_s.start_with?("U@")}"
      puts "#{function.update(rest_positionals: nil).param_to_s}, #{function.with_return_type(Types::Bases::Void.new(location: nil)).return_to_s}, #{function.drop_head[0]}"

      # A type does not change: the parameters of a function are added to a builder
      builder = Types::Function::Builder.new(Types::Bases::Void.new(location: nil))
      builder.required_positionals << param.(instance.("Integer"), :x)
      before = builder.to_function
      builder.required_keywords[:key] = param.(Types::Bases::Bool.new(location: nil))
      builder.rest_positionals = param.(Types::Bases::Any.new(location: nil), :rest)
      puts "(#{before.param_to_s}) -> #{before.return_to_s}, (#{builder.to_function.param_to_s}) -> #{builder.to_function.return_to_s}"
      begin
        before.required_positionals << param.(instance.("Integer"), :y)
      rescue => error
        puts error.class
      end

      # The keywords of a function are one list, which the hashes of the gem are made of and made from, and two
      # functions are equal with their keywords in any order
      keywords = function.update(optional_keywords: { size: param.(instance.("Integer")), at: param.(instance.("String")) })
      swapped = keywords.update(optional_keywords: keywords.optional_keywords.to_a.reverse.to_h)
      puts "#{keywords.param_to_s} | #{swapped.param_to_s} | #{keywords.required_keywords.keys} #{keywords.optional_keywords.keys}"
      puts "#{keywords == swapped} #{keywords.hash == swapped.hash} #{keywords == function} #{keywords.sub(subst) == swapped.sub(subst)}"
      puts keywords.keyword_list.map { |keyword| "#{keyword.name}#{keyword.required ? "" : "?"}" }.join(" ")
    RUBY
  end

  # The type parameters and the method types take the keywords of the gem, and give its results
  def test_method_types
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      [unchecked out T < Comparable = Integer, U] (T) { (U) [self: T] -> void } -> Array[T]
      [:T, :U] [:V] [:W, :V]
      [unchecked out T < Comparable = Integer, U] (T) { (U) [self: T] -> void } -> Array[bool]
      true false
      Comparable nil true false true
      true true true false false
      true false true
      ["unchecked out A < Comparable = Integer", "B"]
      [S < bool = bool] (String) -> Array[bool]
      ["A", "B = A"]
      ["bool", "Integer"] [] [[:U, "untyped"], [:T, "Integer"]]
      nil ["T = Array[T]"]
      ["out T < Array[T]"]
      ["T", "Array[T]", "U", "void", "T"] (T) -> Array[T]
      [unchecked out T < Comparable? = Integer?, U] (T) { (U) [self: T] -> void } -> Array[T]
      {"name":"U","variance":"invariant","unchecked":false,"location":null,"upper_bound":null,"lower_bound":null,"default_type":null}
      true true FrozenError
    OUTPUT
      require "json"
      require "rbs/method_type"
      include RBS

      instance = ->(string, *args) { Types::ClassInstance.new(name: TypeName.parse(string), args: args, location: nil) }
      variable = ->(name) { Types::Variable.new(name: name, location: nil) }
      param = ->(type) { Types::Function::Param.new(type: type, name: nil) }
      void = Types::Bases::Void.new(location: nil)
      bool = Types::Bases::Bool.new(location: nil)

      # `new` of the gem takes the bounds as `upper_bound` and `lower_bound`
      t = AST::TypeParam.new(
        name: :T, variance: :covariant, upper_bound: instance.("Comparable"), lower_bound: nil, location: nil,
        default_type: instance.("Integer"), unchecked: 1
      )
      u = AST::TypeParam.new(name: :U, variance: :invariant, upper_bound: nil, lower_bound: nil, location: nil)
      block = Types::Block.new(
        type: Types::Function.empty(void).update(required_positionals: [param.(variable.(:U))]), required: true, self_type: variable.(:T)
      )
      type = Types::Function.empty(instance.("Array", variable.(:V))).update(required_positionals: [param.(variable.(:T))])
      method_type = MethodType.new(type_params: [t, u], type: type, block: block, location: nil)
      puts method_type.update(type: type.sub(Substitution.build([:V], [variable.(:T)])))
      puts "#{method_type.type_param_names} #{method_type.free_variables.to_a} #{method_type.free_variables(Set[:T, :W]).to_a}"

      # The type parameters are not the variables of a substitution
      subst = Substitution.build([:T, :V], [instance.("String"), bool])
      puts method_type.sub(subst)
      puts "#{method_type.sub(Substitution.build([:T], [bool])).equal?(method_type)} #{method_type == method_type.sub(subst)}"

      # `unchecked!` gives another parameter, where that of the gem changes its own
      puts "#{t.upper_bound} #{u.upper_bound.inspect} #{t.unchecked?} #{t.unchecked!(nil).unchecked?} #{u.unchecked!.unchecked?}"
      same = t.map_type { |bound| bound }
      puts "#{t == same} #{t.eql?(same)} #{t.hash == same.hash} #{t == t.unchecked!(false)} #{t == u}"
      copy = MethodType.new(type_params: [same, u], type: type, block: block, location: "elsewhere")
      puts "#{method_type == copy} #{method_type == method_type.update(block: nil)} #{method_type.update.eql?(method_type)}"

      puts AST::TypeParam.rename([t, u], new_names: [:A, :B]).map(&:to_s).inspect
      # A bound or a default type that is a type variable is replaced too, which the gem leaves as it is
      bounded = AST::TypeParam.new(
        name: :S, variance: :invariant, upper_bound: variable.(:V), lower_bound: nil, location: nil, default_type: variable.(:V)
      )
      puts MethodType.new(type_params: [bounded], type: type, block: nil, location: nil).sub(subst)
      default = AST::TypeParam.new(
        name: :W, variance: :invariant, upper_bound: nil, lower_bound: nil, location: nil, default_type: variable.(:U)
      )
      puts AST::TypeParam.rename([u, default], new_names: [:A, :B]).map(&:to_s).inspect
      # An argument that is left out is the default type of its parameter, and too few arguments are as they are
      normalized = [[bool], []].map { |args| AST::TypeParam.normalize_args([u, t], args).map(&:to_s) }
      puts "#{normalized[0]} #{normalized[1]} #{AST::TypeParam.application([t, u], []).mapping.map { |name, type| [name, type.to_s] }}"
      cyclic = AST::TypeParam.new(
        name: :T, variance: :invariant, upper_bound: nil, lower_bound: nil, location: nil, default_type: instance.("Array", variable.(:T))
      )
      puts "#{AST::TypeParam.validate([t, u]).inspect} #{AST::TypeParam.validate([cyclic]).map(&:to_s)}"

      # A type that is written as the name of a parameter is its variable
      params = [AST::TypeParam.new(name: :T, variance: :covariant, upper_bound: instance.("Array", instance.("T")), lower_bound: nil, location: nil)]
      AST::TypeParam.resolve_variables(params)
      puts "#{params.map(&:to_s)}"

      method_type = method_type.update(type: type.sub(Substitution.build([:V], [variable.(:T)])))
      puts "#{method_type.each_type.map(&:to_s)} #{method_type.update(type_params: [], block: nil)}"
      puts method_type.map_type_bound { |bound| Types::Optional.new(type: bound, location: nil) }
      puts u.to_json

      # A method type does not change after it is made
      error = begin
        method_type.type_params << u
      rescue FrozenError => e
        e.class
      end
      puts "#{method_type.frozen?} #{t.frozen?} #{error}"
    RUBY
  end

  # The members and the declarations take the keywords of the gem, and give its results
  def test_declarations
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~OUTPUT, run_port(<<~'RUBY'))
      true true false false
      true false
      true true
      () -> bool true true
      nil private true false
      true false
      ["MethodDefinition", "Include", "AttrReader", "Alias"] true true
      ["_Each[T]", "singleton(Foo)"] [] Baz true
      false true 1
      Foo true true true
      {"declaration":"module","name":"Inner","type_params":[],"members":[{"declaration":"constant","name":"X","type":{"class":"void","location":null},"location":null,"comment":null}],"self_types":[{"name":"_Each","args":[{"class":"variable","name":"T","location":null}],"location":null},{"singleton":true,"name":"Foo","location":null}],"annotations":[],"location":null,"comment":null}
      true true FrozenError
    OUTPUT
      require "json"
      require "rbs/ast/declarations"
      include RBS
      include AST

      name = ->(string) { TypeName.parse(string) }
      instance = ->(string, *args) { Types::ClassInstance.new(name: name.(string), args: args, location: nil) }
      variable = Types::Variable.new(name: :T, location: nil)
      void = Types::Bases::Void.new(location: nil)
      method_type = MethodType.new(type_params: [], type: Types::Function.empty(variable), block: nil, location: nil)
      comment = Comment.new(string: "Hello\n", location: nil)
      pure = Annotation.new(string: "pure", location: nil)

      # A member is equal to another whatever its comment, its annotations, and where it is written
      overload = Members::MethodDefinition::Overload.new(method_type: method_type, annotations: [pure])
      definition = Members::MethodDefinition.new(
        name: :foo, kind: :singleton_instance, overloads: [overload], annotations: [pure], location: nil, comment: comment,
        overloading: false, visibility: nil
      )
      puts "#{definition.instance?} #{definition.singleton?} #{definition.overloading?} #{definition.update(kind: :instance).singleton?}"
      puts "#{definition == definition.update(comment: nil, annotations: [])} #{definition == definition.update(visibility: :private)}"
      puts "#{comment == Comment.new(string: "Hello\n", location: nil)} #{pure.eql?(Annotation.new(string: "pure", location: 1))}"

      # The types of a substitution are in the method type of an overload, and one that has none gives the overload
      bool = Substitution.build([:T], [Types::Bases::Bool.new(location: nil)])
      puts "#{overload.sub(bool).method_type} #{overload.sub(bool).annotations == [pure]} #{overload.sub(Substitution.new).equal?(overload)}"

      reader = Members::AttrReader.new(name: :size, type: void, ivar_name: false, kind: :instance, annotations: [], location: nil, comment: nil)
      mixin = Members::Include.new(name: name.("Comparable"), args: [], annotations: [], location: nil, comment: nil)
      method_alias = Members::Alias.new(new_name: :bar, old_name: :foo, kind: :singleton, annotations: [], location: nil, comment: nil)
      puts "#{reader.visibility.inspect} #{reader.update(visibility: :private).visibility} #{method_alias.singleton?} #{method_alias.instance?}"
      puts "#{Members::Public.new(location: nil) == Members::Public.new(location: 1)} #{Members::Public.new(location: nil) == Members::Private.new(location: nil)}"

      # A declaration gives its members, its declarations, and its mixins, also without a block
      constant = Declarations::Constant.new(name: name.("X"), type: void, location: nil, comment: nil, annotations: nil)
      inner = Declarations::Module.new(
        name: name.("Inner"), type_params: [], members: [constant], annotations: [], location: nil, comment: nil,
        self_types: [
          Declarations::Module::Self.new(name: name.("_Each"), args: [variable], location: nil),
          Declarations::Module::SingletonSelf.new(name: name.("Foo"), location: nil)
        ]
      )
      klass = Declarations::Class.new(
        name: name.("Foo"), type_params: [], super_class: Declarations::Class::Super.new(name: name.("Bar"), args: [], location: nil),
        members: [definition, inner, mixin, reader, method_alias], annotations: [pure], location: nil, comment: comment
      )
      puts "#{klass.each_member.map { |member| member.class.name.split("::").last }} #{klass.each_decl.to_a == [inner]} #{klass.each_mixin.to_a == [mixin]}"
      puts "#{inner.self_types.map(&:to_s)} #{constant.annotations} #{klass.update(name: name.("Baz")).name} #{klass == klass.update(comment: nil)}"
      puts "#{klass == klass.update(members: [definition])} #{klass.hash == klass.update(location: 1).hash} #{{ klass => 1 }[klass.update(annotations: [])]}"

      # `new` of an alias takes the old name as it is written where it is not given
      class_alias = Declarations::ClassAlias.new(new_name: name.("A"), old_name: name.("Foo"), location: nil, comment: nil)
      puts "#{class_alias.unresolved_old_name} #{class_alias.is_a?(Declarations::AliasDecl)} #{class_alias.is_a?(Declarations::Base)} #{definition.is_a?(Members::Base)}"
      puts JSON.generate(inner)

      # A declaration does not change after it is made
      error = begin
        klass.members << constant
      rescue FrozenError => e
        e.class
      end
      puts "#{klass.frozen?} #{klass.members.frozen?} #{error}"
    RUBY
  end

  def test_writer
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      # resolve-type-names: false

      use Foo::Bar as B, Baz::*

      # Hello
      #
      #   world
      %a(a}b)
      class Foo[T] < Bar[T]
        # Hello
        #
        #   world
        private def self?.`a b`: %a(a}b) () -> T
                               | %a(a}b) () -> T
                               | ...

        module Inner : _Each[T]
          X: void

          public
        end

        include Comparable[T]

        attr_reader self.size(): void
      end

      X: void
      [] nil false true true
      "   x\n     y\n\nz\n" "" foo? <=> `1`
    OUTPUT
      require "stringio"
      require "rbs/writer"
      include RBS
      include RBS::AST

      name = ->(string) { TypeName.parse(string) }
      variable = Types::Variable.new(name: :T, location: nil)
      void = Types::Bases::Void.new(location: nil)
      method_type = MethodType.new(type_params: [], type: Types::Function.empty(variable), block: nil, location: nil)
      comment = Comment.new(string: "Hello\n\n  world\n", location: nil)
      annotation = Annotation.new(string: "a}b", location: nil)

      overload = Members::MethodDefinition::Overload.new(method_type: method_type, annotations: [annotation])
      definition = Members::MethodDefinition.new(
        name: :"a b", kind: :singleton_instance, overloads: [overload, overload], annotations: [], location: nil,
        comment: comment, overloading: true, visibility: :private
      )
      reader = Members::AttrReader.new(
        name: :size, type: void, ivar_name: false, kind: :singleton, annotations: [], location: nil, comment: nil
      )
      mixin = Members::Include.new(name: name.("Comparable"), args: [variable], annotations: [], location: nil, comment: nil)
      constant = Declarations::Constant.new(name: name.("X"), type: void, location: nil, comment: nil, annotations: nil)
      inner = Declarations::Module.new(
        name: name.("Inner"), type_params: [], members: [constant, Members::Public.new(location: nil)], annotations: [],
        location: nil, comment: nil, self_types: [Declarations::Module::Self.new(name: name.("_Each"), args: [variable], location: nil)]
      )
      klass = Declarations::Class.new(
        name: name.("Foo"), type_params: [TypeParam.new(name: :T, variance: :invariant, upper_bound: nil, lower_bound: nil, default_type: nil, location: nil)],
        super_class: Declarations::Class::Super.new(name: name.("Bar"), args: [variable], location: nil),
        members: [definition, inner, mixin, reader], annotations: [annotation], location: nil, comment: comment
      )
      use = Directives::Use.new(
        clauses: [
          Directives::Use::SingleClause.new(type_name: name.("Foo::Bar"), new_name: :B, location: nil),
          Directives::Use::WildcardClause.new(namespace: Namespace.parse("Baz::"), location: nil)
        ],
        location: nil
      )

      # The lines of a file go to the output as they are written, and the indentation is what it was after them
      out = StringIO.new
      writer = Writer.new(out: out)
      contents = [Directives::ResolveTypeNames.new(value: false, location: nil), use, klass, constant]
      writer.write(contents)
      print out.string
      puts "#{writer.indentation} #{writer.take.inspect} #{contents.frozen?} #{writer.out.equal?(out)} #{writer.preserve!.preserve?}"

      # A line is written after the indentations, and an empty line without them
      out = StringIO.new
      writer = Writer.new(out: out)
      writer.indent(3) do
        writer.puts("x")
        writer.indent { writer.puts("y") }
        writer.puts
      end
      writer.puts("z")
      puts "#{out.string.inspect} #{writer.prefix.inspect} #{writer.method_name(:foo?)} #{writer.method_name(:<=>)} #{writer.method_name(:"1")}"
    RUBY
  end

  def test_rewriter
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      # Top
      class Foo
        # new
        #
        # line
        def foo: () -> void

        def bar: () -> void
      end
      "01YX56789"
      "01ABX56789"
      RuntimeError: Overlapping rewrites: a.rbs:2:2...2:7 and a.rbs:2:2...3:2
      RangeError: 5...2 out of range
      RuntimeError: Rewriter only supports toplevel buffers
    OUTPUT
      require "rbs"

      source = "class Foo\n  # old\n  def foo: () -> void\n\n  # gone\r\n  def bar: () -> void\nend\n"
      buffer = RBS::Buffer.new(name: "a.rbs", content: source)
      _, _, decls = RBS::Parser.parse_signature(buffer)
      foo, bar = decls[0].members

      # The rewrites are written in the order of their places, whatever the order of the calls
      rewriter = RBS::Rewriter.new(buffer)
      rewriter.delete_comment(bar.comment).replace_comment(foo.comment, content: "new\n\nline")
      rewriter.add_comment(foo.location, decls[0].location, content: "Top")
      puts rewriter.string

      # An insertion where a range starts is before the range, and the one that is added first is the first
      digits = RBS::Buffer.new(name: "digits", content: "0123456789")
      at = ->(from, to) { RBS::Location.new(digits, from, to) }
      p RBS::Rewriter.new(digits).rewrite(at.(2, 5), "X").rewrite(at.(2, 2), "Y").string
      p RBS::Rewriter.new(digits).rewrite(at.(2, 5), "X").rewrite(at.(2, 2), "A").rewrite(at.(2, 2), "B").string

      [
        -> { rewriter.rewrite(RBS::Location.new(buffer, 12, 20), "x") },
        -> { RBS::Rewriter.new(digits).rewrite(at.(5, 2), "x") },
        -> { RBS::Rewriter.new(buffer.sub_buffer(lines: [0...9])) }
      ].each do |call|
        call.()
      rescue => error
        puts "#{error.class}: #{error.message}"
      end
    RUBY
  end

  # The generator of lockfiles takes the config and the definition of Bundler of the gem, and writes its lockfile
  def test_collection
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      json 0 stdlib
      web 2.0 local
      uri 0 stdlib
      pathname 0 stdlib
      orm 3.0 local
      logger 0 stdlib
      monitor 0 stdlib
      nosuch 0 stdlib
      `json` as a stdlib in rbs-gem is deprecated. Delete `json` from the RBS dependencies in your rbs_collection.yaml.
      `logger` as a stdlib in rbs-gem is deprecated. Delete `logger` from the RBS dependencies in your rbs_collection.yaml.
      Cannot find `orm-3.0` gem. Using incorrect Bundler context? (DIR/Gemfile.lock)
      38
      2.0
      2.5
    OUTPUT
      require "rbs"
      require "bundler"
      require "tmpdir"
      require "stringio"

      Dependency = Struct.new(:name, :autorequire, :source)
      Spec = Struct.new(:name, :version, :dependencies)
      Definition = Struct.new(:lockfile, :specs, :dependencies) { def locked_gems = self }
      needs = ->(*names) { names.map { |name| Dependency.new(name) } }

      Dir.mktmpdir do |dir|
        dir = Pathname(dir)
        # A local source with the RBS of `web` 1.0 and 2.0 and of `orm` 3.0, whose manifests name standard libraries
        { "web/1.0" => %w[uri], "web/2.0" => %w[uri set pathname], "orm/3.0" => %w[logger nosuch date] }.each do |path, libraries|
          (dir + "source" + path).mkpath
          (dir + "source" + path + "manifest.yaml").write(YAML.dump("dependencies" => libraries.map { |name| { "name" => name } }))
        end
        (dir + "rbs_collection.yaml").write(YAML.dump(
          "sources" => [{ "type" => "local", "path" => "source" }],
          "path" => "out",
          "gems" => [{ "name" => "json", "source" => { "type" => "stdlib" } }, { "name" => "cache", "ignore" => true }]
        ))
        (dir + "Gemfile.lock").write("")
        definition = Definition.new(
          dir + "Gemfile.lock",
          [
            Spec.new("app", Gem::Version.new("0.1"), needs.("web", "orm")),
            Spec.new("web", Gem::Version.new("2.5"), needs.("rack", "cache")),
            Spec.new("orm", Gem::Version.new("1.0"), needs.("web")),
            Spec.new("rack", Gem::Version.new("3.0"), needs.("app")),
            Spec.new("cache", Gem::Version.new("1.0"), [])
          ],
          [Dependency.new("app", nil, Bundler::Source::Gemspec.allocate), Dependency.new("ghost"), Dependency.new("cache", [])]
        )

        log = StringIO.new
        RBS.logger_output = log
        _, lockfile = RBS::Collection::Config.generate_lockfile(config_path: dir + "rbs_collection.yaml", definition: definition)
        lockfile.gems.each_value { |library| puts "#{library[:name]} #{library[:version]} #{library[:source].to_lockfile["type"]}" }
        puts log.string.lines.map { |line| line.sub(/\A.*? -- rbs: /, "").gsub(dir.to_s, "DIR") }
        puts (dir + "rbs_collection.lock.yaml").read.lines.size

        # The lockfile is read again: `web` stays at the version that it has
        (dir + "source/web/2.5").mkpath
        _, again = RBS::Collection::Config.generate_lockfile(config_path: dir + "rbs_collection.yaml", definition: definition)
        puts again.gems.fetch("web")[:version]
        _, fresh = RBS::Collection::Config.generate_lockfile(config_path: dir + "rbs_collection.yaml", definition: definition, with_lockfile: false)
        puts fresh.gems.fetch("web")[:version]
      end
    RUBY
  end

  # The installer and the cleaner of the gem have the port install the RBS of the libraries of a lockfile and clean
  # the directory of its collection, and the lockfile asks it whether the collection is available
  def test_collection_installation
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      not available
      Installing web:2.0 (DIR/source/web/2.0)
      Installing orm:3.0 (orm@REVISION)
      Using uri:0 (STDLIB/uri/0)
      It's done! 3 gems' RBSs now installed.
      not available
      orm/3.0, web/2.0 (link)
      available
      Using web:2.0 (DIR/source/web/2.0)
      Using orm:3.0 (orm@REVISION)
      Using uri:0 (STDLIB/uri/0)
      It's done! 3 gems' RBSs now installed.
      old/0.1, orm/2.0, orm/3.0, web/1.0 (link), web/2.0 (link)
      orm/3.0, web/2.0 (link)
      available
      not available
      Using web:2.0 (DIR/source/web/2.0)
      Updating orm:3.0 from git source
      It's done! 2 gems' RBSs now installed.
      available
      orm/3.0 (link), web/2.0 (link)
      RuntimeError

    OUTPUT
      require "rbs"
      require "tmpdir"
      require "stringio"

      Dir.mktmpdir do |dir|
        dir = Pathname(dir).realpath
        ENV["XDG_CACHE_HOME"] = (dir + "cache").to_s
        # A local source with the RBS of `web` 1.0 and 2.0, and a repository of git with that of `orm` 3.0
        %w[web/1.0 web/2.0].each do |path|
          (dir + "source" + path).mkpath
          (dir + "source" + path + "web.rbs").write("class Web\nend\n")
        end
        (dir + "remote/gems/orm/3.0").mkpath
        (dir + "remote/gems/orm/3.0/orm.rbs").write("class ORM\nend\n")
        git = ["git", "-C", (dir + "remote").to_s, "-c", "user.name=port", "-c", "user.email=port@example.com", "-c", "commit.gpgsign=false", "-c", "init.defaultBranch=main"]
        system(*git, "init", "-q") && system(*git, "add", ".") && system(*git, "commit", "-q", "-m", "RBS") or abort "git fails"
        revision = IO.popen([*git, "rev-parse", "HEAD"], &:read).chomp

        local = -> { { "type" => "local", "path" => "source" } }
        libraries = [
          { "name" => "web", "version" => "2.0", "source" => local.() },
          { "name" => "orm", "version" => "3.0", "source" => { "type" => "git", "name" => "remote", "revision" => revision, "remote" => (dir + "remote").to_s, "repo_dir" => "gems" } },
          { "name" => "uri", "version" => "0", "source" => { "type" => "stdlib" } },
          { "name" => "ghost", "version" => "1.0", "source" => local.() }
        ]
        lockfile_path = dir + "rbs_collection.lock.yaml"
        write = ->(gems) { lockfile_path.write(YAML.dump("path" => "out", "gems" => gems)) }
        available = -> do
          RBS::Collection::Config::Lockfile.from_lockfile(lockfile_path: lockfile_path, data: YAML.load_file(lockfile_path)).check_rbs_availability!
          "available"
        rescue RBS::Collection::Config::CollectionNotAvailable
          "not available"
        end
        install = -> do
          stdout = StringIO.new
          RBS::Collection::Installer.new(lockfile_path: lockfile_path, stdout: stdout).install_from_lockfile
          puts stdout.string.lines.map { |line| line.gsub(dir.to_s, "DIR").gsub(revision[0..10], "REVISION").sub(%r{\(\S*/stdlib/}, "(STDLIB/") }
        end
        files = -> { puts (dir + "out").glob("*/*").map { |path| "#{path.relative_path_from(dir + "out")}#{" (link)" if path.symlink?}" }.sort.join(", ") }

        # No source has `ghost`, so the collection is not available after the others are installed
        write.(libraries)
        puts available.()
        install.()
        puts available.()
        files.()

        # Without it, the collection is available, and what is installed is used
        write.(libraries.first(3))
        puts available.()
        install.()

        # What is not of the lockfile is removed, and the collection is still available
        (dir + "out/old/0.1").mkpath
        File.symlink((dir + "source/web/1.0").to_s, (dir + "out/web/1.0").to_s)
        (dir + "out/orm/2.0").mkpath
        files.()
        RBS::Collection::Cleaner.new(lockfile_path: lockfile_path).clean
        files.()
        puts available.()

        # `orm` from the local source: the copy is not what the lockfile says, until it is installed again
        write.([libraries[0], { "name" => "orm", "version" => "3.0", "source" => local.() }])
        (dir + "source/orm/3.0").mkpath
        puts available.()
        install.()
        puts available.()
        files.()

        # A file that is not a directory or a link stops the cleaner
        (dir + "out/web/notes").write("")
        begin
          RBS::Collection::Cleaner.new(lockfile_path: lockfile_path).clean
        rescue RuntimeError => error
          puts error.class, error.message
        end
      end
    RUBY
  end

  # The repository of the gem finds the RBS of a library by the port, of the versions that its directories have
  def test_repository
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      nil -> second/web/2.0
      0.1 -> first/web/1.0
      1.5 -> second/web/1.2
      1.10 -> second/web/1.2
      1.0.0 -> first/web/1.0
      2.0.pre1 -> second/web/2.0
      1.0, 1.2, 2.0
      nil
      nil
      Overwriting gem RBS in repository: gem=web, prev_path=DIR/first/web/2.0, new_path=DIR/second/web/2.0
      third/web/3.0
    OUTPUT
      require "rbs"
      require "tmpdir"
      require "stringio"

      Dir.mktmpdir do |dir|
        dir = Pathname(dir)
        %w[first/web/1.0 first/web/2.0 first/web/3.0.pre1 first/none/_test second/web/1.2 second/web/2.0 third/web/3.0].each { |path| (dir + path).mkpath }
        log = StringIO.new
        RBS.logger_output = log
        RBS.logger_level = :info
        repository = RBS::Repository.new(no_stdlib: true)
        repository.add(dir + "first")
        repository.add(dir + "second")
        [nil, "0.1", "1.5", "1.10", "1.0.0", "2.0.pre1"].each do |version|
          puts "#{version || "nil"} -> #{repository.lookup("web", version).relative_path_from(dir)}"
        end
        puts repository.gems.fetch("web").version_names.join(", ")
        p repository.lookup("none", nil), repository.lookup("other", nil)
        puts log.string.lines.map { |line| line.sub(/\A.*? -- rbs: /, "").gsub(dir.to_s, "DIR") }

        # A directory that is added after the library is looked up is read too
        repository.add(dir + "third")
        puts repository.lookup("web", nil).relative_path_from(dir)
      end
    RUBY
  end

  # The loader of the gem asks the port which libraries it loads, with those that they need, and where each of them is
  def test_environment_loader
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      web nil, orm nil, log nil
      web nil, orm nil, log nil, log 9.0
      web nil, orm nil, log nil, log 9.0, lib 1.0, orm 1.5, none 1.0
      Loading type definition from gem `orm-1.5` because locked version `7.0` is unavailable. Try `rbs collection update` to fix the (potential) issue.
      web nil: gems/web-2.0/sig
      orm nil: gems/orm-1.5/sig
      log nil: repository/log/1.0
      log 9.0: repository/log/1.0
      lib 1.0: repository/lib/1.0
      orm 1.5: gems/orm-1.5/sig
      Cannot find type definitions for library: none (1.0)
      true, false
    OUTPUT
      require "rbs"
      require "tmpdir"
      require "stringio"

      Dir.mktmpdir do |dir|
        dir = Pathname(dir)
        # Two gems that need each other, and one of them a library that only the repository has, whose manifest is not
        # read
        gems = { "web" => ["2.0", %w[orm]], "orm" => ["1.5", %w[web log]] }
        gems.each do |name, (version, needs)|
          (dir + "gems/#{name}-#{version}/sig").mkpath
          (dir + "gems/#{name}-#{version}/sig/manifest.yaml").write("dependencies: [#{needs.map { |need| "{ name: #{need} }" }.join(", ")}]")
        end
        RBS::EnvironmentLoader.define_singleton_method(:gem_sig_path) do |name, version|
          installed, = gems[name]
          [Gem::Specification.new(name, installed), dir + "gems/#{name}-#{installed}/sig"] if installed && (version || installed) == installed
        end
        %w[log/1.0 lib/1.0 web/3.0].each { |path| (dir + "repository" + path).mkpath }
        (dir + "repository/log/1.0/manifest.yaml").write("dependencies: [{ name: lib }]")

        log = StringIO.new
        RBS.logger_output = log
        repository = RBS::Repository.new
        repository.add(dir + "repository")
        loader = RBS::EnvironmentLoader.new(core_root: nil, repository: repository)
        show = -> { puts loader.libs.map { |lib| "#{lib.name} #{lib.version || "nil"}" }.join(", ") }
        loader.add(library: "web")
        show.()
        loader.add(library: "log", version: "9.0", resolve_dependencies: false)
        show.()

        # The libraries of a lockfile are added alone, and a gem of the version that is installed
        (dir + "collection").mkpath
        rubygems = RBS::Collection::Sources::Rubygems.instance
        local = RBS::Collection::Sources::Local.new(path: dir + "repository", base_directory: dir)
        locked = { "lib" => ["1.0", local], "orm" => ["7.0", rubygems], "none" => ["1.0", rubygems] }
        lockfile = Struct.new(:gems, :fullpath) { def check_rbs_availability! = nil }
        loader.add_collection(lockfile.new(locked.to_h { |name, (version, source)| [name, { name: name, version: version, source: source }] }, dir + "collection"))
        show.()
        puts log.string.lines.map { |line| line.sub(/\A.*? -- rbs: /, "") }

        begin
          loader.each_dir { |lib, path| puts "#{lib.name} #{lib.version || "nil"}: #{path.relative_path_from(dir)}" }
        rescue RBS::EnvironmentLoader::UnknownLibraryError => error
          puts error.message
        end
        puts [loader.has_library?(library: "web", version: "3.0"), loader.has_library?(library: "none", version: nil)].join(", ")
      end
    RUBY
  end

  # The calculator of the gem finds how the type variables occur by the port, in the blocks of proc types too
  def test_variance_calculator
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      ::a: A covariant, B contravariant
      ::b: A invariant
      ::c: A covariant, B contravariant, not allowed: A, B
      ::d: A contravariant, B covariant, not allowed: A, B
      { a: 1, ?"b" => T } == { ?"b" => T, a: 1 }
      { a: 1, ?"b" => bool }
      { a: [1, true], "b" => [T, false] }
      a, b
      Could not find ::None
    OUTPUT
      require "rbs"

      signature = <<~RBS
        class Box[out X, in Y, Z]
        end
        type a[out A, in B] = Box[A, B, 1] | { ?"k" => ^(^(A) -> void) -> void }
        type b[A] = Box[untyped, A, bool] & ^(A) -> [A]
        type c[in A, out B] = ^() { (A) -> B } -> void
        type d[out A, in B] = ^() [self: A] { () [self: B] -> void } -> void
      RBS
      buffer = RBS::Buffer.new(name: "a.rbs", content: signature)
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env = RBS::Environment.new
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      env = env.resolve_type_names
      calculator = RBS::VarianceCalculator.new(builder: RBS::DefinitionBuilder.new(env: env))
      env.type_alias_decls.each do |name, entry|
        result = calculator.in_type_alias(name: name)
        wrong = result.incompatible?(entry.decl.type_params)
        puts "#{name}: #{result.each.map { |x, variance| "#{x} #{variance}" }.join(", ")}#{", not allowed: #{wrong.join(", ")}" if wrong}"
      end

      # The fields of a record are compared by their keys, and not by their order
      record = RBS::Parser.parse_type('{ a: 1, ?"b" => T }', variables: [:T])
      other = RBS::Parser.parse_type('{ ?"b" => T, a: 1 }', variables: [:T])
      puts "#{record} #{record == other && record.hash == other.hash ? "==" : "!="} #{other}"
      puts record.sub(RBS::Substitution.build([:T], [RBS::Types::Bases::Bool.new(location: nil)]))
      puts "{ #{record.all_fields.map { |key, (type, required)| "#{key.is_a?(Symbol) ? "#{key}:" : "#{key.inspect} =>"} [#{type}, #{required}]" }.join(", ")} }"
      puts [*record.fields.keys, *record.optional_fields.keys].join(", ")

      begin
        type = RBS::Parser.parse_type("::None")
        calculator.in_type(type, variables: [])
      rescue RBS::NoTypeFoundError => error
        puts error.message[/Could not find .*/]
      end
    RUBY
  end

  # The dependencies of the gem find the type aliases that are defined by themselves by the port, with the path
  def test_type_alias_dependency
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      ::a: circular, ::a ::b ::M::c ::a, of ::M::c ::a ::b ::d
      ::b: circular, ::b ::M::c ::a ::b, of ::M::c ::a ::b ::d
      ::M::c: circular, ::M::c ::a ::b ::M::c, of ::M::c ::a ::b ::d
      ::d: of nothing
      ::tree: of ::d
      ::e: of ::M::c ::a ::b ::d
      true
      no circular alias of 5000
    OUTPUT
      require "rbs"

      signature = <<~RBS
        module M
          type c = [b] | a?
        end
        module L = M
        type a = b | nil
        type b = d | (L::c & Integer)
        type d = Integer
        type tree = [tree, { left: tree }] | d
        type e = L::c
      RBS
      buffer = RBS::Buffer.new(name: "a.rbs", content: signature)
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env = RBS::Environment.new
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      env = env.resolve_type_names
      dependency = RBS::TypeAliasDependency.new(env: env)
      %w[::a ::b ::M::c ::d ::tree ::e].each do |string|
        name = RBS::TypeName.parse(string)
        cycle = dependency.cycle(name)
        names = dependency.dependencies_of(name).map(&:to_s).sort
        puts "#{name}: #{"circular, #{cycle.join(" ")}, " if cycle}of #{names.empty? ? "nothing" : names.join(" ")}"
      end
      puts dependency.circular_definition?(RBS::TypeName.parse("::L::c"))

      # Aliases that are deeper than the stack of Ruby
      signature = (1..5000).map { |i| "type t#{i} = t#{i + 1} | nil\n" }.join + "type t5001 = Integer\n"
      buffer = RBS::Buffer.new(name: "b.rbs", content: signature)
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env = RBS::Environment.new
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      dependency = RBS::TypeAliasDependency.new(env: env.resolve_type_names)
      circular = (1..5000).count { |i| dependency.circular_definition?(RBS::TypeName.parse("::t#{i}")) }
      puts "#{circular == 0 ? "no" : circular} circular alias of 5000"
    RUBY
  end

  # A union can have more types than Ruby has places on its stack
  def test_wide_union
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal("{T: :covariant}\nfalse\n", run_port(<<~'RUBY'))
      require "rbs"

      signature = "type a[T] = #{(1..20000).map { |i| ":s#{i}" }.join(" | ")} | T\n"
      buffer = RBS::Buffer.new(name: "a.rbs", content: signature)
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env = RBS::Environment.new
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      env = env.resolve_type_names
      name = RBS::TypeName.parse("::a")
      calculator = RBS::VarianceCalculator.new(builder: RBS::DefinitionBuilder.new(env: env))
      puts calculator.in_type_alias(name: name).result.inspect
      puts RBS::TypeAliasDependency.new(env: env).circular_definition?(name)
    RUBY
  end

  # `x` and `y` of the two groups are the same but for the order, and only the second is reported, as by the gem
  def test_type_alias_regularity
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      ::nested: ::nested[::Array[T]] at 3:21...3:37
      ::through: ::through[::Integer] at 6:29...6:45
      ::proc: ::proc[T?] at 8:17...8:25
      ::y2: ::y2[S, ::Integer] at 12:13...12:27
      ::N::a: ::N::a[::N::Integer?] at 18:18...18:34
      regular nil, M::a ::N::a[::N::Integer?]
      Type name `::unknown` cannot be normalized because of unknown type name in the path
      cycle of 2000: 0, 1
    OUTPUT
      require "rbs"

      def regularity(signature)
        buffer = RBS::Buffer.new(name: "a.rbs", content: signature)
        _, directives, declarations = RBS::Parser.parse_signature(buffer)
        env = RBS::Environment.new
        env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
        RBS::TypeAliasRegularity.validate(env: env.resolve_type_names)
      end

      result = regularity(<<~RBS)
        class Array[T] end
        type regular[T] = { value: T, next: regular[T]? } | regular[untyped]
        type nested[T] = [T, nested[Array[T]]]
        class Integer end
        type plain = [plain, through[plain]]
        type through[T] = [other[T], through[Integer]]
        type other[T] = through[T] | nested[T]
        type proc[T] = ^(proc[T?]) -> void
        type x1[T] = y1[T, Integer]
        type y1[S, U] = x1[S] | U
        type y2[S, U] = x2[S] | U
        type x2[T] = y2[T, Integer]
        module N
          class Integer
          end
          type leaves[T] = nested[leaf[T]]
          type leaf[T] = Array[T]
          type a[T] = T | ::M::a[Integer?]
        end
        module M = N
      RBS
      result.diagnostics.each do |name, diagnostic|
        location = diagnostic.nonregular_type.location
        puts "#{name}: #{diagnostic.nonregular_type} at #{location.to_s.delete_prefix("a.rbs:")}"
      end
      regular = result.nonregular?(RBS::TypeName.parse("::regular"))
      puts "regular #{regular.inspect}, M::a #{result.nonregular?(RBS::TypeName.parse("::M::a")).nonregular_type}"
      begin
        result.nonregular?(RBS::TypeName.parse("::unknown"))
      rescue => e
        puts e.message
      end

      # A cycle that is deeper than the stack of the search of the gem
      cycle = ->(last) { (1..2000).map { |i| "type c#{i}[T] = [c#{i % 2000 + 1}[#{i == 2000 ? last : "T"}]]" }.join("\n") }
      puts "cycle of 2000: #{regularity(cycle["T"]).diagnostics.size}, #{regularity(cycle["Integer"]).diagnostics.size}"
    RUBY
  end

  # The graph of the gem gives the ancestors and the descendants by the port, in the order of the gem
  def test_environment_entries
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      ::A: 1:0-2:3, [out T < ::String], aligned nil {S: "T"} nil
      ::A: 3:0-4:3, [out S < ::String], aligned {T: "S"} nil {T: "S"}
      ::A: 3:0-4:3, [out S < ::String], aligned {T: "S"} nil {T: "S"}
      ::M: [T, U], ::_E[T] at 7:17-7:24, ::_E[U] at 9:26-9:33, ::Kernel at 9:35-9:43
      ::Ruby: 1:0-2:3, []
      a.rbs:14:0...15:3: Generic parameters mismatch: ::Wrong
      a.rbs:14:0...15:3: Generic parameters mismatch: ::Wrong
      Cannot find primary declaration for ::Empty
      true, 2 declarations, true
    OUTPUT
      require "rbs"

      buffer = RBS::Buffer.new(name: "a.rbs", content: <<~RBS)
        class A[out T < ::String]
        end
        class A[out S < ::String] < ::Object
        end
        class A[out T < ::String] < ::Array[T]
        end
        module M[T, U] : ::_E[T]
        end
        module M[U, T] : ::_E[U], ::_E[T], ::Kernel
        end
        class Wrong[T]
        end
        # The bound is another one
        class Wrong[S < ::Integer]
        end
      RBS
      _, _, decls = RBS::Parser.parse_signature(buffer)
      range = ->(x) { "#{x.location.start_line}:#{x.location.start_column}-#{x.location.end_line}:#{x.location.end_column}" }
      entry = ->(kind, name) { kind.new(RBS::TypeName.parse(name)) }
      mapping = ->(subst) { subst ? "{#{subst.mapping.map { |name, type| "#{name}: #{type.to_s.inspect}" }.join(", ")}}" : "nil" }

      a = entry[RBS::Environment::ClassEntry, "::A"]
      decls[0, 3].each do |decl|
        a << [nil, decl]
        params = a.type_params.join(", ")
        puts "#{a.name}: #{range[a.primary_decl]}, [#{params}], aligned #{decls[0, 3].map { |x| mapping[a.align_params(x)] }.join(" ")}"
      end

      m = entry[RBS::Environment::ModuleEntry, "::M"]
      m << [nil, decls[3]] << [[nil, RBS::TypeName.parse("::N")], decls[4]]
      puts "#{m.name}: [#{m.type_params.join(", ")}], #{m.self_types.map { |x| "#{x} at #{range[x]}" }.join(", ")}"

      ruby = RBS::Buffer.new(name: "a.rb", content: "class Ruby < Object\nend\n")
      parsed = RBS::InlineParser.parse(ruby, Prism.parse(ruby.content))
      r = entry[RBS::Environment::ClassEntry, "::Ruby"]
      r << [nil, parsed.declarations[0]]
      puts "#{r.name}: #{range[r.primary_decl]}, #{r.type_params}"

      wrong = entry[RBS::Environment::ClassEntry, "::Wrong"]
      wrong << [nil, decls[5]] << [nil, decls[6]]
      2.times do
        wrong.type_params
      rescue RBS::GenericParameterMismatchError => e
        puts e.message
      end

      empty = entry[RBS::Environment::ClassEntry, "::Empty"]
      begin
        empty.primary_decl
      rescue => e
        puts e.message
      end
      puts "#{empty.empty?}, #{m.each_decl.to_a.size} declarations, #{m.context_decls[1] == [[nil, RBS::TypeName.parse("::N")], decls[4]]}"
    RUBY
  end

  def test_environment_names
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      ::A: ClassEntry, normalized ::A ClassEntry
      B: nothing, normalized ::A ClassEntry
      ::B: ClassAliasEntry, normalized ::A ClassEntry
      ::B::M: nothing, normalized nil nothing
      ::B::VERSION: nothing, normalized nil ConstantEntry
      ::B::t: normalized ::A::t
      ::B::_I: normalized ::A::_I
      ::B::u: normalized nil
      ::Lost: ClassAliasEntry, normalized nil nothing
      ::Loop: ModuleAliasEntry, normalized false nothing
      Type name `::Loop::t` cannot be normalized because it's a cyclic definition
      Class/module name is expected: ::A::t
      a.rbs:11:0...11:11: Duplicated declaration: ::B
      a.rbs:1:0...10:3: Duplicated declaration: ::A
      a.rbs:1:0...10:3: Duplicated declaration: ::A
      a.rbs:9:2...9:19: Duplicated declaration: ::A::VERSION
      a.rbs:14:0...14:13: Duplicated declaration: $g
      a.rbs:1:0...10:3: Duplicated declaration: ::A
      ::C is declared: false, in the copy: true
      declarations of ::A: 1, in the copy: 2
      ::A::M::N: [[nil, ::A], ::A::M]
      ::A::VERSION: [nil, ::A]
    OUTPUT
      require "rbs"

      def source(name, content)
        buffer = RBS::Buffer.new(name: name, content: content)
        return RBS::Source::RBS.new(*RBS::Parser.parse_signature(buffer)) if name.end_with?(".rbs")

        parsed = RBS::InlineParser.parse(buffer, Prism.parse(content))
        RBS::Source::Ruby.new(buffer, parsed.prism_result, parsed.declarations, parsed.diagnostics)
      end

      raw = RBS::Environment.new
      raw.add_source(source("a.rbs", <<~RBS))
        class A
          module M
            class N
            end
          end
          interface _I
          end
          type t = ::Integer
          VERSION: ::String
        end
        class B = A
        class Lost = Nothing
        module Loop = Loop
        $g: ::Integer
      RBS
      env = raw.resolve_type_names
      kind = ->(entry) { entry ? entry.class.name.split("::").last : "nothing" }
      shown = ->(name) { name ? name.to_s : name.inspect }
      %w[::A B ::B ::B::M ::B::VERSION ::B::t ::B::_I ::B::u ::Lost ::Loop].each do |text|
        name = RBS::TypeName.parse(text)
        if name.class?
          puts "#{text}: #{kind[env.constant_entry(name)]}, normalized #{shown[env.normalize_type_name?(name)]} #{kind[env.constant_entry(name, normalized: true)]}"
        else
          puts "#{text}: normalized #{shown[env.normalize_type_name?(name)]}"
        end
      end

      attempt = ->(&block) do
        block.call
        puts "no error"
      rescue => e
        puts e.message
      end
      attempt.() { env.normalize_type_name!(RBS::TypeName.parse("::Loop::t")) }
      attempt.() { env.normalize_module_name?(RBS::TypeName.parse("::A::t")) }
      ["class B\nend", "module A\nend", "class A = B", "A::VERSION: Integer", "$g: String"].each { |text| attempt.() { env.dup.add_source(source("b.rbs", text)) } }
      attempt.() { env.dup.add_source(source("b.rb", "module A\nend")) }

      copy = env.dup
      copy.add_source(source("c.rbs", "class C\nend\nclass A\nend"))
      a = RBS::TypeName.parse("::A")
      c = RBS::TypeName.parse("::C")
      puts "#{c} is declared: #{env.class_decl?(c)}, in the copy: #{copy.class_decl?(c)}"
      puts "declarations of #{a}: #{env.class_decls[a].each_decl.count}, in the copy: #{copy.class_decls[a].each_decl.count}"

      written = ->(context) { context ? "[#{written[context[0]]}, #{context[1]}]" : "nil" }
      inner = RBS::TypeName.parse("::A::M::N")
      puts "#{inner}: #{written[env.class_decls[inner].context_decls[0][0]]}"
      version = RBS::TypeName.parse("::A::VERSION")
      puts "#{version}: #{written[env.constant_decls[version].context]}"
    RUBY
  end

  def test_resolve_type_names
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      # The class
      class ::A[T < ::A::B] < ::Base[::B]
        class ::A::B
        end
        include ::A::_Each[::A::B]
        attr_reader b: ::A::B
        def b: [S] (?::A::B, k: ::A::B) { (::Other::X) [self: ::A::B] -> T } -> Missing
        interface ::A::_Each[S]
          def each: () -> ::A::B
        end
        module ::A::M : singleton(::A::B)
          ::A::M::X: [ ::A::t, { b: ::A::B } ]
        end
        type ::A::t = ^(::A::B) -> singleton(::Other::X)
      end
      class ::C = ::A
      $b: ::B
      locations and comments are kept: true
      only ::A: ::A, C
      names of a.rbs: ::A ::A::B
    OUTPUT
      require "rbs"

      def source(name, text)
        buffer, directives, declarations = RBS::Parser.parse_signature(RBS::Buffer.new(name: name, content: text))
        RBS::Source::RBS.new(buffer, directives, declarations)
      end

      env = RBS::Environment.new
      env.add_source(source("a.rbs", <<~RBS))
        use Other::X as Y

        # The class
        class A[T < B] < Base[B]
          class B
          end
          include _Each[B]
          attr_reader b: B
          def b: [S] (?B, k: A::B) { (Y) [self: B] -> T } -> Missing
          interface _Each[S]
            def each: () -> B
          end
          module M : singleton(B)
            X: [t, { b: B }]
          end
          type t = ^(C::B) -> singleton(Y)
        end
        class C = A
        $b: B
      RBS
      env.add_source(source("b.rbs", "class B\nend\nclass Base[T]\nend\nmodule Other\nclass X\nend\nend"))

      resolved = env.resolve_type_names
      declarations = resolved.each_rbs_source.first.declarations
      RBS::Writer.new(out: $stdout).write(declarations)

      written = env.each_rbs_source.first.declarations
      kept = written.zip(declarations).all? { |a, b| a.location.equal?(b.location) && a.comment.equal?(b.comment) }
      puts "locations and comments are kept: #{kept}"

      some = env.resolve_type_names(only: Set[written[0]]).each_rbs_source.first.declarations
      puts "only ::A: #{some[0].name}, #{some[1].new_name}"

      dependencies = RBS::Environment::TypeNameDependencies.new
      env.resolve_type_names(dependencies: dependencies)
      names = dependencies.type_names.fetch("a.rbs").map(&:to_s).grep(/\A::A(::B)?\z/).sort
      puts "names of a.rbs: #{names.join(" ")}"
    RUBY
  end

  # What the absolute names of the files depend on, and the files that an edit of another one affects
  def test_type_name_dependencies
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      a.rbs: ::A ::A::B ::B
      b.rbs: ::C ::C::Item ::Item
      d.rbs: ::B
      b.rbs: ::Lib::
      changed: ::A::B ::Lib::Item ::Lib::Other
      affected: a.rbs b.rbs
      as the whole: true
      records as the whole: true
        def f: () -> ::A::B
        def g: () -> ::Lib::Item
      changes: ::A::B ::Lib::Item ::Lib::Other; ::A:: ::Lib::
      a.rbs true, b.rbs true, d.rbs false
      The dependencies of ::B are not recorded
      ::B
    OUTPUT
      require "rbs"
      require "stringio"

      source = lambda do |name, content|
        buffer = RBS::Buffer.new(name: Pathname(name), content: content)
        RBS::Source::RBS.new(*RBS::Parser.parse_signature(buffer))
      end
      environment = lambda do |sources|
        RBS::Environment.new.tap { |env| sources.each { |s| env.add_source(s) } }
      end
      show = ->(names) { names.map(&:to_s).sort.join(" ") }
      written = ->(env) { env.each_rbs_source.map { |s| out = StringIO.new; RBS::Writer.new(out: out).write(s.declarations); out.string }.join }

      a = source.("a.rbs", "class A\n  def f: () -> B\nend\n")
      b = source.("b.rbs", "use Lib::*\nclass C\n  def g: () -> Item\nend\n")
      c = source.("c.rbs", "module Lib\n  class Other\n  end\nend\nclass B\nend\n")
      d = source.("d.rbs", "class D < ::B\nend\n")
      old = environment.([a, b, c, d])
      dependencies = RBS::Environment::TypeNameDependencies.new
      resolved = old.resolve_type_names(dependencies: dependencies)
      dependencies.type_names.each { |path, names| puts "#{path}: #{show[names]}" }
      dependencies.namespaces.each { |path, spaces| puts "#{path}: #{show[spaces]}" }

      # `Lib::Item` and `A::B` are new, and `::B` is as it was
      c2 = source.("c.rbs", "module Lib\n  class Item\n  end\nend\nclass B\nend\nclass A::B\nend\n")
      now = environment.([a, b, c2, d])
      puts "changed: #{show[dependencies.changed_type_names(old, now)]}"
      affected = dependencies.affected_paths(old, now, except: Set[Pathname("c.rbs")])
      puts "affected: #{show[affected]}"

      # The files that are not affected are as they were resolved, and the others are resolved again
      again = [a, b, c2, d].select { |s| affected.include?(s.buffer.name) || s.equal?(c2) }
      before = resolved.each_rbs_source.to_h { |s| [s.buffer.name, s] }
      mixed = environment.([a, b, c2, d].map { |s| again.include?(s) ? s : before.fetch(s.buffer.name) })
      only = Set.new.compare_by_identity.merge(again.flat_map(&:declarations))
      updated = mixed.resolve_type_names(only: only, dependencies: dependencies)
      whole = RBS::Environment::TypeNameDependencies.new
      puts "as the whole: #{written[updated] == written[now.resolve_type_names(dependencies: whole)]}"
      puts "records as the whole: #{dependencies.type_names == whole.type_names && dependencies.namespaces == whole.namespaces}"
      puts written[updated].lines.grep(/def/)

      # The port: what changes, and whether it is of what the names of a file depend on
      unresolved = ->(env) { dependencies.resolver(env) }
      types = ->(resolver) { (resolver.names | resolver.module_aliases.keys).freeze }
      o, n = unresolved[old], unresolved[now]
      changes = RBS::Resolver::Changes.between(o, types[o], n, types[n])
      puts "changes: #{show[changes.type_names]}; #{show[changes.namespaces]}"
      puts dependencies.files.map { |path, within| "#{path} #{within.affected?(changes)}" }.join(", ")

      # A name whose dependencies are not recorded stops the program
      uses = RBS::Environment::UseMap.new(table: RBS::Environment::UseMap::Table.new).uses
      nothing = RBS::Resolver::Dependencies.new(type_names: Set[].freeze, namespaces: Set[].freeze)
      scope = RBS::Resolver::Scope.new(n, uses, nil, nothing)
      begin
        RBS::Environment::Absolute.resolve(d.declarations[0], scope)
      rescue RuntimeError => error
        puts error.message
      end
      puts RBS::Environment::Absolute.resolve(d.declarations[0], RBS::Resolver::Scope.new(n, uses, nil, dependencies.files.fetch(Pathname("d.rbs")))).super_class.name
    RUBY
  end

  def test_ancestor_graph
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      ::A: above ::Object ::BasicObject ::Kernel, below ::B ::C
      ::B: above ::A ::Object ::BasicObject ::Kernel ::M ::N ::_I, below ::C
      ::C: above ::B ::A ::Object ::BasicObject ::Kernel ::M ::N ::_I, below nothing
      ::M: above ::Object ::BasicObject ::Kernel ::N ::M, below ::B ::C ::N ::B ::C ::M
      ::_I: above nothing, below ::B ::C ::_J
      ::L: above nothing, below nothing
      singleton of ::B: ::A ::Object ::BasicObject ::Class ::Module ::Object ::BasicObject ::Kernel ::N ::M
      ::B ::N
    OUTPUT
      require "rbs"

      signature = <<~RBS
        class BasicObject
        end
        module Kernel
        end
        class Object < BasicObject
          include Kernel
        end
        class Module
        end
        class Class < Module
        end
        class A
        end
        class B < A
          include M
          include _I
          extend N
        end
        class C < B
        end
        module M
          include N
        end
        module N
          include L
        end
        module L = M
        interface _I
        end
        interface _J
          include _I
        end
      RBS
      buffer = RBS::Buffer.new(name: "a.rbs", content: signature)
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env = RBS::Environment.new
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      graph = RBS::AncestorGraph.new(env: env.resolve_type_names)
      node = ->(name) { RBS::AncestorGraph::InstanceNode.new(type_name: RBS::TypeName.parse(name)) }
      names = ->(nodes) { nodes.to_a.empty? ? "nothing" : nodes.map(&:type_name).join(" ") }
      %w[::A ::B ::C ::M ::_I ::L].each do |name|
        above = []
        graph.each_ancestor(node[name]) { |x| above << x }
        puts "#{name}: above #{names[above]}, below #{names[graph.each_descendant(node[name])]}"
      end
      singleton = RBS::AncestorGraph::SingletonNode.new(type_name: RBS::TypeName.parse("::B"))
      puts "singleton of ::B: #{names[graph.each_ancestor(singleton)]}"
      puts names[graph.each_child(node["::M"])]
    RUBY
  end

  # What is left of declarations without those of an environment
  def test_subtractor
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      class A
        class Inner
          def kept: () -> void
        end

        class Empty = Inner

        public

        def self.foo: () -> void

        attr_reader size: Integer

        @other: Integer

        extend M

        private

        def last: () -> void
      end

      class New = A
      module A = Helper

      type t = Integer

      $new: Integer
      ---
      class Inner
        def kept: () -> void
      end
      ---
      unknown decl: Integer
      true false
    OUTPUT
      require "rbs"
      require "stringio"

      parse = ->(content) { RBS::Parser.parse_signature(RBS::Buffer.new(name: "a.rbs", content: content)) }
      theirs = RBS::Environment.new
      buffer, directives, declarations = parse.(<<~RBS)
        class A
          class Inner
            def gone: () -> void
          end

          def foo: () -> void
          alias baz foo
          attr_accessor bar: Integer
          attr_writer count (@size): Integer
          @@all: Integer
          include ::A::M
          prepend N
        end
        module Helper
        end
        class Old = A
        interface _Each
        end
        type u = Integer
        $old: Integer
        A::VERSION: String
      RBS
      theirs.add_source(RBS::Source::RBS.new(buffer, directives, declarations))

      _, _, ours = parse.(<<~RBS)
        class A
          class Inner
            def gone: () -> void
            def kept: () -> void
          end

          class Empty = Inner

          public
          def foo: () -> void
          def self.foo: () -> void
          def baz: () -> void
          attr_reader bar: Integer
          attr_reader size: Integer
          @bar: Integer
          @size: Integer
          @other: Integer
          @@all: Integer
          include M
          extend M
          prepend ::N
          private
          def bar=: (Integer) -> Integer
          def last: () -> void
          public
        end
        class Helper
        end
        module Helper
        end
        class Old = A
        class New = A
        module A = Helper
        interface _Each
        end
        type u = Integer
        type t = Integer
        $old: Integer
        $new: Integer
        A::VERSION: String
        Helper: Integer
      RBS
      written = ->(decls) { out = StringIO.new; RBS::Writer.new(out: out).write(decls); out.string }
      subtractor = RBS::Subtractor.new(ours, theirs)
      left = subtractor.call
      puts written[left]
      puts "---"
      inner = ours[0].members.grep(RBS::AST::Declarations::Class)
      puts written[subtractor.call(inner, context: [nil, RBS::TypeName.parse("A")])]
      puts "---"
      begin
        RBS::Subtractor.new([1], theirs).call
      rescue RuntimeError => error
        puts error.message
      end
      puts "#{ours.size == 13 && !ours.frozen?} #{left.frozen?}"
    RUBY
  end

  def test_ancestors
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal(<<~'OUTPUT', run_port(<<~'RUBY'))
      [:A, :B]
      ::Loud (prepend)
      ::List[A, B]
      ::Sorted[A] (include)
      ::Enumerable[Array[A]] (include)
      ::Enumerable[B] (include)
      ::Base[Array[A]] (super)
      ::Comparable (include)
      ::Object (super)
      ::Kernel (include)
      ::BasicObject (super)
      ---
      singleton(::List)
      singleton(::Base)
      ::Loud (extend)
      singleton(::Object)
      singleton(::BasicObject)
      ::Class (super)
      ::Module (super)
      ::Object (super)
      ::Kernel (include)
      ::BasicObject (super)
      ---
      ::_Sized
      ::_Each[Integer] (include)
      ---
      ::Loud
      ::List[bool, nil]
      ::Sorted[bool]
      ::Enumerable[Array[bool]]
      true
      ::Base ::Enumerable ::Sorted ::Loud
      RBS::RecursiveAncestorError: ::Loop < ::Loop2 < ::Loop
      RBS::InvalidTypeApplicationError: ::Base [:T] []
      RuntimeError: Unknown name for instance_ancestors: ::Nothing
      true
    OUTPUT
      require "rbs"

      env = RBS::Environment.new
      buffer = RBS::Buffer.new(name: "a.rbs", content: <<~RBS)
        class BasicObject
        end
        module Kernel : BasicObject
        end
        class Object < BasicObject
          include Kernel
        end
        class Module
        end
        class Class < Module
        end
        interface _Each[T]
        end
        interface _Sized
          include _Each[Integer]
        end
        module Comparable
        end
        module Enumerable[E] : _Each[E]
        end
        module Sorted[E]
          include Enumerable[Array[E]]
        end
        module Loud
        end
        class Base[T]
          include Comparable
          extend Loud
        end
        class List[A, B] < Base[Array[A]]
          include Enumerable[B]
          include Sorted[A]
          prepend Loud
        end
        class Loop < Loop2
        end
        class Loop2 < Loop
        end
        class Wrong < Base
        end
      RBS
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      builder = RBS::DefinitionBuilder::AncestorBuilder.new(env: env.resolve_type_names)
      name = ->(text) { RBS::TypeName.parse(text) }
      show = ->(ancestors) do
        ancestors.ancestors.map do |a|
          source =
            case a.source
            when nil then ""
            when :super then " (super)"
            else " (#{a.source.class.name[/\w+\z/].downcase})"
            end
          (a.is_a?(RBS::Definition::Ancestor::Instance) ? "#{a.name}#{"[#{a.args.join(", ")}]" unless a.args.empty?}" : "singleton(#{a.name})") + source
        end
      end

      list = builder.instance_ancestors(name.("::List"))
      puts list.params.inspect, show.(list)
      puts "---", show.(builder.singleton_ancestors(name.("::List")))
      puts "---", show.(builder.interface_ancestors(name.("::_Sized")))
      puts "---", show.(list).zip(list.apply([RBS::Types::Bases::Bool.new(location: nil), RBS::Types::Bases::Nil.new(location: nil)], env: env, location: nil).map { |a| "#{a.name}#{"[#{a.args.join(", ")}]" unless a.args.empty?}" }).map { |a, b| b }.first(4)
      puts builder.instance_ancestors(name.("::List")).equal?(list)
      puts builder.one_instance_ancestors(name.("::List")).each_ancestor.map { |a| a.name }.join(" ")
      begin
        builder.instance_ancestors(name.("::Loop"))
      rescue RBS::RecursiveAncestorError => error
        puts "#{error.class}: #{error.ancestors.map { |a| a.name }.join(" < ")}"
      end
      begin
        builder.instance_ancestors(name.("::Wrong"))
      rescue RBS::InvalidTypeApplicationError => error
        puts "#{error.class}: #{error.type_name} #{error.params} #{error.args}"
      end
      begin
        builder.instance_ancestors(name.("::Nothing"))
      rescue => error
        puts "#{error.class}: #{error.message}"
      end
      puts RBS::Definition::Ancestor::Instance.new(name: name.("::A"), args: [], source: :super) == RBS::Definition::Ancestor::Instance.new(name: name.("::A"), args: [], source: nil)
    RUBY
  end

  def test_ancestors_of_declarations
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal <<~OUTPUT, run_port(<<~'RUBY')
      ::List [:A, :B]
      super: ::Base[Array[A]] (super)
      self_types: nil
      included_modules: ::Enumerable[B] (include), ::Sorted[A] (include)
      included_interfaces: ::_Each[A] (include)
      prepended_modules: ::Loud (prepend)
      extended_modules: nil
      extended_interfaces: nil
      ---
      ::List nil
      super: singleton(::Base)
      self_types: nil
      included_modules: nil
      included_interfaces: nil
      prepended_modules: nil
      extended_modules: ::Loud (extend)
      extended_interfaces: ::_Each[Integer] (extend)
      ---
      ::Enumerable [:E]
      super: nil
      self_types: ::_Each[E] (self), singleton(::Loud) (singletonself), ::Base[E] (self)
      included_modules: ::Comparable (include)
      included_interfaces:
      prepended_modules:
      extended_modules: nil
      extended_interfaces: nil
      ---
      ::Loud [] ::Object
      ::Loud ::Module (super)
      ::BasicObject nil
      ::BasicObject ::Class (super)
      ::_Sized [] ::_Each[Integer] (include)
      true
      RBS::NoSuperclassFoundError: a.rbs:42:0...43:3: Could not find super class: Nothing
      RBS::InheritModuleError: a.rbs:44:17...44:21: Cannot inherit a module: ::Loud
      RBS::SuperclassMismatchError: a.rbs:46:0...47:3: Superclass mismatch: ::Twice
      RBS::GenericParameterMismatchError: a.rbs:52:0...53:3: Generic parameters mismatch: ::Uneven
      RBS::MixinClassError: a.rbs:55:2...55:23: Cannot include a class `::Base` in the definition of `::MixesClass`
      RBS::NoMixinFoundError: a.rbs:58:2...58:17: Could not find mixin: Nothing
      RBS::NoSelfTypeFoundError: a.rbs:60:15...60:22: Could not find self type: Nothing
      RBS::InvalidTypeApplicationError: a.rbs:62:14...62:18: ::Base expects parameters [T], but given args []
      RuntimeError: Unknown name for one_instance_ancestors: ::Nothing
    OUTPUT
      require "rbs"

      env = RBS::Environment.new
      buffer = RBS::Buffer.new(name: "a.rbs", content: <<~RBS)
        class BasicObject
        end
        module Kernel : BasicObject
        end
        class Object < BasicObject
          include Kernel
        end
        class Module
        end
        class Class < Module
        end
        interface _Each[T]
        end
        interface _Sized
          include _Each[Integer]
        end
        module Comparable
        end
        module Loud
        end
        module Noisy = Loud
        class Base[T]
        end
        class Parent = Base
        module Enumerable[E] : _Each[E], singleton(Noisy)
          include Comparable
        end
        module Enumerable[E] : Parent[E]
        end
        module Sorted[E]
        end
        class List[A, B] < Parent[Array[A]]
          include Enumerable[B]
          include _Each[A]
          prepend Noisy
          extend Loud
          extend _Each[Integer]
        end
        class List[X, Y]
          include Sorted[X]
        end
        class NoSuper < Nothing
        end
        class OfModule < Loud
        end
        class Twice < Base[Integer]
        end
        class Twice < Base[String]
        end
        class Uneven[T]
        end
        class Uneven
        end
        class MixesClass
          include Base[Integer]
        end
        class MixesNothing
          include Nothing
        end
        module Needs : Nothing
        end
        class Wrong < Base
        end
      RBS
      _, directives, declarations = RBS::Parser.parse_signature(buffer)
      env.add_source(RBS::Source::RBS.new(buffer, directives, declarations))
      builder = RBS::DefinitionBuilder::AncestorBuilder.new(env: env.resolve_type_names)
      name = ->(text) { RBS::TypeName.parse(text) }
      one = ->(a) do
        source =
          case a.source
          when nil then ""
          when :super then " (super)"
          else " (#{a.source.class.name[/\w+\z/].downcase})"
          end
        (a.is_a?(RBS::Definition::Ancestor::Instance) ? "#{a.name}#{"[#{a.args.join(", ")}]" unless a.args.empty?}" : "singleton(#{a.name})") + source
      end
      list = ->(ancestors) { ancestors ? ancestors.map(&one).join(", ") : "nil" }
      show = ->(said) do
        puts "#{said.type_name} #{said.params.inspect}"
        puts "super: #{said.super_class ? one.(said.super_class) : "nil"}"
        %i[self_types included_modules included_interfaces prepended_modules extended_modules extended_interfaces].each do |field|
          puts "#{field}: #{list.(said.public_send(field))}".rstrip
        end
      end

      show.(builder.one_instance_ancestors(name.("::List")))
      puts "---"
      show.(builder.one_singleton_ancestors(name.("::List")))
      puts "---"
      show.(builder.one_instance_ancestors(name.("::Enumerable")))
      puts "---"
      loud = builder.one_instance_ancestors(name.("::Noisy"))
      puts "#{loud.type_name} #{loud.params} #{list.(loud.self_types)}"
      puts "#{loud.type_name} #{one.(builder.one_singleton_ancestors(name.("::Loud")).super_class)}"
      puts "::BasicObject #{builder.one_instance_ancestors(name.("::BasicObject")).super_class.inspect}"
      puts "::BasicObject #{one.(builder.one_singleton_ancestors(name.("::BasicObject")).super_class)}"
      sized = builder.one_interface_ancestors(name.("::_Sized"))
      puts "#{sized.type_name} #{sized.params} #{list.(sized.included_interfaces)}"
      puts builder.one_instance_ancestors(name.("::Noisy")).equal?(loud)
      %w[::NoSuper ::OfModule ::Twice ::Uneven ::MixesClass ::MixesNothing ::Needs ::Wrong ::Nothing].each do |text|
        builder.one_instance_ancestors(name.(text))
      rescue => error
        puts "#{error.class}: #{error.message}"
      end
    RUBY
  end

  def test_sorter
    _, status = run_parfe("build")
    assert_predicate(status, :success?)
    assert_equal <<~OUTPUT, run_port(<<~'RUBY')
      class Shop
        type id = Integer
        VERSION: String
        class Item
          def price: () -> Integer

          private

          def cost: () -> Integer
          def name: () -> String
        end
        interface _Named
          def id: () -> Integer

          alias label name

          def name: () -> String
        end
        include Comparable
        include _Named
        prepend Logged
        extend Finders
        @@count: Integer
        self.@default: Shop?
        @stock: Integer
        def self?.parse: (String) -> Shop
        attr_accessor self.default: Shop?
        def self.new: (String) -> instance

        def self.open: () -> Shop
        private def self.build: () -> Shop

        attr_reader name: String
        def initialize: (String name) -> void
        def close: () -> void

        def open: () -> void

        alias shut close

        private

        attr_writer name: String
        attr_reader stock: Integer
        def count: () -> Integer

        class Clerk = Object
      end

      type global = String
      true
      Opening Writing Opening Writing
      parse:nil new:nil open:nil build::private initialize:nil close:nil open:nil count:nil
      true
      true
    OUTPUT
      require "rbs"
      require "rbs/sorter"
      require "stringio"
      require "tmpdir"

      source = <<~RBS
        class Shop
          def close: () -> void
          private
          def count: () -> Integer
          attr_reader stock: Integer
          public def open: () -> void
          def initialize: (String name) -> void
          public
          alias shut close
          def self.new: (String) -> instance
          private def self.build: () -> Shop
          def self.open: () -> Shop
          attr_accessor self.default: Shop?
          private attr_writer name: String
          attr_reader name: String
          def self?.parse: (String) -> Shop
          @stock: Integer
          self.@default: Shop?
          @@count: Integer
          extend Finders
          include Comparable
          include _Named
          prepend Logged
          class Item
            def price: () -> Integer
            private
            def cost: () -> Integer
            def name: () -> String
          end
          interface _Named
            def name: () -> String
            alias label name
            def id: () -> Integer
          end
          VERSION: String
          type id = Integer
          class Clerk = Object
        end

        type global = String
      RBS
      out = StringIO.new
      Dir.mktmpdir do |dir|
        path = Pathname(dir) + "shop.rbs"
        path.write(source)
        RBS::Sorter.new(path, stdout: out).run
        puts path.read
        first = path.read
        RBS::Sorter.new(path, stdout: out).run
        puts path.read == first
      end
      puts out.string.lines.map { |line| line[/\A\w+/] }.join(" ")

      _, _, declarations = RBS::Parser.parse_signature(RBS::Buffer.new(name: "shop.rbs", content: source))
      sorter = RBS::Sorter.new(Pathname("shop.rbs"))
      shop = sorter.sort_decl(declarations[0])
      puts shop.members.grep(RBS::AST::Members::MethodDefinition).map { |m| "#{m.name}:#{m.visibility.inspect}" }.join(" ")
      puts sorter.sort_decl(declarations[1]).equal?(declarations[1])
      puts RBS::Sorter.include?(RBS::AST)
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
