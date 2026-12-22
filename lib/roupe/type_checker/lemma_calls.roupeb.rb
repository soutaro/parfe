# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The lemmas that call each other in their proofs, by `assert φ by L(a)`: a group, of which each call is the
    # hypothesis of an induction, whose `decreases` decreases
    class LemmaCalls



      def initialize(definitions)
        @definitions = definitions
        @groups = nil
      end

      # The lemmas of the group of the lemma, in the order they are declared, or nil when it does not call itself
      def group(definition)

        groups = @groups
        unless groups
          groups = groups_of_lemmas
          @groups = groups
        end
        (groups[definition.name]).freeze
      end

      # The strongly connected components of the calls of a lemma that calls itself or of more than one lemma, by the
      # names of their lemmas
      private def groups_of_lemmas
        definitions = @definitions.lemma_definitions
        numbers = ::Hash.new()
        (0...definitions.size).each { |number| numbers[definitions.fetch(number).name] = number }
        edges = ::Array.new()
        definitions.each do |definition|
          found = ::Array.new()
          body = definition.node.body
          if body.is_a?(::Array)
            body.each { |statement| collect(statement, definition, found) }
          end
          callees = ::Array.new()
          found.each do |callee|
            number = numbers[callee.name]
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

      # The lemmas that the statement calls
      private def collect(statement, definition, found)


        case statement
        when ::Roupe::AST::AssertNode
          lemma_used(statement.lemma, definition, found)
        when ::Roupe::AST::ShowNode
          lemma_used(statement.lemma, definition, found)
        when ::Roupe::AST::ProofIfNode
          statement.then_body.each { |inner| collect(inner, definition, found) }
          statement.else_body.each { |inner| collect(inner, definition, found) }
        when ::Roupe::AST::ProofCaseNode
          statement.clauses.each do |clause|
            clause.body.each { |inner| collect(inner, definition, found) }
          end
        end
      end

      # The lemma of `by` of a statement
      private def lemma_used(lemma_use, definition, found)

        callee = lemma_use && @definitions.resolve_lemma(lemma_use.name, definition.scopes)
        if callee
          found << callee
        end
      end
    end
  end
end
