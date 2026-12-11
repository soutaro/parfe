module Roupe
  # Checks the types of Roupe programs
  module TypeChecker
    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files. Returns the errors.
    def self.check(environment, programs, sources)
      definitions = ::Roupe::TypeChecker::Definitions.build(environment, programs)
      checker = ::Roupe::TypeChecker::Checker.new(definitions)
      sources.each { |source| checker.check_program(source) }
      checker.close
      definitions.diagnostics + checker.diagnostics
    end
  end
end
