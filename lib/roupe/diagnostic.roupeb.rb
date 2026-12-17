# shareable_constant_value: literal

module Roupe
  # An error in a program, at a location in its source
  ::Roupe::Diagnostic = ::Data.define(:message, :location); class ::Roupe::Diagnostic; def initialize(message:, location:) = super(message: message.freeze, location: location)
    def to_s
      "#{location}: #{message}"
    end
  end
end
