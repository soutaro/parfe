# frozen_string_literal: true

# Takes the place of `rbs/ast/comment` of the gem: the class of the port, with what the callers of the gem expect of it
# and Parfe does not write. No proof reads this file.

require_relative "../buffer"

module RBS
  module AST
    class Comment
      def to_json(state = nil)
        { string: string, location: location }.to_json(state)
      end
    end
  end
end
