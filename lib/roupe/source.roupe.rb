# shareable_constant_value: literal

module Roupe
  # The text of a file, with its name and the byte offsets where its lines begin: the first at 0, and each after the one
  # before it
  ::Roupe::Source = ::Data.define(:name, :content, :line_starts); class ::Roupe::Source; def initialize(name:, content:, line_starts:) = super(name: name.freeze, content: content.freeze, line_starts: line_starts.freeze)










    # The 1-origin number of the line of the byte offset: the line begins at the offset or before it, and the next line
    # after it. It is 0 of a negative offset.






    # The 0-origin column of the byte offset, counted in characters



    # The text between two byte offsets



  end

  # Byte offsets in the source, which are not negative
  ::Roupe::Location = ::Data.define(:source, :start_pos, :end_pos); class ::Roupe::Location

















  end
end
