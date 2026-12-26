# shareable_constant_value: literal

module Parfe
  # The body of a method that is written by its formula only, `def depth → Integer ≜ if self is Leaf then 1 else …`: the
  # code that computes the formula, whose nodes are at the locations of the formula. The type checker checks it as the
  # body of any method, and proves that it returns what the formula is, so nothing is trusted here.
  #
  # The Ruby does not have the models, the measures, the values of the specifications, as `seq⟨T⟩`, the quantifiers, and
  # the sums. A name alone that is not a parameter or a `let` is a method of `self`, and the type checker reports one
  # that is a model or a measure.
  class FormulaBody
    # The first part of the formula that no code computes

    # The names that are called without a receiver


    # The operators of the formulas that are those of Ruby, by the methods that they call
    OPERATORS = { :"=" => :==, :"≠" => :!=, :< => :<, :"≤" => :<=, :> => :>, :"≥" => :>= }.freeze

    # The operators of two terms or two formulas that the Ruby computes, but the comparisons. The elements of an array
    # and the members of a set are the array and the set: `xs->elements + [x]` is `xs + [x]`.
    JOINS = [:"∧", :"∨", :"⇒", :"⇔", :+, :-, :*, :/, :%, :"∪", :"∩", :"⊆", :"∈", :"∉"].freeze

    attr_reader :obstacle

    # The definition of a method with the parameters by the formula, or nil where no code computes it. `written` is the
    # empty body that the method has in an implementation.
    def self.define(parameters, formula, written)
      writer = ::Parfe::FormulaBody.new()
      body = writer.statements(formula, ::Parfe::FormulaBody.parameter_names(parameters))
      writer.obstacle ? nil : ::Parfe::AST::DefinitionNode.new(statements: body, names: writer.names, written: written, location: formula.location)
    end

    # The part of the formula that no code computes, of a method that has no body for it
    def self.obstacle(parameters, formula)
      writer = ::Parfe::FormulaBody.new()
      writer.statements(formula, ::Parfe::FormulaBody.parameter_names(parameters))
      writer.obstacle
    end

    def self.parameter_names(parameters)
      unless parameters
        return [].freeze
      end
      names = ::Array.new()
      parameters.requireds.each do |parameter|
        if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
          names << parameter.name
        end
      end
      parameters.optionals.each { |parameter| names << parameter.name }
      parameters.keywords.each { |parameter| names << parameter.name }
      (names).freeze
    end

    def initialize
      @obstacle = nil
      @names = ::Array.new()
    end

    def names
      @names.uniq
    end

    # The code of a term that is the body of a method or a branch of `if`: `let` is a statement before it
    def statements(node, locals); locals.freeze


      if node.is_a?(::Parfe::AST::Spec::Let)
        declarations(node, locals)
      else
        ::Parfe::AST::StatementsNode.new(body: [expression(node, locals)].freeze, location: node.location)
      end
    end

    private def declarations(node, locals); locals.freeze


      declaration = ::Parfe::AST::LocalVariableDeclarationNode.new(
        kind: :let,
        target: ::Parfe::AST::LocalVariableTargetNode.new(name: node.name, location: node.name_location),
        value: expression(node.value, locals),
        location: node.location
      )
      rest = statements(node.body, (locals + [node.name].freeze).freeze)
      ::Parfe::AST::StatementsNode.new(body: [declaration].freeze + rest.body, location: node.location)
    end

    private def expression(node, locals); locals.freeze


      location = node.location
      case node
      when ::Parfe::AST::Spec::If
        conditional(node, locals)
      when ::Parfe::AST::Spec::Let
        ::Parfe::AST::ParenthesesNode.new(body: declarations(node, locals), location: location)
      when ::Parfe::AST::Spec::Comparison
        comparison(node, locals)
      when ::Parfe::AST::Spec::Binary
        binary(node, locals)
      when ::Parfe::AST::Spec::Unary
        call(expression(node.operand, locals), node.operator == :- ? :-@ : :!, [].freeze, location)
      when ::Parfe::AST::Spec::Is
        if node.type.arguments.empty?
          call(expression(node.subject, locals), :is_a?, [constant(node.type)].freeze, location)
        else
          unwritten(node)
        end
      when ::Parfe::AST::Spec::Variable
        if locals.include?(node.name)
          ::Parfe::AST::LocalVariableReadNode.new(name: node.name, location: location)
        else
          @names << node.name
          call(nil, node.name, [].freeze, location)
        end
      when ::Parfe::AST::Spec::Call
        receiver = node.receiver
        if node.model
          return receiver && node.name == :elements && node.arguments.empty? ? expression(receiver, locals) : unwritten(node)
        end
        if receiver.nil?
          @names << node.name
        end
        called = receiver ? expression(receiver, locals) : nil
        call(called, node.name, node.arguments.map { |argument| expression(argument, locals) }, location)
      when ::Parfe::AST::Spec::Data
        arguments = node.arguments.map { |argument| expression(argument, locals) }
        ::Parfe::AST::NewNode.new(type: node.type, arguments: arguments, block: nil, positional: true, location: location)
      when ::Parfe::AST::Spec::Sequence
        ::Parfe::AST::ArrayNode.new(elements: node.elements.map { |element| expression(element, locals) }, location: location)
      when ::Parfe::AST::Spec::Set
        ::Parfe::AST::SetNode.new(elements: node.elements.map { |element| expression(element, locals) }, location: location)
      when ::Parfe::AST::Spec::EmptySet
        ::Parfe::AST::SetNode.new(elements: [].freeze, location: location)
      when ::Parfe::AST::Spec::Comprehension
        comprehension(node, locals)
      when ::Parfe::AST::Spec::Constant
        constant(node.type)
      when ::Parfe::AST::Spec::Literal
        literal(node)
      when ::Parfe::AST::Spec::Nil
        ::Parfe::AST::NilNode.new(location: location)
      when ::Parfe::AST::Spec::Self
        ::Parfe::AST::SelfNode.new(location: location)
      else
        unwritten(node)
      end
    end

    private def conditional(node, locals); locals.freeze


      condition = expression(node.condition, locals)
      branch = statements(node.then_branch, locals)
      other = node.else_branch
      subsequent =
        if other.is_a?(::Parfe::AST::Spec::If)
          conditional(other, locals)
        else
          ::Parfe::AST::ElseNode.new(statements: statements(other, locals), location: other.location)
        end
      ::Parfe::AST::IfNode.new(predicate: condition, statements: branch, subsequent: subsequent, location: node.location)
    end

    # `a ≤ b < c` is `a <= b && b < c`
    private def comparison(node, locals); locals.freeze


      operands = node.operands.map { |operand| expression(operand, locals) }
      compared = node.operators.each_with_index.map do |operator, index|
        name = ::Parfe::FormulaBody::OPERATORS[operator]
        if name.nil?
          @obstacle ||= node
        end
        call(operands.fetch(index), name || :==, [operands.fetch(index + 1)].freeze, node.location)
      end
      compared.drop(1).reduce(compared.fetch(0)) { |left, right| ::Parfe::AST::AndNode.new(left: left, right: right, location: node.location) }
    end

    private def binary(node, locals); locals.freeze


      unless ::Parfe::FormulaBody::JOINS.include?(node.operator)
        return unwritten(node)
      end
      left = expression(node.left, locals)
      right = expression(node.right, locals)
      location = node.location
      case node.operator
      when :"∧"
        ::Parfe::AST::AndNode.new(left: left, right: right, location: location)
      when :"∨"
        ::Parfe::AST::OrNode.new(left: left, right: right, location: location)
      when :"⇒"
        ::Parfe::AST::OrNode.new(left: call(left, :!, [].freeze, location), right: right, location: location)
      when :"⇔"
        call(left, :==, [right].freeze, location)
      when :"∪"
        call(left, :|, [right].freeze, location)
      when :"∩"
        call(left, :&, [right].freeze, location)
      when :"⊆"
        call(left, :subset?, [right].freeze, location)
      when :"∈"
        call(right, :include?, [left].freeze, location)
      when :"∉"
        call(call(right, :include?, [left].freeze, location), :!, [].freeze, location)
      else
        call(left, node.operator, [right].freeze, location)
      end
    end

    # `[t | x ∈ xs->elements]` is `xs.map { |x| t }`
    private def comprehension(node, locals); locals.freeze


      binder = node.binder
      location = node.location
      parameter = ::Parfe::AST::RequiredParameterNode.new(name: binder.name, name_location: binder.name_location, type: nil, location: binder.name_location)
      parameters = ::Parfe::AST::ParametersNode.new(
        requireds: [parameter].freeze, optionals: [].freeze, rest: nil, keywords: [].freeze, keyword_rest: nil, block: nil, location: binder.name_location
      )
      domain = expression(binder.domain, locals)
      block = ::Parfe::AST::BlockNode.new(parameters: parameters, body: statements(node.body, (locals + [binder.name].freeze).freeze), location: location)
      ::Parfe::AST::CallNode.new(
        receiver: domain, name: :map, name_location: location, type_arguments: [].freeze, type_arguments_location: nil, arguments: [].freeze,
        block: block, safe_navigation: false, location: location
      )
    end

    private def literal(node)

      value = node.value
      location = node.location
      case value
      when ::Integer
        ::Parfe::AST::IntegerNode.new(value: value, location: location)
      when ::Symbol
        ::Parfe::AST::SymbolNode.new(value: value, location: location)
      when true
        ::Parfe::AST::TrueNode.new(location: location)
      when false
        ::Parfe::AST::FalseNode.new(location: location)
      else
        # A literal of a text, which is not a string
        unwritten(node)
      end
    end

    private def constant(node)
      first = node.path.fetch(0)
      start =
        if node.absolute
          ::Parfe::AST::ConstantPathNode.new(parent: nil, name: first, location: node.location)
        else
          ::Parfe::AST::ConstantReadNode.new(name: first, location: node.location)
        end
      node.path.drop(1).reduce(start) do |parent, name|
        ::Parfe::AST::ConstantPathNode.new(parent: parent, name: name, location: node.location)
      end
    end

    private def call(receiver, name, arguments, location); arguments.freeze
      ::Parfe::AST::CallNode.new(
        receiver: receiver, name: name, name_location: location, type_arguments: [].freeze, type_arguments_location: nil, arguments: arguments,
        block: nil, safe_navigation: false, location: location
      )
    end

    private def unwritten(node)

      @obstacle ||= node
      ::Parfe::AST::NilNode.new(location: node.location)
    end
  end
end
