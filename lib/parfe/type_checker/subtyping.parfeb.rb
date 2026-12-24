# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # The subtyping relation, which is nominal: a class is a subtype of its ancestors, and of the interfaces it
    # implements. What it keeps, the bounds of the scope and the ancestors that it has found, which the memos of the
    # definitions keep, is in shared tables, so its methods have no `modifies`.
    class Subtyping




      # How deep the types are read, and the ancestors of a class: a deeper subtyping does not hold
      DEPTH = 1000

      def initialize(definitions)
        @definitions = definitions
        # The upper bounds of the type parameters where the checked code is, which `scope` sets
        @bounds = ::Parfe::Shared::Table.new()
        # The pairs of types with an alias whose subtyping is being decided, which hold where they are met again
        @assumed = ::Parfe::Shared::Log.new()
      end

      # The type parameters where the code that is checked from here on is: those of its class, and those of its method.
      # A type parameter is a subtype of what its upper bound is.
      def scope(class_parameters, method_parameters)
        @bounds.clear
        bounds(class_parameters, method_parameters).each { |name, bound| @bounds[name] = bound }
      end

      # The upper bounds of the type parameters of a class and of a method of it, by their names. A parameter of the
      # method hides the one of the class with the same name.
      def bounds(class_parameters, method_parameters)
        bounds = ::Hash.new()
        hidden = method_parameters.map { |parameter| parameter.name }
        class_parameters.each do |parameter|
          bound = parameter.upper_bound
          # The bound of a parameter of the class does not refer to a parameter of the method
          if bound && !hidden.include?(parameter.name) && ::Parfe::TypeChecker::Types.variables(bound).none? { |name| hidden.include?(name) }
            bounds[parameter.name] = bound
          end
        end
        method_parameters.each do |parameter|
          bound = parameter.upper_bound
          if bound
            bounds[parameter.name] = bound
          end
        end
        bounds
      end

      # The upper bound of a type parameter in the scope, and nil of one without a bound
      def upper_bound(variable)
        @bounds[variable.name]
      end

      # The type of the values of `subject` where a type parameter of the scope is its upper bound: a value of `N < Node`
      # is a `Node`
      def bounded(subject)
        bounded_by(subject, @bounds.to_h)
      end

      # The same with the upper bounds of `bounds`
      def bounded_by(subject, bounds)
        bounded_within(subject, bounds, ::Parfe::TypeChecker::Subtyping::DEPTH)
      end

      private def bounded_within(subject, bounds, depth)

        if bounds.empty? || depth <= 0
          return subject
        end
        case subject
        when ::Parfe::TypeChecker::Types::Variable
          bound = bounds[subject.name]
          if bound
            subject.ownership == :view ? ::Parfe::TypeChecker::Types.viewed(bounded_within(bound, bounds, depth - 1)) : bounded_within(bound, bounds, depth - 1)
          else
            subject
          end
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| bounded_within(member, bounds, depth - 1) })
        when ::Parfe::TypeChecker::Types::Alias
          expanded = @definitions.expand(subject)
          replaced = bounded_within(expanded, bounds, depth - 1)
          replaced == expanded ? subject : replaced
        else
          subject
        end
      end

      # The ancestors of the instances of a class, from the nearest: the prepended modules, the class, the mixed
      # modules, and the ancestors of the superclass. A class without superclass inherits `Object`.
      def ancestors(subject)
        (collect_ancestors(subject, false, ::Parfe::TypeChecker::Subtyping::DEPTH)).freeze
      end

      # The ancestors that the class is a subtype of: a class with a `redefine` method is not a subtype of its superclass,
      # but it is an `Object`
      def supertypes(subject)
        (collect_ancestors(subject, true, ::Parfe::TypeChecker::Subtyping::DEPTH)).freeze
      end

      # A class that inherits itself, which is an error of its declaration, has the ancestors that are found as deep as
      # `depth`
      private def collect_ancestors(subject, subtyping, depth)

        # The ancestors of the classes do not change after the definitions are read
        memos = @definitions.memos
        known = subtyping ? memos.supertypes[subject] : memos.ancestors[subject]
        if known
          return (known).freeze
        end
        definition = @definitions.class_definition(subject.name)
        if definition.nil? || depth <= 0
          return [subject].freeze
        end
        mapping = mapping(definition.type_parameters, subject.arguments)
        found = ::Array.new()
        mixins = definition.mixins.reverse
        mixins.each do |mixin|
          if mixin.kind == :prepend
            more_ancestors(found, substitute_class(mixin.type, mapping), subtyping, depth - 1).each { |ancestor| found << ancestor }
          end
        end
        found << subject
        mixins.each do |mixin|
          if mixin.kind != :prepend
            more_ancestors(found, substitute_class(mixin.type, mapping), subtyping, depth - 1).each { |ancestor| found << ancestor }
          end
        end
        superclass = definition.superclass
        if superclass && !(subtyping && definition.redefines)
          more_ancestors(found, substitute_class(superclass, mapping), subtyping, depth - 1).each { |ancestor| found << ancestor }
        elsif (definition.kind == :class || definition.kind == :data) && subject.name != [:BasicObject].freeze && subject.name != [:Object].freeze
          more_ancestors(found, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Object].freeze, arguments: [].freeze), subtyping, depth - 1).each { |ancestor| found << ancestor }
        elsif subject.name == [:Object].freeze
          more_ancestors(found, ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:BasicObject].freeze, arguments: [].freeze), subtyping, depth - 1).each { |ancestor| found << ancestor }
        end
        ancestors = found.dup.freeze
        if subtyping
          memos.supertypes[subject] = ancestors
        else
          memos.ancestors[subject] = ancestors
        end
        (ancestors).freeze
      end

      # The ancestors of `subject` that are not found yet
      private def more_ancestors(found, subject, subtyping, depth)

        collect_ancestors(subject, subtyping, depth).reject { |ancestor| found.any? { |existing| existing.name == ancestor.name } }
      end

      # The type of the objects of a module that says it by `self :: T`, with the type arguments of the module: each of
      # them is of a class that mixes the module in, which `mix` checks to be a subtype of it. An object that is only
      # read, or of the representation, is so as one of the type. It is nil of a class, of a module that does not say
      # it, and of an object with an owner that can be of an interface, whose objects are shared. The `data` of the type
      # that do not mix the module in, whose values are not of it, are left out, but where `declared_only` asks for the type
      # as it is written.
      def mixer(subject, declared_only = false)
        definition = @definitions.class_definition(subject.name)
        declared = definition ? definition.mixer : nil
        unless definition && declared
          return nil
        end
        mapping = mapping(definition.type_parameters, subject.arguments)
        found = @definitions.members(::Parfe::TypeChecker::Types.substitute(declared, mapping)).freeze
        if found.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Interface) } && !ownership_subtype?(subject.ownership, nil)
          return nil
        end
        possible = found.reject { |member| !declared_only && member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && @definitions.apart?(member.name, subject.name) }
        ::Parfe::TypeChecker::Types.union(possible.map do |member|
          member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && !immutable?(member.name) ? member.with(ownership: subject.ownership) : member
        end)
      end

      # The members of the type, where a module that says the type of its objects by `self :: T` is the members of `T`
      def opened(subject, depth = ::Parfe::TypeChecker::Subtyping::DEPTH)

        found = @definitions.members(subject, true)
        if depth <= 0
          return found
        end
        found.flat_map do |member|
          mixing = member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? mixer(member) : nil
          mixing ? opened(mixing, depth - 1) : ([member].freeze).dup
        end
      end

      private def substitute_class(subject, mapping)
        substituted = ::Parfe::TypeChecker::Types.substitute(subject, mapping)
        substituted.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? substituted : subject
      end

      def mapping(parameters, arguments)
        mapping = ::Hash.new()
        parameters.each_with_index do |parameter, index|
          mapping[parameter.name] = arguments[index] || ::Parfe::TypeChecker::Types::Unknown.new()
        end
        mapping
      end

      # The class of the values of a literal
      def literal_class(literal)
        ::Parfe::TypeChecker::Types.literal_class(literal)
      end

      # `bool` is `true | false`
      def bool_classes
        ::Parfe::TypeChecker::Types.union([::Parfe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass].freeze, arguments: [].freeze), ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass].freeze, arguments: [].freeze)].freeze)
      end

      def subtype?(sub, sup)
        subtype_within?(sub, sup, ::Parfe::TypeChecker::Subtyping::DEPTH)
      end

      # The subtyping of the types as far as `depth` calls of the methods below read them
      private def subtype_within?(sub, sup, depth)

        if sub == sup || sub.is_a?(::Parfe::TypeChecker::Types::Invalid) || sup.is_a?(::Parfe::TypeChecker::Types::Invalid)
          return true
        end
        if depth <= 0
          return false
        end
        case sup
        when ::Parfe::TypeChecker::Types::Unknown, ::Parfe::TypeChecker::Types::Void
          return true
        when ::Parfe::TypeChecker::Types::Alias
          return assuming(sub, sup) { subtype_within?(sub, @definitions.expand(sup), depth - 1) }
        end
        case sub
        when ::Parfe::TypeChecker::Types::Bottom
          true
        when ::Parfe::TypeChecker::Types::Alias
          assuming(sub, sup) { subtype_within?(@definitions.expand(sub), sup, depth - 1) }
        when ::Parfe::TypeChecker::Types::Union
          sub.types.all? { |member| subtype_within?(member, sup, depth - 1) }
        when ::Parfe::TypeChecker::Types::Refinement
          # A refinement is a subtype of its base, and the checker proves that a value is of another refinement
          subtype_within?(sub.base, sup, depth - 1)
        when ::Parfe::TypeChecker::Types::Variable
          # A type parameter is a subtype of what its upper bound is, and of a union with the parameter
          bound = @bounds[sub.name]
          (bound ? subtype_within?(sub.ownership == :view ? ::Parfe::TypeChecker::Types.viewed(bound) : bound, sup, depth - 1) : false) || subtype_of_members?(sub, sup, depth - 1)
        when ::Parfe::TypeChecker::Types::ClassInstance
          # An object of a module is of the type that the module says by `self :: T`
          mixing = mixer(sub)
          subtype_of_members?(sub, sup, depth - 1) || (mixing ? subtype_within?(mixing, sup, depth - 1) : false)
        else
          subtype_of_members?(sub, sup, depth - 1)
        end
      end

      # The subtyping of a type with an alias, which an alias that names itself in its type arguments, as
      # `type tree = Leaf | Node⟨tree⟩`, meets again: it holds there, as the types are the same as far as they are
      # read, and fails only where a part of them that is not an alias does
      private def assuming(sub, sup, &blk)
        if @assumed.include?([sub, sup].freeze)
          return true
        end
        count = @assumed.size
        @assumed << [sub, sup].freeze
        begin
          yield
        ensure
          @assumed.truncate(count)
        end
      end

      # `sub` is not a union or an alias, and is a subtype of a member of `sup`
      private def subtype_of_members?(sub, sup, depth)

        if depth <= 0
          return false
        end
        if sup.is_a?(::Parfe::TypeChecker::Types::Union)
          sup.types.any? { |member| subtype_within?(sub, member, depth - 1) }
        else
          subtype_of_member?(sub, sup, depth - 1)
        end
      end

      # Neither type is a union or an alias
      private def subtype_of_member?(sub, sup, depth)

        if depth <= 0
          return false
        end
        if sup.is_a?(::Parfe::TypeChecker::Types::Bool)
          return subtype_within?(sub, bool_classes, depth - 1)
        end
        if sup.is_a?(::Parfe::TypeChecker::Types::Refinement)
          return false
        end
        case sub
        when ::Parfe::TypeChecker::Types::Unknown, ::Parfe::TypeChecker::Types::Void
          false
        when ::Parfe::TypeChecker::Types::Nil
          subtype_within?(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:NilClass].freeze, arguments: [].freeze), sup, depth - 1)
        when ::Parfe::TypeChecker::Types::Bool
          subtype_within?(bool_classes, sup, depth - 1)
        when ::Parfe::TypeChecker::Types::Literal
          subtype_within?(literal_class(sub), sup, depth - 1)
        when ::Parfe::TypeChecker::Types::ClassInstance
          class_subtype?(sub, sup, depth - 1)
        when ::Parfe::TypeChecker::Types::Interface
          if sup.is_a?(::Parfe::TypeChecker::Types::Interface)
            sub.name == sup.name && arguments_subtype?(sub.name, sub.arguments, sup.arguments, false, depth - 1)
          else
            object?(sup)
          end
        when ::Parfe::TypeChecker::Types::ClassSingleton
          if sup.is_a?(::Parfe::TypeChecker::Types::ClassSingleton)
            singleton_ancestors(sub.name).include?(sup.name)
          else
            subtype_within?(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Class].freeze, arguments: [].freeze), sup, depth - 1)
          end
        when ::Parfe::TypeChecker::Types::Tuple
          case sup
          when ::Parfe::TypeChecker::Types::Tuple
            sup_types = sup.types
            sub.types.size == sup_types.size && sub.types.zip(sup_types).freeze.all? { |member, sup_member| sup_member.nil? || subtype_within?(member, sup_member, depth - 1) }
          else
            # A tuple is an array literal, which the Ruby freezes
            subtype_within?(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [::Parfe::TypeChecker::Types.union(sub.types)].freeze, ownership: :frozen), sup, depth - 1)
          end
        when ::Parfe::TypeChecker::Types::Record
          case sup
          when ::Parfe::TypeChecker::Types::Record
            sub.names.sort == sup.names.sort && sub.fields.all? { |field| subtype_within?(field.type, sup.field(field.name) || ::Parfe::TypeChecker::Types::Bottom.new(), depth - 1) }
          else
            symbol = ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Symbol].freeze, arguments: [].freeze)
            subtype_within?(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [symbol, ::Parfe::TypeChecker::Types.union(sub.types)].freeze, ownership: :frozen), sup, depth - 1)
          end
        when ::Parfe::TypeChecker::Types::Function
          case sup
          when ::Parfe::TypeChecker::Types::Function
            sup_parameters = sup.parameters
            sub.parameters.size == sup_parameters.size &&
              sub.parameters.zip(sup_parameters).freeze.all? { |parameter, sup_parameter| sup_parameter.nil? || subtype_within?(sup_parameter, parameter, depth - 1) } &&
              subtype_within?(sub.return_type, sup.return_type, depth - 1)
          else
            subtype_within?(::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Proc].freeze, arguments: [].freeze), sup, depth - 1)
          end
        when ::Parfe::TypeChecker::Types::Variable
          # A value of a type parameter can be an object that is only read, which a shared `Object` is not. `view T`
          # takes the values of `T`.
          sup.is_a?(::Parfe::TypeChecker::Types::Variable) && sup.name == sub.name && sup.ownership == :view
        else
          # `self` and `instance` are subtypes only of themselves, and of the top types
          object?(sup)
        end
      end

      # The objects of `data` and the sequences, the texts, the maps, and the sets of the specifications do not change,
      # and have no owners
      def immutable?(name)
        definition = @definitions.class_definition(name)
        definition ? definition.kind == :data || [[:seq].freeze, [:text].freeze, [:map].freeze, [:set].freeze].freeze.include?(name) : false
      end

      # A new object can be any, and any can be read. An object that nothing else changes can be of the
      # representation or shared, and is not known to be new. An object of the representation of `self` and a shared
      # one are not each other. A place that freezes what it takes takes a new object and one that nothing else
      # changes, which are frozen there.
      private def ownership_subtype?(given, sup)
        sub = (given == :freezing ? :frozen : given)
        if sup == :freezing
          return sub == :frozen || sole?(sub)
        end
        sub == sup || sup == :view || (sub == :fresh && sup != :fresh && sup != :frozen) || (sub == :unique && (sup.nil? || sup == :own))
      end

      private def sole?(ownership)
        ownership == :fresh || ownership == :unique
      end

      # `Object`, `BasicObject`, and `Kernel`, which every value but `nil` and the type variables is
      private def object?(subject)
        subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && [[:Object].freeze, [:BasicObject].freeze, [:Kernel].freeze].freeze.include?(subject.name)
      end

      private def class_subtype?(sub, sup, depth)

        if depth <= 0
          return false
        end
        case sup
        when ::Parfe::TypeChecker::Types::ClassInstance
          unless ownership_subtype?(sub.ownership, sup.ownership) || immutable?(sub.name)
            return false
          end
          ancestor = supertypes(sub).find { |candidate| candidate.name == sup.name }
          ancestor ? arguments_subtype?(sup.name, ancestor.arguments, sup.arguments, read_only?(sup), depth - 1) : false
        when ::Parfe::TypeChecker::Types::Interface
          # An object of an interface is shared, as one of a class without an ownership is
          unless ownership_subtype?(sub.ownership, nil) || immutable?(sub.name)
            return false
          end
          supertypes(sub).each do |ancestor|
            if implements?(ancestor, sup, depth - 1)
              return true
            end
          end
          false
        else
          false
        end
      end

      # Whether the class implements the interface, with type arguments that are subtypes of those of the interface
      private def implements?(ancestor, sup, depth)

        if depth <= 0
          return false
        end
        definition = @definitions.class_definition(ancestor.name)
        unless definition
          return false
        end
        mapping = mapping(definition.type_parameters, ancestor.arguments)
        implemented_types = definition.implements.dup.freeze
        implemented_types.each do |implemented|
          substituted = ::Parfe::TypeChecker::Types.substitute(implemented, mapping)
          if substituted.is_a?(::Parfe::TypeChecker::Types::Interface) && substituted.name == sup.name && arguments_subtype?(sup.name, substituted.arguments, sup.arguments, false, depth - 1)
            return true
          end
        end
        false
      end

      # An `Array`, a `Hash`, or a `Set` that is frozen or only read, which keeps no value that it is given, as its
      # methods without `modifies` only compare what they take: its type arguments are those of `out`
      def read_only?(subject)
        [:frozen, :freezing, :view].freeze.include?(subject.ownership) && [[:Array].freeze, [:Hash].freeze, [:Set].freeze].freeze.include?(subject.name)
      end

      # The type arguments, compared by the variance of the parameters, or as those of `out` where `read_only`
      private def arguments_subtype?(name, subs, sups, read_only, depth)

        if depth <= 0
          return false
        end
        definition = @definitions.class_definition(name)
        parameters = (definition ? definition.type_parameters : [].freeze).freeze
        count = subs.size
        index = 0
        while index < count

          sub = subs.fetch(index)
          sup = sups[index]
          parameter = parameters[index]
          variance = read_only ? :out : (parameter ? parameter.variance : nil)
          holds =
            if sup.nil?
              true
            elsif variance == :out
              subtype_within?(sub, sup, depth - 1)
            elsif variance == :in
              subtype_within?(sup, sub, depth - 1)
            else
              subtype_within?(sub, sup, depth - 1) && subtype_within?(sup, sub, depth - 1)
            end
          unless holds
            return false
          end
          index += 1
        end
        true
      end

      # The class and its superclasses
      private def singleton_ancestors(name); name.freeze
        names = ::Array.new()
        current = (name).freeze
        # Each class once, and `Object` and `BasicObject`, which a program may not declare
        rounds = @definitions.class_count + 2
        while current && rounds > 0

          rounds -= 1
          names << current
          definition = @definitions.class_definition(current)
          superclass = definition ? definition.superclass : nil
          current = superclass ? superclass.name : (current == [:Object].freeze || current == [:BasicObject].freeze ? nil : [:Object].freeze)
          if current && names.include?(current)
            current = nil
          end
        end
        names
      end
    end
  end
end
