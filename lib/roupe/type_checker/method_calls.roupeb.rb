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
      ::Roupe::TypeChecker::MethodCalls::Site = ::Data.define(:caller, :callee, :diagnostics); class ::Roupe::TypeChecker::MethodCalls::Site; def initialize(caller:, callee:, diagnostics: nil) = super(caller: caller, callee: callee, diagnostics: diagnostics.freeze)
      end

      # What is read of the bodies: the methods, in the order they are read, and the calls
      ::Roupe::TypeChecker::MethodCalls::Calls = ::Data.define(:methods, :sites); class ::Roupe::TypeChecker::MethodCalls::Calls; def initialize(methods:, sites:) = super(methods: methods.freeze, sites: sites.freeze)
      end

      def initialize
        # The numbers of the methods, in the order they are read, by the keys of their declarations
        @numbers = ::Hash.new()
        @methods = ::Array.new()
        @identities = ::Array.new()
        # The numbers of the methods that each method calls
        @edges = ::Array.new()
        @sites = ::Array.new()
        # The numbers of the calls that each method makes, and the number of the method of each call
        @made = ::Array.new()
        @callees = ::Array.new()
      end

      # The methods are the same where their declarations are, as a definition and its outline, and its copies in
      # other Ractors
      def self.identity(method)
        node = method.node
        unless node
          raise "a method without a declaration has no calls".freeze
        end
        ::Roupe::AST.key(node)
      end

      # Whether the method says `decreases trusted`: that it ends is not proved, and the calls through it do not make the
      # methods call each other
      def self.trusted_end?(method)
        node = method.node
        found = node ? node.contract.find { |clause| clause.is_a?(::Roupe::AST::DecreasesNode) } : nil
        found.is_a?(::Roupe::AST::DecreasesNode) ? found.trusted : false
      end

      # Whether the method says `diverges`
      def self.diverges?(method)
        node = method.node
        node ? node.contract.any? { |clause| clause.is_a?(::Roupe::AST::DivergesNode) } : false
      end

      # The method has a body, whose calls are read: its number
      def enter(method)
        identity = ::Roupe::TypeChecker::MethodCalls.identity(method)
        found = @numbers[identity]
        if found
          return found
        end
        number = @methods.size
        @numbers[identity] = number
        @methods << method
        @identities << identity
        @edges << ::Array.new()
        @made << ::Array.new()
        number
      end

      def add(caller, callee, diagnostics); diagnostics.freeze
        from = enter(caller)
        to = enter(callee)
        unless @edges.fetch(from).include?(to)
          @edges.fetch(from) << to
        end
        @made.fetch(from) << @sites.size
        @callees << to
        @sites << ::Roupe::TypeChecker::MethodCalls::Site.new(caller: caller, callee: callee, diagnostics: diagnostics)
      end

      # The methods and the calls that are read
      def calls
        ::Roupe::TypeChecker::MethodCalls::Calls.new(methods: @methods.dup, sites: @sites.dup)
      end

      # Reads the methods and the calls that another has read, after its own
      def read(calls)
        calls.methods.each { |method| enter(method) }
        calls.sites.each { |site| add(site.caller, site.callee, site.diagnostics) }
      end

      # The groups of the methods that call each other, each in the order the methods are read, in the order of their
      # first methods, and the methods that are in no group. The methods of `left_out`, and the calls of them and in
      # them, are not read: a method that says `decreases trusted` is taken to end, so the methods that call each other
      # only through it do not.
      def groups(left_out = [].freeze); left_out.freeze
        left = ::Hash.new()
        left_out.each { |method| left[::Roupe::TypeChecker::MethodCalls.identity(method)] = true }
        edges = (0...@methods.size).map do |number|
          if left.key?(@identities.fetch(number))
            [].freeze
          else
            @edges.fetch(number).reject { |callee| left.key?(@identities.fetch(callee)) }.freeze
          end
        end
        grouped = ::Array.new()
        alone = ::Array.new()
        ::Roupe::TypeChecker::MeasureCalls::Tarjan.components(edges).each do |component|
          first = component.fetch(0)
          if left.key?(@identities.fetch(first))
            next
          end
          if component.size > 1 || edges.fetch(first).include?(first)
            grouped << component.sort.freeze
          else
            alone << first
          end
        end
        groups = grouped.sort_by { |group| group.fetch(0) }.map { |group| group.map { |number| @methods.fetch(number) }.freeze }
        others = alone.sort.map { |number| @methods.fetch(number) }
        [groups.freeze, others.freeze].freeze
      end

      # The calls between the methods of the group, in the order they are read
      def sites(group)
        members = ::Hash.new()
        group.each do |method|
          number = @numbers[::Roupe::TypeChecker::MethodCalls.identity(method)]
          if number
            members[number] = true
          end
        end
        indexes = members.keys.flat_map { |number| @made.fetch(number).select { |index| members.key?(@callees.fetch(index)) } }
        indexes.sort.map { |index| @sites.fetch(index) }
      end
    end
  end
end
