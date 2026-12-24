# frozen_string_literal: true

# Takes the place of `rbs/prototype/rb` of the gem: the file of the gem, with a `function_type_from_body` that adds
# the parameters to a `Types::Function::Builder` and returns its function, where that of the gem adds them to a
# function after it makes it, which the types of the port, frozen, do not take. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/prototype/rb.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }

module RBS
  module Prototype
    class RB
      module FrozenTypes
        def function_type_from_body(node, def_name)
          table_node, args_node, *_ = node.children

          pre_num, _pre_init, opt, _first_post, post_num, _post_init, rest, kw, kwrest, _block = args_from_node(args_node)

          return_type = if def_name == :initialize
                          Types::Bases::Void.new(location: nil)
                        else
                          function_return_type_from_body(node)
                        end

          fun = Types::Function::Builder.new(return_type)

          table_node.take(pre_num).each do |name|
            fun.required_positionals << Types::Function::Param.new(name: name, type: untyped)
          end

          while opt&.type == :OPT_ARG
            lvasgn, opt = opt.children
            name = lvasgn.children[0]
            fun.optional_positionals << Types::Function::Param.new(
              name: name,
              type: param_type(lvasgn.children[1])
            )
          end

          if rest
            rest_name = rest == :* ? nil : rest # `def f(...)` syntax has `*` name
            fun.rest_positionals = Types::Function::Param.new(name: rest_name, type: untyped)
          end

          table_node.drop(fun.required_positionals.size + fun.optional_positionals.size + (fun.rest_positionals ? 1 : 0)).take(post_num).each do |name|
            fun.trailing_positionals << Types::Function::Param.new(name: name, type: untyped)
          end

          while kw
            lvasgn, kw = kw.children
            name, value = lvasgn.children

            case value
            when nil, :NODE_SPECIAL_REQUIRED_KEYWORD
              fun.required_keywords[name] = Types::Function::Param.new(name: nil, type: untyped)
            when RubyVM::AbstractSyntaxTree::Node
              fun.optional_keywords[name] = Types::Function::Param.new(name: nil, type: param_type(value))
            else
              raise "Unexpected keyword arg value: #{value}"
            end
          end

          if kwrest && kwrest.children.any?
            kwrest_name = kwrest.children[0]
            kwrest_name = nil if kwrest_name == :** # `def f(...)` syntax has `**` name
            fun.rest_keywords = Types::Function::Param.new(name: kwrest_name, type: untyped)
          end

          fun.to_function
        end
      end

      prepend FrozenTypes
    end
  end
end
