module Roupe
  module TypeChecker
    # The types the checker works on: the data in this module. The names of classes, interfaces, and type aliases are
    # absolute paths.
    module Types
      # `Array⟨Integer⟩`. `ownership` is nil for an object that may be shared, `:own` for one of the representation of
      # `self`, `:view` for one that is only read, and `:fresh` for a new one, which can become any of them, as a method
      # that returns `fresh T` gives.
      ClassInstance = ::Data.define(:name, :arguments, :ownership) do
        def initialize(ownership: nil, **fields)
          super
        end

        def to_s
          ownership_text = ownership ? "#{ownership} " : ""
          "#{ownership_text}#{::Roupe::TypeChecker::Types.name_with_arguments(name, arguments)}"
        end
      end

      # The class itself, as the value of the constant `Array`
      ClassSingleton = ::Data.define(:name) do
        def to_s
          "singleton(#{name.join("::")})"
        end
      end

      # `Each⟨Integer⟩`
      Interface = ::Data.define(:name, :arguments) do
        def to_s
          ::Roupe::TypeChecker::Types.name_with_arguments(name, arguments)
        end
      end

      # A type alias, which is expanded where its structure matters
      Alias = ::Data.define(:name, :arguments) do
        def to_s
          ::Roupe::TypeChecker::Types.name_with_arguments(name, arguments)
        end
      end

      # Its members are not unions, and are different
      Union = ::Data.define(:types) do
        def to_s
          types.map { |member| member.is_a?(::Roupe::TypeChecker::Types::Function) ? "(#{member})" : member.to_s }.join(" | ")
        end
      end

      Tuple = ::Data.define(:types) do
        def to_s
          "[#{types.map { |member| member.to_s }.join(", ")}]"
        end
      end

      Record = ::Data.define(:fields) do
        def to_s
          "{ #{fields.map { |name, field| "#{name}: #{field}" }.join(", ")} }"
        end
      end

      # `{ n :: Integer where n ≥ 0 }`: the values of `base` of which the formula holds, where `name` is the value. The
      # formula is read in `context`.
      Refinement = ::Data.define(:base, :name, :formula, :context) do
        def to_s
          "{ #{name} :: #{base} where #{formula.location.text.gsub(/\s+/, " ")} }"
        end
      end

      # `λ(T) [self: B] → U raises E`
      Function = ::Data.define(:parameters, :self_type, :return_type, :raises) do
        def initialize(self_type: nil, **fields)
          super
        end

        def to_s
          binding = self_type ? " [self: #{self_type}]" : ""
          exceptions = raises.empty? ? "" : " raises #{raises.map { |exception| exception.to_s }.join(" | ")}"
          "λ(#{parameters.map { |parameter| parameter.to_s }.join(", ")})#{binding} → #{return_type}#{exceptions}"
        end
      end

      # `:paid`, `"a"`, `1`, `true`
      Literal = ::Data.define(:value) do
        def to_s
          value.inspect
        end
      end

      # A type parameter
      Variable = ::Data.define(:name) do
        def to_s
          name.to_s
        end
      end

      Nil = ::Data.define do
        def to_s
          "nil"
        end
      end

      Bool = ::Data.define do
        def to_s
          "bool"
        end
      end

      Void = ::Data.define do
        def to_s
          "void"
        end
      end

      # The top type, whose values must be narrowed before they are used
      Unknown = ::Data.define do
        def to_s
          "unknown"
        end
      end

      # The type of the expressions that do not return, as `return` and `raise`
      Bottom = ::Data.define do
        def to_s
          "bottom"
        end
      end

      # The type of an expression with an error, which is a subtype and a supertype of every type, so that one error
      # does not cause more
      Invalid = ::Data.define do
        def to_s
          "unknown"
        end
      end

      # The type of the receiver
      SelfType = ::Data.define do
        def to_s
          "self"
        end
      end

      # The instance of the class of the receiver
      InstanceType = ::Data.define do
        def to_s
          "instance"
        end
      end

      # Written without the leading `::`, as in the source
      def self.name_with_arguments(name, arguments)
        path = name.join("::")
        arguments.empty? ? path : "#{path}⟨#{arguments.map { |argument| argument.to_s }.join(", ")}⟩"
      end

      # The union of the types, flattened and without duplicates. `bottom` disappears, and `unknown` absorbs the others.
      def self.union(types)
        members = []
        # A union can have a hundred members, as that of the nodes of the syntax tree, which a table finds faster
        large = types.sum { |each_type| each_type.is_a?(::Roupe::TypeChecker::Types::Union) ? each_type.types.size : 1 } > 8
        seen = {}
        types.each do |each_type|
          flattened = each_type.is_a?(::Roupe::TypeChecker::Types::Union) ? each_type.types : [each_type]
          flattened.each do |member|
            unless member.is_a?(::Roupe::TypeChecker::Types::Bottom) || (large ? seen.key?(member) : members.include?(member))
              if large
                seen[member] = true
              end
              members << member
            end
          end
        end
        if members.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Invalid) }
          return ::Roupe::TypeChecker::Types::Invalid.new
        end
        if members.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Unknown) }
          return ::Roupe::TypeChecker::Types::Unknown.new
        end
        case members.size
        when 0
          ::Roupe::TypeChecker::Types::Bottom.new
        when 1
          members.fetch(0)
        else
          ::Roupe::TypeChecker::Types::Union.new(types: members)
        end
      end

      def self.optional(subject)
        union([subject, ::Roupe::TypeChecker::Types::Nil.new])
      end

      # Replaces the type variables
      def self.substitute(subject, mapping)
        if mapping.empty?
          return subject
        end
        case subject
        when ::Roupe::TypeChecker::Types::Variable
          mapping.fetch(subject.name, subject)
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.with(arguments: subject.arguments.map { |argument| substitute(argument, mapping) })
        when ::Roupe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| substitute(argument, mapping) })
        when ::Roupe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| substitute(argument, mapping) })
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| substitute(member, mapping) })
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| substitute(member, mapping) })
        when ::Roupe::TypeChecker::Types::Record
          fields = {}
          subject.fields.each { |name, field| fields[name] = substitute(field, mapping) }
          subject.with(fields: fields)
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: substitute(subject.base, mapping))
        when ::Roupe::TypeChecker::Types::Function
          binding = subject.self_type
          subject.with(
            parameters: subject.parameters.map { |parameter| substitute(parameter, mapping) },
            self_type: binding ? substitute(binding, mapping) : nil,
            return_type: substitute(subject.return_type, mapping),
            raises: subject.raises.map { |exception| substitute(exception, mapping) }
          )
        else
          subject
        end
      end

      # The type with the ownership `from` replaced with `to`, as another object sees it: the representation of the
      # receiver is a view from outside, and a parameter of the representation takes a new object
      def self.adapt(subject, from, to)
        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| adapt(argument, from, to) }
          subject.with(arguments: arguments, ownership: subject.ownership == from ? to : subject.ownership)
        when ::Roupe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| adapt(argument, from, to) })
        when ::Roupe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| adapt(argument, from, to) })
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| adapt(member, from, to) })
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| adapt(member, from, to) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: adapt(subject.base, from, to))
        when ::Roupe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| adapt(parameter, from, to) },
            return_type: adapt(subject.return_type, from, to)
          )
        else
          subject
        end
      end

      # Replaces `self` and `instance` with the types of the receiver
      def self.bind_self(subject, receiver, instance_type)
        case subject
        when ::Roupe::TypeChecker::Types::SelfType
          receiver
        when ::Roupe::TypeChecker::Types::InstanceType
          instance_type
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.with(arguments: subject.arguments.map { |argument| bind_self(argument, receiver, instance_type) })
        when ::Roupe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| bind_self(argument, receiver, instance_type) })
        when ::Roupe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| bind_self(argument, receiver, instance_type) })
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| bind_self(member, receiver, instance_type) })
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| bind_self(member, receiver, instance_type) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: bind_self(subject.base, receiver, instance_type))
        when ::Roupe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| bind_self(parameter, receiver, instance_type) },
            return_type: bind_self(subject.return_type, receiver, instance_type)
          )
        else
          subject
        end
      end

      # The names of the classes, the interfaces, and the aliases in the type
      def self.names(subject)
        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance, ::Roupe::TypeChecker::Types::Interface, ::Roupe::TypeChecker::Types::Alias
          [subject.name] + subject.arguments.flat_map { |argument| names(argument) }
        when ::Roupe::TypeChecker::Types::ClassSingleton
          [subject.name]
        when ::Roupe::TypeChecker::Types::Union, ::Roupe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| names(member) }
        when ::Roupe::TypeChecker::Types::Record
          subject.fields.values.flat_map { |field| names(field) }
        when ::Roupe::TypeChecker::Types::Refinement
          names(subject.base)
        when ::Roupe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| names(parameter) } + names(subject.return_type)
        else
          []
        end
      end

      # The type variables in the type
      def self.variables(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Variable
          [subject.name]
        when ::Roupe::TypeChecker::Types::ClassInstance, ::Roupe::TypeChecker::Types::Interface, ::Roupe::TypeChecker::Types::Alias
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Roupe::TypeChecker::Types::Union, ::Roupe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| variables(member) }
        when ::Roupe::TypeChecker::Types::Record
          subject.fields.values.flat_map { |field| variables(field) }
        when ::Roupe::TypeChecker::Types::Refinement
          variables(subject.base)
        when ::Roupe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| variables(parameter) } + variables(subject.return_type)
        else
          []
        end
      end
    end
  end
end
