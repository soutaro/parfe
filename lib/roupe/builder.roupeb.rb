# shareable_constant_value: literal

module Roupe
  # Compiles the Roupe files of a project into Ruby files, and writes `loader.rb`, which requires the features of the
  # `extern` declarations they use and then the files, each after the ones it needs when it is loaded. Before them, it
  # makes a write to the standard output or the standard error that fails stop the program, as the proofs read `puts`.
  #
  # The files are the specifications (`.roupe`), which have the declarations, and the implementations (`.roupeb`),
  # which have the code. Both are compiled: the Ruby of a specification creates its classes, and the Ruby of an
  # implementation opens them with the methods. `shop/cart.roupe` is compiled to `shop/cart.roupe.rb`, and
  # `shop/cart.roupeb` to `shop/cart.roupeb.rb`.
  #
  # The files are compiled without type checking, which `roupe check` does. Syntax errors, constants that cannot be
  # found, and files that need each other when they are loaded stop the build.
  class Builder


    # A Roupe file of the project. `name` is relative to the project, and `output` to the output directory.
    ::Roupe::Builder::Unit = ::Data.define(:name, :output, :program); class ::Roupe::Builder::Unit; def initialize(name:, output:, program:) = super(name: name.freeze, output: output.freeze, program: program)
    end

    # The paths of the files written, and the errors
    ::Roupe::Builder::Result = ::Data.define(:files, :diagnostics); class ::Roupe::Builder::Result; def initialize(files:, diagnostics:) = super(files: files.freeze, diagnostics: diagnostics.freeze)
    end

    LOADER = "loader.rb".freeze

    # What `loader.rb` runs first. `puts`, `print`, `p`, and `warn` write to `$stdout` and `$stderr`, which raise
    # nothing in the proofs: where a write fails, as to a pipe whose reader is gone, the program stops, as it does on an
    # exception that is not checked, and no `rescue` or `ensure` clause sees the objects that a method left midway.
    # The block of a Ractor, which has streams of its own, installs them too.
    STREAMS = <<~RUBY.freeze
      # A write to the standard output or the standard error that fails stops the program, as the proofs read it
      module Roupe
        class StandardStream
          def self.install(output, error)
            $stdout = new(output, output, error)
            $stderr = new(error, output, error)
          end

          def initialize(io, output, error)
            @io = io
            @output = output
            @error = error
          end

          def write(*strings)
            @io.write(*strings)
          rescue ::IOError, ::SystemCallError => error
            stop(error)
          end

          def puts(*objects)
            @io.puts(*objects)
          rescue ::IOError, ::SystemCallError => error
            stop(error)
          end

          def print(*objects)
            @io.print(*objects)
          rescue ::IOError, ::SystemCallError => error
            stop(error)
          end

          def <<(object)
            write(object)
            self
          end

          def flush
            @io.flush
            self
          rescue ::IOError, ::SystemCallError => error
            stop(error)
          end

          def sync
            @io.sync
          end

          def sync=(sync)
            @io.sync = sync
          end

          def fileno
            @io.fileno
          end

          def tty?
            @io.tty?
          end

          private def stop(error)
            begin
              @output.flush
            rescue ::IOError, ::SystemCallError
              nil
            end
            begin
              @error.write(error.full_message)
            rescue ::IOError, ::SystemCallError
              nil
            end
            ::Kernel.exit!(1)
          end
        end
      end

      ::Roupe::StandardStream.install(::STDOUT, ::STDERR)
    RUBY

    def initialize(project)
      @project = project
    end

    # The files of the project parsed, with the constants they declare. `units` are the files as they are written,
    # which are compiled. `programs` are the `extern` declarations, the specifications, and then the implementations
    # with their methods linked to the specifications by `linkage`, which the type checker reads, and `sources` are
    # the ones of the files of the project.
    ::Roupe::Builder::Loaded = ::Data.define(:environment, :programs, :sources, :linkage, :units, :diagnostics); class ::Roupe::Builder::Loaded; def initialize(environment:, programs:, sources:, linkage:, units:, diagnostics:) = super(environment: environment, programs: programs.freeze, sources: sources.freeze, linkage: linkage, units: units.freeze, diagnostics: diagnostics.freeze)







    end

    SPECIFICATION = ".roupe".freeze
    IMPLEMENTATION = ".roupeb".freeze

    # A file of the project as it is read: its path, its name in the project, which the locations have, its text, and
    # whether it is a specification
    ::Roupe::Builder::Text = ::Data.define(:path, :name, :content, :specification); class ::Roupe::Builder::Text; def initialize(path:, name:, content:, specification:) = super(path: path.freeze, name: name.freeze, content: content.freeze, specification: specification)
    end

    # The syntax tree of a file, or the error of its syntax
    ::Roupe::Builder::Parsed = ::Data.define(:program, :diagnostic); class ::Roupe::Builder::Parsed; def initialize(program: nil, diagnostic: nil) = super(program: program, diagnostic: diagnostic)
    end

    def load


      diagnostics = ::Array.new()
      environment = ::Roupe::Environment.new()
      programs = ::Array.new()
      externs = ([::Roupe::Project::CORE].freeze) + @project.extern.flat_map { |directory| files(directory, ::Roupe::Builder::SPECIFICATION) }
      specification_files = files(@project.source, ::Roupe::Builder::SPECIFICATION)
      implementation_files = files(@project.source, ::Roupe::Builder::IMPLEMENTATION)
      texts = (
        externs.map { |path| read(path, true) } + specification_files.map { |path| read(path, true) } +
          implementation_files.map { |path| read(path, false) }
      ).freeze
      parsed = parse_all(texts)
      units = ::Array.new()
      specifications = ::Array.new()
      implementations = ::Array.new()
      texts.each_with_index do |text, index|
        outcome = parsed.fetch(index)
        diagnostic = outcome.diagnostic
        if diagnostic
          diagnostics << diagnostic
        end
        program = outcome.program
        if program
          if index < externs.size
            environment.add(program)
            programs << program
          elsif text.specification
            environment.add(program)
            specifications << program
            units << unit(text.path, program)
          else
            environment.add_implementation(program)
            implementations << program
            units << unit(text.path, program)
          end
        end
      end
      diagnostics.concat(environment.diagnostics)
      linked = ::Roupe::Linker.link(specifications, implementations)
      diagnostics.concat(linked.diagnostics)
      sources = specifications + linked.implementations
      ::Roupe::Builder::Loaded.new(
        environment: environment, programs: programs + sources, sources: sources, linkage: linked.linkage, units: units.dup,
        diagnostics: diagnostics.dup
      )
    end

    private def unit(path, program)
      output = path.delete_prefix(@project.source + "/".freeze) + ".rb".freeze
      ::Roupe::Builder::Unit.new(name: @project.relative(path), output: output, program: program)
    end

    def build


      loaded = load
      environment = loaded.environment
      units = loaded.units
      diagnostics = loaded.diagnostics.dup
      unless diagnostics.empty?
        return ::Roupe::Builder::Result.new(files: [].freeze, diagnostics: diagnostics.dup)
      end

      freezing = ::Roupe::Emitter.freezing(units.map { |unit| unit.program }, loaded.linkage)
      results = units.map { |unit| ::Roupe::Emitter.emit(environment, unit.program, freezing) }
      results.each { |compiled| diagnostics.concat(compiled.diagnostics) }
      order = load_order(units, results, environment, diagnostics)
      unless diagnostics.empty?
        return ::Roupe::Builder::Result.new(files: [].freeze, diagnostics: diagnostics.dup)
      end

      files = order.map do |index|
        path = ::File.join(@project.output, units.fetch(index).output).freeze
        ::FileUtils.mkdir_p(::File.dirname(path))
        ::File.write(path, results.fetch(index).ruby)
        path
      end
      features = results.flat_map do |compiled|
        compiled.references.filter_map do |path|
          declaration = environment.declaration(path)
          declaration && declaration.extern ? declaration.feature : nil
        end
      end
      loader = ::File.join(@project.output, ::Roupe::Builder::LOADER).freeze
      ::FileUtils.mkdir_p(@project.output)
      required = (features + adding_features(loaded.programs, environment)).uniq.sort
      ::File.write(loader, loader_source(required, order.map { |index| units.fetch(index).output }))
      ::Roupe::Builder::Result.new(files: files + [loader].freeze, diagnostics: [].freeze)
    end

    # The features of the `extern` declarations that add methods to a class or a module of another feature, or of the
    # core: a call of a method names no constant, so the loader requires them whatever the files name
    private def adding_features(programs, environment); programs.freeze
      found = ::Array.new()
      programs.each { |program| collect_adding(program.statements, [].freeze, nil, environment, found) }
      found
    end

    private def collect_adding(statements, namespace, feature, environment, found); namespace.freeze; feature.freeze


      statements.body.each do |statement|
        case statement
        when ::Roupe::AST::ExternNode
          collect_adding(statement.statements, namespace, statement.feature, environment, found)
        when ::Roupe::AST::ClassNode
          path = (namespace + [statement.name].freeze).freeze
          if feature && adds?(path, statement.body, feature, environment)
            found << feature
          end
          collect_adding(statement.body, path, feature, environment, found)
        when ::Roupe::AST::ModuleNode
          path = (namespace + [statement.name].freeze).freeze
          if feature && adds?(path, statement.body, feature, environment)
            found << feature
          end
          collect_adding(statement.body, path, feature, environment, found)
        end
      end
    end

    # Whether the body has members of the class or the module at the path, which is declared with another feature
    private def adds?(path, body, feature, environment); path.freeze; feature.freeze
      declaration = environment.declaration(path)
      !declaration.nil? && declaration.feature != feature && body.body.any? { |member| !::Roupe::Environment.nested?(member) }
    end

    private def files(directory, suffix)
      ::Dir.glob("**/*#{suffix}", base: directory).sort.map { |path| ::File.join(directory, path) }
    end

    private def read(path, specification)

      ::Roupe::Builder::Text.new(
        path: path.dup, name: @project.relative(path), content: ::File.read(path, encoding: "UTF-8".freeze), specification: specification
      )
    end

    # The files parsed at the same time in Ractors, as many as the processors, which take the files from the largest in
    # turn: the syntax trees are frozen, and the Ractors give them as they are
    private def parse_all(texts); texts.freeze

      count = [::Etc.nprocessors, texts.size].freeze.min || 1
      if count <= 1
        return texts.map { |text| ::Roupe::Builder.parse(text) }
      end
      order = (0...texts.size).to_a.sort_by { |index| [-texts.fetch(index).content.bytesize, index].freeze }
      positions = ::Hash.new()
      order.each_with_index { |index, position| positions[index] = position }
      # Ruby warns once that the Ractors are experimental, which is not about the program that is built
      experimental = ::Warning[:experimental]
      ::Warning[:experimental] = false
      ractors =
        begin
          (0...count).map do |number|
            taken = order.select { |index| positions.fetch(index) % count == number }.freeze
            ::Ractor.new(texts, taken) { |texts, taken| begin; ::Roupe::StandardStream.install($stdout, $stderr) if defined?(::Roupe::StandardStream); begin; taken.map { |index| [index, ::Roupe::Builder.parse(texts.fetch(index))].freeze } ; end; rescue ::Exception; $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); end }
          end
        ensure ($stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1)) if $! && (!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) }));
          ::Warning[:experimental] = experimental
        end
      found = ::Hash.new()
      ractors.each { |worker| worker.value.each { |index, parsed| found[index] = parsed } }
      (0...texts.size).map { |index| found.fetch(index) }
    end

    # The syntax tree of the file, or the error of its syntax
    def self.parse(text)
      source = ::Roupe::Source.from_string(text.content, name: text.name)
      ::Roupe::Builder::Parsed.new(program: ::Roupe::Parser.parse(source, specification: text.specification).program, diagnostic: nil)
    rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::Roupe::SyntaxError => error
      ::Roupe::Builder::Parsed.new(program: nil, diagnostic: ::Roupe::Diagnostic.new(message: error.message.dup, location: error.location))
    end

    # The indexes of the units, each after the ones it needs when it is loaded, or none, with the error of the files of a
    # cycle, which need each other.
    #
    # A constant it uses needs the file of its definition, or the first file that declares it when it has none, which
    # creates it, and the files that implement it, which have its methods. A namespace it opens needs only its
    # definition: opening creates the namespace too. A class is created after its superclass and the modules that it
    # mixes in, without their methods, which an object finds when it is called; but the code in the body of a class in
    # an implementation can call the methods that the class has from them, so it needs their implementations too.
    private def load_order(units, results, environment, diagnostics)

      indexes = ::Hash.new()
      units.each_with_index { |unit, index| indexes[unit.name] = index }
      ancestors = ::Hash.new()
      results.each do |compiled|
        compiled.ancestors.each do |pair|
          created, ancestor = pair
          ancestors[created] = ((ancestors[created] || ([].freeze)) + [ancestor].freeze).freeze
        end
      end
      dependencies = ((0...results.size).map do |index|
        compiled = results.fetch(index)
        used = compiled.load_references.flat_map { |path| with_methods(path, environment, indexes) }
        created = compiled.ancestors.filter_map do |pair|
          _created, ancestor = pair
          creating(ancestor, environment, indexes)
        end
        implementation = units.fetch(index).name.end_with?(::Roupe::Builder::IMPLEMENTATION)
        opened = compiled.namespaces.flat_map do |path|
          found = ::Array.new()
          defined = defining(path, environment, indexes)
          if defined
            found << defined
          end
          if implementation
            (ancestors[path] || ([].freeze)).each { |ancestor| found.concat(with_methods(ancestor, environment, indexes)) }
          end
          found
        end
        ((used + created + opened).uniq - [index].freeze).freeze
      end).freeze

      all = ::Set.new()
      (0...units.size).each { |index| all << index }
      files = (all).freeze
      # Each dependency is the index of a unit, as `indexes` has only those, so `files` has it
      needs = ::Set.new()
      index = 0
      while index < dependencies.size


        needed = dependencies.fetch(index)
        position = 0
        while position < needed.size


          dependency = needed.fetch(position)
          if files.include?(index) && files.include?(dependency)
            needs << ::Roupe::LoadOrder::Need.new(file: index, needed: dependency)
          end
          position += 1
        end
        index += 1
      end
      sorted = ::Roupe::LoadOrder.sort(files, needs)
      if sorted.is_a?(::Roupe::LoadOrder::Cycle)
        cycle = sorted.files
        diagnostics << ::Roupe::Diagnostic.new(
          message: "the files need each other when they are loaded: #{cycle.map { |file| units.fetch(file).name }.join(" → ".freeze)}",
          location: units.fetch(cycle.fetch(0)).program.location
        )
        return [].freeze
      end
      (sorted.files).freeze
    end

    # The index of the file that defines the class, module, or constant of the program, or nil
    private def defining(path, environment, indexes)
      declaration = environment.declaration(path)
      declaration && declaration.definition && !declaration.extern ? indexes[declaration.location.source.name] : nil
    end

    # The index of the file that creates the constant of the program, or nil
    private def creating(path, environment, indexes)
      declaration = environment.declaration(path)
      declaration && !declaration.extern ? indexes[declaration.location.source.name] : nil
    end

    # The indexes of the file that creates the constant of the program and of the files that implement it
    private def with_methods(path, environment, indexes)
      created = creating(path, environment, indexes)
      created ? [created].freeze + environment.implementations(path).filter_map { |name| indexes[name] } : ::Array.new()
    end

    private def loader_source(features, outputs)
      lines = (["# Generated by Roupe: requires the files, each after the ones it needs when it is loaded".freeze, "".freeze, ::Roupe::Builder::STREAMS.chomp].freeze).dup
      unless features.empty?
        lines << "".freeze
        features.each { |feature| lines << "require #{feature.inspect}" }
      end
      lines << "".freeze
      outputs.each { |output| lines << "require_relative #{output.inspect}" }
      lines.join("\n".freeze) + "\n".freeze
    end
  end
end
