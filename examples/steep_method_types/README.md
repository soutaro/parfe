# Method types of Steep

The unions and the intersections of the types of methods, `a | b` and `a & b`, as Steep has them in `Steep::Interface::MethodType`: a method that is one of `a` or one of `b` is of the type `a | b`, which Steep gives the methods of an object of a union type. `parfe check` proves that `a | b` is the least type of which `a` and `b` are both subtypes, that `a & b` is the greatest that is a subtype of both, and that each is nil only where no such type is. It proves what `a + b` is too, the type that Steep checks the body of a `def` of two overloads with: a type that is always there, and that is not a subtype of `a` and of `b`.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/steep/method_type.parfe` | a reviewer and the checker | `MethodType` with its block, the subtyping of method types, `\|`, `&`, and `+`, and the lemmas that say what the three are |
| `spec/steep/params.parfe` | a reviewer and the checker | the parameters, the positional ones and the keywords |
| `spec/steep/positional.parfe` | a reviewer and the checker | the positional parameters, a linked list as in Steep |
| `spec/steep/keyword.parfe` | a reviewer and the checker | the keyword parameters |
| `spec/steep/types.parfe` | a reviewer and the checker | the types of the values: `top`, or the names of some classes, so that `\|` of them is `∪` and `&` is `∩`, with `nil` as the class `NilClass` |
| `src/steep/*.parfeb` | the checker only | the bodies, the proofs, and `Writer`, which writes the types as text |
| `src/main.parfeb` | the checker only | the program, which prints `a \| b`, `a & b`, and `a + b` of four pairs |

What the specification says:

- `subtype(a, b)` is `a <: b`, in the terms of the two types: `params_covers`, the types of the results, and `block_below`. Four lemmas say what it is good for, in the terms of calls. A method of the type `a` accepts every call that `b` does, `subtype_accepts`, returns what `b` says, `subtype_returns`, gives the block only what `b` says, `subtype_yields`, and takes what a block of `b` returns, `subtype_takes`.
- `accepts(m, args, names, block)` is whether a call can have the positional arguments, objects of the classes `args`, the keywords `names`, and a block or none.
- `united(a, b, r)` and `intersected(a, b, r)` say what `a | b` and `a & b` are, part by part, and `|` and `&` return such a type. The lemmas say what that comes to: `union_above` and `union_least`, and `intersection_below` and `intersection_greatest`.
- `union_accepts`: the calls that `a | b` accepts are those that both `a` and `b` do, and no others.
- `a | b` is nil where `no_union(a, b)`: one needs an argument or a block that the other does not take. `no_union_above` says that no type is above both then, and `no_union_calls` that no call is one of both. `no_intersection_below` says the same of `a & b`, which is nil where the blocks have no type in common.
- `overloaded(a, b, r)` says what `a + b` is, and `+` returns such a type, never nil. `overload_accepts`: it takes the calls of `a` and of `b`. `overload_returns` and `overload_yields`: it returns, and gives its block, what one of the two says, which can be the other one than that of the call. `overload_below`: so, where one of the two has no block, it is a subtype of `a` only where `b` returns nothing more. `overload_of_none`: it is there also where no type is a subtype of both.

The comment of `MethodType` in the specification has the three side by side:

| | the calls that it takes | what it returns | what it gives its block | there is one |
| --- | --- | --- | --- | --- |
| `a \| b` | those of both | that of either | that of either | where a call is of both |
| `a & b` | those of either | that of both | that of both | where a block is given as both |
| `a + b` | those of either | that of either | that of either | always |

What proves it:

- The parameters are contravariant, so `|` of method types is `&` of their parameters, and the other way around in the block. Each file proves its part, `positional_union_least` and `keywords_union_least`, and `params.parfeb` and `method_type.parfeb` join them.
- The lemmas of the positional parameters are by induction on the lists, `decreases p, q`, with a case for each pair of a required, an optional, a rest, and no parameter.
- The keywords are a hash, which `|` and `&` go through key by key: `keywords_united_at` says what the result has of one keyword, and the loops keep it of the keywords that they have passed.

## Where Steep is different

Steep 2.2.0 gives other types than the specification for some pairs. Each was run with Steep, and its own `Steep::Subtyping::Check` says that the type is not above, or not below, both.

| `a` | `b` | Steep | Here |
| --- | --- | --- | --- |
| `(?A, ?B)` | `(*C)` | `a & b` is `(?(A \| C), ?B)`, which does not take a second `C` | `(?(A \| C), ?(B \| C), *C)` |
| `() { }` | `()` | `a & b` needs the block, which `()` does not | the block is optional |
| `() ?{ }` | `()` | `a \| b` has the optional block, which `()` does not take | no block |
| `() { [self: A] }` | `() { }` | the `self` of the block is `bot` in `a \| b` and `top` in `a & b` | `top` in `a \| b`, and `a & b` is nil |

`a | b` of blocks loses a rest parameter as `a & b` of methods does, as both take the union of parameters. Steep gives no `a | b` where the blocks have different numbers of parameters, `() { (A) }` and `() { () }`, though `() { (?A) }` is above both.

The subtyping is that of Steep too, but in three places where a call shows that Steep allows too much: `(A) <: (?A)`, `(*C) <: (A, *C)` without comparing `C` with `A`, and `() ?{ (A) } <: () { (B) }` without comparing the blocks. `subtype_accepts` and `subtype_yields` do not hold of those.

For 20,000 random pairs of method types, Steep and `build` give the same type but for these reasons: `|` in all of the 9,526 pairs that have none of them, and `&` in all of the 10,437.

## The type of two overloads

Steep checks the body of a `def` once, with the type that `+` gives of the overloads of the method (`for_new_method` of `TypeConstruction`). A body that is right for each overload is one of the type `a & b`, which would have it return what both overloads return. `a + b` has the parameters of `a & b`, but the result and the block of `a | b`: Steep means it so, as a body whose result depends on the overload of the call is not checked without checking it once for each. So `steep check` of Steep 2.2.0 reports no error of these, each of which was run:

| Overloads | Body | What `a + b` allows |
| --- | --- | --- |
| `(Integer) -> Integer` and `(String) -> String` | `x.is_a?(Integer) ? "one" : 1` | it returns a `String` for an `Integer`: `overload_returns` |
| `() { (Integer) -> void } -> void` and `() { (String) -> void } -> void` | `yield "text"` | a block of the first is given a `String`: `overload_yields` |

What is not meant is the nil that `+` adds to the type of a parameter that one overload needs and the other does not have, of the method and of its block:

| Overloads | Body | What is wrong |
| --- | --- | --- |
| `(Integer) -> Integer` and `() -> Integer` | `def add(x = 0) = x + 1` | an error of a body that is right, as `x` is `Integer \| nil` |
| `() { (Integer) -> void } -> void` and `() { () -> void } -> void` | `yield nil` | no error, and a block of the first is given nil |

The specification here says what Steep does, with the nil.

For the 20,000 pairs, Steep and `build` give the same `a + b` in all of them.

What the example leaves out: type parameters, `(?) -> T`, the positional parameters after a rest parameter, and the types of values other than unions of classes and `top`, so no class inherits another.

```bash
bundle exec exe/parfe check examples/steep_method_types/parfe.yml
bundle exec exe/parfe build examples/steep_method_types/parfe.yml
ruby examples/steep_method_types/build/loader.rb
```

## Changes of the bodies

Each row is one change of a body, and "Rejected by" is the clause of the first error that `parfe check` reports. `test/examples_test.rb` checks the rows with ✓. "Steep" marks what Steep 2.2.0 does.

| File | Change | Rejected by |
| --- | --- | --- |
| `positional` | `union` loses the rest parameter after an optional one (Steep) ✓ | `ensures positional_united(p, q, result)` of `union` |
| | `union` needs what one of the two needs | the same |
| | `union` needs the parameters that the other does not have | the same |
| | `intersection` leaves out an argument that one needs ✓ | `raises Apart when positional_apart(p, q)` of `intersection` |
| | `intersection` needs only what both need | `invariant ¬(tail is Required)` of `Optional` |
| | `intersection` takes the types of either | `ensures positional_intersected(p, q, result)` of `intersection` |
| `keyword` | `\|` needs what one of the two needs | `ensures result ≠ nil ⇒ keywords_united_at(self, other, x, result)` of `union_at` |
| | `\|` leaves out the rest of the other in the type of a keyword | the same |
| | `\|` leaves out the rest of the other | `ensures keywords_united(self, other, result)` of `\|` |
| | `&` needs only what both need | `ensures result ≠ nil ⇒ keywords_intersected_at(self, other, x, result)` of `intersection_at` |
| | `&` has a rest where one has it | `ensures keywords_intersected(self, other, result)` of `meet` |
| | `&` looks for the missing keywords of one only | `ensures result = nil ⇔ keywords_apart(self, other)` of `&` |
| `params` | `&` takes the keywords of the other only | `ensures result = nil ⇔ params_apart(self, other)` of `&` |
| `method_type` | `\|` keeps an optional block that the other does not take (Steep) ✓ | `ensures result ≠ nil ⇒ united(self, other, result)` of `\|` |
| | `\|` gives the block `bot` as `self` where one has the type of it (Steep) ✓ | `ensures united_blocks(a, b, result)` of `united_block` |
| | `\|` is nil where the blocks have different numbers of parameters (Steep) ✓ | `ensures result = nil ⇔ no_union(self, other)` of `\|` |
| | `\|` has no block where one needs it ✓ | the same |
| | `\|` accepts the calls of either | the same |
| | the block of `\|` is optional where one is | `ensures united_blocks(a, b, result)` of `united_block` |
| | the block of `\|` returns what either does | the same |
| | the block of `\|` is given what both are | the same |
| | `&` needs the block that the other does not take (Steep) ✓ | `ensures result ≠ nil ⇒ intersected(self, other, result)` of `&` |
| | `&` returns what either does | the same |
| | `&` gives the block `top` as `self` where one has the type of it (Steep) ✓ | `ensures result = nil ⇔ params_apart(…) ∨ …` of `intersected_block` |
| | the block of `&` is optional only where both are | `ensures result ≠ nil ⇒ intersected_blocks(a, b, result)` of `intersected_block` |
| `positional` | `overload` adds no nil where one needs the parameter | `ensures positional_overloaded(p, q, result)` of `overload` |
| | `overload` needs what one of the two needs | the same |
| `keyword` | `+` adds nil to every keyword | `ensures result ≠ nil ⇒ keywords_overloaded_at(self, other, x, result)` of `overload_at` |
| | `+` needs what one of the two needs | the same |
| `method_type` | `+` returns what both return, as `&` ✓ | `ensures overloaded(self, other, result)` of `+` |
| | `+` takes the calls of both only, as `\|` ✓ | the same |
| | `+` needs the block that one has | the same |
| | the block of `+` is optional only where both are | the same |
| | the block of `+` takes the arguments of both only | the same |
| | the block of `+` has the `self` of both | the same |
