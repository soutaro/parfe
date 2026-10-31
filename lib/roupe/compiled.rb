# The parts of Roupe written in Roupe, which `rake compile` writes into `build/`.
#
# `require "roupe"` does not load them, because compiling them needs `roupe` before they exist.
loader = ::File.expand_path("../../build/loader.rb", __dir__)
unless ::File.exist?(loader)
  raise ::LoadError.new("#{loader} does not exist: run `rake compile`")
end
require loader
