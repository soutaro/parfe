require_relative "test_helper"

class SMTTest < Minitest::Test
  def quote(name)
    ::Parfe::TypeChecker::SMT.quote(name)
  end

  def test_quote
    assert_equal "x.1", quote("x.1")
    assert_equal "<=", quote("<=")
    assert_equal "Cart@state.3", quote("Cart@state.3")
    assert_equal "|Shop::Cart@state.3|", quote("Shop::Cart@state.3")
    assert_equal "|v.:paid|", quote("v.:paid")
    assert_equal "|is Shop::Cart|", quote("is Shop::Cart")
    assert_equal "|Array#size|", quote("Array#size")
    assert_equal "|1st|", quote("1st")
    assert_equal "||", quote("")

    # `|` and `\` cannot be in `| |`
    assert_equal "|v.:%7C|", quote("v.:|")
    assert_equal "|v.:%7C%7C|", quote("v.:||")
    assert_equal "|v.:%5C%5C|", quote("v.:\\\\")
    assert_equal "%7C.8", quote("|.8")
    # A symbol is on one line, of ASCII
    assert_equal "|v.:a%0Aend%0Ab|", quote("v.:a\nend\nb")
    assert_equal "|v.:%E6%97%A5%E6%9C%AC|", quote("v.:日本")
    # `%` is not taken for the `%` of another name
    assert_equal "%25.3", quote("%.3")
    assert_equal "|v.:a%257Cb|", quote("v.:a%7Cb")
    refute_equal quote("v.:a|b"), quote("v.:a%7Cb")
  end

  # A term that is in a term more than once, as the same object, is written once, in `let`, after the terms in it
  def test_shared_text
    smt = ::Parfe::TypeChecker::SMT
    inner = smt.apply("f", [smt.named("x")])
    outer = smt.apply("g", [inner, inner])
    term = smt.apply("and", [smt.apply("p", [outer]), smt.apply("q", [outer, inner])])
    assert_equal "(and (p (g (f x) (f x))) (q (g (f x) (f x)) (f x)))", term.to_s
    assert_equal "(let ((|shared 0| (g (f x) (f x)))) (and (p |shared 0|) (q |shared 0| (f x))))", smt.shared_text(term)
    # Equal terms that are different objects are written each time
    assert_equal "(h (f x) (f x))", smt.shared_text(smt.apply("h", [inner, smt.apply("f", [smt.named("x")])]))
    solver = smt::Solver.new
    begin
      commands = ["(declare-fun f (Int) Int)", "(declare-fun g (Int Int) Int)", "(declare-const x Int)"]
      shared = smt.apply("g", [smt.apply("f", [smt.named("x")]), smt.apply("f", [smt.named("x")])])
      written = smt.apply("and", [smt.apply("=", [shared, smt.number(3)]), smt.apply("not", [smt.apply("=", [shared, smt.number(3)])])])
      answer = ::Timeout.timeout(60) { solver.check(commands + ["(assert #{smt.shared_text(written)})"], []) }
      assert_equal :unsat, answer.status, answer.message
    ensure
      solver.close
    end
  end

  # Two terms that are made apart are the same where they are written the same, and are compared, hashed, and read by
  # their applications, each once, where the places of them are too many to walk
  def test_shared_terms
    smt = ::Parfe::TypeChecker::SMT
    deep = ->(name) { 200.times.inject(smt.apply("f", [smt.named(name)])) { |term, _| smt.apply("g", [term, term]) } }
    Timeout.timeout(20) do
      first = deep.("x")
      assert first == deep.("x")
      assert first.eql?(deep.("x"))
      refute first == deep.("y")
      assert_equal 1, { first => true, deep.("x") => true }.size
      refute smt.bound?(first)
      assert smt.bound?(deep.("?x"))
      origins = []
      assert smt.substitute(deep.("?x"), "?x", smt.named("x"), origins) == first
      assert_same first, smt.substitute(first, "?x", smt.named("y"), origins)
      survey = smt::Survey.new
      survey.add(first)
      assert_equal 201, survey.applications.size
      assert_equal 199, smt.shared_text(first).scan("(let ").size
    end
  end

  # Z3 reads each name as one symbol, and writes it as it is written here
  def test_names
    names = (0..127).map { |byte| "n#{byte.chr}" } + (0..127).map { |byte| "#{byte.chr}.1" } + ["é", "日本語", "v.:😀", "a|b", "a%7Cb", "\\|", "|\\"]
    assert_equal names.size, names.map { |name| quote(name) }.uniq.size
    solver = ::Parfe::TypeChecker::SMT::Solver.new
    begin
      commands = names.each_with_index.flat_map do |name, index|
        ["(declare-const #{quote(name)} Int)", "(assert (= #{quote(name)} #{index}))"]
      end
      answer = ::Timeout.timeout(60) { solver.check(commands, names.map { |name| quote(name) }) }
      assert_equal :sat, answer.status, answer.message
      names.each_with_index { |name, index| assert_equal index.to_s, answer.values[quote(name)], name.inspect }
    ensure
      solver.close
    end
  end

  # Z3 reads the characters of a text as Ruby has them
  def test_characters
    smt = ::Parfe::TypeChecker::SMT
    assert_equal "\"abc\"", smt.characters("abc").to_s
    assert_equal "\"a\"\"b\\u{5c}\\u{a}\\u{e9}\"", smt.characters("a\"b\\\né").to_s
    texts = ["", "abc", "a\"b\"\"", "\\u{41}", "\\x41\\", "\n\t\0", "é√日本", "😀", "\u{2FFFF}", (0..127).map { |byte| byte.chr }.join]
    solver = smt::Solver.new
    begin
      texts.each_with_index do |text, index|
        commands = ["(declare-const s#{index} String)", "(assert (= s#{index} #{smt.characters(text)}))"]
        codes = (0...text.size).map { |at| "(str.to_code (str.at s#{index} #{at}))" }
        answer = ::Timeout.timeout(60) { solver.check(commands, ["(str.len s#{index})"] + codes) }
        assert_equal :sat, answer.status, answer.message
        assert_equal text.size.to_s, answer.values["(str.len s#{index})"], text.inspect
        assert_equal text.each_char.map { |character| character.ord.to_s }, codes.map { |code| answer.values[code] }, text.inspect
      end
    ensure
      solver.close
    end
  end

  def test_solver
    solver = ::Parfe::TypeChecker::SMT::Solver.new
    begin
      answer = solver.check(["(declare-const x Int)", "(assert (< 1 x 3))"], ["x"])
      assert_equal :sat, answer.status
      assert_equal({ "x" => "2" }, answer.values)

      # An error of a command is of its query, though the rest of the query has an answer
      answer = solver.check(["(declare-const x Int)", "(assert (< y 1))", "(assert (< x x))"], [])
      assert_equal :rejected, answer.status
      assert_match(/\A\(error "line \d+ column \d+: unknown constant y"\)\nunsat\z/, answer.message)

      # The query after it does not see it
      answer = solver.check(["(declare-const x Int)", "(assert (< x x))"], [])
      assert_equal :unsat, answer.status
      assert_nil answer.message
    ensure
      solver.close
    end
  end

  # Z3 answers a query with the values that it finds after the queries before it, and after `forget` with those that
  # it finds when it has just started
  def test_solver_forgets
    function = [
      "(declare-fun f (Int) Int)", "(declare-const n Int)", "(assert (< (f n) 0))", "(assert (> n 100))",
      "(assert (= (f (- n 1)) (+ (f n) n)))"
    ]
    sequences = [
      "(declare-const a (Seq Int))", "(declare-const b (Seq Int))", "(assert (> (seq.len a) 2))",
      "(assert (not (= (seq.++ a b) (seq.++ b a))))"
    ]
    solver = ::Parfe::TypeChecker::SMT::Solver.new
    begin
      # Z3 has not started
      solver.forget
      answer = solver.check(sequences, ["(seq.nth a 0)"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "(seq.nth a 0)" => "15" }, answer.values)
      solver.forget
      assert_equal :sat, solver.check(function, ["n", "(f n)"]).status
      answer = solver.check(sequences, ["(seq.nth a 0)"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "(seq.nth a 0)" => "4" }, answer.values)

      solver.forget
      answer = solver.check(sequences, ["(seq.nth a 0)"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "(seq.nth a 0)" => "15" }, answer.values)
    ensure
      solver.close
    end
  end

  # Whether Z3 finds soon that a query is not satisfiable: not where it is, where Z3 does not say, or where a command is
  # wrong, for which the query is given to `check`
  def test_solver_refutes
    solver = ::Parfe::TypeChecker::SMT::Solver.new
    begin
      assert solver.refutes?(["(declare-const x Int)", "(assert (< x x))"])
      refute solver.refutes?(["(declare-const x Int)", "(assert (< 1 x 3))"])
      refute solver.refutes?(["(declare-const x Int)", "(assert (< y 1))", "(assert (< x x))"])
      products = ["(declare-const x Int)", "(declare-const y Int)", "(declare-const z Int)", "(assert (< 0 x y z))"]
      refute solver.refutes?(products + ["(assert (= (* z z z) (+ (* x x x) (* y y y))))"])

      # The queries after it do not see them
      answer = solver.check(["(declare-const x Int)", "(assert (< 1 x 3))"], ["x"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "x" => "2" }, answer.values)
    ensure
      solver.close
    end
  end

  # A query that Z3 does not answer with the limit of its resources is given to it again after `(reset)`
  def test_solver_asks_again
    solver = ::Parfe::TypeChecker::SMT::Solver.new(limit: 1)
    begin
      product = ["(declare-const x Int)", "(declare-const y Int)", "(assert (= (* x y) 91))"]
      answer = solver.check(product + ["(assert (< 1 x y))"], ["x", "y"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "x" => "7", "y" => "13" }, answer.values)

      # The queries after it do not see it
      answer = solver.check(["(declare-const x Int)", "(assert (< 1 x 3))"], ["x"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "x" => "2" }, answer.values)
      answer = solver.check(product + ["(assert (< 13 x y))"], [])
      assert_equal :unsat, answer.status, answer.message

      # An error of a command is of its query
      answer = solver.check(["(declare-const x Int)", "(assert (< y 1))", "(assert (< x x))"], [])
      assert_equal :rejected, answer.status
    ensure
      solver.close
    end
  end

  # A query that Z3 does not answer in ten seconds is given to it with other seeds, one of which answers it at once: the
  # last `n` elements of `s + t` are those of `t`, of an `n` that is not larger than the size of `t`
  def test_solver_asks_with_other_seeds
    commands = [
      "(declare-const s (Seq Int))", "(declare-const t (Seq Int))", "(declare-const n Int)", "(assert (and (< 0 n) (<= n (seq.len t))))",
      "(assert (not (= (seq.extract (seq.++ s t) (- (+ (seq.len s) (seq.len t)) n) n) (seq.extract t (- (seq.len t) n) n))))"
    ]
    solver = ::Parfe::TypeChecker::SMT::Solver.new
    begin
      answer = solver.check(commands, [], false)
      assert_equal :unknown, answer.status, answer.message
      answer = solver.check(commands, [])
      assert_equal :unsat, answer.status, answer.message

      # The queries after it are given with the first seed
      sequences = [
        "(declare-const a (Seq Int))", "(declare-const b (Seq Int))", "(assert (> (seq.len a) 2))",
        "(assert (not (= (seq.++ a b) (seq.++ b a))))"
      ]
      answer = solver.check(sequences, ["(seq.nth a 0)"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "(seq.nth a 0)" => "15" }, answer.values)
    ensure
      solver.close
    end
  end

  # A caller that is not patient is not answered where Z3 does not answer with the limit of its resources
  def test_solver_does_not_wait
    solver = ::Parfe::TypeChecker::SMT::Solver.new(limit: 1)
    begin
      product = ["(declare-const x Int)", "(declare-const y Int)", "(assert (= (* x y) 91))"]
      answer = solver.check(product + ["(assert (< 1 x y))"], ["x", "y"], false)
      assert_equal :unknown, answer.status, answer.message
      assert_empty answer.values
      answer = solver.check(product + ["(assert (< 13 x y))"], [], false)
      assert_equal :unknown, answer.status, answer.message

      # The queries after it do not see it, and a patient one is answered
      answer = solver.check(["(declare-const x Int)", "(assert (< 1 x 3))"], ["x"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "x" => "2" }, answer.values)
      answer = solver.check(product + ["(assert (< 1 x y))"], ["x", "y"])
      assert_equal :sat, answer.status, answer.message
      assert_equal({ "x" => "7", "y" => "13" }, answer.values)
    ensure
      solver.close
    end
  end
end
