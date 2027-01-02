require_relative "lib/parfe/version.parfe"

Gem::Specification.new do |spec|
  spec.name          = "parfe"
  spec.version       = Parfe::VERSION
  spec.authors       = ["Soutaro Matsumoto"]
  spec.email         = ["matsumoto@soutaro.com"]

  spec.summary       = "A typed language with refinement types that compiles to Ruby"
  spec.description   = "A typed language with refinement types and contracts that compiles to Ruby"
  spec.homepage      = "https://github.com/soutaro/parfe"
  spec.license       = "MIT"

  spec.metadata["changelog_uri"] = "https://github.com/soutaro/parfe/blob/main/CHANGELOG.md"

  spec.files         = Dir["lib/**/*.rb", "lib/**/*.parfe", "sig/**/*.rbs", "exe/*", "README.md", "CHANGELOG.md", "LICENSE"]
  spec.bindir        = "exe"
  spec.executables   = ["parfe"]
  spec.require_paths = ["lib"]

  spec.required_ruby_version = ">= 4.1.0"
end
