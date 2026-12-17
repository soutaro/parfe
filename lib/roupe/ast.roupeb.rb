# shareable_constant_value: literal

module Roupe
  # The syntax tree of Roupe programs.
  #
  # The nodes follow Prism's, without the ones for Ruby features Roupe does not support, and with the ones for Roupe's
  # declarations. Prism's wrapper nodes (`ArgumentsNode`, `BlockParametersNode`, ...) become arrays and fields, and the
  # operator assignments for each kind of target become one `OperatorWriteNode`.
  #
  # Every node has its whole `location`, and declarations and calls have the `name_location` that diagnostics point at.
  # The other `*_location`s are of the tokens around the types, such as `⟨ ⟩` and `raises`, which the Ruby output erases.
  # The tree keeps the meaning but not the layout, such as parentheses of calls or `do ... end` versus `{ }`;
  # the formatter decides how to print it. Names are Symbols. Types are in `Roupe::AST::Types`.
  module AST
    # The key of a method or a lemma in a table: the name of its file and where it begins there. Only the parser makes
    # them, so two of a file do not begin at the same place. A node that `with` makes of it has its key too, as the
    # method of an implementation that the linker gives the types of its declaration.
    def self.key(node)
      [node.location.source.name, node.location.start_pos].freeze
    end

    # A node of the syntax tree



















    # A target of a multiple assignment, or a parameter of a block, which can take a list too: `|a, (b, c)|`


    # A clause of the contract of a method or of a lemma, in the lines after its signature



    # The whole file
    ::Roupe::AST::ProgramNode = ::Data.define(:statements, :location); class ::Roupe::AST::ProgramNode
    end

    # A sequence of statements: the body of a class, a method, a block, or a branch
    ::Roupe::AST::StatementsNode = ::Data.define(:body, :location); class ::Roupe::AST::StatementsNode; def initialize(**fields); super(**fields, body: fields.fetch(:body).freeze); end
    end

    # --- Literals

    ::Roupe::AST::NilNode = ::Data.define(:location); class ::Roupe::AST::NilNode
    end
    ::Roupe::AST::TrueNode = ::Data.define(:location); class ::Roupe::AST::TrueNode
    end
    ::Roupe::AST::FalseNode = ::Data.define(:location); class ::Roupe::AST::FalseNode
    end
    ::Roupe::AST::SelfNode = ::Data.define(:location); class ::Roupe::AST::SelfNode
    end

    # `1`, `0x1F`, `1_000`
    ::Roupe::AST::IntegerNode = ::Data.define(:value, :location); class ::Roupe::AST::IntegerNode
    end

    # `1.5`, `1e3`
    ::Roupe::AST::FloatNode = ::Data.define(:value, :location); class ::Roupe::AST::FloatNode
    end

    # `"foo"`, `'foo'`, `?a`, `%q(foo)`, `<<~EOS`, and the literal parts of interpolated strings. `value` is unescaped.
    # The `location` of a heredoc is of `<<~EOS`, and `heredoc_location` of its body and of the line of `EOS`, which come
    # after the line of `<<~EOS`. It is nil for the other literals.
    ::Roupe::AST::StringNode = ::Data.define(:value, :location, :heredoc_location); class ::Roupe::AST::StringNode; def initialize(**fields); fields = { heredoc_location: nil, **fields }; super(**fields, value: fields.fetch(:value).freeze); end
    end

    # `"a#{b}c"`, `"a" "b"`, and a heredoc with interpolation. `parts` are `StringNode`s and `EmbeddedStatementsNode`s.
    ::Roupe::AST::InterpolatedStringNode = ::Data.define(:parts, :location, :heredoc_location); class ::Roupe::AST::InterpolatedStringNode; def initialize(**fields); fields = { heredoc_location: nil, **fields }; super(**fields, parts: fields.fetch(:parts).freeze); end
    end

    # `#{...}` in an interpolated literal
    ::Roupe::AST::EmbeddedStatementsNode = ::Data.define(:statements, :location); class ::Roupe::AST::EmbeddedStatementsNode; def initialize(**fields) = super(statements: nil, **fields)
    end

    # `:foo`, `:"foo bar"`, and the elements of `%i[]`
    ::Roupe::AST::SymbolNode = ::Data.define(:value, :location); class ::Roupe::AST::SymbolNode
    end

    # `:"a#{b}"`
    ::Roupe::AST::InterpolatedSymbolNode = ::Data.define(:parts, :location); class ::Roupe::AST::InterpolatedSymbolNode; def initialize(**fields); super(**fields, parts: fields.fetch(:parts).freeze); end
    end

    # `/a+/i`. `source` is the pattern as written, and `options` the flags (`"i"`).
    ::Roupe::AST::RegularExpressionNode = ::Data.define(:source, :options, :location); class ::Roupe::AST::RegularExpressionNode; def initialize(**fields); super(**fields, source: fields.fetch(:source).freeze, options: fields.fetch(:options).freeze); end
    end

    # `/a#{b}/i`
    ::Roupe::AST::InterpolatedRegularExpressionNode = ::Data.define(:parts, :options, :location); class ::Roupe::AST::InterpolatedRegularExpressionNode; def initialize(**fields); super(**fields, parts: fields.fetch(:parts).freeze, options: fields.fetch(:options).freeze); end
    end

    # `[1, 2]`, `%w[a b]`
    ::Roupe::AST::ArrayNode = ::Data.define(:elements, :location); class ::Roupe::AST::ArrayNode; def initialize(**fields); super(**fields, elements: fields.fetch(:elements).freeze); end
    end

    # `{ a: 1, "b" => 2, **opts }`. `elements` are `AssocNode`s and `AssocSplatNode`s.
    ::Roupe::AST::HashNode = ::Data.define(:elements, :location); class ::Roupe::AST::HashNode; def initialize(**fields); super(**fields, elements: fields.fetch(:elements).freeze); end
    end

    # The keyword arguments of a call without braces: `f(a: 1, **opts)`
    ::Roupe::AST::KeywordHashNode = ::Data.define(:elements, :location); class ::Roupe::AST::KeywordHashNode; def initialize(**fields); super(**fields, elements: fields.fetch(:elements).freeze); end
    end

    # `a: 1`, `"a" => 1`, and `a:` that stands for `a: a`
    ::Roupe::AST::AssocNode = ::Data.define(:key, :value, :location); class ::Roupe::AST::AssocNode
    end

    # `**opts` in a hash
    ::Roupe::AST::AssocSplatNode = ::Data.define(:value, :location); class ::Roupe::AST::AssocSplatNode
    end

    # `1..2`, `1...n`, `1..`
    ::Roupe::AST::RangeNode = ::Data.define(:left, :right, :exclude_end, :location); class ::Roupe::AST::RangeNode; def initialize(**fields) = super(left: nil, right: nil, **fields)
    end

    # `->(x :: Integer) { x + 1 }`
    ::Roupe::AST::LambdaNode = ::Data.define(:parameters, :body, :location); class ::Roupe::AST::LambdaNode; def initialize(**fields) = super(parameters: nil, **fields)
    end

    # --- Variables and constants

    # `x`
    ::Roupe::AST::LocalVariableReadNode = ::Data.define(:name, :location); class ::Roupe::AST::LocalVariableReadNode
    end

    # `x = 1`, which assigns to a `var`
    ::Roupe::AST::LocalVariableWriteNode = ::Data.define(:name, :value, :location); class ::Roupe::AST::LocalVariableWriteNode
    end

    # `x` in `let x = 1`, `a, b = pair`, `x += 1`, and `rescue => e`
    ::Roupe::AST::LocalVariableTargetNode = ::Data.define(:name, :location); class ::Roupe::AST::LocalVariableTargetNode
    end

    # `let x = 1`, `var count = 0`, `let a, b = pair`. `kind` is `:let` or `:var`, and `target` is a
    # `LocalVariableTargetNode` or a `MultiTargetNode`.
    ::Roupe::AST::LocalVariableDeclarationNode = ::Data.define(:kind, :target, :value, :location); class ::Roupe::AST::LocalVariableDeclarationNode





    end

    # `@x`
    ::Roupe::AST::InstanceVariableReadNode = ::Data.define(:name, :location); class ::Roupe::AST::InstanceVariableReadNode
    end

    # `@x = 1`
    ::Roupe::AST::InstanceVariableWriteNode = ::Data.define(:name, :value, :location); class ::Roupe::AST::InstanceVariableWriteNode
    end

    # `@x` in `@x += 1`
    ::Roupe::AST::InstanceVariableTargetNode = ::Data.define(:name, :location); class ::Roupe::AST::InstanceVariableTargetNode
    end

    # `let @id :: Integer`, `var @note :: String?` in a class body. `kind` is `:let` or `:var`.
    ::Roupe::AST::InstanceVariableDeclarationNode = ::Data.define(:kind, :name, :type, :location); class ::Roupe::AST::InstanceVariableDeclarationNode
    end

    # `Foo`
    ::Roupe::AST::ConstantReadNode = ::Data.define(:name, :location); class ::Roupe::AST::ConstantReadNode
    end

    # `Foo::Bar`, and `::Foo` whose `parent` is nil
    ::Roupe::AST::ConstantPathNode = ::Data.define(:parent, :name, :location); class ::Roupe::AST::ConstantPathNode; def initialize(**fields) = super(parent: nil, **fields)
    end

    # `MAX_ITEMS = 100 :: Integer`
    ::Roupe::AST::ConstantWriteNode = ::Data.define(:name, :value, :location); class ::Roupe::AST::ConstantWriteNode
    end

    # `VERSION :: String` in `extern`
    ::Roupe::AST::ConstantDeclarationNode = ::Data.define(:name, :type, :location); class ::Roupe::AST::ConstantDeclarationNode
    end

    # --- Assignments

    # `a, b = pair`, `first, *rest = list`, `cond, *whens, last = list`. Only local variables are assigned:
    # `lefts` and `rights` are `LocalVariableTargetNode`s and `MultiTargetNode`s, and `rest` is a `LocalVariableTargetNode`,
    # of the types of the targets of block parameters, which the parser reads with them.
    ::Roupe::AST::MultiWriteNode = ::Data.define(:lefts, :rest, :rights, :value, :location); class ::Roupe::AST::MultiWriteNode; def initialize(**fields); fields = { rest: nil, **fields }; super(**fields, lefts: fields.fetch(:lefts).freeze, rights: fields.fetch(:rights).freeze); end






    end

    # `a, b` in `let a, b = pair`, and `(a, b)` nested in a multiple assignment or in block parameters
    # (`|(key, value), index|`). The variables are `RequiredParameterNode`s in block parameters, and
    # `LocalVariableTargetNode`s elsewhere.
    ::Roupe::AST::MultiTargetNode = ::Data.define(:lefts, :rest, :rights, :location); class ::Roupe::AST::MultiTargetNode; def initialize(**fields); fields = { rest: nil, **fields }; super(**fields, lefts: fields.fetch(:lefts).freeze, rights: fields.fetch(:rights).freeze); end





    end

    # `a.b` in `a.b ||= c`
    ::Roupe::AST::CallTargetNode = ::Data.define(:receiver, :name, :safe_navigation, :location); class ::Roupe::AST::CallTargetNode
    end

    # `a[i]` in `a[i] += 1`
    ::Roupe::AST::IndexTargetNode = ::Data.define(:receiver, :arguments, :location); class ::Roupe::AST::IndexTargetNode; def initialize(**fields); super(**fields, arguments: fields.fetch(:arguments).freeze); end
    end

    # `x += 1`, `@cache ||= {}`, `h[k] ||= []`, `a.b &&= c`. `operator` is `:+`, `:"||"`, `:"&&"`, and so on.
    ::Roupe::AST::OperatorWriteNode = ::Data.define(:target, :operator, :value, :location); class ::Roupe::AST::OperatorWriteNode





    end

    # --- Calls

    # `foo.bar(1) { ... }`, `a + b`, `-x` (`:-@`), `!x`, `a[i]` (`:[]`), `a.b = c` (`:b=`), `a[i] = v` (`:[]=`),
    # `xs.map⟨Integer⟩ { ... }`. `type_arguments_location` is of `⟨ ⟩`, and `block` is a `BlockNode` or a
    # `BlockArgumentNode`.
    ::Roupe::AST::CallNode = ::Data.define(:receiver, :name, :name_location, :type_arguments, :type_arguments_location, :arguments, :block, :safe_navigation, :location); class ::Roupe::AST::CallNode; def initialize(**fields); fields = { receiver: nil, type_arguments_location: nil, block: nil, **fields }; super(**fields, type_arguments: fields.fetch(:type_arguments).freeze, arguments: fields.fetch(:arguments).freeze); end










    end

    # `{ |x| ... }` and `do |x| ... end`. `body` is a `BeginNode` when the block has `rescue`.
    ::Roupe::AST::BlockNode = ::Data.define(:parameters, :body, :location); class ::Roupe::AST::BlockNode; def initialize(**fields) = super(parameters: nil, **fields)
    end

    # `&blk`, `&:price`
    ::Roupe::AST::BlockArgumentNode = ::Data.define(:expression, :location); class ::Roupe::AST::BlockArgumentNode
    end

    # `*args` in a call or an array
    ::Roupe::AST::SplatNode = ::Data.define(:expression, :location); class ::Roupe::AST::SplatNode
    end

    # `super(x)`. Roupe has no `super` without arguments.
    ::Roupe::AST::SuperNode = ::Data.define(:arguments, :block, :location); class ::Roupe::AST::SuperNode; def initialize(**fields); fields = { block: nil, **fields }; super(**fields, arguments: fields.fetch(:arguments).freeze); end
    end

    # `yield x, y`
    ::Roupe::AST::YieldNode = ::Data.define(:arguments, :location); class ::Roupe::AST::YieldNode; def initialize(**fields); super(**fields, arguments: fields.fetch(:arguments).freeze); end
    end

    # `new Point(x: 1, y: 2)`, `new Hash⟨String, Integer⟩`, and `new self(...)` whose `type` is `Types::Self`
    ::Roupe::AST::NewNode = ::Data.define(:type, :arguments, :block, :location); class ::Roupe::AST::NewNode; def initialize(**fields); fields = { block: nil, **fields }; super(**fields, arguments: fields.fetch(:arguments).freeze); end





    end

    # `e :: T`
    ::Roupe::AST::AnnotationNode = ::Data.define(:expression, :type, :location); class ::Roupe::AST::AnnotationNode
    end

    # `a && b`, `a and b`
    ::Roupe::AST::AndNode = ::Data.define(:left, :right, :location); class ::Roupe::AST::AndNode
    end

    # `a || b`, `a or b`
    ::Roupe::AST::OrNode = ::Data.define(:left, :right, :location); class ::Roupe::AST::OrNode
    end

    # `(a)`, `(a; b)`
    ::Roupe::AST::ParenthesesNode = ::Data.define(:body, :location); class ::Roupe::AST::ParenthesesNode; def initialize(**fields) = super(body: nil, **fields)
    end

    # --- Control flow

    # `if`, `elsif`, `x if c`, and `c ? a : b`. `subsequent` is the `IfNode` of `elsif`, or the `ElseNode`.
    ::Roupe::AST::IfNode = ::Data.define(:predicate, :statements, :subsequent, :location); class ::Roupe::AST::IfNode; def initialize(**fields) = super(subsequent: nil, **fields)





    end

    # `else ...` of `if`, `unless`, `case`, and `begin`, from `else`, and `: b` of `c ? a : b`
    ::Roupe::AST::ElseNode = ::Data.define(:statements, :location); class ::Roupe::AST::ElseNode
    end

    # `unless c ... else ... end`, `x unless c`
    ::Roupe::AST::UnlessNode = ::Data.define(:predicate, :statements, :else_clause, :location); class ::Roupe::AST::UnlessNode; def initialize(**fields) = super(else_clause: nil, **fields)
    end

    # `case x when A then ... else ... end`
    ::Roupe::AST::CaseNode = ::Data.define(:predicate, :conditions, :else_clause, :location); class ::Roupe::AST::CaseNode; def initialize(**fields); fields = { predicate: nil, else_clause: nil, **fields }; super(**fields, conditions: fields.fetch(:conditions).freeze); end





    end

    # `when A, B then ...`
    ::Roupe::AST::WhenNode = ::Data.define(:conditions, :statements, :location); class ::Roupe::AST::WhenNode; def initialize(**fields); super(**fields, conditions: fields.fetch(:conditions).freeze); end
    end

    # `while c ... end`, `x while c`. `contract` are the `InvariantNode`s and `DecreasesNode`s after the condition, and
    # `contract_location` is of their lines.
    ::Roupe::AST::WhileNode = ::Data.define(:predicate, :contract, :contract_location, :statements, :location); class ::Roupe::AST::WhileNode; def initialize(**fields); fields = { contract_location: nil, **fields }; super(**fields, contract: fields.fetch(:contract).freeze); end






    end

    # `until c ... end`, `x until c`
    ::Roupe::AST::UntilNode = ::Data.define(:predicate, :contract, :contract_location, :statements, :location); class ::Roupe::AST::UntilNode; def initialize(**fields); fields = { contract_location: nil, **fields }; super(**fields, contract: fields.fetch(:contract).freeze); end






    end

    # `break`, `break x`
    ::Roupe::AST::BreakNode = ::Data.define(:value, :location); class ::Roupe::AST::BreakNode; def initialize(**fields) = super(value: nil, **fields)
    end

    # `next`, `next x`
    ::Roupe::AST::NextNode = ::Data.define(:value, :location); class ::Roupe::AST::NextNode; def initialize(**fields) = super(value: nil, **fields)
    end

    # `return`, `return x`
    ::Roupe::AST::ReturnNode = ::Data.define(:value, :location); class ::Roupe::AST::ReturnNode; def initialize(**fields) = super(value: nil, **fields)
    end

    # `begin ... rescue ... else ... ensure ... end`, and the body of a method or a block that has `rescue` or `ensure`
    ::Roupe::AST::BeginNode = ::Data.define(:statements, :rescue_clauses, :else_clause, :ensure_clause, :location); class ::Roupe::AST::BeginNode; def initialize(**fields); fields = { else_clause: nil, ensure_clause: nil, **fields }; super(**fields, rescue_clauses: fields.fetch(:rescue_clauses).freeze); end






    end

    # `ensure ...` of `begin`, from `ensure`
    ::Roupe::AST::EnsureNode = ::Data.define(:statements, :location); class ::Roupe::AST::EnsureNode
    end

    # `rescue A, B => e`. `reference` is a `LocalVariableTargetNode`.
    ::Roupe::AST::RescueNode = ::Data.define(:exceptions, :reference, :statements, :location); class ::Roupe::AST::RescueNode; def initialize(**fields); fields = { reference: nil, **fields }; super(**fields, exceptions: fields.fetch(:exceptions).freeze); end





    end

    # `x rescue y`
    ::Roupe::AST::RescueModifierNode = ::Data.define(:expression, :rescue_expression, :location); class ::Roupe::AST::RescueModifierNode
    end

    # `dynamic { ... }` and `dynamic do ... end`. The locations of the braces or `do` and `end` are `opening_location`
    # and `closing_location`.
    ::Roupe::AST::DynamicNode = ::Data.define(:statements, :opening_location, :closing_location, :location); class ::Roupe::AST::DynamicNode





    end

    # `ractor [n, xs] { ... }`, whose body runs in another Ractor with copies of the variables. `variables` are
    # `LocalVariableReadNode`s, and `body` is a `BeginNode` when a `do` block has `rescue`.
    ::Roupe::AST::RactorNode = ::Data.define(:variables, :list_location, :body, :opening_location, :closing_location, :location); class ::Roupe::AST::RactorNode; def initialize(**fields); super(**fields, variables: fields.fetch(:variables).freeze); end







    end

    # --- Declarations

    # `class Box⟨T⟩ < Base ... end`. `type_parameters_location` is of `⟨ ⟩`, and `superclass` is a `Types::Name`.
    # `unchecked` is of `unchecked class Bug < StandardError`, a class of exceptions that are not checked.
    ::Roupe::AST::ClassNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :superclass, :visibility, :unchecked, :body, :location); class ::Roupe::AST::ClassNode; def initialize(**fields); fields = { type_parameters_location: nil, superclass: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze); end










    end

    # `module Shop ... end`
    ::Roupe::AST::ModuleNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :visibility, :body, :location); class ::Roupe::AST::ModuleNode; def initialize(**fields); fields = { type_parameters_location: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze); end








    end

    # `interface Each⟨T⟩ ... end`
    ::Roupe::AST::InterfaceNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :visibility, :body, :location); class ::Roupe::AST::InterfaceNode; def initialize(**fields); fields = { type_parameters_location: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze); end








    end

    # `extension Array⟨T⟩ ... end`, `extension Array⟨T⟩ where T < Comparable⟨T⟩ ... end`. `type` is a `Types::Name`,
    # and `constraints` are the `TypeConstraintNode`s after `where`.
    ::Roupe::AST::ExtensionNode = ::Data.define(:type, :constraints, :body, :location); class ::Roupe::AST::ExtensionNode; def initialize(**fields); super(**fields, constraints: fields.fetch(:constraints).freeze); end





    end

    # `T < Comparable⟨T⟩` after `where` of `extension`
    ::Roupe::AST::TypeConstraintNode = ::Data.define(:name, :upper_bound, :location); class ::Roupe::AST::TypeConstraintNode
    end

    # `data Point(x :: Integer, y :: Integer) ... end`. `fields_location` is of `( )`, and `new_visibility` is `:private`
    # with `private new`, whose location is `new_visibility_location`.
    ::Roupe::AST::DataNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :fields, :fields_location, :visibility, :new_visibility, :new_visibility_location, :body, :location); class ::Roupe::AST::DataNode; def initialize(**fields); fields = { type_parameters_location: nil, new_visibility_location: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze, fields: fields.fetch(:fields).freeze); end












    end

    # `x :: Integer`, `private note :: String?`, and `taken = [] :: Array⟨Symbol⟩` in the header of `data`, whose
    # `value` is the default value of the field, a literal
    ::Roupe::AST::DataFieldNode = ::Data.define(:name, :type, :visibility, :value, :location); class ::Roupe::AST::DataFieldNode; def initialize(**fields) = super(value: nil, **fields)






    end

    # `type cents = Integer`, `type pair⟨A, B⟩ = [A, B]`
    ::Roupe::AST::TypeAliasNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :type, :visibility, :location); class ::Roupe::AST::TypeAliasNode; def initialize(**fields); fields = { type_parameters_location: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze); end








    end

    # `T`, `out T`, `U < Comparable` in `⟨ ⟩`. `variance` is nil, `:out`, or `:in`.
    ::Roupe::AST::TypeParameterNode = ::Data.define(:name, :variance, :upper_bound, :location); class ::Roupe::AST::TypeParameterNode; def initialize(**fields) = super(variance: nil, upper_bound: nil, **fields)





    end

    # `private overridable def foo(x :: Integer) → Integer ... end`, `def self.parse(s :: String) → Email?`
    #
    # - `singleton` is true for `def self.foo`.
    # - `visibility` is `:public`, `:private`, or `:protected`.
    # - `modifier` is nil, `:overridable`, `:abstract`, `:override`, or `:redefine`.
    # - `pure` is a method that changes nothing, which the checker checks unless it is `trusted`. `final` is for
    #   `extern`.
    # - `type_parameters_location` is of `⟨ ⟩`.
    # - `contract` are the clauses in the lines after the signature: `RequiresNode`s, `EnsuresNode`s, `ModifiesNode`s,
    #   `RaisesNode`s, `DecreasesNode`s, `DivergesNode`s, `KeepsNode`s, `TakesNode`s, and `CallsNode`s, and
    #   `contract_location` is of their lines.
    # - `body` is nil for abstract and `extern` methods, and a `BeginNode` when the method has `rescue` or `ensure`.
    # - `formula` is the term of `pure def balance → Integer ≜ signed_sum(entries)`, of `Spec`: what the method
    #   returns, which the contracts read where they call it. It is nil for the other methods.
    ::Roupe::AST::DefNode = ::Data.define(:name, :name_location, :singleton, :visibility, :modifier, :final, :pure, :trusted, :type_parameters, :type_parameters_location, :parameters, :return_type, :formula, :contract, :contract_location, :body, :location); class ::Roupe::AST::DefNode; def initialize(**fields); fields = { modifier: nil, type_parameters_location: nil, parameters: nil, return_type: nil, formula: nil, contract_location: nil, body: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze, contract: fields.fetch(:contract).freeze); end


















    end

    # The parameters of a method, a block, or a lambda. `requireds` of a block may have `MultiTargetNode`s.
    ::Roupe::AST::ParametersNode = ::Data.define(:requireds, :optionals, :rest, :keywords, :keyword_rest, :block, :location); class ::Roupe::AST::ParametersNode; def initialize(**fields); fields = { rest: nil, keyword_rest: nil, block: nil, **fields }; super(**fields, requireds: fields.fetch(:requireds).freeze, optionals: fields.fetch(:optionals).freeze, keywords: fields.fetch(:keywords).freeze); end








    end

    # `id :: Integer`, and `item` in `|item|` whose `type` is nil
    ::Roupe::AST::RequiredParameterNode = ::Data.define(:name, :name_location, :type, :location); class ::Roupe::AST::RequiredParameterNode; def initialize(**fields) = super(type: nil, **fields)
    end

    # `limit = 10 :: Integer`
    ::Roupe::AST::OptionalParameterNode = ::Data.define(:name, :name_location, :value, :type, :location); class ::Roupe::AST::OptionalParameterNode; def initialize(**fields) = super(type: nil, **fields)






    end

    # `*tags :: Array⟨String⟩`. `type` is the type of the variable, and `operator_location` is of `*`.
    ::Roupe::AST::RestParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :location); class ::Roupe::AST::RestParameterNode; def initialize(**fields) = super(type: nil, **fields)






    end

    # `sku: :: String`. `name_location` includes the colon.
    ::Roupe::AST::RequiredKeywordParameterNode = ::Data.define(:name, :name_location, :type, :location); class ::Roupe::AST::RequiredKeywordParameterNode; def initialize(**fields) = super(type: nil, **fields)





    end

    # `quantity: 1 :: Integer`. `name_location` includes the colon.
    ::Roupe::AST::OptionalKeywordParameterNode = ::Data.define(:name, :name_location, :value, :type, :location); class ::Roupe::AST::OptionalKeywordParameterNode; def initialize(**fields) = super(type: nil, **fields)






    end

    # `**opts :: Hash⟨Symbol, String⟩`. `operator_location` is of `**`.
    ::Roupe::AST::KeywordRestParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :location); class ::Roupe::AST::KeywordRestParameterNode; def initialize(**fields) = super(type: nil, **fields)






    end

    # `&blk :: λ(String) → void`, `escaping &blk :: λ() → void`. `operator_location` is of `&`.
    ::Roupe::AST::BlockParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :escaping, :location); class ::Roupe::AST::BlockParameterNode; def initialize(**fields) = super(type: nil, **fields)







    end

    # `import A::B`, `import A::{B, C}`, `import A::B as X`. `namespace` is `A`, and `names` are the `ImportedNameNode`s.
    ::Roupe::AST::ImportNode = ::Data.define(:namespace, :names, :location); class ::Roupe::AST::ImportNode; def initialize(**fields); super(**fields, names: fields.fetch(:names).freeze); end
    end

    # `B` and `B as X` in `import`. `alias_name` is nil without `as`.
    ::Roupe::AST::ImportedNameNode = ::Data.define(:name, :alias_name, :location); class ::Roupe::AST::ImportedNameNode; def initialize(**fields) = super(alias_name: nil, **fields)
    end

    # `implements Each⟨Todo⟩`
    ::Roupe::AST::ImplementsNode = ::Data.define(:type, :location); class ::Roupe::AST::ImplementsNode
    end

    # `mix M`, `mix append: M`, `mix prepend: M`. `kind` is `:mix`, `:append`, or `:prepend`.
    ::Roupe::AST::MixNode = ::Data.define(:kind, :type, :location); class ::Roupe::AST::MixNode
    end

    # `self :: T` in a module
    ::Roupe::AST::SelfTypeNode = ::Data.define(:type, :location); class ::Roupe::AST::SelfTypeNode
    end

    # `extern "json" ... end`, `extern ... end`, `extern class Array⟨T⟩ ... end`. `feature` is nil for core.
    ::Roupe::AST::ExternNode = ::Data.define(:feature, :statements, :location); class ::Roupe::AST::ExternNode; def initialize(**fields); fields = { feature: nil, **fields }; super(**fields, feature: fields.fetch(:feature).freeze); end
    end

    # --- Contracts
    #
    # The formulas and terms are in `Roupe::AST::Spec`.

    # `requires amount > 0`
    ::Roupe::AST::RequiresNode = ::Data.define(:formula, :location); class ::Roupe::AST::RequiresNode
    end

    # `ensures result = @balance′`
    ::Roupe::AST::EnsuresNode = ::Data.define(:formula, :location); class ::Roupe::AST::EnsuresNode
    end

    # `modifies @balance, from.@balance, xs, state, cart.state`. `targets` are `Spec::InstanceVariable`s,
    # `Spec::Variable`s, and the `Spec::Call`s of the models of parameters.
    ::Roupe::AST::ModifiesNode = ::Data.define(:targets, :location); class ::Roupe::AST::ModifiesNode; def initialize(**fields); super(**fields, targets: fields.fetch(:targets).freeze); end
    end

    # `raises InsufficientFunds ensures @balance′ = @balance`. `types` are the `Types::Name`s of the checked exceptions,
    # and `formula` is the condition after `ensures`, which holds when the method raises one of them.
    # `raises Overdraft when amount > balance` has `condition` instead, the condition at the entry of the method with
    # which it raises one of them, before it changes anything, and without which it does not.
    ::Roupe::AST::RaisesNode = ::Data.define(:types, :formula, :condition, :location); class ::Roupe::AST::RaisesNode; def initialize(**fields); fields = { formula: nil, condition: nil, **fields }; super(**fields, types: fields.fetch(:types).freeze); end





    end

    # `decreases n`, `decreases xs.size, i`. `decreases trusted` of a method or of a loop has no terms, and is
    # `trusted`: that the method or the loop ends is not proved, and `roupe review` lists it.
    ::Roupe::AST::DecreasesNode = ::Data.define(:terms, :location, :trusted); class ::Roupe::AST::DecreasesNode; def initialize(**fields); fields = { trusted: false, **fields }; super(**fields, terms: fields.fetch(:terms).freeze); end
    end

    # `diverges` of a method that may not end, which its callers say too
    ::Roupe::AST::DivergesNode = ::Data.define(:location); class ::Roupe::AST::DivergesNode
    end

    # `blk keeps self, xs` of a method: its block, `block` the name of the parameter, does not change the objects of
    # `targets`, `Spec::Self` and `Spec::Variable`s of the parameters, each time it is called
    ::Roupe::AST::KeepsNode = ::Data.define(:block, :block_location, :targets, :location); class ::Roupe::AST::KeepsNode; def initialize(**fields); super(**fields, targets: fields.fetch(:targets).freeze); end





    end

    # `blk takes elements, object` of a method of `extern`: what its block, `block` the name of the parameter, is given,
    # by the parameters of the block in their order, of the state where the method begins: of each term of `targets`,
    # an element of a sequence, a member of a set, a value of a map, or the value of another term
    ::Roupe::AST::TakesNode = ::Data.define(:block, :block_location, :targets, :location); class ::Roupe::AST::TakesNode; def initialize(**fields); super(**fields, targets: fields.fetch(:targets).freeze); end





    end

    # `calls to_s of elements` of a method of `extern`: it calls the methods of `names` of the values of `target`, a
    # term, of each element of a sequence and each member of a set, or of the values of `type`, as `calls succ of T`,
    # one of which is nil, which can be methods of the program. `having`, of `calls == of other with to_str`, is the
    # name of a method that a class has where the method calls them of its objects, and nil where it calls them of
    # every value.
    ::Roupe::AST::CallsNode = ::Data.define(:names, :target, :type, :having, :location); class ::Roupe::AST::CallsNode; def initialize(**fields); fields = { target: nil, type: nil, having: nil, **fields }; super(**fields, names: fields.fetch(:names).freeze); end






    end

    # `model state :: :open | :ordered` in a class body: a part of the state of the objects as the contracts read it,
    # which the code does not see
    ::Roupe::AST::ModelNode = ::Data.define(:name, :name_location, :type, :location); class ::Roupe::AST::ModelNode





    end

    # `model state = @state` in a class body: the instance variable whose value the model is
    ::Roupe::AST::ModelValueNode = ::Data.define(:name, :name_location, :variable, :variable_location, :location); class ::Roupe::AST::ModelValueNode






    end

    # `measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount`: a
    # function of the specifications, which the contracts call and the code does not. `body` is a term or a formula of
    # `Spec`. `decreases` is the `DecreasesNode` in the line after the term, of a measure that calls itself.
    #
    # `least predicate means(n :: Symbol, t :: Symbol)`, with its rules in the lines after it, is a measure of `bool`
    # too, whose `rules` are `RuleNode`s and whose `body` is nil: it holds of the arguments that the rules derive, and
    # of no others. `return_type` is its `bool`. `least function means(n :: Symbol) → Symbol?` is a measure whose
    # rules give its values, of the arguments that they derive, and that is nil of the others.
    ::Roupe::AST::MeasureNode = ::Data.define(:name, :name_location, :parameters, :return_type, :body, :decreases, :rules, :location); class ::Roupe::AST::MeasureNode; def initialize(**fields); fields = { body: nil, decreases: nil, rules: nil, **fields }; super(**fields, parameters: fields.fetch(:parameters).freeze, rules: fields.fetch(:rules).freeze); end









    end

    # `| n ∈ aliases ∧ means(aliases[n], t) ⟹ means(n, t)` of a least predicate: the `conclusion`, a `Spec::Call` of
    # the predicate, holds where the formula of `premises` does, which is nil of a rule that is its conclusion only.
    # The names of the conclusion are the variables of the rule. A rule of a least function, `| n ∈ aliases ⟹
    # means(n) = means(aliases[n])`, has the term of its `value` too, which the function is of the arguments of the
    # conclusion.
    ::Roupe::AST::RuleNode = ::Data.define(:premises, :conclusion, :value, :location); class ::Roupe::AST::RuleNode; def initialize(**fields) = super(premises: nil, value: nil, **fields)
    end

    # `entry :: Entry` of a measure
    ::Roupe::AST::MeasureParameterNode = ::Data.define(:name, :type, :location); class ::Roupe::AST::MeasureParameterNode




    end

    # `lemma total_append(s :: seq⟨Entry⟩, t :: seq⟨Entry⟩)`, with `requires`, `ensures`, and `decreases` in the
    # lines after it: a statement of the specifications that its body proves, and that `assert φ by total_append(a, b)`
    # uses. `parameters` are `LemmaParameterNode`s, and `contract` the clauses. `body` is the statements of the proof,
    # the `AssertNode`s, `ProofLetNode`s, and `ProofIfNode`s before its `end`, and nil in a specification, where it has
    # none.
    ::Roupe::AST::LemmaNode = ::Data.define(:name, :name_location, :parameters, :contract, :body, :location); class ::Roupe::AST::LemmaNode; def initialize(**fields); fields = { body: nil, **fields }; super(**fields, parameters: fields.fetch(:parameters).freeze, contract: fields.fetch(:contract).freeze, body: fields.fetch(:body).freeze); end







    end

    # `s :: seq⟨Entry⟩` of a lemma, and `s` of a lemma of an implementation, whose types are in the specification
    ::Roupe::AST::LemmaParameterNode = ::Data.define(:name, :type, :location); class ::Roupe::AST::LemmaParameterNode; def initialize(**fields) = super(type: nil, **fields)




    end

    # `let full = placed(d, a, n)` in the body of a lemma: the name of the value of the term in the statements after it,
    # to the end of the proof or of the case of `if` where it is written
    ::Roupe::AST::ProofLetNode = ::Data.define(:name, :name_location, :value, :location); class ::Roupe::AST::ProofLetNode
    end

    # `if φ … else … end` in the body of a lemma: the statements of each case, with the formula or its negation.
    # `else_body` is empty without `else`, and an `elsif` is a `ProofIfNode` in it.
    ::Roupe::AST::ProofIfNode = ::Data.define(:condition, :then_body, :else_body, :location); class ::Roupe::AST::ProofIfNode; def initialize(**fields); super(**fields, then_body: fields.fetch(:then_body).freeze, else_body: fields.fetch(:else_body).freeze); end





    end

    # `invariant @balance ≥ 0` in a class body, and after the condition of `while`
    ::Roupe::AST::InvariantNode = ::Data.define(:formula, :location); class ::Roupe::AST::InvariantNode
    end

    # `constraint φ` in a class body: what holds of the state where a method begins and the state where it ends
    ::Roupe::AST::ConstraintNode = ::Data.define(:formula, :location); class ::Roupe::AST::ConstraintNode
    end

    # `assert x ≠ nil`, which the checker proves, and which holds after it. `lemma` is the `Spec::Call` of
    # `assert φ by total_append(s, t)`, whose preconditions are proved, and what it states of the arguments is a fact
    # of the proof of `φ` only, and nil without `by`.
    ::Roupe::AST::AssertNode = ::Data.define(:formula, :lemma, :location); class ::Roupe::AST::AssertNode; def initialize(**fields) = super(lemma: nil, **fields)
    end

    # `check! x ≠ nil`, which the program checks when it runs
    ::Roupe::AST::CheckNode = ::Data.define(:formula, :location); class ::Roupe::AST::CheckNode
    end

    # The body of a method, or the proof of a lemma, in the declarations that the check of another body reads: it is
    # there, and what it is is not read. A walk of the fields of the nodes that comes to it raises.
    ::Roupe::AST::ElidedNode = ::Data.define(:location); class ::Roupe::AST::ElidedNode
      def to_h
        raise "the body at #{location} is not read where another is checked"
      end
    end
  end
end
