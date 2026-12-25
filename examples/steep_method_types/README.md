# Method types of Steep

The unions and the intersections of the types of methods, `a | b` and `a & b`, as Steep has them in `Steep::Interface::MethodType`: a method that is one of `a` or one of `b` is of the type `a | b`, which Steep gives the methods of an object of a union type. `parfe check` proves that `a | b` is the least type of which `a` and `b` are both subtypes, that `a & b` is the greatest that is a subtype of both, and that each is nil only where no such type is.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/steep/method_type.parfe` | a reviewer and the checker | `MethodType` with its block, the subtyping of method types, `\|` and `&`, and the lemmas that say what the two are |
| `spec/steep/params.parfe` | a reviewer and the checker | the parameters, the positional ones and the keywords |
| `spec/steep/positional.parfe` | a reviewer and the checker | the positional parameters, a linked list as in Steep |
| `spec/steep/keyword.parfe` | a reviewer and the checker | the keyword parameters |
| `spec/steep/types.parfe` | a reviewer and the checker | the types of the values: `top`, or the names of some classes, so that `\|` of them is `∪` and `&` is `∩` |
| `src/steep/*.parfeb` | the checker only | the bodies, the proofs, and `Writer`, which writes the types as text |
| `src/main.parfeb` | the checker only | the program, which prints `a \| b` and `a & b` of four pairs |

What the specification says:

- `subtype(a, b)` is `a <: b`, in the terms of the two types: `params_covers`, the types of the results, and `block_below`. Four lemmas say what it is good for, in the terms of calls. A method of the type `a` accepts every call that `b` does, `subtype_accepts`, returns what `b` says, `subtype_returns`, gives the block only what `b` says, `subtype_yields`, and takes what a block of `b` returns, `subtype_takes`.
- `accepts(m, args, names, block)` is whether a call can have the positional arguments, objects of the classes `args`, the keywords `names`, and a block or none.
- `united(a, b, r)` and `intersected(a, b, r)` say what `a | b` and `a & b` are, part by part, and `|` and `&` return such a type. The lemmas say what that comes to: `union_above` and `union_least`, and `intersection_below` and `intersection_greatest`.
- `union_accepts`: the calls that `a | b` accepts are those that both `a` and `b` do, and no others.
- `a | b` is nil where `no_union(a, b)`: one needs an argument or a block that the other does not take. `no_union_above` says that no type is above both then, and `no_union_calls` that no call is one of both. `no_intersection_below` says the same of `a & b`, which is nil where the blocks have no type in common.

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

What the example leaves out: type parameters, `(?) -> T`, the positional parameters after a rest parameter, `+`, which Steep uses for overloads, and the types of values other than unions of classes and `top`, so no class inherits another.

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
