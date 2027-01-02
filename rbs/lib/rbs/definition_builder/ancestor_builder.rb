# frozen_string_literal: true

# Takes the place of `rbs/definition_builder/ancestor_builder` of the gem: the builder of the port, which puts the
# ancestors of a class, a module, or an interface in their order, with what each of them says of itself, its type
# parameters and the classes, the modules, and the interfaces that it inherits and mixes in, read by the builder of the
# gem. No proof reads this file.

require_relative "../../../build/loader"

module RBS
  class DefinitionBuilder
    ported = remove_const(:AncestorBuilder)
    require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/definition_builder/ancestor_builder.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }
    ported.const_set(:Original, remove_const(:AncestorBuilder))
    const_set(:AncestorBuilder, ported)

    class AncestorBuilder
      # What the declarations of an environment say of each class, module, and interface itself, which the proofs take
      # not to change: the builder of the gem reads them
      class Declared
        def initialize(env)
          @env = env
          @builder = Original.new(env: env)
          @instances = {}
          @singletons = {}
          @interfaces = {}
        end

        def class_params(name) = @env.class_decls[name]&.type_params

        def class?(name) = @env.class_decls.key?(name)

        def interface_params(name)
          entry = @env.interface_decls[name] or return
          params = entry.decl.type_params
          params.frozen? ? params : params.dup.freeze
        end

        # Where the class, the module, or the interface is declared, and where the superclass of a class is written
        def location(name)
          entry = @env.class_decls[name] and return entry.primary_decl.location
          @env.interface_decls[name]&.decl&.location
        end

        def super_location(name)
          entry = @env.class_decls[name]
          entry.primary_decl.super_class&.location if entry.is_a?(Environment::ClassEntry)
        end

        def one_instance_ancestors(name)
          @instances[name] ||= Declared.one(@builder.one_instance_ancestors(name))
        end

        def one_singleton_ancestors(name)
          @singletons[name] ||= Declared.one(@builder.one_singleton_ancestors(name))
        end

        def one_interface_ancestors(name)
          @interfaces[name] ||= Declared.one(@builder.one_interface_ancestors(name))
        end

        # What the builder of the gem gives, as a value of the port, which freezes the arrays: the builder is of this
        # object only, and does not change them once it gives them
        def self.one(ancestors)
          OneAncestors.new(
            type_name: ancestors.type_name,
            params: ancestors.params,
            super_class: ancestors.super_class,
            self_types: ancestors.self_types,
            included_modules: ancestors.included_modules,
            included_interfaces: ancestors.included_interfaces,
            prepended_modules: ancestors.prepended_modules,
            extended_modules: ancestors.extended_modules,
            extended_interfaces: ancestors.extended_interfaces
          )
        end
      end

      class OneAncestors
        # The values that the builder of the gem makes, which tests compare with those that it gives
        def self.class_instance(type_name:, params:, super_class:) = Declared.one(Original::OneAncestors.class_instance(type_name:, params:, super_class:))

        def self.singleton(type_name:, super_class:) = Declared.one(Original::OneAncestors.singleton(type_name:, super_class:))

        def self.module_instance(type_name:, params:) = Declared.one(Original::OneAncestors.module_instance(type_name:, params:))

        def self.interface(type_name:, params:) = Declared.one(Original::OneAncestors.interface(type_name:, params:))

        # An enumerator where no block is given, as the gem
        module Enumerators
          def each_ancestor = block_given? ? super : enum_for(:each_ancestor)

          def each_self_type = block_given? ? super : enum_for(:each_self_type)

          def each_included_module = block_given? ? super : enum_for(:each_included_module)

          def each_included_interface = block_given? ? super : enum_for(:each_included_interface)

          def each_prepended_module = block_given? ? super : enum_for(:each_prepended_module)

          def each_extended_module = block_given? ? super : enum_for(:each_extended_module)

          def each_extended_interface = block_given? ? super : enum_for(:each_extended_interface)
        end

        prepend Enumerators
      end

      module Port
        def initialize(env:)
          super(env: env, declared: Declared.new(env))
        end

        # `building_ancestors` of the gem is of its own calls: the port keeps those that are being read itself
        def instance_ancestors(type_name, building_ancestors: []) = super(type_name)

        def singleton_ancestors(type_name, building_ancestors: []) = super(type_name)

        def interface_ancestors(type_name, building_ancestors: []) = super(type_name)
      end

      prepend Port
    end
  end
end
