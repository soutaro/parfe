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
    # Settings that are not of the shape above
    class Error < ::StandardError
    end

    # The settings of the file of `path`, whose directory is the root of the project



    # The path of a file to show, relative to the project

  end
end
