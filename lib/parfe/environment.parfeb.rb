# shareable_constant_value: literal

module Parfe
  class Environment















    def self.nested?(node)
      case node
      when ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode,
        ::Parfe::AST::TypeAliasNode, ::Parfe::AST::ModelDataNode, ::Parfe::AST::ConstantWriteNode,
        ::Parfe::AST::ImportNode, ::Parfe::AST::ExternNode then true
      else false
      end
    end

    def diagnostics
      @diagnostics
    end

    def initialize
      @declarations = ::Hash.new()
      @diagnostics = ::Array.new()
      # The names of the files that implement each class of a specification
      @implementations = ::Hash.new()
      # The classes and the constants that only the implementations declare
      @internal = ::Hash.new()
      # The type aliases, the `model data`, the measures, and the lemmas, which an `import` names and the Ruby does not have
      @erased = ::Hash.new()
      @implementation = false
      # The names of the files of the implementations
      @implementation_sources = ::Hash.new()
      # The superclass of each class that has one, as it is written, with the namespace where it is written
      @superclasses = ::Hash.new()
      # The classes of exceptions marked `unchecked`
      @unchecked = ::Hash.new()
    end

    def add(program)
      @implementation = false
      collect(program.statements, [].freeze, false, nil)
    end

    def add_implementation(program)
      @implementation = true
      @implementation_sources[program.location.source.name] = true
      collect(program.statements, [].freeze, false, nil)
      @implementation = false
    end

    def implementations(path)
      @implementations[path] || ([].freeze)
    end

    def internal?(path)
      !@internal[path].nil?
    end

    def implementation_source?(source)
      @implementation_sources.key?(source.name)
    end

    def declaration(path)
      @declarations[path]
    end

    def core?(path)
      declaration = @declarations[path]
      declaration ? declaration.extern && declaration.feature.nil? : false
    end

    def unchecked?(path)
      !@unchecked[path].nil?
    end

    def exception_boundaries
      ::Parfe::Environment::Boundaries.new(unchecked: boundary_paths(true), checked: boundary_paths(false))
    end

    # The paths of the declarations, in order
    private def declared_paths

      @declarations.values.map { |declaration| declaration.path }.sort
    end

    # The paths of the classes where the mark `unchecked` changes, of those that are marked, or of those that are not, in
    # order
    private def boundary_paths(mark)


      declared_paths.select { |path| unchecked?(path) == mark && boundary?(path) }
    end

    # Whether the mark `unchecked` of the class at the path, which inherits `StandardError`, is not that of its superclass
    private def boundary?(path)
      declaration = @declarations[path]
      superclass = superclass_path(path)
      if declaration.nil? || superclass.nil? || declaration.kind != :class || !standard_error?(path)
        return false
      end
      unchecked?(path) ? !unchecked?(superclass) : unchecked?(superclass)
    end

    def checked_under(path)
      exception_boundaries.checked.select { |name| inherits?(name, path) }
    end

    def standard_error?(path)
      inherits?(path, [:StandardError].freeze)
    end

    def erased?(path)
      !@erased[path].nil?
    end

    def contents
      [@declarations, @implementations, @internal, @erased, @superclasses, @unchecked].freeze
    end

    def resolve(names, absolute, scopes)
      first = names.fetch(0)
      if absolute
        return walk([first].freeze, names)
      end
      search(names, scopes, 0)
    end

    # The path of the constant that `names` names in the scopes from `index` on: a name is looked up in each namespace
    # and then in its imports, and the inheritance is not looked at
    private def search(names, scopes, index)




      if index >= scopes.size
        return nil
      end
      scope = scopes.fetch(index)
      first = names.fetch(0)
      path = scope.namespace + [first].freeze
      if @declarations[path]
        return walk(path, names)
      end
      imported = scope.imports[first]
      if imported
        return walk(imported, names)
      end
      search(names, scopes, index + 1)
    end

    # The path from `start` with the names of `names` after the first, where each path is declared, or nil
    private def walk(start, names)




      path = start.dup.freeze
      index = 1
      while true




        unless @declarations[path]
          return nil
        end
        if index >= names.size
          return path.dup
        end
        # A new path each round, which keeps what the proofs know of `names`
        path = path + [names.fetch(index)].freeze
        index += 1
      end
    end

    def inherits?(path, ancestor)
      current = (path.dup.freeze).freeze
      # The classes passed, which a chain of superclasses that comes back to one of them does not leave
      visited = ::Hash.new()
      while true




        if current == ancestor
          return true
        end
        unless visited[current].nil?


          return false
        end
        parent = superclass_path(current)
        unless parent
          return false
        end
        visited[current] = true
        current = parent.freeze
      end
      false
    end

    # A class whose chain of superclasses stays in `seen`, where none is `ancestor`, does not inherit it
















    # No derivation of `inherits` stays in `seen`



















    def superclass_path(path)
      written = @superclasses[path]
      unless written
        return nil
      end
      names = written.name.path
      first = names.fetch(0)
      if written.name.absolute
        return walk([first].freeze, names)
      end
      enclose(names, written.namespace, written.namespace.size)
    end

    # The path of the constant that `names` names from the namespace of the first `size` names of `namespace`, or from
    # one around it, where the first name is declared
    private def enclose(names, namespace, size)




      if size < 0
        return nil
      end
      path = namespace.first(size) + [names.fetch(0)].freeze
      if @declarations[path]
        return walk(path, names)
      end
      enclose(names, namespace, size - 1)
    end

    private def collect(statements, namespace, external, feature); namespace.freeze; feature.freeze


      statements.body.each do |statement|
        case statement
        when ::Parfe::AST::ClassNode
          path = (namespace + [statement.name].freeze).freeze
          superclass = statement.superclass
          definition = !superclass.nil? || members?(statement.body)
          # A declaration of `extern` adds to a class that another `extern` defines, whose superclass and mark are
          # written there
          defined = definition && external ? external_definition(path) : nil
          if superclass && defined
            @diagnostics << ::Parfe::Diagnostic.new(
              message: "the superclass of `#{path.join("::".freeze)}` is written where it is declared, at #{defined.location}",
              location: superclass.location
            )
          elsif superclass && !@superclasses.key?(path)
            @superclasses[path] = ::Parfe::Environment::Superclass.new(name: superclass, namespace: namespace)
          end
          declare(path, :class, external, feature, definition, statement.name_location)
          if statement.unchecked
            if @implementation && !@internal.key?(path)
              @diagnostics << ::Parfe::Diagnostic.new(
                message: "`unchecked` is written in the specification of `#{path.join("::".freeze)}`",
                location: statement.name_location
              )
            elsif defined
              @diagnostics << ::Parfe::Diagnostic.new(
                message: "`unchecked` is written where `#{path.join("::".freeze)}` is declared, at #{defined.location}",
                location: statement.name_location
              )
            else
              @unchecked[path] = true
            end
          end
          collect(statement.body, path, external, feature)
        when ::Parfe::AST::ModuleNode
          path = (namespace + [statement.name].freeze).freeze
          declare(path, :module, external, feature, members?(statement.body), statement.name_location)
          collect(statement.body, path, external, feature)
        when ::Parfe::AST::DataNode
          path = (namespace + [statement.name].freeze).freeze
          declare(path, :data, external, feature, true, statement.name_location)
          collect(statement.body, path, external, feature)
        when ::Parfe::AST::InterfaceNode
          declare((namespace + [statement.name].freeze).freeze, :interface, external, feature, true, statement.name_location)
        when ::Parfe::AST::ConstantWriteNode, ::Parfe::AST::ConstantDeclarationNode
          declare((namespace + [statement.name].freeze).freeze, :constant, external, feature, true, statement.location)
        when ::Parfe::AST::ExternNode
          collect(statement.statements, namespace, true, statement.feature)
        when ::Parfe::AST::TypeAliasNode, ::Parfe::AST::ModelDataNode, ::Parfe::AST::MeasureNode, ::Parfe::AST::LemmaNode
          @erased[(namespace + [statement.name].freeze).freeze] = true
        end
      end
    end

    private def members?(body)
      body.body.any? { |statement| !::Parfe::Environment.nested?(statement) }
    end

    # The definition of the class or the module at the path, where it is of `extern`
    private def external_definition(path); path.freeze
      existing = @declarations[path]
      existing && existing.extern && existing.definition && (existing.kind == :class || existing.kind == :module) ? existing : nil
    end

    private def declare(path, kind, external, feature, definition, location); path.freeze; feature.freeze

      declaration = ::Parfe::Environment::Declaration.new(
        path: path, kind: kind, extern: external, feature: feature, definition: definition, location: location
      )
      existing = @declarations[path]
      name = path.join("::".freeze)
      if @implementation && existing && !@internal.key?(path)
        # The implementation of a class of a specification, which is `class` for `data` too
        if existing.extern
          @diagnostics << ::Parfe::Diagnostic.new(message: "`#{name}` is of `extern`, which has no implementation", location: location)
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
          @diagnostics << ::Parfe::Diagnostic.new(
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
        @diagnostics << ::Parfe::Diagnostic.new(
          message: "`#{name}` is declared as a #{existing.kind} at #{existing.location}", location: location
        )
      elsif existing.definition && definition
        # A declaration of `extern` adds to a class or a module that another `extern` defines
        unless external && existing.extern && (kind == :class || kind == :module)
          @diagnostics << ::Parfe::Diagnostic.new(
            message: "`#{name}` is already defined at #{existing.location}", location: location
          )
        end
      elsif definition || !external && existing.extern && !existing.definition
        # A module that an `extern` has for the names in it only is of the program where the program declares it too
        @declarations[path] = declaration
      end
    end
  end
end
