# frozen_string_literal: true

# Takes the place of `rbs/ast/declarations` of the gem: the classes of the port, with what the callers of the gem expect
# of them and Parfe does not write. No proof reads this file.

require_relative "members"

module RBS
  module AST
    module Declarations
      class Class
        class Super
          def to_json(state = nil)
            {
              name: name,
              args: args,
              location: location
            }.to_json(state)
          end
        end

        # `each_member`, `each_decl`, `each_mixin` without a block
        module Enumerators
          def each_member(&block)
            block ? super : enum_for(:each_member)
          end

          def each_decl(&block)
            block ? super : enum_for(:each_decl)
          end

          def each_mixin(&block)
            block ? super : enum_for(:each_mixin)
          end
        end

        prepend Enumerators

        # The value with other values of the fields that are given
        def update(**fields)
          with(**fields)
        end

        def to_json(state = nil)
          {
            declaration: :class,
            name: name,
            type_params: type_params,
            members: members,
            super_class: super_class,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Module
        class Self
          # The value with other values of the fields that are given
          def update(**fields)
            with(**fields)
          end

          def to_json(state = nil)
            {
              name: name,
              args: args,
              location: location
            }.to_json(state)
          end
        end

        class SingletonSelf
          # The value with other values of the fields that are given
          def update(**fields)
            with(**fields)
          end

          def to_json(state = nil)
            {
              singleton: true,
              name: name,
              location: location
            }.to_json(state)
          end
        end

        # `each_member`, `each_decl`, `each_mixin` without a block
        module Enumerators
          def each_member(&block)
            block ? super : enum_for(:each_member)
          end

          def each_decl(&block)
            block ? super : enum_for(:each_decl)
          end

          def each_mixin(&block)
            block ? super : enum_for(:each_mixin)
          end
        end

        prepend Enumerators

        # The value with other values of the fields that are given
        def update(**fields)
          with(**fields)
        end

        def to_json(state = nil)
          {
            declaration: :module,
            name: name,
            type_params: type_params,
            members: members,
            self_types: self_types,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Interface
        # `each_mixin` without a block
        module Enumerators
          def each_mixin(&block)
            block ? super : enum_for(:each_mixin)
          end
        end

        prepend Enumerators

        # The value with other values of the fields that are given
        def update(**fields)
          with(**fields)
        end

        def to_json(state = nil)
          {
            declaration: :interface,
            name: name,
            type_params: type_params,
            members: members,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class TypeAlias
        def to_json(state = nil)
          {
            declaration: :alias,
            name: name,
            type_params: type_params,
            type: type,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Constant
        # `new` of the gem takes nil as no annotations
        module NoAnnotations
          def initialize(name:, type:, location:, comment:, annotations: [])
            super(name: name, type: type, location: location, comment: comment, annotations: annotations || [])
          end
        end

        prepend NoAnnotations

        def to_json(state = nil)
          {
            declaration: :constant,
            name: name,
            type: type,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Global
        def to_json(state = nil)
          {
            declaration: :global,
            name: name,
            type: type,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class ClassAlias
        # `new` of the gem takes the old name as it is written where it is not given
        module Unresolved
          def initialize(new_name:, old_name:, location:, comment:, annotations: [], unresolved_old_name: old_name)
            super
          end
        end

        prepend Unresolved

        def to_json(state = nil)
          {
            declaration: :class_alias,
            new_name: new_name,
            old_name: old_name,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class ModuleAlias
        # `new` of the gem takes the old name as it is written where it is not given
        module Unresolved
          def initialize(new_name:, old_name:, location:, comment:, annotations: [], unresolved_old_name: old_name)
            super
          end
        end

        prepend Unresolved

        def to_json(state = nil)
          {
            declaration: :module_alias,
            new_name: new_name,
            old_name: old_name,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end
    end
  end
end
