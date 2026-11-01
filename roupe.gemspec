require_relative "lib/roupe/version"

Gem::Specification.new do |spec|
  spec.name          = "roupe"
  spec.version       = Roupe::VERSION
  spec.authors       = ["Soutaro Matsumoto"]
  spec.email         = ["matsumoto@soutaro.com"]

  spec.summary       = "A typed language with refinement types that compiles to Ruby"
  spec.description   = "A typed language with refinement types and contracts that compiles to Ruby"
  spec.homepage      = "https://github.com/soutaro/roupe"
  spec.license       = "MIT"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/soutaro/roupe"

  spec.files         = Dir["lib/**/*.rb", "lib/**/*.roupe", "build/**/*.rb", "exe/*", "README.md", "LICENSE"]
  spec.bindir        = "exe"
  spec.executables   = ["roupe"]
  spec.require_paths = ["lib"]

  spec.required_ruby_version = ">= 4.0.0"
end
