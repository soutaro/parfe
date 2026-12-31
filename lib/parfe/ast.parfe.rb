# shareable_constant_value: literal

module Parfe
  # The syntax tree of Parfe programs.
  #
  # The nodes follow Prism's, without the ones for Ruby features Parfe does not support, and with the ones for Parfe's
  # declarations. Prism's wrapper nodes (`ArgumentsNode`, `BlockParametersNode`, ...) become arrays and fields, and the
  # operator assignments for each kind of target become one `OperatorWriteNode`.
  #
  # Every node has its whole `location`, and declarations and calls have the `name_location` that diagnostics point at.
  # The other `*_location`s are of the tokens around the types, such as `⟨ ⟩` and `raises`, which the Ruby output erases.
  # The tree keeps the meaning but not the layout, such as parentheses of calls or `do ... end` versus `{ }`;
  # the formatter decides how to print it. Names are Symbols. Types are in `Parfe::AST::Types`.
  module AST
    # The key of a method or a lemma in a table: the name of its file and where it begins there. Only the parser makes
    # them, so two of a file do not begin at the same place. A node that `with` makes of it has its key too, as the
    # method of an implementation that the linker gives the types of its declaration.


    # A node of the syntax tree




















    # A target of a multiple assignment, or a parameter of a block, which can take a list too: `|a, (b, c)|`


    # A clause of the contract of a method or of a lemma, in the lines after its signature



    # A statement of the proof of a lemma


    # The whole file
    ::Parfe::AST::ProgramNode = ::Data.define(:statements, :location); class ::Parfe::AST::ProgramNode
    end

    # A sequence of statements: the body of a class, a method, a block, or a branch
    ::Parfe::AST::StatementsNode = ::Data.define(:body, :location); class ::Parfe::AST::StatementsNode; def initialize(body:, location:) = super(body: body.freeze, location: location)
    end

    # --- Literals

    ::Parfe::AST::NilNode = ::Data.define(:location); class ::Parfe::AST::NilNode
    end
    ::Parfe::AST::TrueNode = ::Data.define(:location); class ::Parfe::AST::TrueNode
    end
    ::Parfe::AST::FalseNode = ::Data.define(:location); class ::Parfe::AST::FalseNode
    end
    ::Parfe::AST::SelfNode = ::Data.define(:location); class ::Parfe::AST::SelfNode
    end

    # `1`, `0x1F`, `1_000`
    ::Parfe::AST::IntegerNode = ::Data.define(:value, :location); class ::Parfe::AST::IntegerNode
    end

    # `1.5`, `1e3`
    ::Parfe::AST::FloatNode = ::Data.define(:value, :location); class ::Parfe::AST::FloatNode
    end

    # `"foo"`, `'foo'`, `?a`, `%q(foo)`, `<<~EOS`, and the literal parts of interpolated strings. `value` is unescaped.
    # The `location` of a heredoc is of `<<~EOS`, and `heredoc_location` of its body and of the line of `EOS`, which come
    # after the line of `<<~EOS`. It is nil for the other literals.
    ::Parfe::AST::StringNode = ::Data.define(:value, :location, :heredoc_location); class ::Parfe::AST::StringNode; def initialize(value:, location:, heredoc_location: nil) = super(value: value.freeze, location: location, heredoc_location: heredoc_location)
    end

    # `"a#{b}c"`, `"a" "b"`, and a heredoc with interpolation. `parts` are `StringNode`s and `EmbeddedStatementsNode`s.
    ::Parfe::AST::InterpolatedStringNode = ::Data.define(:parts, :location, :heredoc_location); class ::Parfe::AST::InterpolatedStringNode; def initialize(parts:, location:, heredoc_location: nil) = super(parts: parts.freeze, location: location, heredoc_location: heredoc_location)
    end

    # `#{...}` in an interpolated literal
    ::Parfe::AST::EmbeddedStatementsNode = ::Data.define(:statements, :location); class ::Parfe::AST::EmbeddedStatementsNode; def initialize(statements: nil, location:) = super(statements: statements, location: location)
    end

    # `:foo`, `:"foo bar"`, and the elements of `%i[]`
    ::Parfe::AST::SymbolNode = ::Data.define(:value, :location); class ::Parfe::AST::SymbolNode
    end

    # `:"a#{b}"`
    ::Parfe::AST::InterpolatedSymbolNode = ::Data.define(:parts, :location); class ::Parfe::AST::InterpolatedSymbolNode; def initialize(parts:, location:) = super(parts: parts.freeze, location: location)
    end

    # `/a+/i`. `source` is the pattern as written, and `options` the flags (`"i"`).
    ::Parfe::AST::RegularExpressionNode = ::Data.define(:source, :options, :location); class ::Parfe::AST::RegularExpressionNode; def initialize(source:, options:, location:) = super(source: source.freeze, options: options.freeze, location: location)
    end

    # `/a#{b}/i`
    ::Parfe::AST::InterpolatedRegularExpressionNode = ::Data.define(:parts, :options, :location); class ::Parfe::AST::InterpolatedRegularExpressionNode; def initialize(parts:, options:, location:) = super(parts: parts.freeze, options: options.freeze, location: location)
    end

    # `[1, 2]`, `%w[a b]`
    ::Parfe::AST::ArrayNode = ::Data.define(:elements, :location); class ::Parfe::AST::ArrayNode; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
    end

    # `{ a: 1, "b" => 2, **opts }`. `elements` are `AssocNode`s and `AssocSplatNode`s.
    ::Parfe::AST::HashNode = ::Data.define(:elements, :location); class ::Parfe::AST::HashNode; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
    end

    # The keyword arguments of a call without braces: `f(a: 1, **opts)`
    ::Parfe::AST::KeywordHashNode = ::Data.define(:elements, :location); class ::Parfe::AST::KeywordHashNode; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
    end

    # `a: 1`, `"a" => 1`, and `a:` that stands for `a: a`
    ::Parfe::AST::AssocNode = ::Data.define(:key, :value, :location); class ::Parfe::AST::AssocNode
    end

    # `**opts` in a hash
    ::Parfe::AST::AssocSplatNode = ::Data.define(:value, :location); class ::Parfe::AST::AssocSplatNode
    end

    # `1..2`, `1...n`, `1..`
    ::Parfe::AST::RangeNode = ::Data.define(:left, :right, :exclude_end, :location); class ::Parfe::AST::RangeNode; def initialize(left: nil, right: nil, exclude_end:, location:) = super(left: left, right: right, exclude_end: exclude_end, location: location)
    end

    # `->(x :: Integer) { x + 1 }`
    ::Parfe::AST::LambdaNode = ::Data.define(:parameters, :body, :location); class ::Parfe::AST::LambdaNode; def initialize(parameters: nil, body:, location:) = super(parameters: parameters, body: body, location: location)
    end

    # --- Variables and constants

    # `x`
    ::Parfe::AST::LocalVariableReadNode = ::Data.define(:name, :location); class ::Parfe::AST::LocalVariableReadNode
    end

    # `x = 1`, which assigns to a `var`
    ::Parfe::AST::LocalVariableWriteNode = ::Data.define(:name, :value, :location); class ::Parfe::AST::LocalVariableWriteNode
    end

    # `x` in `let x = 1`, `a, b = pair`, `x += 1`, and `rescue => e`
    ::Parfe::AST::LocalVariableTargetNode = ::Data.define(:name, :location); class ::Parfe::AST::LocalVariableTargetNode
    end

    # `let x = 1`, `var count = 0`, `let a, b = pair`. `kind` is `:let` or `:var`, and `target` is a
    # `LocalVariableTargetNode` or a `MultiTargetNode`.
    ::Parfe::AST::LocalVariableDeclarationNode = ::Data.define(:kind, :target, :value, :location); class ::Parfe::AST::LocalVariableDeclarationNode





    end

    # `@x`
    ::Parfe::AST::InstanceVariableReadNode = ::Data.define(:name, :location); class ::Parfe::AST::InstanceVariableReadNode
    end

    # `@x = 1`
    ::Parfe::AST::InstanceVariableWriteNode = ::Data.define(:name, :value, :location); class ::Parfe::AST::InstanceVariableWriteNode
    end

    # `@x` in `@x += 1`
    ::Parfe::AST::InstanceVariableTargetNode = ::Data.define(:name, :location); class ::Parfe::AST::InstanceVariableTargetNode
    end

    # `let @id :: Integer`, `var @note :: String?` in a class body. `kind` is `:let` or `:var`, and `untracked` is true
    # for `untracked var @cache :: Integer?`, which no contract reads and `modifies` does not say.
    ::Parfe::AST::InstanceVariableDeclarationNode = ::Data.define(:kind, :name, :type, :untracked, :location); class ::Parfe::AST::InstanceVariableDeclarationNode; def initialize(kind:, name:, type:, untracked: false, location:) = super(kind: kind, name: name, type: type, untracked: untracked, location: location)






    end

    # `Foo`
    ::Parfe::AST::ConstantReadNode = ::Data.define(:name, :location); class ::Parfe::AST::ConstantReadNode
    end

    # `Foo::Bar`, and `::Foo` whose `parent` is nil
    ::Parfe::AST::ConstantPathNode = ::Data.define(:parent, :name, :location); class ::Parfe::AST::ConstantPathNode; def initialize(parent: nil, name:, location:) = super(parent: parent, name: name, location: location)
    end

    # `MAX_ITEMS = 100 :: Integer`
    ::Parfe::AST::ConstantWriteNode = ::Data.define(:name, :value, :location); class ::Parfe::AST::ConstantWriteNode
    end

    # `VERSION :: String` in `extern`
    ::Parfe::AST::ConstantDeclarationNode = ::Data.define(:name, :type, :location); class ::Parfe::AST::ConstantDeclarationNode
    end

    # --- Assignments

    # `a, b = pair`, `first, *rest = list`, `cond, *whens, last = list`. Only local variables are assigned:
    # `lefts` and `rights` are `LocalVariableTargetNode`s and `MultiTargetNode`s, and `rest` is a `LocalVariableTargetNode`,
    # of the types of the targets of block parameters, which the parser reads with them.
    ::Parfe::AST::MultiWriteNode = ::Data.define(:lefts, :rest, :rights, :value, :location); class ::Parfe::AST::MultiWriteNode; def initialize(lefts:, rest: nil, rights:, value:, location:) = super(lefts: lefts.freeze, rest: rest, rights: rights.freeze, value: value, location: location)






    end

    # `a, b` in `let a, b = pair`, and `(a, b)` nested in a multiple assignment or in block parameters
    # (`|(key, value), index|`). The variables are `RequiredParameterNode`s in block parameters, and
    # `LocalVariableTargetNode`s elsewhere.
    ::Parfe::AST::MultiTargetNode = ::Data.define(:lefts, :rest, :rights, :location); class ::Parfe::AST::MultiTargetNode; def initialize(lefts:, rest: nil, rights:, location:) = super(lefts: lefts.freeze, rest: rest, rights: rights.freeze, location: location)





    end

    # `a.b` in `a.b ||= c`
    ::Parfe::AST::CallTargetNode = ::Data.define(:receiver, :name, :safe_navigation, :location); class ::Parfe::AST::CallTargetNode
    end

    # `a[i]` in `a[i] += 1`
    ::Parfe::AST::IndexTargetNode = ::Data.define(:receiver, :arguments, :location); class ::Parfe::AST::IndexTargetNode; def initialize(receiver:, arguments:, location:) = super(receiver: receiver, arguments: arguments.freeze, location: location)
    end

    # `x += 1`, `@cache ||= {}`, `h[k] ||= []`, `a.b &&= c`. `operator` is `:+`, `:"||"`, `:"&&"`, and so on.
    ::Parfe::AST::OperatorWriteNode = ::Data.define(:target, :operator, :value, :location); class ::Parfe::AST::OperatorWriteNode





    end

    # --- Calls

    # `foo.bar(1) { ... }`, `a + b`, `-x` (`:-@`), `!x`, `a[i]` (`:[]`), `a.b = c` (`:b=`), `a[i] = v` (`:[]=`),
    # `xs.map⟨Integer⟩ { ... }`. `type_arguments_location` is of `⟨ ⟩`, and `block` is a `BlockNode` or a
    # `BlockArgumentNode`.
    ::Parfe::AST::CallNode = ::Data.define(:receiver, :name, :name_location, :type_arguments, :type_arguments_location, :arguments, :block, :safe_navigation, :location); class ::Parfe::AST::CallNode; def initialize(receiver: nil, name:, name_location:, type_arguments:, type_arguments_location: nil, arguments:, block: nil, safe_navigation:, location:) = super(receiver: receiver, name: name, name_location: name_location, type_arguments: type_arguments.freeze, type_arguments_location: type_arguments_location, arguments: arguments.freeze, block: block, safe_navigation: safe_navigation, location: location)










    end

    # `{ |x| ... }` and `do |x| ... end`. `body` is a `BeginNode` when the block has `rescue`.
    ::Parfe::AST::BlockNode = ::Data.define(:parameters, :body, :location); class ::Parfe::AST::BlockNode; def initialize(parameters: nil, body:, location:) = super(parameters: parameters, body: body, location: location)
    end

    # `&blk`, `&:price`
    ::Parfe::AST::BlockArgumentNode = ::Data.define(:expression, :location); class ::Parfe::AST::BlockArgumentNode
    end

    # `*args` in a call or an array
    ::Parfe::AST::SplatNode = ::Data.define(:expression, :location); class ::Parfe::AST::SplatNode
    end

    # `super(x)`. Parfe has no `super` without arguments.
    ::Parfe::AST::SuperNode = ::Data.define(:arguments, :block, :location); class ::Parfe::AST::SuperNode; def initialize(arguments:, block: nil, location:) = super(arguments: arguments.freeze, block: block, location: location)
    end

    # `yield x, y`
    ::Parfe::AST::YieldNode = ::Data.define(:arguments, :location); class ::Parfe::AST::YieldNode; def initialize(arguments:, location:) = super(arguments: arguments.freeze, location: location)
    end

    # `new Point(x: 1, y: 2)`, `new Hash⟨String, Integer⟩`, and `new self(...)` whose `type` is `Types::Self`
    # `positional` is of a value of a `data` that a formula writes with its fields in their order, `Entry(:deposit, 70)`,
    # in the code of a `DefinitionNode`.
    ::Parfe::AST::NewNode = ::Data.define(:type, :arguments, :block, :positional, :location); class ::Parfe::AST::NewNode; def initialize(type:, arguments:, block: nil, positional: false, location:) = super(type: type, arguments: arguments.freeze, block: block, positional: positional, location: location)






    end

    # `e :: T`
    ::Parfe::AST::AnnotationNode = ::Data.define(:expression, :type, :location); class ::Parfe::AST::AnnotationNode
    end

    # `a && b`, `a and b`
    ::Parfe::AST::AndNode = ::Data.define(:left, :right, :location); class ::Parfe::AST::AndNode
    end

    # `a || b`, `a or b`
    ::Parfe::AST::OrNode = ::Data.define(:left, :right, :location); class ::Parfe::AST::OrNode
    end

    # `(a)`, `(a; b)`
    ::Parfe::AST::ParenthesesNode = ::Data.define(:body, :location); class ::Parfe::AST::ParenthesesNode; def initialize(body: nil, location:) = super(body: body, location: location)
    end

    # --- Control flow

    # `if`, `elsif`, `x if c`, and `c ? a : b`. `subsequent` is the `IfNode` of `elsif`, or the `ElseNode`.
    ::Parfe::AST::IfNode = ::Data.define(:predicate, :statements, :subsequent, :location); class ::Parfe::AST::IfNode; def initialize(predicate:, statements:, subsequent: nil, location:) = super(predicate: predicate, statements: statements, subsequent: subsequent, location: location)





    end

    # `else ...` of `if`, `unless`, `case`, and `begin`, from `else`, and `: b` of `c ? a : b`
    ::Parfe::AST::ElseNode = ::Data.define(:statements, :location); class ::Parfe::AST::ElseNode
    end

    # `unless c ... else ... end`, `x unless c`
    ::Parfe::AST::UnlessNode = ::Data.define(:predicate, :statements, :else_clause, :location); class ::Parfe::AST::UnlessNode; def initialize(predicate:, statements:, else_clause: nil, location:) = super(predicate: predicate, statements: statements, else_clause: else_clause, location: location)
    end

    # `case x when A then ... else ... end`
    ::Parfe::AST::CaseNode = ::Data.define(:predicate, :conditions, :else_clause, :location); class ::Parfe::AST::CaseNode; def initialize(predicate: nil, conditions:, else_clause: nil, location:) = super(predicate: predicate, conditions: conditions.freeze, else_clause: else_clause, location: location)





    end

    # `when A, B then ...`
    ::Parfe::AST::WhenNode = ::Data.define(:conditions, :statements, :location); class ::Parfe::AST::WhenNode; def initialize(conditions:, statements:, location:) = super(conditions: conditions.freeze, statements: statements, location: location)
    end

    # `while c ... end`, `x while c`. `contract` are the `InvariantNode`s and `DecreasesNode`s after the condition, and
    # `contract_location` is of their lines.
    ::Parfe::AST::WhileNode = ::Data.define(:predicate, :contract, :contract_location, :statements, :location); class ::Parfe::AST::WhileNode; def initialize(predicate:, contract:, contract_location: nil, statements:, location:) = super(predicate: predicate, contract: contract.freeze, contract_location: contract_location, statements: statements, location: location)






    end

    # `until c ... end`, `x until c`
    ::Parfe::AST::UntilNode = ::Data.define(:predicate, :contract, :contract_location, :statements, :location); class ::Parfe::AST::UntilNode; def initialize(predicate:, contract:, contract_location: nil, statements:, location:) = super(predicate: predicate, contract: contract.freeze, contract_location: contract_location, statements: statements, location: location)






    end

    # `break`, `break x`
    ::Parfe::AST::BreakNode = ::Data.define(:value, :location); class ::Parfe::AST::BreakNode; def initialize(value: nil, location:) = super(value: value, location: location)
    end

    # `next`, `next x`
    ::Parfe::AST::NextNode = ::Data.define(:value, :location); class ::Parfe::AST::NextNode; def initialize(value: nil, location:) = super(value: value, location: location)
    end

    # `return`, `return x`
    ::Parfe::AST::ReturnNode = ::Data.define(:value, :location); class ::Parfe::AST::ReturnNode; def initialize(value: nil, location:) = super(value: value, location: location)
    end

    # `begin ... rescue ... else ... ensure ... end`, and the body of a method or a block that has `rescue` or `ensure`
    ::Parfe::AST::BeginNode = ::Data.define(:statements, :rescue_clauses, :else_clause, :ensure_clause, :location); class ::Parfe::AST::BeginNode; def initialize(statements:, rescue_clauses:, else_clause: nil, ensure_clause: nil, location:) = super(statements: statements, rescue_clauses: rescue_clauses.freeze, else_clause: else_clause, ensure_clause: ensure_clause, location: location)






    end

    # `ensure ...` of `begin`, from `ensure`
    ::Parfe::AST::EnsureNode = ::Data.define(:statements, :location); class ::Parfe::AST::EnsureNode
    end

    # `rescue A, B => e`. `reference` is a `LocalVariableTargetNode`.
    ::Parfe::AST::RescueNode = ::Data.define(:exceptions, :reference, :statements, :location); class ::Parfe::AST::RescueNode; def initialize(exceptions:, reference: nil, statements:, location:) = super(exceptions: exceptions.freeze, reference: reference, statements: statements, location: location)





    end

    # `x rescue y`
    ::Parfe::AST::RescueModifierNode = ::Data.define(:expression, :rescue_expression, :location); class ::Parfe::AST::RescueModifierNode
    end

    # `ractor [n, xs] { ... }`, whose body runs in another Ractor with copies of the variables. `variables` are
    # `LocalVariableReadNode`s, and `body` is a `BeginNode` when a `do` block has `rescue`.
    ::Parfe::AST::RactorNode = ::Data.define(:variables, :list_location, :body, :opening_location, :closing_location, :location); class ::Parfe::AST::RactorNode; def initialize(variables:, list_location:, body:, opening_location:, closing_location:, location:) = super(variables: variables.freeze, list_location: list_location, body: body, opening_location: opening_location, closing_location: closing_location, location: location)







    end

    # --- Declarations

    # `class Box⟨T⟩ < Base ... end`. `type_parameters_location` is of `⟨ ⟩`, and `superclass` is a `Types::Name`.
    # `unchecked` is of `unchecked class Bug < StandardError`, a class of exceptions that are not checked.
    ::Parfe::AST::ClassNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :superclass, :visibility, :unchecked, :body, :location); class ::Parfe::AST::ClassNode; def initialize(name:, name_location:, type_parameters:, type_parameters_location: nil, superclass: nil, visibility:, unchecked:, body:, location:) = super(name: name, name_location: name_location, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, superclass: superclass, visibility: visibility, unchecked: unchecked, body: body, location: location)










    end

    # `module Shop ... end`
    ::Parfe::AST::ModuleNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :visibility, :body, :location); class ::Parfe::AST::ModuleNode; def initialize(name:, name_location:, type_parameters:, type_parameters_location: nil, visibility:, body:, location:) = super(name: name, name_location: name_location, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, visibility: visibility, body: body, location: location)








    end

    # `interface Each⟨T⟩ ... end`
    ::Parfe::AST::InterfaceNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :visibility, :body, :location); class ::Parfe::AST::InterfaceNode; def initialize(name:, name_location:, type_parameters:, type_parameters_location: nil, visibility:, body:, location:) = super(name: name, name_location: name_location, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, visibility: visibility, body: body, location: location)








    end

    # `data Point(x :: Integer, y :: Integer) ... end`. `fields_location` is of `( )`, and `new_visibility` is `:private`
    # with `private new`, whose location is `new_visibility_location`.
    ::Parfe::AST::DataNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :fields, :fields_location, :visibility, :new_visibility, :new_visibility_location, :body, :location); class ::Parfe::AST::DataNode; def initialize(name:, name_location:, type_parameters:, type_parameters_location: nil, fields:, fields_location:, visibility:, new_visibility:, new_visibility_location: nil, body:, location:) = super(name: name, name_location: name_location, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, fields: fields.freeze, fields_location: fields_location, visibility: visibility, new_visibility: new_visibility, new_visibility_location: new_visibility_location, body: body, location: location)












    end

    # `x :: Integer`, `private note :: String?`, and `taken = [] :: Array⟨Symbol⟩` in the header of `data`, whose
    # `value` is the default value of the field, a literal
    ::Parfe::AST::DataFieldNode = ::Data.define(:name, :type, :visibility, :value, :location); class ::Parfe::AST::DataFieldNode; def initialize(name:, type:, visibility:, value: nil, location:) = super(name: name, type: type, visibility: visibility, value: value, location: location)






    end

    # `model data subst(types :: map⟨Symbol, Integer⟩, size :: Integer)`: a value of the specifications with its fields,
    # which the contracts write and the code does not. Its fields are public and have no default values.
    ::Parfe::AST::ModelDataNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :fields, :fields_location, :location); class ::Parfe::AST::ModelDataNode; def initialize(name:, name_location:, type_parameters:, type_parameters_location: nil, fields:, fields_location:, location:) = super(name: name, name_location: name_location, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, fields: fields.freeze, fields_location: fields_location, location: location)








    end

    # `type cents = Integer`, `type pair⟨A, B⟩ = [A, B]`
    ::Parfe::AST::TypeAliasNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :type, :visibility, :location); class ::Parfe::AST::TypeAliasNode; def initialize(name:, name_location:, type_parameters:, type_parameters_location: nil, type:, visibility:, location:) = super(name: name, name_location: name_location, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, type: type, visibility: visibility, location: location)








    end

    # `T`, `out T`, `U < Comparable` in `⟨ ⟩`. `variance` is nil, `:out`, or `:in`.
    ::Parfe::AST::TypeParameterNode = ::Data.define(:name, :variance, :upper_bound, :location); class ::Parfe::AST::TypeParameterNode; def initialize(name:, variance: nil, upper_bound: nil, location:) = super(name: name, variance: variance, upper_bound: upper_bound, location: location)





    end

    # `private overridable def foo(x :: Integer) → Integer ... end`, `def self.parse(s :: String) → Email?`
    #
    # - `singleton` is true for `def self.foo`.
    # - `visibility` is `:public`, `:private`, or `:protected`.
    # - `modifier` is nil, `:overridable`, `:abstract`, `:override`, or `:redefine`.
    # - `final` is for `extern`.
    # - `type_parameters_location` is of `⟨ ⟩`.
    # - `contract` are the clauses in the lines after the signature: `RequiresNode`s, `EnsuresNode`s, `ModifiesNode`s,
    #   `RaisesNode`s, `DecreasesNode`s, `DivergesNode`s, `KeepsNode`s, `TakesNode`s, `LeavesNode`s, and `CallsNode`s, and
    #   `contract_location` is of their lines.
    # - `body` is nil for abstract and `extern` methods and those of an interface, a `BeginNode` when the method has
    #   `rescue` or `ensure`, and a `DefinitionNode` when the method has a formula that the Ruby can compute and no
    #   other body.
    # - `formula` is the term of `def balance → Integer ≜ signed_sum(entries)`, of `Spec`: what the method
    #   returns, which the contracts read where they call it. It is nil for the other methods.
    ::Parfe::AST::DefNode = ::Data.define(:name, :name_location, :singleton, :visibility, :modifier, :final, :type_parameters, :type_parameters_location, :parameters, :return_type, :formula, :contract, :contract_location, :body, :location); class ::Parfe::AST::DefNode; def initialize(name:, name_location:, singleton:, visibility:, modifier: nil, final:, type_parameters:, type_parameters_location: nil, parameters: nil, return_type: nil, formula: nil, contract:, contract_location: nil, body: nil, location:) = super(name: name, name_location: name_location, singleton: singleton, visibility: visibility, modifier: modifier, final: final, type_parameters: type_parameters.freeze, type_parameters_location: type_parameters_location, parameters: parameters, return_type: return_type, formula: formula, contract: contract.freeze, contract_location: contract_location, body: body, location: location)
















    end

    # The parameters of a method, a block, or a lambda. `requireds` of a block may have `MultiTargetNode`s.
    ::Parfe::AST::ParametersNode = ::Data.define(:requireds, :optionals, :rest, :keywords, :keyword_rest, :block, :location); class ::Parfe::AST::ParametersNode; def initialize(requireds:, optionals:, rest: nil, keywords:, keyword_rest: nil, block: nil, location:) = super(requireds: requireds.freeze, optionals: optionals.freeze, rest: rest, keywords: keywords.freeze, keyword_rest: keyword_rest, block: block, location: location)








    end

    # `id :: Integer`, and `item` in `|item|` whose `type` is nil
    ::Parfe::AST::RequiredParameterNode = ::Data.define(:name, :name_location, :type, :location); class ::Parfe::AST::RequiredParameterNode; def initialize(name:, name_location:, type: nil, location:) = super(name: name, name_location: name_location, type: type, location: location)
    end

    # `limit = 10 :: Integer`
    ::Parfe::AST::OptionalParameterNode = ::Data.define(:name, :name_location, :value, :type, :location); class ::Parfe::AST::OptionalParameterNode; def initialize(name:, name_location:, value:, type: nil, location:) = super(name: name, name_location: name_location, value: value, type: type, location: location)






    end

    # `*tags :: Array⟨String⟩`. `type` is the type of the variable, and `operator_location` is of `*`.
    ::Parfe::AST::RestParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :location); class ::Parfe::AST::RestParameterNode; def initialize(name:, name_location:, operator_location:, type: nil, location:) = super(name: name, name_location: name_location, operator_location: operator_location, type: type, location: location)






    end

    # `sku: :: String`. `name_location` includes the colon.
    ::Parfe::AST::RequiredKeywordParameterNode = ::Data.define(:name, :name_location, :type, :location); class ::Parfe::AST::RequiredKeywordParameterNode; def initialize(name:, name_location:, type: nil, location:) = super(name: name, name_location: name_location, type: type, location: location)





    end

    # `quantity: 1 :: Integer`. `name_location` includes the colon.
    ::Parfe::AST::OptionalKeywordParameterNode = ::Data.define(:name, :name_location, :value, :type, :location); class ::Parfe::AST::OptionalKeywordParameterNode; def initialize(name:, name_location:, value:, type: nil, location:) = super(name: name, name_location: name_location, value: value, type: type, location: location)






    end

    # `**opts :: Hash⟨Symbol, String⟩`. `operator_location` is of `**`.
    ::Parfe::AST::KeywordRestParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :location); class ::Parfe::AST::KeywordRestParameterNode; def initialize(name:, name_location:, operator_location:, type: nil, location:) = super(name: name, name_location: name_location, operator_location: operator_location, type: type, location: location)






    end

    # `&blk :: λ(String) → void`, `escaping &blk :: λ() → void`. `operator_location` is of `&`.
    ::Parfe::AST::BlockParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :escaping, :location); class ::Parfe::AST::BlockParameterNode; def initialize(name:, name_location:, operator_location:, type: nil, escaping:, location:) = super(name: name, name_location: name_location, operator_location: operator_location, type: type, escaping: escaping, location: location)







    end

    # `import A::B`, `import A::{B, C}`, `import A::B as X`. `namespace` is `A`, and `names` are the `ImportedNameNode`s.
    ::Parfe::AST::ImportNode = ::Data.define(:namespace, :names, :location); class ::Parfe::AST::ImportNode; def initialize(namespace:, names:, location:) = super(namespace: namespace, names: names.freeze, location: location)
    end

    # `B` and `B as X` in `import`. `alias_name` is nil without `as`.
    ::Parfe::AST::ImportedNameNode = ::Data.define(:name, :alias_name, :location); class ::Parfe::AST::ImportedNameNode; def initialize(name:, alias_name: nil, location:) = super(name: name, alias_name: alias_name, location: location)
    end

    # `implements Each⟨Todo⟩`
    ::Parfe::AST::ImplementsNode = ::Data.define(:type, :location); class ::Parfe::AST::ImplementsNode
    end

    # `mix M`, `mix append: M`, `mix prepend: M`. `kind` is `:mix`, `:append`, or `:prepend`.
    ::Parfe::AST::MixNode = ::Data.define(:kind, :type, :location); class ::Parfe::AST::MixNode
    end

    # `self :: T` in a module
    ::Parfe::AST::SelfTypeNode = ::Data.define(:type, :location); class ::Parfe::AST::SelfTypeNode
    end

    # `extern "json" ... end`, `extern ... end`, `extern class Array⟨T⟩ ... end`. `feature` is nil for core.
    ::Parfe::AST::ExternNode = ::Data.define(:feature, :statements, :location); class ::Parfe::AST::ExternNode; def initialize(feature: nil, statements:, location:) = super(feature: feature.freeze, statements: statements, location: location)
    end

    # --- Contracts
    #
    # The formulas and terms are in `Parfe::AST::Spec`.

    # `requires amount > 0`
    ::Parfe::AST::RequiresNode = ::Data.define(:formula, :location); class ::Parfe::AST::RequiresNode
    end

    # `ensures result = @balance′`, and `ensures ∀ u :: Entry. φ`, whose `variables` are of every value of their types,
    # as those of a lemma
    ::Parfe::AST::EnsuresNode = ::Data.define(:formula, :variables, :location); class ::Parfe::AST::EnsuresNode; def initialize(formula:, variables: [].freeze, location:) = super(formula: formula, variables: variables.freeze, location: location)
    end

    # `modifies @balance, from.@balance, xs, state, cart.state`. `targets` are `Spec::InstanceVariable`s,
    # `Spec::Variable`s, and the `Spec::Call`s of the models of parameters.
    ::Parfe::AST::ModifiesNode = ::Data.define(:targets, :location); class ::Parfe::AST::ModifiesNode; def initialize(targets:, location:) = super(targets: targets.freeze, location: location)
    end

    # `raises InsufficientFunds ensures @balance′ = @balance`. `types` are the `Types::Name`s of the checked exceptions,
    # and `formula` is the condition after `ensures`, which holds when the method raises one of them.
    # `raises Overdraft when amount > balance` has `condition` instead, the condition at the entry of the method with
    # which it raises one of them, before it changes anything, and without which it does not.
    ::Parfe::AST::RaisesNode = ::Data.define(:types, :formula, :condition, :location); class ::Parfe::AST::RaisesNode; def initialize(types:, formula: nil, condition: nil, location:) = super(types: types.freeze, formula: formula, condition: condition, location: location)





    end

    # `decreases n`, `decreases xs.size, i`. `decreases trusted` of a method or of a loop has no terms, and is
    # `trusted`: that the method or the loop ends is not proved, and `parfe review` lists it.
    ::Parfe::AST::DecreasesNode = ::Data.define(:terms, :location, :trusted); class ::Parfe::AST::DecreasesNode; def initialize(terms:, location:, trusted: false) = super(terms: terms.freeze, location: location, trusted: trusted)
    end

    # `diverges` of a method that may not end, which its callers say too
    ::Parfe::AST::DivergesNode = ::Data.define(:location); class ::Parfe::AST::DivergesNode
    end

    # `blk keeps self, xs` of a method: its block, `block` the name of the parameter, does not change the objects of
    # `targets`, `Spec::Self` and `Spec::Variable`s of the parameters, each time it is called
    ::Parfe::AST::KeepsNode = ::Data.define(:block, :block_location, :targets, :location); class ::Parfe::AST::KeepsNode; def initialize(block:, block_location:, targets:, location:) = super(block: block, block_location: block_location, targets: targets.freeze, location: location)





    end

    # `blk takes elements, object` of a method of `extern`: what its block, `block` the name of the parameter, is given,
    # by the parameters of the block in their order, of the state where the method begins: of each term of `targets`,
    # an element of a sequence, a member of a set, a value of a map, or the value of another term
    ::Parfe::AST::TakesNode = ::Data.define(:block, :block_location, :targets, :location); class ::Parfe::AST::TakesNode; def initialize(block:, block_location:, targets:, location:) = super(block: block, block_location: block_location, targets: targets.freeze, location: location)





    end

    # `blk leaves ensures φ` of a method: `formula` holds where its block, `block` the name of the parameter, leaves the
    # method, by an exception, `break`, or `return` of the caller, after the `ensure` clauses of the method
    ::Parfe::AST::LeavesNode = ::Data.define(:block, :block_location, :formula, :location); class ::Parfe::AST::LeavesNode
    end

    # `calls to_s of elements` of a method of `extern`: it calls the methods of `names` of the values of `target`, a
    # term, of each element of a sequence and each member of a set, or of the values of `type`, as `calls succ of T`,
    # one of which is nil, which can be methods of the program. `having`, of `calls == of other with to_str`, is the
    # name of a method that a class has where the method calls them of its objects, and nil where it calls them of
    # every value.
    ::Parfe::AST::CallsNode = ::Data.define(:names, :target, :type, :having, :location); class ::Parfe::AST::CallsNode; def initialize(names:, target: nil, type: nil, having: nil, location:) = super(names: names.freeze, target: target, type: type, having: having, location: location)






    end

    # `model state :: :open | :ordered` in a class body: a part of the state of the objects as the contracts read it,
    # which the code does not see
    ::Parfe::AST::ModelNode = ::Data.define(:name, :name_location, :type, :location); class ::Parfe::AST::ModelNode





    end

    # `model state = @state` in a class body: the instance variable whose value the model is, or `model keys =
    # @values->keys`, whose `member` is the model of the object in the instance variable, of a class of `extern`
    ::Parfe::AST::ModelValueNode = ::Data.define(:name, :name_location, :variable, :variable_location, :member, :location); class ::Parfe::AST::ModelValueNode; def initialize(name:, name_location:, variable:, variable_location:, member: nil, location:) = super(name: name, name_location: name_location, variable: variable, variable_location: variable_location, member: member, location: location)







    end

    # `measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount`: a
    # function of the specifications, which the contracts call and the code does not. `body` is a term or a formula of
    # `Spec`. `decreases` is the `DecreasesNode` in the line after the term, of a measure that calls itself.
    #
    # `least predicate means(n :: Symbol, t :: Symbol)`, with its rules in the lines after it, is a measure of `bool`
    # too, whose `rules` are `RuleNode`s and whose `body` is nil: it holds of the arguments that the rules derive, and
    # of no others. `return_type` is its `bool`. `least function means(n :: Symbol) → Symbol?` is a measure whose
    # rules give its values, of the arguments that they derive, and that is nil of the others.
    ::Parfe::AST::MeasureNode = ::Data.define(:name, :name_location, :parameters, :return_type, :body, :decreases, :rules, :location); class ::Parfe::AST::MeasureNode; def initialize(name:, name_location:, parameters:, return_type:, body: nil, decreases: nil, rules: nil, location:) = super(name: name, name_location: name_location, parameters: parameters.freeze, return_type: return_type, body: body, decreases: decreases, rules: rules.freeze, location: location)









    end

    # `| n ∈ aliases ∧ means(aliases[n], t) ⟹ means(n, t)` of a least predicate: the `conclusion`, a `Spec::Call` of
    # the predicate, holds where the formula of `premises` does, which is nil of a rule that is its conclusion only.
    # The names of the conclusion are the variables of the rule. A rule of a least function, `| n ∈ aliases ⟹
    # means(n) = means(aliases[n])`, has the term of its `value` too, which the function is of the arguments of the
    # conclusion.
    ::Parfe::AST::RuleNode = ::Data.define(:premises, :conclusion, :value, :location); class ::Parfe::AST::RuleNode; def initialize(premises: nil, conclusion:, value: nil, location:) = super(premises: premises, conclusion: conclusion, value: value, location: location)
    end

    # `entry :: Entry` of a measure
    ::Parfe::AST::MeasureParameterNode = ::Data.define(:name, :type, :location); class ::Parfe::AST::MeasureParameterNode




    end

    # `lemma total_append: ∀ s, t :: seq⟨Entry⟩. total(s + t) = total(s) + total(t)`, with `decreases` in the line after
    # it: a statement of the specifications that its body proves, and that `assert φ by total_append(a, b)` uses.
    # `parameters` are the variables of `∀`, and `statement` the formula after them, `φ ⇒ ψ` of a lemma that requires
    # `φ`, and nil in `lemma total_append(s, t)`, the proof of a lemma of a specification. `body` is the statements of
    # the proof, before its `end`, and nil in a specification, where it has none.
    ::Parfe::AST::LemmaNode = ::Data.define(:name, :name_location, :parameters, :statement, :decreases, :body, :location); class ::Parfe::AST::LemmaNode; def initialize(name:, name_location:, parameters:, statement: nil, decreases: nil, body: nil, location:) = super(name: name, name_location: name_location, parameters: parameters.freeze, statement: statement, decreases: decreases, body: body.freeze, location: location)








    end

    # `s :: seq⟨Entry⟩` of a lemma, and `s` of the proof of a lemma of a specification, which has the types. The variables
    # of `s, t :: seq⟨Entry⟩` have the one type that is written.
    ::Parfe::AST::LemmaParameterNode = ::Data.define(:name, :type, :location); class ::Parfe::AST::LemmaParameterNode; def initialize(name:, type: nil, location:) = super(name: name, type: type, location: location)




    end

    # `let full = placed(d, a, n)` in the body of a lemma: the name of the value of the term in the statements after it,
    # to the end of the proof or of the case of `if` where it is written
    ::Parfe::AST::ProofLetNode = ::Data.define(:name, :name_location, :value, :location); class ::Parfe::AST::ProofLetNode
    end

    # `let y :: node where above(x, y) ∧ parent(y, z)` in the body of a lemma: a value of the type that the formula holds
    # of, which is proved to be, with its name in the formula and in the statements after it, as that of a
    # `ProofLetNode`
    ::Parfe::AST::ProofWitnessNode = ::Data.define(:name, :name_location, :type, :formula, :location); class ::Parfe::AST::ProofWitnessNode
    end

    # `if φ … else … end` in the body of a lemma: the statements of each case, with the formula or its negation.
    # `else_body` is empty without `else`, and an `elsif` is a `ProofIfNode` in it.
    ::Parfe::AST::ProofIfNode = ::Data.define(:condition, :then_body, :else_body, :location); class ::Parfe::AST::ProofIfNode; def initialize(condition:, then_body:, else_body:, location:) = super(condition: condition, then_body: then_body.freeze, else_body: else_body.freeze, location: location)





    end

    # `case s` in the body of a lemma, with the statements of each shape of the value of the term, a `ProofWhenNode` for
    # each `when`
    ::Parfe::AST::ProofCaseNode = ::Data.define(:subject, :clauses, :location); class ::Parfe::AST::ProofCaseNode; def initialize(subject:, clauses:, location:) = super(subject: subject, clauses: clauses.freeze, location: location)
    end

    # `when rest + [last]` of a proof, whose names are the parts of the value in the statements after it. The pattern is
    # a term, as the conclusion of a rule has them.
    ::Parfe::AST::ProofWhenNode = ::Data.define(:pattern, :body, :location); class ::Parfe::AST::ProofWhenNode; def initialize(pattern:, body:, location:) = super(pattern: pattern, body: body.freeze, location: location)
    end

    # `show φ` at the end of a proof or of a case of it: what the postconditions of the lemma follow from. `lemma` is
    # the lemma of `show φ by total_append(a, b)`, as that of an `AssertNode` is.
    ::Parfe::AST::ShowNode = ::Data.define(:formula, :lemma, :location); class ::Parfe::AST::ShowNode; def initialize(formula:, lemma: nil, location:) = super(formula: formula, lemma: lemma, location: location)
    end

    # `invariant @balance ≥ 0` in a class body, and after the condition of `while`
    ::Parfe::AST::InvariantNode = ::Data.define(:formula, :location); class ::Parfe::AST::InvariantNode
    end

    # `constraint φ` in a class body: what holds of the state where a method begins and the state where it ends
    ::Parfe::AST::ConstraintNode = ::Data.define(:formula, :location); class ::Parfe::AST::ConstraintNode
    end

    # `assert x ≠ nil`, which the checker proves, and which holds after it. `lemma` is the `Spec::Call` of
    # `assert φ by total_append(s, t)`, whose preconditions are proved, and what it states of the arguments is a fact
    # of the proof of `φ` only, and nil without `by`.
    ::Parfe::AST::AssertNode = ::Data.define(:formula, :lemma, :location); class ::Parfe::AST::AssertNode; def initialize(formula:, lemma: nil, location:) = super(formula: formula, lemma: lemma, location: location)
    end

    # `check! x ≠ nil`, which the program checks when it runs
    ::Parfe::AST::CheckNode = ::Data.define(:formula, :location); class ::Parfe::AST::CheckNode
    end

    # The body of a method that is written by its formula only: `statements` is the code that computes the formula, and
    # `names` are those that it calls without a receiver. `written` is the empty body of the method in an
    # implementation, which ends with `end`, and nil in a specification.
    ::Parfe::AST::DefinitionNode = ::Data.define(:statements, :names, :written, :location); class ::Parfe::AST::DefinitionNode; def initialize(statements:, names:, written: nil, location:) = super(statements: statements, names: names.freeze, written: written, location: location)
    end

    # A frozen `Set` of the elements, in the code of a `DefinitionNode`, as `{a, b}` and `∅` of its formula.
    ::Parfe::AST::SetNode = ::Data.define(:elements, :location); class ::Parfe::AST::SetNode; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
    end

    # The body of a method, or the proof of a lemma, in the declarations that the check of another body reads: it is
    # there, and what it is is not read. A walk of the fields of the nodes that comes to it raises.
    ::Parfe::AST::ElidedNode = ::Data.define(:location); class ::Parfe::AST::ElidedNode

    end
  end
end
