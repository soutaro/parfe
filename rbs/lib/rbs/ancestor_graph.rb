# frozen_string_literal: true

# Takes the place of `rbs/ancestor_graph` of the gem: the graph of the port, with the parents of the classes, the
# modules, and the interfaces of an environment of the gem. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class AncestorGraph
    module Port
      attr_reader :env, :ancestor_builder

      def initialize(env:, ancestor_builder: DefinitionBuilder::AncestorBuilder.new(env: env))
        @env = env
        @ancestor_builder = ancestor_builder
        super(parents: Port.parents(env, ancestor_builder))
      end

      # The parents of each node that has some
      def self.parents(env, builder)
        parents = {}
        env.class_decls.each_key do |name|
          parents[InstanceNode.new(type_name: name)] = nodes(builder.one_instance_ancestors(name))
          parents[SingletonNode.new(type_name: name)] = nodes(builder.one_singleton_ancestors(name))
        end
        env.interface_decls.each_key do |name|
          parents[InstanceNode.new(type_name: name)] = nodes(builder.one_interface_ancestors(name))
        end
        parents.reject { |_, nodes| nodes.empty? }.freeze
      end

      def self.nodes(ancestors)
        ancestors.each_ancestor.to_set do |ancestor|
          case ancestor
          when Definition::Ancestor::Instance then InstanceNode.new(type_name: ancestor.name)
          when Definition::Ancestor::Singleton then SingletonNode.new(type_name: ancestor.name)
          end
        end.freeze
      end
    end

    prepend Port

    def each_parent(node, &block)
      return enum_for(:each_parent, node) unless block
      parents[node]&.each(&block)
    end

    def each_child(node, &block)
      return enum_for(:each_child, node) unless block
      children[node]&.each(&block)
    end

    def each_ancestor(node, &block)
      return enum_for(:each_ancestor, node) unless block
      ancestors(node).each(&block)
    end

    def each_descendant(node, &block)
      return enum_for(:each_descendant, node) unless block
      descendants(node).each(&block)
    end
  end
end
