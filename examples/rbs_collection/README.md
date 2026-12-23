# RBS collection

The libraries that `rbs collection` of ruby/rbs writes to `rbs_collection.lock.yaml`, `RBS::Collection::Config::LockfileGenerator` of rbs 4.3.0: the libraries that the project names, the libraries that they need, and the RBS of each, with its source and its version. The specification does not say how they are found. It says what a lockfile is: nothing is missing, nothing is there without a reason, and each library has the RBS of the best version. A project has one such set of libraries, which a lemma of the specification says, so the lockfile does not depend on the order of the gems, and a lockfile that is generated again is the same. The implementation is the one of RBS: it reaches a library, and then the libraries that it needs, one after another. `parfe check` proves that what it returns is a lockfile.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/rbs/collection.parfe` | a reviewer and the checker | `Spec`, `Signature`, `Project`, `Locked`, `Library`, and `Lockfile` with its invariants, `needs`, `closed`, `founded`, `chosen`, and `best`, the lemma `same`, and the contract of `generate` |
| `src/rbs/collection.parfeb` | the checker only | the bodies, and the measures and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which prints the lockfiles of three projects |

What the specification says:

- A `Project` is what `rbs collection` reads. `roots` are the libraries that Gemfile and `rbs_collection.yaml` name, and `ignored` those with `ignore: true`. `gems` are the gems of Gemfile.lock, each a `Spec` with its version and the gems that it depends on. `signatures` are the RBS of the libraries that have one, each a `Signature` with its source, `:stdlib` for the standard libraries of rbs-gem, the versions that the source has, and the libraries that its `manifest.yaml` names.
- `needs(p, x)` is the set of the libraries that a library needs: those of the `manifest.yaml` of its RBS, and the gems that its gem depends on, but those of a library whose RBS is of the standard libraries of rbs-gem. It is the one place that says which dependencies count. So the lockfile of a project with rdoc, whose RBS is of the standard libraries, has rdoc only, and not the gems that Gemfile.lock says that rdoc depends on. The rule is provisional: the other one is `manifest(p, x) ∪ dependencies(p, x)` of every library.
- `closed` says that nothing is missing: a lockfile has the libraries that the project names, and those that its libraries need, but the ignored ones.
- `founded` says that nothing is there without a reason. Each `Library` has why it is there: `by`, the library that needs it, or nil of one that the project names, and `depth`, which is larger than that of `by`. So the reasons do not go around, and each library is reached from one that the project names.
- `chosen` says which RBS each library has: that of its source, of the version that `best` says, the newest that is not newer than the gem of Gemfile.lock, the oldest where all are newer, and the newest of a library that Gemfile.lock does not have. A library that no source has the RBS of is in the lockfile without one, as what it needs counts.
- A `Lockfile` has a project and libraries of which the three hold, which its invariants say, and `generate` returns one of the project that it is given: `ensures result.project = project`.
- `same` says that a library of a lockfile of a project is of every lockfile of the project, with the same RBS. So the three properties leave one answer, whatever the implementation does.

What proves it:

- `assign` reaches a library: it returns the libraries that it is given where the library is ignored or is one of them, and else adds it, with `entered`, and reaches each of the libraries that `needed` gives, which are `needs` of it. It ends, as the libraries with a gem or with RBS that are not reached yet, `known(project) - reached.libraries.entries.keys`, are fewer at each call: a library with neither needs nothing.
- `Reached`, the libraries that are reached, has `founded` and `chosen` as its invariants, which `entered` proves of the libraries with one more. `closed` does not hold until the end: `assign` says `settled`, that the libraries that it added have what they need, and `settled_more` and `settled_with` put the rounds of its loop together.
- `generate` reaches the libraries that the project names, and `closed_of` says that the libraries are `closed` after the last.
- `same` is proved with `least`, by induction on the depth of a library: a library with a reason is of every closed set, as the library that needs it is. `picked_once` says that two RBS that `picked` holds of are the same.

How it differs from RBS:

- The versions are integers, a library has one `manifest.yaml` for its versions, and the sources are names. The lockfile has the libraries without RBS too, which the file of RBS does not list.
- A library has the RBS of one source, by its name. RBS takes the RBS of the standard libraries for a library that a `manifest.yaml` names, and that of the first source that has it for a gem, so a library that is reached both ways has the RBS of the way that comes first.
- RBS generates the lockfile of a project that has one from it. With the lockfile of a project with rdoc, the second `rbs collection install` of rbs 4.3.0 adds the gems that rdoc depends on, and `rbs collection update` removes them again. The specification is of a project without a lockfile, as `update` reads it.
- `ignore: true` is of every library. RBS does not look at it for a library that a `manifest.yaml` names.
- A library that is reached is not reached again, with RBS or without. RBS keeps only the libraries with RBS, so it follows a gem without RBS each time that a gem depends on it.
- `assign` is `assign_gem` and `assign_stdlib` of RBS in one, and returns the libraries, where RBS changes the lockfile. The gems that replace standard libraries, with their warnings, and what is installed are left out.

What the checker proves and what it does not, of what was tried:

- What a library needs is a set of each library, `needs(p, x)`, and not a set of the dependencies of all, `Dependency(from, to, kind)`, with `∃ d ∈ p.dependencies.elements. d.from = x ∧ d.to = y`. Each `∃` of the facts gives a new member, and the checker writes each `∀` over a set or a map for each value that the query looks up, so the queries grew to megabytes, and Z3 took ten seconds or more for them.
- `founded` has the reason of each library in the lockfile. A least predicate, "the project names it, or a library that is reached needs it", has a variable that only its premises name, which is not supported yet.
- `entered` proves `founded` of the libraries with one more where `new` makes them, and says what it adds with the keys, `result.libraries.entries.keys ⊆ reached.libraries.entries.keys ∪ {name}`, which Z3 reads without a quantifier.
- A measure for the invariant of each loop, and a lemma for its round, as in `examples/topological_sort`.

```bash
bundle exec exe/parfe check examples/rbs_collection/parfe.yml
bundle exec exe/parfe build examples/rbs_collection/parfe.yml
ruby examples/rbs_collection/build/loader.rb
```

## Changes of the bodies

Each row is one change of `collection.parfeb`, and "Rejected by" is the clause of the first error that `parfe check` reports. `test/examples_test.rb` checks the rows with ✓.

| Change | Rejected by | Tested |
| --- | --- | --- |
| `needed` follows the gems of a library whose RBS is of the standard libraries | `ensures result.elements = needs(project, name)` of `needed` | ✓ |
| `needed` does not follow a `manifest.yaml` | the same postcondition | |
| `needed` does not follow the gems of Gemfile.lock | the same postcondition | |
| `assign` reaches an ignored library | `requires name ∉ reached.project.ignored.elements ∧ name ∉ reached.libraries.entries` of `entered` | ✓ |
| `assign` reaches a library again | the same precondition | |
| `step` does not reach the library | `requires names[i] ∈ p.ignored.elements ∨ names[i] ∈ more` of `passed_next` | |
| `assign` does not reach the last library that a library needs | `requires settled(p, first, after) ∧ passed(p, needed, needed.size, after)` of `settled_with` | |
| `generate` does not reach the last library that the project names | `requires passed(p, roots, roots.size, libs) ∧ (∀ x ∈ p.roots.elements. x ∈ roots) ∧ settled(p, {}, libs)` of `closed_of` | |
| `library_of` gives a library the depth of the one that needs it | `ensures reasoned(reached.project, reached.libraries.entries, name, result.by, result.depth)` of `library_of` | ✓ |
| `locked` locks no RBS | `ensures picked(project, name, result)` of `locked` | |
| `locked` says that the RBS is of the standard libraries | the same postcondition | |
| `locked` does not read the version of the gem | the same postcondition | |
| `find_best_version` takes the newest version of all | `invariant best_of(installed, versions.elements, i, found)` of its loop | ✓ |
| `find_best_version` takes the oldest version that is not newer | the same invariant | |
| `find_best_version` does not look at the last version | `ensures best(installed, versions.elements, result)` of `find_best_version` | |
