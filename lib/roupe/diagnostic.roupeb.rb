# shareable_constant_value: literal

module Roupe
  class Diagnostic
    def to_s
      "#{location}: #{message}"
    end
  end
end
