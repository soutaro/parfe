# Diff

The difference of two texts, as `diff` and Git write it: `diff` writes edits, each a line that is kept, deleted, or inserted, that make the lines `b` of the lines `a` and that delete and insert the fewest lines, and `patch` applies edits to lines. The specification says what edits do and what the fewest are, and not how to find them: the body finds them by the algorithm of Myers (*An O(ND) Difference Algorithm and Its Variations*, 1986), which the specification does not name. `parfe check` proves that the body does what the specification says.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/diff.parfe` | a reviewer and the checker | `Keep`, `Delete`, `Insert`, `patched`, `changes`, `distance`, the lemma `fewest`, and the contracts of `diff` and `patch` |
| `src/diff.parfeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which prints the difference of two texts, or of two files that it is given, and the text that the edits make of the first |

What the specification says:

- Lines are strings, and what is said of them is of their texts, `texts(a->elements)`.
- `patched(edits, a)`, a `least function`, is what edits make of the texts `a`: `Keep` and `Delete` take the next line of `a`, which is theirs, and `Insert` takes none. It is nil where a line of an edit is not the next one of `a`, and where the edits leave out a line of `a`.
- `changes(edits)` is the number of the lines that edits delete or insert.
- `distance(a, b, i, j)` is the fewest lines to delete and insert to make the lines of `b` from `j` of the lines of `a` from `i`: two lines that are the same are kept, and otherwise one of them is deleted or inserted, the one that leaves fewer. The lemma `fewest` says that it is: no edits that make `b` of `a` change fewer lines than `distance(a, b, 0, 0)`.
- `diff` returns edits with `patched(result->elements, texts(a->elements)) = texts(b->elements)` and `changes(result->elements) = distance(texts(a->elements), texts(b->elements), 0, 0)`. It does not say which edits, where more than one are the fewest.
- `patch` returns what the edits make, `texts(result->elements) = patched(edits->elements, texts(a->elements))`, which is not nil, so it raises `Conflict` where the edits are not of the lines, and it raises it only there.
- `diff` and `patch` raise `MixedEncodings` only where a line of the one and a line of the other are of two encodings. Ruby does not say of two such strings whether their texts are the same: `"é"` of UTF-8 is not `==` that of ISO-8859-1.

How the body finds the edits:

- `i - j` is the same on a diagonal, along which lines are kept. `distance` does not grow along a diagonal, by the lemma `diagonal`, so for each number `d` of changes, a diagonal has a first `i` from which `d` changes are enough: `first_at`. `front` is the array of the firsts of every diagonal.
- `search` computes the front of 0 changes, of 1, and so on, until one is enough for all the lines. `advance_at` computes the first of a diagonal for `d + 1` changes from those of `d` changes of the diagonal and of the two next to it, and `back` goes back from it while the lines are the same.
- `diff` first reads the encodings of the lines, and then goes through both from the first line, in `shortest`. It keeps a line where the two are the same, and elsewhere `delete?` reads in the front of one change fewer whether that is enough after the line of `a` is deleted.
- So `d` is no more than the number of changes, and `diff` of 1,500 lines with 4 changes computes the fronts of 0 to 4. A front here has every diagonal, and not only those that `d` changes can reach, as Myers's does, so the time is of `(n + m) × d`.

What proves it:

- `fewest` is `fewest_prefix`, by induction on the derivations of `patched`: `near` says that a line more changes `distance` by 1 at most, so an edit that deletes or inserts a line makes what is left 1 smaller at most, and one that keeps a line does not change it.
- `advanced` says that no `i` before that of `advance_at` is enough: the lines there are not the same, and `d` changes are not enough after either is deleted or inserted, by the fronts of `d` changes.
- `are_firsts` and `are_fronts` say what holds of every element of an array by calling themselves, and not by `∀`: with `∀ c ∈ 0...xs.size. first_at(…)` in `∀ d ∈ 0...fronts.size. …`, a query has `first_at`, and the terms of its calls of `distance`, for each pair of the indexes that it is written with, which made queries of 14 MB that Z3 did not answer. `firsts_at` and `first_of` give what they say of one element, and `firsts_snoc` and `fronts_snoc` keep them where an element is added.
- `same?` compares two lines with `==`, which the prelude says is whether their texts are the same where they are of one encoding, `coding`. The methods that call it say so of all the lines by `coded`.
- `words` is `texts`, which calls itself as `are_firsts` does: a proof has the elements of a comprehension at every index that it is written with, and those of `words` where `word_at` gives one. So the contracts of the private methods are of `words`, and `diff` and `patch` turn them into `texts` by the lemma `words_texts`. That made the query of `delete?` a third of its size.
- `patch` raises `Conflict` only where `patched` is nil, by `mismatched` and `unfinished`: `first_edits` says that where edits are of the lines, the first of them are of the first lines, as many as `taken` counts.

