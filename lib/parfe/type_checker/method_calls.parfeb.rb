# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # The calls of the methods of the program in the bodies of the methods: which methods call each other, and where.
    #
    # A call in a method, or in a block of a call there, which runs while the method does, is of the method, and so is
    # one in a lambda or an escaping block that the method writes, which runs where it is called. It calls the method that
    # it reads, and the methods of the program that take its place where the class of the receiver
    # chooses: the overrides, the implementations of an interface, and the methods of a class that redefines it. The
    # methods that call each other are a group, those of one rank of `CallGroups` that has a call, and each call in a
    # group is where `decreases` of the method that makes it is proved to decrease. The call of a lambda or of an escaping
    # block is not among them, as the code that it runs is not known: it is taken to end, which `parfe review` lists.
    #
    # The checker proves `decreases` where it reads a call, before the groups are known, and the errors of the proof
    # are reported when the call is in a group. The body of each method is checked by a checker of its own, which
    # reads its calls, and the groups are of the calls of all of them, which one `MethodCalls` reads from the others.
    class MethodCalls








      # A call of the method `callee` in the body of the method `caller`, with the errors of the proof that `decreases`
      # decreases there
      ::Parfe::TypeChecker::MethodCalls::Site = ::Data.define(:caller, :callee, :diagnostics); class ::Parfe::TypeChecker::MethodCalls::Site; def initialize(caller:, callee:, diagnostics: nil) = super(caller: caller, callee: callee, diagnostics: diagnostics.freeze)
      end

      # What is read of the bodies: the methods, in the order they are read, and the calls
      ::Parfe::TypeChecker::MethodCalls::Calls = ::Data.define(:methods, :sites); class ::Parfe::TypeChecker::MethodCalls::Calls; def initialize(methods:, sites:) = super(methods: methods.freeze, sites: sites.freeze)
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
        ::Parfe::AST.key(node)
      end

      # Whether the method says `decreases trusted`: that it ends is not proved, and the calls through it do not make the
      # methods call each other
      def self.trusted_end?(method)
        node = method.node
        found = node ? node.contract.find { |clause| clause.is_a?(::Parfe::AST::DecreasesNode) } : nil
        found.is_a?(::Parfe::AST::DecreasesNode) ? found.trusted : false
      end

      # Whether the method says `diverges`
      def self.diverges?(method)
        node = method.node
        node ? node.contract.any? { |clause| clause.is_a?(::Parfe::AST::DivergesNode) } : false
      end

      # The method has a body, whose calls are read: its number
      def enter(method)

        identity = ::Parfe::TypeChecker::MethodCalls.identity(method)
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
        @sites << ::Parfe::TypeChecker::MethodCalls::Site.new(caller: caller, callee: callee, diagnostics: diagnostics)
      end

      # The methods and the calls that are read
      def calls
        ::Parfe::TypeChecker::MethodCalls::Calls.new(methods: @methods.dup, sites: @sites.dup)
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
        left_out.each { |method| left[::Parfe::TypeChecker::MethodCalls.identity(method)] = true }
        calls = ::Set.new()
        (0...@methods.size).each do |number|
          unless left.key?(@identities.fetch(number))
            @edges.fetch(number).each do |callee|
              unless left.key?(@identities.fetch(callee))
                calls << ::Parfe::CallGroups::Call.new(caller: number, callee: callee)
              end
            end
          end
        end
        grouped = ::Parfe::TypeChecker::MeasureCalls.recursive_groups(@methods.size, calls.dup)
        members = ::Hash.new()
        grouped.each { |group| group.each { |number| members[number] = true } }
        alone = (0...@methods.size).to_a.reject { |number| members.key?(number) || left.key?(@identities.fetch(number)) }
        groups = grouped.map { |group| group.map { |number| @methods.fetch(number) }.freeze }
        others = alone.map { |number| @methods.fetch(number) }
        [groups.freeze, others.freeze].freeze
      end

      # The calls between the methods of the group, in the order they are read
      def sites(group)
        members = ::Hash.new()
        group.each do |method|
          number = @numbers[::Parfe::TypeChecker::MethodCalls.identity(method)]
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
