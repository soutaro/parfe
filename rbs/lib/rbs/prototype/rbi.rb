# frozen_string_literal: true

# Takes the place of `rbs/prototype/rbi` of the gem: the file of the gem, with a `type_of0` that makes the type of a
# type application with its arguments, where that of the gem adds them to the type after it makes it, which the types
# of the port, frozen, do not take, and with a `push_class` and a `push_module` that make the declaration after its
# members are read, where those of the gem add them to the declaration, which those of the port, frozen, do not take
# either. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/prototype/rbi.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }

module RBS
  module Prototype
    class RBI
      module FrozenTypes
        def type_of0(type_node, variables:)
          # The other nodes are not of a type application
          return super unless call_node?(type_node, name: :[], receiver: ->(_) { true })

          receiver = type_node.children[0]
          if [:CONST, :COLON2, :COLON3].include?(receiver.type) && const_to_name(receiver).to_s.delete_prefix("::") == "T::Class"
            return Types::Bases::Any.new(location: nil)
          end

          type = type_of(receiver, variables: variables)
          type.is_a?(Types::ClassInstance) or raise
          args = type.args.dup
          each_arg(type_node.children[2]) do |arg|
            args << type_of(arg, variables: variables)
          end
          Types::ClassInstance.new(name: type.name, args: args, location: type.location)
        end
      end

      prepend FrozenTypes

      module FrozenDeclarations
        def push_class(name, super_class, comment:)
          class_decl = OpenDeclaration.new(
            AST::Declarations::Class.new(
              name: const_to_name(name),
              super_class: super_class && AST::Declarations::Class::Super.new(name: const_to_name(super_class), args: [], location: nil),
              type_params: [],
              members: [],
              annotations: [],
              location: nil,
              comment: comment
            )
          )

          push_open(class_decl) { yield }
        end

        def push_module(name, comment:)
          module_decl = OpenDeclaration.new(
            AST::Declarations::Module.new(
              name: const_to_name(name),
              type_params: [],
              members: [],
              annotations: [],
              location: nil,
              self_types: [],
              comment: comment
            )
          )

          push_open(module_decl) { yield }
        end

        private

        # Reads the members of the class or the module in the block, and adds its declaration where that of the gem is
        # added before them
        def push_open(open)
          modules << open
          @contexts << Context.new(singleton: false, visibility: :public)
          @emitted_visibility[open.object_id] = :public

          begin
            yield
          ensure
            @contexts.pop
            modules.pop
          end

          append_decl open.close
        end
      end

      prepend FrozenDeclarations
    end
  end
end
