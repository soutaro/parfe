# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # The types the checker works on: the data in this module. The names of classes, interfaces, and type aliases are
    # absolute paths.
    module Types
      class ClassInstance
        def to_s

          ownership_text = ownership ? "#{ownership == :freezing ? :frozen : ownership} " : "".freeze
          "#{ownership_text}#{::Parfe::TypeChecker::Types.name_with_arguments(name, arguments.map { |argument| argument.to_s })}"
        end
      end

      class ClassSingleton
        def to_s
          "singleton(#{name.join("::".freeze)})"
        end
      end

      class Interface
        def to_s

          ::Parfe::TypeChecker::Types.name_with_arguments(name, arguments.map { |argument| argument.to_s })
        end
      end

      class Alias
        def to_s

          if name == ::Parfe::TypeChecker::Types::DIFFERENCE
            # The texts are written in a block of the arguments, which are smaller than the alias
            texts = arguments.map { |argument| argument.is_a?(::Parfe::TypeChecker::Types::Union) || argument.is_a?(::Parfe::TypeChecker::Types::Function) ? "(#{argument})" : argument.to_s }
            removed_text = ::Parfe::TypeChecker::Types.difference?(arguments.fetch(1)) ? "(#{texts.fetch(1)})" : texts.fetch(1)
            return "#{texts.fetch(0)} ∖ #{removed_text}"
          end
          ::Parfe::TypeChecker::Types.name_with_arguments(name, arguments.map { |argument| argument.to_s })
        end
      end

      # The name of the aliases of differences, which no alias of a program has
      DIFFERENCE = ([:"∖"].freeze).freeze

      def self.difference(ty, removed)
        ::Parfe::TypeChecker::Types::Alias.new(name: ::Parfe::TypeChecker::Types::DIFFERENCE, arguments: [ty, removed].freeze)
      end

      def self.difference?(subject)
        subject.is_a?(::Parfe::TypeChecker::Types::Alias) && subject.name == ::Parfe::TypeChecker::Types::DIFFERENCE
      end

      def self.literal_class(literal)
        value = literal.value
        name =
          case value
          when ::Integer then :Integer
          when ::String then :String
          when ::Symbol then :Symbol
          when true then :TrueClass
          else :FalseClass
          end
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: [name].freeze, arguments: [].freeze, ownership: name == :String ? :frozen : nil)
      end

      class Union
        def to_s

          types.map { |member| member.is_a?(::Parfe::TypeChecker::Types::Function) ? "(#{member})" : member.to_s }.join(" | ".freeze)
        end
      end

      class Tuple
        def to_s

          "[#{types.map { |member| member.to_s }.join(", ".freeze)}]"
        end
      end

      class Record
        def to_s

          "{ #{fields.map { |field| "#{field.name}: #{field.type}" }.join(", ".freeze)} }"
        end

        def field(name)
          fields.each do |field|
            if field.name == name
              return field.type
            end
          end
          nil
        end

        def names
          fields.map { |field| field.name }
        end

        def types
          fields.map { |field| field.type }
        end
      end

      class Refinement
        def to_s

          "{ #{name} :: #{base} where #{formula.location.text.gsub(/\s+/, " ".freeze)} }"
        end
      end

      class Function
        def to_s

          binding = self_type ? " [self: #{self_type}]" : "".freeze
          exceptions = self.raises.empty? ? "".freeze : " raises #{self.raises.map { |exception| exception.to_s }.join(" | ".freeze)}"
          "λ(#{parameters.map { |parameter| parameter.to_s }.join(", ".freeze)})#{binding} → #{return_type}#{exceptions}"
        end
      end

      class Literal
        def to_s
          value.inspect
        end
      end

      class Variable
        def to_s
          ownership ? "#{ownership} #{name}" : name.to_s
        end
      end

      class Nil
        def to_s
          "nil".freeze
        end
      end

      class Bool
        def to_s
          "bool".freeze
        end
      end

      class Void
        def to_s
          "void".freeze
        end
      end

      class Unknown
        def to_s
          "unknown".freeze
        end
      end

      class Bottom
        def to_s
          "bottom".freeze
        end
      end

      class Invalid
        def to_s
          "unknown".freeze
        end
      end

      class SelfType
        def to_s
          "self".freeze
        end
      end

      class InstanceType
        def to_s
          "instance".freeze
        end
      end

      def self.name_with_arguments(name, arguments)
        path = name.join("::".freeze)
        arguments.empty? ? path : "#{path}⟨#{arguments.join(", ".freeze)}⟩"
      end

      def self.union(types)
        parts = ::Array.new()
        # A union can have a hundred members, as that of the nodes of the syntax tree, which a table finds faster
        large = types.sum { |each_type| each_type.is_a?(::Parfe::TypeChecker::Types::Union) ? each_type.types.size : 1 } > 8
        seen = ::Hash.new()
        erroneous = false
        absorbed = false
        count = types.size
        index = 0
        while index < count






          current = types.fetch(index)
          case current
          when ::Parfe::TypeChecker::Types::Union
            inner = current.types
            inner_count = inner.size
            at = 0
            while at < inner_count



              part = inner.fetch(at)
              unless known?(parts, seen, large, part)
                if large
                  seen[part] = true
                end
                parts << part
              end
              at += 1
            end
          when ::Parfe::TypeChecker::Types::Invalid
            erroneous = true
          when ::Parfe::TypeChecker::Types::Unknown
            absorbed = true
          when ::Parfe::TypeChecker::Types::Bottom
            # `bottom` disappears
            nil
          else
            unless known?(parts, seen, large, current)
              if large
                seen[current] = true
              end
              parts << current
            end
          end
          index += 1
        end
        if erroneous
          return ::Parfe::TypeChecker::Types::Invalid.new()
        end
        if absorbed
          return ::Parfe::TypeChecker::Types::Unknown.new()
        end
        size = parts.size
        if size == 0
          ::Parfe::TypeChecker::Types::Bottom.new()
        elsif size == 1
          parts.fetch(0)
        else
          ::Parfe::TypeChecker::Types::Union.new(types: parts.dup)
        end
      end

      # Whether the members have one that is equal to the type, which the table has where there are many
      private_class_method def self.known?(parts, seen, large, part)

        if parts.size == 0
          return false
        end
        large ? seen.key?(part) : parts.include?(part)
      end

      def self.instance(subject)
        unless subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          raise "#{subject} is not of a class"
        end
        subject
      end

      def self.content_key(subject)
        unless subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (subject.ownership == :frozen || subject.ownership == :freezing)
          return nil
        end
        element = plain_elements(subject)
        element ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:seq].freeze, arguments: [element].freeze) : nil
      end

      def self.plain_elements(subject)
        unless subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && subject.name == [:Array].freeze
          return nil
        end
        element = subject.arguments[0]
        unless element
          return nil
        end
        plain = (element.is_a?(::Parfe::TypeChecker::Types::Union) ? element.types : ([element].freeze)).all? do |member|
          (member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (member.name == [:Symbol].freeze || member.name == [:Integer].freeze) && member.arguments.empty?) ||
            (member.is_a?(::Parfe::TypeChecker::Types::Literal) && (member.value.is_a?(::Symbol) || member.value.is_a?(::Integer)))
        end
        plain ? element : nil
      end

      def self.optional(subject)
        union([subject, ::Parfe::TypeChecker::Types::Nil.new()].freeze)
      end

      def self.substitute(subject, mapping)

        if mapping.empty?
          return subject
        end
        case subject
        when ::Parfe::TypeChecker::Types::Variable
          argument = mapping[subject.name]
          if argument.nil?
            subject
          else
            subject.ownership == :view ? viewed(argument) : argument
          end
        when ::Parfe::TypeChecker::Types::ClassInstance
          subject.with(arguments: subject.arguments.map { |argument| substitute(argument, mapping) })
        when ::Parfe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| substitute(argument, mapping) })
        when ::Parfe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| substitute(argument, mapping) })
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| substitute(member, mapping) })
        when ::Parfe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| substitute(member, mapping) })
        when ::Parfe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: substitute(field.type, mapping)) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: substitute(subject.base, mapping))
        when ::Parfe::TypeChecker::Types::Function
          binding = subject.self_type
          subject.with(
            parameters: subject.parameters.map { |parameter| substitute(parameter, mapping) },
            self_type: binding ? substitute(binding, mapping) : nil,
            return_type: substitute(subject.return_type, mapping),
            raises: subject.raises.map { |exception| instance(substitute(exception, mapping)) }
          )
        else
          subject
        end
      end

      def self.viewed(subject)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance, ::Parfe::TypeChecker::Types::Variable
          subject.with(ownership: :view)
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| viewed(member) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: viewed(subject.base))
        else
          subject
        end
      end

      def self.freezing(subject)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance
          subject.ownership == :frozen ? subject.with(ownership: :freezing) : subject
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| freezing(member) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: freezing(subject.base))
        else
          subject
        end
      end

      def self.adapt(subject, from, to)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| adapt(argument, from, to) }
          ownership = (subject.ownership == from ? to : subject.ownership)
          subject.with(arguments: arguments, ownership: ownership)
        when ::Parfe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| adapt(argument, from, to) })
        when ::Parfe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| adapt(argument, from, to) })
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| adapt(member, from, to) })
        when ::Parfe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| adapt(member, from, to) })
        when ::Parfe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: adapt(field.type, from, to)) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: adapt(subject.base, from, to))
        when ::Parfe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| adapt(parameter, from, to) },
            return_type: adapt(subject.return_type, from, to)
          )
        else
          subject
        end
      end

      def self.read(subject)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| read(argument) }
          ownership = subject.ownership
          if ownership == :own || (ownership.nil? && arguments != subject.arguments)
            ownership = :view
          end
          subject.with(arguments: arguments, ownership: ownership)
        when ::Parfe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| read(argument) })
        when ::Parfe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| read(argument) })
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| read(member) })
        when ::Parfe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| read(member) })
        when ::Parfe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: read(field.type)) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: read(subject.base))
        when ::Parfe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| read(parameter) },
            return_type: read(subject.return_type)
          )
        else
          subject
        end
      end

      def self.substitute_read(subject, mapping, kept)

        case subject
        when ::Parfe::TypeChecker::Types::Variable
          argument = substitute(subject, mapping)
          kept.include?(subject.name) ? argument : read(argument)
        when ::Parfe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| substitute_read(argument, mapping, kept) }
          ownership = subject.ownership
          if (ownership.nil? || ownership == :own) && arguments != subject.arguments.map { |argument| substitute(argument, mapping) }
            ownership = :view
          end
          subject.with(arguments: arguments, ownership: ownership)
        when ::Parfe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| substitute_read(argument, mapping, kept) })
        when ::Parfe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| substitute_read(argument, mapping, kept) })
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| substitute_read(member, mapping, kept) })
        when ::Parfe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| substitute_read(member, mapping, kept) })
        when ::Parfe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: substitute_read(field.type, mapping, kept)) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: substitute_read(subject.base, mapping, kept))
        when ::Parfe::TypeChecker::Types::Function
          binding = subject.self_type
          subject.with(
            parameters: subject.parameters.map { |parameter| substitute_read(parameter, mapping, kept) },
            self_type: binding ? substitute_read(binding, mapping, kept) : nil,
            return_type: substitute_read(subject.return_type, mapping, kept),
            raises: subject.raises.map { |exception| instance(substitute_read(exception, mapping, kept)) }
          )
        else
          subject
        end
      end

      def self.bind_self(subject, receiver, instance_type)

        case subject
        when ::Parfe::TypeChecker::Types::SelfType
          receiver
        when ::Parfe::TypeChecker::Types::InstanceType
          instance_type
        when ::Parfe::TypeChecker::Types::ClassInstance
          subject.with(arguments: subject.arguments.map { |argument| bind_self(argument, receiver, instance_type) })
        when ::Parfe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| bind_self(argument, receiver, instance_type) })
        when ::Parfe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| bind_self(argument, receiver, instance_type) })
        when ::Parfe::TypeChecker::Types::Union
          union(subject.types.map { |member| bind_self(member, receiver, instance_type) })
        when ::Parfe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| bind_self(member, receiver, instance_type) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: bind_self(subject.base, receiver, instance_type))
        when ::Parfe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| bind_self(parameter, receiver, instance_type) },
            return_type: bind_self(subject.return_type, receiver, instance_type)
          )
        else
          subject
        end
      end

      def self.names(subject)

        case subject
        when ::Parfe::TypeChecker::Types::ClassInstance
          [subject.name].freeze + subject.arguments.flat_map { |argument| names(argument) }
        when ::Parfe::TypeChecker::Types::Interface
          [subject.name].freeze + subject.arguments.flat_map { |argument| names(argument) }
        when ::Parfe::TypeChecker::Types::Alias
          [subject.name].freeze + subject.arguments.flat_map { |argument| names(argument) }
        when ::Parfe::TypeChecker::Types::ClassSingleton
          [subject.name].freeze.dup
        when ::Parfe::TypeChecker::Types::Union
          subject.types.flat_map { |member| names(member) }
        when ::Parfe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| names(member) }
        when ::Parfe::TypeChecker::Types::Record
          subject.fields.flat_map { |field| names(field.type) }
        when ::Parfe::TypeChecker::Types::Refinement
          names(subject.base)
        when ::Parfe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| names(parameter) } + names(subject.return_type)
        else
          ::Array.new()
        end
      end

      def self.variables(subject)

        case subject
        when ::Parfe::TypeChecker::Types::Variable
          [subject.name].freeze.dup
        when ::Parfe::TypeChecker::Types::ClassInstance
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Parfe::TypeChecker::Types::Interface
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Parfe::TypeChecker::Types::Alias
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Parfe::TypeChecker::Types::Union
          subject.types.flat_map { |member| variables(member) }
        when ::Parfe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| variables(member) }
        when ::Parfe::TypeChecker::Types::Record
          subject.fields.flat_map { |field| variables(field.type) }
        when ::Parfe::TypeChecker::Types::Refinement
          variables(subject.base)
        when ::Parfe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| variables(parameter) } + variables(subject.return_type)
        else
          ::Array.new()
        end
      end
    end
  end
end
