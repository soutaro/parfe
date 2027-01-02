# frozen_string_literal: true

# Takes the place of `rbs/definition_builder/ancestor_builder` of the gem: the builder of the port, which puts the
# ancestors of a class, a module, or an interface in their order, and its reader, which reads what each of them says
# itself, its type parameters and the classes, the modules, and the interfaces that it inherits and mixes in, from the
# declarations. No proof reads this file.

require_relative "../../../build/loader"

module RBS
  class DefinitionBuilder
    class AncestorBuilder
      # What the declarations of an environment say of each class, module, and interface itself, which the proofs take
      # not to change: the reader of the port reads them once for each name, as the gem does
      class Declared
        def initialize(env)
          @env = env
          @reader = Reader.new(env.names)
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
          name = @env.normalize_module_name(name)
          @instances[name] ||= begin
            @env.class_decls.key?(name) or raise "Unknown name for one_instance_ancestors: #{name}"
            @reader.instance(name)
          end
        end

        def one_singleton_ancestors(name)
          name = @env.normalize_module_name(name)
          @singletons[name] ||= begin
            @env.class_decls.key?(name) or raise "Unknown name for one_singleton_ancestors: #{name}"
            @reader.singleton(name)
          end
        end

        def one_interface_ancestors(name)
          @interfaces[name] ||= begin
            @env.interface_decls.key?(name) or raise "Unknown name for one_interface_ancestors: #{name}"
            @reader.interface(name)
          end
        end
      end

      class OneAncestors
        # The values that the builder of the gem begins with, which tests compare with those that it gives. The port
        # freezes the arrays, so those of the caller are copied.
        def self.class_instance(type_name:, params:, super_class:)
          new(
            type_name: type_name,
            params: params.dup,
            super_class: super_class,
            self_types: nil,
            included_modules: [],
            included_interfaces: [],
            prepended_modules: [],
            extended_modules: nil,
            extended_interfaces: nil
          )
        end

        def self.singleton(type_name:, super_class:)
          new(
            type_name: type_name,
            params: nil,
            super_class: super_class,
            self_types: nil,
            included_modules: nil,
            included_interfaces: nil,
            prepended_modules: nil,
            extended_modules: [],
            extended_interfaces: []
          )
        end

        def self.module_instance(type_name:, params:)
          new(
            type_name: type_name,
            params: params.dup,
            super_class: nil,
            self_types: [],
            included_modules: [],
            included_interfaces: [],
            prepended_modules: [],
            extended_modules: nil,
            extended_interfaces: nil
          )
        end

        def self.interface(type_name:, params:)
          new(
            type_name: type_name,
            params: params.dup,
            super_class: nil,
            self_types: nil,
            included_modules: nil,
            included_interfaces: [],
            prepended_modules: nil,
            extended_modules: nil,
            extended_interfaces: nil
          )
        end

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
