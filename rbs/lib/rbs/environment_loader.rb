# frozen_string_literal: true

# Takes the place of `rbs/environment_loader` of the gem: the file of the gem, whose loader asks the libraries of the
# port which libraries it loads and where each of them is. The rest of the loader, which reads the files of the
# directories, is that of the gem. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/environment_loader.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }

module RBS
  class EnvironmentLoader
    class Libraries
      # The gems that are installed
      class Gems
        def folder(library)
          EnvironmentLoader.gem_sig_path(library.name.to_s, library.version&.to_s)&.last
        end

        def version(name)
          spec, = EnvironmentLoader.gem_sig_path(name.to_s, nil)
          spec&.version&.to_s&.to_sym
        end

        def dependencies(library)
          Libraries.dependencies(Collection::Sources::Rubygems.instance, library)
        end
      end

      # The standard libraries of rbs-gem
      class Stdlib
        def dependencies(library)
          Libraries.dependencies(Collection::Sources::Stdlib.instance, library)
        end
      end

      # The repository of a loader
      class Shelves
        def initialize(repository)
          @repository = repository
        end

        def folder(library)
          @repository.lookup(library.name.to_s, library.version&.to_s)
        end
      end

      # What the manifest.yaml of the library in the source of a collection names, or nil where it does not have it
      def self.dependencies(source, library)
        name = library.name.to_s
        version = library.version&.to_s
        return unless source.has?(name, version)

        version ||= source.versions(name).last || raise
        (source.dependencies_of(name, version) || []).to_set { |needed| Library.new(name: needed["name"].to_sym, version: nil) }.freeze
      end
    end

    module Port
      def initialize(core_root: DEFAULT_CORE_ROOT, repository: Repository.new)
        super
        @libraries = Libraries.new(
          gems: Libraries::Gems.new,
          stdlib: Libraries::Stdlib.new,
          repository: Libraries::Shelves.new(repository),
          logger: Repository::Log.new
        )
      end

      def libs
        @libraries.to_set.to_set { |library| Library.new(name: library.name.to_s, version: library.version&.to_s) }
      end

      def add(path: nil, library: nil, version: nil, resolve_dependencies: true, inline: nil)
        return super if path || inline || !library

        added = Libraries::Library.new(name: library.to_sym, version: version&.to_sym)
        resolve_dependencies ? @libraries.add(added) : @libraries.add_locked(added)
      end

      def add_collection(lockfile)
        lockfile.check_rbs_availability!
        repository.add(lockfile.fullpath)

        lockfile.gems.each_value do |gem|
          library = Libraries::Library.new(name: gem[:name].to_sym, version: gem[:version].to_sym)
          if gem[:source].is_a?(Collection::Sources::Rubygems)
            @libraries.add_locked_gem(library)
          else
            @libraries.add_locked(library)
          end
        end
      end

      def has_library?(library:, version:)
        !@libraries.folder(Libraries::Library.new(name: library.to_sym, version: version&.to_sym)).nil?
      end

      def each_dir
        yield :core, core_root if core_root

        libs.zip(@libraries.to_set) do |lib, library|
          yield lib, @libraries.folder(library) || raise(UnknownLibraryError.new(lib: lib))
        end

        dirs.each { |dir| yield dir, dir }
      end
    end

    prepend Port
    remove_method :resolve_dependencies
  end
end
