# frozen_string_literal: true

# Takes the place of `rbs/collection` of the gem: the files of the gem, but those of the lockfile, of the generator of
# lockfiles, of the installer, and of the cleaner, which call the port, with what the port asks the sources of the gem
# and the directory of a collection through, and the libraries of a lockfile of the gem as the port reads them. No
# proof reads this file.

require "yaml"

require "rbs/cli/colored_io"
require "rbs/collection/sources"
require "rbs/collection/config"
require_relative "collection/config/lockfile"
require_relative "collection/config/lockfile_generator"
require_relative "collection/installer"
require_relative "collection/cleaner"

module RBS
  module Collection
    module Sources
      # A source of the gem, as the port asks it: by the names of the libraries as symbols. The generator of lockfiles
      # is given a `Failure` where the source raises. The proofs take a source to answer the same each time it is
      # asked.
      class Reader
        Failure = Config::LockfileGenerator::Failure

        # The source of the gem
        attr_reader :source

        def initialize(source)
          @source = source
        end

        def stdlib?
          @source.is_a?(Stdlib)
        end

        def has?(name)
          @source.has?(name.to_s, nil) ? true : false
        rescue StandardError => error
          raise Failure, error.message
        end

        def versions(name)
          versions = @source.versions(name.to_s).map { |version| Gem::Version.create(version) }.freeze
          # The gem raises without a message where a source has no version of a library that it has
          raise Failure, "" if versions.empty?
          versions
        rescue Failure
          raise
        rescue StandardError => error
          raise Failure, error.message
        end

        def dependencies_of(name, version)
          (@source.dependencies_of(name.to_s, version) || []).map { |dependency| dependency["name"].to_sym }.freeze
        rescue StandardError => error
          raise Failure, error.message
        end

        def kind
          case @source
          when Git then :git
          when Local then :local
          else :other
          end
        end

        def stocks?(name, version)
          @source.has?(name.to_s, version) ? true : false
        end

        def install(directory, name, version, stdout)
          @source.install(dest: directory.path, name: name.to_s, version: version, stdout: stdout)
          nil
        end
      end
    end

    # The directory of a collection, as the port reads and changes it: by the names of the libraries as symbols. The
    # proofs take nothing else to change its files while the port runs.
    class Directory
      # What the directory has of a library of a version: a file of the directory of the library
      class Item
        attr_reader :name, :version

        def initialize(name, version)
          @name = name
          @version = version
        end

        def of?(version)
          @version == version
        end
      end

      attr_reader :path

      def initialize(path)
        @path = path
      end

      def exist?
        @path.exist?
      end

      def create
        @path.mkpath
        nil
      end

      def link?(name, version)
        @path.join(name.to_s, version).symlink?
      end

      # A copy says the source that it is of in its metadata, which a source of git writes
      def copy?(name, version, source)
        metadata = @path.join(name.to_s, version, Sources::Git::METADATA_FILENAME)
        return false unless metadata.exist?

        { "name" => name.to_s, "version" => version, "source" => source.source.to_lockfile } == YAML.load(metadata.read)
      end

      def items
        @path.glob("*/*").map { |path| Item.new(path.parent.basename.to_s.to_sym, path.basename.to_s) }.freeze
      end

      def remove(item)
        path = @path.join(item.name.to_s, item.version)
        case
        when path.symlink?
          path.unlink
        when path.directory?
          FileUtils.remove_entry_secure(path.to_s)
        else
          raise
        end
        nil
      end
    end

    class Installation
      # The libraries of a lockfile of the gem
      def self.of(lockfile)
        libraries = lockfile.gems.to_h do |name, gem|
          [name.to_sym, Library.new(version: -gem[:version], source: Sources::Reader.new(gem[:source]))]
        end
        new(libraries: libraries)
      end
    end
  end
end
