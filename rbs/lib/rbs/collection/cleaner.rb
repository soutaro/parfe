# frozen_string_literal: true

# Takes the place of `rbs/collection/cleaner` of the gem: the cleaner of the gem, which has the installation of the
# port clean the directory of the collection of its lockfile. No proof reads this file.

module RBS
  module Collection
    class Cleaner
      attr_reader :lock

      def initialize(lockfile_path:)
        @lock = Config.from_path(lockfile_path)
      end

      def clean
        lockfile = Config::Lockfile.from_lockfile(lockfile_path: lock.config_path, data: lock.data)
        Installation.of(lockfile).clean(Directory.new(lockfile.fullpath))
      end
    end
  end
end
