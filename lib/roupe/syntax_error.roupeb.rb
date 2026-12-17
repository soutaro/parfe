# shareable_constant_value: literal

module Roupe
  class SyntaxError < ::StandardError


    attr_reader :location

    def initialize(message, location)
      super(message)
      @location = location
    end
  end
end
