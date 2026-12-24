# frozen_string_literal: true

# Takes the place of `rbs/prototype/rbi` of the gem: the file of the gem, with a `type_of0` that makes the type of a
# type application with its arguments, where that of the gem adds them to the type after it makes it, which the types
# of the port, frozen, do not take. No proof reads this file.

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
    end
  end
end
