# RBS type names

How RBS resolves a type name, `RBS::Resolver::TypeNameResolver#resolve` of ruby/rbs master, and the name of a module, `#resolve_namespace`, with the aliases of modules, `module Foo = Bar`, and without the cache, and the names that a resolution looks up, `#resolve_with_dependencies`, which RBS keeps to resolve the name again after an edit of them. The specification says what a name means with rules, along the parts of the name, and the implementation is the one of RBS: a class name is resolved as a module, through the aliases, and the name of an interface or a type alias in the module that its namespace means, or in the innermost module of the context that declares it. A module name resolves the namespace, then the name in the module that the namespace means, follows an alias to its old name in the context of the alias, and stops at an alias that it has visited, which is a cycle. `parfe check` proves that the implementation gives what the rules say, with the lemmas of the implementation, and that an edit that leaves the names that `resolve_with_dependencies` returns as they were leaves what the name resolves to as it was.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/rbs/type_name_resolver.parfe` | a reviewer and the checker | `TypeName`, `Context`, `Alias`, `Resolution`, the rules `found`, `placed`, and `means`, `resolved`, the lemma `unchanged`, the contracts of `resolve`, `resolve_namespace`, and `resolve_with_dependencies`, and the rules that `depends_only` is written with |
| `src/rbs/type_name_resolver.parfeb` | the checker only | the bodies, and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which resolves eight names, and prints the names that two resolutions look up |

What the specification says:

- `found(d, a, ctx, x, k)`: where a relative name of one word is, in the innermost module of the context that has it, or at the root. A module of the context that RBS does not declare, `false` in RBS and nil here, has none.
- `placed(d, a, name, ctx)`: where a name is. An absolute name of one word is at the root, a relative one is where it is found, and a name with a namespace is in the module that the namespace means.
- `means(d, a, name, ctx)`: the declared class, module, interface, or type alias where the name is, or what the old name of the alias there means in the context of the alias.
- `placed` and `means` are `least function`s that call each other: their values are what their rules derive, and nil where no rule does, so a name that leads to an alias that it goes through again means nothing, without a rule for cycles.
- The rules are the same for every kind of name. The invariant says that an alias is the name of a module, so the name of an interface or a type alias means the declared one where it is, which is what RBS looks up without the aliases.
- `resolved(d, a, name, ctx)` is a declared absolute name itself, as the first lines of RBS take it, and what `means` says of any other name, nil included. `resolve` and `resolve_namespace` return it, and `resolve_with_dependencies` returns it with the names that it looks up, a `Resolution`. `resolve_namespace` takes the name of a class or a module, where RBS raises otherwise.
- `unchanged` says what the names are for: of two environments, `d` and `a`, and `d2` and `a2`, where each name of a set `s` is declared in both or in neither and has the same alias in both, or none, a name that `depends_only` on `s` in the first resolves to the same in both. `resolve_with_dependencies` ensures that its name `depends_only` on its names, so an edit that leaves them as they were, whatever it does to other names, leaves what the name resolves to as it was. Names that are not declared are among them, as the declaration of one of them can change the answer.
- `depends_only` is written with rules that the proofs read: `placed_from` and `means_from`, `placed` and `means` as RBS goes, without the set `v` of the aliases that it is resolving, which stops at a cycle, and `found_within`, `placed_within`, and `means_within`, which hold where that resolution looks up only names of `s`, with a rule for each step of it. A reviewer does not need to read them: the method is proved to return names of which `depends_only` holds, and `unchanged` is proved of any set of which it holds, so a definition that said too little or too much would fail one of the two proofs.

What proves it:

- The private methods have contracts over `found`, and over `placed_from` and `means_from`, which do not go through the visited aliases: each body is proved against them with the rules of the calls that it makes, as `resolve_namespace0` of a name with a namespace returns what the name means in the module that the recursive call returns, and `resolve_type_name`, which looks for declared names only, returns what `found` says, as the invariant says that no alias is the name of an interface or a type alias.
- `unvisited` proves that `means_from` with no visited aliases is `means`, by two lemmas. `means_sound` shows that what a name means through the aliases that are not visited is what it means, by induction on the derivations of `means_from`. `means_complete` shows the other way, by induction on the derivations of `means`, for a set of visited aliases that the name does not go through, which the least predicate `reaches` says. `resolve0` uses it of the name of a class and of the namespace of another name.
- `no_cycle` is why stopping at a visited alias leaves out no module: a name that means a module does not go through an alias whose old name goes through the alias again. Its proof is an induction on the derivations of `means`: if the old name of `x` went through `x`, the derivation of what the old name means would have its own derivation inside it, which is smaller, and the lemma of that one says that it does not go through `x`.
- The private methods take the names that the resolution has looked up, `names`, as those of RBS take the array that they add to, and return a `Resolution` with them and the names that they look up, which their contracts say with `found_within` and `means_within`. Where a method looks up a name after a call, its derivation of `means_within` from the call is of fewer names than it returns: `means_more`, `placed_more`, and `found_more` show that it holds of any set that has them, by induction on the derivations, and the methods use them in four places.
- `unchanged` is proved by `means_same`, `placed_same`, and `found_same`, by induction on the derivations of `means_within`, `placed_within`, and `found_within`: each name that the resolution looks up is declared in both environments or in neither, and has the same alias, so it goes the same way in both, and `means_from` with no visited aliases is the same, which is `means` in both by `unvisited`.
- The proofs name no heights of derivations and have no case analysis by rule: a proof knows which rules can derive a call by the terms of `means` and `placed` of its arguments, and a quantifier over the visited aliases has the terms of `reaches` of the members that it is written for. They name the alias that a name goes through, and its old name and context, with `let`.

The rules were also compared with RBS master's own `resolve` and `resolve_namespace`, run on 1,000 random environments with classes, interfaces, type aliases, aliases that go through each other, and contexts with modules that RBS does not declare: the 545,244 answers are the same. The Ruby that `parfe build` writes of the implementation was compared with RBS master's `resolve_with_dependencies` on 300 such environments: the 107,744 answers are the same, and so are the sets of names, 332,571 of them. In RBS master, 77,170 random edits of other names than those it returned left its answer as it was.

How it differs from RBS:

- A type name is a `data` whose namespace is a type name, `TypeName(TypeName(nil, :Foo, true, :class), :Bar, true, :class)` for `::Foo::Bar`, in place of `Namespace(path: [:Foo], absolute: true)` and the name: the proofs know the contracts of `Hash` and `Set` only of keys that are compared by identity, and an array is compared by its elements. A `data` of symbols, booleans, and such `data` is.
- What a name names, its `kind`, is a field, where RBS reads it from the first letter of the name, so a `TypeName` can have a kind that its name does not.
- A context is a `Context`, of the innermost module, or nil for one that RBS does not declare, and the context around it.
- `normalize_namespace` passes a copy of `visited` with the alias, where RBS adds it and takes it away in `ensure`.
- The names are a `Set`, where RBS has an `Array` with the names in the order that it looks them up, some more than once. A method adds them to a copy of the set that it takes, as a method without `modifies` changes only the objects that it creates, and returns the copy in a `Resolution`, where RBS adds them to the array that it takes, and returns the name.
- An absolute name of one word is looked up at the root by `resolve_head_namespace` without a context, where RBS writes the same two lookups in `resolve_namespace0`.
- `aliases.key?(name)` is `@aliases[name] != nil`: the contract of `Hash#key?` says that it is true of the keys of `entries`, and a key of a `Hash` can have nil.
- RBS returns `false` of a cycle, and nil here. The cache and the error of a context that is not normalized are left out. The module of a context is in the names, as RBS looks it up to raise that error, though what a name resolves to here does not depend on it.