On 3,000 pairs of random texts of up to 20 lines of 1 to 5 letters, of UTF-8 or of EUC-JP, `diff` changes as many lines as a table of the longest common subsequence says, and `patch` gives the second text back, and raises `Conflict` for the other texts.

The proofs assume that the bytes of a string are of its encoding, so `src/main.parfeb` checks the texts that it reads from files by `valid_encoding?`.

What the specification does not say as one would write it first:

- `raises Conflict when patched(…) = nil`, with which a caller knows that a call does not raise, is `raises Conflict ensures patched(…) = nil`. With `when`, its condition and that of `MixedEncodings` are read at each call of `patch`, and `∀ x ∈ a. ∀ y ∈ b. …` is written for each pair of the indexes there: the check of `src/main.parfeb`, which calls `patch` with the edits of `diff`, did not end within a minute.
- `diff` is of strings, and not of any `T`: `data` has type parameters, but a measure, a least function, and a lemma do not.
- A contract does not say `∀` of all edits, so "no edits change fewer lines" is not a postcondition of `diff`, but `distance` with the lemma `fewest`.

```bash
bundle exec exe/parfe check examples/diff/parfe.yml
bundle exec exe/parfe build examples/diff/parfe.yml
ruby examples/diff/build/loader.rb
```

## Changes of the bodies

Each row is one change of `diff.parfeb`, and "Rejected by" is the clause of the first error that `parfe check` reports. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `diff` stops at the end of `a` | `ensures patched(result->elements, words(a->elements)) = words(b->elements)` of `shortest` |
| `diff` does not keep the first line | `requires i < a.size ∧ j < b.size ⇒ words(a->elements)[i] ≠ words(b->elements)[j]` of `delete?` |
| `delete?` always deletes | `ensures result ⇒ i < a.size ∧ distance(words(a->elements), words(b->elements), i + 1, j) = left - 1` of `delete?` |
| `delete?` takes the insertion where both are of the fewest, which writes other edits | not rejected: they are of the fewest too |
| `search` stops a front later | the loop invariant `fronts.size ≤ distance(words(a->elements), words(b->elements), 0, 0)` of `search` |
| `advance_at` reads a diagonal that has no first | `requires first_at(a, b, d, k + 1, right) ∧ right ≤ a.size ∧ right - k - 1 ≤ b.size` of `from_delete` |
| `advance_at` leaves out the insertions of most diagonals | `requires -b.size < k ∧ left ≤ a.size ∧ left - k + 1 ≤ b.size ⇒ x ≤ left ∨ x = k` of `advanced` |
| `back` goes over lines that are not the same | the loop invariant `distance(words(a->elements), words(b->elements), i, i - k) = distance(words(a->elements), words(b->elements), x, x - k)` of `back` |
| `back` stops before the first line | `ensures 0 < result ∧ 0 < result - k ⇒ words(a->elements)[result - 1] ≠ words(b->elements)[result - k - 1]` of `back` |
| `diff` does not compare the encodings | `requires prepared(a->elements, b->elements)` of `shortest` |
| `patch` does not compare the encodings of the lines but the first | `ensures result ⇔ i < a.size ∧ words(a->elements)[i] = edits->elements[j].line->text` of `next?` |
| `patch` does not compare the lines | `ensures result ⇔ i < a.size ∧ words(a->elements)[i] = edits->elements[j].line->text` of `next?` |
| `patch` keeps the lines that are deleted | the loop invariant `patched(edits->elements.first(j), words(a->elements).first(i)) = words(lines->elements)` of `applied_to` |
| `patch` returns where no edit is of the last lines | `ensures words(result->elements) = patched(edits->elements, words(a->elements))` of `applied_to` |
