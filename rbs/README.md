# RBS in Parfe

The [rbs gem](https://github.com/ruby/rbs), ported to Parfe one class at a time. The goal is a gem that takes the place of `rbs`, with specifications that its bodies are proved to meet. The version is 4.4.0.

## Layout

- `spec/` and `src/`: the specifications and the bodies, in Parfe. `parfe build rbs/parfe.yml` compiles them to `build/`, which is not committed.
- `lib/`: the files that take the place of those of the gem of the same names. Put before `lib` of the gem on the load path, `-Irbs/lib`, `require "rbs"` loads these classes and the rest of the gem. Each requires the compiled class and adds what the callers of the gem expect that Parfe does not write, in plain Ruby that no proof reads: keep it small.
- `bin/test`: runs the tests of the gem with the files of the gem and with those of the port, and compares the results.

The compiled Ruby needs `Data`, of Ruby 3.2.

## What is ported

| Class | What its specification says | What `lib/` adds |
| --- | --- | --- |
| `RBS::Namespace` | The names of each result, and whether it is absolute; not what `parse` reads and `to_s` writes | Interning, `==` and `hash` that are computed once, the `new(path:, absolute:)` of the gem, `ascend` without a block, `Marshal` |
| `RBS::TypeName` | The namespace, the name, and the kind of each result; not what `parse` reads and `to_s` writes | Interning, `==` and `hash` that are computed once, `new` without `kind`, `to_json`, `Marshal` |

A namespace is the one around it and its last name, and not the array of its names, as in the gem: a proof knows the entries of a `Hash` whose keys are compared by identity, as such a `data` is, and type names are the keys of most of the tables of the gem.

## What is not to be ported

- `rbs test` and `RBS::UnitTest`, which define methods while the program runs.
- `rbs prototype runtime`, which reads the methods of the classes of the running program.
- The parser, which is written in C: its extension calls the classes of the port.

## Running the tests of the gem

With a checkout of ruby/rbs at v4.4.0 in `../rbs`:

```sh
(cd ../rbs/ext/rbs_extension && ruby extconf.rb && make && cp rbs_extension.so ../../lib/)
bundle exec exe/parfe build rbs/parfe.yml
ruby rbs/bin/test ../rbs
```
