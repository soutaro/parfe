# frozen_string_literal: true

# Takes the place of `rbs/resolver/type_name_resolver` of the gem: the class of the port, with the contexts, the
# aliases, and the results as the callers of the gem write and read them, and the cache. No proof reads this file.

require_relative "../namespace"

module RBS
  module Resolver
    class TypeNameResolver
      module Compatibility
        # The names are kept as they are given, as the gem keeps them, and an alias is `[old_name, context]`. The port
        # takes no alias of a declared name, or of the name of an interface or a type alias, which `Environment` does
        # not have either.
        def initialize(all_names, aliases)
          @contexts = {}.compare_by_identity
          @equal_contexts = {}
          @pairs = {}.compare_by_identity
          converted = {}
          aliases.each do |name, (old_name, context)|
            raise ArgumentError, "An alias of a declared name: #{name}" if all_names.include?(name)
            raise ArgumentError, "An alias must be a class name: #{name}" unless name.class?
            converted[name] = Alias.new(old_name: old_name, context: resolutions(context)[0])
          end
          super(all_names, converted)
        end

        def resolve(type_name, context:)
          converted, names, = @contexts[context] || resolutions(context)
          names.fetch(type_name) { names[type_name] = super(type_name, context: converted) }
        end

        def look_up(type_name, context)
          converted, _, dependencies = @contexts[context] || resolutions(context)
          dependencies[type_name] ||= super(type_name, converted)
        end

        # `[type_name, names]`, which is frozen, and is one object for a type name in a context
        def resolve_with_dependencies(type_name, context:)
          resolution = look_up(type_name, context)
          @pairs[resolution] ||= [resolution.type_name, resolution.names.to_a.freeze].freeze
        end

        def resolve_namespace(type_name, context:)
          super(type_name, context: resolutions(context)[0])
        end

        private

        # The context of the port, which is given or is that of a context of the gem, `[outer, TypeName | false]` or nil,
        # with what the type names resolve to in it, and with their dependencies. The contexts are looked up as objects
        # first, as a declaration gives one for its names.
        def resolutions(context)
          @contexts[context] ||=
            if context.is_a?(Array)
              outer, inner = context
              resolutions(Context.new(outer: resolutions(outer)[0], module_name: inner || nil))
            else
              @equal_contexts[context] ||= [context, {}, {}].freeze
            end
        end
      end

      prepend Compatibility

      def self.build(env)
        all_names = Set.new
        all_names.merge(env.class_decls.keys)
        all_names.merge(env.interface_decls.keys)
        all_names.merge(env.type_alias_decls.keys)

        aliases = {}
        env.class_alias_decls.each do |name, entry|
          aliases[name] = [entry.decl.old_name, entry.context]
        end

        new(all_names, aliases)
      end
    end
  end
end
