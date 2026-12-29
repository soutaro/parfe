# frozen_string_literal: true

# Takes the place of `rbs/collection/config/lockfile` of the gem: the file of the gem, with a
# `check_rbs_availability!` that asks the installation of the port whether the directory of the collection has the RBS
# of the libraries of the lockfile. No proof reads this file.

require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/collection/config/lockfile.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }

module RBS
  module Collection
    class Config
      class Lockfile
        module Port
          def check_rbs_availability!
            raise CollectionNotAvailable unless Installation.of(self).available?(Directory.new(fullpath))
          end
        end

        prepend Port
      end
    end
  end
end
