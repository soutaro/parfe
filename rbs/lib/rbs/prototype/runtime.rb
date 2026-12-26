# frozen_string_literal: true

# Takes the place of `rbs/prototype/runtime` of the gem: the file of the gem, with a `merge_rbs` that makes a method
# type of a class that writes its source, where that of the gem gives a method type a `to_s` of its own after it makes
# it, which the method types of the port, frozen, do not take, and with classes and modules that take their members
# while they are generated, as `OpenDeclaration`, where those of the gem are declarations, which those of the port,
# frozen, do not take them: `decls` gives their declarations. No proof reads this file.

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

      module FrozenDeclarations
        def decls
          OpenDeclaration.close(super)
        end

        def generate_class(mod)
          type_name_absolute = to_type_name(const_name!(mod), full_name: true).absolute!
          type_name = to_type_name(const_name!(mod))
          outer_decls = ensure_outer_module_declarations(mod)

          # Check if a declaration exists for the actual module
          decl = outer_decls.detect do |decl|
            decl.is_a?(OpenDeclaration) && decl.class? && decl.name.name == only_name(mod).to_sym
          end

          unless decl
            if StructGenerator.generatable?(mod)
              decl = OpenDeclaration.new(StructGenerator.new(mod).build_decl)
            elsif DataGenerator.generatable?(mod)
              decl = OpenDeclaration.new(DataGenerator.new(mod).build_decl)
            else
              decl = OpenDeclaration.new(
                AST::Declarations::Class.new(
                  name: to_type_name(only_name(mod)),
                  type_params: type_params(mod),
                  super_class: generate_super_class(mod),
                  members: [],
                  annotations: [],
                  location: nil,
                  comment: nil
                )
              )
            end

            outer_decls << decl
          end

          generate_mixin(mod, decl, type_name, type_name_absolute)

          unless mod < Struct || mod < Data
            generate_methods(mod, type_name, decl.members) unless outline
          end

          generate_constants mod, decl.members
        end

        def generate_module(mod)
          name = const_name(mod)

          unless name
            RBS.logger.warn("Skipping anonymous module #{mod}")
            return
          end

          type_name_absolute = to_type_name(name, full_name: true).absolute!
          type_name = to_type_name(name)
          outer_decls = ensure_outer_module_declarations(mod)

          # Check if a declaration exists for the actual class
          decl = outer_decls.detect do |decl|
            decl.is_a?(OpenDeclaration) && !decl.class? && decl.name.name == only_name(mod).to_sym
          end

          unless decl
            decl = OpenDeclaration.new(
              AST::Declarations::Module.new(
                name: to_type_name(only_name(mod)),
                type_params: type_params(mod),
                self_types: [],
                members: [],
                annotations: [],
                location: nil,
                comment: nil
              )
            )

            outer_decls << decl
          end

          generate_mixin(mod, decl, type_name, type_name_absolute)

          generate_methods(mod, type_name, decl.members) unless outline

          generate_constants mod, decl.members
        end

        def ensure_outer_module_declarations(mod)
          *outer_module_names, _ = const_name!(mod).split(/::/) #=> parent = [A, B], mod = C
          destination = @decls || []

          outer_module_names&.each_with_index do |outer_module_name, i|
            current_name = outer_module_names.take(i+1).join('::')
            outer_module = @modules[current_name]
            outer_decl = destination.detect do |decl|
              case outer_module
              when Class
                decl.is_a?(OpenDeclaration) && decl.class? && decl.name.name == outer_module_name.to_sym
              when Module
                decl.is_a?(OpenDeclaration) && !decl.class? && decl.name.name == outer_module_name.to_sym
              end
            end

            # Insert AST::Declarations if declarations are not added previously
            unless outer_decl
              outer_module or raise

              if outer_module.is_a?(Class)
                outer_decl = OpenDeclaration.new(
                  AST::Declarations::Class.new(
                    name: to_type_name(outer_module_name),
                    type_params: type_params(outer_module),
                    super_class: generate_super_class(outer_module),
                    members: [],
                    annotations: [],
                    location: nil,
                    comment: nil
                  )
                )
              else
                outer_decl = OpenDeclaration.new(
                  AST::Declarations::Module.new(
                    name: to_type_name(outer_module_name),
                    type_params: type_params(outer_module),
                    self_types: [],
                    members: [],
                    annotations: [],
                    location: nil,
                    comment: nil
                  )
                )
              end

              destination << outer_decl
            end

            destination = outer_decl.members
          end

          # Return the array of declarations checked out at the end
          destination
        end
      end

      prepend FrozenDeclarations

      class ValueObjectBase
        module FrozenDeclarations
          def build_decl
            decl = OpenDeclaration.new(
              AST::Declarations::Class.new(
                name: to_type_name(only_name(@target_class)),
                type_params: [],
                super_class: build_super_class,
                members: [],
                annotations: [],
                location: nil,
                comment: nil
              )
            )

            add_decl_members(decl)

            decl.close
          end
        end

        prepend FrozenDeclarations
      end
    end
  end
end
