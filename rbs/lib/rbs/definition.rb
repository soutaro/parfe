# frozen_string_literal: true

# Takes the place of `rbs/definition` of the gem: the file of the gem, with the ancestors of the port, `Ancestor`,
# `InstanceAncestors`, and `SingletonAncestors`, in the place of its own. No proof reads this file.

require_relative "../../build/loader"

module RBS
  class Definition
    ported = %i[Ancestor InstanceAncestors SingletonAncestors].to_h { |name| [name, remove_const(name)] }
    require $LOAD_PATH.lazy.map { |dir| File.expand_path("rbs/definition.rb", dir) }.find { |path| path != __FILE__ && File.exist?(path) }
    ported.each do |name, value|
      remove_const(name)
      const_set(name, value)
    end
  end
end
