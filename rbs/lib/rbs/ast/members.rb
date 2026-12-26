# frozen_string_literal: true

# Takes the place of `rbs/ast/members` of the gem: the classes of the port, with what the callers of the gem expect of
# them and Parfe does not write. No proof reads this file.

require_relative "../method_type"
require_relative "annotation"
require_relative "comment"

module RBS
  module AST
    module Members
      class MethodDefinition
        class Overload
          # The value with other values of the fields that are given
          def update(**fields)
            with(**fields)
          end

          def to_json(state = nil)
            {
              annotations: annotations,
              method_type: method_type
            }.to_json(state)
          end
        end

        # The value with other values of the fields that are given
        def update(**fields)
          with(**fields)
        end

        def to_json(state = nil)
          {
            member: :method_definition,
            name: name,
            kind: kind,
            overloads: overloads,
            annotations: annotations,
            location: location,
            comment: comment,
            overloading: overloading?,
            visibility: visibility
          }.to_json(state)
        end
      end

      class InstanceVariable
        def to_json(state = nil)
          {
            member: :instance_variable,
            name: name,
            type: type,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class ClassInstanceVariable
        def to_json(state = nil)
          {
            member: :class_instance_variable,
            name: name,
            type: type,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class ClassVariable
        def to_json(state = nil)
          {
            member: :class_variable,
            name: name,
            type: type,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Include
        def to_json(state = nil)
          {
            member: :include,
            name: name,
            args: args,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Extend
        def to_json(state = nil)
          {
            member: :extend,
            name: name,
            args: args,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      class Prepend
        def to_json(state = nil)
          {
            member: :prepend,
            name: name,
            args: args,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end

      module Attribute
        # The value with other values of the fields that are given
        def update(**fields)
          with(**fields)
        end
      end

      class AttrReader
        def to_json(state = nil)
          {
            member: :attr_reader,
            name: name,
            type: type,
            ivar_name: ivar_name,
            kind: kind,
            annotations: annotations,
            location: location,
            comment: comment,
            visibility: visibility
          }.to_json(state)
        end
      end

      class AttrAccessor
        def to_json(state = nil)
          {
            member: :attr_accessor,
            name: name,
            type: type,
            ivar_name: ivar_name,
            kind: kind,
            annotations: annotations,
            location: location,
            comment: comment,
            visibility: visibility
          }.to_json(state)
        end
      end

      class AttrWriter
        def to_json(state = nil)
          {
            member: :attr_writer,
            name: name,
            type: type,
            ivar_name: ivar_name,
            kind: kind,
            annotations: annotations,
            location: location,
            comment: comment,
            visibility: visibility
          }.to_json(state)
        end
      end

      class Public
        def to_json(state = nil)
          { member: :public, location: location }.to_json(state)
        end
      end

      class Private
        def to_json(state = nil)
          { member: :private, location: location }.to_json(state)
        end
      end

      class Alias
        def to_json(state = nil)
          {
            member: :alias,
            new_name: new_name,
            old_name: old_name,
            kind: kind,
            annotations: annotations,
            location: location,
            comment: comment
          }.to_json(state)
        end
      end
    end
  end
end
