# LZ77

LZ77 with optimal parsing, the example `example/lz77` of [rust-djinn](https://github.com/shenniger/rust-djinn), which translates `lz77.spec` of the Djinnlang paper: bytes are written as tokens, each a byte as it is or a copy of bytes before it, as DEFLATE has them, and `compress` writes the fewest tokens that decode to its bytes. `roupe check` proves that the tokens that `compress` writes are those that `parse` says, which decode to its bytes, and that no tokens that decode to them are fewer, and that `decompress` writes the bytes that tokens decode to.

| File | Read by | What it has |
| --- | --- | --- |
| `src/lz77.roupe` | a reviewer and the checker | `Literal`, `Copy`, `copied`, `decoded`, `shortest`, the lemma `fewest`, the contracts of `compress` and `decompress`, `rest`, which counts the fewest tokens, and `parse`, the tokens that `compress` writes |
| `src/lz77.roupeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `src/main.roupeb` | the checker only | the program, which compresses a text, and prints the tokens and the text that they decode to |

What the specification says:

- `Literal(byte)` is a byte as it is, and `Copy(distance, length)` the `length` bytes that begin `distance` bytes back, which can be bytes that the copy writes itself: a copy of distance 1 repeats the last byte. The invariants of the `data` say what DEFLATE says: a copy reaches 32,768 bytes back at most, and copies 3 to 258 bytes. `length` of a `Literal` is 1, so `token.length` is the number of bytes that any token writes.
- `copied(s, d, l)` is `s` with `l` more bytes, each the one `d` bytes before it, and `decoded(tokens)`, a `least function`, the bytes that tokens decode to: nothing of no tokens, the byte of a `Literal` after what the tokens before it decode to, and what a `Copy` writes after them, where it does not reach before the first byte. It is nil of the tokens with a copy that does. A reviewer reads these to know the format.
- `compress` ensures `result.elements = parse(bytes.elements, 0)`: it writes the tokens of an algorithm that the specification says, which follows. It ensures `decoded(result.elements) = bytes.elements` and `result.size = shortest(bytes.elements)` too, and the lemma `fewest` says that tokens that decode to `s` are `shortest(s)` or more: so the tokens decode to the bytes, and no tokens that decode to them are fewer.
- `decompress` takes tokens that decode to bytes, `decoded(tokens.elements) ≠ nil`, which those of `compress` do, and returns the bytes.
- `rest(s, i)` is the fewest tokens of the bytes of `s` from `i`, after tokens that decode to the bytes before `i`, into which a copy can reach: djinn's `mincost`, of the positions from the first byte, and `shortest(s)` is `rest(s, 0)`. `rest_from(s, i, l)` is the same where the first of them is a `Copy` of `l` bytes or fewer or a `Literal`, the smallest of 1 more than the fewest of the bytes after each token that can be the first, and `copyable(s, i, l, d)` says that a copy of `l` bytes can be the first, at a distance of `d` or more, where the bytes `repeats`.
- `parse(s, i)` is the tokens of the bytes of `s` from `i` that `compress` writes: the first is the longest copy that is followed by the fewest tokens of the bytes after it, `rest(s, i + l) + 1 = rest(s, i)`, at the `nearest` distance, or the byte where no copy is, and the others are those of the bytes after it. `parse_from(s, i, l)` is the same where the copy is of `l` bytes or fewer, as `rest_from` is.

How it differs from djinn:

- djinn's `besttoken` says which of the fewest tokens `compress` writes: at each position the longest token, and of copies as long, the nearest. `parse` says the same, and on 400 random texts of up to 60 bytes of 1 to 4 letters `compress` writes the same tokens as djinn's solution, written in Ruby.
- djinn's `compress` ensures `ts.len() == mincost(s.len(), s)`, and a reviewer reads in `mincost` that it is the fewest. Here the lemma `fewest` proves it of `rest`.
- `decompress` is added: djinn has `decode` as a relation of the specification only.
- The bytes are an `Array⟨Integer⟩` of integers from 0 to 255, as `String#bytes` returns them.
- djinn's `encoded`, the number of bytes of tokens, is `decoded(tokens).size`, and `toklen` is `token.length`.

What proves it:

- `decompress` writes the bytes of each token after those of the tokens before it, which `decoded_first` says decode, by induction on the derivations of `decoded`, and the loop of a copy follows the term of `copied`.
- `fewest_rests` computes `rest(s, i)` for each `i`, from the last byte, with `fewest_at`, which takes the smallest of the numbers of the tokens that each first token is followed by, of those that `find` and `same?` say can be copied, and of a `Literal`. `compress` writes the token that `pick` takes at each position from the first, which follows `parse_from` with those numbers: `parse` says the tokens after it, `decoded_step` what the tokens decode to after it, with `copied_first`, and `rest` how many tokens are left.
- `fewest` is `fewest_prefix`, by induction on the derivations of `decoded`: tokens that decode to bytes that `s` begins with, with the fewest tokens of the rest of `s`, are `rest(s, 0)` or more. The last token is one that can be the first of the bytes after the tokens before it, which `copied_prefix` and `copyable_at` say of a copy, so the fewest tokens from there are 1 more than those after it, or fewer: `literal_step` and `copy_step`.
- `rest`, `repeats`, and `copyable` call themselves, and their terms have no quantifier: a query has their terms of the calls that it is written with, and of the calls in those terms, without the elements that a quantifier is written for, which made the queries of the loops too large for Z3 where `repeats` was written with `∀`. `repeats` takes the end of the bytes and not their number: a query has the terms of a call whose `decreases` is numbers to its end, which `repeats(s, i, 1, 258)` of `copyable(s, i, 258, 1)` would be.

`compress` tries each length of a copy at each position, and each distance, so it takes a long time of a long text: it is written to be read, as djinn's is.

The rules were compared with a computation of the fewest tokens of each prefix, from the first byte, on 300 random texts of up to 60 bytes of 1 to 4 letters: the numbers of the tokens that `compress` writes are the same, and `decompress` gives the texts back.

```bash
bundle exec exe/roupe check examples/lz77/roupe.yml
bundle exec exe/roupe build examples/lz77/roupe.yml
ruby examples/lz77/build/loader.rb
```

## Changes of the bodies

Each row is one change of `lz77.roupeb`, and "Rejected by" is the clause of the first error that `roupe check` reports. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `same?` compares the byte after the one it should | `ensures result ⇔ repeats(bytes.elements, i, distance, i + length)` of `same?` |
| `find` looks before the first byte | `requires 1 ≤ distance ≤ i ∧ 0 ≤ length ∧ i + length ≤ bytes.size` of `same?` |
| `fewest_at` takes the number of the last copy, whatever it is | the loop invariant `cost ≤ rest(bytes.elements, i + 1) + 1` of `fewest_at` |
| `fewest_rests` counts a token too few | `requires cost = rest(s, n - rests.size)` of `rests_snoc` |
| `pick` takes the longest copy, whatever tokens follow it | `ensures parse(bytes.elements, i) = [result] + parse(bytes.elements, i + result.length)` of `pick` |
| `pick` prefers a byte to a copy that is followed by as few tokens, which writes as few tokens | the loop invariant `parse_from(bytes.elements, i, length) = parse(bytes.elements, i)` of `pick` |
| `find` skips the nearest distance | the loop invariant `copyable(bytes.elements, i, length, 1) ⇔ copyable(bytes.elements, i, length, distance)` of `find` |
| `compress` counts a copy as one byte | the loop invariant `decoded(tokens.elements) = bytes.elements.first(position)` of `compress` |
| `decompress` copies from a byte nearer | the loop invariant `copied(bytes.elements, distance, left) = decoded(tokens.elements.first(i + 1))` of `decompress` |
| `decompress` copies a byte too few | `assert decoded(tokens.elements.first(i + 1)) = bytes.elements` |
