# shareable_constant_value: literal

module Roupe
  class Linker






    class Linkage




      def initialize
        @implementations = ::Hash.new()
        @linked = ::Hash.new()
        @declarations = ::Hash.new()
      end

      def link(declaration, implementation, written)
        @implementations[::Roupe::AST.key(declaration)] = implementation
        @linked[::Roupe::AST.key(implementation)] = true
        @declarations[::Roupe::AST.key(written)] = declaration
      end

      def declarations
        @declarations.dup
      end

      def implementation(declaration)
        @implementations[::Roupe::AST.key(declaration)]
      end

      def linked?(node)
        @linked.key?(::Roupe::AST.key(node))
      end
    end

    # A class or a module of a specification, with the declarations of its methods by `[name, singleton]`, and of its
    # models by their names, and what the implementations have of them
    class Specified






      def initialize(path); path.freeze
        @path = (path).freeze
        @methods = ::Hash.new()
        @implemented = ::Hash.new()
        @models = ::Hash.new()
        @modeled = ::Hash.new()
      end

      attr_reader :path

      def method_declaration(key)
        @methods[key]
      end

      def declare_method(key, node)
        @methods[key] = node
      end

      def implemented?(key)
        @implemented.key?(key)
      end

      def implement(key)
        @implemented[key] = true
      end

      # The first declaration of a model of the name
      def declare_model(node)
        unless @models.key?(node.name)
          @models[node.name] = node
        end
      end

      def model(name)
        @modeled[name] = true
      end

      # The methods that are not implemented, but the abstract ones
      def unimplemented
        found = ::Array.new()
        @methods.each do |key, declaration|
          unless @implemented.key?(key) || declaration.modifier == :abstract
            found << declaration
          end
        end
        found
      end

      # The models that no instance variable is given to
      def unmodeled
        found = ::Array.new()
        @models.each do |name, declared_model|
          unless @modeled.key?(name)
            found << declared_model
          end
        end
        found
      end
    end

    ATTRIBUTES = [:attr_reader, :attr_writer, :attr_accessor].freeze

    def self.link(specifications, implementations)
      ::Roupe::Linker.new().link(specifications, implementations)
    end

    def initialize
      @specified = ::Hash.new()
      # The lemmas of the specifications by their paths, and whether each has a body in an implementation
      @lemmas = ::Hash.new()
      @proved = ::Hash.new()
      @linkage = ::Roupe::Linker::Linkage.new()
      @diagnostics = ::Array.new()
    end

    def link(specifications, implementations)
      read = specifications.dup
      # Frozen, so that what is known of it holds across the calls that collect the specifications
      implemented = implementations.dup.freeze
      read.each { |program| collect(program.statements, [].freeze) }
      linked = ::Array.new()
      index = 0
      while index < implemented.size



        program = implemented.fetch(index)
        linked << program.with(statements: implement(program.statements, [].freeze))
        index += 1
      end
      programs = (linked).freeze
      missing = ::Array.new()
      unmodeled = ::Array.new()
      @specified.each_value do |specified|
        specified.unimplemented.each { |declaration| missing << [specified.path, declaration].freeze }
        specified.unmodeled.each { |declared_model| unmodeled << [specified.path, declared_model].freeze }
      end
      missing.each do |path, declaration|
        error("`#{method_name(path, declaration)}` has no implementation", declaration.name_location)
      end
      unmodeled.each do |path, declared_model|
        error(
          "the model `#{declared_model.name}` of `#{path.join("::".freeze)}` has no instance variable: write `model #{declared_model.name} = @#{declared_model.name}` in the implementation",
          declared_model.name_location
        )
      end
      linkage = @linkage
      @linkage = ::Roupe::Linker::Linkage.new()
      ::Roupe::Linker::Result.new(implementations: programs, linkage: linkage, diagnostics: @diagnostics.dup)
    end

    private def error(message, location); message.freeze
      @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
    end

    private def method_name(path, node)
      "#{path.join("::".freeze)}#{node.singleton ? ".".freeze : "#".freeze}#{node.name}"
    end

    # --- The specifications

    private def collect(statements, namespace)

      statements.body.each do |statement|
        case statement
        when ::Roupe::AST::LemmaNode
          path = (namespace + [statement.name].freeze).freeze
          if @lemmas.key?(path)
            error("`#{path.join("::".freeze)}` is already declared", statement.name_location)
          else
            @lemmas[path] = statement
          end
          statement.contract.each { |clause| check_clause(clause) }
        when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode
          path = (namespace + [statement.name].freeze).freeze
          unless @specified.key?(path)
            @specified[path] = ::Roupe::Linker::Specified.new(path)
          end
          specified = @specified.fetch(path)
          statement.body.body.each do |member|
            case member
            when ::Roupe::AST::DefNode
              key = [member.name, member.singleton].freeze
              if specified.method_declaration(key)
                error("`#{method_name(path, member)}` is already declared", member.name_location)
              else
                specified.declare_method(key, member)
              end
              formula = member.formula
              if formula
                check_formula(formula)
              end
              member.contract.each { |clause| check_clause(clause) }
            when ::Roupe::AST::InvariantNode, ::Roupe::AST::ConstraintNode
              check_formula(member.formula)
            when ::Roupe::AST::ModelNode
              specified.declare_model(member)
            end
          end
          collect(statement.body, path)
        end
      end
    end

    # A specification does not read the instance variables, which are of the implementation: it reads the models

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
        error("a specification does not read `#{node.name}`, which is of the implementation: declare a `model`", node.location)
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

    # --- The implementations

    private def implement(statements, namespace)
      statements.with(body: statements.body.filter_map { |statement| implemented(statement, namespace) })
    end

    # A statement of an implementation with its methods linked, or nil where it is an error
    private def implemented(statement, namespace)

      case statement
      when ::Roupe::AST::ClassNode
        path = namespace + [statement.name].freeze
        specified = @specified.key?(path)
        if specified
          superclass = statement.superclass
          if superclass
            error("the superclass of `#{path.join("::".freeze)}` is written in its specification", superclass.location)
          end
          check_header(statement, path)
        end
        statement.with(body: members(statement.body, path, specified))
      when ::Roupe::AST::ModuleNode
        path = namespace + [statement.name].freeze
        specified = @specified.key?(path)
        if specified
          check_header(statement, path)
        end
        statement.with(body: members(statement.body, path, specified))
      when ::Roupe::AST::DataNode
        path = namespace + [statement.name].freeze
        statement.with(body: members(statement.body, path, false))
      when ::Roupe::AST::ExternNode
        error("`extern` is written in a specification, a `.roupe` file".freeze, statement.location)
        nil
      when ::Roupe::AST::LemmaNode
        lemma(statement, namespace)
      else
        statement
      end
    end

    private def check_header(node, path)
      location = node.type_parameters_location
      if location
        error("the type parameters of `#{path.join("::".freeze)}` are written in its specification", location)
      end
    end

    # The members of a class or a module of an implementation, which has a specification, where `specified` is true, or
    # is internal
    private def members(statements, path, specified)

      body = statements.body.filter_map do |statement|
        case statement
        when ::Roupe::AST::DefNode
          method(statement, path, specified, statements)
        when ::Roupe::AST::MixNode, ::Roupe::AST::ImplementsNode
          if specified
            error("`#{statement.location.text}` is written in the specification of `#{path.join("::".freeze)}`", statement.location)
            nil
          else
            statement
          end
        when ::Roupe::AST::ModelNode
          if specified
            error("the model `#{statement.name}` is declared in the specification of `#{path.join("::".freeze)}`", statement.location)
            nil
          else
            statement
          end
        when ::Roupe::AST::ModelValueNode
          if specified
            @specified.fetch(path).model(statement.name)
          end
          statement
        when ::Roupe::AST::CallNode
          if specified && statement.receiver.nil? && ::Roupe::Linker::ATTRIBUTES.include?(statement.name)
            attributes(statement, path)
          end
          statement
        when ::Roupe::AST::LemmaNode
          lemma(statement, path)
        when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode, ::Roupe::AST::ExternNode
          implemented(statement, path)
        else
          statement
        end
      end
      statements.with(body: body)
    end

    # The readers and the writers of `attr_reader :name` implement the methods of the specification
    private def attributes(call, path)
      specified = @specified.fetch(path)
      call.arguments.each do |argument|
        unless argument.is_a?(::Roupe::AST::SymbolNode)
          next
        end
        names = ::Array.new()
        if call.name == :attr_reader || call.name == :attr_accessor
          names << argument.value.to_sym
        end
        if call.name == :attr_writer || call.name == :attr_accessor
          names << :"#{argument.value}="
        end
        names.each do |name|
          key = [name, false].freeze
          if specified.method_declaration(key)
            specified.implement(key)
          else
            error(
              "`#{path.join("::".freeze)}##{name}` is not in the specification of `#{path.join("::".freeze)}`: declare it there, or do not define it",
              argument.location
            )
          end
        end
      end
    end

    # A method of an implementation: the one of the specification with its body, or one that the class keeps to itself
    private def method(node, path, specified, members)
      if node.trusted
        error("`trusted` is written in a specification, a `.roupe` file".freeze, node.name_location)
      end
      unless specified
        return node
      end
      declared = @specified.fetch(path)
      key = [node.name, node.singleton].freeze
      declaration = declared.method_declaration(key)
      name = method_name(path, node)
      unless declaration
        if node.visibility == :public
          error("`#{name}` is not in the specification of `#{path.join("::".freeze)}`: declare it there, or make it `private`", node.name_location)
        end
        return node
      end
      if declared.implemented?(key)
        error("`#{name}` is already implemented", node.name_location)
        return nil
      end
      declared.implement(key)
      if declaration.modifier == :abstract
        error("`#{name}` is `abstract` in the specification, and has no body", node.name_location)
        return nil
      end
      count = @diagnostics.size
      if node.visibility != :public || node.modifier || node.final || node.pure
        error("the modifiers of `#{name}` are written in the specification", node.name_location)
      end
      type_parameters_location = node.type_parameters_location
      if type_parameters_location
        error("the type parameters of `#{name}` are written in the specification", type_parameters_location)
      end
      return_type = node.return_type
      if return_type
        error("the return type of `#{name}` is written in the specification", return_type.location)
      end
      formula = node.formula
      if formula
        error("the formula of `#{name}` is written in the specification", formula.location)
      end
      node.contract.each do |clause|
        case clause
        when ::Roupe::AST::RequiresNode
          error("`requires` of `#{name}` is written in the specification: an implementation cannot ask for more", clause.location)
        when ::Roupe::AST::RaisesNode
          error("`raises` of `#{name}` is written in the specification", clause.location)
        when ::Roupe::AST::DivergesNode
          error("`diverges` of `#{name}` is written in the specification", clause.location)
        when ::Roupe::AST::KeepsNode
          error("`#{clause.block} keeps` of `#{name}` is written in the specification: an implementation cannot ask for more", clause.location)
        when ::Roupe::AST::CallsNode
          error("`calls` is written of the methods of `extern`, whose bodies are not read".freeze, clause.location)
        when ::Roupe::AST::TakesNode
          error("`#{clause.block} takes` of `#{name}` is written in the specification, which its callers read", clause.location)
        when ::Roupe::AST::ModifiesNode
          unless declaration.trusted
            check_modifies(clause, declaration, members, name)
          end
        end
      end
      parameters = parameters(node, declaration, name)
      unless @diagnostics.size == count
        return nil
      end
      linked = node.with(
        visibility: declaration.visibility,
        modifier: declaration.modifier,
        final: declaration.final,
        pure: declaration.pure,
        trusted: declaration.trusted,
        type_parameters: declaration.type_parameters,
        type_parameters_location: declaration.type_parameters_location,
        parameters: parameters,
        return_type: declaration.return_type,
        formula: declaration.formula,
        contract: declaration.contract + node.contract
      )
      @linkage.link(declaration, linked, node)
      linked
    end

    # The specification says what a method changes, and the implementation adds `modifies` only of what it does not
    # show: the `var` instance variables that no model is, which no contract reads, and what the `modifies` of the
    # specification has, as the instance variable of a model that it names, or any of `self` where it says `self`
    private def check_modifies(clause, declaration, members, name)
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
      members.body.each do |statement|
        if statement.is_a?(::Roupe::AST::ModelValueNode)
          models[statement.variable] = statement.name
        end
      end
      members.body.each do |statement|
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
            "`modifies #{target.location.text}` of `#{name}` is not in its specification, which says what it changes: the implementation adds only the `var` instance variables that no model is",
            target.location
          )
        end
      end
    end

    # The proof of a lemma of a specification, with the types of its parameters and its clauses, or a lemma that only
    # the implementation has, which is internal. The implementation of a lemma can add `decreases`.
    private def lemma(node, namespace)
      path = (namespace + [node.name].freeze).freeze
      declaration = @lemmas[path]
      unless declaration
        return node
      end
      name = path.join("::".freeze)
      if @proved[path]
        error("`#{name}` is already proved", node.name_location)
        return nil
      end
      @proved[path] = true
      count = @diagnostics.size
      written = node.parameters.map { |parameter| parameter.name }
      declared = declaration.parameters.map { |parameter| parameter.name }
      if written != declared
        error("the parameters of `#{name}` are (#{declared.join(", ".freeze)}) in the specification", node.name_location)
      end
      typed = node.parameters.find { |parameter| parameter.type }
      if typed
        error("the types of the parameters of `#{name}` are written in the specification", typed.location)
      end
      node.contract.each do |clause|
        unless clause.is_a?(::Roupe::AST::DecreasesNode)
          keyword = clause.is_a?(::Roupe::AST::RequiresNode) ? "requires".freeze : "ensures".freeze
          error("`#{keyword}` of `#{name}` is written in the specification", clause.location)
        end
      end
      unless @diagnostics.size == count
        return nil
      end
      linked = node.with(parameters: declaration.parameters, contract: declaration.contract + node.contract)
      @linkage.link(declaration, linked, node)
      linked
    end

    # The parameters of the implementation with the types of the specification. The names are the same, because the
    # contract of the specification reads them.
    private def parameters(node, declaration, name)
      written = node.parameters
      declared = declaration.parameters
      if written.nil? && declared.nil?
        return nil
      end
      unless written && declared && names(written) == names(declared)
        expected = declared ? "(#{names(declared).join(", ".freeze)})" : "none".freeze
        error("the parameters of `#{name}` are #{expected} in the specification", (written || node).location)
        return written
      end
      typed = false
      requireds = written.requireds.each_with_index.map do |parameter, index|
        declared_parameter = declared.requireds.fetch(index)
        if parameter.is_a?(::Roupe::AST::RequiredParameterNode) && declared_parameter.is_a?(::Roupe::AST::RequiredParameterNode)
          typed ||= !parameter.type.nil?
          parameter.with(type: declared_parameter.type)
        else
          parameter
        end
      end
      optionals = written.optionals.each_with_index.map do |parameter, index|
        typed ||= !parameter.type.nil?
        other = declared.optionals.fetch(index)
        check_default(parameter, other, name)
        parameter.with(type: other.type)
      end
      rest = written.rest
      declared_rest = declared.rest
      if rest && declared_rest
        typed ||= !rest.type.nil?
        rest = rest.with(type: declared_rest.type)
      end
      keywords = written.keywords.each_with_index.map do |parameter, index|
        typed ||= !parameter.type.nil?
        other = declared.keywords.fetch(index)
        if parameter.is_a?(::Roupe::AST::OptionalKeywordParameterNode) && other.is_a?(::Roupe::AST::OptionalKeywordParameterNode)
          check_default(parameter, other, name)
        end
        parameter.with(type: other.type)
      end
      keyword_rest = written.keyword_rest
      declared_keyword_rest = declared.keyword_rest
      if keyword_rest && declared_keyword_rest
        typed ||= !keyword_rest.type.nil?
        keyword_rest = keyword_rest.with(type: declared_keyword_rest.type)
      end
      block = written.block
      declared_block = declared.block
      if block && declared_block
        typed ||= !block.type.nil? || block.escaping
        block = block.with(type: declared_block.type, escaping: declared_block.escaping)
      end
      if typed
        error("the types of the parameters of `#{name}` are written in the specification", written.location)
      end
      written.with(requireds: requireds, optionals: optionals, rest: rest, keywords: keywords, keyword_rest: keyword_rest, block: block)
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
    private def check_default(parameter, declared, name)
      unless parameter.value.location.text == declared.value.location.text
        error(
          "the default value of `#{parameter.name}` of `#{name}` is `#{declared.value.location.text}` in the specification",
          parameter.value.location
        )
      end
    end
  end
end
