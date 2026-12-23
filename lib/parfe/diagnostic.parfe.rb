# shareable_constant_value: literal

module Parfe
  # An error in a program, at a location in its source
  ::Parfe::Diagnostic = ::Data.define(:message, :location); class ::Parfe::Diagnostic; def initialize(message:, location:) = super(message: message.freeze, location: location)

  end
end
