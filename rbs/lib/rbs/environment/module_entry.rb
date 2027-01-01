# frozen_string_literal: true

# Takes the place of `rbs/environment/module_entry` of the gem: the entry of the port, whose declarations are added with their
# contexts, and are given with or without a block. No proof reads this file.

require_relative "../../../build/loader"

module RBS
  class Environment
    class ModuleEntry
      # The declarations, each with the context that it is in, `[context, decl]`
      def context_decls = surroundings.map { |context| Contexts.write(context) }.zip(declarations)

      def <<(context_decl)
        context, decl = context_decl
        add_decl(decl, Contexts.read(context))
        self
      end

      def each_decl(&block)
        return enum_for(:each_decl) unless block

        declarations.each(&block)
      end
    end
  end
end
