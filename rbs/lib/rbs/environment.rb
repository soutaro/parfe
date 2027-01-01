# frozen_string_literal: true

# Takes the place of `rbs/environment` of the gem: the file of the gem, whose environment asks the names of the port what
# is declared and what a name means, has the tables of the port, and gives the declarations of a file absolute names by
# the port. The rest of the environment, which goes through the files, and resolves the names in those of Ruby, is that
# of the gem. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/environment.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }
require_relative "../../build/loader"

module RBS
  class Environment
    # The contexts of the gem, `[outer, TypeName | false]` or nil, and those of the port
    module Contexts
      def self.read(context)
        return unless context

        outer, inner = context
        RBS::Resolver::Context.new(outer: read(outer), module_name: inner || nil)
      end

      def self.write(context) = context && [write(context.outer), context.module_name || false]
    end

    class SingleEntry
      # The entries that the port makes have the contexts of the port
      module Contextual
        def context
          context = super
          context.is_a?(RBS::Resolver::Context) ? Contexts.write(context) : context
        end
      end

      prepend Contextual
    end

    class ClassAliasEntry
      def old_name = decl.old_name
    end

    class ModuleAliasEntry
      def old_name = decl.old_name
    end

    class Names
      # What the aliases mean whose old names are relative, as their names were not resolved
      class Resolver
        def initialize(env)
          @env = env
          @results = {}
        end

        def resolve(name)
          @results.fetch(name) do
            @results[name] = RBS::Resolver::TypeNameResolver.build(@env).resolve_namespace(name, context: nil)
          end
        end
      end
    end

    module Port
      attr_reader :names

      def initialize
        super
        take(Names.new(Names::Resolver.new(self)))
      end

      # The entries of a copy are its own: a class that is declared again in it has the declaration in the copy only
      def initialize_copy(other)
        super
        take(Names.new(Names::Resolver.new(self)))
        other.class_decls.each_value do |entry|
          names.declare_all(entry.declarations.zip(entry.surroundings).map { |decl, context| Placed.new(name: entry.name, context: context, decl: decl) })
        end
        [other.class_alias_decls, other.constant_decls, other.interface_decls, other.type_alias_decls, other.global_decls].each do |table|
          names.declare_all(table.each_value.map { |entry| Placed.new(name: table.equal?(other.global_decls) ? nil : entry.name, context: Contexts.read(entry.context), decl: entry.decl) })
        end
      end

      def constant_entry(type_name, normalized: false)
        normalized ? names.normalized_constant(type_name) : names.constant(type_name)
      end

      def module_name?(name) = names.module_name?(name)

      def type_name?(name) = names.type_name?(name)

      def normalize_module_name?(name) = names.normalize_module(name)

      def normalize_type_name?(name) = names.normalize(name)

      def insert_rbs_decl(decl, context:, namespace:)
        names.declare_all(Placed.list(decl, namespace, Contexts.read(context)))
      end

      def insert_ruby_decl(decl, context:, namespace:)
        names.declare_all(placed(decl, namespace, Contexts.read(context)))
      end

      # The declarations of a file with absolute names, by the names that its `use` directives give. `resolver` is a
      # `TypeNameResolver`, or the recorder of what the absolute names depend on, which has it before they are made: the
      # port stops the program where a name depends on another.
      def resolve_signature(resolver, table, dirs, decls, only: nil)
        map = UseMap.new(table: table)
        dirs.grep(AST::Directives::Use) { |dir| dir.clauses.each { |clause| map.build_map(clause) } }
        uses = map.uses
        if resolver.is_a?(TypeNameDependencies::Recorder)
          within = resolver.record(uses, only ? decls.select { |decl| only.member?(decl) } : decls)
          resolver = resolver.resolver
        end
        scope = RBS::Resolver::Scope.new(resolver, uses, nil, within)
        [dirs, decls.map { |decl| only && !only.member?(decl) ? decl : Absolute.resolve(decl, scope) }]
      end

      private

      # The tables are those of the names, which the methods of the gem read
      def take(names)
        @names = names
        @class_decls = names.class_table
        @class_alias_decls = names.alias_table
        @constant_decls = names.constant_table
        @interface_decls = names.interface_table
        @type_alias_decls = names.type_alias_table
        @global_decls = names.global_table
      end

      # As `Placed.list`, of a declaration in a file of Ruby
      def placed(decl, namespace, context)
        written =
          case decl
          when AST::Ruby::Declarations::ClassDecl then decl.class_name
          when AST::Ruby::Declarations::ModuleDecl then decl.module_name
          when AST::Ruby::Declarations::ConstantDecl then decl.constant_name
          when AST::Ruby::Declarations::ClassModuleAliasDecl then decl.new_name
          else raise "Unknown Ruby declaration type: #{decl.class}"
          end
        name = written.with_prefix(namespace)
        found = [Placed.new(name: name, context: context, decl: decl)]
        if decl.respond_to?(:each_decl)
          inner = RBS::Resolver::Context.new(outer: context, module_name: name)
          decl.each_decl { |member| found.concat(placed(member, name.to_namespace, inner)) }
        end
        found
      end
    end

    prepend Port
  end
end
