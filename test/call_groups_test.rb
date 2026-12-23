require_relative "test_helper"

# The ranks of the numbers that call each other
class CallGroupsTest < Minitest::Test
  def calls(pairs)
    Set.new(pairs.map { |caller, callee| ::Roupe::CallGroups::Call.new(caller: caller, callee: callee) })
  end

  def groups(count, pairs)
    ::Roupe::CallGroups.of(count, calls(pairs))
  end

  def test_no_calls
    found = groups(3, [])
    assert_equal 3, found.ranks.size
    assert_equal 3, found.ranks.uniq.size
    assert_empty found.recursive
  end

  def test_nothing
    found = groups(0, [])
    assert_empty found.ranks
    assert_empty found.recursive
  end

  def test_callees_are_below_their_callers
    found = groups(3, [[0, 1], [1, 2]])
    assert_operator found.ranks[1], :<, found.ranks[0]
    assert_operator found.ranks[2], :<, found.ranks[1]
    assert_empty found.recursive
  end

  def test_a_call_of_itself
    found = groups(3, [[0, 1], [1, 1], [1, 2]])
    assert_equal 3, found.ranks.uniq.size
    assert_equal Set[found.ranks[1]], found.recursive
  end

  def test_a_cycle_has_one_rank
    found = groups(5, [[0, 1], [1, 2], [2, 0], [3, 0], [2, 4]])
    assert_equal found.ranks[0], found.ranks[1]
    assert_equal found.ranks[0], found.ranks[2]
    assert_operator found.ranks[3], :>, found.ranks[0]
    assert_operator found.ranks[4], :<, found.ranks[0]
    assert_equal Set[found.ranks[0]], found.recursive
  end

  def test_two_cycles
    found = groups(5, [[0, 1], [1, 0], [1, 2], [2, 3], [3, 2], [3, 4]])
    assert_equal found.ranks[0], found.ranks[1]
    assert_equal found.ranks[2], found.ranks[3]
    assert_operator found.ranks[2], :<, found.ranks[0]
    assert_equal Set[found.ranks[0], found.ranks[2]], found.recursive
  end

  def test_the_result_is_frozen
    found = groups(2, [[0, 1]])
    assert_predicate found.ranks, :frozen?
    assert_predicate found.recursive, :frozen?
  end

  def test_a_call_of_a_number_that_is_not_counted
    [[[0, 2]], [[2, 0]], [[-1, 0]], [[0, -1]]].each do |pairs|
      error = assert_raises(RuntimeError) { groups(2, pairs) }
      assert_equal "a call of a number that is not counted", error.message
    end
  end

  # Whether `from` reaches `to` by one call or more
  def reaches?(count, pairs, from, to)
    seen = Set[]
    front = pairs.select { |caller, _| caller == from }.map(&:last)
    until front.empty?
      vertex = front.pop
      next unless seen.add?(vertex)

      front.concat(pairs.select { |caller, _| caller == vertex }.map(&:last))
    end
    seen.include?(to)
  end

  # The specification says that a callee is not above its caller. The algorithm gives more, which is tested here:
  # two numbers have one rank only where they call each other, and a rank is recursive only where its numbers call
  # themselves.
  def test_the_ranks_of_small_graphs
    random = Random.new(20261222)
    300.times do
      count = random.rand(1..7)
      pairs = Array.new(random.rand(0..12)) { [random.rand(count), random.rand(count)] }.uniq
      found = groups(count, pairs)
      assert_equal count, found.ranks.size
      pairs.each { |caller, callee| assert_operator found.ranks[callee], :<=, found.ranks[caller], pairs.inspect }
      count.times do |a|
        count.times do |b|
          next if a == b

          together = reaches?(count, pairs, a, b) && reaches?(count, pairs, b, a)
          assert_equal together, found.ranks[a] == found.ranks[b], "#{pairs.inspect}: #{a} and #{b}"
        end
        assert_equal reaches?(count, pairs, a, a), found.recursive.include?(found.ranks[a]), "#{pairs.inspect}: #{a}"
      end
    end
  end

  def test_the_groups_of_the_numbers
    found = ::Roupe::TypeChecker::MeasureCalls.recursive_groups(6, calls([[4, 1], [1, 4], [0, 4], [3, 3], [5, 2], [2, 5], [2, 0]]))
    assert_equal [[1, 4], [2, 5], [3]], found
  end
end
