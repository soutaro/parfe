# Ledger

An account that keeps its entries, with a specification that a reviewer reads in place of the code: `parfe check` proves the bodies against it, and rejects the bodies that do something else, which are listed below. `examples/shop` is about the state of an object, and this example is about the contents of collections: the entries of the account, and the lines of its statement.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/ledger/entry.parfe` | a reviewer and the checker | `Entry`, `Overdraft`, the type `amount`, and the measures `signed_sum` and `line` |
| `spec/ledger/account.parfe` | a reviewer and the checker | the model of `Account`, its invariant and constraint, and the contracts of its public methods, over the model only |
| `src/ledger/account.parfeb` | the checker only | the instance variables, the abstraction `model entries = @entries`, the cache invariant, and the bodies |
| `src/main.parfeb` | the checker only | the program: top-level code has no specification |

What the specification says, and what proves it:

- The model `entries :: seq⟨Entry⟩` is the history of the account, which the implementation keeps in an array: `model entries = @entries`. `deposit` ensures `entries′ = entries + [Entry(:deposit, amount, memo)]`, with the value of the `data` written with its fields, which the contract of `Array#<<` proves.
- `measure signed_sum` is a `Σ` over the entries, and `pure def balance → Integer ≜ signed_sum(entries)` says what the balance is. The implementation keeps it in `@balance`, with `invariant @balance = signed_sum(entries)`, and has no lemma for what an entry adds to the sum: the checker writes what `Σ` is of `entries + [entry]`, the sequence after `<<`.
- `invariant signed_sum(entries) ≥ 0` and `constraint entries ⊑ entries′`: the balance is never negative, and the history only grows, in every method.
- `raises Overdraft when amount > balance` of `withdraw`: it raises with the condition and only with it, and where it raises it has changed nothing.
- `pure def recent(count :: Integer where count ≥ 0) → fresh Array⟨Entry⟩ ≜ entries.last(count)`: the refinement of a parameter where it is declared, and the formula of a method that returns an `Array`, the sequence of its elements, which the contract of `Array#last` proves.
- The three postconditions of `largest_deposit` are proved of `@entries.select { |entry| entry.kind == :deposit }.max_by { |entry| entry.amount }` with the contracts of `select` and `max_by` in the prelude, which call their blocks, as `ensures ∀ x ∈ result->elements. blk(x)`: a call reads the two blocks as the formulas `entry.kind = :deposit` and `entry.amount`.
- `measure line` says how an entry is printed, as a `text`, and `statement` ensures `[text->text | text ∈ result->elements] = [line(entry) | entry ∈ entries]`, a comprehension on each side. It is proved of `@entries.map` with the contract of `map` in the prelude, `ensures ∀ i ∈ 0...size. result->elements[i] = blk(elements[i])`. The block gives a new string for each entry, so what a call knows of `result->elements[i]` is its text: the text of `sign`, which is `"+"` or `"-"` by the kind, the digits of `entry.amount`, a space, and the text of `entry.memo`, which is `line(entry)`.

`parfe review examples/ledger/parfe.yml` prints what a reviewer reads: the two specifications; what their proofs trust, the methods of the prelude that the bodies call, with their contracts, as `ensures elements′ = elements + [element]` of `Array#<<`; the public methods that say nothing of what they return or change, of which the example has none; and `src/main.parfeb`, whose code has no specification.

```bash
bundle exec exe/parfe check examples/ledger/parfe.yml
bundle exec exe/parfe review examples/ledger/parfe.yml
bundle exec exe/parfe build examples/ledger/parfe.yml
ruby examples/ledger/build/loader.rb
```

## Changes of the bodies

Each row is one change of `account.parfeb`, a body that a reviewer of the code would have to catch. `parfe check` rejects each of them, and "Rejected by" is the clause of the first error that it reports. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `deposit` adds the amount twice | the invariant `@balance = signed_sum(entries)` |
| `deposit` records no entry | `ensures entries′ = entries + [Entry(:deposit, amount, memo)]` |
| `deposit` records a withdrawal | the same postcondition |
| `deposit` drops the memo | the same postcondition |
| `deposit` replaces the last entry | the same postcondition; `constraint entries ⊑ entries′` does not hold either |
| `deposit` inserts at the front | the same postcondition; `constraint entries ⊑ entries′` does not hold either |
| `withdraw` allows an overdraft | `raises Overdraft when amount > balance`: it returns with the condition |
| `withdraw` raises after recording | `raises Overdraft when amount > balance`: it has changed the entries where it raises |
| `withdraw` records the wrong amount | `ensures entries′ = entries + [Entry(:withdrawal, amount, memo)]` |
| `withdraw` subtracts too little | the invariant `@balance = signed_sum(entries)` |
| `recent` returns the first entries | the formula `entries.last(count)` |
| `recent` returns one entry too few | the formula `entries.last(count)` |
| `recent` returns the newest first | the formula `entries.last(count)` |
| `largest_deposit` takes withdrawals | `ensures result = nil ⇔ ¬(∃ entry ∈ entries. entry.kind = :deposit)`; the two other postconditions do not hold either |
| `largest_deposit` takes the smallest | `ensures result ≠ nil ⇒ ∀ entry ∈ entries. entry.kind = :deposit ⇒ entry.amount ≤ result.amount` |
| `largest_deposit` takes the first | the same postcondition |
| `statement` drops an entry | `ensures [text->text \| text ∈ result->elements] = [line(entry) \| entry ∈ entries]` |
| `statement` swaps the signs | the same postcondition |
| `statement` prints the memo before the amount | the same postcondition |
| `statement` prints no space | the same postcondition |
| `statement` prints the line of the first entry for each entry | the same postcondition |

The two changes of `@balance` are rejected by the invariant of the implementation, which a reviewer does not read. The specification rejects them without it: with the invariant taken out too, `balance` is not proved to return `signed_sum(entries)`.

The first 18 rows are the changes of `goals/ledger`, where this program was written before Parfe proved it, to measure what was missing.
