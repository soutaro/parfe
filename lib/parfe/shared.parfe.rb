# shareable_constant_value: literal

module Parfe
  # The tables that the objects of a check share
  module Shared
    # A table that a check fills as it goes, and that the objects of the check share, as the names of the values and
    # their types. No contract reads what it has, and its methods that change it do not say so in `modifies`, as it is
    # in `untracked` instance variables: a method that changes only such tables has no `modifies` either.
    class Table























    end

    # A list that a check adds to as it goes, and that the objects of the check share, as the errors that it finds,
    # which a part of the check takes back where it reads the code again. What it has is `untracked`, as that of a
    # `Table` is.
    class Log










      # The element at the index, which is within the size




      # The element at the index is the one given, where the index is within the size


      # The element at the index is taken away, where the index is within the size


      # The elements from `count` on are taken away, and given in their order

    end

    # A number that a check counts up as it goes, and that the objects of the check share, as the number of the last
    # name of a value. It is `untracked`, as what a `Table` has is.
    class Counter
      # It begins at 0




      # The number is one more, and is given



    end

    # A program that a check runs and talks to by lines of text, as `z3 -in`, which the objects of the check share.
    # No contract reads what it answers, so the process is `untracked`, as what a `Table` has is. It starts when it is
    # first asked, and writes `prelude` then.
    class Pipe


      # Writes the text, and reads the lines that the program writes until the line `ending`, which are given without
      # it. It is nil when the program does not start, or stops before it: `failure` says why, and the program is not
      # asked again.


      # Writes the text where the program runs, which answers nothing to it





    end
  end
end
