# frozen_string_literal: true

# Takes the place of `rbs/environment/use_map` of the gem: the classes of the port, and the type names of the namespaces
# of a table as the callers of the gem read them. No proof reads this file.

require_relative "../namespace"

module RBS
  class Environment
    class UseMap
      class Table
        # The type names of each namespace but the root, as sets, which the gem has
        def children
          type_names.reject { |name| name.namespace.empty? }.group_by(&:namespace).transform_values(&:to_set)
        end
      end
    end
  end
end
