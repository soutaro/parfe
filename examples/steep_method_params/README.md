# The parameters of a method in Steep

What `Steep::TypeInference::MethodParams.build` of [Steep](https://github.com/soutaro/steep) does: it gives the parameters of a `def` the types that the method type of its declaration has, `a: Array[Integer]` and `b: String` of `def post(*a, b)` with `(*Integer, String) -> void`, and reports the parameters that do not match. `parfe check` proves that each parameter has the types of the arguments that it can receive, that one without a type is an error, and that a `def` without an error receives every call that the method type accepts.

This is not a copy of Steep's code, which breaks the first two of these in version 2.2.0, as below: it is a specification that `build` could have, with bodies that are proved to do what it says.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/steep/param.parfe` | a reviewer and the checker | `Param`, a parameter of a `def` with its types, and whether it is an error |
| `spec/steep/positional.parfe` | a reviewer and the checker | the positional parameters: `Params`, `MethodParams`, what a call is, the lemmas that say what the types are good for, and `build` |
| `src/steep/positional.parfeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `spec/steep/keyword.parfe` | a reviewer and the checker | the same of the keyword parameters |
| `src/steep/keyword.parfeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which prints the types of the parameters of four methods |

What the specification says of the positional parameters:

- `Params` is the parameters of a method type, as types, or of a `def`, as names, with how many of each kind there are: required, optional, rest, and trailing, those after the optional and the rest ones. One `data` is of both, so one definition says what a call does with either.
- `accepts(p, n)` says that a call with `n` arguments has as many as `p` needs, and not more than it takes. `place(p, b, a)` is the parameter that receives the argument with `b` arguments before it and `a` after it, as Ruby does it, and `gives(p, k, b, a)` says that it is the `k`th, of a call that `p` accepts. A reviewer reads these three to know what a call is.
- The lemma `typed`: where the method type says that an argument is of its `k`th type, and the `def` gives it to its `j`th parameter, the types of the parameter have that type. It holds where there are errors too.
- The lemma `typed_or_error`: a parameter has a type, or is an error.
- The lemma `accepted`: where there is no error, the `def` receives every call that the method type accepts.
- The lemma `exact`: where there is no error, the parameter has the type at its place, and no other.
- The invariant of `MethodParams` says which types a parameter has, by the measures after `build`: those of the parameters of the method type that some call `reaches` with it, and that of the one that it `matches`, which is of its kind and at its place. So an optional parameter that no call reaches has a type too. A reviewer who has read the lemmas does not need them, but to see which types a parameter has where there are errors.

Of the keyword parameters it says the same, where a call is the set of its keywords: the lemmas are `typed`, `typed_or_error`, `accepted`, and `exact` too. The rest parameter of the `def` has the types of the keywords that the `def` does not have, and that of the rest parameter of the method type.

How it differs from Steep 2.2.0:

- Steep has no trailing parameters in its method types: `(*Integer, String)` is read as `(*Integer)`, and `(Integer, ?String, Symbol)` as `(Integer, ?String)`. So `b` of `def post(*a, b)` is `untyped` with no error, which `typed_or_error` does not allow, `def tail(a, b = "")` with `(Integer, ?String, Symbol)` has no error, which `accepted` does not, and `def tail(a, b = "", c)`, which is as its type says, has one.
- Steep leaves out the parameters after `*a` where the method type has no rest parameter: `k` of `def f(*a, k:)` with `(k: String)` is `untyped`, with errors of `a` and of the `def`, and none of `k`.
- Where there are errors, a parameter has the types of every argument that it can receive: `c` of `def last(a, b = "", c)` with `(Integer, ?String, ?Symbol)` receives the second of two arguments, a `String`, so it is `String | Symbol`, and `Symbol` in Steep.
- `error` is Steep's `MethodParameterMismatch` and `DifferentMethodParameterKind`, and `arity_error` its `MethodArityMismatch`. Which of them a `def` has can differ.
- Types are symbols, and the type of a parameter is a set of them, as the types are not compared.

On 20,000 random pairs of a method type and a `def`, Steep and the Ruby of this example agree on whether there is an error in every pair without trailing parameters, 13,660 of them, and on the types of the parameters in each of those that has no error.

It leaves out the block, `...`, `**nil`, a parameter that is taken apart as `(a, b)`, and `(?) -> void`. A call that gives keywords to a method without keyword parameters, which Ruby makes a hash of, is not one that the method accepts here.

What proves it:

- `types` is a measure that calls itself for the parameters of the method type one after another, which the loop of `param` follows. Written with quantifiers, that each type is of some parameter, `∀ t ∈ types. ∃ k ∈ 0...n. …`, the proofs of `build` did not end in 40 seconds, as each `∃` is one more index that the others are written for.
- `reaches` tries one call, the shortest that has as many arguments before and after the argument as both parameters need. `given` says that it finds a call where there is one, in integers only, with no quantifier.
- `before` and `after` count the arguments on the two sides of one, and not its index and the number of the arguments: a trailing parameter is as far from the end as a required one is from the beginning.
- `typed_params_next` says what a round of the loop of `build` adds, so the loop does not prove it again of the parameters before it.

```bash
bundle exec exe/parfe check examples/steep_method_params/parfe.yml
bundle exec exe/parfe build examples/steep_method_params/parfe.yml
ruby examples/steep_method_params/build/loader.rb
```

## Changes of the bodies

Each row is one change of `positional.parfeb` or `keyword.parfeb`, which `parfe check` rejects, and "Rejected by" is the clause of the first error that it reports. `test/examples_test.rb` checks the rows marked with ✓.

| Change | Rejected by | |
| --- | --- | --- |
| `Positional.build` leaves out the last parameter, as Steep does `b` of `def post(*a, b)` | `invariant params.size = definition.list.size ∧ …` of `Positional::MethodParams`, where `new` makes the value | ✓ |
| `param` reports no error | `ensures typed_param(method_type, definition, j, result)` of `param` | |
| `param` takes the type of the parameter that matches only | the loop invariant `found.elements = types(method_type, definition, j, k)` of `param` | ✓ |
| `param` takes every type of the method type | the same loop invariant | |
| `place` gives the last arguments to the rest parameter | `ensures result = place(p, b, a)` of `place` | |
| `fewer?` does not count the trailing parameters, as Steep does not | `ensures result ⇔ …` of `fewer?` | ✓ |
| `accepts?` accepts a call without the trailing arguments | `ensures result ⇔ accepts(p, n)` of `accepts?` | |
| `matched?` takes an optional parameter for a required one | `ensures result ⇔ matched(p, q, j)` of `matched?` | |
| `params` leaves out the first keyword | the loop invariant `0 ≤ i ≤ keys.size` of `params` | |
| `param` reports no error of a keyword that is optional in one only | `ensures result.name = entry.value ∧ …` of `param` | |
| `param` reports no error of a keyword that the method type does not have | the same postcondition | ✓ |
| `rest_of` takes the type of the rest parameter only | the loop invariant `∀ j ∈ 0...i. …` of `rest_of` | |
| `rest_of` takes the types of the keywords that the `def` has | the loop invariant `∀ t ∈ types.elements. …` of `rest_of` | |
| `missing?` does not see the rest parameter | `ensures result ⇔ …` of `missing?` | |
| `missing?` does not see the keywords | the loop invariant `∀ j ∈ 0...i. …` of `missing?` | ✓ |
