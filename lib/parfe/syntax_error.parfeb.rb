# shareable_constant_value: literal

module Parfe
  class SyntaxError


    attr_reader :location

    def initialize(message, location)
      super(message)
      @location = location
    end
  end
end
