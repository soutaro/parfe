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










    # The classes of `StandardError` marked `unchecked` whose superclasses are not, and those that are not whose
    # superclasses are


    # A declared constant. `path` is absolute, as `[:Shop, :Item]`, and `kind` is `:class`, `:module`, `:data`,
    # `:interface`, or `:constant`. `extern` tells whether it is declared in `extern`, whose `feature` is the name to
    # `require` (nil for core). `definition` is false when the declaration only opens the namespace.
    ::Roupe::Environment::Declaration = ::Data.define(:path, :kind, :extern, :feature, :definition, :location); class ::Roupe::Environment::Declaration; def initialize(path:, kind:, extern:, feature: nil, definition:, location:) = super(path: path.freeze, kind: kind, extern: extern, feature: feature.freeze, definition: definition, location: location)







    end

    # The namespace of a class or module body, with the names its `import`s add
    ::Roupe::Environment::Scope = ::Data.define(:namespace, :imports); class ::Roupe::Environment::Scope; def initialize(namespace:, imports:) = super(namespace: namespace.freeze, imports: imports.freeze)
    end

    # The statements in a body that nest declarations, and are not members
    def self.nested?(node)
      case node
      when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode, ::Roupe::AST::InterfaceNode,
        ::Roupe::AST::ExtensionNode, ::Roupe::AST::TypeAliasNode, ::Roupe::AST::ConstantWriteNode,
        ::Roupe::AST::ImportNode, ::Roupe::AST::ExternNode then true
      else false
      end
    end

    attr_reader :diagnostics

    def initialize
      @declarations = ::Hash.new()
      @diagnostics = ::Array.new()
      # The names of the files that implement each class of a specification
      @implementations = ::Hash.new()
      # The classes and the constants that only the implementations declare
      @internal = ::Hash.new()
      # The type aliases, the measures, and the lemmas, which an `import` names and the Ruby does not have
      @erased = ::Hash.new()
      @implementation = false
      # The names of the files of the implementations
      @implementation_sources = ::Hash.new()
      # The superclass of each class that has one, as it is written, with the namespace where it is written
      @superclasses = ::Hash.new()
      # The classes of exceptions marked `unchecked`
      @unchecked = ::Hash.new()
    end

    # Adds the declarations of a specification, or of a file of `extern`
    def add(program)

      @implementation = false
      collect(program.statements, [].freeze, false, nil)
    end

    # Adds the declarations of an implementation, after the specifications
    def add_implementation(program)

      @implementation = true
      @implementation_sources[program.location.source.name] = true
      collect(program.statements, [].freeze, false, nil)
      @implementation = false
    end

    # The names of the files that implement the class at the absolute path
    def implementations(path)
      @implementations[path] || ([].freeze)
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

    # Whether the constant at the absolute path is of the core: declared in `extern` without a feature, as the classes
    # of Ruby that every program has
    def core?(path)
      declaration = @declarations[path]
      !declaration.nil? && declaration.extern && declaration.feature.nil?
    end

    # Whether the class at the absolute path is marked `unchecked`, as `unchecked class FrozenError < RuntimeError`: its
    # exceptions are not checked, and stop the program. The mark is of the class, and not of those that inherit it.
    def unchecked?(path)
      @unchecked.key?(path)
    end

    # The classes of `StandardError` where the mark changes from their superclasses: those marked `unchecked` whose
    # superclasses are not, and those that are not whose superclasses are, as `Psych::Exception` of `RuntimeError`. An
    # exception of a class that no file declares, as `Encoding::CompatibilityError`, is as the nearest of its ancestors
    # that a file declares, and so the nearest of these.
    def exception_boundaries
      unchecked = ::Array.new()
      checked = ::Array.new()
      @declarations.each_value do |declaration|
        path = declaration.path
        superclass = superclass_path(path)
        if declaration.kind == :class && superclass && standard_error?(path)
          if unchecked?(path) && !unchecked?(superclass)
            unchecked << path
          elsif !unchecked?(path) && unchecked?(superclass)
            checked << path
          end
        end
      end
      [unchecked.sort.freeze, checked.sort.freeze].freeze
    end

    # The classes that are not marked `unchecked` and whose superclasses are, which inherit the class at the path
    def checked_under(path)
      _unchecked, checked = exception_boundaries
      checked.select { |name| inherits?(name, path) }
    end

    # Whether the class at the path inherits `StandardError`, or is it
    def standard_error?(path)
      inherits?(path, [:StandardError].freeze)
    end

    # Whether a type alias, a measure, or a lemma is at the absolute path, which the Ruby does not have
    def erased?(path)
      @erased.key?(path)
    end

    # All that the environment has of the declarations, for a digest of them: not their errors, and not the names of
    # the files of the implementations, as the digest of a location is whether it is of one of them
    def contents
      [@declarations, @implementations, @internal, @erased, @superclasses, @unchecked].freeze
    end

    # The absolute path of the constant `names` (as `[:A, :B]` of `A::B`), or nil when it is not declared. The first
    # name is looked up in `scopes`, innermost first, unless the path is `absolute`.
    def resolve(names, absolute, scopes)
      first = names.fetch(0)
      base = absolute ? [first].freeze : resolve_name(first, scopes)
      if base.nil? || !@declarations[base]
        return nil
      end
      path = base.dup
      index = 1
      while index < names.size

        path << names.fetch(index)
        unless @declarations[path]
          return nil
        end
        index += 1
      end
      # The loop reads the path as a value, which a later round could have kept: the result is a copy
      path.dup
    end

    # Whether `ancestor` is the class at the path or one of its superclasses
    def inherits?(path, ancestor)
      # A chain of superclasses without a cycle has at most one class more than the classes that have superclasses
      rounds = @superclasses.size + 1
      current = path
      while current && rounds > 0

        if current == ancestor
          return true
        end
        current = superclass_path(current)
        rounds -= 1
      end
      false
    end

    # The absolute path of the superclass of the class at the path, looked up from the namespaces around it
    def superclass_path(path)
      written = @superclasses[path]
      unless written
        return nil
      end
      name, namespace = written
      scopes = (0..namespace.size).map { |size| ::Roupe::Environment::Scope.new(namespace: namespace.first(size), imports: {}.freeze) }
      resolve(name.path, name.absolute, scopes.reverse)
    end

    # A name is looked up in each namespace and then in its imports, and the inheritance is not looked at
    private def resolve_name(name, scopes)
      index = 0
      while index < scopes.size

        scope = scopes.fetch(index)
        path = scope.namespace + [name].freeze
        if @declarations[path]
          return path
        end
        imported = scope.imports[name]
        if imported
          return imported.dup
        end
        index += 1
      end
      nil
    end

    private def collect(statements, namespace, external, feature); namespace.freeze; feature.freeze


      statements.body.each do |statement|
        case statement
        when ::Roupe::AST::ClassNode
          path = (namespace + [statement.name].freeze).freeze
          superclass = statement.superclass
          definition = !superclass.nil? || members?(statement.body)
          if superclass && !@superclasses.key?(path)
            @superclasses[path] = [superclass, namespace].freeze
          end
          declare(path, :class, external, feature, definition, statement.name_location)
          if statement.unchecked
            if @implementation && !@internal.key?(path)
              @diagnostics << ::Roupe::Diagnostic.new(
                message: "`unchecked` is written in the specification of `#{path.join("::".freeze)}`",
                location: statement.name_location
              )
            else
              @unchecked[path] = true
            end
          end
          collect(statement.body, path, external, feature)
        when ::Roupe::AST::ModuleNode
          path = (namespace + [statement.name].freeze).freeze
          declare(path, :module, external, feature, members?(statement.body), statement.name_location)
          collect(statement.body, path, external, feature)
        when ::Roupe::AST::DataNode
          path = (namespace + [statement.name].freeze).freeze
          declare(path, :data, external, feature, true, statement.name_location)
          collect(statement.body, path, external, feature)
        when ::Roupe::AST::InterfaceNode
          declare((namespace + [statement.name].freeze).freeze, :interface, external, feature, true, statement.name_location)
        when ::Roupe::AST::ConstantWriteNode, ::Roupe::AST::ConstantDeclarationNode
          declare((namespace + [statement.name].freeze).freeze, :constant, external, feature, true, statement.location)
        when ::Roupe::AST::ExternNode
          collect(statement.statements, namespace, true, statement.feature)
        when ::Roupe::AST::TypeAliasNode, ::Roupe::AST::MeasureNode, ::Roupe::AST::LemmaNode
          @erased[(namespace + [statement.name].freeze).freeze] = true
        end
      end
    end

    private def members?(body)
      body.body.any? { |statement| !::Roupe::Environment.nested?(statement) }
    end

    private def declare(path, kind, external, feature, definition, location); path.freeze; feature.freeze

      declaration = ::Roupe::Environment::Declaration.new(
        path: path, kind: kind, extern: external, feature: feature, definition: definition, location: location
      )
      existing = @declarations[path]
      name = path.join("::".freeze)
      if @implementation && existing && !@internal.key?(path)
        # The implementation of a class of a specification, which is `class` for `data` too
        if existing.extern
          @diagnostics << ::Roupe::Diagnostic.new(message: "`#{name}` is of `extern`, which has no implementation", location: location)
        elsif kind == :class && (existing.kind == :class || existing.kind == :data) || kind == :module && existing.kind == :module
          if definition
            file = location.source.name
            files = @implementations[path]
            if files.nil?
              @implementations[path] = [file].freeze.dup
            elsif !files.include?(file)
              files << file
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
