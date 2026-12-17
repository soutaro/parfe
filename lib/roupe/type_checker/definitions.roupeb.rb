# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # `T`, `out T`, `U < Comparable⟨U⟩`
    ::Roupe::TypeChecker::TypeParameter = ::Data.define(:name, :variance, :upper_bound); class ::Roupe::TypeChecker::TypeParameter; def initialize(**fields) = super(variance: nil, upper_bound: nil, **fields)
    end

    # The parameters of a method
    ::Roupe::TypeChecker::Parameters = ::Data.define(:requireds, :optionals, :rest, :required_keywords, :optional_keywords, :keyword_rest); class ::Roupe::TypeChecker::Parameters; def initialize(**fields); fields = { rest: nil, keyword_rest: nil, **fields }; super(**fields, requireds: fields.fetch(:requireds).freeze, optionals: fields.fetch(:optionals).freeze, required_keywords: fields.fetch(:required_keywords).freeze, optional_keywords: fields.fetch(:optional_keywords).freeze); end







    end

    # The block of a method. `function` is nil when the method takes no block. `kept` are the objects that the block
    # does not change each time it is called, as `blk keeps self, xs` says.
    ::Roupe::TypeChecker::Block = ::Data.define(:function, :required, :escaping, :kept); class ::Roupe::TypeChecker::Block; def initialize(**fields); fields = { kept: [].freeze, **fields }; super(**fields, kept: fields.fetch(:kept).freeze); end
    end

    # An object that the block of a method keeps: `self`, of the name `:self` and no index, a positional parameter, of
    # its index in the required and the optional parameters, or a keyword parameter, of its name and no index
    ::Roupe::TypeChecker::KeptObject = ::Data.define(:name, :index); class ::Roupe::TypeChecker::KeptObject; def initialize(**fields) = super(index: nil, **fields)
    end

    ::Roupe::TypeChecker::MethodType = ::Data.define(:type_parameters, :parameters, :block, :return_type, :raises); class ::Roupe::TypeChecker::MethodType; def initialize(**fields); fields = { block: nil, **fields }; super(**fields, type_parameters: fields.fetch(:type_parameters).freeze, raises: fields.fetch(:raises).freeze); end












    end

    # A method of a class or a module. `overloads` has one type, and more only in `extern`, where `overload_nodes` are
    # their declarations, with their contracts. A method of `def` has the context of its types, where its contract is
    # read. The methods of `attr_reader` and `attr_writer` have their instance variable in `attribute`, and the readers
    # of the fields of `data` their fields.
    ::Roupe::TypeChecker::MethodDefinition = ::Data.define(:name, :owner, :singleton, :visibility, :overloads, :node, :type_context, :attribute, :overload_nodes); class ::Roupe::TypeChecker::MethodDefinition; def initialize(**fields); fields = { node: nil, type_context: nil, attribute: nil, overload_nodes: nil, **fields }; super(**fields, owner: fields.fetch(:owner).freeze, overloads: fields.fetch(:overloads).freeze, overload_nodes: fields.fetch(:overload_nodes).freeze); end











      # The method of one of the overloads, with its declaration
      def overload(index)
        nodes = overload_nodes
        found = overloads[index]
        unless nodes && found
          return self
        end
        with(overloads: [found].freeze, node: nodes[index], overload_nodes: nil)
      end

      # The method as it is declared, without its body
      def outline
        declared = node
        unless declared && declared.body
          return self
        end
        with(node: declared.with(body: ::Roupe::AST::ElidedNode.new(location: declared.location)))
      end
    end

    ::Roupe::TypeChecker::InstanceVariable = ::Data.define(:name, :kind, :type); class ::Roupe::TypeChecker::InstanceVariable
    end

    # `model state :: T` with `model state = @state`: a name that the contracts read for the value of the instance
    # variable. `type` is nil without the declaration, and `variable` without the instance variable.
    ::Roupe::TypeChecker::Model = ::Data.define(:name, :type, :variable, :location); class ::Roupe::TypeChecker::Model; def initialize(**fields) = super(type: nil, variable: nil, **fields)





    end

    ::Roupe::TypeChecker::Mixin = ::Data.define(:kind, :type); class ::Roupe::TypeChecker::Mixin
    end

    # `type pair⟨A, B⟩ = [A, B]`, resolved when it is used.
    #
    # `scopes`, here and elsewhere, are the namespaces where a name is resolved (`Environment::Scope`s), from the
    # innermost, which is first. The last is of the top of a file, so they are never empty, and they do not change: an
    # inner namespace and an `import` make new ones.
    ::Roupe::TypeChecker::AliasDefinition = ::Data.define(:name, :type_parameters, :node, :scopes); class ::Roupe::TypeChecker::AliasDefinition; def initialize(**fields); super(**fields, name: fields.fetch(:name).freeze, type_parameters: fields.fetch(:type_parameters).freeze, scopes: fields.fetch(:scopes).freeze); end





    end

    # A measure, `measure signed(entry :: Entry) → Integer ≜ …`, with the scopes where its types and its term are written
    ::Roupe::TypeChecker::MeasureDefinition = ::Data.define(:name, :node, :scopes); class ::Roupe::TypeChecker::MeasureDefinition; def initialize(**fields); super(**fields, name: fields.fetch(:name).freeze, scopes: fields.fetch(:scopes).freeze); end




    end

    # A lemma, `lemma total_append(s :: seq⟨Entry⟩, t :: seq⟨Entry⟩)`, with its proof where the implementation has one,
    # and the scopes where it is written
    ::Roupe::TypeChecker::LemmaDefinition = ::Data.define(:name, :node, :scopes); class ::Roupe::TypeChecker::LemmaDefinition; def initialize(**fields); super(**fields, name: fields.fetch(:name).freeze, scopes: fields.fetch(:scopes).freeze); end




      # The lemma as it is stated, without its proof
      def outline
        node.body ? with(node: node.with(body: ::Roupe::AST::ElidedNode.new(location: node.location))) : self
      end
    end

    # The members of the first argument of a difference without those of the second, with the message of an error, and
    # whether the error is that the difference is a member of itself
    ::Roupe::TypeChecker::Split = ::Data.define(:type, :message, :cycle); class ::Roupe::TypeChecker::Split; def initialize(**fields); fields = { message: nil, **fields }; super(**fields, message: fields.fetch(:message).freeze); end
    end

    # Where a type is written: the namespaces for the names, and the type parameters
    ::Roupe::TypeChecker::TypeContext = ::Data.define(:scopes, :variables); class ::Roupe::TypeChecker::TypeContext; def initialize(**fields); super(**fields, scopes: fields.fetch(:scopes).freeze, variables: fields.fetch(:variables).freeze); end
    end

    # A constraint of a class, with the context of the types and the measures of its formula
    ::Roupe::TypeChecker::Constraint = ::Data.define(:node, :type_context); class ::Roupe::TypeChecker::Constraint
    end

    # An invariant of a class, with the context of the types and the measures of its formula
    ::Roupe::TypeChecker::Invariant = ::Data.define(:node, :type_context); class ::Roupe::TypeChecker::Invariant
    end

    # A field of a `data`, as it is declared, with its default value, a literal, and whether `new` takes it as an
    # optional keyword
    ::Roupe::TypeChecker::FieldDefinition = ::Data.define(:name, :type, :visibility, :default, :optional); class ::Roupe::TypeChecker::FieldDefinition; def initialize(**fields) = super(default: nil, optional: false, **fields)






    end

    # A class, a module, a data, or an interface, collected from its declarations
    class ClassDefinition
















      def initialize(name, kind)
        @name = (name.dup).freeze
        @kind = kind
        @type_parameters = [].freeze
        @superclass = nil
        @mixins = ::Array.new()
        @implements = ::Array.new()
        @methods = ::Hash.new()
        @singleton_methods = ::Hash.new()
        @instance_variables = ::Hash.new()
        # A class with a `redefine` method is not a subtype of its superclass
        @redefines = false
        # A data with `private new` is created only in its own methods
        @private_new = false
        @invariants = ::Array.new()
        @constraints = ::Array.new()
        @models = ::Hash.new()
        # The fields of a data, in the order of its declaration
        @fields = ::Array.new()
      end

      attr_reader :name, :kind, :type_parameters, :superclass, :mixins, :implements, :methods, :singleton_methods
      attr_reader :instance_variables, :redefines, :private_new, :invariants, :constraints, :models, :fields
      attr_writer :kind, :type_parameters, :superclass, :redefines, :private_new

      # A method of `def`, which is an overload of the method before it in `extern`
      def add_method(method, node)
        methods = node.singleton ? @singleton_methods : @methods
        existing = methods[method.name]
        existing_node = existing ? existing.node : nil
        if existing && node.body.nil? && existing_node && existing_node.body.nil?
          methods[method.name] = existing.with(overloads: (existing.overloads + method.overloads).freeze, overload_nodes: (existing.overload_nodes || [existing_node].freeze) + [node].freeze)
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

      def add_invariant(invariant_definition)
        @invariants << invariant_definition
      end

      def add_constraint(constraint_definition)
        @constraints << constraint_definition
      end

      def add_field(field)
        @fields << field
      end

      def set_model(declared_model)
        @models[declared_model.name] = declared_model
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

      # The class as it is declared, with its methods without their bodies
      def outline
        definition = dup
        definition.elide
        ::Ractor.make_shareable(definition)
      end

      # The methods lose their bodies
      def elide
        @methods = @methods.transform_values { |method| method.outline }
        @singleton_methods = @singleton_methods.transform_values { |method| method.outline }
      end

      # All that the class has, for a digest of the declarations
      def contents
        [
          @name, @kind, @type_parameters, @superclass, @mixins, @implements, @methods, @singleton_methods, @instance_variables,
          @redefines, @private_new, @invariants, @constraints, @models, @fields
        ].freeze
      end
    end

    # The classes, the modules, the interfaces, and the type aliases of a program, from all its files
    class Definitions
















      # How deep the types of the aliases and the ancestors of the classes are read
      DEPTH = 1000

      # `linkage` has the methods of the implementations for their declarations in the specifications
      def self.build(environment, programs, linkage = ::Roupe::Linker::Linkage.new)
        definitions = ::Roupe::TypeChecker::Definitions.new(environment, linkage)
        programs.each { |program| definitions.declare(program.statements, [].freeze, definitions.top_scopes) }
        definitions.resolve_aliases
        programs.each { |program| definitions.define(program.statements, definitions.top_scopes) }
        definitions.check_models
        definitions.check_differences
        definitions.finish
        definitions
      end

      def initialize(environment, linkage = ::Roupe::Linker::Linkage.new)
        @environment = environment
        @linkage = linkage
        # The definitions build their classes, which the others only read
        @classes = ::Hash.new()
        @aliases = ::Hash.new()
        @measures = ::Hash.new()
        @lemmas = ::Hash.new()
        @constants = ::Hash.new()
        # The types declared with `private`, which only their namespace sees
        @private_types = ::Hash.new()
        # The classes and the modules whose methods give `self` to another object, which is read from the bodies of the
        # methods when the declarations are all read
        @self_givers = [].freeze
        # The types of the aliases, with their type parameters, which are resolved once the names are declared
        @alias_types = ::Hash.new()
        @diagnostics = ::Array.new()
        # The differences of the declarations with their locations, which are checked once the classes are known
        @differences = ::Array.new()
        # The names of the classes that each class is a subtype of, and that are subtypes of it, which the
        # differences read, once the classes are known
        @supertype_names = ::Hash.new()
        @subtype_names = ::Hash.new()
        @differences_checked = false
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

      attr_reader :environment, :diagnostics, :self_givers

      # The type of the constant at the absolute path
      def constant(path)
        @constants[path]
      end

      # The others see the classes as views
      def class_definitions
        @classes.values
      end

      def class_count
        @classes.size
      end

      def class_definition(name)
        @classes[name]
      end

      def alias_definition(name)
        @aliases[name]
      end

      def measure_definitions
        @measures.values
      end

      # The measure of the name, which is looked up like a type alias: in each namespace and then in its imports
      def resolve_measure(name, scopes)
        scopes.each do |scope|
          path = scope.namespace + [name].freeze
          if @measures.key?(path)
            return @measures[path]
          end
          imported = scope.imports[name]
          if imported && @measures.key?(imported)
            return @measures[imported]
          end
        end
        nil
      end

      def lemma_definitions
        @lemmas.values
      end

      # The lemma at the absolute path
      def lemma_definition(name)
        @lemmas[name]
      end

      # The lemma of the name, which is looked up as a measure is
      def resolve_lemma(name, scopes)
        scopes.each do |scope|
          path = scope.namespace + [name].freeze
          if @lemmas.key?(path)
            return @lemmas[path]
          end
          imported = scope.imports[name]
          if imported && @lemmas.key?(imported)
            return @lemmas[imported]
          end
        end
        nil
      end

      def top_scopes
        [::Roupe::Environment::Scope.new(namespace: [].freeze, imports: {}.freeze)].freeze
      end

      def error(message, location); message.freeze
        @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
      end

      # The definitions of the same declarations with no error reported: they report the errors of the types that are
      # read with them, those that are reported here too. So what a check that begins with them finds is what it finds
      # whatever was checked before it.
      def fresh
        definitions = dup
        definitions.restart
        definitions
      end

      # No error is reported
      def restart
        @diagnostics = ::Array.new()
      end

      # The declarations are all read, and do not change any more: the definitions of `fresh` have them too, in any
      # Ractor. The syntax trees and the environment are frozen with them.
      def finish
        ::Ractor.make_shareable(@environment)
        ::Ractor.make_shareable(@linkage)
        ::Ractor.make_shareable(@classes)
        ::Ractor.make_shareable(@aliases)
        ::Ractor.make_shareable(@measures)
        ::Ractor.make_shareable(@lemmas)
        ::Ractor.make_shareable(@constants)
        ::Ractor.make_shareable(@private_types)
        ::Ractor.make_shareable(@alias_types)
        ::Ractor.make_shareable(@supertype_names)
        ::Ractor.make_shareable(@subtype_names)
        @self_givers = ::Ractor.make_shareable(::Roupe::TypeChecker::SelfGivers.new(self).classes)
      end

      # The definitions of the declarations only, with no error reported: the methods are without their bodies and the
      # lemmas without their proofs, and what is read from the bodies where the declarations are read, the classes
      # whose methods give `self`, is as it was read. The check of a body or of a proof reads them and the code that
      # it checks, so what it finds is the same whatever the other bodies and proofs are.
      def outline
        definitions = dup
        definitions.elide
        definitions
      end

      # The bodies and the proofs are left out, with the links to them
      def elide
        @linkage = ::Ractor.make_shareable(::Roupe::Linker::Linkage.new())
        @classes = ::Ractor.make_shareable(@classes.transform_values { |definition| definition.outline })
        @lemmas = ::Ractor.make_shareable(@lemmas.transform_values { |lemma_definition| lemma_definition.outline })
        restart
      end

      # All that the definitions have of the declarations, for a digest of them: not the links, which the definitions
      # of the declarations only do not have, and not what is found when they are read, as the errors, the types of the
      # aliases, which are of the declarations, and the ancestors of the classes that the differences read
      def contents
        [@environment, @classes, @aliases, @measures, @lemmas, @constants, @private_types, @self_givers].freeze
      end

      # --- The first pass: the names and the type parameters

      def declare(statements, namespace, scopes)
        current = scopes
        statements.body.each do |statement|
          case statement
          when ::Roupe::AST::ImportNode
            current = with_import(statement, current)
          when ::Roupe::AST::ClassNode
            declare_class(namespace + [statement.name].freeze, :class, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::ModuleNode
            declare_class(namespace + [statement.name].freeze, :module, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::DataNode
            declare_class(namespace + [statement.name].freeze, :data, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::InterfaceNode
            declare_class(namespace + [statement.name].freeze, :interface, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Roupe::AST::TypeAliasNode
            name = namespace + [statement.name].freeze
            if ::Roupe::Parser::SPEC_TYPES.include?(statement.name.to_s)
              error("`#{statement.name}` is a type of the specifications, and a type alias has another name", statement.location)
            end
            if statement.visibility != :public
              @private_types[name] = true
            end
            @aliases[name] = ::Roupe::TypeChecker::AliasDefinition.new(
              name: name, type_parameters: statement.type_parameters.map { |parameter| parameter.name }, node: statement, scopes: current
            )
          when ::Roupe::AST::MeasureNode
            name = namespace + [statement.name].freeze
            if @measures.key?(name) || @aliases.key?(name) || @lemmas.key?(name)
              error("`#{name.join("::".freeze)}` is already declared", statement.name_location)
            else
              @measures[name] = ::Roupe::TypeChecker::MeasureDefinition.new(name: name, node: statement, scopes: current)
            end
          when ::Roupe::AST::LemmaNode
            # The lemma of a specification is the one with the proof of the implementation, which is not declared again
            unless @linkage.linked?(statement)
              name = namespace + [statement.name].freeze
              if @measures.key?(name) || @lemmas.key?(name)
                error("`#{name.join("::".freeze)}` is already declared", statement.name_location)
              else
                node = @linkage.implementation(statement) || statement
                @lemmas[name] = ::Roupe::TypeChecker::LemmaDefinition.new(name: name, node: node, scopes: current)
              end
            end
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
        ([::Roupe::Environment::Scope.new(namespace: name, imports: {}.freeze)].freeze + scopes).freeze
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
          path = base + [imported.name].freeze
          if @environment.declaration(path) || @aliases.key?(path) || @measures.key?(path) || @lemmas.key?(path)
            imports[imported.alias_name || imported.name] = path
          end
        end
        ([scopes.fetch(0).with(imports: imports)].freeze + scopes.drop(1)).freeze
      end

      # The names of `A::B` and whether it starts with `::`
      def constant_names(node)
        names = ::Array.new()
        current = node
        while current.is_a?(::Roupe::AST::ConstantPathNode)
          names.unshift(current.name)
          current = current.parent
        end
        if current.is_a?(::Roupe::AST::ConstantReadNode)
          names.unshift(current.name)
          return [names, false].freeze
        end
        [names, true].freeze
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
            @constants[current.fetch(0).namespace + [statement.name].freeze] = constant_type(statement, current)
          when ::Roupe::AST::ConstantDeclarationNode
            @constants[current.fetch(0).namespace + [statement.name].freeze] = resolve(statement.type, ::Roupe::TypeChecker::TypeContext.new(scopes: current, variables: [].freeze))
          end
        end
      end

      private def define_class(node, scopes)
        name = scopes.fetch(0).namespace + [node.name].freeze
        definition = @classes.fetch(name)
        superclass = node.superclass
        if superclass
          # The type parameters of the class are seen in the superclass, but not the names in the class
          context = ::Roupe::TypeChecker::TypeContext.new(scopes: scopes, variables: definition.type_parameters.map { |parameter| parameter.name })
          resolved = resolve(superclass, context)
          inherited = resolved.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? @classes[resolved.name] : nil
          if inherited && inherited.kind == :data
            # Two values of a `data` with the same fields are the same value, which they are not with what a class adds
            error("`#{resolved}` is a `data`, and a class does not inherit from one", superclass.location)
          elsif resolved.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            definition.superclass = resolved
          else
            error("the superclass must be a class: `#{resolved}`", superclass.location)
          end
        end
        define_namespace(node.name, node.type_parameters, node.body, scopes)
      end

      private def define_namespace(name, parameters, body, scopes)
        path = scopes.fetch(0).namespace + [name].freeze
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
        bounds = ::Hash.new()
        nodes.each do |node|
          bound = node.upper_bound
          if bound
            bounds[node.name] = resolve(bound, context)
          end
        end
        nodes.map do |node|
          reached = [node.name].freeze
          seen = ::Array.new()
          circular = false
          until reached.empty?
            nexts = reached.flat_map do |name|
              bound = bounds[name]
              bound ? bound_variables(bound) : [].freeze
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
      private def bound_variables(subject, depth = ::Roupe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return ::Array.new()
        end
        case subject
        when ::Roupe::TypeChecker::Types::Variable
          [subject.name].freeze.dup
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| bound_variables(member, depth - 1) }
        when ::Roupe::TypeChecker::Types::Alias
          bound_variables(expand(subject), depth - 1)
        when ::Roupe::TypeChecker::Types::Refinement
          bound_variables(subject.base, depth - 1)
        else
          ::Array.new()
        end
      end

      private def define_data(node, scopes)
        name = scopes.fetch(0).namespace + [node.name].freeze
        definition = @classes.fetch(name)
        definition.superclass = ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Data].freeze, arguments: [].freeze)
        inner = inner_scopes(name, scopes)
        define_bounds(definition, node.type_parameters, inner)
        context = ::Roupe::TypeChecker::TypeContext.new(scopes: inner, variables: definition.type_parameters.map { |parameter| parameter.name })
        required_keywords = ::Hash.new()
        optional_keywords = ::Hash.new()
        if node.new_visibility == :private
          definition.private_new = true
        end
        node.fields.each do |field|
          field_type = resolve(field.type, context)
          if field.visibility == :public
            check_public_signature(name, "field `#{field.name}`", [field_type].freeze, field.location)
          end
          definition.define_method(method_with_type(field.name, name, false, field.visibility, simple_method([].freeze, field_type)).with(attribute: field.name))
          # A field of a type that has nil as it is written is nil where `new` does not give it, as the Ruby has it. One
          # of an alias of such a type is given, as the Ruby, which does not read the alias, needs it.
          optional = !field.value.nil? || ::Roupe::AST::Types.nilable?(field.type)
          definition.add_field(::Roupe::TypeChecker::FieldDefinition.new(name: field.name, type: field_type, visibility: field.visibility, default: field.value, optional: optional))
          if optional
            optional_keywords[field.name] = field_type
          else
            required_keywords[field.name] = field_type
          end
        end
        # `new Point(x: 1, y: 2)` calls `initialize` with keywords only
        parameters = ::Roupe::TypeChecker::Parameters.new(
          requireds: [].freeze, optionals: [].freeze, rest: nil, required_keywords: required_keywords, optional_keywords: optional_keywords, keyword_rest: nil
        )
        constructor = ::Roupe::TypeChecker::MethodType.new(type_parameters: [].freeze, parameters: parameters, block: nil, return_type: ::Roupe::TypeChecker::Types::Void.new(), raises: [].freeze)
        definition.define_method(method_with_type(:initialize, name, false, :public, constructor))
        with_parameters = parameters.with(required_keywords: {}.freeze, optional_keywords: required_keywords.merge(optional_keywords))
        definition.define_method(method_with_type(:with, name, false, :public, constructor.with(parameters: with_parameters, return_type: ::Roupe::TypeChecker::Types::SelfType.new())))
        define_members(definition, node.body, inner)
      end

      private def define_extension(node, scopes)
        names = node.type.path
        path = @environment.resolve(names, node.type.absolute, scopes)
        definition = path ? @classes[path] : nil
        unless path && definition
          error("cannot find `#{names.join("::".freeze)}`", node.type.location)
          return
        end
        define_members(definition, node.body, inner_scopes(path, scopes))
      end

      # The methods, the instance variables, and the other members in the body of a class or a module
      private def define_members(definition, body, scopes)
        current = scopes
        variables = definition.type_parameters.map { |parameter| parameter.name }
        attributes = ::Array.new()
        body.body.each do |statement|
          context = ::Roupe::TypeChecker::TypeContext.new(scopes: current, variables: variables)
          case statement
          when ::Roupe::AST::ImportNode
            current = with_import(statement, current)
          when ::Roupe::AST::DefNode
            # A method of an implementation is declared in its specification, where its types are read
            if @linkage.linked?(statement)
              next
            end
            method = method_definition(statement, definition.name, context)
            if statement.modifier == :redefine
              definition.redefines = true
            end
            implementation = @linkage.implementation(statement)
            if implementation
              definition.add_method(method.with(node: implementation), implementation)
            else
              definition.add_method(method, statement)
            end
          when ::Roupe::AST::InstanceVariableDeclarationNode
            definition.add_instance_variable(::Roupe::TypeChecker::InstanceVariable.new(name: statement.name, kind: statement.kind, type: resolve(statement.type, context)))
          when ::Roupe::AST::InvariantNode
            definition.add_invariant(::Roupe::TypeChecker::Invariant.new(node: statement, type_context: context))
          when ::Roupe::AST::ConstraintNode
            definition.add_constraint(::Roupe::TypeChecker::Constraint.new(node: statement, type_context: context))
          when ::Roupe::AST::ModelNode
            existing = definition.models[statement.name]
            if existing && existing.type
              error("the model `#{statement.name}` is already declared", statement.name_location)
            else
              declared = resolve(statement.type, context)
              definition.set_model(existing ? existing.with(type: declared, location: statement.name_location) : ::Roupe::TypeChecker::Model.new(name: statement.name, type: declared, location: statement.name_location))
            end
          when ::Roupe::AST::ModelValueNode
            existing = definition.models[statement.name]
            if existing && existing.variable
              error("the model `#{statement.name}` already has its instance variable", statement.name_location)
            else
              definition.set_model(existing ? existing.with(variable: statement.variable) : ::Roupe::TypeChecker::Model.new(name: statement.name, variable: statement.variable, location: statement.name_location))
            end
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
            @constants[definition.name + [statement.name].freeze] = constant_type(statement, current)
          when ::Roupe::AST::ConstantDeclarationNode
            @constants[definition.name + [statement.name].freeze] = resolve(statement.type, context)
          when ::Roupe::AST::CallNode
            if statement.receiver.nil? && [:attr_reader, :attr_writer, :attr_accessor].freeze.include?(statement.name)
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

      # A model is declared with its type, and is the value of an instance variable of this type
      # The differences, which read the ancestors of the classes, are checked after the definitions
      # The differences are checked once the classes are known, with the names of the classes that each class is a
      # subtype of
      def check_differences
        names = @classes.keys
        names.each { |name| @supertype_names[name] = collect_supertype_names(name, ::Roupe::TypeChecker::Definitions::DEPTH).freeze }
        below = ::Hash.new()
        names.each do |name|
          @supertype_names.fetch(name).each do |supertype|
            found = below[supertype] || ::Array.new()
            found << name
            below[supertype] = found
          end
        end
        below.each { |name, found| @subtype_names[name] = found.dup.freeze }
        @differences_checked = true
        differences = @differences.dup.freeze
        @differences.clear
        differences.each { |difference, location| check_difference(difference, location) }
      end

      private def check_difference(difference, location)
        message = difference(difference, [difference].freeze, ::Roupe::TypeChecker::Definitions::DEPTH).message
        if message
          error(message, location)
        end
      end

      # The names of the classes and the modules that a class is a subtype of, as `Subtyping#supertypes` has them: a
      # class with a `redefine` method is not a subtype of its superclass, but it is an `Object`
      def supertype_names(name)
        @supertype_names[name] || collect_supertype_names(name, ::Roupe::TypeChecker::Definitions::DEPTH)
      end

      # A class that inherits itself, which is an error of its declaration, has the names that are found as deep as
      # `depth`
      private def collect_supertype_names(name, depth)

        names = ::Array.new()
        names << name.dup.freeze
        definition = @classes[name]
        if definition.nil? || depth <= 0
          return names
        end
        parents = ::Array.new()
        definition.mixins.each { |mixin| parents << mixin.type.name }
        superclass = definition.superclass
        if superclass && !definition.redefines
          parents << superclass.name
        elsif (definition.kind == :class || definition.kind == :data) && name != [:BasicObject].freeze && name != [:Object].freeze
          parents << [:Object].freeze
        elsif name == [:Object].freeze
          parents << [:BasicObject].freeze
        end
        parents.each do |parent|
          collect_supertype_names(parent, depth - 1).each do |found|
            unless names.include?(found)
              names << found
            end
          end
        end
        names
      end

      # The members of the first argument of a difference without those of the second, with the message of an error.
      # A member of a class is taken away with its subclasses; one whose values are only some of those of a member
      # taken away, as `Object ∖ nil` or `Symbol ∖ :a`, is an error, as a type without negation cannot write the rest.
      # `expanding` has the aliases expanded around it, of which an alias of its members would be a cycle.
      private def difference(subject, expanding, depth)

        ty = subject.arguments.fetch(0)
        removed = subject.arguments.fetch(1)
        members = flat_members(ty, expanding, depth)
        taken = flat_members(removed, expanding, depth)
        unless members && taken
          return ::Roupe::TypeChecker::Split.new(type: ::Roupe::TypeChecker::Types::Invalid.new(), message: "`#{subject}` is a member of itself", cycle: true)
        end
        if (members + taken).any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Invalid) }
          return ::Roupe::TypeChecker::Split.new(type: ::Roupe::TypeChecker::Types::Invalid.new(), message: nil, cycle: false)
        end
        taken.each do |member|
          unless member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) || member.is_a?(::Roupe::TypeChecker::Types::Nil) || member.is_a?(::Roupe::TypeChecker::Types::Literal) || member.is_a?(::Roupe::TypeChecker::Types::Bool)
            return ::Roupe::TypeChecker::Split.new(type: ::Roupe::TypeChecker::Types::Invalid.new(), message: "`∖` takes away the values of classes, `nil`, `bool`, and literals, not of `#{member}`", cycle: false)
          end
        end
        kept = ::Array.new()
        members.each do |member|
          classes = value_classes(member)
          unless classes
            return ::Roupe::TypeChecker::Split.new(type: ::Roupe::TypeChecker::Types::Invalid.new(), message: "`∖` takes values away from classes, `nil`, `bool`, literals, tuples, records, and functions, not from `#{member}`", cycle: false)
          end
          inside = false
          taken.each do |away|
            case removal(member, classes, away)
            when :all
              inside = true
            when :some
              return ::Roupe::TypeChecker::Split.new(type: ::Roupe::TypeChecker::Types::Invalid.new(), message: "`∖` cannot take `#{away}` away from `#{member}`, which has other values too: write the members that are left", cycle: false)
            end
          end
          unless inside
            kept << member
          end
        end
        ::Roupe::TypeChecker::Split.new(type: ::Roupe::TypeChecker::Types.union(kept), message: nil, cycle: false)
      end

      # The members of the type, with the aliases expanded, or nil where an alias is a member of itself, or where the
      # aliases are deeper than `depth`
      private def flat_members(subject, expanding, depth)

        case subject
        when ::Roupe::TypeChecker::Types::Alias
          if expanding.include?(subject) || depth <= 0
            return nil
          end
          inner = expanding + [subject].freeze
          if subject.name == ::Roupe::TypeChecker::Types::DIFFERENCE
            split = difference(subject, inner, depth - 1)
            # The error of a difference that is not a cycle is reported where it is written
            return split.cycle ? nil : flat_members(split.type, inner, depth - 1)
          end
          flat_members(expand_alias(subject), inner, depth - 1)
        when ::Roupe::TypeChecker::Types::Union
          members = ::Array.new()
          subject.types.each do |member|
            found = flat_members(member, expanding, depth)
            unless found
              return nil
            end
            members.concat(found)
          end
          members
        when ::Roupe::TypeChecker::Types::Bottom
          ::Array.new()
        else
          [subject].freeze.dup
        end
      end

      # The classes of the values of a member of a difference, or nil of one of any class
      private def value_classes(member)

        case member
        when ::Roupe::TypeChecker::Types::ClassInstance
          [member].freeze.dup
        when ::Roupe::TypeChecker::Types::Nil
          [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:NilClass].freeze, arguments: [].freeze)].freeze.dup
        when ::Roupe::TypeChecker::Types::Bool
          [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass].freeze, arguments: [].freeze), ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass].freeze, arguments: [].freeze)].freeze.dup
        when ::Roupe::TypeChecker::Types::Literal
          [::Roupe::TypeChecker::Types.literal_class(member)].freeze.dup
        when ::Roupe::TypeChecker::Types::Tuple
          [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [].freeze)].freeze.dup
        when ::Roupe::TypeChecker::Types::Record
          [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [].freeze)].freeze.dup
        when ::Roupe::TypeChecker::Types::Function
          [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Proc].freeze, arguments: [].freeze)].freeze.dup
        when ::Roupe::TypeChecker::Types::ClassSingleton
          [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Class].freeze, arguments: [].freeze)].freeze.dup
        when ::Roupe::TypeChecker::Types::Refinement
          value_classes(member.base)
        else
          nil
        end
      end

      # How much of the values of a member a member of the removed type takes: `:all`, `:some`, or `:none`
      private def removal(member, classes, away)
        base = member.is_a?(::Roupe::TypeChecker::Types::Refinement) ? member.base : member
        away_classes =
          case away
          when ::Roupe::TypeChecker::Types::Literal
            if base.is_a?(::Roupe::TypeChecker::Types::Literal)
              return base.value == away.value ? :all : :none
            end
            if base.is_a?(::Roupe::TypeChecker::Types::Bool) && (away.value == true || away.value == false)
              return :some
            end
            away_names = supertype_names(::Roupe::TypeChecker::Types.literal_class(away).name)
            inherits = classes.any? { |each_class| away_names.include?(each_class.name) }
            return inherits ? :some : :none
          when ::Roupe::TypeChecker::Types::Nil
            [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:NilClass].freeze, arguments: [].freeze)].freeze
          when ::Roupe::TypeChecker::Types::Bool
            if base.is_a?(::Roupe::TypeChecker::Types::Literal) && (base.value == true || base.value == false)
              return :all
            end
            [::Roupe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass].freeze, arguments: [].freeze), ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass].freeze, arguments: [].freeze)].freeze
          when ::Roupe::TypeChecker::Types::ClassInstance
            [away].freeze
          else
            [].freeze
          end
        # A value is of one of the classes: it is taken where an ancestor of its class is taken away, and an object of a
        # class that has both as ancestors is some of the values
        if base.is_a?(::Roupe::TypeChecker::Types::Literal)
          return classes.all? { |each_class| away_classes.any? { |taken| supertype_names(each_class.name).include?(taken.name) } } ? :all : :none
        end
        taken_count = classes.count { |each_class| away_classes.any? { |taken| supertype_names(each_class.name).include?(taken.name) } }
        if taken_count == classes.size
          return :all
        end
        if taken_count > 0
          return :some
        end
        shared = away_classes.any? do |taken|
          classes.any? { |each_class| sharing_class?(each_class, taken) }
        end
        shared ? :some : :none
      end

      # Whether a class of the program has both as ancestors
      private def sharing_class?(left, right)
        if supertype_names(right.name).include?(left.name)
          return true
        end
        if @differences_checked
          below_left = @subtype_names[left.name]
          below_right = @subtype_names[right.name]
          return below_left && below_right ? below_left.any? { |name| below_right.include?(name) } : false
        end
        @classes.keys.any? do |name|
          names = supertype_names(name)
          names.include?(left.name) && names.include?(right.name)
        end
      end

      def check_models
        @classes.each_value do |definition|
          definition.models.each_value do |declared_model|
            name = declared_model.variable
            declared = declared_model.type
            variable = name ? definition.instance_variables[name] : nil
            if definition.methods.key?(declared_model.name)
              error("`#{declared_model.name}` is a method of `#{definition.name.join("::".freeze)}`, and a model has another name", declared_model.location)
            elsif declared.nil?
              error("the model `#{declared_model.name}` is not declared: `model #{declared_model.name} :: T`", declared_model.location)
            elsif name.nil?
              # A model of a class of `extern` is of the state of its objects, as the elements of an `Array`
              declaration = @environment.declaration(definition.name)
              unless declaration && declaration.extern
                error("the model `#{declared_model.name}` has no instance variable: `model #{declared_model.name} = @#{declared_model.name}`", declared_model.location)
              end
            elsif variable.nil?
              error("`#{name}` of the model `#{declared_model.name}` is not declared in the class", declared_model.location)
            elsif shared(variable.type) != shared(declared) && !elements_of?(declared, variable.type) && !entries_of?(declared, variable.type)
              error("the model `#{declared_model.name}` is `#{declared}`, and `#{name}` is `#{variable.type}`", declared_model.location)
            end
          end
        end
      end

      # Whether the sequence is of the elements of the `Array`: `seq⟨T⟩` of `Array⟨T⟩`
      private def elements_of?(sequence, array)
        sequence.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && sequence.name == [:seq].freeze && array.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && array.name == [:Array].freeze &&
          sequence.arguments == array.arguments
      end

      # Whether the map is of the entries of the `Hash`, `map⟨K, V⟩` of `Hash⟨K, V⟩`, or the set of the members of the
      # `Set`, `set⟨T⟩` of `Set⟨T⟩`
      private def entries_of?(map, hash)
        map.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && hash.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && map.arguments == hash.arguments &&
          ((map.name == [:map].freeze && hash.name == [:Hash].freeze) || (map.name == [:set].freeze && hash.name == [:Set].freeze))
      end

      # The type without `own` and `unique`, which a model does not say
      private def shared(subject)
        subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (subject.ownership == :own || subject.ownership == :unique) ? subject.with(ownership: nil) : subject
      end

      # The instance variable of the model of the class, or nil when the class has no model of the name
      def model_variable(path, name)
        definition = @classes[path]
        while definition
          declared_model = definition.models[name]
          if declared_model
            return declared_model.variable
          end
          superclass = definition.superclass
          definition = superclass ? @classes[superclass.name] : nil
        end
        nil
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
            reader = method_with_type(argument.value, definition.name, false, :public, simple_method([].freeze, reading(variable.type)))
            check_declared_attribute(definition, reader, argument)
            definition.define_method(reader.with(attribute: variable.name))
          end
          if call.name == :attr_writer || call.name == :attr_accessor
            # The writer stores its argument, which is a new object for an instance variable of `own T`
            writer = method_with_type(:"#{argument.value}=", definition.name, false, :public, simple_method([taking(variable.type)].freeze, reading(variable.type)))
            check_declared_attribute(definition, writer, argument)
            definition.define_method(writer.with(attribute: variable.name))
          end
        end
      end

      # The type of an instance variable as its reader gives it: the object of one of `unique T` stays where it is, and
      # is only read
      private def reading(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Union
          ::Roupe::TypeChecker::Types.union(subject.types.map { |member| reading(member) })
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.ownership == :unique ? subject.with(ownership: :view) : subject
        else
          subject
        end
      end

      # A reader or a writer that a specification declares has the type of its declaration
      private def check_declared_attribute(definition, attribute, argument)
        declared = definition.methods[attribute.name]
        node = declared ? declared.node : nil
        if declared && node && node.body.nil? && declared.overloads != attribute.overloads
          error("`#{attribute.name}` is `#{node.location.text}` in the specification, and `#{argument.location.text}` is not of this type", argument.location)
        end
      end

      private def method_with_type(name, owner, singleton, visibility, method_type)
        ::Roupe::TypeChecker::MethodDefinition.new(name: name, owner: owner, singleton: singleton, visibility: visibility, overloads: [method_type].freeze, node: nil)
      end

      # A method with positional parameters and no block
      def simple_method(requireds, return_type)
        parameters = ::Roupe::TypeChecker::Parameters.new(requireds: requireds, optionals: [].freeze, rest: nil, required_keywords: {}.freeze, optional_keywords: {}.freeze, keyword_rest: nil)
        ::Roupe::TypeChecker::MethodType.new(type_parameters: [].freeze, parameters: parameters, block: nil, return_type: return_type, raises: [].freeze)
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
          block: block_type(node, inner),
          return_type: return_type ? resolve(return_type, inner) : ::Roupe::TypeChecker::Types::Invalid.new(),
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
        node.contract.flat_map { |clause| clause.is_a?(::Roupe::AST::RaisesNode) ? clause.types : [].freeze }
      end

      private def parameters_type(node, context)
        requireds = ::Array.new()
        optionals = ::Array.new()
        rest = nil
        required_keywords = ::Hash.new()
        optional_keywords = ::Hash.new()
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

      private def block_type(definition, context)
        node = definition.parameters
        parameter = node ? node.block : nil
        keeps = definition.contract.select { |clause| clause.is_a?(::Roupe::AST::KeepsNode) }
        takes = definition.contract.select { |clause| clause.is_a?(::Roupe::AST::TakesNode) }
        unless parameter
          keeps.each { |clause| error("`#{definition.name}` takes no block, which `#{clause.block} keeps` is of", clause.block_location) }
          takes.each { |clause| error("`#{definition.name}` takes no block, which `#{clause.block} takes` is of", clause.block_location) }
          return nil
        end
        block = parameter_type(parameter.type, parameter.name_location, context)
        # `&blk :: (λ() → void)?` is an optional block
        members = block.is_a?(::Roupe::TypeChecker::Types::Union) ? block.types : [block].freeze
        function = members.find { |member| member.is_a?(::Roupe::TypeChecker::Types::Function) }
        unless function.is_a?(::Roupe::TypeChecker::Types::Function)
          error("the type of a block is a function: `&#{parameter.name} :: λ() → void`", parameter.name_location)
          return nil
        end
        check_takes(definition, parameter, function, takes)
        ::Roupe::TypeChecker::Block.new(
          function: function, required: !members.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) }, escaping: parameter.escaping,
          kept: kept_objects(definition, parameter, keeps)
        )
      end

      # `blk takes elements, object` names the block of the method once, and gives as many of its parameters as it has
      # or fewer, the first ones
      private def check_takes(definition, parameter, function, takes)
        takes.each_with_index do |clause, index|
          if clause.block != parameter.name
            error("the block of `#{definition.name}` is `#{parameter.name}`: write `#{parameter.name} takes`", clause.block_location)
          elsif index > 0
            error("`#{clause.block} takes` is written once, with what each parameter of the block is given", clause.location)
          elsif clause.targets.size > function.parameters.size
            count = function.parameters.size
            error("`#{clause.block}` takes #{count} #{count == 1 ? "argument".freeze : "arguments".freeze}, and `#{clause.block} takes` gives #{clause.targets.size}", clause.location)
          end
        end
      end

      # The objects of `blk keeps self, xs`, which the block of the method does not change each time it is called
      private def kept_objects(definition, parameter, keeps)
        kept = ::Array.new()
        keeps.each do |clause|
          if clause.block != parameter.name
            error("the block of `#{definition.name}` is `#{parameter.name}`: write `#{parameter.name} keeps`", clause.block_location)
            next
          end
          if parameter.escaping
            error("`#{parameter.name}` escapes, and changes only the objects that it creates, so it keeps every other", clause.block_location)
            next
          end
          clause.targets.each do |target|
            found = kept_object(definition, target)
            if found.nil?
              error("`#{target.name}` is not a parameter of `#{definition.name}`, and `#{clause.block}` keeps `self` and the parameters", target.location)
            elsif kept.include?(found)
              error("`#{clause.block}` keeps `#{target.is_a?(::Roupe::AST::Spec::Self) ? "self".freeze : target.name}` once", target.location)
            else
              kept << found
            end
          end
        end
        kept.freeze
      end

      private def kept_object(definition, target)
        if target.is_a?(::Roupe::AST::Spec::Self)
          return ::Roupe::TypeChecker::KeptObject.new(name: :self, index: nil)
        end
        parameters = definition.parameters
        unless parameters
          return nil
        end
        positional = parameters.requireds.select { |parameter| parameter.is_a?(::Roupe::AST::RequiredParameterNode) } + parameters.optionals
        index = positional.index { |parameter| parameter.name == target.name }
        if index
          return ::Roupe::TypeChecker::KeptObject.new(name: target.name, index: index)
        end
        keyword = parameters.keywords.find { |parameter| parameter.name == target.name }
        keyword ? ::Roupe::TypeChecker::KeptObject.new(name: target.name, index: nil) : nil
      end

      private def parameter_type(node, location, context)
        unless node
          error("the parameter needs its type: `#{location.text} :: T`", location)
          return ::Roupe::TypeChecker::Types::Invalid.new()
        end
        resolve(node, context)
      end

      # `T` of `*rest :: Array⟨T⟩`
      private def element_type(array)
        if array.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && array.name == [:Array].freeze && array.arguments.size == 1
          array.arguments.fetch(0)
        else
          ::Roupe::TypeChecker::Types::Unknown.new()
        end
      end

      # `T` of `**opts :: Hash⟨Symbol, T⟩`
      private def value_type(hash)
        if hash.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && hash.name == [:Hash].freeze && hash.arguments.size == 2
          hash.arguments.fetch(1)
        else
          ::Roupe::TypeChecker::Types::Unknown.new()
        end
      end

      # `MAX = 100 :: Integer`. A literal of a number, a string, a symbol, a regexp, `true`, or `false` tells the type,
      # and a string literal is frozen, as an interpolation is not.
      private def constant_type(node, scopes)
        value = node.value
        case value
        when ::Roupe::AST::AnnotationNode
          resolve(value.type, ::Roupe::TypeChecker::TypeContext.new(scopes: scopes, variables: [].freeze))
        when ::Roupe::AST::IntegerNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
        when ::Roupe::AST::FloatNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Float].freeze, arguments: [].freeze)
        when ::Roupe::AST::StringNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:String].freeze, arguments: [].freeze, ownership: :frozen)
        when ::Roupe::AST::InterpolatedStringNode
          written = value.parts.all?(::Roupe::AST::StringNode)
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:String].freeze, arguments: [].freeze, ownership: written ? :frozen : nil)
        when ::Roupe::AST::SymbolNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Symbol].freeze, arguments: [].freeze)
        when ::Roupe::AST::RegularExpressionNode, ::Roupe::AST::InterpolatedRegularExpressionNode
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Regexp].freeze, arguments: [].freeze)
        when ::Roupe::AST::TrueNode, ::Roupe::AST::FalseNode
          ::Roupe::TypeChecker::Types::Bool.new()
        else
          error("the constant needs its type: `#{node.name} = ... :: T`", node.location)
          ::Roupe::TypeChecker::Types::Invalid.new()
        end
      end

      def nilable?(subject, depth = ::Roupe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return false
        end
        case subject
        when ::Roupe::TypeChecker::Types::Nil
          true
        when ::Roupe::TypeChecker::Types::Union
          subject.types.any? { |member| nilable?(member, depth - 1) }
        when ::Roupe::TypeChecker::Types::Alias
          nilable?(expand(subject), depth - 1)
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
        when ::Roupe::AST::Types::Difference
          difference = ::Roupe::TypeChecker::Types.difference(resolve(node.type, context), resolve(node.removed, context))
          if @differences_checked
            check_difference(difference, node.location)
          else
            @differences << [difference, node.location].freeze
          end
          difference
        when ::Roupe::AST::Types::Tuple
          ::Roupe::TypeChecker::Types::Tuple.new(types: node.types.map { |member| resolve(member, context) })
        when ::Roupe::AST::Types::Record
          ::Roupe::TypeChecker::Types::Record.new(fields: node.fields.map { |field| ::Roupe::TypeChecker::Types::RecordField.new(name: field.name, type: resolve(field.type, context)) })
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
          ::Roupe::TypeChecker::Types::Bool.new()
        when ::Roupe::AST::Types::Void
          ::Roupe::TypeChecker::Types::Void.new()
        when ::Roupe::AST::Types::Unknown
          ::Roupe::TypeChecker::Types::Unknown.new()
        when ::Roupe::AST::Types::Nil
          ::Roupe::TypeChecker::Types::Nil.new()
        when ::Roupe::AST::Types::Self
          ::Roupe::TypeChecker::Types::SelfType.new()
        else
          ::Roupe::TypeChecker::Types::InstanceType.new()
        end
      end

      private def resolve_name(node, context)
        resolved = resolve_plain_name(node, context)
        ownership = node.ownership
        if ownership.nil?
          return resolved
        end
        # A value of a type parameter that is only read, as a key that `Hash#[]` looks up
        if ownership == :view && resolved.is_a?(::Roupe::TypeChecker::Types::Variable)
          return resolved.with(ownership: :view)
        end
        unless resolved.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
          error("`#{ownership}` takes a class: `#{ownership} #{resolved}`", node.location)
          return resolved
        end
        # The objects of the classes whose states the contracts read can be frozen
        if ownership == :frozen && ![[:Array].freeze, [:Hash].freeze, [:Set].freeze, [:String].freeze].freeze.include?(resolved.name)
          error("only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen #{resolved}`", node.location)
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
        # A type of the specifications, as `seq⟨T⟩`, which `extern` declares in lower case
        if !node.absolute && path.size == 1 && ::Roupe::Parser::SPEC_TYPES.include?(last)
          spec = @environment.declaration(path)
          if spec && spec.kind == :class
            return ::Roupe::TypeChecker::Types::ClassInstance.new(name: path, arguments: arguments)
          end
        end
        if last.match?(/\A[a-z_]/)
          name = resolve_alias(path, node.absolute, context.scopes)
          unless name
            error("cannot find the type `#{path.join("::".freeze)}`", node.location)
            return ::Roupe::TypeChecker::Types::Invalid.new()
          end
          check_visible(name, node.location, context.scopes)
          return ::Roupe::TypeChecker::Types::Alias.new(name: name, arguments: arguments)
        end
        name = @environment.resolve(path, node.absolute, context.scopes)
        declaration = name ? @environment.declaration(name) : nil
        unless name && declaration
          error("cannot find the type `#{path.join("::".freeze)}`", node.location)
          return ::Roupe::TypeChecker::Types::Invalid.new()
        end
        check_visible(name, node.location, context.scopes)
        if @environment.internal?(name) && !@environment.implementation_source?(node.location.source)
          error("`#{name.join("::".freeze)}` is internal to the implementation, and a specification cannot name it", node.location)
        end
        case declaration.kind
        when :interface
          ::Roupe::TypeChecker::Types::Interface.new(name: name, arguments: arguments)
        when :constant
          error("`#{name.join("::".freeze)}` is a constant, not a type", node.location)
          ::Roupe::TypeChecker::Types::Invalid.new()
        else
          ::Roupe::TypeChecker::Types::ClassInstance.new(name: name, arguments: arguments)
        end
      end

      def check_visible(name, location, scopes)
        unless visible?(name, scopes)
          error("`#{name.join("::".freeze)}` is private in `#{name.take(name.size - 1).join("::".freeze)}`", location)
        end
      end

      # A public method of a public class, or a public field of a public data, cannot have a private type
      private def check_public_signature(owner, member, types, location)
        if private_type?(owner)
          return
        end
        hidden = types.flat_map { |member_type| ::Roupe::TypeChecker::Types.names(member_type) }.select { |name| private_type?(name) }.uniq
        unless hidden.empty?
          error("the public #{member} has the private type #{hidden.map { |name| "`#{name.join("::".freeze)}`" }.join(", ".freeze)}", location)
        end
      end

      # The types in a method type
      private def method_types(method_type)
        parameters = method_type.parameters
        types = parameters.requireds + parameters.optionals + parameters.required_keywords.values + parameters.optional_keywords.values
        rest = parameters.rest
        keyword_rest = parameters.keyword_rest
        block = method_type.block
        types + (rest ? [rest].freeze : [].freeze) + (keyword_rest ? [keyword_rest].freeze : [].freeze) + (block ? [block.function].freeze : [].freeze) + [method_type.return_type].freeze + method_type.raises
      end

      # A type alias is looked up like a constant: in each namespace and then in its imports
      private def resolve_alias(path, absolute, scopes)
        if path.size > 1
          namespace = @environment.resolve(path.take(path.size - 1), absolute, scopes)
          name = namespace ? namespace + [path.fetch(-1)].freeze : nil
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

      # The type of what an instance variable of the type takes. One of `own T` takes a new object only, as a parameter
      # of `own T` does from another object: an object that is of the representation already, in another instance
      # variable or in a parameter, stays where it is, so that no two instance variables of `own` have the same object.
      def taking(subject, depth = ::Roupe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return subject
        end
        case subject
        when ::Roupe::TypeChecker::Types::Alias
          taking(expand(subject), depth - 1)
        when ::Roupe::TypeChecker::Types::Union
          ::Roupe::TypeChecker::Types.union(subject.types.map { |member| taking(member, depth - 1) })
        when ::Roupe::TypeChecker::Types::Refinement
          subject.with(base: taking(subject.base, depth - 1))
        when ::Roupe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| taking(member, depth - 1) })
        when ::Roupe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: taking(field.type, depth - 1)) })
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.ownership == :own ? subject.with(ownership: :unique) : subject
        else
          subject
        end
      end

      # The types of the aliases are resolved once the names are declared: the errors of their types are reported
      # here, whether a type reads them or not
      def resolve_aliases
        definitions = @aliases.values.freeze
        definitions.each do |definition|
          context = ::Roupe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: definition.type_parameters)
          @alias_types[definition.name] = resolve(definition.node.type, context)
        end
      end

      # The type of the alias, with its type arguments
      def expand(alias_type)
        if alias_type.name == ::Roupe::TypeChecker::Types::DIFFERENCE
          return difference(alias_type, [alias_type].freeze, ::Roupe::TypeChecker::Definitions::DEPTH).type
        end
        expand_alias(alias_type)
      end

      # The type of an alias that is not a difference
      private def expand_alias(alias_type)
        resolved = @alias_types[alias_type.name]
        definition = @aliases[alias_type.name]
        unless resolved && definition
          return ::Roupe::TypeChecker::Types::Invalid.new()
        end
        parameters = definition.type_parameters
        if parameters.empty?
          return resolved
        end
        mapping = ::Hash.new()
        index = 0
        while index < parameters.size

          mapping[parameters.fetch(index)] = alias_type.arguments[index] || ::Roupe::TypeChecker::Types::Unknown.new()
          index += 1
        end
        ::Roupe::TypeChecker::Types.substitute(resolved, mapping)
      end
    end
  end
end
