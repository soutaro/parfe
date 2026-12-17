# shareable_constant_value: literal

module Roupe
  # The settings of a project in `roupe.yml`. The directories are absolute.
  #
  # ```yaml
  # source: src       # the Roupe files
  # output: build     # the Ruby files and `loader.rb`
  # extern:           # the directories of the `extern` declarations
  #   - extern
  # ```
  Project = ::Data.define(:root, :source, :output, :extern)

  class Project
    class Error < ::StandardError
    end

    # The `extern` declarations of Ruby's core, which every project reads
    CORE = ::Ractor.make_shareable(::File.expand_path("prelude/core.roupe", __dir__))

    def self.load(path)
      settings = ::YAML.safe_load(::File.read(path))
      unless settings.is_a?(::Hash)
        raise ::Roupe::Project::Error.new("#{path}: expected the settings")
      end
      root = ::File.dirname(::File.expand_path(path))
      source = settings["source"]
      output = settings["output"]
      extern_directories = settings.fetch("extern", [])
      unless source.is_a?(::String) && output.is_a?(::String)
        raise ::Roupe::Project::Error.new("#{path}: `source` and `output` are the names of directories")
      end
      unless extern_directories.is_a?(::Array) && extern_directories.all? { |directory| directory.is_a?(::String) }
        raise ::Roupe::Project::Error.new("#{path}: `extern` is a list of the names of directories")
      end
      ::Roupe::Project.new(
        root: root,
        source: ::File.expand_path(source, root),
        output: ::File.expand_path(output, root),
        extern: extern_directories.map { |directory| ::File.expand_path(directory, root) }
      )
    end

    # The path of a file to show, relative to the project
    def relative(path)
      path.delete_prefix(root + "/")
    end
  end
end
