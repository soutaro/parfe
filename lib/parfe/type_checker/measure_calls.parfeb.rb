# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # The calls of the measures in the terms of the measures: which measures call each other, and where.
    #
    # A measure calls itself directly, or through the measures that it calls. The measures that call each other are a
    # group, and each of them is a function of the queries, which a query says what it is of the arguments that it is
    # called with (`Recursions`). A call of a measure of its group is a site: the condition where it is called, of the
    # branches of `if` and of the operands of `∧`, `∨`, and `⇒` on its left, is where `decreases` is proved to decrease.
    class MeasureCalls



      # What is around a call: no quantifier, sum, or comprehension, comprehensions only, `∃` only, or another of them


      # What names a value around a call: a `let`, or a comprehension, whose variable is an element of its sequence, or a
      # key of its map, with its value


      # A call of a measure of the group in the term of a measure: `node` is the `Spec::Call`, or the `Spec::Variable` of
      # a measure without parameters. `conditions` are the `Condition`s where it is called, `lets` the `Spec::Let`s
      # and the comprehensions around it, outermost first, and `within` is what is around it of the quantifiers, the
      # sums, and the comprehensions.
      ::Parfe::TypeChecker::MeasureCalls::Site = ::Data.define(:callee, :node, :conditions, :lets, :within); class ::Parfe::TypeChecker::MeasureCalls::Site; def initialize(callee:, node:, conditions:, lets:, within:) = super(callee: callee, node: node, conditions: conditions.freeze, lets: lets.freeze, within: within)






      end

      # `formula` holds where the call is, or does not when `holds` is false. `lets` is the number of the `Spec::Let`s
      # and the comprehensions of the site around it.
      ::Parfe::TypeChecker::MeasureCalls::Condition = ::Data.define(:formula, :holds, :lets); class ::Parfe::TypeChecker::MeasureCalls::Condition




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
        terms.each { |term| walk(term, definition, bound_names(definition), [].freeze, [].freeze, :nothing, found) }
        # The variable is read in a block, so it is not new there
        found.dup
      end

      # The groups, by the names of their measures: the measures that call each other, of a measure that calls itself or
      # of more than one measure
      private def groups_of_measures
        definitions = @definitions.measure_definitions
        numbers = ::Hash.new()
        (0...definitions.size).each { |number| numbers[definitions.fetch(number).name] = number }
        calls = ::Set.new()
        (0...definitions.size).each do |caller|
          found = ::Array.new()
          walk_terms(definitions.fetch(caller), found)
          found.each do |site|
            callee = numbers[site.callee.name]
            if callee
              calls << ::Parfe::CallGroups::Call.new(caller: caller, callee: callee)
            end
          end
        end
        groups = ::Hash.new()
        ::Parfe::TypeChecker::MeasureCalls.recursive_groups(definitions.size, calls.dup).each do |group|
          ordered = group.map { |number| definitions.fetch(number) }.freeze
          ordered.each { |member| groups[member.name] = ordered }
        end
        # The variable is read in a block, so it is not new there
        groups.dup
      end

      # The numbers below `count` that call each other, by the calls of `CallGroups`, of a number that calls itself or
      # of more than one number: each group in the order of the numbers, and the groups in the order of their first
      # numbers
      def self.recursive_groups(count, calls); calls.freeze
        found = ::Parfe::CallGroups.of(count, calls)
        seen = ::Hash.new()
        groups = ::Array.new()
        (0...count).each do |number|
          rank = found.ranks.fetch(number)
          if found.recursive.include?(rank) && !seen.key?(rank)
            seen[rank] = true
            groups << (number...count).to_a.select { |other| found.ranks.fetch(other) == rank }.freeze
          end
        end
        # The variable is read in a block, so it is not new there
        groups.dup
      end

      # Whether the term has a comprehension
      def self.comprehension?(node)

        case node
        when ::Parfe::AST::Spec::Comprehension, ::Parfe::AST::Spec::Entries
          true
        when ::Parfe::AST::Spec::Quantifier
          node.binders.any? { |binder| comprehension?(binder.domain) } || comprehension?(node.body)
        when ::Parfe::AST::Spec::Sum
          node.binders.any? { |binder| comprehension?(binder.domain) } || comprehension?(node.body)
        when ::Parfe::AST::Spec::Binary
          comprehension?(node.left) || comprehension?(node.right)
        when ::Parfe::AST::Spec::Unary
          comprehension?(node.operand)
        when ::Parfe::AST::Spec::Range
          comprehension?(node.left) || comprehension?(node.right)
        when ::Parfe::AST::Spec::Comparison
          node.operands.any? { |operand| comprehension?(operand) }
        when ::Parfe::AST::Spec::Is
          comprehension?(node.subject)
        when ::Parfe::AST::Spec::If
          comprehension?(node.condition) || comprehension?(node.then_branch) || comprehension?(node.else_branch)
        when ::Parfe::AST::Spec::Let
          comprehension?(node.value) || comprehension?(node.body)
        when ::Parfe::AST::Spec::Call
          comprehension?(node.receiver) || node.arguments.any? { |argument| comprehension?(argument) }
        when ::Parfe::AST::Spec::InstanceVariable
          comprehension?(node.receiver)
        when ::Parfe::AST::Spec::Post
          comprehension?(node.subject)
        when ::Parfe::AST::Spec::Sequence
          node.elements.any? { |element| comprehension?(element) }
        when ::Parfe::AST::Spec::Set
          node.elements.any? { |element| comprehension?(element) }
        when ::Parfe::AST::Spec::Map
          node.entries.any? { |entry| comprehension?(entry.key) || comprehension?(entry.value) }
        when ::Parfe::AST::Spec::Data
          node.arguments.any? { |argument| comprehension?(argument) }
        else
          false
        end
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
          walk(definition.node.body, definition, bound_names(definition), [].freeze, [].freeze, :nothing, found)
          return
        end
        rules.each do |rule|
          bound = ::Parfe::TypeChecker::MeasureCalls.rule_variables(rule)
          rule.conclusion.arguments.each { |argument| walk(argument, definition, bound, [].freeze, [].freeze, :nothing, found) }
          walk(rule.premises, definition, bound, [].freeze, [].freeze, :nothing, found)
          walk(rule.value, definition, bound, [].freeze, [].freeze, :nothing, found)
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

      # The formulas that the premises of a rule, or those of a lemma, join with `∧`, in their order
      def self.conjuncts(node)

        if node.is_a?(::Parfe::AST::Spec::Binary) && node.operator == :"∧"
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
        unless conjunct.is_a?(::Parfe::AST::Spec::Comparison) && conjunct.operators == [:"="].freeze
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
        when ::Parfe::AST::Spec::Variable
          found[node.name] = true
        when ::Parfe::AST::Spec::Binary
          variables(node.left, found)
          variables(node.right, found)
        when ::Parfe::AST::Spec::Unary
          variables(node.operand, found)
        when ::Parfe::AST::Spec::Call
          receiver = node.receiver
          if receiver
            variables(receiver, found)
          end
          node.arguments.each { |argument| variables(argument, found) }
        when ::Parfe::AST::Spec::Sequence
          node.elements.each { |element| variables(element, found) }
        when ::Parfe::AST::Spec::Set
          node.elements.each { |element| variables(element, found) }
        when ::Parfe::AST::Spec::Data
          node.arguments.each { |argument| variables(argument, found) }
        end
      end

      # The calls of the measures in the node, with the conditions where they are
      private def walk(node, definition, bound, conditions, lets, within, found); conditions.freeze; lets.freeze


        case node
        when ::Parfe::AST::Spec::Quantifier
          inner = bound.dup
          node.binders.each do |binder|
            walk(binder.domain, definition, inner, conditions, lets, within, found)
            inner[binder.name] = true
          end
          walk(node.body, definition, inner, conditions, lets, node.kind == :exists && within != :every ? :some : :every, found)
        when ::Parfe::AST::Spec::Sum
          inner = bound.dup
          node.binders.each do |binder|
            walk(binder.domain, definition, inner, conditions, lets, within, found)
            inner[binder.name] = true
          end
          walk(node.body, definition, inner, conditions, lets, :every, found)
        when ::Parfe::AST::Spec::Comprehension, ::Parfe::AST::Spec::Entries
          walk(node.binder.domain, definition, bound, conditions, lets, within, found)
          inner = bound.dup
          inner[node.binder.name] = true
          item = node.is_a?(::Parfe::AST::Spec::Entries) ? node.value : nil
          if item
            inner[item] = true
          end
          # A call in comprehensions only is of an element of each sequence, which is named as a `let` is
          only = within == :nothing || within == :each
          walk(node.body, definition, inner, conditions, only ? lets + [node].freeze : lets, only ? :each : :every, found)
        when ::Parfe::AST::Spec::Binary
          walk(node.left, definition, bound, conditions, lets, within, found)
          case node.operator
          when :"∧", :"⇒"
            walk(node.right, definition, bound, conditions + [::Parfe::TypeChecker::MeasureCalls::Condition.new(formula: node.left, holds: true, lets: lets.size)].freeze, lets, within, found)
          when :"∨"
            walk(node.right, definition, bound, conditions + [::Parfe::TypeChecker::MeasureCalls::Condition.new(formula: node.left, holds: false, lets: lets.size)].freeze, lets, within, found)
          else
            walk(node.right, definition, bound, conditions, lets, within, found)
          end
        when ::Parfe::AST::Spec::Unary
          walk(node.operand, definition, bound, conditions, lets, within, found)
        when ::Parfe::AST::Spec::Range
          walk(node.left, definition, bound, conditions, lets, within, found)
          walk(node.right, definition, bound, conditions, lets, within, found)
        when ::Parfe::AST::Spec::Comparison
          node.operands.each { |operand| walk(operand, definition, bound, conditions, lets, within, found) }
        when ::Parfe::AST::Spec::Is
          walk(node.subject, definition, bound, conditions, lets, within, found)
        when ::Parfe::AST::Spec::If
          walk(node.condition, definition, bound, conditions, lets, within, found)
          walk(node.then_branch, definition, bound, conditions + [::Parfe::TypeChecker::MeasureCalls::Condition.new(formula: node.condition, holds: true, lets: lets.size)].freeze, lets, within, found)
          walk(node.else_branch, definition, bound, conditions + [::Parfe::TypeChecker::MeasureCalls::Condition.new(formula: node.condition, holds: false, lets: lets.size)].freeze, lets, within, found)
        when ::Parfe::AST::Spec::Let
          walk(node.value, definition, bound, conditions, lets, within, found)
          inner = bound.dup
          inner[node.name] = true
          walk(node.body, definition, inner, conditions, lets + [node].freeze, within, found)
        when ::Parfe::AST::Spec::Call
          receiver = node.receiver
          if receiver
            walk(receiver, definition, bound, conditions, lets, within, found)
          end
          node.arguments.each { |argument| walk(argument, definition, bound, conditions, lets, within, found) }
          callee = receiver.nil? && !bound.key?(node.name) ? @definitions.resolve_measure(node.name, definition.scopes) : nil
          if callee
            found << ::Parfe::TypeChecker::MeasureCalls::Site.new(callee: callee, node: node, conditions: conditions, lets: lets, within: within)
          end
        when ::Parfe::AST::Spec::Variable
          callee = bound.key?(node.name) ? nil : @definitions.resolve_measure(node.name, definition.scopes)
          if callee
            found << ::Parfe::TypeChecker::MeasureCalls::Site.new(callee: callee, node: node, conditions: conditions, lets: lets, within: within)
          end
        when ::Parfe::AST::Spec::InstanceVariable
          receiver = node.receiver
          if receiver
            walk(receiver, definition, bound, conditions, lets, within, found)
          end
        when ::Parfe::AST::Spec::Post
          walk(node.subject, definition, bound, conditions, lets, within, found)
        when ::Parfe::AST::Spec::Sequence
          node.elements.each { |element| walk(element, definition, bound, conditions, lets, within, found) }
        when ::Parfe::AST::Spec::Set
          node.elements.each { |element| walk(element, definition, bound, conditions, lets, within, found) }
        when ::Parfe::AST::Spec::Map
          node.entries.each do |entry|
            walk(entry.key, definition, bound, conditions, lets, within, found)
            walk(entry.value, definition, bound, conditions, lets, within, found)
          end
        when ::Parfe::AST::Spec::Data
          node.arguments.each { |argument| walk(argument, definition, bound, conditions, lets, within, found) }
        end
      end
    end
  end
end
