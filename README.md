# Parfe

Parfe is a typed language that compiles to plain Ruby.
It is designed for code that AI agents write and humans review: types, refinement types, and contracts are written explicitly and verified with an SMT solver, so humans can read the specifications instead of the implementation.

Parfe is in early development and is not usable yet.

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
