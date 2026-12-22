require_relative "test_helper"

# The report of `roupe review`, of the files as they are parsed
class ReviewTest < Minitest::Test
  def parse(text, name)
    ::Roupe::Parser.parse(::Roupe::Source.from_string(text, name: name), specification: name.end_with?(".roupe")).program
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

  SPECIFICATION = <<~ROUPE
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
  ROUPE

  IMPLEMENTATION = <<~ROUPE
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
  ROUPE

  def test_methods_that_the_proofs_trust
    specification = parse(SPECIFICATION, "shop.roupe")
    implementation = parse(IMPLEMENTATION, "shop.roupeb")
    report = ::Roupe::Review.report([specification], [implementation], [], [])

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
    declarations = parse(<<~ROUPE, "declarations.roupeb")
      import Shop::{Cart}
      type cents = Integer
      measure twice(n :: Integer) → Integer ≜ n + n
      class Shelf
        Shelf.new
      end
    ROUPE
    code = parse(<<~ROUPE, "main.roupeb")
      class Main
      end
      puts 1
    ROUPE
    report = ::Roupe::Review.report([], [declarations, code], [], [])

    assert_equal [code], report.unspecified
  end

  def test_loops_and_called_methods
    implementation = parse(<<~ROUPE, "walk.roupeb")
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
    ROUPE
    step = implementation.statements.body.fetch(0).body.body.fetch(0)
    inner = step.body.body.fetch(1).location
    outer = implementation.statements.body.fetch(2).location
    called = ::Roupe::Review::Called.new(owner: [:Walk], node: step)
    report = ::Roupe::Review.report([], [implementation], [called], [inner, outer])

    assert_equal [inner, outer], report.loops.map { |row| row.location }
    assert_equal ["Walk#step"], names([report.loops.fetch(0).place])
    assert_nil report.loops.fetch(1).place
    assert_equal [called], report.called
  end
end
