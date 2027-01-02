# Parfe

Parfe is a typed language that compiles to plain Ruby.
It is designed for code that AI agents write and humans review: types, refinement types, and contracts are written explicitly and verified with an SMT solver, so humans can read the specifications instead of the implementation.

Parfe is in early development. The language and the command change without notice before 1.0, and the checker has [known limitations](#known-limitations).

## Example

A calendar has bookings, and we look for the earliest time when the next `length` minutes are free. A human reads this, the specification:

```ruby
# spec/calendar.parfe
data Booking(start :: Integer, finish :: Integer)
  invariant start < finish
end

module Calendar
  # No booking overlaps the `length` minutes from `time`
  measure free(bookings :: seq⟨Booking⟩, time :: Integer, length :: Integer) → bool ≜
    ∀ b ∈ bookings. b.finish ≤ time ∨ time + length ≤ b.start

  # Each booking starts no later than those after it
  measure sorted(bookings :: seq⟨Booking⟩) → bool ≜
    ∀ i ∈ 0...bookings.size. ∀ j ∈ i...bookings.size. bookings[i].start ≤ bookings[j].start

  # The earliest free time from `from`
  def self.first_free(bookings :: view Array⟨Booking⟩, from :: Integer, length :: Integer) → Integer
    requires length > 0 ∧ sorted(bookings->elements)
    ensures  result ≥ from
    ensures  free(bookings->elements, result, length)
    ensures  ∀ time ∈ from...result. ¬free(bookings->elements, time, length)
end
```

The bookings are sorted by `start`, which a caller has to show. The three `ensures` say what the result is: it is not before `from`, no booking overlaps it, and no earlier time would do.

An agent writes the implementation. It goes through the bookings once, and does not look like the specification at all, so it takes some thought to see that it is right:

```ruby
# src/calendar.parfeb
module Calendar
  def self.first_free(bookings, from, length)
    var time = from
    var i = 0
    while i < bookings.size
      decreases bookings.size - i
      invariant 0 ≤ i ≤ bookings.size
      invariant time ≥ from
      invariant ∀ j ∈ 0...i. bookings->elements[j].finish ≤ time
      invariant ∀ t ∈ from...time. ¬free(bookings->elements, t, length)
      let booking = bookings.fetch(i)
      break if time + length <= booking.start
      time = booking.finish if booking.finish > time
      i += 1
    end
    time
  end
end
```

A human does not have to. `parfe check` proves that it does what the specification says, for every calendar and not only for those of some tests:

```console
$ parfe check
No errors
```

Now take `if booking.finish > time` away from the line that assigns `time`. The code still looks right. But with bookings from 9:00 to 12:00 and from 10:00 to 11:00, it says that an hour is free from 11:00, in the middle of the first one. A review can miss that, and so can the tests, if no booking in them is within another. `parfe check` does not:

```console
$ parfe check
src/calendar.parfeb:9:6: the loop invariant `time ≥ from` does not hold at the end of the loop, when time = 1164, from = 11473
src/calendar.parfeb:10:6: the loop invariant `∀ j ∈ 0...i. bookings->elements[j].finish ≤ time` does not hold at the end of the loop, when i = 3
2 errors
```

The agent writes the invariants of the loop too, which say why it is right. They are proved as well, so a human does not have to read them either.

`parfe build` writes plain Ruby, without the contracts:

```ruby
require_relative "build/loader"

bookings = [Booking.new(start: 540, finish: 720), Booking.new(start: 600, finish: 660)]
Calendar.first_free(bookings, 540, 60) # => 720
```

[`examples`](examples) has larger programs, as [an account](examples/ledger) with a list of 21 wrong bodies that `parfe check` rejects, and [a compressor](examples/lz77) that is proved to write the fewest tokens, and to give the bytes back.

## Installation

Parfe needs Ruby 4.1 or later, and [Z3](https://github.com/Z3Prover/z3), available as `z3` on `PATH`. Parfe is tested with Z3 5.3.3: another version can fail to prove what this one proves.

```sh
gem install parfe
```

The PyPI package `z3-solver` ships the `z3` binary, so one way to install Z3 is:

```sh
python3 -m venv /opt/z3
/opt/z3/bin/pip install "z3-solver==5.3.3.*"
ln -s /opt/z3/bin/z3 /usr/local/bin/z3
```

Only `parfe check` and `parfe review` run Z3. The Ruby that `parfe build` writes needs neither Z3 nor the gem.

## Usage

A project has a `parfe.yml`, which names the directories of the specifications and of the implementations, and where the Ruby is written. That of the example above is:

```yaml
spec:
  source: spec          # the specifications (.parfe)
body:
  source: src           # the implementations (.parfeb)
  output: build         # the Ruby of both, and loader.rb, which requires it
```

```sh
parfe check     # prove that the implementations do what the specifications say
parfe review    # prove it, and print what a human reads: the specifications, and what the proofs trust
parfe build     # write the Ruby, without checking anything
parfe format spec/calendar.parfe    # print the file in the standard layout
```

`parfe build` does not check, so run `parfe check` before it, as in CI.

There is no guide to the language yet. [`examples`](examples) shows most of it, and [`CLAUDE.md`](CLAUDE.md), which is written for the agents that work on Parfe, has the rules in full.

### RBS

`parfe build` writes the RBS of the specifications too, where `parfe.yml` has the `output` of `spec`:

```yaml
spec:
  source: spec          # the specifications (.parfe)
  output: sig/shop      # their RBS
body:
  source: src           # the implementations (.parfeb)
  output: lib/shop      # the Ruby of both
```

The RBS has the types without what RBS cannot say: the contracts, the refinements, the exceptions, and the ownership. `unknown` is `top`, a `protected` method is `private`, and an interface `Named` is `_Named`. The classes of `extern` are not in it.

### Cache

`parfe check` keeps what it has proved in `~/.cache/parfe` (or in `parfe` of `XDG_CACHE_HOME`), and does not prove again a method body, a lemma, or a measure that an earlier check proved with the same declarations, the same checker, and the same Z3. `parfe check --no-cache` proves everything, as `parfe review` always does.

## Known limitations

- **A method that is called back in the middle of a change.** Where an object that `self` owns keeps a reference to `self`, and calls a method of it while it changes, the checker assumes the invariants of `self` in that method, and they may not hold there. So it can accept a method that returns something else than its contract says. Methods of the core that call `==` of the elements while they change a collection, as `Array#delete`, have the same problem.
- **What the proofs trust.** The contracts of Ruby's core and of the `extern` declarations are not proved, and neither are the methods that are marked `redefine` or `decreases trusted`, nor that a call of a lambda ends. `parfe review` lists those that a project uses.
- **What stops the program.** The exceptions that no contract has to declare, as `KeyError` of `fetch`, `ZeroDivisionError`, and a failed `check!`, are not reported. Nothing is guaranteed after one of them.
- **What the language does not have.** Metaprogramming is not supported, and neither are threads and fibers. Ruby code that calls the Ruby of Parfe is not checked, so nothing proves the preconditions there.
- **Proofs that are not found.** Z3 does not find every proof, and some take long. A method that is right can need more invariants or an `assert` before `parfe check` accepts it.

## Development

Parfe is written in Parfe: `spec/` and `src/` are compiled to `lib/parfe`, which is committed. It needs the Ruby of `.ruby-version` and the Z3 of `.z3-version`.

```sh
bin/setup                 # bundle install, and check Z3
bundle exec rake test     # run the tests
bundle exec rake compile  # compile spec/ and src/ into lib/parfe
bundle exec exe/parfe     # run the CLI
```

To release a version, write it in `spec/version.parfe`, compile, give it its date in `CHANGELOG.md`, and push the tag of the merged commit, as `v0.1.0`: [`release.yml`](.github/workflows/release.yml) publishes the gem.

## License

MIT