The methods end, as their `decreases` say. `resolve_type_name` and `resolve_head_namespace` call themselves with the context around, `decreases context`, a value of a `data` whose field is smaller, and `Names.show` of `main.parfeb` with the namespace. `resolve_namespace0` and `normalize_namespace` call each other: `normalize_namespace` adds an alias that is not visited, so fewer aliases are left, and `resolve_namespace0` calls itself with its namespace or calls `normalize_namespace`, which has 0 where it has 1: `decreases aliases.keys - visited->elements, 1, type_name` and `decreases aliases.keys - visited->elements, 0, type_name`. A body that does not stop at a visited alias recurses forever on a cycle, and is rejected by the `decreases` of `normalize_namespace` too, as by its postcondition.

```bash
bundle exec exe/parfe check examples/rbs_type_names/parfe.yml
bundle exec exe/parfe build examples/rbs_type_names/parfe.yml
ruby examples/rbs_type_names/build/loader.rb
```

## Changes of the bodies

Each row is one change of `type_name_resolver.parfeb`, which `parfe check` rejects, and "Rejected by" is the clause of the first error that it reports. `test/examples_test.rb` checks the rows marked with ✓; checking each takes about a minute, as does checking the example.

| Change | Rejected by | Tested |
| --- | --- | --- |
| looks the first word up at the root before the modules of the context | `ensures result.type_name = found(declared, aliases, context, head, kind)` of `resolve_head_namespace` | |
| does not follow an alias of the first word | `ensures result.type_name = means_from(declared, aliases, type_name, context, visited->elements)` of `resolve_namespace0` | |
| does not look for an alias at the root | the first postcondition of `resolve_head_namespace` | |
| does not stop at a visited alias | `ensures result.type_name = (if type_name ∈ visited->elements then nil else means_from(…))` of `normalize_namespace` | |
| does not add the alias to the visited ones | the same postcondition | ✓ |
| answers the alias in place of what its old name means | the first postcondition of `resolve_namespace0` | |
| resolves the old name in the context of the name, not of the alias | `requires aliases[type_name] = Alias(rhs, context) ∧ type_name ∉ declared` of `normalize_namespace` | |
| takes a declared relative name as itself | `ensures result = resolved(declared, aliases, type_name, context)` of `resolve` | ✓ |
| looks the name of a module up in its namespace as it is written, not in the module that the namespace means | the first postcondition of `resolve_namespace0` | |
| looks the name of an interface up in its namespace as it is written | `ensures result.type_name = means(declared, aliases, type_name, context)` of `resolve0` | |
| resolves the name of a class as that of an interface, without the aliases | the same postcondition of `resolve0` | |
| looks an absolute name of an interface up in the context, as RBS 3.10.0 does | the same postcondition of `resolve0` | |
| stops at a module of the context that RBS does not declare | `ensures result.type_name = found(declared, aliases, context, name, kind)` of `resolve_type_name` | ✓ |
| looks the name of an interface up at the root before the modules of the context | the same postcondition of `resolve_type_name` | |
| does not record a name that a module of the context does not declare | `ensures found_within(declared, aliases, result.names->elements′, context, name, kind)` of `resolve_type_name` | ✓ |
| does not record the name at the root where it is not declared | the same postcondition of `resolve_type_name` | |
| does not record an alias of the first word that it goes through | `ensures result.type_name ≠ nil ⇒ … ∧ result.type_name ∈ result.names->elements′` of `resolve_head_namespace` | |
| does not record the absolute name, which the callers look up | `ensures type_name.absolute ⇒ type_name ∈ result.names->elements′` of `resolve0` | |
| does not record the name in the module that the namespace means | `ensures means_within(declared, aliases, result.names->elements′, type_name, context, visited->elements)` of `resolve_namespace0` | |
| does not record the names that the old name of an alias looks up | `ensures type_name ∉ visited->elements ⇒ means_within(…)` of `normalize_namespace` | |
