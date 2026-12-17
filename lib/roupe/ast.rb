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
    # The whole file
    ProgramNode = ::Data.define(:statements, :location)

    # A sequence of statements: the body of a class, a method, a block, or a branch
    StatementsNode = ::Data.define(:body, :location)

    # --- Literals

    NilNode = ::Data.define(:location)
    TrueNode = ::Data.define(:location)
    FalseNode = ::Data.define(:location)
    SelfNode = ::Data.define(:location)

    # `1`, `0x1F`, `1_000`
    IntegerNode = ::Data.define(:value, :location)

    # `1.5`, `1e3`
    FloatNode = ::Data.define(:value, :location)

    # `"foo"`, `'foo'`, `?a`, `%q(foo)`, `<<~EOS`, and the literal parts of interpolated strings. `value` is unescaped.
    # The `location` of a heredoc is of `<<~EOS`, and `heredoc_location` of its body and of the line of `EOS`, which come
    # after the line of `<<~EOS`. It is nil for the other literals.
    StringNode = ::Data.define(:value, :location, :heredoc_location) do
      def initialize(**fields)
        super(heredoc_location: nil, **fields)
      end
    end

    # `"a#{b}c"`, `"a" "b"`, and a heredoc with interpolation. `parts` are `StringNode`s and `EmbeddedStatementsNode`s.
    InterpolatedStringNode = ::Data.define(:parts, :location, :heredoc_location) do
      def initialize(**fields)
        super(heredoc_location: nil, **fields)
      end
    end

    # `#{...}` in an interpolated literal
    EmbeddedStatementsNode = ::Data.define(:statements, :location)

    # `:foo`, `:"foo bar"`, and the elements of `%i[]`
    SymbolNode = ::Data.define(:value, :location)

    # `:"a#{b}"`
    InterpolatedSymbolNode = ::Data.define(:parts, :location)

    # `/a+/i`. `source` is the pattern as written, and `options` the flags (`"i"`).
    RegularExpressionNode = ::Data.define(:source, :options, :location)

    # `/a#{b}/i`
    InterpolatedRegularExpressionNode = ::Data.define(:parts, :options, :location)

    # `[1, 2]`, `%w[a b]`
    ArrayNode = ::Data.define(:elements, :location)

    # `{ a: 1, "b" => 2, **opts }`. `elements` are `AssocNode`s and `AssocSplatNode`s.
    HashNode = ::Data.define(:elements, :location)

    # The keyword arguments of a call without braces: `f(a: 1, **opts)`
    KeywordHashNode = ::Data.define(:elements, :location)

    # `a: 1`, `"a" => 1`, and `a:` that stands for `a: a`
    AssocNode = ::Data.define(:key, :value, :location)

    # `**opts` in a hash
    AssocSplatNode = ::Data.define(:value, :location)

    # `1..2`, `1...n`, `1..`
    RangeNode = ::Data.define(:left, :right, :exclude_end, :location)

    # `->(x :: Integer) { x + 1 }`
    LambdaNode = ::Data.define(:parameters, :body, :location)

    # --- Variables and constants

    # `x`
    LocalVariableReadNode = ::Data.define(:name, :location)

    # `x = 1`, which assigns to a `var`
    LocalVariableWriteNode = ::Data.define(:name, :value, :location)

    # `x` in `let x = 1`, `a, b = pair`, `x += 1`, and `rescue => e`
    LocalVariableTargetNode = ::Data.define(:name, :location)

    # `let x = 1`, `var count = 0`, `let a, b = pair`. `kind` is `:let` or `:var`, and `target` is a
    # `LocalVariableTargetNode` or a `MultiTargetNode`.
    LocalVariableDeclarationNode = ::Data.define(:kind, :target, :value, :location)

    # `@x`
    InstanceVariableReadNode = ::Data.define(:name, :location)

    # `@x = 1`
    InstanceVariableWriteNode = ::Data.define(:name, :value, :location)

    # `@x` in `@x += 1`
    InstanceVariableTargetNode = ::Data.define(:name, :location)

    # `let @id :: Integer`, `var @note :: String?` in a class body. `kind` is `:let` or `:var`.
    InstanceVariableDeclarationNode = ::Data.define(:kind, :name, :type, :location)

    # `Foo`
    ConstantReadNode = ::Data.define(:name, :location)

    # `Foo::Bar`, and `::Foo` whose `parent` is nil
    ConstantPathNode = ::Data.define(:parent, :name, :location)

    # `MAX_ITEMS = 100 :: Integer`
    ConstantWriteNode = ::Data.define(:name, :value, :location)

    # `VERSION :: String` in `extern`
    ConstantDeclarationNode = ::Data.define(:name, :type, :location)

    # --- Assignments

    # `a, b = pair`, `first, *rest = list`, `cond, *whens, last = list`. Only local variables are assigned:
    # `lefts` and `rights` are `LocalVariableTargetNode`s and `MultiTargetNode`s, and `rest` is a `LocalVariableTargetNode`.
    MultiWriteNode = ::Data.define(:lefts, :rest, :rights, :value, :location)

    # `a, b` in `let a, b = pair`, and `(a, b)` nested in a multiple assignment or in block parameters
    # (`|(key, value), index|`). The variables are `RequiredParameterNode`s in block parameters, and
    # `LocalVariableTargetNode`s elsewhere.
    MultiTargetNode = ::Data.define(:lefts, :rest, :rights, :location)

    # `a.b` in `a.b ||= c`
    CallTargetNode = ::Data.define(:receiver, :name, :safe_navigation, :location)

    # `a[i]` in `a[i] += 1`
    IndexTargetNode = ::Data.define(:receiver, :arguments, :location)

    # `x += 1`, `@cache ||= {}`, `h[k] ||= []`, `a.b &&= c`. `operator` is `:+`, `:"||"`, `:"&&"`, and so on.
    OperatorWriteNode = ::Data.define(:target, :operator, :value, :location)

    # --- Calls

    # `foo.bar(1) { ... }`, `a + b`, `-x` (`:-@`), `!x`, `a[i]` (`:[]`), `a.b = c` (`:b=`), `a[i] = v` (`:[]=`),
    # `xs.map⟨Integer⟩ { ... }`. `type_arguments_location` is of `⟨ ⟩`, and `block` is a `BlockNode` or a
    # `BlockArgumentNode`.
    CallNode = ::Data.define(
      :receiver, :name, :name_location, :type_arguments, :type_arguments_location, :arguments, :block, :safe_navigation,
      :location
    )

    # `{ |x| ... }` and `do |x| ... end`. `body` is a `BeginNode` when the block has `rescue`.
    BlockNode = ::Data.define(:parameters, :body, :location)

    # `&blk`, `&:price`
    BlockArgumentNode = ::Data.define(:expression, :location)

    # `*args` in a call or an array
    SplatNode = ::Data.define(:expression, :location)

    # `super(x)`. Roupe has no `super` without arguments.
    SuperNode = ::Data.define(:arguments, :block, :location)

    # `yield x, y`
    YieldNode = ::Data.define(:arguments, :location)

    # `new Point(x: 1, y: 2)`, `new Hash⟨String, Integer⟩`, and `new self(...)` whose `type` is `Types::Self`
    NewNode = ::Data.define(:type, :arguments, :block, :location)

    # `e :: T`
    AnnotationNode = ::Data.define(:expression, :type, :location)

    # `a && b`, `a and b`
    AndNode = ::Data.define(:left, :right, :location)

    # `a || b`, `a or b`
    OrNode = ::Data.define(:left, :right, :location)

    # `(a)`, `(a; b)`
    ParenthesesNode = ::Data.define(:body, :location)

    # --- Control flow

    # `if`, `elsif`, `x if c`, and `c ? a : b`. `subsequent` is the `IfNode` of `elsif`, or the `ElseNode`.
    IfNode = ::Data.define(:predicate, :statements, :subsequent, :location)

    # `else ...` of `if`, `unless`, `case`, and `begin`, from `else`, and `: b` of `c ? a : b`
    ElseNode = ::Data.define(:statements, :location)

    # `unless c ... else ... end`, `x unless c`
    UnlessNode = ::Data.define(:predicate, :statements, :else_clause, :location)

    # `case x when A then ... else ... end`
    CaseNode = ::Data.define(:predicate, :conditions, :else_clause, :location)

    # `when A, B then ...`
    WhenNode = ::Data.define(:conditions, :statements, :location)

    # `while c ... end`, `x while c`. `contract` are the `InvariantNode`s and `DecreasesNode`s after the condition, and
    # `contract_location` is of their lines.
    WhileNode = ::Data.define(:predicate, :contract, :contract_location, :statements, :location)

    # `until c ... end`, `x until c`
    UntilNode = ::Data.define(:predicate, :contract, :contract_location, :statements, :location)

    # `break`, `break x`
    BreakNode = ::Data.define(:value, :location)

    # `next`, `next x`
    NextNode = ::Data.define(:value, :location)

    # `return`, `return x`
    ReturnNode = ::Data.define(:value, :location)

    # `begin ... rescue ... else ... ensure ... end`, and the body of a method or a block that has `rescue` or `ensure`
    BeginNode = ::Data.define(:statements, :rescue_clauses, :else_clause, :ensure_clause, :location)

    # `ensure ...` of `begin`, from `ensure`
    EnsureNode = ::Data.define(:statements, :location)

    # `rescue A, B => e`. `reference` is a `LocalVariableTargetNode`.
    RescueNode = ::Data.define(:exceptions, :reference, :statements, :location)

    # `x rescue y`
    RescueModifierNode = ::Data.define(:expression, :rescue_expression, :location)

    # `dynamic { ... }` and `dynamic do ... end`. The locations of the braces or `do` and `end` are `opening_location`
    # and `closing_location`.
    DynamicNode = ::Data.define(:statements, :opening_location, :closing_location, :location)

    # `ractor [n, xs] { ... }`, whose body runs in another Ractor with copies of the variables. `variables` are
    # `LocalVariableReadNode`s, and `body` is a `BeginNode` when a `do` block has `rescue`.
    RactorNode = ::Data.define(:variables, :list_location, :body, :opening_location, :closing_location, :location)

    # --- Declarations

    # `class Box⟨T⟩ < Base ... end`. `type_parameters_location` is of `⟨ ⟩`, and `superclass` is a `Types::Name`.
    # `unchecked` is of `unchecked class Bug < StandardError`, a class of exceptions that are not checked.
    ClassNode = ::Data.define(
      :name, :name_location, :type_parameters, :type_parameters_location, :superclass, :visibility, :unchecked, :body,
      :location
    )

    # `module Shop ... end`
    ModuleNode = ::Data.define(:name, :name_location, :type_parameters, :type_parameters_location, :visibility, :body, :location)

    # `interface Each⟨T⟩ ... end`
    InterfaceNode = ::Data.define(
      :name, :name_location, :type_parameters, :type_parameters_location, :visibility, :body, :location
    )

    # `extension Array⟨T⟩ ... end`, `extension Array⟨T⟩ where T < Comparable⟨T⟩ ... end`. `type` is a `Types::Name`,
    # and `constraints` are the `TypeConstraintNode`s after `where`.
    ExtensionNode = ::Data.define(:type, :constraints, :body, :location)

    # `T < Comparable⟨T⟩` after `where` of `extension`
    TypeConstraintNode = ::Data.define(:name, :upper_bound, :location)

    # `data Point(x :: Integer, y :: Integer) ... end`. `fields_location` is of `( )`, and `new_visibility` is `:private`
    # with `private new`, whose location is `new_visibility_location`.
    DataNode = ::Data.define(
      :name, :name_location, :type_parameters, :type_parameters_location, :fields, :fields_location, :visibility,
      :new_visibility, :new_visibility_location, :body, :location
    )

    # `x :: Integer`, `private note :: String?`, and `taken = [] :: Array⟨Symbol⟩` in the header of `data`, whose
    # `value` is the default value of the field, a literal
    DataFieldNode = ::Data.define(:name, :type, :visibility, :value, :location) do
      def initialize(**fields)
        super(value: nil, **fields)
      end
    end

    # `type cents = Integer`, `type pair⟨A, B⟩ = [A, B]`
    TypeAliasNode = ::Data.define(
      :name, :name_location, :type_parameters, :type_parameters_location, :type, :visibility, :location
    )

    # `T`, `out T`, `U < Comparable` in `⟨ ⟩`. `variance` is nil, `:out`, or `:in`.
    TypeParameterNode = ::Data.define(:name, :variance, :upper_bound, :location)

    # `private overridable def foo(x :: Integer) → Integer ... end`, `def self.parse(s :: String) → Email?`
    #
    # - `singleton` is true for `def self.foo`.
    # - `visibility` is `:public`, `:private`, or `:protected`.
    # - `modifier` is nil, `:overridable`, `:abstract`, `:override`, or `:redefine`.
    # - `pure` is a method that changes nothing, which the checker checks unless it is `trusted`. `final` is for
    #   `extern`.
    # - `type_parameters_location` is of `⟨ ⟩`.
    # - `contract` are the clauses in the lines after the signature: `RequiresNode`s, `EnsuresNode`s, `ModifiesNode`s,
    #   `RaisesNode`s, `DecreasesNode`s, `DivergesNode`s, `KeepsNode`s, and `CallsNode`s, and `contract_location` is of their lines.
    # - `body` is nil for abstract and `extern` methods, and a `BeginNode` when the method has `rescue` or `ensure`.
    # - `formula` is the term of `pure def balance → Integer ≜ signed_sum(entries)`, of `Spec`: what the method
    #   returns, which the contracts read where they call it. It is nil for the other methods.
    DefNode = ::Data.define(
      :name, :name_location, :singleton, :visibility, :modifier, :final, :pure, :trusted, :type_parameters,
      :type_parameters_location, :parameters, :return_type, :formula, :contract, :contract_location, :body, :location
    ) do
      def initialize(**fields)
        super(formula: nil, **fields)
      end
    end

    # The parameters of a method, a block, or a lambda. `requireds` of a block may have `MultiTargetNode`s.
    ParametersNode = ::Data.define(:requireds, :optionals, :rest, :keywords, :keyword_rest, :block, :location)

    # `id :: Integer`, and `item` in `|item|` whose `type` is nil
    RequiredParameterNode = ::Data.define(:name, :name_location, :type, :location)

    # `limit = 10 :: Integer`
    OptionalParameterNode = ::Data.define(:name, :name_location, :value, :type, :location)

    # `*tags :: Array⟨String⟩`. `type` is the type of the variable, and `operator_location` is of `*`.
    RestParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :location)

    # `sku: :: String`. `name_location` includes the colon.
    RequiredKeywordParameterNode = ::Data.define(:name, :name_location, :type, :location)

    # `quantity: 1 :: Integer`. `name_location` includes the colon.
    OptionalKeywordParameterNode = ::Data.define(:name, :name_location, :value, :type, :location)

    # `**opts :: Hash⟨Symbol, String⟩`. `operator_location` is of `**`.
    KeywordRestParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :location)

    # `&blk :: λ(String) → void`, `escaping &blk :: λ() → void`. `operator_location` is of `&`.
    BlockParameterNode = ::Data.define(:name, :name_location, :operator_location, :type, :escaping, :location)

    # `import A::B`, `import A::{B, C}`, `import A::B as X`. `namespace` is `A`, and `names` are the `ImportedNameNode`s.
    ImportNode = ::Data.define(:namespace, :names, :location)

    # `B` and `B as X` in `import`. `alias_name` is nil without `as`.
    ImportedNameNode = ::Data.define(:name, :alias_name, :location)

    # `implements Each⟨Todo⟩`
    ImplementsNode = ::Data.define(:type, :location)

    # `mix M`, `mix append: M`, `mix prepend: M`. `kind` is `:mix`, `:append`, or `:prepend`.
    MixNode = ::Data.define(:kind, :type, :location)

    # `self :: T` in a module
    SelfTypeNode = ::Data.define(:type, :location)

    # `extern "json" ... end`, `extern ... end`, `extern class Array⟨T⟩ ... end`. `feature` is nil for core.
    ExternNode = ::Data.define(:feature, :statements, :location)

    # --- Contracts
    #
    # The formulas and terms are in `Roupe::AST::Spec`.

    # `requires amount > 0`
    RequiresNode = ::Data.define(:formula, :location)

    # `ensures result = @balance′`
    EnsuresNode = ::Data.define(:formula, :location)

    # `modifies @balance, from.@balance, xs, state, cart.state`. `targets` are `Spec::InstanceVariable`s,
    # `Spec::Variable`s, and the `Spec::Call`s of the models of parameters.
    ModifiesNode = ::Data.define(:targets, :location)

    # `raises InsufficientFunds ensures @balance′ = @balance`. `types` are the `Types::Name`s of the checked exceptions,
    # and `formula` is the condition after `ensures`, which holds when the method raises one of them.
    # `raises Overdraft when amount > balance` has `condition` instead, the condition at the entry of the method with
    # which it raises one of them, before it changes anything, and without which it does not.
    RaisesNode = ::Data.define(:types, :formula, :condition, :location) do
      def initialize(**fields)
        super(condition: nil, **fields)
      end
    end

    # `decreases n`, `decreases xs.size, i`. `decreases trusted` of a method or of a loop has no terms, and is
    # `trusted`: that the method or the loop ends is not proved, and `roupe review` lists it.
    DecreasesNode = ::Data.define(:terms, :location, :trusted) do
      def initialize(**fields)
        super(trusted: false, **fields)
      end
    end

    # `diverges` of a method that may not end, which its callers say too
    DivergesNode = ::Data.define(:location)

    # `blk keeps self, xs` of a method: its block, `block` the name of the parameter, does not change the objects of
    # `targets`, `Spec::Self` and `Spec::Variable`s of the parameters, each time it is called
    KeepsNode = ::Data.define(:block, :block_location, :targets, :location)

    # `blk takes elements, object` of a method of `extern`: what its block, `block` the name of the parameter, is given,
    # by the parameters of the block in their order, of the state where the method begins: of each term of `targets`,
    # an element of a sequence, a member of a set, a value of a map, or the value of another term
    TakesNode = ::Data.define(:block, :block_location, :targets, :location)

    # `calls to_s of elements` of a method of `extern`: it calls the methods of `names` of the values of `target`, a
    # term, of each element of a sequence and each member of a set, or of the values of `type`, as `calls succ of T`,
    # one of which is nil, which can be methods of the program. `having`, of `calls == of other with to_str`, is the
    # name of a method that a class has where the method calls them of its objects, and nil where it calls them of
    # every value.
    CallsNode = ::Data.define(:names, :target, :type, :having, :location)

    # `model state :: :open | :ordered` in a class body: a part of the state of the objects as the contracts read it,
    # which the code does not see
    ModelNode = ::Data.define(:name, :name_location, :type, :location)

    # `model state = @state` in a class body: the instance variable whose value the model is
    ModelValueNode = ::Data.define(:name, :name_location, :variable, :variable_location, :location)

    # `measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount`: a
    # function of the specifications, which the contracts call and the code does not. `body` is a term or a formula of
    # `Spec`. `decreases` is the `DecreasesNode` in the line after the term, of a measure that calls itself.
    #
    # `least predicate means(n :: Symbol, t :: Symbol)`, with its rules in the lines after it, is a measure of `bool`
    # too, whose `rules` are `RuleNode`s and whose `body` is nil: it holds of the arguments that the rules derive, and
    # of no others. `return_type` is its `bool`. `least function means(n :: Symbol) → Symbol?` is a measure whose
    # rules give its values, of the arguments that they derive, and that is nil of the others.
    MeasureNode = ::Data.define(:name, :name_location, :parameters, :return_type, :body, :decreases, :rules, :location) do
      def initialize(**fields)
        super(decreases: nil, rules: nil, **fields)
      end
    end

    # `| n ∈ aliases ∧ means(aliases[n], t) ⟹ means(n, t)` of a least predicate: the `conclusion`, a `Spec::Call` of
    # the predicate, holds where the formula of `premises` does, which is nil of a rule that is its conclusion only.
    # The names of the conclusion are the variables of the rule. A rule of a least function, `| n ∈ aliases ⟹
    # means(n) = means(aliases[n])`, has the term of its `value` too, which the function is of the arguments of the
    # conclusion.
    RuleNode = ::Data.define(:premises, :conclusion, :value, :location) do
      def initialize(**fields)
        super(value: nil, **fields)
      end
    end

    # `entry :: Entry` of a measure
    MeasureParameterNode = ::Data.define(:name, :type, :location)

    # `lemma total_append(s :: seq⟨Entry⟩, t :: seq⟨Entry⟩)`, with `requires`, `ensures`, and `decreases` in the
    # lines after it: a statement of the specifications that its body proves, and that `assert φ by total_append(a, b)`
    # uses. `parameters` are `LemmaParameterNode`s, and `contract` the clauses. `body` is the statements of the proof,
    # the `AssertNode`s, `ProofLetNode`s, and `ProofIfNode`s before its `end`, and nil in a specification, where it has
    # none.
    LemmaNode = ::Data.define(:name, :name_location, :parameters, :contract, :body, :location)

    # `s :: seq⟨Entry⟩` of a lemma, and `s` of a lemma of an implementation, whose types are in the specification
    LemmaParameterNode = ::Data.define(:name, :type, :location)

    # `let full = placed(d, a, n)` in the body of a lemma: the name of the value of the term in the statements after it,
    # to the end of the proof or of the case of `if` where it is written
    ProofLetNode = ::Data.define(:name, :name_location, :value, :location)

    # `if φ … else … end` in the body of a lemma: the statements of each case, with the formula or its negation.
    # `else_body` is empty without `else`, and an `elsif` is a `ProofIfNode` in it.
    ProofIfNode = ::Data.define(:condition, :then_body, :else_body, :location)

    # `invariant @balance ≥ 0` in a class body, and after the condition of `while`
    InvariantNode = ::Data.define(:formula, :location)

    # `constraint φ` in a class body: what holds of the state where a method begins and the state where it ends
    ConstraintNode = ::Data.define(:formula, :location)

    # `assert x ≠ nil`, which the checker proves, and which holds after it. `lemma` is the `Spec::Call` of
    # `assert φ by total_append(s, t)`, whose preconditions are proved, and what it states of the arguments is a fact
    # of the proof of `φ` only, and nil without `by`.
    AssertNode = ::Data.define(:formula, :lemma, :location)

    # `check! x ≠ nil`, which the program checks when it runs
    CheckNode = ::Data.define(:formula, :location)

    # The body of a method, or the proof of a lemma, in the declarations that the check of another body reads: it is
    # there, and what it is is not read. A walk of the fields of the nodes that comes to it raises.
    ElidedNode = ::Data.define(:location) do
      def to_h
        raise "the body at #{location} is not read where another is checked"
      end
    end
  end
end
