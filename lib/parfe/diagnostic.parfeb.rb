# shareable_constant_value: literal

module Parfe
  class Diagnostic
    def to_s
      "#{location}: #{message}"
    end
  end
end
