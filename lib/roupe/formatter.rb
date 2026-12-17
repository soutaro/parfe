# shareable_constant_value: literal

module Roupe
  # Prints a syntax tree as Roupe source in one canonical layout.
  #
  # Symbols are printed in Unicode. A block is `{ }` and a short `if` is a modifier when they fit in a line, and
  # parentheses are added where the precedence needs them. Comments are printed between the statements they were
  # between, and a comment between the elements of a list, as in `[a, # comment`, stays after its element. Another
  # comment inside an expression moves to the end of its statement. One empty line between statements is kept.
  class Formatter
    WIDTH = 100

    # Precedence: an expression needs parentheses where a higher one is required
    STATEMENT = 0
    RESCUE = 1
    ANNOTATION = 2
    ASSIGNMENT = 3
    TERNARY = 4
    RANGE = 5
    OR = 6
    AND = 7
    BITAND = 11
    UNARY_MINUS = 15
    POWER = 16
    UNARY = 17
    PRIMARY = 18

    BINARY_PRECEDENCE = {
      :"==" => 8, :"!=" => 8, :"=~" => 8, :"!~" => 8, :"===" => 8, :"<=>" => 8,
      :"<" => 9, :"<=" => 9, :">" => 9, :">=" => 9,
      :"|" => 10, :"^" => 10,
      :"&" => 11,
      :"<<" => 12, :">>" => 12,
      :"+" => 13, :"-" => 13,
      :"*" => 14, :"/" => 14, :"%" => 14,
      :** => 16
    }

    UNARY_OPERATORS = { :-@ => "-", :+@ => "+", :! => "!", :~ => "~" }

    # Precedence in specifications. A quantifier, `if`, and `let` extend as far as they can.
    SPEC_QUANTIFIER = 0
    SPEC_IFF = 1
    SPEC_IMPLIES = 2
    SPEC_OR = 3
    SPEC_AND = 4
    SPEC_NOT = 5
    SPEC_COMPARISON = 6
    SPEC_SUM = 7
    SPEC_PRODUCT = 8
    SPEC_NEGATE = 9
    SPEC_POSTFIX = 10

    SPEC_ARITHMETIC = {
      :+ => 7, :- => 7, :"∪" => 7,
      :* => 8, :/ => 8, :% => 8, :"∩" => 8
    }

    # A symbol that the lexer reads without quotes
    PLAIN_SYMBOL = /\A(?:#{::Roupe::Lexer::SYMBOL.source}|#{::Roupe::Lexer::OPERATOR_SYMBOL.source})\z/

    # The calls without parentheses at the start of a statement: `puts x`, `attr_reader :name`
    COMMAND_METHODS = [
      :puts, :print, :p, :pp, :warn, :raise, :require, :require_relative, :attr_reader, :attr_writer,
      :attr_accessor, :extend, :private_constant
    ]

    # Statements that can be the body of a modifier: `x if c`
    MODIFIER_BODIES = [
      ::Roupe::AST::CallNode, ::Roupe::AST::YieldNode, ::Roupe::AST::SuperNode, ::Roupe::AST::ReturnNode,
      ::Roupe::AST::BreakNode, ::Roupe::AST::NextNode, ::Roupe::AST::LocalVariableWriteNode,
      ::Roupe::AST::InstanceVariableWriteNode, ::Roupe::AST::OperatorWriteNode, ::Roupe::AST::NewNode,
      ::Roupe::AST::AssertNode, ::Roupe::AST::CheckNode
    ]

    # Expressions that cannot be the first argument of a call without parentheses
    COMMAND_UNSAFE = [
      ::Roupe::AST::HashNode, ::Roupe::AST::IfNode, ::Roupe::AST::UnlessNode, ::Roupe::AST::WhileNode,
      ::Roupe::AST::UntilNode, ::Roupe::AST::CaseNode, ::Roupe::AST::BeginNode, ::Roupe::AST::SuperNode,
      ::Roupe::AST::ParenthesesNode, ::Roupe::AST::DefNode, ::Roupe::AST::ReturnNode, ::Roupe::AST::BreakNode,
      ::Roupe::AST::NextNode, ::Roupe::AST::MultiWriteNode, ::Roupe::AST::DynamicNode
    ]

    def self.format(parsed)
      ::Roupe::Formatter.new(parsed.comments).format(parsed.program)
    end

    def initialize(comments)
      @comments = comments.sort_by { |comment| comment.start_pos }
      @next_comment = 0
      # While positive, blocks are printed with `{ }`, because `do` would belong to an enclosing call or `while`
      @brace_only = 0
    end

    def format(program)
      doc = statements_doc(program.statements, program.location.end_pos)
      output = ::Roupe::Formatter::Doc::Renderer.new(::Roupe::Formatter::WIDTH).render(doc)
      output.empty? ? "" : output + "\n"
    end

    # --- Documents

    private def text(string)
      ::Roupe::Formatter::Doc.text(string)
    end

    private def concat(*parts)
      ::Roupe::Formatter::Doc.concat(parts.map { |part| part.is_a?(::String) ? text(part) : part })
    end

    private def line
      ::Roupe::Formatter::Doc.line
    end

    private def softline
      ::Roupe::Formatter::Doc.softline
    end

    private def hardline
      ::Roupe::Formatter::Doc.hardline
    end

    private def nest(*parts)
      ::Roupe::Formatter::Doc.nest(concat(*parts))
    end

    private def group(*parts)
      ::Roupe::Formatter::Doc.group(concat(*parts))
    end

    private def choice(flat, broken)
      ::Roupe::Formatter::Doc.choice(flat, broken)
    end

    private def join(docs, separator)
      ::Roupe::Formatter::Doc.join(docs, separator.is_a?(::String) ? text(separator) : separator)
    end

    private def empty?(doc)
      doc.is_a?(::Roupe::Formatter::Doc::Concat) && doc.parts.empty?
    end

    # `(a, b)` that breaks into one element per line
    private def list(opening, docs, closing)
      if docs.empty?
        return text(opening + closing)
      end
      group(opening, nest(softline, join(docs, concat(",", line))), softline, closing)
    end

    # `(a, b)` of the nodes, which breaks into one element per line, with the comments between them
    private def node_list(opening, nodes, closing, limit)
      if nodes.empty?
        return text(opening + closing)
      end
      group(opening, nest(softline, elements_doc(nodes, limit) { |node| yield(node) }), softline, closing)
    end

    # The nodes separated by `,` and a line. The comment at the end of the line of an element stays after it, and the
    # other comments before `limit` are on their own lines.
    private def elements_doc(nodes, limit)
      parts = []
      leading = comments_before(nodes[0].location.start_pos)
      nodes.each_with_index do |node, index|
        leading.each do |comment|
          parts << comment_doc(comment)
          parts << hardline
        end
        parts << yield(node)
        following = nodes[index + 1]
        comments = comments_before(following ? following.location.start_pos : limit)
        if following
          parts << text(",")
        end
        if !comments.empty? && comments[0].start_line == node.location.end_line
          parts << text(" ")
          parts << comment_doc(comments[0])
          comments = comments.drop(1)
        end
        if following
          parts << line
        end
        leading = comments
      end
      leading.each do |comment|
        parts << hardline
        parts << comment_doc(comment)
      end
      concat(*parts)
    end

    private def parenthesize(doc, precedence, min)
      precedence < min ? concat("(", doc, ")") : doc
    end

    # --- Comments

    private def next_comment
      @comments[@next_comment]
    end

    # A comment ends its line: it breaks every group around it, but its width does not break the code before it
    private def comment_doc(comment)
      ::Roupe::Formatter::Doc::Text.new(text: comment.text, hard: true)
    end

    private def comments_before(pos)
      comments = []
      while next_comment && next_comment.start_pos < pos
        comments << next_comment
        @next_comment += 1
      end
      comments
    end

    # Adds the comments before `pos` to `items`, and returns the last line of what has been added
    private def take_comments_before(items, pos, last_line)
      while next_comment && next_comment.start_pos < pos
        comment = next_comment
        @next_comment += 1
        items << [comment_doc(comment), !last_line.nil? && comment.start_line > last_line + 1]
        last_line = comment.end_line
      end
      last_line
    end

    # Appends the comments inside the statement, and the ones after it on its last line before `limit`
    private def with_trailing_comments(doc, location, limit)
      parts = [doc]
      last_line = location.end_line
      while next_comment && (next_comment.start_pos < location.end_pos || (next_comment.start_line == location.end_line && next_comment.start_pos < limit))
        comment = next_comment
        @next_comment += 1
        if parts.size == 1
          parts << text(" ")
        else
          parts << hardline
        end
        parts << comment_doc(comment)
        last_line = [last_line, comment.end_line].max
      end
      [concat(*parts), last_line]
    end

    # --- Statements

    # The statements one per line, with the comments before `limit`
    private def statements_doc(statements, limit)
      lines_doc(statements.body, limit) { |statement| statement_doc(statement) }
    end

    # The clauses of a contract and the statements after them
    private def contract_and_statements_doc(contract, statements, limit)
      width = clause_width(contract)
      lines_doc(contract + statements.body, limit) do |node|
        clause?(node) ? clause_doc(node, width) : statement_doc(node)
      end
    end

    # The nodes one per line, with the comments before `limit`
    private def lines_doc(nodes, limit)
      items = []
      last_line = nil
      nodes.each do |node|
        last_line = take_comments_before(items, node.location.start_pos, last_line)
        blank = !last_line.nil? && node.location.start_line > last_line + 1
        doc, last_line = with_trailing_comments(yield(node), node.location, limit)
        last_line = [last_line, heredoc_end_line(node)].compact.max
        items << [doc, blank]
      end
      take_comments_before(items, limit, last_line)

      parts = []
      items.each_with_index do |(doc, blank), index|
        if index > 0
          parts << hardline
          if blank
            parts << hardline
          end
        end
        parts << doc
      end
      concat(*parts)
    end

    # The last line of the bodies of the heredocs in the node, which come after the line where the node ends
    private def heredoc_end_line(node)
      case node
      when ::Roupe::AST::StringNode, ::Roupe::AST::InterpolatedStringNode
        body = node.heredoc_location
        body ? body.end_line : nil
      when ::Array
        node.filter_map { |element| heredoc_end_line(element) }.max
      when ::Roupe::Location
        nil
      when ::Data
        node.to_h.each_value.filter_map { |value| heredoc_end_line(value) }.max
      end
    end

    # A comment at the end of the line where a construct starts, before its body: `class Foo # comment`
    private def header_comment(start_line, limit)
      comment = next_comment
      unless comment && comment.start_line == start_line && comment.start_pos < limit
        return concat
      end
      @next_comment += 1
      concat(" ", comment_doc(comment))
    end

    private def first_position(statements, fallback)
      first = statements.body[0]
      first ? first.location.start_pos : fallback
    end

    # A declaration with its body and `end`
    private def declaration_body(header, statements, node)
      comment = header_comment(node.location.start_line, first_position(statements, node.location.end_pos))
      body_with_end(concat(header, comment), statements_doc(statements, node.location.end_pos))
    end

    # `header`, the indented body, and `end`
    private def body_with_end(header, body)
      if empty?(body)
        concat(header, hardline, "end")
      else
        concat(header, nest(hardline, body), hardline, "end")
      end
    end

    private def statement_doc(node)
      case node
      when ::Roupe::AST::CallNode
        command_call?(node) ? command_doc(node.name.to_s, node.arguments, node.location.end_pos) : expression(node, ::Roupe::Formatter::STATEMENT)
      when ::Roupe::AST::YieldNode
        if !node.arguments.empty? && command_argument_safe?(node.arguments[0]) && !contains_block?(node.arguments)
          command_doc("yield", node.arguments, node.location.end_pos)
        else
          expression(node, ::Roupe::Formatter::STATEMENT)
        end
      when ::Roupe::AST::IfNode
        if node.subsequent.nil?
          modifier_doc("if", node.predicate, node.statements, node.location) { if_doc(node) }
        else
          if_doc(node)
        end
      when ::Roupe::AST::UnlessNode
        if node.else_clause.nil?
          modifier_doc("unless", node.predicate, node.statements, node.location) { unless_doc(node) }
        else
          unless_doc(node)
        end
      when ::Roupe::AST::WhileNode, ::Roupe::AST::UntilNode
        keyword = node.is_a?(::Roupe::AST::WhileNode) ? "while" : "until"
        if node.contract.empty?
          modifier_doc(keyword, node.predicate, node.statements, node.location) { loop_doc(keyword, node) }
        else
          loop_doc(keyword, node)
        end
      when ::Roupe::AST::RescueModifierNode
        concat(statement_doc(node.expression), " rescue ", condition(node.rescue_expression))
      else
        expression(node, ::Roupe::Formatter::STATEMENT)
      end
    end

    # `x if c` when it fits, and the block otherwise.
    #
    # When the condition assigns a local variable, the form stays as written: the body of a modifier comes before the
    # condition in the source, so moving it changes whether a name in the body is the variable or a method call.
    private def modifier_doc(keyword, condition_node, statements, location)
      body = statements.body
      unless body.size == 1 && ::Roupe::Formatter::MODIFIER_BODIES.any? { |klass| body[0].is_a?(klass) } && !comment_before?(location.end_pos)
        return yield
      end
      flat = concat(statement_doc(body[0]), " #{keyword} ", condition(condition_node))
      if assigns_local?(condition_node)
        return statements.location.start_pos < condition_node.location.start_pos ? flat : yield
      end
      choice(flat, yield)
    end

    private def assigns_local?(value)
      case value
      when ::Roupe::AST::LocalVariableWriteNode, ::Roupe::AST::MultiWriteNode
        true
      when ::Roupe::AST::OperatorWriteNode
        value.target.is_a?(::Roupe::AST::LocalVariableTargetNode)
      when ::Array
        value.any? { |element| assigns_local?(element) }
      when ::Roupe::Location
        false
      when ::Data
        value.to_h.each_value.any? { |element| assigns_local?(element) }
      else
        false
      end
    end

    private def comment_before?(pos)
      !next_comment.nil? && next_comment.start_pos < pos
    end

    # A call without parentheses at the start of a statement: `puts x`, `attr_reader :name`
    private def command_call?(node)
      node.receiver.nil? && !node.arguments.empty? && node.block.nil? && node.type_arguments.empty? &&
        ::Roupe::Formatter::COMMAND_METHODS.include?(node.name) && command_argument_safe?(node.arguments[0]) &&
        !contains_block?(node.arguments)
    end

    private def command_doc(name, arguments, limit)
      group(name, " ", nest(elements_doc(argument_nodes(arguments), limit) { |node| element_doc(node) }))
    end

    # Whether the expression can start an argument after a space
    private def command_argument_safe?(node)
      if ::Roupe::Formatter::COMMAND_UNSAFE.any? { |klass| node.is_a?(klass) }
        return false
      end
      case node
      when ::Roupe::AST::RangeNode
        !node.left.nil? && command_argument_safe?(node.left)
      when ::Roupe::AST::AndNode, ::Roupe::AST::OrNode
        command_argument_safe?(node.left)
      when ::Roupe::AST::AnnotationNode
        command_argument_safe?(node.expression)
      when ::Roupe::AST::KeywordHashNode
        true
      when ::Roupe::AST::CallNode
        node.receiver.nil? || ::Roupe::Formatter::UNARY_OPERATORS.key?(node.name) || command_argument_safe?(node.receiver)
      else
        true
      end
    end

    # Whether a block is in the nodes, which would need `{ }` if the call has no parentheses
    private def contains_block?(value)
      case value
      when ::Roupe::AST::BlockNode, ::Roupe::AST::LambdaNode, ::Roupe::AST::RactorNode
        true
      when ::Array
        value.any? { |element| contains_block?(element) }
      when ::Roupe::Location
        false
      when ::Data
        value.to_h.each_value.any? { |element| contains_block?(element) }
      else
        false
      end
    end

    # --- Expressions

    # The condition of `if`, `while`, and modifiers
    private def condition(node)
      expression(node, ::Roupe::Formatter::ASSIGNMENT)
    end

    private def argument_doc(node)
      case node
      when ::Roupe::AST::KeywordHashNode
        join(node.elements.map { |element| assoc_doc(element) }, ", ")
      when ::Roupe::AST::SplatNode
        concat("*", expression(node.expression, ::Roupe::Formatter::ASSIGNMENT))
      when ::Roupe::AST::BlockArgumentNode
        concat("&", expression(node.expression, ::Roupe::Formatter::ASSIGNMENT))
      else
        expression(node, ::Roupe::Formatter::ANNOTATION)
      end
    end

    # The arguments in `( )`, with the comments before `limit`
    private def arguments_doc(arguments, limit)
      node_list("(", argument_nodes(arguments), ")", limit) { |node| element_doc(node) }
    end

    # The arguments, with the elements of a keyword hash as arguments, so that each of them can have its own line
    private def argument_nodes(arguments)
      arguments.flat_map { |argument| argument.is_a?(::Roupe::AST::KeywordHashNode) ? argument.elements : [argument] }
    end

    private def element_doc(node)
      case node
      when ::Roupe::AST::AssocNode, ::Roupe::AST::AssocSplatNode
        assoc_doc(node)
      else
        argument_doc(node)
      end
    end

    # The end of the arguments: the block is not for them
    private def arguments_limit(node)
      node.block.is_a?(::Roupe::AST::BlockNode) ? node.block.location.start_pos : node.location.end_pos
    end

    private def expression(node, min)
      case node
      when ::Roupe::AST::IntegerNode, ::Roupe::AST::FloatNode
        text(node.location.text)
      when ::Roupe::AST::StringNode
        node.heredoc_location ? heredoc_doc(node.location.text, [node]) : text(node.value.inspect)
      when ::Roupe::AST::InterpolatedStringNode
        if node.heredoc_location
          heredoc_doc(node.location.text, node.parts)
        else
          concat("\"", *node.parts.map { |part| interpolated_part(part) }, "\"")
        end
      when ::Roupe::AST::SymbolNode
        plain = node.value.inspect
        plain.match?(::Roupe::Formatter::PLAIN_SYMBOL) ? text(plain) : text(":#{node.value.to_s.inspect}")
      when ::Roupe::AST::InterpolatedSymbolNode
        concat(":\"", *node.parts.map { |part| interpolated_part(part) }, "\"")
      when ::Roupe::AST::RegularExpressionNode
        regexp_doc([::Roupe::AST::StringNode.new(value: node.source, location: node.location)], node.options)
      when ::Roupe::AST::InterpolatedRegularExpressionNode
        regexp_doc(node.parts, node.options)
      when ::Roupe::AST::ArrayNode
        node_list("[", node.elements, "]", node.location.end_pos) { |element| argument_doc(element) }
      when ::Roupe::AST::HashNode
        if node.elements.empty?
          text("{}")
        else
          elements = elements_doc(node.elements, node.location.end_pos) { |element| assoc_doc(element) }
          group("{", nest(line, elements), line, "}")
        end
      when ::Roupe::AST::RangeNode
        operator = node.exclude_end ? "..." : ".."
        left = node.left ? expression(node.left, ::Roupe::Formatter::OR) : text("")
        right = node.right ? expression(node.right, ::Roupe::Formatter::OR) : text("")
        parenthesize(concat(left, operator, right), ::Roupe::Formatter::RANGE, min)
      when ::Roupe::AST::LambdaNode
        parameters = node.parameters ? parameters_doc(node.parameters, :lambda) : text("")
        concat("->", parameters, block_body_doc(node.body, node.location, true, concat))
      when ::Roupe::AST::NilNode then text("nil")
      when ::Roupe::AST::TrueNode then text("true")
      when ::Roupe::AST::FalseNode then text("false")
      when ::Roupe::AST::SelfNode then text("self")
      when ::Roupe::AST::LocalVariableReadNode, ::Roupe::AST::InstanceVariableReadNode, ::Roupe::AST::ConstantReadNode
        text(node.name.to_s)
      when ::Roupe::AST::ConstantPathNode
        concat(node.parent ? expression(node.parent, ::Roupe::Formatter::PRIMARY) : text(""), "::", node.name.to_s)
      when ::Roupe::AST::LocalVariableWriteNode, ::Roupe::AST::InstanceVariableWriteNode, ::Roupe::AST::ConstantWriteNode
        assignment(text(node.name.to_s), "=", node.value, min)
      when ::Roupe::AST::OperatorWriteNode
        assignment(target_doc(node.target), "#{node.operator}=", node.value, min)
      when ::Roupe::AST::MultiWriteNode
        doc = concat(targets_doc(node.lefts, node.rest, node.rights), " = ", expression(node.value, ::Roupe::Formatter::RESCUE))
        parenthesize(doc, ::Roupe::Formatter::STATEMENT, min)
      when ::Roupe::AST::LocalVariableDeclarationNode
        target =
          if node.target.is_a?(::Roupe::AST::MultiTargetNode)
            targets_doc(node.target.lefts, node.target.rest, node.target.rights)
          else
            target_doc(node.target)
          end
        concat("#{node.kind} ", target, " = ", expression(node.value, ::Roupe::Formatter::RESCUE))
      when ::Roupe::AST::InstanceVariableDeclarationNode
        concat("#{node.kind} #{node.name} :: ", declared_type_doc(node.name, node.type))
      when ::Roupe::AST::ModelNode
        concat("model #{node.name} :: ", type_doc(node.type, false))
      when ::Roupe::AST::ModelValueNode
        text("model #{node.name} = #{node.variable}")
      when ::Roupe::AST::MeasureNode
        parameters = node.parameters.map { |parameter| concat("#{parameter.name} :: ", declared_type_doc(parameter.name, parameter.type)) }
        rules = node.rules
        if rules
          listed = parameters.empty? ? text("") : concat("(", join(parameters, ", "), ")")
          header =
            if rules.first.value
              concat("least function #{node.name}", listed, " → ", type_doc(node.return_type, false))
            else
              concat("least predicate #{node.name}", listed)
            end
          return concat(header, nest(hardline, lines_doc(rules, node.location.end_pos) { |rule| rule_doc(rule) }))
        end
        header = concat(
          "measure #{node.name}", parameters.empty? ? text("") : concat("(", join(parameters, ", "), ")"), " → ",
          type_doc(node.return_type, false), " ≜"
        )
        measure_doc = group(header, nest(line, spec_doc(node.body, ::Roupe::Formatter::SPEC_QUANTIFIER)))
        decreasing = node.decreases
        if decreasing
          measure_doc = concat(measure_doc, nest(hardline, clause_doc(decreasing, 0)))
        end
        measure_doc
      when ::Roupe::AST::ConstantDeclarationNode
        concat("#{node.name} :: ", type_doc(node.type, false))
      when ::Roupe::AST::CallNode
        call_doc(node, min)
      when ::Roupe::AST::SplatNode
        concat("*", expression(node.expression, ::Roupe::Formatter::ASSIGNMENT))
      when ::Roupe::AST::YieldNode
        node.arguments.empty? ? text("yield") : concat("yield", arguments_doc(node.arguments, node.location.end_pos))
      when ::Roupe::AST::SuperNode
        concat("super", super_arguments_doc(node), node.block.is_a?(::Roupe::AST::BlockNode) ? block_doc(node.block) : text(""))
      when ::Roupe::AST::NewNode
        new_doc(node)
      when ::Roupe::AST::AnnotationNode
        doc = concat(expression(node.expression, ::Roupe::Formatter::TERNARY), " :: ", type_doc(node.type, false))
        parenthesize(doc, ::Roupe::Formatter::ANNOTATION, min)
      when ::Roupe::AST::AndNode
        binary(node.left, "&&", node.right, ::Roupe::Formatter::AND, min)
      when ::Roupe::AST::OrNode
        binary(node.left, "||", node.right, ::Roupe::Formatter::OR, min)
      when ::Roupe::AST::ParenthesesNode
        body = node.body
        if body.nil?
          text("()")
        else
          concat("(", join(body.body.map { |statement| statement_doc(statement) }, "; "), ")")
        end
      when ::Roupe::AST::IfNode
        if_expression(node, min)
      when ::Roupe::AST::UnlessNode
        unless_doc(node)
      when ::Roupe::AST::WhileNode
        loop_doc("while", node)
      when ::Roupe::AST::UntilNode
        loop_doc("until", node)
      when ::Roupe::AST::CaseNode
        case_doc(node)
      when ::Roupe::AST::BeginNode
        body_with_clauses(text("begin"), [], node, node.location.end_pos, node.location.start_line)
      when ::Roupe::AST::ReturnNode, ::Roupe::AST::BreakNode, ::Roupe::AST::NextNode
        keyword =
          case node
          when ::Roupe::AST::ReturnNode then "return"
          when ::Roupe::AST::BreakNode then "break"
          else "next"
          end
        doc = node.value ? concat(keyword, " ", expression(node.value, ::Roupe::Formatter::ANNOTATION)) : text(keyword)
        parenthesize(doc, ::Roupe::Formatter::STATEMENT, min)
      when ::Roupe::AST::RescueModifierNode
        doc = concat(expression(node.expression, ::Roupe::Formatter::ANNOTATION), " rescue ", condition(node.rescue_expression))
        parenthesize(doc, ::Roupe::Formatter::RESCUE, min)
      when ::Roupe::AST::DynamicNode
        concat("dynamic", block_body_doc(node.statements, node.location, false, concat))
      when ::Roupe::AST::RactorNode
        variables = node.variables.map { |variable| variable.name.to_s }.join(", ")
        concat("ractor [", variables, "]", block_body_doc(node.body, node.location, true, concat))
      when ::Roupe::AST::InvariantNode
        clause_doc(node, 0)
      when ::Roupe::AST::ConstraintNode
        concat("constraint ", spec_doc(node.formula, ::Roupe::Formatter::SPEC_QUANTIFIER))
      when ::Roupe::AST::AssertNode
        doc = concat("assert ", spec_doc(node.formula, ::Roupe::Formatter::SPEC_QUANTIFIER))
        lemma_use = node.lemma
        # `by` is in the line where the formula ends, or begins the next line of a long `assert`
        lemma_use ? group(concat(doc, nest(concat(line, "by ", spec_doc(lemma_use, ::Roupe::Formatter::SPEC_QUANTIFIER))))) : doc
      when ::Roupe::AST::LemmaNode
        lemma_doc(node)
      when ::Roupe::AST::CheckNode
        concat("check! ", spec_doc(node.formula, ::Roupe::Formatter::SPEC_QUANTIFIER))
      else
        declaration_doc(node)
      end
    end

    private def interpolated_part(part)
      case part
      when ::Roupe::AST::StringNode
        text(part.value.inspect[1..-2] || "")
      when ::Roupe::AST::EmbeddedStatementsNode
        statements = part.statements
        body = statements ? join(statements.body.map { |statement| expression(statement, ::Roupe::Formatter::STATEMENT) }, "; ") : text("")
        concat("\#{", body, "}")
      else
        raise ::ArgumentError.new("unexpected part: #{part.class}")
      end
    end

    # `<<~EOS`, or `<<~'EOS'` without escapes and interpolation, with the lines of the body. A line that would be read
    # as indentation or as the end of the body starts with an escape.
    private def heredoc_doc(opening, parts)
      identifier = opening[/[A-Za-z_][A-Za-z0-9_]*/] || ""
      raw = opening.include?("'")
      body = +""
      parts.each do |part|
        case part
        when ::Roupe::AST::StringNode
          body << (raw ? part.value : heredoc_escape(part.value))
        when ::Roupe::AST::EmbeddedStatementsNode
          body << ::Roupe::Formatter::Doc::Renderer.new(::Float::INFINITY).render(interpolated_part(part))
        else
          raise ::ArgumentError.new("unexpected part: #{part.class}")
        end
      end
      lines = body.split("\n", -1)
      if lines.last == ""
        lines.pop
      end
      unless raw
        lines = lines.map { |line| line.strip == identifier ? "\\u{#{line[0]&.ord&.to_s(16)}}#{line[1..]}" : line }
        written = lines.reject { |line| line.match?(/\A[ \t]*\z/) }
        if !written.empty? && written.all? { |line| line.start_with?(" ") }
          index = lines.index(written[0]) || 0
          lines[index] = "\\s#{lines[index][1..]}"
        end
      end
      ::Roupe::Formatter::Doc.heredoc(raw ? "<<~'#{identifier}'" : "<<~#{identifier}", identifier, lines)
    end

    # The characters of a line of a heredoc, with the escapes of a string, but `"`
    private def heredoc_escape(value)
      value.split("\n", -1).map do |segment|
        (segment.inspect[1..-2] || "").gsub(/\\(.)/m) { |escape| escape == "\\\"" ? "\"" : escape }
      end.join("\n")
    end

    # `/source/options`, or `%r{source}options` when the source has `/`
    private def regexp_doc(parts, options)
      slash = parts.any? { |part| part.is_a?(::Roupe::AST::StringNode) && part.value.match?(%r{(?<!\\)/}) }
      opening, closing = slash ? ["%r{", "}"] : ["/", "/"]
      body = parts.map do |part|
        if part.is_a?(::Roupe::AST::StringNode)
          text(part.value)
        else
          interpolated_part(part)
        end
      end
      concat(opening, *body, closing, options)
    end

    # `a: 1`, `"a b": 1`, `"a" => 1`, `**h`
    private def assoc_doc(node)
      case node
      when ::Roupe::AST::AssocSplatNode
        concat("**", expression(node.value, ::Roupe::Formatter::ASSIGNMENT))
      when ::Roupe::AST::AssocNode
        value = expression(node.value, ::Roupe::Formatter::ANNOTATION)
        key = node.key
        case key
        when ::Roupe::AST::SymbolNode
          name = key.value.to_s
          if name.match?(/\A[A-Za-z_][A-Za-z0-9_]*[?!]?\z/)
            concat(name, ": ", value)
          else
            concat(name.inspect, ": ", value)
          end
        when ::Roupe::AST::InterpolatedSymbolNode
          concat("\"", *key.parts.map { |part| interpolated_part(part) }, "\": ", value)
        else
          concat(expression(key, ::Roupe::Formatter::ASSIGNMENT), " => ", value)
        end
      else
        raise ::ArgumentError.new("unexpected element: #{node.class}")
      end
    end

    private def assignment(target, operator, value, min)
      doc = concat(target, " #{operator} ", expression(value, ::Roupe::Formatter::RESCUE))
      parenthesize(doc, ::Roupe::Formatter::ASSIGNMENT, min)
    end

    private def binary(left, operator, right, precedence, min)
      doc = concat(expression(left, precedence), " #{operator} ", expression(right, precedence + 1))
      parenthesize(doc, precedence, min)
    end

    private def target_doc(node)
      case node
      when ::Roupe::AST::LocalVariableTargetNode, ::Roupe::AST::InstanceVariableTargetNode, ::Roupe::AST::RequiredParameterNode
        text(node.name.to_s)
      when ::Roupe::AST::CallTargetNode
        concat(expression(node.receiver, ::Roupe::Formatter::PRIMARY), node.safe_navigation ? "&." : ".", node.name.to_s)
      when ::Roupe::AST::IndexTargetNode
        concat(expression(node.receiver, ::Roupe::Formatter::PRIMARY), "[", join(node.arguments.map { |argument| argument_doc(argument) }, ", "), "]")
      when ::Roupe::AST::MultiTargetNode
        concat("(", targets_doc(node.lefts, node.rest, node.rights), ")")
      else
        raise ::ArgumentError.new("unexpected target: #{node.class}")
      end
    end

    private def targets_doc(lefts, rest, rights)
      docs = lefts.map { |target| target_doc(target) }
      if rest
        docs << concat("*", target_doc(rest))
      end
      docs.concat(rights.map { |target| target_doc(target) })
      join(docs, ", ")
    end

    private def call_doc(node, min)
      receiver = node.receiver
      name = node.name
      arguments = node.arguments
      plain = node.block.nil? && node.type_arguments.empty? && !node.safe_navigation

      if receiver && plain && arguments.size == 1 && ::Roupe::Formatter::BINARY_PRECEDENCE.key?(name)
        precedence = ::Roupe::Formatter::BINARY_PRECEDENCE[name] || 0
        if name == :**
          # Right associative, and `2 ** -1` needs no parentheses
          doc = concat(expression(receiver, precedence + 1), " ** ", expression(arguments[0], ::Roupe::Formatter::UNARY_MINUS))
          return parenthesize(doc, precedence, min)
        end
        return binary(receiver, name.to_s, arguments[0], precedence, min)
      end

      operator = ::Roupe::Formatter::UNARY_OPERATORS[name]
      if receiver && plain && arguments.empty? && operator
        precedence = name == :-@ ? ::Roupe::Formatter::UNARY_MINUS : ::Roupe::Formatter::UNARY
        operand = expression(receiver, precedence)
        # `-(2)` is not the literal `-2`, and `-(-x)` is not `--x`
        if name == :-@ && (receiver.is_a?(::Roupe::AST::IntegerNode) || receiver.is_a?(::Roupe::AST::FloatNode) || (receiver.is_a?(::Roupe::AST::CallNode) && receiver.name == :-@))
          operand = concat("(", operand, ")")
        end
        return parenthesize(concat(operator, operand), precedence, min)
      end

      if receiver && plain && name == :[]
        return concat(expression(receiver, ::Roupe::Formatter::PRIMARY), "[", join(arguments.map { |argument| argument_doc(argument) }, ", "), "]")
      end

      if receiver && plain && name == :[]= && arguments.size >= 2
        index = arguments[0..-2] || []
        target = concat(expression(receiver, ::Roupe::Formatter::PRIMARY), "[", join(index.map { |argument| argument_doc(argument) }, ", "), "]")
        return assignment(target, "=", arguments[-1], min)
      end

      if receiver && plain && arguments.size == 1 && name.match?(/\A[A-Za-z_][A-Za-z0-9_]*=\z/)
        target = concat(expression(receiver, ::Roupe::Formatter::PRIMARY), node.safe_navigation ? "&." : ".", name.to_s.chomp("="))
        return assignment(target, "=", arguments[0], min)
      end

      parts = []
      if receiver
        parts << expression(receiver, ::Roupe::Formatter::PRIMARY)
        parts << text(node.safe_navigation ? "&." : ".")
      end
      parts << text(name.to_s)
      unless node.type_arguments.empty?
        parts << concat("⟨", join(node.type_arguments.map { |ty| type_doc(ty, false) }, ", "), "⟩")
      end

      block = node.block
      all_arguments = block.is_a?(::Roupe::AST::BlockArgumentNode) ? arguments + [block] : arguments
      if !all_arguments.empty?
        parts << arguments_doc(all_arguments, arguments_limit(node))
      elsif receiver.nil? && (name.match?(/\A[A-Z]/) || node.location.end_pos > node.name_location.end_pos)
        # `foo()` is not the variable `foo`, and `Integer()` is not the constant
        parts << text("()")
      end
      if block.is_a?(::Roupe::AST::BlockNode)
        parts << block_doc(block)
      end
      concat(*parts)
    end

    private def super_arguments_doc(node)
      arguments = node.block.is_a?(::Roupe::AST::BlockArgumentNode) ? node.arguments + [node.block] : node.arguments
      arguments.empty? ? text("()") : arguments_doc(arguments, arguments_limit(node))
    end

    private def new_doc(node)
      parts = [text("new "), type_doc(node.type, false)]
      block = node.block
      arguments = block.is_a?(::Roupe::AST::BlockArgumentNode) ? node.arguments + [block] : node.arguments
      unless arguments.empty?
        parts << arguments_doc(arguments, arguments_limit(node))
      end
      if block.is_a?(::Roupe::AST::BlockNode)
        parts << block_doc(block)
      end
      concat(*parts)
    end

    private def block_doc(block)
      parameters = block.parameters ? concat(" |", parameters_doc(block.parameters, :block), "|") : concat
      block_body_doc(block.body, block.location, true, parameters)
    end

    # ` { body }` when it fits, and ` do ... end` otherwise. Without `do_allowed`, the body is always in `{ }`.
    private def block_body_doc(body, location, do_allowed, parameters)
      limit = location.end_pos
      if body.is_a?(::Roupe::AST::BeginNode)
        return body_with_clauses(concat(" do", parameters), [], body, limit, location.start_line)
      end
      comment = header_comment(location.start_line, first_position(body, limit))
      statements = statements_doc(body, limit)
      if empty?(statements) && empty?(comment)
        return empty?(parameters) ? text(" {}") : concat(" {", parameters, " }")
      end
      body_doc = empty?(statements) ? statements : nest(hardline, statements)
      broken =
        if do_allowed && @brace_only == 0
          concat(" do", parameters, comment, body_doc, hardline, "end")
        else
          concat(" {", parameters, comment, body_doc, hardline, "}")
        end
      unless empty?(comment)
        return broken
      end
      choice(concat(" {", parameters, " ", statements, " }"), broken)
    end

    private def if_expression(node, min)
      subsequent = node.subsequent
      if min <= ::Roupe::Formatter::TERNARY && subsequent.is_a?(::Roupe::AST::ElseNode) &&
          node.statements.body.size == 1 && subsequent.statements.body.size == 1 && !comment_before?(node.location.end_pos)
        then_node = node.statements.body[0]
        else_node = subsequent.statements.body[0]
        ternary = concat(
          expression(node.predicate, ::Roupe::Formatter::RANGE), " ? ",
          expression(then_node, ::Roupe::Formatter::ASSIGNMENT), " : ",
          expression(else_node, ::Roupe::Formatter::ASSIGNMENT)
        )
        return choice(parenthesize(ternary, ::Roupe::Formatter::TERNARY, min), if_doc(node))
      end
      if_doc(node)
    end

    private def if_doc(node)
      first_limit = node.subsequent ? node.subsequent.location.start_pos : node.location.end_pos
      parts = [concat("if ", condition(node.predicate), header_comment(node.location.start_line, first_position(node.statements, first_limit)))]
      current = node
      while true
        subsequent = current.subsequent
        limit = subsequent ? subsequent.location.start_pos : node.location.end_pos
        append_body(parts, current.statements, limit)
        case subsequent
        when ::Roupe::AST::IfNode
          parts << hardline
          following = subsequent.subsequent
          elsif_limit = following ? following.location.start_pos : node.location.end_pos
          parts << concat("elsif ", condition(subsequent.predicate), header_comment(subsequent.location.start_line, first_position(subsequent.statements, elsif_limit)))
          current = subsequent
        when ::Roupe::AST::ElseNode
          append_clause(parts, "else", subsequent, node.location.end_pos)
          break
        else
          break
        end
      end
      parts << hardline
      parts << text("end")
      concat(*parts)
    end

    private def append_body(parts, statements, limit)
      body = statements_doc(statements, limit)
      unless empty?(body)
        parts << nest(hardline, body)
      end
    end

    # `else` or `ensure` on a new line, with the comment after it and the body
    private def append_clause(parts, keyword, clause, limit)
      parts << hardline
      parts << concat(keyword, header_comment(clause.location.start_line, first_position(clause.statements, limit)))
      append_body(parts, clause.statements, limit)
    end

    private def unless_doc(node)
      else_clause = node.else_clause
      first_limit = else_clause ? else_clause.location.start_pos : node.location.end_pos
      parts = [concat("unless ", condition(node.predicate), header_comment(node.location.start_line, first_position(node.statements, first_limit)))]
      append_body(parts, node.statements, else_clause ? else_clause.location.start_pos : node.location.end_pos)
      if else_clause
        append_clause(parts, "else", else_clause, node.location.end_pos)
      end
      parts << hardline
      parts << text("end")
      concat(*parts)
    end

    private def loop_doc(keyword, node)
      @brace_only += 1
      condition_doc = condition(node.predicate)
      @brace_only -= 1
      first = node.contract[0]
      first_pos = first ? first.location.start_pos : first_position(node.statements, node.location.end_pos)
      comment = header_comment(node.location.start_line, first_pos)
      body_with_end(concat(keyword, " ", condition_doc, comment), contract_and_statements_doc(node.contract, node.statements, node.location.end_pos))
    end

    private def case_doc(node)
      first = node.conditions[0]
      comment = header_comment(node.location.start_line, first ? first.location.start_pos : node.location.end_pos)
      parts = [concat(node.predicate ? concat("case ", condition(node.predicate)) : text("case"), comment)]
      node.conditions.each_with_index do |clause, index|
        following = node.conditions[index + 1] || node.else_clause
        limit = following ? following.location.start_pos : node.location.end_pos
        conditions = join(clause.conditions.map { |condition| argument_doc(condition) }, ", ")
        comment = header_comment(clause.location.start_line, first_position(clause.statements, limit))
        body = statements_doc(clause.statements, limit)
        parts << hardline
        if empty?(body)
          parts << concat("when ", conditions, comment)
        elsif empty?(comment)
          parts << choice(concat("when ", conditions, " then ", body), concat("when ", conditions, nest(hardline, body)))
        else
          parts << concat("when ", conditions, comment, nest(hardline, body))
        end
      end
      if node.else_clause
        append_clause(parts, "else", node.else_clause, node.location.end_pos)
      end
      parts << hardline
      parts << text("end")
      concat(*parts)
    end

    # `header`, the body with `rescue`, `else`, and `ensure`, and `end`. The clauses of `contract` come before the
    # statements.
    private def body_with_clauses(header, contract, node, limit, start_line)
      first_clause = node.rescue_clauses[0]
      statements_limit =
        if first_clause
          first_clause.location.start_pos
        elsif node.else_clause
          node.else_clause.location.start_pos
        elsif node.ensure_clause
          node.ensure_clause.location.start_pos
        else
          limit
        end
      first = contract[0]
      parts = [concat(header, header_comment(start_line, first ? first.location.start_pos : first_position(node.statements, statements_limit)))]
      body = contract_and_statements_doc(contract, node.statements, statements_limit)
      unless empty?(body)
        parts << nest(hardline, body)
      end

      node.rescue_clauses.each_with_index do |clause, index|
        following = node.rescue_clauses[index + 1] || node.else_clause || node.ensure_clause
        clause_limit = following ? following.location.start_pos : limit
        head = [text("rescue")]
        unless clause.exceptions.empty?
          head << text(" ")
          head << join(clause.exceptions.map { |exception| argument_doc(exception) }, ", ")
        end
        if clause.reference
          head << text(" => #{clause.reference.name}")
        end
        head << header_comment(clause.location.start_line, first_position(clause.statements, clause_limit))
        parts << hardline
        parts << concat(*head)
        append_body(parts, clause.statements, clause_limit)
      end
      if node.else_clause
        append_clause(parts, "else", node.else_clause, node.ensure_clause ? node.ensure_clause.location.start_pos : limit)
      end
      if node.ensure_clause
        append_clause(parts, "ensure", node.ensure_clause, limit)
      end
      parts << hardline
      parts << text("end")
      concat(*parts)
    end

    # --- Declarations

    private def declaration_doc(node)
      case node
      when ::Roupe::AST::DefNode
        def_doc(node)
      when ::Roupe::AST::ClassNode
        superclass = node.superclass ? concat(" < ", type_doc(node.superclass, false)) : text("")
        header = concat(visibility_doc(node.visibility), node.unchecked ? "unchecked class " : "class ", node.name.to_s, type_parameters_doc(node.type_parameters), superclass)
        declaration_body(header, node.body, node)
      when ::Roupe::AST::ModuleNode
        header = concat(visibility_doc(node.visibility), "module ", node.name.to_s, type_parameters_doc(node.type_parameters))
        declaration_body(header, node.body, node)
      when ::Roupe::AST::InterfaceNode
        header = concat(visibility_doc(node.visibility), "interface ", node.name.to_s, type_parameters_doc(node.type_parameters))
        declaration_body(header, node.body, node)
      when ::Roupe::AST::ExtensionNode
        constraints =
          if node.constraints.empty?
            text("")
          else
            constraint_docs = node.constraints.map { |parameter| concat(parameter.name.to_s, " < ", type_doc(parameter.upper_bound, false)) }
            concat(" where ", join(constraint_docs, ", "))
          end
        declaration_body(concat("extension ", type_doc(node.type, false), constraints), node.body, node)
      when ::Roupe::AST::DataNode
        data_doc(node)
      when ::Roupe::AST::TypeAliasNode
        header = concat(visibility_doc(node.visibility), "type ", node.name.to_s, type_parameters_doc(node.type_parameters), " =")
        aliased = node.type
        if aliased.is_a?(::Roupe::AST::Types::Union)
          # A long union has a member in each line
          group(header, nest(line, join(union_member_docs(aliased), concat(line, "| "))))
        else
          concat(header, " ", type_doc(aliased, false))
        end
      when ::Roupe::AST::ImportNode
        imported = node.names.map do |name|
          name.alias_name ? text("#{name.name} as #{name.alias_name}") : text(name.name.to_s)
        end
        names = imported.size == 1 ? imported[0] : concat("{", join(imported, ", "), "}")
        concat("import ", expression(node.namespace, ::Roupe::Formatter::PRIMARY), "::", names)
      when ::Roupe::AST::ImplementsNode
        concat("implements ", type_doc(node.type, false))
      when ::Roupe::AST::MixNode
        keyword =
          case node.kind
          when :append then "mix append: "
          when :prepend then "mix prepend: "
          else "mix "
          end
        concat(keyword, type_doc(node.type, false))
      when ::Roupe::AST::SelfTypeNode
        concat("self :: ", type_doc(node.type, false))
      when ::Roupe::AST::ExternNode
        header = node.feature ? concat("extern ", node.feature.inspect) : text("extern")
        body = node.statements.body
        # `extern class Array⟨T⟩ ... end` stays a prefix of the declaration
        if body.size == 1 && body[0].location.end_pos == node.location.end_pos
          concat(header, " ", statement_doc(body[0]))
        else
          declaration_body(header, node.statements, node)
        end
      else
        raise ::ArgumentError.new("unexpected node: #{node.class}")
      end
    end

    # --- Contracts

    private def clause?(node)
      node.is_a?(::Roupe::AST::RequiresNode) || node.is_a?(::Roupe::AST::EnsuresNode) || node.is_a?(::Roupe::AST::ModifiesNode) ||
        node.is_a?(::Roupe::AST::RaisesNode) || node.is_a?(::Roupe::AST::DecreasesNode) || node.is_a?(::Roupe::AST::DivergesNode) ||
        node.is_a?(::Roupe::AST::KeepsNode) || node.is_a?(::Roupe::AST::TakesNode) || node.is_a?(::Roupe::AST::CallsNode) ||
        node.is_a?(::Roupe::AST::InvariantNode)
    end

    private def clause_keyword(node)
      case node
      when ::Roupe::AST::RequiresNode then "requires"
      when ::Roupe::AST::EnsuresNode then "ensures"
      when ::Roupe::AST::ModifiesNode then "modifies"
      when ::Roupe::AST::RaisesNode then "raises"
      when ::Roupe::AST::DecreasesNode then "decreases"
      when ::Roupe::AST::DivergesNode then "diverges"
      else "invariant"
      end
    end

    # The keywords of the clauses are padded to the longest one, so that what follows them starts in one column.
    # `blk keeps self` and `blk takes elements` begin with the name of the block, and `calls to_s of elements` with a
    # name, and they are not padded.
    private def clause_width(contract)
      padded = contract.reject do |clause|
        clause.is_a?(::Roupe::AST::KeepsNode) || clause.is_a?(::Roupe::AST::TakesNode) || clause.is_a?(::Roupe::AST::CallsNode)
      end
      padded.map { |clause| clause_keyword(clause).size }.max || 0
    end

    private def clause_doc(node, width)
      # `diverges` is a clause of one word
      if node.is_a?(::Roupe::AST::DivergesNode)
        return text("diverges")
      end
      if node.is_a?(::Roupe::AST::KeepsNode)
        return concat("#{node.block} keeps ", join(node.targets.map { |target| spec_doc(target, ::Roupe::Formatter::SPEC_POSTFIX) }, ", "))
      end
      if node.is_a?(::Roupe::AST::TakesNode)
        return concat("#{node.block} takes ", join(node.targets.map { |target| spec_doc(target, ::Roupe::Formatter::SPEC_QUANTIFIER) }, ", "))
      end
      if node.is_a?(::Roupe::AST::CallsNode)
        target = node.type ? type_doc(node.type, false) : spec_doc(node.target, ::Roupe::Formatter::SPEC_QUANTIFIER)
        having = node.having ? text(" with #{node.having}") : text("")
        return concat("calls #{node.names.join(", ")} of ", target, having)
      end
      keyword = text(clause_keyword(node).ljust(width) + " ")
      case node
      when ::Roupe::AST::RequiresNode, ::Roupe::AST::EnsuresNode, ::Roupe::AST::InvariantNode
        concat(keyword, spec_doc(node.formula, ::Roupe::Formatter::SPEC_QUANTIFIER))
      when ::Roupe::AST::ModifiesNode
        concat(keyword, join(node.targets.map { |target| spec_doc(target, ::Roupe::Formatter::SPEC_POSTFIX) }, ", "))
      when ::Roupe::AST::RaisesNode
        types = join(node.types.map { |ty| type_doc(ty, false) }, ", ")
        formula = node.formula
        condition = node.condition
        if formula
          concat(keyword, types, " ensures ", spec_doc(formula, ::Roupe::Formatter::SPEC_QUANTIFIER))
        elsif condition
          concat(keyword, types, " when ", spec_doc(condition, ::Roupe::Formatter::SPEC_QUANTIFIER))
        else
          concat(keyword, types)
        end
      else
        if node.trusted
          return concat(keyword, "trusted")
        end
        concat(keyword, join(node.terms.map { |term| spec_doc(term, ::Roupe::Formatter::SPEC_QUANTIFIER) }, ", "))
      end
    end

    # --- Specifications

    # A formula or a term, with parentheses where its precedence is lower than `min`
    private def spec_doc(node, min)
      case node
      when ::Roupe::AST::Spec::Quantifier, ::Roupe::AST::Spec::Sum
        binders = node.binders.map do |binder|
          concat(binder.name.to_s, " ∈ ", spec_domain_doc(binder.domain))
        end
        symbol =
          if node.is_a?(::Roupe::AST::Spec::Sum)
            "Σ "
          else
            node.kind == :forall ? "∀ " : "∃ "
          end
        doc = group(symbol, join(binders, ", "), ".", nest(line, spec_doc(node.body, ::Roupe::Formatter::SPEC_QUANTIFIER)))
        parenthesize(doc, ::Roupe::Formatter::SPEC_QUANTIFIER, min)
      when ::Roupe::AST::Spec::If
        doc = group(
          "if ", spec_doc(node.condition, ::Roupe::Formatter::SPEC_QUANTIFIER),
          nest(line, "then ", spec_doc(node.then_branch, ::Roupe::Formatter::SPEC_QUANTIFIER)),
          nest(line, "else ", spec_doc(node.else_branch, ::Roupe::Formatter::SPEC_QUANTIFIER))
        )
        parenthesize(doc, ::Roupe::Formatter::SPEC_QUANTIFIER, min)
      when ::Roupe::AST::Spec::Let
        doc = group(
          "let #{node.name} = ", spec_doc(node.value, ::Roupe::Formatter::SPEC_SUM), " in",
          nest(line, spec_doc(node.body, ::Roupe::Formatter::SPEC_QUANTIFIER))
        )
        parenthesize(doc, ::Roupe::Formatter::SPEC_QUANTIFIER, min)
      when ::Roupe::AST::Spec::Binary
        spec_binary_doc(node, min)
      when ::Roupe::AST::Spec::Unary
        if node.operator == :-
          parenthesize(concat("-", spec_doc(node.operand, ::Roupe::Formatter::SPEC_NEGATE)), ::Roupe::Formatter::SPEC_NEGATE, min)
        else
          # A comparison after `¬` is in parentheses, so that `¬(x = nil)` does not read as `(¬x) = nil`
          operand = node.operand
          operand_min = operand.is_a?(::Roupe::AST::Spec::Unary) ? ::Roupe::Formatter::SPEC_NOT : ::Roupe::Formatter::SPEC_POSTFIX
          parenthesize(concat("¬", spec_doc(operand, operand_min)), ::Roupe::Formatter::SPEC_NOT, min)
        end
      when ::Roupe::AST::Spec::Comparison
        parts = [spec_doc(node.operands[0], ::Roupe::Formatter::SPEC_SUM)]
        node.operators.each_with_index do |operator, index|
          parts << text(" #{operator} ")
          parts << spec_doc(node.operands[index + 1], ::Roupe::Formatter::SPEC_SUM)
        end
        parenthesize(concat(*parts), ::Roupe::Formatter::SPEC_COMPARISON, min)
      when ::Roupe::AST::Spec::Is
        doc = concat(spec_doc(node.subject, ::Roupe::Formatter::SPEC_SUM), " is ", type_doc(node.type, false))
        parenthesize(doc, ::Roupe::Formatter::SPEC_COMPARISON, min)
      when ::Roupe::AST::Spec::Call
        spec_call_doc(node)
      when ::Roupe::AST::Spec::Post
        concat(spec_doc(node.subject, ::Roupe::Formatter::SPEC_POSTFIX), "′")
      when ::Roupe::AST::Spec::Sequence
        elements = node.elements.map { |element| spec_doc(element, ::Roupe::Formatter::SPEC_SUM) }
        concat("[", join(elements, ", "), "]")
      when ::Roupe::AST::Spec::Map
        entries = node.entries.map do |entry|
          concat(spec_doc(entry.key, ::Roupe::Formatter::SPEC_SUM), " => ", spec_doc(entry.value, ::Roupe::Formatter::SPEC_SUM))
        end
        concat("{", join(entries, ", "), "}")
      when ::Roupe::AST::Spec::Set
        elements = node.elements.map { |element| spec_doc(element, ::Roupe::Formatter::SPEC_SUM) }
        concat("{", join(elements, ", "), "}")
      when ::Roupe::AST::Spec::Comprehension
        binder = node.binder
        concat(
          "[", spec_doc(node.body, ::Roupe::Formatter::SPEC_SUM), " | ", binder.name.to_s, " ∈ ",
          spec_doc(binder.domain, ::Roupe::Formatter::SPEC_SUM), "]"
        )
      when ::Roupe::AST::Spec::Data
        arguments = node.arguments.map { |argument| spec_doc(argument, ::Roupe::Formatter::SPEC_QUANTIFIER) }
        concat(type_doc(node.type, false), list("(", arguments, ")"))
      when ::Roupe::AST::Spec::RubyExpression
        concat("⟦", expression(node.expression, ::Roupe::Formatter::STATEMENT), "⟧")
      when ::Roupe::AST::Spec::Variable
        text(node.name.to_s)
      when ::Roupe::AST::Spec::InstanceVariable
        receiver = node.receiver
        receiver ? text("#{receiver.name}.#{node.name}") : text(node.name.to_s)
      when ::Roupe::AST::Spec::Literal
        value = node.value
        case value
        when ::Symbol
          expression(::Roupe::AST::SymbolNode.new(value: value, location: node.location), ::Roupe::Formatter::PRIMARY)
        when ::String
          text(value.inspect)
        else
          text(value.to_s)
        end
      when ::Roupe::AST::Spec::Nil then text("nil")
      when ::Roupe::AST::Spec::Self then text("self")
      when ::Roupe::AST::Spec::Result then text("result")
      when ::Roupe::AST::Spec::EmptySet then text("∅")
      else
        raise ::ArgumentError.new("unexpected node: #{node.class}")
      end
    end

    # `0...xs.size` or a set
    private def spec_domain_doc(domain)
      if domain.is_a?(::Roupe::AST::Spec::Range)
        operator = domain.exclude_end ? "..." : ".."
        concat(spec_doc(domain.left, ::Roupe::Formatter::SPEC_SUM), operator, spec_doc(domain.right, ::Roupe::Formatter::SPEC_SUM))
      else
        spec_doc(domain, ::Roupe::Formatter::SPEC_SUM)
      end
    end

    # The logical operators break the line after them, and the operands of `∧` and `∨` are in one list
    private def spec_binary_doc(node, min)
      operator = node.operator
      arithmetic = ::Roupe::Formatter::SPEC_ARITHMETIC[operator]
      if arithmetic
        doc = concat(spec_doc(node.left, arithmetic), " #{operator} ", spec_doc(node.right, arithmetic + 1))
        return parenthesize(doc, arithmetic, min)
      end

      case operator
      when :"∈", :"∉", :"⊆", :"⊑"
        doc = concat(spec_doc(node.left, ::Roupe::Formatter::SPEC_SUM), " #{operator} ", spec_doc(node.right, ::Roupe::Formatter::SPEC_SUM))
        parenthesize(doc, ::Roupe::Formatter::SPEC_COMPARISON, min)
      when :"⇔"
        operands = [spec_doc(node.left, ::Roupe::Formatter::SPEC_IMPLIES), spec_doc(node.right, ::Roupe::Formatter::SPEC_IMPLIES)]
        parenthesize(logical_doc(operands, operator), ::Roupe::Formatter::SPEC_IFF, min)
      when :"⇒"
        # `a ⇒ b ⇒ c` is `a ⇒ (b ⇒ c)`
        operands = []
        current = node
        while current.is_a?(::Roupe::AST::Spec::Binary) && current.operator == :"⇒"
          operands << spec_doc(current.left, ::Roupe::Formatter::SPEC_OR)
          current = current.right
        end
        operands << spec_doc(current, ::Roupe::Formatter::SPEC_IMPLIES)
        parenthesize(logical_doc(operands, operator), ::Roupe::Formatter::SPEC_IMPLIES, min)
      else
        precedence = operator == :"∧" ? ::Roupe::Formatter::SPEC_AND : ::Roupe::Formatter::SPEC_OR
        operands = []
        current = node
        while current.is_a?(::Roupe::AST::Spec::Binary) && current.operator == operator
          operands.unshift(spec_doc(current.right, precedence + 1))
          current = current.left
        end
        operands.unshift(spec_doc(current, precedence))
        parenthesize(logical_doc(operands, operator), precedence, min)
      end
    end

    # The operands after the first are indented when they break
    private def logical_doc(operands, operator)
      group(operands[0], nest(*operands.drop(1).map { |operand| concat(" #{operator}", line, operand) }))
    end

    private def spec_call_doc(node)
      arguments = node.arguments.map { |argument| spec_doc(argument, ::Roupe::Formatter::SPEC_QUANTIFIER) }
      receiver = node.receiver
      if receiver.nil?
        return concat(node.name.to_s, list("(", arguments, ")"))
      end
      receiver_doc = spec_doc(receiver, ::Roupe::Formatter::SPEC_POSTFIX)
      if node.name == :[]
        return concat(receiver_doc, "[", arguments[0], "]")
      end
      arguments.empty? ? concat(receiver_doc, ".", node.name.to_s) : concat(receiver_doc, ".", node.name.to_s, list("(", arguments, ")"))
    end

    private def visibility_doc(visibility)
      visibility == :public ? text("") : text("#{visibility} ")
    end

    private def def_doc(node)
      header = [visibility_doc(node.visibility)]
      if node.modifier
        header << text("#{node.modifier} ")
      end
      if node.final
        header << text("final ")
      end
      if node.trusted
        header << text("trusted ")
      end
      if node.pure
        header << text("pure ")
      end
      header << text(node.singleton ? "def self." : "def ")
      header << text(node.name.to_s)
      header << type_parameters_doc(node.type_parameters)
      parameters = node.parameters
      if parameters && !parameters_empty?(parameters)
        header << parameters_doc(parameters, :def)
      end
      if node.return_type
        header << text(" → ")
        header << type_doc(node.return_type, false)
      end
      header_doc = group(*header)
      formula = node.formula
      if formula
        # A formula in its own line is further in than the body
        header_doc = group(header_doc, " ≜", nest(nest(line, spec_doc(formula, ::Roupe::Formatter::SPEC_QUANTIFIER))))
      end
      # The parameters can break into lines, and a comment after the header is on its last line
      header_end = formula || node.return_type || node.parameters
      header_line = header_end ? header_end.location.end_line : node.location.start_line

      contract = node.contract
      first = contract[0]
      body = node.body
      case body
      when nil
        if first.nil?
          return header_doc
        end
        header_doc = concat(header_doc, header_comment(header_line, first.location.start_pos))
        width = clause_width(contract)
        concat(header_doc, nest(hardline, lines_doc(contract, node.location.end_pos) { |clause| clause_doc(clause, width) }))
      when ::Roupe::AST::BeginNode
        body_with_clauses(header_doc, contract, body, node.location.end_pos, header_line)
      else
        first_pos = first ? first.location.start_pos : first_position(body, node.location.end_pos)
        header_doc = concat(header_doc, header_comment(header_line, first_pos))
        body_with_end(header_doc, contract_and_statements_doc(contract, body, node.location.end_pos))
      end
    end

    # A lemma with its clauses, and with its proof and `end` in an implementation
    private def lemma_doc(node)
      parameters = node.parameters.map do |parameter|
        ty = parameter.type
        ty ? concat("#{parameter.name} :: ", declared_type_doc(parameter.name, ty)) : text(parameter.name.to_s)
      end
      header = concat("lemma #{node.name}", parameters.empty? ? text("") : concat("(", join(parameters, ", "), ")"))
      contract = node.contract
      width = clause_width(contract)
      body = node.body
      unless body
        if contract.empty?
          return header
        end
        return concat(header, nest(hardline, lines_doc(contract, node.location.end_pos) { |clause| clause_doc(clause, width) }))
      end
      inner = lines_doc(contract + body, node.location.end_pos) do |member|
        clause?(member) ? clause_doc(member, width) : proof_doc(member)
      end
      body_with_end(header, inner)
    end

    # `| premises ⟹ means(n, t)` of a least predicate, and `| premises ⟹ means(n) = t` of a least function, which
    # breaks its lines after the operators of the premises
    private def rule_doc(node)
      conclusion = spec_doc(node.conclusion, ::Roupe::Formatter::SPEC_QUANTIFIER)
      value = node.value
      if value
        conclusion = concat(spec_doc(node.conclusion, ::Roupe::Formatter::SPEC_SUM), " = ", spec_doc(value, ::Roupe::Formatter::SPEC_SUM))
      end
      premises = node.premises
      unless premises
        return concat("| ", conclusion)
      end
      group(concat("| ", nest(concat(spec_doc(premises, ::Roupe::Formatter::SPEC_QUANTIFIER), " ⟹", line, conclusion))))
    end

    # A statement of the proof of a lemma
    private def proof_doc(node)
      if node.is_a?(::Roupe::AST::ProofIfNode)
        return concat(proof_branches_doc(node, "if"), hardline, "end")
      end
      if node.is_a?(::Roupe::AST::ProofLetNode)
        return concat("let #{node.name} = ", spec_doc(node.value, ::Roupe::Formatter::SPEC_SUM))
      end
      statement_doc(node)
    end

    # `if φ` or `elsif φ` with the statements of its case, and those of the other cases, before `end`
    private def proof_branches_doc(node, keyword)
      else_body = node.else_body
      then_limit = else_body.empty? ? node.location.end_pos : else_body[0].location.start_pos
      first_then = node.then_body[0]
      comment = header_comment(node.location.start_line, first_then ? first_then.location.start_pos : then_limit)
      parts = [concat("#{keyword} ", spec_doc(node.condition, ::Roupe::Formatter::SPEC_QUANTIFIER), comment)]
      then_doc = lines_doc(node.then_body, then_limit) { |statement| proof_doc(statement) }
      unless empty?(then_doc)
        parts << nest(hardline, then_doc)
      end
      first = else_body[0]
      if first.is_a?(::Roupe::AST::ProofIfNode) && else_body.size == 1 && first.location.text.start_with?("elsif")
        parts << hardline
        parts << proof_branches_doc(first, "elsif")
      elsif first
        parts << hardline
        parts << text("else")
        parts << nest(hardline, lines_doc(else_body, node.location.end_pos) { |statement| proof_doc(statement) })
      end
      concat(*parts)
    end

    private def parameters_empty?(node)
      node.requireds.empty? && node.optionals.empty? && node.rest.nil? && node.keywords.empty? &&
        node.keyword_rest.nil? && node.block.nil?
    end

    # The parameters of `kind` (`:def`, `:lambda`, or `:block`)
    private def parameters_doc(node, kind)
      parameters = node.requireds + node.optionals
      if node.rest
        parameters << node.rest
      end
      parameters.concat(node.keywords)
      if node.keyword_rest
        parameters << node.keyword_rest
      end
      if node.block
        parameters << node.block
      end

      if kind == :block
        join(parameters.map { |parameter| parameter_doc(parameter, true) }, ", ")
      else
        node_list("(", parameters, ")", node.location.end_pos) { |parameter| parameter_doc(parameter, false) }
      end
    end

    private def parameter_doc(parameter, block)
      case parameter
      when ::Roupe::AST::MultiTargetNode
        target_doc(parameter)
      when ::Roupe::AST::RequiredParameterNode
        concat(parameter.name.to_s, refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Roupe::AST::OptionalParameterNode
        concat(parameter.name.to_s, " = ", default_value_doc(parameter.value, block), refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Roupe::AST::RestParameterNode
        concat("*", parameter.name.to_s, parameter_type_doc(parameter.type, block))
      when ::Roupe::AST::RequiredKeywordParameterNode
        concat("#{parameter.name}:", refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Roupe::AST::OptionalKeywordParameterNode
        concat("#{parameter.name}: ", default_value_doc(parameter.value, block), refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Roupe::AST::KeywordRestParameterNode
        concat("**", parameter.name.to_s, parameter_type_doc(parameter.type, block))
      when ::Roupe::AST::BlockParameterNode
        prefix = parameter.escaping ? "escaping " : ""
        concat("#{prefix}&", parameter.name.to_s, parameter_type_doc(parameter.type, block))
      else
        raise ::ArgumentError.new("unexpected parameter: #{parameter.class}")
      end
    end

    private def parameter_type_doc(ty, block)
      ty ? concat(" :: ", type_doc(ty, block)) : text("")
    end

    # The type of the parameter `name` of a method or a lambda, whose refinement is `T where φ`
    private def refined_parameter_type_doc(name, ty, block)
      ty && !block ? concat(" :: ", declared_type_doc(name, ty)) : parameter_type_doc(ty, block)
    end

    # A default value of a block parameter must not have `|`
    private def default_value_doc(value, block)
      expression(value, block ? ::Roupe::Formatter::BITAND : ::Roupe::Formatter::ASSIGNMENT)
    end

    private def data_doc(node)
      fields = node_list("(", node.fields, ")", node.fields_location.end_pos) do |field|
        value = field.value ? concat(" = ", default_value_doc(field.value, false)) : text("")
        concat(visibility_doc(field.visibility), field.name.to_s, value, " :: ", declared_type_doc(field.name, field.type))
      end
      header = concat(visibility_doc(node.visibility), "data ", node.name.to_s, type_parameters_doc(node.type_parameters), fields)
      header = concat(header, header_comment(node.fields_location.end_line, first_position(node.body, node.location.end_pos)))
      statements = statements_doc(node.body, node.location.end_pos)
      prefix = node.new_visibility == :private ? [text("private new")] : []
      inner = empty?(statements) ? prefix : prefix + [statements]
      body_with_end(header, inner.empty? ? concat : join(inner, hardline))
    end

    private def type_parameters_doc(parameters)
      if parameters.empty?
        return text("")
      end
      docs = parameters.map do |parameter|
        variance = parameter.variance ? "#{parameter.variance} " : ""
        bound = parameter.upper_bound ? concat(" < ", type_doc(parameter.upper_bound, false)) : text("")
        concat(variance, parameter.name.to_s, bound)
      end
      concat("⟨", join(docs, ", "), "⟩")
    end

    # --- Types

    # A function, a union, or a difference in a union needs parentheses
    private def union_member_docs(union)
      union.types.map do |member|
        doc = type_doc(member, false)
        member.is_a?(::Roupe::AST::Types::Function) || member.is_a?(::Roupe::AST::Types::Union) || member.is_a?(::Roupe::AST::Types::Difference) ? concat("(", doc, ")") : doc
      end
    end

    # A union and a function in a difference are in parentheses, and so is a difference that is taken away
    private def difference_operand_doc(ty, removed)
      doc = type_doc(ty, false)
      grouped = ty.is_a?(::Roupe::AST::Types::Union) || ty.is_a?(::Roupe::AST::Types::Function) ||
                (removed && ty.is_a?(::Roupe::AST::Types::Difference))
      grouped ? concat("(", doc, ")") : doc
    end

    # The type of an instance variable or a field `name`, whose refinement is `T where φ`
    private def declared_type_doc(name, ty)
      if ty.is_a?(::Roupe::AST::Types::Refinement) && ty.name == name
        return concat(type_doc(ty.type, false), " where ", spec_doc(ty.formula, ::Roupe::Formatter::SPEC_QUANTIFIER))
      end
      type_doc(ty, false)
    end

    # With `no_union`, a union needs parentheses, as in block parameters
    private def type_doc(ty, no_union)
      case ty
      when ::Roupe::AST::Types::Name
        arguments = ty.arguments.empty? ? text("") : concat("⟨", join(ty.arguments.map { |argument| type_doc(argument, false) }, ", "), "⟩")
        ownership = ty.ownership ? "#{ty.ownership} " : ""
        concat(ownership, ty.absolute ? "::" : "", ty.path.join("::"), arguments)
      when ::Roupe::AST::Types::Optional
        inner = ty.type
        doc = type_doc(inner, false)
        if inner.is_a?(::Roupe::AST::Types::Union) || inner.is_a?(::Roupe::AST::Types::Function) || inner.is_a?(::Roupe::AST::Types::Difference)
          doc = concat("(", doc, ")")
        end
        concat(doc, "?")
      when ::Roupe::AST::Types::Union
        doc = join(union_member_docs(ty), " | ")
        no_union ? concat("(", doc, ")") : doc
      when ::Roupe::AST::Types::Difference
        concat(difference_operand_doc(ty.type, false), " ∖ ", difference_operand_doc(ty.removed, true))
      when ::Roupe::AST::Types::Tuple
        concat("[", join(ty.types.map { |member| type_doc(member, false) }, ", "), "]")
      when ::Roupe::AST::Types::Record
        fields = ty.fields.map { |field| concat("#{field.name}: ", type_doc(field.type, false)) }
        fields.empty? ? text("{}") : concat("{ ", join(fields, ", "), " }")
      when ::Roupe::AST::Types::Refinement
        concat("{ #{ty.name} :: ", type_doc(ty.type, false), " where ", spec_doc(ty.formula, ::Roupe::Formatter::SPEC_QUANTIFIER), " }")
      when ::Roupe::AST::Types::Function
        self_type = ty.self_type ? concat(" [self: ", type_doc(ty.self_type, false), "]") : text("")
        raises_doc = ty.raises.empty? ? text("") : concat(" raises ", join(ty.raises.map { |exception| type_doc(exception, false) }, " | "))
        concat(
          "λ(", join(ty.parameters.map { |parameter| type_doc(parameter, false) }, ", "), ")", self_type, " → ",
          type_doc(ty.return_type, no_union), raises_doc
        )
      when ::Roupe::AST::Types::Literal
        value = ty.value
        value.is_a?(::Integer) ? text(value.to_s) : text(value.inspect)
      when ::Roupe::AST::Types::Bool then text("bool")
      when ::Roupe::AST::Types::Void then text("void")
      when ::Roupe::AST::Types::Unknown then text("unknown")
      when ::Roupe::AST::Types::Nil then text("nil")
      when ::Roupe::AST::Types::Self then text("self")
      when ::Roupe::AST::Types::Instance then text("instance")
      else
        raise ::ArgumentError.new("unexpected type: #{ty.class}")
      end
    end
  end
end
