# frozen_string_literal: true

# Takes the place of `rbs/environment/module_entry` of the gem: the entry of the port, whose declarations are added with their
# contexts, and are given with or without a block. No proof reads this file.

require_relative "../../../build/loader"

module RBS
  class Environment
    class ModuleEntry
      # The declarations with the contexts that they are in, which the port does not read
      module Contexts
        attr_reader :context_decls

        def initialize(name)
          @context_decls = []
          super
        end
      end

      prepend Contexts

      def <<(context_decl)
        context_decls << context_decl
        add_decl(context_decl.last)
        self
      end

      def each_decl
        return enum_for(:each_decl) unless block_given?

        context_decls.each { |_, decl| yield decl }
      end
    end
  end
end
