# shareable_constant_value: literal

module Parfe
  # `type` is a Symbol. Keywords and symbols use their canonical spelling (`:def`, `:"→"`, `:"∧"`),
  # so an ASCII alias has the type of the Unicode symbol it stands for, and `value` keeps the source text.
  ::Parfe::Token = ::Data.define(:type, :value, :location, :space_before); class ::Parfe::Token; def initialize(type:, value:, location:, space_before:) = super(type: type, value: value.freeze, location: location, space_before: space_before)
  end
end
