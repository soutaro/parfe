require_relative "test_helper"

# The report of `parfe review`, of the files as they are parsed
class ReviewTest < Minitest::Test
  def parse(text, name)
    ::Parfe::Parser.parse(::Parfe::Source.from_string(text, name: name), specification: name.end_with?(".parfe")).program
  end

  # `Shop::Cart#add`, with the reason where there is one
  def names(methods)
    methods.map do |method|
      path = []
      namespace = method.namespace
      while namespace
        path.unshift(namespace.name)
        namespace = namespace.outer
      end
      "#{path.join("::")}#{method.node.singleton ? "." : "#"}#{method.node.name}"
    end
  end

  SPECIFICATION = <<~PARFE
    module Shop
      class Cart
        trusted pure def count → Integer

        def add(item :: Integer) → void
          decreases trusted

        def clear → void
      end

      interface Priced
        def price → Integer
          decreases trusted
      end

      data Item(price :: Integer)
        trusted pure def label → String
      end
    end

    class Basket < Shop::Cart
      redefine def add(item :: Integer) → void
    end
  PARFE

  IMPLEMENTATION = <<~PARFE
    module Shop
      class Cart
        def add(item)
        end

        def clear
          decreases trusted
        end
      end

      class Shelf
        redefine def stock → Integer
          decreases trusted
          0
        end

        module Labels
          def self.all → Integer
            decreases trusted
            0
          end
        end
      end
    end
  PARFE

  def test_methods_that_the_proofs_trust
    specification = parse(SPECIFICATION, "shop.parfe")
    implementation = parse(IMPLEMENTATION, "shop.parfeb")
    report = ::Parfe::Review.report([specification], [implementation], [], [], [])

    assert_equal [specification], report.specifications
    assert_equal ["Shop::Cart#count", "Shop::Item#label"], names(report.trusted)
    assert_equal ["Basket#add", "Shop::Shelf#stock"], names(report.redefined)
    assert_equal(
      ["Shop::Cart#add", "Shop::Priced#price", "Shop::Cart#clear", "Shop::Shelf#stock", "Shop::Shelf::Labels.all"],
      names(report.decreasing)
    )
    assert_equal [], report.unspecified
  end

  def test_files_with_code
    declarations = parse(<<~PARFE, "declarations.parfeb")
      import Shop::{Cart}
      type cents = Integer
      measure twice(n :: Integer) → Integer ≜ n + n
      class Shelf
        Shelf.new
      end
    PARFE
    code = parse(<<~PARFE, "main.parfeb")
      class Main
      end
      puts 1
    PARFE
    report = ::Parfe::Review.report([], [declarations, code], [], [], [])

    assert_equal [code], report.unspecified
  end

  def test_loops_and_called_methods
    implementation = parse(<<~PARFE, "walk.parfeb")
      class Walk
        def step(n :: Integer) → Integer
          var i = 0
          while i != n
            decreases trusted
            i += 1
          end
          i
        end
      end
      var i = 0
      while i != 3
        decreases trusted
        i += 1
      end
    PARFE
    step = implementation.statements.body.fetch(0).body.body.fetch(0)
    inner = step.body.body.fetch(1).location
    outer = implementation.statements.body.fetch(2).location
    called = ::Parfe::Review::Called.new(owner: [:Walk], node: step)
    report = ::Parfe::Review.report([], [implementation], [called], [inner, outer], [inner])

    assert_equal [inner, outer], report.loops.map { |row| row.location }
    assert_equal ["Walk#step"], names([report.loops.fetch(0).place])
    assert_nil report.loops.fetch(1).place
    assert_equal [inner], report.functions.map { |row| row.location }
    assert_equal ["Walk#step"], names([report.functions.fetch(0).place])
    assert_equal [called], report.called
  end
end
