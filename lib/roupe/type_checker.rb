module Roupe
  # Checks the types of Roupe programs
  module TypeChecker
    # What the check of the files gives: the errors, and the methods of `extern` that the bodies of the methods call,
    # whose types and contracts the proofs take as they are declared
    Checked = Data.define(:diagnostics, :trusted)

    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files, the specifications before the implementations. `linkage` has the methods of the implementations for
    # their declarations in the specifications. Returns the errors.
    def self.check(environment, programs, sources, linkage = Linker::Linkage.new)
      run(environment, programs, sources, linkage).diagnostics
    end

    # Checks the files as `check` does, and returns what the proofs trusted with the errors
    def self.run(environment, programs, sources, linkage)
      definitions = Definitions.build(environment, programs, linkage)
      checker = Checker.new(definitions)
      sources.each { |source| checker.check_program(source) }
      checker.check_redefining_classes
      checker.check_declared_contracts
      checker.check_hashed_models
      checker.close
      # An error of a measure or of the formula of a method is read where it is declared and where it is called
      Checked.new(diagnostics: (definitions.diagnostics + checker.diagnostics).uniq, trusted: checker.trusted)
    end
  end
end
