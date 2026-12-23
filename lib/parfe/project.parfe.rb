# shareable_constant_value: literal

module Parfe
  # The settings of a project in `parfe.yml`. The directories are absolute.
  #
  # ```yaml
  # source: src       # the Parfe files
  # output: build     # the Ruby files and `loader.rb`
  # extern:           # the directories of the `extern` declarations
  #   - extern
  # ```
  ::Parfe::Project = ::Data.define(:root, :source, :output, :extern); class ::Parfe::Project; def initialize(root:, source:, output:, extern:) = super(root: root, source: source, output: output, extern: extern.freeze)
    # Settings that are not of the shape above
    class Error < ::StandardError
    end

    # The settings of the file of `path`, whose directory is the root of the project



    # The path of a file to show, relative to the project

  end
end
