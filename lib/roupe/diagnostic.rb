# shareable_constant_value: literal

module Roupe
  # An error in a program, at a location in its source
  Diagnostic = ::Data.define(:message, :location)

  class Diagnostic
    def to_s
      "#{location}: #{message}"
    end
  end
end
