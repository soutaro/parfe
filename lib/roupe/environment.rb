# shareable_constant_value: literal

module Roupe
  # The constants a program declares: the classes, modules, data, interfaces, and constants of its files and of the
  # `extern` declarations.
  #
  # A class or a module can be opened in many places, but only one of them is its definition, which has the members:
  # the superclass, the methods, the instance variables, `mix`, and so on. The others only nest declarations in it.
  #
  # The definition of a class with a specification is in its `.roupe` file, and the `.roupeb` files that implement it
  # open it with the bodies of its methods. A class that only `.roupeb` files declare is internal: a specification
  # cannot name it.
  class Environment
    # A declared constant. `path` is absolute, as `[:Shop, :Item]`, and `kind` is `:class`, `:module`, `:data`,
    # `:interface`, or `:constant`. `extern` tells whether it is declared in `extern`, whose `feature` is the name to
    # `require` (nil for core). `definition` is false when the declaration only opens the namespace.
    Declaration = ::Data.define(:path, :kind, :extern, :feature, :definition, :location)

    # The namespace of a class or module body, with the names its `import`s add
    Scope = ::Data.define(:namespace, :imports)

    # The statements in a body that nest declarations, and are not members
    NESTED = [
      ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode, ::Roupe::AST::InterfaceNode,
      ::Roupe::AST::ExtensionNode, ::Roupe::AST::TypeAliasNode, ::Roupe::AST::ConstantWriteNode, ::Roupe::AST::ImportNode,
      ::Roupe::AST::ExternNode
    ]

    attr_reader :diagnostics

    def initialize
      @declarations = {}
      @diagnostics = []
      # The names of the files that implement each class of a specification
      @implementations = {}
      # The classes and the constants that only the implementations declare
      @internal = {}
      # The type aliases, the measures, and the lemmas, which an `import` names and the Ruby does not have
      @erased = {}
      @implementation = false
      # The names of the files of the implementations
      @implementation_sources = {}
    end

    # Adds the declarations of a specification, or of a file of `extern`
    def add(program)
      @implementation = false
      collect(program.statements, [], false, nil)
    end

    # Adds the declarations of an implementation, after the specifications
    def add_implementation(program)
      @implementation = true
      @implementation_sources[program.location.source.name] = true
      collect(program.statements, [], false, nil)
      @implementation = false
    end

    # The names of the files that implement the class at the absolute path
    def implementations(path)
      @implementations[path] || []
    end

    # Whether only the implementations declare the constant at the absolute path
    def internal?(path)
      @internal.key?(path)
    end

    # Whether the source is of an implementation, which can name what is internal
    def implementation_source?(source)
      @implementation_sources.key?(source.name)
    end

    # The declaration at the absolute path, or nil
    def declaration(path)
      @declarations[path]
    end

    # Whether a type alias, a measure, or a lemma is at the absolute path, which the Ruby does not have
    def erased?(path)
      @erased.key?(path)
    end

    # All that the environment has of the declarations, for a digest of them: not their errors, and not the names of
    # the files of the implementations, as the digest of a location is whether it is of one of them
    def contents
      [@declarations, @implementations, @internal, @erased]
    end

    # The absolute path of the constant `names` (as `[:A, :B]` of `A::B`), or nil when it is not declared. The first
    # name is looked up in `scopes`, innermost first, unless the path is `absolute`.
    def resolve(names, absolute, scopes)
      path = absolute ? [names[0]] : resolve_name(names[0], scopes)
      if path.nil? || !@declarations.key?(path)
        return nil
      end
      names.drop(1).each do |name|
        path = path + [name]
        unless @declarations.key?(path)
          return nil
        end
      end
      path
    end

    # A name is looked up in each namespace and then in its imports, and the inheritance is not looked at
    private def resolve_name(name, scopes)
      scopes.each do |scope|
        path = scope.namespace + [name]
        if @declarations.key?(path)
          return path
        end
        imported = scope.imports[name]
        if imported
          return imported
        end
      end
      nil
    end

    private def collect(statements, namespace, extern, feature)
      statements.body.each do |statement|
        case statement
        when ::Roupe::AST::ClassNode
          path = namespace + [statement.name]
          definition = !statement.superclass.nil? || members?(statement.body)
          declare(path, :class, extern, feature, definition, statement.name_location)
          collect(statement.body, path, extern, feature)
        when ::Roupe::AST::ModuleNode
          path = namespace + [statement.name]
          declare(path, :module, extern, feature, members?(statement.body), statement.name_location)
          collect(statement.body, path, extern, feature)
        when ::Roupe::AST::DataNode
          path = namespace + [statement.name]
          declare(path, :data, extern, feature, true, statement.name_location)
          collect(statement.body, path, extern, feature)
        when ::Roupe::AST::InterfaceNode
          declare(namespace + [statement.name], :interface, extern, feature, true, statement.name_location)
        when ::Roupe::AST::ConstantWriteNode, ::Roupe::AST::ConstantDeclarationNode
          declare(namespace + [statement.name], :constant, extern, feature, true, statement.location)
        when ::Roupe::AST::ExternNode
          collect(statement.statements, namespace, true, statement.feature)
        when ::Roupe::AST::TypeAliasNode, ::Roupe::AST::MeasureNode, ::Roupe::AST::LemmaNode
          @erased[namespace + [statement.name]] = true
        end
      end
    end

    private def members?(body)
      body.body.any? do |statement|
        ::Roupe::Environment::NESTED.none? { |klass| statement.is_a?(klass) }
      end
    end

    private def declare(path, kind, extern, feature, definition, location)
      declaration = ::Roupe::Environment::Declaration.new(
        path: path, kind: kind, extern: extern, feature: feature, definition: definition, location: location
      )
      existing = @declarations[path]
      name = path.join("::")
      if @implementation && existing && !@internal.key?(path)
        # The implementation of a class of a specification, which is `class` for `data` too
        if existing.extern
          @diagnostics << ::Roupe::Diagnostic.new(message: "`#{name}` is of `extern`, which has no implementation", location: location)
        elsif kind == :class && (existing.kind == :class || existing.kind == :data) || kind == :module && existing.kind == :module
          if definition
            files = (@implementations[path] ||= [])
            unless files.include?(location.source.name)
              files << location.source.name
            end
          end
        else
          @diagnostics << ::Roupe::Diagnostic.new(
            message: "`#{name}` is declared as a #{existing.kind} at #{existing.location}", location: location
          )
        end
        return
      end
      if @implementation
        @internal[path] = true
      end
      if existing.nil?
        @declarations[path] = declaration
      elsif existing.kind != kind
        @diagnostics << ::Roupe::Diagnostic.new(
          message: "`#{name}` is declared as a #{existing.kind} at #{existing.location}", location: location
        )
      elsif existing.definition && definition
        @diagnostics << ::Roupe::Diagnostic.new(
          message: "`#{name}` is already defined at #{existing.location}", location: location
        )
      elsif definition
        @declarations[path] = declaration
      end
    end
  end
end
