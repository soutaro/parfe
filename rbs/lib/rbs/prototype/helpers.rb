# frozen_string_literal: true

# Takes the place of `rbs/prototype/helpers` of the gem: the file of the gem, with a `block_from_body` that adds the
# parameters of the block to a `Types::Function::Builder` and takes its function, where that of the gem adds them to
# a function after it makes it, which the types of the port, frozen, do not take, and with `OpenDeclaration`, which
# takes the members that the files of `prototype` add to a class or a module after they make it. No proof reads this
# file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/prototype/helpers.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }

module RBS
  module Prototype
    module Helpers
      module FrozenTypes
        private

        def block_from_body(node)
          _, args_node, body_node = node.children
          _pre_num, _pre_init, _opt, _first_post, _post_num, _post_init, _rest, _kw, _kwrest, block_var = args_from_node(args_node)

          # @type var body_node: node?
          if body_node
            yields = any_node?(body_node) {|n| n.type == :YIELD }
          end

          if yields || block_var
            required = true

            if body_node
              if any_node?(body_node) {|n| n.type == :FCALL && n.children[0] == :block_given? && !n.children[1] }
                required = false
              end
            end

            if _rest == :* && block_var == :&
              # ... is given
              required = false
            end

            if block_var
              if body_node
                usage = NodeUsage.new(body_node)
                if usage.each_conditional_node.any? {|n| n.type == :LVAR && n.children[0] == block_var }
                  required = false
                end
              end
            end

            if yields
              builder = Types::Function::Builder.new(untyped)

              yields.each do |yield_node|
                array_content = yield_node.children[0]&.children&.compact || []

                # @type var keywords: node?
                positionals, keywords = if keyword_hash?(array_content.last)
                                          [array_content.take(array_content.size - 1), array_content.last]
                                        else
                                          [array_content, nil]
                                        end

                if (diff = positionals.size - builder.required_positionals.size) > 0
                  diff.times do
                    builder.required_positionals << Types::Function::Param.new(
                      type: untyped,
                      name: nil
                    )
                  end
                end

                if keywords
                  keywords.children[0].children.each_slice(2) do |key_node, value_node|
                    if key_node
                      key = key_node.children[0]
                      builder.required_keywords[key] ||=
                        Types::Function::Param.new(
                          type: untyped,
                          name: nil
                        )
                    end
                  end
                end
              end

              function = builder.to_function
            else
              function = Types::UntypedFunction.new(return_type: untyped)
            end


            Types::Block.new(required: required, type: function, self_type: nil)
          end
        end
      end

      prepend FrozenTypes
    end

    # A class or a module that is being made: it takes members and type parameters, where the gem adds them to a
    # declaration after it makes it, which the declarations of the port, frozen, do not take
    class OpenDeclaration
      attr_reader :type_params, :members

      def initialize(declaration)
        @declaration = declaration
        @type_params = declaration.type_params.dup
        @members = declaration.members.dup
      end

      def name
        @declaration.name
      end

      # Whether it is a class, and not a module
      def class?
        @declaration.is_a?(AST::Declarations::Class)
      end

      # The declaration with the members and the type parameters that it has now
      def close
        @declaration.update(type_params: type_params.dup, members: OpenDeclaration.close(members))
      end

      # The members, with the declarations of those that are being made
      def self.close(members)
        members.map { |member| member.is_a?(OpenDeclaration) ? member.close : member }
      end
    end
  end
end
