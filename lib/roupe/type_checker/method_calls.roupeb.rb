# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The calls of the methods of the program in the bodies of the methods: which methods call each other, and where.
    #
    # A call in a method, or in a block of a call there, which runs while the method does, is of the method. It calls
    # the method that it reads, and the methods of the program that take its place where the class of the receiver
    # chooses: the overrides, the implementations of an interface, and the methods of a class that redefines it. The
    # methods that call each other are a group, the strongly connected components of the calls, and each call in a
    # group is where `decreases` of the method that makes it is proved to decrease. A lambda and an escaping block call
    # only `pure` methods, which do not call a lambda or an escaping block, so no group goes through them.
    #
    # The checker proves `decreases` where it reads a call, before the groups are known, and the errors of the proof
    # are reported when the call is in a group. The body of each method is checked by a checker of its own, which
    # reads its calls, and the groups are of the calls of all of them, which one `MethodCalls` reads from the others.
    class MethodCalls




      # A call of the method `callee` in the body of the method `caller`, with the errors of the proof that `decreases`
      # decreases there
      ::Roupe::TypeChecker::MethodCalls::Site = ::Data.define(:caller, :callee, :diagnostics); class ::Roupe::TypeChecker::MethodCalls::Site; def initialize(**fields); fields = { diagnostics: nil, **fields }; super(**fields, diagnostics: fields.fetch(:diagnostics).freeze); end
      end

      # What is read of the bodies: the methods, in the order they are read, and the calls
      ::Roupe::TypeChecker::MethodCalls::Calls = ::Data.define(:methods, :sites); class ::Roupe::TypeChecker::MethodCalls::Calls; def initialize(**fields); super(**fields, methods: fields.fetch(:methods).freeze, sites: fields.fetch(:sites).freeze); end
      end

      # A method as a member of the calls, with its number in the order the methods are read, which `Tarjan` takes as
      # its name
      ::Roupe::TypeChecker::MethodCalls::Vertex = ::Data.define(:name, :method); class ::Roupe::TypeChecker::MethodCalls::Vertex
      end

      def initialize
        @vertices = ::Hash.new().compare_by_identity
        @calls = ::Hash.new()
        @sites = ::Array.new()
      end

      # The method has a body, whose calls are read
      def enter(method)
        node = method.node
        found = @vertices[node]
        unless found
          found = ::Roupe::TypeChecker::MethodCalls::Vertex.new(name: @vertices.size, method: method)
          @vertices[node] = found
          @calls[found.name] = ::Array.new()
        end
        found
      end

      def add(caller, callee, diagnostics)
        from = enter(caller)
        to = enter(callee)
        callees = @calls.fetch(from.name)
        unless callees.include?(to)
          callees << to
        end
        @sites << ::Roupe::TypeChecker::MethodCalls::Site.new(caller: caller, callee: callee, diagnostics: diagnostics)
      end

      # The methods and the calls that are read
      def calls
        ::Roupe::TypeChecker::MethodCalls::Calls.new(methods: @vertices.each_value.map { |vertex| vertex.method }, sites: @sites.dup)
      end

      # Reads the methods and the calls that another has read, after its own
      def read(calls)
        calls.methods.each { |method| enter(method) }
        calls.sites.each { |site| add(site.caller, site.callee, site.diagnostics) }
      end

      # The groups of the methods that call each other, each in the order the methods are read, and the methods that
      # are in no group
      def groups
        state = ::Roupe::TypeChecker::MeasureCalls::Tarjan.new(@calls)
        @vertices.each_value { |vertex| state.visit(vertex) }
        grouped = ::Array.new()
        alone = ::Array.new()
        state.components.each do |component|
          first = component.fetch(0)
          if component.size > 1 || @calls.fetch(first.name).include?(first)
            grouped << component.sort_by { |vertex| vertex.name }.map { |vertex| vertex.method }
          else
            alone << first.method
          end
        end
        [grouped.sort_by { |group| @vertices.fetch(group.fetch(0).node).name }, alone.sort_by { |method| @vertices.fetch(method.node).name }].freeze
      end

      # The calls between the methods of the group
      def sites(group)
        nodes = ::Hash.new().compare_by_identity
        group.each { |method| nodes[method.node] = true }
        @sites.select { |site| nodes.key?(site.caller.node) && nodes.key?(site.callee.node) }
      end
    end
  end
end
