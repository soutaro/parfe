module Roupe
  module TypeChecker
    # `T`, `out T`, `U < Comparable⟨U⟩`
    TypeParameter = ::Data.define(:name, :variance, :upper_bound) do
      def initialize(variance: nil, upper_bound: nil, **fields)
        super
      end
    end

    # The parameters of a method
    Parameters = ::Data.define(:requireds, :optionals, :rest, :required_keywords, :optional_keywords, :keyword_rest) do
      def initialize(rest: nil, keyword_rest: nil, **fields)
        super
      end
    end

    # The block of a method. `function` is nil when the method takes no block.
    Block = ::Data.define(:function, :required, :escaping)

    MethodType = ::Data.define(:type_parameters, :parameters, :block, :return_type, :raises) do
      def initialize(block: nil, **fields)
        super
      end
    end

    # A method of a class or a module. `overloads` has one type, and more only in `extern`, where `overload_nodes` are
    # their declarations, with their contracts. A method of `def` has the context of its types, where its contract is
    # read. The methods of `attr_reader` and `attr_writer` have their instance variable in `attribute`, and the readers
    # of the fields of `data` their fields.
    MethodDefinition = ::Data.define(:name, :owner, :singleton, :visibility, :overloads, :node, :type_context, :attribute, :overload_nodes) do
      def initialize(node: nil, type_context: nil, attribute: nil, overload_nodes: nil, **fields)
        super
      end

      # The method of one of the overloads, with its declaration
      def overload(index)
        nodes = overload_nodes
        found = overloads[index]
        unless nodes && found
          return self
        end
        with(overloads: [found].freeze, node: nodes[index], overload_nodes: nil)
      end
    end

    InstanceVariable = ::Data.define(:name, :kind, :type)

    Mixin = ::Data.define(:kind, :type)

    # `type pair⟨A, B⟩ = [A, B]`, resolved when it is used.
    #
    # `scopes`, here and elsewhere, are the namespaces where a name is resolved (`Environment::Scope`s), from the
    # innermost, which is first. The last is of the top of a file, so they are never empty, and they do not change: an
    # inner namespace and an `import` make new ones.
    AliasDefinition = ::Data.define(:name, :type_parameters, :node, :scopes)

    # Where a type is written: the namespaces for the names, and the type parameters
    TypeContext = ::Data.define(:scopes, :variables)

    # A class, a module, a data, or an interface, collected from its declarations
    class ClassDefinition
      def initialize(name, kind)
        @name = name
        @kind = kind
        @type_parameters = []
        @superclass = nil
        @mixins = []
        @implements = []
        @methods = {}
        @singleton_methods = {}
        @instance_variables = {}
        # A class with a `redefine` method is not a subtype of its superclass
        @redefines = false
        # A data with `private new` is created only in its own methods
        @private_new = false
        @invariants = []
      end

      attr_reader :name, :kind, :type_parameters, :superclass, :mixins, :implements, :methods, :singleton_methods
      attr_reader :instance_variables, :redefines, :private_new, :invariants
      attr_writer :kind, :type_parameters, :superclass, :redefines, :private_new

      # A method of `def`, which is an overload of the method before it in `extern`
      def add_method(method, node)
        methods = node.singleton ? @singleton_methods : @methods
        existing = methods[method.name]
        existing_node = existing ? existing.node : nil
        if existing && node.body.nil? && existing_node && existing_node.body.nil?
          methods[method.name] = existing.with(overloads: (existing.overloads + method.overloads).freeze, overload_nodes: (existing.overload_nodes || [existing_node]) + [node])
        else
          methods[method.name] = method
        end
      end

      # A method that the class does not write with `def`: a reader, a writer, and the methods of `data`
      def define_method(method)
        @methods[method.name] = method
      end

      def add_instance_variable(variable)
        @instance_variables[variable.name] = variable
      end

      def add_invariant(node)
        @invariants << node
      end

      def add_mixin(mixin)
        @mixins << mixin
      end

      def add_implements(implemented)
        @implements << implemented
      end

      # The instance type with its own type parameters
      def self_type
        ::Roupe::TypeChecker::Types::ClassInstance.new(name: @name, arguments: @type_parameters.map { |parameter| ::Roupe::TypeChecker::Types::Variable.new(name: parameter.name) })
      end
    end

    # The classes, the modules, the interfaces, and the type aliases of a program, from all its files
    class Definitions
      def self.build(environment, programs)
        definitions = ::Roupe::TypeChecker::Definitions.new(environment)
        programs.each { |program| definitions.declare(program.statements, [], definitions.top_scopes) }
        programs.each { |program| definitions.define(program.statements, definitions.top_scopes) }
        definitions
      end

      def initialize(environment)
        @environment = environment
        # The definitions build their classes, which the others only read
        @classes = {}
        @aliases = {}
        @constants = {}
        # The types declared with `private`, which only their namespace sees
        @private_types = {}
        # The types of the aliases, which are resolved once
        @expanded = {}
        @diagnostics = []
      end

      def private_type?(name)
        @private_types.key?(name)
      end

      # A private type is seen in the lexical scope of the namespace that declares it
      def visible?(name, scopes)
        unless private_type?(name)
          return true
        end
        namespace = name.take(name.size - 1)
        scopes.fetch(0).namespace.take(namespace.size) == namespace
      end

      attr_reader :environment, :diagnostics

      # The type of the constant at the absolute path
      def constant(path)
        @constants[path]
      end

      # The others see the classes as views
      def class_definitions
        @classes.values
      end

      def class_definition(name)
        @classes[name]
      end

      def alias_definition(name)
        @aliases[name]
      end

      def top_scopes
        [::Roupe::Environment::Scope.new(namespace: [], imports: {})].freeze
      end

      def error(message, location)
        @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
      end

      # --- The first pass: the names and the type parameters

      def declare(statements, namespace, scopes)
        current = scopes
        statements.body.each do |statement|
          case statement
          when ::Roupe::AST::ImportNode
            current = with_import(statement, current)
          when ::Roupe::AST::ClassNode
            declare_class(namespace + [statement.name], :class, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::ModuleNode
            declare_class(namespace + [statement.name], :module, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::DataNode
            declare_class(namespace + [statement.name], :data, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::InterfaceNode
            declare_class(namespace + [statement.name], :interface, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::TypeAliasNode
            name = namespace + [statement.name]
            if statement.visibility != :public
              @private_types[name] = true
            end
            @aliases[name] = ::Roupe::TypeChecker::AliasDefinition.new(
              name: name, type_parameters: statement.type_parameters.map { |parameter| parameter.name }, node: statement, scopes: current
            )
          when ::Roupe::AST::ExternNode
            declare(statement.statements, namespace, current)
          end
        end
      end

      private def declare_class(name, kind, visibility, parameters, body, scopes)
        definition = @classes[name] || ::Roupe::TypeChecker::ClassDefinition.new(name, kind)
        @classes[name] = definition
        if visibility != :public
          @private_types[name] = true
        end
        if definition.type_parameters.empty? && !parameters.empty?
          # The bounds are resolved in the second pass, when every name is known
          definition.type_parameters = parameters.map { |parameter| ::Roupe::TypeChecker::TypeParameter.new(name: parameter.name, variance: parameter.variance, upper_bound: nil) }
        end
        declare(body, name, inner_scopes(name, scopes))
      end

      def inner_scopes(name, scopes)
        ([::Roupe::Environment::Scope.new(namespace: name, imports: {})] + scopes).freeze
      end

      # `import A::B` adds `B` to the innermost scope
      def with_import(node, scopes)
        names, absolute = constant_names(node.namespace)
        base = @environment.resolve(names, absolute, scopes)
        unless base
          return scopes
        end
        imports = scopes.fetch(0).imports.dup
        node.names.each do |imported|
          path = base + [imported.name]
          if @environment.declaration(path) || @aliases.key?(path)
            imports[imported.alias_name || imported.name] = path
          end
        end
        ([scopes.fetch(0).with(imports: imports)] + scopes.drop(1)).freeze
      end

      # The names of `A::B` and whether it starts with `::`
      def constant_names(node)
        names = []
        current = node
        while current.is_a?(::Roupe::AST::ConstantPathNode)
          names.unshift(current.name)
          current = current.parent
        end
        if current.is_a?(::Roupe::AST::ConstantReadNode)
          names.unshift(current.name)
          return [names, false]
        end
        [names, true]
      end

      # --- The second pass: the members

      def define(statements, scopes)
        current = scopes
        statements.body.each do |statement|
          case statement
          when ::Roupe::AST::ImportNode
            current = with_import(statement, current)
          when ::Roupe::AST::ClassNode
            define_class(statement, current)
          when ::Roupe::AST::ModuleNode
            define_namespace(statement.name, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::DataNode
            define_data(statement, current)
          when ::Roupe::AST::InterfaceNode
            define_namespace(statement.name, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::ExtensionNode
            define_extension(statement, current)
          when ::Roupe::AST::ExternNode
            define(statement.statements, current)
          when ::Roupe::AST::ConstantWriteNode
            @constants[current.fetch(0).namespace + [statement.name]] = constant_type(statement, current)
          when ::Roupe::AST::ConstantDeclarationNode
            @constants[current.fetch(0).namespace + [statement.name]] = resolve(statement.type, ::Roupe::TypeChecker::TypeContext.new(scopes: current, variables: []))
          end
        end
      end

      private def define_class(node, scopes)
        name = scopes.fetch(0).namespace + [node.name]
        definition = @classes.fetch(name)
        superclass = node.superclass
        if superclass
          # The type parameters of the class are seen in the superclass, but not the names in the class
          context = ::Roupe::TypeChecker::TypeContext.new(scopes: scopes, variables: definition.type_parameters.map { |parameter| parameter.name })
          resolved = resolve(superclass, context)
          if resolved.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            definition.superclass = resolved
          else
            error("the superclass must be a class: `#{resolved}`", superclass.location)
          end
        end
        define_namespace(node.name, node.type_parameters, node.body, scopes)
      end

      private def define_namespace(name, parameters, body, scopes)
        path = scopes.fetch(0).namespace + [name]
        definition = @classes.fetch(path)
        inner = inner_scopes(path, scopes)
        define_bounds(definition, parameters, inner)
        define_members(definition, body, inner)
      end

      # The bounds of the type parameters, which can refer to any name
      private def define_bounds(definition, parameters, scopes)
        if parameters.empty?
          return
        end
        context = ::Roupe::TypeChecker::TypeContext.new(scopes: scopes, variables: parameters.map { |parameter| parameter.name })
        definition.type_parameters = type_parameters(parameters, context)
      end

      # The type parameters with their upper bounds, which can refer to the parameters. A parameter whose bound is the
      # parameter itself, through the bounds of the others, has no bound.
      private def type_parameters(nodes, context)
        bounds = {}
        nodes.each do |node|
          bound = node.upper_bound
          if bound
            bounds[node.name] = resolve(bound, context)
          end
        end
        nodes.map do |node|
          reached = [node.name]
          seen = []
          circular = false
          until reached.empty?
            nexts = reached.flat_map do |name|
              bound = bounds[name]
              bound ? bound_variables(bound) : []
            end
            circular ||= nexts.include?(node.name)
            reached = nexts.reject { |name| seen.include?(name) }
            seen.concat(reached)
          end
          if circular
            error("the upper bound of `#{node.name}` is `#{node.name}` itself", node.location)
          end
          ::Roupe::TypeChecker::TypeParameter.new(name: node.name, variance: node.variance, upper_bound: circular ? nil : bounds[node.name])
        end
      end

      # The type variables that a value of the type can be a value of: the type itself, and the members of a union
      private def bound_variables(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Variable
          [subject.name]
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| bound_variables(member) }
        when ::Roupe::TypeChecker::Types::Alias
          bound_variables(expand(subject))
        when ::Roupe::TypeChecker::Types::Refinement
          bound_variables(subject.base)
        else
          []
        end
      end

      private def define_data(node, scopes)
        name = scopes.fetch(0).namespace + [node.name]
        definition = @classes.fetch(name)
        definition.superclass = ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Data], arguments: [])
        inner = inner_scopes(name, scopes)
        define_bounds(definition, node.type_parameters, inner)
        context = ::Roupe::TypeChecker::TypeContext.new(scopes: inner, variables: definition.type_parameters.map { |parameter| parameter.name })
        required_keywords = {}
        optional_keywords = {}
        if node.new_visibility == :private
          definition.private_new = true
        end
        node.fields.each do |field|
          field_type = resolve(field.type, context)
          if field.visibility == :public
            check_public_signature(name, "field `#{field.name}`", [field_type], field.location)
          end
          definition.define_method(method_with_type(field.name, name, false, field.visibility, simple_method([], field_type)).with(attribute: field.name))
          if nilable?(field_type)
            optional_keywords[field.name] = field_type
          else
            required_keywords[field.name] = field_type
          end
        end
        # `new Point(x: 1, y: 2)` calls `initialize` with keywords only
        parameters = ::Roupe::TypeChecker::Parameters.new(
          requireds: [], optionals: [], rest: nil, required_keywords: required_keywords, optional_keywords: optional_keywords, keyword_rest: nil
        )
        constructor = ::Roupe::TypeChecker::MethodType.new(type_parameters: [], parameters: parameters, block: nil, return_type: ::Roupe::TypeChecker::Types::Void.new, raises: [])
        definition.define_method(method_with_type(:initialize, name, false, :public, constructor))
        with_parameters = parameters.with(required_keywords: {}, optional_keywords: required_keywords.merge(optional_keywords))
        definition.define_method(method_with_type(:with, name, false, :public, constructor.with(parameters: with_parameters, return_type: ::Roupe::TypeChecker::Types::SelfType.new)))
        define_members(definition, node.body, inner)
      end

      private def define_extension(node, scopes)
        names = node.type.path
        path = @environment.resolve(names, node.type.absolute, scopes)
        definition = path ? @classes[path] : nil
        unless path && definition
          error("cannot find `#{names.join("::")}`", node.type.location)
          return
        end
        define_members(definition, node.body, inner_scopes(path, scopes))
      end

      # The methods, the instance variables, and the other members in the body of a class or a module
      private def define_members(definition, body, scopes)
        current = scopes
        variables = definition.type_parameters.map { |parameter| parameter.name }
        attributes = []
        body.body.each do |statement|
          context = ::Roupe::TypeChecker::TypeContext.new(scopes: current, variables: variables)
          case statement
          when ::Roupe::AST::ImportNode
            current = with_import(statement, current)
          when ::Roupe::AST::DefNode
            method = method_definition(statement, definition.name, context)
            if statement.modifier == :redefine
              definition.redefines = true
            end
            definition.add_method(method, statement)
          when ::Roupe::AST::InstanceVariableDeclarationNode
            definition.add_instance_variable(::Roupe::TypeChecker::InstanceVariable.new(name: statement.name, kind: statement.kind, type: resolve(statement.type, context)))
          when ::Roupe::AST::InvariantNode
            definition.add_invariant(statement)
          when ::Roupe::AST::MixNode
            mixed = resolve(statement.type, context)
            if mixed.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
              definition.add_mixin(::Roupe::TypeChecker::Mixin.new(kind: statement.kind, type: mixed))
            else
              error("only a module can be mixed: `#{mixed}`", statement.type.location)
            end
          when ::Roupe::AST::ImplementsNode
            implemented = resolve(statement.type, context)
            if implemented.is_a?(::Roupe::TypeChecker::Types::Interface)
              definition.add_implements(implemented)
            else
              error("only an interface can be implemented: `#{implemented}`", statement.type.location)
            end
          when ::Roupe::AST::ConstantWriteNode
            @constants[definition.name + [statement.name]] = constant_type(statement, current)
          when ::Roupe::AST::ConstantDeclarationNode
            @constants[definition.name + [statement.name]] = resolve(statement.type, context)
          when ::Roupe::AST::CallNode
            if statement.receiver.nil? && [:attr_reader, :attr_writer, :attr_accessor].include?(statement.name)
              attributes << statement
            end
          when ::Roupe::AST::ClassNode
            define_class(statement, current)
          when ::Roupe::AST::ModuleNode, ::Roupe::AST::InterfaceNode
            define_namespace(statement.name, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::DataNode
            define_data(statement, current)
          when ::Roupe::AST::ExtensionNode
            define_extension(statement, current)
          end
        end
        # The attributes are typed by the instance variables, which can be declared after them
        attributes.each { |call| define_attributes(definition, call) }
      end

      # `attr_reader :name` reads `@name`
      private def define_attributes(definition, call)
        call.arguments.each do |argument|
          unless argument.is_a?(::Roupe::AST::SymbolNode)
            error("the arguments of `#{call.name}` are symbols", argument.location)
            next
          end
          variable = definition.instance_variables[:"@#{argument.value}"]
          unless variable
            error("`@#{argument.value}` is not declared", argument.location)
            next
          end
          if call.name == :attr_reader || call.name == :attr_accessor
            reader = method_with_type(argument.value, definition.name, false, :public, simple_method([], variable.type))
            definition.define_method(reader.with(attribute: variable.name))
          end
          if call.name == :attr_writer || call.name == :attr_accessor
            writer = :"#{argument.value}="
            definition.define_method(method_with_type(writer, definition.name, false, :public, simple_method([variable.type], variable.type)).with(attribute: variable.name))
          end
        end
      end

      private def method_with_type(name, owner, singleton, visibility, method_type)
        ::Roupe::TypeChecker::MethodDefinition.new(name: name, owner: owner, singleton: singleton, visibility: visibility, overloads: [method_type].freeze, node: nil)
      end

      # A method with positional parameters and no block
      def simple_method(requireds, return_type)
        parameters = ::Roupe::TypeChecker::Parameters.new(requireds: requireds, optionals: [], rest: nil, required_keywords: {}, optional_keywords: {}, keyword_rest: nil)
        ::Roupe::TypeChecker::MethodType.new(type_parameters: [], parameters: parameters, block: nil, return_type: return_type, raises: [])
      end

      private def method_definition(node, owner, context)
        inner = context.with(variables: context.variables + node.type_parameters.map { |parameter| parameter.name })
        type_parameters = type_parameters(node.type_parameters, inner)
        return_type = node.return_type
        unless return_type
          error("the method needs its return type: `def #{node.name} → T`", node.name_location)
        end
        method_type = ::Roupe::TypeChecker::MethodType.new(
          type_parameters: type_parameters,
          parameters: parameters_type(node.parameters, inner),
          block: block_type(node.parameters, inner),
          return_type: return_type ? resolve(return_type, inner) : ::Roupe::TypeChecker::Types::Invalid.new,
          raises: raised_types(node).map { |exception| resolve(exception, inner) }
        )
        if node.visibility == :public
          check_public_signature(owner, "method `#{node.name}`", method_types(method_type), node.name_location)
        end
        ::Roupe::TypeChecker::MethodDefinition.new(
          name: node.name, owner: owner, singleton: node.singleton, visibility: node.visibility, overloads: [method_type].freeze, node: node,
          type_context: inner
        )
      end

      # The checked exceptions in the `raises` clauses of the method
      private def raised_types(node)
        node.contract.flat_map { |clause| clause.is_a?(::Roupe::AST::RaisesNode) ? clause.types : [] }
      end

      private def parameters_type(node, context)
        requireds = []
        optionals = []
        rest = nil
        required_keywords = {}
        optional_keywords = {}
        keyword_rest = nil
        if node
          node.requireds.each do |parameter|
            if parameter.is_a?(::Roupe::AST::RequiredParameterNode)
              requireds << parameter_type(parameter.type, parameter.name_location, context)
            end
          end
          node.optionals.each { |parameter| optionals << parameter_type(parameter.type, parameter.name_location, context) }
          rest_parameter = node.rest
          if rest_parameter
            rest = element_type(parameter_type(rest_parameter.type, rest_parameter.name_location, context))
          end
          node.keywords.each do |parameter|
            case parameter
            when ::Roupe::AST::RequiredKeywordParameterNode
              required_keywords[parameter.name] = parameter_type(parameter.type, parameter.name_location, context)
            when ::Roupe::AST::OptionalKeywordParameterNode
              optional_keywords[parameter.name] = parameter_type(parameter.type, parameter.name_location, context)
            end
          end
          keyword_rest_parameter = node.keyword_rest
          if keyword_rest_parameter
            keyword_rest = value_type(parameter_type(keyword_rest_parameter.type, keyword_rest_parameter.name_location, context))
          end
        end
        ::Roupe::TypeChecker::Parameters.new(
          requireds: requireds,
          optionals: optionals,
          rest: rest,
          required_keywords: required_keywords,
          optional_keywords: optional_keywords,
          keyword_rest: keyword_rest
        )
      end

      private def block_type(node, context)
        parameter = node ? node.block : nil
        unless parameter
          return nil
        end
        block = parameter_type(parameter.type, parameter.name_location, context)
        # `&blk :: (λ() → void)?` is an optional block
        members = block.is_a?(::Roupe::TypeChecker::Types::Union) ? block.types : [block]
        function = members.find { |member| member.is_a?(::Roupe::TypeChecker::Types::Function) }
        unless function.is_a?(::Roupe::TypeChecker::Types::Function)
          error("the type of a block is a function: `&#{parameter.name} :: λ() → void`", parameter.name_location)
          return nil
        end
        ::Roupe::TypeChecker::Block.new(function: function, required: !members.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) }, escaping: parameter.escaping)
      end

      private def parameter_type(node, location, context)
        unless node
          error("the parameter needs its type: `#{location.text} :: T`", location)
          return ::Roupe::TypeChecker::Types::Invalid.new
        end
        resolve(node, context)
      end

      # `T` of `*rest :: Array⟨T⟩`
      private def element_type(array)
        if array.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && array.name == [:Array] && array.arguments.size == 1
          array.arguments.fetch(0)
        else
          ::Roupe::TypeChecker::Types::Unknown.new
        end
      end

      # `T` of `**opts :: Hash⟨Symbol, T⟩`
      private def value_type(hash)
        if hash.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && hash.name == [:Hash] && hash.arguments.size == 2
          hash.arguments.fetch(1)
        else
          ::Roupe::TypeChecker::Types::Unknown.new
        end
      end

      # `MAX = 100 :: Integer`. A literal of a number, a string, a symbol, a regexp, `true`, or `false` tells the type.
      private def constant_type(node, scopes)
        value = node.value
        case value
        when ::Roupe::AST::AnnotationNode
          resolve(value.type, ::Roupe::TypeChecker::TypeContext.new(scopes: scopes, variables: []))
        when ::Roupe::AST::IntegerNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Integer], arguments: [])
        when ::Roupe::AST::FloatNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Float], arguments: [])
        when ::Roupe::AST::StringNode, ::Roupe::AST::InterpolatedStringNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:String], arguments: [])
        when ::Roupe::AST::SymbolNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Symbol], arguments: [])
        when ::Roupe::AST::RegularExpressionNode, ::Roupe::AST::InterpolatedRegularExpressionNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Regexp], arguments: [])
        when ::Roupe::AST::TrueNode, ::Roupe::AST::FalseNode
          ::Roupe::TypeChecker::Types::Bool.new
        else
          error("the constant needs its type: `#{node.name} = ... :: T`", node.location)
          ::Roupe::TypeChecker::Types::Invalid.new
        end
      end

      def nilable?(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Nil
          true
        when ::Roupe::TypeChecker::Types::Union
          subject.types.any? { |member| nilable?(member) }
        when ::Roupe::TypeChecker::Types::Alias
          nilable?(expand(subject))
        else
          false
        end
      end

      # --- Types

      # The type of the syntax, with the names resolved
      def resolve(node, context)
        case node
        when ::Roupe::AST::Types::Name
          resolve_name(node, context)
        when ::Roupe::AST::Types::Optional
          ::Roupe::TypeChecker::Types.optional(resolve(node.type, context))
        when ::Roupe::AST::Types::Union
          ::Roupe::TypeChecker::Types.union(node.types.map { |member| resolve(member, context) })
        when ::Roupe::AST::Types::Tuple
          ::Roupe::TypeChecker::Types::Tuple.new(types: node.types.map { |member| resolve(member, context) })
        when ::Roupe::AST::Types::Record
          fields = {}
          node.fields.each { |field| fields[field.name] = resolve(field.type, context) }
          ::Roupe::TypeChecker::Types::Record.new(fields: fields)
        when ::Roupe::AST::Types::Refinement
          ::Roupe::TypeChecker::Types::Refinement.new(base: resolve(node.type, context), name: node.name, formula: node.formula, context: context)
        when ::Roupe::AST::Types::Function
          binding = node.self_type
          ::Roupe::TypeChecker::Types::Function.new(
            parameters: node.parameters.map { |parameter| resolve(parameter, context) },
            self_type: binding ? resolve(binding, context) : nil,
            return_type: resolve(node.return_type, context),
            raises: node.raises.map { |exception| resolve(exception, context) }
          )
        when ::Roupe::AST::Types::Literal
          ::Roupe::TypeChecker::Types::Literal.new(value: node.value)
        when ::Roupe::AST::Types::Bool
          ::Roupe::TypeChecker::Types::Bool.new
        when ::Roupe::AST::Types::Void
          ::Roupe::TypeChecker::Types::Void.new
        when ::Roupe::AST::Types::Unknown
          ::Roupe::TypeChecker::Types::Unknown.new
        when ::Roupe::AST::Types::Nil
          ::Roupe::TypeChecker::Types::Nil.new
        when ::Roupe::AST::Types::Self
          ::Roupe::TypeChecker::Types::SelfType.new
        else
          ::Roupe::TypeChecker::Types::InstanceType.new
        end
      end

      private def resolve_name(node, context)
        resolved = resolve_plain_name(node, context)
        ownership = node.ownership
        if ownership.nil?
          return resolved
        end
        unless resolved.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
          error("`#{ownership}` takes a class: `#{ownership} #{resolved}`", node.location)
          return resolved
        end
        # The objects of the classes whose states the contracts read can be frozen
        if ownership == :frozen && ![[:Array], [:Hash], [:String]].include?(resolved.name)
          error("only `Array`, `Hash`, and `String` can be `frozen`: `frozen #{resolved}`", node.location)
          return resolved
        end
        resolved.with(ownership: ownership)
      end

      private def resolve_plain_name(node, context)
        path = node.path
        arguments = node.arguments.map { |argument| resolve(argument, context) }
        if !node.absolute && path.size == 1 && context.variables.include?(path[0])
          return ::Roupe::TypeChecker::Types::Variable.new(name: path.fetch(0))
        end
        last = path[-1].to_s
        if last.match?(/\A[a-z_]/)
          name = resolve_alias(path, node.absolute, context.scopes)
          unless name
            error("cannot find the type `#{path.join("::")}`", node.location)
            return ::Roupe::TypeChecker::Types::Invalid.new
          end
          check_visible(name, node.location, context.scopes)
          return ::Roupe::TypeChecker::Types::Alias.new(name: name, arguments: arguments)
        end
        name = @environment.resolve(path, node.absolute, context.scopes)
        declaration = name ? @environment.declaration(name) : nil
        unless name && declaration
          error("cannot find the type `#{path.join("::")}`", node.location)
          return ::Roupe::TypeChecker::Types::Invalid.new
        end
        check_visible(name, node.location, context.scopes)
        case declaration.kind
        when :interface
          ::Roupe::TypeChecker::Types::Interface.new(name: name, arguments: arguments)
        when :constant
          error("`#{name.join("::")}` is a constant, not a type", node.location)
          ::Roupe::TypeChecker::Types::Invalid.new
        else
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: name, arguments: arguments)
        end
      end

      def check_visible(name, location, scopes)
        unless visible?(name, scopes)
          error("`#{name.join("::")}` is private in `#{name.take(name.size - 1).join("::")}`", location)
        end
      end

      # A public method of a public class, or a public field of a public data, cannot have a private type
      private def check_public_signature(owner, member, types, location)
        if private_type?(owner)
          return
        end
        hidden = types.flat_map { |member_type| ::Roupe::TypeChecker::Types.names(member_type) }.select { |name| private_type?(name) }.uniq
        unless hidden.empty?
          error("the public #{member} has the private type #{hidden.map { |name| "`#{name.join("::")}`" }.join(", ")}", location)
        end
      end

      # The types in a method type
      private def method_types(method_type)
        parameters = method_type.parameters
        types = parameters.requireds + parameters.optionals + parameters.required_keywords.values + parameters.optional_keywords.values
        rest = parameters.rest
        keyword_rest = parameters.keyword_rest
        block = method_type.block
        types + (rest ? [rest] : []) + (keyword_rest ? [keyword_rest] : []) + (block ? [block.function] : []) + [method_type.return_type] + method_type.raises
      end

      # A type alias is looked up like a constant: in each namespace and then in its imports
      private def resolve_alias(path, absolute, scopes)
        if path.size > 1
          namespace = @environment.resolve(path.take(path.size - 1), absolute, scopes)
          name = namespace ? namespace + [path.fetch(-1)] : nil
          return name && @aliases.key?(name) ? name : nil
        end
        if absolute
          return @aliases.key?(path) ? path : nil
        end
        scopes.each do |scope|
          name = scope.namespace + path
          if @aliases.key?(name)
            return name
          end
          imported = scope.imports[path.fetch(0)]
          if imported && @aliases.key?(imported)
            return imported
          end
        end
        nil
      end

      # The type of the alias, with its type arguments
      def expand(alias_type)
        known = @expanded[alias_type]
        if known
          return known
        end
        definition = @aliases.fetch(alias_type.name)
        context = ::Roupe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: definition.type_parameters)
        mapping = {}
        definition.type_parameters.each_with_index do |parameter, index|
          mapping[parameter] = alias_type.arguments[index] || ::Roupe::TypeChecker::Types::Unknown.new
        end
        expanded = ::Roupe::TypeChecker::Types.substitute(resolve(definition.node.type, context), mapping)
        @expanded.store(alias_type, expanded)
        expanded
      end
    end
  end
end
