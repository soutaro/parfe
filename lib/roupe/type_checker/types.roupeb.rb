# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The types the checker works on: the data in this module. The names of classes, interfaces, and type aliases are
    # absolute paths.
    module Types
      # A type



      # The ownership of a `ClassInstance`


      # `Array⟨Integer⟩`. `ownership` is nil for an object that may be shared, `:own` for one of the representation of
      # `self`, `:view` for one that is only read, `:fresh` for a new one, which can become any of them, as a method
      # that returns `fresh T` gives, `:unique` for one that nothing else changes, which is handed over and can be of
      # the representation or shared, and `:frozen` for one that does not change. `:freezing` is the type of a place
      # whose `frozen T` freezes what it takes, which is written `frozen` too: a parameter of a method of the program,
      # an instance variable, the value of a method, and an annotation. It takes a new object, which is frozen there.
      ::Roupe::TypeChecker::Types::ClassInstance = ::Data.define(:name, :arguments, :ownership); class ::Roupe::TypeChecker::Types::ClassInstance; def initialize(name:, arguments:, ownership: nil) = super(name: name.freeze, arguments: arguments.freeze, ownership: ownership)





        def to_s

          ownership_text = ownership ? "#{ownership == :freezing ? :frozen : ownership} " : "".freeze
          "#{ownership_text}#{::Roupe::TypeChecker::Types.name_with_arguments(name, arguments.map { |argument| argument.to_s })}"
        end
      end

      # The class itself, as the value of the constant `Array`
      ::Roupe::TypeChecker::Types::ClassSingleton = ::Data.define(:name); class ::Roupe::TypeChecker::Types::ClassSingleton; def initialize(name:) = super(name: name.freeze)
        def to_s
          "singleton(#{name.join("::".freeze)})"
        end
      end

      # `Each⟨Integer⟩`
      ::Roupe::TypeChecker::Types::Interface = ::Data.define(:name, :arguments); class ::Roupe::TypeChecker::Types::Interface; def initialize(name:, arguments:) = super(name: name.freeze, arguments: arguments.freeze)
        def to_s

          ::Roupe::TypeChecker::Types.name_with_arguments(name, arguments.map { |argument| argument.to_s })
        end
      end

      # A type alias, which is expanded where its structure matters. One named `DIFFERENCE` is `ty ∖ (Union | Bottom)`,
      # of its two arguments, which the definitions expand once they know the classes.
      ::Roupe::TypeChecker::Types::Alias = ::Data.define(:name, :arguments); class ::Roupe::TypeChecker::Types::Alias; def initialize(name:, arguments:) = super(name: name.freeze, arguments: arguments.freeze)
        def to_s

          if name == ::Roupe::TypeChecker::Types::DIFFERENCE
            # The texts are written in a block of the arguments, which are smaller than the alias
            texts = arguments.map { |argument| argument.is_a?(::Roupe::TypeChecker::Types::Union) || argument.is_a?(::Roupe::TypeChecker::Types::Function) ? "(#{argument})" : argument.to_s }
            removed_text = ::Roupe::TypeChecker::Types.difference?(arguments.fetch(1)) ? "(#{texts.fetch(1)})" : texts.fetch(1)
            return "#{texts.fetch(0)} ∖ #{removed_text}"
          end
          ::Roupe::TypeChecker::Types.name_with_arguments(name, arguments.map { |argument| argument.to_s })
        end
      end

      # The name of the aliases of differences, which no alias of a program has
      DIFFERENCE = ([:"∖"].freeze).freeze

      def self.difference(ty, removed)
        ::Roupe::TypeChecker::Types::Alias.new(name: ::Roupe::TypeChecker::Types::DIFFERENCE, arguments: [ty, removed].freeze)
      end

      def self.difference?(subject)
        subject.is_a?(::Roupe::TypeChecker::Types::Alias) && subject.name == ::Roupe::TypeChecker::Types::DIFFERENCE
      end

      # The class of the values of a literal. A string literal is frozen.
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
        ::Roupe::TypeChecker::Types::ClassInstance.new(name: [name].freeze, arguments: [].freeze, ownership: name == :String ? :frozen : nil)
      end

      # Its members are not unions, and are different
      ::Roupe::TypeChecker::Types::Union = ::Data.define(:types); class ::Roupe::TypeChecker::Types::Union; def initialize(types:) = super(types: types.freeze)
        def to_s

          types.map { |member| member.is_a?(::Roupe::TypeChecker::Types::Function) ? "(#{member})" : member.to_s }.join(" | ".freeze)
        end
      end

      ::Roupe::TypeChecker::Types::Tuple = ::Data.define(:types); class ::Roupe::TypeChecker::Types::Tuple; def initialize(types:) = super(types: types.freeze)
        def to_s

          "[#{types.map { |member| member.to_s }.join(", ".freeze)}]"
        end
      end

      # The fields in their order, each name once. They are an array, not a hash, so that the walks of the types
      # read each type of a field as smaller than the record.
      ::Roupe::TypeChecker::Types::Record = ::Data.define(:fields); class ::Roupe::TypeChecker::Types::Record; def initialize(fields:) = super(fields: fields.freeze)
        def to_s

          "{ #{fields.map { |field| "#{field.name}: #{field.type}" }.join(", ".freeze)} }"
        end

        # The type of the field of the name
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

      ::Roupe::TypeChecker::Types::RecordField = ::Data.define(:name, :type); class ::Roupe::TypeChecker::Types::RecordField
      end

      # `{ n :: Integer where n ≥ 0 }`: the values of `base` of which the formula holds, where `name` is the value. The
      # formula is read in `context`.
      ::Roupe::TypeChecker::Types::Refinement = ::Data.define(:base, :name, :formula, :context); class ::Roupe::TypeChecker::Types::Refinement





        def to_s

          "{ #{name} :: #{base} where #{formula.location.text.gsub(/\s+/, " ".freeze)} }"
        end
      end

      # `λ(T) [self: B] → U raises E`
      ::Roupe::TypeChecker::Types::Function = ::Data.define(:parameters, :self_type, :return_type, :raises); class ::Roupe::TypeChecker::Types::Function; def initialize(parameters:, self_type: nil, return_type:, raises:) = super(parameters: parameters.freeze, self_type: self_type, return_type: return_type, raises: raises.freeze)






        def to_s

          binding = self_type ? " [self: #{self_type}]" : "".freeze
          exceptions = self.raises.empty? ? "".freeze : " raises #{self.raises.map { |exception| exception.to_s }.join(" | ".freeze)}"
          "λ(#{parameters.map { |parameter| parameter.to_s }.join(", ".freeze)})#{binding} → #{return_type}#{exceptions}"
        end
      end

      # `:paid`, `"a"`, `1`, `true`
      ::Roupe::TypeChecker::Types::Literal = ::Data.define(:value); class ::Roupe::TypeChecker::Types::Literal; def initialize(value:) = super(value: value.freeze)
        def to_s
          value.inspect
        end
      end

      # A type parameter. `view T`, whose `ownership` is `:view`, is a value of `T` that is only read: of `T` where an
      # object of it is not of a class, and a view of the object where it is, as `view String` of a `frozen String`.
      ::Roupe::TypeChecker::Types::Variable = ::Data.define(:name, :ownership); class ::Roupe::TypeChecker::Types::Variable; def initialize(name:, ownership: nil) = super(name: name, ownership: ownership)

        def to_s
          ownership ? "#{ownership} #{name}" : name.to_s
        end
      end

      ::Roupe::TypeChecker::Types::Nil = ::Data.define(); class ::Roupe::TypeChecker::Types::Nil
        def to_s
          "nil".freeze
        end
      end

      ::Roupe::TypeChecker::Types::Bool = ::Data.define(); class ::Roupe::TypeChecker::Types::Bool
        def to_s
          "bool".freeze
        end
      end

      ::Roupe::TypeChecker::Types::Void = ::Data.define(); class ::Roupe::TypeChecker::Types::Void
        def to_s
          "void".freeze
        end
      end

      # The top type, whose values must be narrowed before they are used
      ::Roupe::TypeChecker::Types::Unknown = ::Data.define(); class ::Roupe::TypeChecker::Types::Unknown
        def to_s
          "unknown".freeze
        end
      end

      # The type of the expressions that do not return, as `return` and `raise`
      ::Roupe::TypeChecker::Types::Bottom = ::Data.define(); class ::Roupe::TypeChecker::Types::Bottom
        def to_s
          "bottom".freeze
        end
      end

      # The type of an expression with an error, which is a subtype and a supertype of every type, so that one error
      # does not cause more
      ::Roupe::TypeChecker::Types::Invalid = ::Data.define(); class ::Roupe::TypeChecker::Types::Invalid
        def to_s
          "unknown".freeze
        end
      end

      # The type of the receiver
      ::Roupe::TypeChecker::Types::SelfType = ::Data.define(); class ::Roupe::TypeChecker::Types::SelfType
        def to_s
          "self".freeze
        end
      end

      # The instance of the class of the receiver
      ::Roupe::TypeChecker::Types::InstanceType = ::Data.define(); class ::Roupe::TypeChecker::Types::InstanceType
        def to_s
          "instance".freeze
        end
      end

      # Written without the leading `::`, as in the source
      def self.name_with_arguments(name, arguments)
        path = name.join("::".freeze)
        arguments.empty? ? path : "#{path}⟨#{arguments.join(", ".freeze)}⟩"
      end

      # The union of the types, flattened and without duplicates. `bottom` disappears, and `unknown` absorbs the others.
      def self.union(types)
        members = ::Array.new()
        # A union can have a hundred members, as that of the nodes of the syntax tree, which a table finds faster
        large = types.sum { |each_type| each_type.is_a?(::Roupe::TypeChecker::Types::Union) ? each_type.types.size : 1 } > 8
        seen = ::Hash.new()
        types.each do |each_type|
          flattened = each_type.is_a?(::Roupe::TypeChecker::Types::Union) ? each_type.types : [each_type].freeze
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
          return ::Roupe::TypeChecker::Types::Invalid.new()
        end
        if members.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Unknown) }
          return ::Roupe::TypeChecker::Types::Unknown.new()
        end
        case members.size
        when 0
          ::Roupe::TypeChecker::Types::Bottom.new()
        when 1
          members.fetch(0)
        else
          ::Roupe::TypeChecker::Types::Union.new(types: members.dup)
        end
      end

      # The class instance that a type of one is after a change of its parts, as a substitution
      def self.instance(subject)
        unless subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
          raise "#{subject} is not of a class"
        end
        subject
      end

      # The base of a refinement after a change of its parts, which is of classes
      def self.base(subject)
        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance, ::Roupe::TypeChecker::Types::Union
          subject
        else
          raise "#{subject} is not the base of a refinement"
        end
      end

      # The type of the keys of the map of the specifications that has the entries of a `Hash` whose keys are of the
      # type, where the hash finds them by their contents, which do not change: `seq⟨T⟩` of a frozen array of integers
      # and symbols, as `frozen Array⟨Symbol⟩`, whose `eql?` and `hash` are those of its elements. A key of another type
      # is itself, or nil here.
      def self.content_key(subject)
        unless subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (subject.ownership == :frozen || subject.ownership == :freezing)
          return nil
        end
        element = plain_elements(subject)
        element ? ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:seq].freeze, arguments: [element].freeze) : nil
      end

      # The type of the elements of an array of integers and symbols, as `Array⟨Symbol⟩`, whose `==`, `eql?`, and `hash`
      # compare the elements, which are equal where they are the same value; or nil
      def self.plain_elements(subject)
        unless subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && subject.name == [:Array].freeze
          return nil
        end
        element = subject.arguments[0]
        unless element
          return nil
        end
        plain = (element.is_a?(::Roupe::TypeChecker::Types::Union) ? element.types : ([element].freeze)).all? do |member|
          (member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (member.name == [:Symbol].freeze || member.name == [:Integer].freeze) && member.arguments.empty?) ||
            (member.is_a?(::Roupe::TypeChecker::Types::Literal) && (member.value.is_a?(::Symbol) || member.value.is_a?(::Integer)))
        end
        plain ? element : nil
      end

      def self.optional(subject)
        union([subject, ::Roupe::TypeChecker::Types::Nil.new()].freeze)
      end

      # Replaces the type variables
      def self.substitute(subject, mapping)

        if mapping.empty?
          return subject
        end
        case subject
        when ::Roupe::TypeChecker::Types::Variable
          argument = mapping[subject.name]
          if argument.nil?
            subject
          else
            subject.ownership == :view ? viewed(argument) : argument
          end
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
          subject.with(fields: subject.fields.map { |field| field.with(type: substitute(field.type, mapping)) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: base(substitute(subject.base, mapping)))
        when ::Roupe::TypeChecker::Types::Function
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

      # `view T` of the type of `T`: the objects of the classes are views, whatever they are of, as only read, and a
      # type parameter is `view T` too. A type alias is not looked into, as `frozen` is not.
      def self.viewed(subject)

        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance, ::Roupe::TypeChecker::Types::Variable
          subject.with(ownership: :view)
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| viewed(member) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: base(viewed(subject.base)))
        else
          subject
        end
      end

      # The type with the ownership `from` replaced with `to`, as another object sees it: a parameter of the
      # representation of the receiver takes a new object. `read` is what it sees of a result.
      # The place of a type that is written `frozen T`, as a member of a union or the base of a refinement, which
      # freezes what it takes. A type alias is not looked into, as Ruby freezes where `frozen` is written.
      def self.freezing(subject)

        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.ownership == :frozen ? subject.with(ownership: :freezing) : subject
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| freezing(member) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: base(freezing(subject.base)))
        else
          subject
        end
      end

      def self.adapt(subject, from, to)

        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| adapt(argument, from, to) }
          ownership = (subject.ownership == from ? to : subject.ownership)
          subject.with(arguments: arguments, ownership: ownership)
        when ::Roupe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| adapt(argument, from, to) })
        when ::Roupe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| adapt(argument, from, to) })
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| adapt(member, from, to) })
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| adapt(member, from, to) })
        when ::Roupe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: adapt(field.type, from, to)) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: base(adapt(subject.base, from, to)))
        when ::Roupe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| adapt(parameter, from, to) },
            return_type: adapt(subject.return_type, from, to)
          )
        else
          subject
        end
      end

      # The type as one that only reads the representation sees it: an object of the representation is a view. So is
      # a shared object with one in a type argument, as `Array⟨own T⟩`: it would take a view as an element, which
      # the object that has it reads as one of its own.
      def self.read(subject)

        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| read(argument) }
          ownership = subject.ownership
          if ownership == :own || (ownership.nil? && arguments != subject.arguments)
            ownership = :view
          end
          subject.with(arguments: arguments, ownership: ownership)
        when ::Roupe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| read(argument) })
        when ::Roupe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| read(argument) })
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| read(member) })
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| read(member) })
        when ::Roupe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: read(field.type)) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: base(read(subject.base)))
        when ::Roupe::TypeChecker::Types::Function
          subject.with(
            parameters: subject.parameters.map { |parameter| read(parameter) },
            return_type: read(subject.return_type)
          )
        else
          subject
        end
      end

      # Replaces the type variables in the type arguments of a type that is read, where an object of the
      # representation is in an object that does not have it: `Array⟨T⟩` of `own T` is `Array⟨view T⟩`, and an object
      # whose type arguments change so is a view, unless it is new. `kept` are the variables whose objects are new.
      def self.substitute_read(subject, mapping, kept)

        case subject
        when ::Roupe::TypeChecker::Types::Variable
          argument = substitute(subject, mapping)
          kept.include?(subject.name) ? argument : read(argument)
        when ::Roupe::TypeChecker::Types::ClassInstance
          arguments = subject.arguments.map { |argument| substitute_read(argument, mapping, kept) }
          ownership = subject.ownership
          if (ownership.nil? || ownership == :own) && arguments != subject.arguments.map { |argument| substitute(argument, mapping) }
            ownership = :view
          end
          subject.with(arguments: arguments, ownership: ownership)
        when ::Roupe::TypeChecker::Types::Interface
          subject.with(arguments: subject.arguments.map { |argument| substitute_read(argument, mapping, kept) })
        when ::Roupe::TypeChecker::Types::Alias
          subject.with(arguments: subject.arguments.map { |argument| substitute_read(argument, mapping, kept) })
        when ::Roupe::TypeChecker::Types::Union
          union(subject.types.map { |member| substitute_read(member, mapping, kept) })
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| substitute_read(member, mapping, kept) })
        when ::Roupe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: substitute_read(field.type, mapping, kept)) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: base(substitute_read(subject.base, mapping, kept)))
        when ::Roupe::TypeChecker::Types::Function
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
          subject.with(base: base(bind_self(subject.base, receiver, instance_type)))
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
        when ::Roupe::TypeChecker::Types::ClassInstance
          [subject.name].freeze + subject.arguments.flat_map { |argument| names(argument) }
        when ::Roupe::TypeChecker::Types::Interface
          [subject.name].freeze + subject.arguments.flat_map { |argument| names(argument) }
        when ::Roupe::TypeChecker::Types::Alias
          [subject.name].freeze + subject.arguments.flat_map { |argument| names(argument) }
        when ::Roupe::TypeChecker::Types::ClassSingleton
          [subject.name].freeze.dup
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| names(member) }
        when ::Roupe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| names(member) }
        when ::Roupe::TypeChecker::Types::Record
          subject.fields.flat_map { |field| names(field.type) }
        when ::Roupe::TypeChecker::Types::Refinement
          names(subject.base)
        when ::Roupe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| names(parameter) } + names(subject.return_type)
        else
          ::Array.new()
        end
      end

      # The type variables in the type
      def self.variables(subject)

        case subject
        when ::Roupe::TypeChecker::Types::Variable
          [subject.name].freeze.dup
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Roupe::TypeChecker::Types::Interface
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Roupe::TypeChecker::Types::Alias
          subject.arguments.flat_map { |argument| variables(argument) }
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| variables(member) }
        when ::Roupe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| variables(member) }
        when ::Roupe::TypeChecker::Types::Record
          subject.fields.flat_map { |field| variables(field.type) }
        when ::Roupe::TypeChecker::Types::Refinement
          variables(subject.base)
        when ::Roupe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| variables(parameter) } + variables(subject.return_type)
        else
          ::Array.new()
        end
      end
    end
  end
end
