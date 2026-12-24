# LRU cache

A cache of strings by symbols that has at most `capacity` keys, those that were used last. `read`, `write`, and `fetch` use a key, and a write to a full cache takes the key out that was used least recently. `shrink` takes such keys out until a number of them are left, and gives each to its block.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/lru.parfe` | a reviewer and the checker | `Cache` with its models, its invariants, and the contracts of its methods, the measures that they use, and the lemma `recently_used` |
| `src/lru.parfeb` | the checker only | the bodies, and the lemmas that their proofs use |
| `src/main.parfeb` | the checker only | the program, with what the proofs know of a cache after some calls, also after a block that raises |

What the specification says:

- The state is `keys`, a sequence whose last is the key that was used last, `values`, the map of the values, and `capacity`.
- `invariant keys.size ≤ capacity`: the cache never has more keys than its capacity, and neither while a block of `fetch` or `shrink` runs. `invariant distinct(keys) ∧ members(keys) = values.keys`: each key that has a value has one place in the order, and the others have none.
- `used(keys, key)`, which is `keys - {key} + [key]`, is the order after a use of `key`: the key is the last, and the others keep their order. The three methods say what they do by it: `keys′ = used(keys, key).last(capacity)`.
- `lemma recently_used` says what these contracts come to: after any uses, the cache has the last `capacity` of all the keys that were ever used, in the order of the last use of each. A cache that takes another key out, as the one that was written first, has no such lemma.
- `blk keeps self`: the block of `fetch` and of `shrink` does not change the cache, so a call says what the cache is after it.
- `blk leaves ensures`: what the cache is where the block leaves the call before it returns, by an exception, `break`, or `return`. That of `fetch` leaves the cache as it was, `keys′ = keys ∧ values′ = values`. That of `shrink` leaves it with fewer keys than before, but at least `count`, and with their values, and does not say which ones or their order. So the `rescue` of a caller knows the cache.

What proves it:

- The cache has one instance variable for its keys and values, a `Hash`, which keeps its keys in the order in which they were added. `model values = @values` is its entries, and `model keys = @values->keys` its keys in that order. A use takes the key out and adds it again, by `delete` and `[]=`, and `shift` takes the first key out, each in constant time. The contracts of `Hash` in the prelude say what they do to both models.
- `members` and `distinct` are measures that go through the sequence, and not `∀ k ∈ keys` with `∃` or indexes, which Z3 does not decide here. So the bodies use lemmas of the parts of a sequence: `cons` of the first key, which `evict` takes out, `snoc` of the last, which `put` adds, and `members_without`, `distinct_without`, and `without_size` of the keys without one of them.
- `recent` is one step of `recently_used`: to forget the keys before the last `capacity` does not change what the next use leaves.
- `shrink` calls itself with its block, and does not loop, as an invariant of a loop cannot read `keys` as it was where the method began.

What the specification does not say, as Parfe cannot:

- What the block of `shrink` is given, and in which order. `blk takes keys` would say that each is one of the keys, but only of a method that calls its block by `yield` alone, and nothing says that the second is the value of the first, or that each key is given once. So the last two changes of the table below are accepted.
- That a caller knows the invariants. They hold after each call, but the proofs of the caller do not have them, so the methods that change the values say `(values′).keys = members(keys′)` again.
- That a method changes nothing else that the cache owns. `read` says `modifies keys`, which is of the hash that is `values` too, so `values′ = values` is written, and a caller of a method that is not `pure` knows nothing of what the cache owns but the postconditions.
- A block of `fetch` that uses the cache, as `cache.fetch(:a) { cache.fetch(:b) { … } }`, is rejected by `blk keeps self`.
- The type of any value. `V` of `Cache⟨V⟩` could be nil, which a map does not have, and no bound leaves nil out.
- That a use takes constant time. A body that keeps the order in an array, and looks for the key in it, is of the same contracts.

```bash
bundle exec exe/parfe check examples/lru_cache/parfe.yml
bundle exec exe/parfe build examples/lru_cache/parfe.yml
ruby examples/lru_cache/build/loader.rb
```

## Changes of the bodies

Each row is one change of `lru.parfeb`, and "Rejected by" is the clause of the first error that `parfe check` reports, or "accepted" of a change that the specification does not tell from the body. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `initialize` takes one key more | `ensures self->capacity′ = capacity ∧ keys′ = [] ∧ values′ = {}` of `initialize` |
| `read` does not use the key | `ensures keys′ = (if key ∈ values then used(keys, key) else keys)` of `read` |
| `write` does not use a key that is there | `ensures keys′ = used(keys, key).last(capacity)` of `write` |
| `write` leaves the value of a key that is there | `ensures (values′)[key] = value ∧ (values′).keys = members(keys′)` of `write` |
| `write` takes a key out one write late | `requires (keys - {key}).size < capacity` of `put` |
| `write` takes a key out of a cache that is not full | `requires keys.size > 0` of `evict` |
| `put` leaves the key at its place | `ensures keys′ = used(keys, key)` of `put` |
| `put` takes the first key out | `ensures keys′ = used(keys, key)` of `put` |
| `fetch` makes the value of a key that is there | `blk leaves ensures keys′ = keys ∧ values′ = values` of `fetch` |
| `fetch` does not keep the value | `ensures keys′ = used(keys, key).last(capacity)` of `fetch` |
| `shrink` leaves one key more | `ensures keys′ = keys.last(count)` of `shrink` |
| `fetch` takes a key out before it makes the value | `blk leaves ensures keys′ = keys ∧ values′ = values` of `fetch` |
| `shrink` gives the block a key that is still there | `blk leaves ensures count ≤ (keys′).size < keys.size` of `shrink` |
| `shrink` gives the block nothing | accepted |
| `shrink` gives the block another value | accepted |
