# shareable_constant_value: literal

module Parfe
  # Writes the Ruby program of a Parfe file.
  #
  # The output is the source with edits on the locations of the nodes. The types, `let` and `var`, the contracts, and
  # the declarations only for the type checker are erased, `new`, `data`, `mix`, and `check!` are rewritten,
  # and constants are written by their absolute paths. An edit keeps the line breaks of what it replaces, so each line of the output is the line
  # of the source with the same number, and the backtraces point at the source.
  class Emitter











    # Replaces the bytes from `start_pos` to `end_pos` with `text`
    ::Parfe::Emitter::Edit = ::Data.define(:start_pos, :end_pos, :text); class ::Parfe::Emitter::Edit; def initialize(start_pos:, end_pos:, text:) = super(start_pos: start_pos, end_pos: end_pos, text: text.freeze)
    end

    # `scopes` are the namespaces from the innermost. `singleton` is true in `def self.foo`, and `load_time` is true
    # outside methods, where the code runs when the file is loaded. `frozen_fields` are the instance variables of
    # `frozen T` of the class of the code.
    ::Parfe::Emitter::Context = ::Data.define(:scopes, :singleton, :load_time, :frozen_fields); class ::Parfe::Emitter::Context; def initialize(scopes:, singleton:, load_time:, frozen_fields:) = super(scopes: scopes.freeze, singleton: singleton, load_time: load_time, frozen_fields: frozen_fields.freeze)





    end

    # Where the Ruby freezes what a place of `frozen T` takes, as the type checker reads it: a parameter of a method
    # freezes its value where the body begins, an instance variable what is assigned to it, a method what it returns,
    # a field of a `data` its value, and an annotation the value of its expression. `declarations` are the
    # declarations of the methods of the specifications, with the types, by the methods of the implementations that
    # are linked to them, by their keys (`AST.key`), `implemented` the keys of those declarations, and `fields` the instance variables of `frozen T` of the classes by
    # their paths.
    ::Parfe::Emitter::Freezing = ::Data.define(:declarations, :implemented, :fields); class ::Parfe::Emitter::Freezing; def initialize(declarations:, implemented:, fields:) = super(declarations: declarations.freeze, implemented: implemented.freeze, fields: fields.freeze)




      # The declaration of a method with its types: the one of a specification, or the method itself
      def declaration(node)
        found = declarations[::Parfe::AST.key(node)]
        found.is_a?(::Parfe::AST::DefNode) ? found : node
      end

      # Whether an implementation has the method that the specification declares
      def implemented?(node)
        implemented.key?(::Parfe::AST.key(node))
      end
    end

    # The Ruby program, the absolute paths of the constants it refers to, the ones it uses when it is loaded, the
    # namespaces it opens, the classes and modules that it creates the classes and modules with, as pairs of the
    # paths of the class and of its superclass or of a module that it mixes in, and the errors
    ::Parfe::Emitter::Result = ::Data.define(:ruby, :references, :load_references, :namespaces, :ancestors, :diagnostics); class ::Parfe::Emitter::Result; def initialize(ruby:, references:, load_references:, namespaces:, ancestors:, diagnostics:) = super(ruby: ruby.freeze, references: references.freeze, load_references: load_references.freeze, namespaces: namespaces.freeze, ancestors: ancestors.freeze, diagnostics: diagnostics.freeze)







    end


    # What stops the program where `$!` leaves the body of `ractor`, with its status where it is `exit`. A write that
    # fails here raises nothing, as it would end the Ractor only, and the program would go on.
    STOP = "($stdout.flush rescue nil); (::Kernel.warn($!.full_message) rescue nil) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)".freeze

    # The Ruby operators of the logical and arithmetic operators of specifications
    SPEC_OPERATORS = {
      :"=" => "==".freeze, :"≠" => "!=".freeze, :< => "<".freeze, :"≤" => "<=".freeze, :> => ">".freeze, :"≥" => ">=".freeze, :"∧" => "&&".freeze, :"∨" => "||".freeze,
      :+ => "+".freeze, :- => "-".freeze, :* => "*".freeze, :/ => "/".freeze, :% => "%".freeze, :"∪" => "|".freeze, :"∩" => "&".freeze
    }.freeze

    # The methods of the code of a formula that are written as operators
    INFIX = [:==, :!=, :<, :<=, :>, :>=, :+, :-, :*, :/, :%, :|, :&].freeze

    # `freezing` is of the files of the project, or of the program alone without it
    def self.emit(environment, program, freezing = nil)
      ::Parfe::Emitter.new(environment, program.location.source.content, freezing || ::Parfe::Emitter.freezing([program].freeze, nil)).emit(program)
    end

    # The places that freeze what they take in the programs, with the declarations of the methods that `linkage` links
    def self.freezing(programs, linkage)
      fields = ::Hash.new()
      programs.each { |program| ::Parfe::Emitter.collect_frozen_fields(program.statements, [].freeze, fields) }
      declarations = linkage ? linkage.declarations : ::Hash.new()
      implemented = ::Hash.new()
      declarations.each_value { |declaration| implemented[::Parfe::AST.key(declaration)] = true }
      ::Parfe::Emitter::Freezing.new(declarations: declarations, implemented: implemented, fields: fields.dup)
    end

    # The instance variables of `frozen T` of the classes in the statements, by the paths of the classes
    def self.collect_frozen_fields(statements, namespace, fields)


      statements.body.each do |statement|
        case statement
        when ::Parfe::AST::ClassNode
          path = (namespace + [statement.name].freeze).freeze
          statement.body.body.each do |member|
            if member.is_a?(::Parfe::AST::InstanceVariableDeclarationNode) && ::Parfe::AST::Types.freezing?(member.type)
              fields[path] = ((fields[path] || ([].freeze)) + [member.name].freeze).freeze
            end
          end
          ::Parfe::Emitter.collect_frozen_fields(statement.body, path, fields)
        when ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode
          ::Parfe::Emitter.collect_frozen_fields(statement.body, namespace + [statement.name].freeze, fields)
        end
      end
    end

    def initialize(environment, content, freezing); content.freeze
      @environment = environment
      @content = (content).freeze
      @freezing = freezing
      @boundaries = environment.exception_boundaries
      @edits = ::Array.new()
      @references = ::Array.new()
      @load_references = ::Array.new()
      @namespaces = ::Array.new()
      @ancestors = ::Array.new()
      @diagnostics = ::Array.new()
    end

    def emit(program)

      top = ::Parfe::Environment::Scope.new(namespace: [].freeze, imports: {}.freeze)
      body(program.statements, ::Parfe::Emitter::Context.new(scopes: [top].freeze, singleton: false, load_time: true, frozen_fields: [].freeze))
      ::Parfe::Emitter::Result.new(
        ruby: apply,
        references: @references.uniq,
        load_references: @load_references.uniq,
        namespaces: @namespaces.uniq,
        ancestors: @ancestors.uniq,
        diagnostics: @diagnostics.dup
      )
    end

    # --- Nodes

    # The statements of a file or a declaration, where `import` adds names for the statements after it
    private def body(statements, context)

      current = context
      statements.body.each do |statement|
        if statement.is_a?(::Parfe::AST::ImportNode)
          current = import(statement, current)
        end
        visit(statement, current)
      end
    end

    private def visit(node, context)


      case node
      when ::Parfe::AST::ConstantReadNode, ::Parfe::AST::ConstantPathNode
        constant(node, context)
      when ::Parfe::AST::NewNode
        new_instance(node, context)
      when ::Parfe::AST::AnnotationNode
        visit(node.expression, context)
        if ::Parfe::AST::Types.freezing?(node.type) && !literal?(node.expression)
          insert(node.expression.location.start_pos, "(".freeze)
          replace(node.expression.location.end_pos, node.location.end_pos, ").freeze".freeze)
        else
          erase(node.expression.location.end_pos, node.location.end_pos)
        end
      when ::Parfe::AST::InstanceVariableWriteNode
        visit(node.value, context)
        if !context.singleton && !context.load_time && context.frozen_fields.include?(node.name)
          freeze_value(node.value)
        end
      when ::Parfe::AST::LocalVariableDeclarationNode
        erase(node.location.start_pos, node.target.location.start_pos)
        visit(node.value, context)
      when ::Parfe::AST::ArrayNode, ::Parfe::AST::HashNode, ::Parfe::AST::StringNode
        literal_parts(node, context)
        edges = literal_edges(node)
        edges.each { |position, text| insert(position, text) }
      when ::Parfe::AST::InterpolatedStringNode
        literal_parts(node, context)
        if literal?(node)
          edges = literal_edges(node)
          edges.each { |position, text| insert(position, text) }
        end
      when ::Parfe::AST::InterpolatedSymbolNode, ::Parfe::AST::InterpolatedRegularExpressionNode
        literal_parts(node, context)
      when ::Parfe::AST::CallNode
        receiver = node.receiver
        if receiver && literal?(receiver) && node.name == :freeze && node.arguments.empty? && node.block.nil?
          # `[a, b].freeze` is frozen once, with the words of `%w[a b]`
          literal_parts(receiver, context)
          if receiver.is_a?(::Parfe::AST::ArrayNode)
            words = words_freeze(receiver)
            unless words.empty?
              insert(receiver.location.end_pos, words)
            end
          end
        else
          visit(receiver, context)
        end
        erase_location(node.type_arguments_location)
        visit(node.arguments, context)
        visit(node.block, context)
      when ::Parfe::AST::BlockNode, ::Parfe::AST::LambdaNode
        parameters = node.parameters
        if parameters
          visit_parameters(parameters, context)
        end
        visit(node.body, context)
      when ::Parfe::AST::DefNode
        method_definition(node, context)
      when ::Parfe::AST::ClassNode
        class_definition(node, context)
      when ::Parfe::AST::ModuleNode
        if node.visibility != :public
          replace(node.location.start_pos, node.name_location.start_pos, "module ".freeze)
        end
        erase_location(node.type_parameters_location)
        namespace(node.name, node.body, context)
      when ::Parfe::AST::DataNode
        data_definition(node, context)
      when ::Parfe::AST::MixNode
        # The module is needed when the file is loaded, but not its methods
        path = resolve_type(node.type, context.with(load_time: false))
        if path
          @ancestors << [context.scopes.fetch(0).namespace, path].freeze
          replace(node.location.start_pos, node.location.end_pos, "#{node.kind == :prepend ? "prepend".freeze : "include".freeze} #{absolute(path)}")
        end
      when ::Parfe::AST::RactorNode
        ractor_node(node, context)
      when ::Parfe::AST::StatementsNode
        statements(node, context)
      when ::Parfe::AST::WhileNode, ::Parfe::AST::UntilNode
        erase_location_lines(node.contract_location)
        visit(node.predicate, context)
        visit(node.statements, context)
      when ::Parfe::AST::BeginNode
        pass_unchecked(node)
        node.to_h.each_value { |value| visit(value, context) }
      when ::Parfe::AST::AssertNode
        # Where a statement is needed, as in `assert x if c`
        replace(node.location.start_pos, node.location.end_pos, "nil".freeze)
      when ::Parfe::AST::CheckNode
        check(node, context)
      when ::Array
        elements = node.dup
        elements.each { |element| visit(element, context) }
      when ::Parfe::Location
        nil
      # The declarations that do not exist at runtime
      when ::Parfe::AST::InstanceVariableDeclarationNode, ::Parfe::AST::ConstantDeclarationNode,
        ::Parfe::AST::InterfaceNode, ::Parfe::AST::TypeAliasNode, ::Parfe::AST::ImplementsNode,
        ::Parfe::AST::SelfTypeNode, ::Parfe::AST::ExternNode, ::Parfe::AST::ImportNode, ::Parfe::AST::InvariantNode,
        ::Parfe::AST::ConstraintNode, ::Parfe::AST::ModelNode, ::Parfe::AST::ModelValueNode,
        ::Parfe::AST::MeasureNode, ::Parfe::AST::LemmaNode, ::Parfe::AST::ModelDataNode
        erase_lines(node.location.start_pos, node.location.end_pos)
      when ::Data
        node.to_h.each_value { |value| visit(value, context) }
      end
    end

    # An exception that is not checked, or that is not a `StandardError`, passes the `rescue` clauses: Parfe guarantees
    # nothing after it, and `rescue StandardError` takes the checked exceptions only. A clause before the first
    # one takes it and raises it again, with its backtrace. An `ensure` clause runs for it, as in Ruby. The nearest of
    # the ancestors of the class of the exception where the mark changes, `unchecked` or not, says whether it is
    # checked, as `Psych::Exception` of `RuntimeError`. The code reads a class of the program or of a library only where
    # it is defined: a file does not know whether the program has loaded the files and the libraries that define it.
    private def pass_unchecked(node)

      first = node.rescue_clauses.first
      if first
        unchecked = @boundaries.unchecked.map { |path| boundary_class(path) }.join(", ".freeze)
        marked = (@boundaries.unchecked + @boundaries.checked).map { |path| boundary_class(path) }.join(", ".freeze)
        passing = "!$!.is_a?(::StandardError) || [#{unchecked}].include?($!.class.ancestors.find { |ancestor| [#{marked}].include?(ancestor) })"
        start = first.location.start_pos
        replace(start, start + "rescue".freeze.bytesize, "rescue *((#{passing}) ? [::Exception] : []); ::Kernel.raise; rescue")
      end
    end

    # A class where the mark of the exceptions changes, which is not there where the code does not define it: one of
    # the core is defined everywhere
    private def boundary_class(path)
      name = absolute(path)
      @environment.core?(path) ? name : "*(defined?(#{name}) ? [#{name}] : [])"
    end

    # `Foo`, `A::B`, and `::A::B` are written by their absolute paths
    private def constant(node, context)

      names, first = constant_names(node)
      path =
        case first
        when nil
          resolve(names, true, node.location, context)
        when ::Parfe::AST::ConstantReadNode
          resolve([first.name].freeze + names, false, node.location, context)
        else
          # `expression::Name` is left as it is
          visit(first, context)
          return
        end
      if path
        replace(node.location.start_pos, node.location.end_pos, absolute(path))
      end
    end

    # The names of `A::B::C` after the first, and what is before them: `A`, nil of `::B::C`, or another expression
    private def constant_names(node)
      names = ::Array.new()
      current = node
      while current.is_a?(::Parfe::AST::ConstantPathNode)

        names.unshift(current.name)
        current = current.parent
      end
      [names.freeze, current].freeze
    end

    # `new C(...)` is `::C.new(...)`, and `new self(...)` is `self.class.new(...)`, or `self.new(...)` in `def self.foo`
    private def new_instance(node, context)

      ty = node.type
      replacement =
        case ty
        when ::Parfe::AST::Types::Self
          context.singleton ? "self.new".freeze : "self.class.new".freeze
        when ::Parfe::AST::Types::Name
          path = resolve_type(ty, context)
          path ? "#{absolute(path)}.new" : nil
        else
          error("`new` needs a class".freeze, ty.location)
          nil
        end
      if replacement
        replace(node.location.start_pos, ty.location.end_pos, replacement)
      end
      visit(node.arguments, context)
      visit(node.block, context)
    end

    private def method_definition(node, context)

      # An abstract method and a method of `extern` have no body, and one that is written by its formula in a
      # specification has another where an implementation has it
      written = node.body
      if written.nil? || @freezing.implemented?(node)
        erase_lines(node.location.start_pos, node.location.end_pos)
        return
      end
      prefix =
        if node.visibility == :public
          "def ".freeze
        elsif node.singleton && node.visibility == :private
          # `private` takes a method of the instances, and fails with the name of a method of the class
          "private_class_method def ".freeze
        else
          "#{node.visibility} def "
        end
      replace(node.location.start_pos, node.name_location.start_pos, node.singleton ? prefix + "self.".freeze : prefix)
      erase_location(node.type_parameters_location)
      inner = context.with(singleton: node.singleton, load_time: false)
      parameters = node.parameters
      if parameters
        visit_parameters(parameters, inner)
      end
      signature_end = parameters ? parameters.location.end_pos : (node.type_parameters_location || node.name_location).end_pos
      # The parameters of `frozen T` are frozen where the body begins, in the line of the signature
      declaration = @freezing.declaration(node)
      declared = declaration.parameters
      frozen_names = declared ? frozen_parameters(declared) : ([].freeze)
      unless frozen_names.empty?
        insert(signature_end, frozen_names.map { |name| "; #{name}.freeze" }.join)
      end
      # The return type and the formula, from the end of the signature before `→`
      erased = node.formula || node.return_type
      if erased
        erase(signature_end, erased.location.end_pos)
      end
      erase_location_lines(node.contract_location)
      if written.is_a?(::Parfe::AST::DefinitionNode)
        code = generated_statements(written.statements, inner)
        if code
          returned = ::Parfe::AST::Types.freezing?(declaration.return_type) ? "(#{code}).freeze" : code
          insert(signature_end, written.written ? "; #{returned}" : "; #{returned}; end")
        end
        return
      end
      visit(written, inner)
      # A method of `frozen T` freezes what it returns
      if ::Parfe::AST::Types.freezing?(declaration.return_type)
        freeze_values(written)
        freeze_returns(written)
      end
    end

    # --- The code of the formulas

    # The Ruby of the code that a method is written by with its formula, in one line, as its nodes are at the locations of
    # the formula. nil is after an error.
    private def generated_statements(node, context)


      statements = node.body.map { |statement| generated(statement, context) }
      statements.include?(nil) ? nil : statements.join("; ".freeze)
    end

    private def generated(node, context)


      case node
      when ::Parfe::AST::NilNode
        "nil".freeze
      when ::Parfe::AST::TrueNode
        "true".freeze
      when ::Parfe::AST::FalseNode
        "false".freeze
      when ::Parfe::AST::SelfNode
        "self".freeze
      when ::Parfe::AST::IntegerNode
        node.value.to_s
      when ::Parfe::AST::SymbolNode
        node.value.inspect
      when ::Parfe::AST::LocalVariableReadNode
        node.name.to_s
      when ::Parfe::AST::LocalVariableDeclarationNode
        target = node.target
        value = generated(node.value, context)
        value && target.is_a?(::Parfe::AST::LocalVariableTargetNode) ? "#{target.name} = #{value}" : nil
      when ::Parfe::AST::ParenthesesNode
        body = node.body
        code = body ? generated_statements(body, context) : nil
        code && "(#{code})"
      when ::Parfe::AST::AndNode
        left = generated(node.left, context)
        right = generated(node.right, context)
        left && right && "(#{left} && #{right})"
      when ::Parfe::AST::OrNode
        left = generated(node.left, context)
        right = generated(node.right, context)
        left && right && "(#{left} || #{right})"
      when ::Parfe::AST::IfNode
        condition = generated(node.predicate, context)
        branch = generated_statements(node.statements, context)
        subsequent = node.subsequent
        other =
          case subsequent
          when ::Parfe::AST::ElseNode
            generated_statements(subsequent.statements, context)
          when ::Parfe::AST::IfNode
            generated(subsequent, context)
          else
            nil
          end
        condition && branch && other && "(if #{condition} then #{branch} else #{other} end)"
      when ::Parfe::AST::ConstantReadNode, ::Parfe::AST::ConstantPathNode
        generated_constant(node, context)
      when ::Parfe::AST::NewNode
        ty = node.type
        path = ty.is_a?(::Parfe::AST::Types::Name) ? resolve_type(ty, context) : nil
        arguments = node.arguments.map { |argument| generated(argument, context) }
        path && !arguments.include?(nil) ? "#{absolute(path)}.new(#{arguments.join(", ".freeze)})" : nil
      when ::Parfe::AST::ArrayNode
        elements = node.elements.map { |element| generated(element, context) }
        elements.include?(nil) ? nil : "[#{elements.join(", ".freeze)}].freeze"
      when ::Parfe::AST::SetNode
        elements = node.elements.map { |element| generated(element, context) }
        elements.include?(nil) ? nil : "::Set[#{elements.join(", ".freeze)}].freeze"
      when ::Parfe::AST::CallNode
        generated_call(node, context)
      else
        error("`#{node.location.text}` is not computed by the Ruby", node.location)
        nil
      end
    end

    private def generated_constant(node, context)

      names, first = constant_names(node)
      path = resolve(first.is_a?(::Parfe::AST::ConstantReadNode) ? [first.name].freeze + names : names, first.nil?, node.location, context)
      path ? absolute(path) : nil
    end

    # A call with a receiver, `self` where the formula writes none, so that no local variable is in its place. The
    # operators are in parentheses.
    private def generated_call(node, context)


      receiver = node.receiver
      subject = receiver ? generated(receiver, context) : "self".freeze
      arguments = node.arguments.map { |argument| generated(argument, context) }
      if subject.nil? || arguments.include?(nil)
        return nil
      end
      first = arguments[0]
      block = node.block
      if block.is_a?(::Parfe::AST::BlockNode)
        parameter = block.parameters&.requireds&.first
        body = block.body
        code = body.is_a?(::Parfe::AST::StatementsNode) ? generated_statements(body, context) : nil
        return code && parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? "#{subject}.#{node.name} { |#{parameter.name}| #{code} }" : nil
      end
      if node.name == :! || node.name == :-@
        return "(#{node.name == :! ? "!".freeze : "-".freeze}#{subject})"
      end
      if first && arguments.size == 1 && ::Parfe::Emitter::INFIX.include?(node.name)
        return "(#{subject} #{node.name} #{first})"
      end
      arguments.empty? ? "#{subject}.#{node.name}" : "#{subject}.#{node.name}(#{arguments.join(", ".freeze)})"
    end

    # The names of the parameters of `frozen T`, but the rest, which are arrays that the call creates
    private def frozen_parameters(node)
      names = ::Array.new()
      node.requireds.each do |parameter|
        if parameter.is_a?(::Parfe::AST::RequiredParameterNode) && ::Parfe::AST::Types.freezing?(parameter.type)
          names << parameter.name
        end
      end
      node.optionals.each do |parameter|
        if ::Parfe::AST::Types.freezing?(parameter.type)
          names << parameter.name
        end
      end
      node.keywords.each do |parameter|
        if ::Parfe::AST::Types.freezing?(parameter.type)
          names << parameter.name
        end
      end
      names
    end

    # Freezes the value of the expression, which is not a jump: `(e).freeze`, but a literal, which is frozen
    private def freeze_value(node)

      if literal?(node)
        return
      end
      insert(node.location.start_pos, "(".freeze)
      insert(node.location.end_pos, ").freeze".freeze)
    end

    # An array, a hash, or a string literal, which the Ruby freezes where it is written: a string without interpolation,
    # and one of literals written next to each other, `"a" "b"`
    private def literal?(node)
      case node
      when ::Parfe::AST::ArrayNode, ::Parfe::AST::HashNode, ::Parfe::AST::StringNode
        true
      when ::Parfe::AST::InterpolatedStringNode
        node.parts.all? { |part| part.is_a?(::Parfe::AST::StringNode) }
      else
        false
      end
    end

    # Visits what a literal has, without the strings that are parts of it: the literal parts of an interpolation, and
    # the words of `%w[a b]`, which `words_freeze` freezes
    private def literal_parts(node, context)

      case node
      when ::Parfe::AST::ArrayNode
        words = words?(node)
        node.elements.each do |element|
          unless words && element.is_a?(::Parfe::AST::StringNode)
            visit(element, context)
          end
        end
      when ::Parfe::AST::HashNode
        visit(node.elements, context)
      when ::Parfe::AST::InterpolatedStringNode, ::Parfe::AST::InterpolatedSymbolNode, ::Parfe::AST::InterpolatedRegularExpressionNode
        node.parts.each do |part|
          unless part.is_a?(::Parfe::AST::StringNode)
            visit(part, context)
          end
        end
      end
    end

    # `%w[a b]` and `%W[a b]`, whose words are strings that the Ruby does not freeze
    private def words?(node)
      text = node.location.text
      text.start_with?("%w".freeze) || text.start_with?("%W".freeze)
    end

    # What freezes the words of `%w[a b]` that are literals, after it: `%W[a#{b}]` has a word with interpolation, a new
    # string
    private def words_freeze(node)
      unless words?(node)
        return "".freeze
      end
      literals = ::Array.new()
      node.elements.each_with_index do |element, index|
        if element.is_a?(::Parfe::AST::StringNode)
          literals << index
        end
      end
      if literals.empty?
        "".freeze
      elsif literals.size == node.elements.size
        ".each(&:freeze)".freeze
      else
        (".each_with_index { |word, index| word.freeze if [#{literals.join(", ".freeze)}].include?(index) }").freeze
      end
    end

    # The insertions that freeze the literal: `.freeze` after it, and the brackets of one that has none, as the values
    # of `a, b = 1, 2` and the keywords of `[a: 1]`. A heredoc is frozen after `<<~EOS`, where its location ends.
    private def literal_edges(node)
      case node
      when ::Parfe::AST::ArrayNode
        first = node.elements.first
        if first && first.location.start_pos == node.location.start_pos
          [[node.location.start_pos, "[".freeze].freeze, [node.location.end_pos, "].freeze".freeze].freeze].freeze
        else
          [[node.location.end_pos, "#{words_freeze(node)}.freeze".freeze].freeze].freeze
        end
      when ::Parfe::AST::HashNode
        first = node.elements.first
        if first && first.location.start_pos == node.location.start_pos
          [[node.location.start_pos, "{".freeze].freeze, [node.location.end_pos, "}.freeze".freeze].freeze].freeze
        else
          [[node.location.end_pos, ".freeze".freeze].freeze].freeze
        end
      else
        [[node.location.end_pos, ".freeze".freeze].freeze].freeze
      end
    end

    # The Ruby of a default value of a field, a literal, whose arrays, hashes, and strings are frozen
    private def default_text(node)
      edges = ::Array.new()
      collect_literal_edges(node, edges)
      text = node.location.text.b
      start = node.location.start_pos
      # From the last, so that the offsets of the others stay
      order = (0...edges.size).to_a.sort_by do |index|
        position, _inserted = edges.fetch(index)
        [-position, -index].freeze
      end
      order.each do |index|
        position, inserted = edges.fetch(index)
        offset = position - start
        text = (text.byteslice(0, offset) || "".freeze) + inserted.b + (text.byteslice(offset, text.bytesize - offset) || "".freeze)
      end
      encoded = text.dup
      encoded.force_encoding(::Encoding::UTF_8)
      encoded
    end

    private def collect_literal_edges(node, edges)


      case node
      when ::Parfe::AST::ArrayNode
        edges.concat(literal_edges(node))
        words = words?(node)
        node.elements.each do |element|
          unless words
            collect_literal_edges(element, edges)
          end
        end
      when ::Parfe::AST::HashNode
        edges.concat(literal_edges(node))
        node.elements.each { |element| collect_literal_edges(element, edges) }
      when ::Parfe::AST::StringNode
        edges.concat(literal_edges(node))
      when ::Parfe::AST::AssocNode
        collect_literal_edges(node.key, edges)
        collect_literal_edges(node.value, edges)
      end
    end

    # Freezes the values that the statements give as their value: of their last statement, of the branches of an `if`
    # or a `case` there, and of the body and the `rescue` clauses of a `begin`. A jump gives none.
    private def freeze_values(node)


      case node
      when nil, ::Parfe::AST::ReturnNode, ::Parfe::AST::BreakNode, ::Parfe::AST::NextNode, ::Parfe::AST::WhileNode,
           ::Parfe::AST::UntilNode, ::Parfe::AST::AssertNode
        nil
      when ::Parfe::AST::StatementsNode
        body = node.body
        if body.size > 0
          freeze_values(body.fetch(body.size - 1))
        end
      when ::Parfe::AST::ParenthesesNode
        freeze_values(node.body)
      when ::Parfe::AST::BeginNode
        else_clause = node.else_clause
        freeze_values(else_clause ? else_clause.statements : node.statements)
        node.rescue_clauses.each { |clause| freeze_values(clause.statements) }
      when ::Parfe::AST::IfNode
        freeze_values(node.statements)
        freeze_values(node.subsequent)
      when ::Parfe::AST::ElseNode
        freeze_values(node.statements)
      when ::Parfe::AST::UnlessNode
        freeze_values(node.statements)
        freeze_values(node.else_clause)
      when ::Parfe::AST::CaseNode
        node.conditions.each { |condition| freeze_values(condition.statements) }
        freeze_values(node.else_clause)
      else
        freeze_value(node)
      end
    end

    # Freezes the values of the `return`s of the method, which its blocks have too, but not its lambdas
    private def freeze_returns(node)


      case node
      when ::Parfe::AST::ReturnNode
        value = node.value
        if value
          freeze_returns(value)
          freeze_value(value)
        end
      when ::Parfe::AST::LambdaNode, ::Parfe::AST::DefNode, ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode
        nil
      when ::Array
        elements = node.dup
        elements.each { |element| freeze_returns(element) }
      when ::Parfe::Location
        nil
      when ::Data
        node.to_h.each_value { |value| freeze_returns(value) }
      end
    end

    # The type of a parameter is erased from the end of its name or its default value
    private def visit_parameters(node, context)

      node.requireds.each do |parameter|
        if parameter.is_a?(::Parfe::AST::RequiredParameterNode)
          erase_annotation(parameter.name_location, parameter.type)
        end
      end
      node.optionals.each do |parameter|
        visit(parameter.value, context)
        erase_annotation(parameter.value.location, parameter.type)
      end
      rest = node.rest
      if rest
        erase_annotation(rest.name_location, rest.type)
      end
      node.keywords.each do |parameter|
        case parameter
        when ::Parfe::AST::RequiredKeywordParameterNode
          erase_annotation(parameter.name_location, parameter.type)
        when ::Parfe::AST::OptionalKeywordParameterNode
          visit(parameter.value, context)
          erase_annotation(parameter.value.location, parameter.type)
        end
      end
      keyword_rest = node.keyword_rest
      if keyword_rest
        erase_annotation(keyword_rest.name_location, keyword_rest.type)
      end
      block = node.block
      if block
        if block.escaping
          erase(block.location.start_pos, block.operator_location.start_pos)
        end
        erase_annotation(block.name_location, block.type)
      end
    end

    private def class_definition(node, context)

      if node.visibility != :public || node.unchecked
        replace(node.location.start_pos, node.name_location.start_pos, "class ".freeze)
      end
      erase_location(node.type_parameters_location)
      superclass = node.superclass
      if superclass
        # The superclass is evaluated outside the class body, where it is needed but not its methods
        path = resolve_type(superclass, context.with(load_time: false))
        if path
          @ancestors << [(context.scopes.fetch(0).namespace + [node.name].freeze).freeze, path].freeze
          replace(superclass.location.start_pos, superclass.location.end_pos, absolute(path))
        end
      end
      namespace(node.name, node.body, context)
    end

    private def namespace(name, statements, context)

      path = (context.scopes.fetch(0).namespace + [name].freeze).freeze
      @namespaces << path
      body(statements, inner_context(path, context))
    end

    private def inner_context(path, context); path.freeze
      scope = ::Parfe::Environment::Scope.new(namespace: path, imports: {}.freeze)
      ::Parfe::Emitter::Context.new(scopes: [scope].freeze + context.scopes, singleton: false, load_time: true, frozen_fields: @freezing.fields[path] || ([].freeze))
    end

    # `data Point(x :: Integer, note :: String?)` is `::Point = ::Data.define(:x, :note); class ::Point` in one line,
    # with the visibility of the fields, and an `initialize` that takes the fields as keywords, with the default values
    # of the fields and nil of those that can be nil, and freezes the values of the fields of `frozen T`. A default
    # value is a literal, which `initialize` creates for each object, and which keeps its line breaks.
    private def data_definition(node, context)

      path = (context.scopes.fetch(0).namespace + [node.name].freeze).freeze
      name = absolute(path)
      header = "#{name} = ::Data.define(#{node.fields.map { |field| ":#{field.name}" }.join(", ".freeze)}); class #{name}"
      defaults = node.fields.filter_map do |field|
        value = field.value
        if value
          "#{field.name}: #{default_text(value)}, "
        elsif ::Parfe::AST::Types.nilable?(field.type)
          "#{field.name}: nil, "
        end
      end
      # A field of `frozen T` freezes its value
      frozen_fields = node.fields.select { |field| ::Parfe::AST::Types.freezing?(field.type) }
      if (!frozen_fields.empty? || !defaults.empty?) && node.fields.none? { |field| ::Parfe::Lexer::RUBY_KEYWORDS.include?(field.name.to_s) }
        # The fields are the keywords of `initialize`, which Ruby passes without a hash, as `Data` does
        parameters = node.fields.map do |field|
          value = field.value
          if value
            "#{field.name}: #{default_text(value)}"
          elsif ::Parfe::AST::Types.nilable?(field.type)
            "#{field.name}: nil"
          else
            "#{field.name}:"
          end
        end
        arguments = node.fields.map { |field| frozen_fields.include?(field) ? "#{field.name}: #{field.name}.freeze" : "#{field.name}: #{field.name}" }
        header += "; def initialize(#{parameters.join(", ".freeze)}) = super(#{arguments.join(", ".freeze)})"
      elsif !frozen_fields.empty?
        given = defaults.empty? ? "".freeze : "fields = { #{defaults.join}**fields }; "
        freezing = frozen_fields.map { |field| "#{field.name}: fields.fetch(:#{field.name}).freeze" }
        header += "; def initialize(**fields); #{given}super(**fields, #{freezing.join(", ".freeze)}); end"
      elsif !defaults.empty?
        header += "; def initialize(**fields) = super(#{defaults.join}**fields)"
      end
      node.fields.each do |field|
        if field.visibility != :public
          header += "; #{field.visibility} :#{field.name}"
        end
      end
      newlines = (@content.byteslice(node.location.start_pos, node.fields_location.end_pos - node.location.start_pos) || "".freeze).count("\n".freeze)
      @edits << ::Parfe::Emitter::Edit.new(
        start_pos: node.location.start_pos, end_pos: node.fields_location.end_pos, text: header + "\n".freeze * (newlines - header.count("\n".freeze))
      )
      # `private new` is for the type checker: `new` stays public, because `::Point.new` in the class needs it
      new_visibility = node.new_visibility_location
      if new_visibility
        erase_lines(new_visibility.start_pos, new_visibility.end_pos)
      end
      @namespaces << path
      body(node.body, inner_context(path, context))
    end

    # `assert` is erased, unless it is the last statement, whose value is the value of the statements
    private def statements(node, context)

      last = node.body.size - 1
      node.body.each_with_index do |statement, index|
        if statement.is_a?(::Parfe::AST::AssertNode) && index < last
          erase_lines(statement.location.start_pos, statement.location.end_pos)
        else
          visit(statement, context)
        end
      end
    end

    # `check! φ` is `raise "check! failed: φ" unless φ` in Ruby
    private def check(node, context)

      condition = ruby_formula(node.formula, context)
      unless condition
        return
      end
      message = "check! failed: #{node.formula.location.text.gsub(/\s+/, " ".freeze)}"
      replace(node.location.start_pos, node.location.end_pos, "raise #{message.inspect} unless #{condition}")
    end

    # The Ruby expression of a formula, or nil after reporting an error
    private def ruby_formula(node, context)


      case node
      when ::Parfe::AST::Spec::Quantifier
        body = ruby_formula(node.body, context)
        domains = node.binders.map { |binder| ruby_domain(binder.domain, context) }
        if body.nil? || domains.include?(nil)
          return nil
        end
        method = node.kind == :forall ? "all?".freeze : "any?".freeze
        formula = body
        index = node.binders.size - 1
        while index >= 0

          formula = "#{domains.fetch(index)}.#{method} { |#{node.binders.fetch(index).name}| #{formula} }"
          index -= 1
        end
        formula
      when ::Parfe::AST::Spec::Binary
        left = ruby_formula(node.left, context)
        right = ruby_formula(node.right, context)
        if left.nil? || right.nil?
          return nil
        end
        case node.operator
        when :"⇒" then "(!#{left} || #{right})"
        when :"⇔" then "(#{left} == #{right})"
        when :"∈" then "#{right}.include?(#{left})"
        when :"∉" then "!#{right}.include?(#{left})"
        when :"⊆" then "#{left}.subset?(#{right})"
        else "(#{left} #{::Parfe::Emitter::SPEC_OPERATORS.fetch(node.operator)} #{right})"
        end
      when ::Parfe::AST::Spec::Unary
        operand = ruby_formula(node.operand, context)
        operand && (node.operator == :- ? "(-#{operand})" : "!#{operand}")
      when ::Parfe::AST::Spec::Comparison
        operands = node.operands.map { |operand| ruby_formula(operand, context) }
        if operands.include?(nil)
          return nil
        end
        comparisons = node.operators.each_with_index.map do |operator, index|
          "#{operands.fetch(index)} #{::Parfe::Emitter::SPEC_OPERATORS.fetch(operator)} #{operands.fetch(index + 1)}"
        end
        "(#{comparisons.join(" && ".freeze)})"
      when ::Parfe::AST::Spec::Is
        subject = ruby_formula(node.subject, context)
        path = resolve_type(node.type, context)
        subject && path && "#{subject}.is_a?(#{absolute(path)})"
      when ::Parfe::AST::Spec::If
        parts = [node.condition, node.then_branch, node.else_branch].freeze.map { |part| ruby_formula(part, context) }
        parts.include?(nil) ? nil : "(#{parts.fetch(0)} ? #{parts.fetch(1)} : #{parts.fetch(2)})"
      when ::Parfe::AST::Spec::Let
        value = ruby_formula(node.value, context)
        body = ruby_formula(node.body, context)
        value && body && "->(#{node.name}) { #{body} }.call(#{value})"
      when ::Parfe::AST::Spec::Call
        ruby_call(node, context)
      when ::Parfe::AST::Spec::RubyExpression
        "(#{emitted_text(node.expression, context)})"
      when ::Parfe::AST::Spec::Variable
        node.name.to_s
      when ::Parfe::AST::Spec::InstanceVariable
        node.name.to_s
      when ::Parfe::AST::Spec::Literal
        node.value.inspect
      when ::Parfe::AST::Spec::Constant
        path = resolve_type(node.type, context)
        path && absolute(path)
      when ::Parfe::AST::Spec::Nil
        "nil".freeze
      when ::Parfe::AST::Spec::Self
        "self".freeze
      when ::Parfe::AST::Spec::EmptySet
        "::Set[]".freeze
      else
        error("`#{node.location.text}` cannot be checked when the program runs", node.location)
        nil
      end
    end

    # `0...n` or a set
    private def ruby_domain(domain, context)


      unless domain.is_a?(::Parfe::AST::Spec::Range)
        return ruby_formula(domain, context)
      end
      left = ruby_formula(domain.left, context)
      right = ruby_formula(domain.right, context)
      left && right && "(#{left}#{domain.exclude_end ? "...".freeze : "..".freeze}#{right})"
    end

    private def ruby_call(node, context)


      if node.model
        error("`#{node.location.text}` is a model, which cannot be checked when the program runs", node.location)
        return nil
      end
      arguments = node.arguments.map { |argument| ruby_formula(argument, context) }
      if arguments.include?(nil)
        return nil
      end
      receiver = node.receiver
      if receiver.nil?
        return "#{node.name}(#{arguments.join(", ".freeze)})"
      end
      receiver_text = ruby_formula(receiver, context)
      unless receiver_text
        return nil
      end
      if node.name == :[]
        return "#{receiver_text}[#{arguments.fetch(0)}]"
      end
      arguments.empty? ? "#{receiver_text}.#{node.name}" : "#{receiver_text}.#{node.name}(#{arguments.join(", ".freeze)})"
    end

    # The Ruby of a node with its edits, which are applied to its text here and not to the whole output
    private def emitted_text(node, context)

      count = @edits.size
      visit(node, context)
      edits = @edits.slice!(count, @edits.size - count) || ::Array.new()
      start_pos = node.location.start_pos
      output = "".freeze.dup
      position = start_pos
      sorted = edits.sort_by { |edit| edit.start_pos }
      sorted.each do |edit|
        output << (@content.byteslice(position, edit.start_pos - position) || "".freeze)
        output << edit.text
        position = edit.end_pos
      end
      output << (@content.byteslice(position, node.location.end_pos - position) || "".freeze)
      output.gsub(/\s*\n\s*/, " ".freeze)
    end

    # `ractor [n, xs] { ... }` is `::Ractor.new(n, xs) { |n, xs| ... }`, whose parameters are the copies of the variables.
    # An exception that leaves the body, which is not checked, stops the program, and not that Ractor only, as another
    # Ractor can wait for its messages, which do not come.
    private def ractor_node(node, context)

      list = node.list_location
      replace(node.location.start_pos, list.start_pos + 1, "::Ractor.new(".freeze)
      replace(list.end_pos - 1, list.end_pos, ")".freeze)
      parameters = node.variables.empty? ? "".freeze : " |#{node.variables.map { |variable| variable.name }.join(", ".freeze)}|"
      opening = node.opening_location.end_pos
      replace(opening, opening, "#{parameters} begin; begin;")
      closing = node.closing_location.start_pos
      replace(closing, closing, "; end; rescue ::Exception; #{::Parfe::Emitter::STOP}; end ")
      visit(node.body, context)
    end

    # `import A::B` adds `B` to the innermost scope
    private def import(node, context)

      namespace = node.namespace
      names = ::Array.new()
      while namespace.is_a?(::Parfe::AST::ConstantPathNode)

        names.unshift(namespace.name)
        namespace = namespace.parent
      end
      absolute = namespace.nil?
      if namespace.is_a?(::Parfe::AST::ConstantReadNode)
        names.unshift(namespace.name)
      end
      base = @environment.resolve(names, absolute, context.scopes)
      unless base
        error("cannot find `#{absolute ? "::".freeze : "".freeze}#{names.join("::".freeze)}`", node.namespace.location)
        return context
      end
      scope = context.scopes.fetch(0)
      imports = scope.imports.dup
      node.names.each do |imported|
        path = (base + [imported.name].freeze).freeze
        if @environment.declaration(path)
          imports[imported.alias_name || imported.name] = path
        elsif !@environment.erased?(path)
          # A type alias, a `model data`, a measure, or a lemma is not in the Ruby
          error("cannot find `#{path.join("::".freeze)}`", imported.location)
        end
      end
      context.with(scopes: [scope.with(imports: imports)].freeze + context.scopes.drop(1))
    end

    # --- Names

    private def resolve_type(ty, context)

      (resolve(ty.path, ty.absolute, ty.location, context)).freeze
    end

    # The absolute path of a constant, which is recorded as a reference, or nil after reporting an error
    private def resolve(names, absolute, location, context)

      resolved = @environment.resolve(names, absolute, context.scopes)
      unless resolved
        error("cannot find `#{absolute ? "::".freeze : "".freeze}#{names.join("::".freeze)}`", location)
        return (nil).freeze
      end
      path = resolved.freeze
      declaration = @environment.declaration(path)
      if declaration && declaration.kind == :interface
        error("`#{path.join("::".freeze)}` is an interface, which does not exist at runtime", location)
        return (nil).freeze
      end
      @references << path
      if context.load_time
        @load_references << path
      end
      (path).freeze
    end

    private def absolute(path)
      "::".freeze + path.join("::".freeze)
    end

    private def error(message, location); message.freeze

      @diagnostics << ::Parfe::Diagnostic.new(message: message, location: location)
    end

    # --- Edits

    # Replaces the bytes, keeping the line breaks in them after the text
    private def insert(position, text); text.freeze

      @edits << ::Parfe::Emitter::Edit.new(start_pos: position, end_pos: position, text: text)
    end

    private def replace(start_pos, end_pos, text)

      newlines = (@content.byteslice(start_pos, end_pos - start_pos) || "".freeze).count("\n".freeze)
      @edits << ::Parfe::Emitter::Edit.new(start_pos: start_pos, end_pos: end_pos, text: text + "\n".freeze * newlines)
    end

    private def erase(start_pos, end_pos)

      if start_pos < end_pos
        replace(start_pos, end_pos, "".freeze)
      end
    end

    # Erases the bytes, with the indentation before them and the spaces after them when they are alone in their lines
    private def erase_lines(start_pos, end_pos)

      line_start = start_pos
      while line_start > 0 && space?(@content.getbyte(line_start - 1))

        line_start -= 1
      end
      line_end = end_pos
      while line_end < @content.bytesize && space?(@content.getbyte(line_end))

        line_end += 1
      end
      if (line_start == 0 || @content.getbyte(line_start - 1) == 10) && (line_end == @content.bytesize || @content.getbyte(line_end) == 10)
        erase(line_start, line_end)
      else
        erase(start_pos, end_pos)
      end
    end

    # The lines of the location, which is nil when the source does not have it
    private def erase_location_lines(location)

      if location
        erase_lines(location.start_pos, location.end_pos)
      end
    end

    # The location, such as `⟨T, U⟩` of type parameters, which is nil when the source does not have it
    private def erase_location(location)

      if location
        erase(location.start_pos, location.end_pos)
      end
    end

    # `:: T` after what `before` is the location of
    private def erase_annotation(before, ty)

      if ty
        erase(before.end_pos, ty.location.end_pos)
      end
    end

    # A space or a tab
    private def space?(byte)
      byte == 32 || byte == 9
    end

    private def apply
      output = "".freeze.dup
      position = 0
      # An insertion comes before a replacement where it is
      order = (0...@edits.size).to_a.sort_by do |index|
        edit = @edits.fetch(index)
        [edit.start_pos, edit.end_pos, index].freeze
      end
      order.each do |index|
        edit = @edits.fetch(index)
        if edit.start_pos < position
          raise ::ArgumentError.new("overlapping edits at byte #{edit.start_pos}")
        end
        output << (@content.byteslice(position, edit.start_pos - position) || "".freeze)
        output << edit.text
        position = edit.end_pos
      end
      output << (@content.byteslice(position, @content.bytesize - position) || "".freeze)
      output
    end
  end
end
