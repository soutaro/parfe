module Roupe
  module TypeChecker
    # The subtyping relation, which is nominal: a class is a subtype of its ancestors, and of the interfaces it
    # implements
    class Subtyping
      def initialize(definitions)
        @definitions = definitions
        # The upper bounds of the type parameters where the checked code is, which `scope` sets
        @bounds = {}
        # The ancestors of the classes, which do not change after the definitions are read
        @ancestors = {}
        @supertypes = {}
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
        bounds = {}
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
          bound ? bounded_by(bound, bounds) : subject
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
          return [subject]
        end
        mapping = mapping(definition.type_parameters, subject.arguments)
        found = []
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
        elsif (definition.kind == :class || definition.kind == :data) && subject.name != [:BasicObject] && subject.name != [:Object]
          more_ancestors(found, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Object], arguments: []), subtyping).each { |ancestor| found << ancestor }
        elsif subject.name == [:Object]
          more_ancestors(found, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:BasicObject], arguments: []), subtyping).each { |ancestor| found << ancestor }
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
        mapping = {}
        parameters.each_with_index do |parameter, index|
          mapping[parameter.name] = arguments[index] || ::Roupe::TypeChecker::Types::Unknown.new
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
        ::Roupe::TypeChecker::Types::ClassInstance.new(name: [name], arguments: [])
      end

      # `bool` is `true | false`
      def bool_classes
        ::Roupe::TypeChecker::Types.union([::Roupe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass], arguments: []), ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass], arguments: [])])
      end

      def subtype?(sub, sup)
        if sub == sup || sub.is_a?(::Roupe::TypeChecker::Types::Invalid) || sup.is_a?(::Roupe::TypeChecker::Types::Invalid)
          return true
        end
        case sup
        when ::Roupe::TypeChecker::Types::Unknown, ::Roupe::TypeChecker::Types::Void
          return true
        when ::Roupe::TypeChecker::Types::Alias
          return subtype?(sub, @definitions.expand(sup))
        end
        case sub
        when ::Roupe::TypeChecker::Types::Bottom
          true
        when ::Roupe::TypeChecker::Types::Alias
          subtype?(@definitions.expand(sub), sup)
        when ::Roupe::TypeChecker::Types::Union
          sub.types.all? { |member| subtype?(member, sup) }
        when ::Roupe::TypeChecker::Types::Refinement
          # A refinement is a subtype of its base, and the checker proves that a value is of another refinement
          subtype?(sub.base, sup)
        when ::Roupe::TypeChecker::Types::Variable
          # A type parameter is a subtype of what its upper bound is, and of a union with the parameter
          bound = @bounds[sub.name]
          (bound ? subtype?(bound, sup) : false) || subtype_of_members?(sub, sup)
        else
          subtype_of_members?(sub, sup)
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
          subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:NilClass], arguments: []), sup)
        when ::Roupe::TypeChecker::Types::Bool
          subtype?(bool_classes, sup)
        when ::Roupe::TypeChecker::Types::Literal
          subtype?(literal_class(sub), sup)
        when ::Roupe::TypeChecker::Types::ClassInstance
          class_subtype?(sub, sup)
        when ::Roupe::TypeChecker::Types::Interface
          if sup.is_a?(::Roupe::TypeChecker::Types::Interface)
            sub.name == sup.name && arguments_subtype?(sub.name, sub.arguments, sup.arguments)
          else
            object?(sup)
          end
        when ::Roupe::TypeChecker::Types::ClassSingleton
          if sup.is_a?(::Roupe::TypeChecker::Types::ClassSingleton)
            singleton_ancestors(sub.name).include?(sup.name)
          else
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Class], arguments: []), sup)
          end
        when ::Roupe::TypeChecker::Types::Tuple
          case sup
          when ::Roupe::TypeChecker::Types::Tuple
            sub.types.size == sup.types.size && sub.types.each_with_index.all? { |member, index| subtype?(member, sup.types.fetch(index)) }
          else
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [::Roupe::TypeChecker::Types.union(sub.types)]), sup)
          end
        when ::Roupe::TypeChecker::Types::Record
          case sup
          when ::Roupe::TypeChecker::Types::Record
            sub.fields.keys.sort == sup.fields.keys.sort && sub.fields.all? { |name, field| subtype?(field, sup.fields.fetch(name)) }
          else
            symbol = ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Symbol], arguments: [])
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash], arguments: [symbol, ::Roupe::TypeChecker::Types.union(sub.fields.values)]), sup)
          end
        when ::Roupe::TypeChecker::Types::Function
          case sup
          when ::Roupe::TypeChecker::Types::Function
            sub.parameters.size == sup.parameters.size &&
              sub.parameters.each_with_index.all? { |parameter, index| subtype?(sup.parameters.fetch(index), parameter) } &&
              subtype?(sub.return_type, sup.return_type)
          else
            subtype?(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Proc], arguments: []), sup)
          end
        else
          # A type variable, `self`, and `instance` are subtypes only of themselves, and of the top types
          object?(sup)
        end
      end

      # The objects of `data` do not change, and have no owners
      def immutable?(name)
        definition = @definitions.class_definition(name)
        definition ? definition.kind == :data : false
      end

      # A new object can be any, and any can be read. An object of the representation of `self` and a shared one are
      # not each other.
      private def ownership_subtype?(sub, sup)
        sub == sup || sup == :view || (sub == :fresh && sup != :fresh && sup != :frozen)
      end

      # `Object`, `BasicObject`, and `Kernel`, which every value but `nil` and the type variables is
      private def object?(subject)
        subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && [[:Object], [:BasicObject], [:Kernel]].include?(subject.name)
      end

      private def class_subtype?(sub, sup)
        case sup
        when ::Roupe::TypeChecker::Types::ClassInstance
          unless ownership_subtype?(sub.ownership, sup.ownership) || immutable?(sub.name)
            return false
          end
          ancestor = supertypes(sub).find { |candidate| candidate.name == sup.name }
          ancestor ? arguments_subtype?(sup.name, ancestor.arguments, sup.arguments) : false
        when ::Roupe::TypeChecker::Types::Interface
          supertypes(sub).any? do |ancestor|
            definition = @definitions.class_definition(ancestor.name)
            if definition
              mapping = mapping(definition.type_parameters, ancestor.arguments)
              definition.implements.any? do |implemented|
                substituted = ::Roupe::TypeChecker::Types.substitute(implemented, mapping)
                substituted.is_a?(::Roupe::TypeChecker::Types::Interface) && substituted.name == sup.name && arguments_subtype?(sup.name, substituted.arguments, sup.arguments)
              end
            else
              false
            end
          end
        else
          false
        end
      end

      # The type arguments, compared by the variance of the parameters
      private def arguments_subtype?(name, subs, sups)
        definition = @definitions.class_definition(name)
        parameters = definition ? definition.type_parameters : []
        subs.each_with_index.all? do |sub, index|
          sup = sups[index]
          if sup.nil?
            true
          else
            parameter = parameters[index]
            case parameter ? parameter.variance : nil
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
      private def singleton_ancestors(name)
        names = []
        current = name
        while current
          names << current
          definition = @definitions.class_definition(current)
          superclass = definition ? definition.superclass : nil
          current = superclass ? superclass.name : (current == [:Object] || current == [:BasicObject] ? nil : [:Object])
          if current && names.include?(current)
            current = nil
          end
        end
        names
      end
    end
  end
end
