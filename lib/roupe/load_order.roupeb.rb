# shareable_constant_value: literal

module Roupe
  module LoadOrder
    # Kahn's algorithm: takes a file of `remaining` that needs no file of `remaining`, puts it after `order` with its
    # place in `rank`, and takes it out of `remaining`, until `remaining` is empty, or every file of it needs another,
    # where `next_file` finds a cycle.
    def self.sort(files, needs); files.freeze; needs.freeze
      order = ::Array.new()
      rank = ::Hash.new()
      remaining = files.dup
      while true


        found = next_file(needs, remaining)
        break if found.nil?
        return found if found.is_a?(::Roupe::LoadOrder::Cycle)










        rank[found] = order.size
        order << found
        remaining.delete(found)
      end


      order_of(files, needs, order)
    end

    # What the loop of `sort` keeps: `rank` has the place of each file of `order`, which is of the files, and not of
    # `remaining`; a file is in `order` or in `remaining`; and a file of `order` needs only files before it, which are
    # not of `remaining`







    # A round of the loop of `sort` keeps `kahn`












    # Where `remaining` is empty, `order` is the files in an order where each is after the files that it needs
















    # The files of `order` as an `Order`
    private_class_method def self.order_of(files, needs, order); files.freeze; needs.freeze


      sorted = ::Roupe::LoadOrder::Order.new(files: order.dup)




      sorted
    end











    # A file of `remaining` that needs no file of `remaining`, a cycle of files of `remaining`, or nil where `remaining`
    # is empty. It goes from a file of `remaining` to a file of `remaining` that it needs, until it reaches one that
    # needs none, or one that it has passed, which closes a cycle. The postconditions read `remaining` where it
    # returns, as the loop does not know that it does not change `remaining`, a set, where it calls `<<` of an array,
    # which a set has too.
    private_class_method def self.next_file(needs, remaining); needs.freeze





      start = member(remaining)
      return nil if start.nil?
      walk = [start].freeze.dup
      at = ::Hash.new()
      at[start] = 0
      while true


        last = walk.fetch(walk.size - 1)
        need = needed(needs, remaining, last)
        return last if need.nil?
        after = need.needed
        seen = at[after]
        return closed(needs, walk.dup, seen) unless seen.nil?





        at[after] = walk.size
        walk << after
      end
    end

    # What the loop of `next_file` keeps: the last file of `walk` is of `remaining`, `at` has where each file that it
    # has is in `walk`, and each file of `walk` needs the one after it






    # A round of the loop of `next_file` keeps `walked`


















    # A member of the set, or nil where it has none
    private_class_method def self.member(set)


      members = set.to_a
      return nil if members.empty?
      members.fetch(0)
    end

    # A need of `file` of a file of `remaining`, or nil where there is none
    private_class_method def self.needed(needs, remaining, file)


      list = needs.to_a
      i = 0
      while i < list.size



        need = list.fetch(i)
        return need if need.file == file && remaining.include?(need.needed)
        i += 1
      end
      nil
    end

    # The cycle that a need of the last file of `walk` of `walk[seen]` closes: from `walk[seen]` along `walk` to its
    # last file, and back to `walk[seen]`
    private_class_method def self.closed(needs, walk, seen); needs.freeze; walk.freeze



      path = [walk.fetch(seen)].freeze.dup
      i = seen + 1
      while i < walk.size



        file = walk.fetch(i)

        path << file
        i += 1
      end
      first = walk.fetch(seen)

      path << first
      ::Roupe::LoadOrder::Cycle.new(files: path)
    end

    # Each file of `path` needs the next












  end
end
