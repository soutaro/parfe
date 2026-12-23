# shareable_constant_value: literal

module Parfe
  # The settings of a project in `parfe.yml`. The directories are absolute.
  #
  # ```yaml
  # spec:
  #   source: spec    # the specifications (`.parfe`)
  # body:
  #   source: src     # the implementations (`.parfeb`), which can be in the directory of the specifications
  #   output: build   # the Ruby files of both and `loader.rb`
  # extern:           # the directories of the `extern` declarations
  #   - extern
  # ```
  ::Parfe::Project = ::Data.define(:root, :spec, :body, :output, :extern); class ::Parfe::Project; def initialize(root:, spec:, body:, output:, extern:) = super(root: root, spec: spec, body: body, output: output, extern: extern.freeze)






    # Settings that are not of the shape above
    class Error < ::StandardError
    end

    # The settings of the file of `path`, whose directory is the root of the project



    # The path of a file to show, relative to the project

  end
end
