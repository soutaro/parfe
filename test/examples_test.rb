require_relative "test_helper"
require "open3"
require "rbconfig"

# The examples have no errors, and print what they should
class ExamplesTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  # The examples are checked in Ractors, as many as the processors, and in two with one processor
  JOBS = [::Etc.nprocessors, 2].max

  # A change of a body of an example, of `from`, which the file has once, to `to`, and what the type checker says
  # first of the changed example, without the values that it shows. `file` is the file of the body, where the changes
  # of an example are of more than one.
  Change = ::Data.define(:name, :from, :to, :error, :file) do
    def initialize(name:, from:, to:, error:, file: nil)
      super
    end
  end

  DEPOSIT = "@entries << new Entry(kind: :deposit, amount: amount, memo: memo)"
  WITHDRAWAL = "@entries << new Entry(kind: :withdrawal, amount: amount, memo: memo)"
  OVERDRAFT = "raise new Overdraft(\"the balance is \#{@balance}\") if amount > @balance"
  LINE = "\"\#{sign}\#{entry.amount} \#{entry.memo}\""

  DEPOSITED = "the postcondition `entries′ = entries + [Entry(:deposit, amount, memo)]` of `deposit` does not hold"
  WITHDRAWN = "the postcondition `entries′ = entries + [Entry(:withdrawal, amount, memo)]` of `withdraw` does not hold"
  RECENT = "`recent` does not return `entries.last(count)`"
  LARGEST = "the postcondition `result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount` of `largest_deposit` does not hold"
  STATEMENT = "the postcondition `[text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]` of `statement` does not hold"

  # The changes of `src/ledger/account.parfeb` that the README of `examples/ledger` lists
  LEDGER_CHANGES = [
    Change.new(
      name: "deposit adds the amount twice",
      from: "@balance = @balance + amount",
      to: "@balance = @balance + amount + amount",
      error: "the invariant `@balance = signed_sum(entries)` does not hold when `deposit` returns"
    ),
    Change.new(name: "deposit records no entry", from: "      #{DEPOSIT}\n", to: "", error: DEPOSITED),
    Change.new(
      name: "deposit records a withdrawal",
      from: DEPOSIT,
      to: WITHDRAWAL,
      error: DEPOSITED
    ),
    Change.new(
      name: "deposit drops the memo",
      from: DEPOSIT,
      to: "@entries << new Entry(kind: :deposit, amount: amount, memo: \"\")",
      error: DEPOSITED
    ),
    Change.new(
      name: "deposit replaces the last entry",
      from: DEPOSIT,
      to: "@entries[@entries.size - 1] = new Entry(kind: :deposit, amount: amount, memo: memo)",
      error: DEPOSITED
    ),
    Change.new(
      name: "deposit inserts at the front",
      from: DEPOSIT,
      to: "@entries.unshift(new Entry(kind: :deposit, amount: amount, memo: memo))",
      error: DEPOSITED
    ),
    Change.new(
      name: "withdraw allows an overdraft",
      from: "      #{OVERDRAFT}\n",
      to: "",
      error: "`withdraw` returns when `amount > balance`, and it raises `Overdraft` then"
    ),
    Change.new(
      name: "withdraw raises after recording",
      from: "      #{OVERDRAFT}\n      #{WITHDRAWAL}\n",
      to: "      #{WITHDRAWAL}\n      #{OVERDRAFT}\n",
      error: "`withdraw` changes an object of `Array` before it raises `Ledger::Overdraft`, " \
        "and `raises … when` is of a method that changes nothing where it raises"
    ),
    Change.new(
      name: "withdraw records the wrong amount",
      from: WITHDRAWAL,
      to: "@entries << new Entry(kind: :withdrawal, amount: 1, memo: memo)",
      error: WITHDRAWN
    ),
    Change.new(
      name: "withdraw subtracts too little",
      from: "@balance = @balance - amount",
      to: "@balance = @balance - amount + 1",
      error: "the invariant `@balance = signed_sum(entries)` does not hold when `withdraw` returns"
    ),
    Change.new(
      name: "recent returns the first entries",
      from: "@entries.last(count)",
      to: "@entries.first(count)",
      error: RECENT
    ),
    Change.new(
      name: "recent returns one entry too few",
      from: "@entries.last(count)",
      to: "@entries.last(count > 0 ? count - 1 : 0)",
      error: RECENT
    ),
    Change.new(
      name: "recent returns the newest first",
      from: "@entries.last(count)",
      to: "@entries.last(count).reverse",
      error: RECENT
    ),
    Change.new(
      name: "largest_deposit takes withdrawals",
      from: "entry.kind == :deposit }",
      to: "entry.kind == :withdrawal }",
      error: "the postcondition `result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)` of `largest_deposit` does not hold"
    ),
    Change.new(name: "largest_deposit takes the smallest", from: "max_by", to: "min_by", error: LARGEST),
    Change.new(
      name: "largest_deposit takes the first",
      from: ".max_by { |entry| entry.amount }",
      to: ".first",
      error: LARGEST
    ),
    Change.new(
      name: "statement drops an entry",
      from: "@entries.map do |entry|",
      to: "@entries.drop(1).map do |entry|",
      error: STATEMENT
    ),
    Change.new(
      name: "statement swaps the signs",
      from: "entry.kind == :deposit ? \"+\" : \"-\"",
      to: "entry.kind == :deposit ? \"-\" : \"+\"",
      error: STATEMENT
    ),
    Change.new(
      name: "statement prints the memo before the amount",
      from: LINE,
      to: "\"\#{sign}\#{entry.memo} \#{entry.amount}\"",
      error: STATEMENT
    ),
    Change.new(
      name: "statement prints no space",
      from: LINE,
      to: "\"\#{sign}\#{entry.amount}\#{entry.memo}\"",
      error: STATEMENT
    ),
    Change.new(
      name: "statement prints the line of the first entry for each entry",
      from: "@entries.map do |entry|\n",
      to: "@entries.map do |each|\n        let entry = @entries.fetch(0)\n",
      error: STATEMENT
    )
  ]

  # Four of the changes of `src/rbs/type_name_resolver.parfeb` that the README of `examples/rbs_type_names` lists,
  # each of which takes about a minute to check
  RBS_CHANGES = [
    Change.new(
      name: "does not add the alias to the visited ones",
      from: "        added << type_name\n",
      to: "",
      error: "the postcondition `result.type_name = (if type_name ∈ visited->elements then nil else means_from(declared, aliases, rhs, " \
        "context, visited->elements ∪ {type_name}))` of `normalize_namespace` does not hold"
    ),
    Change.new(
      name: "takes a declared relative name as itself",
      from: "return type_name if type_name.absolute && @all_names.include?(type_name)\n        resolve0",
      to: "return type_name if @all_names.include?(type_name)\n        resolve0",
      error: "the postcondition `result = resolved(declared, aliases, type_name, context)` of `resolve` does not hold"
    ),
    Change.new(
      name: "stops at a module that RBS does not declare",
      from: "          return resolve_type_name(name, kind, context.outer, names)\n",
      to: "          return new Resolution(type_name: nil, names: names)\n",
      error: "the postcondition `result.type_name = found(declared, aliases, context, name, kind)` of `resolve_type_name` does not hold"
    ),
    Change.new(
      name: "does not record a name that a module of the context does not declare",
      from: "            return resolve_type_name(name, kind, context.outer, looked)\n",
      to: "            return resolve_type_name(name, kind, context.outer, names)\n",
      error: "the postcondition `found_within(declared, aliases, result.names->elements′, context, name, kind)` of `resolve_type_name` " \
        "does not hold"
    )
  ]

  LEADS = "the loop invariant `leads(bytes->elements, i, choice, length - 1)` does not hold at the end of the loop"

  # The changes of the bodies that write a table, of those of `src/csv.parfeb` that the README of `examples/csv` lists: a
  # change of `decode` takes Z3 to its limits
  CSV_CHANGES = [
    Change.new(
      name: "quoted writes a quote once",
      from: "      out << \"\\\"\" if found == :quote\n",
      to: "",
      error: "the loop invariant `out->text = doubled(cell->text.first(i))` does not hold at the end of the loop"
    ),
    Change.new(
      name: "quoted writes nothing of an empty field",
      from: "if bare && !cell.empty?",
      to: "if bare",
      error: "the postcondition `result->text = field(cell->text)` of `quoted` does not hold"
    ),
    Change.new(
      name: "mark takes a carriage return for another character",
      from: "    return :return if same?(c, \"\\r\")\n",
      to: "",
      error: "the postcondition `result = :return ⇔ c->text = \"\\r\"` of `mark` does not hold"
    ),
    Change.new(
      name: "line writes a comma before the first field too",
      from: "out << \",\" if i > 0",
      to: "out << \",\"",
      error: "the loop invariant `out->text = fields(texts(row->elements.first(i)))` does not hold at the end of the loop"
    ),
    Change.new(
      name: "encode leaves out the last newline",
      from: "out << \"\\n\"",
      to: "out << \"\\n\" if i < rows.size - 1",
      error: "the loop invariant `out->text = written(table(rows->elements.first(i)))` does not hold at the end of the loop"
    )
  ]

  # The changes of `src/lz77.parfeb` that the README of `examples/lz77` lists
  LZ77_CHANGES = [
    Change.new(
      name: "same? compares the byte after the one it should",
      from: "bytes.fetch(i + k - distance)",
      to: "bytes.fetch(i + k - distance + 1)",
      error: "the postcondition `result ⇔ repeats(bytes->elements, i, distance, i + length)` of `same?` does not hold"
    ),
    Change.new(
      name: "find looks before the first byte",
      from: "while distance <= 32768 && distance <= i",
      to: "while distance <= 32768",
      error: "the precondition `1 ≤ distance ≤ i ∧ 0 ≤ length ∧ i + length ≤ bytes.size` of `same?` does not hold"
    ),
    Change.new(
      name: "parse_sizes counts a token too few",
      from: "let size = sizes.fetch(n - i - token.length) + 1",
      to: "let size = sizes.fetch(n - i - token.length)",
      error: "the precondition `size = parse(s, n - sizes.size).size` of `sizes_snoc` does not hold"
    ),
    Change.new(
      name: "pick takes a copy that one more token follows",
      from: "if copy_size <= size",
      to: "if copy_size <= size + 1",
      error: LEADS
    ),
    Change.new(
      name: "pick keeps the shorter of two first tokens that as few tokens follow",
      from: "if copy_size <= size",
      to: "if copy_size < size",
      error: LEADS
    ),
    Change.new(
      name: "find skips the nearest distance",
      from: "var distance = 1",
      to: "var distance = 2",
      error: "the loop invariant `copyable(bytes->elements, i, length, 1) ⇔ copyable(bytes->elements, i, length, distance)` does not hold " \
        "before the loop"
    ),
    Change.new(
      name: "compress counts a copy as one byte",
      from: "position += token.length",
      to: "position += 1",
      error: "the loop invariant `tokens->elements + parse(bytes->elements, position) = parse(bytes->elements, 0)` does not hold at the " \
        "end of the loop"
    ),
    Change.new(
      name: "decompress copies from a byte nearer",
      from: "bytes << bytes.fetch(bytes.size - distance)",
      to: "bytes << bytes.fetch(bytes.size - distance + 1)",
      error: "the loop invariant `copied(bytes->elements, distance, left) = decoded(tokens->elements.first(i + 1))` does not hold at the " \
        "end of the loop"
    ),
    Change.new(
      name: "decompress copies a byte too few",
      from: "while left > 0",
      to: "while left > 1",
      error: "cannot prove `decoded(tokens->elements.first(i + 1)) = bytes->elements`"
    )
  ]

  # The changes of `src/topological_sort.parfeb` that the README of `examples/topological_sort` lists: those whose error is
  # nil sort in another order, which the specification allows too
  TOPOLOGICAL_SORT_CHANGES = [
    Change.new(
      name: "member takes the last member",
      from: "members.fetch(0)",
      to: "members.fetch(members.size - 1)",
      error: nil
    ),
    Change.new(
      name: "member gives nil of a set of one member",
      from: "return nil if members.empty?",
      to: "return nil if members.size < 2",
      error: "the postcondition `result = nil ⇒ (∀ v ∈ set->elements. false)` of `member` does not hold"
    ),
    Change.new(
      name: "incoming takes an edge from a node that is sorted",
      from: "return edge if edge.to == node && remaining.include?(edge.from)",
      to: "return edge if edge.to == node",
      error: "the postcondition `result ≠ nil ⇒ result ∈ edges->elements ∧ result.to = node ∧ result.from ∈ remaining->elements` of " \
        "`incoming` does not hold"
    ),
    Change.new(
      name: "incoming does not look at the last edge",
      from: "while i < list.size\n",
      to: "while i < list.size - 1\n",
      error: "the postcondition `result = nil ⇒ (∀ e ∈ edges->elements. e.to = node ⇒ e.from ∉ remaining->elements)` of `incoming` " \
        "does not hold"
    ),
    Change.new(
      name: "next_node takes a node that an edge goes to",
      from: "return last if edge.nil?",
      to: "return last",
      error: "the postcondition `result is Symbol ⇒ result ∈ remaining->elements′ ∧ (∀ e ∈ graph.edges->elements. e.to = result ⇒ " \
        "e.from ∉ remaining->elements′)` of `next_node` does not hold"
    ),
    Change.new(
      name: "next_node goes along the edge",
      from: "let before = edge.from",
      to: "let before = edge.to",
      error: "the precondition `0 ≤ seen < walk.size ∧ Edge(walk->elements[seen], walk->elements[walk.size - 1]) ∈ graph.edges->elements` " \
        "of `closed` does not hold"
    ),
    Change.new(
      name: "closed begins at the last node",
      from: "let path = [walk.fetch(seen)].dup",
      to: "let path = [walk.fetch(walk.size - 1)].dup",
      error: "the precondition `Edge(path[path.size - 1], x) ∈ edges` of `chain_next` does not hold"
    ),
    Change.new(
      name: "closed stops a node early",
      from: "while i >= seen",
      to: "while i > seen",
      error: "the invariant `cycle(graph.edges->elements, nodes->elements)` of `TopologicalSort::Cycle` does not hold of the value that " \
        "`new` makes"
    )
  ]

  PUT = "@socket.write(\"PUT \#{value}\\n\")"
  SUBMITTED = "the postcondition `socket->history′ = socket->history + accepted(put(value))` of `submit` does not hold"
  SENT = "the postcondition `socket->history + [event(:sent, put(value))] ⊑ socket->history′` of `submit` does not hold when it raises " \
    "`Meter::Refused`"
  LOGGED_IN = "the precondition `accepted(login(token)) ⊑ connection->history` of `initialize` does not hold"
  SUBMITTED_FROM = "the postcondition `socket->history′ = socket->history + submitted(values->elements, i)` of `submit_from` does not hold"
  CLOSED = "raise new EOFError(\"the server closed the connection\") if reply.nil?"
  REFUSED = "raise new Refused(reply.chomp) unless reply == \"OK\\n\""

  # The changes of `src/meter/client.parfeb` that the README of `examples/meter` lists
  METER_CHANGES = [
    Change.new(name: "submit sends nothing", from: "      #{PUT}\n", to: "", error: SENT),
    Change.new(name: "submit sends the value twice", from: PUT, to: "#{PUT}\n      #{PUT}", error: SUBMITTED),
    Change.new(name: "submit sends another value", from: PUT, to: PUT.sub("value", "value + 1"), error: SENT),
    Change.new(name: "submit sends no newline", from: PUT, to: PUT.sub("\\n", ""), error: SENT),
    Change.new(
      name: "submit prints another line to the socket",
      from: PUT,
      to: "#{PUT}\n      @socket.puts(\"LOGOUT\")",
      error: "the invariant `accepted(login(token)) ⊑ socket->history` does not hold when `submit` raises `IOError`"
    ),
    Change.new(
      name: "submit does not wait for the answer",
      from: "      #{PUT}\n      let reply = @socket.gets\n      #{CLOSED}\n      #{REFUSED}\n",
      to: "      #{PUT}\n",
      error: SUBMITTED
    ),
    Change.new(
      name: "submit ignores the answer",
      from: "      #{REFUSED}\n    end\n",
      to: "    end\n",
      error: SUBMITTED
    ),
    Change.new(
      name: "submit returns where the server has closed the connection",
      from: "@socket.gets\n      #{CLOSED}",
      to: "@socket.gets\n      return if reply.nil?",
      error: SUBMITTED
    ),
    Change.new(
      name: "submit returns where the connection fails",
      from: PUT,
      to: "begin\n        #{PUT}\n      rescue IOError, SystemCallError\n        return\n      end",
      error: SUBMITTED
    ),
    Change.new(
      name: "submit sends a refused value again",
      from: "      #{REFUSED}\n    end\n",
      to: "      unless reply == \"OK\\n\"\n        #{PUT}\n        let again = @socket.gets\n        " \
        "raise new Refused(\"twice\") unless again && again == \"OK\\n\"\n      end\n    end\n",
      error: SUBMITTED
    ),
    Change.new(
      name: "connect does not log in",
      from: "      socket.write(\"LOGIN \#{token}\\n\")\n      let reply = socket.gets\n      #{CLOSED}\n      #{REFUSED}\n",
      to: "",
      error: LOGGED_IN
    ),
    Change.new(name: "connect ignores the answer", from: "      #{REFUSED}\n      new", to: "      new", error: LOGGED_IN),
    Change.new(
      name: "submit_all leaves out the first value",
      from: "submit_from(values, 0)",
      to: "submit_from(values, 1)",
      error: "the postcondition `socket->history′ = socket->history + submitted(values->elements, 0)` of `submit_all` does not hold"
    ),
    Change.new(name: "submit_all leaves out the last value", from: "if i < values.size", to: "if i < values.size - 1", error: SUBMITTED_FROM),
    Change.new(
      name: "submit_all submits the last value first",
      from: "        submit(values.fetch(i))\n        submit_from(values, i + 1)\n",
      to: "        submit_from(values, i + 1)\n        submit(values.fetch(i))\n",
      error: SUBMITTED_FROM
    )
  ]

  # The changes of `src/diff.parfeb` that the README of `examples/diff` lists: the one whose error is nil writes other edits,
  # which are of the fewest too
  DIFF_CHANGES = [
    Change.new(
      name: "diff stops at the end of a",
      from: "while i < a.size || j < b.size",
      to: "while i < a.size",
      error: "the postcondition `patched(result->elements, words(a->elements)) = words(b->elements)` of `shortest` does not hold"
    ),
    Change.new(
      name: "diff does not keep the first line",
      from: "if i < a.size && j < b.size && same?(a, i, b, j)",
      to: "if i < a.size && j < b.size && i > 0 && same?(a, i, b, j)",
      error: "the precondition `i < a.size ∧ j < b.size ⇒ words(a->elements)[i] ≠ words(b->elements)[j]` of `delete?` does not hold"
    ),
    Change.new(
      name: "delete? always deletes",
      from: "    x <= i + 1\n",
      to: "    true\n",
      error: "the postcondition `result ⇒ i < a.size ∧ distance(words(a->elements), words(b->elements), i + 1, j) = left - 1` of `delete?` does not hold"
    ),
    Change.new(
      name: "delete? takes the insertion where both are of the fewest",
      from: <<~BODY.gsub(/^/, "    "),
        assert distance(words(a->elements), words(b->elements), i + 1, i + 1 - k) ≤ left - 1 ⇔ x ≤ i + 1
          by enough(words(a->elements), words(b->elements), left - 1, k, x, i + 1)
        x <= i + 1
      BODY
      to: <<~BODY.gsub(/^/, "    "),
        let other = k - 2
        let y = fronts.fetch(left - 1).fetch(other + b.size)
        assert first_at(words(a->elements), words(b->elements), left - 1, other, y)
          by first_of(fronts->elements, words(a->elements), words(b->elements), fronts.size, left - 1, other)
        assert distance(words(a->elements), words(b->elements), i, i - other) ≤ left - 1 ⇔ y ≤ i
          by enough(words(a->elements), words(b->elements), left - 1, other, y, i)
        y > i
      BODY
      error: nil
    ),
    Change.new(
      name: "search stops a front later",
      from: "while !enough?(a, b, last, fronts.size)",
      to: "while fronts.empty? || !enough?(a, b, last, fronts.size)",
      error: "the loop invariant `fronts.size ≤ distance(words(a->elements), words(b->elements), 0, 0)` does not hold at the end of the loop"
    ),
    Change.new(
      name: "advance_at reads a diagonal that has no first",
      from: "if k < a.size && right <= last(a, b, k + 1)",
      to: "if k < a.size",
      error: "the precondition `right ≤ a.size` of `from_delete` does not hold"
    ),
    Change.new(
      name: "advance_at leaves out the insertions of most diagonals",
      from: "x = inserted if inserted < x",
      to: "x = inserted if inserted < x && k == 0",
      error: "the precondition `-b.size < k ∧ left ≤ a.size ∧ left - k + 1 ≤ b.size ⇒ x ≤ left ∨ x = k` of `advanced` does not hold"
    ),
    Change.new(
      name: "back goes over lines that are not the same",
      from: "while i > 0 && i - k > 0 && same?(a, i - 1, b, i - k - 1)",
      to: "while i > 0 && i - k > 0",
      error: "the loop invariant `distance(words(a->elements), words(b->elements), i, i - k) = distance( words(a->elements), words(b->elements), x, x - k )` does not hold " \
        "at the end of the loop"
    ),
    Change.new(
      name: "back stops before the first line",
      from: "while i > 0 && i - k > 0 && same?",
      to: "while i > 1 && i - k > 0 && same?",
      error: "the postcondition `0 < result ∧ 0 < result - k ⇒ words(a->elements)[result - 1] ≠ words(b->elements)[result - k - 1]` of `back` does not hold"
    ),
    Change.new(
      name: "diff does not compare the encodings",
      from: "    raise new MixedEncodings(\"lines of more than one encoding\") if mixed?(a, b)\n",
      to: "",
      error: "the precondition `prepared(a->elements, b->elements)` of `shortest` does not hold"
    ),
    Change.new(
      name: "patch does not compare the encodings of the lines but the first",
      from: "if a.fetch(i).encoding != encoding",
      to: "if a.fetch(i).encoding != encoding && i == 0",
      error: "the postcondition `result ⇔ i < a.size ∧ words(a->elements)[i] = edits->elements[j].line->text` of `next?` does not hold"
    ),
    Change.new(
      name: "patch does not compare the lines",
      from: "    a.fetch(i) == line\n  end\nend\n",
      to: "    true\n  end\nend\n",
      error: "the postcondition `result ⇔ i < a.size ∧ words(a->elements)[i] = edits->elements[j].line->text` of `next?` does not hold"
    ),
    Change.new(
      name: "patch keeps the lines that are deleted",
      from: "lines << line unless edit.is_a?(Delete)",
      to: "lines << line",
      error: "the loop invariant `patched(edits->elements.first(j), words(a->elements).first(i)) = words( lines->elements )` does not hold at the end of the loop"
    ),
    Change.new(
      name: "patch returns where no edit is of the last lines",
      from: "      raise new Conflict(\"no edit is of line \#{i + 1}\")\n",
      to: "      return lines\n",
      error: "the postcondition `words(result->elements) = patched(edits->elements, words(a->elements))` of `applied_to` does not hold"
    )
  ]

  # The end of the branch of `write` of a key that is there
  THERE = "          by without_size(keys, key)\n      end\n"
  WRITTEN = "the postcondition `keys′ = used(keys, key).last(capacity)` of `write` does not hold"
  FETCHED = "the postcondition `keys′ = used(keys, key).last(capacity)` of `fetch` does not hold"

  # The changes of `src/lru.parfeb` that the README of `examples/lru_cache` lists: those whose error is nil change what
  # the block of `shrink` is given, which the specification does not say
  LRU_CACHE_CHANGES = [
    Change.new(
      name: "initialize takes one key more",
      from: "@capacity = capacity\n",
      to: "@capacity = capacity + 1\n",
      error: "the postcondition `self->capacity′ = capacity ∧ keys′ = [] ∧ values′ = {}` of `initialize` does not hold"
    ),
    Change.new(
      name: "read does not use the key",
      from: "          by without_size(keys, key)\n        put(key, value)\n",
      to: "          by without_size(keys, key)\n",
      error: "the postcondition `keys′ = (if key ∈ values then used(keys, key) else keys)` of `read` does not hold"
    ),
    Change.new(
      name: "write does not use a key that is there",
      from: THERE,
      to: THERE.sub("      end\n", "        @values[key] = value\n        return\n      end\n"),
      error: WRITTEN
    ),
    Change.new(
      name: "write leaves the value of a key that is there",
      from: THERE,
      to: THERE.sub("      end\n", "        put(key, @values.fetch(key))\n        return\n      end\n"),
      error: "the postcondition `(values′)[key] = value ∧ (values′).keys = members(keys′)` of `write` does not hold"
    ),
    Change.new(
      name: "write takes a key out one write late",
      from: "evict if @values.size == @capacity",
      to: "evict if @values.size > @capacity",
      error: "the precondition `(keys - {key}).size < capacity` of `put` does not hold"
    ),
    Change.new(
      name: "write takes a key out of a cache that is not full",
      from: "evict if @values.size == @capacity",
      to: "evict",
      error: "the precondition `keys.size > 0` of `evict` does not hold"
    ),
    Change.new(
      name: "put leaves the key at its place",
      from: "      @values.delete(key)\n",
      to: "",
      error: "the postcondition `keys′ = used(keys, key)` of `put` does not hold"
    ),
    Change.new(
      name: "put takes the first key out",
      from: "@values.delete(key)",
      to: "@values.shift",
      error: "the postcondition `keys′ = used(keys, key)` of `put` does not hold"
    ),
    Change.new(
      name: "fetch makes the value of a key that is there",
      from: "return found",
      to: "return yield",
      error: "`keys′ = keys ∧ values′ = values` does not hold when the block of `fetch` leaves it"
    ),
    Change.new(name: "fetch does not keep the value", from: "      write(key, value)\n", to: "", error: FETCHED),
    Change.new(
      name: "shrink leaves one key more",
      from: "@values.size <= count",
      to: "@values.size <= count + 1",
      error: "the postcondition `keys′ = keys.last(count)` of `shrink` does not hold"
    ),
    Change.new(
      name: "fetch takes a key out before it makes the value",
      from: "      let value = yield\n      write(key, value)\n",
      to: "      evict if @values.size == @capacity\n      let value = yield\n      write(key, value)\n",
      error: "`keys′ = keys ∧ values′ = values` does not hold when the block of `fetch` leaves it"
    ),
    Change.new(
      name: "shrink gives the block a key that is still there",
      from: "      let key, value = evict\n      yield key, value\n",
      to: "      let key = @values.keys.fetch(0)\n      yield key, @values.fetch(key)\n      evict\n",
      error: "`count ≤ (keys′).size < keys.size` does not hold when the block of `shrink` leaves it"
    ),
    Change.new(name: "shrink gives the block nothing", from: "      yield key, value\n", to: "", error: nil),
    Change.new(name: "shrink gives the block another value", from: "yield key, value", to: "yield key, \"\"", error: nil)
  ]

  POSITIONAL = "src/steep/positional.parfeb"

  # Changes of the bodies of `examples/steep_method_types`, of `src/steep/method_type.parfeb` where no file is named:
  # those of the README that write what Steep 2.2.0 does, two others, and two of `+`
  STEEP_CHANGES = [
    Change.new(
      name: "the union of parameters loses a rest parameter, as Steep's does",
      file: POSITIONAL,
      from: "let tail = unite(rest(p), rest(q))",
      to: "let tail = p.is_a?(Optional) && q.is_a?(Rest) ? unite(p.tail, nil) : unite(rest(p), rest(q))",
      error: "the postcondition `positional_united(p, q, result)` of `unite` does not hold"
    ),
    Change.new(
      name: "the intersection of parameters takes an argument that one does not",
      file: POSITIONAL,
      from: "        raise new Apart(\"too few parameters\") if p.is_a?(Required)\n",
      to: "",
      error: "`intersect` returns when `positional_apart(p, q)`, and it raises `Apart` then"
    ),
    Change.new(
      name: "| keeps an optional block that the other does not take, as Steep's does",
      from: "        return nil if others && !others.optional\n",
      to: "        return nil if others && !others.optional\n        both = mine || others\n",
      error: "the postcondition `result ≠ nil ⇒ united(self, other, result)` of `union` does not hold"
    ),
    Change.new(
      name: "| gives the block bot as self where one has the type of it, as Steep's does",
      from: "          new Top\n",
      to: "          new Classes(names: new Set⟨Symbol⟩())\n",
      error: "the postcondition `united_blocks(a, b, result)` of `united_block` does not hold"
    ),
    Change.new(
      name: "| is nil where the blocks have different numbers of parameters, as Steep's is",
      from: "        both = united_block(mine, others)\n",
      to: "        return nil if (mine.type.params & others.type.params).nil?\n        both = united_block(mine, others)\n",
      error: "the postcondition `result = nil ⇔ no_union(self, other)` of `union` does not hold"
    ),
    Change.new(
      name: "| has no block where one needs it",
      from: "        return nil if mine && !mine.optional\n",
      to: "",
      error: "the postcondition `result = nil ⇔ no_union(self, other)` of `union` does not hold"
    ),
    Change.new(
      name: "& needs the block that the other does not take, as Steep's does",
      from: "either = mine.with(optional: true)",
      to: "either = mine",
      error: "the postcondition `result ≠ nil ⇒ intersected(self, other, result)` of `intersection` does not hold"
    ),
    Change.new(
      name: "& gives the block top as self where one has the type of it, as Steep's does",
      from: "      return nil if s.nil? && t.is_a?(Classes) || t.nil? && s.is_a?(Classes)\n",
      to: "",
      error: "the postcondition `result = nil ⇔ params_apart(a.type.params, b.type.params) ∨ a.self_type = nil ∧ b.self_type is Classes ∨ b.self_type = nil ∧ a.self_type is Classes` of `intersected_block` does not hold"
    ),
    Change.new(
      name: "+ returns what both return, as & does",
      from: "return_type: Type.union(self.type.return_type, other.type.return_type)\n        ),\n        block: merged",
      to: "return_type: Type.intersection(self.type.return_type, other.type.return_type)\n        ),\n        block: merged",
      error: "the precondition `overloaded(a, b, r)` of `overload_bounds` does not hold"
    ),
    Change.new(
      name: "+ takes the calls of both only, as | does",
      from: "params: self.type.params | other.type.params,\n          return_type: Type.union(self.type.return_type, other.type.return_type)\n        ),\n        block: merged",
      to: "params: (self.type.params & other.type.params) || self.type.params,\n          return_type: Type.union(self.type.return_type, other.type.return_type)\n        ),\n        block: merged",
      error: "the precondition `overloaded(a, b, r)` of `overload_bounds` does not hold"
    )
  ].freeze

  # Checks the example, builds it in a temporary directory, and returns what it prints
  def run_example(name)
    project = ::Parfe::Project.load(::File.join(ROOT, "examples", name, "parfe.yml"))
    loaded = ::Parfe::Builder.new(project).load
    assert_equal [], loaded.diagnostics.map { |diagnostic| diagnostic.to_s }
    diagnostics = ::Parfe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: JOBS)
    assert_equal [], diagnostics.map { |diagnostic| diagnostic.to_s }
    ::Dir.mktmpdir do |dir|
      result = ::Parfe::Builder.new(project.with(output: dir)).build
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
      stdout, stderr, status = ::Open3.capture3(::RbConfig.ruby, ::File.join(dir, "loader.rb"))
      assert status.success?, stderr
      stdout
    end
  end

  def test_shop
    assert_equal(<<~OUTPUT, run_example("shop"))
      SICP (book), Bread (best before 11/03), Salt
      ordered #42
      the cart is ordered
      order #42: 54
    OUTPUT
  end

  # The first error of each change of the file of the example, by the name of the change. The changes are checked at the
  # same time, and the proofs that a change leaves as they are, which are most, are read from a cache, which the check
  # of the example writes before them.
  def errors_of_changed_example(name, file, changes)
    queue = ::Queue.new(changes).close
    ::Dir.mktmpdir do |directory|
      cache = ::Parfe::TypeChecker::Cache.new(directory)
      loaded = ::Parfe::Builder.new(::Parfe::Project.load(::File.join(ROOT, "examples", name, "parfe.yml"))).load
      ::Parfe::TypeChecker.check(
        loaded.environment, loaded.programs, loaded.sources, loaded.linkage, jobs: JOBS, cache: cache
      )
      threads = ::Array.new(JOBS) do
        ::Thread.new do
          errors = {}
          while (change = queue.pop)
            errors[change.name] = first_error_of_changed_example(name, change.file || file, change, cache)
          end
          errors
        end
      end
      threads.map(&:value).reduce(:merge)
    end
  end

  # Checks the example with the change of the file, and returns what the type checker says first of it, without the
  # place and the values that it shows, or nil of a change that has no errors
  def first_error_of_changed_example(name, file, change, cache)
    project = ::Parfe::Project.load(::File.join(ROOT, "examples", name, "parfe.yml"))
    ::Dir.mktmpdir do |dir|
      directories = [project.spec, project.body]
      ::FileUtils.cp_r(directories, dir)
      path = ::File.join(dir, file)
      source = ::File.read(path)
      assert_equal 1, source.scan(change.from).size, change.name
      ::File.write(path, source.sub(change.from) { change.to })
      spec, body = directories.map { |directory| ::File.join(dir, ::File.basename(directory)) }
      changed = project.with(root: dir, spec: spec, body: body)
      loaded = ::Parfe::Builder.new(changed).load
      assert_equal [], loaded.diagnostics.map { |diagnostic| diagnostic.to_s }
      diagnostics = ::Parfe::TypeChecker.check(loaded.environment, loaded.programs, loaded.sources, loaded.linkage, cache: cache)
      first = diagnostics.first
      first && first.to_s.delete_prefix("#{file}:").sub(/\A\d+:\d+: /, "").sub(/(, when .*|: Z3 cannot decide it)\z/m, "")
    end
  end

  def test_ledger
    assert_equal(<<~OUTPUT, run_example("ledger"))
      the balance is 75
      75
      +100 salary, -30 rent, +5 refund
      rent, refund
      salary
    OUTPUT
  end

  def test_rbs_type_names
    assert_equal(<<~OUTPUT, run_example("rbs_type_names"))
      ::Foo::Bar
      ::Foo::Bar
      ::Foo::_Each
      ::Foo::_Each
      ::Foo::_Each
      ::Foo::Bar::size
      nil
      nil
      ::Foo::_Each <- ::Foo::Bar, ::Foo::Bar::_Each, ::Foo, ::Foo::_Each
      nil <- ::Loop, ::Spin
    OUTPUT
  end

  # The rules of what a name means reject the bodies that resolve it otherwise
  def test_rbs_type_names_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("rbs_type_names", "src/rbs/type_name_resolver.parfeb", RBS_CHANGES)
    assert_equal(RBS_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_lz77
    assert_equal(<<~OUTPUT, run_example("lz77"))
      38 bytes, 12 tokens: abracad<7,4>, <13,24>!
      abracadabra, abracadabra, abracadabra!
    OUTPUT
  end

  # The specification of LZ77 rejects the bodies that write other tokens or bytes, the fewest tokens that `parse` does
  # not write too
  def test_lz77_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("lz77", "src/lz77.parfeb", LZ77_CHANGES)
    assert_equal(LZ77_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_csv
    assert_equal(<<~OUTPUT, run_example("csv"))
      not a table: the quotes of a field are not closed
      name,memo
      "pen, red","a ""fine"" one"
      "two
      lines",""
      ""

      [["name", "memo"], ["pen, red", "a \\"fine\\" one"], ["two\\nlines", ""], [""], []]
    OUTPUT
  end

  # The specification of the tables rejects the bodies that write another text
  def test_csv_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("csv", "src/csv.parfeb", CSV_CHANGES)
    assert_equal(CSV_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_topological_sort
    assert_equal(<<~OUTPUT, run_example("topological_sort"))
      order: socks, trousers, shoes, shirt, belt, tie, jacket
      cycle: belt, jacket, shirt, belt
    OUTPUT
  end

  # The specification of the sort rejects the bodies that sort the nodes in an order where an edge goes back, or find a
  # cycle that is not one, and accepts those that take another node first
  def test_topological_sort_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("topological_sort", "src/topological_sort.parfeb", TOPOLOGICAL_SORT_CHANGES)
    assert_equal(TOPOLOGICAL_SORT_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_meter
    assert_equal(<<~OUTPUT, run_example("meter"))
      the server refused 1000: NG
      the server has 21, 20, 23
    OUTPUT
  end

  # The specification of the client rejects the bodies that send something else, or that do not wait for the server
  def test_meter_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("meter", "src/meter/client.parfeb", METER_CHANGES)
    assert_equal(METER_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_diff
    assert_equal(<<~OUTPUT, run_example("diff"))
       socks
      -shoes
       trousers
       belt
      +shoes
      +jacket
      socks, trousers, belt, shoes, jacket
    OUTPUT
  end

  # The specification of the difference rejects the bodies that write edits that make other lines, or that change more lines
  # than the fewest, and accepts those that write other edits of the fewest
  def test_diff_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("diff", "src/diff.parfeb", DIFF_CHANGES)
    assert_equal(DIFF_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_lru_cache
    assert_equal(<<~OUTPUT, run_example("lru_cache"))
      home, news, about
      Home
      about, home, contact
      -
      News again, News again
      home, contact, news
      no shop: home, contact, news
      forgets home, Home
      forgets contact, Contact
      news
      cannot store home: about
      1
    OUTPUT
  end

  # The specification of the cache rejects the bodies that keep other keys or other values, and accepts those that give
  # the block of `shrink` something else
  def test_lru_cache_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("lru_cache", "src/lru.parfeb", LRU_CACHE_CHANGES)
    assert_equal(LRU_CACHE_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  def test_steep_method_types
    assert_equal(<<~OUTPUT, run_example("steep_method_types"))
      a:     (?Integer, ?String) -> Integer
      b:     (*Symbol) -> String
      a | b: (?bot, ?bot) -> (Integer | String)
      a & b: (?(Integer | Symbol), ?(String | Symbol), *Symbol) -> bot
      a + b: (?(Integer | Symbol), ?(String | Symbol), *Symbol) -> (Integer | String)

      a:     (Integer, ?size: Integer) -> Integer
      b:     (?(Integer | Symbol), ?(String | Symbol), *Symbol) -> String
      a | b: (Integer) -> (Integer | String)
      a & b: (?(Integer | Symbol), ?(String | Symbol), *Symbol, ?size: Integer) -> bot
      a + b: (?(Integer | Symbol), ?(String | Symbol), *Symbol, ?size: Integer) -> (Integer | String)

      a:     (Integer, ?size: Integer) -> Integer
      b:     () { (*Symbol) -> String } -> Integer
      a | b: none
      a & b: (?Integer, ?size: Integer) ?{ (*Symbol) -> String } -> Integer
      a + b: (?Integer, ?size: Integer) ?{ (*Symbol) -> String } -> Integer

      a:     () ?{ (?Integer, ?String) [self: String] -> String } -> Integer
      b:     () { (*Symbol) -> String } -> Integer
      a | b: () { (?(Integer | Symbol), ?(String | Symbol), *Symbol) [self: top] -> String } -> Integer
      a & b: none
      a + b: () ?{ (?(Integer | Symbol), ?(String | Symbol), *Symbol) [self: String] -> String } -> Integer

    OUTPUT
  end

  # The specification of the method types rejects the unions and the intersections that Steep 2.2.0 gives where they are
  # not the least type above both, and the greatest below both, and an `a + b` that is another type
  def test_steep_method_types_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("steep_method_types", "src/steep/method_type.parfeb", STEEP_CHANGES)
    assert_equal(STEEP_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end

  # The specification of the account rejects the bodies that do something else
  def test_ledger_rejects_the_changes_of_the_bodies
    errors = errors_of_changed_example("ledger", "src/ledger/account.parfeb", LEDGER_CHANGES)
    assert_equal(LEDGER_CHANGES.to_h { |change| [change.name, change.error] }, errors)
  end
end
