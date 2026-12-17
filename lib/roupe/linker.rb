# shareable_constant_value: literal

module Roupe
  # Links the methods of the specifications, the `.roupe` files, to their bodies in the implementations, the `.roupeb`
  # files.
  #
  # A class of a specification and its implementation are the declarations of the same constant. The implementation
  # of a method writes the names of its parameters and its body, and the types and the contract are of the
  # specification, so a method of the implementation here is the two together: the declaration of the specification
  # with the names, the clauses that the implementation adds for the proof, and the body.
  #
  # A class that only the implementations declare is internal, and its methods are written with their types.
  class Linker
    # The implementations with their methods linked, and what the type checker reads of the links: the method of an
    # implementation for its declaration in a specification
    Result = Data.define(:implementations, :linkage, :diagnostics)

    # The declarations of the methods in the specifications, with the methods that implement them. The nodes are
    # compared by identity.
    class Linkage
      def initialize
        @implementations = {}.compare_by_identity
        @linked = {}.compare_by_identity
        @declarations = {}.compare_by_identity
      end

      # `written` is the method as the implementation writes it, without the types
      def link(declaration, implementation, written)
        @implementations[declaration] = implementation
        @linked[implementation] = true
        @declarations[written] = declaration
      end

      # The declarations of the methods by the methods that implement them as they are written, which the emitter reads
      attr_reader :declarations

      # The method that implements the declaration of a specification, or nil
      def implementation(declaration)
        @implementations[declaration]
      end

      # Whether the method is of an implementation, with its declaration in a specification
      def linked?(node)
        @linked.key?(node)
      end
    end

    # A class or a module of a specification, with the declarations of its methods by `[name, singleton]`, and of its
    # models by their names
    Specified = Data.define(:path, :methods, :implemented, :models, :modeled)

    ATTRIBUTES = [:attr_reader, :attr_writer, :attr_accessor]

    def self.link(specifications, implementations)
      Linker.new.link(specifications, implementations)
    end

    def initialize
      @specified = {}
      # The lemmas of the specifications by their paths, and whether each has a body in an implementation
      @lemmas = {}
      @proved = {}
      @linkage = Linkage.new
      @diagnostics = []
    end

    def link(specifications, implementations)
      specifications.each { |program| collect(program.statements, []) }
      linked = implementations.map do |program|
        program.with(statements: implement(program.statements, []))
      end
      @specified.each_value do |specified|
        specified.methods.each do |key, declaration|
          unless specified.implemented[key] || declaration.modifier == :abstract
            error("`#{method_name(specified.path, declaration)}` has no implementation", declaration.name_location)
          end
        end
        specified.models.each do |name, declared_model|
          unless specified.modeled[name]
            error(
              "the model `#{name}` of `#{specified.path.join("::")}` has no instance variable: write `model #{name} = @#{name}` in the implementation",
              declared_model.name_location
            )
          end
        end
      end
      Result.new(implementations: linked, linkage: @linkage, diagnostics: @diagnostics)
    end

    private def error(message, location)
      @diagnostics << Diagnostic.new(message: message, location: location)
    end

    private def method_name(path, node)
      "#{path.join("::")}#{node.singleton ? "." : "#"}#{node.name}"
    end

    # --- The specifications

    private def collect(statements, namespace)
      statements.body.each do |statement|
        case statement
        when AST::LemmaNode
          path = namespace + [statement.name]
          if @lemmas.key?(path)
            error("`#{path.join("::")}` is already declared", statement.name_location)
          else
            @lemmas[path] = statement
          end
          statement.contract.each { |clause| check_clause(clause) }
        when AST::ClassNode, AST::ModuleNode, AST::DataNode
          path = namespace + [statement.name]
          specified = (@specified[path] ||= Specified.new(path: path, methods: {}, implemented: {}, models: {}, modeled: {}))
          statement.body.body.each do |member|
            case member
            when AST::DefNode
              key = [member.name, member.singleton]
              if specified.methods.key?(key)
                error("`#{method_name(path, member)}` is already declared", member.name_location)
              else
                specified.methods[key] = member
              end
              formula = member.formula
              if formula
                check_formula(formula)
              end
              member.contract.each { |clause| check_clause(clause) }
            when AST::InvariantNode, AST::ConstraintNode
              check_formula(member.formula)
            when AST::ModelNode
              specified.models[member.name] ||= member
            end
          end
          collect(statement.body, path)
        end
      end
    end

    # A specification does not read the instance variables, which are of the implementation: it reads the models

    private def check_clause(clause)
      case clause
      when AST::RequiresNode, AST::EnsuresNode
        check_formula(clause.formula)
      when AST::RaisesNode
        formula = clause.formula
        if formula
          check_formula(formula)
        end
        condition = clause.condition
        if condition
          check_formula(condition)
        end
      when AST::ModifiesNode
        clause.targets.each { |target| check_formula(target) }
      when AST::DecreasesNode
        clause.terms.each { |term| check_formula(term) }
      end
    end

    private def check_formula(node)
      case node
      when AST::Spec::InstanceVariable
        error("a specification does not read `#{node.name}`, which is of the implementation: declare a `model`", node.location)
        receiver = node.receiver
        if receiver
          check_formula(receiver)
        end
      when AST::Spec::Quantifier, AST::Spec::Sum
        node.binders.each do |binder|
          domain = binder.domain
          if domain.is_a?(AST::Spec::Range)
            check_formula(domain.left)
            check_formula(domain.right)
          else
            check_formula(domain)
          end
        end
        check_formula(node.body)
      when AST::Spec::Binary
        check_formula(node.left)
        check_formula(node.right)
      when AST::Spec::Unary
        check_formula(node.operand)
      when AST::Spec::Comparison
        node.operands.each { |operand| check_formula(operand) }
      when AST::Spec::Is
        check_formula(node.subject)
      when AST::Spec::If
        check_formula(node.condition)
        check_formula(node.then_branch)
        check_formula(node.else_branch)
      when AST::Spec::Let
        check_formula(node.value)
        check_formula(node.body)
      when AST::Spec::Call
        receiver = node.receiver
        if receiver
          check_formula(receiver)
        end
        node.arguments.each { |argument| check_formula(argument) }
      when AST::Spec::Post
        check_formula(node.subject)
      when AST::Spec::Sequence, AST::Spec::Set
        node.elements.each { |element| check_formula(element) }
      when AST::Spec::Map
        node.entries.each do |entry|
          check_formula(entry.key)
          check_formula(entry.value)
        end
      when AST::Spec::Comprehension
        check_formula(node.binder.domain)
        check_formula(node.body)
      when AST::Spec::Data
        node.arguments.each { |argument| check_formula(argument) }
      end
    end

    # --- The implementations

    private def implement(statements, namespace)
      body = statements.body.filter_map do |statement|
        case statement
        when AST::ClassNode
          path = namespace + [statement.name]
          specified = @specified[path]
          if specified
            if statement.superclass
              error("the superclass of `#{path.join("::")}` is written in its specification", statement.superclass.location)
            end
            check_header(statement, path)
          end
          statement.with(body: members(statement.body, path, specified))
        when AST::ModuleNode
          path = namespace + [statement.name]
          specified = @specified[path]
          if specified
            check_header(statement, path)
          end
          statement.with(body: members(statement.body, path, specified))
        when AST::DataNode
          path = namespace + [statement.name]
          statement.with(body: members(statement.body, path, nil))
        when AST::ExternNode
          error("`extern` is written in a specification, a `.roupe` file", statement.location)
          nil
        when AST::LemmaNode
          lemma(statement, namespace)
        else
          statement
        end
      end
      statements.with(body: body)
    end

    private def check_header(node, path)
      location = node.type_parameters_location
      if location
        error("the type parameters of `#{path.join("::")}` are written in its specification", location)
      end
    end

    # The members of a class or a module of an implementation, which has a specification or is internal
    private def members(statements, path, specified)
      body = statements.body.filter_map do |statement|
        case statement
        when AST::DefNode
          method(statement, path, specified)
        when AST::MixNode, AST::ImplementsNode
          if specified
            error("`#{statement.location.text}` is written in the specification of `#{path.join("::")}`", statement.location)
            nil
          else
            statement
          end
        when AST::ModelNode
          if specified
            error("the model `#{statement.name}` is declared in the specification of `#{path.join("::")}`", statement.location)
            nil
          else
            statement
          end
        when AST::ModelValueNode
          if specified
            specified.modeled[statement.name] = true
          end
          statement
        when AST::CallNode
          if specified && statement.receiver.nil? && ATTRIBUTES.include?(statement.name)
            attributes(statement, path, specified)
          end
          statement
        when AST::LemmaNode
          lemma(statement, path)
        when AST::ClassNode, AST::ModuleNode, AST::DataNode, AST::ExternNode
          implement(AST::StatementsNode.new(body: [statement], location: statement.location), path).body[0]
        else
          statement
        end
      end
      statements.with(body: body)
    end

    # The readers and the writers of `attr_reader :name` implement the methods of the specification
    private def attributes(call, path, specified)
      call.arguments.each do |argument|
        unless argument.is_a?(AST::SymbolNode)
          next
        end
        names = []
        if call.name == :attr_reader || call.name == :attr_accessor
          names << argument.value.to_sym
        end
        if call.name == :attr_writer || call.name == :attr_accessor
          names << :"#{argument.value}="
        end
        names.each do |name|
          key = [name, false]
          if specified.methods.key?(key)
            specified.implemented[key] = true
          else
            error(
              "`#{path.join("::")}##{name}` is not in the specification of `#{path.join("::")}`: declare it there, or do not define it",
              argument.location
            )
          end
        end
      end
    end

    # A method of an implementation: the one of the specification with its body, or one that the class keeps to itself
    private def method(node, path, specified)
      if node.trusted
        error("`trusted` is written in a specification, a `.roupe` file", node.name_location)
      end
      unless specified
        return node
      end
      key = [node.name, node.singleton]
      declaration = specified.methods[key]
      name = method_name(path, node)
      unless declaration
        if node.visibility == :public
          error("`#{name}` is not in the specification of `#{path.join("::")}`: declare it there, or make it `private`", node.name_location)
        end
        return node
      end
      if specified.implemented[key]
        error("`#{name}` is already implemented", node.name_location)
        return nil
      end
      specified.implemented[key] = true
      if declaration.modifier == :abstract
        error("`#{name}` is `abstract` in the specification, and has no body", node.name_location)
        return nil
      end
      count = @diagnostics.size
      if node.visibility != :public || node.modifier || node.final || node.pure
        error("the modifiers of `#{name}` are written in the specification", node.name_location)
      end
      if node.type_parameters_location
        error("the type parameters of `#{name}` are written in the specification", node.type_parameters_location)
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
        when AST::RequiresNode
          error("`requires` of `#{name}` is written in the specification: an implementation cannot ask for more", clause.location)
        when AST::RaisesNode
          error("`raises` of `#{name}` is written in the specification", clause.location)
        when AST::DivergesNode
          error("`diverges` of `#{name}` is written in the specification", clause.location)
        when AST::KeepsNode
          error("`#{clause.block} keeps` of `#{name}` is written in the specification: an implementation cannot ask for more", clause.location)
        when AST::CallsNode
          error("`calls` is written of the methods of `extern`, whose bodies are not read", clause.location)
        when AST::TakesNode
          error("`#{clause.block} takes` is written of the methods of `extern`, whose bodies are not read", clause.location)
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

    # The proof of a lemma of a specification, with the types of its parameters and its clauses, or a lemma that only
    # the implementation has, which is internal. The implementation of a lemma can add `decreases`.
    private def lemma(node, namespace)
      path = namespace + [node.name]
      declaration = @lemmas[path]
      unless declaration
        return node
      end
      name = path.join("::")
      if @proved[path]
        error("`#{name}` is already proved", node.name_location)
        return nil
      end
      @proved[path] = true
      count = @diagnostics.size
      written = node.parameters.map { |parameter| parameter.name }
      declared = declaration.parameters.map { |parameter| parameter.name }
      if written != declared
        error("the parameters of `#{name}` are (#{declared.join(", ")}) in the specification", node.name_location)
      end
      typed = node.parameters.find { |parameter| parameter.type }
      if typed
        error("the types of the parameters of `#{name}` are written in the specification", typed.location)
      end
      node.contract.each do |clause|
        unless clause.is_a?(AST::DecreasesNode)
          keyword = clause.is_a?(AST::RequiresNode) ? "requires" : "ensures"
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
        expected = declared ? "(#{names(declared).join(", ")})" : "none"
        error("the parameters of `#{name}` are #{expected} in the specification", (written || node).location)
        return written
      end
      typed = false
      requireds = written.requireds.each_with_index.map do |parameter, index|
        typed ||= !parameter.type.nil?
        parameter.with(type: declared.requireds.fetch(index).type)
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
        if parameter.is_a?(AST::OptionalKeywordParameterNode) && other.is_a?(AST::OptionalKeywordParameterNode)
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
      names = []
      parameters.requireds.each do |parameter|
        names << (parameter.is_a?(AST::RequiredParameterNode) ? parameter.name.to_s : "(…)")
      end
      parameters.optionals.each { |parameter| names << "#{parameter.name} = …" }
      rest = parameters.rest
      if rest
        names << "*#{rest.name}"
      end
      parameters.keywords.each do |parameter|
        names << (parameter.is_a?(AST::OptionalKeywordParameterNode) ? "#{parameter.name}: …" : "#{parameter.name}:")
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
