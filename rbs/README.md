# RBS in Parfe

The [rbs gem](https://github.com/ruby/rbs), ported to Parfe one class at a time. The goal is a gem that takes the place of `rbs`, with specifications that its bodies are proved to meet. The version is 4.4.0.

## Layout

- `spec/` and `src/`: the specifications and the bodies, in Parfe. `parfe build rbs/parfe.yml` compiles them to `build/`, which is not committed.
- `extern/`: the classes that the port names and does not have: those of the gem, as `RBS::Location`, which the extension of the gem makes, and those of the gems that it requires, as `Prism::Location`.
- `lib/`: the files that take the place of those of the gem of the same names. Put before `lib` of the gem on the load path, `-Irbs/lib`, `require "rbs"` loads these classes and the rest of the gem. Each requires the compiled class and adds what the callers of the gem expect that Parfe does not write, in plain Ruby that no proof reads: keep it small. It converts the arguments and calls the port, and decides and computes nothing; a class of `spec/` and `src/` is written as it is proved well, which can be another shape than that of the gem, unless the callers of the gem read its shape, as they do that of the types by `case`.
- `bin/test`: runs the tests of the gem with the files of the gem and with those of the port, and compares the results.

The compiled Ruby needs `Data`, of Ruby 3.2.

## What is ported

| Class | What its specification says | What `lib/` adds |
| --- | --- | --- |
| `RBS::Namespace` | The names of each result, and whether it is absolute; not what `parse` reads and `to_s` writes | Interning, `==` and `hash` that are computed once, the `new(path:, absolute:)` of the gem, `ascend` without a block, `Marshal` |
| `RBS::TypeName` | The namespace, the name, and the kind of each result; not what `parse` reads and `to_s` writes | Interning, `==` and `hash` that are computed once, `new` without `kind`, `to_json`, `Marshal` |
| `RBS::Resolver::TypeNameResolver` | What a name resolves to, by rules of the parts of the name, with the aliases of modules, and that it depends only on the names that `resolve_with_dependencies` gives; not when `resolve_namespace` gives `false` and not nil | The contexts and the aliases of the gem, which are arrays, the results as `[type_name, names]`, the cache, `build` |
| `RBS::AST::Directives` | The fields of `Use`, of its clauses, and of `ResolveTypeNames`, which are what `new` is given | Nothing |
| `RBS::Environment::UseMap` | The type name that the clauses of `use` give a name, by rules of its namespace, what each clause adds, and that the type names are absolute; the type names of each namespace of the table | `Table#children` as sets |
| `RBS::Buffer` | The lines of a text, `Buffer::Lines`, as the offsets where they begin and end, in their order, from 0 and within the text; the line and the column of a position, which are the first line that does not end before it and the position from where that line begins, and the position of a line and a column; that a buffer of lines of another is deeper than it, so the way to the top buffer ends. Not where the lines of a text end, and not what the methods of a buffer give of its lines, as `pos_to_loc`, each of which is one call of a method of `Buffer::Lines` | Nothing |
| `RBS::Types` | The types as values that do not change, a `data` for each, in the union `Types::t`: their fields, that two are equal wherever they are written, and what `sub` gives of a type, of a function, and of a block, but of the types in a record. Not yet what the other methods give of a type with types in it, as `free_variables` and `to_s` | `free_variables` without a set, `each_type`, `map_type`, and `each_param` without a block, `to_json`, `Variable.fresh`, `Record.new(fields:)`, `update` of the functions, the `required` of a block as a boolean, `Literal.unescape_string` |
| `RBS::Substitution` | The substitution as a value of the specifications, `value(s)`, with the types of the variables, of `instance`, and of `class`: what `add` and the writers change of it, what `apply` gives of a type, and the substitution that `without` gives | `mapping`, `build` with a block |
| `RBS::AST::TypeParam` | A type parameter as a value that does not change: its fields, the bounds that are of a class or an interface, what `unchecked!` gives, the parameters that `rename` gives, with the type variables of the new names in their bounds and their default types, the substitution of `application`, with the arguments, `untyped`, and the default types, the arguments of `normalize_args` but those that are default types, and what `map_type` and `resolve_variables` keep of the parameters. Not the types that those two give, and not `validate` | The `new(upper_bound:, lower_bound:)` of the gem, `unchecked` and `unchecked!` of any value, `to_json` |
| `RBS::MethodType` | A method type as a value that does not change: its fields, the names of its type parameters, what `sub` gives, with the types of the substitution but for its type parameters, in the bounds and the default types of the parameters too, and what `map_type` and `map_type_bound` keep of it. Not the types that those two give, and not `free_variables` | `free_variables` without a set, `each_type` without a block, `update`, `to_json` |

A namespace is the one around it and its last name, and not the array of its names, as in the gem: a proof knows the entries of a `Hash` whose keys are compared by identity, as such a `data` is, and type names are the keys of most of the tables of the gem.

What a type name names is read from the first letter of its name, which a formula does not say. A namespace is of a class or a module, so the specifications say that the type name of a namespace names one, and `Namespace#to_type_name` stops the program for another name.

A buffer reads the lines of its content where they are first asked for, and keeps them, and it keeps the offsets in characters that it has counted. `Buffer#line_table` and `Buffer#character_offset` are `trusted`, and do not say in `modifies` that they keep them, as the content does not change after it, and `parfe review` lists them: so the methods of a buffer have no `modifies`, and their contracts do not say what they give of the lines, which a contract does not read from a method that is not a formula.

What those methods compute is in methods that are not `trusted`, which are proved. `pos_to_loc` is `loc` of the lines and `loc_to_pos` is `pos`, whose contracts say the line and the column, and `Lines.of` gives lines that begin at 0 and end within the text. The offsets in characters are counted by an object that keeps the offsets that it knows in order, and counts from the nearest of them that is not after an offset. What is not proved: that `Lines.of` splits the text where its lines end, which a `text` has no way to say; the ranges of the lines, and the position in a parent, which is read from the range of a line, as a contract does not read a `Range`; the text of a buffer of lines; and the number of the characters of bytes.

A type is a `data`, and `Types::Bases::Base` is a module that the base types mix in, where the gem has a class that they inherit: so `is_a?(Types::Bases::Base)` is what it was, and a type is a value that the contracts write, as `Types::Variable(:T, nil)`. The modules of the gem, `NoFreeVariables`, `NoSubst`, `NoTypeName`, `EmptyEachType`, and `Application`, have the methods that those of the gem have, and say what mixes them in, `self :: t`, so a type has each of its methods from the module or the class that the gem has it from. The methods that walk a type end by the types in it, `decreases self`, which are in frozen arrays and in frozen hashes: those of `Function` walk its parameters themselves where the gem calls `map_type`, `each_type`, or `each_param` with a block, as the types that those give a block are not known to be of the function. What `sub` gives is what the measure `substituted` of the specification says: the type with the types of the substitution for its type variables, for `instance`, and for `class`, through the type arguments, the tuples, the unions, the intersections, the optional types, and the procs, with the parameters of their functions, by their places and by their keywords, their blocks, and their `self` types; of a record it says only that the result is one too, as the keys of a record can be strings, and a proof does not know the entries of a hash with such keys. The bodies make the arrays and the hashes by `Types::Substituting`, a module that the gem does not have, where the gem calls `map` and `transform_values` with a block; a proof does not know that the keys of a hash are different, so `Substituting.keywords` raises where a hash gives a key twice, which it does not. Two types are compared without their locations, as in the gem, by `==` of each `data`.

A type parameter and a method type are `data` too, where the gem has classes whose objects can change: a contract writes the parameter that a method gives, as `unchecked!` does, and the parameters of a method type are a frozen array. `TypeParam.subst_var` says `decreases trusted`, which `parfe review` lists: it calls itself in the block of `map_type` of a type, which does not say that the types that it gives its block are those in the type. What `MethodType#sub`, `TypeParam.rename`, and `TypeParam.application` give is said by the measures of `substituted`: `application` gives the type parameters without a default type the first arguments and the others those after them, `untyped` to one without an argument and a default type, and to the others their default types, with the arguments of the first and `untyped` for the others in them, and the measure `applied` says so of parameters with one name too, where the last gives the type. `normalize_args` says the arguments and `untyped`, and not the default types, which are those of the substitution of `application`: `substituted` is a relation, as a measure does not write an array of types, so a contract does not name the types of that substitution. `Substitution#apply` says by its formula the type that a substitution gives a type, and `Substitution#without` says its substitution by it: the variables that it gives types are those of this one but the variables that it is given, and it gives them, `instance`, and `class` what this one does. A call of `without` does not know what its rest parameter is given, so `MethodType#sub` calls `Substitution#except`, which takes the names as an array, and says the same as one map, `mapping - set_of(vars->elements)`, which the measure `substituted` takes.

`lib/rbs/prototype/rb.rb`, `helpers.rb`, and `rbi.rb` are the files of the gem with three methods written again, which add the parameters of a function to a `Types::Function::Builder`, and the arguments of a type to an array, where those of the gem add them to a type after they make it. `lib/rbs/prototype/runtime.rb` is the file of the gem with `merge_rbs` written again, which makes a method type of a class that writes its source, where that of the gem gives the method type a `to_s` of its own after it makes it.

## What differs from the gem

- `Namespace#to_type_name` raises for a namespace whose last name is not the name of a class or a module, as `::foo::`, and so does `TypeNameResolver` for a name in such a namespace, as `foo::Bar`. The gem gives the name of a type alias `::foo`, and resolves `foo::Bar` to nothing. The parser reads no such name.
- `TypeNameResolver#resolve_namespace` gives `false` for an alias that leads to itself, as its signature says. The gem gives nil where `resolve` or `resolve_with_dependencies` of the name in the context is in its cache.
- `TypeNameResolver#resolve_with_dependencies` gives the names without duplicates, in the order that the gem looks them up, and the result is frozen for a declared absolute name too.
- `TypeNameResolver.new` raises `ArgumentError` for an alias of a declared name, or of the name of an interface or a type alias, which `Environment` does not make.
- `TypeNameResolver` has no `all_names`, `aliases`, and `cache`, which the signature of the gem has as private.
- `RBS::Resolver` has `Context`, `Alias`, and `Resolution`, which the port reads in the place of the arrays.
- `UseMap::Table` keeps the type names of a namespace as a list, `Table::Children`, which `children_of` gives. `children` makes the sets of the gem at each call, and a change of them is not one of the table.
- `Buffer` reads the lines of its content where they are first asked for, as the gem does, and keeps them as a `Buffer::Lines`, which `line_table` gives; `depth` is the number of the buffers that its lines are taken through. `ranges` is frozen, and so is the `parent` of a buffer that `sub_buffer` makes.
- `Buffer.new` without a name and a parent makes a buffer of the content with no name. The gem makes one whose content is nil.
- `Buffer#parent_position` raises `RuntimeError` for a position of a line that the parent has no range of, and for a range without a beginning, where the gem raises `NoMethodError`.
- A type does not change after it is made: its arrays and hashes are frozen, as `args` of `Types::ClassInstance` and `required_positionals` of `Types::Function`, where the gem has arrays that its `prototype` adds to. `Types::Function::Builder`, which the gem does not have, takes the parameters of a function one after another, and `to_function` gives the function of them.
- `Types::Record` keeps `all_fields`, and `fields` and `optional_fields` are computed from it at each call.
- A method of a type that makes a type of its class names the class, where the gem writes `self.class.new`: a class that inherits a type of the gem gets one of its own class from `sub`, and of the port the type that it inherits. The gem has no such class.
- `inspect` of a type is that of a `Data`, `#<data RBS::Types::Variable name=:T, location=nil>`.
- A type parameter does not change after it is made: `TypeParam#unchecked!` gives another parameter, where that of the gem changes its own and gives it. The gem calls it only on a parameter that it has just made. `unchecked?` is `true` or `false`, where that of the gem is the value that `new` was given.
- A method type does not change after it is made, and its `type_params` are frozen: `MethodType.new` freezes the array that it is given. `update` without a field gives the method type itself, where that of the gem gives a copy.
- `MethodType#sub` and `TypeParam.rename` replace a bound or a default type that is a type variable, as `T` of `[S < T]` and of `[S = T]`. The gem leaves it, as it replaces the types that the bound is written with and not the bound: so the gem reports `class Foo[A, B = A]` and `class Foo[X, Y = X]` as declarations with different parameters, and the port does not.
- `Substitution#except`, which the gem does not have, is `without` of the names of an array.
- `MethodType#eql?` and `hash` are those of a `Data`, of the fields with the location, where those of the gem are of the object: two method types that are made of the same values are one key of a hash.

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
