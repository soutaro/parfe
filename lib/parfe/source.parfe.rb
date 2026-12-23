# shareable_constant_value: literal

module Parfe
  # The text of a file, with its name and the byte offsets where its lines begin: the first at 0, and each after the one
  # before it
  ::Parfe::Source = ::Data.define(:name, :content, :line_starts); class ::Parfe::Source; def initialize(name:, content:, line_starts:) = super(name: name.freeze, content: content.freeze, line_starts: line_starts.freeze)










    # The 1-origin number of the line of the byte offset: the line begins at the offset or before it, and the next line
    # after it





    # The 0-origin column of the byte offset, counted in bytes



    # The text between two byte offsets of the source




  end

  # Byte offsets in the source, from the start to the end, which is not after the end of the source
  ::Parfe::Location = ::Data.define(:source, :start_pos, :end_pos); class ::Parfe::Location






    # The text of the source between the offsets


    # The 1-origin number of the line of the start



    # The 0-origin column of the start, counted in bytes



    # The 1-origin number of the line of the end



    # The 0-origin column of the end, counted in bytes






  end
end
