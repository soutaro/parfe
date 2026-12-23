# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # The classes and the modules whose methods give `self` to another object, as an argument, a value that is kept,
    # or a result: an object of one of them can be shared while it has an owner. It is read from the bodies of all the
    # methods, once, where the declarations are read.
    class SelfGivers


      # How deep the syntax is read: a type or a body deeper than it is read as one that gives `self`
      DEPTH = 10_000

      def initialize(definitions)
        @definitions = definitions
      end

      # The paths of the classes and the modules whose methods give `self`. The objects of `data` do not change.
      def classes
        # The methods that give their receiver back, as `tap` and `then`: a call of one on `self` has `self` as a value
        handing = ::Hash.new()
        @definitions.class_definitions.each do |definition|
          definition.methods.each do |name, method|
            nodes = method.overload_nodes || [method.node].freeze
            if nodes.any? { |node| node ? self_type_in?(node.return_type, ::Parfe::TypeChecker::SelfGivers::DEPTH) || self_type_in?(node.parameters, ::Parfe::TypeChecker::SelfGivers::DEPTH) : false }
              handing[name] = true
            end
          end
        end
        found = ::Array.new()
        @definitions.class_definitions.each do |definition|
          if definition.kind != :data && definition.methods.values.any? { |method| method_gives_self?(method, handing) }
            found << definition.name
          end
        end
        (found.freeze).freeze
      end

      # Whether the type `self` is in the types of the syntax, as deep as `depth`
      private def self_type_in?(value, depth)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::Types::Self
          true
        when ::Array
          value.any? { |element| self_type_in?(element, depth - 1) }
        when ::Parfe::Location
          false
        when ::Data
          value.to_h.values.any? { |field| self_type_in?(field, depth - 1) }
        else
          false
        end
      end

      private def method_gives_self?(method, handing)
        node = method.node
        body = node ? node.body : nil
        unless node && body
          return false
        end
        # `self` at the end of a method that returns `self` is the receiver, as its caller has it
        if node.return_type.is_a?(::Parfe::AST::Types::Self) && body.is_a?(::Parfe::AST::StatementsNode) && body.body.last.is_a?(::Parfe::AST::SelfNode)
          return body.body.take(body.body.size - 1).any? { |statement| self_given?(statement, handing, ::Parfe::TypeChecker::SelfGivers::DEPTH) }
        end
        self_given?(body, handing, ::Parfe::TypeChecker::SelfGivers::DEPTH)
      end

      # Whether `self` is a value in the code, and not only the receiver of calls, as deep as `depth`
      private def self_given?(value, handing, depth)

        if depth <= 0
          return true
        end
        case value
        when ::Parfe::AST::SelfNode
          true
        when ::Parfe::AST::CallNode
          receiver = value.receiver
          if (receiver.nil? || receiver.is_a?(::Parfe::AST::SelfNode)) && handing.key?(value.name)
            return true
          end
          value.to_h.to_a.any? do |entry|
            name, field = entry
            !(name == :receiver && receiver.is_a?(::Parfe::AST::SelfNode)) && self_given?(field, handing, depth - 1)
          end
        when ::Array
          value.any? { |element| self_given?(element, handing, depth - 1) }
        when ::Parfe::Location
          false
        when ::Data
          value.to_h.values.any? { |field| self_given?(field, handing, depth - 1) }
        else
          false
        end
      end
    end
  end
end
