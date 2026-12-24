# CSV

Comma-separated values: a table, rows of texts, is written as one text and read back. `parfe check` proves that `encode` writes the text that the specification says, that `decode` returns the table that a text is read as, or raises `Malformed` where it is not one, and, by the lemma `round_trip`, that a table that is written is read back as it was: whatever commas, quotes, newlines, and carriage returns its fields have, and whatever rows and fields are empty.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/csv.parfe` | a reviewer and the checker | how a table is written, `written`, how a text is read, `read`, the lemma `round_trip` of both, and the contracts of `encode` and `decode` |
| `src/csv.parfeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which prints what is wrong with a text, and a table that is written and read back |

What the specification says:

- `written(rows)` is each row in a line, `fields(row)`, the fields with a comma between two, and `field(t)` is the text as it is where it is `plain`, or in quotes with each quote written twice, `doubled`. A field without characters is written `""`, and a row without fields as an empty line, so `[""]` and `[]` are different lines. The measures take the last character, field, or row, and say what is before it by themselves.
- `read(t)` is the table that `t` is read as, or nil. A `Reader` is what is read after some characters: the rows, the fields of the row that it is in, the characters of the field, and the `place` that it is in, as the state of a state machine. `step(r, c)` is the reader after one more character, or nil where no table has the character there, `after(t)` the reader after the characters of `t`, and `whole` the table where the text ends.
- `read` takes more than `written` writes, as RFC 4180 has it: lines that end with a carriage return and a newline, quotes around any field, and a last line without a newline.
- `round_trip` says that `read(written(rows)) = rows` of any table. It is a lemma, as it says something of the two methods together: with the contracts of `encode` and `decode`, `main.parfeb` proves that what it decodes is the table that it encoded.
- `table(rows)` and `texts(fields)` are the texts of the strings of the rows, as a string of Ruby is an object, and the specification is of their characters.

What proves it:

- `read_written` is by induction on the rows, `read_fields` on the fields of a row, and `read_plain` and `read_doubled` on the characters of a field: the reader after some text that is before a field, `at`, is after the field, `past`, when it has read what `field` writes. `after_snoc` gives the reader after one more character by `step`.
- The loops of `encode`, `line`, and `quoted` add to a string, and say that it is `written`, `fields`, or `doubled` of the first `i` elements, so the measures that take the last element follow `<<`.
- `decode` says that its arrays, its string, and its `place` are the reader after the first `i` characters, `reads`. Each branch says where `step` puts the reader before it changes them. Where it raises, `refused` says that the text is not of a table, as the reader stays nil to its end, by `stuck`.

What it cannot say, or says in another way:

- `==` says whether two strings have the same text where they are of one encoding, and a character of the source is of the encoding of the source, which the literal `","` is not known to be of, so `c == ","` gives no fact where it is false. `same?` asks `include?` instead, whose contract says whether a string of the size of another is that text.
- A comprehension does not have another in its term, so the texts of the fields of each row, `[[field->text | field ∈ row->elements] | row ∈ rows]`, are the measures `texts` and `table`.
- `decode` is one method: it is `pure` and returns a new array, `fresh Array⟨row⟩`, which it could not where it gave its arrays to a method that changes them, as a `pure` method calls no such method, and an array that is given to one is not known to be new after it. A class that keeps the arrays, with a method for a character, would do: a `pure` method calls the methods that change an object that it creates.
- The contracts of `String` are of strings that are valid in their encoding, and so are those of `encode` and `decode`.

`encode` writes the same text as `CSV.generate_line` of the csv gem 3.3.7 for 40,000 random tables of up to 3 rows of up to 3 fields of up to 4 characters, of letters, commas, quotes, spaces, newlines, and carriage returns, and `decode` gives the tables back, of 20,000 tables of random bytes in UTF-8, EUC-JP, Shift_JIS, and binary strings too. For 100,000 random texts without carriage returns, `decode` returns what `CSV.parse(text, row_sep: "\n")` does, and raises where it does, but that a field without quotes and characters is nil there. With carriage returns they differ: the gem reads one newline of its `row_sep`, which it takes from the first line where it is not given, and without `row_sep: "\n"` it does not read back what it writes of some tables whose fields have carriage returns.

```bash
bundle exec exe/parfe check examples/csv/parfe.yml
bundle exec exe/parfe build examples/csv/parfe.yml
ruby examples/csv/build/loader.rb
```

## Changes of the bodies

Each row is one change of `csv.parfeb`, and "Rejected by" is the clause of the first error that `parfe check` reports. `test/examples_test.rb` checks the rows of `encode`. Z3 finds values that show the error of those, and of an empty line in `decode`. It does not decide the others of `decode`, which `parfe check` rejects, as what is not proved is an error, after a minute or two.

| Change | Rejected by |
| --- | --- |
| `quoted` writes a quote once | the loop invariant `out->text = doubled(cell->text.first(i))` of `quoted` |
| `quoted` writes nothing of an empty field | `ensures result->text = field(cell->text)` of `quoted` |
| `mark` takes a carriage return for another character | `ensures result = :return ⇔ c->text = "\r"` of `mark` |
| `line` writes a comma before the first field too | the loop invariant `out->text = fields(texts(row->elements.first(i)))` of `line` |
| `encode` leaves out the last newline | the loop invariant `out->text = written(table(rows->elements.first(i)))` of `encode` |
| `decode` leaves out the quote that two quotes are | `assert reads(source->text, i + 1, rows->elements, cells->elements, part->text, :quoted)` |
| `decode` reads a quote in a field without quotes | the same `assert` |
| `decode` reads an empty line as an empty field | `assert ended(reading(rows->elements, cells->elements, part->text, place)) = texts(cells->elements) + [part->text]` |
| `decode` keeps the fields of the line before | `assert reads(source->text, i + 1, rows->elements, cells->elements, part->text, :start)` |
| `decode` leaves out a last line without a newline | `ensures table(result->elements) = read(source->text)` of `decode` |
| `decode` reads a quoted field without its end | `raises Malformed when read(source->text) = nil` of `decode` |
