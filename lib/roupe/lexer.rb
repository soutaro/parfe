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
    # A string, symbol, regexp, or percent literal. `content` matches a run of its characters.
    LiteralFrame = ::Data.define(:start_pos, :opener, :terminator, :interpolate, :regexp, :words, :depth, :content)
    InterpolationFrame = ::Data.define(:start_pos, :depth)
    RubyExprFrame = ::Data.define(:start_pos)

    # What `save` returns, so that the parser can lex a token again in another mode
    State = ::Data.define(:pos, :frames, :last_type, :comment_count)

    MODES = [:expr_beg, :expr_end, :type, :spec]

    RUBY_KEYWORDS = [
      "alias", "and", "begin", "break", "case", "class", "def", "defined?", "do", "else", "elsif", "end",
      "ensure", "false", "for", "if", "in", "module", "next", "nil", "not", "or", "redo", "rescue", "retry",
      "return", "self", "super", "then", "true", "undef", "unless", "until", "when", "while", "yield"
    ]

    ROUPE_KEYWORDS = [
      "let", "var", "new", "interface", "extension", "implements", "data", "type", "import", "as", "extern",
      "mix", "overridable", "abstract", "override", "redefine", "final", "pure", "escaping", "private",
      "protected", "dynamic", "bool", "void", "unknown", "instance", "own", "view", "fresh", "unique",
      "frozen", "trusted",
      # Contracts and refinements
      "requires", "ensures", "modifies", "raises", "decreases", "invariant", "constraint", "where", "result", "model", "measure",
      "predicate", "opaque", "lemma", "axiom", "ghost", "assert", "check!", "proof"
    ]

    KEYWORDS = ::Roupe::Lexer::RUBY_KEYWORDS + ::Roupe::Lexer::ROUPE_KEYWORDS

    SPEC_WORDS = {
      "forall" => :"∀",
      "exists" => :"∃",
      "subset" => :"⊆",
      "union" => :"∪",
      "inter" => :"∩"
    }

    # Characters that look like Roupe's symbols, with their names and the characters to write instead
    CONFUSABLES = {
      "−" => ["U+2212 MINUS SIGN", "-"],
      "ʹ" => ["U+02B9 MODIFIER LETTER PRIME", "′"],
      "’" => ["U+2019 RIGHT SINGLE QUOTATION MARK", "′"],
      "´" => ["U+00B4 ACUTE ACCENT", "′"],
      "∶" => ["U+2236 RATIO", ":"],
      "〈" => ["U+2329 LEFT-POINTING ANGLE BRACKET", "⟨"],
      "〉" => ["U+232A RIGHT-POINTING ANGLE BRACKET", "⟩"],
      "〈" => ["U+3008 LEFT ANGLE BRACKET", "⟨"],
      "〉" => ["U+3009 RIGHT ANGLE BRACKET", "⟩"],
      "＜" => ["U+FF1C FULLWIDTH LESS-THAN SIGN", "⟨"],
      "＞" => ["U+FF1E FULLWIDTH GREATER-THAN SIGN", "⟩"],
      "［" => ["U+FF3B FULLWIDTH LEFT SQUARE BRACKET", "["],
      "］" => ["U+FF3D FULLWIDTH RIGHT SQUARE BRACKET", "]"],
      "（" => ["U+FF08 FULLWIDTH LEFT PARENTHESIS", "("],
      "）" => ["U+FF09 FULLWIDTH RIGHT PARENTHESIS", ")"],
      "：" => ["U+FF1A FULLWIDTH COLON", ":"],
      "∑" => ["U+2211 N-ARY SUMMATION", "Σ"],
      "ᴧ" => ["U+1D27 GREEK LETTER SMALL CAPITAL LAMDA", "λ"],
      "ƛ" => ["U+019B LATIN SMALL LETTER LAMBDA WITH STROKE", "λ"],
      "\u{1D6CC}" => ["U+1D6CC MATHEMATICAL BOLD SMALL LAMDA", "λ"],
      "\u{1D706}" => ["U+1D706 MATHEMATICAL ITALIC SMALL LAMDA", "λ"],
      "\u{1D740}" => ["U+1D740 MATHEMATICAL BOLD ITALIC SMALL LAMDA", "λ"],
      "\u{1D77A}" => ["U+1D77A MATHEMATICAL SANS-SERIF BOLD SMALL LAMDA", "λ"],
      "\u{1D7B4}" => ["U+1D7B4 MATHEMATICAL SANS-SERIF BOLD ITALIC SMALL LAMDA", "λ"]
    }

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
    PERCENT_PAIRS = { "(" => ")", "[" => "]", "{" => "}", "<" => ">" }

    UNICODE_SYMBOL = /[→λ⟨⟩≜⟦⟧′∀∃Σ∧∨¬⇒⇔⟹≤≥≠∈∉⊆⊑∪∩∅]/

    RUBY_OPERATOR = /\*\*=|<=>|===|\.\.\.|<<=|>>=|&&=|\|\|=|\*\*|==|!=|!~|=~|>=|<=|&&|\|\||<<|>>|\+=|-=|\*=|\/=|%=|&=|\|=|\^=|->|=>|&\.|\.\.|[+\-*\/%=<>!&|^~.,;()\[\]{}?]/

    TYPE_OPERATOR = /->|\*\*|[\^<>|&?*()\[\]{},=;.\-]/
    TYPE_ALIASES = { "->" => :"→", "^" => :"λ", "<" => :"⟨", ">" => :"⟩" }

    SPEC_OPERATOR = /<==>|==>|=>|\.\.\.|==|!=|<=|>=|&&|\|\||\[\||\|\]|\.\.|[=<>!+\-*\/%.,()\[\]{}|]/
    SPEC_ALIASES = {
      "<==>" => :"⇔",
      "==>" => :"⇒",
      "==" => :"=",
      "!=" => :"≠",
      "<=" => :"≤",
      ">=" => :"≥",
      "&&" => :"∧",
      "||" => :"∨",
      "!" => :"¬",
      "[|" => :"⟦",
      "|]" => :"⟧"
    }

    # In specifications, `'` right after one of these is the post-state `′`, not the start of a string
    PRIME_TARGETS = [:identifier, :ivar, :")", :"]", :"⟧"]

    attr_reader :source, :comments

    def initialize(source)
      @source = source
      @scanner = ::StringScanner.new(source.content)
      @frames = []
      @comments = []
      @last_type = nil

      unless source.content.encoding == ::Encoding::UTF_8 && source.content.valid_encoding?
        raise ::Roupe::SyntaxError.new("source is not valid UTF-8", location(0, 0))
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

      space = skip_space
      start = @scanner.pos

      if @scanner.eos?
        if frame
          raise_unterminated(frame)
        end
        return make_token(:eof, start, space)
      end

      if @scanner.skip(/\n/)
        return make_token(:newline, start, space)
      end

      type =
        lex_word(mode) || lex_variable(start) || lex_number(start) || lex_quote(mode, start, space) ||
        lex_colon(mode, start) || lex_operator(mode, start)
      unless type
        raise_unexpected_character(start)
      end

      make_token(type, start, space)
    end

    def save
      ::Roupe::Lexer::State.new(pos: @scanner.pos, frames: @frames.dup, last_type: @last_type, comment_count: @comments.size)
    end

    def restore(state)
      @scanner.pos = state.pos
      @frames = state.frames.dup
      @last_type = state.last_type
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

    private def make_token(type, start, space)
      @last_type = type
      ::Roupe::Token.new(
        type: type,
        value: @source.content.byteslice(start, @scanner.pos - start),
        location: location(start, @scanner.pos),
        space_before: space
      )
    end

    private def location(start_pos, end_pos)
      ::Roupe::Location.new(source: @source, start_pos: start_pos, end_pos: end_pos)
    end

    private def skip_space
      skipped = false
      while @scanner.skip(/(?:[ \t\r\f\v]|\\\r?\n)+/) || skip_comment
        skipped = true
      end
      skipped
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
        if word == "is"
          return :is
        end
        if word == "not" && @scanner.skip(/[ \t]+in(?![A-Za-z0-9_])/)
          return :"∉"
        end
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
        raise ::Roupe::SyntaxError.new("class variables are not supported", location(start, @scanner.pos))
      end
      if @scanner.skip(/\$[A-Za-z_0-9]*/)
        raise ::Roupe::SyntaxError.new("global variables are not supported", location(start, @scanner.pos))
      end
      nil
    end

    private def lex_number(start)
      type =
        if @scanner.skip(::Roupe::Lexer::FLOAT)
          :float
        elsif @scanner.skip(::Roupe::Lexer::INTEGER)
          :integer
        end
      unless type
        return nil
      end

      suffix = @scanner.scan(/(?:ri|r|i)(?![A-Za-z0-9_])/)
      if suffix
        kind = suffix == "r" ? "rational" : "imaginary"
        raise ::Roupe::SyntaxError.new("#{kind} literals are not supported", location(start, @scanner.pos))
      end
      type
    end

    private def lex_quote(mode, start, space)
      if @scanner.skip(/"/)
        push_literal(start, "\"", true, false, false)
        return :string_begin
      end

      if @scanner.skip(/'/)
        if mode == :spec && !space && ::Roupe::Lexer::PRIME_TARGETS.include?(@last_type)
          return :"′"
        end
        push_literal(start, "'", false, false, false)
        return :string_begin
      end

      if mode == :expr_beg && @scanner.skip(/\//)
        push_literal(start, "/", true, true, false)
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
        push_literal(start, "\"", true, false, false)
        return :symbol_begin
      end
      if @scanner.skip(/:'/)
        push_literal(start, "'", false, false, false)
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
          if @scanner.check(::Roupe::Lexer::HEREDOC_START)
            raise ::Roupe::SyntaxError.new("heredocs are not supported yet", location(start, start + 2))
          end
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
    private def bracket(type, start)
      frame = @frames.last

      case type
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

      type
    end

    private def lex_percent_start(start)
      unless @scanner.scan(::Roupe::Lexer::PERCENT_START)
        return nil
      end
      kind = @scanner[1]
      opener = @scanner[2]

      case kind
      when "q"
        push_literal(start, opener, false, false, false)
        :string_begin
      when "w", "W"
        push_literal(start, opener, kind == "W", false, true)
        :words_begin
      when "i", "I"
        push_literal(start, opener, kind == "I", false, true)
        :symbols_begin
      when "r"
        push_literal(start, opener, true, true, false)
        :regexp_begin
      when "s"
        push_literal(start, opener, false, false, false)
        :symbol_begin
      when "x"
        raise ::Roupe::SyntaxError.new("command literals are not supported", location(start, @scanner.pos))
      else
        push_literal(start, opener, true, false, false)
        :string_begin
      end
    end

    private def lex_character
      if @scanner.skip(::Roupe::Lexer::CHARACTER)
        return :character
      end
      if @scanner.check(/`/)
        raise ::Roupe::SyntaxError.new("command literals are not supported", location(@scanner.pos, @scanner.pos + 1))
      end
      nil
    end

    private def push_literal(start, opener, interpolate, regexp, words)
      terminator = ::Roupe::Lexer::PERCENT_PAIRS[opener] || opener

      excluded = "\\\\" + ::Regexp.escape(terminator)
      if terminator != opener
        excluded += ::Regexp.escape(opener)
      end
      if interpolate
        excluded += "#"
      end
      if words
        excluded += "\\s"
      end
      pattern = "(?:[^#{excluded}]|\\\\." + (interpolate ? '|#(?![{@$])' : "") + ")+"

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
      type = lex_literal_part(frame)
      unless type
        raise_unterminated(frame)
      end
      make_token(type, start, false)
    end

    private def lex_literal_part(frame)
      if frame.words && @scanner.skip(/\s+/)
        return :words_separator
      end
      if @scanner.skip(frame.content)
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
        raise ::Roupe::SyntaxError.new("write `\#{...}` to interpolate a variable", location(start, start + 2))
      end
      nil
    end

    private def raise_unterminated(frame)
      message =
        case frame
        when ::Roupe::Lexer::LiteralFrame
          frame.regexp ? "unterminated regexp literal" : "unterminated string literal"
        when ::Roupe::Lexer::InterpolationFrame
          "unterminated string interpolation"
        else
          "unterminated `⟦`"
        end
      raise ::Roupe::SyntaxError.new(message, location(frame.start_pos, @scanner.pos))
    end

    private def raise_unexpected_character(start)
      char = @scanner.check(/./m) || ""
      confusable = ::Roupe::Lexer::CONFUSABLES[char]
      message =
        if confusable
          "`#{char}` (#{confusable[0]}) is not allowed; use `#{confusable[1]}`"
        else
          format("unexpected character `%s` (U+%04X)", char, char.ord)
        end
      raise ::Roupe::SyntaxError.new(message, location(start, start + char.bytesize))
    end
  end
end
