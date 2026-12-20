# shareable_constant_value: literal

module Roupe
  # Reads one token at a time. The parser passes the mode of each token, because the same characters
  # mean different things depending on where they appear:
  #
  # - `:expr_beg`: a Ruby expression where an operand is expected. `/` starts a regexp, `%w(` a percent literal,
  #   and `?a` a character literal.
  # - `:expr_end`: a Ruby expression after an operand. `/` is division and `<<` is an operator.
  # - `:type`: `->`, `^`, `<`, and `>` are aliases of `→`, `λ`, `⟨`, and `⟩`.
  # - `:spec`: specifications. `==`, `<=`, `&&`, `forall`, `x'`, `[| |]` and so on are aliases of the logical symbols.
  #
  # Inside string-like literals, the lexer ignores the mode until the literal or its interpolation ends.
  class Lexer
    # Where a token is read, which tells what its characters are









    # How many more tokens other than the end of the source the parser can take, which `take` counts. Such a token reads
    # one byte at least, and the lexer reads a byte once, as it goes back only to read a token again in another mode, and
    # jumps over the body of a heredoc where the line of the heredoc ends, so there are no more of them than bytes.


    # A string, symbol, regexp, or percent literal. `content` matches a run of its characters.
    ::Roupe::Lexer::LiteralFrame = ::Data.define(:start_pos, :opener, :terminator, :interpolate, :regexp, :words, :depth, :content); class ::Roupe::Lexer::LiteralFrame; def initialize(start_pos:, opener:, terminator:, interpolate:, regexp:, words:, depth:, content:) = super(start_pos: start_pos, opener: opener.freeze, terminator: terminator.freeze, interpolate: interpolate, regexp: regexp, words: words, depth: depth, content: content)









    end
    ::Roupe::Lexer::InterpolationFrame = ::Data.define(:start_pos, :depth); class ::Roupe::Lexer::InterpolationFrame
    end
    ::Roupe::Lexer::RubyExprFrame = ::Data.define(:start_pos); class ::Roupe::Lexer::RubyExprFrame
    end
    # The body of a heredoc, `<<~EOS`, which starts at `body_start`, in the line after the one of the heredoc or after
    # the body of the heredoc before it in that line. The lexer goes back to `resume_pos`, after `<<~EOS`, where the
    # body ends.
    ::Roupe::Lexer::HeredocFrame = ::Data.define(:start_pos, :identifier, :interpolate, :body_start, :resume_pos); class ::Roupe::Lexer::HeredocFrame; def initialize(start_pos:, identifier:, interpolate:, body_start:, resume_pos:) = super(start_pos: start_pos, identifier: identifier.freeze, interpolate: interpolate, body_start: body_start, resume_pos: resume_pos)






    end

    # What `save` returns, so that the parser can lex a token again in another mode
    ::Roupe::Lexer::State = ::Data.define(:pos, :frames, :last_type, :comment_count, :heredoc_line_end, :heredoc_skip); class ::Roupe::Lexer::State; def initialize(pos:, frames:, last_type: nil, comment_count:, heredoc_line_end: nil, heredoc_skip: nil) = super(pos: pos, frames: frames.freeze, last_type: last_type, comment_count: comment_count, heredoc_line_end: heredoc_line_end, heredoc_skip: heredoc_skip)







    end

    MODES = [:expr_beg, :expr_end, :type, :spec].freeze

    RUBY_KEYWORDS = [
      "alias".freeze, "and".freeze, "begin".freeze, "break".freeze, "case".freeze, "class".freeze, "def".freeze, "defined?".freeze, "do".freeze, "else".freeze, "elsif".freeze, "end".freeze,
      "ensure".freeze, "false".freeze, "for".freeze, "if".freeze, "in".freeze, "module".freeze, "next".freeze, "nil".freeze, "not".freeze, "or".freeze, "redo".freeze, "rescue".freeze, "retry".freeze,
      "return".freeze, "self".freeze, "super".freeze, "then".freeze, "true".freeze, "undef".freeze, "unless".freeze, "until".freeze, "when".freeze, "while".freeze, "yield".freeze
    ].freeze

    ROUPE_KEYWORDS = [
      "let".freeze, "var".freeze, "new".freeze, "interface".freeze, "extension".freeze, "implements".freeze, "data".freeze, "type".freeze, "import".freeze, "as".freeze, "extern".freeze,
      "mix".freeze, "overridable".freeze, "abstract".freeze, "override".freeze, "redefine".freeze, "final".freeze, "pure".freeze, "escaping".freeze, "private".freeze,
      "protected".freeze, "dynamic".freeze, "ractor".freeze, "bool".freeze, "void".freeze, "unknown".freeze, "instance".freeze, "own".freeze, "view".freeze, "fresh".freeze, "unique".freeze,
      "frozen".freeze, "trusted".freeze,
      # Contracts and refinements
      "requires".freeze, "ensures".freeze, "modifies".freeze, "raises".freeze, "decreases".freeze, "diverges".freeze, "invariant".freeze, "constraint".freeze, "where".freeze, "result".freeze, "model".freeze,
      "measure".freeze, "predicate".freeze, "opaque".freeze, "lemma".freeze, "axiom".freeze, "ghost".freeze, "assert".freeze, "check!".freeze, "proof".freeze
    ].freeze

    KEYWORDS = ((::Roupe::Lexer::RUBY_KEYWORDS + ::Roupe::Lexer::ROUPE_KEYWORDS).freeze).freeze

    # The keywords of Roupe that stay keywords before `(`: those of statements, clauses, and modifiers, which can be
    # followed by a parenthesized expression, as `assert(x > 0)`, or are not names of methods, as `new`
    KEYWORDS_BEFORE_PARENTHESES = [
      "new".freeze, "ractor".freeze, "let".freeze, "var".freeze, "assert".freeze, "check!".freeze, "requires".freeze, "ensures".freeze, "modifies".freeze, "raises".freeze, "decreases".freeze, "diverges".freeze, "invariant".freeze,
      "constraint".freeze, "where".freeze, "private".freeze, "protected".freeze, "overridable".freeze, "abstract".freeze, "override".freeze, "redefine".freeze, "final".freeze, "pure".freeze,
      "trusted".freeze
    ].freeze

    SPEC_WORDS = {
      "forall".freeze => :"∀",
      "exists".freeze => :"∃",
      "subset".freeze => :"⊆",
      "union".freeze => :"∪",
      "inter".freeze => :"∩"
    }.freeze

    # Characters that look like Roupe's symbols, with their names and the characters to write instead
    CONFUSABLES = {
      "−".freeze => ["U+2212 MINUS SIGN".freeze, "-".freeze].freeze,
      "ʹ".freeze => ["U+02B9 MODIFIER LETTER PRIME".freeze, "′".freeze].freeze,
      "’".freeze => ["U+2019 RIGHT SINGLE QUOTATION MARK".freeze, "′".freeze].freeze,
      "´".freeze => ["U+00B4 ACUTE ACCENT".freeze, "′".freeze].freeze,
      "∶".freeze => ["U+2236 RATIO".freeze, ":".freeze].freeze,
      "⧵".freeze => ["U+29F5 REVERSE SOLIDUS OPERATOR".freeze, "∖".freeze].freeze,
      "〈".freeze => ["U+2329 LEFT-POINTING ANGLE BRACKET".freeze, "⟨".freeze].freeze,
      "〉".freeze => ["U+232A RIGHT-POINTING ANGLE BRACKET".freeze, "⟩".freeze].freeze,
      "〈".freeze => ["U+3008 LEFT ANGLE BRACKET".freeze, "⟨".freeze].freeze,
      "〉".freeze => ["U+3009 RIGHT ANGLE BRACKET".freeze, "⟩".freeze].freeze,
      "＜".freeze => ["U+FF1C FULLWIDTH LESS-THAN SIGN".freeze, "⟨".freeze].freeze,
      "＞".freeze => ["U+FF1E FULLWIDTH GREATER-THAN SIGN".freeze, "⟩".freeze].freeze,
      "［".freeze => ["U+FF3B FULLWIDTH LEFT SQUARE BRACKET".freeze, "[".freeze].freeze,
      "］".freeze => ["U+FF3D FULLWIDTH RIGHT SQUARE BRACKET".freeze, "]".freeze].freeze,
      "（".freeze => ["U+FF08 FULLWIDTH LEFT PARENTHESIS".freeze, "(".freeze].freeze,
      "）".freeze => ["U+FF09 FULLWIDTH RIGHT PARENTHESIS".freeze, ")".freeze].freeze,
      "：".freeze => ["U+FF1A FULLWIDTH COLON".freeze, ":".freeze].freeze,
      "∑".freeze => ["U+2211 N-ARY SUMMATION".freeze, "Σ".freeze].freeze,
      "ᴧ".freeze => ["U+1D27 GREEK LETTER SMALL CAPITAL LAMDA".freeze, "λ".freeze].freeze,
      "ƛ".freeze => ["U+019B LATIN SMALL LETTER LAMBDA WITH STROKE".freeze, "λ".freeze].freeze,
      "\u{1D6CC}".freeze => ["U+1D6CC MATHEMATICAL BOLD SMALL LAMDA".freeze, "λ".freeze].freeze,
      "\u{1D706}".freeze => ["U+1D706 MATHEMATICAL ITALIC SMALL LAMDA".freeze, "λ".freeze].freeze,
      "\u{1D740}".freeze => ["U+1D740 MATHEMATICAL BOLD ITALIC SMALL LAMDA".freeze, "λ".freeze].freeze,
      "\u{1D77A}".freeze => ["U+1D77A MATHEMATICAL SANS-SERIF BOLD SMALL LAMDA".freeze, "λ".freeze].freeze,
      "\u{1D7B4}".freeze => ["U+1D7B4 MATHEMATICAL SANS-SERIF BOLD ITALIC SMALL LAMDA".freeze, "λ".freeze].freeze
    }.freeze

    WORD = /[a-z_][A-Za-z0-9_]*(?:[?!](?!=))?|[A-Z][A-Za-z0-9_]*/
    # `?` after a name in a type is an optional type: `cents?`
    TYPE_WORD = /[a-z_][A-Za-z0-9_]*|[A-Z][A-Za-z0-9_]*/

    FLOAT = /\d(?:_?\d)*(?:\.\d(?:_?\d)*(?:[eE][+-]?\d(?:_?\d)*)?|[eE][+-]?\d(?:_?\d)*)/
    INTEGER = /0[xX]\h(?:_?\h)*|0[bB][01](?:_?[01])*|0[oO][0-7](?:_?[0-7])*|\d(?:_?\d)*/

    SYMBOL = /:[A-Za-z_][A-Za-z0-9_]*(?:[?!=](?![=~>]))?/
    OPERATOR_SYMBOL = /:(?:\[\]=?|<=>|===?|=~|!=|!~|\*\*|<<|>>|<=|>=|[+\-]@|[+\-*\/%<>!&|^~])/

    CHARACTER = /\?(?:\\(?:u\{\h+\}|u\h{4}|x\h{1,2}|[0-7]{1,3}|[CM]-.|.)|[^\\\s])(?![A-Za-z0-9_])/m
    HEREDOC_START = /<<[~-]?(?:[A-Za-z_]|["'`])/
    PERCENT_START = /%([qQwWiIrsx]?)([^A-Za-z0-9\s])/
    PERCENT_PAIRS = { "(".freeze => ")".freeze, "[".freeze => "]".freeze, "{".freeze => "}".freeze, "<".freeze => ">".freeze }.freeze

    UNICODE_SYMBOL = /[→λ⟨⟩≜⟦⟧′∀∃Σ∧∨¬⇒⇔⟹≤≥≠∈∉⊆⊑∪∩∅∖]/

    RUBY_OPERATOR = /\*\*=|<=>|===|\.\.\.|<<=|>>=|&&=|\|\|=|\*\*|==|!=|!~|=~|>=|<=|&&|\|\||<<|>>|\+=|-=|\*=|\/=|%=|&=|\|=|\^=|->|=>|&\.|\.\.|[+\-*\/%=<>!&|^~.,;()\[\]{}?]/

    TYPE_OPERATOR = /->|\*\*|[\^<>|&?*()\[\]{},=;.\-\\]/
    TYPE_ALIASES = { "->".freeze => :"→", "^".freeze => :"λ", "<".freeze => :"⟨", ">".freeze => :"⟩", "\\".freeze => :"∖" }.freeze

    SPEC_OPERATOR = /<==>|==>|=>|\.\.\.|==|!=|<=|>=|&&|\|\||\[\||\|\]|\.\.|[=<>!+\-*\/%.,()\[\]{}|]/
    SPEC_ALIASES = {
      "<==>".freeze => :"⇔",
      "==>".freeze => :"⇒",
      "==".freeze => :"=",
      "!=".freeze => :"≠",
      "<=".freeze => :"≤",
      ">=".freeze => :"≥",
      "&&".freeze => :"∧",
      "||".freeze => :"∨",
      "!".freeze => :"¬",
      "[|".freeze => :"⟦",
      "|]".freeze => :"⟧"
    }.freeze

    # In specifications, `'` right after one of these is the post-state `′`, not the start of a string
    PRIME_TARGETS = [:identifier, :ivar, :")", :"]", :"⟧"].freeze

    attr_reader :source, :comments, :left

    def initialize(source)

      @source = source
      @scanner = ::StringScanner.new(source.content)
      @frames = ::Array.new()
      @comments = ::Array.new()
      @last_type = nil
      # The line break of the line with heredocs whose bodies have been read, and where the source goes on after them
      @heredoc_line_end = nil
      @heredoc_skip = nil
      @left = source.content.bytesize

      unless source.content.encoding == ::Encoding::UTF_8 && source.content.valid_encoding?
        raise ::Roupe::SyntaxError.new("source is not valid UTF-8".freeze, location(0, 0))
      end
    end

    def next_token(mode)


      unless ::Roupe::Lexer::MODES.include?(mode)
        raise ::ArgumentError.new("unknown mode: #{mode.inspect}")
      end

      frame = @frames.last
      if frame.is_a?(::Roupe::Lexer::LiteralFrame)
        return next_literal_part(frame)
      end
      if frame.is_a?(::Roupe::Lexer::HeredocFrame)
        return next_heredoc_part(frame)
      end

      space = skip_space
      start = @scanner.pos

      if @scanner.eos?
        if frame
          raise unterminated(frame)
        end
        return make_token(:eof, start, space)
      end

      if @scanner.skip(/\n/)
        token = make_token(:newline, start, space)
        # The bodies of the heredocs of the line are after it
        skip = @heredoc_skip
        if skip && start == @heredoc_line_end
          @scanner.pos = skip
          @heredoc_line_end = nil
          @heredoc_skip = nil
        end
        return token
      end

      if mode == :expr_beg && @scanner.check(::Roupe::Lexer::HEREDOC_START)
        return lex_heredoc_start(start, space)
      end

      ty =
        lex_word(mode) || lex_variable(start) || lex_number(start) || lex_quote(mode, start, space) ||
        lex_colon(mode, start) || lex_operator(mode, start)
      unless ty
        raise unexpected_character(start)
      end

      make_token(ty, start, space)
    end

    def save
      ::Roupe::Lexer::State.new(
        pos: @scanner.pos, frames: @frames.dup, last_type: @last_type, comment_count: @comments.size,
        heredoc_line_end: @heredoc_line_end, heredoc_skip: @heredoc_skip
      )
    end

    def restore(state)

      @scanner.pos = state.pos
      @frames = state.frames.dup
      @last_type = state.last_type
      @heredoc_line_end = state.heredoc_line_end
      @heredoc_skip = state.heredoc_skip
      if @comments.size > state.comment_count
        @comments = @comments.first(state.comment_count)
      end
    end

    # Whether the source right after the last token matches `pattern`, without reading it
    def looking_at?(pattern)
      @scanner.check(pattern) != nil
    end

    # Reads the source matching `pattern` right after the last token, as the `@` of `def -@`
    def skip(pattern)
      !@scanner.skip(pattern).nil?
    end

    # The parser takes the token that it has read, which is not read again: only the end of the source is read again
    def take(token)



      unless token.type == :eof
        raise "check! failed: @left > 0" unless (@left > 0)
        @left -= 1
      end
    end

    private def make_token(ty, start, space)

      @last_type = ty
      token_location = location(start, @scanner.pos)
      ::Roupe::Token.new(type: ty, value: token_location.text, location: token_location, space_before: space)
    end

    private def location(start_pos, end_pos)
      # The offsets come from the tokens in their order, which the proofs do not follow
      raise "check! failed: start_pos ≤ end_pos ∧ end_pos ≤ @source.content.bytesize" unless ((start_pos <= end_pos) && (end_pos <= @source.content.bytesize))
      ::Roupe::Location.new(source: @source, start_pos: start_pos, end_pos: end_pos)
    end

    private def skip_space

      skipped = false
      start = @scanner.pos
      pos = start
      while @scanner.skip(/(?:[ \t\r\f\v]|\\\r?\n)+/) || skip_comment

        # A space, a line that goes on in the next, and a comment are not empty, and the scanner stays in the source
        now = @scanner.pos
        raise "check! failed: pos < now ∧ now ≤ @source.content.bytesize" unless ((pos < now) && (now <= @source.content.bytesize))
        pos = now
        skipped = true
      end
      check_heredoc_line(start, @scanner.pos)
      skipped
    end

    # The line of a heredoc ends with a line break of its own, after which its body starts
    private def check_heredoc_line(start, pos)

      line_end = @heredoc_line_end
      if line_end && start <= line_end && line_end < pos
        raise ::Roupe::SyntaxError.new("the line of a heredoc must end before its body".freeze, location(line_end, line_end + 1))
      end
    end

    private def skip_comment
      start = @scanner.pos
      unless @scanner.skip(/#[^\n]*/)
        return false
      end
      @comments << location(start, @scanner.pos)
      true
    end

    private def lex_word(mode)
      word = @scanner.scan(mode == :type ? ::Roupe::Lexer::TYPE_WORD : ::Roupe::Lexer::WORD)
      unless word
        return nil
      end

      if @scanner.skip(/:(?!:)/)
        return :label
      end

      if mode == :spec
        spec_type = ::Roupe::Lexer::SPEC_WORDS[word]
        if spec_type
          return spec_type
        end
        if word == "is".freeze
          return :is
        end
        if word == "not".freeze && @scanner.skip(/[ \t]+in(?![A-Za-z0-9_])/)
          return :"∉"
        end
      end

      # `import(node, context)` calls a method named by a keyword of Roupe without a receiver, which no syntax of Roupe
      # writes with `(` after the keyword
      if (mode == :expr_beg || mode == :expr_end) && ::Roupe::Lexer::ROUPE_KEYWORDS.include?(word) && !::Roupe::Lexer::KEYWORDS_BEFORE_PARENTHESES.include?(word) &&
         @scanner.check(/\(/)
        return :identifier
      end

      if ::Roupe::Lexer::KEYWORDS.include?(word)
        return word.to_sym
      end

      word.match?(/\A[A-Z]/) ? :constant : :identifier
    end

    private def lex_variable(start)

      if @scanner.skip(/@[A-Za-z_][A-Za-z0-9_]*/)
        return :ivar
      end
      if @scanner.skip(/@@[A-Za-z_][A-Za-z0-9_]*/)
        raise ::Roupe::SyntaxError.new("class variables are not supported".freeze, location(start, @scanner.pos))
      end
      if @scanner.skip(/\$[A-Za-z_0-9]*/)
        raise ::Roupe::SyntaxError.new("global variables are not supported".freeze, location(start, @scanner.pos))
      end
      nil
    end

    private def lex_number(start)

      ty =
        if @scanner.skip(::Roupe::Lexer::FLOAT)
          :float
        elsif @scanner.skip(::Roupe::Lexer::INTEGER)
          :integer
        end
      unless ty
        return nil
      end

      suffix = @scanner.scan(/(?:ri|r|i)(?![A-Za-z0-9_])/)
      if suffix
        kind = suffix == "r".freeze ? "rational".freeze : "imaginary".freeze
        raise ::Roupe::SyntaxError.new("#{kind} literals are not supported", location(start, @scanner.pos))
      end
      ty
    end

    private def lex_quote(mode, start, space)
      if @scanner.skip(/"/)
        push_literal(start, "\"".freeze, true, false, false)
        return :string_begin
      end

      if @scanner.skip(/'/)
        if mode == :spec && !space && ::Roupe::Lexer::PRIME_TARGETS.include?(@last_type)
          return :"′"
        end
        push_literal(start, "'".freeze, false, false, false)
        return :string_begin
      end

      if mode == :expr_beg && @scanner.skip(/\//)
        push_literal(start, "/".freeze, true, true, false)
        return :regexp_begin
      end

      nil
    end

    private def lex_colon(mode, start)
      if mode == :spec && @scanner.skip(/:=/)
        return :"≜"
      end
      # `::` followed by a space is a type annotation, and without a space it is a constant path
      if @scanner.skip(/::(?=[ \t\r\n]|\z)/)
        return :annotation
      end
      if (mode == :expr_beg || mode == :expr_end) && @scanner.skip(/::</)
        return :"⟨"
      end
      if @scanner.skip(/::/)
        return :"::"
      end
      if @scanner.skip(/:"/)
        push_literal(start, "\"".freeze, true, false, false)
        return :symbol_begin
      end
      if @scanner.skip(/:'/)
        push_literal(start, "'".freeze, false, false, false)
        return :symbol_begin
      end
      if @scanner.skip(::Roupe::Lexer::SYMBOL) || @scanner.skip(::Roupe::Lexer::OPERATOR_SYMBOL)
        return :symbol
      end
      if @scanner.skip(/:/)
        return :":"
      end
      nil
    end

    private def lex_operator(mode, start)

      unicode = @scanner.scan(::Roupe::Lexer::UNICODE_SYMBOL)
      if unicode
        return bracket(unicode.to_sym, start)
      end

      case mode
      when :type
        op = @scanner.scan(::Roupe::Lexer::TYPE_OPERATOR)
        op && bracket(::Roupe::Lexer::TYPE_ALIASES[op] || op.to_sym, start)
      when :spec
        op = @scanner.scan(::Roupe::Lexer::SPEC_OPERATOR)
        op && bracket(::Roupe::Lexer::SPEC_ALIASES[op] || op.to_sym, start)
      else
        if @frames.last.is_a?(::Roupe::Lexer::RubyExprFrame) && @scanner.skip(/\|\]/)
          return bracket(:"⟧", start)
        end
        if mode == :expr_beg
          literal = lex_percent_start(start) || lex_character
          if literal
            return literal
          end
        end
        op = @scanner.scan(::Roupe::Lexer::RUBY_OPERATOR)
        op && bracket(op.to_sym, start)
      end
    end

    # Keeps track of `{ }` inside string interpolation and of `⟦ ⟧`
    private def bracket(ty, start)
      frame = @frames.last

      case ty
      when :"⟦"
        @frames.push(::Roupe::Lexer::RubyExprFrame.new(start_pos: start))
      when :"⟧"
        if frame.is_a?(::Roupe::Lexer::RubyExprFrame)
          @frames.pop
        end
      when :"{"
        if frame.is_a?(::Roupe::Lexer::InterpolationFrame)
          @frames[-1] = frame.with(depth: frame.depth + 1)
        end
      when :"}"
        if frame.is_a?(::Roupe::Lexer::InterpolationFrame)
          if frame.depth == 0
            @frames.pop
            return :interpolation_end
          end
          @frames[-1] = frame.with(depth: frame.depth - 1)
        end
      end

      ty
    end

    private def lex_percent_start(start)

      unless @scanner.scan(::Roupe::Lexer::PERCENT_START)
        return nil
      end
      kind = group(1)
      opener = group(2)

      case kind
      when "q".freeze
        push_literal(start, opener, false, false, false)
        :string_begin
      when "w".freeze, "W".freeze
        push_literal(start, opener, kind == "W".freeze, false, true)
        :words_begin
      when "i".freeze, "I".freeze
        push_literal(start, opener, kind == "I".freeze, false, true)
        :symbols_begin
      when "r".freeze
        push_literal(start, opener, true, true, false)
        :regexp_begin
      when "s".freeze
        push_literal(start, opener, false, false, false)
        :symbol_begin
      when "x".freeze
        raise ::Roupe::SyntaxError.new("command literals are not supported".freeze, location(start, @scanner.pos))
      else
        push_literal(start, opener, true, false, false)
        :string_begin
      end
    end

    # The text of a group of the pattern that the scanner matched last, which the pattern has wherever it matches
    private def group(index)
      text = @scanner[index]
      unless text
        raise "the group #{index} of the last match is not there"
      end
      text
    end

    private def lex_character

      if @scanner.skip(::Roupe::Lexer::CHARACTER)
        return :character
      end
      if @scanner.check(/`/)
        raise ::Roupe::SyntaxError.new("command literals are not supported".freeze, location(@scanner.pos, @scanner.pos + 1))
      end
      nil
    end

    private def push_literal(start, opener, interpolate, regexp, words); opener.freeze
      terminator = ::Roupe::Lexer::PERCENT_PAIRS[opener] || opener

      excluded = "\\\\".freeze + ::Regexp.escape(terminator)
      if terminator != opener
        excluded += ::Regexp.escape(opener)
      end
      if interpolate
        excluded += "#".freeze
      end
      if words
        excluded += "\\s".freeze
      end
      pattern = "(?:[^#{excluded}]|\\\\." + (interpolate ? '|#(?![{@$])'.freeze : "".freeze) + ")+".freeze

      @frames.push(
        ::Roupe::Lexer::LiteralFrame.new(
          start_pos: start,
          opener: opener,
          terminator: terminator,
          interpolate: interpolate,
          regexp: regexp,
          words: words,
          depth: 0,
          content: ::Regexp.new(pattern, ::Regexp::MULTILINE)
        )
      )
    end

    private def next_literal_part(frame)


      start = @scanner.pos
      ty = lex_literal_part(frame)
      unless ty
        raise unterminated(frame)
      end
      make_token(ty, start, false)
    end

    private def lex_literal_part(frame)

      start = @scanner.pos
      if frame.words && @scanner.skip(/\s+/)
        check_heredoc_line(start, @scanner.pos)
        return :words_separator
      end
      if @scanner.skip(frame.content)
        check_heredoc_line(start, @scanner.pos)
        return :string_content
      end
      if frame.interpolate
        interpolation = lex_interpolation_begin
        if interpolation
          return interpolation
        end
      end

      # Brackets nest inside a percent literal: `%w(a (b) c)`
      nested = frame.opener != frame.terminator
      if nested && @scanner.skip(frame.opener)
        @frames[-1] = frame.with(depth: frame.depth + 1)
        return :string_content
      end
      unless @scanner.skip(frame.terminator)
        return nil
      end
      if frame.depth > 0
        @frames[-1] = frame.with(depth: frame.depth - 1)
        return :string_content
      end

      @frames.pop
      if frame.regexp
        @scanner.skip(/[a-z]+/)
        return :regexp_end
      end
      :string_end
    end

    private def lex_interpolation_begin

      start = @scanner.pos
      if @scanner.skip(/#\{/)
        @frames.push(::Roupe::Lexer::InterpolationFrame.new(start_pos: start, depth: 0))
        return :interpolation_begin
      end
      if @scanner.check(/#[@$]/)
        raise ::Roupe::SyntaxError.new("write `\#{...}` to interpolate a variable".freeze, location(start, start + 2))
      end
      nil
    end

    # `<<~EOS`, `<<~'EOS'` without escapes and interpolation, or `<<~"EOS"`. The body is read first, from the line after
    # this one, and then the rest of this line. A heredoc is only `<<~`, whose body is indented with the code.
    private def lex_heredoc_start(start, space)


      if @scanner.check(/<<[~\-]?`/)
        raise ::Roupe::SyntaxError.new("command literals are not supported".freeze, location(start, start + 3))
      end
      unless @scanner.skip(/<<~/)
        raise ::Roupe::SyntaxError.new("write a heredoc as `<<~EOS`, whose body is indented with the code".freeze, location(start, start + 3))
      end
      if @frames.any? { |frame| frame.is_a?(::Roupe::Lexer::HeredocFrame) }
        raise ::Roupe::SyntaxError.new("a heredoc in the body of a heredoc is not supported".freeze, location(start, start + 3))
      end
      quote = @scanner.scan(/['"]/)
      identifier = @scanner.scan(/[A-Za-z_][A-Za-z0-9_]*/)
      if identifier.nil? || (quote && !@scanner.skip(quote))
        raise ::Roupe::SyntaxError.new("the name of a heredoc is a word, as `<<~EOS`".freeze, location(start, @scanner.pos))
      end
      resume = @scanner.pos
      body_start = @heredoc_skip
      unless body_start
        line_end = @source.content.byteindex("\n".freeze, resume)
        unless line_end
          raise ::Roupe::SyntaxError.new("unterminated heredoc: `#{identifier}` is not found", location(start, resume))
        end
        @heredoc_line_end = line_end
        body_start = line_end + 1
      end
      token = make_token(:heredoc_begin, start, space)
      @frames.push(
        ::Roupe::Lexer::HeredocFrame.new(
          start_pos: start, identifier: identifier, interpolate: quote != "'".freeze, body_start: body_start, resume_pos: resume
        )
      )
      @scanner.pos = body_start
      token
    end

    # A run of the characters of a line of the body of a heredoc, with its line break, an interpolation, or the line
    # of the name, which ends the body: its token has the location of the body and of the name
    private def next_heredoc_part(frame)


      start = @scanner.pos
      content = @source.content
      line_start = start == frame.body_start || content.getbyte(start - 1) == 10
      if line_start
        name = @scanner.check(/[ \t]*#{frame.identifier}(?=\r?\n|\z)/)
        if name
          name_end = start + name.bytesize
          @scanner.pos = name_end
          @scanner.skip(/\r?\n/)
          @heredoc_skip = @scanner.pos
          @frames.pop
          @scanner.pos = frame.resume_pos
          @last_type = :string_end
          name_location = location(frame.body_start, name_end)
          return ::Roupe::Token.new(type: :string_end, value: name_location.text, location: name_location, space_before: false)
        end
      end
      if @scanner.eos?
        raise ::Roupe::SyntaxError.new("unterminated heredoc: `#{frame.identifier}` is not found", location(frame.start_pos, frame.resume_pos))
      end
      if frame.interpolate
        interpolation = lex_interpolation_begin
        if interpolation
          return make_token(interpolation, start, false)
        end
        if @scanner.check(/\\\r?\n/)
          raise ::Roupe::SyntaxError.new("a line of a heredoc does not go on in the next line with `\\`".freeze, location(start, start + 1))
        end
        @scanner.skip(/(?:[^\\\n#]|\\[^\n]|#(?![{@$]))+\n?|\n/)
      else
        @scanner.skip(/[^\n]+\n?|\n/)
      end
      make_token(:string_content, start, false)
    end

    private def unterminated(frame)
      message =
        case frame
        when ::Roupe::Lexer::LiteralFrame
          frame.regexp ? "unterminated regexp literal".freeze : "unterminated string literal".freeze
        when ::Roupe::Lexer::InterpolationFrame
          "unterminated string interpolation".freeze
        else
          "unterminated `⟦`".freeze
        end
      ::Roupe::SyntaxError.new(message, location(frame.start_pos, @scanner.pos))
    end

    private def unexpected_character(start)
      char = @scanner.check(/./m) || "".freeze
      confusable = ::Roupe::Lexer::CONFUSABLES[char]
      message =
        if confusable
          "`#{char}` (#{confusable[0]}) is not allowed; use `#{confusable[1]}`"
        else
          format("unexpected character `%s` (U+%04X)".freeze, char, char.ord)
        end
      ::Roupe::SyntaxError.new(message, location(start, start + char.bytesize))
    end
  end
end
