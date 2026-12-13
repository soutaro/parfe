module Roupe
  module TypeChecker
    # Reads the body of a block as a formula. A block of one expression that a formula says too, as
    # `{ |entry| entry.kind == :deposit }`, is the function of its parameters that the formula is, `entry.kind = :deposit`:
    # the contract of a method of `extern` calls it, `blk(x)`. The expression reads the variables, `self`, and the
    # instance variables, calls the readers and the methods with formulas, compares with `==`, `!=`, `<`, `<=`, `>`,
    # `>=`, and `nil?`, computes with `+`, `-`, `*`, `/`, and `%`, and joins with `&&`, `||`, `!`, and `if`.
    #
    # What the formula says is what the expression gives only where `Verifier` reads it as a formula that the program
    # runs, as `check!` does: with `=` of the values whose `==` it is, and without the names of the specifications,
    # which the checker asks of each formula of a block that it reads.
    class BlockFormula
      # The operators of the formulas for the methods that compare
      COMPARISONS = { :== => :"=", :!= => :"≠", :< => :<, :<= => :"≤", :> => :>, :>= => :"≥" }.freeze

      ARITHMETIC = [:+, :-, :*, :/, :%].freeze

      # `names` are the variables that the expression reads: the parameters of the block and the variables of the
      # method
      def initialize(names)
        @names = names
      end

      # The names of the parameters of the block, or nil for a block that takes more than values by their names
      def self.parameters(block)
        parameters = block.parameters
        unless parameters
          return []
        end
        unless parameters.optionals.empty? && parameters.rest.nil? && parameters.keywords.empty? && parameters.keyword_rest.nil? && parameters.block.nil?
          return nil
        end
        names = parameters.requireds.filter_map { |parameter| parameter.is_a?(AST::RequiredParameterNode) && parameter.type.nil? ? parameter.name : nil }
        names.size == parameters.requireds.size ? names : nil
      end

      # The formula of the expression, or nil for one that a formula does not say
      def term(node)
        case node
        when AST::StatementsNode
          body = node.body
          first = body[0]
          body.size == 1 && first ? term(first) : nil
        when AST::ParenthesesNode
          body = node.body
          body ? term(body) : nil
        when AST::NilNode
          AST::Spec::Nil.new(location: node.location)
        when AST::TrueNode
          AST::Spec::Literal.new(value: true, location: node.location)
        when AST::FalseNode
          AST::Spec::Literal.new(value: false, location: node.location)
        when AST::IntegerNode, AST::SymbolNode
          AST::Spec::Literal.new(value: node.value, location: node.location)
        when AST::SelfNode
          AST::Spec::Self.new(location: node.location)
        when AST::LocalVariableReadNode
          @names.include?(node.name) ? AST::Spec::Variable.new(name: node.name, location: node.location) : nil
        when AST::InstanceVariableReadNode
          AST::Spec::InstanceVariable.new(receiver: nil, name: node.name, location: node.location)
        when AST::AndNode
          joined(:"∧", node.left, node.right, node.location)
        when AST::OrNode
          joined(:"∨", node.left, node.right, node.location)
        when AST::IfNode
          condition = term(node.predicate)
          statements = node.statements
          subsequent = node.subsequent
          then_branch = statements ? term(statements) : nil
          else_statements = subsequent.is_a?(AST::ElseNode) ? subsequent.statements : nil
          else_branch = subsequent.is_a?(AST::IfNode) ? term(subsequent) : (else_statements ? term(else_statements) : nil)
          unless condition && then_branch && else_branch
            return nil
          end
          AST::Spec::If.new(condition: condition, then_branch: then_branch, else_branch: else_branch, location: node.location)
        when AST::CallNode
          call(node)
        else
          nil
        end
      end

      private def joined(operator, left_node, right_node, location)
        left = term(left_node)
        right = term(right_node)
        left && right ? AST::Spec::Binary.new(operator: operator, left: left, right: right, location: location) : nil
      end

      # An operator of the formulas, a reader, or a method with a formula
      private def call(node)
        unless node.block.nil? && !node.safe_navigation && node.type_arguments.empty?
          return nil
        end
        receiver_node = node.receiver
        receiver = receiver_node ? term(receiver_node) : AST::Spec::Self.new(location: node.location)
        unless receiver
          return nil
        end
        arguments = []
        node.arguments.each do |argument_node|
          argument = term(argument_node)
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
            return AST::Spec::Unary.new(operator: :"¬", operand: receiver, location: location)
          when :-@
            return AST::Spec::Unary.new(operator: :-, operand: receiver, location: location)
          when :nil?
            return AST::Spec::Comparison.new(operands: [receiver, AST::Spec::Nil.new(location: location)], operators: [:"="], location: location)
          end
        end
        if receiver_node && arguments.size == 1 && argument
          compared = COMPARISONS[node.name]
          if compared
            return AST::Spec::Comparison.new(operands: [receiver, argument], operators: [compared], location: location)
          end
          if ARITHMETIC.include?(node.name)
            return AST::Spec::Binary.new(operator: node.name, left: receiver, right: argument, location: location)
          end
        end
        AST::Spec::Call.new(receiver: receiver, name: node.name, name_location: node.name_location, arguments: arguments, location: location)
      end
    end
  end
end
