# frozen_string_literal: true

# Takes the place of `rbs/variance_calculator` of the gem: the calculator of the port, with the declarations that it
# reads from a builder of the gem. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class VarianceCalculator
    # The declarations of an environment
    class Signatures
      def initialize(env)
        @env = env
      end

      def variances(name)
        return unless (name = @env.normalize_type_name?(name))

        params =
          if name.class?
            @env.class_decls[name].type_params
          elsif name.interface?
            @env.interface_decls[name].decl.type_params
          else
            @env.type_alias_decls[name].decl.type_params
          end
        params.map(&:variance).freeze
      end
    end

    class Result
      # The methods of the gem that record an occurrence
      def covariant(name)
        add(name, :covariant)
      end

      def contravariant(name)
        add(name, :contravariant)
      end

      def invariant(name)
        add(name, :invariant)
      end

      def each(&block)
        result.each(&block)
      end

      def incompatible?(params)
        names = params.reject { |param| compatible?(param.name, with_annotation: param.variance) }.to_set(&:name)
        names unless names.empty?
      end
    end

    module Port
      attr_reader :builder

      def initialize(builder:)
        super(signatures: Signatures.new(builder.env))
        @builder = builder
      end
    end

    prepend Port

    def env
      builder.env
    end

    def in_method_type(method_type:, variables:)
      in_method(method_type, variables: variables)
    end

    def in_inherit(name:, args:, variables:)
      type = (name.class? ? Types::ClassInstance : Types::Interface).new(name: name, args: args, location: nil)
      in_type(type, variables: variables)
    end

    def in_type_alias(name:)
      env.normalized_type_name!(name)
      decl = env.type_alias_decls[name].decl
      in_type(decl.type, variables: decl.type_params.map(&:name))
    end
  end
end
