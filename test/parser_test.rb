require_relative "test_helper"

class ParserTest < Minitest::Test
  def parse(text)
    ::Parfe::Parser.parse(::Parfe::Source.from_string(text, name: "test.parfe"))
  end

  # The statements of the text, as nested arrays without locations and empty fields
  def statements(text)
    parse(text).program.statements.body.map { |node| dump(node) }
  end

  def statement(text)
    statements(text).last
  end

  def dump(node)
    case node
    when ::Data
      # The numbers of the declarations are checked apart, in `test_declaration_ids`
      fields = node.to_h.reject do |key, value|
        key.end_with?("location") || key == :id || value.nil? || value == [] || value == false || value == :public
      end
      fields = fields.transform_values { |value| dump(value) }
      name = node.class.name.split("::").last.to_sym
      fields.empty? ? [name] : [name, fields]
    when ::Array
      node.map { |element| dump(element) }
    else
      node
    end
  end

  def assert_syntax_error(message, text)
    error = assert_raises(::Parfe::SyntaxError) { parse(text) }
    assert_equal message, error.message
  end

  def int(value)
    [:IntegerNode, { value: value }]
  end

  def call(name, **fields)
    [:CallNode, { **fields.slice(:receiver), name: name, **fields.except(:receiver) }]
  end

  def lvar(name)
    [:LocalVariableReadNode, { name: name }]
  end

  def named(*path, arguments: nil)
    arguments ? [:Name, { path: path, arguments: arguments }] : [:Name, { path: path }]
  end

  def test_operators
    assert_equal call(:+, receiver: int(1), arguments: [call(:*, receiver: int(2), arguments: [int(3)])]), statement("1 + 2 * 3")
    assert_equal call(:-@, receiver: call(:**, receiver: int(2), arguments: [int(2)])), statement("-2 ** 2")
    assert_equal call(:abs, receiver: int(-2)), statement("-2.abs")
    assert_equal(
      [:OrNode, { left: [:AndNode, { left: call(:!, receiver: call(:a)), right: call(:b) }], right: call(:c) }],
      statement("!a && b || c")
    )
    assert_equal(
      [:AndNode, { left: call(:a), right: call(:!, receiver: call(:b)) }],
      statement("a and not b")
    )
    assert_equal(
      [:IfNode, {
        predicate: call(:a),
        statements: [:StatementsNode, { body: [call(:b)] }],
        subsequent: [:ElseNode, { statements: [:StatementsNode, { body: [call(:c)] }] }]
      }],
      statement("a ? b : c")
    )
    assert_equal(
      [:AndNode, { left: call(:a), right: [:LocalVariableWriteNode, { name: :b, value: call(:c) }] }],
      statement("a && b = c")
    )
  end

  def test_command_arguments
    # A space and `-1` or `[1]` after a method name is an argument, but not after a local variable
    assert_equal call(:foo, arguments: [int(-1)]), statement("foo -1")
    assert_equal call(:-, receiver: lvar(:x), arguments: [int(1)]), statement("x = 1\nx -1")
    assert_equal call(:foo, arguments: [[:ArrayNode, { elements: [int(1)] }]]), statement("foo [1]")
    assert_equal call(:[], receiver: lvar(:x), arguments: [int(0)]), statement("x = []\nx [0]")
    assert_equal call(:-, receiver: call(:foo), arguments: [int(1)]), statement("foo - 1")
    assert_equal call(:puts, arguments: [call(:x), call(:y)]), statement("puts x, y")
    assert_equal call(:!~, receiver: call(:a), arguments: [call(:b)]), statement("a !~ b")
  end

  def test_calls
    assert_equal(
      call(:foo,
        arguments: [int(1), [:KeywordHashNode, { elements: [[:AssocNode, { key: [:SymbolNode, { value: :a }], value: int(2) }]] }]],
        block: [:BlockArgumentNode, { expression: call(:b) }]),
      statement("foo(1, a: 2, &b)")
    )
    assert_equal call(:b, receiver: call(:a), safe_navigation: true), statement("a&.b")
    assert_equal call(:b=, receiver: call(:a), arguments: [int(1)]), statement("a.b = 1")
    assert_equal call(:[]=, receiver: call(:a), arguments: [int(1), int(2)]), statement("a[1] = 2")
    assert_equal call(:class, receiver: call(:x)), statement("x.class")
    assert_equal call(:[], receiver: call(:a), arguments: [int(1)], safe_navigation: true), statement("a&.[](1)")
    assert_equal call(:call, receiver: [:ConstantReadNode, { name: :Test }], arguments: [int(1)]), statement("Test::call(1)")
    assert_equal call(:Integer, arguments: [[:StringNode, { value: "1" }]]), statement('Integer("1")')
    assert_equal call(:baz, receiver: call(:bar, receiver: call(:foo))), statement("foo\n  .bar\n  # comment.\n  .baz")
    assert_equal [call(:foo), call(:bar)], statements("foo\n# comment. with a dot\nbar")
  end

  def test_keyword_arguments_on_the_next_line
    assert_equal(
      call(:update, arguments: [[:KeywordHashNode, { elements: [
        [:AssocNode, { key: [:SymbolNode, { value: :block }], value: int(1) }],
        [:AssocNode, { key: [:SymbolNode, { value: :kind }], value: call(:kind) }]
      ] }]]),
      statement("update(\n  block:\n    1,\n  kind:\n)")
    )
  end

  def test_type_arguments
    block = [:BlockNode, { body: [:StatementsNode] }]
    assert_equal call(:map, receiver: call(:xs), type_arguments: [named(:Integer)], block: block), statement("xs.map⟨Integer⟩ { }")
    assert_equal call(:map, receiver: call(:xs), type_arguments: [named(:Integer)], block: block), statement("xs.map::<Integer> { }")
  end

  def test_blocks
    parameters = [:ParametersNode, { requireds: [[:RequiredParameterNode, { name: :x }]] }]
    body = [:StatementsNode, { body: [lvar(:x)] }]
    assert_equal(
      call(:map, receiver: call(:xs), block: [:BlockNode, { parameters: parameters, body: body }]),
      statement("xs.map { |x| x }")
    )
    # `do` belongs to the call without parentheses
    assert_equal(
      call(:puts, arguments: [call(:map, receiver: call(:xs))], block: [:BlockNode, { parameters: parameters, body: body }]),
      statement("puts xs.map do |x| x end")
    )
    assert_equal(
      [:ParametersNode, { requireds: [
        [:MultiTargetNode, { lefts: [[:RequiredParameterNode, { name: :k }], [:RequiredParameterNode, { name: :v }]] }],
        [:RequiredParameterNode, { name: :i, type: named(:Integer) }]
      ] }],
      statement("x.each { |(k, v), i :: Integer| k }")[1][:block][1][:parameters]
    )
    assert_equal(
      [:LambdaNode, {
        parameters: [:ParametersNode, { requireds: [[:RequiredParameterNode, { name: :x, type: named(:Integer) }]] }],
        body: [:StatementsNode, { body: [call(:+, receiver: lvar(:x), arguments: [int(1)])] }]
      }],
      statement("->(x :: Integer) { x + 1 }")
    )
  end

  def test_literals
    assert_equal(
      [:InterpolatedStringNode, { parts: [
        [:StringNode, { value: "a\n" }],
        [:EmbeddedStatementsNode, { statements: [:StatementsNode, { body: [call(:b)] }] }],
        [:StringNode, { value: "c" }]
      ] }],
      statement('"a\n#{b}c"')
    )
    assert_equal [:StringNode, { value: "it's\\n" }], statement("'it\\'s\\n'")
    assert_equal [:StringNode, { value: "ab" }], statement('"a" "b"')[1][:parts].then { |parts| [:StringNode, { value: parts.map { |p| p[1][:value] }.join }] }
    assert_equal [:ArrayNode, { elements: [[:StringNode, { value: "a" }], [:StringNode, { value: "b c" }]] }], statement('%w[a b\ c]')
    assert_equal [:ArrayNode, { elements: [[:SymbolNode, { value: :a }], [:SymbolNode, { value: :b }]] }], statement("%i[a b]")
    assert_equal [:SymbolNode, { value: :"a b" }], statement(':"a b"')
    assert_equal [:RegularExpressionNode, { source: "a\\/+", options: "i" }], statement('/a\/+/i')
    assert_equal [:StringNode, { value: "a" }], statement("?a")
    assert_equal [:FloatNode, { value: 1.5 }], statement("1.5")
    assert_equal int(0x1F), statement("0x1F")
    assert_equal(
      [:HashNode, { elements: [
        [:AssocNode, { key: [:SymbolNode, { value: :a }], value: int(1) }],
        [:AssocNode, { key: [:StringNode, { value: "b" }], value: int(2) }],
        [:AssocSplatNode, { value: call(:h) }],
        [:AssocNode, { key: [:SymbolNode, { value: :c }], value: int(3) }],
        [:AssocNode, { key: [:SymbolNode, { value: :d }], value: call(:d) }]
      ] }],
      statement('{a: 1, "b" => 2, **h, "c": 3, d:}')
    )
    assert_equal [:RangeNode, { left: int(1), right: int(2) }], statement("1..2")
    assert_equal [:RangeNode, { left: int(1), exclude_end: true }], statement("(1...)")[1][:body][1][:body][0]
  end

  # The common indentation of the lines of a heredoc is removed, as Ruby does: a line of spaces and tabs does not count,
  # a tab is up to the next multiple of 8 columns, and an escape or an interpolation is not indentation
  def test_heredocs
    assert_equal [:StringNode, { value: "a\n  b\n\n\tc \\n\n" }], statement("<<~'EOS'\n    a\n      b\n  \n    \tc \\n\n  EOS\n")
    assert_equal [:StringNode, { value: "\ttab\n    eight\nfour\n" }], statement("<<~EOS\n\ttab\n        eight\n    four\nEOS\n")
    assert_equal [:StringNode, { value: "  one\n\ttwo\n" }], statement("<<~\"EOS\"\n    one\n  \\ttwo\n  EOS\n")
    assert_equal [:StringNode, { value: "  \n" }], statement("<<~EOS\n  \nEOS\n")
    assert_equal [:StringNode, { value: "" }], statement("<<~EOS\nEOS\n")
    assert_equal(
      [:InterpolatedStringNode, { parts: [
        [:StringNode, { value: "  " }],
        [:EmbeddedStatementsNode, { statements: [:StatementsNode, { body: [call(:a)] }] }],
        [:StringNode, { value: " y\nz\n" }]
      ] }],
      statement("<<~EOS\n    \#{a} y\n  z\nEOS\n")
    )
    # The rest of the line is read after the body, and the next line after the body
    assert_equal(
      [
        [:LocalVariableWriteNode, { name: :x, value: [:ArrayNode, { elements: [
          [:StringNode, { value: "a\n" }],
          call(:strip, receiver: [:StringNode, { value: "b\n" }])
        ] }] }],
        call(:puts, arguments: [lvar(:x)])
      ],
      statements("x = [<<~A, <<~B.strip]\n  a\nA\n  b\nB\nputs x\n")
    )
    # The location of a heredoc is of `<<~EOS`, which the expression around it ends with
    node = parse("foo(<<~EOS, 1)\n  a\nEOS\nbar\n").program.statements.body
    assert_equal ["foo(<<~EOS, 1)", "bar"], node.map { |statement| statement.location.text }
    heredoc = node[0].arguments[0]
    assert_equal ["<<~EOS", "  a\nEOS"], [heredoc.location.text, heredoc.heredoc_location.text]

    assert_syntax_error(
      "a heredoc is not a default value, which the specification writes as the implementation does: name it with a constant",
      "def f(text = <<~EOS)\n  a\nEOS\nend\n"
    )
    assert_syntax_error("a heredoc is not in a specification", "def f → String\n  ensures ⟦<<~EOS⟧\n  a\nEOS\n")
  end

  def test_assignments
    assert_equal(
      [:MultiWriteNode, {
        lefts: [[:LocalVariableTargetNode, { name: :a }]],
        rest: [:LocalVariableTargetNode, { name: :b }],
        rights: [[:LocalVariableTargetNode, { name: :c }]],
        value: call(:list)
      }],
      statement("a, *b, c = list")
    )
    assert_equal(
      [:MultiWriteNode, {
        lefts: [[:LocalVariableTargetNode, { name: :a }], [:LocalVariableTargetNode, { name: :b }]],
        value: [:ArrayNode, { elements: [lvar(:b), lvar(:a)] }]
      }],
      statement("a = b = nil\na, b = b, a")
    )
    assert_equal(
      [:OperatorWriteNode, { target: [:InstanceVariableTargetNode, { name: :@a }], operator: :"||", value: [:ArrayNode] }],
      statement("@a ||= []")
    )
    assert_equal(
      [:OperatorWriteNode, {
        target: [:IndexTargetNode, { receiver: call(:h), arguments: [call(:k)] }],
        operator: :+,
        value: int(1)
      }],
      statement("h[k] += 1")
    )
    assert_equal(
      [:OperatorWriteNode, { target: [:CallTargetNode, { receiver: call(:a), name: :b }], operator: :"&&", value: call(:c) }],
      statement("a.b &&= c")
    )
    assert_equal(
      [:LocalVariableWriteNode, { name: :x, value: [:RescueModifierNode, { expression: call(:y), rescue_expression: call(:z) }] }],
      statement("x = y rescue z")
    )
  end

  def test_declarations_of_variables
    assert_equal(
      [:LocalVariableDeclarationNode, { kind: :let, target: [:LocalVariableTargetNode, { name: :items }], value: [:AnnotationNode, {
        expression: [:ArrayNode],
        type: named(:Array, arguments: [named(:Item)])
      }] }],
      statement("let items = [] :: Array⟨Item⟩")
    )
    assert_equal(
      [:LocalVariableDeclarationNode, {
        kind: :var,
        target: [:MultiTargetNode, { lefts: [[:LocalVariableTargetNode, { name: :a }], [:LocalVariableTargetNode, { name: :b }]] }],
        value: call(:pair)
      }],
      statement("var a, b = pair")
    )
    assert_equal lvar(:a), statement("let a, b = pair\na")
    assert_equal(
      [:InstanceVariableDeclarationNode, { kind: :var, name: :@note, type: [:Optional, { type: named(:String) }] }],
      statement("var @note :: String?")
    )
    assert_equal(
      [:ConstantWriteNode, { name: :MAX, value: [:AnnotationNode, { expression: int(100), type: named(:Integer) }] }],
      statement("MAX = 100 :: Integer")
    )
  end

  def test_control_flow
    assert_equal(
      [:IfNode, {
        predicate: call(:a),
        statements: [:StatementsNode, { body: [int(1)] }],
        subsequent: [:IfNode, {
          predicate: call(:b),
          statements: [:StatementsNode, { body: [int(2)] }],
          subsequent: [:ElseNode, { statements: [:StatementsNode, { body: [int(3)] }] }]
        }]
      }],
      statement("if a\n  1\nelsif b then 2\nelse\n  3\nend")
    )
    assert_equal(
      [:UnlessNode, { predicate: call(:c), statements: [:StatementsNode, { body: [call(:x)] }] }],
      statement("x unless c")
    )
    assert_equal(
      [:WhileNode, { predicate: call(:c), statements: [:StatementsNode, { body: [[:BreakNode, { value: int(1) }]] }] }],
      statement("while c do\n  break 1\nend")
    )
    assert_equal(
      [:CaseNode, {
        predicate: call(:s),
        conditions: [
          [:WhenNode, { conditions: [[:ConstantReadNode, { name: :Circle }]], statements: [:StatementsNode, { body: [int(1)] }] }],
          [:WhenNode, {
            conditions: [[:ConstantReadNode, { name: :Rect }], [:SplatNode, { expression: call(:others) }]],
            statements: [:StatementsNode, { body: [int(2)] }]
          }]
        ],
        else_clause: [:ElseNode, { statements: [:StatementsNode, { body: [int(3)] }] }]
      }],
      statement("case s\nwhen Circle then 1\nwhen Rect, *others\n  2\nelse\n  3\nend")
    )
    assert_equal(
      [:BeginNode, {
        statements: [:StatementsNode, { body: [call(:foo)] }],
        rescue_clauses: [[:RescueNode, {
          exceptions: [[:ConstantReadNode, { name: :IOError }], [:SplatNode, { expression: call(:errors) }]],
          reference: [:LocalVariableTargetNode, { name: :e }],
          statements: [:StatementsNode, { body: [lvar(:e)] }]
        }]],
        else_clause: [:ElseNode, { statements: [:StatementsNode, { body: [int(1)] }] }],
        ensure_clause: [:EnsureNode, { statements: [:StatementsNode, { body: [int(2)] }] }]
      }],
      statement("begin\n  foo\nrescue IOError, *errors => e\n  e\nelse\n  1\nensure\n  2\nend")
    )
    assert_equal [:ReturnNode], statement("return if x")[1][:statements][1][:body][0]
    assert_equal [:YieldNode, { arguments: [int(1), int(2)] }], statement("yield 1, 2")
    assert_equal call(:add_error, receiver: call(:typing), arguments: [[:YieldNode]]), statement("typing.add_error yield")
    assert_equal [:SuperNode, { arguments: [int(1)] }], statement("super(1)")
  end

  # A method or a lemma is found in a table by the name of its file and where it begins there
  def test_declaration_keys
    text = <<~PARFE
      class A
        def a → void
        end

        lemma total: ∀ n :: Integer. n = n
        end

        def self.b → void
        end
      end
    PARFE
    body = parse(text).program.statements.body.first.body.body
    assert_equal(
      [["test.parfe", text.byteindex("def a")], ["test.parfe", text.byteindex("lemma")], ["test.parfe", text.byteindex("def self.b")]],
      body.map { |node| Parfe::AST.key(node) }
    )
  end

  def test_def
    assert_equal(
      [:DefNode, {
        name: :add,
        visibility: :private,
        modifier: :overridable,
        type_parameters: [[:TypeParameterNode, { name: :U }]],
        parameters: [:ParametersNode, {
          requireds: [[:RequiredParameterNode, { name: :sku, type: named(:String) }]],
          optionals: [[:OptionalParameterNode, { name: :count, value: int(1), type: named(:Integer) }]],
          rest: [:RestParameterNode, { name: :tags, type: named(:Array, arguments: [named(:String)]) }],
          keywords: [
            [:OptionalKeywordParameterNode, { name: :note, value: [:NilNode], type: [:Optional, { type: named(:String) }] }],
            [:RequiredKeywordParameterNode, { name: :key, type: named(:Symbol) }]
          ],
          keyword_rest: [:KeywordRestParameterNode, { name: :opts, type: named(:Hash, arguments: [named(:Symbol), named(:String)]) }],
          block: [:BlockParameterNode, { name: :blk, type: [:Function, { return_type: [:Void] }], escaping: true }]
        }],
        return_type: named(:Integer),
        contract: [[:RaisesNode, { types: [named(:Errno, :ENOENT), named(:ParseError)] }]],
        body: [:StatementsNode, { body: [lvar(:count)] }]
      }],
      statement(<<~PARFE)
        private overridable def add⟨U⟩(sku :: String, count = 1 :: Integer, *tags :: Array⟨String⟩, note: nil :: String?, key: :: Symbol, **opts :: Hash⟨Symbol, String⟩, escaping &blk :: λ() → void) → Integer
          raises Errno::ENOENT, ParseError
          count
        end
      PARFE
    )

    assert_equal(
      [:DefNode, {
        name: :map,
        type_parameters: [[:TypeParameterNode, { name: :U }]],
        parameters: [:ParametersNode, { requireds: [[:RequiredParameterNode, {
          name: :f,
          type: [:Function, { parameters: [named(:T)], return_type: named(:U) }]
        }]] }],
        return_type: named(:Box, arguments: [named(:U)]),
        body: [:StatementsNode, { body: [[:NewNode, { type: [:Self], arguments: [lvar(:f)] }]] }]
      }],
      statement("def map<U>(f :: ^(T) -> U) -> Box<U>\n  new self(f)\nend")
    )

    assert_equal(
      [:DefNode, {
        name: :parse,
        singleton: true,
        parameters: [:ParametersNode, { requireds: [[:RequiredParameterNode, { name: :s, type: named(:String) }]] }],
        return_type: [:Optional, { type: named(:Email) }],
        body: [:StatementsNode, { body: [[:NilNode]] }]
      }],
      statement("def self.parse(s :: String) → Email? = nil")
    )

    assert_equal [:status=, :==, :[], :[]=, :<=>, :-, :class], statements(<<~PARFE).map { |node| node[1][:name] }
      def status=(value :: Symbol) → void
      end
      def ==(other :: unknown) → bool
      end
      def [](i :: Integer) → Integer?
      end
      def []=(i :: Integer, v :: Integer) → void
      end
      def <=>(other :: unknown) → Integer
      end
      def -(other :: Integer) → Integer
      end
      def class → void
      end
    PARFE
  end

  def test_class_and_module
    assert_equal(
      [:ClassNode, {
        name: :Box,
        type_parameters: [[:TypeParameterNode, { name: :T, variance: :out }], [:TypeParameterNode, { name: :U, upper_bound: named(:Comparable) }]],
        superclass: named(:Base, arguments: [named(:T)]),
        body: [:StatementsNode, { body: [[:InstanceVariableDeclarationNode, { kind: :let, name: :@value, type: named(:T) }]] }]
      }],
      statement("class Box⟨out T, U < Comparable⟩ < Base⟨T⟩\n  let @value :: T\nend")
    )
    assert_equal(
      [:ClassNode, { name: :Box, type_parameters: [[:TypeParameterNode, { name: :T }]], visibility: :private, body: [:StatementsNode] }],
      statement("private class Box<T>\nend")
    )
    # `unchecked class`, a class of exceptions that are not checked: `unchecked` is a name elsewhere
    assert_equal(
      [:ClassNode, { name: :Bug, superclass: named(:StandardError), unchecked: true, body: [:StatementsNode] }],
      statement("unchecked class Bug < StandardError\nend")
    )
    assert_equal(
      [:LocalVariableWriteNode, { name: :unchecked, value: [:IntegerNode, { value: 1 }] }],
      statement("unchecked = 1")
    )
    assert_equal(
      [:ModuleNode, { name: :Shop, body: [:StatementsNode, { body: [
        [:SelfTypeNode, { type: named(:Base) }],
        [:MixNode, { kind: :mix, type: named(:Enumerable, arguments: [named(:Item)]) }],
        [:MixNode, { kind: :prepend, type: named(:Logging) }],
        [:ImportNode, {
          namespace: [:ConstantPathNode, { parent: [:ConstantReadNode, { name: :Shop }], name: :Base }],
          names: [[:ImportedNameNode, { name: :Item }], [:ImportedNameNode, { name: :Order, alias_name: :O }]]
        }],
        [:ImportNode, { namespace: [:ConstantReadNode, { name: :Shop }], names: [[:ImportedNameNode, { name: :Item }]] }]
      ] }] }],
      statement("module Shop\n  self :: Base\n  mix Enumerable⟨Item⟩\n  mix prepend: Logging\n  import Shop::Base::{Item, Order as O}\n  import Shop::Item\nend")
    )
  end

  def test_interface
    assert_equal(
      [:InterfaceNode, {
        name: :Each,
        type_parameters: [[:TypeParameterNode, { name: :T }]],
        body: [:StatementsNode, { body: [[:DefNode, {
          name: :each,
          modifier: :abstract,
          parameters: [:ParametersNode, { block: [:BlockParameterNode, { name: :blk, type: [:Function, { parameters: [named(:T)], return_type: [:Void] }] }] }],
          return_type: [:Void]
        }]] }]
      }],
      statement("interface Each⟨T⟩\n  abstract def each(&blk :: λ(T) → void) → void\nend")
    )
  end

  def test_data_and_type_alias
    assert_equal(
      [:DataNode, {
        name: :Point,
        fields: [
          [:DataFieldNode, { name: :x, type: named(:Integer) }],
          [:DataFieldNode, { name: :y, type: named(:Integer), visibility: :private }]
        ],
        visibility: :private,
        new_visibility: :private,
        body: [:StatementsNode, { body: [[:DefNode, {
          name: :sum,
          return_type: named(:Integer),
          body: [:StatementsNode, { body: [call(:+, receiver: call(:x), arguments: [call(:y)])] }]
        }]] }]
      }],
      statement("private data Point(x :: Integer, private y :: Integer)\n  private new\n  def sum → Integer\n    x + y\n  end\nend")
    )
    assert_equal(
      [:TypeAliasNode, {
        name: :pair,
        type_parameters: [[:TypeParameterNode, { name: :A }], [:TypeParameterNode, { name: :B }]],
        type: [:Tuple, { types: [named(:A), named(:B)] }]
      }],
      statement("type pair⟨A, B⟩ = [A, B]")
    )
  end

  def test_model_data
    fields = [
      [:DataFieldNode, { name: :types, type: named(:map, arguments: [named(:Symbol), named(:Integer)]) }],
      [:DataFieldNode, { name: :type, type: [:Optional, { type: named(:Integer) }] }]
    ]
    assert_equal(
      [:ModelDataNode, { name: :subst, fields: fields }],
      statement("model data subst(types :: map⟨Symbol, Integer⟩, type :: Integer?)")
    )
    # It has no body and no `end`, and the fields can be on lines of their own
    assert_equal(
      [
        [:ModelDataNode, {
          name: :pair,
          type_parameters: [[:TypeParameterNode, { name: :A }], [:TypeParameterNode, { name: :B }]],
          fields: [[:DataFieldNode, { name: :left, type: named(:A) }], [:DataFieldNode, { name: :right, type: named(:B) }]]
        }],
        [:TypeAliasNode, { name: :id, type: named(:Integer) }]
      ],
      statement("module Shop\n  model data pair⟨A, B⟩(\n    left :: A,\n    right :: B\n  )\n  type id = Integer\nend")[1][:body][1][:body]
    )
    # In a class, `model` declares a part of the state too
    assert_equal(
      [[:ModelDataNode, { name: :unit }], [:ModelNode, { name: :state, type: named(:unit) }]],
      statement("class Shop\n  model data unit()\n  model state :: unit\nend")[1][:body][1][:body]
    )
    assert_syntax_error(
      "the name of a `model data` must start with a lowercase letter, as those of the other types of the specifications: `model data subst(…)`",
      "model data Subst(x :: Integer)"
    )
    assert_syntax_error "the fields of a `model data` are public: only the specifications read them", "model data subst(private x :: Integer)"
    assert_syntax_error(
      "a field of a `model data` has no default value: a formula writes the value with all its fields", "model data subst(x = 1 :: Integer)"
    )
    assert_syntax_error "expected `(` and the fields, but found end of file", "model data subst"
    assert_syntax_error "unexpected `end`", "model data subst(x :: Integer)\nend"
  end

  def test_default_values_of_data_fields
    assert_equal(
      [
        [:DataFieldNode, { name: :name, type: named(:Symbol) }],
        [:DataFieldNode, { name: :taken, type: named(:Array, arguments: [named(:Symbol)]), value: [:ArrayNode] }],
        [:DataFieldNode, { name: :model, type: [:Bool], value: [:FalseNode] }],
        [:DataFieldNode, { name: :depth, type: named(:Integer), value: int(-1), visibility: :private }],
        [:DataFieldNode, {
          name: :table,
          type: named(:Hash, arguments: [named(:Symbol), named(:Integer)]),
          value: [:HashNode, { elements: [[:AssocNode, { key: [:SymbolNode, { value: :a }], value: int(1) }]] }]
        }]
      ],
      statement(<<~PARFE)[1][:fields]
        data Locals(name :: Symbol, taken = [] :: Array⟨Symbol⟩, model = false :: bool,
                    private depth = -1 :: Integer, table = { a: 1 } :: Hash⟨Symbol, Integer⟩)
        end
      PARFE
    )
    message = "the default value of a field is a literal: `nil`, `true`, `false`, a number, a string, a symbol, or an array or a hash of them"
    assert_syntax_error(message, "data Point(x = y :: Integer)\nend")
    assert_syntax_error(message, "data Point(x = [Y] :: Array⟨Integer⟩)\nend")
    assert_syntax_error(message, "data Point(x = \"\#{1}\" :: String)\nend")
    assert_syntax_error(message, "data Point(x = <<~EOS :: String)\n  a\nEOS\nend")
  end

  def test_extern
    assert_equal(
      [:ExternNode, {
        feature: "json",
        statements: [:StatementsNode, { body: [[:ModuleNode, { name: :JSON, body: [:StatementsNode, { body: [
          [:ConstantDeclarationNode, { name: :VERSION, type: named(:String) }],
          [:DefNode, {
            name: :parse,
            singleton: true,
            parameters: [:ParametersNode, { requireds: [[:RequiredParameterNode, { name: :source, type: named(:String) }]] }],
            return_type: [:Unknown],
            contract: [[:RaisesNode, { types: [named(:ParserError)] }]]
          }],
          [:DefNode, { name: :size, return_type: named(:Integer) }]
        ] }] }]] }]
      }],
      statement(<<~PARFE)
        extern "json"
          module JSON
            VERSION :: String
            def self.parse(source :: String) → unknown
              raises ParserError
            def size → Integer
          end
        end
      PARFE
    )
    assert_equal(
      [:ExternNode, { statements: [:StatementsNode, { body: [[:ClassNode, {
        name: :Array,
        type_parameters: [[:TypeParameterNode, { name: :T }]],
        body: [:StatementsNode, { body: [[:DefNode, { name: :first, return_type: [:Optional, { type: named(:T) }] }]] }]
      }]] }] }],
      statement("extern class Array⟨T⟩\n  def first → T?\nend")
    )
  end

  def test_new
    assert_equal(
      [:NewNode, { type: named(:Point), arguments: [[:KeywordHashNode, { elements: [
        [:AssocNode, { key: [:SymbolNode, { value: :x }], value: int(1) }]
      ] }]] }],
      statement("new Point(x: 1)")
    )
    assert_equal [:NewNode, { type: named(:Hash, arguments: [named(:String), named(:Integer)]) }], statement("new Hash<String, Integer>")
    assert_equal call(:raise, arguments: [[:NewNode, { type: named(:Error), arguments: [[:StringNode, { value: "x" }]] }]]), statement('raise new Error("x")')
  end

  # `dynamic` and `extension` are names, and not syntax: the code of `dynamic { ... }` was not checked, and the methods
  # of `extension` were of no specification
  def test_dynamic_and_extension_are_names
    assert_equal :CallNode, statement("dynamic { obj.send(:foo) }")[0]
    assert_equal :CallNode, statement("extension(item)")[0]
    assert_syntax_error("unexpected `end`", "extension Item\n  def size → Integer\n    0\n  end\nend\n")
  end

  # The body of `ractor` sees the variables that it lists
  def test_ractor
    assert_equal(
      [:RactorNode, {
        variables: [[:LocalVariableReadNode, { name: :n }], [:LocalVariableReadNode, { name: :xs }]],
        body: [:StatementsNode, { body: [call(:+, receiver: [:LocalVariableReadNode, { name: :n }], arguments: [call(:size, receiver: [:LocalVariableReadNode, { name: :xs }])])] }]
      }],
      statement("ractor [n, xs] { n + xs.size }")
    )
    assert_equal [:RactorNode, { body: [:StatementsNode, { body: [int(1)] }] }], statement("ractor [] do\n  1\nend")
    assert_equal [:RactorNode, { variables: [[:LocalVariableReadNode, { name: :n }]], body: [:StatementsNode, { body: [int(1)] }] }], statement("ractor [\n  n,\n] { 1 }")
    # `do` after an argument without parentheses is of the call
    assert_syntax_error "expected `{`, but found `do`", "puts ractor [] do\n  1\nend"
    assert_syntax_error "expected a name, but found `1`", "ractor [1] { 2 }"
    # The list is written where there is none, so that `ractor` does not look like a call
    assert_syntax_error "expected `[`, but found `{`", "ractor { 2 }"
    assert_syntax_error "expected `[`, but found `(`", "ractor(n) { 2 }"
  end

  def test_types
    type = statement("type t = ::Shop::Order | String? | :paid | \"a\" | -1 | true | { name: String } | λ(A) [self: B] → void raises E | nil")[1][:type]
    assert_equal(
      [:Union, { types: [
        [:Name, { path: [:Shop, :Order], absolute: true }],
        [:Optional, { type: named(:String) }],
        [:Literal, { value: :paid }],
        [:Literal, { value: "a" }],
        [:Literal, { value: -1 }],
        [:Literal, { value: true }],
        [:Record, { fields: [[:RecordField, { name: :name, type: named(:String) }]] }],
        [:Function, { parameters: [named(:A)], self_type: named(:B), return_type: [:Void], raises: [named(:E)] }],
        [:Nil]
      ] }],
      type
    )
    assert_equal(
      [:Union, { types: [[:Literal, { value: :"a b" }], [:Literal, { value: :c }], [:Literal, { value: :"d-e" }]] }],
      statement("type t = :\"a b\" | :c | :'d-e'")[1][:type]
    )
    assert_syntax_error "a symbol literal type cannot have interpolation", "type t = :\"a\#{b}\" | :c"
  end

  def test_differences_of_types
    # `∖` takes the union after it away from the union before it, from the left
    assert_equal(
      [:Difference, {
        type: [:Difference, { type: [:Union, { types: [named(:A), named(:B)] }], removed: [:Union, { types: [named(:B), [:Nil]] }] }],
        removed: [:Literal, { value: :x }]
      }],
      statement("type t = A | B ∖ B | nil ∖ :x")[1][:type]
    )
    assert_equal(
      [:Name, { path: [:Array], arguments: [[:Difference, { type: named(:ty), removed: [:Union, { types: [named(:Union), named(:Bottom)] }] }]] }],
      statement("let xs = [] :: Array⟨ty \\ (Union | Bottom)⟩")[1][:value][1][:type]
    )
    assert_equal(
      [:Union, { types: [named(:A), [:Difference, { type: named(:B), removed: named(:C) }]] }],
      statement("type t = A | (B ∖ C)")[1][:type]
    )
  end

  def test_keywords_as_names
    # Keywords are method names after `.` and `def`
    assert_equal call(:type, receiver: call(:token)), statement("token.type")
    assert_equal :new, statement("def self.new → void\nend")[1][:name]
    # and the names of keyword arguments, keyword parameters, hash keys, and data fields
    assert_equal(
      [:KeywordHashNode, { elements: [[:AssocNode, { key: [:SymbolNode, { value: :type }], value: int(1) }]] }],
      statement("foo(type: 1)")[1][:arguments][0]
    )
    assert_equal [:RequiredKeywordParameterNode, { name: :type, type: named(:Symbol) }], statement("def foo(type: :: Symbol) → void\nend")[1][:parameters][1][:keywords][0]
    assert_equal(
      [[:DataFieldNode, { name: :type, type: named(:Symbol) }], [:DataFieldNode, { name: :private, type: [:Bool] }]],
      statement("data Token(type :: Symbol, private :: bool)\nend")[1][:fields]
    )
    # and the names of methods called without a receiver, with `(` after the name
    assert_equal call(:import, arguments: [call(:node), int(1)]), statement("import(node, 1)")
    assert_equal call(:lemma, arguments: [call(:node)]), statement("lemma(node)")
    assert_equal call(:puts, arguments: [call(:type, arguments: [call(:a)])]), statement("puts type(a)")
    assert_equal [:ArrayNode, { elements: [call(:fresh, arguments: [int(1)]), call(:instance)] }], statement("[fresh(1), instance()]")
    # where the keywords of statements and clauses stay keywords
    assert_equal [:CheckNode, { formula: [:Variable, { name: :x }] }], statement("check!(x)")
    assert_syntax_error "expected a constant name, but found `(`", "import (node)"
    # but not the names of variables
    assert_syntax_error "expected a name, but found `type`", "let type = 1"
    assert_syntax_error "`type:` cannot stand for `type: type` because `type` is a keyword", "foo(type:)"
  end

  def test_comments
    result = parse("# a\nfoo # b\n")
    assert_equal ["# a", "# b"], result.comments.map(&:text)
  end

  def test_locations
    node = parse("let x = foo(1)\n").program.statements.body[0]
    assert_equal "let x = foo(1)", node.location.text
    assert_equal "foo(1)", node.value.location.text
    assert_equal "foo", node.value.name_location.text
  end

  # The tokens around the types, which the Ruby output erases
  def test_token_locations
    node = parse("def map⟨U⟩(a :: A, b = 1 :: B, *c :: C, d: :: D, e: 2 :: E, **f :: F, escaping &g :: G) → U\n  raises E, F\n  raises G\n  xs.map::<Integer> { |x :: (A | B)| x }\nend\n").program.statements.body[0]
    assert_equal "⟨U⟩", node.type_parameters_location.text
    assert_equal "raises E, F\n  raises G", node.contract_location.text
    parameters = node.parameters
    assert_equal ["a", "b", "c", "d:", "e:", "f", "g"], (parameters.requireds + parameters.optionals + [parameters.rest] + parameters.keywords + [parameters.keyword_rest, parameters.block]).map { |parameter| parameter.name_location.text }
    assert_equal ["*", "**", "&"], [parameters.rest, parameters.keyword_rest, parameters.block].map { |parameter| parameter.operator_location.text }
    call = node.body.body[0]
    assert_equal "::<Integer>", call.type_arguments_location.text
    assert_equal "(A | B)", call.block.parameters.requireds[0].type.location.text

    assert_equal "<T, U>", parse("class Box<T, U>\nend\n").program.statements.body[0].type_parameters_location.text
    assert_equal "⟨T⟩", parse("data Box⟨T⟩(value :: T)\n  private new\nend\n").program.statements.body[0].type_parameters_location.text
    assert_equal "private new", parse("data Box⟨T⟩(value :: T)\n  private new\nend\n").program.statements.body[0].new_visibility_location.text
    assert_nil parse("class Box\nend\n").program.statements.body[0].type_parameters_location
  end

  def test_multiline_type_alias
    union = [:Union, { types: [named(:A), named(:B), named(:C)] }]
    assert_equal union, statement("type t =\n  A\n  | B\n  | C")[1][:type]
    assert_equal union, statement("type t = A\n  | B\n\n  | C")[1][:type]
    assert_equal [[:TypeAliasNode, { name: :t, type: named(:A) }], lvar(:x)], statements("type t =\n  A\n\nlet x = 1\nx").values_at(0, 2)
  end

  # A method without body ends before the newlines and the comments after it
  def test_bodyless_method_location
    body = parse("extern\n  class A\n    def a → void\n\n    # b\n    def b → void\n      raises E\n\n  end\nend\n").program.statements.body[0].statements.body[0].body.body
    assert_equal ["def a → void", "def b → void\n      raises E"], body.map { |node| node.location.text }
  end

  def test_unary_operator_methods
    assert_equal [:-@, :+@, :-], statements("class A\n  def -@ → A\n  end\n  def +@ → A\n  end\n  def -(x :: A) → A\n  end\nend")[0][1][:body][1][:body].map { |method| method[1][:name] }
  end

  def test_extern_data
    node = statement("extern\n  data Point(x :: Integer)\n    def self.origin → Point\n\n    # The sum\n    def sum → Integer\n  end\nend")
    assert_equal [:origin, :sum], node[1][:statements][1][:body][0][1][:body][1][:body].map { |method| method[1][:name] }
  end

  def test_unsupported_ruby
    assert_syntax_error "`alias` is not supported", "alias foo bar"
    assert_syntax_error "`defined?` is not supported", "defined?(x)"
    assert_syntax_error "`for` is not supported; use `each`", "for x in xs\nend"
    assert_syntax_error "`retry` is not supported", "retry"
    assert_syntax_error "`class << self` is not supported; use `def self.name`", "class << self\nend"
    assert_syntax_error "`class A::B` is not supported; nest the declarations", "class A::B\nend"
    assert_syntax_error "only `def self.name` can define a singleton method", "def obj.foo\nend"
    assert_syntax_error "`super` without arguments is not supported; pass the arguments explicitly", "def foo\n  super\nend"
    assert_syntax_error "argument forwarding (`...`) is not supported", "def foo(...)\nend"
    assert_syntax_error "anonymous parameters are not supported", "def foo(*)\nend"
    assert_syntax_error "an implicit rest (`a, = x`) is not supported", "a, = x"
    assert_syntax_error "an anonymous `*` is not supported; name the variable", "a, * = x"
    assert_syntax_error "only local variables can be assigned in a multiple assignment", "@a, @b = 1, 2"
    assert_syntax_error "a trailing comma in block parameters is not supported; write `|a, _|`", "xs.each { |a,| a }"
    assert_syntax_error "`begin ... end while` is not supported", "begin\n  x\nend while y"
    assert_syntax_error "pattern matching is not supported", "case x\nin Integer then 1\nend"
    assert_syntax_error "`return` with more than one value is not supported; use an array", "def foo\n  return a, b\nend"
    assert_syntax_error "`__FILE__` is not supported", "__FILE__"
    assert_syntax_error "`private` must be followed by a declaration, such as `private def`", "class Foo\n  private\nend"
    assert_syntax_error "write the parameters in parentheses", "def foo x\nend"
    assert_syntax_error(
      "the superclass must be a class name, such as `Base` or `Box⟨Integer⟩`; use `data` instead of `Struct.new`",
      "class Foo < Struct.new(:a)\nend"
    )
  end

  def test_not_supported_yet
    assert_syntax_error "`axiom` is not supported yet", "class A\n  axiom size_is_one\nend"
  end

  def test_refinements
    assert_equal(
      [:Refinement, { name: :n, type: named(:Integer), formula: compare(spec_var(:n), :"≥", spec_int(0)) }],
      statement("type cents = { n :: Integer where n ≥ 0 }")[1][:type]
    )
    assert_equal(
      [:Refinement, { name: :@balance, type: named(:Integer), formula: compare(spec_ivar(:@balance), :"≥", spec_int(0)) }],
      statement("class A\n  var @balance :: Integer where @balance ≥ 0\nend")[1][:body][1][:body][0][1][:type]
    )
    assert_equal(
      [
        [:DataFieldNode, { name: :price, type: [:Refinement, { name: :price, type: named(:Integer), formula: compare(spec_var(:price), :"≥", spec_int(0)) }] }],
        [:DataFieldNode, { name: :name, type: named(:String) }]
      ],
      statement("data Item(price :: Integer where price ≥ 0, name :: String)\nend")[1][:fields]
    )
    assert_syntax_error "expected `where` and the condition of the value, but found `}`", "type t = { n :: Integer }"
    assert_equal(
      [:Name, { path: [:Array], arguments: [named(:Symbol)], ownership: :frozen }],
      statement("type names = frozen Array⟨Symbol⟩")[1][:type]
    )
  end

  def spec_var(name)
    [:Variable, { name: name }]
  end

  def spec_ivar(name)
    [:InstanceVariable, { name: name }]
  end

  def spec_int(value)
    [:Literal, { value: value }]
  end

  def compare(left, operator, right)
    [:Comparison, { operands: [left, right], operators: [operator] }]
  end

  def binary(operator, left, right)
    [:Binary, { operator: operator, left: left, right: right }]
  end

  # The formula of `assert`
  def formula(text)
    statement("assert #{text}")[1][:formula]
  end

  # `decreases trusted` of a method or of a loop says that it ends, which is not proved: a measure and a lemma are
  # proved to end
  def test_decreases_trusted
    assert_equal(
      [[:DecreasesNode, { trusted: true }], [:EnsuresNode, { formula: compare([:Result], :>, spec_int(0)) }]],
      statement("def parse → Integer\n  decreases trusted\n  ensures result > 0\n  parse\nend")[1][:contract]
    )
    assert_equal(
      [[:InvariantNode, { formula: compare(spec_var(:i), :"≥", spec_int(0)) }], [:DecreasesNode, { trusted: true }]],
      statement("var i = 3\nwhile i > 0\n  invariant i ≥ 0\n  decreases trusted\n  i -= 1\nend")[1][:contract]
    )
    assert_syntax_error(
      "a measure that calls itself is proved to end, as one that does not could say what is false: `decreases trusted` is of methods and loops",
      "measure count(n :: Integer) → Integer ≜ count(n - 1)\n  decreases trusted"
    )
    assert_syntax_error(
      "a lemma that calls itself is proved to end, as one that does not could prove what is false: `decreases trusted` is of methods and loops",
      "lemma same: ∀ n :: Integer. n = n\n  decreases trusted\nend"
    )
  end

  def test_method_contract
    assert_equal(
      [
        [:RequiresNode, { formula: binary(:"∧", compare(spec_var(:amount), :>, spec_int(0)), compare(spec_var(:amount), :"≤", spec_ivar(:@balance))) }],
        [:ModifiesNode, { targets: [spec_ivar(:@balance), [:InstanceVariable, { receiver: spec_var(:from), name: :@balance }], spec_var(:xs)] }],
        [:RaisesNode, { types: [named(:InsufficientFunds)], formula: compare([:Post, { subject: spec_ivar(:@balance) }], :"=", spec_ivar(:@balance)) }],
        [:EnsuresNode, { formula: compare([:Result], :"=", [:Post, { subject: spec_ivar(:@balance) }]) }],
        [:DecreasesNode, { terms: [spec_ivar(:@balance), spec_int(1)] }]
      ],
      statement(<<~PARFE)[1][:contract]
        def withdraw(amount :: Integer) → Integer
          requires amount > 0 ∧ amount ≤ @balance
          modifies @balance, from.@balance, xs
          raises   InsufficientFunds ensures @balance′ = @balance
          ensures  result = @balance′
          decreases @balance, 1

          @balance -= amount
        end
      PARFE
    )

    # `∀` with the variables and their types, as those of a lemma, begins a postcondition, whose formula is the
    # rest. A `∀` of the elements of a sequence is of the formula.
    assert_equal(
      [
        [:EnsuresNode, {
          formula: binary(:"⇒", [:Call, { name: :within, arguments: [[:Self], spec_var(:u)] }], [:Call, { name: :within, arguments: [[:Result], spec_var(:u)] }]),
          variables: [
            [:LemmaParameterNode, { name: :u, type: named(:Span) }],
            [:LemmaParameterNode, { name: :v, type: named(:Span) }],
            [:LemmaParameterNode, { name: :n, type: named(:Integer) }]
          ]
        }],
        [:EnsuresNode, {
          formula: [:Quantifier, {
            kind: :forall, binders: [[:Binder, { name: :x, type: named(:Integer), domain: spec_var(:xs) }]], body: compare(spec_var(:x), :>, spec_int(0))
          }]
        }]
      ],
      statement(<<~PARFE)[1][:contract]
        def join(other :: Span) → Span
          ensures ∀ u, v :: Span, n :: Integer. within(self, u) ⇒ within(result, u)
          ensures ∀ x :: Integer ∈ xs. x > 0
          self
        end
      PARFE
    )
    universal = "expected `∈`: a variable of every value of its type is one of a lemma, or of a postcondition that begins with it, `ensures ∀ u :: T. φ`"
    assert_syntax_error universal, "def f → Integer\n  requires ∀ u :: Integer. u = u\n  1\nend"
    assert_syntax_error universal, "def f → Integer\n  ensures result > 0 ∧ ∀ u :: Integer. u = u\n  1\nend"
    assert_syntax_error universal, "def f → Integer\n  ensures ∀ u :: Integer. ∀ v :: Integer. u = v\n  1\nend"
    assert_syntax_error universal, "def f → Integer\n  raises Failed ensures ∀ u :: Integer. u = u\n  1\nend"
    assert_syntax_error "expected `∈`, but found `.`", "def f → Integer\n  ensures ∀ u. u = u\n  1\nend"

    # A method without body ends at its last clause
    node = parse("abstract def foo → Integer?
  ensures result ≠ nil

def bar → void
end
").program.statements.body
    assert_equal ["abstract def foo → Integer?
  ensures result ≠ nil", "def bar → void
end"], node.map { |statement| statement.location.text }
    assert_equal "ensures result ≠ nil", node[0].contract_location.text

    # A formula continues in the next line after an operator
    assert_equal(
      [[:EnsuresNode, { formula: binary(:"⇔", [:Result], compare(spec_var(:x), :"≠", [:Nil])) }]],
      statement("def foo(x :: Integer?) → bool
  ensures result ⇔
    x ≠ nil
  x != nil
end")[1][:contract]
    )
  end

  def test_ownership
    assert_equal(
      [:InstanceVariableDeclarationNode, { kind: :let, name: :@classes, type: named(:Hash, arguments: [named(:Symbol), [:Name, { path: [:ClassDefinition], ownership: :own }]]) }],
      statement("let @classes :: Hash⟨Symbol, own ClassDefinition⟩")
    )
    assert_equal [:Optional, { type: [:Name, { path: [:Counter], ownership: :view }] }], statement("def first → view Counter?\nend")[1][:return_type]
    assert_equal [:Name, { path: [:Counter], ownership: :unique }], statement("def take → unique Counter\nend")[1][:return_type]
    assert_equal(
      [[:ModifiesNode, { targets: [[:InstanceVariable, { receiver: spec_ivar(:@cart), name: :@state }]] }]],
      statement("def order → void\n  modifies @cart.@state\nend")[1][:contract]
    )
    assert_equal(
      [[:ModifiesNode, { targets: [[:Self], spec_ivar(:@state)] }]],
      statement("def reset → void\n  modifies self, @state\nend")[1][:contract]
    )
    assert_syntax_error "expected an instance variable, a name, or `self`, but found `1`", "def reset → void\n  modifies 1\nend"
    assert_syntax_error "a method is not marked `pure`: one without `modifies` changes nothing, so write `def`", "pure def count → Integer\nend"
    assert_syntax_error "a method is not marked `pure`: one without `modifies` changes nothing, so write `def`", "private final pure def count → Integer\nend"
  end

  def test_untracked
    assert_equal(
      [:InstanceVariableDeclarationNode, { kind: :var, name: :@total, type: [:Optional, { type: named(:Integer) }], untracked: true }],
      statement("untracked var @total :: Integer?")
    )
    assert_equal(
      [:InstanceVariableDeclarationNode, { kind: :let, name: :@rows, type: [:Name, { path: [:Array], arguments: [named(:Integer)], ownership: :own }], untracked: true }],
      statement("untracked let @rows :: own Array⟨Integer⟩")
    )
    # `untracked` is a name elsewhere
    assert_equal :LocalVariableWriteNode, statement("untracked = 1")[0]
    assert_syntax_error "`untracked` is of an instance variable, as `untracked var @cache :: Integer?`", "untracked var total = 1"
    assert_syntax_error(
      "a method is not marked `trusted`: write the instance variables that it changes, and that no contract reads, as `untracked`, as `untracked var @cache :: Integer?`",
      "private trusted def count → Integer\nend"
    )
  end

  def test_loop_contract
    assert_equal(
      [:WhileNode, {
        predicate: call(:>, receiver: lvar(:i), arguments: [int(0)]),
        contract: [
          [:InvariantNode, { formula: compare(spec_var(:i), :"≥", spec_int(0)) }],
          [:DecreasesNode, { terms: [spec_var(:i)] }]
        ],
        statements: [:StatementsNode, { body: [[:OperatorWriteNode, { target: [:LocalVariableTargetNode, { name: :i }], operator: :-, value: int(1) }]] }]
      }],
      statement("var i = 3
while i > 0
  invariant i ≥ 0
  decreases i
  i -= 1
end")
    )
  end

  def test_model
    assert_equal(
      [:ClassNode, { name: :Cart, body: [:StatementsNode, { body: [
        [:ModelNode, { name: :items, type: named(:Array, arguments: [named(:String)]) }],
        [:ModelValueNode, { name: :items, variable: :@items }],
        [:ModelValueNode, { name: :keys, variable: :@values, member: :keys }]
      ] }] }],
      statement("class Cart
  model items :: Array⟨String⟩
  model items = @items
  model keys = @values->keys
end")
    )
    assert_equal(
      [:ModifiesNode, { targets: [spec_var(:items), [:Call, { receiver: spec_var(:cart), name: :state, model: true }]] }],
      statement("def move(cart :: Cart) → void
  modifies items, cart->state
end")[1][:contract][0]
    )
    assert_syntax_error("expected the name of a model, but found `(`", "def f(xs :: Array⟨Integer⟩) → void\n  requires xs->(elements) = []\nend")
  end

  def test_measure
    assert_equal(
      [:MeasureNode, {
        name: :signed,
        parameters: [[:MeasureParameterNode, { name: :entry, type: named(:Entry) }], [:MeasureParameterNode, { name: :sign, type: named(:Integer) }]],
        return_type: named(:Integer),
        body: [:If, {
          condition: compare(spec_var(:sign), :>, spec_int(0)),
          then_branch: [:Call, { receiver: spec_var(:entry), name: :amount }],
          else_branch: spec_int(0)
        }]
      }],
      statement("measure signed(entry :: Entry, sign :: Integer) → Integer ≜
  if sign > 0 then entry.amount else 0")
    )
    assert_equal(
      [:MeasureNode, { name: :limit, return_type: named(:Integer), body: spec_int(100) }],
      statement("module Shop
  measure limit → Integer ≜ 100
end")[1][:body][1][:body][0]
    )
    assert_equal(
      [:ImportNode, { namespace: [:ConstantReadNode, { name: :Shop }], names: [
        [:ImportedNameNode, { name: :Cart }], [:ImportedNameNode, { name: :limit, alias_name: :most }]
      ] }],
      statement("import Shop::{Cart, limit as most}")
    )
    assert_equal(
      [:MeasureNode, {
        name: :count,
        parameters: [[:MeasureParameterNode, { name: :n, type: named(:Integer) }]],
        return_type: named(:Integer),
        body: [:Call, { name: :count, arguments: [[:Binary, { left: spec_var(:n), operator: :-, right: spec_int(1) }]] }],
        decreases: [:DecreasesNode, { terms: [spec_var(:n), spec_int(0)] }]
      }],
      statement("measure count(n :: Integer) → Integer ≜ count(n - 1)\n  # Smaller\n\n  decreases n, 0")
    )
    assert_syntax_error "expected `→` and the type of the measure, but found `≜`", "measure limit ≜ 100"
    assert_syntax_error "expected `::` and the type of the parameter, but found `)`", "measure twice(x) → Integer ≜ x"
  end

  def test_least_predicate
    assert_equal(
      [:MeasureNode, {
        name: :means,
        parameters: [[:MeasureParameterNode, { name: :n, type: named(:Symbol) }], [:MeasureParameterNode, { name: :t, type: named(:Symbol) }]],
        return_type: [:Bool],
        rules: [
          [:RuleNode, {
            premises: binary(:"∈", spec_var(:n), spec_var(:declared)),
            conclusion: [:Call, { name: :means, arguments: [spec_var(:n), spec_var(:n)] }]
          }],
          [:RuleNode, {
            premises: binary(:"∧", [:Call, { name: :means, arguments: [spec_var(:n), spec_var(:t)] }], compare(spec_var(:n), :"≠", spec_var(:t))),
            conclusion: [:Call, { name: :means, arguments: [spec_var(:n), spec_var(:t)] }]
          }],
          [:RuleNode, { conclusion: [:Call, { name: :means, arguments: [[:Literal, { value: :a }], [:Literal, { value: :a }]] }] }]
        ]
      }],
      statement("least predicate means(n :: Symbol, t :: Symbol)
  # Declared
  | n ∈ declared ⟹ means(n, n)

  | means(n, t) ∧
    n ≠ t ⟹ means(n, t)
  | means(:a, :a)")
    )
    # `∃` with a type is of every value of it, up to `⟹`
    assert_equal(
      [:MeasureNode, {
        name: :above,
        parameters: [[:MeasureParameterNode, { name: :x, type: named(:Symbol) }], [:MeasureParameterNode, { name: :z, type: named(:Symbol) }]],
        return_type: [:Bool],
        rules: [
          [:RuleNode, {
            premises: [:Quantifier, {
              kind: :exists,
              binders: [
                [:Binder, { name: :y, domain: [:Every, { type: named(:Symbol) }] }],
                [:Binder, { name: :w, domain: [:Every, { type: named(:Symbol) }] }],
                [:Binder, { name: :n, domain: [:Every, { type: named(:Integer) }] }]
              ],
              body: binary(:"∧", [:Call, { name: :above, arguments: [spec_var(:x), spec_var(:y)] }], [:Call, { name: :parent, arguments: [spec_var(:y), spec_var(:z)] }])
            }],
            conclusion: [:Call, { name: :above, arguments: [spec_var(:x), spec_var(:z)] }]
          }]
        ]
      }],
      statement("least predicate above(x :: Symbol, z :: Symbol)
  | ∃ y, w :: Symbol, n :: Integer. above(x, y) ∧
      parent(y, z) ⟹ above(x, z)")
    )
    assert_syntax_error "expected `::` and the type of the variables, but found `∈`", "least predicate p(n :: Integer)\n  | ∃ y, z ∈ s. y > z ⟹ p(n)"
    assert_syntax_error(
      "expected `.` and a space after the variables, but found `∈`", "least predicate p(n :: Integer)\n  | ∃ y, z :: Integer ∈ s. y > z ⟹ p(n)"
    )
    assert_syntax_error "expected `∈`, or `.` and a space, but found `y`", "least predicate p(n :: Integer)\n  | ∃ y :: Integer y > n ⟹ p(n)"
    # `least` is a name elsewhere
    assert_equal(
      [:StatementsNode, { body: [[:LocalVariableWriteNode, { name: :least, value: [:IntegerNode, { value: 1 }] }], [:LocalVariableReadNode, { name: :least }]] }],
      statement("def f(least :: Integer) → Integer\n  least = 1\n  least\nend")[1][:body]
    )
    message = "the conclusion of a rule of `p` is a call of it, after `⟹`: `| premises ⟹ p(…)`"
    assert_syntax_error message, "least predicate p(n :: Integer)\n  | q(n)"
    assert_syntax_error message, "least predicate p(n :: Integer)\n  | n > 0 ⟹ p(n).x"
    message = "a least predicate has its rules in the lines after it, each after `|`, as `| premises ⟹ p(…)`"
    assert_syntax_error message, "least predicate p(n :: Integer)\n"
    assert_syntax_error message, "least predicate p(n :: Integer)\n  || p(0)"
    assert_syntax_error "a least predicate is a formula, of `bool`, without `→` and a type", "least predicate p(n :: Integer) → bool\n  | p(0)"
    assert_syntax_error "unexpected `⟹`", "def f → void\n  assert n > 0 ⟹ true\nend"
  end

  def test_least_function
    assert_equal(
      [:MeasureNode, {
        name: :means,
        parameters: [[:MeasureParameterNode, { name: :n, type: named(:Symbol) }]],
        return_type: [:Optional, { type: named(:Symbol) }],
        rules: [
          [:RuleNode, {
            premises: binary(:"∈", spec_var(:n), spec_var(:declared)),
            conclusion: [:Call, { name: :means, arguments: [spec_var(:n)] }],
            value: spec_var(:n)
          }],
          [:RuleNode, {
            conclusion: [:Call, { name: :means, arguments: [[:Literal, { value: :a }]] }],
            value: [:Call, { name: :means, arguments: [[:Literal, { value: :b }]] }]
          }]
        ]
      }],
      statement("least function means(n :: Symbol) → Symbol?
  | n ∈ declared ⟹ means(n) = n
  | means(:a) = means(:b)")
    )
    message = "the conclusion of a rule of `f` is its value of the arguments, after `⟹`: `| premises ⟹ f(…) = value`"
    assert_syntax_error message, "least function f(n :: Integer) → Integer?\n  | n > 0 ⟹ f(n)"
    assert_syntax_error message, "least function f(n :: Integer) → Integer?\n  | g(n) = 1"
    assert_syntax_error message, "least function f(n :: Integer) → Integer?\n  | f(n) ≤ 1"
    assert_syntax_error "expected `→` and the type of the least function, as `f(…) → Symbol?`, but found newline", "least function f(n :: Integer)\n  | f(n) = 1"
    assert_syntax_error "a least function has its rules in the lines after it, each after `|`, as `| premises ⟹ f(…) = value`", "least function f(n :: Integer) → Integer?\n"
  end

  def test_lemma
    assert_equal(
      [:LemmaNode, {
        name: :total,
        parameters: [
          [:LemmaParameterNode, { name: :s, type: named(:seq, arguments: [named(:Integer)]) }],
          [:LemmaParameterNode, { name: :n, type: [:Refinement, { name: :n, type: named(:Integer), formula: compare(spec_var(:n), :"≥", spec_int(0)) }] }]
        ],
        statement: binary(:"⇒", compare(spec_var(:n), :>, spec_int(0)), compare(spec_var(:n), :"≥", spec_int(0))),
        decreases: [:DecreasesNode, { terms: [spec_var(:n)] }],
        body: [
          [:AssertNode, { formula: compare(spec_var(:n), :>, spec_int(0)) }],
          [:ProofIfNode, {
            condition: compare(spec_var(:n), :>, spec_int(1)),
            then_body: [[:AssertNode, {
              formula: compare(spec_var(:n), :"≥", spec_int(1)),
              lemma: [:Call, { name: :total, arguments: [spec_var(:s), binary(:-, spec_var(:n), spec_int(1))] }]
            }]],
            else_body: [[:ProofIfNode, {
              condition: compare(spec_var(:n), :"=", spec_int(1)),
              else_body: [[:AssertNode, { formula: [:Literal, { value: true }], lemma: [:Call, { name: :total, arguments: [spec_var(:s), spec_int(0)] }] }]]
            }]]
          }]
        ]
      }],
      statement("lemma total: ∀ s :: seq⟨Integer⟩, n :: Integer where n ≥ 0.
  n > 0 ⇒ n ≥ 0
  decreases n
  assert n > 0
  if n > 1 then
    assert n ≥ 1 by total(s, n - 1)
  elsif n = 1
  else
    assert true by total(s, 0)
  end
end")
    )
    # `assert φ by` a call is a statement of a method too, and `by(n)` is a call of `by`
    assert_equal(
      [
        [:AssertNode, { formula: compare(spec_var(:n), :"≥", spec_int(0)), lemma: [:Call, { name: :total, arguments: [spec_var(:n)] }] }],
        call(:by, arguments: [lvar(:n)])
      ],
      statement("def f(n :: Integer) → void\n  assert n ≥ 0 by total(n)\n  by(n)\nend")[1][:body][1][:body]
    )
    # `by` can begin the next line of a long `assert`
    assert_equal(
      [[:AssertNode, { formula: compare(spec_var(:n), :"≥", spec_int(0)), lemma: [:Call, { name: :total, arguments: [spec_var(:n)] }] }]],
      statement("lemma other(n)\n  assert n ≥ 0\n    by total(n)\nend")[1][:body]
    )
    assert_equal(
      [
        [:AssertNode, { formula: compare(spec_var(:n), :"≥", spec_int(0)), lemma: [:Call, { name: :total, arguments: [spec_var(:n)] }] }],
        call(:puts, arguments: [lvar(:n)])
      ],
      statement("def f(n :: Integer) → void\n  assert n ≥ 0\n    by total(n)\n  puts n\nend")[1][:body][1][:body]
    )
    # A lemma is used by `assert`, which says what it shows
    message = "`by` is written after `assert φ`, of what the lemma shows here, as `assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)`"
    assert_syntax_error message, "def f(n :: Integer) → void\n  by total(n)\nend"
    assert_syntax_error message, "lemma total(n)\n  by total(n - 1)\nend"
    assert_syntax_error "`by` takes a call of a lemma, as `assert φ by total_append(s, t)`", "def f(n :: Integer) → void\n  assert n ≥ 0 by total(n).size\nend"
    assert_syntax_error "`check!` runs its formula, and a lemma is used by `assert`", "def f(n :: Integer) → void\n  check! n ≥ 0 by total(n)\nend"
    # A specification states a lemma, without its proof and `end`
    stated = ::Parfe::Parser.parse(::Parfe::Source.from_string("lemma total: ∀ n :: Integer. n ≥ 0

lemma other:
  1 > 0", name: "sums.parfe"), specification: true).program.statements.body.map { |node| dump(node) }
    assert_equal(
      [
        [:LemmaNode, {
          name: :total, parameters: [[:LemmaParameterNode, { name: :n, type: named(:Integer) }]],
          statement: compare(spec_var(:n), :"≥", spec_int(0))
        }],
        [:LemmaNode, { name: :other, statement: compare(spec_int(1), :>, spec_int(0)) }]
      ],
      stated
    )
    # The variables before a type are of it, and the lines of the variables break after `,`
    integers = [:a, :b, :c].map { |name| [:LemmaParameterNode, { name: name, type: named(:Integer) }] }
    symbol = [:LemmaParameterNode, { name: :k, type: named(:Symbol) }]
    assert_equal(
      [:LemmaNode, { name: :other, parameters: integers.first(2) + [symbol, integers[2]], statement: compare(spec_var(:a), :"=", spec_var(:b)) }],
      statement("lemma other: ∀ a,\n    b :: Integer, k :: Symbol,\n    c :: Integer.\n  a = b\nend")
    )
    # The proof of a lemma of a specification has the names of its variables
    assert_equal(
      [:LemmaNode, { name: :other, parameters: [[:LemmaParameterNode, { name: :a }], [:LemmaParameterNode, { name: :b }]], decreases: [:DecreasesNode, { terms: [spec_var(:a)] }] }],
      statement("lemma other(a, b)\n  decreases a\nend")
    )
    form = "a lemma is stated with `∀` and its variables: `lemma total: ∀ n :: Integer. φ ⇒ ψ`, which requires `φ`"
    assert_syntax_error "the proof of a lemma has the names of its variables only, and #{form}", "lemma total(n :: Integer)\nend"
    assert_syntax_error form, "lemma total(n)\n  requires n ≥ 0\nend"
    assert_syntax_error form, "lemma total: ∀ n :: Integer. n = n\n  ensures n ≥ 0\nend"
    error = assert_raises(::Parfe::SyntaxError) { ::Parfe::Parser.parse(::Parfe::Source.from_string("lemma total(n)", name: "sums.parfe"), specification: true) }
    assert_equal form, error.message
    assert_syntax_error "a lemma has one `decreases`", "lemma total: ∀ n :: Integer. n = n\n  decreases n\n  decreases n\nend"
    assert_syntax_error "a lemma changes nothing and raises nothing: it has its statement and `decreases`", "lemma total: ∀ n :: Integer. n = n\n  modifies n\nend"
    domain = "a variable of a lemma is of every value of its type: write what else holds of it on the left of `⇒`, as `∀ x :: Integer. x ∈ s ⇒ φ`"
    assert_syntax_error domain, "lemma total: ∀ n ∈ 0...3. n ≥ 0\nend"
    assert_syntax_error domain, "lemma total: ∀ n :: Integer ∈ 0...3. n ≥ 0\nend"
    assert_syntax_error "expected `::` and the type of the variable, but found `.`", "lemma total: ∀ n. n = n\nend"
    assert_syntax_error "expected `.` and a space after the variables, but found newline", "lemma total: ∀ n :: Integer\n  n = n\nend"
    assert_syntax_error(
      "`where` is of one variable, and this type is of 2: write the type of each, or the condition on the left of `⇒`",
      "lemma total: ∀ n, m :: Integer where m ≥ 0. n = m\nend"
    )
    assert_syntax_error "expected the name of the lemma, but found `result:`", "lemma result: 1 = 1\nend"
    # `let` names a term in a proof
    assert_equal(
      [
        [:ProofLetNode, { name: :m, value: binary(:-, spec_var(:n), spec_int(1)) }],
        [:AssertNode, { formula: compare(spec_var(:m), :"≥", spec_int(0)), lemma: [:Call, { name: :total, arguments: [spec_var(:m)] }] }]
      ],
      statement("lemma other(n)\n  let m =\n    n - 1\n  assert m ≥ 0 by total(m)\nend")[1][:body]
    )
    # `let` with a type names a value that a formula holds of
    assert_equal(
      [[:ProofWitnessNode, { name: :y, type: named(:Symbol), formula: [:Call, { name: :above, arguments: [spec_var(:x), spec_var(:y)] }] }]],
      statement("lemma other(x)\n  let y :: Symbol where\n    above(x, y)\nend")[1][:body]
    )
    assert_syntax_error "expected `where` and what holds of `y`, but found `=`", "lemma other(x)\n  let y :: Symbol = x\nend"
    # `show` ends a proof, with a lemma or without, and is a name elsewhere
    assert_equal(
      [[:ShowNode, { formula: compare(spec_var(:n), :"≥", spec_int(0)), lemma: [:Call, { name: :total, arguments: [spec_var(:n)] }] }]],
      statement("lemma other(n)\n  show n ≥ 0\n    by total(n)\nend")[1][:body]
    )
    assert_equal call(:show, arguments: [lvar(:n)]), statement("def f(n :: Integer) → void\n  show(n)\nend")[1][:body][1][:body][0]
    # `case` has a pattern in each `when`
    assert_equal(
      [[:ProofCaseNode, {
        subject: spec_var(:s),
        clauses: [
          [:ProofWhenNode, { pattern: [:Sequence], body: [[:ShowNode, { formula: compare(spec_int(0), :"=", spec_int(0)) }]] }],
          [:ProofWhenNode, {
            pattern: binary(:+, spec_var(:rest), [:Sequence, { elements: [spec_var(:last)] }]),
            body: [[:AssertNode, { formula: compare(spec_int(1), :"=", spec_int(1)) }], [:ShowNode, { formula: compare(spec_int(2), :"=", spec_int(2)) }]]
          }],
          [:ProofWhenNode, { pattern: spec_var(:other) }]
        ]
      }]],
      statement("lemma other(s)\n  case s\n\n  when []\n    show 0 = 0\n  when rest + [last] then\n    assert 1 = 1\n    show 2 = 2\n  when other\n  end\nend")[1][:body]
    )
    assert_syntax_error "expected `when`, but found `end`", "lemma total(n)\n  case n\n  end\nend"
    assert_syntax_error(
      "`case` of a proof has a `when` for each shape of the value, and no `else`: `when other` names any value",
      "lemma total(n)\n  case n\n  when 0\n    show n = 0\n  else\n    show n = n\n  end\nend"
    )
    assert_syntax_error "the proof of a lemma is written with `assert`, `let`, `if`, `case`, and `show`", "lemma total(n)\n  n + 1\nend"
    assert_syntax_error "`by` takes a call of a lemma, as `assert φ by total_append(s, t)`", "lemma total(n)\n  assert n = n by foo(1).bar\nend"
    assert_syntax_error "expected a newline after the lemma, but found `ensures`", "lemma total: ∀ n :: Integer. n = n ensures n > 0\nend"
  end

  def test_raises_when
    assert_equal(
      [
        [:ModifiesNode, { targets: [spec_var(:entries)] }],
        [:RaisesNode, { types: [named(:Overdraft)], condition: compare(spec_var(:amount), :>, spec_var(:balance)) }],
        [:EnsuresNode, { formula: compare([:Post, { subject: spec_var(:entries) }], :"=", spec_var(:entries)) }]
      ],
      statement("def withdraw(amount :: Integer) → void
  modifies entries
  raises   Overdraft when amount > balance
  ensures  entries′ = entries
end")[1][:contract]
    )
    assert_equal(
      [
        [:RaisesNode, {
          types: [named(:Overdraft), named(:Closed)],
          condition: [:Binary, { operator: :"∧", left: compare(spec_var(:amount), :>, spec_var(:balance)), right: spec_var(:closed) }]
        }],
        [:RaisesNode, { types: [named(:Other)] }],
        [:RaisesNode, { types: [named(:Third)], formula: compare([:Post, { subject: spec_var(:balance) }], :"=", spec_var(:balance)) }]
      ],
      statement("def withdraw(amount :: Integer) → void
  raises Overdraft, Closed when amount > balance ∧
    closed
  raises Other
  raises Third ensures balance′ = balance
end")[1][:contract]
    )
    assert_syntax_error(
      "a method changes nothing where it raises by `raises … when`: write what it changes as `raises … ensures`",
      "def withdraw(amount :: Integer) → void
  raises Overdraft when amount > balance ensures balance′ = balance
end"
    )
    assert_syntax_error "expected a formula, but found newline", "def withdraw(amount :: Integer) → void
  raises Overdraft when
end"
  end

  # A value of a `model data` is written as a call of a measure is, and with its type arguments as that of a `data` is
  def test_model_data_value
    assert_equal(
      [:LemmaNode, { name: :l, statement: compare(
        [:Call, { name: :unit, arguments: [spec_int(1)] }],
        :"=",
        [:Call, { receiver: [:Data, { type: named(:pair, arguments: [named(:Integer), named(:Symbol)]), arguments: [spec_int(1), [:Literal, { value: :x }]] }], name: :left }]
      ) }],
      statement("lemma l: unit(1) = pair⟨Integer, Symbol⟩(1, :x).left\nend")
    )
    assert_equal(
      [:LemmaNode, { name: :l, statement: compare(
        [:Data, { type: named(:Shop, :unit), arguments: [spec_int(1)] }], :"=", [:Data, { type: named(:Shop, :unit), arguments: [spec_int(1)] }]
      ) }],
      statement("lemma l: Shop::unit(1) = Shop::unit(1)\nend")
    )
    assert_syntax_error "a type in a formula is a `model data` with its fields, as `pair⟨Integer⟩(…)`", "lemma l: pair⟨Integer⟩ = 1"
  end

  def test_data_value
    assert_equal(
      [:EnsuresNode, { formula: compare(
        [:Post, { subject: spec_var(:entries) }],
        :"=",
        [:Binary, { operator: :+, left: spec_var(:entries), right: [:Sequence, { elements: [
          [:Data, { type: named(:Entry), arguments: [[:Literal, { value: :deposit }], spec_var(:amount)] }]
        ] }] }]
      ) }],
      statement("def deposit(amount :: Integer) → void
  ensures entries′ = entries + [Entry(:deposit, amount)]
end")[1][:contract][0]
    )
    # The name is written as a type is, and a value is read as any other
    assert_equal(
      [:EnsuresNode, { formula: compare(
        [:Result],
        :"=",
        [:Call, {
          receiver: [:Data, {
            type: named(:Ledger, :Pair, arguments: [named(:Integer), named(:Symbol)]), arguments: [spec_int(1), [:Literal, { value: :x }]]
          }],
          name: :left
        }]
      ) }],
      statement("def left → Integer
  ensures result = Ledger::Pair⟨Integer, Symbol⟩(
    1,
    :x
  ).left
end")[1][:contract][0]
    )
    assert_equal(
      [:RequiresNode, { formula: compare(spec_var(:unit), :"=", [:Data, { type: [:Name, { path: [:Unit], absolute: true }] }]) }],
      statement("def take(unit :: Unit) → void
  requires unit = ::Unit()
end")[1][:contract][0]
    )
    assert_syntax_error "a constant in a formula is a `data` with its fields, as `LIMIT(…)`, or a class whose method is called, as `LIMIT.name(…)`", "def add(a :: Integer) → void
  requires a < LIMIT
end"
    assert_syntax_error "a constant in a formula is a `data` with its fields, as `Ledger::Entry(…)`, or a class whose method is called, as `Ledger::Entry.name(…)`", "def add(a :: Entry) → void
  requires a = Ledger::Entry (1)
end"
  end

  def test_sequence
    assert_equal(
      [:EnsuresNode, { formula: compare(
        [:Post, { subject: spec_var(:items) }],
        :"=",
        [:Binary, { operator: :+, left: spec_var(:items), right: [:Sequence, { elements: [spec_var(:item), spec_int(1)] }] }]
      ) }],
      statement("def add(item :: Integer) → void
  ensures items′ = items + [item, 1]
end")[1][:contract][0]
    )
    assert_equal(
      [:EnsuresNode, { formula: compare(
        [:Call, { receiver: [:Sequence, { elements: [spec_var(:a)] }], name: :[], arguments: [spec_int(0)] }],
        :"=",
        [:Sequence]
      ) }],
      statement("def add(a :: Integer) → void
  ensures [
    a
  ][0] = []
end")[1][:contract][0]
    )
  end

  # `{k => v}` is a map of the specifications, and `{}` the one without keys
  def test_map
    assert_equal(
      [:EnsuresNode, { formula: compare(
        [:Post, { subject: spec_var(:known) }],
        :"=",
        [:Binary, { operator: :+, left: spec_var(:known), right: [:Map, { entries: [
          [:MapEntry, { key: spec_var(:name), value: spec_var(:decl) }],
          [:MapEntry, { key: [:Literal, { value: :a }], value: spec_int(1) }]
        ] }] }]
      ) }],
      statement("def add(name :: Symbol, decl :: Decl) → void
  ensures known′ = known + {name => decl, :a => 1}
end")[1][:contract][0]
    )
    assert_equal(
      [:EnsuresNode, { formula: compare([:Call, { receiver: [:Map], name: :[], arguments: [spec_var(:k)] }], :"=", [:Nil]) }],
      statement("def add(k :: Symbol) → void
  ensures {
  }[k] = nil
end")[1][:contract][0]
    )
    assert_syntax_error "expected `=>` and the value of the key, but found `}`", "def add(k :: Symbol) → void
  ensures known′ = {k => 1, j}
end"
  end

  # `{a, b}` is a set of the specifications, and `∅` the one without members
  def test_set
    assert_equal(
      [:EnsuresNode, { formula: compare(
        [:Post, { subject: spec_var(:tags) }],
        :"=",
        binary(:"∪", spec_var(:tags), [:Set, { elements: [spec_var(:tag), [:Literal, { value: :a }]] }])
      ) }],
      statement("def add(tag :: Symbol) → void
  ensures tags′ = tags ∪ {tag, :a}
end")[1][:contract][0]
    )
    assert_equal(
      [:EnsuresNode, { formula: binary(:"⊆", [:Set, { elements: [spec_var(:k)] }], binary(:-, spec_var(:s), [:EmptySet])) }],
      statement("def add(k :: Symbol) → void
  ensures {k} ⊆ s - ∅
end")[1][:contract][0]
    )
  end

  def test_class_invariant
    assert_equal(
      [:ClassNode, { name: :Account, body: [:StatementsNode, { body: [
        [:InvariantNode, { formula: compare(spec_ivar(:@balance), :"≥", spec_int(0)) }]
      ] }] }],
      statement("class Account
  invariant @balance ≥ 0
end")
    )
    assert_equal(
      [:InvariantNode, { formula: compare(spec_var(:x), :"≥", spec_int(0)) }],
      statement("data Point(x :: Integer)
  invariant x ≥ 0
end")[1][:body][1][:body][0]
    )
  end

  def test_assertions
    assert_equal [:AssertNode, { formula: compare(spec_var(:x), :"≠", [:Nil]) }], statement("assert x ≠ nil")
    assert_equal [:CheckNode, { formula: compare(spec_var(:x), :"≠", [:Nil]) }], statement("check! x != nil")
    assert_equal(
      [:IfNode, { predicate: call(:c), statements: [:StatementsNode, { body: [[:AssertNode, { formula: [:Literal, { value: true }] }]] }] }],
      statement("assert true if c")
    )
  end

  def test_formula_precedence
    a = spec_var(:a)
    b = spec_var(:b)
    c = spec_var(:c)
    assert_equal binary(:"⇔", a, binary(:"⇒", b, binary(:"⇒", c, spec_var(:d)))), formula("a ⇔ b ⇒ c ⇒ d")
    assert_equal binary(:"∨", binary(:"∧", a, [:Unary, { operator: :"¬", operand: b }]), c), formula("a && !b || c")
    assert_equal [:Unary, { operator: :"¬", operand: compare(a, :"=", [:Nil]) }], formula("¬a = nil")
    assert_equal [:Comparison, { operands: [spec_int(0), spec_var(:i), spec_var(:n)], operators: [:"≤", :<] }], formula("0 <= i < n")
    assert_equal(
      compare(binary(:+, a, binary(:*, b, [:Unary, { operator: :-, operand: c }])), :"=", binary(:%, spec_int(1), spec_int(2))),
      formula("a + b * -c == 1 % 2")
    )
    assert_equal binary(:"∈", a, binary(:"∪", b, binary(:"∩", c, [:EmptySet]))), formula("a in b union c inter ∅")
    assert_equal [:Unary, { operator: :"¬", operand: binary(:"∉", a, b) }], formula("¬a not in b")
    assert_equal binary(:"∧", [:Is, { subject: a, type: named(:Circle) }], [:Is, { subject: b, type: named(:Shape, :Square) }]), formula("a is Circle && b is Shape::Square")
  end

  def test_formula_terms
    assert_equal(
      [:Call, { receiver: [:Call, { receiver: spec_var(:xs), name: :[], arguments: [spec_var(:i)] }], name: :paid? }],
      formula("xs[i].paid?")
    )
    # `xs->elements` is a model, and what is read of it is a method again
    assert_equal(
      [:Call, { receiver: [:Call, { receiver: [:Call, { receiver: spec_var(:cart), name: :items }], name: :elements, model: true }], name: :size }],
      formula("cart.items->elements.size")
    )
    assert_equal [:Call, { name: :sorted, arguments: [spec_var(:xs), binary(:"∧", spec_var(:a), spec_var(:b))] }], formula("sorted(xs, a ∧ b)")
    assert_equal [:Post, { subject: [:Call, { receiver: spec_ivar(:@items), name: :size }] }], formula("@items.size'")
    assert_equal [:Literal, { value: :paid }], formula(":paid")
    assert_equal [:Literal, { value: :"bigdecimal-math" }], formula(':"bigdecimal-math"')
    assert_equal [:Literal, { value: :"a b" }], formula(":'a b'")
    assert_equal [:Literal, { value: :"" }], formula(':""')
    assert_equal(
      binary(:"∨", compare(spec_var(:x), :"=", [:Literal, { value: :"a b" }]), compare(spec_var(:x), :"=", [:Literal, { value: :c }])),
      formula('x = :"a b" ∨ x = :c')
    )
    assert_equal [:Literal, { value: "a" }], formula('"a"')
    assert_equal false, parse("assert false").program.statements.body[0].formula.value
    assert_equal [:Self], formula("self")
    assert_equal(
      [:RubyExpression, { expression: call(:<=, receiver: call(:price), arguments: [[:LocalVariableReadNode, { name: :result }]]) }],
      formula("⟦price <= result⟧")
    )
    assert_equal [:RubyExpression, { expression: call(:size, receiver: call(:xs)) }], formula("[| xs.size |]")
  end

  def test_formula_binders
    assert_equal(
      [:Quantifier, {
        kind: :forall,
        binders: [
          [:Binder, { name: :i, domain: [:Range, { left: spec_int(0), right: [:Call, { receiver: spec_var(:xs), name: :size }], exclude_end: true }] }],
          [:Binder, { name: :s, domain: spec_var(:shapes) }]
        ],
        body: binary(:"∧", compare([:Call, { receiver: spec_var(:xs), name: :[], arguments: [spec_var(:i)] }], :"≥", spec_int(0)), [:RubyExpression, { expression: lvar(:i) }])
      }],
      formula("∀ i ∈ 0...xs.size, s ∈ shapes. xs[i] ≥ 0 ∧ ⟦i⟧")
    )
    assert_equal(
      [:Quantifier, { kind: :exists, binders: [[:Binder, { name: :i, domain: [:Range, { left: spec_int(1), right: spec_var(:n) }] }]], body: compare(spec_var(:i), :"=", spec_int(2)) }],
      formula("exists i in 1..n.\n  i == 2")
    )
    assert_equal(
      compare(
        spec_var(:n), :"=",
        [:Sum, {
          binders: [[:Binder, { name: :x, domain: binary(:+, spec_var(:s), spec_var(:t)) }], [:Binder, { name: :y, domain: spec_var(:x) }]],
          body: binary(:+, spec_var(:y), spec_int(1))
        }]
      ),
      formula("n = Σ x ∈ s + t, y ∈ x. y + 1")
    )
    assert_equal(
      compare(
        [:Comprehension, { body: binary(:+, spec_var(:x), spec_int(1)), binder: [:Binder, { name: :x, domain: binary(:+, spec_var(:s), spec_var(:t)) }] }],
        :"=",
        [:Sequence, { elements: [[:Comprehension, { body: spec_var(:y), binder: [:Binder, { name: :y, domain: spec_var(:u) }] }]] }]
      ),
      formula("[x + 1 | x ∈ s + t] = [[y |\n  y in u]]")
    )
    assert_equal(
      [:Quantifier, {
        kind: :forall,
        binders: [
          [:Binder, { name: :x, type: named(:Integer), domain: spec_var(:s) }],
          [:Binder, { name: :m, type: [:Optional, { type: named(:AST, :node) }], domain: spec_var(:t) }]
        ],
        body: compare(spec_var(:x), :>, spec_int(0))
      }],
      formula("∀ x :: Integer ∈ s, m :: AST::node? in t. x > 0")
    )
    assert_equal(
      [:Comprehension, { body: spec_var(:x), binder: [:Binder, { name: :x, type: [:Union, { types: [named(:Circle), named(:Rect)] }], domain: spec_var(:s) }] }],
      formula("[x | x :: Circle | Rect ∈ s]")
    )
    assert_equal(
      compare(
        [:Entries, { body: binary(:+, spec_var(:v), spec_int(1)), binder: [:Binder, { name: :k, domain: spec_var(:m) }], value: :v }],
        :"=",
        [:Entries, { body: spec_var(:k), binder: [:Binder, { name: :k, type: named(:Symbol), domain: spec_var(:s) }] }]
      ),
      formula("{k => v + 1 | k => v ∈ m} = {k => k |\n  k :: Symbol in s}")
    )
    assert_equal(
      [:If, { condition: compare(spec_var(:x), :"=", [:Nil]), then_branch: spec_int(0), else_branch: binary(:+, spec_var(:x), spec_int(1)) }],
      formula("if x = nil then 0 else x + 1")
    )
    assert_equal(
      [:Let, { name: :y, value: binary(:+, spec_var(:x), spec_int(1)), body: compare(spec_var(:y), :>, spec_var(:x)) }],
      formula("let y = x + 1 in y > x")
    )
  end

  def test_contract_errors
    assert_syntax_error "the key of `{k => t | k => v ∈ h}` is the name after `|`", "assert {k => 1 | x ∈ s} = {}"
    assert_syntax_error "`requires` must be in the lines after the signature of a method", "def foo → void
  x
  requires x
end"
    assert_syntax_error "`invariant` must be in a class body or after the condition of `while`", "def foo → void
  invariant x
end"
    assert_syntax_error "`invariant` must be in a class body or after the condition of `while`", "class A
  if c
    invariant x
  end
end"
    assert_syntax_error "expected a newline after the clause, but found `x`", "def foo → void
  requires a x
end"
    assert_syntax_error "`⇔` does not chain; add parentheses", "assert a ⇔ b ⇔ c"
    assert_syntax_error "expected `.` and a space after the binders, but found `x`", "assert ∀ i ∈ s x"
    assert_syntax_error "expected a method name, but found `(`", "assert ∀ i ∈ s.(i)"
    assert_syntax_error "expected `.` and a space after the binders, but found `=`", "assert Σ x ∈ s = 0"
    assert_syntax_error "expected `∈`, but found `.`", "assert (Σ x. x) = 0"
    assert_syntax_error "expected `∈`, but found `]`", "assert [x | x] = s"
    assert_syntax_error(
      "expected `∈`: a variable of every value of its type is one of a lemma, or of a postcondition that begins with it, `ensures ∀ u :: T. φ`",
      "assert ∀ x :: Integer. x > 0"
    )
    assert_syntax_error "expected a type, but found `∈`", "assert ∀ x :: ∈ s. x > 0"
    assert_syntax_error "expected a name, but found `1`", "assert [x | 1 ∈ s] = s"
    assert_syntax_error "expected `]`, but found `,`", "assert [x + y | x ∈ s, y ∈ t] = s"
    assert_syntax_error "expected `]`, but found `|`", "assert [x, y | x ∈ s] = s"
    assert_syntax_error "floating-point numbers are not supported in specifications", "assert x = 1.5"
    assert_syntax_error "strings in specifications cannot be interpolated", "assert x = \"a\#{b}\""
    assert_syntax_error "symbols in specifications cannot be interpolated", "assert x = :\"a\#{b}\""
    assert_syntax_error "`result` is only in specifications", "result"
    assert_syntax_error "expected a formula, but found `ensures`", "def foo → void\n  requires x ∧\n  ensures y\nend"
  end

  def test_syntax_errors
    assert_syntax_error "expected `end`, but found end of file", "def foo\n  1\n"
    assert_syntax_error "unexpected `)`", "foo )"
    assert_syntax_error "expected a name, but found `1`", "let 1 = 2"
    assert_syntax_error "the name of a type alias must start with a lowercase letter: `type shape = ...`", "type Shape = Circle | Rect"
  end

  def test_method_with_formula
    assert_equal(
      [:DefNode, {
        name: :balance,
        return_type: named(:Integer),
        formula: [:Call, { name: :signed_sum, arguments: [spec_var(:entries)] }],
        body: [:StatementsNode, { body: [[:InstanceVariableReadNode, { name: :@balance }]] }]
      }],
      statement("def balance → Integer ≜ signed_sum(entries)
  @balance
end")
    )
    covers = statement("def covers?(amount :: Integer) → bool ≜
    amount ≤ balance
  requires amount > 0
  amount <= @balance
end")
    assert_equal compare(spec_var(:amount), :"≤", spec_var(:balance)), covers[1][:formula]
    assert_equal [[:RequiresNode, { formula: compare(spec_var(:amount), :>, spec_int(0)) }]], covers[1][:contract]
    # A specification has the formula, and the code that computes it, where an implementation has no other body
    declared = ::Parfe::Parser.parse(::Parfe::Source.from_string("class Account
  def balance → Integer ≜ signed_sum(entries)

  def size → Integer
end", name: "account.parfe"), specification: true).program.statements.body.map { |node| dump(node) }
    assert_equal(
      [
        [:DefNode, {
          name: :balance, return_type: named(:Integer), formula: [:Call, { name: :signed_sum, arguments: [spec_var(:entries)] }],
          body: [:DefinitionNode, {
            statements: [:StatementsNode, { body: [call(:signed_sum, arguments: [call(:entries)])] }], names: [:signed_sum, :entries]
          }]
        }],
        [:DefNode, { name: :size, return_type: named(:Integer) }]
      ],
      declared[0][1][:body][1][:body]
    )
    assert_syntax_error "expected a formula, but found `end`", "def balance → Integer ≜
end"
    assert_syntax_error(
      "a method of `extern` has no body, and a method with a formula has one, which returns it",
      "extern class Array⟨T⟩
  def empty? → bool ≜ size = 0
end"
    )
  end

  # The body of a method that is written by its formula is the code that computes it
  def test_method_written_by_its_formula
    body = ->(formula) do
      node = statement("def m(a :: Integer, b :: tree) → bool ≜ #{formula}\nend")
      node[1][:body][1][:statements][1][:body]
    end
    assert_equal [lvar(:a)], body.("a")
    assert_equal [call(:c, receiver: lvar(:b))], body.("b.c")
    assert_equal [call(:c)], body.("c")
    assert_equal [call(:c, receiver: [:SelfNode], arguments: [[:IntegerNode, { value: 1 }]])], body.("self.c(1)")
    assert_equal [call(:is_a?, receiver: lvar(:b), arguments: [[:ConstantReadNode, { name: :Leaf }]])], body.("b is Leaf")
    assert_equal(
      [[:AndNode, {
        left: call(:<=, receiver: [:IntegerNode, { value: 0 }], arguments: [lvar(:a)]),
        right: call(:<, receiver: lvar(:a), arguments: [[:IntegerNode, { value: 9 }]])
      }]],
      body.("0 ≤ a < 9")
    )
    assert_equal(
      [[:OrNode, { left: call(:!, receiver: call(:==, receiver: lvar(:a), arguments: [[:NilNode]])), right: [:TrueNode] }]],
      body.("a = nil ⇒ true")
    )
    assert_equal(
      [[:NewNode, { type: named(:Span), arguments: [lvar(:a), call(:-@, receiver: lvar(:a))], positional: true }]],
      body.("Span(a, -a)")
    )
    # `let` is a statement, in the place of a value too
    declared = [:LocalVariableDeclarationNode, { kind: :let, target: [:LocalVariableTargetNode, { name: :c }], value: lvar(:a) }]
    assert_equal [declared, lvar(:c)], body.("let c = a in c")
    assert_equal(
      [call(:+, receiver: [:ParenthesesNode, { body: [:StatementsNode, { body: [declared, lvar(:c)] }] }], arguments: [call(:c)])],
      body.("(let c = a in c) + c")
    )
    # The sequences and the sets are the arrays and the sets that have their elements
    one = [:IntegerNode, { value: 1 }]
    assert_equal(
      [[:NewNode, {
        type: named(:Row),
        arguments: [call(:+, receiver: call(:items, receiver: lvar(:b)), arguments: [[:ArrayNode, { elements: [lvar(:a)] }]])],
        positional: true
      }]],
      body.("Row(b.items->elements + [a])")
    )
    assert_equal(
      [[:NewNode, {
        type: named(:Names), arguments: [call(:|, receiver: [:SetNode, { elements: [lvar(:a), one] }], arguments: [[:SetNode]])], positional: true
      }]],
      body.("Names({a, 1} ∪ ∅)")
    )
    assert_equal [call(:!, receiver: call(:include?, receiver: call(:c), arguments: [lvar(:a)]))], body.("a ∉ c->elements")
    assert_equal(
      [call(:subset?, receiver: call(:&, receiver: call(:c), arguments: [call(:d)]), arguments: [call(:e)])],
      body.("c->elements ∩ d->elements ⊆ e->elements")
    )
    mapped = [:BlockNode, {
      parameters: [:ParametersNode, { requireds: [[:RequiredParameterNode, { name: :x }]] }],
      body: [:StatementsNode, { body: [call(:+, receiver: lvar(:x), arguments: [lvar(:a)])] }]
    }]
    assert_equal(
      [call(:==, receiver: call(:map, receiver: call(:c), block: mapped), arguments: [call(:d)])],
      body.("[x + a | x ∈ c->elements] = d->elements")
    )
    # What the Ruby does not have is not written, and an empty body is left as it is
    ["∀ x ∈ xs. x = 1", "xs->keys = ys", "\"a\" = a", "xs->elements ⊑ ys", "(Σ x ∈ xs. x) = 1"].each do |formula|
      assert_equal [:StatementsNode], statement("def m(a :: Integer) → bool ≜ #{formula}\nend")[1][:body], formula
    end
  end

  # `union` and `inter` are operators between two terms, and names before `(` elsewhere
  def test_calls_named_as_operators
    union = [:Call, { name: :union, arguments: [spec_var(:s), spec_var(:t)] }]
    assert_equal union, formula("union(s, t)")
    assert_equal binary(:"∪", spec_var(:s), union), formula("s union union(s, t)")
    assert_equal binary(:"∪", spec_var(:s), spec_var(:t)), formula("s union (t)")
    assert_equal [:Call, { name: :inter }], formula("inter()")
    assert_equal [:Call, { receiver: spec_var(:s), name: :union, arguments: [spec_var(:t)] }], formula("s.union(t)")
    assert_syntax_error "expected a method name, but found `∪`", "def m → bool ≜ s.∪(t)\nend"
    assert_syntax_error "expected a formula, but found `union`", "def m → bool ≜ union ∧ true\nend"
    assert_syntax_error "expected a formula, but found `∪`", "def m → bool ≜ ∪(s, t)\nend"
  end

  def test_class_constraint
    assert_equal(
      [:ClassNode, { name: :Journal, body: [:StatementsNode, { body: [
        [:ConstraintNode, { formula: binary(:"⊑", spec_var(:lines), [:Post, { subject: spec_var(:lines) }]) }]
      ] }] }],
      statement("class Journal
  constraint lines ⊑ lines′
end")
    )
    assert_equal binary(:"⊑", binary(:+, spec_var(:s), spec_var(:t)), spec_var(:u)), formula("s + t ⊑ u")
    assert_syntax_error "`constraint` must be in a class body", "def foo → void
  constraint x ≥ 0
end"
  end

  def test_refinements_of_parameters
    refinement = ->(name, operator) do
      [:Refinement, { name: name, type: named(:Integer), formula: compare(spec_var(name), operator, spec_int(0)) }]
    end
    assert_equal(
      [:ParametersNode, {
        requireds: [[:RequiredParameterNode, { name: :count, type: refinement.(:count, :"≥") }]],
        optionals: [[:OptionalParameterNode, { name: :by, value: int(1), type: refinement.(:by, :>) }]],
        keywords: [
          [:OptionalKeywordParameterNode, { name: :offset, value: int(0), type: refinement.(:offset, :"≥") }],
          [:RequiredKeywordParameterNode, { name: :limit, type: refinement.(:limit, :>) }]
        ]
      }],
      statement(
        "def take(count :: Integer where count ≥ 0, by = 1 :: Integer where by > 0, offset: 0 :: Integer where offset ≥ 0, " \
        "limit: :: Integer where limit > 0) → Integer\n  count\nend"
      )[1][:parameters]
    )
    assert_equal(
      [[:MeasureParameterNode, { name: :n, type: refinement.(:n, :"≥") }]],
      statement("measure double(n :: Integer where n ≥ 0) → Integer ≜ n + n")[1][:parameters]
    )
    assert_equal(
      [:ParametersNode, { requireds: [[:RequiredParameterNode, { name: :index, type: refinement.(:index, :"≥") }]] }],
      statement("f = ->(index :: Integer where index ≥ 0) { index }")[1][:value][1][:parameters]
    )
    # The parameters of a block are between `|`, which a formula has too
    assert_syntax_error "expected `|`, but found `where`", "xs.each { |x :: Integer where x > 0| x }"
    assert_syntax_error "expected `)`, but found `where`", "def take(*counts :: Array⟨Integer⟩ where counts.size > 0) → void\nend"
  end

  # The implementations of the compiler, in src/, are Parfe, which `rake compile` compiles to lib/parfe
  def test_files_of_the_checker
    library = ::File.expand_path("../src", __dir__)
    names = ::Dir.glob("**/*.parfeb", base: library).sort
    refute_empty names
    failed = names.filter_map do |name|
      parse(::File.read(::File.join(library, name)))
      nil
    rescue ::Parfe::SyntaxError => error
      "#{name}: #{error.message}"
    end
    assert_equal [], failed
  end
end
