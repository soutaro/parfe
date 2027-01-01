# frozen_string_literal: true

# Takes the place of `rbs/environment` of the gem: the file of the gem, whose environment asks the names of the port what
# is declared and what a name means, and has the tables of the port. The rest of the environment, which walks the
# declarations and resolves the names in them, is that of the gem. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/environment.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }
require_relative "../../build/loader"

module RBS
  class Environment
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

      def initialize_copy(other)
        super
        take(other.names.copy(Names::Resolver.new(self)))
      end

      def constant_entry(type_name, normalized: false)
        normalized ? names.normalized_constant(type_name) : names.constant(type_name)
      end

      def module_name?(name) = names.module_name?(name)

      def type_name?(name) = names.type_name?(name)

      def normalize_module_name?(name) = names.normalize_module(name)

      def normalize_type_name?(name) = names.normalize(name)

      def insert_rbs_decl(decl, context:, namespace:)
        case decl
        when AST::Declarations::Class, AST::Declarations::Module
          name = decl.name.with_prefix(namespace)
          entry = decl.is_a?(AST::Declarations::Class) ? names.open_class(name) : names.open_module(name)

          case entry
          when decl.is_a?(AST::Declarations::Class) ? ClassEntry : ModuleEntry
            entry << [context, decl]
          when ClassEntry, ModuleEntry
            raise DuplicatedDeclarationError.new(name, decl, entry.primary_decl)
          else
            raise DuplicatedDeclarationError.new(name, decl, entry.decl)
          end

          decl.each_decl { |inner| insert_rbs_decl(inner, context: [context, name], namespace: name.to_namespace) }
        when AST::Declarations::Interface
          insert(:add_interface, InterfaceEntry, decl.name.with_prefix(namespace), decl, context)
        when AST::Declarations::TypeAlias
          insert(:add_type_alias, TypeAliasEntry, decl.name.with_prefix(namespace), decl, context)
        when AST::Declarations::Constant
          insert(:add_constant, ConstantEntry, decl.name.with_prefix(namespace), decl, context)
        when AST::Declarations::Global
          insert(:add_global, GlobalEntry, decl.name, decl, context)
        when AST::Declarations::ClassAlias
          insert(:add_alias, ClassAliasEntry, decl.new_name.with_prefix(namespace), decl, context)
        when AST::Declarations::ModuleAlias
          insert(:add_alias, ModuleAliasEntry, decl.new_name.with_prefix(namespace), decl, context)
        end
      end

      def insert_ruby_decl(decl, context:, namespace:)
        case decl
        when AST::Ruby::Declarations::ClassDecl
          name = decl.class_name.with_prefix(namespace)
          insert_ruby_module(names.open_class(name), ClassEntry, name, decl, context)
        when AST::Ruby::Declarations::ModuleDecl
          name = decl.module_name.with_prefix(namespace)
          insert_ruby_module(names.open_module(name), ModuleEntry, name, decl, context)
        when AST::Ruby::Declarations::ConstantDecl
          insert(:add_constant, ConstantEntry, decl.constant_name.with_prefix(namespace), decl, context)
        when AST::Ruby::Declarations::ClassModuleAliasDecl
          entry_class = decl.annotation.is_a?(AST::Ruby::Annotations::ClassAliasAnnotation) ? ClassAliasEntry : ModuleAliasEntry
          insert(:add_alias, entry_class, decl.new_name.with_prefix(namespace), decl, context)
        else
          raise "Unknown Ruby declaration type: #{decl.class}"
        end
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

      def insert(method, entry_class, name, decl, context)
        known = names.public_send(method, name, entry_class.new(name: name, decl: decl, context: context))
        duplicated(name, decl, known) if known
      end

      def insert_ruby_module(entry, entry_class, name, decl, context)
        duplicated(name, decl, entry) unless entry.is_a?(entry_class)

        entry << [context, decl]
        decl.each_decl { |inner| insert_ruby_decl(inner, context: [context, name], namespace: name.to_namespace) }
      end

      def duplicated(name, decl, entry)
        known = entry.is_a?(ClassEntry) || entry.is_a?(ModuleEntry) ? entry.each_decl.to_a : [entry.decl]
        raise DuplicatedDeclarationError.new(name, decl, *known)
      end
    end

    prepend Port
  end
end
