# shareable_constant_value: literal

module Roupe
  class SyntaxError


    attr_reader :location

    def initialize(message, location)
      super(message)
      @location = location
    end
  end
end
