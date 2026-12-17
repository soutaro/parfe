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
        groups[definition.name]
      end

      # The strongly connected components of the calls of a lemma that calls itself or of more than one lemma, by the
      # names of their lemmas
      private def groups_of_lemmas
        definitions = @definitions.lemma_definitions
        calls = ::Hash.new()
        definitions.each do |definition|
          found = ::Array.new()
          collect(definition.node.body || [].freeze, definition, found)
          calls[definition.name] = found.uniq { |callee| callee.name }
        end
        state = ::Roupe::TypeChecker::MeasureCalls::Tarjan.new(calls)
        definitions.each { |definition| state.visit(definition) }
        groups = ::Hash.new()
        state.components.each do |component|
          first = component.fetch(0)
          recursive = component.size > 1 || calls.fetch(first.name).any? { |callee| callee.name == first.name }
          if recursive
            ordered = definitions.select { |definition| component.any? { |member| member.name == definition.name } }
            ordered.each { |member| groups[member.name] = ordered }
          end
        end
        groups
      end

      # The lemmas that the statements call
      private def collect(statements, definition, found)
        statements.each do |statement|
          case statement
          when ::Roupe::AST::AssertNode
            lemma_use = statement.lemma
            callee = lemma_use && @definitions.resolve_lemma(lemma_use.name, definition.scopes)
            if callee
              found << callee
            end
          when ::Roupe::AST::ProofIfNode
            collect(statement.then_body, definition, found)
            collect(statement.else_body, definition, found)
          end
        end
      end
    end
  end
end
