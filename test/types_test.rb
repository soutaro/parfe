require_relative "test_helper"

# The union of types: which members it has, which the specification of `Types.union` does not say
class TypesTest < Minitest::Test
  Types = ::Roupe::TypeChecker::Types

  def instance(name, *arguments)
    Types::ClassInstance.new(name: [name], arguments: arguments)
  end

  def integer = instance(:Integer)

  def string = instance(:String)

  def symbol = instance(:Symbol)

  def test_no_types
    assert_equal Types::Bottom.new, Types.union([])
  end

  def test_one_type
    assert_equal integer, Types.union([integer])
  end

  def test_members_in_their_order
    union = Types.union([integer, string, symbol])
    assert_instance_of Types::Union, union
    assert_equal [integer, string, symbol], union.types
    assert_equal "Integer | String | Symbol", union.to_s
  end

  def test_equal_members_once
    assert_equal integer, Types.union([integer, instance(:Integer)])
    assert_equal [integer, string], Types.union([integer, string, instance(:Integer), instance(:String)]).types
    assert_equal [instance(:Array, integer), instance(:Array, string)],
      Types.union([instance(:Array, integer), instance(:Array, string), instance(:Array, instance(:Integer))]).types
  end

  def test_bottom_disappears
    assert_equal Types::Bottom.new, Types.union([Types::Bottom.new, Types::Bottom.new])
    assert_equal integer, Types.union([Types::Bottom.new, integer])
    assert_equal [integer, string], Types.union([integer, Types::Bottom.new, string]).types
  end

  def test_members_of_unions
    inner = Types.union([integer, string])
    assert_equal [integer, string, symbol], Types.union([inner, symbol]).types
    assert_equal [symbol, integer, string], Types.union([symbol, inner]).types
    assert_equal [integer, string], Types.union([inner, inner]).types
    assert_equal [integer, string, symbol], Types.union([inner, Types.union([string, symbol])]).types
    assert_equal inner, Types.union([inner])
  end

  def test_unknown_absorbs
    assert_equal Types::Unknown.new, Types.union([integer, Types::Unknown.new, string])
    assert_equal Types::Unknown.new, Types.union([Types::Unknown.new])
  end

  def test_an_error_absorbs
    assert_equal Types::Invalid.new, Types.union([integer, Types::Invalid.new])
    assert_equal Types::Invalid.new, Types.union([Types::Unknown.new, Types::Invalid.new, string])
  end

  # More members than a search of the array finds, which a table finds
  def test_many_members
    names = (0...40).map { |index| :"Class#{index}" }
    members = names.map { |name| instance(name) }
    union = Types.union(members + members.reverse + [Types.union(members.first(12))])
    assert_equal members, union.types
  end

  def test_optional
    assert_equal [integer, Types::Nil.new], Types.optional(integer).types
    assert_equal [integer, Types::Nil.new], Types.optional(Types.optional(integer)).types
  end
end
