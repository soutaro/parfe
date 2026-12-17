# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The calls of the measures in the terms of the measures: which measures call each other, and where.
    #
    # A measure calls itself directly, or through the measures that it calls. The measures that call each other are a
    # group, and each of them is a function of the queries, which a query says what it is of the arguments that it is
    # called with (`Recursions`). A call of a measure of its group is a site: the condition where it is called, of the
    # branches of `if` and of the operands of `∧`, `∨`, and `⇒` on its left, is where `decreases` is proved to decrease.
    class MeasureCalls



      # A call of a measure of the group in the term of a measure: `node` is the `Spec::Call`, or the `Spec::Variable` of
      # a measure without parameters. `conditions` are the `Condition`s where it is called, `lets` the `Spec::Let`s
      # around it, outermost first, and `quantified` is whether a quantifier, a sum, or a comprehension is around it.
      ::Roupe::TypeChecker::MeasureCalls::Site = ::Data.define(:callee, :node, :conditions, :lets, :quantified); class ::Roupe::TypeChecker::MeasureCalls::Site; def initialize(callee:, node:, conditions:, lets:, quantified:) = super(callee: callee, node: node, conditions: conditions.freeze, lets: lets.freeze, quantified: quantified)






      end

      # `formula` holds where the call is, or does not when `holds` is false. `lets` is the number of the `Spec::Let`s
      # of the site around it.
      ::Roupe::TypeChecker::MeasureCalls::Condition = ::Data.define(:formula, :holds, :lets); class ::Roupe::TypeChecker::MeasureCalls::Condition




      end

      def initialize(definitions)
        @definitions = definitions
        @groups = nil
      end

      # The measures of the group of the measure, in the order they are declared, or nil when it does not call itself
      def group(definition)

        groups = @groups
        unless groups
          groups = groups_of_measures
          @groups = groups
        end
        (groups[definition.name]).freeze
      end

      # The calls in the term of the measure of the measures of its group
      def sites(definition, group)
        names = ::Hash.new()
        group.each { |member| names[member.name] = member }
        found = ::Array.new()
        walk_terms(definition, found)
        found.select { |site| names.key?(site.callee.name) }
      end

      # The calls of the measures in the terms, which are written in the measure
      def calls(terms, definition)
        found = ::Array.new()
        terms.each { |term| walk(term, definition, bound_names(definition), [].freeze, [].freeze, false, found) }
        # The variable is read in a block, so it is not new there
        found.dup
      end

      # The groups, by the names of their measures: the strongly connected components of the calls, by Tarjan's
      # algorithm, of a measure that calls itself or of more than one measure
      private def groups_of_measures
        definitions = @definitions.measure_definitions
        numbers = ::Hash.new()
        (0...definitions.size).each { |number| numbers[definitions.fetch(number).name] = number }
        edges = ::Array.new()
        definitions.each do |definition|
          found = ::Array.new()
          walk_terms(definition, found)
          callees = ::Array.new()
          found.each do |site|
            number = numbers[site.callee.name]
            if number && !callees.include?(number)
              callees << number
            end
          end
          edges << callees.freeze
        end
        groups = ::Hash.new()
        ::Roupe::TypeChecker::MeasureCalls::Tarjan.components(edges).each do |component|
          first = component.fetch(0)
          if component.size > 1 || edges.fetch(first).include?(first)
            ordered = component.sort.map { |number| definitions.fetch(number) }.freeze
            ordered.each { |member| groups[member.name] = ordered }
          end
        end
        # The variable is read in a block, so it is not new there
        groups.dup
      end

      private def bound_names(definition)
        names = ::Hash.new()
        definition.node.parameters.each { |parameter| names[parameter.name] = true }
        names
      end

      # The calls in the term of the measure, or in the rules of a least predicate, whose variables are the names of
      # their conclusions
      private def walk_terms(definition, found)

        rules = definition.node.rules
        unless rules
          walk(definition.node.body, definition, bound_names(definition), [].freeze, [].freeze, false, found)
          return
        end
        rules.each do |rule|
          bound = ::Roupe::TypeChecker::MeasureCalls.rule_variables(rule)
          rule.conclusion.arguments.each { |argument| walk(argument, definition, bound, [].freeze, [].freeze, false, found) }
          walk(rule.premises, definition, bound, [].freeze, [].freeze, false, found)
          walk(rule.value, definition, bound, [].freeze, [].freeze, false, found)
        end
      end

      # The names of the variables of a rule: those of its conclusion, and those that the equations of its premises
      # give, as `full` of `placed(n) = full`
      def self.rule_variables(rule)
        bound = ::Hash.new()
        rule.conclusion.arguments.each { |argument| variables(argument, bound) }
        conjuncts(rule.premises).each do |conjunct|
          equation = binding(conjunct, bound)
          if equation
            variables(equation.fetch(0), bound)
          end
        end
        bound.dup
      end

      # The formulas that the premises of a rule join with `∧`, in their order
      def self.conjuncts(node)

        if node.is_a?(::Roupe::AST::Spec::Binary) && node.operator == :"∧"
          return conjuncts(node.left) + conjuncts(node.right)
        end
        found = ::Array.new()
        if node
          found << node
        end
        found
      end

      # The term of an equation of the premises of a rule that names variables that are not `bound` yet, and the term of
      # the other side, whose names are, as `full` and `placed(n)` of `placed(n) = full`, or nil
      def self.binding(conjunct, bound)
        unless conjunct.is_a?(::Roupe::AST::Spec::Comparison) && conjunct.operators == [:"="].freeze
          return nil
        end
        left, right = conjunct.operands
        left_names = ::Hash.new()
        right_names = ::Hash.new()
        variables(left, left_names)
        variables(right, right_names)
        left_new = left_names.keys.any? { |name| !bound.key?(name) }
        right_new = right_names.keys.any? { |name| !bound.key?(name) }
        if left_new && !right_new
          [left, right].freeze
        elsif right_new && !left_new
          [right, left].freeze
        end
      end

      # The names of the variables in a term of the conclusion of a rule, without the names that are called
      def self.variables(node, found)


        case node
        when ::Roupe::AST::Spec::Variable
          found[node.name] = true
        when ::Roupe::AST::Spec::Binary
          variables(node.left, found)
          variables(node.right, found)
        when ::Roupe::AST::Spec::Unary
          variables(node.operand, found)
        when ::Roupe::AST::Spec::Call
          receiver = node.receiver
          if receiver
            variables(receiver, found)
          end
          node.arguments.each { |argument| variables(argument, found) }
        when ::Roupe::AST::Spec::Sequence
          node.elements.each { |element| variables(element, found) }
        when ::Roupe::AST::Spec::Set
          node.elements.each { |element| variables(element, found) }
        when ::Roupe::AST::Spec::Data
          node.arguments.each { |argument| variables(argument, found) }
        end
      end

      # The calls of the measures in the node, with the conditions where they are
      private def walk(node, definition, bound, conditions, lets, quantified, found); conditions.freeze; lets.freeze


        case node
        when ::Roupe::AST::Spec::Quantifier
          inner = bound.dup
          node.binders.each do |binder|
            walk(binder.domain, definition, inner, conditions, lets, quantified, found)
            inner[binder.name] = true
          end
          walk(node.body, definition, inner, conditions, lets, true, found)
        when ::Roupe::AST::Spec::Sum
          inner = bound.dup
          node.binders.each do |binder|
            walk(binder.domain, definition, inner, conditions, lets, quantified, found)
            inner[binder.name] = true
          end
          walk(node.body, definition, inner, conditions, lets, true, found)
        when ::Roupe::AST::Spec::Comprehension
          walk(node.binder.domain, definition, bound, conditions, lets, quantified, found)
          inner = bound.dup
          inner[node.binder.name] = true
          walk(node.body, definition, inner, conditions, lets, true, found)
        when ::Roupe::AST::Spec::Binary
          walk(node.left, definition, bound, conditions, lets, quantified, found)
          case node.operator
          when :"∧", :"⇒"
            walk(node.right, definition, bound, conditions + [::Roupe::TypeChecker::MeasureCalls::Condition.new(formula: node.left, holds: true, lets: lets.size)].freeze, lets, quantified, found)
          when :"∨"
            walk(node.right, definition, bound, conditions + [::Roupe::TypeChecker::MeasureCalls::Condition.new(formula: node.left, holds: false, lets: lets.size)].freeze, lets, quantified, found)
          else
            walk(node.right, definition, bound, conditions, lets, quantified, found)
          end
        when ::Roupe::AST::Spec::Unary
          walk(node.operand, definition, bound, conditions, lets, quantified, found)
        when ::Roupe::AST::Spec::Range
          walk(node.left, definition, bound, conditions, lets, quantified, found)
          walk(node.right, definition, bound, conditions, lets, quantified, found)
        when ::Roupe::AST::Spec::Comparison
          node.operands.each { |operand| walk(operand, definition, bound, conditions, lets, quantified, found) }
        when ::Roupe::AST::Spec::Is
          walk(node.subject, definition, bound, conditions, lets, quantified, found)
        when ::Roupe::AST::Spec::If
          walk(node.condition, definition, bound, conditions, lets, quantified, found)
          walk(node.then_branch, definition, bound, conditions + [::Roupe::TypeChecker::MeasureCalls::Condition.new(formula: node.condition, holds: true, lets: lets.size)].freeze, lets, quantified, found)
          walk(node.else_branch, definition, bound, conditions + [::Roupe::TypeChecker::MeasureCalls::Condition.new(formula: node.condition, holds: false, lets: lets.size)].freeze, lets, quantified, found)
        when ::Roupe::AST::Spec::Let
          walk(node.value, definition, bound, conditions, lets, quantified, found)
          inner = bound.dup
          inner[node.name] = true
          walk(node.body, definition, inner, conditions, lets + [node].freeze, quantified, found)
        when ::Roupe::AST::Spec::Call
          receiver = node.receiver
          if receiver
            walk(receiver, definition, bound, conditions, lets, quantified, found)
          end
          node.arguments.each { |argument| walk(argument, definition, bound, conditions, lets, quantified, found) }
          callee = receiver.nil? && !bound.key?(node.name) ? @definitions.resolve_measure(node.name, definition.scopes) : nil
          if callee
            found << ::Roupe::TypeChecker::MeasureCalls::Site.new(callee: callee, node: node, conditions: conditions, lets: lets, quantified: quantified)
          end
        when ::Roupe::AST::Spec::Variable
          callee = bound.key?(node.name) ? nil : @definitions.resolve_measure(node.name, definition.scopes)
          if callee
            found << ::Roupe::TypeChecker::MeasureCalls::Site.new(callee: callee, node: node, conditions: conditions, lets: lets, quantified: quantified)
          end
        when ::Roupe::AST::Spec::InstanceVariable
          receiver = node.receiver
          if receiver
            walk(receiver, definition, bound, conditions, lets, quantified, found)
          end
        when ::Roupe::AST::Spec::Post
          walk(node.subject, definition, bound, conditions, lets, quantified, found)
        when ::Roupe::AST::Spec::Sequence
          node.elements.each { |element| walk(element, definition, bound, conditions, lets, quantified, found) }
        when ::Roupe::AST::Spec::Set
          node.elements.each { |element| walk(element, definition, bound, conditions, lets, quantified, found) }
        when ::Roupe::AST::Spec::Map
          node.entries.each do |entry|
            walk(entry.key, definition, bound, conditions, lets, quantified, found)
            walk(entry.value, definition, bound, conditions, lets, quantified, found)
          end
        when ::Roupe::AST::Spec::Data
          node.arguments.each { |argument| walk(argument, definition, bound, conditions, lets, quantified, found) }
        end
      end

      # Tarjan's algorithm for the strongly connected components of a graph, whose vertices are the integers below the
      # size of `edges`, and whose edges from a vertex are the vertices of its element
      class Tarjan







        # The components, each after those that its vertices reach, with the vertices of each in the order they are left
        def self.components(edges); edges.freeze
          state = ::Roupe::TypeChecker::MeasureCalls::Tarjan.new(edges)
          vertex = 0
          while vertex < edges.size

            state.visit(vertex, edges.size)
            vertex += 1
          end
          state.components
        end

        def initialize(edges); edges.freeze
          @edges = (edges).freeze
          @index = ::Hash.new()
          @low = ::Hash.new()
          @stack = ::Array.new()
          @on_stack = ::Hash.new()
          @components = ::Array.new()
        end

        def components
          @components.dup
        end

        # Visits the vertex and those that it reaches. `fuel` is the number of the vertices that are not on the path
        # of the visits to it: each visit on the path is of a vertex that was not visited, so it is more than 0 where a
        # visit is of a vertex that was not visited.
        def visit(vertex, fuel)

          if @index.key?(vertex)
            return
          end
          @index[vertex] = @index.size
          @low[vertex] = @index.fetch(vertex)
          @stack << vertex
          @on_stack[vertex] = true
          @edges.fetch(vertex).each do |callee|
            if !@index.key?(callee)
              if fuel < 1
                raise "a path of the visits is longer than the vertices".freeze
              end
              visit(callee, fuel - 1)
              low = @low.fetch(callee)
              if low < @low.fetch(vertex)
                @low[vertex] = low
              end
            elsif @on_stack[callee]
              index = @index.fetch(callee)
              if index < @low.fetch(vertex)
                @low[vertex] = index
              end
            end
          end
          if @low.fetch(vertex) == @index.fetch(vertex)
            component = ::Array.new()
            open = true
            while open

              member = @stack.pop
              if member.nil?
                raise "the vertex is not on the stack".freeze
              end
              @on_stack[member] = false
              component << member
              open = member != vertex
            end
            @components << component.freeze
          end
        end
      end
    end
  end
end
