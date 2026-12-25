# Parfe

Parfe is a typed language that compiles to plain Ruby.
It is designed for code that AI agents write and humans review: types, refinement types, and contracts are written explicitly and verified with an SMT solver, so humans can read the specifications instead of the implementation.

Parfe is in early development and is not usable yet.

## Example

A program is written in two kinds of files. The specification, `.parfe`, is what a human reads: the types and the contracts of the public methods.

```ruby
# spec/account.parfe
class Overdraft < StandardError
end

# An account keeps every movement of money, and its balance is what they add up to
class Account
  model entries :: seq⟨Integer⟩

  invariant  balance ≥ 0          # the balance is never negative
  constraint entries ⊑ entries′   # the history only grows

  def initialize → void
    ensures entries′ = []

  def balance → Integer ≜ Σ entry ∈ entries. entry

  def deposit(amount :: Integer where amount > 0) → void
    modifies entries
    ensures  entries′ = entries + [amount]

  # Takes money out, or raises without changing the account
  def withdraw(amount :: Integer where amount > 0) → void
    modifies entries
    raises   Overdraft when amount > balance
    ensures  entries′ = entries + [-amount]
end
```

`entries` is a model: a part of the state that the contracts read, and that the code does not. `entries′` is its value after the method. `withdraw` raises `Overdraft` when the amount is more than the balance, and only then.

The implementation, `.parfeb`, is what an agent writes.

```ruby
# src/account.parfeb
class Account
  let @entries :: own Array⟨Integer⟩
  var @balance :: Integer

  model entries = @entries
  invariant @balance = balance   # the balance is kept, and not added up each time

  def initialize
    @entries = new Array⟨Integer⟩
    @balance = 0
  end

  def balance
    @balance
  end

  def deposit(amount)
    modifies @balance
    @entries << amount
    @balance += amount
  end

  def withdraw(amount)
    modifies @balance
    raise new Overdraft("the balance is #{@balance}") if amount > @balance
    @entries << -amount
    @balance -= amount
  end
end
```

It says that the model is the elements of `@entries`. It also keeps the balance in `@balance`, which the specification does not show, with an invariant that `@balance` is what the entries add up to.

`parfe check` proves the implementation against the specification:

```console
$ parfe check
No errors
```

A body that does something else is rejected, so a human does not have to find the bug by reading it. This is what `parfe check` says without the line that raises `Overdraft`, with values that show why:

```console
$ parfe check
src/account.parfeb:27:4: `withdraw` returns when `amount > balance`, and it raises `Overdraft` then, when amount = 591, balance = 0
src/account.parfeb:27:4: the invariant `balance ≥ 0` does not hold when `withdraw` returns, when balance = -17943
2 errors
```

`parfe build` writes plain Ruby, without the contracts:

```ruby
require_relative "build/loader"

account = Account.new
account.deposit(100)
account.withdraw(30)
account.balance # => 70
```

[`examples/ledger`](examples/ledger) is a larger account, whose entries have a kind and a memo, and its README lists 21 wrong bodies that `parfe check` rejects. The other programs are in [`examples`](examples).

## Development

Requirements:

- Ruby 4.1.0-preview2 (see `.ruby-version`)
- Z3, the version in `.z3-version`, available as `z3` on `PATH`

The PyPI package `z3-solver` ships the `z3` binary, so one way to install the pinned version is:

```sh
python3 -m venv /opt/z3
/opt/z3/bin/pip install "z3-solver==$(cat .z3-version).*"
ln -s /opt/z3/bin/z3 /usr/local/bin/z3
```

Then:

```sh
bin/setup                 # bundle install, and check Z3
bundle exec rake test     # run the tests
bundle exec exe/parfe     # run the CLI
```

`parfe build` compiles the files that `parfe.yml` names into Ruby, and writes the RBS of the specifications where it has the `output` of `spec`:

```yaml
spec:
  source: spec          # the specifications (.parfe)
  output: sig/shop      # their RBS
body:
  source: src           # the implementations (.parfeb)
  output: lib/shop      # the Ruby of both
```

The RBS has the types without what RBS cannot say: the contracts, the refinements, the exceptions, and the ownership. `unknown` is `top`, a `protected` method is `private`, and an interface `Named` is `_Named`. The classes of `extern` are not in it.

`parfe check` keeps what it has proved in `~/.cache/parfe` (or in `parfe` of `XDG_CACHE_HOME`), and does not prove again a method body, a lemma, or a measure that an earlier check proved with the same declarations, the same checker, and the same Z3. `parfe check --no-cache` proves everything, as `parfe review` always does.

## License

MIT
