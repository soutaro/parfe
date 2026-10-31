# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Roupe is a typed language that compiles to plain Ruby.
Agents write the code; humans review the specifications (types, refinements, contracts, lemma statements) and the trusted assumptions.
Verification conditions are discharged by an SMT solver (Z3).

The design memo is kept outside this repository.
When a design question comes up, ask the user for it and follow it over anything guessed from the code.

Write everything that goes into the repository in English: code, comments, documentation, tests, and commit messages.

## Environment

- Ruby 4.0.9 (`.ruby-version`). If `ruby -v` shows another version, put rbenv's shims first: `export PATH="$(rbenv root)/shims:$PATH"`.
- Z3, the version in `.z3-version`, on `PATH` as `z3`. `bin/setup` checks it. The PyPI package `z3-solver` ships the binary (see README).
- Talk to Z3 by running `z3 -in` as a child process and exchanging SMT-LIB text. Don't use the C API (libz3, the `z3` gem): it still needs Z3 installed separately, and the text also works with cvc5 and can be saved as `.smt2` to replay a failure.

## Commands

```bash
bin/setup                                # bundle install, and check Z3
bundle exec rake test                    # run all tests (Minitest, test/**/*_test.rb)
bundle exec ruby -Itest test/cli_test.rb # run one test file
bundle exec exe/roupe                    # run the CLI
bundle exec exe/roupe format FILE        # print the formatted source
bundle exec exe/roupe build [CONFIG]     # compile the project of roupe.yml into Ruby
```

## Code layout

- `lib/roupe/lexer.rb`: reads one token at a time in the mode the parser passes (`:expr_beg`, `:expr_end`, `:type`, `:spec`).
- `lib/roupe/parser.rb`: a recursive descent parser that decides the mode of each token. It accepts missing type annotations, which later checks report.
- `lib/roupe/ast.rb`, `lib/roupe/ast/types.rb`: the syntax tree, which follows Prism's nodes.
- `lib/roupe/formatter.rb`: prints a syntax tree in the canonical layout, with the comments. `lib/roupe/formatter/doc.rb` is the pretty printer (Wadler's), which breaks lines longer than 100 characters.
- `lib/roupe/environment.rb`: the constants declared in the files and the `extern` declarations, and the name resolution by the lexical nesting and `import`.
- `lib/roupe/emitter.rb`: writes the Ruby of a file by edits on the locations of the nodes, so that each line of the output is the line of the source with the same number. An edit must keep the line breaks of what it replaces.
- `lib/roupe/builder.rb`, `lib/roupe/project.rb`: `roupe build` reads `roupe.yml`, compiles the files, and writes `loader.rb`, which requires them in the order they need each other when they are loaded.
- `extern/core.roupe`: the `extern` declarations of Ruby's core, which every project reads.

## Writing the compiler (stage0)

The compiler is written in Ruby now (stage0) and will be rewritten in Roupe later (stage1).
Write Ruby that maps directly onto Roupe and onto Roupe's Ruby output:

- No metaprogramming: no `send`, `define_method`, `method_missing`, `instance_variable_get`, `eval`, or monkey patching.
- AST nodes and other immutable values are `Data.define`.
- Refer to constants by absolute path: `::Roupe::CLI`, `::STDOUT`.
- Nest `module` / `class` declarations; don't write `class A::B`.
- Class methods are `def self.foo`; don't use `class << self`.
- No global variables, class variables, `alias`, `defined?`, `_1` / `it`, or `proc {}` / `Proc.new` (use `->`).
- No overloading: a method does not branch on the shape of its arguments to act as several methods.
- Access an instance variable only from the class that declares it.
