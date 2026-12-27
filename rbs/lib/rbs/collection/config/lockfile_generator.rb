# frozen_string_literal: true

# Takes the place of `rbs/collection/config/lockfile_generator` of the gem: the class of the port, with `generate` of
# the class as the gem has it, which reads the project for the generator of the port, has it locked, and writes the
# lockfile. The generator of the port names the libraries by symbols, and asks the sources of the gem through
# `Sources::Reader`. No proof reads this file.

require_relative "../../../../build/loader"

module RBS
  module Collection
    module Sources
      # A source of the gem, as the generator of the port asks it: by the names of the libraries as symbols, with a
      # `Failure` where the source raises. The proofs take a source to answer the same each time it is asked.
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
      end
    end

    class Config
      class LockfileGenerator
        class GemfileLockMismatchError < StandardError
          def initialize(expected:, actual:)
            @expected = expected
            @actual = actual
          end

          def message
            <<~MESSAGE
              RBS Collection loads a different Gemfile.lock from before.
              The Gemfile.lock must be the same as that is recorded in rbs_collection.lock.yaml.
              Expected Gemfile.lock: #{@expected}
              Actual Gemfile.lock: #{@actual}
            MESSAGE
          end
        end

        # Writes the lockfile of the config and of the gems of Bundler, and returns it, as the gem does
        def self.generate(config:, definition:, with_lockfile: true)
          lockfile_path = Config.to_lockfile_path(config.config_path)
          lockfile = Lockfile.new(
            lockfile_path: lockfile_path,
            path: config.repo_path_data,
            gemfile_lock_path: definition.lockfile.relative_path_from(lockfile_path.parent)
          )

          if with_lockfile && lockfile_path.file?
            existing = Lockfile.from_lockfile(lockfile_path: lockfile_path, data: YAML.load_file(lockfile_path.to_s))
            validate_gemfile_lock_path!(lock: existing, gemfile_lock_path: definition.lockfile)
          end

          generator = new(
            project: project(config: config, definition: definition, existing: existing),
            logger: RBS.logger,
            gemfile_lock: definition.lockfile.to_s.freeze
          )

          begin
            generator.generate
          rescue Failure => failure
          end

          if failure
            # What the gem raises: the exception of a source, or one without a class of its own
            raise failure.cause if failure.cause
            raise failure.message unless failure.message.empty?
            raise
          end

          generator.libraries.each do |name, library|
            lockfile.gems[name.to_s] = { name: name.to_s, version: library.version, source: library.source.source }
          end
          lockfile_path.write(YAML.dump(lockfile.to_lockfile))
          lockfile
        end

        # What the generator of the port reads of the config, of the gems of Bundler, and of the lockfile before
        def self.project(config:, definition:, existing:)
          readers = {}.compare_by_identity
          reader = ->(source) { readers[source] ||= Sources::Reader.new(source) }
          base_directory = config.config_path.dirname

          entries = config.gems.map do |gem|
            source = gem["source"]
            version = gem["version"]
            Entry.new(
              name: gem["name"].to_sym,
              ignored: gem.fetch("ignore", false) ? true : false,
              stdlib: gem.dig("source", "type") == "stdlib",
              version: version && Gem::Version.create(version),
              source: source && reader.(Sources.from_config_entry(source, base_directory: base_directory))
            )
          end
          roots = definition.dependencies.map do |dependency|
            Root.new(
              name: dependency.name.to_sym,
              required: !(dependency.autorequire && dependency.autorequire.empty?),
              gemspec: dependency.source.is_a?(Bundler::Source::Gemspec)
            )
          end
          specs = definition.locked_gems.specs.to_h do |spec|
            [
              spec.name.to_sym,
              Spec.new(version: spec.version, dependencies: spec.dependencies.to_set { |dependency| dependency.name.to_sym })
            ]
          end
          libraries = (existing&.gems || {}).to_h do |name, library|
            [name.to_sym, Library.new(version: library[:version].dup.freeze, source: reader.(library[:source]), choice: nil)]
          end

          Project.new(
            entries: entries,
            sources: config.sources.map(&reader),
            stdlib: reader.(Sources::Stdlib.instance),
            roots: roots,
            specs: specs,
            existing: libraries
          )
        end
        private_class_method :project

        def self.validate_gemfile_lock_path!(lock:, gemfile_lock_path:)
          return unless lock.gemfile_lock_fullpath
          unless File.realpath(lock.gemfile_lock_fullpath) == File.realpath(gemfile_lock_path)
            raise GemfileLockMismatchError.new(expected: lock.gemfile_lock_fullpath, actual: gemfile_lock_path)
          end
        end
        private_class_method :validate_gemfile_lock_path!
      end
    end
  end
end
