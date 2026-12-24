require_relative "test_helper"

class LexerTest < Minitest::Test
  def lexer(text)
    ::Parfe::Lexer.new(::Parfe::Source.from_string(text, name: "test.parfe"))
  end

  # Lexes the whole text in one mode, and returns the types and the values of the tokens
  def lex(text, mode)
    lexer = lexer(text)
    tokens = []
    token = lexer.next_token(mode)
    while token.type != :eof
      tokens << [token.type, token.value]
      token = lexer.next_token(mode)
    end
    tokens
  end

  # Lexes one token for each mode, as a parser does
  def lex_modes(text, modes)
    lexer = lexer(text)
    tokens = modes.map do |mode|
      token = lexer.next_token(mode)
      [token.type, token.value]
    end
    assert_equal :eof, lexer.next_token(:expr_beg).type
    tokens
  end

  def test_method_signature
    assert_equal(
      [
        [:def, "def"], [:identifier, "add"], [:"(", "("], [:identifier, "x"], [:annotation, "::"],
        [:constant, "Integer"], [:")", ")"], [:"→", "→"], [:constant, "Integer"]
      ],
      lex("def add(x :: Integer) → Integer", :expr_beg)
    )
  end

  def test_double_colon
    assert_equal [[:constant, "A"], [:"::", "::"], [:constant, "B"]], lex("A::B", :expr_beg)
    assert_equal [[:"::", "::"], [:constant, "A"]], lex("::A", :expr_beg)
    assert_equal [[:identifier, "x"], [:annotation, "::"], [:constant, "T"]], lex("x :: T", :expr_end)
    assert_equal [[:identifier, "x"], [:"::", "::"], [:constant, "T"]], lex("x ::T", :expr_end)
    assert_equal [[:label, "sku:"], [:annotation, "::"], [:constant, "String"]], lex("sku: :: String", :expr_beg)
    assert_equal [[:identifier, "x"], [:annotation, "::"], [:newline, "\n"]], lex("x ::\n", :expr_end)
  end

  def test_type_application_in_expression
    assert_equal(
      [
        [:identifier, "xs"], [:".", "."], [:identifier, "map"], [:"⟨", "::<"], [:constant, "Integer"], [:"⟩", ">"]
      ],
      lex_modes("xs.map::<Integer>", [:expr_beg, :expr_end, :expr_end, :expr_end, :type, :type])
    )
    assert_equal(
      [[:identifier, "xs"], [:".", "."], [:identifier, "map"], [:"⟨", "⟨"], [:constant, "Integer"], [:"⟩", "⟩"]],
      lex("xs.map⟨Integer⟩", :expr_end)
    )
  end

  def test_type_aliases
    assert_equal(
      [
        [:"λ", "^"], [:"(", "("], [:constant, "Integer"], [:")", ")"], [:"→", "->"], [:constant, "Array"],
        [:"⟨", "<"], [:constant, "Array"], [:"⟨", "<"], [:constant, "String"], [:"⟩", ">"], [:"⟩", ">"]
      ],
      lex("^(Integer) -> Array<Array<String>>", :type)
    )
    assert_equal [[:identifier, "cents"], [:"?", "?"]], lex("cents?", :type)
    assert_equal [[:bool, "bool"], [:"?", "?"]], lex("bool?", :type)
    assert_equal [[:identifier, "ty"], [:"∖", "\\"], [:constant, "Union"], [:"∖", "∖"], [:nil, "nil"]], lex("ty \\ Union ∖ nil", :type)
  end

  def test_ruby_operators_are_not_type_aliases
    assert_equal(
      [[:"->", "->"], [:"(", "("], [:identifier, "x"], [:")", ")"], [:"{", "{"], [:identifier, "x"], [:"}", "}"]],
      lex("->(x) { x }", :expr_beg)
    )
    assert_equal [[:identifier, "a"], [:">>", ">>"], [:identifier, "b"]], lex("a >> b", :expr_end)
    assert_equal [[:identifier, "a"], [:"<=", "<="], [:identifier, "b"]], lex("a <= b", :expr_end)
  end

  def test_spec_aliases
    assert_equal(
      [
        [:identifier, "a"], [:"=", "=="], [:identifier, "b"], [:"∧", "&&"], [:identifier, "c"], [:"≠", "!="],
        [:identifier, "d"], [:"∨", "||"], [:"¬", "!"], [:identifier, "e"], [:"⇒", "==>"], [:identifier, "f"],
        [:"⇔", "<==>"], [:identifier, "g"]
      ],
      lex("a == b && c != d || !e ==> f <==> g", :spec)
    )
    assert_equal(
      [[:integer, "0"], [:"≤", "<="], [:identifier, "i"], [:"<", "<"], [:identifier, "n"]],
      lex("0 <= i < n", :spec)
    )
    assert_equal(
      [
        [:"∀", "forall"], [:identifier, "i"], [:in, "in"], [:integer, "0"], [:"...", "..."], [:identifier, "xs"],
        [:".", "."], [:identifier, "size"], [:".", "."], [:identifier, "xs"], [:"[", "["], [:identifier, "i"],
        [:"]", "]"], [:"≥", ">="], [:integer, "0"]
      ],
      lex("forall i in 0...xs.size. xs[i] >= 0", :spec)
    )
    assert_equal(
      [[:identifier, "x"], [:"∉", "not in"], [:identifier, "s"], [:"∪", "union"], [:identifier, "t"]],
      lex("x not in s union t", :spec)
    )
    assert_equal(
      [[:identifier, "s"], [:"⊆", "subset"], [:identifier, "t"], [:"∩", "inter"], [:identifier, "u"]],
      lex("s subset t inter u", :spec)
    )
    assert_equal(
      [[:"∃", "exists"], [:identifier, "s"], [:in, "in"], [:identifier, "xs"], [:".", "."], [:identifier, "s"], [:is, "is"], [:constant, "Circle"]],
      lex("exists s in xs. s is Circle", :spec)
    )
    assert_equal [[:identifier, "n"], [:"≜", ":="], [:integer, "1"]], lex("n := 1", :spec)
    assert_equal [[:identifier, "xs"], [:"->", "->"], [:identifier, "elements"], [:"-", "-"], [:identifier, "s"]], lex("xs->elements - s", :spec)
    assert_equal [[:"|", "|"], [:identifier, "p"], [:"⟹", "⟹"], [:identifier, "q"]], lex("| p ⟹ q", :spec)
  end

  def test_spec_words_are_identifiers_in_ruby
    assert_equal [[:identifier, "forall"], [:identifier, "union"], [:identifier, "is"]], lex("forall union is", :expr_beg)
  end

  def test_unicode_symbols
    assert_equal(
      [
        [:"∀", "∀"], [:identifier, "i"], [:"∈", "∈"], [:integer, "0"], [:"...", "..."], [:identifier, "n"],
        [:".", "."], [:identifier, "a"], [:"≤", "≤"], [:identifier, "b"], [:"∧", "∧"], [:identifier, "c"],
        [:"≠", "≠"], [:nil, "nil"]
      ],
      lex("∀ i ∈ 0...n. a ≤ b ∧ c ≠ nil", :spec)
    )
    assert_equal(
      [[:identifier, "capacity"], [:"→", "→"], [:constant, "Integer"], [:"≜", "≜"], [:ivar, "@items"], [:".", "."], [:identifier, "size"]],
      lex("capacity → Integer ≜ @items.size", :spec)
    )
    assert_equal(
      [[:"Σ", "Σ"], [:identifier, "x"], [:"∈", "∈"], [:identifier, "s"], [:".", "."], [:identifier, "x"]],
      lex("Σ x ∈ s. x", :spec)
    )
  end

  def test_prime
    assert_equal(
      [[:ivar, "@balance"], [:"′", "'"], [:"=", "="], [:ivar, "@balance"], [:"-", "-"], [:identifier, "amount"]],
      lex("@balance' = @balance - amount", :spec)
    )
    assert_equal(
      [[:identifier, "size"], [:"′", "′"], [:"=", "="], [:identifier, "size"], [:"+", "+"], [:integer, "1"]],
      lex("size′ = size + 1", :spec)
    )
    # A quote that does not follow a term starts a string
    assert_equal(
      [[:identifier, "s"], [:"=", "="], [:string_begin, "'"], [:string_content, "a"], [:string_end, "'"]],
      lex("s = 'a'", :spec)
    )
    assert_equal(
      [[:identifier, "x"], [:string_begin, "'"], [:string_content, "a"], [:string_end, "'"]],
      lex("x'a'", :expr_end)
    )
  end

  def test_ruby_expression_in_spec
    assert_equal(
      [[:"⟦", "⟦"], [:identifier, "price"], [:"<=", "<="], [:identifier, "limit"], [:"⟧", "⟧"], [:"′", "′"]],
      lex_modes("⟦price <= limit⟧′", [:spec, :expr_beg, :expr_end, :expr_beg, :expr_end, :spec])
    )
    assert_equal(
      [[:"⟦", "[|"], [:identifier, "price"], [:"<=", "<="], [:identifier, "limit"], [:"⟧", "|]"]],
      lex_modes("[| price <= limit |]", [:spec, :expr_beg, :expr_end, :expr_beg, :expr_end])
    )
    assert_equal [[:"|", "|"], [:"]", "]"]], lex("|]", :expr_end)
  end

  def test_strings
    assert_equal(
      [
        [:string_begin, "\""], [:string_content, "circle "], [:interpolation_begin, "\#{"], [:identifier, "s"],
        [:".", "."], [:identifier, "r"], [:interpolation_end, "}"], [:string_content, " done"], [:string_end, "\""]
      ],
      lex('"circle #{s.r} done"', :expr_beg)
    )
    assert_equal(
      [
        [:string_begin, "\""], [:interpolation_begin, "\#{"], [:"{", "{"], [:label, "a:"], [:integer, "1"],
        [:"}", "}"], [:".", "."], [:identifier, "size"], [:interpolation_end, "}"], [:string_end, "\""]
      ],
      lex('"#{ {a: 1}.size }"', :expr_beg)
    )
    assert_equal [[:string_begin, "\""], [:string_content, "\\\#{x} \\\" #"], [:string_end, "\""]], lex('"\#{x} \" #"', :expr_beg)
    assert_equal [[:string_begin, "'"], [:string_content, "it\\'s \#{x}"], [:string_end, "'"]], lex("'it\\'s \#{x}'", :expr_beg)
    assert_equal [[:string_begin, "\""], [:string_end, "\""]], lex('""', :expr_beg)
  end

  def test_string_errors
    error = assert_raises(::Parfe::SyntaxError) { lex('"abc', :expr_beg) }
    assert_equal "unterminated string literal", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("'abc", :expr_beg) }
    assert_equal "unterminated string literal", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex('"#{x', :expr_beg) }
    assert_equal "unterminated string interpolation", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex('"#@x"', :expr_beg) }
    assert_equal "write `\#{...}` to interpolate a variable", error.message
  end

  def test_regexp_and_division
    assert_equal(
      [[:regexp_begin, "/"], [:string_content, "a+\\/b"], [:regexp_end, "/i"]],
      lex('/a+\/b/i', :expr_beg)
    )
    assert_equal(
      [[:regexp_begin, "/"], [:string_content, "x"], [:interpolation_begin, "\#{"], [:identifier, "y"], [:interpolation_end, "}"], [:regexp_end, "/"]],
      lex('/x#{y}/', :expr_beg)
    )
    assert_equal [[:identifier, "a"], [:"/", "/"], [:identifier, "b"]], lex("a / b", :expr_end)
  end

  def test_numbers
    assert_equal(
      [[:integer, "1_000"], [:integer, "0x1F"], [:float, "1.5"], [:float, "1e3"], [:float, "2.5e-3"]],
      lex("1_000 0x1F 1.5 1e3 2.5e-3", :expr_beg)
    )
    assert_equal [[:integer, "1"], [:"..", ".."], [:integer, "2"]], lex("1..2", :expr_beg)
    assert_equal [[:integer, "1"], [:".", "."], [:identifier, "even?"]], lex("1.even?", :expr_beg)
  end

  def test_symbols
    assert_equal(
      [[:symbol, ":paid"], [:symbol, ":empty?"], [:symbol, ":name="], [:symbol, ":+"], [:symbol, ":[]"], [:symbol, ":<=>"]],
      lex(":paid :empty? :name= :+ :[] :<=>", :expr_beg)
    )
    assert_equal [[:"&", "&"], [:symbol, ":price"]], lex("&:price", :expr_beg)
    assert_equal(
      [[:identifier, "a"], [:"?", "?"], [:identifier, "b"], [:":", ":"], [:identifier, "c"]],
      lex("a ? b : c", :expr_end)
    )
  end

  def test_labels
    assert_equal(
      [[:label, "quantity:"], [:integer, "1"], [:annotation, "::"], [:constant, "Integer"]],
      lex("quantity: 1 :: Integer", :expr_beg)
    )
    assert_equal [[:"{", "{"], [:label, "if:"], [:integer, "1"], [:"}", "}"]], lex("{if: 1}", :expr_beg)
  end

  def test_keywords_and_identifiers
    assert_equal [[:let, "let"], [:identifier, "total"], [:"=", "="], [:integer, "0"]], lex("let total = 0", :expr_beg)
    assert_equal(
      [[:requires, "requires"], [:result, "result"], [:check!, "check!"], [:defined?, "defined?"]],
      lex("requires result check! defined?", :expr_beg)
    )
    # A keyword of Parfe with `(` after it is a method name, but of statements, clauses, and modifiers
    assert_equal [[:identifier, "import"], [:"(", "("]], lex("import(", :expr_beg)
    assert_equal [[:identifier, "fresh"], [:"(", "("]], lex("fresh(", :expr_end)
    assert_equal [[:fresh, "fresh"], [:"(", "("]], lex("fresh (", :expr_beg)
    assert_equal [[:assert, "assert"], [:"(", "("]], lex("assert(", :expr_beg)
    assert_equal [[:ractor, "ractor"], [:"(", "("]], lex("ractor(", :expr_beg)
    assert_equal [[:if, "if"], [:"(", "("]], lex("if(", :expr_beg)
    assert_equal(
      [[:identifier, "paid?"], [:identifier, "save!"], [:identifier, "x"], [:"!=", "!="], [:identifier, "y"]],
      lex("paid? save! x!= y", :expr_beg)
    )
  end

  def test_variables
    assert_equal [[:ivar, "@balance"]], lex("@balance", :expr_beg)

    error = assert_raises(::Parfe::SyntaxError) { lex("@@count", :expr_beg) }
    assert_equal "class variables are not supported", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("$stdout", :expr_beg) }
    assert_equal "global variables are not supported", error.message
  end

  def test_newlines_and_comments
    lexer = lexer("a # first\n\\\n  b # second\n")

    tokens = []
    token = lexer.next_token(:expr_beg)
    while token.type != :eof
      tokens << [token.type, token.value]
      token = lexer.next_token(:expr_beg)
    end

    assert_equal [[:identifier, "a"], [:newline, "\n"], [:identifier, "b"], [:newline, "\n"]], tokens
    assert_equal ["# first", "# second"], lexer.comments.map(&:text)
  end

  def test_location
    lexer = lexer("def f → Integer\n  @x")
    tokens = []
    6.times { tokens << lexer.next_token(:expr_beg) }

    integer = tokens[3]
    assert_equal :constant, integer.type
    assert_equal [10, 17], [integer.location.start_pos, integer.location.end_pos]
    assert_equal [1, 10], [integer.location.start_line, integer.location.start_column]

    ivar = tokens[5]
    assert_equal :ivar, ivar.type
    assert_equal [2, 2], [ivar.location.start_line, ivar.location.start_column]
    assert_equal "test.parfe:2:2", ivar.location.to_s
  end

  def test_space_before
    lexer = lexer("foo -1")
    tokens = [lexer.next_token(:expr_beg), lexer.next_token(:expr_end), lexer.next_token(:expr_beg)]
    assert_equal [false, true, false], tokens.map(&:space_before)
  end

  def test_confusable_characters
    error = assert_raises(::Parfe::SyntaxError) { lex("a − b", :expr_end) }
    assert_equal "`−` (U+2212 MINUS SIGN) is not allowed; use `-`", error.message
    assert_equal [1, 2], [error.location.start_line, error.location.start_column]

    error = assert_raises(::Parfe::SyntaxError) { lex("ᴧ(Integer) → void", :type) }
    assert_equal "`ᴧ` (U+1D27 GREEK LETTER SMALL CAPITAL LAMDA) is not allowed; use `λ`", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("Array〈Integer〉", :type) }
    assert_equal "`〈` (U+3008 LEFT ANGLE BRACKET) is not allowed; use `⟨`", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("ty ⧵ Union", :type) }
    assert_equal "`⧵` (U+29F5 REVERSE SOLIDUS OPERATOR) is not allowed; use `∖`", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("@balance’", :spec) }
    assert_equal "`’` (U+2019 RIGHT SINGLE QUOTATION MARK) is not allowed; use `′`", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("∑ x ∈ s. x", :spec) }
    assert_equal "`∑` (U+2211 N-ARY SUMMATION) is not allowed; use `Σ`", error.message

    # Strings and comments may contain any character
    assert_equal(
      [[:string_begin, "\""], [:string_content, "a − b"], [:string_end, "\""]],
      lex("\"a − b\" # x − y", :expr_beg)
    )
  end

  def test_unexpected_character
    error = assert_raises(::Parfe::SyntaxError) { lex("café", :expr_beg) }
    assert_equal "unexpected character `é` (U+00E9)", error.message
    assert_equal [1, 3], [error.location.start_line, error.location.start_column]
  end

  def test_percent_literals
    assert_equal(
      [
        [:words_begin, "%w("], [:string_content, "a"], [:words_separator, " "], [:string_content, "("],
        [:string_content, "b"], [:string_content, ")"], [:string_end, ")"]
      ],
      lex("%w(a (b))", :expr_beg)
    )
    assert_equal(
      [[:symbols_begin, "%i["], [:string_content, "foo"], [:words_separator, " "], [:string_content, "bar"], [:string_end, "]"]],
      lex("%i[foo bar]", :expr_beg)
    )
    assert_equal [[:string_begin, "%q("], [:string_content, "it's \#{x}"], [:string_end, ")"]], lex("%q(it's \#{x})", :expr_beg)
    assert_equal(
      [[:string_begin, "%("], [:interpolation_begin, "\#{"], [:identifier, "x"], [:interpolation_end, "}"], [:string_end, ")"]],
      lex('%(#{x})', :expr_beg)
    )
    assert_equal [[:regexp_begin, "%r{"], [:string_content, "a/b"], [:regexp_end, "}i"]], lex("%r{a/b}i", :expr_beg)
    assert_equal [[:identifier, "a"], [:"%", "%"], [:identifier, "b"]], lex("a %b", :expr_end)
  end

  def test_character_literals
    assert_equal [[:character, "?a"], [:character, "?\\n"]], lex("?a ?\\n", :expr_beg)
  end

  def test_quoted_symbols
    assert_equal [[:symbol_begin, ":\""], [:string_content, "foo bar"], [:string_end, "\""]], lex(':"foo bar"', :expr_beg)
    assert_equal(
      [[:symbol_begin, ":'"], [:string_content, "\#{x}"], [:string_end, "'"]],
      lex(":'\#{x}'", :expr_beg)
    )
  end

  # The body of a heredoc is read when its `<<~EOS` is, a line at a time, and then the rest of the line, after which
  # the lexer goes on after the body
  def test_heredocs
    assert_equal(
      [
        [:identifier, "x"], [:"=", "="], [:heredoc_begin, "<<~EOS"], [:string_content, "  a "], [:interpolation_begin, "\#{"],
        [:identifier, "b"], [:interpolation_end, "}"], [:string_content, "\n"], [:string_content, "\n"],
        [:string_end, "  a \#{b}\n\n  EOS"], [:".", "."], [:identifier, "strip"], [:newline, "\n"], [:identifier, "y"]
      ],
      lex("x = <<~EOS.strip\n  a \#{b}\n\n  EOS\ny", :expr_beg)
    )
    assert_equal(
      [
        [:"[", "["], [:heredoc_begin, "<<~'A'"], [:string_content, "\#{a}\n"], [:string_end, "\#{a}\nA"], [:",", ","],
        [:heredoc_begin, "<<~B"], [:string_content, "b\n"], [:string_end, "b\nB"], [:"]", "]"], [:newline, "\n"],
        [:identifier, "c"]
      ],
      lex("[<<~'A', <<~B]\n\#{a}\nA\nb\nB\nc", :expr_beg)
    )
    # After an operand, `<<` is the operator
    assert_equal [[:identifier, "a"], [:"<<", "<<"], [:~, "~"], [:identifier, "b"]], lex("a <<~b", :expr_end)

    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<~EOS\nabc\n", :expr_beg) }
    assert_equal "unterminated heredoc: `EOS` is not found", error.message
    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<~EOS", :expr_beg) }
    assert_equal "unterminated heredoc: `EOS` is not found", error.message
    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<~EOS\na \\\nb\nEOS\n", :expr_beg) }
    assert_equal "a line of a heredoc does not go on in the next line with `\\`", error.message
    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<~A\n\#{<<~B}\nb\nB\nA\n", :expr_beg) }
    assert_equal "a heredoc in the body of a heredoc is not supported", error.message
    error = assert_raises(::Parfe::SyntaxError) { lex("x = [<<~A, \"b\nc\"]\na\nA\n", :expr_beg) }
    assert_equal "the line of a heredoc must end before its body", error.message
    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<EOS\nabc\nEOS\n", :expr_beg) }
    assert_equal "write a heredoc as `<<~EOS`, whose body is indented with the code", error.message
    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<~`EOS`\nls\nEOS\n", :expr_beg) }
    assert_equal "command literals are not supported", error.message
  end

  def test_unsupported_literals
    error = assert_raises(::Parfe::SyntaxError) { lex("x = <<-EOS\nabc\nEOS\n", :expr_beg) }
    assert_equal "write a heredoc as `<<~EOS`, whose body is indented with the code", error.message
    assert_equal [[:identifier, "a"], [:"<<", "<<"], [:identifier, "b"]], lex("a <<b", :expr_end)

    error = assert_raises(::Parfe::SyntaxError) { lex("`ls`", :expr_beg) }
    assert_equal "command literals are not supported", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("%x(ls)", :expr_beg) }
    assert_equal "command literals are not supported", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("1r", :expr_beg) }
    assert_equal "rational literals are not supported", error.message

    error = assert_raises(::Parfe::SyntaxError) { lex("2i", :expr_beg) }
    assert_equal "imaginary literals are not supported", error.message
  end

  def test_save_and_restore
    # The parser lexes a token again in another mode
    lexer = lexer("a < b")
    lexer.next_token(:expr_beg)
    state = lexer.save
    assert_equal :"⟨", lexer.next_token(:type).type
    lexer.restore(state)
    assert_equal :<, lexer.next_token(:expr_end).type
    assert lexer.looking_at?(/ b/)
  end

  def test_invalid_source
    error = assert_raises(::Parfe::SyntaxError) { lexer("\xFF".dup.force_encoding(::Encoding::UTF_8)) }
    assert_equal "source is not valid UTF-8", error.message

    assert_raises(::ArgumentError) { lexer("x").next_token(:ruby) }
  end
end
