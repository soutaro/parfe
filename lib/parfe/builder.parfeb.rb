# shareable_constant_value: literal

module Parfe
  # Compiles the Parfe files of a project into Ruby files, and writes `loader.rb`, which requires the features of the
  # `extern` declarations they use and then the files, each after the ones it needs when it is loaded. Before them, it
  # makes a write to the standard output or the standard error that fails stop the program, as the proofs read `puts`.
  #
  # The files are the specifications (`.parfe`), which have the declarations, and the implementations (`.parfeb`),
  # which have the code. Both are compiled: the Ruby of a specification creates its classes, and the Ruby of an
  # implementation opens them with the methods. `shop/cart.parfe` is compiled to `shop/cart.parfe.rb`, and
  # `shop/cart.parfeb` to `shop/cart.parfeb.rb`.
  #
  # The files are compiled without type checking, which `parfe check` does. Syntax errors, constants that cannot be
  # found, and files that need each other when they are loaded stop the build.
  #
  # Where the settings name a directory for them, the RBS of the specifications is written too, `shop/cart.rbs` of
  # `shop/cart.parfe`. A type that cannot be found stops the build then.
  class Builder


    # A Parfe file of the project, with the locations of its comments. `name` is relative to the project, and `output` to
    # the output directory.
    ::Parfe::Builder::Unit = ::Data.define(:name, :output, :program, :comments); class ::Parfe::Builder::Unit; def initialize(name:, output:, program:, comments:) = super(name: name.freeze, output: output.freeze, program: program, comments: comments.freeze)
    end

    # The paths of the Ruby files and of the RBS files written, and the errors
    ::Parfe::Builder::Result = ::Data.define(:files, :signatures, :diagnostics); class ::Parfe::Builder::Result; def initialize(files:, signatures: [].freeze, diagnostics:) = super(files: files.freeze, signatures: signatures.freeze, diagnostics: diagnostics.freeze)




    end

    LOADER = "loader.rb".freeze

    # What `loader.rb` runs first. `puts`, `print`, `p`, and `warn` write to `$stdout` and `$stderr`, which raise
    # nothing in the proofs: where a write fails, as to a pipe whose reader is gone, the program stops, as it does on an
    # exception that is not checked, and no `rescue` or `ensure` clause sees the objects that a method left midway.
    # The block of a Ractor, which has streams of its own, installs them too.
    STREAMS = <<~RUBY.freeze
      # A write to the standard output or the standard error that fails stops the program, as the proofs read it
      module Parfe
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

      ::Parfe::StandardStream.install(::STDOUT, ::STDERR)
    RUBY

    def initialize(project)
      @project = project
    end

    # The files of the project parsed, with the constants they declare. `units` are the files as they are written,
    # which are compiled. `programs` are the `extern` declarations, the specifications, and then the implementations
    # with their methods linked to the specifications by `linkage`, which the type checker reads, and `sources` are
    # the ones of the files of the project.
    ::Parfe::Builder::Loaded = ::Data.define(:environment, :programs, :sources, :linkage, :units, :diagnostics); class ::Parfe::Builder::Loaded; def initialize(environment:, programs:, sources:, linkage:, units:, diagnostics:) = super(environment: environment, programs: programs.freeze, sources: sources.freeze, linkage: linkage, units: units.freeze, diagnostics: diagnostics.freeze)







    end

    SPECIFICATION = ".parfe".freeze
    IMPLEMENTATION = ".parfeb".freeze

    # A file of the project as it is read: its path, its name in the project, which the locations have, its text, and
    # whether it is a specification
    ::Parfe::Builder::Text = ::Data.define(:path, :name, :content, :specification); class ::Parfe::Builder::Text; def initialize(path:, name:, content:, specification:) = super(path: path.freeze, name: name.freeze, content: content.freeze, specification: specification)
    end

    # The syntax tree of a file with the locations of its comments, or the error of its syntax
    ::Parfe::Builder::Parsed = ::Data.define(:program, :comments, :diagnostic); class ::Parfe::Builder::Parsed; def initialize(program: nil, comments: [].freeze, diagnostic: nil) = super(program: program, comments: comments.freeze, diagnostic: diagnostic)
    end

    def load


      diagnostics = ::Array.new()
      environment = ::Parfe::Environment.new()
      programs = ::Array.new()
      externs = ([::Parfe::Project::CORE].freeze) + @project.extern.flat_map { |directory| files(directory, ::Parfe::Builder::SPECIFICATION) }
      specification_files = files(@project.spec, ::Parfe::Builder::SPECIFICATION)
      implementation_files = files(@project.body, ::Parfe::Builder::IMPLEMENTATION)
      misplaced(specification_files, implementation_files).each do |path|
        diagnostics << misplacement(path)
      end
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
            units << unit(text.path, @project.spec, program, outcome.comments)
          else
            environment.add_implementation(program)
            implementations << program
            units << unit(text.path, @project.body, program, outcome.comments)
          end
        end
      end
      diagnostics.concat(environment.diagnostics)
      linked = ::Parfe::Linker.link(specifications, implementations)
      diagnostics.concat(linked.diagnostics)
      sources = specifications + linked.implementations
      ::Parfe::Builder::Loaded.new(
        environment: environment, programs: programs + sources, sources: sources, linkage: linked.linkage, units: units.dup,
        diagnostics: diagnostics.dup
      )
    end

    # The files in the directories of the project that are in the directory of the other kind, which are not read: the
    # implementations in that of the specifications, and the specifications in that of the implementations
    private def misplaced(specifications, implementations)
      found = files(@project.spec, ::Parfe::Builder::IMPLEMENTATION) - implementations
      found.concat(files(@project.body, ::Parfe::Builder::SPECIFICATION) - specifications)
      found
    end

    # The error of a file in the directory of the other kind
    private def misplacement(path)
      source = ::Parfe::Source.from_string("".freeze, name: @project.relative(path))
      message =
        if path.end_with?(::Parfe::Builder::IMPLEMENTATION)
          "an implementation is written in `#{@project.relative(@project.body)}`, the `source` of `body` in `parfe.yml`"
        else
          "a specification is written in `#{@project.relative(@project.spec)}`, the `source` of `spec` in `parfe.yml`"
        end
      ::Parfe::Diagnostic.new(message: message, location: ::Parfe::Location.new(source: source, start_pos: 0, end_pos: 0))
    end

    private def unit(path, directory, program, comments); comments.freeze
      output = path.delete_prefix(directory + "/".freeze) + ".rb".freeze
      ::Parfe::Builder::Unit.new(name: @project.relative(path), output: output, program: program, comments: comments)
    end

    def build


      loaded = load
      environment = loaded.environment
      units = loaded.units
      diagnostics = loaded.diagnostics.dup
      unless diagnostics.empty?
        return ::Parfe::Builder::Result.new(files: [].freeze, diagnostics: diagnostics.dup)
      end

      freezing = ::Parfe::Emitter.freezing(units.map { |unit| unit.program }, loaded.linkage)
      results = units.map { |unit| ::Parfe::Emitter.emit(environment, unit.program, freezing) }
      results.each { |compiled| diagnostics.concat(compiled.diagnostics) }
      order = load_order(units, results, environment, diagnostics)
      directory = @project.signatures
      # The errors of the names above are errors of the types of the RBS too, which are reported once
      signatures = directory && diagnostics.empty? ? signatures(loaded, diagnostics) : ::Array.new()
      unless diagnostics.empty?
        return ::Parfe::Builder::Result.new(files: [].freeze, diagnostics: diagnostics.dup)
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
      loader = ::File.join(@project.output, ::Parfe::Builder::LOADER).freeze
      ::FileUtils.mkdir_p(@project.output)
      required = (features + adding_features(loaded.programs, environment)).uniq.sort
      ::File.write(loader, loader_source(required, order.map { |index| units.fetch(index).output }))
      written = signatures.map do |signature|
        path = ::File.join(directory || "".freeze, signature.output).freeze
        ::FileUtils.mkdir_p(::File.dirname(path))
        ::File.write(path, signature.rbs)
        path
      end
      ::Parfe::Builder::Result.new(files: files + [loader].freeze, signatures: written, diagnostics: [].freeze)
    end

    # The RBS of a specification, whose `output` is relative to the directory of the RBS files
    ::Parfe::Builder::Signature = ::Data.define(:output, :rbs); class ::Parfe::Builder::Signature; def initialize(output:, rbs:) = super(output: output.freeze, rbs: rbs.freeze)
    end

    # The RBS of the specifications, with the errors of their types in `diagnostics`
    private def signatures(loaded, diagnostics)

      specifications = loaded.units.select { |unit| unit.name.end_with?(::Parfe::Builder::SPECIFICATION) }
      # The programs are the declarations of `extern`, and then the files of the project
      externs = loaded.programs.take(loaded.programs.size - loaded.sources.size)
      definitions = ::Parfe::Signatures.definitions(loaded.environment, externs, specifications.map { |unit| unit.program })
      errors = definitions.diagnostics.to_a
      unless errors.empty?
        diagnostics.concat(errors)
        return ::Array.new()
      end
      specifications.map do |unit|
        signature = ::Parfe::Signatures.write(unit.program, unit.comments, definitions)
        diagnostics.concat(signature.diagnostics)
        ::Parfe::Builder::Signature.new(output: unit.output.delete_suffix(::Parfe::Builder::SPECIFICATION + ".rb".freeze) + ".rbs".freeze, rbs: signature.rbs)
      end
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
        when ::Parfe::AST::ExternNode
          collect_adding(statement.statements, namespace, statement.feature, environment, found)
        when ::Parfe::AST::ClassNode
          path = (namespace + [statement.name].freeze).freeze
          if feature && adds?(path, statement.body, feature, environment)
            found << feature
          end
          collect_adding(statement.body, path, feature, environment, found)
        when ::Parfe::AST::ModuleNode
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
      !declaration.nil? && declaration.feature != feature && body.body.any? { |member| !::Parfe::Environment.nested?(member) }
    end

    private def files(directory, suffix)
      ::Dir.glob("**/*#{suffix}", base: directory).sort.map { |path| ::File.join(directory, path) }
    end

    private def read(path, specification)

      ::Parfe::Builder::Text.new(
        path: path.dup, name: @project.relative(path), content: ::File.read(path, encoding: "UTF-8".freeze), specification: specification
      )
    end

    # The files parsed at the same time in Ractors, as many as the processors, which take the files from the largest in
    # turn: the syntax trees are frozen, and the Ractors give them as they are
    private def parse_all(texts); texts.freeze

      count = [::Etc.nprocessors, texts.size].freeze.min || 1
      if count <= 1
        return texts.map { |text| ::Parfe::Builder.parse(text) }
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
            ::Ractor.new(texts, taken) { |texts, taken| begin; ::Parfe::StandardStream.install($stdout, $stderr) if defined?(::Parfe::StandardStream); begin; taken.map { |index| [index, ::Parfe::Builder.parse(texts.fetch(index))].freeze } ; end; rescue ::Exception; $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); end }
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
      source = ::Parfe::Source.from_string(text.content, name: text.name)
      parsed = ::Parfe::Parser.parse(source, specification: text.specification)
      ::Parfe::Builder::Parsed.new(program: parsed.program, comments: parsed.comments, diagnostic: nil)
    rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::Parfe::SyntaxError => error
      ::Parfe::Builder::Parsed.new(program: nil, diagnostic: ::Parfe::Diagnostic.new(message: error.message.dup, location: error.location))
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
        implementation = units.fetch(index).name.end_with?(::Parfe::Builder::IMPLEMENTATION)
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
            needs << ::Parfe::LoadOrder::Need.new(file: index, needed: dependency)
          end
          position += 1
        end
        index += 1
      end
      sorted = ::Parfe::LoadOrder.sort(files, needs)
      if sorted.is_a?(::Parfe::LoadOrder::Cycle)
        cycle = sorted.files
        diagnostics << ::Parfe::Diagnostic.new(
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
      lines = (["# Generated by Parfe: requires the files, each after the ones it needs when it is loaded".freeze, "".freeze, ::Parfe::Builder::STREAMS.chomp].freeze).dup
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
