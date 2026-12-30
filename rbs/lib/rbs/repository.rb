# frozen_string_literal: true

# Takes the place of `rbs/repository` of the gem: the class of the port, with the directories of the gem as its roots,
# `Root`, the names of the libraries as strings, and `GemRBS` and `VersionPath`, which the callers of the gem read. No
# proof reads this file.

require_relative "../../build/loader"

module RBS
  class Repository
    # `stdlib` of the gem, which is next to the `lib` that has the file of the gem of this name
    DEFAULT_STDLIB_ROOT =
      $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/repository.rb", dir) }
        .find { |path| path != __FILE__ && File.exist?(path) }
        .then { |path| Pathname(path).dirname + "../../stdlib" }

    # A directory of a repository. It has the libraries that it has where it is made.
    class Root
      attr_reader :path, :names

      def initialize(path)
        @path = path
        @names = path.each_child(false).map(&:to_s).freeze
      end

      def folders(name)
        return [].freeze unless @names.include?(name.to_s)

        library = @path + name.to_s
        library.each_child(false).filter_map do |child|
          Folder.new(version: Gem::Version.create(child.to_s), path: library + child) if Gem::Version.correct?(child.to_s)
        end.freeze
      end
    end

    # Writes to the logger that RBS has when it is called
    class Log
      def info(message)
        RBS.logger.info(message)
      end

      def warn(message)
        RBS.logger.warn(message)
      end
    end

    VersionPath = Struct.new(:gem, :version, :path, keyword_init: true)

    # The RBS of a library in a repository
    class GemRBS
      attr_reader :name, :paths

      def initialize(name:, paths:, repository:)
        @name = name
        @paths = paths
        @repository = repository
      end

      def versions
        @repository.folders(name.to_sym).to_h do |folder|
          [folder.version, VersionPath.new(gem: self, version: folder.version, path: folder.path)]
        end
      end

      def version_names
        versions.keys.sort
      end

      def oldest_version
        versions.fetch(version_names.first || raise)
      end

      def latest_version
        versions.fetch(version_names.last || raise)
      end

      def find_best_version(version)
        versions[Repository.find_best_version(version, version_names)]
      end

      def empty?
        @repository.folders(name.to_sym).empty?
      end
    end

    module Port
      attr_reader :dirs, :gems

      def initialize(no_stdlib: false)
        super(logger: Log.new)
        @dirs = []
        @gems = {}
        add(DEFAULT_STDLIB_ROOT) unless no_stdlib
      end
    end

    prepend Port

    module Candidates
      def find_best_version(version, candidates)
        raise if candidates.empty?
        super(version, candidates.dup.freeze)
      end
    end

    singleton_class.prepend Candidates

    def self.default
      new
    end

    def add(dir)
      root = Root.new(dir)
      dirs << dir
      add_root(root)
      root.names.each do |name|
        (gems[name] ||= GemRBS.new(name: name, paths: [], repository: self)).paths << dir + name
      end
    end

    def lookup(gem, version)
      _, path = lookup_path(gem, version)
      path&.path
    end

    def lookup_path(gem, version)
      gem_rbs = gems[gem]
      return if gem_rbs.nil? || gem_rbs.empty?

      folder = find(gem.to_sym, version && Gem::Version.create(version))
      [gem_rbs, VersionPath.new(gem: gem_rbs, version: folder.version, path: folder.path)]
    end
  end
end
