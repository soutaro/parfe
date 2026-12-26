# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # Reads the body of a block as a formula. A block of one expression that a formula says too, as
    # `{ |entry| entry.kind == :deposit }`, is the function of its parameters that the formula is, `entry.kind = :deposit`:
    # the contract of a method of `extern` calls it, `blk(x)`. The expression reads the variables, `self`, and the
    # instance variables, calls the readers and the methods with formulas, compares with `==`, `!=`, `<`, `<=`, `>`,
    # `>=`, and `nil?`, computes with `+`, `-`, `*`, `/`, and `%`, and joins with `&&`, `||`, `!`, and `if`. Before it,
    # the block can name such expressions with `let`, and the expression is read with them for the names.
    #
    # A block whose expression writes a string, as `{ |entry| "#{entry.amount} #{entry.memo}" }`, gives a new string each
    # time, so it is not a function of its parameters. Its text is one: `text` reads the expression as the text of the
    # string that it gives, of the characters that are written, `#{x}` and `x.to_s` of integers and of strings, `+` of
    # two strings, and `if` of two strings.
    #
    # What the formula says is what the expression gives only where `Verifier` reads it as a formula that the program
    # runs, as `check!` does: with `=` of the values whose `==` it is, and without the names of the specifications,
    # which the checker asks of each formula of a block that it reads.
    class BlockFormula





      # The operators of the formulas for the methods that compare
      COMPARISONS = { :== => :"=", :!= => :"≠", :< => :<, :<= => :"≤", :> => :>, :>= => :"≥" }.freeze

      ARITHMETIC = [:+, :-, :*, :/, :%].freeze

      # The characters of a string literal
      # The text of the string that an expression gives


      ::Parfe::TypeChecker::BlockFormula::Characters = ::Data.define(:value); class ::Parfe::TypeChecker::BlockFormula::Characters; def initialize(value:) = super(value: value.freeze)
      end

      # `#{x}` and `x.to_s`: the digits of an integer, and the text of a string
      ::Parfe::TypeChecker::BlockFormula::Printed = ::Data.define(:term); class ::Parfe::TypeChecker::BlockFormula::Printed
      end

      # An expression that gives a string, whose text it is
      ::Parfe::TypeChecker::BlockFormula::Read = ::Data.define(:term); class ::Parfe::TypeChecker::BlockFormula::Read
      end

      # The texts, joined in their order
      ::Parfe::TypeChecker::BlockFormula::Joined = ::Data.define(:texts); class ::Parfe::TypeChecker::BlockFormula::Joined; def initialize(texts:) = super(texts: texts.freeze)
      end

      # One of two texts, by a condition
      ::Parfe::TypeChecker::BlockFormula::Chosen = ::Data.define(:condition, :then_text, :else_text); class ::Parfe::TypeChecker::BlockFormula::Chosen




      end

      # `names` are the variables that the expression reads: the parameters of the block and the variables of the
      # method
      def initialize(names); names.freeze
        @names = (names).freeze
        # The formulas and the texts of the `let` variables of the block that is read, by their names
        @values = ::Parfe::Shared::Table.new()
        @texts = ::Parfe::Shared::Table.new()
        # The names of the `let` variables that were read, in the expressions of those after them and in the expression
        # that the block gives
        @read = ::Parfe::Shared::Log.new()
      end

      # The names of the parameters of the block, or nil for a block that takes more than values by their names
      def self.parameters(block)
        parameters = block.parameters
        unless parameters
          return [].freeze
        end
        unless parameters.optionals.empty? && parameters.rest.nil? && parameters.keywords.empty? && parameters.keyword_rest.nil? && parameters.block.nil?
          return (nil).freeze
        end
        names = parameters.requireds.filter_map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) && parameter.type.nil? ? parameter.name : nil }
        names.size == parameters.requireds.size ? (names).freeze : (nil).freeze
      end

      # The formula of the body of a block, or nil for one that a formula does not say
      def term(node)
        last = returned(node)
        found = last ? expression(last) : nil
        found && all_read? ? found : nil
      end

      # The text of the string that the body of a block gives, or nil for one that is not known to give a string with a
      # text that a formula says
      def text(node)
        last = returned(node)
        found = last ? written(last) : nil
        found && all_read? ? found : nil
      end

      # Whether each `let` variable of the block is read, by the expression of one after it or by the expression that
      # the block gives: then the latter is written with the expressions of all of them. `Verifier` reads what it is
      # written with, where a call that is not of a reader or of a method with a formula is an error, and the
      # expression of a variable that nothing reads, which can be any call, would not be read.
      private def all_read?
        (@values.keys + @texts.keys).all? { |name| @read.include?(name) }
      end

      # The expression that the body of a block gives, after the `let` variables before it, which are read for their
      # names in it. It is nil for a body with another statement.
      private def returned(node)
        @values.clear
        @texts.clear
        @read.truncate(0)
        unless node.is_a?(::Parfe::AST::StatementsNode)
          return node
        end
        body = node.body
        leading = body.take(body.size > 0 ? body.size - 1 : 0).freeze
        leading.each do |statement|
          target = statement.is_a?(::Parfe::AST::LocalVariableDeclarationNode) && statement.kind == :let ? statement.target : nil
          unless statement.is_a?(::Parfe::AST::LocalVariableDeclarationNode) && target.is_a?(::Parfe::AST::LocalVariableTargetNode)
            return nil
          end
          name = target.name
          value = expression(statement.value)
          text = value ? nil : written(statement.value)
          unless value || text
            return nil
          end
          if value
            @values[name] = value
          elsif text
            @texts[name] = text
          end
        end
        body.last
      end

      # The text of the string that the expression gives
      private def written(node)

        case node
        when ::Parfe::AST::StatementsNode
          body = node.body
          first = body[0]
          body.size == 1 && first ? written(first) : nil
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          body ? written(body) : nil
        when ::Parfe::AST::StringNode
          ::Parfe::TypeChecker::BlockFormula::Characters.new(value: node.value)
        when ::Parfe::AST::InterpolatedStringNode
          texts = ::Array.new()
          node.parts.each do |part|
            text =
              case part
              when ::Parfe::AST::StringNode
                ::Parfe::TypeChecker::BlockFormula::Characters.new(value: part.value)
              when ::Parfe::AST::EmbeddedStatementsNode
                embedded = part.statements
                embedded ? printed(embedded) : ::Parfe::TypeChecker::BlockFormula::Characters.new(value: "".freeze)
              else
                nil
              end
            unless text
              return nil
            end
            texts << text
          end
          ::Parfe::TypeChecker::BlockFormula::Joined.new(texts: texts)
        when ::Parfe::AST::IfNode
          condition = expression(node.predicate)
          statements = node.statements
          subsequent = node.subsequent
          then_text = statements ? written(statements) : nil
          else_statements = subsequent.is_a?(::Parfe::AST::ElseNode) ? subsequent.statements : nil
          else_text = subsequent.is_a?(::Parfe::AST::IfNode) ? written(subsequent) : (else_statements ? written(else_statements) : nil)
          condition && then_text && else_text ? ::Parfe::TypeChecker::BlockFormula::Chosen.new(condition: condition, then_text: then_text, else_text: else_text) : nil
        when ::Parfe::AST::LocalVariableReadNode
          if @texts.key?(node.name)
            @read << node.name
          end
          @texts[node.name] || read(node)
        when ::Parfe::AST::CallNode
          receiver = node.receiver
          argument = node.arguments[0]
          plain = node.block.nil? && !node.safe_navigation && node.type_arguments.empty?
          if plain && receiver && node.name == :+ && node.arguments.size == 1 && argument
            left = written(receiver)
            right = written(argument)
            return left && right ? ::Parfe::TypeChecker::BlockFormula::Joined.new(texts: [left, right].freeze) : nil
          end
          if plain && receiver && node.name == :to_s && node.arguments.empty?
            return printed(receiver)
          end
          read(node)
        else
          read(node)
        end
      end

      # The text that `#{x}` and `x.to_s` write of the value of the expression, which is its text for a string, so
      # `x.to_s` is written as `x` is
      private def printed(node)

        case node
        when ::Parfe::AST::StatementsNode
          body = node.body
          first = body[0]
          return body.size == 1 && first ? printed(first) : nil
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          return body ? printed(body) : nil
        when ::Parfe::AST::CallNode
          receiver = node.receiver
          if receiver && node.name == :to_s && node.arguments.empty? && node.block.nil? && !node.safe_navigation && node.type_arguments.empty?
            return printed(receiver)
          end
        end
        term = expression(node)
        term ? ::Parfe::TypeChecker::BlockFormula::Printed.new(term: term) : written(node)
      end

      private def read(node)
        term = expression(node)
        term ? ::Parfe::TypeChecker::BlockFormula::Read.new(term: term) : nil
      end

      # The formula of the expression, or nil for one that a formula does not say
      private def expression(node)

        case node
        when ::Parfe::AST::StatementsNode
          body = node.body
          first = body[0]
          body.size == 1 && first ? expression(first) : nil
        when ::Parfe::AST::ParenthesesNode
          body = node.body
          body ? expression(body) : nil
        when ::Parfe::AST::NilNode
          ::Parfe::AST::Spec::Nil.new(location: node.location)
        when ::Parfe::AST::TrueNode
          ::Parfe::AST::Spec::Literal.new(value: true, location: node.location)
        when ::Parfe::AST::FalseNode
          ::Parfe::AST::Spec::Literal.new(value: false, location: node.location)
        when ::Parfe::AST::IntegerNode, ::Parfe::AST::SymbolNode
          ::Parfe::AST::Spec::Literal.new(value: node.value, location: node.location)
        when ::Parfe::AST::SelfNode
          ::Parfe::AST::Spec::Self.new(location: node.location)
        when ::Parfe::AST::LocalVariableReadNode
          if @values.key?(node.name)
            @read << node.name
          end
          @values[node.name] || (@names.include?(node.name) ? ::Parfe::AST::Spec::Variable.new(name: node.name, location: node.location) : nil)
        when ::Parfe::AST::InstanceVariableReadNode
          ::Parfe::AST::Spec::InstanceVariable.new(receiver: nil, name: node.name, location: node.location)
        when ::Parfe::AST::AndNode
          joined(:"∧", node)
        when ::Parfe::AST::OrNode
          joined(:"∨", node)
        when ::Parfe::AST::IfNode
          condition = expression(node.predicate)
          statements = node.statements
          subsequent = node.subsequent
          then_branch = statements ? expression(statements) : nil
          else_statements = subsequent.is_a?(::Parfe::AST::ElseNode) ? subsequent.statements : nil
          else_branch = subsequent.is_a?(::Parfe::AST::IfNode) ? expression(subsequent) : (else_statements ? expression(else_statements) : nil)
          unless condition && then_branch && else_branch
            return nil
          end
          ::Parfe::AST::Spec::If.new(condition: condition, then_branch: then_branch, else_branch: else_branch, location: node.location)
        when ::Parfe::AST::CallNode
          call(node)
        when ::Parfe::AST::ConstantReadNode, ::Parfe::AST::ConstantPathNode
          path = constant(node)
          path ? ::Parfe::AST::Spec::Constant.new(type: path, location: node.location) : nil
        when ::Parfe::AST::NewNode
          created(node)
        else
          nil
        end
      end

      # The name of a class or a module, or nil of a constant of the value of an expression
      private def constant(node)

        if node.is_a?(::Parfe::AST::ConstantReadNode)
          return ::Parfe::AST::Types::Name.new(path: [node.name].freeze, absolute: false, arguments: [].freeze, location: node.location)
        end
        parent = node.parent
        unless parent
          return ::Parfe::AST::Types::Name.new(path: [node.name].freeze, absolute: true, arguments: [].freeze, location: node.location)
        end
        outer = parent.is_a?(::Parfe::AST::ConstantReadNode) || parent.is_a?(::Parfe::AST::ConstantPathNode) ? constant(parent) : nil
        outer ? outer.with(path: outer.path + [node.name].freeze, location: node.location) : nil
      end

      # A value of a `data` that the code of a formula makes, with the values of its fields in their order
      private def created(node)

        written = node.type
        unless node.positional && written.is_a?(::Parfe::AST::Types::Name)
          return nil
        end
        arguments = ::Array.new()
        node.arguments.each do |argument_node|
          argument = expression(argument_node)
          unless argument
            return nil
          end
          arguments << argument
        end
        ::Parfe::AST::Spec::Data.new(type: written, arguments: arguments, location: node.location, created: true)
      end

      # `a && b` and `a || b`
      private def joined(operator, node)

        left = expression(node.left)
        right = expression(node.right)
        left && right ? ::Parfe::AST::Spec::Binary.new(operator: operator, left: left, right: right, location: node.location) : nil
      end

      # An operator of the formulas, a reader, or a method with a formula. `x.to_s` is none: it gives a string, whose
      # text a formula says.
      private def call(node)

        unless node.block.nil? && !node.safe_navigation && node.type_arguments.empty?
          return nil
        end
        if node.name == :to_s && node.arguments.empty?
          return nil
        end
        receiver_node = node.receiver
        receiver = receiver_node ? expression(receiver_node) : ::Parfe::AST::Spec::Self.new(location: node.location)
        unless receiver
          return nil
        end
        arguments = ::Array.new()
        node.arguments.each do |argument_node|
          argument = expression(argument_node)
          unless argument
            return nil
          end
          arguments << argument
        end
        location = node.location
        argument = arguments[0]
        if receiver_node && arguments.empty?
          case node.name
          when :!
            return ::Parfe::AST::Spec::Unary.new(operator: :"¬", operand: receiver, location: location)
          when :-@
            return ::Parfe::AST::Spec::Unary.new(operator: :-, operand: receiver, location: location)
          when :nil?
            return ::Parfe::AST::Spec::Comparison.new(operands: [receiver, ::Parfe::AST::Spec::Nil.new(location: location)].freeze, operators: [:"="].freeze, location: location)
          end
        end
        if receiver_node && arguments.size == 1 && argument
          compared = ::Parfe::TypeChecker::BlockFormula::COMPARISONS[node.name]
          if compared
            return ::Parfe::AST::Spec::Comparison.new(operands: [receiver, argument].freeze, operators: [compared].freeze, location: location)
          end
          if ::Parfe::TypeChecker::BlockFormula::ARITHMETIC.include?(node.name)
            return ::Parfe::AST::Spec::Binary.new(operator: node.name, left: receiver, right: argument, location: location)
          end
        end
        ::Parfe::AST::Spec::Call.new(receiver: receiver, name: node.name, name_location: node.name_location, arguments: arguments, location: location)
      end
    end
  end
end
