# shareable_constant_value: literal

module Parfe
  class Project
    # The `extern` declarations of Ruby's core, which every project reads
    CORE = (::File.expand_path("prelude/core.parfe".freeze, __dir__ || ".".freeze).freeze).freeze

    def self.load(path)
      unless ::File.exist?(path)
        raise ::Parfe::Project::Error.new("#{path} is not found: it has the settings of a project, `spec` and `body`")
      end
      settings = ::Parfe::Project::Settings.table(::YAML.safe_load(::File.read(path)))
      unless settings
        raise ::Parfe::Project::Error.new("#{path}: expected the settings")
      end
      root = ::File.dirname(::File.expand_path(path))
      spec_settings = ::Parfe::Project::Settings.table(settings["spec".freeze])
      body_settings = ::Parfe::Project::Settings.table(settings["body".freeze])
      unless spec_settings && body_settings
        raise ::Parfe::Project::Error.new("#{path}: expected the settings of `spec` and `body`")
      end
      spec = ::Parfe::Project::Settings.string(spec_settings["source".freeze])
      unless spec
        raise ::Parfe::Project::Error.new("#{path}: `source` of `spec` is the name of a directory")
      end
      signatures = ::Parfe::Project::Settings.string(spec_settings["output".freeze])
      if signatures.nil? && spec_settings.key?("output".freeze)
        raise ::Parfe::Project::Error.new("#{path}: `output` of `spec` is the name of a directory")
      end
      body = ::Parfe::Project::Settings.string(body_settings["source".freeze])
      output = ::Parfe::Project::Settings.string(body_settings["output".freeze])
      unless body && output
        raise ::Parfe::Project::Error.new("#{path}: `source` and `output` of `body` are the names of directories")
      end
      extern_directories = ::Parfe::Project::Settings.strings(settings.key?("extern".freeze) ? settings["extern".freeze] : ([].freeze))
      unless extern_directories
        raise ::Parfe::Project::Error.new("#{path}: `extern` is a list of the names of directories")
      end
      # Without it every method of the implementations would be reported. The directory of the implementations can be
      # missing, as in a project whose specifications are written first.
      specifications = ::File.expand_path(spec, root)
      unless ::File.exist?(specifications)
        raise ::Parfe::Project::Error.new("#{path}: the directory of `spec`, `#{spec}`, is not found")
      end
      ::Parfe::Project.new(
        root: root,
        spec: specifications,
        body: ::File.expand_path(body, root),
        output: ::File.expand_path(output, root),
        extern: extern_directories.map { |directory| ::File.expand_path(directory, root) },
        signatures: signatures ? ::File.expand_path(signatures, root) : nil
      )
    end

    # The values of the settings, of the types that they are read as
    module Settings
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
    end

    # The path of a file to show, relative to the project
    def relative(path)
      path.delete_prefix(root + "/".freeze)
    end
  end
end
