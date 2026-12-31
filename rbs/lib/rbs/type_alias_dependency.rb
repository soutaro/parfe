# frozen_string_literal: true

# Takes the place of `rbs/type_alias_dependency` of the gem: the dependencies of the port, with the type aliases of an
# environment of the gem. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class TypeAliasDependency
    # The names of an environment
    class Names
      def initialize(env)
        @env = env
      end

      def original(name)
        @env.normalize_type_name?(name) || nil
      end
    end

    # The order to read the aliases in, which the port reads again before it uses it: the aliases of a cycle have one
    # rank, by Kosaraju's algorithm. It keeps a stack of its own, as aliases can be deeper than that of Ruby.
    class Ranks
      def self.of(direct)
        users = direct.transform_values { [] }
        direct.each { |name, nexts| nexts.each { |x| users[x]&.push(name) } }
        users_first = []
        seen = {}
        direct.each_key { |name| walk(name, direct, seen) { |x| users_first.unshift(x) } }
        ranks = {}
        seen = {}
        users_first.each_with_index { |name, i| walk(name, users, seen) { |x| ranks[x] = -i } }
        ranks.freeze
      end

      # Gives each name that is not seen and that `name` leads to, after those that it leads to
      def self.walk(name, nexts, seen)
        return if seen[name]
        seen[name] = true
        stack = [[name, nexts.fetch(name).to_a.dup]]
        until stack.empty?
          current, rest = stack.last
          if (x = rest.pop)
            next if seen[x] || !nexts.key?(x)
            seen[x] = true
            stack << [x, nexts.fetch(x).to_a.dup]
          else
            yield current
            stack.pop
          end
        end
      end
      private_class_method :walk
    end

    module Port
      attr_reader :env

      def initialize(env:)
        @env = env
        super(types: env.type_alias_decls.transform_values { |entry| entry.decl.type }.freeze, names: Names.new(env))
      end

      def direct_dependencies_of(name)
        super(env.normalize_type_name!(name))
      end
    end

    prepend Port

    def circular_definition?(alias_name)
      !cycle(env.normalize_type_name!(alias_name)).nil?
    end

    def dependencies_of(name)
      paths(env.normalize_type_name!(name)).keys.to_set
    end

    def direct_dependencies
      env.type_alias_decls.each_key.to_h { |name| [name, direct_dependencies_of(name)] }
    end

    def dependencies
      env.type_alias_decls.each_key.to_h { |name| [name, paths(name).transform_values { true }] }
    end

    # The dependencies are made with the object, and by each call
    def build_dependencies
    end

    def transitive_closure
    end
  end
end
