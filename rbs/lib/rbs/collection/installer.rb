# frozen_string_literal: true

# Takes the place of `rbs/collection/installer` of the gem: the installer of the gem, which has the installation of
# the port install the libraries of its lockfile. No proof reads this file.

module RBS
  module Collection
    class Installer
      attr_reader :lockfile
      attr_reader :stdout

      def initialize(lockfile_path:, stdout: $stdout)
        @lockfile = Config::Lockfile.from_lockfile(lockfile_path: lockfile_path, data: YAML.load_file(lockfile_path))
        @stdout = stdout
      end

      def install_from_lockfile
        Installation.of(lockfile).install(Directory.new(lockfile.fullpath), stdout)
      end
    end
  end
end
