# frozen_string_literal: true

# Takes the place of `rbs/type_alias_regularity` of the gem: the regularity of the port, with the type aliases of an
# environment of the gem. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class TypeAliasRegularity
    class Diagnostic
      attr_reader :type_name, :nonregular_type

      def initialize(type_name:, nonregular_type:)
        @type_name = type_name
        @nonregular_type = nonregular_type
      end
    end

    # How two types are compared, by their classes
    class Equality
      def same?(one, other)
        one == other
      end
    end

    # The aliases to begin at, which the regularity can depend on: the first generic alias of each group of aliases that
    # are defined by each other, in the order that the gem finds them, by Tarjan's algorithm from the declarations in
    # their order. It keeps a stack of its own, as aliases can be deeper than that of Ruby.
    class Starts
      def self.of(definitions, names)
        new(definitions, names).starts.freeze
      end

      attr_reader :starts

      def initialize(definitions, names)
        @definitions = definitions
        @names = names
        @indexes = {}
        @lows = {}
        @open = []
        @starts = []
        definitions.each_key { |name| visit(name) unless @indexes[name] }
      end

      private

      def visit(name)
        stack = [enter(name)]
        until stack.empty?
          current, rest = stack.last
          if (x = rest.pop)
            if @indexes[x]
              # An alias of a group that is complete has no `low`
              @lows[current] = [@lows[current], @indexes[x]].min if @lows[x]
            else
              stack << enter(x)
            end
          else
            stack.pop
            below = stack.last
            @lows[below[0]] = [@lows[below[0]], @lows[current]].min if below
            leave(current) if @lows[current] == @indexes[current]
          end
        end
      end

      def enter(name)
        @indexes[name] = @lows[name] = @indexes.size
        @open << name
        [name, Occurrences.in(@definitions.fetch(name).type).filter_map { |type| @names.original(type.name) }.uniq.reverse]
      end

      # The aliases that are entered after the first of a group are of the group
      def leave(name)
        group = []
        group.unshift(@open.pop) until group.first == name
        group.each { |x| @lows.delete(x) }
        start = group.find { |x| !@definitions.fetch(x).params.empty? }
        @starts << start if start
      end
    end

    module Port
      attr_reader :env, :builder, :diagnostics

      def initialize(env:)
        @env = env
        @builder = DefinitionBuilder.new(env: env)
        @diagnostics = {}
        names = TypeAliasDependency::Names.new(env)
        definitions = env.type_alias_decls.transform_values do |entry|
          Definition.new(params: entry.decl.type_params.map(&:name).freeze, type: entry.decl.type)
        end.freeze
        @starts = Starts.of(definitions, names)
        super(definitions: definitions, names: names, equality: Equality.new, order: @starts)
      end
    end

    prepend Port

    def self.validate(env:)
      new(env: env).tap(&:validate)
    end

    def validate
      diagnostics.clear
      @starts.each do |start|
        recursion(start).nonregular.each do |name, found|
          diagnostics[name] ||= Diagnostic.new(type_name: found.type.name, nonregular_type: found.type)
        end
      end
    end

    def nonregular?(type_name)
      diagnostics[env.normalize_type_name!(type_name)]
    end
  end
end
