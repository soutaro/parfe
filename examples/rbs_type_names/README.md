# RBS type names

How RBS resolves a type name, `RBS::Resolver::TypeNameResolver#resolve` of ruby/rbs master, and the name of a module, `#resolve_namespace`, with the aliases of modules, `module Foo = Bar`, and without the cache. The specification says what a name means with rules, along the parts of the name, and the implementation is the one of RBS: a class name is resolved as a module, through the aliases, and the name of an interface or a type alias in the module that its namespace means, or in the innermost module of the context that declares it. A module name resolves the namespace, then the name in the module that the namespace means, follows an alias to its old name in the context of the alias, and stops at an alias that it has visited, which is a cycle. `roupe check` proves that the implementation gives what the rules say, with the lemmas of the implementation.

| File | Read by | What it has |
| --- | --- | --- |
| `src/rbs/type_name_resolver.roupe` | a reviewer and the checker | `TypeName`, `Context`, `Alias`, the rules `found`, `placed`, and `means`, and the contracts of `resolve` and `resolve_namespace` |
| `src/rbs/type_name_resolver.roupeb` | the checker only | the bodies, the rules that do not go through the visited aliases, and the lemmas that link them to `means` |
| `src/main.roupeb` | the checker only | the program, which resolves eight names |

What the specification says:

- `found(d, a, ctx, x, k)`: where a relative name of one word is, in the innermost module of the context that has it, or at the root. A module of the context that RBS does not declare, `false` in RBS and nil here, has none.
- `placed(d, a, name, ctx)`: where a name is. An absolute name of one word is at the root, a relative one is where it is found, and a name with a namespace is in the module that the namespace means.
- `means(d, a, name, ctx)`: the declared class, module, interface, or type alias where the name is, or what the old name of the alias there means in the context of the alias.
- `placed` and `means` are `least function`s that call each other: their values are what their rules derive, and nil where no rule does, so a name that leads to an alias that it goes through again means nothing, without a rule for cycles.
- The rules are the same for every kind of name. The invariant says that an alias is the name of a module, so the name of an interface or a type alias means the declared one where it is, which is what RBS looks up without the aliases.
- `resolve` and `resolve_namespace` return a declared absolute name itself, as the first lines of RBS do, and what `means` says of any other name, nil included. `resolve_namespace` takes the name of a class or a module, where RBS raises otherwise.

What proves it:

- The private methods have contracts over `found`, and over `placed_from` and `means_from`, the same rules with the set `v` of the visited aliases, which they do not go through: each body is proved against them with the rules of the calls that it makes, as `resolve_namespace0` of a name with a namespace returns what the name means in the module that the recursive call returns, and `resolve_type_name`, which looks for declared names only, returns what `found` says, as the invariant says that no alias is the name of an interface or a type alias.
- `unvisited` proves that `means_from` with no visited aliases is `means`, by two lemmas. `means_sound` shows that what a name means through the aliases that are not visited is what it means, by induction on the derivations of `means_from`. `means_complete` shows the other way, by induction on the derivations of `means`, for a set of visited aliases that the name does not go through, which the least predicate `reaches` says. `resolve0` uses it of the name of a class and of the namespace of another name.
- `no_cycle` is why stopping at a visited alias leaves out no module: a name that means a module does not go through an alias whose old name goes through the alias again. Its proof is an induction on the derivations of `means`: if the old name of `x` went through `x`, the derivation of what the old name means would have its own derivation inside it, which is smaller, and the lemma of that one says that it does not go through `x`.
- The proofs name no heights of derivations and have no case analysis by rule: a proof knows which rules can derive a call by the terms of `means` and `placed` of its arguments, and a quantifier over the visited aliases has the terms of `reaches` of the members that it is written for. They name the alias that a name goes through, and its old name and context, with `let`.

The rules were also compared with RBS master's own `resolve` and `resolve_namespace`, run on 1,000 random environments with classes, interfaces, type aliases, aliases that go through each other, and contexts with modules that RBS does not declare: the 545,244 answers are the same.

How it differs from RBS:

- A type name is a `data` whose namespace is a type name, `TypeName(TypeName(nil, :Foo, true, :class), :Bar, true, :class)` for `::Foo::Bar`, in place of `Namespace(path: [:Foo], absolute: true)` and the name: the proofs know the contracts of `Hash` and `Set` only of keys that are compared by identity, and an array is compared by its elements. A `data` of symbols, booleans, and such `data` is.
- What a name names, its `kind`, is a field, where RBS reads it from the first letter of the name, so a `TypeName` can have a kind that its name does not.
- A context is a `Context`, of the innermost module, or nil for one that RBS does not declare, and the context around it.
- `normalize_namespace` passes a copy of `visited` with the alias, where RBS adds it and takes it away in `ensure`.
- `aliases.key?(name)` is `@aliases[name] != nil`: the contract of `Hash#key?` says that it is true of the keys of `entries`, and a key of a `Hash` can have nil.
- RBS returns `false` of a cycle, and nil here. The cache, `resolve_with_dependencies` and the record of the names that a resolution reads, and the error of a context that is not normalized are left out.

What is not proved: that the methods end. Roupe proves what a method returns where it returns, so a body that does not keep `visited` and recurses forever on a cycle would be proved against contracts written with `means` in place of `means_from`. The contracts with `means_from` are what make the bodies keep `visited`.

```bash
bundle exec exe/roupe check examples/rbs_type_names/roupe.yml
bundle exec exe/roupe build examples/rbs_type_names/roupe.yml
ruby examples/rbs_type_names/build/loader.rb
```

## Changes of the bodies

Each row is one change of `type_name_resolver.roupeb`, which `roupe check` rejects, and "Rejected by" is the clause of the first error that it reports. `test/examples_test.rb` checks the rows marked with ✓; checking each takes about 25 seconds.

| Change | Rejected by | Tested |
| --- | --- | --- |
| looks the first word up at the root before the modules of the context | `ensures result = found(declared, aliases, context, head, kind)` of `resolve_head_namespace` | |
| does not follow an alias of the first word | `ensures result = means_from(declared, aliases, type_name, context, visited.elements)` of `resolve_namespace0` | ✓ |
| does not look for an alias at the root | the same postcondition | |
| does not stop at a visited alias | the postcondition of `normalize_namespace` | |
| does not add the alias to the visited ones | the postcondition of `normalize_namespace` | ✓ |
| answers the alias in place of what its old name means | the postcondition of `resolve_namespace0` | |
| resolves the old name in the context of the name, not of the alias | `requires aliases[type_name] = Alias(rhs, context) ∧ type_name ∉ declared` of `normalize_namespace` | |
| takes a declared relative name as itself | `ensures ¬(type_name.absolute ∧ type_name ∈ declared) ⇒ result = means(declared, aliases, type_name, context)` of `resolve` | ✓ |
| looks the name of a module up in its namespace as it is written, not in the module that the namespace means | the postcondition of `resolve_namespace0` | |
| looks the name of an interface up in its namespace as it is written | `ensures result = means(declared, aliases, type_name, context)` of `resolve0` | |
| resolves the name of a class as that of an interface, without the aliases | the postcondition of `resolve0` | |
| looks an absolute name of an interface up in the context, as RBS 3.10.0 does | the postcondition of `resolve0` | |
| stops at a module of the context that RBS does not declare | `ensures result = found(declared, aliases, context, name, kind)` of `resolve_type_name` | ✓ |
| looks the name of an interface up at the root before the modules of the context | the postcondition of `resolve_type_name` | |
