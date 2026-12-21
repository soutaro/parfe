# shareable_constant_value: literal

module Roupe
  # The order in which `loader.rb` requires the files of a project, which are numbered: each after the files that it
  # needs when it is loaded, or a cycle of files that need each other, which no such order has
  module LoadOrder
    # `file` needs `needed` when it is loaded
    ::Roupe::LoadOrder::Need = ::Data.define(:file, :needed); class ::Roupe::LoadOrder::Need
    end

    # The files in an order where each is after the files that it needs
    ::Roupe::LoadOrder::Order = ::Data.define(:files); class ::Roupe::LoadOrder::Order; def initialize(files:) = super(files: files.freeze)
    end

    # Files where each needs the next, and the last is the first
    ::Roupe::LoadOrder::Cycle = ::Data.define(:files); class ::Roupe::LoadOrder::Cycle; def initialize(files:) = super(files: files.freeze)
    end

    # `order` has each file once, and nothing else




    # No file of `order` needs itself or one after it



    # Each file of `path` needs the next, and `path` ends where it begins





    # The files in an order where each is after the files that it needs, or a cycle of the files, which no such order
    # has






  end
end
