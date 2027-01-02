# shareable_constant_value: literal

module Parfe
  # Prints a syntax tree as Parfe source in one canonical layout.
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
    }.freeze

    UNARY_OPERATORS = { :-@ => "-".freeze, :+@ => "+".freeze, :! => "!".freeze, :~ => "~".freeze }.freeze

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
    SPEC_PRIMARY = 11

    SPEC_ARITHMETIC = {
      :+ => 7, :- => 7, :"∪" => 7,
      :* => 8, :/ => 8, :% => 8, :"∩" => 8
    }.freeze

    # A symbol that the lexer reads without quotes
    PLAIN_SYMBOL = /\A(?:#{::Parfe::Lexer::SYMBOL.source}|#{::Parfe::Lexer::OPERATOR_SYMBOL.source})\z/

    # The calls without parentheses at the start of a statement: `puts x`, `attr_reader :name`
    COMMAND_METHODS = [
      :puts, :print, :p, :pp, :warn, :raise, :require, :require_relative, :attr_reader, :attr_writer,
      :attr_accessor, :extend, :private_constant
    ].freeze

    def self.modifier_body?(node)
      case node
      when ::Parfe::AST::CallNode, ::Parfe::AST::YieldNode, ::Parfe::AST::SuperNode, ::Parfe::AST::ReturnNode,
        ::Parfe::AST::BreakNode, ::Parfe::AST::NextNode, ::Parfe::AST::LocalVariableWriteNode,
        ::Parfe::AST::InstanceVariableWriteNode, ::Parfe::AST::OperatorWriteNode, ::Parfe::AST::NewNode,
        ::Parfe::AST::AssertNode, ::Parfe::AST::CheckNode then true
      else false
      end
    end

    def self.command_unsafe?(node)
      case node
      when ::Parfe::AST::HashNode, ::Parfe::AST::IfNode, ::Parfe::AST::UnlessNode, ::Parfe::AST::WhileNode,
        ::Parfe::AST::UntilNode, ::Parfe::AST::CaseNode, ::Parfe::AST::BeginNode, ::Parfe::AST::SuperNode,
        ::Parfe::AST::ParenthesesNode, ::Parfe::AST::DefNode, ::Parfe::AST::ReturnNode, ::Parfe::AST::BreakNode,
        ::Parfe::AST::NextNode, ::Parfe::AST::MultiWriteNode then true
      else false
      end
    end

    def self.format(parsed)
      ::Parfe::Formatter.new(parsed.comments).layout(parsed.program)
    end

    def initialize(comments)
      @comments = (comments.sort_by { |comment| comment.start_pos }).freeze
      @next_comment = 0
      # While positive, blocks are printed with `{ }`, because `do` would belong to an enclosing call or `while`
      @brace_only = 0
    end

    def layout(program)
      doc = statements_doc(program.statements, program.location.end_pos)
      output = ::Parfe::Formatter::Doc::Renderer.new(::Parfe::Formatter::WIDTH).render(doc)
      output.empty? ? "".freeze : output + "\n".freeze
    end

    # --- Documents

    private def text(string)
      ::Parfe::Formatter::Doc.text(string)
    end

    private def concat(*parts)
      concatenated(parts)
    end

    # The parts one after another, with the strings as texts
    private def concatenated(parts)
      ::Parfe::Formatter::Doc.concat(parts.map { |part| part.is_a?(::String) ? text(part) : part })
    end

    private def line
      ::Parfe::Formatter::Doc.line
    end

    private def softline
      ::Parfe::Formatter::Doc.softline
    end

    private def hardline
      ::Parfe::Formatter::Doc.hardline
    end

    private def nest(*parts)
      ::Parfe::Formatter::Doc.nest(concatenated(parts))
    end

    private def group(*parts)
      ::Parfe::Formatter::Doc.group(concatenated(parts))
    end

    private def choice(flat, broken)
      ::Parfe::Formatter::Doc.choice(flat, broken)
    end

    private def join(docs, separator)
      ::Parfe::Formatter::Doc.join(docs, separator.is_a?(::String) ? text(separator) : separator)
    end

    private def empty?(doc)
      doc.is_a?(::Parfe::Formatter::Doc::Concat) && doc.parts.empty?
    end

    # `(a, b)` that breaks into one element per line
    private def list(opening, docs, closing)
      if docs.empty?
        return text(opening + closing)
      end
      group(opening, nest(softline, join(docs, concat(",".freeze, line))), softline, closing)
    end

    # `(a, b)` of the nodes, which breaks into one element per line, with the comments between them
    private def node_list(opening, nodes, closing, limit, &blk); nodes.freeze


      if nodes.empty?
        return text(opening + closing)
      end
      group(opening, nest(softline, elements_doc(nodes, limit) { |node| yield(node) }), softline, closing)
    end

    # The nodes separated by `,` and a line. The comment at the end of the line of an element stays after it, and the
    # other comments before `limit` are on their own lines.
    private def elements_doc(nodes, limit, &blk); nodes.freeze


      parts = ::Array.new()
      previous = nil
      nodes.each do |node|
        element_before(parts, previous, node)
        parts << yield(node)
        previous = node
      end
      elements_end(parts, previous, limit)
    end

    # Appends to `parts` what comes before an element of a list after `previous`: `,` after `previous`, with the
    # comment at the end of its line, a line, and the other comments before the element on their own lines
    private def element_before(parts, previous, node)

      comments = comments_before(node.location.start_pos)
      if previous
        parts << text(",".freeze)
        comments = trailing_comment(parts, previous, comments)
        parts << line
      end
      comments.each do |comment|
        parts << comment_doc(comment)
        parts << hardline
      end
    end

    # The elements of a list in `parts`, with the comments after the last one, `previous`, before `limit`
    private def elements_end(parts, previous, limit)

      comments = comments_before(limit)
      if previous
        comments = trailing_comment(parts, previous, comments)
      end
      comments.each do |comment|
        parts << hardline
        parts << comment_doc(comment)
      end
      concat(*parts)
    end

    # Appends the first of the comments where it is on the line where the node ends, and returns the others
    private def trailing_comment(parts, node, comments); comments.freeze

      first_comment = comments.first
      unless first_comment && first_comment.start_line == node.location.end_line
        return (comments).freeze
      end
      parts << text(" ".freeze)
      parts << comment_doc(first_comment)
      (comments.drop(1)).freeze
    end

    private def parenthesize(doc, precedence, min)
      precedence < min ? concat("(".freeze, doc, ")".freeze) : doc
    end

    # --- Comments

    private def next_comment
      @comments[@next_comment]
    end

    # A comment ends its line: it breaks every group around it, but its width does not break the code before it
    private def comment_doc(comment)
      ::Parfe::Formatter::Doc::Text.new(text: comment.text, hard: true)
    end

    private def comments_before(pos)

      comments = ::Array.new()
      while @next_comment < @comments.size

        comment = @comments.fetch(@next_comment)
        unless comment.start_pos < pos
          break
        end
        comments << comment
        @next_comment += 1
      end
      (comments).freeze
    end

    # Adds the comments before `pos` to `items`, and returns the last line of what has been added
    private def take_comments_before(items, pos, line)

      last_line = line
      while @next_comment < @comments.size

        comment = @comments.fetch(@next_comment)
        unless comment.start_pos < pos
          break
        end
        @next_comment += 1
        items << [comment_doc(comment), !last_line.nil? && comment.start_line > last_line + 1].freeze
        last_line = comment.end_line
      end
      last_line
    end

    # Appends the comments inside the statement, and the ones after it on its last line before `limit`
    private def with_trailing_comments(doc, location, limit)

      parts = [doc].freeze.dup
      last_line = location.end_line
      while @next_comment < @comments.size

        comment = @comments.fetch(@next_comment)
        unless comment.start_pos < location.end_pos || (comment.start_line == location.end_line && comment.start_pos < limit)
          break
        end
        @next_comment += 1
        if parts.size == 1
          parts << text(" ".freeze)
        else
          parts << hardline
        end
        parts << comment_doc(comment)
        if comment.end_line > last_line
          last_line = comment.end_line
        end
      end
      [concat(*parts), last_line].freeze
    end

    # --- Statements

    # The statements one per line, with the comments before `limit`
    private def statements_doc(statements, limit)


      lines_doc(statements.body, limit) { |statement| statement_doc(statement) }
    end

    # The clauses of a contract and the statements, one per line in `items` after `last_line`, with the keywords of
    # the clauses padded to `width`, and with the comments before `limit`
    private def contract_lines(items, nodes, width, last_line, limit); nodes.freeze


      lines_into(items, nodes, last_line, limit) { |node| clause?(node) ? clause_doc(node, width) : statement_doc(node) }
    end

    # The nodes one per line, with the comments before `limit`
    private def lines_doc(nodes, limit, &blk); nodes.freeze


      items = ::Array.new()
      last_line = lines_into(items, nodes, nil, limit) { |node| yield(node) }
      lines_end(items, limit, last_line)
    end

    # Adds the nodes to `items`, one per line after `last_line`, with the comments before them and in them, and the
    # ones after them on their last lines before `limit`, and returns the last line of what has been added
    private def lines_into(items, nodes, last_line, limit, &blk); nodes.freeze


      line = last_line
      nodes.each do |node|
        line = take_comments_before(items, node.location.start_pos, line)
        blank = !line.nil? && node.location.start_line > line + 1
        doc, trailing_line = with_trailing_comments(yield(node), node.location, limit)
        line = [trailing_line, heredoc_end_line(node)].freeze.compact.max
        items << [doc, blank].freeze
      end
      line
    end

    # The lines of `items`, with the comments before `limit`, and a blank line where one is between them
    private def lines_end(items, limit, last_line)

      take_comments_before(items, limit, last_line)
      parts = ::Array.new()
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
      when ::Parfe::AST::StringNode, ::Parfe::AST::InterpolatedStringNode
        body = node.heredoc_location
        body ? body.end_line : nil
      when ::Array
        node.filter_map { |element| heredoc_end_line(element) }.max
      when ::Parfe::Location
        nil
      when ::Data
        node.to_h.values.filter_map { |value| heredoc_end_line(value) }.max
      end
    end

    # A comment at the end of the line where a construct starts, before its body: `class Foo # comment`
    private def header_comment(start_line, limit)

      comment = next_comment
      unless comment && comment.start_line == start_line && comment.start_pos < limit
        return concat
      end
      @next_comment += 1
      concat(" ".freeze, comment_doc(comment))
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
        concat(header, hardline, "end".freeze)
      else
        concat(header, nest(hardline, body), hardline, "end".freeze)
      end
    end

    private def statement_doc(node)


      case node
      when ::Parfe::AST::CallNode
        command_call?(node) ? command_doc(node.name.to_s, node.arguments, node.location.end_pos) : expression(node, ::Parfe::Formatter::STATEMENT)
      when ::Parfe::AST::YieldNode
        if !node.arguments.empty? && command_argument_safe?(node.arguments[0]) && !contains_block?(node.arguments)
          command_doc("yield".freeze, node.arguments, node.location.end_pos)
        else
          expression(node, ::Parfe::Formatter::STATEMENT)
        end
      when ::Parfe::AST::IfNode
        first = node.statements.body[0]
        if node.subsequent.nil? && first && modifier_statement?(node.statements, node.location)
          flat = concat(statement_doc(first), " if ".freeze, condition(node.predicate))
          modifier_doc(flat, node.predicate, node.statements) { if_doc(node) }
        else
          if_doc(node)
        end
      when ::Parfe::AST::UnlessNode
        first = node.statements.body[0]
        if node.else_clause.nil? && first && modifier_statement?(node.statements, node.location)
          flat = concat(statement_doc(first), " unless ".freeze, condition(node.predicate))
          modifier_doc(flat, node.predicate, node.statements) { unless_doc(node) }
        else
          unless_doc(node)
        end
      when ::Parfe::AST::WhileNode
        first = node.statements.body[0]
        if node.contract.empty? && first && modifier_statement?(node.statements, node.location)
          flat = concat(statement_doc(first), " while ".freeze, condition(node.predicate))
          modifier_doc(flat, node.predicate, node.statements) { loop_doc("while".freeze, node) }
        else
          loop_doc("while".freeze, node)
        end
      when ::Parfe::AST::UntilNode
        first = node.statements.body[0]
        if node.contract.empty? && first && modifier_statement?(node.statements, node.location)
          flat = concat(statement_doc(first), " until ".freeze, condition(node.predicate))
          modifier_doc(flat, node.predicate, node.statements) { loop_doc("until".freeze, node) }
        else
          loop_doc("until".freeze, node)
        end
      when ::Parfe::AST::RescueModifierNode
        concat(statement_doc(node.expression), " rescue ".freeze, condition(node.rescue_expression))
      else
        expression(node, ::Parfe::Formatter::STATEMENT)
      end
    end

    # Whether the statements can be the body of a modifier, `x if c`: one statement, with no comment before the end of
    # the node
    private def modifier_statement?(statements, location)
      body = statements.body
      first = body[0]
      body.size == 1 && !first.nil? && ::Parfe::Formatter.modifier_body?(first) && !comment_before?(location.end_pos)
    end

    # `x if c`, `flat`, when it fits, and the block otherwise.
    #
    # When the condition assigns a local variable, the form stays as written: the body of a modifier comes before the
    # condition in the source, so moving it changes whether a name in the body is the variable or a method call.
    private def modifier_doc(flat, condition_node, statements, &blk)

      if assigns_local?(condition_node)
        return statements.location.start_pos < condition_node.location.start_pos ? flat : yield
      end
      choice(flat, yield)
    end

    private def assigns_local?(value)

      case value
      when ::Parfe::AST::LocalVariableWriteNode, ::Parfe::AST::MultiWriteNode
        true
      when ::Parfe::AST::OperatorWriteNode
        value.target.is_a?(::Parfe::AST::LocalVariableTargetNode)
      when ::Array
        value.any? { |element| assigns_local?(element) }
      when ::Parfe::Location
        false
      when ::Data
        value.to_h.values.any? { |element| assigns_local?(element) }
      else
        false
      end
    end

    private def comment_before?(pos)
      comment = next_comment
      !comment.nil? && comment.start_pos < pos
    end

    # A call without parentheses at the start of a statement: `puts x`, `attr_reader :name`
    private def command_call?(node)
      node.receiver.nil? && !node.arguments.empty? && node.block.nil? && node.type_arguments.empty? &&
        ::Parfe::Formatter::COMMAND_METHODS.include?(node.name) && command_argument_safe?(node.arguments[0]) &&
        !contains_block?(node.arguments)
    end

    private def command_doc(name, arguments, limit); arguments.freeze


      parts = ::Array.new()
      last = argument_parts(parts, arguments, nil)
      group(name, " ".freeze, nest(elements_end(parts, last, limit)))
    end

    # Whether the expression can start an argument after a space
    private def command_argument_safe?(node)

      if ::Parfe::Formatter.command_unsafe?(node)
        return false
      end
      case node
      when ::Parfe::AST::RangeNode
        !node.left.nil? && command_argument_safe?(node.left)
      when ::Parfe::AST::AndNode, ::Parfe::AST::OrNode
        command_argument_safe?(node.left)
      when ::Parfe::AST::AnnotationNode
        command_argument_safe?(node.expression)
      when ::Parfe::AST::KeywordHashNode
        true
      when ::Parfe::AST::CallNode
        node.receiver.nil? || ::Parfe::Formatter::UNARY_OPERATORS.key?(node.name) || command_argument_safe?(node.receiver)
      else
        true
      end
    end

    # Whether a block is in the nodes, which would need `{ }` if the call has no parentheses
    private def contains_block?(value)

      case value
      when ::Parfe::AST::BlockNode, ::Parfe::AST::LambdaNode, ::Parfe::AST::RactorNode
        true
      when ::Array
        value.any? { |element| contains_block?(element) }
      when ::Parfe::Location
        false
      when ::Data
        value.to_h.values.any? { |element| contains_block?(element) }
      else
        false
      end
    end

    # --- Expressions

    # The condition of `if`, `while`, and modifiers
    private def condition(node)


      expression(node, ::Parfe::Formatter::ASSIGNMENT)
    end

    private def argument_doc(node)


      case node
      when ::Parfe::AST::KeywordHashNode
        join(node.elements.map { |element| assoc_doc(element) }, ", ".freeze)
      when ::Parfe::AST::SplatNode
        concat("*".freeze, expression(node.expression, ::Parfe::Formatter::ASSIGNMENT))
      when ::Parfe::AST::BlockArgumentNode
        concat("&".freeze, expression(node.expression, ::Parfe::Formatter::ASSIGNMENT))
      else
        expression(node, ::Parfe::Formatter::ANNOTATION)
      end
    end

    # The arguments in `( )`, with the comments before `limit`
    private def arguments_doc(arguments, limit); arguments.freeze


      parts = ::Array.new()
      arguments_list(parts, argument_parts(parts, arguments, nil), limit)
    end

    # The arguments of the call in `( )`, with the block argument, and with the comments before `limit`
    private def call_arguments_doc(node, limit)


      parts = ::Array.new()
      last = argument_parts(parts, node.arguments, nil)
      block = node.block
      if block.is_a?(::Parfe::AST::BlockArgumentNode)
        last = argument_part(parts, last, block)
      end
      arguments_list(parts, last, limit)
    end

    # `( )` of the arguments in `parts`, the last of which is `last`, with the comments before `limit`
    private def arguments_list(parts, last, limit)

      unless last
        return text("()".freeze)
      end
      group("(".freeze, nest(softline, elements_end(parts, last, limit)), softline, ")".freeze)
    end

    # Appends the arguments to `parts` after `previous`, with the elements of a keyword hash as arguments, so that
    # each of them can have its own line, and returns the last one
    private def argument_parts(parts, arguments, previous); arguments.freeze


      last = previous
      arguments.each do |argument|
        if argument.is_a?(::Parfe::AST::KeywordHashNode)
          argument.elements.each { |element| last = argument_part(parts, last, element) }
        else
          last = argument_part(parts, last, argument)
        end
      end
      last
    end

    # Appends the argument to `parts` after `previous`, and returns it
    private def argument_part(parts, previous, node)


      element_before(parts, previous, node)
      parts << element_doc(node)
      node
    end

    private def element_doc(node)


      case node
      when ::Parfe::AST::AssocNode, ::Parfe::AST::AssocSplatNode
        assoc_doc(node)
      else
        argument_doc(node)
      end
    end

    # The end of the arguments: the block is not for them
    private def arguments_limit(node)
      block = node.block
      block.is_a?(::Parfe::AST::BlockNode) ? block.location.start_pos : node.location.end_pos
    end

    private def expression(node, min)


      case node
      when ::Parfe::AST::IntegerNode, ::Parfe::AST::FloatNode
        text(node.location.text)
      when ::Parfe::AST::StringNode
        if node.heredoc_location
          opening = node.location.text
          heredoc_body_doc(opening, heredoc_text(node, opening.include?("'".freeze)))
        else
          text(node.value.inspect)
        end
      when ::Parfe::AST::InterpolatedStringNode
        if node.heredoc_location
          heredoc_doc(node.location.text, node.parts)
        else
          concat("\"".freeze, *node.parts.map { |part| interpolated_part(part) }, "\"".freeze)
        end
      when ::Parfe::AST::SymbolNode
        symbol_doc(node.value)
      when ::Parfe::AST::InterpolatedSymbolNode
        concat(":\"".freeze, *node.parts.map { |part| interpolated_part(part) }, "\"".freeze)
      when ::Parfe::AST::RegularExpressionNode
        plain_regexp_doc(node.source, node.options)
      when ::Parfe::AST::InterpolatedRegularExpressionNode
        regexp_doc(node.parts, node.options)
      when ::Parfe::AST::ArrayNode
        node_list("[".freeze, node.elements, "]".freeze, node.location.end_pos) { |element| argument_doc(element) }
      when ::Parfe::AST::HashNode
        if node.elements.empty?
          text("{}".freeze)
        else
          elements = elements_doc(node.elements, node.location.end_pos) { |element| assoc_doc(element) }
          group("{".freeze, nest(line, elements), line, "}".freeze)
        end
      when ::Parfe::AST::RangeNode
        operator = node.exclude_end ? "...".freeze : "..".freeze
        left = node.left ? expression(node.left, ::Parfe::Formatter::OR) : text("".freeze)
        right = node.right ? expression(node.right, ::Parfe::Formatter::OR) : text("".freeze)
        parenthesize(concat(left, operator, right), ::Parfe::Formatter::RANGE, min)
      when ::Parfe::AST::LambdaNode
        parameters = node.parameters ? parameters_doc(node.parameters, :lambda) : text("".freeze)
        concat("->".freeze, parameters, block_body_doc(node.body, node.location, true, concat))
      when ::Parfe::AST::NilNode then text("nil".freeze)
      when ::Parfe::AST::TrueNode then text("true".freeze)
      when ::Parfe::AST::FalseNode then text("false".freeze)
      when ::Parfe::AST::SelfNode then text("self".freeze)
      when ::Parfe::AST::LocalVariableReadNode, ::Parfe::AST::InstanceVariableReadNode, ::Parfe::AST::ConstantReadNode
        text(node.name.to_s)
      when ::Parfe::AST::ConstantPathNode
        concat(node.parent ? expression(node.parent, ::Parfe::Formatter::PRIMARY) : text("".freeze), "::".freeze, node.name.to_s)
      when ::Parfe::AST::LocalVariableWriteNode, ::Parfe::AST::InstanceVariableWriteNode, ::Parfe::AST::ConstantWriteNode
        assignment(text(node.name.to_s), "=".freeze, node.value, min)
      when ::Parfe::AST::OperatorWriteNode
        assignment(target_doc(node.target), "#{node.operator}=", node.value, min)
      when ::Parfe::AST::MultiWriteNode
        rest = node.rest
        targets = targets_doc(target_docs(node.lefts), rest ? target_doc(rest) : nil, target_docs(node.rights))
        doc = concat(targets, " = ".freeze, expression(node.value, ::Parfe::Formatter::RESCUE))
        parenthesize(doc, ::Parfe::Formatter::STATEMENT, min)
      when ::Parfe::AST::LocalVariableDeclarationNode
        target_node = node.target
        target =
          if target_node.is_a?(::Parfe::AST::MultiTargetNode)
            rest = target_node.rest
            targets_doc(target_docs(target_node.lefts), rest ? target_doc(rest) : nil, target_docs(target_node.rights))
          else
            target_doc(target_node)
          end
        concat("#{node.kind} ", target, " = ".freeze, expression(node.value, ::Parfe::Formatter::RESCUE))
      when ::Parfe::AST::InstanceVariableDeclarationNode
        concat("#{node.untracked ? "untracked ".freeze : "".freeze}#{node.kind} #{node.name} :: ", declared_type_doc(node.name, node.type))
      when ::Parfe::AST::ModelNode
        concat("model #{node.name} :: ", type_doc(node.type, false))
      when ::Parfe::AST::ModelValueNode
        member = node.member
        text("model #{node.name} = #{node.variable}#{member ? "->#{member}" : "".freeze}")
      when ::Parfe::AST::MeasureNode
        parameters = node.parameters.map { |parameter| concat("#{parameter.name} :: ", declared_type_doc(parameter.name, parameter.type)) }
        rules = node.rules
        if rules
          listed = parameters.empty? ? text("".freeze) : concat("(".freeze, join(parameters, ", ".freeze), ")".freeze)
          header =
            if rules.fetch(0).value
              concat("least function #{node.name}", listed, " → ".freeze, type_doc(node.return_type, false))
            else
              concat("least predicate #{node.name}", listed)
            end
          rules_doc = lines_doc(rules, node.location.end_pos) do |rule|
            unless rule.is_a?(::Parfe::AST::RuleNode)
              raise "a rule of a least predicate or function is a RuleNode".freeze
            end
            rule_doc(rule)
          end
          return concat(header, nest(hardline, rules_doc))
        end
        header = concat(
          "measure #{node.name}", parameters.empty? ? text("".freeze) : concat("(".freeze, join(parameters, ", ".freeze), ")".freeze), " → ".freeze,
          type_doc(node.return_type, false), " ≜".freeze
        )
        body = node.body
        unless body
          raise "a measure without rules has a body".freeze
        end
        measure_doc = group(header, nest(line, spec_doc(body, ::Parfe::Formatter::SPEC_QUANTIFIER)))
        decreasing = node.decreases
        if decreasing
          measure_doc = concat(measure_doc, nest(hardline, clause_doc(decreasing, 0)))
        end
        measure_doc
      when ::Parfe::AST::ConstantDeclarationNode
        concat("#{node.name} :: ", type_doc(node.type, false))
      when ::Parfe::AST::CallNode
        call_doc(node, min)
      when ::Parfe::AST::SplatNode
        concat("*".freeze, expression(node.expression, ::Parfe::Formatter::ASSIGNMENT))
      when ::Parfe::AST::YieldNode
        node.arguments.empty? ? text("yield".freeze) : concat("yield".freeze, arguments_doc(node.arguments, node.location.end_pos))
      when ::Parfe::AST::SuperNode
        concat("super".freeze, super_arguments_doc(node), node.block.is_a?(::Parfe::AST::BlockNode) ? block_doc(node.block) : text("".freeze))
      when ::Parfe::AST::NewNode
        new_doc(node)
      when ::Parfe::AST::AnnotationNode
        doc = concat(expression(node.expression, ::Parfe::Formatter::TERNARY), " :: ".freeze, type_doc(node.type, false))
        parenthesize(doc, ::Parfe::Formatter::ANNOTATION, min)
      when ::Parfe::AST::AndNode
        left = expression(node.left, ::Parfe::Formatter::AND)
        binary_doc(left, "&&".freeze, expression(node.right, ::Parfe::Formatter::AND + 1), ::Parfe::Formatter::AND, min)
      when ::Parfe::AST::OrNode
        left = expression(node.left, ::Parfe::Formatter::OR)
        binary_doc(left, "||".freeze, expression(node.right, ::Parfe::Formatter::OR + 1), ::Parfe::Formatter::OR, min)
      when ::Parfe::AST::ParenthesesNode
        body = node.body
        if body.nil?
          text("()".freeze)
        else
          concat("(".freeze, join(body.body.map { |statement| statement_doc(statement) }, "; ".freeze), ")".freeze)
        end
      when ::Parfe::AST::IfNode
        if_expression(node, min)
      when ::Parfe::AST::UnlessNode
        unless_doc(node)
      when ::Parfe::AST::WhileNode
        loop_doc("while".freeze, node)
      when ::Parfe::AST::UntilNode
        loop_doc("until".freeze, node)
      when ::Parfe::AST::CaseNode
        case_doc(node)
      when ::Parfe::AST::BeginNode
        begin_doc(text("begin".freeze), node, node.location.end_pos, node.location.start_line)
      when ::Parfe::AST::ReturnNode, ::Parfe::AST::BreakNode, ::Parfe::AST::NextNode
        keyword =
          case node
          when ::Parfe::AST::ReturnNode then "return".freeze
          when ::Parfe::AST::BreakNode then "break".freeze
          else "next".freeze
          end
        value = node.value
        doc = value ? concat(keyword, " ".freeze, jump_value(value)) : text(keyword)
        parenthesize(doc, ::Parfe::Formatter::STATEMENT, min)
      when ::Parfe::AST::RescueModifierNode
        doc = concat(expression(node.expression, ::Parfe::Formatter::ANNOTATION), " rescue ".freeze, condition(node.rescue_expression))
        parenthesize(doc, ::Parfe::Formatter::RESCUE, min)
      when ::Parfe::AST::RactorNode
        variables = node.variables.map { |variable| variable.name.to_s }.join(", ".freeze)
        concat("ractor [".freeze, variables, "]".freeze, block_body_doc(node.body, node.location, true, concat))
      when ::Parfe::AST::InvariantNode
        clause_doc(node, 0)
      when ::Parfe::AST::ConstraintNode
        concat("constraint ".freeze, spec_doc(node.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      when ::Parfe::AST::AssertNode
        proved_doc("assert ".freeze, node)
      when ::Parfe::AST::LemmaNode
        lemma_doc(node)
      when ::Parfe::AST::CheckNode
        concat("check! ".freeze, spec_doc(node.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      else
        declaration_doc(node)
      end
    end

    private def interpolated_part(part)


      case part
      when ::Parfe::AST::StringNode
        text(part.value.inspect[1..-2] || "".freeze)
      when ::Parfe::AST::EmbeddedStatementsNode
        statements = part.statements
        body = statements ? join(statements.body.map { |statement| expression(statement, ::Parfe::Formatter::STATEMENT) }, "; ".freeze) : text("".freeze)
        concat("\#{".freeze, body, "}".freeze)
      else
        raise ::ArgumentError.new("unexpected part: #{part.class}")
      end
    end

    # `<<~EOS`, or `<<~'EOS'` without escapes and interpolation, with the parts of the body
    private def heredoc_doc(opening, parts); parts.freeze


      raw = opening.include?("'".freeze)
      body = "".freeze.dup
      parts.each do |part|
        case part
        when ::Parfe::AST::StringNode
          body << heredoc_text(part, raw)
        when ::Parfe::AST::EmbeddedStatementsNode
          body << ::Parfe::Formatter::Doc::Renderer.new(::Float::INFINITY).render(interpolated_part(part))
        else
          raise ::ArgumentError.new("unexpected part: #{part.class}")
        end
      end
      heredoc_body_doc(opening, body)
    end

    # The characters of a string of a heredoc, with the escapes of a string where it is not `raw`
    private def heredoc_text(part, raw)
      raw ? part.value.dup : heredoc_escape(part.value)
    end

    # The heredoc of `opening` with the lines of the body. A line that would be read as indentation or as the end of
    # the body starts with an escape.
    private def heredoc_body_doc(opening, body)
      found = opening.match(/[A-Za-z_][A-Za-z0-9_]*/)
      identifier = (found && found[0]) || "".freeze
      raw = opening.include?("'".freeze)
      lines = body.split("\n".freeze, -1)
      if lines.last == "".freeze
        lines.pop
      end
      unless raw
        lines = lines.map { |line| line.strip == identifier ? "\\u{#{line[0]&.ord&.to_s(16)}}#{line[1..]}" : line }
        written = lines.reject { |line| line.match?(/\A[ \t]*\z/) }
        if !written.empty? && written.all? { |line| line.start_with?(" ".freeze) }
          index = lines.index(written[0]) || 0
          lines[index] = "\\s#{lines[index][1..]}"
        end
      end
      ::Parfe::Formatter::Doc.heredoc(raw ? "<<~'#{identifier}'" : "<<~#{identifier}", identifier, lines)
    end

    # The characters of a line of a heredoc, with the escapes of a string, but `"`
    private def heredoc_escape(value)
      value.split("\n".freeze, -1).map do |segment|
        (segment.inspect[1..-2] || "".freeze).gsub(/\\(.)/m) { |escape| escape == "\\\"".freeze ? "\"".freeze : escape }
      end.join("\n".freeze)
    end

    # `/source/options`, or `%r{source}options` when the source has `/`
    private def regexp_doc(parts, options); parts.freeze


      slash = parts.any? { |part| part.is_a?(::Parfe::AST::StringNode) && part.value.match?(%r{(?<!\\)/}) }
      opening, closing = slash ? ["%r{".freeze, "}".freeze].freeze : ["/".freeze, "/".freeze].freeze
      body = parts.map do |part|
        if part.is_a?(::Parfe::AST::StringNode)
          text(part.value)
        else
          interpolated_part(part)
        end
      end
      concat(opening, *body, closing, options)
    end

    # `/source/options` of a regular expression without interpolation, or `%r{source}options` when the source has `/`
    private def plain_regexp_doc(source, options)
      opening, closing = source.match?(%r{(?<!\\)/}) ? ["%r{".freeze, "}".freeze].freeze : ["/".freeze, "/".freeze].freeze
      concat(opening, text(source), closing, options)
    end

    # `:name`, or `:"a b"` of a symbol that is not a name
    private def symbol_doc(value)
      plain = value.inspect
      plain.match?(::Parfe::Formatter::PLAIN_SYMBOL) ? text(plain) : text(":#{value.to_s.inspect}")
    end

    # `a: 1`, `"a b": 1`, `"a" => 1`, `**h`
    private def assoc_doc(node)


      case node
      when ::Parfe::AST::AssocSplatNode
        concat("**".freeze, expression(node.value, ::Parfe::Formatter::ASSIGNMENT))
      when ::Parfe::AST::AssocNode
        value = expression(node.value, ::Parfe::Formatter::ANNOTATION)
        key = node.key
        case key
        when ::Parfe::AST::SymbolNode
          name = key.value.to_s
          if name.match?(/\A[A-Za-z_][A-Za-z0-9_]*[?!]?\z/)
            concat(name, ": ".freeze, value)
          else
            concat(name.inspect, ": ".freeze, value)
          end
        when ::Parfe::AST::InterpolatedSymbolNode
          concat("\"".freeze, *key.parts.map { |part| interpolated_part(part) }, "\": ".freeze, value)
        else
          concat(expression(key, ::Parfe::Formatter::ASSIGNMENT), " => ".freeze, value)
        end
      else
        raise ::ArgumentError.new("unexpected element: #{node.class}")
      end
    end

    private def assignment(target, operator, value, min)


      doc = concat(target, " #{operator} ", expression(value, ::Parfe::Formatter::RESCUE))
      parenthesize(doc, ::Parfe::Formatter::ASSIGNMENT, min)
    end

    # `left op right` of the documents of the operands
    private def binary_doc(left, operator, right, precedence, min)
      parenthesize(concat(left, " #{operator} ", right), precedence, min)
    end

    private def target_doc(node)


      case node
      when ::Parfe::AST::LocalVariableTargetNode, ::Parfe::AST::InstanceVariableTargetNode, ::Parfe::AST::RequiredParameterNode
        text(node.name.to_s)
      when ::Parfe::AST::CallTargetNode
        concat(expression(node.receiver, ::Parfe::Formatter::PRIMARY), node.safe_navigation ? "&.".freeze : ".".freeze, node.name.to_s)
      when ::Parfe::AST::IndexTargetNode
        concat(expression(node.receiver, ::Parfe::Formatter::PRIMARY), "[".freeze, join(node.arguments.map { |argument| argument_doc(argument) }, ", ".freeze), "]".freeze)
      when ::Parfe::AST::MultiTargetNode
        rest = node.rest
        concat("(".freeze, targets_doc(target_docs(node.lefts), rest ? target_doc(rest) : nil, target_docs(node.rights)), ")".freeze)
      else
        raise ::ArgumentError.new("unexpected target: #{node.class}")
      end
    end

    private def target_docs(targets); targets.freeze


      targets.map { |target| target_doc(target) }
    end

    # `a, *b, c` of the targets before the rest, the rest, and the targets after it
    private def targets_doc(lefts, rest, rights)
      join(lefts + ((rest ? [concat("*".freeze, rest)].freeze : [].freeze).freeze) + rights, ", ".freeze)
    end

    private def call_doc(node, min)


      receiver = node.receiver
      name = node.name
      arguments = node.arguments
      plain = node.block.nil? && node.type_arguments.empty? && !node.safe_navigation

      if receiver && plain && arguments.size == 1 && ::Parfe::Formatter::BINARY_PRECEDENCE.key?(name)
        precedence = ::Parfe::Formatter::BINARY_PRECEDENCE[name] || 0
        if name == :**
          # Right associative, and `2 ** -1` needs no parentheses
          doc = concat(expression(receiver, precedence + 1), " ** ".freeze, expression(arguments[0], ::Parfe::Formatter::UNARY_MINUS))
          return parenthesize(doc, precedence, min)
        end
        left = expression(receiver, precedence)
        return binary_doc(left, name.to_s, expression(arguments.fetch(0), precedence + 1), precedence, min)
      end

      operator = ::Parfe::Formatter::UNARY_OPERATORS[name]
      if receiver && plain && arguments.empty? && operator
        precedence = name == :-@ ? ::Parfe::Formatter::UNARY_MINUS : ::Parfe::Formatter::UNARY
        operand = expression(receiver, precedence)
        # `-(2)` is not the literal `-2`, and `-(-x)` is not `--x`
        if name == :-@ && (receiver.is_a?(::Parfe::AST::IntegerNode) || receiver.is_a?(::Parfe::AST::FloatNode) || (receiver.is_a?(::Parfe::AST::CallNode) && receiver.name == :-@))
          operand = concat("(".freeze, operand, ")".freeze)
        end
        return parenthesize(concat(operator, operand), precedence, min)
      end

      if receiver && plain && name == :[]
        return concat(expression(receiver, ::Parfe::Formatter::PRIMARY), "[".freeze, join(arguments.map { |argument| argument_doc(argument) }, ", ".freeze), "]".freeze)
      end

      if receiver && plain && name == :[]= && arguments.size >= 2
        receiver_doc = expression(receiver, ::Parfe::Formatter::PRIMARY)
        index = ::Array.new()
        arguments.each_with_index do |argument, position|
          if position < arguments.size - 1
            index << argument_doc(argument)
          end
        end
        return assignment(concat(receiver_doc, "[".freeze, join(index, ", ".freeze), "]".freeze), "=".freeze, arguments.fetch(arguments.size - 1), min)
      end

      if receiver && plain && arguments.size == 1 && name.match?(/\A[A-Za-z_][A-Za-z0-9_]*=\z/)
        target = concat(expression(receiver, ::Parfe::Formatter::PRIMARY), node.safe_navigation ? "&.".freeze : ".".freeze, name.to_s.chomp("=".freeze))
        return assignment(target, "=".freeze, arguments[0], min)
      end

      parts = ::Array.new()
      if receiver
        parts << expression(receiver, ::Parfe::Formatter::PRIMARY)
        parts << text(node.safe_navigation ? "&.".freeze : ".".freeze)
      end
      parts << text(name.to_s)
      unless node.type_arguments.empty?
        parts << concat("⟨".freeze, join(node.type_arguments.map { |ty| type_doc(ty, false) }, ", ".freeze), "⟩".freeze)
      end

      block = node.block
      if !arguments.empty? || block.is_a?(::Parfe::AST::BlockArgumentNode)
        parts << call_arguments_doc(node, arguments_limit(node))
      elsif receiver.nil? && (name.match?(/\A[A-Z]/) || node.location.end_pos > node.name_location.end_pos)
        # `foo()` is not the variable `foo`, and `Integer()` is not the constant
        parts << text("()".freeze)
      end
      if block.is_a?(::Parfe::AST::BlockNode)
        parts << block_doc(block)
      end
      concat(*parts)
    end

    private def super_arguments_doc(node)


      node.arguments.empty? && !node.block.is_a?(::Parfe::AST::BlockArgumentNode) ? text("()".freeze) : call_arguments_doc(node, arguments_limit(node))
    end

    private def new_doc(node)


      parts = [text("new ".freeze), type_doc(node.type, false)].freeze.dup
      block = node.block
      if !node.arguments.empty? || block.is_a?(::Parfe::AST::BlockArgumentNode)
        parts << call_arguments_doc(node, arguments_limit(node))
      end
      if block.is_a?(::Parfe::AST::BlockNode)
        parts << block_doc(block)
      end
      concat(*parts)
    end

    private def block_doc(block)


      parameters = block.parameters ? concat(" |".freeze, parameters_doc(block.parameters, :block), "|".freeze) : concat
      block_body_doc(block.body, block.location, true, parameters)
    end

    # ` { body }` when it fits, and ` do ... end` otherwise. Without `do_allowed`, the body is always in `{ }`.
    private def block_body_doc(body, location, do_allowed, parameters)


      limit = location.end_pos
      if body.is_a?(::Parfe::AST::BeginNode)
        return begin_doc(concat(" do".freeze, parameters), body, limit, location.start_line)
      end
      comment = header_comment(location.start_line, first_position(body, limit))
      statements = statements_doc(body, limit)
      if empty?(statements) && empty?(comment)
        return empty?(parameters) ? text(" {}".freeze) : concat(" {".freeze, parameters, " }".freeze)
      end
      body_doc = empty?(statements) ? statements : nest(hardline, statements)
      broken =
        if do_allowed && @brace_only == 0
          concat(" do".freeze, parameters, comment, body_doc, hardline, "end".freeze)
        else
          concat(" {".freeze, parameters, comment, body_doc, hardline, "}".freeze)
        end
      unless empty?(comment)
        return broken
      end
      choice(concat(" {".freeze, parameters, " ".freeze, statements, " }".freeze), broken)
    end

    private def if_expression(node, min)


      ternary = ternary_doc(node, min)
      ternary ? choice(ternary, if_doc(node)) : if_doc(node)
    end

    # The value of `return`, `break`, or `next`: an `if` right after it would be its modifier, so a ternary that does not
    # fit in the line is `return (if … end)`
    private def jump_value(value)


      unless value.is_a?(::Parfe::AST::IfNode)
        return expression(value, ::Parfe::Formatter::ANNOTATION)
      end
      ternary = ternary_doc(value, ::Parfe::Formatter::ANNOTATION)
      block = concat("(".freeze, if_doc(value), ")".freeze)
      ternary ? choice(ternary, block) : block
    end

    # `c ? x : y`, where the branches are one expression each and the place takes it
    private def ternary_doc(node, min)


      subsequent = node.subsequent
      unless min <= ::Parfe::Formatter::TERNARY && subsequent.is_a?(::Parfe::AST::ElseNode) &&
          node.statements.body.size == 1 && subsequent.statements.body.size == 1 && !comment_before?(node.location.end_pos)
        return nil
      end
      then_node = node.statements.body[0]
      else_node = subsequent.statements.body[0]
      ternary = concat(
        expression(node.predicate, ::Parfe::Formatter::RANGE), " ? ".freeze,
        expression(then_node, ::Parfe::Formatter::ASSIGNMENT), " : ".freeze,
        expression(else_node, ::Parfe::Formatter::ASSIGNMENT)
      )
      parenthesize(ternary, ::Parfe::Formatter::TERNARY, min)
    end

    private def if_doc(node)


      first_subsequent = node.subsequent
      first_limit = first_subsequent ? first_subsequent.location.start_pos : node.location.end_pos
      parts = [concat("if ".freeze, condition(node.predicate), header_comment(node.location.start_line, first_position(node.statements, first_limit)))].freeze.dup
      if_branches(parts, node, node.location.end_pos)
      parts << hardline
      parts << text("end".freeze)
      concat(*parts)
    end

    # The body of `if` or `elsif`, and the branches after it, `elsif` and `else`, before `end` at `end_pos`
    private def if_branches(parts, node, end_pos)


      subsequent = node.subsequent
      append_body(parts, node.statements, subsequent ? subsequent.location.start_pos : end_pos)
      case subsequent
      when ::Parfe::AST::IfNode
        parts << hardline
        following = subsequent.subsequent
        elsif_limit = following ? following.location.start_pos : end_pos
        parts << concat("elsif ".freeze, condition(subsequent.predicate), header_comment(subsequent.location.start_line, first_position(subsequent.statements, elsif_limit)))
        if_branches(parts, subsequent, end_pos)
      when ::Parfe::AST::ElseNode
        append_clause(parts, "else".freeze, subsequent, end_pos)
      end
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
      parts = [concat("unless ".freeze, condition(node.predicate), header_comment(node.location.start_line, first_position(node.statements, first_limit)))].freeze.dup
      append_body(parts, node.statements, else_clause ? else_clause.location.start_pos : node.location.end_pos)
      if else_clause
        append_clause(parts, "else".freeze, else_clause, node.location.end_pos)
      end
      parts << hardline
      parts << text("end".freeze)
      concat(*parts)
    end

    private def loop_doc(keyword, node)


      @brace_only += 1
      condition_doc = condition(node.predicate)
      @brace_only -= 1
      first = node.contract[0]
      first_pos = first ? first.location.start_pos : first_position(node.statements, node.location.end_pos)
      comment = header_comment(node.location.start_line, first_pos)
      limit = node.location.end_pos
      width = clause_width(node.contract)
      items = ::Array.new()
      contract_end = contract_lines(items, node.contract, width, nil, limit)
      body_end = contract_lines(items, node.statements.body, width, contract_end, limit)
      body_with_end(concat(keyword, " ".freeze, condition_doc, comment), lines_end(items, limit, body_end))
    end

    private def case_doc(node)


      first = node.conditions[0]
      comment = header_comment(node.location.start_line, first ? first.location.start_pos : node.location.end_pos)
      subject = node.predicate
      parts = [concat(subject ? concat("case ".freeze, condition(subject)) : text("case".freeze), comment)].freeze.dup
      node.conditions.each_with_index do |clause, index|
        following = node.conditions[index + 1] || node.else_clause
        limit = following ? following.location.start_pos : node.location.end_pos
        conditions = join(clause.conditions.map { |condition| argument_doc(condition) }, ", ".freeze)
        comment = header_comment(clause.location.start_line, first_position(clause.statements, limit))
        body = statements_doc(clause.statements, limit)
        parts << hardline
        if empty?(body)
          parts << concat("when ".freeze, conditions, comment)
        elsif empty?(comment)
          parts << choice(concat("when ".freeze, conditions, " then ".freeze, body), concat("when ".freeze, conditions, nest(hardline, body)))
        else
          parts << concat("when ".freeze, conditions, comment, nest(hardline, body))
        end
      end
      if node.else_clause
        append_clause(parts, "else".freeze, node.else_clause, node.location.end_pos)
      end
      parts << hardline
      parts << text("end".freeze)
      concat(*parts)
    end

    # `header` and the body of `begin`, with `rescue`, `else`, and `ensure`, and `end`
    private def begin_doc(header, node, limit, start_line)


      statements_limit = begin_statements_limit(node, limit)
      comment = header_comment(start_line, first_position(node.statements, statements_limit))
      items = ::Array.new()
      last_line = contract_lines(items, node.statements.body, 0, nil, statements_limit)
      body_with_clauses(concat(header, comment), lines_end(items, statements_limit, last_line), node, limit)
    end

    # Where the statements of `begin` end: before its first clause, or at `limit`
    private def begin_statements_limit(node, limit)
      first_clause = node.rescue_clauses[0]
      else_clause = node.else_clause
      ensure_clause = node.ensure_clause
      if first_clause
        first_clause.location.start_pos
      elsif else_clause
        else_clause.location.start_pos
      elsif ensure_clause
        ensure_clause.location.start_pos
      else
        limit
      end
    end

    # `header`, the lines of the body of `begin`, its clauses `rescue`, `else`, and `ensure`, and `end`
    private def body_with_clauses(header, body, node, limit)


      parts = [header].freeze.dup
      unless empty?(body)
        parts << nest(hardline, body)
      end

      node.rescue_clauses.each_with_index do |clause, index|
        following = node.rescue_clauses[index + 1] || node.else_clause || node.ensure_clause
        clause_limit = following ? following.location.start_pos : limit
        head = [text("rescue".freeze)].freeze.dup
        unless clause.exceptions.empty?
          head << text(" ".freeze)
          head << join(clause.exceptions.map { |exception| argument_doc(exception) }, ", ".freeze)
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
        append_clause(parts, "else".freeze, node.else_clause, node.ensure_clause ? node.ensure_clause.location.start_pos : limit)
      end
      if node.ensure_clause
        append_clause(parts, "ensure".freeze, node.ensure_clause, limit)
      end
      parts << hardline
      parts << text("end".freeze)
      concat(*parts)
    end

    # --- Declarations

    private def declaration_doc(node)


      case node
      when ::Parfe::AST::DefNode
        def_doc(node)
      when ::Parfe::AST::ClassNode
        superclass = node.superclass ? concat(" < ".freeze, type_doc(node.superclass, false)) : text("".freeze)
        header = concat(visibility_doc(node.visibility), node.unchecked ? "unchecked class ".freeze : "class ".freeze, node.name.to_s, type_parameters_doc(node.type_parameters), superclass)
        declaration_body(header, node.body, node)
      when ::Parfe::AST::ModuleNode
        header = concat(visibility_doc(node.visibility), "module ".freeze, node.name.to_s, type_parameters_doc(node.type_parameters))
        declaration_body(header, node.body, node)
      when ::Parfe::AST::InterfaceNode
        header = concat(visibility_doc(node.visibility), "interface ".freeze, node.name.to_s, type_parameters_doc(node.type_parameters))
        declaration_body(header, node.body, node)
      when ::Parfe::AST::DataNode
        data_doc(node)
      when ::Parfe::AST::ModelDataNode
        concat(
          "model data ".freeze, node.name.to_s, type_parameters_doc(node.type_parameters),
          data_fields_doc(node.fields, node.fields_location.end_pos)
        )
      when ::Parfe::AST::TypeAliasNode
        header = concat(visibility_doc(node.visibility), "type ".freeze, node.name.to_s, type_parameters_doc(node.type_parameters), " =".freeze)
        aliased = node.type
        if aliased.is_a?(::Parfe::AST::Types::Union)
          # A long union has a member in each line
          group(header, nest(line, join(union_member_docs(aliased), concat(line, "| ".freeze))))
        else
          concat(header, " ".freeze, type_doc(aliased, false))
        end
      when ::Parfe::AST::ImportNode
        imported = node.names.map do |name|
          name.alias_name ? text("#{name.name} as #{name.alias_name}") : text(name.name.to_s)
        end
        names = imported.size == 1 ? imported[0] : concat("{".freeze, join(imported, ", ".freeze), "}".freeze)
        concat("import ".freeze, expression(node.namespace, ::Parfe::Formatter::PRIMARY), "::".freeze, names)
      when ::Parfe::AST::ImplementsNode
        concat("implements ".freeze, type_doc(node.type, false))
      when ::Parfe::AST::MixNode
        keyword =
          case node.kind
          when :append then "mix append: ".freeze
          when :prepend then "mix prepend: ".freeze
          else "mix ".freeze
          end
        concat(keyword, type_doc(node.type, false))
      when ::Parfe::AST::SelfTypeNode
        concat("self :: ".freeze, type_doc(node.type, false))
      when ::Parfe::AST::ExternNode
        header = node.feature ? concat("extern ".freeze, node.feature.inspect) : text("extern".freeze)
        body = node.statements.body
        # `extern class Array⟨T⟩ ... end` stays a prefix of the declaration
        if body.size == 1 && body[0].location.end_pos == node.location.end_pos
          concat(header, " ".freeze, statement_doc(body[0]))
        else
          declaration_body(header, node.statements, node)
        end
      else
        raise ::ArgumentError.new("unexpected node: #{node.class}")
      end
    end

    # --- Contracts

    private def clause?(node)
      node.is_a?(::Parfe::AST::RequiresNode) || node.is_a?(::Parfe::AST::EnsuresNode) || node.is_a?(::Parfe::AST::ModifiesNode) ||
        node.is_a?(::Parfe::AST::RaisesNode) || node.is_a?(::Parfe::AST::DecreasesNode) || node.is_a?(::Parfe::AST::DivergesNode) ||
        node.is_a?(::Parfe::AST::KeepsNode) || node.is_a?(::Parfe::AST::TakesNode) || node.is_a?(::Parfe::AST::LeavesNode) ||
        node.is_a?(::Parfe::AST::CallsNode) || node.is_a?(::Parfe::AST::InvariantNode)
    end

    private def clause_keyword(node)
      case node
      when ::Parfe::AST::RequiresNode then "requires".freeze
      when ::Parfe::AST::EnsuresNode then "ensures".freeze
      when ::Parfe::AST::ModifiesNode then "modifies".freeze
      when ::Parfe::AST::RaisesNode then "raises".freeze
      when ::Parfe::AST::DecreasesNode then "decreases".freeze
      when ::Parfe::AST::DivergesNode then "diverges".freeze
      else "invariant".freeze
      end
    end

    # The keywords of the clauses are padded to the longest one, so that what follows them starts in one column.
    # `blk keeps self`, `blk takes elements`, and `blk leaves ensures φ` begin with the name of the block, and
    # `calls to_s of elements` with a name, and they are not padded.
    private def clause_width(contract); contract.freeze
      padded = contract.reject do |clause|
        clause.is_a?(::Parfe::AST::KeepsNode) || clause.is_a?(::Parfe::AST::TakesNode) || clause.is_a?(::Parfe::AST::LeavesNode) ||
          clause.is_a?(::Parfe::AST::CallsNode)
      end
      padded.map { |clause| clause_keyword(clause).size }.max || 0
    end

    private def clause_doc(node, width)


      # `diverges` is a clause of one word
      if node.is_a?(::Parfe::AST::DivergesNode)
        return text("diverges".freeze)
      end
      if node.is_a?(::Parfe::AST::KeepsNode)
        return concat("#{node.block} keeps ", join(node.targets.map { |target| spec_doc(target, ::Parfe::Formatter::SPEC_POSTFIX) }, ", ".freeze))
      end
      if node.is_a?(::Parfe::AST::TakesNode)
        return concat("#{node.block} takes ", join(node.targets.map { |target| spec_doc(target, ::Parfe::Formatter::SPEC_QUANTIFIER) }, ", ".freeze))
      end
      if node.is_a?(::Parfe::AST::LeavesNode)
        return concat("#{node.block} leaves ensures ", spec_doc(node.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      end
      if node.is_a?(::Parfe::AST::CallsNode)
        ty = node.type
        target_node = node.target
        target =
          if ty
            type_doc(ty, false)
          elsif target_node
            spec_doc(target_node, ::Parfe::Formatter::SPEC_QUANTIFIER)
          else
            raise "`calls` is of a type or of a term".freeze
          end
        having = node.having ? text(" with #{node.having}") : text("".freeze)
        return concat("calls #{node.names.join(", ".freeze)} of ", target, having)
      end
      keyword = text(clause_keyword(node).ljust(width) + " ".freeze)
      if node.is_a?(::Parfe::AST::EnsuresNode) && !node.variables.empty?
        # `ensures ∀ u :: Entry. φ`, whose formula is in the next lines where the line is too long
        variables = concat(clause_keyword(node).ljust(width), lemma_variables_doc(node.variables))
        return group(variables, nest(line, lemma_statement_doc(node.formula, false)))
      end
      case node
      when ::Parfe::AST::RequiresNode, ::Parfe::AST::EnsuresNode, ::Parfe::AST::InvariantNode
        concat(keyword, spec_doc(node.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      when ::Parfe::AST::ModifiesNode
        concat(keyword, join(node.targets.map { |target| spec_doc(target, ::Parfe::Formatter::SPEC_POSTFIX) }, ", ".freeze))
      when ::Parfe::AST::RaisesNode
        types = join(node.types.map { |ty| type_doc(ty, false) }, ", ".freeze)
        formula = node.formula
        condition = node.condition
        if formula
          concat(keyword, types, " ensures ".freeze, spec_doc(formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
        elsif condition
          concat(keyword, types, " when ".freeze, spec_doc(condition, ::Parfe::Formatter::SPEC_QUANTIFIER))
        else
          concat(keyword, types)
        end
      when ::Parfe::AST::DecreasesNode
        if node.trusted
          return concat(keyword, "trusted".freeze)
        end
        concat(keyword, join(node.terms.map { |term| spec_doc(term, ::Parfe::Formatter::SPEC_QUANTIFIER) }, ", ".freeze))
      else
        raise ::ArgumentError.new("unexpected clause: #{node.class}")
      end
    end

    # --- Specifications

    # A formula or a term, with parentheses where its precedence is lower than `min`
    private def spec_doc(node, min)


      case node
      when ::Parfe::AST::Spec::Quantifier
        binders = binders_doc(node.binders)
        doc = group(node.kind == :forall ? "∀ ".freeze : "∃ ".freeze, binders, ".".freeze, nest(line, spec_doc(node.body, ::Parfe::Formatter::SPEC_QUANTIFIER)))
        parenthesize(doc, ::Parfe::Formatter::SPEC_QUANTIFIER, min)
      when ::Parfe::AST::Spec::Sum
        binders = binders_doc(node.binders)
        doc = group("Σ ".freeze, binders, ".".freeze, nest(line, spec_doc(node.body, ::Parfe::Formatter::SPEC_QUANTIFIER)))
        parenthesize(doc, ::Parfe::Formatter::SPEC_QUANTIFIER, min)
      when ::Parfe::AST::Spec::If
        doc = group(
          "if ".freeze, spec_doc(node.condition, ::Parfe::Formatter::SPEC_QUANTIFIER),
          nest(line, "then ".freeze, spec_doc(node.then_branch, ::Parfe::Formatter::SPEC_QUANTIFIER)),
          nest(line, "else ".freeze, spec_doc(node.else_branch, ::Parfe::Formatter::SPEC_QUANTIFIER))
        )
        parenthesize(doc, ::Parfe::Formatter::SPEC_QUANTIFIER, min)
      when ::Parfe::AST::Spec::Let
        parenthesize(group(nest(let_doc(node, false))), ::Parfe::Formatter::SPEC_QUANTIFIER, min)
      when ::Parfe::AST::Spec::Binary
        spec_binary_doc(node, min)
      when ::Parfe::AST::Spec::Unary
        if node.operator == :-
          parenthesize(concat("-".freeze, spec_doc(node.operand, ::Parfe::Formatter::SPEC_NEGATE)), ::Parfe::Formatter::SPEC_NEGATE, min)
        else
          # A comparison after `¬` is in parentheses, so that `¬(x = nil)` does not read as `(¬x) = nil`
          operand = node.operand
          operand_min = operand.is_a?(::Parfe::AST::Spec::Unary) ? ::Parfe::Formatter::SPEC_NOT : ::Parfe::Formatter::SPEC_POSTFIX
          parenthesize(concat("¬".freeze, spec_doc(operand, operand_min)), ::Parfe::Formatter::SPEC_NOT, min)
        end
      when ::Parfe::AST::Spec::Comparison
        parts = ::Array.new()
        # A long chain, as the steps of `show s = t = u`, has a line for each step
        step = node.operands.size > 2 ? line : text(" ".freeze)
        node.operands.each_with_index do |operand, index|
          if index > 0
            parts << text(" #{node.operators.fetch(index - 1)}")
            parts << step
          end
          parts << spec_doc(operand, ::Parfe::Formatter::SPEC_SUM)
        end
        chain = concat(*parts)
        parenthesize(node.operands.size > 2 ? group(nest(chain)) : chain, ::Parfe::Formatter::SPEC_COMPARISON, min)
      when ::Parfe::AST::Spec::Is
        doc = concat(spec_doc(node.subject, ::Parfe::Formatter::SPEC_SUM), " is ".freeze, type_doc(node.type, false))
        parenthesize(doc, ::Parfe::Formatter::SPEC_COMPARISON, min)
      when ::Parfe::AST::Spec::Call
        spec_call_doc(node)
      when ::Parfe::AST::Spec::Post
        # `′` ends a term: the state after a call is read in parentheses, as `(items′)[0]` and `(items′).size`
        doc = concat(spec_doc(node.subject, ::Parfe::Formatter::SPEC_PRIMARY), "′".freeze)
        parenthesize(doc, ::Parfe::Formatter::SPEC_POSTFIX, min)
      when ::Parfe::AST::Spec::Sequence
        elements = node.elements.map { |element| spec_doc(element, ::Parfe::Formatter::SPEC_SUM) }
        concat("[".freeze, join(elements, ", ".freeze), "]".freeze)
      when ::Parfe::AST::Spec::Map
        entries = node.entries.map do |entry|
          concat(spec_doc(entry.key, ::Parfe::Formatter::SPEC_SUM), " => ".freeze, spec_doc(entry.value, ::Parfe::Formatter::SPEC_SUM))
        end
        concat("{".freeze, join(entries, ", ".freeze), "}".freeze)
      when ::Parfe::AST::Spec::Set
        elements = node.elements.map { |element| spec_doc(element, ::Parfe::Formatter::SPEC_SUM) }
        concat("{".freeze, join(elements, ", ".freeze), "}".freeze)
      when ::Parfe::AST::Spec::Comprehension
        binder = node.binder
        concat(
          "[".freeze, spec_doc(node.body, ::Parfe::Formatter::SPEC_SUM), " | ".freeze, binder_name_doc(binder), " ∈ ".freeze,
          spec_doc(binder.domain, ::Parfe::Formatter::SPEC_SUM), "]".freeze
        )
      when ::Parfe::AST::Spec::Entries
        binder = node.binder
        value = node.value
        concat(
          "{".freeze, binder.name.to_s, " => ".freeze, spec_doc(node.body, ::Parfe::Formatter::SPEC_SUM), " | ".freeze,
          value ? concat(binder.name.to_s, " => ".freeze, value.to_s) : binder_name_doc(binder), " ∈ ".freeze, spec_doc(binder.domain, ::Parfe::Formatter::SPEC_SUM), "}".freeze
        )
      when ::Parfe::AST::Spec::Data
        arguments = node.arguments.map { |argument| spec_doc(argument, ::Parfe::Formatter::SPEC_QUANTIFIER) }
        concat(type_doc(node.type, false), list("(".freeze, arguments, ")".freeze))
      when ::Parfe::AST::Spec::RubyExpression
        concat("⟦".freeze, expression(node.expression, ::Parfe::Formatter::STATEMENT), "⟧".freeze)
      when ::Parfe::AST::Spec::Variable
        text(node.name.to_s)
      when ::Parfe::AST::Spec::InstanceVariable
        receiver = node.receiver
        receiver ? text("#{receiver.name}.#{node.name}") : text(node.name.to_s)
      when ::Parfe::AST::Spec::Literal
        value = node.value
        case value
        when ::Symbol
          symbol_doc(value)
        when ::String
          text(value.inspect)
        else
          text(value.to_s)
        end
      when ::Parfe::AST::Spec::Constant then type_doc(node.type, false)
      when ::Parfe::AST::Spec::Nil then text("nil".freeze)
      when ::Parfe::AST::Spec::Self then text("self".freeze)
      when ::Parfe::AST::Spec::Result then text("result".freeze)
      when ::Parfe::AST::Spec::EmptySet then text("∅".freeze)
      else
        raise ::ArgumentError.new("unexpected node: #{node.class}")
      end
    end

    # `x`, and `x :: Integer` of a binder with its type
    private def binder_name_doc(binder)


      ty = binder.type
      ty ? concat(binder.name.to_s, " :: ".freeze, type_doc(ty, false)) : text(binder.name.to_s)
    end

    # `x ∈ s, i :: Integer ∈ 0...xs.size` of `∀`, `∃`, and `Σ`
    private def binders_doc(binders); binders.freeze


      parts = ::Array.new()
      # The variables that are written before one type, which each of them has
      names = ::Array.new()
      binders.each_with_index do |binder, index|
        domain = binder.domain
        if domain.is_a?(::Parfe::AST::Spec::Every)
          names << binder.name.to_s
          following = binders[index + 1]
          unless following && following.domain.is_a?(::Parfe::AST::Spec::Every) && following.domain.location == domain.location
            parts << concat(names.join(", ".freeze), " :: ".freeze, type_doc(domain.type, false))
            names.clear
          end
        else
          parts << concat(binder_name_doc(binder), " ∈ ".freeze, spec_domain_doc(domain))
        end
      end
      join(parts, ", ".freeze)
    end

    # `0...xs.size` or a set
    private def spec_domain_doc(domain)


      if domain.is_a?(::Parfe::AST::Spec::Range)
        operator = domain.exclude_end ? "...".freeze : "..".freeze
        concat(spec_doc(domain.left, ::Parfe::Formatter::SPEC_SUM), operator, spec_doc(domain.right, ::Parfe::Formatter::SPEC_SUM))
      else
        spec_doc(domain, ::Parfe::Formatter::SPEC_SUM)
      end
    end

    # The logical operators break the line after them, and the operands of `∧` and `∨` are in one list
    private def spec_binary_doc(node, min)


      operator = node.operator
      arithmetic = ::Parfe::Formatter::SPEC_ARITHMETIC[operator]
      if arithmetic
        doc = concat(spec_doc(node.left, arithmetic), " #{operator} ", spec_doc(node.right, arithmetic + 1))
        return parenthesize(doc, arithmetic, min)
      end

      case operator
      when :"∈", :"∉", :"⊆", :"⊑"
        doc = concat(spec_doc(node.left, ::Parfe::Formatter::SPEC_SUM), " #{operator} ", spec_doc(node.right, ::Parfe::Formatter::SPEC_SUM))
        parenthesize(doc, ::Parfe::Formatter::SPEC_COMPARISON, min)
      when :"⇔"
        operands = [spec_doc(node.left, ::Parfe::Formatter::SPEC_IMPLIES), spec_doc(node.right, ::Parfe::Formatter::SPEC_IMPLIES)].freeze.dup
        parenthesize(logical_doc(operands, operator), ::Parfe::Formatter::SPEC_IFF, min)
      when :"⇒"
        # `a ⇒ b ⇒ c` is `a ⇒ (b ⇒ c)`
        operands = [spec_doc(node.left, ::Parfe::Formatter::SPEC_OR)].freeze.dup
        implication_operands(operands, node.right)
        parenthesize(logical_doc(operands, operator), ::Parfe::Formatter::SPEC_IMPLIES, min)
      else
        precedence = operator == :"∧" ? ::Parfe::Formatter::SPEC_AND : ::Parfe::Formatter::SPEC_OR
        operands = [spec_doc(node.right, precedence + 1)].freeze.dup
        logical_operands(operands, node.left, operator, precedence)
        parenthesize(logical_doc(operands, operator), precedence, min)
      end
    end

    # Appends the operands of `a ⇒ b ⇒ c`, which is `a ⇒ (b ⇒ c)`, from `node` on
    private def implication_operands(operands, node)


      if node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == :"⇒"
        operands << spec_doc(node.left, ::Parfe::Formatter::SPEC_OR)
        implication_operands(operands, node.right)
      else
        operands << spec_doc(node, ::Parfe::Formatter::SPEC_IMPLIES)
      end
    end

    # Puts the operands of `a ∧ b ∧ c`, which is `(a ∧ b) ∧ c`, of `operator` before `operands`, from `node` on, from
    # the last one
    private def logical_operands(operands, node, operator, precedence)


      if node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == operator
        operands.unshift(spec_doc(node.right, precedence + 1))
        logical_operands(operands, node.left, operator, precedence)
      else
        operands.unshift(spec_doc(node, precedence))
      end
    end

    # The operands after the first are indented when they break
    private def logical_doc(operands, operator)
      group(operands.fetch(0), nest(*operands.drop(1).map { |operand| concat(" #{operator}", line, operand) }))
    end

    private def spec_call_doc(node)


      arguments = node.arguments.map { |argument| spec_doc(argument, ::Parfe::Formatter::SPEC_QUANTIFIER) }
      receiver = node.receiver
      if receiver.nil?
        return concat(node.name.to_s, list("(".freeze, arguments, ")".freeze))
      end
      receiver_doc = spec_doc(receiver, ::Parfe::Formatter::SPEC_PRIMARY)
      if node.name == :[]
        return concat(receiver_doc, "[".freeze, arguments.fetch(0), "]".freeze)
      end
      if node.model
        return concat(receiver_doc, "->".freeze, node.name.to_s)
      end
      arguments.empty? ? concat(receiver_doc, ".".freeze, node.name.to_s) : concat(receiver_doc, ".".freeze, node.name.to_s, list("(".freeze, arguments, ")".freeze))
    end

    private def visibility_doc(visibility)
      visibility == :public ? text("".freeze) : text("#{visibility} ")
    end

    private def def_doc(node)


      header = [visibility_doc(node.visibility)].freeze.dup
      if node.modifier
        header << text("#{node.modifier} ")
      end
      if node.final
        header << text("final ".freeze)
      end
      header << text(node.singleton ? "def self.".freeze : "def ".freeze)
      header << text(node.name.to_s)
      header << type_parameters_doc(node.type_parameters)
      parameters = node.parameters
      if parameters && !parameters_empty?(parameters)
        header << parameters_doc(parameters, :def)
      end
      return_type = node.return_type
      if return_type
        header << text(" → ".freeze)
        header << type_doc(return_type, false)
      end
      header_doc = group(*header)
      formula = node.formula
      if formula
        # A formula in its own line is further in than the body
        header_doc = group(header_doc, " ≜".freeze, nest(nest(line, spec_doc(formula, ::Parfe::Formatter::SPEC_QUANTIFIER))))
      end
      # The parameters can break into lines, and a comment after the header is on its last line
      header_end = formula ? formula.location : return_type ? return_type.location : parameters ? parameters.location : nil
      header_line = header_end ? header_end.end_line : node.location.start_line

      contract = node.contract
      first = contract[0]
      body = node.body
      case body
      when nil, ::Parfe::AST::DefinitionNode
        # A method that is written by its formula has the comments of its empty body, and `end`, in an implementation
        written = body ? body.written : nil
        if written
          limit = node.location.end_pos
          header_doc = concat(header_doc, header_comment(header_line, first ? first.location.start_pos : first_position(written, limit)))
          items = ::Array.new()
          contract_end = contract_lines(items, contract, clause_width(contract), nil, limit)
          return body_with_end(header_doc, lines_end(items, limit, contract_end))
        end
        if first.nil?
          return header_doc
        end
        header_doc = concat(header_doc, header_comment(header_line, first.location.start_pos))
        width = clause_width(contract)
        concat(header_doc, nest(hardline, lines_doc(contract, node.location.end_pos) { |clause| clause_doc(clause, width) }))
      when ::Parfe::AST::BeginNode
        limit = node.location.end_pos
        statements_limit = begin_statements_limit(body, limit)
        header_doc = concat(header_doc, header_comment(header_line, first ? first.location.start_pos : first_position(body.statements, statements_limit)))
        width = clause_width(contract)
        items = ::Array.new()
        contract_end = contract_lines(items, contract, width, nil, statements_limit)
        body_end = contract_lines(items, body.statements.body, width, contract_end, statements_limit)
        body_with_clauses(header_doc, lines_end(items, statements_limit, body_end), body, limit)
      when ::Parfe::AST::StatementsNode
        limit = node.location.end_pos
        first_pos = first ? first.location.start_pos : first_position(body, limit)
        header_doc = concat(header_doc, header_comment(header_line, first_pos))
        width = clause_width(contract)
        items = ::Array.new()
        contract_end = contract_lines(items, contract, width, nil, limit)
        body_end = contract_lines(items, body.body, width, contract_end, limit)
        body_with_end(header_doc, lines_end(items, limit, body_end))
      else
        raise "the body of a method that is not read is not printed".freeze
      end
    end

    # A lemma with its statement and its `decreases`, and with its proof and `end` in an implementation
    private def lemma_doc(node)


      statement = node.statement
      limit = node.location.end_pos
      decreasing = node.decreases
      body = node.body
      unless body.nil? || body.is_a?(::Array)
        raise "the proof of a lemma that is not read is not printed".freeze
      end
      header = text("lemma #{node.name}")
      if statement
        header = group(header, ":".freeze, lemma_variables_doc(node.parameters), nest(line, lemma_statement_doc(statement, node.parameters.empty?)))
        first = decreasing || (body ? body[0] : nil)
        commented, _last_line = with_trailing_comments(header, statement.location, first ? first.location.start_pos : limit)
        header = commented
      elsif !node.parameters.empty?
        header = concat(header, "(".freeze, node.parameters.map { |parameter| parameter.name }.join(", ".freeze), ")".freeze)
      end
      items = ::Array.new()
      last_line = nil
      if decreasing
        take_comments_before(items, decreasing.location.start_pos, nil)
        doc, decreasing_line = with_trailing_comments(clause_doc(decreasing, 0), decreasing.location, limit)
        items << [doc, false].freeze
        last_line = decreasing_line
      end
      unless body
        return items.empty? ? header : concat(header, nest(hardline, lines_end(items, limit, last_line)))
      end
      last_line = lines_into(items, body, last_line, limit) { |member| proof_doc(member) }
      body_with_end(header, lines_end(items, limit, last_line))
    end

    # ` ∀ s, t :: seq⟨Entry⟩, n :: Integer.` after the name of a lemma, whose lines have as many variables as they can
    private def lemma_variables_doc(parameters); parameters.freeze


      if parameters.empty?
        return text("".freeze)
      end
      parts = [text(" ∀".freeze)].freeze.dup
      # The variables that are written before one type, which each of them has
      names = ::Array.new()
      parameters.each_with_index do |parameter, index|
        ty = parameter.type
        unless ty
          raise "a variable of the statement of a lemma has a type".freeze
        end
        names << parameter.name.to_s
        following = parameters[index + 1]
        following_type = following ? following.type : nil
        unless following_type && following_type.location == ty.location
          variables = concat(names.join(", ".freeze), " :: ".freeze, declared_type_doc(parameter.name, ty), following ? ",".freeze : ".".freeze)
          parts << (parts.size == 1 ? concat(" ".freeze, variables) : group(line, variables))
          names.clear
        end
      end
      nest(nest(*parts))
    end

    # `φ ⇒ ψ` of a lemma, which breaks its lines after `⇒`, and then after the `∧` of what it requires and of what it
    # shows, each in a column of its own
    private def lemma_statement_doc(node, closed)


      if node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == :"⇒"
        return group(conjunction_doc(node.left, ::Parfe::Formatter::SPEC_OR), " ⇒".freeze, nest(line, conjunction_doc(node.right, ::Parfe::Formatter::SPEC_IMPLIES)))
      end
      if node.is_a?(::Parfe::AST::Spec::Let)
        return group(let_doc(node, true))
      end
      # `∀` after the name of a lemma has its variables, so the one of a formula is in parentheses where it has none
      conjunction_doc(node, closed && node.is_a?(::Parfe::AST::Spec::Quantifier) ? ::Parfe::Formatter::SPEC_IFF : ::Parfe::Formatter::SPEC_QUANTIFIER)
    end

    # `let x = e in φ`, which breaks its line after `in`, where each `let` of `let x = e in let y = f in φ` has a line
    # in one column with `φ`. `statement` is whether it is the statement of a lemma.
    private def let_doc(node, statement)


      head = concat("let #{node.name} = ", spec_doc(node.value, ::Parfe::Formatter::SPEC_SUM), " in".freeze)
      body = node.body
      if body.is_a?(::Parfe::AST::Spec::Let)
        return concat(head, line, let_doc(body, statement))
      end
      concat(head, line, statement ? lemma_statement_doc(body, false) : conjunction_doc(body, ::Parfe::Formatter::SPEC_QUANTIFIER))
    end

    # `φ ∧ ψ`, whose operands are in one column where its lines break
    private def conjunction_doc(node, min)


      unless node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == :"∧"
        return spec_doc(node, min)
      end
      operands = [spec_doc(node.right, ::Parfe::Formatter::SPEC_AND + 1)].freeze.dup
      logical_operands(operands, node.left, :"∧", ::Parfe::Formatter::SPEC_AND)
      group(join(operands, concat(" ∧".freeze, line)))
    end

    # `| premises ⟹ means(n, t)` of a least predicate, and `| premises ⟹ means(n) = t` of a least function, which
    # breaks its lines after the operators of the premises
    private def rule_doc(node)


      conclusion = spec_doc(node.conclusion, ::Parfe::Formatter::SPEC_QUANTIFIER)
      value = node.value
      if value
        conclusion = concat(spec_doc(node.conclusion, ::Parfe::Formatter::SPEC_SUM), " = ".freeze, spec_doc(value, ::Parfe::Formatter::SPEC_SUM))
      end
      premises = node.premises
      unless premises
        return concat("| ".freeze, conclusion)
      end
      group(concat("| ".freeze, nest(concat(spec_doc(premises, ::Parfe::Formatter::SPEC_QUANTIFIER), " ⟹".freeze, line, conclusion))))
    end

    # A statement of the proof of a lemma
    private def proof_doc(node)


      if node.is_a?(::Parfe::AST::ProofIfNode)
        return concat(proof_branches_doc(node, "if".freeze), hardline, "end".freeze)
      end
      if node.is_a?(::Parfe::AST::ProofLetNode)
        return concat("let #{node.name} = ", spec_doc(node.value, ::Parfe::Formatter::SPEC_SUM))
      end
      if node.is_a?(::Parfe::AST::ProofWitnessNode)
        return concat("let #{node.name} :: ", type_doc(node.type, false), " where ".freeze, spec_doc(node.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      end
      if node.is_a?(::Parfe::AST::ProofCaseNode)
        return proof_case_doc(node)
      end
      if node.is_a?(::Parfe::AST::ShowNode)
        return proved_doc("show ".freeze, node)
      end
      statement_doc(node)
    end

    # `assert φ` or `show φ`, with `by` and the lemma that shows it
    private def proved_doc(keyword, node)


      doc = concat(keyword, spec_doc(node.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      lemma_use = node.lemma
      # `by` is in the line where the formula ends, or begins the next line of a long one
      lemma_use ? group(concat(doc, nest(concat(line, "by ".freeze, spec_doc(lemma_use, ::Parfe::Formatter::SPEC_QUANTIFIER))))) : doc
    end

    # `case s` with the statements of each `when`, before `end`
    private def proof_case_doc(node)


      first = node.clauses[0]
      comment = header_comment(node.location.start_line, first ? first.location.start_pos : node.location.end_pos)
      parts = [concat("case ".freeze, spec_doc(node.subject, ::Parfe::Formatter::SPEC_SUM), comment)].freeze.dup
      node.clauses.each_with_index do |clause, index|
        following = node.clauses[index + 1]
        parts << hardline
        parts << proof_when_doc(clause, following ? following.location.start_pos : node.location.end_pos)
      end
      parts << hardline
      parts << text("end".freeze)
      concat(*parts)
    end

    # `when rest + [last]` with the statements after it, before `limit`
    private def proof_when_doc(node, limit)


      first = node.body[0]
      comment = header_comment(node.location.start_line, first ? first.location.start_pos : limit)
      header = concat("when ".freeze, spec_doc(node.pattern, ::Parfe::Formatter::SPEC_SUM), comment)
      body = lines_doc(node.body, limit) { |statement| proof_doc(statement) }
      empty?(body) ? header : concat(header, nest(hardline, body))
    end

    # `if φ` or `elsif φ` with the statements of its case, and those of the other cases, before `end`
    private def proof_branches_doc(node, keyword)


      else_body = node.else_body
      then_limit = else_body.empty? ? node.location.end_pos : else_body[0].location.start_pos
      first_then = node.then_body[0]
      comment = header_comment(node.location.start_line, first_then ? first_then.location.start_pos : then_limit)
      parts = [concat("#{keyword} ", spec_doc(node.condition, ::Parfe::Formatter::SPEC_QUANTIFIER), comment)].freeze.dup
      then_doc = lines_doc(node.then_body, then_limit) { |statement| proof_doc(statement) }
      unless empty?(then_doc)
        parts << nest(hardline, then_doc)
      end
      first = else_body[0]
      if first.is_a?(::Parfe::AST::ProofIfNode) && else_body.size == 1 && first.location.text.start_with?("elsif".freeze)
        parts << hardline
        parts << proof_branches_doc(first, "elsif".freeze)
      elsif first
        parts << hardline
        parts << text("else".freeze)
        parts << nest(hardline, lines_doc(else_body, node.location.end_pos) { |statement| proof_doc(statement) })
      end
      concat(*parts)
    end

    private def parameters_empty?(node)
      node.requireds.empty? && node.optionals.empty? && node.rest.nil? && node.keywords.empty? &&
        node.keyword_rest.nil? && node.block.nil?
    end

    # The parameters of `kind` (`:def`, `:lambda`, or `:block`). Those of a method and of a lambda are in `( )`, which
    # breaks into one parameter per line, with the comments between them.
    private def parameters_doc(node, kind)


      block = kind == :block
      parts = ::Array.new()
      last = nil
      node.requireds.each { |parameter| last = parameter_part(parts, last, parameter, block) }
      node.optionals.each { |parameter| last = parameter_part(parts, last, parameter, block) }
      rest = node.rest
      if rest
        last = parameter_part(parts, last, rest, block)
      end
      node.keywords.each { |parameter| last = parameter_part(parts, last, parameter, block) }
      keyword_rest = node.keyword_rest
      if keyword_rest
        last = parameter_part(parts, last, keyword_rest, block)
      end
      block_parameter = node.block
      if block_parameter
        last = parameter_part(parts, last, block_parameter, block)
      end

      if block
        join(parts, ", ".freeze)
      elsif last
        group("(".freeze, nest(softline, elements_end(parts, last, node.location.end_pos)), softline, ")".freeze)
      else
        text("()".freeze)
      end
    end

    # Appends the parameter to `parts` after `previous`, and returns it. The parameters of a block are written without
    # the comments between them.
    private def parameter_part(parts, previous, parameter, block)


      unless block
        element_before(parts, previous, parameter)
      end
      parts << parameter_doc(parameter, block)
      parameter
    end

    private def parameter_doc(parameter, block)


      case parameter
      when ::Parfe::AST::MultiTargetNode
        target_doc(parameter)
      when ::Parfe::AST::RequiredParameterNode
        concat(parameter.name.to_s, refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Parfe::AST::OptionalParameterNode
        concat(parameter.name.to_s, " = ".freeze, default_value_doc(parameter.value, block), refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Parfe::AST::RestParameterNode
        concat("*".freeze, parameter.name.to_s, parameter_type_doc(parameter.type, block))
      when ::Parfe::AST::RequiredKeywordParameterNode
        concat("#{parameter.name}:", refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Parfe::AST::OptionalKeywordParameterNode
        concat("#{parameter.name}: ", default_value_doc(parameter.value, block), refined_parameter_type_doc(parameter.name, parameter.type, block))
      when ::Parfe::AST::KeywordRestParameterNode
        concat("**".freeze, parameter.name.to_s, parameter_type_doc(parameter.type, block))
      when ::Parfe::AST::BlockParameterNode
        prefix = parameter.escaping ? "escaping ".freeze : "".freeze
        concat("#{prefix}&", parameter.name.to_s, parameter_type_doc(parameter.type, block))
      else
        raise ::ArgumentError.new("unexpected parameter: #{parameter.class}")
      end
    end

    private def parameter_type_doc(ty, block)


      ty ? concat(" :: ".freeze, type_doc(ty, block)) : text("".freeze)
    end

    # The type of the parameter `name` of a method or a lambda, whose refinement is `T where φ`
    private def refined_parameter_type_doc(name, ty, block)


      ty && !block ? concat(" :: ".freeze, declared_type_doc(name, ty)) : parameter_type_doc(ty, block)
    end

    # A default value of a block parameter must not have `|`
    private def default_value_doc(value, block)


      expression(value, block ? ::Parfe::Formatter::BITAND : ::Parfe::Formatter::ASSIGNMENT)
    end

    # The fields of a `data` or of a `model data` in parentheses, which end at `end_pos`
    private def data_fields_doc(fields, end_pos); fields.freeze


      node_list("(".freeze, fields, ")".freeze, end_pos) do |field|
        unless field.is_a?(::Parfe::AST::DataFieldNode)
          raise "a field of data is a DataFieldNode".freeze
        end
        default = field.value
        value = default ? concat(" = ".freeze, default_value_doc(default, false)) : text("".freeze)
        concat(visibility_doc(field.visibility), field.name.to_s, value, " :: ".freeze, declared_type_doc(field.name, field.type))
      end
    end

    private def data_doc(node)


      fields = data_fields_doc(node.fields, node.fields_location.end_pos)
      header = concat(visibility_doc(node.visibility), "data ".freeze, node.name.to_s, type_parameters_doc(node.type_parameters), fields)
      header = concat(header, header_comment(node.fields_location.end_line, first_position(node.body, node.location.end_pos)))
      statements = statements_doc(node.body, node.location.end_pos)
      prefix = (node.new_visibility == :private ? [text("private new".freeze)].freeze : [].freeze).freeze
      inner = empty?(statements) ? prefix : prefix + [statements].freeze
      body_with_end(header, inner.empty? ? concat : join(inner, hardline))
    end

    private def type_parameters_doc(parameters); parameters.freeze


      if parameters.empty?
        return text("".freeze)
      end
      docs = parameters.map do |parameter|
        variance = parameter.variance ? "#{parameter.variance} " : "".freeze
        bound = parameter.upper_bound ? concat(" < ".freeze, type_doc(parameter.upper_bound, false)) : text("".freeze)
        concat(variance, parameter.name.to_s, bound)
      end
      concat("⟨".freeze, join(docs, ", ".freeze), "⟩".freeze)
    end

    # --- Types

    # A function, a union, or a difference in a union needs parentheses
    private def union_member_docs(ty)


      ty.types.map do |member|
        doc = type_doc(member, false)
        member.is_a?(::Parfe::AST::Types::Function) || member.is_a?(::Parfe::AST::Types::Union) || member.is_a?(::Parfe::AST::Types::Difference) ? concat("(".freeze, doc, ")".freeze) : doc
      end
    end

    # A union and a function in a difference are in parentheses, and so is a difference that is taken away
    private def difference_operand_doc(ty, removed)


      doc = type_doc(ty, false)
      grouped = ty.is_a?(::Parfe::AST::Types::Union) || ty.is_a?(::Parfe::AST::Types::Function) ||
                (removed && ty.is_a?(::Parfe::AST::Types::Difference))
      grouped ? concat("(".freeze, doc, ")".freeze) : doc
    end

    # The type of an instance variable or a field `name`, whose refinement is `T where φ`
    private def declared_type_doc(name, ty)


      if ty.is_a?(::Parfe::AST::Types::Refinement) && ty.name == name
        return concat(type_doc(ty.type, false), " where ".freeze, spec_doc(ty.formula, ::Parfe::Formatter::SPEC_QUANTIFIER))
      end
      type_doc(ty, false)
    end

    # With `no_union`, a union needs parentheses, as in block parameters
    private def type_doc(ty, no_union)


      case ty
      when ::Parfe::AST::Types::Name
        arguments = ty.arguments.empty? ? text("".freeze) : concat("⟨".freeze, join(ty.arguments.map { |argument| type_doc(argument, false) }, ", ".freeze), "⟩".freeze)
        ownership = ty.ownership ? "#{ty.ownership} " : "".freeze
        concat(ownership, ty.absolute ? "::".freeze : "".freeze, ty.path.join("::".freeze), arguments)
      when ::Parfe::AST::Types::Optional
        inner = ty.type
        doc = type_doc(inner, false)
        if inner.is_a?(::Parfe::AST::Types::Union) || inner.is_a?(::Parfe::AST::Types::Function) || inner.is_a?(::Parfe::AST::Types::Difference)
          doc = concat("(".freeze, doc, ")".freeze)
        end
        concat(doc, "?".freeze)
      when ::Parfe::AST::Types::Union
        doc = join(union_member_docs(ty), " | ".freeze)
        no_union ? concat("(".freeze, doc, ")".freeze) : doc
      when ::Parfe::AST::Types::Difference
        concat(difference_operand_doc(ty.type, false), " ∖ ".freeze, difference_operand_doc(ty.removed, true))
      when ::Parfe::AST::Types::Tuple
        concat("[".freeze, join(ty.types.map { |member| type_doc(member, false) }, ", ".freeze), "]".freeze)
      when ::Parfe::AST::Types::Record
        fields = ty.fields.map { |field| concat("#{field.name}: ", type_doc(field.type, false)) }
        fields.empty? ? text("{}".freeze) : concat("{ ".freeze, join(fields, ", ".freeze), " }".freeze)
      when ::Parfe::AST::Types::Refinement
        concat("{ #{ty.name} :: ", type_doc(ty.type, false), " where ".freeze, spec_doc(ty.formula, ::Parfe::Formatter::SPEC_QUANTIFIER), " }".freeze)
      when ::Parfe::AST::Types::Function
        self_type = ty.self_type ? concat(" [self: ".freeze, type_doc(ty.self_type, false), "]".freeze) : text("".freeze)
        raises_doc = ty.raises.empty? ? text("".freeze) : concat(" raises ".freeze, join(ty.raises.map { |exception| type_doc(exception, false) }, " | ".freeze))
        concat(
          "λ(".freeze, join(ty.parameters.map { |parameter| type_doc(parameter, false) }, ", ".freeze), ")".freeze, self_type, " → ".freeze,
          type_doc(ty.return_type, no_union), raises_doc
        )
      when ::Parfe::AST::Types::Literal
        value = ty.value
        case value
        when ::Integer
          text(value.to_s)
        when ::Symbol
          symbol_doc(value)
        else
          text(value.inspect)
        end
      when ::Parfe::AST::Types::Bool then text("bool".freeze)
      when ::Parfe::AST::Types::Void then text("void".freeze)
      when ::Parfe::AST::Types::Unknown then text("unknown".freeze)
      when ::Parfe::AST::Types::Nil then text("nil".freeze)
      when ::Parfe::AST::Types::Self then text("self".freeze)
      when ::Parfe::AST::Types::Instance then text("instance".freeze)
      else
        raise ::ArgumentError.new("unexpected type: #{ty.class}")
      end
    end
  end
end
