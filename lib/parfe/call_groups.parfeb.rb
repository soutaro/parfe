# shareable_constant_value: literal

module Parfe
  module CallGroups
    # The rank of each is the place of its strongly connected component of the calls in the order of Tarjan's
    # algorithm, which has a component after those that it calls. The algorithm is not proved: `check` reads the calls
    # again, and stops the program where the rank of a callee is above that of its caller, and `marks` reads them for
    # the ranks of the calls between two of one rank.
    def self.of(count, calls); calls.freeze
      list = calls.to_a
      ranks = ranks_of(count, ::Parfe::CallGroups::Tarjan.components(edges_of(count, list)))
      check(list, ranks)
      recursive = marks(list, ranks)
      ::Parfe::CallGroups::Groups.new(ranks: ranks, recursive: recursive)
    end










    # The ranks do not go up from the first of a cycle













    # The ranks do not go up to the last of a cycle













    # The callees of each, in the order of the calls. It stops the program where a call is of a number that is not
    # below `count`.
    private_class_method def self.edges_of(count, list)
      edges = ::Array.new()
      vertex = 0
      while vertex < count

        edges << ::Array.new()
        vertex += 1
      end
      size = list.size
      index = 0
      while index < size

        call = list.fetch(index)
        if call.caller < 0 || call.caller >= count || call.callee < 0 || call.callee >= count
          raise "a call of a number that is not counted".freeze
        end
        edges.fetch(call.caller) << call.callee
        index += 1
      end
      (edges.map { |callees| callees.dup.freeze }).freeze
    end

    # The place of the component of each in `components`, and 0 of one that no component has
    private_class_method def self.ranks_of(count, components)

      ranks = ::Array.new()
      vertex = 0
      while vertex < count


        ranks << 0
        vertex += 1
      end
      place = 0
      while place < components.size


        component = components.fetch(place)
        at = 0
        while at < component.size


          member = component.fetch(at)
          if member < 0 || member >= ranks.size
            raise "a component of a number that is not counted".freeze
          end
          ranks[member] = place
          at += 1
        end
        place += 1
      end
      ranks
    end

    # Stops the program where the rank of a callee is above that of its caller, or one of them has no rank
    private_class_method def self.check(list, ranks)



      index = 0
      while index < list.size





        call = list.fetch(index)
        if call.caller < 0 || call.caller >= ranks.size || call.callee < 0 || call.callee >= ranks.size
          raise "a call of a number that has no rank".freeze
        end
        if ranks.fetch(call.callee) > ranks.fetch(call.caller)
          raise "the rank of a callee is above that of its caller".freeze
        end
        index += 1
      end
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

    # Tarjan's algorithm for the strongly connected components of a graph, whose vertices are the integers below the
    # size of `edges`, and whose edges from a vertex are the vertices of its element
    class Tarjan







      # The components, each after those that its vertices reach, with the vertices of each in the order they are left
      def self.components(edges); edges.freeze
        state = ::Parfe::CallGroups::Tarjan.new(edges)
        vertex = 0
        while vertex < edges.size

          state.visit(vertex, edges.size)
          vertex += 1
        end
        state.components
      end

      def initialize(edges); edges.freeze
        @edges = (edges).freeze
        @index = ::Hash.new()
        @low = ::Hash.new()
        @stack = ::Array.new()
        @on_stack = ::Hash.new()
        @components = ::Array.new()
      end

      def components
        @components.dup
      end

      # Visits the vertex and those that it reaches. `fuel` is the number of the vertices that are not on the path
      # of the visits to it: each visit on the path is of a vertex that was not visited, so it is more than 0 where a
      # visit is of a vertex that was not visited.
      def visit(vertex, fuel)


        if @index.key?(vertex)
          return
        end
        @index[vertex] = @index.size
        @low[vertex] = @index.fetch(vertex)
        @stack << vertex
        @on_stack[vertex] = true
        @edges.fetch(vertex).each do |callee|
          if !@index.key?(callee)
            if fuel < 1
              raise "a path of the visits is longer than the vertices".freeze
            end
            visit(callee, fuel - 1)
            low = @low.fetch(callee)
            if low < @low.fetch(vertex)
              @low[vertex] = low
            end
          elsif @on_stack[callee]
            index = @index.fetch(callee)
            if index < @low.fetch(vertex)
              @low[vertex] = index
            end
          end
        end
        if @low.fetch(vertex) == @index.fetch(vertex)
          component = ::Array.new()
          open = true
          while open

            member = @stack.pop
            if member.nil?
              raise "the vertex is not on the stack".freeze
            end
            @on_stack[member] = false
            component << member
            open = member != vertex
          end
          @components << component.freeze
        end
      end
    end
  end
end
