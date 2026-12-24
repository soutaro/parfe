# frozen_string_literal: true

# Takes the place of `rbs/environment/use_map` of the gem: the classes of the port, and the type names of the namespaces
# of a table as the callers of the gem read them. No proof reads this file.

require_relative "../namespace"

module RBS
  class Environment
    class UseMap
      class Table
        class Children
          include Enumerable

          def each
            return enum_for(:each) unless block_given?

            children = self
            while children
              yield children.type_name
              children = children.others
            end
          end
        end

        # The type names of each namespace as sets, which the gem has
        def children
          @children.transform_values(&:to_set)
        end
      end
    end
  end
end
