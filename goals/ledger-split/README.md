# Ledger, with the specification in its own files: a draft

`goals/ledger` rewritten with the specification and the implementation in separate files. The two kinds of files, the models, the measures that do not call themselves, the sequences, `∀` and `∃` over them, `Σ`, the methods with formulas, as `pure def balance → Integer ≜ signed_sum(entries)`, the values of `data` in formulas, as `Entry(:deposit, amount, memo)`, `raises … when`, `constraint` with `⊑`, the refinement of a parameter where it is declared, as `count :: Integer where count ≥ 0`, the formula of a method that returns an `Array`, the sequence of its elements, as `entries.last(count)` of `recent`, the contracts of the methods that take blocks, which call the block, as `ensures ∀ x ∈ result.elements. blk(x)` of `select`, the texts, the values of the specifications that the characters of a string are, as `"+"` and `entry.memo.text` of `measure line`, the comprehensions, as `[line(entry) | entry ∈ entries]` of `statement`, and the texts of the strings that a block writes, which a call of `map` knows, are in Roupe now: `roupe check` proves the whole goal, and reports no errors.

| File | Read by | What it has |
| --- | --- | --- |
| `src/ledger/entry.roupe` | a reviewer and the checker | `Entry`, `Overdraft`, the type `amount`, and the measures `signed_sum` and `line` |
| `src/ledger/account.roupe` | a reviewer and the checker | the model of `Account`, its invariant and constraint, and the contracts of its public methods, over the model only |
| `src/ledger/account.roupeb` | the checker only | the instance variables, the abstraction `model entries = @entries`, the cache invariant, and the bodies |
| `src/main.roupeb` | the checker only | the program, unchanged: top-level code has no specification |

`roupe review goals/ledger-split/roupe.yml` prints what a reviewer reads: the two specifications; what their proofs trust, the methods of the prelude that the bodies call, with their contracts, as `ensures elements′ = elements + [element]` of `Array#<<`; the public methods that say nothing of what they return or change, of which the goal has none; and `src/main.roupeb`, whose code has no specification.

The rules the draft follows:

- A reviewer reads the `.roupe` files, and only them. A `.roupeb` file is what only the checker reads, and it can hold nothing that is not proved: `trusted`, `axiom`, and `extern` are written only in `.roupe` files.
- Every class with methods has its specification in a `.roupe` file and its implementation in a `.roupeb` file, linked by the name of the constant, not by the path. A `.roupe` file has no bodies and no top-level code.
- A specification never reads an instance variable, and names only what `.roupe` files, `extern`, and the prelude declare.
- The implementation of a method in the specification writes the names of the parameters, not their types. It may add `ensures` for the proof, not `requires`. A public method that is not in the specification is an error.
- `pure def m(…) → T ≜ formula` in a specification is the contract `ensures result = formula`, and lets other formulas call `m`. Of a method that returns an `Array` it is `ensures result.elements = formula`, and a call of `m` in a formula is the sequence.

The three postconditions of `largest_deposit` are proved of `@entries.select { |entry| entry.kind == :deposit }.max_by { |entry| entry.amount }` with the contracts of `select` and `max_by` in the prelude, which read the two blocks as the formulas `entry.kind = :deposit` and `entry.amount`. The body with `:withdrawal`, with `min_by`, with `-entry.amount`, with `reject`, or without `select` is rejected.

The postcondition of `statement` is proved of `@entries.map` with the contract of `map` in the prelude, `ensures ∀ i ∈ 0...size. result.elements[i] = blk(elements[i])`. The block gives a new string for each entry, so what a call knows of `result.elements[i]` is its text: the text of `sign`, which is `"+"` or `"-"` by the kind, the digits of `entry.amount`, a space, and the text of `entry.memo`, which is `line(entry)`. The body with the signs swapped, with the memo before the amount, without the space, with `drop(1)` before `map`, or with the line of the first entry for each entry is rejected.

The implementation has no lemma for what an entry adds to `signed_sum`: the checker writes what `Σ` is of `entries + [entry]`, the sequence after `<<`, so `deposit` and `withdraw` keep `@balance = signed_sum(entries)` without one.

Compared with `goals/ledger`, the specification now says how a line of `statement` is printed (`measure line`): its body is no longer read, so the change that swaps the signs is rejected by the specification, and all 18 changes of the bodies in `goals/ledger/README.md` are rejected.
