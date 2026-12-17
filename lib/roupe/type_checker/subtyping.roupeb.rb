# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The subtyping relation, which is nominal: a class is a subtype of its ancestors, and of the interfaces it
    # implements
    class Subtyping






      def initialize(definitions)
        @definitions = definitions
        # The upper bounds of the type parameters where the checked code is, which `scope` sets
        @bounds = ::Hash.new()
        # The ancestors of the classes, which do not change after the definitions are read
        @ancestors = ::Hash.new()
        @supertypes = ::Hash.new()
        # The pairs of types with an alias whose subtyping is being decided, which hold where they are met again
        @assumed = ::Array.new()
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
          if bound && !hidden.include?(parameter.name) && ::Roupe::TypeChecker::Types.variables(bound).none? { |name| hidden.include?(name) }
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
        bounded_by(subject, @bounds)
      end

      # The same with the upper bounds of `bounds`
      def bounded_by(subject, bounds)
        if bounds.empty?
          return subject
        end
        case subject
        when ::Roupe::TypeChecker::Types::Variable
          bound = bounds[subject.name]
          if bound
            subject.ownership == :view ? ::Roupe::TypeChecker::Types.viewed(bounded_by(bound, bounds)) : bounded_by(bound, bounds)
          else
            subject
          end
        when ::Roupe::TypeChecker::Types::Union
          ::Roupe::TypeChecker::Types.union(subject.types.map { |member| bounded_by(member, bounds) })
        when ::Roupe::TypeChecker::Types::Alias
          expanded = @definitions.expand(subject)
          replaced = bounded_by(expanded, bounds)
          replaced == expanded ? subject : replaced
        else
          subject
        end
      end

      # The ancestors of the instances of a class, from the nearest: the prepended modules, the class, the mixed
      # modules, and the ancestors of the superclass. A class without superclass inherits `Object`.
      def ancestors(subject)
        collect_ancestors(subject, false)
      end

      # The ancestors that the class is a subtype of: a class with a `redefine` method is not a subtype of its superclass,
      # but it is an `Object`
      def supertypes(subject)
        collect_ancestors(subject, true)
      end

      private def collect_ancestors(subject, subtyping)
        memo = subtyping ? @supertypes : @ancestors
        known = memo[subject]
        if known
          return known
        end
        definition = @definitions.class_definition(subject.name)
        unless definition
          return [subject].freeze
        end
        mapping = mapping(definition.type_parameters, subject.arguments)
        found = ::Array.new()
        mixins = definition.mixins.reverse
        mixins.each do |mixin|
          if mixin.kind == :prepend
            more_ancestors(found, substitute_class(mixin.type, mapping), subtyping).each { |ancestor| found << ancestor }
          end
        end
        found << subject
        mixins.each do |mixin|
          if mixin.kind != :prepend
            more_ancestors(found, substitute_class(mixin.type, mapping), subtyping).each { |ancestor| found << ancestor }
          end
        end
        superclass = definition.superclass
        if superclass && !(subtyping && definition.redefines)
          more_ancestors(found, substitute_class(superclass, mapping), subtyping).each { |ancestor| found << ancestor }
        elsif (definition.kind == :class || definition.kind == :data) && subject.name != [:BasicObject].freeze && subject.name != [:Object].freeze
          more_ancestors(found, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Object].freeze, arguments: [].freeze), subtyping).each { |ancestor| found << ancestor }
        elsif subject.name == [:Object].freeze
          more_ancestors(found, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:BasicObject].freeze, arguments: [].freeze), subtyping).each { |ancestor| found << ancestor }
        end
        memo.store(subject, found)
        found
      end

      # The ancestors of `subject` that are not found yet
      private def more_ancestors(found, subject, subtyping)
        collect_ancestors(subject, subtyping).reject { |ancestor| found.any? { |existing| existing.name == ancestor.name } }
      end

      private def substitute_class(subject, mapping)
        substituted = ::Roupe::TypeChecker::Types.substitute(subject, mapping)
        substituted.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? substituted : subject
      end

      def mapping(parameters, arguments)
        mapping = ::Hash.new()
        parameters.each_with_index do |parameter, index|
          mapping[parameter.name] = arguments[index] || ::Roupe::TypeChecker::Types::Unknown.new()
        end
        mapping
      end

      # The class of the values of a literal
      def literal_class(literal)
        value = literal.value
        name =
          case value
          when ::Integer then :Integer
          when ::String then :String
          when ::Symbol then :Symbol
          when true then :TrueClass
          else :FalseClass
          end
        # A string literal is frozen
        ::Roupe::TypeChecker::Types::ClassInstance.new(name: [name].freeze, arguments: [].freeze, ownership: name == :String ? :frozen : nil)
      end

      # `bool` is `true | false`
      def bool_classes
        ::Roupe::TypeChecker::Types.union([::Roupe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass].freeze, arguments: [].freeze), ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass].freeze, arguments: [].freeze)].freeze)
      end

      def subtype?(sub, sup)
        if sub == sup || sub.is_a?(::Roupe::TypeChecker::Types::Invalid) || sup.is_a?(::Roupe::TypeChecker::Types::Invalid)
          return true
        end
        case sup
        when ::Roupe::TypeChecker::Types::Unknown, ::Roupe::TypeChecker::Types::Void
          return true
        when ::Roupe::TypeChecker::Types::Alias
          return assuming(sub, sup) { subtype?(sub, @definitions.expand(sup)) }
        end
        case sub
        when ::Roupe::TypeChecker::Types::Bottom
          true
        when ::Roupe::TypeChecker::Types::Alias
          assuming(sub, sup) { subtype?(@definitions.expand(sub), sup) }
        when ::Roupe::TypeChecker::Types::Union
          sub.types.all? { |member| subtype?(member, sup) }
        when ::Roupe::TypeChecker::Types::Refinement
          # A refinement is a subtype of its base, and the checker proves that a value is of another refinement
          subtype?(sub.base, sup)
        when ::Roupe::TypeChecker::Types::Variable
          # A type parameter is a subtype of what its upper bound is, and of a union with the parameter
          bound = @bounds[sub.name]
          (bound ? subtype?(sub.ownership == :view ? ::Roupe::TypeChecker::Types.viewed(bound) : bound, sup) : false) || subtype_of_members?(sub, sup)
        else
          subtype_of_members?(sub, sup)
        end
      end

      # The subtyping of a type with an alias, which an alias that names itself in its type arguments, as
      # `type tree = Leaf | Node⟨tree⟩`, meets again: it holds there, as the types are the same as far as they are
      # read, and fails only where a part of them that is not an alias does
      private def assuming(sub, sup, &blk)
        pair = [sub, sup].freeze
        if @assumed.include?(pair)
          return true
        end
        @assumed.push(pair)
        begin
          yield
        ensure ($stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)) if $! && (!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) }));
          @assumed.pop
        end
      end

      # `sub` is not a union or an alias, and is a subtype of a member of `sup`
      private def subtype_of_members?(sub, sup)
        if sup.is_a?(::Roupe::TypeChecker::Types::Union)
          sup.types.any? { |member| subtype?(sub, member) }
        else
          subtype_of_member?(sub, sup)
        end
      end

      # Neither type is a union or an alias
      private def subtype_of_member?(sub, sup)
        if sup.is_a?(::Roupe::TypeChecker::Types::Bool)
          return subtype?(sub, bool_classes)
        end
        if sup.is_a?(::Roupe::TypeChecker::Types::Refinement)
          return false
        end
        case sub
        when ::Roupe::TypeChecker::Types::Unknown, ::Roupe::TypeChecker::Types::Void
          false
        when ::Roupe::TypeChecker::Types::Nil
          subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:NilClass].freeze, arguments: [].freeze), sup)
        when ::Roupe::TypeChecker::Types::Bool
          subtype?(bool_classes, sup)
        when ::Roupe::TypeChecker::Types::Literal
          subtype?(literal_class(sub), sup)
        when ::Roupe::TypeChecker::Types::ClassInstance
          class_subtype?(sub, sup)
        when ::Roupe::TypeChecker::Types::Interface
          if sup.is_a?(::Roupe::TypeChecker::Types::Interface)
            sub.name == sup.name && arguments_subtype?(sub.name, sub.arguments, sup.arguments, false)
          else
            object?(sup)
          end
        when ::Roupe::TypeChecker::Types::ClassSingleton
          if sup.is_a?(::Roupe::TypeChecker::Types::ClassSingleton)
            singleton_ancestors(sub.name).include?(sup.name)
          else
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Class].freeze, arguments: [].freeze), sup)
          end
        when ::Roupe::TypeChecker::Types::Tuple
          case sup
          when ::Roupe::TypeChecker::Types::Tuple
            sub.types.size == sup.types.size && sub.types.each_with_index.all? { |member, index| subtype?(member, sup.types.fetch(index)) }
          else
            # A tuple is an array literal, which the Ruby freezes
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [::Roupe::TypeChecker::Types.union(sub.types)].freeze, ownership: :frozen), sup)
          end
        when ::Roupe::TypeChecker::Types::Record
          case sup
          when ::Roupe::TypeChecker::Types::Record
            sub.fields.keys.sort == sup.fields.keys.sort && sub.fields.all? { |name, field| subtype?(field, sup.fields.fetch(name)) }
          else
            symbol = ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Symbol].freeze, arguments: [].freeze)
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [symbol, ::Roupe::TypeChecker::Types.union(sub.fields.values)].freeze, ownership: :frozen), sup)
          end
        when ::Roupe::TypeChecker::Types::Function
          case sup
          when ::Roupe::TypeChecker::Types::Function
            sub.parameters.size == sup.parameters.size &&
              sub.parameters.each_with_index.all? { |parameter, index| subtype?(sup.parameters.fetch(index), parameter) } &&
              subtype?(sub.return_type, sup.return_type)
          else
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Proc].freeze, arguments: [].freeze), sup)
          end
        when ::Roupe::TypeChecker::Types::Variable
          # A value of a type parameter can be an object that is only read, which a shared `Object` is not. `view T`
          # takes the values of `T`.
          sup.is_a?(::Roupe::TypeChecker::Types::Variable) && sup.name == sub.name && sup.ownership == :view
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
        sub = given == :freezing ? :frozen : given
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
        subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && [[:Object].freeze, [:BasicObject].freeze, [:Kernel].freeze].freeze.include?(subject.name)
      end

      private def class_subtype?(sub, sup)
        case sup
        when ::Roupe::TypeChecker::Types::ClassInstance
          unless ownership_subtype?(sub.ownership, sup.ownership) || immutable?(sub.name)
            return false
          end
          ancestor = supertypes(sub).find { |candidate| candidate.name == sup.name }
          ancestor ? arguments_subtype?(sup.name, ancestor.arguments, sup.arguments, read_only?(sup)) : false
        when ::Roupe::TypeChecker::Types::Interface
          # An object of an interface is shared, as one of a class without an ownership is
          unless ownership_subtype?(sub.ownership, nil) || immutable?(sub.name)
            return false
          end
          supertypes(sub).any? do |ancestor|
            definition = @definitions.class_definition(ancestor.name)
            if definition
              mapping = mapping(definition.type_parameters, ancestor.arguments)
              definition.implements.any? do |implemented|
                substituted = ::Roupe::TypeChecker::Types.substitute(implemented, mapping)
                substituted.is_a?(::Roupe::TypeChecker::Types::Interface) && substituted.name == sup.name && arguments_subtype?(sup.name, substituted.arguments, sup.arguments, false)
              end
            else
              false
            end
          end
        else
          false
        end
      end

      # An `Array`, a `Hash`, or a `Set` that is frozen or only read, which keeps no value that it is given, as its
      # `pure` methods only compare what they take: its type arguments are those of `out`
      def read_only?(subject)
        [:frozen, :freezing, :view].freeze.include?(subject.ownership) && [[:Array].freeze, [:Hash].freeze, [:Set].freeze].freeze.include?(subject.name)
      end

      # The type arguments, compared by the variance of the parameters, or as those of `out` where `read_only`
      private def arguments_subtype?(name, subs, sups, read_only)
        definition = @definitions.class_definition(name)
        parameters = definition ? definition.type_parameters : [].freeze
        subs.each_with_index.all? do |sub, index|
          sup = sups[index]
          if sup.nil?
            true
          else
            parameter = parameters[index]
            case read_only ? :out : (parameter ? parameter.variance : nil)
            when :out
              subtype?(sub, sup)
            when :in
              subtype?(sup, sub)
            else
              subtype?(sub, sup) && subtype?(sup, sub)
            end
          end
        end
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
