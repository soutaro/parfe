# shareable_constant_value: literal

module Roupe
  class Linker
    class Linkage
      def declarations
        found = ::Hash.new()
        links.each_value { |link| found[::Roupe::AST.key(link.written)] = link.declaration }
        found
      end
    end

    # The names of the methods of the class at `namespace`
    module Names
      def self.path_of(namespace, node)

        (namespace + [node.singleton ? :self : :instance, node.name].freeze).freeze
      end

      # `Shop::Cart#add`, for the errors
      def self.method_name(namespace, node)
        "#{namespace.join("::".freeze)}#{node.singleton ? ".".freeze : "#".freeze}#{node.name}"
      end

      # Whether the call is of `attr_reader`, `attr_writer`, or `attr_accessor`
      def self.attributes?(node)

        unless node.receiver.nil?
          return false
        end
        name = node.name
        if name == :attr_reader || name == :attr_writer || name == :attr_accessor
          true
        else
          false
        end
      end
    end

    def self.link(specifications, implementations)
      read = specifications.dup.freeze
      written = implementations.dup.freeze
      declarations = ::Roupe::Linker::Declarations.new()
      declarations.collect_programs(read)
      declared = declarations.table
      vocabulary = ::Roupe::Linker::Vocabulary.new()
      read.each { |program| vocabulary.check(program.statements) }
      implemented = ::Roupe::Linker::Declarations.table_of(written)
      linking = ::Roupe::Linker::Linking.new(declared, implemented)
      programs = linking.programs(written)
      ::Roupe::Linker::Result.new(
        declared: declared, written: implemented, implementations: programs, linkage: linking.linkage,
        diagnostics: declarations.diagnostics + vocabulary.diagnostics + linking.diagnostics + linking.missing
      )
    end

    # The declarations of the specifications, or those of the implementations, by their paths, as they are read
    class Declarations






      def initialize

        @declared = ::Hash.new()
        @diagnostics = ::Array.new()
      end

      attr_reader :diagnostics

      # The declarations of the programs, without the errors
      def self.table_of(programs); programs.freeze

        declarations = ::Roupe::Linker::Declarations.new()
        declarations.collect_programs(programs)
        (declarations.table).freeze
      end

      def table

        (@declared.dup).freeze
      end

      def collect_programs(programs); programs.freeze



        index = 0
        while index < programs.size




          program = programs.fetch(index)
          collect(program.statements, program.statements.body.size, [].freeze)
          index += 1
        end
      end

      # Adds the declarations of the first `count` statements, which are in `namespace`
      def collect(statements, count, namespace); namespace.freeze




        if count > 0
          collect(statements, count - 1, namespace)

          add(statements.body.fetch(count - 1), namespace)
        end
      end

      private def add(node, namespace); namespace.freeze



        case node
        when ::Roupe::AST::DefNode
          path = ::Roupe::Linker::Names.path_of(namespace, node)
          unless add_first(path, node)
            @diagnostics << ::Roupe::Diagnostic.new(message: "`#{::Roupe::Linker::Names.method_name(namespace, node)}` is already declared", location: node.name_location)
          end
        when ::Roupe::AST::ModelNode
          add_first((namespace + [:model, node.name].freeze).freeze, node)
        when ::Roupe::AST::LemmaNode
          path = (namespace + [node.name].freeze).freeze
          unless add_first(path, node)
            @diagnostics << ::Roupe::Diagnostic.new(message: "`#{path.join("::".freeze)}` is already declared", location: node.name_location)
          end
        when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode
          path = (namespace + [node.name].freeze).freeze
          add_first(path, node)
          collect(node.body, node.body.body.size, path)
        when ::Roupe::AST::CallNode
          if ::Roupe::Linker::Names.attributes?(node)
            add_attributes(node.arguments, (namespace + [node.name].freeze).freeze)
          end
        end
      end

      private def add_attributes(arguments, namespace); arguments.freeze; namespace.freeze


        _declared_before_loop = table
        index = 0
        while index < arguments.size




          argument = arguments.fetch(index)
          if argument.is_a?(::Roupe::AST::SymbolNode)
            add_first((namespace + [argument.value].freeze).freeze, argument)
          end
          index += 1
        end
      end

      # Adds the declaration, unless the path has one, and says whether it is added
      private def add_first(path, node); path.freeze


        unless @declared[path].nil?
          return false
        end
        @declared[path] = node
        true
      end
    end

    # The formulas of the specifications. A specification does not read the instance variables, which are of the
    # implementation: it reads the models
    class Vocabulary


      def initialize
        @diagnostics = ::Array.new()
      end

      attr_reader :diagnostics

      def check(statements)

        statements.body.each do |statement|
          case statement
          when ::Roupe::AST::LemmaNode
            statement.contract.each { |clause| check_clause(clause) }
          when ::Roupe::AST::DefNode
            formula = statement.formula
            if formula
              check_formula(formula)
            end
            statement.contract.each { |clause| check_clause(clause) }
          when ::Roupe::AST::InvariantNode, ::Roupe::AST::ConstraintNode
            check_formula(statement.formula)
          when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode
            check(statement.body)
          end
        end
      end

      private def check_clause(clause)
        case clause
        when ::Roupe::AST::RequiresNode, ::Roupe::AST::EnsuresNode
          check_formula(clause.formula)
        when ::Roupe::AST::RaisesNode
          formula = clause.formula
          if formula
            check_formula(formula)
          end
          condition = clause.condition
          if condition
            check_formula(condition)
          end
        when ::Roupe::AST::ModifiesNode
          clause.targets.each { |target| check_formula(target) }
        when ::Roupe::AST::DecreasesNode
          clause.terms.each { |term| check_formula(term) }
        end
      end

      private def check_formula(node)

        case node
        when ::Roupe::AST::Spec::InstanceVariable
          @diagnostics << ::Roupe::Diagnostic.new(
            message: "a specification does not read `#{node.name}`, which is of the implementation: declare a `model`", location: node.location
          )
          receiver = node.receiver
          if receiver
            check_formula(receiver)
          end
        # Apart, as a field of a union of classes has no rank of the value of a class
        when ::Roupe::AST::Spec::Quantifier
          node.binders.each do |binder|
            domain = binder.domain
            if domain.is_a?(::Roupe::AST::Spec::Range)
              check_formula(domain.left)
              check_formula(domain.right)
            else
              check_formula(domain)
            end
          end
          check_formula(node.body)
        when ::Roupe::AST::Spec::Sum
          node.binders.each do |binder|
            domain = binder.domain
            if domain.is_a?(::Roupe::AST::Spec::Range)
              check_formula(domain.left)
              check_formula(domain.right)
            else
              check_formula(domain)
            end
          end
          check_formula(node.body)
        when ::Roupe::AST::Spec::Binary
          check_formula(node.left)
          check_formula(node.right)
        when ::Roupe::AST::Spec::Unary
          check_formula(node.operand)
        when ::Roupe::AST::Spec::Comparison
          node.operands.each { |operand| check_formula(operand) }
        when ::Roupe::AST::Spec::Is
          check_formula(node.subject)
        when ::Roupe::AST::Spec::If
          check_formula(node.condition)
          check_formula(node.then_branch)
          check_formula(node.else_branch)
        when ::Roupe::AST::Spec::Let
          check_formula(node.value)
          check_formula(node.body)
        when ::Roupe::AST::Spec::Call
          receiver = node.receiver
          if receiver
            check_formula(receiver)
          end
          node.arguments.each { |argument| check_formula(argument) }
        when ::Roupe::AST::Spec::Post
          check_formula(node.subject)
        when ::Roupe::AST::Spec::Sequence
          node.elements.each { |element| check_formula(element) }
        when ::Roupe::AST::Spec::Set
          node.elements.each { |element| check_formula(element) }
        when ::Roupe::AST::Spec::Map
          node.entries.each do |entry|
            check_formula(entry.key)
            check_formula(entry.value)
          end
        when ::Roupe::AST::Spec::Comprehension
          check_formula(node.binder.domain)
          check_formula(node.body)
        when ::Roupe::AST::Spec::Data
          node.arguments.each { |argument| check_formula(argument) }
        end
      end
    end

    # What an implementation writes again of the declaration of a method or a lemma, or adds to it, which it cannot
    class Comparison



      def initialize(name); name.freeze
        @name = (name).freeze
        @diagnostics = ::Array.new()
      end

      attr_reader :diagnostics

      def method(node, declaration, members); members.freeze
        check_signature(node, declaration)
        node.contract.each { |clause| check_clause(clause, declaration, members) }
        check_parameters(node, declaration)
      end

      def lemma(node, declaration)
        written = node.parameters.map { |parameter| parameter.name }
        declared = declaration.parameters.map { |parameter| parameter.name }
        if written != declared
          error("the parameters of `#{@name}` are (#{declared.join(", ".freeze)}) in the specification", node.name_location)
        end
        typed = node.parameters.find { |parameter| parameter.type }
        if typed
          error("the types of the parameters of `#{@name}` are written in the specification", typed.location)
        end
        node.contract.each do |clause|
          unless clause.is_a?(::Roupe::AST::DecreasesNode)
            keyword = clause.is_a?(::Roupe::AST::RequiresNode) ? "requires".freeze : "ensures".freeze
            error("`#{keyword}` of `#{@name}` is written in the specification", clause.location)
          end
        end
      end

      private def error(message, location); message.freeze
        @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
      end

      # What the declaration says is not written again
      private def check_signature(node, declaration)
        if node.visibility != :public || node.modifier || node.final || node.pure
          error("the modifiers of `#{@name}` are written in the specification", node.name_location)
        end
        type_parameters_location = node.type_parameters_location
        if type_parameters_location
          error("the type parameters of `#{@name}` are written in the specification", type_parameters_location)
        end
        return_type = node.return_type
        if return_type
          error("the return type of `#{@name}` is written in the specification", return_type.location)
        end
        formula = node.formula
        if formula
          error("the formula of `#{@name}` is written in the specification", formula.location)
        end
      end

      # The clauses that the implementation of a method can add, for the proof, are the others of these
      private def check_clause(clause, declaration, members); members.freeze
        case clause
        when ::Roupe::AST::ModifiesNode
          unless declaration.trusted
            check_modifies(clause, declaration, members)
          end
        when ::Roupe::AST::RequiresNode
          error("`requires` of `#{@name}` is written in the specification: an implementation cannot ask for more", clause.location)
        when ::Roupe::AST::RaisesNode
          error("`raises` of `#{@name}` is written in the specification", clause.location)
        when ::Roupe::AST::DivergesNode
          error("`diverges` of `#{@name}` is written in the specification", clause.location)
        when ::Roupe::AST::KeepsNode
          error("`#{clause.block} keeps` of `#{@name}` is written in the specification: an implementation cannot ask for more", clause.location)
        when ::Roupe::AST::CallsNode
          error("`calls` is written of the methods of `extern`, whose bodies are not read".freeze, clause.location)
        when ::Roupe::AST::TakesNode
          error("`#{clause.block} takes` of `#{@name}` is written in the specification, which its callers read", clause.location)
        end
      end

      # The specification says what a method changes, and the implementation adds `modifies` only of what it does not
      # show: the `var` instance variables that no model is, which no contract reads, and what the `modifies` of the
      # specification has, as the instance variable of a model that it names, or any of `self` where it says `self`
      private def check_modifies(clause, declaration, members); members.freeze
        specified = ::Array.new()
        declaration.contract.each do |declared|
          if declared.is_a?(::Roupe::AST::ModifiesNode)
            specified.concat(declared.targets)
          end
        end
        whole = specified.any? { |target| target.is_a?(::Roupe::AST::Spec::Self) }
        named = specified.filter_map { |target| target.is_a?(::Roupe::AST::Spec::Variable) ? target.name : nil }
        models = ::Hash.new()
        hidden = ::Array.new()
        members.each do |statement|
          if statement.is_a?(::Roupe::AST::ModelValueNode)
            models[statement.variable] = statement.name
          end
        end
        members.each do |statement|
          if statement.is_a?(::Roupe::AST::InstanceVariableDeclarationNode) && statement.kind == :var && !models.key?(statement.name)
            hidden << statement.name
          end
        end
        clause.targets.each do |target|
          covered =
            case target
            when ::Roupe::AST::Spec::InstanceVariable
              if target.receiver
                false
              else
                model_name = models[target.name]
                hidden.include?(target.name) || whole || (model_name ? named.include?(model_name) : false)
              end
            when ::Roupe::AST::Spec::Variable
              named.include?(target.name) || (whole && models.values.include?(target.name))
            when ::Roupe::AST::Spec::Self
              whole
            else
              false
            end
          unless covered
            error(
              "`modifies #{target.location.text}` of `#{@name}` is not in its specification, which says what it changes: the implementation adds only the `var` instance variables that no model is",
              target.location
            )
          end
        end
      end

      # The names of the parameters are those of the specification, because its contract reads them, and so are the
      # default values, because the callers read them and Ruby runs them. The types are not written again.
      private def check_parameters(node, declaration)
        written = node.parameters
        declared = declaration.parameters
        if written.nil? && declared.nil?
          return
        end
        unless written && declared && names(written) == names(declared)
          expected = declared ? "(#{names(declared).join(", ".freeze)})" : "none".freeze
          error("the parameters of `#{@name}` are #{expected} in the specification", (written || node).location)
          return
        end
        typed = false
        written.requireds.each do |parameter|
          typed ||= parameter.is_a?(::Roupe::AST::RequiredParameterNode) && !parameter.type.nil?
        end
        written.optionals.each_with_index do |parameter, index|
          typed ||= !parameter.type.nil?
          check_default(parameter, declared.optionals.fetch(index))
        end
        rest = written.rest
        typed ||= rest ? !rest.type.nil? : false
        written.keywords.each_with_index do |parameter, index|
          typed ||= !parameter.type.nil?
          other = declared.keywords.fetch(index)
          if parameter.is_a?(::Roupe::AST::OptionalKeywordParameterNode) && other.is_a?(::Roupe::AST::OptionalKeywordParameterNode)
            check_default(parameter, other)
          end
        end
        keyword_rest = written.keyword_rest
        typed ||= keyword_rest ? !keyword_rest.type.nil? : false
        block = written.block
        typed ||= block ? !block.type.nil? || block.escaping : false
        if typed
          error("the types of the parameters of `#{@name}` are written in the specification", written.location)
        end
      end

      # The names of the parameters as they are written, as `amount`, `limit = `, `*rest`, `memo:`, `**options`, `&blk`
      private def names(parameters)
        names = ::Array.new()
        parameters.requireds.each do |parameter|
          names << (parameter.is_a?(::Roupe::AST::RequiredParameterNode) ? parameter.name.to_s : "(…)".freeze)
        end
        parameters.optionals.each { |parameter| names << "#{parameter.name} = …" }
        rest = parameters.rest
        if rest
          names << "*#{rest.name}"
        end
        parameters.keywords.each do |parameter|
          names << (parameter.is_a?(::Roupe::AST::OptionalKeywordParameterNode) ? "#{parameter.name}: …" : "#{parameter.name}:")
        end
        keyword_rest = parameters.keyword_rest
        if keyword_rest
          names << "**#{keyword_rest.name}"
        end
        block = parameters.block
        if block
          names << "&#{block.name}"
        end
        names
      end

      # A default value is written in both, because the callers read it and Ruby runs it
      private def check_default(parameter, declared)
        unless parameter.value.location.text == declared.value.location.text
          error(
            "the default value of `#{parameter.name}` of `#{@name}` is `#{declared.value.location.text}` in the specification",
            parameter.value.location
          )
        end
      end
    end

    # The methods and the lemmas of the specifications that are implemented, and the attributes that define the others,
    # each of a statement of the implementations
    class Links














      attr_reader :declared, :written

      def initialize(declared, written); declared.freeze; written.freeze

        @declared = (declared).freeze
        @written = (written).freeze
        @links = ::Hash.new()
        @attributes = ::Hash.new()
      end

      def link(path, link); path.freeze



        @links[path] = link
      end

      def define(path, attribute); path.freeze




        @attributes[path] = attribute
      end

      def linkage






        ::Roupe::Linker::Linkage.new(links: @links.dup, attributes: @attributes.dup)
      end
    end

    # The statements of the implementations, linked to the declarations of the specifications
    class Linking

      # The declarations of the implementations by their paths

      # The paths of the methods and the lemmas of the specifications that the implementations have, those with errors too

      # The paths of the models that are given their instance variables





      # A method that is found is linked, or has errors



      def initialize(declared, written); declared.freeze; written.freeze

        @declared = (declared).freeze
        @written = (written).freeze
        @found = ::Hash.new()
        @models = ::Hash.new()
        @links = ::Roupe::Linker::Links.new(declared, written)
        @diagnostics = ::Array.new()
      end

      attr_reader :declared, :diagnostics

      def linkage






        @links.linkage
      end

      private def error(message, location); message.freeze

        @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
      end

      # The method or the lemma of the path has errors, so it is not linked
      private def reject(path, errors); path.freeze


        # One is added by itself, which says that there are errors: `concat` says only that the array is not shorter
        @diagnostics << errors.fetch(0)
        @diagnostics.concat(errors.drop(1))
        @found[path] = true
      end

      def programs(written); written.freeze




        found = ::Array.new()
        index = 0
        while index < written.size





          found << program(written.fetch(index))
          index += 1
        end
        found
      end

      private def program(node)


        node.with(statements: implement(node.statements, [].freeze))
      end

      def implement(statements, namespace); namespace.freeze


        body = statements.body
        found = ::Array.new()
        _errors_before_loop = @diagnostics.size
        index = 0
        while index < body.size




          statement = implemented(body.fetch(index), namespace, body)
          if statement
            found << statement
          end
          index += 1
        end
        statements.with(body: found)
      end

      # The statement linked to its declaration, or nil where it is an error. `members` are the statements around it.
      private def implemented(node, namespace, members); namespace.freeze; members.freeze


        case node
        when ::Roupe::AST::DefNode
          method(node, namespace, members)
        when ::Roupe::AST::LemmaNode
          lemma(node, namespace)
        when ::Roupe::AST::ClassNode
          class_node(node, namespace)
        when ::Roupe::AST::ModuleNode
          module_node(node, namespace)
        when ::Roupe::AST::DataNode
          node.with(body: implement(node.body, (namespace + [node.name].freeze).freeze))
        else
          member(node, namespace)
        end
      end

      # A statement that is not a method or a lemma, and has no statements in a namespace of their own
      private def member(
        node, namespace
      ); namespace.freeze

        case node
        when ::Roupe::AST::ExternNode
          error("`extern` is written in a specification, a `.roupe` file".freeze, node.location)
          nil
        when ::Roupe::AST::MixNode, ::Roupe::AST::ImplementsNode
          if @declared[namespace].nil?
            return node
          end
          error("`#{node.location.text}` is written in the specification of `#{namespace.join("::".freeze)}`", node.location)
          nil
        when ::Roupe::AST::ModelNode
          if @declared[namespace].nil?
            return node
          end
          error("the model `#{node.name}` is declared in the specification of `#{namespace.join("::".freeze)}`", node.location)
          nil
        when ::Roupe::AST::ModelValueNode
          @models[(namespace + [:model, node.name].freeze).freeze] = true
          node
        when ::Roupe::AST::CallNode
          if ::Roupe::Linker::Names.attributes?(node) && !@declared[namespace].nil?
            attributes(node, namespace)
          end
          node
        else
          node
        end
      end

      private def class_node(node, namespace); namespace.freeze


        path = (namespace + [node.name].freeze).freeze
        if @declared[path].nil?
          return node.with(body: implement(node.body, path))
        end
        superclass = node.superclass
        if superclass
          error("the superclass of `#{path.join("::".freeze)}` is written in its specification", superclass.location)
        end
        check_header(node, path)
        node.with(body: implement(node.body, path))
      end

      private def module_node(node, namespace); namespace.freeze


        path = (namespace + [node.name].freeze).freeze
        if @declared[path].nil?
          return node.with(body: implement(node.body, path))
        end
        check_header(node, path)
        node.with(body: implement(node.body, path))
      end

      private def check_header(node, path)

        unless node.type_parameters.empty?
          error("the type parameters of `#{path.join("::".freeze)}` are written in its specification", node.type_parameters_location || node.name_location)
        end
      end

      # The readers and the writers of `attr_reader :name` implement the methods of the specification
      private def attributes(call, namespace); namespace.freeze


        arguments = call.arguments
        _errors_before_loop = @diagnostics.size
        index = 0
        while index < arguments.size




          argument = arguments.fetch(index)
          if argument.is_a?(::Roupe::AST::SymbolNode)
            if call.name == :attr_reader || call.name == :attr_accessor
              attribute(argument.value, call, argument, namespace)
            end
            if call.name == :attr_writer || call.name == :attr_accessor
              attribute(:"#{argument.value}=", call, argument, namespace)
            end
          end
          index += 1
        end
      end

      # The method `name`, which `argument` of the call defines
      private def attribute(name, call, argument, namespace); namespace.freeze


        path = (namespace + [:instance, name].freeze).freeze
        label = "#{namespace.join("::".freeze)}##{name}".freeze
        declaration = @declared[path]
        unless declaration
          error("`#{label}` is not in the specification of `#{namespace.join("::".freeze)}`: declare it there, or do not define it", argument.location)
          return
        end
        unless declaration.is_a?(::Roupe::AST::DefNode)
          error("`#{label}` is not a method in the specification", argument.location)
          return
        end
        written = @written[(namespace + [call.name, argument.value].freeze).freeze]
        if @found[path] || written.nil? || !written.equal?(argument)
          error("`#{label}` is already implemented", argument.location)
          return
        end
        mismatch = mismatch(declaration, name, argument, label, call.name)
        if mismatch
          error(mismatch, argument.location)
        else
          @links.define(path, ::Roupe::Linker::Attribute.new(namespace: namespace, name: name, definer: call.name, argument: argument))
        end
        @found[path] = true
      end

      # What the specification says of the method that an attribute does not do
      private def mismatch(declaration, name, argument, label, definer); label.freeze



        if declaration.modifier == :abstract
          return ("`#{label}` is `abstract` in the specification, and has no body").freeze
        end
        if declaration.formula || !declaration.contract.empty?
          return ("`#{label}` has a contract in the specification, which `#{definer}` does not prove: write the method with `def`").freeze
        end
        if declaration.visibility != :public
          return ("`#{label}` is `#{declaration.visibility}` in the specification, and `#{definer}` makes it public: write the method with `def`").freeze
        end
        read = argument.value
        unless declaration.pure
          return (nil).freeze
        end
        if name == read
          return (nil).freeze
        end
        ("`#{label}` is `pure` in the specification, and the method of `#{definer}` changes its object").freeze
      end

      # A method of an implementation: the one of the specification with its body, or one that the class keeps to itself
      private def method(node, namespace, members); namespace.freeze; members.freeze

        if node.trusted
          error("`trusted` is written in a specification, a `.roupe` file".freeze, node.name_location)
        end
        path = ::Roupe::Linker::Names.path_of(namespace, node)
        name = ::Roupe::Linker::Names.method_name(namespace, node).freeze
        declaration = @declared[path]
        unless declaration
          if node.visibility == :public && !@declared[namespace].nil?
            error("`#{name}` is not in the specification of `#{namespace.join("::".freeze)}`: declare it there, or make it `private`", node.name_location)
            return nil
          end
          return node
        end
        unless declaration.is_a?(::Roupe::AST::DefNode)
          error("`#{name}` is not a method in the specification", node.name_location)
          return nil
        end
        written = @written[path]
        if @found[path] || written.nil? || !written.equal?(node)
          error("`#{name}` is already implemented", node.name_location)
          return nil
        end
        if declaration.modifier == :abstract
          @found[path] = true
          error("`#{name}` is `abstract` in the specification, and has no body", node.name_location)
          return nil
        end
        comparison = ::Roupe::Linker::Comparison.new(name)
        comparison.method(node, declaration, members)
        unless comparison.diagnostics.empty?
          reject(path, comparison.diagnostics)
          return nil
        end
        method = completed(node, declaration)
        @links.link(path, ::Roupe::Linker::Link.new(declaration: declaration, written: node, linked: method))
        @found[path] = true
        method
      end

      # The declaration with the body of the method
      private def completed(node, declaration)

        node.with(
          visibility: declaration.visibility,
          modifier: declaration.modifier,
          final: declaration.final,
          pure: declaration.pure,
          trusted: declaration.trusted,
          type_parameters: declaration.type_parameters,
          type_parameters_location: declaration.type_parameters_location,
          parameters: declaration.parameters,
          return_type: declaration.return_type,
          formula: declaration.formula,
          contract: declaration.contract + method_clauses(node)
        )
      end

      # The clauses that the implementation adds, for the proof
      private def method_clauses(node)

        clauses = ::Array.new()
        index = 0
        while index < node.contract.size



          clause = node.contract.fetch(index)
          case clause
          when ::Roupe::AST::EnsuresNode, ::Roupe::AST::DecreasesNode
            clauses << clause
          when ::Roupe::AST::ModifiesNode
            clauses << clause
          end
          index += 1
        end
        clauses
      end

      # The proof of a lemma of a specification, with the types of its parameters and its clauses, or a lemma that only
      # the implementation has, which is internal. The implementation of a lemma can add `decreases`.
      private def lemma(node, namespace); namespace.freeze

        path = (namespace + [node.name].freeze).freeze
        declaration = @declared[path]
        unless declaration
          return node
        end
        name = path.join("::".freeze).freeze
        unless declaration.is_a?(::Roupe::AST::LemmaNode)
          error("`#{name}` is not a lemma in the specification", node.name_location)
          return nil
        end
        written = @written[path]
        if @found[path] || written.nil? || !written.equal?(node)
          error("`#{name}` is already proved", node.name_location)
          return nil
        end
        comparison = ::Roupe::Linker::Comparison.new(name)
        comparison.lemma(node, declaration)
        unless comparison.diagnostics.empty?
          reject(path, comparison.diagnostics)
          return nil
        end
        proven = proven(node, declaration)
        @links.link(path, ::Roupe::Linker::Link.new(declaration: declaration, written: node, linked: proven))
        @found[path] = true
        proven
      end

      # The declaration with the proof of the lemma
      private def proven(node, declaration)

        node.with(parameters: declaration.parameters, contract: declaration.contract + lemma_clauses(node))
      end

      private def lemma_clauses(node)

        clauses = ::Array.new()
        index = 0
        while index < node.contract.size



          clause = node.contract.fetch(index)
          if clause.is_a?(::Roupe::AST::DecreasesNode)
            clauses << clause
          end
          index += 1
        end
        clauses
      end

      private def declared_paths

        @declared.keys
      end

      # The methods of the specifications that are not implemented, but the abstract ones, and the models that no
      # instance variable is given to
      def missing


        paths = declared_paths
        methods = ::Array.new()
        models = ::Array.new()
        index = 0
        while index < paths.size





          path = paths.fetch(index)
          node = @declared[path]
          if node.is_a?(::Roupe::AST::DefNode) && !@found[path] && node.modifier != :abstract
            methods << ::Roupe::Diagnostic.new(message: "`#{::Roupe::Linker::Names.method_name(path.first(path.size - 2), node)}` has no implementation", location: node.name_location)
          elsif node.is_a?(::Roupe::AST::ModelNode) && !@models[path]
            models << ::Roupe::Diagnostic.new(
              message: "the model `#{node.name}` of `#{path.first(path.size - 2).join("::".freeze)}` has no instance variable: write `model #{node.name} = @#{node.name}` in the implementation",
              location: node.name_location
            )
          end
          index += 1
        end
        methods + models
      end
    end
  end
end
