# shareable_constant_value: literal

module Parfe
  module AST
    def self.key(node)
      [node.location.source.name, node.location.start_pos].freeze
    end

    class ElidedNode
      def to_h
        raise "the body at #{location} is not read where another is checked"
      end
    end
  end
end
