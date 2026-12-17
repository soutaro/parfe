# shareable_constant_value: literal

module Roupe
  # An error in a program, at a location in its source
  ::Roupe::Diagnostic = ::Data.define(:message, :location); class ::Roupe::Diagnostic; def initialize(**fields); super(**fields, message: fields.fetch(:message).freeze); end
    def to_s
      "#{location}: #{message}"
    end
  end
end
