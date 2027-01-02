# shareable_constant_value: literal

module Parfe
  # A recursive descent parser.
  #
  # The parser decides the mode of each token from where it is, and passes it to the lexer. When it has already read
  # the next token in another mode, it reads the token again.
  #
  # The parser accepts missing type annotations, and later checks report them. Ruby features that Parfe does not
  # support are syntax errors.
  #
  # Keywords are reserved, except as method names (after `.` and `def`) and as the names of keyword arguments,
  # keyword parameters, hash keys, record fields, and `data` fields.
  class Parser



















    # The arguments of a call, and its block argument or block


    # A part of a string, a symbol, or a word with interpolation


    # The local variables of a method, a class body, or a block. A block sees the variables of the scopes around it,
    # and the others are isolated.
    class Scope



      def initialize(isolated)
        @isolated = isolated
        @names = ::Hash.new()
      end

      def declare(name)

        @names[name] = true
      end

      def include?(name)
        @names.key?(name)
      end

      def isolated?
        @isolated
      end
    end

    # After these tokens, an operator is expected
    OPERAND_END = [
      :identifier, :constant, :ivar, :integer, :float, :string_end, :regexp_end, :symbol, :character, :")", :"]",
      :"}", :"⟩", :end, :self, :nil, :true, :false
    ].freeze

    # After these tokens comes a name, which may look like an operator
    BEFORE_NAME = [:def, :".", :"&.", :"::", :class].freeze

    # A space and one of these after a method name starts an argument: `foo -1`, `foo [1]`, `foo /x/`, `foo *args`
    COMMAND_ARGUMENT = /[ \t]+(?:[\-+\/%?\[~*](?![ \t\r\n=])|!(?![ \t\r\n=~])|&(?![ \t\r\n=&.])|::[A-Za-z_]|<<[~\-]?[A-Za-z_"'`])/

    # Tokens that start an argument of a call without parentheses, after a space
    ARGUMENT_START = [
      :identifier, :constant, :ivar, :integer, :float, :string_begin, :heredoc_begin, :symbol, :symbol_begin,
      :regexp_begin, :words_begin, :symbols_begin, :character, :label, :"(", :"->", :nil, :true, :false, :self, :new, :ractor, :yield
    ].freeze

    # Tokens that cannot start an expression: what follows `return` when it has no value
    EXPRESSION_END = [
      :newline, :";", :eof, :")", :"]", :"}", :end, :if, :unless, :while, :until, :rescue, :then, :do, :else,
      :elsif, :when, :ensure, :and, :or, :",", :interpolation_end, :"=>", :annotation
    ].freeze

    BINARY_PRECEDENCE = {
      :"||" => 1,
      :"&&" => 2,
      :"==" => 3, :"!=" => 3, :"=~" => 3, :"!~" => 3, :"===" => 3, :"<=>" => 3,
      :"<" => 4, :"<=" => 4, :">" => 4, :">=" => 4,
      :"|" => 5, :"^" => 5,
      :"&" => 6,
      :"<<" => 7, :">>" => 7,
      :"+" => 8, :"-" => 8,
      :"*" => 9, :"/" => 9, :"%" => 9
    }.freeze

    # Above `|`, for the default values of block parameters: `|a = 1|`
    BITAND_PRECEDENCE = 6

    ASSIGNMENT_OPERATORS = {
      :"=" => nil, :"+=" => :+, :"-=" => :-, :"*=" => :*, :"/=" => :/, :"%=" => :%, :"**=" => :**,
      :"&&=" => :"&&", :"||=" => :"||", :"&=" => :&, :"|=" => :|, :"^=" => :^, :"<<=" => :<<, :">>=" => :>>
    }.freeze

    OPERATOR_METHOD_NAMES = [
      :"+", :"-", :"*", :"/", :"%", :"**", :"==", :"!=", :"<", :"<=", :">", :">=", :"<=>", :"===", :"=~", :"!~",
      :"!", :"~", :"<<", :">>", :"&", :"|", :"^"
    ].freeze

    # The types of the specifications, which are named in lower case, as `bool`
    SPEC_TYPES = ["seq".freeze, "text".freeze, "map".freeze, "set".freeze].freeze

    # What a default value of a field of a `data` can be
    FIELD_DEFAULT = "the default value of a field is a literal: `nil`, `true`, `false`, a number, a string, a symbol, or an array or a hash of them".freeze

    # How `expect` describes the tokens that are not symbols
    TOKEN_DESCRIPTIONS = { identifier: "a name".freeze, constant: "a constant name".freeze, label: "a label".freeze, integer: "an integer".freeze }.freeze

    # `∀ u, v :: T.` with no `∈` before the `.` that ends the variables
    UNIVERSAL = /[ \t]*∀\s*[a-z_][A-Za-z0-9_]*(\s*,\s*[a-z_][A-Za-z0-9_]*)*\s*::((?!\bin\b)[^∈.])*\.\s/

    # The clauses in the lines after the signature of a method
    METHOD_CLAUSES = [:requires, :ensures, :modifies, :raises, :decreases, :diverges].freeze

    # The keywords of specifications that are not supported yet
    SPECIFICATION_KEYWORDS = [:predicate, :opaque, :axiom, :ghost, :proof, :where].freeze

    UNSUPPORTED_KEYWORDS = {
      alias: "`alias` is not supported".freeze,
      undef: "`undef` is not supported".freeze,
      defined?: "`defined?` is not supported".freeze,
      for: "`for` is not supported; use `each`".freeze,
      retry: "`retry` is not supported".freeze,
      redo: "`redo` is not supported".freeze
    }.freeze

    UNSUPPORTED_NAMES = [:__FILE__, :__LINE__, :__ENCODING__].freeze

    ESCAPES = {
      "n".freeze => "\n".freeze, "t".freeze => "\t".freeze, "s".freeze => " ".freeze, "r".freeze => "\r".freeze, "0".freeze => "\0".freeze, "e".freeze => "\e".freeze, "a".freeze => "\a".freeze, "b".freeze => "\b".freeze,
      "f".freeze => "\f".freeze, "v".freeze => "\v".freeze
    }.freeze

    def self.specification_statement?(node)
      case node
      when ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode,
        ::Parfe::AST::TypeAliasNode, ::Parfe::AST::ImportNode, ::Parfe::AST::ExternNode, ::Parfe::AST::DefNode,
        ::Parfe::AST::MixNode, ::Parfe::AST::ImplementsNode, ::Parfe::AST::SelfTypeNode, ::Parfe::AST::InvariantNode,
        ::Parfe::AST::ConstraintNode, ::Parfe::AST::ModelNode, ::Parfe::AST::MeasureNode, ::Parfe::AST::LemmaNode,
        ::Parfe::AST::ModelDataNode, ::Parfe::AST::ConstantWriteNode, ::Parfe::AST::ConstantDeclarationNode then true
      else false
      end
    end

    def self.parse(source, specification: false)
      ::Parfe::Parser.new(source, specification: specification).parse
    end

    def initialize(source, specification: false)
      @source = source
      @specification = specification
      @lexer = ::Parfe::Lexer.new(source)
      @mode = :expr_beg
      # The next token, read with `@token_mode`, and the lexer state before it
      @token = nil
      @token_mode = nil
      @token_state = nil
      @previous = nil
      # Whether a space and an operator after a method name start its argument
      @command_arg = false
      # Whether `do` belongs to an enclosing call without parentheses or to `while`
      @no_do_block = false
      @in_extern = false
      @in_interface = false
      # Whether the statements are in the body of a class, where `invariant` can be
      @declaration_body = false
      @in_ruby_expression = false
      # Why a heredoc is not where the parser is, or nil
      @heredoc_refusal = (nil).freeze
      @scopes = ::Array.new()
      @scopes << ::Parfe::Parser::Scope.new(true)
    end

    def parse
      statements = parse_statements([:eof].freeze, true)
      whole = ::Parfe::Location.new(source: @source, start_pos: 0, end_pos: @source.content.bytesize)
      program = ::Parfe::AST::ProgramNode.new(statements: statements, location: whole)
      ::Parfe::ParseResult.new(program: program, comments: @lexer.comments.dup)
    end

    # --- Tokens

    # How many more tokens other than the end of the source the parser can take, which each token that it takes makes
    # smaller: the loops and the methods that call each other end, as each round and each call takes a token, or calls
    # the methods of less precedence
    private def remaining
      @lexer.left
    end

    private def peek





      token = @token
      unless token
        @token_state = @lexer.save
        token = @lexer.next_token(@mode)
        @token = token
        @token_mode = @mode
      end
      token
    end

    # Takes the next token, which is not the end of the source: the syntax that reads a token there is not complete
    private def advance(mode = nil)




      token = peek
      if token.type == :eof
        raise unexpected
      end
      @lexer.take(token)
      @previous = token
      @token = nil
      @command_arg = false
      @mode = mode || mode_after(token)
      token
    end

    private def mode_after(token)
      if ::Parfe::Parser::BEFORE_NAME.include?(token.type) || ::Parfe::Parser::OPERAND_END.include?(token.type)
        :expr_end
      else
        :expr_beg
      end
    end

    # Reads the next token in `mode`, reading it again if it has been read in another mode
    private def switch_mode(mode)


      state = @token_state
      if @token && @token_mode != mode && state
        @lexer.restore(state)
        @token = nil
      end
      @mode = mode
    end

    # The token after the next one, read in `mode`
    private def peek_second(mode)



      peek
      state = @lexer.save
      token = @lexer.next_token(mode)
      @lexer.restore(state)
      token
    end

    # Whether the source right after the last token matches `pattern`. The next token must not have been read.
    private def looking_at?(pattern)

      if @token
        raise ::ArgumentError.new("the next token has been read".freeze)
      end
      @lexer.looking_at?(pattern)
    end

    private def accept(ty, mode = nil)




      unless peek.type == ty
        return nil
      end
      advance(mode)
    end

    private def expect(ty, mode = nil)



      unless peek.type == ty
        raise expected(::Parfe::Parser::TOKEN_DESCRIPTIONS[ty] || "`#{ty}`")
      end
      advance(mode)
    end

    private def skip_newlines



      _remaining_before_loop = remaining
      while peek.type == :newline


        advance
      end
    end

    private def skip_separators



      _remaining_before_loop = remaining
      while separator?(peek)


        advance
      end
    end

    private def separator?(token)

      unless token
        return false
      end
      token.type == :newline || token.type == :";"
    end

    # The last token read, which the syntax after a token reads
    private def previous
      token = @previous
      unless token
        raise "no token has been read".freeze
      end
      token
    end

    private def location(start_pos, end_pos)
      # The offsets come from the tokens in their order, which the proofs do not follow
      raise "check! failed: start_pos ≤ end_pos ∧ end_pos ≤ @source.content.bytesize" unless ((start_pos <= end_pos) && (end_pos <= @source.content.bytesize))
      ::Parfe::Location.new(source: @source, start_pos: start_pos, end_pos: end_pos)
    end

    # From `start_pos` to the end of the last token
    private def location_from(start_pos)
      token = @previous
      location(start_pos, token ? token.location.end_pos : start_pos)
    end

    private def describe(token)
      case token.type
      when :newline
        "newline".freeze
      when :eof
        "end of file".freeze
      else
        "`#{token.value}`"
      end
    end

    private def syntax_error(message, token)
      ::Parfe::SyntaxError.new(message, token.location)
    end

    private def expected(wanted)



      syntax_error("expected #{wanted}, but found #{describe(peek)}", peek)
    end

    private def unexpected



      syntax_error("unexpected #{describe(peek)}", peek)
    end

    # Opens a scope of local variables, which `close_scope` closes. A syntax error ends the parse, so no clause closes
    # the scopes that it leaves.
    private def open_scope(isolated)


      @scopes << ::Parfe::Parser::Scope.new(isolated)
    end

    private def close_scope


      @scopes.pop
    end

    private def declare(name)


      @scopes.fetch(-1).declare(name)
    end

    # Whether the name is a local variable of the innermost scope or of the scopes that it sees
    private def declared?(name)
      index = @scopes.size - 1
      while index >= 0

        scope = @scopes.fetch(index)
        if scope.include?(name)
          return true
        end
        if scope.isolated?
          return false
        end
        index -= 1
      end
      false
    end

    # Says whether `do` belongs to an enclosing call without parentheses or to `while`, and not to the innermost call, and
    # returns what it said before, which the caller says again where the syntax ends
    private def forbid_do_block(forbidden)


      outer = @no_do_block
      @no_do_block = forbidden
      outer
    end

    # --- Statements

    # `declarations` are the statements of a file or of the body of a class, which a specification has no code in
    private def parse_statements(terminators, declarations = false)




      skip_separators
      start = peek.location.start_pos
      body = ::Array.new()
      _remaining_before_loop = remaining
      until terminators.include?(peek.type)


        if peek.type == :eof
          closing = terminators.last == :interpolation_end ? :"}" : terminators.last
          raise expected("`#{closing}`")
        end
        statement = parse_statement
        if declarations && @specification && !@in_extern
          check_specification_statement(statement)
        end
        body << statement
        # A method without body has read the newlines after it
        unless terminators.include?(peek.type) || separator?(peek) || separator?(@previous)
          raise unexpected
        end
        skip_separators
      end
      end_pos = body.empty? ? start : body.last.location.end_pos
      ::Parfe::AST::StatementsNode.new(body: body, location: location(start, end_pos))
    end

    private def check_specification_statement(statement)

      case statement
      when ::Parfe::AST::InstanceVariableDeclarationNode
        raise ::Parfe::SyntaxError.new("an instance variable is declared in the implementation, the `.parfeb` file".freeze, statement.location)
      when ::Parfe::AST::ModelValueNode
        raise ::Parfe::SyntaxError.new("the instance variable of a model is written in the implementation, the `.parfeb` file".freeze, statement.location)
      when ::Parfe::AST::DefNode
        if statement.visibility == :private
          raise ::Parfe::SyntaxError.new("a private method is declared in the implementation, the `.parfeb` file".freeze, statement.location)
        end
      else
        unless ::Parfe::Parser.specification_statement?(statement)
          raise ::Parfe::SyntaxError.new("a specification has no code: write it in the implementation, the `.parfeb` file".freeze, statement.location)
        end
      end
    end

    # The body of a method or a `do` block, which may have `rescue`, `else`, and `ensure`
    private def parse_body




      start = peek.location.start_pos
      statements = parse_statements([:rescue, :else, :ensure, :end].freeze)
      if peek.type == :end
        return statements
      end
      parse_begin_clauses(statements, start)
    end

    private def parse_begin_clauses(statements, start)




      rescue_clauses = ::Array.new()
      _remaining_before_loop = remaining
      while peek.type == :rescue


        rescue_clauses << parse_rescue_clause
      end
      else_clause = nil
      if peek.type == :else
        if rescue_clauses.empty?
          raise syntax_error("`else` without `rescue`".freeze, peek)
        end
        else_clause = parse_else([:ensure, :end].freeze)
      end
      ensure_clause = nil
      if peek.type == :ensure
        keyword = advance
        ensure_statements = parse_statements([:end].freeze)
        ensure_clause = ::Parfe::AST::EnsureNode.new(statements: ensure_statements, location: clause_location(keyword, ensure_statements))
      end
      ::Parfe::AST::BeginNode.new(
        statements: statements,
        rescue_clauses: rescue_clauses,
        else_clause: else_clause,
        ensure_clause: ensure_clause,
        location: location_from(start)
      )
    end

    # `else` and the statements until one of `terminators`
    private def parse_else(terminators)




      keyword = advance
      statements = parse_statements(terminators)
      ::Parfe::AST::ElseNode.new(statements: statements, location: clause_location(keyword, statements))
    end

    # From the keyword to the end of the statements
    private def clause_location(keyword, statements)
      location(keyword.location.start_pos, statements.body.empty? ? keyword.location.end_pos : statements.location.end_pos)
    end

    private def parse_rescue_clause




      start = peek.location.start_pos
      expect(:rescue)
      exceptions = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :"=>" || peek.type == :then || peek.type == :newline || peek.type == :";"


        exception_start = peek.location.start_pos
        if accept(:"*")
          exceptions << ::Parfe::AST::SplatNode.new(expression: parse_arg, location: location_from(exception_start))
        else
          exceptions << parse_argument_value
        end
        unless accept(:",")
          break
        end
        skip_newlines
      end
      reference = nil
      if accept(:"=>")
        token = expect(:identifier)
        name = token.value.to_sym
        declare(name)
        reference = ::Parfe::AST::LocalVariableTargetNode.new(name: name, location: token.location)
      end
      parse_then
      statements = parse_statements([:rescue, :else, :ensure, :end].freeze)
      ::Parfe::AST::RescueNode.new(
        exceptions: exceptions, reference: reference, statements: statements, location: location_from(start)
      )
    end

    # `then`, a newline, or `;` after a condition
    private def parse_then



      unless accept(:then) || peek.type == :newline || peek.type == :";"
        raise expected("`then` or a newline".freeze)
      end
      skip_separators
    end

    private def parse_statement




      check_not_pure
      if peek.type == :invariant
        unless @declaration_body
          raise syntax_error("`invariant` must be in a class body or after the condition of `while`".freeze, peek)
        end
        return parse_invariant
      end
      if peek.type == :constraint
        unless @declaration_body
          raise syntax_error("`constraint` must be in a class body".freeze, peek)
        end
        return parse_constraint
      end
      if peek.type == :model
        if peek_second(:expr_end).type == :data
          return parse_model_data
        end
        unless @declaration_body
          raise syntax_error("`model` must be in a class body".freeze, peek)
        end
        return parse_model
      end
      if peek.type == :measure
        return parse_measure
      end
      least = least_definition
      if least
        return parse_least(least)
      end
      if unchecked_class?
        unchecked = advance(:expr_beg)
        node = parse_class(unchecked.location.start_pos, :public)
        return node.with(unchecked: true)
      end
      if untracked_variable?
        untracked = advance(:expr_beg)
        node = parse_declaration
        unless node.is_a?(::Parfe::AST::InstanceVariableDeclarationNode)
          raise syntax_error("`untracked` is of an instance variable, as `untracked var @cache :: Integer?`".freeze, untracked)
        end
        return node.with(untracked: true, location: location_from(untracked.location.start_pos))
      end
      if peek.type == :lemma
        return parse_lemma
      end
      outer = @declaration_body
      @declaration_body = false
      begin
        parse_statement_with_modifiers
      ensure
        @declaration_body = outer
      end
    end

    # A statement, and the `if`, `while`, and `rescue` after it
    private def parse_statement_with_modifiers




      start = peek.location.start_pos
      node = parse_statement_body

      _remaining_before_loop = remaining
      while true


        case peek.type
        when :if, :unless, :while, :until
          keyword = advance
          condition = parse_expression
          statements = ::Parfe::AST::StatementsNode.new(body: [node].freeze, location: node.location)
          node =
            case keyword.type
            when :if
              ::Parfe::AST::IfNode.new(predicate: condition, statements: statements, subsequent: nil, location: location_from(start))
            when :unless
              ::Parfe::AST::UnlessNode.new(predicate: condition, statements: statements, else_clause: nil, location: location_from(start))
            else
              if node.is_a?(::Parfe::AST::BeginNode)
                raise syntax_error("`begin ... end #{keyword.type}` is not supported", keyword)
              end
              if keyword.type == :while
                ::Parfe::AST::WhileNode.new(predicate: condition, contract: [].freeze, contract_location: nil, statements: statements, location: location_from(start))
              else
                ::Parfe::AST::UntilNode.new(predicate: condition, contract: [].freeze, contract_location: nil, statements: statements, location: location_from(start))
              end
            end
        when :rescue
          advance
          rescue_expression = parse_expression
          node = ::Parfe::AST::RescueModifierNode.new(expression: node, rescue_expression: rescue_expression, location: location_from(start))
        else
          break
        end
      end

      node
    end

    private def parse_statement_body




      start = peek.location.start_pos

      case peek.type
      when :let, :var
        return parse_declaration
      when :"*"
        return parse_multi_write([].freeze, start)
      when :assert
        return parse_assert
      when :check!
        return parse_check
      end
      if by_statement?
        raise bare_by
      end

      node = parse_expression

      if peek.type == :annotation
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        node =
          case node
          when ::Parfe::AST::SelfNode
            ::Parfe::AST::SelfTypeNode.new(type: ty, location: location_from(start))
          when ::Parfe::AST::ConstantReadNode
            ::Parfe::AST::ConstantDeclarationNode.new(name: node.name, type: ty, location: location_from(start))
          else
            ::Parfe::AST::AnnotationNode.new(expression: node, type: ty, location: location_from(start))
          end
      end

      if peek.type == :","
        return parse_multi_write([local_target(node)].freeze.dup, start)
      end

      node
    end

    # `let x = 1`, `var a, b = pair`, `let @id :: Integer`
    private def parse_declaration




      start = peek.location.start_pos
      kind = (advance.type == :var ? :var : :let)

      if peek.type == :ivar
        name = advance.value.to_sym
        unless peek.type == :annotation
          raise expected("`::` and the type of the instance variable".freeze)
        end
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        if peek.type == :where
          ty = parse_where(name, ty)
        end
        return ::Parfe::AST::InstanceVariableDeclarationNode.new(kind: kind, name: name, type: ty, location: location_from(start))
      end

      unless peek.type == :identifier || peek.type == :"*" || peek.type == :"("
        raise expected("a name".freeze)
      end
      target_start = peek.location.start_pos
      lefts, rest, rights = parse_targets([].freeze, false)
      first = lefts.first
      target =
        if rest.nil? && rights.empty? && lefts.size == 1 && first.is_a?(::Parfe::AST::LocalVariableTargetNode)
          first
        else
          ::Parfe::AST::MultiTargetNode.new(lefts: lefts, rest: rest, rights: rights, location: location_from(target_start))
        end
      expect(:"=")
      skip_newlines
      value = parse_multiple_values
      declare_targets(target)
      ::Parfe::AST::LocalVariableDeclarationNode.new(kind: kind, target: target, value: value, location: location_from(start))
    end

    # `a, b = pair`, `first, *rest = list`. `lefts` are the targets already read.
    private def parse_multi_write(lefts, start)




      unless lefts.empty?
        expect(:",")
      end
      all_lefts, rest, rights = parse_targets(lefts, false)
      expect(:"=")
      skip_newlines
      value = parse_multiple_values
      node = ::Parfe::AST::MultiWriteNode.new(lefts: all_lefts, rest: rest, rights: rights, value: value, location: location_from(start))
      declare_targets(node)
      node
    end

    # The targets of a multiple assignment until `=` or `)`. With `parameters`, the targets are block parameters.
    private def parse_targets(read, parameters)




      lefts = read.dup
      rest = nil
      rights = ::Array.new()
      unless lefts.empty?
        # `a,` was read
        if peek.type == :"=" || peek.type == :")"
          raise syntax_error("an implicit rest (`a, = x`) is not supported".freeze, peek)
        end
      end

      _remaining_before_loop = remaining
      while true


        if peek.type == :"*"
          if rest
            raise syntax_error("only one `*` is allowed".freeze, peek)
          end
          advance
          if peek.type == :"=" || peek.type == :"," || peek.type == :")" || peek.type == :"|"
            raise syntax_error("an anonymous `*` is not supported; name the variable".freeze, previous)
          end
          rest = target_variable(parameters)
        elsif peek.type == :"("
          start = peek.location.start_pos
          advance
          nested_lefts, nested_rest, nested_rights = parse_targets([].freeze, parameters)
          expect(:")")
          nested = ::Parfe::AST::MultiTargetNode.new(lefts: nested_lefts, rest: nested_rest, rights: nested_rights, location: location_from(start))
          if rest
            rights << nested
          else
            lefts << nested
          end
        else
          variable = target_variable(parameters)
          if rest
            rights << variable
          else
            lefts << variable
          end
        end

        unless accept(:",")
          break
        end
        if peek.type == :"=" || peek.type == :")" || peek.type == :"|"
          raise syntax_error("an implicit rest (`a, = x`) is not supported".freeze, peek)
        end
      end

      [lefts.freeze, rest, rights.freeze].freeze
    end

    private def target_variable(parameters)



      token = peek
      unless token.type == :identifier
        raise syntax_error("only local variables can be assigned in a multiple assignment".freeze, token)
      end
      advance
      name = token.value.to_sym
      if parameters
        declare(name)
        ::Parfe::AST::RequiredParameterNode.new(name: name, name_location: token.location, type: nil, location: token.location)
      else
        ::Parfe::AST::LocalVariableTargetNode.new(name: name, location: token.location)
      end
    end

    # The first target of a multiple assignment, read as an expression
    private def local_target(node)



      name = variable_name(node)
      unless name
        raise syntax_error("only local variables can be assigned in a multiple assignment".freeze, peek)
      end
      ::Parfe::AST::LocalVariableTargetNode.new(name: name, location: node.location)
    end

    private def declare_targets(node)


      declare_all(target_names(node))
    end

    # The local variables that the targets assign
    private def target_names(node)

      names = ::Array.new()
      case node
      when ::Parfe::AST::LocalVariableTargetNode
        names << node.name
      when ::Parfe::AST::MultiTargetNode
        node.lefts.each { |target| names.concat(target_names(target)) }
        rest = node.rest
        if rest
          names.concat(target_names(rest))
        end
        node.rights.each { |target| names.concat(target_names(target)) }
      when ::Parfe::AST::MultiWriteNode
        node.lefts.each { |target| names.concat(target_names(target)) }
        rest = node.rest
        if rest
          names.concat(target_names(rest))
        end
        node.rights.each { |target| names.concat(target_names(target)) }
      end
      names
    end

    private def declare_all(names); names.freeze


      index = 0
      _remaining_before_loop = remaining
      while index < names.size


        declare(names.fetch(index))
        index += 1
      end
    end

    # The right side of `=`, which may be a list: `a, b = 1, 2`
    private def parse_multiple_values




      start = peek.location.start_pos
      value = parse_assignment_value
      unless peek.type == :","
        return value
      end
      values = [value].freeze.dup
      _remaining_before_loop = remaining
      while accept(:",")


        skip_newlines
        values << parse_argument_value
      end
      ::Parfe::AST::ArrayNode.new(elements: values, location: location_from(start))
    end

    # --- Expressions

    # `a and b`, `not a`
    private def parse_expression




      start = peek.location.start_pos
      left = parse_not
      _remaining_before_loop = remaining
      while peek.type == :and || peek.type == :or


        operator = advance.type
        skip_newlines
        right = parse_not
        left =
          if operator == :and
            ::Parfe::AST::AndNode.new(left: left, right: right, location: location_from(start))
          else
            ::Parfe::AST::OrNode.new(left: left, right: right, location: location_from(start))
          end
      end
      left
    end

    private def parse_not




      unless peek.type == :not
        return parse_arg
      end
      start = peek.location.start_pos
      token = advance
      operand = parse_not
      call_node(operand, :!, token.location, [].freeze, start)
    end

    # An expression with assignments: `x = 1`, `x += 1`, `a.b = c`
    private def parse_arg




      start = peek.location.start_pos
      left = parse_ternary
      unless ::Parfe::Parser::ASSIGNMENT_OPERATORS.key?(peek.type)
        return left
      end
      operator_token = advance
      skip_newlines
      value = parse_assignment_value
      build_assignment(left, operator_token, value, start)
    end

    # The right side of an assignment: `x = y :: T`, `x = y rescue z`
    private def parse_assignment_value




      start = peek.location.start_pos
      value = parse_argument_value
      if peek.type == :rescue
        advance
        rescue_expression = parse_arg
        value = ::Parfe::AST::RescueModifierNode.new(expression: value, rescue_expression: rescue_expression, location: location_from(start))
      end
      value
    end

    # An expression with a type annotation: `x :: T`
    private def parse_argument_value




      start = peek.location.start_pos
      value = parse_arg
      unless peek.type == :annotation
        return value
      end
      advance(:type)
      ty = parse_type
      switch_mode(:expr_end)
      ::Parfe::AST::AnnotationNode.new(expression: value, type: ty, location: location_from(start))
    end

    private def build_assignment(target, operator_token, value, start)



      operator = ::Parfe::Parser::ASSIGNMENT_OPERATORS[operator_token.type]
      name = variable_name(target)
      loc = location(start, value.location.end_pos)

      unless operator
        if name
          declare(name)
          return ::Parfe::AST::LocalVariableWriteNode.new(name: name, value: value, location: loc)
        end
        case target
        when ::Parfe::AST::InstanceVariableReadNode
          return ::Parfe::AST::InstanceVariableWriteNode.new(name: target.name, value: value, location: loc)
        when ::Parfe::AST::ConstantReadNode
          return ::Parfe::AST::ConstantWriteNode.new(name: target.name, value: value, location: loc)
        when ::Parfe::AST::CallNode
          if attribute?(target)
            return target.with(name: :"#{target.name}=", arguments: [value].freeze, location: loc)
          end
          if index?(target)
            return target.with(name: :[]=, arguments: target.arguments + [value].freeze, location: loc)
          end
        end
        raise syntax_error("cannot assign to this expression".freeze, operator_token)
      end

      target_node =
        if name
          declare(name)
          ::Parfe::AST::LocalVariableTargetNode.new(name: name, location: target.location)
        else
          case target
          when ::Parfe::AST::InstanceVariableReadNode
            ::Parfe::AST::InstanceVariableTargetNode.new(name: target.name, location: target.location)
          when ::Parfe::AST::CallNode
            receiver = target.receiver
            if receiver && attribute?(target)
              ::Parfe::AST::CallTargetNode.new(receiver: receiver, name: target.name, safe_navigation: target.safe_navigation, location: target.location)
            elsif receiver && index?(target)
              ::Parfe::AST::IndexTargetNode.new(receiver: receiver, arguments: target.arguments, location: target.location)
            end
          end
        end
      unless target_node
        raise syntax_error("cannot assign to this expression".freeze, operator_token)
      end
      ::Parfe::AST::OperatorWriteNode.new(target: target_node, operator: operator, value: value, location: loc)
    end

    # The name of a local variable, or of a call without receiver and arguments that may be one
    private def variable_name(node)
      case node
      when ::Parfe::AST::LocalVariableReadNode
        node.name
      when ::Parfe::AST::CallNode
        if node.receiver.nil? && node.arguments.empty? && node.block.nil? && node.type_arguments.empty? &&
            node.location.end_pos == node.name_location.end_pos && node.name.match?(/\A[a-z_][A-Za-z0-9_]*\z/)
          node.name
        end
      end
    end

    # `a.b` without arguments
    private def attribute?(node)
      !node.receiver.nil? && node.arguments.empty? && node.block.nil? && node.location.end_pos == node.name_location.end_pos &&
        node.name.match?(/\A[A-Za-z_][A-Za-z0-9_]*\z/)
    end

    # `a[i]`
    private def index?(node)
      !node.receiver.nil? && node.name == :[] && node.block.nil?
    end

    # `c ? a : b`
    private def parse_ternary




      start = peek.location.start_pos
      condition = parse_range
      unless peek.type == :"?"
        return condition
      end
      advance
      skip_newlines
      then_node = parse_arg
      skip_newlines
      colon = expect(:":")
      skip_newlines
      else_node = parse_arg
      else_statements = ::Parfe::AST::StatementsNode.new(body: [else_node].freeze, location: else_node.location)
      ::Parfe::AST::IfNode.new(
        predicate: condition,
        statements: ::Parfe::AST::StatementsNode.new(body: [then_node].freeze, location: then_node.location),
        subsequent: ::Parfe::AST::ElseNode.new(statements: else_statements, location: clause_location(colon, else_statements)),
        location: location_from(start)
      )
    end

    private def parse_range




      start = peek.location.start_pos
      left = parse_binary(1)
      unless peek.type == :".." || peek.type == :"..."
        return left
      end
      operator = advance
      right = ::Parfe::Parser::EXPRESSION_END.include?(peek.type) ? nil : parse_binary(1)
      ::Parfe::AST::RangeNode.new(left: left, right: right, exclude_end: operator.type == :"...", location: location_from(start))
    end

    private def parse_binary(min_precedence)




      start = peek.location.start_pos
      left = parse_unary_minus
      _remaining_before_loop = remaining
      while true


        precedence = ::Parfe::Parser::BINARY_PRECEDENCE[peek.type]
        unless precedence && precedence >= min_precedence
          break
        end
        operator = advance
        skip_newlines
        right_start = peek.location.start_pos
        right = parse_binary(precedence + 1)
        # `a && b = c` is `a && (b = c)`
        if ::Parfe::Parser::ASSIGNMENT_OPERATORS.key?(peek.type)
          assignment_operator = advance
          skip_newlines
          right = build_assignment(right, assignment_operator, parse_assignment_value, right_start)
        end
        left =
          case operator.type
          when :"&&"
            ::Parfe::AST::AndNode.new(left: left, right: right, location: location_from(start))
          when :"||"
            ::Parfe::AST::OrNode.new(left: left, right: right, location: location_from(start))
          else
            call_node(left, operator.type, operator.location, [right].freeze, start)
          end
      end
      left
    end

    # `-x` binds less tightly than `**`: `-x ** 2` is `-(x ** 2)`, and so is `-2 ** 2`
    private def parse_unary_minus




      unless peek.type == :"-"
        return parse_pow
      end
      parse_negative
    end

    # `-x`, `-2`, and `-2 ** 2`, from the `-`
    private def parse_negative




      start = peek.location.start_pos
      minus = advance

      if (peek.type == :integer || peek.type == :float) && !peek.space_before
        number = advance
        if peek.type == :"**"
          # `-2 ** 2`
          positive = parse_number_value(number, nil)
          operator = advance
          exponent = parse_unary_minus
          power = call_node(positive, :**, operator.location, [exponent].freeze, number.location.start_pos)
          return call_node(power, :-@, minus.location, [].freeze, start)
        end
        return parse_postfix(parse_number_value(number, minus), start)
      end

      operand = parse_unary_minus
      call_node(operand, :-@, minus.location, [].freeze, start)
    end

    private def parse_pow




      start = peek.location.start_pos
      base = parse_unary
      unless peek.type == :"**"
        return base
      end
      operator = advance
      skip_newlines
      exponent = parse_unary_minus
      call_node(base, :**, operator.location, [exponent].freeze, start)
    end

    private def parse_unary




      start = peek.location.start_pos
      case peek.type
      when :"!", :"~", :"+"
        token = advance
        operand = parse_unary
        name = token.type == :"+" ? :+@ : token.type
        call_node(operand, name, token.location, [].freeze, start)
      when :"-"
        parse_negative
      else
        parse_postfix(parse_primary, start)
      end
    end

    private def call_node(receiver, name, name_location, arguments, start); arguments.freeze
      ::Parfe::AST::CallNode.new(
        receiver: receiver,
        name: name,
        name_location: name_location,
        type_arguments: [].freeze,
        type_arguments_location: nil,
        arguments: arguments,
        block: nil,
        safe_navigation: false,
        location: location_from(start)
      )
    end

    # `.foo`, `&.foo`, `::Foo`, `[i]` after an expression
    private def parse_postfix(operand, start)




      node = operand
      _remaining_before_loop = remaining
      while true


        case peek.type
        when :".", :"&."
          operator = advance
          skip_newlines
          node = parse_method_call(node, operator.type == :"&.", start)
        when :"::"
          advance
          if peek.type == :identifier
            # `Foo::bar(x)` calls a method
            node = parse_method_call(node, false, start)
          else
            token = expect(:constant)
            node = ::Parfe::AST::ConstantPathNode.new(parent: node, name: token.value.to_sym, location: location_from(start))
          end
        when :"["
          if peek.space_before && !node.is_a?(::Parfe::AST::LocalVariableReadNode)
            break
          end
          name_location = advance.location
          do_forbidden = forbid_do_block(false)
          arguments, block = parse_arguments(:"]")
          @no_do_block = do_forbidden
          if block
            raise syntax_error("a block cannot be passed to `[]`".freeze, previous)
          end
          node = ::Parfe::AST::CallNode.new(
            receiver: node,
            name: :[],
            name_location: name_location,
            type_arguments: [].freeze,
            type_arguments_location: nil,
            arguments: arguments,
            block: nil,
            safe_navigation: false,
            location: location_from(start)
          )
        when :newline
          # A method chain that continues on the next line: `foo\n  .bar`
          unless looking_at_leading_dot?
            break
          end
          advance
          skip_newlines
        else
          break
        end
      end
      node
    end

    private def looking_at_leading_dot?

      # The newline token has been read, so the lexer is right after it. The atomic group keeps a `.` in a comment
      # from matching.
      @lexer.looking_at?(/(?>(?:[ \t\r\n]+|#[^\n]*)*)&?\.(?![.\d])/)
    end

    # The method name and the rest of a call after `.`
    private def parse_method_call(receiver, safe_navigation, start)




      token = peek
      if token.type == :"["
        # `a.[](i)`
        advance(:expr_end)
        closing = expect(:"]", :expr_end)
        name_location = location(token.location.start_pos, closing.location.end_pos)
        return parse_call_rest(receiver, :[], name_location, safe_navigation, start)
      end
      unless token.type == :identifier || token.type == :constant || ::Parfe::Lexer::KEYWORDS.include?(token.value)
        raise expected("a method name".freeze)
      end
      advance(:expr_end)
      check_command_argument
      parse_call_rest(receiver, token.value.to_sym, token.location, safe_navigation, start)
    end

    # After a method name: a space and `-1` or `[1]` is an argument
    private def check_command_argument


      if looking_at?(::Parfe::Parser::COMMAND_ARGUMENT)
        switch_mode(:expr_beg)
        @command_arg = true
      end
    end

    # Type arguments, arguments, and a block after a method name
    private def parse_call_rest(receiver, name, name_location, safe_navigation, start)




      type_arguments = [].freeze
      type_arguments_location = nil
      if peek.type == :"⟨" && !peek.space_before
        type_arguments_start = peek.location.start_pos
        type_arguments = parse_type_arguments.freeze
        type_arguments_location = location_from(type_arguments_start)
        switch_mode(:expr_end)
      end

      arguments = [].freeze
      block = nil
      if peek.type == :"(" && !peek.space_before
        advance
        do_forbidden = forbid_do_block(false)
        arguments, block = parse_arguments(:")")
        @no_do_block = do_forbidden
      elsif command_argument_start?
        arguments, block = parse_command_arguments
      end

      if block.nil?
        block = parse_block
      end

      ::Parfe::AST::CallNode.new(
        receiver: receiver,
        name: name,
        name_location: name_location,
        type_arguments: type_arguments,
        type_arguments_location: type_arguments_location,
        arguments: arguments,
        block: block,
        safe_navigation: safe_navigation,
        location: location_from(start)
      )
    end

    private def command_argument_start?



      token = peek
      @command_arg || (token.space_before && ::Parfe::Parser::ARGUMENT_START.include?(token.type))
    end

    # The arguments of a call without parentheses: `puts x, y`. `do` after them belongs to the call.
    private def parse_command_arguments




      do_forbidden = forbid_do_block(true)
      arguments, block = parse_argument_list(nil)
      @no_do_block = do_forbidden
      if block.nil? && peek.type == :do && !@no_do_block
        block = parse_block
      end
      [arguments, block].freeze
    end

    # The arguments until `closing`, after the opening `(` or `[`
    private def parse_arguments(closing)




      skip_newlines
      arguments = parse_argument_list(closing)
      skip_newlines
      expect(closing)
      arguments
    end

    # Positional arguments, then keyword arguments, then a block argument. `closing` is nil without parentheses.
    private def parse_argument_list(closing)




      arguments = ::Array.new()
      keywords = ::Array.new()
      block = nil

      _remaining_before_loop = remaining
      until closing && peek.type == closing


        if block
          raise syntax_error("the block argument must be the last argument".freeze, peek)
        end

        start = peek.location.start_pos
        case peek.type
        when :"*"
          advance
          arguments << ::Parfe::AST::SplatNode.new(expression: parse_arg, location: location_from(start))
        when :"**"
          advance
          keywords << ::Parfe::AST::AssocSplatNode.new(value: parse_arg, location: location_from(start))
        when :"&"
          advance
          if peek.type == :"," || peek.type == closing
            raise syntax_error("an anonymous block argument is not supported".freeze, previous)
          end
          block = ::Parfe::AST::BlockArgumentNode.new(expression: parse_arg, location: location_from(start))
        when :"..."
          raise syntax_error("argument forwarding (`...`) is not supported".freeze, peek)
        when :label
          keywords << parse_label_assoc(!closing.nil?)
        else
          value = parse_argument_value
          if string_label?(value)
              keywords << parse_string_label_assoc(value, start)
          elsif peek.type == :"=>"
              advance
            skip_newlines
            keywords << ::Parfe::AST::AssocNode.new(key: value, value: parse_argument_value, location: location_from(start))
          else
            unless keywords.empty?
              raise syntax_error("positional arguments must come before keyword arguments".freeze, previous)
            end
            arguments << value
          end
        end

        unless accept(:",")
          break
        end
        skip_newlines
      end

      unless keywords.empty?
        keywords_location = location(keywords.fetch(0).location.start_pos, keywords.fetch(-1).location.end_pos)
        arguments << ::Parfe::AST::KeywordHashNode.new(elements: keywords, location: keywords_location)
      end
      [arguments.freeze, block].freeze
    end

    # `a: 1`, and `a:` that stands for `a: a`. In brackets, the value may be on the next line.
    private def parse_label_assoc(in_brackets)




      start = peek.location.start_pos
      token = advance
      name = token.value.chomp(":".freeze).to_sym
      key = ::Parfe::AST::SymbolNode.new(value: name, location: token.location)
      if in_brackets
        skip_newlines
      end
      shorthand =
        if in_brackets
          [:",", :")", :"]", :"}"].freeze.include?(peek.type)
        else
          peek.type == :"," || ::Parfe::Parser::EXPRESSION_END.include?(peek.type)
        end
      if shorthand && ::Parfe::Lexer::KEYWORDS.include?(name.to_s)
        raise syntax_error("`#{name}:` cannot stand for `#{name}: #{name}` because `#{name}` is a keyword", token)
      end
      value =
        if shorthand
          if declared?(name)
            ::Parfe::AST::LocalVariableReadNode.new(name: name, location: token.location)
          else
            ::Parfe::AST::CallNode.new(
              receiver: nil, name: name, name_location: token.location, type_arguments: [].freeze, type_arguments_location: nil, arguments: [].freeze, block: nil,
              safe_navigation: false, location: token.location
            )
          end
        else
          skip_newlines
          parse_argument_value
        end
      ::Parfe::AST::AssocNode.new(key: key, value: value, location: location_from(start))
    end

    # `"a": 1`
    private def string_label?(node)



      (node.is_a?(::Parfe::AST::StringNode) || node.is_a?(::Parfe::AST::InterpolatedStringNode)) &&
        peek.type == :":" && !peek.space_before
    end

    private def parse_string_label_assoc(string, start)




      advance
      skip_newlines
      key =
        case string
        when ::Parfe::AST::StringNode
          ::Parfe::AST::SymbolNode.new(value: string.value.to_sym, location: string.location)
        when ::Parfe::AST::InterpolatedStringNode
          ::Parfe::AST::InterpolatedSymbolNode.new(parts: string.parts, location: string.location)
        else
          raise "a string label is a string".freeze
        end
      ::Parfe::AST::AssocNode.new(key: key, value: parse_argument_value, location: location_from(start))
    end

    # `{ |x| ... }` or `do |x| ... end` after a call
    private def parse_block




      if peek.type == :"{"
        parse_brace_block
      elsif peek.type == :do && !@no_do_block
        parse_do_block
      end
    end

    private def parse_brace_block




      start = peek.location.start_pos
      advance
      open_scope(false)
      parameters = parse_block_parameters
      do_forbidden = forbid_do_block(false)
      body = parse_statements([:"}"].freeze)
      @no_do_block = do_forbidden
      expect(:"}")
      close_scope
      ::Parfe::AST::BlockNode.new(parameters: parameters, body: body, location: location_from(start))
    end

    private def parse_do_block




      start = peek.location.start_pos
      advance
      open_scope(false)
      parameters = parse_block_parameters
      do_forbidden = forbid_do_block(false)
      body = parse_body
      @no_do_block = do_forbidden
      expect(:end)
      close_scope
      ::Parfe::AST::BlockNode.new(parameters: parameters, body: body, location: location_from(start))
    end

    private def parse_block_parameters




      skip_newlines
      if peek.type == :"||"
        advance
        return nil
      end
      unless peek.type == :"|"
        return nil
      end
      start = peek.location.start_pos
      advance
      parse_parameters(:"|", start)
    end

    # --- Primary expressions

    private def parse_primary




      start = peek.location.start_pos
      token = peek

      case token.type
      when :integer, :float
        parse_number_value(advance, nil)
      when :string_begin
        parse_string
      when :heredoc_begin
        parse_heredoc
      when :symbol
        advance
        ::Parfe::AST::SymbolNode.new(value: token.value.delete_prefix(":".freeze).to_sym, location: token.location)
      when :symbol_begin
        parse_symbol_literal
      when :regexp_begin
        parse_regexp
      when :words_begin, :symbols_begin
        parse_words
      when :character
        advance
        ::Parfe::AST::StringNode.new(value: unescape(token.value.delete_prefix("?".freeze), true, "".freeze, false), location: token.location)
      when :ivar
        advance
        ::Parfe::AST::InstanceVariableReadNode.new(name: token.value.to_sym, location: token.location)
      when :constant
        parse_constant
      when :identifier
        parse_identifier
      when :"(" then parse_parentheses
      when :"[" then parse_array
      when :"{" then parse_hash
      when :"->" then parse_lambda
      when :"::"
        advance
        name = expect(:constant)
        ::Parfe::AST::ConstantPathNode.new(parent: nil, name: name.value.to_sym, location: location_from(start))
      when :"..", :"..."
        operator = advance
        right = parse_binary(1)
        ::Parfe::AST::RangeNode.new(left: nil, right: right, exclude_end: operator.type == :"...", location: location_from(start))
      when :nil
        advance
        ::Parfe::AST::NilNode.new(location: token.location)
      when :true
        advance
        ::Parfe::AST::TrueNode.new(location: token.location)
      when :false
        advance
        ::Parfe::AST::FalseNode.new(location: token.location)
      when :self
        advance
        ::Parfe::AST::SelfNode.new(location: token.location)
      when :if then parse_if
      when :unless then parse_unless
      when :while, :until then parse_while
      when :case then parse_case
      when :begin then parse_begin
      when :return, :break, :next then parse_jump
      when :yield then parse_yield
      when :super then parse_super
      when :new then parse_new
      when :def, :private, :protected, :overridable, :abstract, :override, :redefine, :final, :trusted
        parse_modified_declaration
      when :class
        parse_class(start, :public)
      when :module
        parse_module(start, :public)
      when :interface
        parse_interface(start, :public)
      when :data
        parse_data(start, :public)
      when :type
        parse_type_alias(start, :public)
      when :import then parse_import
      when :implements then parse_implements
      when :mix then parse_mix
      when :extern then parse_extern
      when :ractor then parse_ractor
      when :let, :var
        raise syntax_error("`#{token.value}` must start a statement", token)
      when :not
        raise syntax_error("`not` must start an expression; use `!`".freeze, token)
      else
        message = ::Parfe::Parser::UNSUPPORTED_KEYWORDS[token.type]
        if message
          raise syntax_error(message, token)
        end
        if ::Parfe::Parser::METHOD_CLAUSES.include?(token.type)
          raise syntax_error("`#{token.value}` must be in the lines after the signature of a method", token)
        end
        if ::Parfe::Parser::SPECIFICATION_KEYWORDS.include?(token.type)
          raise syntax_error("`#{token.value}` is not supported yet", token)
        end
        if token.type == :result
          # `result` in `⟦ ⟧` is the value of the method, which no variable can be named
          if @in_ruby_expression
            advance
            return ::Parfe::AST::LocalVariableReadNode.new(name: :result, location: token.location)
          end
          raise syntax_error("`result` is only in specifications".freeze, token)
        end
        raise unexpected
      end
    end

    # The number of the token, negative after `minus`
    private def parse_number_value(token, minus)
      text = token.value
      negative = !minus.nil?
      start = minus ? minus.location.start_pos : token.location.start_pos
      loc = location(start, token.location.end_pos)
      if token.type == :integer
        value = Integer(text)
        ::Parfe::AST::IntegerNode.new(value: negative ? -value : value, location: loc)
      else
        value = Float(text)
        ::Parfe::AST::FloatNode.new(value: negative ? -value : value, location: loc)
      end
    end

    # A local variable, or a method call without receiver
    private def parse_identifier




      start = peek.location.start_pos
      token = advance
      name = token.value.to_sym
      if ::Parfe::Parser::UNSUPPORTED_NAMES.include?(name)
        raise syntax_error("`#{name}` is not supported", token)
      end
      if declared?(name) && !looking_at?(/\(/)
        return ::Parfe::AST::LocalVariableReadNode.new(name: name, location: token.location)
      end
      check_command_argument
      parse_call_rest(nil, name, token.location, false, start)
    end

    # `Foo`, and `Integer("1")` that calls a method
    private def parse_constant




      start = peek.location.start_pos
      token = advance
      if looking_at?(/\(/)
        return parse_call_rest(nil, token.value.to_sym, token.location, false, start)
      end
      ::Parfe::AST::ConstantReadNode.new(name: token.value.to_sym, location: token.location)
    end

    private def parse_parentheses




      start = peek.location.start_pos
      advance
      do_forbidden = forbid_do_block(false)
      body = parse_statements([:")"].freeze)
      @no_do_block = do_forbidden
      expect(:")")
      ::Parfe::AST::ParenthesesNode.new(body: body.body.empty? ? nil : body, location: location_from(start))
    end

    private def parse_array




      start = peek.location.start_pos
      advance
      do_forbidden = forbid_do_block(false)
      arguments, block = parse_arguments(:"]")
      @no_do_block = do_forbidden
      if block
        raise syntax_error("a block argument is not allowed in an array".freeze, previous)
      end
      elements = arguments.map do |element|
        if element.is_a?(::Parfe::AST::KeywordHashNode)
          ::Parfe::AST::HashNode.new(elements: element.elements, location: element.location)
        else
          element
        end
      end
      ::Parfe::AST::ArrayNode.new(elements: elements, location: location_from(start))
    end

    private def parse_hash




      start = peek.location.start_pos
      advance
      elements = ::Array.new()
      do_forbidden = forbid_do_block(false)
      skip_newlines
      _remaining_before_loop = remaining
      until peek.type == :"}"


        element_start = peek.location.start_pos
        case peek.type
        when :"**"
          advance
          elements << ::Parfe::AST::AssocSplatNode.new(value: parse_arg, location: location_from(element_start))
        when :label
          elements << parse_label_assoc(true)
        else
          key = parse_argument_value
          if string_label?(key)
            elements << parse_string_label_assoc(key, element_start)
          else
            expect(:"=>")
            skip_newlines
            elements << ::Parfe::AST::AssocNode.new(key: key, value: parse_argument_value, location: location_from(element_start))
          end
        end
        skip_newlines
        unless accept(:",")
          break
        end
        skip_newlines
      end
      @no_do_block = do_forbidden
      expect(:"}")
      ::Parfe::AST::HashNode.new(elements: elements, location: location_from(start))
    end

    # `->(x :: Integer) { x + 1 }`
    private def parse_lambda




      start = peek.location.start_pos
      advance
      open_scope(false)
      parameters = nil
      if peek.type == :"("
        parameters_start = peek.location.start_pos
        advance
        parameters = parse_parameters(:")", parameters_start)
      end
      body =
        if accept(:"{")
          do_forbidden = forbid_do_block(false)
          statements = parse_statements([:"}"].freeze)
          @no_do_block = do_forbidden
          expect(:"}")
          statements
        elsif accept(:do)
          do_forbidden = forbid_do_block(false)
          statements = parse_body
          @no_do_block = do_forbidden
          expect(:end)
          statements
        else
          raise expected("`{` or `do`".freeze)
        end
      close_scope
      ::Parfe::AST::LambdaNode.new(parameters: parameters, body: body, location: location_from(start))
    end

    # --- Literals

    private def parse_string




      start = peek.location.start_pos
      node = parse_string_literal
      # `"a" "b"`
      _remaining_before_loop = remaining
      while peek.type == :string_begin && peek.space_before


        following = parse_string_literal
        parts = string_parts(node) + string_parts(following)
        node = ::Parfe::AST::InterpolatedStringNode.new(parts: parts, location: location_from(start))
      end
      node
    end

    private def string_parts(node)
      node.is_a?(::Parfe::AST::InterpolatedStringNode) ? node.parts : [node].freeze
    end

    private def parse_string_literal




      start = peek.location.start_pos
      opening = advance
      parts = parse_literal_parts(opening)
      if parts.size == 1 && parts[0].is_a?(::Parfe::AST::StringNode)
        ::Parfe::AST::StringNode.new(value: parts[0].value, location: location_from(start))
      elsif parts.empty?
        ::Parfe::AST::StringNode.new(value: "".freeze, location: location_from(start))
      else
        ::Parfe::AST::InterpolatedStringNode.new(parts: parts, location: location_from(start))
      end
    end

    # `<<~EOS`, whose body comes after the line. The common indentation of the lines of the body is removed, as Ruby
    # does: a line of spaces and tabs only does not count, and a tab is up to the next column of a multiple of 8. The
    # location of the node is of `<<~EOS`, which the location of the expression around it ends with.
    private def parse_heredoc




      refusal = @heredoc_refusal
      if refusal
        raise syntax_error(refusal, peek)
      end
      opening = advance
      interpolating = !opening.value.include?("'".freeze)
      items = ::Array.new()
      _remaining_before_loop = remaining
      while peek.type != :string_end


        token = peek
        case token.type
        when :string_content
          advance
          items << token
        when :interpolation_begin
          items << parse_literal_part(opening, false)
        else
          raise unexpected
        end
      end
      closing = advance
      body_start = closing.location.start_pos
      content = @source.content
      line_start = ->(pos) { pos == body_start || content.getbyte(pos - 1) == 10 }
      widths = items.filter_map do |item|
        start = item.location.start_pos
        if !line_start.call(start)
          nil
        elsif item.is_a?(::Parfe::Token)
          item.value.match?(/\A[ \t]*\r?\n\z/) ? nil : indentation_width(item.value)
        else
          0
        end
      end
      width = widths.min || 0
      parts = items.map do |item|
        if item.is_a?(::Parfe::Token)
          text = (line_start.call(item.location.start_pos) ? dedent(item.value, width) : item.value)
          value = (interpolating ? unescape(text, true, "".freeze, false) : text.dup)
          ::Parfe::AST::StringNode.new(value: value, location: item.location)
        else
          item
        end
      end
      parts = merge_string_parts(parts.reject { |part| part.is_a?(::Parfe::AST::StringNode) && part.value.empty? })
      @previous = opening
      if parts.empty?
        ::Parfe::AST::StringNode.new(value: "".freeze, location: opening.location, heredoc_location: closing.location)
      elsif parts.size == 1 && parts[0].is_a?(::Parfe::AST::StringNode)
        ::Parfe::AST::StringNode.new(value: parts[0].value, location: opening.location, heredoc_location: closing.location)
      else
        ::Parfe::AST::InterpolatedStringNode.new(parts: parts, location: opening.location, heredoc_location: closing.location)
      end
    end

    # The columns of the spaces and the tabs at the start of the line
    private def indentation_width(line)
      column = 0
      line.each_char do |char|
        if char == " ".freeze
          column += 1
        elsif char == "\t".freeze
          column = (column / 8 + 1) * 8
        else
          break
        end
      end
      column
    end

    # The line without the spaces and the tabs of its first `width` columns. A tab that goes past them is kept.
    private def dedent(line, width)
      column = 0
      index = 0
      while index < line.size && column < width

        char = line[index]
        if char == " ".freeze
          column += 1
        elsif char == "\t".freeze
          following = (column / 8 + 1) * 8
          if following > width
            break
          end
          column = following
        else
          break
        end
        index += 1
      end
      line[index..] || "".freeze.dup
    end

    private def parse_symbol_literal




      start = peek.location.start_pos
      opening = advance
      parts = parse_literal_parts(opening)
      if parts.empty?
        ::Parfe::AST::SymbolNode.new(value: :"", location: location_from(start))
      elsif parts.size == 1 && parts[0].is_a?(::Parfe::AST::StringNode)
        ::Parfe::AST::SymbolNode.new(value: parts[0].value.to_sym, location: location_from(start))
      else
        ::Parfe::AST::InterpolatedSymbolNode.new(parts: parts, location: location_from(start))
      end
    end

    private def parse_regexp




      start = peek.location.start_pos
      opening = advance
      read = ::Array.new()
      _remaining_before_loop = remaining
      while peek.type != :regexp_end


        read << parse_literal_part(opening, false)
      end
      closing = advance
      options = closing.value[1..] || "".freeze.dup
      parts = merge_string_parts(read)
      if parts.empty?
        ::Parfe::AST::RegularExpressionNode.new(source: "".freeze, options: options, location: location_from(start))
      elsif parts.size == 1 && parts[0].is_a?(::Parfe::AST::StringNode)
        ::Parfe::AST::RegularExpressionNode.new(source: parts[0].value, options: options, location: location_from(start))
      else
        ::Parfe::AST::InterpolatedRegularExpressionNode.new(parts: parts, options: options, location: location_from(start))
      end
    end

    # `%w[a b]`, `%i[a b]`
    private def parse_words




      start = peek.location.start_pos
      opening = advance
      symbols = opening.type == :symbols_begin
      elements = ::Array.new()
      word = ::Array.new()
      _remaining_before_loop = remaining
      while true


        if peek.type == :words_separator || peek.type == :string_end
          unless word.empty?
            word_start = word.fetch(0).location.start_pos
            elements << word_node(merge_string_parts(word.dup), symbols, location_from(word_start))
            word.clear
          end
          if advance.type == :string_end
            break
          end
        else
          word << parse_literal_part(opening, true)
        end
      end
      ::Parfe::AST::ArrayNode.new(elements: elements, location: location_from(start))
    end

    private def word_node(parts, symbols, loc); parts.freeze
      if parts.size == 1 && parts[0].is_a?(::Parfe::AST::StringNode)
        if symbols
          ::Parfe::AST::SymbolNode.new(value: parts[0].value.to_sym, location: loc)
        else
          ::Parfe::AST::StringNode.new(value: parts[0].value, location: loc)
        end
      elsif symbols
        ::Parfe::AST::InterpolatedSymbolNode.new(parts: parts, location: loc)
      else
        ::Parfe::AST::InterpolatedStringNode.new(parts: parts, location: loc)
      end
    end

    # The parts until `:string_end`, which is consumed
    private def parse_literal_parts(opening)




      parts = ::Array.new()
      _remaining_before_loop = remaining
      while peek.type != :string_end


        parts << parse_literal_part(opening, true)
      end
      advance
      merge_string_parts(parts)
    end

    # A `:string_content` or an interpolation
    private def parse_literal_part(opening, unescaped)




      token = peek
      case token.type
      when :string_content
        advance
        value =
          if unescaped
            words = opening.type == :words_begin || opening.type == :symbols_begin
            unescape(token.value, interpolating?(opening), opening.value[-1] || "".freeze, words)
          else
            token.value
          end
        ::Parfe::AST::StringNode.new(value: value, location: token.location)
      when :interpolation_begin
        start = token.location.start_pos
        advance
        do_forbidden = forbid_do_block(false)
        statements = parse_statements([:interpolation_end].freeze)
        @no_do_block = do_forbidden
        expect(:interpolation_end)
        ::Parfe::AST::EmbeddedStatementsNode.new(statements: statements.body.empty? ? nil : statements, location: location_from(start))
      else
        raise unexpected
      end
    end

    private def interpolating?(opening)
      value = opening.value
      !(value.end_with?("'".freeze) || value.start_with?("%q".freeze) || value.start_with?("%w".freeze) || value.start_with?("%i".freeze) ||
        value.start_with?("%s".freeze))
    end

    # Joins the adjacent `StringNode`s
    private def merge_string_parts(parts); parts.freeze
      merged = ::Array.new()
      parts.each do |part|
        last = merged.last
        if last.is_a?(::Parfe::AST::StringNode) && part.is_a?(::Parfe::AST::StringNode)
          merged[-1] = ::Parfe::AST::StringNode.new(
            value: last.value + part.value,
            location: location(last.location.start_pos, part.location.end_pos)
          )
        else
          merged << part
        end
      end
      merged
    end

    # The value of the escape sequences in a literal. A literal without interpolation only has `\\` and `\` before
    # its delimiter, and before a space in `%w`. `delimiter` is the opening one.
    private def unescape(text, interpolating, delimiter, words)
      unless text.include?("\\".freeze)
        return text.dup
      end

      scanner = ::StringScanner.new(text)
      unescaped = ::String.new(encoding: ::Encoding::BINARY)
      pos = 0
      until scanner.eos?

        plain = scanner.scan(/[^\\]+/)
        if plain
          unescaped << plain.b
        elsif !interpolating
          escaped = scanner.scan(/\\./m)
          char = (escaped && escaped[1]) || "\\".freeze
          if escaped.nil?
            scanner.skip(/\\/)
          end
          if char == "\\".freeze || char == delimiter || char == ::Parfe::Lexer::PERCENT_PAIRS[delimiter] || (words && char == " ".freeze)
            unescaped << char.b
          else
            unescaped << "\\".freeze.b
            unescaped << char.b
          end
        elsif scanner.scan(/\\u\{([0-9a-fA-F ]+)\}/)
          unescaped << (scanner[1] || "".freeze).split.map { |hex| hex.hex.chr(::Encoding::UTF_8).b }.join
        elsif scanner.scan(/\\u(\h{4})/)
          unescaped << (scanner[1] || "".freeze).hex.chr(::Encoding::UTF_8).b
        elsif scanner.scan(/\\x(\h{1,2})/)
          unescaped << (scanner[1] || "".freeze).hex.chr
        elsif scanner.scan(/\\([0-7]{1,3})/)
          unescaped << (scanner[1] || "".freeze).oct.chr
        elsif scanner.skip(/\\\r?\n/)
          # A line continuation
        else
          escaped = scanner.scan(/\\./m) || "\\".freeze
          char = escaped[1] || "".freeze
          unescaped << (::Parfe::Parser::ESCAPES[char] || char).b
        end
        # Each case reads a character at least, as the text does not end where the round begins
        now = scanner.pos
        raise "check! failed: pos < now ∧ now ≤ text.bytesize" unless ((pos < now) && (now <= text.bytesize))
        pos = now
      end
      unescaped.force_encoding(::Encoding::UTF_8)
      unescaped
    end

    # --- Control flow

    private def parse_if




      start = peek.location.start_pos
      advance
      node = parse_if_rest(start)
      expect(:end)
      node.with(location: location_from(start))
    end

    # After `if` or `elsif`
    private def parse_if_rest(start)




      condition = parse_expression
      parse_then
      statements = parse_statements([:elsif, :else, :end].freeze)
      subsequent =
        case peek.type
        when :elsif
          elsif_start = peek.location.start_pos
          advance
          parse_if_rest(elsif_start)
        when :else
          parse_else([:end].freeze)
        end
      ::Parfe::AST::IfNode.new(predicate: condition, statements: statements, subsequent: subsequent, location: location_from(start))
    end

    private def parse_unless




      start = peek.location.start_pos
      advance
      condition = parse_expression
      parse_then
      statements = parse_statements([:else, :end].freeze)
      else_clause = nil
      if peek.type == :else
        else_clause = parse_else([:end].freeze)
      end
      expect(:end)
      ::Parfe::AST::UnlessNode.new(predicate: condition, statements: statements, else_clause: else_clause, location: location_from(start))
    end

    private def parse_while




      start = peek.location.start_pos
      keyword = advance
      do_forbidden = forbid_do_block(true)
      condition = parse_expression
      @no_do_block = do_forbidden
      unless accept(:do)
        unless peek.type == :newline || peek.type == :";"
          raise expected("`do` or a newline".freeze)
        end
      end
      skip_separators
      contract = ::Array.new()
      contract_location = nil
      contract_start = peek.location.start_pos
      _remaining_before_loop = remaining
      while peek.type == :invariant || peek.type == :decreases


        contract << parse_loop_clause
        contract_location = location_from(contract_start)
        end_clause
      end
      statements = parse_statements([:end].freeze)
      expect(:end)
      if keyword.type == :while
        ::Parfe::AST::WhileNode.new(
          predicate: condition, contract: contract, contract_location: contract_location, statements: statements, location: location_from(start)
        )
      else
        ::Parfe::AST::UntilNode.new(
          predicate: condition, contract: contract, contract_location: contract_location, statements: statements, location: location_from(start)
        )
      end
    end

    private def parse_case




      start = peek.location.start_pos
      advance
      condition = (peek.type == :newline || peek.type == :";") ? nil : parse_expression
      skip_separators
      conditions = ::Array.new()
      _remaining_before_loop = remaining
      while peek.type == :when


        when_start = peek.location.start_pos
        advance
        values = ::Array.new()
        _remaining_before_loop_2 = remaining
        while true


          value_start = peek.location.start_pos
          if accept(:"*")
            values << ::Parfe::AST::SplatNode.new(expression: parse_arg, location: location_from(value_start))
          else
            values << parse_arg
          end
          unless accept(:",")
            break
          end
          skip_newlines
        end
        parse_then
        statements = parse_statements([:when, :else, :end].freeze)
        conditions << ::Parfe::AST::WhenNode.new(conditions: values, statements: statements, location: location_from(when_start))
      end
      if peek.type == :in
        raise syntax_error("pattern matching is not supported".freeze, peek)
      end
      if conditions.empty?
        raise expected("`when`".freeze)
      end
      else_clause = nil
      if peek.type == :else
        else_clause = parse_else([:end].freeze)
      end
      expect(:end)
      ::Parfe::AST::CaseNode.new(predicate: condition, conditions: conditions, else_clause: else_clause, location: location_from(start))
    end

    private def parse_begin




      start = peek.location.start_pos
      advance
      statements = parse_statements([:rescue, :else, :ensure, :end].freeze)
      node = parse_begin_clauses(statements, start)
      expect(:end)
      node.with(location: location_from(start))
    end

    # `return`, `break`, `next`
    private def parse_jump




      start = peek.location.start_pos
      keyword = advance
      value = ::Parfe::Parser::EXPRESSION_END.include?(peek.type) ? nil : parse_argument_value
      if peek.type == :","
        raise syntax_error("`#{keyword.value}` with more than one value is not supported; use an array", peek)
      end
      case keyword.type
      when :return
        ::Parfe::AST::ReturnNode.new(value: value, location: location_from(start))
      when :break
        ::Parfe::AST::BreakNode.new(value: value, location: location_from(start))
      else
        ::Parfe::AST::NextNode.new(value: value, location: location_from(start))
      end
    end

    private def parse_yield




      start = peek.location.start_pos
      advance(:expr_end)
      check_command_argument
      arguments = [].freeze
      block = nil
      if peek.type == :"(" && !peek.space_before
        advance
        do_forbidden = forbid_do_block(false)
        arguments, block = parse_arguments(:")")
        @no_do_block = do_forbidden
      elsif command_argument_start?
        do_forbidden = forbid_do_block(true)
        arguments, block = parse_argument_list(nil)
        @no_do_block = do_forbidden
      end
      if block
        raise syntax_error("a block argument cannot be passed to `yield`".freeze, previous)
      end
      ::Parfe::AST::YieldNode.new(arguments: arguments, location: location_from(start))
    end

    private def parse_super




      start = peek.location.start_pos
      keyword = advance(:expr_end)
      check_command_argument
      arguments, given =
        if peek.type == :"(" && !peek.space_before
          advance
          do_forbidden = forbid_do_block(false)
          enclosed = parse_arguments(:")")
          @no_do_block = do_forbidden
          enclosed
        elsif command_argument_start?
          parse_command_arguments
        else
          raise syntax_error("`super` without arguments is not supported; pass the arguments explicitly".freeze, keyword)
        end
      block = given.nil? ? parse_block : given
      ::Parfe::AST::SuperNode.new(arguments: arguments, block: block, location: location_from(start))
    end

    # `new Point(x: 1)`, `new Hash⟨String, Integer⟩`, `new self(...)`
    private def parse_new




      start = peek.location.start_pos
      advance(:type)
      ty =
        if peek.type == :self
          token = advance(:type)
          ::Parfe::AST::Types::Self.new(location: token.location)
        else
          parse_type_name
        end
      switch_mode(:expr_end)
      arguments = [].freeze
      block = nil
      if peek.type == :"(" && !peek.space_before
        advance
        do_forbidden = forbid_do_block(false)
        arguments, block = parse_arguments(:")")
        @no_do_block = do_forbidden
      end
      if block.nil?
        block = parse_block
      end
      ::Parfe::AST::NewNode.new(type: ty, arguments: arguments, block: block, location: location_from(start))
    end

    # `ractor [n, xs] { ... }`, whose body sees the variables that it lists, as `ractor [] { ... }` sees none
    private def parse_ractor




      start = peek.location.start_pos
      advance
      variables = ::Array.new()
      list_start = expect(:"[").location.start_pos
      skip_newlines
      _remaining_before_loop = remaining
      until peek.type == :"]"


        token = expect(:identifier, :expr_end)
        variables << ::Parfe::AST::LocalVariableReadNode.new(name: token.value.to_sym, location: token.location)
        skip_newlines
        unless accept(:",")
          break
        end
        skip_newlines
      end
      expect(:"]", :expr_end)
      list_location = location_from(list_start)
      opening = peek
      closing_type =
        if opening.type == :"{"
          :"}"
        elsif opening.type == :do && !@no_do_block
          :end
        else
          raise expected("`{`".freeze)
        end
      advance
      listed = variables.freeze
      open_scope(false)
      declare_all(listed.map { |variable| variable.name })
      do_forbidden = forbid_do_block(false)
      body = closing_type == :end ? parse_body : parse_statements([:"}"].freeze)
      @no_do_block = do_forbidden
      closing = expect(closing_type)
      close_scope
      ::Parfe::AST::RactorNode.new(
        variables: listed, list_location: list_location, body: body, opening_location: opening.location, closing_location: closing.location,
        location: location_from(start)
      )
    end

    # --- Declarations

    # `pure def` is how a method that changes nothing was written
    private def check_not_pure



      token = peek
      unless token.type == :identifier && token.value == "pure".freeze
        return
      end
      if [:def, :private, :protected, :overridable, :abstract, :override, :redefine, :final, :trusted].freeze.include?(peek_second(:expr_beg).type)
        raise syntax_error("a method is not marked `pure`: one without `modifies` changes nothing, so write `def`".freeze, token)
      end
    end

    # `def`, and the declarations after `private` and the method modifiers
    private def parse_modified_declaration




      start = peek.location.start_pos
      visibility = :public
      modifier = nil
      marked_final = false

      _remaining_before_loop = remaining
      while true


        token = peek
        case token.type
        when :private, :protected
          unless visibility == :public
            raise syntax_error("the visibility is already given".freeze, token)
          end
          visibility = token.type == :private ? :private : :protected
        when :overridable, :abstract, :override, :redefine
          if modifier
            raise syntax_error("`#{modifier}` is already given", token)
          end
          modifier =
            case token.type
            when :overridable then :overridable
            when :abstract then :abstract
            when :override then :override
            else :redefine
            end
        when :final
          marked_final = true
        when :trusted
          raise syntax_error("a method is not marked `trusted`: write the instance variables that it changes, and that no contract reads, as `untracked`, as `untracked var @cache :: Integer?`".freeze, token)
        else
          break
        end
        advance
      end

      check_not_pure
      if peek.type == :def
        return parse_def(start, visibility, modifier, marked_final)
      end

      if modifier || marked_final
        raise expected("`def`".freeze)
      end
      if visibility == :public
        raise unexpected
      end

      case peek.type
      when :class then parse_class(start, visibility)
      when :module then parse_module(start, visibility)
      when :interface then parse_interface(start, visibility)
      when :data then parse_data(start, visibility)
      when :type then parse_type_alias(start, visibility)
      else
        raise syntax_error("`#{visibility}` must be followed by a declaration, such as `#{visibility} def`", peek)
      end
    end

    private def parse_def(start, visibility, modifier, marked_final)




      expect(:def, :expr_end)

      singleton = false
      if peek.type == :self
        advance(:expr_end)
        expect(:".", :expr_end)
        singleton = true
      elsif (peek.type == :identifier || peek.type == :constant) && peek_second(:expr_end).type == :"."
        raise syntax_error("only `def self.name` can define a singleton method".freeze, peek)
      end

      name_token = peek
      name = parse_def_name
      name_location = location(name_token.location.start_pos, previous.location.end_pos)

      open_scope(true)
      switch_mode(:type)
      type_parameters = [].freeze
      type_parameters_location = nil
      if peek.type == :"⟨"
        type_parameters_start = peek.location.start_pos
        type_parameters = parse_type_parameters.freeze
        type_parameters_location = location_from(type_parameters_start)
      end

      parameters = nil
      if peek.type == :"("
        parameters_start = peek.location.start_pos
        advance
        parameters = parse_parameters(:")", parameters_start)
        switch_mode(:type)
      end

      return_type = nil
      if accept(:"→", :type)
        return_type = parse_type
      end

      # `def balance → Integer ≜ signed_sum(entries)`
      formula = nil
      if peek.type == :"≜"
        if @in_extern
          raise syntax_error("a method of `extern` has no body, and a method with a formula has one, which returns it".freeze, peek)
        end
        advance(:spec)
        skip_spec_newlines
        formula = parse_formula
      end

      contract = ::Array.new()
      contract_location = nil
      body = nil
      # A method without body ends at its signature or its last clause, before the newlines after them
      signature_end = previous.location.end_pos
      if peek.type == :"="
        # `def foo = expr`
        if @specification && !@in_extern
          raise syntax_error("a method of a specification has no body: write it in the implementation, the `.parfeb` file".freeze, peek)
        end
        advance(:expr_beg)
        skip_newlines
        value = parse_assignment_value
        body = ::Parfe::AST::StatementsNode.new(body: [value].freeze, location: value.location)
      else
        switch_mode(:expr_beg)
        unless peek.type == :newline || peek.type == :";"
          if parameters.nil? && (peek.type == :identifier || peek.type == :label || peek.type == :"*" || peek.type == :"&")
            raise syntax_error("write the parameters in parentheses".freeze, peek)
          end
          raise expected("a newline after the method signature".freeze)
        end
        skip_separators
        contract_start = peek.location.start_pos
        _remaining_before_loop = remaining
        while ::Parfe::Parser::METHOD_CLAUSES.include?(peek.type) || keeps_clause? || takes_clause? || leaves_clause? || calls_clause?


          contract << parse_method_clause
          contract_location = location_from(contract_start)
          signature_end = contract_location.end_pos
          end_clause
        end
        unless modifier == :abstract || @in_extern || @specification
          body = parse_body
          expect(:end)
        end
      end
      method_end = body ? previous.location.end_pos : signature_end

      close_scope
      # A method with a formula and no body is written by the formula
      if formula && !@in_interface && modifier != :abstract
        current = body
        if current.nil?
          body = ::Parfe::FormulaBody.define(parameters, formula, nil)
        elsif current.is_a?(::Parfe::AST::StatementsNode) && current.body.empty?
          body = ::Parfe::FormulaBody.define(parameters, formula, current) || current
        end
      end
      ::Parfe::AST::DefNode.new(
        name: name,
        name_location: name_location,
        singleton: singleton,
        visibility: visibility,
        modifier: modifier,
        final: marked_final,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        parameters: parameters,
        return_type: return_type,
        formula: formula,
        contract: contract,
        contract_location: contract_location,
        body: body,
        location: location(start, method_end)
      )
    end

    # `foo`, `foo?`, `foo=`, `class`, `==`, `[]`, `[]=`
    private def parse_def_name



      token = peek
      if token.type == :"["
        advance(:expr_end)
        unless peek.type == :"]" && !peek.space_before
          raise expected("`]`".freeze)
        end
        advance(:expr_end)
        if looking_at?(/=\(/)
          advance(:expr_end)
          return :[]=
        end
        return :[]
      end

      if ::Parfe::Parser::OPERATOR_METHOD_NAMES.include?(token.type)
        advance(:expr_end)
        # `def -@` and `def +@` are the unary operators
        if (token.type == :"-" || token.type == :"+") && looking_at?(/@/)
          @lexer.skip(/@/)
          return :"#{token.type}@"
        end
        return token.type
      end

      unless token.type == :identifier || token.type == :constant || ::Parfe::Lexer::KEYWORDS.include?(token.value)
        raise expected("a method name".freeze)
      end
      advance(:expr_end)
      if looking_at?(/=\(/)
        advance(:expr_end)
        return :"#{token.value}="
      end
      token.value.to_sym
    end

    # The parameters until `closing` after the opening `(` or `|`
    private def parse_parameters(closing, start)




      requireds = ::Array.new()
      optionals = ::Array.new()
      rest = nil
      keywords = ::Array.new()
      keyword_rest = nil
      block = nil

      skip_newlines
      _remaining_before_loop = remaining
      until peek.type == closing


        if block
          raise syntax_error("the block parameter must be the last parameter".freeze, peek)
        end

        parameter_start = peek.location.start_pos
        token = peek
        case token.type
        when :"*"
          operator = advance
          name_token = peek
          name = parameter_name
          rest = ::Parfe::AST::RestParameterNode.new(
            name: name, name_location: name_token.location, operator_location: operator.location,
            type: parse_parameter_type(closing), location: location_from(parameter_start)
          )
        when :"**"
          operator = advance
          if peek.type == :nil
            raise syntax_error("`**nil` is not supported".freeze, peek)
          end
          name_token = peek
          name = parameter_name
          keyword_rest = ::Parfe::AST::KeywordRestParameterNode.new(
            name: name, name_location: name_token.location, operator_location: operator.location,
            type: parse_parameter_type(closing), location: location_from(parameter_start)
          )
        when :"&", :escaping
          marked_escaping = !accept(:escaping).nil?
          operator = expect(:"&")
          name_token = peek
          name = parameter_name
          block = ::Parfe::AST::BlockParameterNode.new(
            name: name, name_location: name_token.location, operator_location: operator.location,
            type: parse_parameter_type(closing), escaping: marked_escaping, location: location_from(parameter_start)
          )
        when :label
          advance
          name = token.value.chomp(":".freeze).to_sym
          declare(name)
          if peek.type == :"," || peek.type == closing || peek.type == :annotation || peek.type == :newline
            keywords << ::Parfe::AST::RequiredKeywordParameterNode.new(
              name: name, name_location: token.location, type: parse_refined_parameter_type(name, closing), location: location_from(parameter_start)
            )
          else
            value = parse_default_value(closing)
            keywords << ::Parfe::AST::OptionalKeywordParameterNode.new(
              name: name, name_location: token.location, value: value, type: parse_refined_parameter_type(name, closing),
              location: location_from(parameter_start)
            )
          end
        when :"("
          unless closing == :"|"
            raise syntax_error("destructuring parameters are only for blocks".freeze, token)
          end
          advance
          lefts, nested_rest, rights = parse_targets([].freeze, true)
          expect(:")")
          requireds << ::Parfe::AST::MultiTargetNode.new(lefts: lefts, rest: nested_rest, rights: rights, location: location_from(parameter_start))
        when :"..."
          raise syntax_error("argument forwarding (`...`) is not supported".freeze, token)
        else
          name = parameter_name
          if accept(:"=")
            value = parse_default_value(closing)
            optionals << ::Parfe::AST::OptionalParameterNode.new(
              name: name, name_location: token.location, value: value, type: parse_refined_parameter_type(name, closing),
              location: location_from(parameter_start)
            )
          else
            unless optionals.empty? && rest.nil? && keywords.empty?
              raise syntax_error("required parameters after optional ones are not supported".freeze, token)
            end
            requireds << ::Parfe::AST::RequiredParameterNode.new(
              name: name, name_location: token.location, type: parse_refined_parameter_type(name, closing), location: location_from(parameter_start)
            )
          end
        end

        skip_newlines unless closing == :"|"
        unless accept(:",")
          break
        end
        skip_newlines
        if peek.type == closing && closing == :"|"
          raise syntax_error("a trailing comma in block parameters is not supported; write `|a, _|`".freeze, peek)
        end
      end
      skip_newlines
      expect(closing)

      ::Parfe::AST::ParametersNode.new(
        requireds: requireds,
        optionals: optionals,
        rest: rest,
        keywords: keywords,
        keyword_rest: keyword_rest,
        block: block,
        location: location_from(start)
      )
    end

    private def parameter_name



      token = peek
      unless token.type == :identifier
        if token.type == :"," || token.type == :")" || token.type == :"|"
          raise syntax_error("anonymous parameters are not supported".freeze, token)
        end
        raise expected("a parameter name".freeze)
      end
      advance
      name = token.value.to_sym
      declare(name)
      name
    end

    # `:: T` after a parameter
    private def parse_parameter_type(closing)




      unless peek.type == :annotation
        return nil
      end
      advance(:type)
      ty = parse_type(closing != :"|")
      switch_mode(:expr_end)
      ty
    end

    # `:: T where φ` after the parameter `name` of a method or a lambda, a refinement whose formula is about the
    # parameter
    private def parse_refined_parameter_type(name, closing)




      ty = parse_parameter_type(closing)
      if ty && closing != :"|" && peek.type == :where
        return parse_where(name, ty)
      end
      ty
    end

    private def parse_default_value(closing)




      skip_newlines
      refusal = refuse_heredocs("a heredoc is not a default value, which the specification writes as the implementation does: name it with a constant".freeze)
      value = closing == :"|" ? parse_binary(::Parfe::Parser::BITAND_PRECEDENCE) : parse_arg
      @heredoc_refusal = (refusal).freeze
      value
    end

    # Says why a heredoc is not where the parser is, as where the code is erased, which would leave the body of a
    # heredoc, and returns what it said before, which the caller says again where the syntax ends
    private def refuse_heredocs(message); message.freeze


      outer = @heredoc_refusal
      @heredoc_refusal = (message).freeze
      (outer).freeze
    end

    private def parse_class(start, visibility)




      expect(:class, :expr_end)
      if peek.type == :"<<"
        raise syntax_error("`class << self` is not supported; use `def self.name`".freeze, peek)
      end
      # A type of the specifications, as `seq⟨T⟩`, which `extern` declares, is named in lower case
      name_token = @in_extern && peek.type == :identifier && ::Parfe::Parser::SPEC_TYPES.include?(peek.value) ? advance(:expr_end) : expect(:constant)
      if looking_at?(/::/)
        raise syntax_error("`class A::B` is not supported; nest the declarations".freeze, name_token)
      end
      type_parameters, type_parameters_location = parse_declaration_type_parameters

      superclass = nil
      if peek.type == :"<"
        advance(:type)
        parsed = parse_type
        unless parsed.is_a?(::Parfe::AST::Types::Name) && peek.type != :"."
          raise syntax_error("the superclass must be a class name, such as `Base` or `Box⟨Integer⟩`; use `data` instead of `Struct.new`".freeze, peek)
        end
        superclass = parsed
        switch_mode(:expr_end)
      end

      body = parse_declaration_body
      ::Parfe::AST::ClassNode.new(
        name: name_token.value.to_sym,
        name_location: name_token.location,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        superclass: superclass,
        visibility: visibility,
        unchecked: false,
        body: body,
        location: location_from(start)
      )
    end

    private def parse_module(start, visibility)




      expect(:module, :expr_end)
      name_token = expect(:constant)
      if looking_at?(/::/)
        raise syntax_error("`module A::B` is not supported; nest the declarations".freeze, name_token)
      end
      type_parameters, type_parameters_location = parse_declaration_type_parameters
      body = parse_declaration_body
      ::Parfe::AST::ModuleNode.new(
        name: name_token.value.to_sym,
        name_location: name_token.location,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        visibility: visibility,
        body: body,
        location: location_from(start)
      )
    end

    private def parse_interface(start, visibility)




      expect(:interface, :expr_end)
      name_token = expect(:constant)
      type_parameters, type_parameters_location = parse_declaration_type_parameters
      @in_interface = true
      body = parse_declaration_body
      @in_interface = false
      ::Parfe::AST::InterfaceNode.new(
        name: name_token.value.to_sym,
        name_location: name_token.location,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        visibility: visibility,
        body: body,
        location: location_from(start)
      )
    end

    # The default value of a field of a `data` is a literal: the specification, which has no code, writes it, and the
    # Ruby runs it where `new` does not give the field, outside the namespaces of the `data`
    private def check_field_default(node)


      literal =
        case node
        when ::Parfe::AST::NilNode, ::Parfe::AST::TrueNode, ::Parfe::AST::FalseNode, ::Parfe::AST::IntegerNode, ::Parfe::AST::FloatNode,
             ::Parfe::AST::StringNode, ::Parfe::AST::SymbolNode
          true
        when ::Parfe::AST::ArrayNode
          node.elements.all? { |element| check_field_default(element) }
        when ::Parfe::AST::HashNode
          node.elements.all? do |element|
            element.is_a?(::Parfe::AST::AssocNode) && check_field_default(element.key) && check_field_default(element.value)
          end
        else
          false
        end
      unless literal
        raise syntax_error(::Parfe::Parser::FIELD_DEFAULT, node)
      end
      true
    end

    # `data Point(x :: Integer, y :: Integer) ... end`
    private def parse_data(start, visibility)




      expect(:data, :expr_end)
      name_token = expect(:constant)
      type_parameters, type_parameters_location = parse_declaration_type_parameters
      switch_mode(:expr_end)

      fields_start = peek.location.start_pos
      fields = parse_data_fields(false)
      fields_location = location_from(fields_start)

      new_visibility = :public
      new_visibility_location = nil
      open_scope(true)
      skip_separators
      body_start = peek.location.start_pos
      statements = ::Array.new()
      outer = @declaration_body
      @declaration_body = true
      _remaining_before_loop_2 = remaining
      until peek.type == :end


        if peek.type == :private && peek_second(:expr_beg).type == :new
          private_start = peek.location.start_pos
          advance
          advance
          new_visibility = :private
          new_visibility_location = location_from(private_start)
        else
          statement = parse_statement
          if @specification && !@in_extern
            check_specification_statement(statement)
          end
          statements << statement
        end
        # A method without body has read the newlines after it
        unless peek.type == :end || separator?(peek) || separator?(@previous)
          raise unexpected
        end
        skip_separators
      end
      @declaration_body = outer
      end_pos = statements.empty? ? body_start : statements.fetch(-1).location.end_pos
      body = ::Parfe::AST::StatementsNode.new(body: statements, location: location(body_start, end_pos))
      close_scope
      expect(:end)

      ::Parfe::AST::DataNode.new(
        name: name_token.value.to_sym,
        name_location: name_token.location,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        fields: fields,
        fields_location: fields_location,
        visibility: visibility,
        new_visibility: new_visibility,
        new_visibility_location: new_visibility_location,
        body: body,
        location: location_from(start)
      )
    end

    # `(x :: Integer, note = nil :: String?)`, the fields of a `data`, or of a `model data` where `modelled`
    private def parse_data_fields(modelled)




      fields = ::Array.new()
      unless peek.type == :"(" && !peek.space_before
        raise expected("`(` and the fields".freeze)
      end
      advance
      skip_newlines
      _remaining_before_loop = remaining
      until peek.type == :")"


        field_start = peek.location.start_pos
        field_visibility = :public
        if (peek.type == :private || peek.type == :protected) && peek_second(:expr_end).type != :annotation
          if modelled
            raise syntax_error("the fields of a `model data` are public: only the specifications read them".freeze, peek)
          end
          field_visibility = advance.type == :private ? :private : :protected
        end
        # A field name may be a keyword, because it is the name of a keyword argument and a method
        field_name = peek
        unless field_name.type == :identifier || (::Parfe::Lexer::KEYWORDS.include?(field_name.value) && field_name.value.match?(/\A[a-z_]/))
          raise expected("a field name".freeze)
        end
        advance(:expr_end)
        value = nil
        if peek.type == :"="
          if modelled
            raise syntax_error("a field of a `model data` has no default value: a formula writes the value with all its fields".freeze, peek)
          end
          advance
          skip_newlines
          refusal = refuse_heredocs(::Parfe::Parser::FIELD_DEFAULT)
          value = parse_arg
          @heredoc_refusal = (refusal).freeze
          check_field_default(value)
        end
        unless peek.type == :annotation
          raise expected("`::` and the type of the field".freeze)
        end
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        if peek.type == :where
          ty = parse_where(field_name.value.to_sym, ty)
        end
        fields << ::Parfe::AST::DataFieldNode.new(
          name: field_name.value.to_sym, type: ty, visibility: field_visibility, value: value, location: location_from(field_start)
        )
        skip_newlines
        unless accept(:",")
          break
        end
        skip_newlines
      end
      expect(:")")
      fields
    end

    # `model data subst(types :: map⟨Symbol, Integer⟩, size :: Integer)`
    private def parse_model_data




      start = peek.location.start_pos
      advance(:expr_end)
      expect(:data, :expr_end)
      if peek.type == :constant
        raise syntax_error("the name of a `model data` must start with a lowercase letter, as those of the other types of the specifications: `model data #{peek.value.downcase}(…)`", peek)
      end
      name_token = expect(:identifier)
      type_parameters, type_parameters_location = parse_declaration_type_parameters
      switch_mode(:expr_end)
      fields_start = peek.location.start_pos
      fields = parse_data_fields(true)
      ::Parfe::AST::ModelDataNode.new(
        name: name_token.value.to_sym,
        name_location: name_token.location,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        fields: fields,
        fields_location: location_from(fields_start),
        location: location_from(start)
      )
    end

    # `type cents = Integer`
    private def parse_type_alias(start, visibility)




      expect(:type, :expr_end)
      if peek.type == :constant
        raise syntax_error("the name of a type alias must start with a lowercase letter: `type #{peek.value.downcase} = ...`", peek)
      end
      name_token = expect(:identifier)
      type_parameters, type_parameters_location = parse_declaration_type_parameters
      switch_mode(:type)
      expect(:"=", :type)
      ty = parse_alias_type
      switch_mode(:expr_end)
      ::Parfe::AST::TypeAliasNode.new(
        name: name_token.value.to_sym,
        name_location: name_token.location,
        type_parameters: type_parameters,
        type_parameters_location: type_parameters_location,
        type: ty,
        visibility: visibility,
        location: location_from(start)
      )
    end

    # The type of an alias, whose union can continue in the next lines that start with `|`:
    #
    # ```
    # type shape =
    #   Circle
    #   | Rect
    # ```
    private def parse_alias_type




      skip_type_newlines
      start = peek.location.start_pos
      types = [parse_optional_type(true)].freeze.dup
      _remaining_before_loop = remaining
      while true


        if peek.type == :newline && bar_after_newlines?
          skip_type_newlines
        end
        unless accept(:"|", :type)
          break
        end
        skip_type_newlines
        types << parse_optional_type(true)
      end
      ty = types.size == 1 ? types[0] : ::Parfe::AST::Types::Union.new(types: types, location: location_from(start))
      _remaining_before_loop_2 = remaining
      while accept(:"∖", :type)


        removed = parse_union_type(true)
        ty = ::Parfe::AST::Types::Difference.new(type: ty, removed: removed, location: location_from(start))
      end
      ty
    end

    private def skip_type_newlines



      _remaining_before_loop = remaining
      while peek.type == :newline


        advance(:type)
      end
    end

    # Whether the token after the newlines is `|`
    private def bar_after_newlines?



      peek
      state = @lexer.save
      token = @lexer.next_token(:type)
      newlines = 0
      while token.type == :newline

        # A newline reads a byte, so there are no more of them than bytes
        raise "check! failed: newlines < @source.content.bytesize" unless (newlines < @source.content.bytesize)
        newlines += 1
        token = @lexer.next_token(:type)
      end
      @lexer.restore(state)
      token.type == :"|"
    end

    # `⟨T⟩` or `<T>` right after the name of a declaration, and the location of the brackets
    private def parse_declaration_type_parameters




      if looking_at?(/[<⟨]/)
        switch_mode(:type)
        start = peek.location.start_pos
        parameters = parse_type_parameters.freeze
        location = location_from(start)
        switch_mode(:expr_end)
        [parameters, location].freeze
      else
        [[].freeze, nil].freeze
      end
    end

    private def parse_declaration_body




      open_scope(true)
      outer = @declaration_body
      @declaration_body = true
      begin
        body = parse_statements([:end].freeze, true)
      ensure
        @declaration_body = outer
      end
      expect(:end)
      close_scope
      body
    end

    # `import A::B`, `import A::{B, C}`, `import A::B as X`
    private def parse_import



      start = peek.location.start_pos
      advance
      namespace = nil
      names = ::Array.new()
      path_start = peek.location.start_pos
      _remaining_before_loop = remaining
      while true


        if namespace && peek.type == :identifier
          # A type alias or a measure
          names << parse_imported_name_rest(advance)
          break
        end
        token = expect(:constant)
        name = token.value.to_sym
        if peek.type == :"::"
          namespace =
            if namespace
              ::Parfe::AST::ConstantPathNode.new(parent: namespace, name: name, location: location_from(path_start))
            else
              ::Parfe::AST::ConstantReadNode.new(name: name, location: token.location)
            end
          advance
          if accept(:"{")
            _remaining_before_loop_2 = remaining
            while true


              names << parse_imported_name
              unless accept(:",")
                break
              end
            end
            expect(:"}")
            break
          end
        else
          unless namespace
            raise syntax_error("`import` needs a namespace: `import A::B`".freeze, token)
          end
          names << parse_imported_name_rest(token)
          break
        end
      end
      ::Parfe::AST::ImportNode.new(namespace: namespace, names: names, location: location_from(start))
    end

    # `Cart`, `Cart as Basket`, and `cents` or `signed as amount_of` of a type alias or a measure
    private def parse_imported_name



      parse_imported_name_rest(peek.type == :identifier ? advance : expect(:constant))
    end

    private def parse_imported_name_rest(token)



      alias_name = nil
      if accept(:as)
        alias_name = expect(token.type).value.to_sym
      end
      ::Parfe::AST::ImportedNameNode.new(name: token.value.to_sym, alias_name: alias_name, location: location_from(token.location.start_pos))
    end

    # `implements Each⟨T⟩`
    private def parse_implements




      start = peek.location.start_pos
      advance(:type)
      ty = parse_type_name
      switch_mode(:expr_end)
      ::Parfe::AST::ImplementsNode.new(type: ty, location: location_from(start))
    end

    # `mix M`, `mix append: M`, `mix prepend: M`
    private def parse_mix




      start = peek.location.start_pos
      advance
      kind = :mix
      if peek.type == :label
        kind =
          case peek.value
          when "append:".freeze then :append
          when "prepend:".freeze then :prepend
          else
            raise expected("`append:` or `prepend:`".freeze)
          end
        advance
      end
      switch_mode(:type)
      ty = parse_type_name
      switch_mode(:expr_end)
      ::Parfe::AST::MixNode.new(kind: kind, type: ty, location: location_from(start))
    end

    # `extern "json" ... end`, `extern ... end`, `extern class Array⟨T⟩ ... end`
    private def parse_extern




      start = peek.location.start_pos
      advance
      outer = @in_extern
      @in_extern = true
      begin
        feature = (nil).freeze
        if peek.type == :string_begin
          string = parse_string_literal
          unless string.is_a?(::Parfe::AST::StringNode)
            raise syntax_error("the feature name must be a plain string".freeze, previous)
          end
          feature = string.value
        end

        if peek.type == :newline || peek.type == :";"
          statements = parse_declaration_body
        else
          declaration = parse_statement
          statements = ::Parfe::AST::StatementsNode.new(body: [declaration].freeze, location: declaration.location)
        end
        ::Parfe::AST::ExternNode.new(feature: feature, statements: statements, location: location_from(start))
      ensure
        @in_extern = outer
      end
    end

    # --- Types

    # Parses a type in the `:type` mode. Without `union`, `|` ends the type, as in block parameters. `∖` takes the
    # members of a union away from the type before it, `ty ∖ Union | Bottom` the members of `Union | Bottom`.
    private def parse_type(union = true)




      start = peek.location.start_pos
      ty = parse_union_type(union)
      _remaining_before_loop = remaining
      while accept(:"∖", :type)


        removed = parse_union_type(union)
        ty = ::Parfe::AST::Types::Difference.new(type: ty, removed: removed, location: location_from(start))
      end
      ty
    end

    private def parse_union_type(union)




      start = peek.location.start_pos
      ty = parse_optional_type(union)
      unless union && peek.type == :"|"
        return ty
      end
      types = [ty].freeze.dup
      _remaining_before_loop = remaining
      while accept(:"|", :type)


        types << parse_optional_type(union)
      end
      ::Parfe::AST::Types::Union.new(types: types, location: location_from(start))
    end

    private def parse_optional_type(union)




      start = peek.location.start_pos
      ty = parse_primary_type(union)
      _remaining_before_loop = remaining
      while peek.type == :"?"


        advance(:type)
        ty = ::Parfe::AST::Types::Optional.new(type: ty, location: location_from(start))
      end
      ty
    end

    private def parse_primary_type(union)




      start = peek.location.start_pos
      token = peek
      case token.type
      when :constant, :"::", :identifier
        parse_type_name
      when :own, :view, :fresh, :unique, :frozen
        # `own Counter`, `view ClassDefinition`, `fresh Definitions`, `unique Buffer`, `frozen Array⟨Symbol⟩`
        advance(:type)
        name = parse_type_name
        ownership =
          (
            case token.type
            when :own then :own
            when :view then :view
            when :fresh then :fresh
            when :unique then :unique
            else :frozen
            end
          )
        name.with(ownership: ownership, location: location_from(start))
      when :void
        advance(:type)
        ::Parfe::AST::Types::Void.new(location: token.location)
      when :unknown
        advance(:type)
        ::Parfe::AST::Types::Unknown.new(location: token.location)
      when :bool
        advance(:type)
        ::Parfe::AST::Types::Bool.new(location: token.location)
      when :nil
        advance(:type)
        ::Parfe::AST::Types::Nil.new(location: token.location)
      when :self
        advance(:type)
        ::Parfe::AST::Types::Self.new(location: token.location)
      when :instance
        advance(:type)
        ::Parfe::AST::Types::Instance.new(location: token.location)
      when :true, :false
        advance(:type)
        ::Parfe::AST::Types::Literal.new(value: token.type == :true, location: token.location)
      when :integer
        advance(:type)
        ::Parfe::AST::Types::Literal.new(value: Integer(token.value), location: token.location)
      when :"-"
        advance(:type)
        number = expect(:integer, :type)
        ::Parfe::AST::Types::Literal.new(value: -Integer(number.value), location: location_from(start))
      when :symbol
        advance(:type)
        ::Parfe::AST::Types::Literal.new(value: token.value.delete_prefix(":".freeze).to_sym, location: token.location)
      when :symbol_begin
        symbol = parse_symbol_literal
        switch_mode(:type)
        unless symbol.is_a?(::Parfe::AST::SymbolNode)
          raise ::Parfe::SyntaxError.new("a symbol literal type cannot have interpolation".freeze, symbol.location)
        end
        ::Parfe::AST::Types::Literal.new(value: symbol.value, location: symbol.location)
      when :string_begin
        string = parse_string_literal
        switch_mode(:type)
        unless string.is_a?(::Parfe::AST::StringNode)
          raise syntax_error("a string literal type cannot have interpolation".freeze, previous)
        end
        ::Parfe::AST::Types::Literal.new(value: string.value, location: string.location)
      when :"("
        advance(:type)
        ty = parse_type
        expect(:")", :type)
        # The location includes the parentheses, so that erasing the type erases them too
        ty.with(location: location_from(start))
      when :"["
        advance(:type)
        types = ::Array.new()
        _remaining_before_loop = remaining
        until peek.type == :"]"


          types << parse_type
          unless accept(:",", :type)
            break
          end
        end
        expect(:"]", :type)
        ::Parfe::AST::Types::Tuple.new(types: types, location: location_from(start))
      when :"{"
        parse_record_type
      when :"λ"
        parse_function_type(union)
      else
        raise expected("a type".freeze)
      end
    end

    # `Integer`, `::Shop::Order`, `Array⟨T⟩`, `cents`
    private def parse_type_name




      start = peek.location.start_pos
      absolute = !accept(:"::", :type).nil?
      path = ::Array.new()
      _remaining_before_loop = remaining
      while true


        token = peek
        unless token.type == :constant || token.type == :identifier
          raise expected("a type name".freeze)
        end
        advance(:type)
        path << token.value.to_sym
        unless token.type == :constant && peek.type == :"::" && !peek.space_before
          break
        end
        advance(:type)
      end
      arguments = (peek.type == :"⟨" ? parse_type_arguments : [].freeze).freeze
      ::Parfe::AST::Types::Name.new(path: path, absolute: absolute, arguments: arguments, ownership: nil, location: location_from(start))
    end

    # `⟨Integer, String⟩` after a type name or a method name
    private def parse_type_arguments




      advance(:type)
      arguments = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :"⟩"


        arguments << parse_type
        unless accept(:",", :type)
          break
        end
      end
      expect(:"⟩", :type)
      arguments
    end

    # `⟨out T, U < Comparable⟨U⟩⟩` in the `:type` mode
    private def parse_type_parameters




      advance(:type)
      parameters = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :"⟩"


        start = peek.location.start_pos
        variance = nil
        if peek.type == :in
          advance(:type)
          variance = :in
        elsif peek.type == :identifier && peek.value == "out".freeze
          advance(:type)
          variance = :out
        end
        name = expect(:constant, :type)
        upper_bound = nil
        # `<` is read as `⟨` in types
        if peek.type == :"⟨" && peek.value == "<".freeze
          advance(:type)
          upper_bound = parse_type
        end
        parameters << ::Parfe::AST::TypeParameterNode.new(name: name.value.to_sym, variance: variance, upper_bound: upper_bound, location: location_from(start))
        unless accept(:",", :type)
          break
        end
      end
      expect(:"⟩", :type)
      parameters
    end

    # `{ name: String, age: Integer }`, and `{ n :: Integer where n ≥ 0 }`
    private def parse_record_type




      start = peek.location.start_pos
      advance(:type)
      if peek.type == :identifier
        return parse_refinement_type(start)
      end
      fields = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :"}"


        field_start = peek.location.start_pos
        label = expect(:label, :type)
        ty = parse_type
        fields << ::Parfe::AST::Types::RecordField.new(name: label.value.chomp(":".freeze).to_sym, type: ty, location: location_from(field_start))
        unless accept(:",", :type)
          break
        end
      end
      expect(:"}", :type)
      ::Parfe::AST::Types::Record.new(fields: fields, location: location_from(start))
    end

    # `{ n :: Integer where n ≥ 0 }` after `{`, whose formula is about the value `n`
    private def parse_refinement_type(start)




      name = advance(:type)
      unless peek.type == :annotation
        raise expected("`::` and the type of the value".freeze)
      end
      advance(:type)
      ty = parse_type
      unless peek.type == :where
        raise expected("`where` and the condition of the value".freeze)
      end
      advance(:spec)
      formula = parse_formula
      expect(:"}", :type)
      ::Parfe::AST::Types::Refinement.new(name: name.value.to_sym, type: ty, formula: formula, location: location_from(start))
    end

    # `Integer where @balance ≥ 0` of an instance variable or a field `name`, at `where`
    private def parse_where(name, ty)




      advance(:spec)
      formula = parse_formula
      switch_mode(:expr_end)
      ::Parfe::AST::Types::Refinement.new(name: name, type: ty, formula: formula, location: location_from(ty.location.start_pos))
    end

    # `λ(T, U) → V`, `λ(T) [self: B] → V`, `λ(T) → U raises E`
    private def parse_function_type(union)




      start = peek.location.start_pos
      advance(:type)
      expect(:"(", :type)
      parameters = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :")"


        parameters << parse_type
        unless accept(:",", :type)
          break
        end
      end
      expect(:")", :type)

      self_type = nil
      if accept(:"[", :type)
        label = expect(:label, :type)
        unless label.value == "self:".freeze
          raise syntax_error("expected `self:`".freeze, label)
        end
        self_type = parse_type
        expect(:"]", :type)
      end

      expect(:"→", :type)
      return_type = parse_type(union)
      raised = ::Array.new()
      if accept(:raises, :type)
        # `raises E | F`, where `|` followed by something other than a name continues the enclosing union
        raised << parse_type_name
        _remaining_before_loop_2 = remaining
        while union && peek.type == :"|" && [:constant, :"::"].freeze.include?(peek_second(:type).type)


          advance(:type)
          raised << parse_type_name
        end
      end
      ::Parfe::AST::Types::Function.new(
        parameters: parameters, self_type: self_type, return_type: return_type, raises: raised, location: location_from(start)
      )
    end

    # `A, B` after `raises`
    private def parse_type_list




      types = [parse_raised_type].freeze.dup
      _remaining_before_loop = remaining
      while accept(:",", :type)


        types << parse_raised_type
      end
      types
    end

    # A class of exceptions after `raises`
    private def parse_raised_type




      ty = parse_type
      unless ty.is_a?(::Parfe::AST::Types::Name)
        raise ::Parfe::SyntaxError.new("`raises` takes the names of classes of exceptions".freeze, ty.location)
      end
      ty
    end

    # --- Contracts

    # A clause in the lines after the signature of a method
    private def parse_method_clause




      start = peek.location.start_pos
      case peek.type
      when :requires
        advance(:spec)
        ::Parfe::AST::RequiresNode.new(formula: parse_formula, location: location_from(start))
      when :ensures
        advance(:spec)
        # `∀ u :: Entry.`, the variables of the postcondition, and not `∀ x ∈ s.` or `∀ x :: Entry ∈ s.` of a formula
        variables = [].freeze
        if looking_at?(::Parfe::Parser::UNIVERSAL)
          variables = parse_lemma_variables.freeze
        end
        ::Parfe::AST::EnsuresNode.new(formula: parse_formula, variables: variables, location: location_from(start))
      when :modifies
        advance(:spec)
        targets = [parse_modifies_target].freeze.dup
        _remaining_before_loop = remaining
        while accept(:",", :spec)


          skip_spec_newlines
          targets << parse_modifies_target
        end
        ::Parfe::AST::ModifiesNode.new(targets: targets, location: location_from(start))
      when :raises
        advance(:type)
        types = parse_type_list
        formula = nil
        condition = nil
        if peek.type == :ensures
          advance(:spec)
          formula = parse_formula
        elsif peek.type == :when
          advance(:spec)
          condition = parse_formula
          if peek.type == :ensures
            raise syntax_error("a method changes nothing where it raises by `raises … when`: write what it changes as `raises … ensures`".freeze, peek)
          end
        end
        ::Parfe::AST::RaisesNode.new(types: types, formula: formula, condition: condition, location: location_from(start))
      when :diverges
        advance(:spec)
        ::Parfe::AST::DivergesNode.new(location: location_from(start))
      when :identifier
        if keeps_clause?
          parse_keeps_clause
        elsif takes_clause?
          parse_takes_clause
        elsif leaves_clause?
          parse_leaves_clause
        else
          parse_calls_clause
        end
      else
        parse_decreases(start)
      end
    end

    # Whether the next clause is `blk keeps self`, whose first word is the name of the block parameter: `keeps` is a
    # name elsewhere
    private def keeps_clause?



      if peek.type != :identifier
        return false
      end
      # The source after the name, which code reads in other modes
      @lexer.looking_at?(/[ \t]+keeps(?![\w?!])/)
    end

    # Whether the next clause is `blk takes elements`, whose first word is the name of the block parameter: `takes` is a
    # name elsewhere
    private def takes_clause?



      if peek.type != :identifier
        return false
      end
      @lexer.looking_at?(/[ \t]+takes(?![\w?!])/)
    end

    # Whether the next clause is `blk leaves ensures φ`, whose first word is the name of the block parameter: `leaves`
    # is a name elsewhere
    private def leaves_clause?



      if peek.type != :identifier
        return false
      end
      @lexer.looking_at?(/[ \t]+leaves(?![\w?!])/)
    end

    # Whether the next clause is `calls to_s of elements`: `calls` and `of` are names elsewhere
    private def calls_clause?



      if peek.type != :identifier || peek.value != "calls".freeze
        return false
      end
      @lexer.looking_at?(/[ \t]+[^\s,]+(?:[ \t]*,[ \t]*[^\s,]+)*[ \t]+of(?![\w?!])/)
    end

    # `calls hash, eql? of key`: the methods that a method of `extern` calls of the values of the term
    private def parse_calls_clause




      start = peek.location.start_pos
      advance(:expr_end)
      names = [parse_def_name].freeze.dup
      _remaining_before_loop = remaining
      while accept(:",", :expr_end)


        names << parse_def_name
      end
      unless peek.type == :identifier && peek.value == "of".freeze
        raise expected("`of`".freeze)
      end
      advance(:spec)
      target = nil
      ty = nil
      if peek.type == :constant || peek.type == :"::"
        # `calls succ of T`: the values of a type
        switch_mode(:type)
        ty = parse_type
        switch_mode(:spec)
      else
        target = parse_term
      end
      having = nil
      if peek.type == :identifier && peek.value == "with".freeze
        # `calls == of other with to_str`: only of the objects of the classes with the method
        advance(:expr_end)
        having = parse_def_name
      end
      ::Parfe::AST::CallsNode.new(names: names, target: target, type: ty, having: having, location: location_from(start))
    end

    # `blk keeps self, xs`: the objects that the block of the method does not change
    private def parse_keeps_clause



      start = peek.location.start_pos
      block = advance(:spec)
      advance(:spec)
      targets = [parse_keeps_target].freeze.dup
      _remaining_before_loop = remaining
      while accept(:",", :spec)


        skip_spec_newlines
        targets << parse_keeps_target
      end
      ::Parfe::AST::KeepsNode.new(block: block.value.to_sym, block_location: block.location, targets: targets, location: location_from(start))
    end

    # `blk takes elements, object`: what the block of a method of `extern` is given, by its parameters
    private def parse_takes_clause




      start = peek.location.start_pos
      block = advance(:spec)
      advance(:spec)
      targets = [parse_term].freeze.dup
      _remaining_before_loop = remaining
      while accept(:",", :spec)


        skip_spec_newlines
        targets << parse_term
      end
      ::Parfe::AST::TakesNode.new(block: block.value.to_sym, block_location: block.location, targets: targets, location: location_from(start))
    end

    # `blk leaves ensures φ`: what holds where the block of the method leaves it
    private def parse_leaves_clause




      start = peek.location.start_pos
      block = advance(:spec)
      advance(:spec)
      unless peek.type == :ensures
        raise expected("`ensures`".freeze)
      end
      advance(:spec)
      formula = parse_formula
      ::Parfe::AST::LeavesNode.new(block: block.value.to_sym, block_location: block.location, formula: formula, location: location_from(start))
    end

    private def parse_keeps_target



      token = peek
      case token.type
      when :self
        advance(:spec)
        ::Parfe::AST::Spec::Self.new(location: token.location)
      when :identifier
        advance(:spec)
        ::Parfe::AST::Spec::Variable.new(name: token.value.to_sym, location: token.location)
      else
        raise expected("`self` or a parameter that the block keeps".freeze)
      end
    end

    # `invariant φ` and `decreases e` after the condition of `while`
    private def parse_loop_clause




      start = peek.location.start_pos
      if peek.type == :invariant
        advance(:spec)
        ::Parfe::AST::InvariantNode.new(formula: parse_formula, location: location_from(start))
      else
        parse_decreases(start)
      end
    end

    # `decreases` of a method or of a loop: its terms, or `trusted`, which says that it ends without a proof
    private def parse_decreases(start)




      if peek_second(:spec).type == :trusted
        advance(:spec)
        advance(:spec)
        return ::Parfe::AST::DecreasesNode.new(terms: [].freeze, trusted: true, location: location_from(start))
      end
      ::Parfe::AST::DecreasesNode.new(terms: parse_decreases_terms, location: location_from(start))
    end

    # The terms after `decreases`, which are compared in order
    private def parse_decreases_terms




      advance(:spec)
      terms = [parse_term].freeze.dup
      _remaining_before_loop = remaining
      while accept(:",", :spec)


        skip_spec_newlines
        terms << parse_term
      end
      terms
    end

    # A clause is alone in its lines
    private def end_clause



      switch_mode(:expr_beg)
      unless separator?(peek) || peek.type == :eof
        raise expected("a newline after the clause".freeze)
      end
      skip_separators
    end

    # `@balance`, `from.@balance`, `xs`, `state` and `cart->state` of a model, or `self`
    private def parse_modifies_target



      start = peek.location.start_pos
      token = peek
      case token.type
      when :self
        advance(:spec)
        ::Parfe::AST::Spec::Self.new(location: token.location)
      when :ivar
        advance(:spec)
        field = ::Parfe::AST::Spec::InstanceVariable.new(receiver: nil, name: token.value.to_sym, location: token.location)
        # `@cart.@state`
        unless peek.type == :"." && !peek_second(:spec).space_before && peek_second(:spec).type == :ivar
          return field
        end
        advance(:spec)
        name = advance(:spec)
        ::Parfe::AST::Spec::InstanceVariable.new(receiver: field, name: name.value.to_sym, location: location_from(start))
      when :identifier
        advance(:spec)
        variable = ::Parfe::AST::Spec::Variable.new(name: token.value.to_sym, location: token.location)
        arrow = peek.type == :"->"
        unless (peek.type == :"." || arrow) && !peek_second(:spec).space_before
          return variable
        end
        if peek_second(:spec).type == :identifier
          # `cart->state` of a model
          advance(:spec)
          name = advance(:spec)
          return ::Parfe::AST::Spec::Call.new(
            receiver: variable, name: name.value.to_sym, name_location: name.location, arguments: [].freeze, location: location_from(start),
            model: arrow
          )
        end
        if arrow || peek_second(:spec).type != :ivar
          return variable
        end
        advance(:spec)
        name = advance(:spec)
        ::Parfe::AST::Spec::InstanceVariable.new(receiver: variable, name: name.value.to_sym, location: location_from(start))
      else
        raise expected("an instance variable, a name, or `self`".freeze)
      end
    end

    # `invariant φ` in a class body
    # `model state :: :open | :ordered`, `model state = @state`, and `model keys = @values->keys`
    private def parse_model




      start = peek.location.start_pos
      advance(:expr_end)
      name = expect(:identifier, :expr_end)
      if peek.type == :annotation
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        return ::Parfe::AST::ModelNode.new(name: name.value.to_sym, name_location: name.location, type: ty, location: location_from(start))
      end
      unless peek.type == :"="
        raise expected("`::` and the type of the model, or `=` and its instance variable".freeze)
      end
      advance(:expr_beg)
      unless peek.type == :ivar
        raise expected("the instance variable whose value the model is".freeze)
      end
      variable = advance(:expr_end)
      member = nil
      if peek.type == :"->"
        advance(:spec)
        part = peek
        unless part.type == :identifier || (::Parfe::Lexer::KEYWORDS.include?(part.value) && part.value.match?(/\A[a-z]/))
          raise expected("the name of a model".freeze)
        end
        advance(:expr_end)
        member = part.value.to_sym
      end
      ::Parfe::AST::ModelValueNode.new(
        name: name.value.to_sym, name_location: name.location, variable: variable.value.to_sym, variable_location: variable.location,
        member: member, location: location_from(start)
      )
    end

    # `measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount`
    private def parse_measure




      start = peek.location.start_pos
      advance(:expr_end)
      name = expect(:identifier, :expr_end)
      parameters = parse_measure_parameters(:type)
      unless peek.type == :"→"
        raise expected("`→` and the type of the measure".freeze)
      end
      advance(:type)
      return_type = parse_type
      unless peek.type == :"≜"
        raise expected("`≜` and the term of the measure".freeze)
      end
      advance(:spec)
      skip_spec_newlines
      body = parse_formula
      decreasing = nil
      if measure_decreases?
        skip_newlines
        decreases_start = peek.location.start_pos
        if peek_second(:spec).type == :trusted
          raise syntax_error("a measure that calls itself is proved to end, as one that does not could say what is false: `decreases trusted` is of methods and loops".freeze, peek)
        end
        decreasing = ::Parfe::AST::DecreasesNode.new(terms: parse_decreases_terms, location: location_from(decreases_start))
      end
      switch_mode(:expr_end)
      ::Parfe::AST::MeasureNode.new(
        name: name.value.to_sym, name_location: name.location, parameters: parameters, return_type: return_type, body: body,
        decreases: decreasing, location: location_from(start)
      )
    end

    # The parameters of a measure, `(entry :: Entry)`, or none, and the token after them, which is read in `mode`
    private def parse_measure_parameters(mode)




      parameters = ::Array.new()
      unless peek.type == :"("
        switch_mode(mode)
        return parameters
      end
      advance(:expr_end)
      _remaining_before_loop = remaining
      until peek.type == :")"


        parameter_start = peek.location.start_pos
        parameter = expect(:identifier, :expr_end)
        unless peek.type == :annotation
          raise expected("`::` and the type of the parameter".freeze)
        end
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        if peek.type == :where
          ty = parse_where(parameter.value.to_sym, ty)
        end
        parameters << ::Parfe::AST::MeasureParameterNode.new(
          name: parameter.value.to_sym, type: ty, location: location_from(parameter_start)
        )
        unless accept(:",", :expr_end)
          break
        end
      end
      expect(:")", mode)
      parameters
    end

    # Whether the statement is `unchecked class`, a class of exceptions that are not checked: `unchecked` is a name
    # elsewhere
    private def unchecked_class?



      token = peek
      unless token.type == :identifier && token.value == "unchecked".freeze
        return false
      end
      after = (@source.content.byteslice(token.location.end_pos, 64) || "".freeze).scrub("".freeze)
      after.match?(/\A[ \t]+class\b/)
    end

    # Whether the statement is `untracked var` or `untracked let`, an instance variable that no contract reads and that
    # `modifies` does not say: `untracked` is a name elsewhere
    private def untracked_variable?



      token = peek
      unless token.type == :identifier && token.value == "untracked".freeze
        return false
      end
      after = (@source.content.byteslice(token.location.end_pos, 64) || "".freeze).scrub("".freeze)
      after.match?(/\A[ \t]+(var|let)\b/)
    end

    # `"predicate"` of a statement of `least predicate`, `"function"` of `least function`, or nil: `least` is a name
    # elsewhere
    private def least_definition



      token = peek
      unless token.type == :identifier && token.value == "least".freeze
        return nil
      end
      after = (@source.content.byteslice(token.location.end_pos, 64) || "".freeze).scrub("".freeze)
      found = after.match(/\A[ \t]+(predicate|function)\b/)
      found ? found[1] : nil
    end

    # `least predicate means(n :: Symbol, t :: Symbol)`, and its rules in the lines after it, as
    # `| n ∈ declared ⟹ means(n, n)`, or `least function means(n :: Symbol) → Symbol?` with rules that give its value,
    # as `| n ∈ declared ⟹ means(n) = n`
    private def parse_least(kind)




      start = peek.location.start_pos
      advance(:expr_end)
      keyword = advance(:expr_end)
      name = expect(:identifier, :expr_end)
      function = kind == "function".freeze
      parameters = parse_measure_parameters(function ? :type : :expr_beg)
      if function
        unless peek.type == :"→"
          raise expected("`→` and the type of the least function, as `#{name.value}(…) → Symbol?`")
        end
        advance(:type)
        return_type = parse_type
      else
        if peek.type == :"→"
          raise syntax_error("a least predicate is a formula, of `bool`, without `→` and a type".freeze, peek)
        end
        return_type = ::Parfe::AST::Types::Bool.new(location: keyword.location)
      end
      rules = ::Array.new()
      _remaining_before_loop = remaining
      while least_rule?


        rules << parse_rule(name.value.to_sym, function)
      end
      if rules.empty?
        example = function ? "`| premises ⟹ #{name.value}(…) = value`" : "`| premises ⟹ #{name.value}(…)`"
        raise syntax_error("a least #{kind} has its rules in the lines after it, each after `|`, as #{example}", peek)
      end
      switch_mode(:expr_end)
      ::Parfe::AST::MeasureNode.new(
        name: name.value.to_sym, name_location: name.location, parameters: parameters, return_type: return_type, body: nil,
        rules: rules, location: location_from(start)
      )
    end

    # A rule of a least predicate, `| premises ⟹ means(n, t)`, or of a least function, `| premises ⟹ means(n) = t`
    private def parse_rule(name, function)




      skip_newlines
      rule_start = peek.location.start_pos
      advance(:spec)
      skip_spec_newlines
      first = parse_formula
      premises = nil
      conclusion = first
      if peek.type == :"⟹"
        advance(:spec)
        skip_spec_newlines
        premises = first
        conclusion = parse_formula
      end
      written = conclusion
      value = nil
      if function
        if conclusion.is_a?(::Parfe::AST::Spec::Comparison) && conclusion.operators == [:"="].freeze
          value = conclusion.operands.fetch(1)
          conclusion = conclusion.operands.fetch(0)
        else
          conclusion = nil
        end
      end
      unless conclusion.is_a?(::Parfe::AST::Spec::Call) && conclusion.receiver.nil? && conclusion.name == name
        message =
          if function
            "the conclusion of a rule of `#{name}` is its value of the arguments, after `⟹`: `| premises ⟹ #{name}(…) = value`"
          else
            "the conclusion of a rule of `#{name}` is a call of it, after `⟹`: `| premises ⟹ #{name}(…)`"
          end
        raise ::Parfe::SyntaxError.new(message, written.location)
      end
      ::Parfe::AST::RuleNode.new(premises: premises, conclusion: conclusion, value: value, location: location_from(rule_start))
    end

    # Whether the next line, after the comments, is a rule of a least predicate, which begins with `|`
    private def least_rule?



      switch_mode(:expr_beg)
      peek
      state = @token_state
      if state
        @lexer.restore(state)
      end
      @token = nil
      looking_at?(/[ \t]*(?:#[^\n]*)?\n(?:[ \t]*(?:#[^\n]*)?\n)*[ \t]*\|(?!\|)/)
    end

    # Whether the line after the term of a measure is `decreases`
    private def measure_decreases?



      switch_mode(:expr_beg)
      peek
      state = @token_state
      if state
        @lexer.restore(state)
      end
      @token = nil
      looking_at?(/[ \t]*(?:#[^\n]*)?\n(?:[ \t]*(?:#[^\n]*)?\n)*[ \t]*decreases\b/)
    end

    # `lemma total_append: ∀ s, t :: seq⟨Entry⟩. total(s + t) = total(s) + total(t)`, `decreases` in the line after it,
    # and in an implementation the statements of its proof before `end`, where `lemma total_append(s, t)` is the proof of
    # a lemma of a specification
    private def parse_lemma




      start = peek.location.start_pos
      advance(:expr_end)
      token = peek
      # Without the `:` of a label
      name_start = token.location.start_pos
      name_location = location(name_start, name_start + token.value.chomp(":".freeze).bytesize)
      name = token.value.chomp(":".freeze).to_sym
      parameters = [].freeze
      statement = nil
      if token.type == :label
        # A label can be a keyword or a constant, which no use of the lemma names
        unless token.value.match?(/\A[a-z_]/) && !::Parfe::Lexer::KEYWORDS.include?(name.to_s)
          raise expected("the name of the lemma".freeze)
        end
        advance(:spec)
        skip_spec_newlines
        if peek.type == :"∀"
          parameters = parse_lemma_variables.freeze
        end
        statement = parse_formula
      else
        expect(:identifier, :expr_end)
        if @specification
          raise syntax_error(lemma_form(name), token)
        end
        parameters = parse_lemma_names(name).freeze
      end
      switch_mode(:expr_beg)
      unless separator?(peek) || peek.type == :eof
        raise expected("a newline after the lemma".freeze)
      end
      end_pos = previous.location.end_pos
      skip_separators
      decreasing = nil
      if peek.type == :decreases
        if peek_second(:spec).type == :trusted
          raise syntax_error("a lemma that calls itself is proved to end, as one that does not could prove what is false: `decreases trusted` is of methods and loops".freeze, peek)
        end
        decreases_start = peek.location.start_pos
        decreasing = ::Parfe::AST::DecreasesNode.new(terms: parse_decreases_terms, location: location_from(decreases_start))
        end_pos = previous.location.end_pos
        end_clause
      end
      case peek.type
      when :decreases
        raise syntax_error("a lemma has one `decreases`".freeze, peek)
      when :requires, :ensures
        raise syntax_error(lemma_form(name), peek)
      when :modifies, :raises
        raise syntax_error("a lemma changes nothing and raises nothing: it has its statement and `decreases`".freeze, peek)
      end
      body = (nil).freeze
      unless @specification
        body = parse_proof_statements([:end].freeze).freeze
        expect(:end)
        end_pos = previous.location.end_pos
      end
      ::Parfe::AST::LemmaNode.new(
        name: name, name_location: name_location, parameters: parameters, statement: statement, decreases: decreasing, body: body,
        location: location(start, end_pos)
      )
    end

    private def lemma_form(name)
      "a lemma is stated with `∀` and its variables: `lemma #{name}: ∀ n :: Integer. φ ⇒ ψ`, which requires `φ`"
    end

    # `∀ s, t :: seq⟨Entry⟩, n :: Integer. ` of a lemma, whose variables are of every value of their types, and which its
    # uses give. The variables before one with a type are of the type of it.
    private def parse_lemma_variables




      advance(:spec)
      parameters = ::Array.new()
      untyped = [].freeze
      _remaining_before_loop = remaining
      while true


        skip_spec_newlines
        variable = expect(:identifier, :spec)
        if accept(:",", :spec)
          untyped = (untyped + [variable].freeze).freeze
          next
        end
        if peek.type == :"∈" || peek.type == :in
          raise lemma_domain
        end
        unless peek.type == :annotation
          raise expected("`::` and the type of the variable".freeze)
        end
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        if peek.type == :where
          unless untyped.empty?
            raise syntax_error("`where` is of one variable, and this type is of #{untyped.size + 1}: write the type of each, or the condition on the left of `⇒`", peek)
          end
          ty = parse_where(variable.value.to_sym, ty)
        end
        switch_mode(:spec)
        if peek.type == :"∈" || peek.type == :in
          raise lemma_domain
        end
        parameters.concat(untyped.map { |token| ::Parfe::AST::LemmaParameterNode.new(name: token.value.to_sym, type: ty, location: token.location) })
        parameters << ::Parfe::AST::LemmaParameterNode.new(name: variable.value.to_sym, type: ty, location: location_from(variable.location.start_pos))
        untyped = [].freeze
        unless accept(:",", :spec)
          break
        end
      end
      unless peek.type == :"." && binder_end?
        raise expected("`.` and a space after the variables".freeze)
      end
      advance_operator
      parameters
    end

    private def lemma_domain



      syntax_error("a variable of a lemma is of every value of its type: write what else holds of it on the left of `⇒`, as `∀ x :: Integer. x ∈ s ⇒ φ`".freeze, peek)
    end

    # `(s, t)` after the name of the lemma whose proof it is, or nothing where it has no variables
    private def parse_lemma_names(name)



      parameters = ::Array.new()
      unless accept(:"(", :expr_end)
        return parameters
      end
      _remaining_before_loop = remaining
      until peek.type == :")"


        parameter = expect(:identifier, :expr_end)
        if peek.type == :annotation
          raise syntax_error("the proof of a lemma has the names of its variables only, and #{lemma_form(name)}", peek)
        end
        parameters << ::Parfe::AST::LemmaParameterNode.new(name: parameter.value.to_sym, type: nil, location: parameter.location)
        unless accept(:",", :expr_end)
          break
        end
      end
      expect(:")", :expr_beg)
      parameters
    end

    # The statements of the proof of a lemma: `assert` and `show`, with `by` or without, `let`, `if`, and `case`
    private def parse_proof_statements(terminators)




      skip_separators
      body = ::Array.new()
      _remaining_before_loop = remaining
      until terminators.include?(peek.type)


        if peek.type == :eof
          raise expected("`end`".freeze)
        end
        body << parse_proof_statement
        unless terminators.include?(peek.type) || separator?(peek) || peek.type == :eof
          raise unexpected
        end
        skip_separators
      end
      body
    end

    private def parse_proof_statement




      if peek.type == :assert
        return parse_assert
      end
      if peek.type == :let
        return parse_proof_let
      end
      if peek.type == :if
        start = peek.location.start_pos
        node = parse_proof_branches
        expect(:end)
        return node.with(location: location_from(start))
      end
      if peek.type == :case
        return parse_proof_case
      end
      # `show` is a name elsewhere
      if peek.type == :identifier && peek.value == "show".freeze
        return parse_show
      end
      if by_statement?
        raise bare_by
      end
      raise syntax_error("the proof of a lemma is written with `assert`, `let`, `if`, `case`, and `show`".freeze, peek)
    end

    # `case s`, and the statements of each `when`, with the shape of the value in it
    private def parse_proof_case




      start = peek.location.start_pos
      advance(:spec)
      subject = parse_term
      switch_mode(:expr_beg)
      skip_separators
      clauses = ::Array.new()
      _remaining_before_loop = remaining
      while peek.type == :when


        when_start = peek.location.start_pos
        advance(:spec)
        pattern = parse_term
        switch_mode(:expr_beg)
        parse_then
        body = parse_proof_statements([:when, :else, :end].freeze)
        clauses << ::Parfe::AST::ProofWhenNode.new(pattern: pattern, body: body, location: location_from(when_start))
      end
      if clauses.empty?
        raise expected("`when`".freeze)
      end
      if peek.type == :else
        raise syntax_error("`case` of a proof has a `when` for each shape of the value, and no `else`: `when other` names any value".freeze, peek)
      end
      expect(:end)
      ::Parfe::AST::ProofCaseNode.new(subject: subject, clauses: clauses, location: location_from(start))
    end

    # `show φ`, and `show φ by total_append(s, t)`
    private def parse_show




      start = peek.location.start_pos
      advance(:spec)
      formula = parse_formula
      lemma_use = parse_by
      ::Parfe::AST::ShowNode.new(formula: formula, lemma: lemma_use, location: location_from(start))
    end

    # `let full = placed(d, a, n)`, a name of a term for the statements after it, and `let y :: node where φ`, a name of
    # a value that the formula holds of
    private def parse_proof_let




      start = peek.location.start_pos
      advance(:expr_end)
      name = expect(:identifier, :spec)
      if peek.type == :annotation
        advance(:type)
        ty = parse_type
        switch_mode(:expr_end)
        unless peek.type == :where
          raise expected("`where` and what holds of `#{name.value}`")
        end
        advance(:spec)
        skip_spec_newlines
        formula = parse_formula
        switch_mode(:expr_end)
        return ::Parfe::AST::ProofWitnessNode.new(
          name: name.value.to_sym, name_location: name.location, type: ty, formula: formula, location: location_from(start)
        )
      end
      expect(:"=", :spec)
      skip_spec_newlines
      value = parse_term
      switch_mode(:expr_end)
      ::Parfe::AST::ProofLetNode.new(name: name.value.to_sym, name_location: name.location, value: value, location: location_from(start))
    end

    # `if φ`, or `elsif φ`, and the statements of each case, before the `end`
    private def parse_proof_branches




      start = peek.location.start_pos
      advance(:spec)
      condition = parse_formula
      switch_mode(:expr_beg)
      parse_then
      then_body = parse_proof_statements([:elsif, :else, :end].freeze)
      else_body = [].freeze
      if peek.type == :elsif
        else_body = [parse_proof_branches].freeze
      elsif accept(:else)
        else_body = parse_proof_statements([:end].freeze).freeze
      end
      ::Parfe::AST::ProofIfNode.new(condition: condition, then_body: then_body, else_body: else_body, location: location_from(start))
    end

    # Whether the next token is `by` and a call, as `by total_append(s, t)`
    private def by_statement?



      token = peek
      unless token.type == :identifier && token.value == "by".freeze
        return false
      end
      # The bytes can end in a character
      after = (@source.content.byteslice(token.location.end_pos, 256) || "".freeze).scrub("".freeze)
      after.match?(/\A[ \t]+[a-z_][A-Za-z0-9_]*[?!]?\(/)
    end

    # Whether the lines after the next token, a newline, begin with `by` and a call
    private def by_after_newlines?



      after = (@source.content.byteslice(peek.location.end_pos, 256) || "".freeze).scrub("".freeze)
      after.match?(/\A\s*by[ \t]+[a-z_][A-Za-z0-9_]*[?!]?\(/)
    end

    # `by total_append(s, t)` without `assert`, which says nothing of what the lemma shows here
    private def bare_by



      syntax_error("`by` is written after `assert φ`, of what the lemma shows here, as `assert sum_to(n) ≥ 0 by sum_to_nonnegative(n)`".freeze, peek)
    end

    # The call of `by total_append(s, t)`, whose next token is `by`
    private def parse_lemma_use




      advance(:spec)
      call = parse_formula
      unless call.is_a?(::Parfe::AST::Spec::Call) && call.receiver.nil?
        raise ::Parfe::SyntaxError.new("`by` takes a call of a lemma, as `assert φ by total_append(s, t)`".freeze, call.location)
      end
      call
    end

    private def parse_invariant




      start = peek.location.start_pos
      advance(:spec)
      formula = parse_formula
      switch_mode(:expr_end)
      ::Parfe::AST::InvariantNode.new(formula: formula, location: location_from(start))
    end

    # `constraint entries ⊑ entries′`
    private def parse_constraint




      start = peek.location.start_pos
      advance(:spec)
      formula = parse_formula
      switch_mode(:expr_end)
      ::Parfe::AST::ConstraintNode.new(formula: formula, location: location_from(start))
    end

    # `assert φ`, and `assert φ by total_append(s, t)`
    private def parse_assert




      start = peek.location.start_pos
      advance(:spec)
      formula = parse_formula
      lemma_use = parse_by
      ::Parfe::AST::AssertNode.new(formula: formula, lemma: lemma_use, location: location_from(start))
    end

    # The call of `by total_append(s, t)` after the formula of `assert` or `show`, or nil without it
    private def parse_by




      lemma_use = nil
      # `by` can begin the next line of a long formula
      if peek.type == :newline && by_after_newlines?
        skip_spec_newlines
      end
      if by_statement?
        lemma_use = parse_lemma_use
      end
      switch_mode(:expr_end)
      lemma_use
    end

    # `check! φ`
    private def parse_check




      start = peek.location.start_pos
      advance(:spec)
      formula = parse_formula
      if by_statement?
        raise syntax_error("`check!` runs its formula, and a lemma is used by `assert`".freeze, peek)
      end
      switch_mode(:expr_end)
      ::Parfe::AST::CheckNode.new(formula: formula, location: location_from(start))
    end

    # --- Specifications
    #
    # The tokens are read in the `:spec` mode. A formula continues in the next line after an operator and inside
    # parentheses.

    private def skip_spec_newlines



      _remaining_before_loop = remaining
      while peek.type == :newline


        advance(:spec)
      end
    end

    # The operator, with the newlines after it
    private def advance_operator



      token = advance(:spec)
      skip_spec_newlines
      token
    end

    # `φ ⇔ ψ`, which does not chain
    private def parse_formula




      start = peek.location.start_pos
      left = parse_implies
      unless peek.type == :"⇔"
        return left
      end
      advance_operator
      right = parse_implies
      if peek.type == :"⇔"
        raise syntax_error("`⇔` does not chain; add parentheses".freeze, peek)
      end
      ::Parfe::AST::Spec::Binary.new(operator: :"⇔", left: left, right: right, location: location_from(start))
    end

    # `φ ⇒ ψ`, which is right associative
    private def parse_implies




      start = peek.location.start_pos
      left = parse_disjunction
      unless peek.type == :"⇒"
        return left
      end
      advance_operator
      right = parse_implies
      ::Parfe::AST::Spec::Binary.new(operator: :"⇒", left: left, right: right, location: location_from(start))
    end

    private def parse_disjunction




      start = peek.location.start_pos
      left = parse_conjunction
      _remaining_before_loop = remaining
      while peek.type == :"∨"


        advance_operator
        right = parse_conjunction
        left = ::Parfe::AST::Spec::Binary.new(operator: :"∨", left: left, right: right, location: location_from(start))
      end
      left
    end

    private def parse_conjunction




      start = peek.location.start_pos
      left = parse_negation
      _remaining_before_loop = remaining
      while peek.type == :"∧"


        advance_operator
        right = parse_negation
        left = ::Parfe::AST::Spec::Binary.new(operator: :"∧", left: left, right: right, location: location_from(start))
      end
      left
    end

    private def parse_negation




      unless peek.type == :"¬"
        return parse_atom
      end
      start = peek.location.start_pos
      advance(:spec)
      operand = parse_negation
      ::Parfe::AST::Spec::Unary.new(operator: :"¬", operand: operand, location: location_from(start))
    end

    # A comparison, which chains, `is`, `∈`, `∉`, `⊆`, `⊑`, or a term
    private def parse_atom




      start = peek.location.start_pos
      left = parse_term
      case peek.type
      when :"=", :"≠", :<, :"≤", :>, :"≥"
        operands = [left].freeze.dup
        operators = ::Array.new()
        _remaining_before_loop = remaining
        while [:"=", :"≠", :<, :"≤", :>, :"≥"].freeze.include?(peek.type)


          operators << advance_operator.type
          operands << parse_term
        end
        ::Parfe::AST::Spec::Comparison.new(operands: operands, operators: operators, location: location_from(start))
      when :is
        advance(:type)
        ty = parse_type_name
        switch_mode(:spec)
        ::Parfe::AST::Spec::Is.new(subject: left, type: ty, location: location_from(start))
      when :"∈", :in, :"∉", :"⊆", :"⊑"
        operator = advance_operator.type
        right = parse_term
        ::Parfe::AST::Spec::Binary.new(operator: operator == :in ? :"∈" : operator, left: left, right: right, location: location_from(start))
      else
        left
      end
    end

    # `a + b`, `a - b`, `s ∪ t`
    private def parse_term




      start = peek.location.start_pos
      left = parse_product
      _remaining_before_loop = remaining
      while peek.type == :+ || peek.type == :- || peek.type == :"∪"


        operator = advance_operator.type
        right = parse_product
        left = ::Parfe::AST::Spec::Binary.new(operator: operator, left: left, right: right, location: location_from(start))
      end
      left
    end

    # `a * b`, `a / b`, `a % b`, `s ∩ t`
    private def parse_product




      start = peek.location.start_pos
      left = parse_spec_unary
      _remaining_before_loop = remaining
      while [:*, :/, :%, :"∩"].freeze.include?(peek.type)


        operator = advance_operator.type
        right = parse_spec_unary
        left = ::Parfe::AST::Spec::Binary.new(operator: operator, left: left, right: right, location: location_from(start))
      end
      left
    end

    private def parse_spec_unary




      unless peek.type == :-
        return parse_spec_postfix
      end
      start = peek.location.start_pos
      advance(:spec)
      operand = parse_spec_unary
      ::Parfe::AST::Spec::Unary.new(operator: :-, operand: operand, location: location_from(start))
    end

    # `xs.size`, `o.paid?`, `xs[i]`, and `@balance′`. `.` followed by a space ends the binders of a quantifier.
    private def parse_spec_postfix




      start = peek.location.start_pos
      node = parse_spec_primary
      _remaining_before_loop = remaining
      while true


        if peek.type == :"->" || (peek.type == :"." && !binder_end?)
          arrow = peek.type == :"->"
          advance(:spec)
          name = peek
          # `s.union(t)`, of a method of the name, which is an operator between two terms
          operator = !arrow && [:"∪", :"∩"].freeze.include?(name.type) && name.location.text.match?(/\A[a-z]/)
          unless operator || name.type == :identifier || name.type == :constant || (::Parfe::Lexer::KEYWORDS.include?(name.value) && name.value.match?(/\A[a-z]/))
            raise expected(arrow ? "the name of a model".freeze : "a method name".freeze)
          end
          advance(:spec)
          arguments = (!arrow && looking_at?(/\(/) ? parse_spec_arguments : [].freeze).freeze
          node = ::Parfe::AST::Spec::Call.new(
            receiver: node, name: (operator ? name.location.text : name.value).to_sym, name_location: name.location, arguments: arguments, location: location_from(start), model: arrow
          )
        elsif peek.type == :"[" && !peek.space_before
          name = advance_operator
          index = parse_term
          skip_spec_newlines
          expect(:"]", :spec)
          node = ::Parfe::AST::Spec::Call.new(
            receiver: node, name: :[], name_location: name.location, arguments: [index].freeze, location: location_from(start)
          )
        else
          break
        end
      end
      if peek.type == :"′"
        advance(:spec)
        node = ::Parfe::AST::Spec::Post.new(subject: node, location: location_from(start))
      end
      node
    end

    # Whether `.` is followed by a space, which ends the binders of a quantifier, and not a method name
    private def binder_end?



      following = peek_second(:spec)
      following.space_before || following.type == :newline || following.type == :eof
    end

    # `(a, b)` right after the name of a method, a measure, or a predicate
    private def parse_spec_arguments




      advance_operator
      arguments = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :")"


        arguments << parse_formula
        skip_spec_newlines
        unless accept(:",", :spec)
          break
        end
        skip_spec_newlines
      end
      expect(:")", :spec)
      arguments
    end

    private def parse_spec_primary




      start = peek.location.start_pos
      token = peek
      case token.type
      when :identifier
        advance(:spec)
        if looking_at?(/\(/)
          arguments = parse_spec_arguments
          return ::Parfe::AST::Spec::Call.new(
            receiver: nil, name: token.value.to_sym, name_location: token.location, arguments: arguments, location: location_from(start)
          )
        end
        if looking_at?(/⟨/)
          # `pair⟨Integer, Symbol⟩(1, :x)`, a value of a `model data` with its type arguments
          switch_mode(:type)
          type_arguments = parse_type_arguments
          ty = ::Parfe::AST::Types::Name.new(
            path: [token.value.to_sym].freeze, absolute: false, arguments: type_arguments, ownership: nil, location: location_from(start)
          )
          switch_mode(:spec)
          unless peek.type == :"(" && !peek.space_before
            raise syntax_error("a type in a formula is a `model data` with its fields, as `#{ty.location.text}(…)`", token)
          end
          arguments = parse_spec_arguments
          return ::Parfe::AST::Spec::Data.new(type: ty, arguments: arguments, location: location_from(start))
        end
        ::Parfe::AST::Spec::Variable.new(name: token.value.to_sym, location: token.location)
      when :"∪", :"∩"
        # `union(s, t)`, of a method or a measure of the name, which is an operator between two terms
        name = token.location.text
        unless name == "union".freeze || name == "inter".freeze
          raise expected("a formula".freeze)
        end
        advance(:spec)
        unless looking_at?(/\(/)
          raise syntax_error("expected a formula, but found `#{name}`", token)
        end
        arguments = parse_spec_arguments
        ::Parfe::AST::Spec::Call.new(
          receiver: nil, name: name.to_sym, name_location: token.location, arguments: arguments, location: location_from(start)
        )
      when :ivar
        advance(:spec)
        ::Parfe::AST::Spec::InstanceVariable.new(receiver: nil, name: token.value.to_sym, location: token.location)
      when :constant, :"::"
        # `Entry(:deposit, amount)`, `Ledger::Entry(:deposit, amount)`, `::Entry(:deposit, amount)`, and `Type` of
        # `Type.union(s, t)`
        switch_mode(:type)
        ty = parse_type_name
        switch_mode(:spec)
        if peek.type == :"." && !peek.space_before && !binder_end?
          return ::Parfe::AST::Spec::Constant.new(type: ty, location: location_from(start))
        end
        unless peek.type == :"(" && !peek.space_before
          raise syntax_error("a constant in a formula is a `data` with its fields, as `#{ty.location.text}(…)`, or a class whose method is called, as `#{ty.location.text}.name(…)`", token)
        end
        arguments = parse_spec_arguments
        ::Parfe::AST::Spec::Data.new(type: ty, arguments: arguments, location: location_from(start))
      when :integer
        advance(:spec)
        ::Parfe::AST::Spec::Literal.new(value: Integer(token.value), location: token.location)
      when :float
        raise syntax_error("floating-point numbers are not supported in specifications".freeze, token)
      when :symbol
        advance(:spec)
        ::Parfe::AST::Spec::Literal.new(value: token.value.delete_prefix(":".freeze).to_sym, location: token.location)
      when :symbol_begin
        symbol = parse_symbol_literal
        switch_mode(:spec)
        unless symbol.is_a?(::Parfe::AST::SymbolNode)
          raise ::Parfe::SyntaxError.new("symbols in specifications cannot be interpolated".freeze, symbol.location)
        end
        ::Parfe::AST::Spec::Literal.new(value: symbol.value, location: symbol.location)
      when :string_begin
        string = parse_string_literal
        switch_mode(:spec)
        unless string.is_a?(::Parfe::AST::StringNode)
          raise ::Parfe::SyntaxError.new("strings in specifications cannot be interpolated".freeze, string.location)
        end
        ::Parfe::AST::Spec::Literal.new(value: string.value, location: string.location)
      when :true, :false
        advance(:spec)
        ::Parfe::AST::Spec::Literal.new(value: token.type == :true, location: token.location)
      when :nil
        advance(:spec)
        ::Parfe::AST::Spec::Nil.new(location: token.location)
      when :self
        advance(:spec)
        ::Parfe::AST::Spec::Self.new(location: token.location)
      when :result
        advance(:spec)
        ::Parfe::AST::Spec::Result.new(location: token.location)
      when :"∅"
        advance(:spec)
        ::Parfe::AST::Spec::EmptySet.new(location: token.location)
      when :"∀", :"∃"
        parse_quantifier
      when :"Σ"
        parse_sum
      when :if
        parse_spec_if
      when :let
        parse_spec_let
      when :"("
        advance_operator
        formula = parse_formula
        skip_spec_newlines
        expect(:")", :spec)
        formula
      when :"["
        parse_spec_sequence
      when :"{"
        parse_spec_map
      when :"⟦"
        parse_ruby_expression
      else
        raise expected("a formula".freeze)
      end
    end

    # `[a, b]` and `[]`, the sequence of the values, and `[t | x ∈ s]`, the sequence of `t` for the elements of `s`
    private def parse_spec_sequence




      start = peek.location.start_pos
      advance_operator
      elements = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :"]"


        element = parse_term
        skip_spec_newlines
        if elements.empty? && peek.type == :"|"
          return parse_comprehension(element, start)
        end
        elements << element
        unless accept(:",", :spec)
          break
        end
        skip_spec_newlines
      end
      expect(:"]", :spec)
      ::Parfe::AST::Spec::Sequence.new(elements: elements, location: location_from(start))
    end

    # `{k => v, l => w}` and `{}`, the map of the keys to the values, `{a, b}`, the set of the elements, and
    # `{k => t | k => v ∈ m}`, the map of `t` for the entries of `m`
    private def parse_spec_map




      start = peek.location.start_pos
      advance_operator
      entries = ::Array.new()
      _remaining_before_loop = remaining
      until peek.type == :"}"


        entry_start = peek.location.start_pos
        key = parse_term
        skip_spec_newlines
        if entries.empty? && (peek.type == :"," || peek.type == :"}")
          return parse_spec_set(key, start)
        end
        unless peek.type == :"=>"
          raise expected("`=>` and the value of the key".freeze)
        end
        advance_operator
        value = parse_term
        skip_spec_newlines
        if entries.empty? && peek.type == :"|"
          return parse_spec_entries(key, value, start)
        end
        entries << ::Parfe::AST::Spec::MapEntry.new(key: key, value: value, location: location_from(entry_start))
        unless accept(:",", :spec)
          break
        end
        skip_spec_newlines
      end
      expect(:"}", :spec)
      ::Parfe::AST::Spec::Map.new(entries: entries, location: location_from(start))
    end

    # `{a, b}` after its first element
    private def parse_spec_set(first, start)




      elements = ::Array.new()
      elements << first
      _remaining_before_loop = remaining
      while accept(:",", :spec)


        skip_spec_newlines
        elements << parse_term
        skip_spec_newlines
      end
      expect(:"}", :spec)
      ::Parfe::AST::Spec::Set.new(elements: elements, location: location_from(start))
    end

    # `| x ∈ s]` and `| x :: Integer ∈ s]` after the term of a comprehension, which reads `x`
    private def parse_comprehension(body, start)




      advance(:spec)
      skip_spec_newlines
      binder_start = peek.location.start_pos
      name = expect(:identifier, :spec)
      ty = parse_binder_type
      domain = parse_term
      binder = ::Parfe::AST::Spec::Binder.new(
        name: name.value.to_sym, name_location: name.location, type: ty, domain: domain, location: location_from(binder_start)
      )
      skip_spec_newlines
      expect(:"]", :spec)
      ::Parfe::AST::Spec::Comprehension.new(body: body, binder: binder, location: location_from(start))
    end

    # `| k ∈ s}`, `| k :: Symbol ∈ s}`, and `| k => v ∈ m}` after the key and the term of its value, which read `k` and `v`
    private def parse_spec_entries(key, body, start)




      advance(:spec)
      skip_spec_newlines
      binder_start = peek.location.start_pos
      name = expect(:identifier, :spec)
      unless key.is_a?(::Parfe::AST::Spec::Variable) && key.name == name.value.to_sym
        raise syntax_error("the key of `{k => t | k => v ∈ h}` is the name after `|`".freeze, name)
      end
      value = nil
      if peek.type == :"=>"
        advance_operator
        value = expect(:identifier, :spec).value.to_sym
      end
      ty = parse_binder_type
      domain = parse_term
      binder = ::Parfe::AST::Spec::Binder.new(
        name: name.value.to_sym, name_location: name.location, type: ty, domain: domain, location: location_from(binder_start)
      )
      skip_spec_newlines
      expect(:"}", :spec)
      ::Parfe::AST::Spec::Entries.new(body: body, binder: binder, value: value, location: location_from(start))
    end

    # `∀ i ∈ 0...n, j ∈ 0...m. φ`. The formula after `.` extends as far as it can.
    private def parse_quantifier




      start = peek.location.start_pos
      kind = (advance(:spec).type == :"∀" ? :forall : :exists)
      open_scope(false)
      binders = parse_binders(kind == :exists)
      body = parse_formula
      close_scope
      ::Parfe::AST::Spec::Quantifier.new(kind: kind, binders: binders, body: body, location: location_from(start))
    end

    # `Σ x ∈ s. t` and `Σ x ∈ s, y ∈ t. u`. The term after `.` extends as far as it can.
    private def parse_sum




      start = peek.location.start_pos
      advance(:spec)
      open_scope(false)
      binders = parse_binders(false)
      body = parse_formula
      close_scope
      ::Parfe::AST::Spec::Sum.new(binders: binders, body: body, location: location_from(start))
    end

    # `:: Integer ∈` and `∈` after the name of a binder: the type that is written, or nil
    private def parse_binder_type




      ty = nil
      if peek.type == :annotation
        advance(:type)
        ty = parse_type
        switch_mode(:spec)
      end
      if ty && peek.type == :"."
        raise syntax_error("expected `∈`: a variable of every value of its type is one of a lemma, or of a postcondition that begins with it, `ensures ∀ u :: T. φ`".freeze, peek)
      end
      unless peek.type == :"∈" || peek.type == :in
        raise expected("`∈`".freeze)
      end
      advance(:spec)
      ty
    end

    # `i ∈ 0...n, x :: Integer ∈ s. `, whose names are declared in the scope, and `y :: node. ` too where `every` is
    # true, of every value of the type
    private def parse_binders(every)




      binders = ::Array.new()
      # The variables that are written before one type, as `x` of `∃ x, y :: node.`
      untyped = [].freeze
      _remaining_before_loop = remaining
      while true


        start = peek.location.start_pos
        name = expect(:identifier, :spec)
        if every && accept(:",", :spec)
          untyped = (untyped + [name].freeze).freeze
          next
        end
        unless untyped.empty? || peek.type == :annotation
          raise expected("`::` and the type of the variables".freeze)
        end
        ty = nil
        if every && peek.type == :annotation
          advance(:type)
          written = parse_type
          switch_mode(:spec)
          if peek.type == :"." || peek.type == :","
            values = ::Parfe::AST::Spec::Every.new(type: written, location: written.location)
            untyped.each do |token|
              declare(token.value.to_sym)
              binders << ::Parfe::AST::Spec::Binder.new(name: token.value.to_sym, name_location: token.location, type: nil, domain: values, location: token.location)
            end
            untyped = [].freeze
            declare(name.value.to_sym)
            binders << ::Parfe::AST::Spec::Binder.new(name: name.value.to_sym, name_location: name.location, type: nil, domain: values, location: location_from(start))
            unless accept(:",", :spec)
              break
            end
            next
          end
          ty = written
          unless untyped.empty? && (peek.type == :"∈" || peek.type == :in)
            raise expected(untyped.empty? ? "`∈`, or `.` and a space".freeze : "`.` and a space after the variables".freeze)
          end
          advance(:spec)
        else
          ty = parse_binder_type
        end
        domain_start = peek.location.start_pos
        domain = parse_term
        if peek.type == :"..." || peek.type == :".."
          operator = advance(:spec)
          right = parse_term
          domain = ::Parfe::AST::Spec::Range.new(left: domain, right: right, exclude_end: operator.type == :"...", location: location_from(domain_start))
        end
        declare(name.value.to_sym)
        binders << ::Parfe::AST::Spec::Binder.new(name: name.value.to_sym, name_location: name.location, type: ty, domain: domain, location: location_from(start))
        unless accept(:",", :spec)
          break
        end
      end
      unless peek.type == :"." && binder_end?
        raise expected("`.` and a space after the binders".freeze)
      end
      advance_operator
      # The variable is read in a block, so it is not new there
      binders.dup
    end

    # `if φ then a else b`. The branch after `else` extends as far as it can.
    private def parse_spec_if




      start = peek.location.start_pos
      advance_operator
      condition = parse_formula
      skip_spec_newlines
      expect(:then, :spec)
      skip_spec_newlines
      then_branch = parse_formula
      skip_spec_newlines
      expect(:else, :spec)
      skip_spec_newlines
      else_branch = parse_formula
      ::Parfe::AST::Spec::If.new(condition: condition, then_branch: then_branch, else_branch: else_branch, location: location_from(start))
    end

    # `let x = e in φ`. The formula after `in` extends as far as it can.
    private def parse_spec_let




      start = peek.location.start_pos
      advance(:spec)
      name = expect(:identifier, :spec)
      expect(:"=", :spec)
      skip_spec_newlines
      value = parse_term
      skip_spec_newlines
      expect(:in, :spec)
      skip_spec_newlines
      open_scope(false)
      declare(name.value.to_sym)
      body = parse_formula
      close_scope
      ::Parfe::AST::Spec::Let.new(name: name.value.to_sym, name_location: name.location, value: value, body: body, location: location_from(start))
    end

    # `⟦price <= limit⟧`, whose content is a Ruby expression. `result` in it is the value of the method.
    private def parse_ruby_expression




      start = peek.location.start_pos
      advance(:expr_beg)
      outer = @in_ruby_expression
      @in_ruby_expression = true
      begin
        refusal = refuse_heredocs("a heredoc is not in a specification".freeze)
        expression = parse_expression
        @heredoc_refusal = (refusal).freeze
      ensure
        @in_ruby_expression = outer
      end
      switch_mode(:expr_end)
      expect(:"⟧", :spec)
      ::Parfe::AST::Spec::RubyExpression.new(expression: expression, location: location_from(start))
    end
  end
end
