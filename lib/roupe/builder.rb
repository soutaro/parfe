module Roupe
  # Compiles the Roupe files of a project into Ruby files, and writes `loader.rb`, which requires the features of the
  # `extern` declarations they use and then the files, each after the ones it needs when it is loaded.
  #
  # The files are compiled without type checking, which `roupe check` does. Syntax errors, constants that cannot be
  # found, and files that need each other when they are loaded stop the build.
  class Builder
    # A Roupe file of the project. `name` is relative to the project, and `output` to the output directory.
    Unit = ::Data.define(:name, :output, :program)

    # The paths of the files written, and the errors
    Result = ::Data.define(:files, :diagnostics)

    LOADER = "loader.rb"

    def initialize(project)
      @project = project
    end

    # The files of the project parsed, with the constants they declare. `programs` are the `extern` declarations and
    # the files, and `units` the files.
    Loaded = ::Data.define(:environment, :programs, :units, :diagnostics)

    def load
      diagnostics = []
      environment = ::Roupe::Environment.new
      programs = []
      externs = [::Roupe::Project::CORE] + @project.extern.flat_map { |directory| roupe_files(directory) }
      externs.each do |path|
        program = parse(path, diagnostics)
        if program
          environment.add(program)
          programs << program
        end
      end
      units = []
      roupe_files(@project.source).each do |path|
        program = parse(path, diagnostics)
        if program
          environment.add(program)
          programs << program
          output = path.delete_prefix(@project.source + "/").delete_suffix(".roupe") + ".rb"
          units << ::Roupe::Builder::Unit.new(name: @project.relative(path), output: output, program: program)
          if output == ::Roupe::Builder::LOADER
            diagnostics << ::Roupe::Diagnostic.new(message: "the output would overwrite the loader", location: program.location)
          end
        end
      end
      diagnostics.concat(environment.diagnostics)
      ::Roupe::Builder::Loaded.new(environment: environment, programs: programs, units: units, diagnostics: diagnostics)
    end

    def build
      loaded = load
      environment = loaded.environment
      units = loaded.units
      diagnostics = loaded.diagnostics.dup
      unless diagnostics.empty?
        return ::Roupe::Builder::Result.new(files: [], diagnostics: diagnostics)
      end

      results = units.map { |unit| ::Roupe::Emitter.emit(environment, unit.program) }
      results.each { |result| diagnostics.concat(result.diagnostics) }
      order = load_order(units, results, environment, diagnostics)
      unless diagnostics.empty?
        return ::Roupe::Builder::Result.new(files: [], diagnostics: diagnostics)
      end

      files = order.map do |index|
        path = ::File.join(@project.output, units[index].output)
        ::FileUtils.mkdir_p(::File.dirname(path))
        ::File.write(path, results[index].ruby)
        path
      end
      features = results.flat_map do |result|
        result.references.filter_map do |path|
          declaration = environment.declaration(path)
          declaration && declaration.extern ? declaration.feature : nil
        end
      end
      loader = ::File.join(@project.output, ::Roupe::Builder::LOADER)
      ::FileUtils.mkdir_p(@project.output)
      ::File.write(loader, loader_source(features.uniq.sort, order.map { |index| units[index].output }))
      ::Roupe::Builder::Result.new(files: files + [loader], diagnostics: [])
    end

    private def roupe_files(directory)
      ::Dir.glob("**/*.roupe", base: directory).sort.map { |path| ::File.join(directory, path) }
    end

    private def parse(path, diagnostics)
      source = ::Roupe::Source.from_string(::File.read(path, encoding: "UTF-8"), name: @project.relative(path))
      ::Roupe::Parser.parse(source).program
    rescue ::Roupe::SyntaxError => error
      diagnostics << ::Roupe::Diagnostic.new(message: error.message, location: error.location)
      nil
    end

    # The indexes of the units, each after the ones it needs when it is loaded.
    #
    # A constant it uses needs the file of its definition, or the first file that declares it when it has none, which
    # creates it. A namespace it opens needs only its definition: opening creates the namespace too.
    private def load_order(units, results, environment, diagnostics)
      indexes = {}
      units.each_with_index { |unit, index| indexes[unit.name] = index }
      dependencies = results.each_with_index.map do |result, index|
        used = result.load_references.filter_map do |path|
          declaration = environment.declaration(path)
          if declaration && !declaration.extern
            indexes[declaration.location.source.name]
          end
        end
        opened = result.namespaces.filter_map do |path|
          declaration = environment.declaration(path)
          if declaration && declaration.definition && !declaration.extern
            indexes[declaration.location.source.name]
          end
        end
        (used + opened).uniq - [index]
      end

      order = []
      remaining = (0...units.size).to_a
      until remaining.empty?
        ready = remaining.find { |index| dependencies[index].all? { |dependency| order.include?(dependency) } }
        if ready.nil?
          # Every remaining unit needs another remaining one, so following them reaches a cycle
          path = [remaining[0]]
          until path.count(path[-1]) > 1
            path << (dependencies[path[-1]].find { |dependency| remaining.include?(dependency) } || path[-1])
          end
          cycle = path.drop(path.index(path[-1]) || 0)
          diagnostics << ::Roupe::Diagnostic.new(
            message: "the files need each other when they are loaded: #{cycle.map { |index| units[index].name }.join(" → ")}",
            location: units[cycle[0]].program.location
          )
          return order
        end
        order << ready
        remaining.delete(ready)
      end
      order
    end

    private def loader_source(features, outputs)
      lines = ["# Generated by Roupe: requires the files, each after the ones it needs when it is loaded"]
      unless features.empty?
        lines << ""
        features.each { |feature| lines << "require #{feature.inspect}" }
      end
      lines << ""
      outputs.each { |output| lines << "require_relative #{output.delete_suffix(".rb").inspect}" }
      lines.join("\n") + "\n"
    end
  end
end
