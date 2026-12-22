# shareable_constant_value: literal

module Roupe
  module CallGroups
    # The rank of each is the number of its strongly connected component of the calls in the order of Tarjan's
    # algorithm, which leaves a component after those that it calls: `ranked` is proved to give no callee a rank above
    # that of its caller, and `marks` reads the calls for the ranks of the calls between two of one rank.
    def self.of(count, calls); calls.freeze
      list = calls.to_a
      callees = callees_of(count, list)
      found = ranked(callees, calls)
      ranks = listed(count, found)
      recursive = marks(list, ranks)
      ::Roupe::CallGroups::Groups.new(ranks: ranks, recursive: recursive)
    end










    # The ranks do not go up from the first of a cycle













    # The ranks do not go up to the last of a cycle













    # The callees of one, the last call first
    ::Roupe::CallGroups::Cell = ::Data.define(:callee, :rest); class ::Roupe::CallGroups::Cell; def initialize(callee:, rest: nil) = super(callee: callee, rest: rest)
    end

    # The list has the callee




    # The callers and the callees are below the size of `callees`, whose list of a caller has its callees




    # The callees of each. It stops the program where a call is of a number that is not below `count`.
    private_class_method def self.callees_of(count, list)




      heads = ::Array.new()
      vertex = 0
      while vertex < count


        heads << nil
        vertex += 1
      end
      size = list.size
      index = 0
      while index < size





        call = list.fetch(index)
        if call.caller < 0 || call.caller >= count || call.callee < 0 || call.callee >= count
          raise "a call of a number that is not counted".freeze
        end
        heads[call.caller] = ::Roupe::CallGroups::Cell.new(callee: call.callee, rest: heads.fetch(call.caller))
        index += 1
      end
      (heads).freeze
    end

    # The ranks of those below `count`, in their order
    private_class_method def self.listed(count, found)



      ranks = ::Array.new()
      vertex = 0
      while vertex < count



        ranks << found.fetch(vertex)
        vertex += 1
      end
      ranks
    end

    # The ranks of the calls between two of one rank
    private_class_method def self.marks(list, ranks)





      recursive = ::Set.new()
      index = 0
      while index < list.size





        call = list.fetch(index)
        rank = ranks.fetch(call.caller)
        if rank == ranks.fetch(call.callee)
          recursive << rank
        end
        index += 1
      end
      recursive
    end

    # Tarjan's algorithm for the strongly connected components of the calls. A vertex that is visited is on the stack
    # until its component is left, and `pos` has its place there: the low of a vertex is the least place of the stack
    # that the calls of those above it reach, and the vertex whose low is its own place leaves with those above it,
    # which are its component, whose rank is the number of the components before it. `rank` has the ranks of those that
    # have left, and `roots` a vertex of each component.

    # What those with ranks call has a rank, which is not above theirs



    # Those with ranks, which are below `count`, are visited, and the stack has those that are visited and have no
    # rank, each at its place





    # What a call changes: those that were visited have their places, the others that are visited are at `size` or
    # above, those with ranks have ranks, and the others with ranks were not visited






    # What those of the stack from `from` call is visited, and at `low` or above where it is on the stack




    # What the vertex calls is so too, but the callees of the list, which are not read yet




    # While a component leaves the stack: what those with ranks call is visited, with a rank that is not above theirs,
    # or on the stack at `place` or above, where the caller is of the component, whose rank is `count`





    # The ranks of the vertices, those below the size of `callees`
    private_class_method def self.ranked(callees, calls); callees.freeze; calls.freeze



      pos = ::Hash.new()
      stack = ::Array.new()
      rank = ::Hash.new()
      roots = ::Array.new()
      vertex = 0
      while vertex < callees.size






        at = pos[vertex]
        if at.nil?
          visit(callees, calls, vertex, callees.size, pos, stack, rank, roots)
        end
        vertex += 1
      end
      rank
    end

    # Visits the vertex, which is not visited, and those that it reaches, and gives its low. `fuel` is the number of
    # the vertices that are not on the path of the visits to it: each visit on the path is of a vertex that was not
    # visited, so it is more than 0 where a visit is of a vertex that was not visited.
    private_class_method def self.visit(callees, calls, vertex, fuel, pos, stack, rank, roots); callees.freeze; calls.freeze














      place = stack.size
      pos[vertex] = place
      stack << vertex
      low = scan(callees, calls, vertex, place, callees.fetch(vertex), place, fuel, pos, stack, rank, roots)
      if low == place
        count = roots.size
        roots << vertex
        unstack(calls, place, count, stack.size - place, pos, stack, rank)
      end
      low
    end

    # Reads the callees of the list, which the vertex, at `place` of the stack, calls, and gives its low, which is
    # `low` of the callees before them
    private_class_method def self.scan(callees, calls, vertex, place, cell, low, fuel, pos, stack, rank, roots); callees.freeze; calls.freeze















      if cell.nil?
        return low
      end
      callee = cell.callee
      if callee < 0 || callee >= callees.size
        raise "a call of a number that is not counted".freeze
      end
      at = pos[callee]
      if at.nil?
        if fuel < 1
          raise "a path of the visits is longer than the vertices".freeze
        end
        found = visit(callees, calls, callee, fuel - 1, pos, stack, rank, roots)
        lower = found < low ? found : low
        scan(callees, calls, vertex, place, cell.rest, lower, fuel, pos, stack, rank, roots)
      else
        ranked = rank[callee]
        if ranked.nil?
          lower = at < low ? at : low
          scan(callees, calls, vertex, place, cell.rest, lower, fuel, pos, stack, rank, roots)
        else
          scan(callees, calls, vertex, place, cell.rest, low, fuel, pos, stack, rank, roots)
        end
      end
    end

    # Takes the `size` vertices at the top of the stack, which are at `place` or above, and gives them the rank
    # `count`: by halves, so that the calls are not as deep as the component is large
    private_class_method def self.unstack(calls, place, count, size, pos, stack, rank); calls.freeze













      if size == 1
        member = stack.fetch(stack.size - 1)
        stack.pop
        rank[member] = count
      else
        half = size / 2
        unstack(calls, place, count, half, pos, stack, rank)
        unstack(calls, place, count, size - half, pos, stack, rank)
      end
    end
  end
end
