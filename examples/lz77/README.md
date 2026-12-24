# LZ77

LZ77 with optimal parsing, the example `example/lz77` of [rust-djinn](https://github.com/shenniger/rust-djinn), which translates `lz77.spec` of the Djinnlang paper: bytes are written as tokens, each a byte as it is or a copy of bytes before it, as DEFLATE has them, and `compress` writes the fewest tokens that decode to its bytes. `parfe check` proves that `compress` writes the tokens of `parse`, an algorithm that the specification says, that those decode to the bytes and that no tokens that decode to them are fewer, and that `decompress` writes the bytes that tokens decode to.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/lz77.parfe` | a reviewer and the checker | `Literal`, `Copy`, `copied`, `decoded`, `parse`, the lemmas `parsed` and `fewest` of it, and the contracts of `compress` and `decompress` |
| `src/lz77.parfeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which compresses a text, and prints the tokens and the text that they decode to |

What the specification says:

- `Literal(byte)` is a byte as it is, and `Copy(distance, length)` the `length` bytes that begin `distance` bytes back, which can be bytes that the copy writes itself: a copy of distance 1 repeats the last byte. The invariants of the `data` say what DEFLATE says: a copy reaches 32,768 bytes back at most, and copies 3 to 258 bytes. `length` of a `Literal` is 1, so `token.length` is the number of bytes that any token writes.
- `copied(s, d, l)` is `s` with `l` more bytes, each the one `d` bytes before it, and `decoded(tokens)`, a `least function`, the bytes that tokens decode to: nothing of no tokens, the byte of a `Literal` after what the tokens before it decode to, and what a `Copy` writes after them, where it does not reach before the first byte. It is nil of the tokens with a copy that does. A reviewer reads these to know the format.
- `parse(s, i)` is the tokens of the bytes of `s` from `i`, after tokens that decode to the bytes before `i`, into which a copy can reach. `parse_from(s, i, l)` is the same where the first token is a `Copy` of `l` bytes or fewer, or a `Literal`: of a `Copy` of `l` bytes, which `copyable(s, i, l, 1)` says can be the first, as the bytes `repeats` those at a distance, at the `nearest` of the distances, and the tokens of `parse` of the bytes after it, where they are as few as those of `parse_from(s, i, l - 1)` or fewer, and those otherwise. So the first is a token after which the fewest tokens follow, the longest copy of them, and a `Literal` where no copy is one of them, as djinn's `besttoken` takes it.
- The lemma `parsed` says that the tokens of `parse(s, 0)` decode to `s`, and the lemma `fewest` that no tokens that decode to `s` are fewer.
- `compress` ensures `result->elements = parse(bytes->elements, 0)`: it writes the tokens of `parse`, which the lemmas say are the fewest that decode to the bytes.
- `decompress` takes tokens that decode to bytes, `decoded(tokens->elements) ≠ nil`, which those of `compress` do, by `parsed`, and returns the bytes.

How it differs from djinn:

- djinn counts the fewest tokens of the bytes from each position with `mincost`, and `besttoken` takes the first token by them. `parse` compares the numbers of its own tokens instead, so the specification has no `mincost`, and on 400 random texts of up to 60 bytes of 1 to 4 letters `compress` writes the same tokens as djinn's solution, written in Ruby.
- djinn's `compress` ensures `ts.len() == mincost(s.len(), s)`, and a reviewer reads in `mincost` that it is the fewest. Here the lemma `fewest` proves it of `parse`.
- `decompress` is added: djinn has `decode` as a relation of the specification only.
- The bytes are an `Array⟨Integer⟩` of integers from 0 to 255, as `String#bytes` returns them.
- djinn's `encoded`, the number of bytes of tokens, is `decoded(tokens).size`, and `toklen` is `token.length`.

What proves it:

- `decompress` writes the bytes of each token after those of the tokens before it, which `decoded_first` says decode, by induction on the derivations of `decoded`, and the loop of a copy follows the term of `copied`.
- `compress` writes the token that `pick` takes at each position from the first, which follows `parse_from` from the copies of 3 bytes up, with the numbers of the tokens of `parse` of the bytes after each position, which `parse_sizes` computes with `pick`, from the last byte, and the copies that `find` and `same?` say can be the first.
- `parsed` is `decoded_parse`, by induction on the bytes left: the first token of `parse` fits after tokens that decode to the bytes before it, by `parse_from_step` and `nearest_repeats`, and `decoded_step` says what the tokens decode to after it, with `copied_first`.
- `fewest` is `fewest_prefix`, by induction on the derivations of `decoded`: tokens that decode to bytes that `s` begins with, with the tokens of `parse` of the rest of `s`, are as many as those of `parse(s, 0)` or more. The last token is one that can be the first of the bytes after the tokens before it, which `copied_prefix` and `copyable_at` say of a copy, so `parse` writes 1 more token than it does of the bytes after it, or fewer: `literal_step` and `copy_step`.
- `parse`, `repeats`, and `copyable` call themselves, and their terms have no quantifier: a query has their terms of the calls that it is written with, and of the calls in those terms, without the elements that a quantifier is written for, which made the queries of the loops too large for Z3 where `repeats` was written with `∀`. `repeats` takes the end of the bytes and not their number: a query has the terms of a call whose `decreases` is numbers to its end, which `repeats(s, i, 1, 258)` of `copyable(s, i, 258, 1)` would be.

`compress` tries each length of a copy at each position, and each distance, so it takes a long time of a long text: it is written to be read, as djinn's is.

`parse` was compared with a computation of the fewest tokens of each prefix, from the first byte, on 300 random texts of up to 60 bytes of 1 to 4 letters: the numbers of the tokens that `compress` writes are the same, and `decompress` gives the texts back.

```bash
bundle exec exe/parfe check examples/lz77/parfe.yml
bundle exec exe/parfe build examples/lz77/parfe.yml
ruby examples/lz77/build/loader.rb
```

## Changes of the bodies

Each row is one change of `lz77.parfeb`, and "Rejected by" is the clause of the first error that `parfe check` reports. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `same?` compares the byte after the one it should | `ensures result ⇔ repeats(bytes->elements, i, distance, i + length)` of `same?` |
| `find` looks before the first byte | `requires 1 ≤ distance ≤ i ∧ 0 ≤ length ∧ i + length ≤ bytes.size` of `same?` |
| `parse_sizes` counts a token too few | the precondition `size = parse(s, n - sizes.size).size` of the lemma `sizes_snoc` |
| `pick` takes a copy that one more token follows | the loop invariant `leads(bytes->elements, i, choice, length - 1)` of `pick` |
| `pick` keeps the shorter of two first tokens that as few tokens follow, which writes as few tokens | the same loop invariant |
| `find` skips the nearest distance | the loop invariant `copyable(bytes->elements, i, length, 1) ⇔ copyable(bytes->elements, i, length, distance)` of `find` |
| `compress` counts a copy as one byte | the loop invariant `tokens->elements + parse(bytes->elements, position) = parse(bytes->elements, 0)` of `compress` |
| `decompress` copies from a byte nearer | the loop invariant `copied(bytes->elements, distance, left) = decoded(tokens->elements.first(i + 1))` of `decompress` |
| `decompress` copies a byte too few | `assert decoded(tokens->elements.first(i + 1)) = bytes->elements` |
