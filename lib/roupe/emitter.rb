module Roupe
  # Writes the Ruby program of a Roupe file.
  #
  # The output is the source with edits on the locations of the nodes. The types, `let` and `var`, and the declarations
  # only for the type checker are erased, `new`, `data`, `mix`, and `dynamic` are rewritten, and constants are written
  # by their absolute paths. An edit keeps the line breaks of what it replaces, so each line of the output is the line
  # of the source with the same number, and the backtraces point at the source.
  class Emitter
    # Replaces the bytes from `start_pos` to `end_pos` with `text`
    Edit = ::Data.define(:start_pos, :end_pos, :text)

    # `scopes` are the namespaces from the innermost. `singleton` is true in `def self.foo`, and `load_time` is true
    # outside methods, where the code runs when the file is loaded.
    Context = ::Data.define(:scopes, :singleton, :load_time)

    # The Ruby program, the absolute paths of the constants it refers to, the ones it uses when it is loaded, the
    # namespaces it opens, and the errors
    Result = ::Data.define(:ruby, :references, :load_references, :namespaces, :diagnostics)

    # The parts of the source that surround the types
    ANNOTATION = ["::"]
    ARROWS = ["→", "->"]
    OPENERS = ["⟨", "::<", "<"]
    CLOSERS = ["⟩", ">"]

    # The declarations that do not exist at runtime
    ERASED = [
      ::Roupe::AST::InstanceVariableDeclarationNode, ::Roupe::AST::ConstantDeclarationNode, ::Roupe::AST::InterfaceNode,
      ::Roupe::AST::TypeAliasNode, ::Roupe::AST::ImplementsNode, ::Roupe::AST::SelfTypeNode, ::Roupe::AST::ExternNode,
      ::Roupe::AST::ImportNode
    ]

    def self.emit(environment, program)
      ::Roupe::Emitter.new(environment, program.location.source.content).emit(program)
    end

    def initialize(environment, content)
      @environment = environment
      @content = content
      @edits = []
      @references = []
      @load_references = []
      @namespaces = []
      @diagnostics = []
    end

    def emit(program)
      top = ::Roupe::Environment::Scope.new(namespace: [], imports: {})
      body(program.statements, ::Roupe::Emitter::Context.new(scopes: [top], singleton: false, load_time: true))
      ::Roupe::Emitter::Result.new(
        ruby: apply,
        references: @references.uniq,
        load_references: @load_references.uniq,
        namespaces: @namespaces.uniq,
        diagnostics: @diagnostics
      )
    end

    # --- Nodes

    # The statements of a file or a declaration, where `import` adds names for the statements after it
    private def body(statements, context)
      statements.body.each do |statement|
        if statement.is_a?(::Roupe::AST::ImportNode)
          context = import(statement, context)
        end
        visit(statement, context)
      end
    end

    private def visit(node, context)
      case node
      when ::Roupe::AST::ConstantReadNode, ::Roupe::AST::ConstantPathNode
        constant(node, context)
      when ::Roupe::AST::NewNode
        new_instance(node, context)
      when ::Roupe::AST::AnnotationNode
        visit(node.expression, context)
        erase(node.expression.location.end_pos, node.location.end_pos)
      when ::Roupe::AST::LocalVariableDeclarationNode
        erase(node.location.start_pos, node.target.location.start_pos)
        visit(node.value, context)
      when ::Roupe::AST::CallNode
        visit(node.receiver, context)
        erase_type_list(node.type_arguments)
        visit(node.arguments, context)
        visit(node.block, context)
      when ::Roupe::AST::BlockNode, ::Roupe::AST::LambdaNode
        if node.parameters
          parameters(node.parameters, context)
        end
        visit(node.body, context)
      when ::Roupe::AST::DefNode
        method_definition(node, context)
      when ::Roupe::AST::ClassNode
        class_definition(node, context)
      when ::Roupe::AST::ModuleNode
        if node.visibility != :public
          replace(node.location.start_pos, node.name_location.start_pos, "module ")
        end
        erase_type_list(node.type_parameters)
        namespace(node.name, node.body, context)
      when ::Roupe::AST::DataNode
        data_definition(node, context)
      when ::Roupe::AST::ExtensionNode
        extension(node, context)
      when ::Roupe::AST::MixNode
        path = resolve_type(node.type, context)
        if path
          replace(node.location.start_pos, node.location.end_pos, "#{node.kind == :prepend ? "prepend" : "include"} #{absolute(path)}")
        end
      when ::Roupe::AST::DynamicNode
        dynamic(node, context)
      when ::Array
        node.each { |element| visit(element, context) }
      when ::Roupe::Location
        nil
      when ::Data
        if ::Roupe::Emitter::ERASED.any? { |klass| node.is_a?(klass) }
          erase_lines(node.location.start_pos, node.location.end_pos)
        else
          node.to_h.each_value { |value| visit(value, context) }
        end
      end
    end

    # `Foo`, `A::B`, and `::A::B` are written by their absolute paths
    private def constant(node, context)
      names = []
      current = node
      while current.is_a?(::Roupe::AST::ConstantPathNode)
        names.unshift(current.name)
        current = current.parent
      end
      case current
      when nil
        path = resolve(names, true, node.location, context)
      when ::Roupe::AST::ConstantReadNode
        path = resolve([current.name] + names, false, node.location, context)
      else
        # `expression::Name` is left as it is
        visit(current, context)
        return
      end
      if path
        replace(node.location.start_pos, node.location.end_pos, absolute(path))
      end
    end

    # `new C(...)` is `::C.new(...)`, and `new self(...)` is `self.class.new(...)`, or `self.new(...)` in `def self.foo`
    private def new_instance(node, context)
      type = node.type
      replacement =
        case type
        when ::Roupe::AST::Types::Self
          context.singleton ? "self.new" : "self.class.new"
        when ::Roupe::AST::Types::Name
          path = resolve_type(type, context)
          path ? "#{absolute(path)}.new" : nil
        else
          error("`new` needs a class", type.location)
          nil
        end
      if replacement
        replace(node.location.start_pos, type.location.end_pos, replacement)
      end
      visit(node.arguments, context)
      visit(node.block, context)
    end

    private def method_definition(node, context)
      # An abstract method and a method of `extern` have no body
      if node.body.nil?
        erase_lines(node.location.start_pos, node.location.end_pos)
        return
      end
      prefix = node.visibility == :public ? "def " : "#{node.visibility} def "
      replace(node.location.start_pos, node.name_location.start_pos, node.singleton ? prefix + "self." : prefix)
      erase_type_list(node.type_parameters)
      inner = context.with(singleton: node.singleton, load_time: false)
      if node.parameters
        parameters(node.parameters, inner)
      end
      return_type = node.return_type
      if return_type
        erase(before(return_type.location.start_pos, ::Roupe::Emitter::ARROWS), return_type.location.end_pos)
      end
      unless node.raises.empty?
        erase_lines(keyword_start(node.raises[0].location.start_pos, "raises"), node.raises[-1].location.end_pos)
      end
      visit(node.body, inner)
    end

    private def parameters(node, context)
      node.requireds.each do |parameter|
        if parameter.is_a?(::Roupe::AST::RequiredParameterNode)
          erase_annotation(parameter.type)
        end
      end
      node.optionals.each do |parameter|
        visit(parameter.value, context)
        erase_annotation(parameter.type)
      end
      if node.rest
        erase_annotation(node.rest.type)
      end
      node.keywords.each do |parameter|
        if parameter.is_a?(::Roupe::AST::OptionalKeywordParameterNode)
          visit(parameter.value, context)
        end
        erase_annotation(parameter.type)
      end
      if node.keyword_rest
        erase_annotation(node.keyword_rest.type)
      end
      block = node.block
      if block
        if block.escaping
          erase(block.location.start_pos, @content.byteindex("&", block.location.start_pos) || block.location.start_pos)
        end
        erase_annotation(block.type)
      end
    end

    private def class_definition(node, context)
      if node.visibility != :public
        replace(node.location.start_pos, node.name_location.start_pos, "class ")
      end
      erase_type_list(node.type_parameters)
      superclass = node.superclass
      if superclass
        # The superclass is evaluated outside the class body
        path = resolve_type(superclass, context.with(load_time: true))
        if path
          replace(superclass.location.start_pos, superclass.location.end_pos, absolute(path))
        end
      end
      namespace(node.name, node.body, context)
    end

    private def namespace(name, statements, context)
      path = context.scopes[0].namespace + [name]
      @namespaces << path
      body(statements, inner_context(path, context))
    end

    private def inner_context(path, context)
      scope = ::Roupe::Environment::Scope.new(namespace: path, imports: {})
      ::Roupe::Emitter::Context.new(scopes: [scope] + context.scopes, singleton: false, load_time: true)
    end

    # `data Point(x :: Integer, note :: String?)` is `::Point = ::Data.define(:x, :note); class ::Point` in one line,
    # with the default of the fields that can be nil and the visibility of the fields
    private def data_definition(node, context)
      path = context.scopes[0].namespace + [node.name]
      name = absolute(path)
      header = "#{name} = ::Data.define(#{node.fields.map { |field| ":#{field.name}" }.join(", ")}); class #{name}"
      defaults = node.fields.select { |field| nilable?(field.type) }.map { |field| "#{field.name}: nil, " }
      unless defaults.empty?
        header += "; def initialize(**fields) = super(#{defaults.join}**fields)"
      end
      node.fields.each do |field|
        if field.visibility != :public
          header += "; #{field.visibility} :#{field.name}"
        end
      end
      replace(node.location.start_pos, node.fields_location.end_pos, header)
      # `private new` is for the type checker: `new` stays public, because `::Point.new` in the class needs it
      if node.new_visibility_location
        erase_lines(node.new_visibility_location.start_pos, node.new_visibility_location.end_pos)
      end
      @namespaces << path
      body(node.body, inner_context(path, context))
    end

    private def nilable?(type)
      case type
      when ::Roupe::AST::Types::Optional, ::Roupe::AST::Types::Nil
        true
      when ::Roupe::AST::Types::Union
        type.types.any? { |member| nilable?(member) }
      else
        false
      end
    end

    # An extension with methods reopens the class, and one without them is erased
    private def extension(node, context)
      unless node.body.body.any? { |statement| statement.is_a?(::Roupe::AST::DefNode) }
        erase_lines(node.location.start_pos, node.location.end_pos)
        return
      end
      path = resolve_type(node.type, context)
      unless path
        return
      end
      declaration = @environment.declaration(path)
      keyword = declaration && declaration.kind == :module ? "module" : "class"
      header_end = node.constraints.empty? ? node.type.location.end_pos : node.constraints[-1].location.end_pos
      replace(node.location.start_pos, header_end, "#{keyword} #{absolute(path)}")
      @namespaces << path
      body(node.body, inner_context(path, context))
    end

    # `dynamic { ... }` is `begin ... end`
    private def dynamic(node, context)
      opening = skip_spaces(node.location.start_pos + "dynamic".bytesize)
      if @content.byteslice(opening, 1) == "{"
        replace(node.location.start_pos, opening + 1, "begin")
        replace(node.location.end_pos - 1, node.location.end_pos, " end")
      else
        replace(node.location.start_pos, opening + "do".bytesize, "begin")
      end
      visit(node.statements, context)
    end

    # `import A::B` adds `B` to the innermost scope
    private def import(node, context)
      namespace = node.namespace
      names = []
      while namespace.is_a?(::Roupe::AST::ConstantPathNode)
        names.unshift(namespace.name)
        namespace = namespace.parent
      end
      absolute = namespace.nil?
      if namespace.is_a?(::Roupe::AST::ConstantReadNode)
        names.unshift(namespace.name)
      end
      base = @environment.resolve(names, absolute, context.scopes)
      unless base
        error("cannot find `#{absolute ? "::" : ""}#{names.join("::")}`", node.namespace.location)
        return context
      end
      scope = context.scopes[0]
      imports = scope.imports.dup
      node.names.each do |imported|
        path = base + [imported.name]
        if @environment.declaration(path)
          imports[imported.alias_name || imported.name] = path
        else
          error("cannot find `#{path.join("::")}`", imported.location)
        end
      end
      context.with(scopes: [scope.with(imports: imports)] + context.scopes.drop(1))
    end

    # --- Names

    private def resolve_type(type, context)
      resolve(type.path, type.absolute, type.location, context)
    end

    # The absolute path of a constant, which is recorded as a reference, or nil after reporting an error
    private def resolve(names, absolute, location, context)
      path = @environment.resolve(names, absolute, context.scopes)
      unless path
        error("cannot find `#{absolute ? "::" : ""}#{names.join("::")}`", location)
        return nil
      end
      declaration = @environment.declaration(path)
      if declaration && declaration.kind == :interface
        error("`#{path.join("::")}` is an interface, which does not exist at runtime", location)
        return nil
      end
      @references << path
      if context.load_time
        @load_references << path
      end
      path
    end

    private def absolute(path)
      "::" + path.join("::")
    end

    private def error(message, location)
      @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
    end

    # --- Edits

    # Replaces the bytes, keeping the line breaks in them after the text
    private def replace(start_pos, end_pos, text)
      newlines = @content.byteslice(start_pos, end_pos - start_pos).count("\n")
      @edits << ::Roupe::Emitter::Edit.new(start_pos: start_pos, end_pos: end_pos, text: text + "\n" * newlines)
    end

    private def erase(start_pos, end_pos)
      if start_pos < end_pos
        replace(start_pos, end_pos, "")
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

    # `:: T` after a parameter
    private def erase_annotation(type)
      if type
        erase(before(type.location.start_pos, ::Roupe::Emitter::ANNOTATION), type.location.end_pos)
      end
    end

    # `⟨T, U⟩` around the type parameters or the type arguments
    private def erase_type_list(nodes)
      unless nodes.empty?
        erase(before(nodes[0].location.start_pos, ::Roupe::Emitter::OPENERS), after(nodes[-1].location.end_pos, ::Roupe::Emitter::CLOSERS))
      end
    end

    # The end of the code before one of `tokens` that is before `pos`, after spaces
    private def before(pos, tokens)
      pos = skip_spaces_backward(pos)
      token = tokens.find { |candidate| pos >= candidate.bytesize && @content.byteslice(pos - candidate.bytesize, candidate.bytesize) == candidate }
      unless token
        raise ::ArgumentError.new("expected #{tokens.join(" or ")} before byte #{pos}")
      end
      skip_spaces_backward(pos - token.bytesize)
    end

    # The end of one of `tokens` that is after `pos`, after spaces
    private def after(pos, tokens)
      pos = skip_spaces(pos)
      token = tokens.find { |candidate| @content.byteslice(pos, candidate.bytesize) == candidate }
      unless token
        raise ::ArgumentError.new("expected #{tokens.join(" or ")} at byte #{pos}")
      end
      pos + token.bytesize
    end

    # The start of `keyword` before `pos`, after spaces
    private def keyword_start(pos, keyword)
      pos = skip_spaces_backward(pos) - keyword.bytesize
      unless @content.byteslice(pos, keyword.bytesize) == keyword
        raise ::ArgumentError.new("expected #{keyword} before byte #{pos}")
      end
      pos
    end

    private def skip_spaces(pos)
      while pos < @content.bytesize && whitespace?(@content.getbyte(pos))
        pos += 1
      end
      pos
    end

    private def skip_spaces_backward(pos)
      while pos > 0 && whitespace?(@content.getbyte(pos - 1))
        pos -= 1
      end
      pos
    end

    # A space or a tab
    private def space?(byte)
      byte == 32 || byte == 9
    end

    private def whitespace?(byte)
      byte == 32 || byte == 9 || byte == 10 || byte == 13
    end

    private def apply
      output = +""
      position = 0
      @edits.sort_by { |edit| edit.start_pos }.each do |edit|
        if edit.start_pos < position
          raise ::ArgumentError.new("overlapping edits at byte #{edit.start_pos}")
        end
        output << @content.byteslice(position, edit.start_pos - position)
        output << edit.text
        position = edit.end_pos
      end
      output << @content.byteslice(position, @content.bytesize - position)
      output
    end
  end
end
