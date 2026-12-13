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
bundle exec exe/roupe build [CONFIG]     # compile the project of roupe.yml into Ruby, without type checking
bundle exec exe/roupe check [CONFIG]     # check the types of the project
```

## Code layout

- `lib/roupe/lexer.rb`: reads one token at a time in the mode the parser passes (`:expr_beg`, `:expr_end`, `:type`, `:spec`).
- `lib/roupe/parser.rb`: a recursive descent parser that decides the mode of each token. It accepts missing type annotations, which later checks report.
- `lib/roupe/ast.rb`, `lib/roupe/ast/types.rb`, `lib/roupe/ast/spec.rb`: the syntax tree, which follows Prism's nodes, with the types and the formulas of the contracts.
- `lib/roupe/formatter.rb`: prints a syntax tree in the canonical layout, with the comments. `lib/roupe/formatter/doc.rb` is the pretty printer (Wadler's), which breaks lines longer than 100 characters.
- `lib/roupe/environment.rb`: the constants declared in the files and the `extern` declarations, and the name resolution by the lexical nesting and `import`.
- `lib/roupe/linker.rb`: links the methods of the specifications (`.roupe`) to their bodies in the implementations (`.roupeb`), and reports what does not match.
- `lib/roupe/emitter.rb`: writes the Ruby of a file by edits on the locations of the nodes, so that each line of the output is the line of the source with the same number. An edit must keep the line breaks of what it replaces.
- `lib/roupe/builder.rb`, `lib/roupe/project.rb`: `roupe build` reads `roupe.yml`, compiles the files, and writes `loader.rb`, which requires them in the order they need each other when they are loaded. `cart.roupe` is compiled to `cart.roupe.rb`, which creates the classes, and `cart.roupeb` to `cart.roupeb.rb`, which opens them with the methods.
- `lib/roupe/prelude/core.roupe`: the `extern` declarations of Ruby's core, which every project reads.
- `lib/roupe/type_checker.rb`, `lib/roupe/type_checker/`: the type checker. `types.rb` has the types, `definitions.rb` the classes and methods from the declarations, `subtyping.rb` the subtyping, and `checker.rb` checks the code, with bidirectional checking and the narrowing of local variables.
- `lib/roupe/type_checker/locals.rb` keeps the facts at each point of a method, `verifier.rb` translates the formulas of contracts and proves them, `values.rb` names the values and the fields in SMT-LIB, and `smt.rb` writes SMT-LIB and runs `z3 -in`, which starts at the first query.
- `examples/`: programs in Roupe, each a project with its own `roupe.yml`, that show what the type checker proves. `test/examples_test.rb` checks them and runs their Ruby.
- `goals/`: programs in Roupe with the contracts that the type checker should prove and does not yet. Each README lists what is missing, and the changes of the bodies that the contracts should reject. No test checks them.

## Ruby and Roupe

Roupe itself, the conversion from Roupe to Ruby and the type checker, is written in Ruby.
The Roupe code is in `examples/` and in the tests.

A Roupe program is written in two kinds of files, and a class with methods needs both. A specification, `.roupe`, is what a reviewer reads: the classes with their superclasses, type parameters, `mix`, and `implements`, `data`, the type aliases, the constants, the invariants, and the public and protected methods without bodies, with their types and contracts, as in `extern`. It has no code, no instance variables, and no private methods. Its contracts and invariants do not read the instance variables: `model state :: :open | :ordered` declares a part of the state as the contracts read it, `state`, `state′`, `cart.state`, and `modifies state`, and the implementation says which instance variable it is, `model state = @state`, whose type is the type of the model. A model is not a method, and the code does not read it. A measure, `measure signed(entry :: Entry) → Integer ≜ if entry.kind = :deposit then entry.amount else -entry.amount`, is a function of the specifications, at the top of a file or in a module or a class: the contracts call it, `signed(entry)`, and it is its term with the arguments, in the state of the call. A measure of `bool` is a formula, one without parameters is called by its name, and it does not call itself. `import Ledger::{signed}` imports it, as a type alias. A measure of a `.roupeb` file is internal. A sequence, `Seq⟨T⟩`, is a value of the specifications that does not change: `[a, b]`, `s + t`, `s.size`, `s[i]`, `x ∈ s`, and `s = t`, which Z3 reads as its sequences. The elements of an `Array` are one, the model `xs.elements` of its state, which the contracts of the prelude say, as `elements′ = elements + [element]` of `<<`, and which an array literal of literals and variables has. A model of `Seq⟨T⟩` whose instance variable is an `Array⟨T⟩` is the elements of the array, `model items :: Seq⟨item⟩` with `model items = @items`, so the specification says `items′ = items + [item]` and does not show the array. `check!` reads no model, measure, or sequence, which the Ruby does not have. An implementation, `.roupeb`, is what only the type checker reads: `class Cart` without the superclass and the type parameters, the instance variables, the private methods with their types, the code at the top of a file, and the methods of the specification as `def add(item)`, with the names of the parameters as the specification has them, a default value as it is written there, and no types, modifiers, `requires`, or `raises`. It can add `modifies`, `ensures`, and `decreases` to a method of the specification, which are read where the specification is written. A public method that is not in the specification is an error, and so is `attr_reader` of one. The methods of a `data` are implemented in `class` of its name. A class that only `.roupeb` files declare is internal: it is written whole, with the types, and a specification cannot name it. `trusted` and `extern` are written only in `.roupe` files. The tests of the type checker give it one text with the bodies in the methods, which is what the linker makes of the two files.

In Roupe, the keywords are reserved except as method names and keyword names, so `type`, `instance`, `result`, `predicate`, `import`, `unknown`, `data`, `invariant`, `model`, `measure`, `ensures`, `own`, `view`, `fresh`, and `frozen` cannot be names of variables. Conditions narrow local variables, and instance variables by the facts that Z3 proves, but not method results: put a method result in a `let` before `is_a?` or `nil` checks. `x == y` is `x = y` of the contracts where `==` is whether the two are the same object: of `nil`, `true`, `false`, the symbols, the objects of the classes without their own `==`, and a `data` whose fields are compared so or are integers. `String`, `Array`, `Hash`, and the other classes of the core that compare the contents say nothing with `==`, except with `nil`, `true`, `false`, or a symbol, and neither does a class with `def ==`, or one that a class with it inherits. `check!` runs `=` as `==`, so it takes `=` of the integers and of those values only. `xs[i]` of an `Array` or a `String` can be nil, unless the facts show that the index is within the size where it is called, `-xs.size ≤ i < xs.size`, as after `if xs.size == 1` or with `requires 0 ≤ i < xs.size`; `xs.first` and `xs.last` are the same with `xs.size > 0`. Use `fetch` when the facts do not show it. `new` of a class without `initialize` takes no arguments, and a class of `extern` is created only when it declares `initialize`. A method that assigns a `var` instance variable needs `modifies`, and so does a method that changes another object through it: `modifies cart`, `modifies cart.@state`, or `modifies @cart.@state`. The same holds for a shared `Array`, `Hash`, or `String`, whose `size` and `empty?` the contracts read: `modifies xs` of a parameter, and `modifies @lines` of the object in a `let` instance variable (`modifies` of a `var` one is its assignment). A string literal without interpolation is not a new object, and `"".dup` is one. A call of a method that is not `pure` on a shared object that owns objects changes what it owns, so the caller says `modifies shop` or `modifies @shop` of the whole object too: mark the methods that change nothing as `pure def`, which their callers need nothing for. A lambda and an escaping block change only the objects that they create, and a method that calls its block forgets the fields. An object in a field of type `own T` is part of the object that has the field, which its methods change without `modifies`, and which the others see as `view T` and only read. A new object, from `new`, a literal, or a method that returns `fresh T`, becomes `own` or shared where it is first stored. Its variable stays new only as a receiver: read as a value, it is what the place it goes to says, shared without one (`let b = a` makes both shared), and only read after another object takes it for its representation. A loop or a block that reads it as a value, and a lambda that reads it at all, make it shared from before the body. A call that changes what its receiver owns keeps the shared objects, and what `self` owns when the receiver is of the representation of `self` or new; it does not keep a shared object of a class whose methods give `self` to others. The objects of `data` do not change, and have no owners. A new `Array`, `Hash`, or `String` that is frozen, as `[a, b].freeze`, is a `frozen Array⟨T⟩`: it takes only `pure` methods and goes only where `frozen` or `view` is expected, and it never changes, so its `size` holds across calls and loops, and a refinement can read it, as `overloads :: frozen Array⟨MethodType⟩ where overloads.size > 0`. A refinement, `var @balance :: Integer where @balance ≥ 0` or `type cents = { n :: Integer where n ≥ 0 }`, is proved where a value is stored or passed, and holds where it is read; its formula reads only the value, the fields that do not change, and constants. A `view` takes only readers and `pure def` methods, whose bodies change nothing but the objects they create; a `trusted pure def`, as a shared registry, is not checked. A type parameter can have an upper bound, `def first⟨N < Node⟩(nodes :: Array⟨N⟩)` or `class Box⟨T < Node⟩`: a value of `N` is a `Node` as a receiver, as an argument, and in the contracts, a method of `Node` that returns `self` gives a `Node`, and the type arguments, written or inferred, are subtypes of the bounds. The types in `extern` are not checked against the bounds, and the type parameters of a type alias have none.

Write Ruby that maps directly onto Roupe and onto Roupe's Ruby output:

- No metaprogramming: no `send`, `define_method`, `method_missing`, `instance_variable_get`, `eval`, or monkey patching.
- AST nodes and other immutable values are `Data.define`.
- Refer to constants by the shortest name that resolves to them from the enclosing `module` / `class` declarations: `Types::Union` and `Diagnostic` in `module Roupe; module TypeChecker`.
- Nest `module` / `class` declarations; don't write `class A::B`.
- Class methods are `def self.foo`; don't use `class << self`.
- No global variables, class variables, `alias`, `defined?`, `_1` / `it`, or `proc {}` / `Proc.new` (use `->`).
- No overloading: a method does not branch on the shape of its arguments to act as several methods.
- Access an instance variable only from the class that declares it.
