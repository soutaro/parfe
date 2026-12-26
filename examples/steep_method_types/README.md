# Method types of Steep

The unions and the intersections of the types of methods, `a | b` and `a & b`, as Steep has them in `Steep::Interface::MethodType`: a method that is one of `a` or one of `b` is of the type `a | b`, which Steep gives the methods of an object of a union type. `parfe check` proves that `a | b` is the least type of which `a` and `b` are both subtypes, that `a & b` is the greatest that is a subtype of both, and that each is nil only where no such type is. It proves what `a + b` is too, the type that Steep checks the body of a `def` of two overloads with: the least type that is wider than both in every part, which is always there, and which is not a subtype of `a` and of `b`. The contracts of the three methods say just that, with `∀` over the method types in their postconditions.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/steep/method_type.parfe` | a reviewer and the checker | `MethodType` with its block, `\|`, `&`, and `+`, the two orders that they are bounds in, `subtype` and `wider`, and the lemmas that say what the orders are good for |
| `spec/steep/params.parfe` | a reviewer and the checker | the parameters, the positional ones and the keywords, with `params_covers`, the order of what they take |
| `spec/steep/positional.parfe` | a reviewer and the checker | the positional parameters, a linked list as in Steep |
| `spec/steep/keyword.parfe` | a reviewer and the checker | the keyword parameters |
| `spec/steep/types.parfe` | a reviewer and the checker | the types of the values: `top`, or the names of some classes, so that `\|` of them is `∪` and `&` is `∩` |
| `src/steep/*.parfeb` | the checker only | the bodies, the measures that say how a result is made of its parts, the lemmas that show that such a result is the bound, and `Writer`, which writes the types as text |
| `src/main.parfeb` | the checker only | the program, which prints `a \| b`, `a & b`, and `a + b` of four pairs |

What the specification says:

- `subtype(a, b)` is `a <: b`, in the terms of the two types: `params_covers`, the types of the results, and `block_below`. Four lemmas say what it is good for, in the terms of calls. A method of the type `a` accepts every call that `b` does, `subtype_accepts`, returns what `b` says, `subtype_returns`, gives the block only what `b` says, `subtype_yields`, and takes what a block of `b` returns, `subtype_takes`.
- `accepts(m, c)` is whether the method takes the call `c`: the positional arguments, objects of the classes `c.args`, the keywords `c.names`, and a block or none.
- `a | b` is the least type above both. Its first postcondition says that it is above both, `result ≠ nil ⇒ subtype(self, result) ∧ subtype(other, result)`, and its second that it is below every type that is, and that there is one where a type is above both: `∀ u :: MethodType. subtype(self, u) ∧ subtype(other, u) ⇒ result ≠ nil ∧ subtype(result, u)`. So it is nil only where no type is above both.
- `a & b` is the greatest type below both, with the same two postconditions the other way around.
- `wider(a, r)` is the order of `+`: `r` takes the calls of `a`, returns what `a` does, and has the block of `a`, which it calls as `a` does. `a + b` is the least type that is wider than both, and never nil. `wider_accepts` and `wider_returns` say what the order is good for: a body that is checked with `a + b` takes the calls of `a` and of `b`, and what either returns is what `a + b` says.
- The parts say the same of themselves: `|` of `Params`, of the keywords, and `Positional.union` give the least parameters that cover both, by `params_covers`, `keywords_covers`, and `positional_covers`, and `&` and `Positional.intersection` the greatest that both cover, or nil, or `Apart`, where there are none.

The comment of `MethodType` in the specification has the three side by side:

| | the bound | of the types | in the order | there is one |
| --- | --- | --- | --- | --- |
| `a \| b` | the least | above `a` and `b` | `subtype` | where a type is above both |
| `a & b` | the greatest | below `a` and `b` | `subtype` | where a type is below both |
| `a + b` | the least | wider than `a` and `b` | `wider` | always |

A bound is one of the types that are each above the other, which an order does not tell apart, so a contract says which type a method returns but for those. The specification does not say how a result is made of the parts of the two types, as it did with the relations `united`, `intersected`, and `overloaded`: those are of the implementations now.

What proves it:

- A postcondition with `∀ u :: MethodType` is proved of a type `u` that the body does not know. `|` calls the private `union`, which makes the type part by part and says so, `ensures result ≠ nil ⇒ united(self, other, result)` and `ensures result = nil ⇔ no_union(self, other)`, with the internal measures of `method_type.parfeb`, and then uses one lemma of `u`, `assert … by union_bounds(self, other, r, u)`. `&` is the same, with `intersection_bounds`, and `+` makes its type and uses `overload_bounds`, which needs `overloaded(a, b, r)` of it.
- The lemmas of the implementations show that a type that is made so is the bound: `union_above`, `union_least`, and `no_union_above`, that no type is above both where `no_union(a, b)`, and `intersection_below`, `intersection_greatest`, `no_intersection_below`, `overload_wider`, and `overload_least`. They say more than the specification asks for, in the terms of calls: the calls that `a | b` accepts are those that both `a` and `b` do, and no others, `union_accepts`, and `a + b` is a subtype of `a`, where one of the two has no block, only where `b` returns nothing more, `overload_below`.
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

Steep checks the body of a `def` once, with the type that `+` gives of the overloads of the method (`for_new_method` of `TypeConstruction`). A body that is right for each overload is one of the type `a & b`, which would have it return what both overloads return. `a + b` has the parameters of `a & b`, but the result and the block of `a | b`: Steep means it so, as a body whose result depends on the overload of the call is not checked without checking it once for each. So `steep check` reports no error of these, each of which was run:

| Overloads | Body | What `a + b` allows |
| --- | --- | --- |
| `(Integer) -> Integer` and `(String) -> String` | `x.is_a?(Integer) ? "one" : 1` | it returns a `String` for an `Integer`: the result of `a + b` is that of either, `wider_returns` |
| `() { (Integer) -> void } -> void` and `() { (String) -> void } -> void` | `yield "text"` | a block of the first is given a `String`: the block of `a + b` takes the arguments of either, `block_wider` |

Steep 2.2.0 gives another type than the specification here too: it adds nil to the type of a parameter that one overload needs and the other does not have, of the method and of its block, which is not meant.

| Overloads | Body | What is wrong |
| --- | --- | --- |
| `(Integer) -> Integer` and `() -> Integer` | `def add(x = 0) = x + 1` | an error of a body that is right, as `x` is `Integer \| nil` |
| `() { (Integer) -> void } -> void` and `() { () -> void } -> void` | `yield nil` | no error, and a block of the first is given nil |

For the 20,000 pairs, Steep and `build` give the same `a + b` in the 2,289 where Steep adds no nil, and in the other 17,711 once the nil is taken out of the types of the parameters.

What the example leaves out: type parameters, `(?) -> T`, the positional parameters after a rest parameter, and the types of values other than unions of classes and `top`, so no class inherits another.

```bash
bundle exec exe/parfe check examples/steep_method_types/parfe.yml
bundle exec exe/parfe build examples/steep_method_types/parfe.yml
ruby examples/steep_method_types/build/loader.rb
```

## Changes of the bodies

Each row is one change of a body, and "Rejected by" is the clause of the first error that `parfe check` reports. The clauses are those of the implementations, which say how a result is made of its parts: a body that makes another type does not get as far as the lemma that shows the bounds of the specification. `test/examples_test.rb` checks the rows with ✓. "Steep" marks what Steep 2.2.0 does.

| File | Change | Rejected by |
| --- | --- | --- |
| `positional` | `union` loses the rest parameter after an optional one (Steep) ✓ | `ensures positional_united(p, q, result)` of `unite` |
| | `union` needs what one of the two needs | the same |
| | `union` needs the parameters that the other does not have | the same |
| | `intersection` leaves out an argument that one needs ✓ | `raises Apart when positional_apart(p, q)` of `intersect` |
| | `intersection` needs only what both need | `invariant ¬(tail is Required)` of `Optional` |
| | `intersection` takes the types of either | `ensures positional_intersected(p, q, result)` of `intersect` |
| `keyword` | `\|` needs what one of the two needs | `ensures result ≠ nil ⇒ keywords_united_at(self, other, x, result)` of `union_at` |
| | `\|` leaves out the rest of the other in the type of a keyword | the same |
| | `\|` leaves out the rest of the other | `keywords_united(p, q, r)` of `keywords_union_bounds`, which `\|` uses |
| | `&` needs only what both need | `ensures result ≠ nil ⇒ keywords_intersected_at(self, other, x, result)` of `intersection_at` |
| | `&` has a rest where one has it | `ensures keywords_intersected(self, other, result)` of `meet` |
| | `&` looks for the missing keywords of one only | `r = nil ⇔ keywords_apart(p, q)` of `keywords_intersection_bounds`, which `&` uses |
| `params` | `&` takes the keywords of the other only | `ensures result = nil ⇔ params_apart(self, other)` of `intersection` |
| `method_type` | `\|` keeps an optional block that the other does not take (Steep) ✓ | `ensures result ≠ nil ⇒ united(self, other, result)` of `union` |
| | `\|` gives the block `bot` as `self` where one has the type of it (Steep) ✓ | `ensures united_blocks(a, b, result)` of `united_block` |
| | `\|` is nil where the blocks have different numbers of parameters (Steep) ✓ | `ensures result = nil ⇔ no_union(self, other)` of `union` |
| | `\|` has no block where one needs it ✓ | the same |
| | `\|` accepts the calls of either | the same |
| | the block of `\|` is optional where one is | `ensures united_blocks(a, b, result)` of `united_block` |
| | the block of `\|` returns what either does | the same |
| | the block of `\|` is given what both are | the same |
| | `&` needs the block that the other does not take (Steep) ✓ | `ensures result ≠ nil ⇒ intersected(self, other, result)` of `intersection` |
| | `&` returns what either does | the same |
| | `&` gives the block `top` as `self` where one has the type of it (Steep) ✓ | `ensures result = nil ⇔ params_apart(…) ∨ …` of `intersected_block` |
| | the block of `&` is optional only where both are | `ensures result ≠ nil ⇒ intersected_blocks(a, b, result)` of `intersected_block` |
| `method_type` | `+` returns what both return, as `&` ✓ | `overloaded(a, b, r)` of `overload_bounds`, which `+` uses |
| | `+` takes the calls of both only, as `\|` ✓ | the same |
| | `+` needs the block that one has | the same |
| | the block of `+` is optional only where both are | the same |
| | the block of `+` takes the arguments of both only | the same |
| | the block of `+` has the `self` of both | the same |
| | the block of `+` returns what both return | the same |
