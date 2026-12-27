# frozen_string_literal: true

# Takes the place of `rbs/collection` of the gem: the files of the gem, but `rbs/collection/config/lockfile_generator`,
# whose class is that of the port. No proof reads this file.

require "yaml"

require "rbs/cli/colored_io"
require "rbs/collection/sources"
require "rbs/collection/config"
require "rbs/collection/config/lockfile"
require_relative "collection/config/lockfile_generator"
require "rbs/collection/installer"
require "rbs/collection/cleaner"

module RBS
  module Collection
  end
end
