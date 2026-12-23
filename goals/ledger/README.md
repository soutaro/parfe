# Ledger: a goal

**This goal is met.** `examples/ledger` is this program with the specification in its own files: `parfe check` has no errors there, and all 18 changes of the bodies below are rejected, the last one too, as its specification says how a line is printed. What follows is the goal as it was written, with the syntax that was open then. The files of `spec/` are from before a class had a specification and an implementation in two files, so `parfe check` does not read them now.

An account that keeps its entries, written with the contracts that a reviewer would read instead of the code. The type checker does not prove them yet: `parfe check` reports 16 errors. This directory measures how far Parfe is from "review the specification, not the implementation" on code that is about the contents of collections, which `examples/shop` does not reach.

The goal is met when `parfe check` has no errors here and every change of the bodies below, except the last one, is rejected.

```bash
bundle exec exe/parfe check goals/ledger/parfe.yml   # 16 errors
bundle exec exe/parfe build goals/ledger/parfe.yml   # builds without checking
ruby goals/ledger/build/loader.rb
```

The specification of `Account` is 29 clauses and an invariant, for 15 lines of code. "The specification in layers" below sorts them into what a reviewer reads and what only the proof needs.

## What the checker cannot do yet

Each row is an error of `parfe check`, or a reason that the body cannot be proved once the formula is accepted.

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

Each row is one change of `account.parfe`. "Today" is `parfe check` on this example with the 16 failing clauses taken out, which is what can be written today. "Goal" is the clause that rejects it once the table above is done.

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

## The specification in layers

The contracts in `spec/` are flat: 29 clauses of the same weight, most of which only help the proof, as the size after `deposit` or a field of the new entry. A reviewer wants to read only what the account promises. The same specification falls into three layers.

1. **Read**: the model of the state, the invariants and constraints of the class, and what each public method does to the model. A reviewer reads this.
2. **Proved**: what links the representation to the model, lemmas, and the facts that follow from the model. The checker proves them, and a reviewer does not read them.
3. **Trusted**: the contracts of `extern` and the prelude that the proofs use, and anything `trusted`. A reviewer reads this too, or trusts that someone did.

The syntax below is a sketch, not Parfe: `model`, `measure` with a body, `Seq`, `Σ`, `constraint`, `⊑`, `raises … when`, and a `pure def` whose body is its specification are all open in the design.

### Read

```ruby
data Entry(kind :: :deposit | :withdrawal, amount :: { n :: Integer where n > 0 }, memo :: String)

measure signed_sum(es :: Seq⟨Entry⟩) → Integer =
  Σ e ∈ es. if e.kind = :deposit then e.amount else -e.amount

class Account
  model entries :: Seq⟨Entry⟩

  invariant  signed_sum(entries) ≥ 0     # the balance is never negative
  constraint entries ⊑ entries′          # the history only grows, in every method

  def initialize
    ensures entries′ = []
  pure def balance = signed_sum(entries)
  def deposit(amount, memo)
    ensures entries′ = entries + [Entry(:deposit, amount, memo)]
  def withdraw(amount, memo)
    raises  Overdraft when amount > balance   # and changes nothing
    ensures entries′ = entries + [Entry(:withdrawal, amount, memo)]
  pure def recent(count :: Integer where count ≥ 0) = entries.last(count)
  pure def largest_deposit → Entry?
    ensures result = nil ⇔ ¬(∃ e ∈ entries. e.kind = :deposit)
    ensures result ≠ nil ⇒ result ∈ entries ∧ result.kind = :deposit
    ensures result ≠ nil ⇒ ∀ e ∈ entries. e.kind = :deposit ⇒ e.amount ≤ result.amount
  pure def statement → Array⟨String⟩
    ensures result.size = entries.size      # the format of a line is read in the body
end
```

`recent` and `balance` have no contract apart from their bodies, written in the language of the specification: a contract would be as long as the body. A contract is worth writing where the code is not the simplest way to say it, as `largest_deposit`.

`constraint entries ⊑ entries′` follows from the contracts of the methods, so it adds nothing to the proof. It is the sentence a reviewer looks for, and it also holds a method added later.

### Proved

```ruby
model entries = @entries                         # the representation is the history itself
invariant @balance = signed_sum(entries)          # the cache of the balance
lemma signed_sum(es + [e]) = signed_sum(es) + (if e.kind = :deposit then e.amount else -e.amount)
```

The sizes, the elements before the new one, and the fields of the new one, which are 10 of the 29 clauses in `spec/`, follow from `entries′ = entries + [Entry(…)]`. `@balance ≥ 0` follows from the invariants. None of these needs a reviewer: if the abstraction `model entries = @entries` were wrong, a contract of a method that reads the model, as `balance` or `recent`, would not be proved. That holds as long as every public method that returns something is specified with the model, which `statement` is only in part.

### Trusted

The contracts of `Array#<<`, `Array#last(count)`, `select`, `max_by`, and `map` in the prelude, which say what these return in terms of `Seq`. None of them is written today.

### What a reviewer reads

| | Flat, in `spec/` | In layers |
| --- | --- | --- |
| What to read | 29 clauses and an invariant | 10 clauses, the model, a measure, and 2 bodies |
| Changes of the bodies that are rejected | 17 of 18 | 17 of 18 |
| Left to the reviewer | the format of a line of `statement` | the same |

Each change is rejected by a line of the read layer, or by the invariant of the cache, which protects `balance = signed_sum(entries)`: the changes of `deposit` and `withdraw` by their `entries′ = …` and the cache, the overdraft by `raises … when` and `signed_sum(entries) ≥ 0`, the changes of `recent` by its body, those of `largest_deposit` by its three clauses, and the dropped line of `statement` by its size.

The read layer is about as long as the 15 lines of code. Each line now says something about the whole account, and none says how the code does it, but on code this simple the implementation is nearly the specification. The layers pay where the code is not the simplest way to say what it does: a cache, an index, an incremental update, a search. A next goal should have that gap.
