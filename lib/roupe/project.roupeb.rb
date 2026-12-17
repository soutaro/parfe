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
  ::Roupe::Project = ::Data.define(:root, :source, :output, :extern); class ::Roupe::Project; def initialize(root:, source:, output:, extern:) = super(root: root, source: source, output: output, extern: extern.freeze)
    class Error < ::StandardError
    end

    # The `extern` declarations of Ruby's core, which every project reads
    CORE = (::File.expand_path("prelude/core.roupe".freeze, __dir__ || ".".freeze).freeze).freeze

    def self.load(path)

      settings = ::Roupe::Project.table(::YAML.safe_load(::File.read(path)))
      unless settings
        raise ::Roupe::Project::Error.new("#{path}: expected the settings")
      end
      root = ::File.dirname(::File.expand_path(path))
      source = ::Roupe::Project.string(settings["source".freeze])
      output = ::Roupe::Project.string(settings["output".freeze])
      unless source && output
        raise ::Roupe::Project::Error.new("#{path}: `source` and `output` are the names of directories")
      end
      extern_directories = ::Roupe::Project.strings(settings.key?("extern".freeze) ? settings["extern".freeze] : ([].freeze))
      unless extern_directories
        raise ::Roupe::Project::Error.new("#{path}: `extern` is a list of the names of directories")
      end
      ::Roupe::Project.new(
        root: root,
        source: ::File.expand_path(source, root),
        output: ::File.expand_path(output, root),
        extern: extern_directories.map { |directory| ::File.expand_path(directory, root) }
      )
    end

    # The settings, which are a hash
    def self.table(value)
      case value
      when ::Hash
        value
      else
        nil
      end
    end

    # A value of the settings that is a string
    def self.string(value)
      case value
      when ::String
        value
      else
        nil
      end
    end

    # A value of the settings that is a list of strings
    def self.strings(value)
      case value
      when ::Array
        found = ::Array.new()
        elements = value.dup
        elements.each do |element|
          case element
          when ::String
            found << element
          else
            return nil
          end
        end
        found
      else
        nil
      end
    end

    # The path of a file to show, relative to the project
    def relative(path)
      path.delete_prefix(root + "/".freeze)
    end
  end
end
