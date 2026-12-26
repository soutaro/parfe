# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # `T`, `out T`, `U < Comparable⟨U⟩`
    ::Parfe::TypeChecker::TypeParameter = ::Data.define(:name, :variance, :upper_bound); class ::Parfe::TypeChecker::TypeParameter; def initialize(name:, variance: nil, upper_bound: nil) = super(name: name, variance: variance, upper_bound: upper_bound)
    end

    # The parameters of a method
    ::Parfe::TypeChecker::Parameters = ::Data.define(:requireds, :optionals, :rest, :required_keywords, :optional_keywords, :keyword_rest); class ::Parfe::TypeChecker::Parameters; def initialize(requireds:, optionals:, rest: nil, required_keywords:, optional_keywords:, keyword_rest: nil) = super(requireds: requireds.freeze, optionals: optionals.freeze, rest: rest, required_keywords: required_keywords.freeze, optional_keywords: optional_keywords.freeze, keyword_rest: keyword_rest)







    end

    # The block of a method. `function` is nil when the method takes no block. `kept` are the objects that the block
    # does not change each time it is called, as `blk keeps self, xs` says, and `leaves` whether the method says what
    # holds where the block leaves it, as `blk leaves ensures φ`, so that the block keeps them where it leaves too.
    ::Parfe::TypeChecker::Block = ::Data.define(:function, :required, :escaping, :kept, :leaves); class ::Parfe::TypeChecker::Block; def initialize(function:, required:, escaping:, kept: [].freeze, leaves: false) = super(function: function, required: required, escaping: escaping, kept: kept.freeze, leaves: leaves)






    end

    # An object that the block of a method keeps: `self`, of the name `:self` and no index, a positional parameter, of
    # its index in the required and the optional parameters, or a keyword parameter, of its name and no index
    ::Parfe::TypeChecker::KeptObject = ::Data.define(:name, :index); class ::Parfe::TypeChecker::KeptObject; def initialize(name:, index: nil) = super(name: name, index: index)
    end

    ::Parfe::TypeChecker::MethodType = ::Data.define(:type_parameters, :parameters, :block, :return_type, :raises); class ::Parfe::TypeChecker::MethodType; def initialize(type_parameters:, parameters:, block: nil, return_type:, raises:) = super(type_parameters: type_parameters.freeze, parameters: parameters, block: block, return_type: return_type, raises: raises.freeze)












    end

    # A method of a class or a module. `overloads` has one type, and more only in `extern`, where `overload_nodes` are
    # their declarations, with their contracts. A method of `def` has the context of its types, where its contract is
    # read. The methods of `attr_reader` and `attr_writer` have their instance variable in `attribute`, and the readers
    # of the fields of `data` their fields.
    ::Parfe::TypeChecker::MethodDefinition = ::Data.define(:name, :owner, :singleton, :visibility, :overloads, :node, :type_context, :attribute, :overload_nodes); class ::Parfe::TypeChecker::MethodDefinition; def initialize(name:, owner:, singleton:, visibility:, overloads:, node: nil, type_context: nil, attribute: nil, overload_nodes: nil) = super(name: name, owner: owner.freeze, singleton: singleton, visibility: visibility, overloads: overloads.freeze, node: node, type_context: type_context, attribute: attribute, overload_nodes: overload_nodes.freeze)











      # The method of one of the overloads, with its declaration
      def overload(index)
        nodes = overload_nodes
        found = overloads[index]
        unless nodes && found
          return self
        end
        with(overloads: [found].freeze, node: nodes[index], overload_nodes: nil)
      end

      # Whether a call of the method changes nothing that was there before it, but the objects that it is given for good:
      # it has no `modifies`, and it is not `initialize`, which makes its object, or the writer of an attribute
      def unchanging?
        if attribute
          return !name.to_s.end_with?("=".freeze)
        end
        nodes = overload_nodes || [node].freeze
        (singleton || name != :initialize) && nodes.all? { |found| !found.nil? && found.contract.none? { |clause| clause.is_a?(::Parfe::AST::ModifiesNode) } }
      end

      # The method as it is declared, without its body
      def outline
        declared = node
        unless declared && declared.body
          return self
        end
        with(node: declared.with(body: ::Parfe::AST::ElidedNode.new(location: declared.location)))
      end
    end

    # `untracked` is of one that no contract reads, which the methods change without saying it in `modifies`
    ::Parfe::TypeChecker::InstanceVariable = ::Data.define(:name, :kind, :type, :untracked); class ::Parfe::TypeChecker::InstanceVariable; def initialize(name:, kind:, type:, untracked: false) = super(name: name, kind: kind, type: type, untracked: untracked)
    end

    # `model state :: T` with `model state = @state`: a name that the contracts read for the value of the instance
    # variable. `type` is nil without the declaration, and `variable` without the instance variable.
    ::Parfe::TypeChecker::Model = ::Data.define(:name, :type, :variable, :member, :location); class ::Parfe::TypeChecker::Model; def initialize(name:, type: nil, variable: nil, member: nil, location:) = super(name: name, type: type, variable: variable, member: member, location: location)






    end

    ::Parfe::TypeChecker::Mixin = ::Data.define(:kind, :type); class ::Parfe::TypeChecker::Mixin
    end

    # `type pair⟨A, B⟩ = [A, B]`, resolved when it is used.
    #
    # `scopes`, here and elsewhere, are the namespaces where a name is resolved (`Environment::Scope`s), from the
    # innermost, which is first. The last is of the top of a file, so they are never empty, and they do not change: an
    # inner namespace and an `import` make new ones.
    ::Parfe::TypeChecker::AliasDefinition = ::Data.define(:name, :type_parameters, :node, :scopes); class ::Parfe::TypeChecker::AliasDefinition; def initialize(name:, type_parameters:, node:, scopes:) = super(name: name.freeze, type_parameters: type_parameters.freeze, node: node, scopes: scopes.freeze)





    end

    # A measure, `measure signed(entry :: Entry) → Integer ≜ …`, with the scopes where its types and its term are written
    ::Parfe::TypeChecker::MeasureDefinition = ::Data.define(:name, :node, :scopes); class ::Parfe::TypeChecker::MeasureDefinition; def initialize(name:, node:, scopes:) = super(name: name.freeze, node: node, scopes: scopes.freeze)




    end

    # A lemma, `lemma total_append(s :: seq⟨Entry⟩, t :: seq⟨Entry⟩)`, with its proof where the implementation has one,
    # and the scopes where it is written
    ::Parfe::TypeChecker::LemmaDefinition = ::Data.define(:name, :node, :scopes); class ::Parfe::TypeChecker::LemmaDefinition; def initialize(name:, node:, scopes:) = super(name: name.freeze, node: node, scopes: scopes.freeze)




      # The lemma as it is stated, without its proof
      def outline
        node.body ? with(node: node.with(body: ::Parfe::AST::ElidedNode.new(location: node.location))) : self
      end
    end

    # The members of the first argument of a difference without those of the second, with the message of an error, and
    # whether the error is that the difference is a member of itself
    ::Parfe::TypeChecker::Split = ::Data.define(:type, :message, :cycle); class ::Parfe::TypeChecker::Split; def initialize(type:, message: nil, cycle:) = super(type: type, message: message.freeze, cycle: cycle)
    end

    # A constraint of a class, with the context of the types and the measures of its formula
    ::Parfe::TypeChecker::Constraint = ::Data.define(:node, :type_context); class ::Parfe::TypeChecker::Constraint
    end

    # An invariant of a class, with the context of the types and the measures of its formula
    ::Parfe::TypeChecker::Invariant = ::Data.define(:node, :type_context); class ::Parfe::TypeChecker::Invariant
    end

    # A declaration of `extern`, at `location`, that adds to the class or the module that the one at `first` declares
    ::Parfe::TypeChecker::Added = ::Data.define(:first, :location); class ::Parfe::TypeChecker::Added
    end

    # A field of a `data`, as it is declared, with its default value, a literal, and whether `new` takes it as an
    # optional keyword
    ::Parfe::TypeChecker::FieldDefinition = ::Data.define(:name, :type, :visibility, :default, :optional); class ::Parfe::TypeChecker::FieldDefinition; def initialize(name:, type:, visibility:, default: nil, optional: false) = super(name: name, type: type, visibility: visibility, default: default, optional: optional)






    end

    # A class, a module, a data, or an interface, collected from its declarations, which make a new value with what
    # each of them adds. A class with a `redefine` method `redefines`, and is not a subtype of its superclass, and a data
    # with `private new` has `private_new`, and is created only in its own methods. `fields` are those of a data, in
    # the order of its declaration. `mixer` is the type of the objects that mix a module in, `self :: T` of its body, as
    # `Definitions#check_self_types` leaves it: it has no alias, no `nil`, and no module whose `mixer` has the module.
    # A `model data` is a data whose `model_data` is its declaration, which has fields only, and no `new`.
    ::Parfe::TypeChecker::ClassDefinition = ::Data.define(:name, :kind, :type_parameters, :superclass, :mixins, :implements, :methods, :singleton_methods, :instance_variables, :redefines, :private_new, :invariants, :constraints, :models, :fields, :mixer, :model_data); class ::Parfe::TypeChecker::ClassDefinition; def initialize(name:, kind:, type_parameters: [].freeze, superclass: nil, mixins: [].freeze, implements: [].freeze, methods: {}.freeze, singleton_methods: {}.freeze, instance_variables: {}.freeze, redefines: false, private_new: false, invariants: [].freeze, constraints: [].freeze, models: {}.freeze, fields: [].freeze, mixer: nil, model_data: nil) = super(name: name.freeze, kind: kind, type_parameters: type_parameters.freeze, superclass: superclass, mixins: mixins.freeze, implements: implements.freeze, methods: methods.freeze, singleton_methods: singleton_methods.freeze, instance_variables: instance_variables.freeze, redefines: redefines, private_new: private_new, invariants: invariants.freeze, constraints: constraints.freeze, models: models.freeze, fields: fields.freeze, mixer: mixer, model_data: model_data)


















      # With a method of `def`, which is an overload of the method before it in `extern`
      def with_method(method, node)
        table = node.singleton ? singleton_methods : methods
        existing = table[method.name]
        existing_node = existing ? existing.node : nil
        added = method
        if existing && node.body.nil? && existing_node && existing_node.body.nil?
          nodes = existing.overload_nodes || [existing_node].freeze
          added = existing.with(overloads: existing.overloads + method.overloads, overload_nodes: nodes + [node].freeze)
        end
        entries = table.merge({ method.name => added }.freeze)
        node.singleton ? with(singleton_methods: entries) : with(methods: entries)
      end

      # With a method that the class does not write with `def`: a reader, a writer, and the methods of `data`
      def with_defined(method)
        with(methods: methods.merge({ method.name => method }.freeze))
      end

      def with_instance_variable(variable)
        with(instance_variables: instance_variables.merge({ variable.name => variable }.freeze))
      end

      def with_model(declared_model)
        with(models: models.merge({ declared_model.name => declared_model }.freeze))
      end

      # The instance type with its own type parameters
      def self_type
        ::Parfe::TypeChecker::Types::ClassInstance.new(name: name, arguments: type_parameters.map { |parameter| ::Parfe::TypeChecker::Types::Variable.new(name: parameter.name) })
      end

      # The class or the module whose instance variables and models the objects have too: the superclass of a class, and
      # `T` of a module that says `self :: T`, where `T` is one
      def source
        mixing = mixer
        superclass || (mixing.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? mixing : nil)
      end

      # The class as it is declared, with its methods without their bodies
      def outline
        with(
          methods: methods.transform_values { |method| method.outline },
          singleton_methods: singleton_methods.transform_values { |method| method.outline }
        )
      end
    end

    # What the checks compute of the declarations only, which is the same in every check that reads them, so the checks
    # of the tasks that a worker checks one after another compute it once: the ancestors of the classes, the classes
    # related to each class and those whose instance variables its objects can have, the classes whose objects a value
    # of a class can be, and the methods of the program that a call of a name can run on an object of a class. The
    # definitions of the declarations only, which a worker has, keep their own, with the methods without their bodies.
    ::Parfe::TypeChecker::Memos = ::Data.define(:ancestors, :supertypes, :related, :field_classes, :dispatched, :dispatching); class ::Parfe::TypeChecker::Memos







      # Memos that have nothing
      def self.empty
        ::Parfe::TypeChecker::Memos.new(
          ancestors: ::Parfe::Shared::Table.new(),
          supertypes: ::Parfe::Shared::Table.new(),
          related: ::Parfe::Shared::Table.new(),
          field_classes: ::Parfe::Shared::Table.new(),
          dispatched: ::Parfe::Shared::Table.new(),
          dispatching: ::Parfe::Shared::Table.new()
        )
      end
    end

    # The tables of the definitions, by the absolute paths of the names: what the declarations declare, the types of
    # the type aliases, which are resolved once the names are declared, and the names of the classes that each class is
    # a subtype of, and that are subtypes of it, which the differences read once the classes are known. The definitions
    # that `Definitions#fresh` and `Definitions#outline` make have them too.
    ::Parfe::TypeChecker::Tables = ::Data.define(:classes, :aliases, :measures, :lemmas, :constants, :private_types, :alias_types, :supertype_names, :subtype_names, :memos); class ::Parfe::TypeChecker::Tables











      # Tables that have nothing
      def self.empty
        ::Parfe::TypeChecker::Tables.new(
          classes: ::Parfe::Shared::Table.new(),
          aliases: ::Parfe::Shared::Table.new(),
          measures: ::Parfe::Shared::Table.new(),
          lemmas: ::Parfe::Shared::Table.new(),
          constants: ::Parfe::Shared::Table.new(),
          private_types: ::Parfe::Shared::Table.new(),
          alias_types: ::Parfe::Shared::Table.new(),
          supertype_names: ::Parfe::Shared::Table.new(),
          subtype_names: ::Parfe::Shared::Table.new(),
          memos: ::Parfe::TypeChecker::Memos.empty
        )
      end
    end

    # The classes, the modules, the interfaces, and the type aliases of a program, from all its files
    class Definitions


















      # How deep the types of the aliases and the ancestors of the classes are read
      DEPTH = 1000

      # `linkage` has the methods of the implementations for their declarations in the specifications
      def self.build(environment, programs, linkage = ::Parfe::Linker::Linkage.new())
        definitions = declarations(environment, programs, linkage)
        definitions.check_models
        definitions.find_self_givers
        definitions
      end

      # The definitions with what the declarations say, before the implementations are read with them: the instance
      # variables of the models, and the classes whose methods give `self`
      def self.declarations(environment, programs, linkage = ::Parfe::Linker::Linkage.new())
        definitions = ::Parfe::TypeChecker::Definitions.new(environment, linkage, ::Parfe::TypeChecker::Tables.empty, [].freeze, false)
        programs.each { |program| definitions.declare(program.statements, [].freeze, definitions.top_scopes) }
        definitions.resolve_aliases
        programs.each { |program| definitions.define(program.statements, definitions.top_scopes) }
        definitions.check_differences
        definitions.check_self_types
        definitions
      end

      # The definitions of the tables, with no error reported. `self_givers` are the classes and the modules whose
      # methods give `self` to another object, which is read from the bodies of the methods when the declarations are
      # all read, and `differences_checked` is whether the differences of the declarations are checked, after which
      # the differences are checked where they are resolved.
      def initialize(environment, linkage, tables, self_givers, differences_checked); self_givers.freeze
        @environment = environment
        @linkage = linkage
        @classes = tables.classes
        @aliases = tables.aliases
        @measures = tables.measures
        @lemmas = tables.lemmas
        @constants = tables.constants
        @private_types = tables.private_types
        @self_givers = (self_givers).freeze
        @alias_types = tables.alias_types
        @diagnostics = ::Parfe::Shared::Log.new()
        # The differences of the declarations with their locations, which are checked once the classes are known
        @differences = ::Parfe::Shared::Log.new()
        # The modules with `self :: T`, with the locations of the types, which are checked once the classes are known
        @self_types = ::Parfe::Shared::Log.new()
        @supertype_names = tables.supertype_names
        @subtype_names = tables.subtype_names
        @memos = tables.memos
        @differences_checked = differences_checked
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

      attr_reader :environment, :diagnostics, :self_givers, :memos

      # The type of the constant at the absolute path
      def constant(path)
        @constants[path]
      end

      # The classes of `extern` that have models: their objects have states, which the models read
      def observed_classes
        modeled = @classes.values.select do |definition|
          declaration = definition.models.empty? ? nil : @environment.declaration(definition.name)
          declaration ? declaration.extern : false
        end
        (modeled.map { |definition| definition.name }).freeze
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
        path = called_path(name, scopes)
        path ? @measures[path] : nil
      end

      # The type that a call in a formula writes a value of, as `subst` of `subst(types, 1)`, where its name is that of a
      # `model data`, which is looked up as a measure is
      def written_type(node, scopes)
        if node.receiver
          return nil
        end
        path = called_path(node.name, scopes)
        path && model_data?(path) ? ::Parfe::AST::Types::Name.new(path: [node.name].freeze, absolute: false, arguments: [].freeze, ownership: nil, location: node.name_location) : nil
      end

      # The path of the `model data` that the type names, or nil of another type
      def model_data_path(node, scopes)
        path = resolve_erased(node.path, node.absolute, scopes)
        path && model_data?(path) ? (path).freeze : (nil).freeze
      end

      # The path of the measure or of the `model data` of the name, whichever is nearer
      private def called_path(name, scopes)
        scopes.each do |scope|
          path = (scope.namespace + [name].freeze).freeze
          if @measures.key?(path) || model_data?(path)
            return (path).freeze
          end
          imported = scope.imports[name]
          if imported && (@measures.key?(imported) || model_data?(imported))
            return (imported).freeze
          end
        end
        (nil).freeze
      end

      # Whether the path is of a `model data`, whose values only the specifications have
      def model_data?(path)
        definition = @classes[path]
        definition ? !definition.model_data.nil? : false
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
        ([::Parfe::Environment::Scope.new(namespace: [].freeze, imports: {}.freeze)].freeze).freeze
      end

      def error(message, location); message.freeze
        @diagnostics << ::Parfe::Diagnostic.new(message: message, location: location)
      end

      # The tables of the definitions
      private def tables
        ::Parfe::TypeChecker::Tables.new(
          classes: @classes, aliases: @aliases, measures: @measures, lemmas: @lemmas, constants: @constants, private_types: @private_types,
          alias_types: @alias_types, supertype_names: @supertype_names, subtype_names: @subtype_names, memos: @memos
        )
      end

      # The definitions of the same declarations with no error reported: they report the errors of the types that are
      # read with them, those that are reported here too. So what a check that begins with them finds is what it finds
      # whatever was checked before it.
      def fresh
        ::Parfe::TypeChecker::Definitions.new(@environment, @linkage, tables, @self_givers, @differences_checked)
      end

      # The classes and the modules whose methods give `self` are read from the bodies of the methods, once the
      # declarations are all read
      def find_self_givers

        @self_givers = (::Parfe::TypeChecker::SelfGivers.new(self).classes).freeze
      end

      # The definitions of the declarations only, with no error reported: the methods are without their bodies and the
      # lemmas without their proofs, with no links to them, and what is read from the bodies where the declarations are
      # read, the classes whose methods give `self`, is as it was read. The check of a body or of a proof reads them and
      # the code that it checks, so what it finds is the same whatever the other bodies and proofs are.
      def outline
        classes = ::Parfe::Shared::Table.new()
        @classes.values.each { |definition| classes[definition.name] = definition.outline }
        lemmas = ::Parfe::Shared::Table.new()
        @lemmas.values.each { |lemma_definition| lemmas[lemma_definition.name] = lemma_definition.outline }
        ::Parfe::TypeChecker::Definitions.new(@environment, ::Parfe::Linker::Linkage.new(), tables.with(classes: classes, lemmas: lemmas, memos: ::Parfe::TypeChecker::Memos.empty), @self_givers, @differences_checked)
      end

      # All that the definitions have of the declarations, for a digest of them: not the links, which the definitions
      # of the declarations only do not have, and not what is found when they are read, as the errors, the types of the
      # aliases, which are of the declarations, the modules whose `self ::` is checked, as their classes have the types,
      # the ancestors of the classes that the differences read, and the memos of the checks
      def contents
        [@environment, @classes, @aliases, @measures, @lemmas, @constants, @private_types, @self_givers].freeze
      end

      # --- The first pass: the names and the type parameters

      # The statements in a body make smaller ones, and those of a class or a module smaller ones after them: the
      # declarations that the statements nest are declared, and those in their bodies
      def declare(statements, namespace, scopes); scopes.freeze

        current = scopes
        statements.body.each do |statement|
          case statement
          when ::Parfe::AST::ImportNode
            current = with_import(statement, current)
          when ::Parfe::AST::ClassNode
            name = (namespace + [statement.name].freeze).freeze
            parameters = added_to(name, statement.name_location, statement.body) ? ([].freeze) : statement.type_parameters
            declare_class(name, :class, statement.visibility, parameters, statement.body, current)
          when ::Parfe::AST::ModuleNode
            name = (namespace + [statement.name].freeze).freeze
            parameters = added_to(name, statement.name_location, statement.body) ? ([].freeze) : statement.type_parameters
            declare_class(name, :module, statement.visibility, parameters, statement.body, current)
          when ::Parfe::AST::DataNode
            declare_class(namespace + [statement.name].freeze, :data, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Parfe::AST::InterfaceNode
            declare_class(namespace + [statement.name].freeze, :interface, statement.visibility, statement.type_parameters, statement.body, current)
          when ::Parfe::AST::TypeAliasNode
            name = (namespace + [statement.name].freeze).freeze
            if ::Parfe::Parser::SPEC_TYPES.include?(statement.name.to_s)
              error("`#{statement.name}` is a type of the specifications, and a type alias has another name", statement.location)
            end
            if erased?(name)
              error("`#{name.join("::".freeze)}` is already declared", statement.location)
              next
            end
            if statement.visibility != :public
              @private_types[name] = true
            end
            @aliases[name] = ::Parfe::TypeChecker::AliasDefinition.new(
              name: name, type_parameters: statement.type_parameters.map { |parameter| parameter.name }, node: statement, scopes: current
            )
          when ::Parfe::AST::ModelDataNode
            name = (namespace + [statement.name].freeze).freeze
            if ::Parfe::Parser::SPEC_TYPES.include?(statement.name.to_s)
              error("`#{statement.name}` is a type of the specifications, and a `model data` has another name", statement.name_location)
            end
            if erased?(name)
              error("`#{name.join("::".freeze)}` is already declared", statement.name_location)
            else
              @classes[name] = ::Parfe::TypeChecker::ClassDefinition.new(
                name: name, kind: :data, model_data: statement,
                type_parameters: statement.type_parameters.map { |parameter| ::Parfe::TypeChecker::TypeParameter.new(name: parameter.name, variance: parameter.variance, upper_bound: nil) }
              )
            end
          when ::Parfe::AST::MeasureNode
            name = (namespace + [statement.name].freeze).freeze
            if erased?(name)
              error("`#{name.join("::".freeze)}` is already declared", statement.name_location)
            else
              @measures[name] = ::Parfe::TypeChecker::MeasureDefinition.new(name: name, node: statement, scopes: current)
            end
          when ::Parfe::AST::LemmaNode
            # The lemma of a specification is the one with the proof of the implementation, which is not declared again
            name = (namespace + [statement.name].freeze).freeze
            link = @linkage.links[name]
            unless link && link.linked.equal?(statement)
              if erased?(name)
                error("`#{name.join("::".freeze)}` is already declared", statement.name_location)
              else
                implementation = link ? link.linked : nil
                node = implementation.is_a?(::Parfe::AST::LemmaNode) ? implementation : statement
                @lemmas[name] = ::Parfe::TypeChecker::LemmaDefinition.new(name: name, node: node, scopes: current)
              end
            end
          when ::Parfe::AST::ExternNode
            declare(statement.statements, namespace, current)
          end
        end
      end

      # Whether a type alias, a `model data`, a measure, or a lemma is declared at the path: the names that the Ruby does
      # not have
      private def erased?(name)
        @aliases.key?(name) || @measures.key?(name) || @lemmas.key?(name) || model_data?(name)
      end

      private def declare_class(name, kind, visibility, parameters, body, scopes); name.freeze; scopes.freeze

        definition = @classes[name] || ::Parfe::TypeChecker::ClassDefinition.new(name: name, kind: kind)
        if visibility != :public
          @private_types[name] = true
        end
        if definition.type_parameters.empty? && !parameters.empty?
          # The bounds are resolved in the second pass, when every name is known
          definition = definition.with(
            type_parameters: parameters.map { |parameter| ::Parfe::TypeChecker::TypeParameter.new(name: parameter.name, variance: parameter.variance, upper_bound: nil) }
          )
        end
        @classes[name] = definition
        declare(body, name, inner_scopes(name, scopes))
      end

      def inner_scopes(name, scopes)
        ([::Parfe::Environment::Scope.new(namespace: name.dup, imports: {}.freeze)].freeze + scopes).freeze
      end

      # `import A::B` adds `B` to the innermost scope. A type alias, a `model data`, a measure, or a lemma can be
      # declared after the `import` is read, in a later file, so the environment says that there is one of the path
      def with_import(node, scopes); scopes.freeze
        names, absolute = constant_names(node.namespace)
        base = @environment.resolve(names, absolute, scopes)
        unless base
          return (scopes).freeze
        end
        imports = scopes.fetch(0).imports.dup
        node.names.each do |imported|
          path = (base + [imported.name].freeze).freeze
          if @environment.declaration(path) || @environment.erased?(path)
            imports[imported.alias_name || imported.name] = path
          end
        end
        ([scopes.fetch(0).with(imports: imports)].freeze + scopes.drop(1)).freeze
      end

      # The names of `A::B` and whether it starts with `::`
      def constant_names(node)
        names = ::Array.new()
        current = node
        while current.is_a?(::Parfe::AST::ConstantPathNode)

          names.unshift(current.name)
          current = current.parent
        end
        if current.is_a?(::Parfe::AST::ConstantReadNode)
          names.unshift(current.name)
          return [names.freeze, false].freeze
        end
        [names.freeze, true].freeze
      end

      # --- The second pass: the members

      # The statements make smaller ones, as in the first pass: a class and a data the bodies of their
      # members, which make the namespace of their members, which make the members
      def define(statements, scopes); scopes.freeze

        current = scopes
        statements.body.each do |statement|
          case statement
          when ::Parfe::AST::ImportNode
            current = with_import(statement, current)
          when ::Parfe::AST::ClassNode
            define_class(statement, current)
          when ::Parfe::AST::ModuleNode
            define_module(statement, current)
          when ::Parfe::AST::DataNode
            define_data(statement, current)
          when ::Parfe::AST::ModelDataNode
            define_model_data(statement, current)
          when ::Parfe::AST::InterfaceNode
            define_namespace(statement.name, statement.type_parameters, statement.body, current, nil)
          when ::Parfe::AST::ExternNode
            define(statement.statements, current)
          when ::Parfe::AST::ConstantWriteNode
            @constants[(current.fetch(0).namespace + [statement.name].freeze).freeze] = constant_type(statement, current)
          when ::Parfe::AST::ConstantDeclarationNode
            @constants[(current.fetch(0).namespace + [statement.name].freeze).freeze] = resolve_code(statement.type, ::Parfe::TypeChecker::TypeContext.new(scopes: current, variables: [].freeze))
          end
        end
      end

      private def define_class(node, scopes); scopes.freeze

        name = (scopes.fetch(0).namespace + [node.name].freeze).freeze
        definition = @classes.fetch(name)
        first = added_to(name, node.name_location, node.body)
        # The superclass of a class of `extern` is written where it is declared first, which the environment reports
        superclass = first ? nil : node.superclass
        if superclass
          # The type parameters of the class are seen in the superclass, but not the names in the class
          context = ::Parfe::TypeChecker::TypeContext.new(scopes: scopes, variables: definition.type_parameters.map { |parameter| parameter.name })
          resolved = resolve(superclass, context)
          inherited = resolved.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? @classes[resolved.name] : nil
          if inherited && inherited.kind == :data
            # Two values of a `data` with the same fields are the same value, which they are not with what a class adds
            error("`#{resolved}` is a `#{inherited.model_data ? "model data".freeze : "data".freeze}`, and a class does not inherit from one", superclass.location)
          elsif resolved.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
            @classes[name] = definition.with(superclass: resolved)
          else
            error("the superclass must be a class: `#{resolved}`", superclass.location)
          end
        end
        define_namespace(node.name, node.type_parameters, node.body, scopes, first ? ::Parfe::TypeChecker::Added.new(first: first, location: node.name_location) : nil)
      end

      private def define_module(node, scopes); scopes.freeze

        name = (scopes.fetch(0).namespace + [node.name].freeze).freeze
        first = added_to(name, node.name_location, node.body)
        define_namespace(node.name, node.type_parameters, node.body, scopes, first ? ::Parfe::TypeChecker::Added.new(first: first, location: node.name_location) : nil)
      end

      # Where the class or the module of `extern` at the path is declared first, with its members, when the declaration
      # at the location, of the body, is another one with members, which adds its methods to it
      private def added_to(name, location, body); name.freeze
        declaration = @environment.declaration(name)
        unless declaration && declaration.extern && declaration.definition && declaration.location != location
          return nil
        end
        body.body.any? { |statement| !::Parfe::Environment.nested?(statement) } ? declaration.location : nil
      end

      private def define_namespace(name, parameters, body, scopes, added); scopes.freeze

        path = (scopes.fetch(0).namespace + [name].freeze).freeze
        inner = inner_scopes(path, scopes)
        if added
          check_added_parameters(path, parameters, added)
        else
          define_bounds(path, parameters, inner)
        end
        define_members(path, body, inner, added)
      end

      # A declaration of `extern` that adds to a class writes the type parameters of the class as its first declaration
      # has them, whose bounds are written there
      private def check_added_parameters(name, parameters, added); name.freeze
        declared = @classes.fetch(name).type_parameters
        same = declared.size == parameters.size
        index = 0
        while same && index < parameters.size

          parameter = parameters.fetch(index)
          known = declared.fetch(index)
          same = parameter.name == known.name && parameter.variance == known.variance && parameter.upper_bound.nil?
          index += 1
        end
        unless same
          names = declared.map { |parameter| parameter.variance ? "#{parameter.variance} #{parameter.name}" : parameter.name.to_s }
          expected = names.empty? ? "without type parameters".freeze : "as `#{name.join("::".freeze)}⟨#{names.join(", ".freeze)}⟩`"
          error("`#{name.join("::".freeze)}` is declared #{expected} at #{added.first}, and what adds to it writes the same", added.location)
        end
      end

      # The bounds of the type parameters, which can refer to any name
      private def define_bounds(name, parameters, scopes); name.freeze; scopes.freeze
        if parameters.empty?
          return
        end
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: scopes, variables: parameters.map { |parameter| parameter.name })
        bounded = type_parameters(parameters, context)
        @classes[name] = @classes.fetch(name).with(type_parameters: bounded)
      end

      # The type parameters with their upper bounds, which can refer to the parameters. A parameter whose bound is the
      # parameter itself, through the bounds of the others, has no bound.
      private def type_parameters(nodes, context)
        bounds = ::Hash.new()
        nodes.each do |node|
          bound = node.upper_bound
          if bound
            bounds[node.name] = resolve_code(bound, context)
          end
        end
        # A name is reached once after it is seen, and the parameter itself twice, and only the names of the parameters
        # have bounds that reach others
        limit = 2 * nodes.size + 2
        nodes.map do |node|
          reached = [node.name].freeze
          seen = ::Array.new()
          circular = false
          round = 0
          while !reached.empty? && round < limit

            nexts = reached.flat_map do |name|
              bound = bounds[name]
              bound ? bound_variables(bound) : ::Array.new()
            end
            circular ||= nexts.include?(node.name)
            reached = nexts.reject { |name| seen.include?(name) }.freeze
            seen.concat(reached)
            round += 1
          end
          if circular
            error("the upper bound of `#{node.name}` is `#{node.name}` itself", node.location)
          end
          ::Parfe::TypeChecker::TypeParameter.new(name: node.name, variance: node.variance, upper_bound: circular ? nil : bounds[node.name])
        end
      end

      # The type variables that a value of the type can be a value of: the type itself, and the members of a union
      private def bound_variables(subject, depth = ::Parfe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return ::Array.new()
        end
        case subject
        when ::Parfe::TypeChecker::Types::Variable
          [subject.name].freeze.dup
        when ::Parfe::TypeChecker::Types::Union
          subject.types.flat_map { |member| bound_variables(member, depth - 1) }
        when ::Parfe::TypeChecker::Types::Alias
          bound_variables(expand(subject), depth - 1)
        when ::Parfe::TypeChecker::Types::Refinement
          bound_variables(subject.base, depth - 1)
        else
          ::Array.new()
        end
      end

      private def define_data(node, scopes); scopes.freeze

        name = (scopes.fetch(0).namespace + [node.name].freeze).freeze
        @classes[name] = @classes.fetch(name).with(
          superclass: ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Data].freeze, arguments: [].freeze), private_new: node.new_visibility == :private
        )
        inner = inner_scopes(name, scopes)
        define_bounds(name, node.type_parameters, inner)
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: inner, variables: @classes.fetch(name).type_parameters.map { |parameter| parameter.name })
        required_keywords = ::Hash.new()
        optional_keywords = ::Hash.new()
        fields = ::Array.new()
        node.fields.each do |field|
          field_type = resolve_code(field.type, context)
          specified = specified_type(field_type, true)
          if specified
            error(
              "the values of `#{specified.join("::".freeze)}` are of the specifications, and the field `#{field.name}` of a `data` is a value of the code: " \
              "a `model data`, as `model data #{node.name.to_s.downcase}(…)`, has such a field",
              field.type.location
            )
          end
          if field.visibility == :public
            check_public_signature(name, "field `#{field.name}`", [field_type].freeze, field.location)
          end
          reader = method_with_type(field.name, name, false, field.visibility, simple_method([].freeze, field_type))
          @classes[name] = @classes.fetch(name).with_defined(reader.with(attribute: field.name))
          # A field of a type that has nil as it is written is nil where `new` does not give it, as the Ruby has it. One
          # of an alias of such a type is given, as the Ruby, which does not read the alias, needs it.
          optional = !field.value.nil? || ::Parfe::AST::Types.nilable?(field.type)
          fields << ::Parfe::TypeChecker::FieldDefinition.new(name: field.name, type: field_type, visibility: field.visibility, default: field.value, optional: optional)
          if optional
            optional_keywords[field.name] = field_type
          else
            required_keywords[field.name] = field_type
          end
        end
        # `new Point(x: 1, y: 2)` calls `initialize` with keywords only
        parameters = ::Parfe::TypeChecker::Parameters.new(
          requireds: [].freeze, optionals: [].freeze, rest: nil, required_keywords: required_keywords, optional_keywords: optional_keywords, keyword_rest: nil
        )
        constructor = ::Parfe::TypeChecker::MethodType.new(type_parameters: [].freeze, parameters: parameters, block: nil, return_type: ::Parfe::TypeChecker::Types::Void.new(), raises: [].freeze)
        with_parameters = parameters.with(required_keywords: {}.freeze, optional_keywords: required_keywords.merge(optional_keywords))
        with_type = constructor.with(parameters: with_parameters, return_type: ::Parfe::TypeChecker::Types::SelfType.new())
        definition = @classes.fetch(name).with_defined(method_with_type(:initialize, name, false, :public, constructor))
        @classes[name] = definition.with(fields: definition.fields + fields).with_defined(method_with_type(:with, name, false, :public, with_type))
        define_members(name, node.body, inner, nil)
      end

      # A `model data` has its fields, which the formulas read, and no methods: the code does not have its values
      private def define_model_data(node, scopes); scopes.freeze
        name = (scopes.fetch(0).namespace + [node.name].freeze).freeze
        declared = @classes[name]
        # Another declaration of the name is an error
        unless declared && node.equal?(declared.model_data)
          return
        end
        define_bounds(name, node.type_parameters, scopes)
        context = ::Parfe::TypeChecker::TypeContext.new(scopes: scopes, variables: node.type_parameters.map { |parameter| parameter.name })
        node.fields.each do |field|
          definition = @classes.fetch(name)
          if definition.methods.key?(field.name)
            error("the field `#{field.name}` is already declared", field.location)
            next
          end
          field_type = resolve(field.type, context)
          reader = method_with_type(field.name, name, false, :public, simple_method([].freeze, field_type)).with(attribute: field.name)
          added = ::Parfe::TypeChecker::FieldDefinition.new(name: field.name, type: field_type, visibility: :public)
          @classes[name] = definition.with(fields: definition.fields + [added].freeze).with_defined(reader)
        end
      end

      # The methods, the instance variables, and the other members in the body of a class or a module
      private def define_members(name, body, scopes, added); name.freeze; scopes.freeze

        current = scopes
        variables = @classes.fetch(name).type_parameters.map { |parameter| parameter.name }.freeze
        attributes = ::Array.new()
        # The class as the declarations before this one make it
        before = @classes.fetch(name)
        body.body.each do |statement|
          context = ::Parfe::TypeChecker::TypeContext.new(scopes: current, variables: variables)
          if added && !addition?(statement)
            error("`#{name.join("::".freeze)}` is declared at #{added.first}, and an `extern` adds only methods to it", statement.location)
            next
          end
          case statement
          when ::Parfe::AST::ImportNode
            current = with_import(statement, current)
          when ::Parfe::AST::DefNode
            # A method of an implementation is declared in its specification, where its types are read
            link = @linkage.links[::Parfe::Linker::Names.path_of(name, statement)]
            if link && link.linked.equal?(statement)
              next
            end
            declared = added ? (statement.singleton ? before.singleton_methods : before.methods)[statement.name] : nil
            if declared
              # What the class says of a method is where the class is declared, and not in what adds to it
              declared_node = declared.node
              place = declared_node ? " at #{declared_node.name_location}" : "".freeze
              error("`#{name.join("::".freeze)}#{statement.singleton ? ".".freeze : "#".freeze}#{statement.name}` is already declared#{place}", statement.name_location)
              next
            end
            method = method_definition(statement, name, context)
            if statement.modifier == :redefine
              @classes[name] = @classes.fetch(name).with(redefines: true)
            end
            implementation = link ? link.linked : nil
            if implementation.is_a?(::Parfe::AST::DefNode)
              @classes[name] = @classes.fetch(name).with_method(method.with(node: implementation), implementation)
            else
              @classes[name] = @classes.fetch(name).with_method(method, statement)
            end
          when ::Parfe::AST::InstanceVariableDeclarationNode
            variable = ::Parfe::TypeChecker::InstanceVariable.new(name: statement.name, kind: statement.kind, type: resolve_code(statement.type, context), untracked: statement.untracked)
            @classes[name] = @classes.fetch(name).with_instance_variable(variable)
          when ::Parfe::AST::InvariantNode
            definition = @classes.fetch(name)
            @classes[name] = definition.with(invariants: definition.invariants + [::Parfe::TypeChecker::Invariant.new(node: statement, type_context: context)].freeze)
          when ::Parfe::AST::ConstraintNode
            definition = @classes.fetch(name)
            @classes[name] = definition.with(constraints: definition.constraints + [::Parfe::TypeChecker::Constraint.new(node: statement, type_context: context)].freeze)
          when ::Parfe::AST::ModelNode
            definition = @classes.fetch(name)
            existing = definition.models[statement.name]
            if existing && existing.type
              error("the model `#{statement.name}` is already declared", statement.name_location)
            else
              declared = resolve(statement.type, context)
              declared_model =
                if existing
                  existing.with(type: declared, location: statement.name_location)
                else
                  ::Parfe::TypeChecker::Model.new(name: statement.name, type: declared, location: statement.name_location)
                end
              @classes[name] = definition.with_model(declared_model)
            end
          when ::Parfe::AST::ModelValueNode
            definition = @classes.fetch(name)
            existing = definition.models[statement.name]
            # The specification says what each model changes: two models of one value would change together, where a
            # method says `modifies` of one. `@values` and `@values->keys` are the entries and the keys of a `Hash`.
            other = definition.models.values.find do |known|
              known.name != statement.name && known.variable == statement.variable && known.member == statement.member
            end
            if other
              part = statement.member ? "#{statement.variable}->#{statement.member}" : statement.variable.to_s
              error("`#{part}` is the model `#{other.name}`, and is not another model", statement.variable_location)
            end
            if existing && existing.variable
              error("the model `#{statement.name}` already has its instance variable", statement.name_location)
            else
              declared_model =
                if existing
                  existing.with(variable: statement.variable, member: statement.member)
                else
                  ::Parfe::TypeChecker::Model.new(name: statement.name, variable: statement.variable, member: statement.member, location: statement.name_location)
                end
              @classes[name] = definition.with_model(declared_model)
            end
          when ::Parfe::AST::MixNode
            mixed = resolve(statement.type, context)
            if mixed.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
              definition = @classes.fetch(name)
              @classes[name] = definition.with(mixins: definition.mixins + [::Parfe::TypeChecker::Mixin.new(kind: statement.kind, type: mixed)].freeze)
            else
              error("only a module can be mixed: `#{mixed}`", statement.type.location)
            end
          when ::Parfe::AST::SelfTypeNode
            definition = @classes.fetch(name)
            # The checker reports one that is not in a module
            if definition.kind == :module && definition.mixer
              error("`self ::` is already written of `#{name.join("::".freeze)}`", statement.location)
            elsif definition.kind == :module
              @classes[name] = definition.with(mixer: resolve_code(statement.type, context))
              @self_types << [name, statement.type.location].freeze
            end
          when ::Parfe::AST::ImplementsNode
            implemented = resolve(statement.type, context)
            if implemented.is_a?(::Parfe::TypeChecker::Types::Interface)
              definition = @classes.fetch(name)
              @classes[name] = definition.with(implements: definition.implements + [implemented].freeze)
            else
              error("only an interface can be implemented: `#{implemented}`", statement.type.location)
            end
          when ::Parfe::AST::ConstantWriteNode
            @constants[(name + [statement.name].freeze).freeze] = constant_type(statement, current)
          when ::Parfe::AST::ConstantDeclarationNode
            @constants[(name + [statement.name].freeze).freeze] = resolve_code(statement.type, context)
          when ::Parfe::AST::CallNode
            if statement.receiver.nil? && [:attr_reader, :attr_writer, :attr_accessor].freeze.include?(statement.name)
              attributes << statement
            end
          when ::Parfe::AST::ClassNode
            define_class(statement, current)
          when ::Parfe::AST::ModuleNode
            define_module(statement, current)
          when ::Parfe::AST::InterfaceNode
            define_namespace(statement.name, statement.type_parameters, statement.body, current, nil)
          when ::Parfe::AST::DataNode
            define_data(statement, current)
          when ::Parfe::AST::ModelDataNode
            define_model_data(statement, current)
          end
        end
        # The attributes are typed by the instance variables, which can be declared after them
        attributes.each { |call| define_attributes(name, call) }
      end

      # What a declaration of `extern` adds to a class that another one declares: methods, and what a body nests
      private def addition?(statement)
        statement.is_a?(::Parfe::AST::DefNode) || statement.is_a?(::Parfe::AST::ConstantDeclarationNode) || ::Parfe::Environment.nested?(statement)
      end

      # The differences, which read the ancestors of the classes, are checked once the classes are known, with the names
      # of the classes that each class is a subtype of
      def check_differences

        names = @classes.keys.freeze
        names.each { |name| @supertype_names[name] = collect_supertype_names(name, ::Parfe::TypeChecker::Definitions::DEPTH).freeze }
        below = ::Hash.new()
        names.each do |name|
          @supertype_names.fetch(name).each do |supertype|
            found = below[supertype]
            below[supertype] = found ? (found + [name].freeze).freeze : [name].freeze
          end
        end
        below.each { |name, found| @subtype_names[name] = found }
        @differences_checked = true
        @differences.truncate(0).each { |difference, location| check_difference(difference, location) }
      end

      # The types of the objects that mix the modules in, which read the aliases and the differences, are checked once
      # the classes are known: they are classes, modules, and interfaces, and none is of the module itself. A module
      # whose type is an error has none.
      def check_self_types
        declared = @self_types.truncate(0)
        declared.each do |name, location|
          definition = @classes.fetch(name)
          mixer = definition.mixer
          found = mixer ? members(mixer).freeze : ([].freeze)
          other = found.find do |member|
            !(member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && member.ownership.nil?) && !member.is_a?(::Parfe::TypeChecker::Types::Interface) && !member.is_a?(::Parfe::TypeChecker::Types::Invalid)
          end
          if other
            error("`self ::` takes the classes, the modules, and the interfaces of the objects that mix the module in, not `#{other}`", location)
          end
          read = !other && found.none? { |member| member.is_a?(::Parfe::TypeChecker::Types::Invalid) }
          @classes[name] = definition.with(mixer: read ? ::Parfe::TypeChecker::Types.union(found) : nil)
        end
        circular = declared.select { |name, _location| mixes_itself?(name) }
        circular.each do |name, location|
          error("the objects that mix `#{name.join("::".freeze)}` in are of `#{name.join("::".freeze)}` itself", location)
          @classes[name] = @classes.fetch(name).with(mixer: nil)
        end
      end

      # Whether the module is one of the modules of the type of its `self ::`, through theirs too
      private def mixes_itself?(name); name.freeze
        reached = [name].freeze
        seen = ::Array.new()
        # Each round but the last reaches another module
        rounds = @classes.size
        while !reached.empty? && rounds > 0

          rounds -= 1
          nexts = reached.flat_map do |path|
            definition = @classes[path]
            mixer = definition ? definition.mixer : nil
            mixer ? members(mixer).filter_map { |member| member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) ? member.name : nil } : ::Array.new()
          end
          if nexts.include?(name)
            return true
          end
          reached = nexts.uniq.reject { |path| seen.include?(path) }.freeze
          seen.concat(reached)
        end
        false
      end

      private def check_difference(difference, location)
        message = difference(difference, [difference].freeze, ::Parfe::TypeChecker::Definitions::DEPTH).message
        if message
          error(message, location)
        end
      end

      # The names of the classes and the modules that a class is a subtype of, as `Subtyping#supertypes` has them: a
      # class with a `redefine` method is not a subtype of its superclass, but it is an `Object`
      def supertype_names(name)
        @supertype_names[name] || collect_supertype_names(name, ::Parfe::TypeChecker::Definitions::DEPTH)
      end

      # Whether no value of the `data` is of the module: no class inherits a `data`, so its values are of the modules that it
      # has. It is not said of a module that no class mixes in yet, which has no objects at all: its methods would be
      # proved whatever they do.
      def apart?(data_name, module_name)
        data_definition = @classes[data_name]
        module_definition = @classes[module_name]
        unless data_definition && module_definition && data_definition.kind == :data && module_definition.kind == :module
          return false
        end
        below = @subtype_names[module_name] || ([].freeze)
        !below.include?(data_name) && below.any? do |name|
          definition = @classes[name]
          definition ? definition.kind == :class || definition.kind == :data : false
        end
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
        names.dup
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
          return ::Parfe::TypeChecker::Split.new(type: ::Parfe::TypeChecker::Types::Invalid.new(), message: "`#{subject}` is a member of itself", cycle: true)
        end
        if (members + taken).any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Invalid) }
          return ::Parfe::TypeChecker::Split.new(type: ::Parfe::TypeChecker::Types::Invalid.new(), message: nil, cycle: false)
        end
        taken.each do |member|
          unless member.is_a?(::Parfe::TypeChecker::Types::ClassInstance) || member.is_a?(::Parfe::TypeChecker::Types::Nil) || member.is_a?(::Parfe::TypeChecker::Types::Literal) || member.is_a?(::Parfe::TypeChecker::Types::Bool)
            return ::Parfe::TypeChecker::Split.new(type: ::Parfe::TypeChecker::Types::Invalid.new(), message: "`∖` takes away the values of classes, `nil`, `bool`, and literals, not of `#{member}`", cycle: false)
          end
        end
        kept = ::Array.new()
        members.each do |member|
          classes = value_classes(member)
          unless classes
            return ::Parfe::TypeChecker::Split.new(type: ::Parfe::TypeChecker::Types::Invalid.new(), message: "`∖` takes values away from classes, `nil`, `bool`, literals, tuples, records, and functions, not from `#{member}`", cycle: false)
          end
          inside = false
          taken.each do |away|
            case removal(member, classes, away)
            when :all
              inside = true
            when :some
              return ::Parfe::TypeChecker::Split.new(type: ::Parfe::TypeChecker::Types::Invalid.new(), message: "`∖` cannot take `#{away}` away from `#{member}`, which has other values too: write the members that are left", cycle: false)
            end
          end
          unless inside
            kept << member
          end
        end
        ::Parfe::TypeChecker::Split.new(type: ::Parfe::TypeChecker::Types.union(kept), message: nil, cycle: false)
      end

      # The members of the type, with the aliases expanded, or nil where an alias is a member of itself, or where the
      # aliases are deeper than `depth`
      private def flat_members(subject, expanding, depth)

        case subject
        when ::Parfe::TypeChecker::Types::Alias
          if expanding.include?(subject) || depth <= 0
            return nil
          end
          inner = expanding + [subject].freeze
          if subject.name == ::Parfe::TypeChecker::Types::DIFFERENCE
            split = difference(subject, inner, depth - 1)
            # The error of a difference that is not a cycle is reported where it is written
            return split.cycle ? nil : flat_members(split.type, inner, depth - 1)
          end
          flat_members(expand_alias(subject), inner, depth - 1)
        when ::Parfe::TypeChecker::Types::Union
          members = ::Array.new()
          subject.types.each do |member|
            found = flat_members(member, expanding, depth)
            unless found
              return nil
            end
            members.concat(found)
          end
          members
        when ::Parfe::TypeChecker::Types::Bottom
          ::Array.new()
        else
          ([subject].freeze).dup
        end
      end

      # The classes of the values of a member of a difference, or nil of one of any class
      private def value_classes(member)

        case member
        when ::Parfe::TypeChecker::Types::ClassInstance
          [member].freeze.dup
        when ::Parfe::TypeChecker::Types::Nil
          [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:NilClass].freeze, arguments: [].freeze)].freeze.dup
        when ::Parfe::TypeChecker::Types::Bool
          [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass].freeze, arguments: [].freeze), ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass].freeze, arguments: [].freeze)].freeze.dup
        when ::Parfe::TypeChecker::Types::Literal
          [::Parfe::TypeChecker::Types.literal_class(member)].freeze.dup
        when ::Parfe::TypeChecker::Types::Tuple
          [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Array].freeze, arguments: [].freeze)].freeze.dup
        when ::Parfe::TypeChecker::Types::Record
          [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Hash].freeze, arguments: [].freeze)].freeze.dup
        when ::Parfe::TypeChecker::Types::Function
          [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Proc].freeze, arguments: [].freeze)].freeze.dup
        when ::Parfe::TypeChecker::Types::ClassSingleton
          [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Class].freeze, arguments: [].freeze)].freeze.dup
        when ::Parfe::TypeChecker::Types::Refinement
          value_classes(member.base)
        else
          nil
        end
      end

      # How much of the values of a member a member of the removed type takes: `:all`, `:some`, or `:none`
      private def removal(member, classes, away)
        base = member.is_a?(::Parfe::TypeChecker::Types::Refinement) ? member.base : member
        away_classes =
          case away
          when ::Parfe::TypeChecker::Types::Literal
            if base.is_a?(::Parfe::TypeChecker::Types::Literal)
              return base.value == away.value ? :all : :none
            end
            if base.is_a?(::Parfe::TypeChecker::Types::Bool) && (away.value == true || away.value == false)
              return :some
            end
            away_names = supertype_names(::Parfe::TypeChecker::Types.literal_class(away).name)
            inherits = classes.any? { |each_class| away_names.include?(each_class.name) }
            return inherits ? :some : :none
          when ::Parfe::TypeChecker::Types::Nil
            [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:NilClass].freeze, arguments: [].freeze)].freeze
          when ::Parfe::TypeChecker::Types::Bool
            if base.is_a?(::Parfe::TypeChecker::Types::Literal) && (base.value == true || base.value == false)
              return :all
            end
            [::Parfe::TypeChecker::Types::ClassInstance.new(name: [:TrueClass].freeze, arguments: [].freeze), ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:FalseClass].freeze, arguments: [].freeze)].freeze
          when ::Parfe::TypeChecker::Types::ClassInstance
            [away].freeze
          else
            [].freeze
          end
        # A value is of one of the classes: it is taken where an ancestor of its class is taken away, and an object of a
        # class that has both as ancestors is some of the values
        if base.is_a?(::Parfe::TypeChecker::Types::Literal)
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
        @classes.values.each do |definition|
          definition.models.each_value do |declared_model|
            name = declared_model.variable
            declared = declared_model.type
            variable = name ? definition.instance_variables[name] : nil
            declaration = @environment.declaration(definition.name)
            external = declaration ? declaration.extern : false
            member = declared_model.member
            # A name alone reads a method of `self` with a formula, and a model. A class of `extern` has the methods that
            # Ruby gives it, and none with a formula.
            if definition.methods.key?(declared_model.name) && !external
              error("`#{declared_model.name}` is a method of `#{definition.name.join("::".freeze)}`, and a model has another name", declared_model.location)
            elsif declared.nil?
              error("the model `#{declared_model.name}` is not declared: `model #{declared_model.name} :: T`", declared_model.location)
            elsif name.nil?
              # A model of a class of `extern` is of the state of its objects, as the elements of an `Array`
              unless external
                error("the model `#{declared_model.name}` has no instance variable: `model #{declared_model.name} = @#{declared_model.name}`", declared_model.location)
              end
            elsif variable.nil?
              error("`#{name}` of the model `#{declared_model.name}` is not declared in the class", declared_model.location)
            elsif member
              member_type = extern_model(variable.type, member)
              if member_type.nil?
                error("`#{member}` is not a model of `#{variable.type}`, of a class of `extern`", declared_model.location)
              elsif member_type != declared
                error("the model `#{declared_model.name}` is `#{declared}`, and `#{name}->#{member}` is `#{member_type}`", declared_model.location)
              elsif definition.models.values.any? { |other| other.name != declared_model.name && other.variable == name && whole_part(variable.type, other) == member }
                error("`#{name}->#{member}` is another model of the class, which is written without `->#{member}`", declared_model.location)
              end
            elsif shared(variable.type) != shared(declared) && !elements_of?(declared, variable.type) && !entries_of?(declared, variable.type)
              error("the model `#{declared_model.name}` is `#{declared}`, and `#{name}` is `#{variable.type}`", declared_model.location)
            end
          end
        end
      end

      # The type of the model of the object, of a class of `extern`, or nil where its class has no model of the name
      private def extern_model(object, name)
        unless object.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return nil
        end
        definition = @classes[object.name]
        declaration = @environment.declaration(object.name)
        declared = definition ? definition.models[name] : nil
        model_type = declared ? declared.type : nil
        unless definition && declaration && declaration.extern && model_type
          return nil
        end
        mapping = ::Hash.new()
        definition.type_parameters.each_with_index do |parameter, index|
          mapping[parameter.name] = object.arguments[index] || ::Parfe::TypeChecker::Types::Unknown.new()
        end
        ::Parfe::TypeChecker::Types.substitute(model_type, mapping)
      end

      # The model of the object in the instance variable that the model without `->` is, as the entries of a `Hash`
      private def whole_part(object, declared_model)
        declared = declared_model.type
        if declared.nil? || declared_model.member
          return nil
        end
        if elements_of?(declared, object)
          return :elements
        end
        entries_of?(declared, object) ? (declared.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && declared.name == [:map].freeze ? :entries : :elements) : nil
      end

      # Whether the sequence is of the elements of the `Array`: `seq⟨T⟩` of `Array⟨T⟩`
      private def elements_of?(sequence, array)
        sequence.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && sequence.name == [:seq].freeze && array.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && array.name == [:Array].freeze &&
          sequence.arguments == array.arguments
      end

      # Whether the map is of the entries of the `Hash`, `map⟨K, V⟩` of `Hash⟨K, V⟩`, with `seq⟨T⟩` for keys that the
      # hash finds by their contents, as `map⟨seq⟨Symbol⟩, V⟩` of `Hash⟨frozen Array⟨Symbol⟩, V⟩`, or the set of the
      # members of the `Set`, `set⟨T⟩` of `Set⟨T⟩`
      private def entries_of?(map, hash)
        unless map.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          return false
        end
        if map.name == [:map].freeze && hash.name == [:Hash].freeze
          key = hash.arguments[0]
          content = key ? ::Parfe::TypeChecker::Types.content_key(key) : nil
          return map.arguments == hash.arguments || (!content.nil? && map.arguments == ([content].freeze) + hash.arguments.drop(1))
        end
        map.name == [:set].freeze && hash.name == [:Set].freeze && map.arguments == hash.arguments
      end

      # The type without `own` and `unique`, which a model does not say
      private def shared(subject)
        subject.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && (subject.ownership == :own || subject.ownership == :unique) ? subject.with(ownership: nil) : subject
      end

      # The instance variable of the model of the class, or nil when the class has no model of the name
      def model_variable(path, name)
        definition = @classes[path]
        # A class that inherits itself, which is an error of its declaration, is read as deep as the ancestors are
        depth = ::Parfe::TypeChecker::Definitions::DEPTH
        while definition && depth > 0

          declared_model = definition.models[name]
          if declared_model
            return declared_model.variable
          end
          superclass = definition.source
          definition = superclass ? @classes[superclass.name] : nil
          depth -= 1
        end
        nil
      end

      # `attr_reader :name` reads `@name`
      private def define_attributes(name, call); name.freeze
        call.arguments.each do |argument|
          unless argument.is_a?(::Parfe::AST::SymbolNode)
            error("the arguments of `#{call.name}` are symbols", argument.location)
            next
          end
          definition = @classes.fetch(name)
          variable = definition.instance_variables[:"@#{argument.value}"]
          unless variable
            error("`@#{argument.value}` is not declared", argument.location)
            next
          end
          if variable.untracked
            error("`#{variable.name}` is `untracked`, and `#{call.name}` would have the contracts read it: write a method with `def`", argument.location)
          end
          if call.name == :attr_reader || call.name == :attr_accessor
            reader = method_with_type(argument.value, name, false, :public, simple_method([].freeze, reading(variable.type)))
            check_declared_attribute(definition, reader, argument)
            @classes[name] = @classes.fetch(name).with_defined(reader.with(attribute: variable.name))
          end
          if call.name == :attr_writer || call.name == :attr_accessor
            # The writer stores its argument, which is a new object for an instance variable of `own T`
            writer = method_with_type(:"#{argument.value}=", name, false, :public, simple_method([taking(variable.type)].freeze, reading(variable.type)))
            check_declared_attribute(definition, writer, argument)
            @classes[name] = @classes.fetch(name).with_defined(writer.with(attribute: variable.name))
          end
        end
      end

      # The type of an instance variable as its reader gives it: the object of one of `unique T` stays where it is, and
      # is only read
      private def reading(subject)

        case subject
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| reading(member) })
        when ::Parfe::TypeChecker::Types::ClassInstance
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
        # Ruby has the one that is written last, and the callers would read the other
        if node && node.body
          error("`#{attribute.name}` is already defined by a `def` at #{node.name_location}", argument.location)
        end
      end

      private def method_with_type(name, owner, singleton, visibility, method_type); owner.freeze
        ::Parfe::TypeChecker::MethodDefinition.new(name: name, owner: owner, singleton: singleton, visibility: visibility, overloads: [method_type].freeze, node: nil)
      end

      # A method with positional parameters and no block
      def simple_method(requireds, return_type); requireds.freeze
        parameters = ::Parfe::TypeChecker::Parameters.new(requireds: requireds, optionals: [].freeze, rest: nil, required_keywords: {}.freeze, optional_keywords: {}.freeze, keyword_rest: nil)
        ::Parfe::TypeChecker::MethodType.new(type_parameters: [].freeze, parameters: parameters, block: nil, return_type: return_type, raises: [].freeze)
      end

      private def method_definition(node, owner, context); owner.freeze
        inner = context.with(variables: context.variables + node.type_parameters.map { |parameter| parameter.name })
        type_parameters = type_parameters(node.type_parameters, inner)
        return_type = node.return_type
        unless return_type
          error("the method needs its return type: `def #{node.name} → T`", node.name_location)
        end
        method_type = ::Parfe::TypeChecker::MethodType.new(
          type_parameters: type_parameters,
          parameters: parameters_type(node.parameters, inner),
          block: block_type(node, inner),
          return_type: return_type ? resolve_code(return_type, inner) : ::Parfe::TypeChecker::Types::Invalid.new(),
          raises: raised_types(node).map { |exception| resolve(exception, inner) }
        )
        if node.visibility == :public
          check_public_signature(owner, "method `#{node.name}`", method_types(method_type), node.name_location)
        end
        ::Parfe::TypeChecker::MethodDefinition.new(
          name: node.name, owner: owner, singleton: node.singleton, visibility: node.visibility, overloads: [method_type].freeze, node: node,
          type_context: inner
        )
      end

      # The checked exceptions in the `raises` clauses of the method
      private def raised_types(node)
        types = ::Array.new()
        node.contract.each do |clause|
          if clause.is_a?(::Parfe::AST::RaisesNode)
            types.concat(clause.types)
          end
        end
        types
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
            if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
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
            when ::Parfe::AST::RequiredKeywordParameterNode
              required_keywords[parameter.name] = parameter_type(parameter.type, parameter.name_location, context)
            when ::Parfe::AST::OptionalKeywordParameterNode
              optional_keywords[parameter.name] = parameter_type(parameter.type, parameter.name_location, context)
            end
          end
          keyword_rest_parameter = node.keyword_rest
          if keyword_rest_parameter
            keyword_rest = value_type(parameter_type(keyword_rest_parameter.type, keyword_rest_parameter.name_location, context))
          end
        end
        ::Parfe::TypeChecker::Parameters.new(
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
        keeps = ::Array.new()
        takes = ::Array.new()
        leaves = ::Array.new()
        definition.contract.each do |clause|
          case clause
          when ::Parfe::AST::KeepsNode
            keeps << clause
          when ::Parfe::AST::TakesNode
            takes << clause
          when ::Parfe::AST::LeavesNode
            leaves << clause
          end
        end
        unless parameter
          keeps.each { |clause| error("`#{definition.name}` takes no block, which `#{clause.block} keeps` is of", clause.block_location) }
          takes.each { |clause| error("`#{definition.name}` takes no block, which `#{clause.block} takes` is of", clause.block_location) }
          leaves.each { |clause| error("`#{definition.name}` takes no block, which `#{clause.block} leaves` is of", clause.block_location) }
          return nil
        end
        block = parameter_type(parameter.type, parameter.name_location, context)
        # `&blk :: (λ() → void)?` is an optional block
        members = block.is_a?(::Parfe::TypeChecker::Types::Union) ? block.types : [block].freeze
        function = members.find { |member| member.is_a?(::Parfe::TypeChecker::Types::Function) }
        unless function.is_a?(::Parfe::TypeChecker::Types::Function)
          error("the type of a block is a function: `&#{parameter.name} :: λ() → void`", parameter.name_location)
          return nil
        end
        check_takes(definition, parameter, function, takes)
        check_leaves(definition, parameter, leaves)
        ::Parfe::TypeChecker::Block.new(
          function: function, required: !members.any? { |member| member.is_a?(::Parfe::TypeChecker::Types::Nil) }, escaping: parameter.escaping,
          kept: kept_objects(definition, parameter, keeps), leaves: !leaves.empty?
        )
      end

      # `blk takes elements, object` names the block of the method once, and gives as many of its parameters as it has
      # or fewer, the first ones, or the members of the tuple that is its one parameter, as `[K, V]` of `Hash#each`,
      # which a block with as many parameters takes
      private def check_takes(definition, parameter, function, takes)
        takes.each_with_index do |clause, index|
          if clause.block != parameter.name
            error("the block of `#{definition.name}` is `#{parameter.name}`: write `#{parameter.name} takes`", clause.block_location)
          elsif index > 0
            error("`#{clause.block} takes` is written once, with what each parameter of the block is given", clause.location)
          elsif clause.targets.size > given_count(function)
            count = function.parameters.size
            error("`#{clause.block}` takes #{count} #{count == 1 ? "argument".freeze : "arguments".freeze}, and `#{clause.block} takes` gives #{clause.targets.size}", clause.location)
          end
        end
      end

      # The values that the block is given: its parameters, or the members of the tuple that is its one parameter
      private def given_count(function)
        first = function.parameters[0]
        function.parameters.size == 1 && first.is_a?(::Parfe::TypeChecker::Types::Tuple) ? first.types.size : function.parameters.size
      end

      # `blk leaves ensures φ` names the block of the method, which runs while the method does
      private def check_leaves(definition, parameter, leaves)
        leaves.each do |clause|
          if clause.block != parameter.name
            error("the block of `#{definition.name}` is `#{parameter.name}`: write `#{parameter.name} leaves`", clause.block_location)
          elsif parameter.escaping
            error("`#{parameter.name}` escapes, and does not leave `#{definition.name}`", clause.block_location)
          elsif definition.name == :initialize && !definition.singleton
            error("an object whose `initialize` is left is not made, and `initialize` has no `#{parameter.name} leaves`", clause.block_location)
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
              named = target.is_a?(::Parfe::AST::Spec::Variable) ? target.name : :self
              error("`#{named}` is not a parameter of `#{definition.name}`, and `#{clause.block}` keeps `self` and the parameters", target.location)
            elsif kept.include?(found)
              error("`#{clause.block}` keeps `#{target.is_a?(::Parfe::AST::Spec::Self) ? "self".freeze : target.name}` once", target.location)
            else
              kept << found
            end
          end
        end
        (kept.dup).freeze
      end

      private def kept_object(definition, target)
        if target.is_a?(::Parfe::AST::Spec::Self)
          return ::Parfe::TypeChecker::KeptObject.new(name: :self, index: nil)
        end
        parameters = definition.parameters
        unless parameters
          return nil
        end
        positional = ::Array.new()
        parameters.requireds.each do |parameter|
          if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
            positional << parameter.name
          end
        end
        parameters.optionals.each { |parameter| positional << parameter.name }
        index = positional.index(target.name)
        if index
          return ::Parfe::TypeChecker::KeptObject.new(name: target.name, index: index)
        end
        keyword = parameters.keywords.find { |parameter| parameter.name == target.name }
        keyword ? ::Parfe::TypeChecker::KeptObject.new(name: target.name, index: nil) : nil
      end

      private def parameter_type(node, location, context)
        unless node
          error("the parameter needs its type: `#{location.text} :: T`", location)
          return ::Parfe::TypeChecker::Types::Invalid.new()
        end
        resolve_code(node, context)
      end

      # `T` of `*rest :: Array⟨T⟩`
      private def element_type(array)
        if array.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && array.name == [:Array].freeze && array.arguments.size == 1
          array.arguments.fetch(0)
        else
          ::Parfe::TypeChecker::Types::Unknown.new()
        end
      end

      # `T` of `**opts :: Hash⟨Symbol, T⟩`
      private def value_type(hash)
        if hash.is_a?(::Parfe::TypeChecker::Types::ClassInstance) && hash.name == [:Hash].freeze && hash.arguments.size == 2
          hash.arguments.fetch(1)
        else
          ::Parfe::TypeChecker::Types::Unknown.new()
        end
      end

      # `MAX = 100 :: Integer`. A literal of a number, a string, a symbol, a regexp, `true`, or `false` tells the type,
      # and a string literal is frozen, as an interpolation is not.
      private def constant_type(node, scopes); scopes.freeze
        value = node.value
        case value
        when ::Parfe::AST::AnnotationNode
          resolve_code(value.type, ::Parfe::TypeChecker::TypeContext.new(scopes: scopes, variables: [].freeze))
        when ::Parfe::AST::IntegerNode
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Integer].freeze, arguments: [].freeze)
        when ::Parfe::AST::FloatNode
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Float].freeze, arguments: [].freeze)
        when ::Parfe::AST::StringNode
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:String].freeze, arguments: [].freeze, ownership: :frozen)
        when ::Parfe::AST::InterpolatedStringNode
          written = value.parts.all? { |part| part.is_a?(::Parfe::AST::StringNode) }
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:String].freeze, arguments: [].freeze, ownership: written ? :frozen : nil)
        when ::Parfe::AST::SymbolNode
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Symbol].freeze, arguments: [].freeze)
        when ::Parfe::AST::RegularExpressionNode, ::Parfe::AST::InterpolatedRegularExpressionNode
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: [:Regexp].freeze, arguments: [].freeze)
        when ::Parfe::AST::TrueNode, ::Parfe::AST::FalseNode
          ::Parfe::TypeChecker::Types::Bool.new()
        else
          error("the constant needs its type: `#{node.name} = ... :: T`", node.location)
          ::Parfe::TypeChecker::Types::Invalid.new()
        end
      end

      def nilable?(subject, depth = ::Parfe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return false
        end
        case subject
        when ::Parfe::TypeChecker::Types::Nil
          true
        when ::Parfe::TypeChecker::Types::Union
          subject.types.any? { |member| nilable?(member, depth - 1) }
        when ::Parfe::TypeChecker::Types::Alias
          nilable?(expand(subject), depth - 1)
        else
          false
        end
      end

      # --- Types

      # The type of the syntax, with the names resolved
      def resolve(node, context)

        case node
        when ::Parfe::AST::Types::Name
          resolve_name(node, context)
        when ::Parfe::AST::Types::Optional
          ::Parfe::TypeChecker::Types.optional(resolve(node.type, context))
        when ::Parfe::AST::Types::Union
          ::Parfe::TypeChecker::Types.union(node.types.map { |member| resolve(member, context) })
        when ::Parfe::AST::Types::Difference
          difference = ::Parfe::TypeChecker::Types.difference(resolve(node.type, context), resolve(node.removed, context))
          if @differences_checked
            check_difference(difference, node.location)
          else
            @differences << [difference, node.location].freeze
          end
          difference
        when ::Parfe::AST::Types::Tuple
          ::Parfe::TypeChecker::Types::Tuple.new(types: node.types.map { |member| resolve(member, context) })
        when ::Parfe::AST::Types::Record
          ::Parfe::TypeChecker::Types::Record.new(fields: node.fields.map { |field| ::Parfe::TypeChecker::Types::RecordField.new(name: field.name, type: resolve(field.type, context)) })
        when ::Parfe::AST::Types::Refinement
          ::Parfe::TypeChecker::Types::Refinement.new(base: resolve(node.type, context), name: node.name, formula: node.formula, context: context)
        when ::Parfe::AST::Types::Function
          binding = node.self_type
          ::Parfe::TypeChecker::Types::Function.new(
            parameters: node.parameters.map { |parameter| resolve(parameter, context) },
            self_type: binding ? resolve(binding, context) : nil,
            return_type: resolve(node.return_type, context),
            raises: node.raises.map { |exception| resolve(exception, context) }
          )
        when ::Parfe::AST::Types::Literal
          ::Parfe::TypeChecker::Types::Literal.new(value: node.value)
        when ::Parfe::AST::Types::Bool
          ::Parfe::TypeChecker::Types::Bool.new()
        when ::Parfe::AST::Types::Void
          ::Parfe::TypeChecker::Types::Void.new()
        when ::Parfe::AST::Types::Unknown
          ::Parfe::TypeChecker::Types::Unknown.new()
        when ::Parfe::AST::Types::Nil
          ::Parfe::TypeChecker::Types::Nil.new()
        when ::Parfe::AST::Types::Self
          ::Parfe::TypeChecker::Types::SelfType.new()
        else
          ::Parfe::TypeChecker::Types::InstanceType.new()
        end
      end

      # The type of the syntax in a declaration that the Ruby has, as that of a parameter of a method, whose values the code
      # has
      private def resolve_code(node, context)
        code_type(resolve(node, context), node.location)
      end

      # The type of a value of the code, or that of an error where it has a type of the specifications in it, none of whose
      # values the code has
      def code_type(subject, location)
        found = specified_type(subject, false)
        unless found
          return subject
        end
        error("`#{found.join("::".freeze)}` is a `model data`, whose values only the specifications have: the code has no value of `#{subject}`", location)
        ::Parfe::TypeChecker::Types::Invalid.new()
      end

      # The path of a `model data` in the type, itself or through its aliases, or nil, and where `all` of a type of the
      # specifications too, as `seq`
      def specified_type(subject, all)
        (find_specified(subject, all, ::Hash.new(), ::Parfe::TypeChecker::Definitions::DEPTH)).freeze
      end

      # The same, without the types whose names are `read`, which it adds those that it reads to
      private def find_specified(subject, all, read, depth)


        if depth <= 0
          return (nil).freeze
        end
        ::Parfe::TypeChecker::Types.names(subject).freeze.each do |name|
          if read.key?(name)
            next
          end
          read[name] = true
          if model_data?(name) || (all && name.size == 1 && ::Parfe::Parser::SPEC_TYPES.include?(name.fetch(0).to_s))
            return (name).freeze
          end
          aliased = @alias_types[name]
          found = aliased ? find_specified(aliased, all, read, depth - 1) : nil
          if found
            return (found).freeze
          end
        end
        (nil).freeze
      end

      private def resolve_name(node, context)

        resolved = resolve_plain_name(node, context)
        ownership = node.ownership
        if ownership.nil?
          return resolved
        end
        # A value of a type parameter that is only read, as a key that `Hash#[]` looks up
        if ownership == :view && resolved.is_a?(::Parfe::TypeChecker::Types::Variable)
          return resolved.with(ownership: :view)
        end
        unless resolved.is_a?(::Parfe::TypeChecker::Types::ClassInstance)
          error("`#{ownership}` takes a class: `#{ownership} #{resolved}`", node.location)
          return resolved
        end
        # The objects of the classes whose states the contracts read can be frozen
        if ownership == :frozen && ![[:Array].freeze, [:Hash].freeze, [:Set].freeze, [:String].freeze].freeze.include?(resolved.name)
          error("only `Array`, `Hash`, `Set`, and `String` can be `frozen`: `frozen #{resolved}`", node.location)
          return resolved
        end
        resolved.with(ownership: node.ownership)
      end

      private def resolve_plain_name(node, context)

        path = node.path
        arguments = node.arguments.map { |argument| resolve(argument, context) }
        if !node.absolute && path.size == 1 && context.variables.include?(path[0])
          return ::Parfe::TypeChecker::Types::Variable.new(name: path.fetch(0))
        end
        last = path[-1].to_s
        # A type of the specifications, as `seq⟨T⟩`, which `extern` declares in lower case
        if !node.absolute && path.size == 1 && ::Parfe::Parser::SPEC_TYPES.include?(last)
          spec = @environment.declaration(path)
          if spec && spec.kind == :class
            return ::Parfe::TypeChecker::Types::ClassInstance.new(name: path, arguments: arguments)
          end
        end
        if last.match?(/\A[a-z_]/)
          name = resolve_erased(path, node.absolute, context.scopes)
          unless name
            error("cannot find the type `#{path.join("::".freeze)}`", node.location)
            return ::Parfe::TypeChecker::Types::Invalid.new()
          end
          check_visible(name, node.location, context.scopes)
          alias_definition = @aliases[name]
          class_definition = @classes[name]
          model_data = class_definition ? class_definition.model_data : nil
          declaration = alias_definition ? alias_definition.node.location : (model_data ? model_data.location : nil)
          if declaration && @environment.implementation_source?(declaration.source) &&
              !@environment.implementation_source?(node.location.source)
            error("`#{name.join("::".freeze)}` is internal to the implementation, and a specification cannot name it", node.location)
          end
          return model_data ? ::Parfe::TypeChecker::Types::ClassInstance.new(name: name, arguments: arguments) : ::Parfe::TypeChecker::Types::Alias.new(name: name, arguments: arguments)
        end
        name = @environment.resolve(path, node.absolute, context.scopes)
        declaration = name ? @environment.declaration(name) : nil
        unless name && declaration
          error("cannot find the type `#{path.join("::".freeze)}`", node.location)
          return ::Parfe::TypeChecker::Types::Invalid.new()
        end
        check_visible(name, node.location, context.scopes)
        if @environment.internal?(name) && !@environment.implementation_source?(node.location.source)
          error("`#{name.join("::".freeze)}` is internal to the implementation, and a specification cannot name it", node.location)
        end
        case declaration.kind
        when :interface
          ::Parfe::TypeChecker::Types::Interface.new(name: name, arguments: arguments)
        when :constant
          error("`#{name.join("::".freeze)}` is a constant, not a type", node.location)
          ::Parfe::TypeChecker::Types::Invalid.new()
        else
          ::Parfe::TypeChecker::Types::ClassInstance.new(name: name, arguments: arguments)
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
        hidden = types.flat_map { |member_type| ::Parfe::TypeChecker::Types.names(member_type) }.select { |name| private_type?(name) }.uniq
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

      # A type alias or a `model data` is looked up like a constant: in each namespace and then in its imports
      private def resolve_erased(path, absolute, scopes)
        if path.size > 1
          namespace = @environment.resolve(path.take(path.size - 1), absolute, scopes)
          name = namespace ? namespace + [path.fetch(-1)].freeze : nil
          return (name && lowercase_type?(name) ? name : nil).freeze
        end
        if absolute
          return (lowercase_type?(path) ? path.dup : nil).freeze
        end
        scopes.each do |scope|
          name = scope.namespace + path
          if lowercase_type?(name)
            return (name).freeze
          end
          imported = scope.imports[path.fetch(0)]
          if imported && lowercase_type?(imported)
            return (imported).freeze
          end
        end
        (nil).freeze
      end

      private def lowercase_type?(path)
        @aliases.key?(path) || model_data?(path)
      end

      # The type of what an instance variable of the type takes. One of `own T` takes a new object only, as a parameter
      # of `own T` does from another object: an object that is of the representation already, in another instance
      # variable or in a parameter, stays where it is, so that no two instance variables of `own` have the same object.
      def taking(subject, depth = ::Parfe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return subject
        end
        case subject
        when ::Parfe::TypeChecker::Types::Alias
          taking(expand(subject), depth - 1)
        when ::Parfe::TypeChecker::Types::Union
          ::Parfe::TypeChecker::Types.union(subject.types.map { |member| taking(member, depth - 1) })
        when ::Parfe::TypeChecker::Types::Refinement
          subject.with(base: taking(subject.base, depth - 1))
        when ::Parfe::TypeChecker::Types::Tuple
          subject.with(types: subject.types.map { |member| taking(member, depth - 1) })
        when ::Parfe::TypeChecker::Types::Record
          subject.with(fields: subject.fields.map { |field| field.with(type: taking(field.type, depth - 1)) })
        when ::Parfe::TypeChecker::Types::ClassInstance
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
          context = ::Parfe::TypeChecker::TypeContext.new(scopes: definition.scopes, variables: definition.type_parameters)
          @alias_types[definition.name] = resolve(definition.node.type, context)
        end
      end

      # The members of a type, with the members of its aliases and of its unions, and, where `plain`, without the
      # refinements, whose bases are their members. An alias whose type is itself, which is an error of its
      # declaration, is a member after `DEPTH` aliases.
      def members(subject, plain = false, depth = ::Parfe::TypeChecker::Definitions::DEPTH)

        if depth <= 0
          return ([subject].freeze).dup
        end
        case subject
        when ::Parfe::TypeChecker::Types::Alias
          members(expand(subject), plain, depth - 1)
        when ::Parfe::TypeChecker::Types::Union
          subject.types.flat_map { |member| members(member, plain, depth - 1) }
        when ::Parfe::TypeChecker::Types::Refinement
          plain ? members(subject.base, plain, depth - 1) : ([subject].freeze).dup
        else
          ([subject].freeze).dup
        end
      end

      # The type of the alias, with its type arguments
      def expand(alias_type)
        if alias_type.name == ::Parfe::TypeChecker::Types::DIFFERENCE
          return difference(alias_type, [alias_type].freeze, ::Parfe::TypeChecker::Definitions::DEPTH).type
        end
        expand_alias(alias_type)
      end

      # The type of an alias that is not a difference
      private def expand_alias(alias_type)
        resolved = @alias_types[alias_type.name]
        definition = @aliases[alias_type.name]
        unless resolved && definition
          return ::Parfe::TypeChecker::Types::Invalid.new()
        end
        parameters = definition.type_parameters
        if parameters.empty?
          return resolved
        end
        mapping = ::Hash.new()
        index = 0
        while index < parameters.size

          mapping[parameters.fetch(index)] = alias_type.arguments[index] || ::Parfe::TypeChecker::Types::Unknown.new()
          index += 1
        end
        ::Parfe::TypeChecker::Types.substitute(resolved, mapping)
      end
    end
  end
end
