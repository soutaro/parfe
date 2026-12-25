# frozen_string_literal: true

# Takes the place of `rbs/prototype/runtime` of the gem: the file of the gem, with a `merge_rbs` that makes a method
# type of a class that writes its source, where that of the gem gives a method type a `to_s` of its own after it makes
# it, which the method types of the port, frozen, do not take. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/prototype/runtime.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }

module RBS
  module Prototype
    class Runtime
      # A method type that is written as its source
      class WrittenMethodType < MethodType
        def to_s
          location or raise
          location.source
        end
      end

      module FrozenTypes
        def merge_rbs(module_name, members, instance: nil, singleton: nil)
          if merge
            if env.class_decls[module_name.absolute!]
              # @type var kind: AST::Members::MethodDefinition::kind
              case
              when instance
                method = builder.build_instance(module_name.absolute!).methods[instance]
                method_name = instance
                kind = :instance
              when singleton
                method = builder.build_singleton(module_name.absolute!).methods[singleton]
                method_name = singleton
                kind = :singleton
              else
                raise
              end

              if method
                members << AST::Members::MethodDefinition.new(
                  name: method_name,
                  overloads: method.method_types.map {|type|
                    AST::Members::MethodDefinition::Overload.new(
                      annotations: [],
                      method_type: WrittenMethodType.new(**type.to_h)
                    )
                  },
                  kind: kind,
                  location: nil,
                  comment: method.comments[0],
                  annotations: method.annotations,
                  overloading: false,
                  visibility: nil
                )
                return
              end
            end

            yield
          else
            yield
          end
        end
      end

      prepend FrozenTypes
    end
  end
end
