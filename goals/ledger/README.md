# Ledger: a goal

An account that keeps its entries, written with the contracts that a reviewer would read instead of the code. The type checker does not prove them yet: `roupe check` reports 16 errors. This directory measures how far Roupe is from "review the specification, not the implementation" on code that is about the contents of collections, which `examples/shop` does not reach.

The goal is met when `roupe check` has no errors here and every change of the bodies below, except the last one, is rejected.

```bash
bundle exec exe/roupe check goals/ledger/roupe.yml   # 16 errors
bundle exec exe/roupe build goals/ledger/roupe.yml   # builds without checking
ruby goals/ledger/build/loader.rb
```

The specification of `Account` is 29 clauses and an invariant, for 15 lines of code. It is not cheaper to read than the code yet; see "Length of the specification" below.

## What the checker cannot do yet

Each row is an error of `roupe check`, or a reason that the body cannot be proved once the formula is accepted.

| Needed | Where | Today |
| --- | --- | --- |
| A measure: a function of the specification over the entries, with its declaration | `invariant @balance = signed_sum(@entries)` | The call is parsed and `is not supported in contracts yet`. `measure` is a reserved word, and its declaration does not parse. |
| An element of an array in a formula, `xs[i]`, before and after the method | `@entries[@entries.size].kind′ = :deposit` in `deposit` and `withdraw` | `is not supported in contracts yet` |
| `∀` and `∃` over the indices of an array | `∀ i ∈ 0...@entries.size. @entries[i]′ = @entries[i]`, and in `recent` and `largest_deposit` | `is not supported in contracts yet` |
| `if … then … else` as a value, not only as a formula | `result.size = (if count < @entries.size then count else @entries.size)` in `recent` | `is not supported in contracts yet` |
| The contents of the results of the core, with quantifiers | `Array#last(count)` in `recent`, which says nothing of its elements | Not reached: the formulas are not accepted. |
| Contracts of methods that take blocks | `select { … }.max_by { … }` in `largest_deposit`, and the size of `map` in `statement` | `max_by`, `select`, and `map` have no contracts, so `result.kind = :deposit` and `result.size = @entries.size` are not proved. A contract that relates the result to what the block returns cannot be written in the prelude today. |
| A lemma about the measure | `signed_sum(xs + [e]) = signed_sum(xs) ± e.amount`, which `deposit` and `withdraw` need for the invariant | Not reached. `lemma` does not parse. |

## Changes of the bodies

Each row is one change of `account.roupe`. "Today" is `roupe check` on this example with the 16 failing clauses taken out, which is what can be written today. "Goal" is the clause that rejects it once the table above is done.

| Change | Today | Goal |
| --- | --- | --- |
| `deposit` adds the amount twice | rejected | `@balance′ = @balance + amount` |
| `deposit` records no entry | rejected | `@entries.size′ = @entries.size + 1` |
| `deposit` records a withdrawal | passes | `@entries[@entries.size].kind′ = :deposit`, and the invariant |
| `deposit` drops the memo | passes | `@entries[@entries.size].memo′ = memo` |
| `deposit` replaces the last entry | rejected | `@entries.size′ = @entries.size + 1` |
| `deposit` inserts at the front | rejected, because `unshift` says nothing of the size | `∀ i ∈ 0...@entries.size. @entries[i]′ = @entries[i]` |
| `withdraw` allows an overdraft | rejected | the refinement of `@balance` |
| `withdraw` raises after recording | rejected | `raises Overdraft ensures …` |
| `withdraw` records the wrong amount | passes | `@entries[@entries.size].amount′ = amount`, and the invariant |
| `withdraw` subtracts too little | rejected | `@balance′ = @balance - amount` |
| `recent` returns the first entries | passes | `∀ i ∈ 0...result.size. result[i] = …` |
| `recent` returns one entry too few | passes | `result.size = …` |
| `recent` returns the newest first | passes | `∀ i ∈ 0...result.size. result[i] = …` |
| `largest_deposit` takes withdrawals | passes | `result ≠ nil ⇒ result.kind = :deposit` |
| `largest_deposit` takes the smallest | passes | `∀ i ∈ 0...@entries.size. … ≤ result.amount` |
| `largest_deposit` takes the first | passes | `∀ i ∈ 0...@entries.size. … ≤ result.amount` |
| `statement` drops an entry | passes | `result.size = @entries.size` |
| `statement` swaps the signs | passes | Passes. The format of the lines is not specified, and a reviewer reads these 4 lines. |

7 of 18 are rejected today, and 17 of 18 at the goal.

## Length of the specification

`deposit` and `withdraw` each spend 4 lines on the entries: the ones before stay, and the new one has these fields. A formula of sequences, `@entries′ = @entries + [Entry(kind: :deposit, amount: amount, memo: memo)]`, says the same in one line, and also rules out changes that the 4 lines miss. The same holds for `recent`, which is `result = @entries.last(count)` with a meaning of `last` in the specification. With values of sequences in formulas, the contracts here are about as long as the bodies, and they say what the code does without how.

The syntax of measures, lemmas, and sequences in formulas is a design decision that the design memo makes; the code above uses `signed_sum(@entries)` only as the call that the parser reads today.
