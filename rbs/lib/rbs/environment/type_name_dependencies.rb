# frozen_string_literal: true

# Takes the place of `rbs/environment/type_name_dependencies` of the gem: the table of what the absolute names of each
# file depend on, which the port says and compares with the changes of an environment. No proof reads this file.

require_relative "../namespace"

module RBS
  class Environment
    class TypeNameDependencies
      # Records what the absolute names of a file depend on. Those of a file of Ruby, which the gem resolves, are
      # recorded where they are resolved.
      class Recorder
        attr_reader :resolver, :type_names, :namespaces

        def initialize(resolver)
          @resolver = resolver
          @type_names = Set[]
          @namespaces = Set[]
          @results = {}.compare_by_identity
        end

        def resolve(type_name, context:)
          results = (@results[context] ||= {})
          results.fetch(type_name) do
            found = @resolver.look_up(type_name, context)
            @type_names.merge(found.names)
            results[type_name] = found.type_name
          end
        end

        # What the absolute names of the declarations of a file of signatures depend on
        def record(uses, decls)
          names = {}.compare_by_identity
          decls.each { |decl| Written.declaration(decl, nil, names) }
          names.each do |context, written|
            written.each { |name| @type_names.merge(@resolver.look_up(uses.resolve?(name) || name, context).names) }
          end
          uses.list.each { |use| @namespaces << use.namespace if use.is_a?(UseMap::Every) } unless decls.empty?
          RBS::Resolver::Dependencies.new(type_names: @type_names, namespaces: @namespaces)
        end
      end

      # The type names that declarations are written with, in the modules around them
      module Written
        extend self

        def declaration(decl, context, names)
          here = (names[context] ||= Set[])
          case decl
          when AST::Declarations::Class, AST::Declarations::Module
            around = context ? context.module_name.to_namespace : Namespace.root
            inside = RBS::Resolver::Context.new(outer: context, module_name: decl.name.with_prefix(around))
            inner = (names[inside] ||= Set[])
            params(decl.type_params, inner)
            if decl.is_a?(AST::Declarations::Class)
              application(decl.super_class, here) if decl.super_class
            else
              decl.self_types.each { |type| application(type, inner) }
            end
            decl.members.each { |member| member(member, inside, inner, names) }
          when AST::Declarations::Interface
            params(decl.type_params, here)
            decl.members.each { |member| member(member, context, here, names) }
          when AST::Declarations::TypeAlias
            params(decl.type_params, here)
            type(decl.type, here)
          when AST::Declarations::Constant
            type(decl.type, here)
          when AST::Declarations::Global
            type(decl.type, names[nil] ||= Set[])
          when AST::Declarations::ClassAlias, AST::Declarations::ModuleAlias
            here << decl.old_name
          end
        end

        private

        def member(member, context, here, names)
          case member
          when AST::Members::MethodDefinition
            member.overloads.each do |overload|
              params(overload.method_type.type_params, here)
              function(overload.method_type.type, here)
              block = overload.method_type.block or next
              function(block.type, here)
              type(block.self_type, here) if block.self_type
            end
          when AST::Members::Mixin
            application(member, here)
          when AST::Members::Var, AST::Members::Attribute
            type(member.type, here)
          when AST::Members::Base
            # The members without types
          else
            declaration(member, context, names)
          end
        end

        def function(function, here)
          return type(function.return_type, here) unless function.is_a?(Types::Function)
          function.each_param { |param| type(param.type, here) }
          type(function.return_type, here)
        end

        def params(params, here)
          params.each do |param|
            [param.upper_bound_type, param.lower_bound_type, param.default_type].each { |ty| type(ty, here) if ty }
          end
        end

        def application(item, here)
          here << item.name
          item.args.each { |ty| type(ty, here) } if item.respond_to?(:args)
        end

        def type(ty, here)
          case ty
          when Types::Bases::Base, Types::Variable, Types::Literal
            # The types without type names
          when Types::Application
            here << ty.name
            ty.args.each { |arg| type(arg, here) }
          when Types::Optional
            type(ty.type, here)
          when Types::Union, Types::Intersection, Types::Tuple
            ty.types.each { |inner| type(inner, here) }
          else
            ty.each_type { |inner| type(inner, here) }
          end
        end
      end

      # The dependencies of each file that has some, by its path
      attr_reader :files

      def initialize
        @files = {}
      end

      def initialize_copy(other)
        @files = other.files.dup
      end

      # The names and the namespaces of the files that have some, as the gem has them
      def type_names = files.transform_values(&:type_names).reject { |_, names| names.empty? }

      def namespaces = files.transform_values(&:namespaces).reject { |_, spaces| spaces.empty? }

      # The resolver of an environment whose aliases are as they are written
      def resolver(env)
        keep(env.sources.reject { |source| source.declarations.empty? }.to_set { |source| source.buffer.name })
        unresolved(env)
      end

      def record(source, resolver, merge:)
        recorder = Recorder.new(resolver)
        result = yield recorder
        type_names, namespaces = recorder.type_names, recorder.namespaces
        path = source.buffer.name
        if merge && (before = files[path])
          type_names |= before.type_names
          namespaces |= before.namespaces
        end
        if type_names.empty? && namespaces.empty?
          delete(path)
        else
          files[path] = RBS::Resolver::Dependencies.new(type_names: type_names, namespaces: namespaces)
        end
        result
      end

      def delete(path)
        files.delete(path)
      end

      def keep(paths)
        files.select! { |path, _| paths.include?(path) }
      end

      # The files whose absolute names depend on what changes between the two environments
      def affected_paths(old_env, new_env, except:)
        changes = changes(old_env, new_env)
        paths = Set[]
        files.each { |path, within| paths << path if !except.include?(path) && within.affected?(changes) }
        paths
      end

      def changed_type_names(old_env, new_env)
        changes(old_env, new_env).type_names.dup
      end

      private

      def changes(old_env, new_env)
        old, now = unresolved(old_env), unresolved(new_env)
        RBS::Resolver::Changes.between(old, types(old), now, types(now))
      end

      # The type names that the `use` directives with `*` read, which the aliases of modules are too
      def types(resolver)
        (resolver.names | resolver.module_aliases.keys).freeze
      end

      def unresolved(env)
        names = Set[]
        [env.class_decls, env.interface_decls, env.type_alias_decls].each { |decls| names.merge(decls.keys) }
        aliases = env.class_alias_decls.transform_values { |entry| [entry.decl.unresolved_old_name, entry.context] }
        RBS::Resolver::TypeNameResolver.new(names, aliases)
      end
    end
  end
end
