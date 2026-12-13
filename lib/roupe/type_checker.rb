module Roupe
  # Checks the types of Roupe programs
  module TypeChecker
    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files, the specifications before the implementations. `linkage` has the methods of the implementations for
    # their declarations in the specifications. Returns the errors.
    def self.check(environment, programs, sources, linkage = Linker::Linkage.new)
      definitions = Definitions.build(environment, programs, linkage)
      checker = Checker.new(definitions)
      sources.each { |source| checker.check_program(source) }
      checker.close
      definitions.diagnostics + checker.diagnostics
    end
  end
end
