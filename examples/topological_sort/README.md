# Topological sort

A topological sort of a graph: `sort` returns its nodes in an order where every edge goes forward, or, where the graph has no such order, a cycle of its edges. The invariants of `Order` and `Cycle` say what they are: that the order has each node of its graph once and nothing else, and that no edge goes from a node of it to the node itself or to one before it, and that an edge goes from each node of the cycle to the next, and the cycle ends where it begins. `parfe check` proves them of each value that `new` makes.

The specification says what a result is, and not which one: a graph has many such orders, and many cycles. The proofs do not need it to say which, as a specification of djinn has to, unless it marks the function as weakly specified, so a body that takes the nodes in another order is proved as well.

| File | Read by | What it has |
| --- | --- | --- |
| `spec/topological_sort.parfe` | a reviewer and the checker | `Edge`, `Graph`, `Order`, and `Cycle` with their invariants, `permutation`, `forward`, `cycle`, and the contract of `sort` |
| `src/topological_sort.parfeb` | the checker only | the bodies, and the measures and the lemmas that the proofs use |
| `src/main.parfeb` | the checker only | the program, which sorts clothes in an order to put them on, and prints the order, and the cycle that one more edge makes |

What the specification says:

- A `Graph` is a set of nodes, the symbols of a `Set⟨Symbol⟩`, and a set of edges, `Edge(from, to)` of a `Set⟨Edge⟩`, which go between its nodes: `invariant ∀ e ∈ edges->elements. e.from ∈ nodes->elements ∧ e.to ∈ nodes->elements`.
- `permutation(nodes, order)` says that `order` has each node once, and nothing else.
- `forward(edges, order)` says that no edge goes from a node of `order` to the node itself or to one before it.
- `cycle(edges, path)` says that `path` has two nodes or more, that an edge goes from each to the next, and that it ends with the node that it begins with.
- An `Order` has a graph, and its nodes, of which `permutation` and `forward` hold, and a `Cycle` has a graph, and nodes of which `cycle` holds, which their invariants say. A graph with a cycle has no such order, as an edge of the cycle goes back from its node that is last in the order, so a graph without a cycle has an `Order`, and a graph with one a `Cycle`.
- `sort` returns an `Order` or a `Cycle` of the graph that it is given: `ensures result.graph = graph`.
- The values of `data` do not change, and have no owners, so `Graph`, `Order`, and `Cycle` are written without `own`, `view`, or `unique`. Their sets and arrays are `frozen`: `new Graph(nodes: clothes, edges: edges)` freezes the sets that it is given, so what other code does after it does not change what the invariants read. The checker rejects an invariant of a `data` that reads an object that can change, as an `Array⟨Symbol⟩` that is not frozen.

What the body does:

- `sort` is Kahn's algorithm: each round, it takes a node that no edge from the nodes that are not sorted yet goes to, and puts it after the nodes that are sorted, until every node is.
- `next_node` finds that node. It begins at the first of the nodes that are not sorted, as `Set#to_a` has them, and goes back along the edges from them, from the node that an edge goes to to the node that it goes from, until it reaches a node that no such edge goes to, which it returns, or one that it has passed, which closes a cycle, which `closed` returns.
- So the clothes are sorted as `socks, trousers, shoes, shirt, belt, tie, jacket`, and the edge from the jacket to the shirt makes the cycle `belt, jacket, shirt, belt`. Where `next_node` begins at the last of them, the first row of the table below, they are `trousers, shirt, belt, tie, jacket, socks, shoes` and `jacket, shirt, belt, jacket`, which the proofs accept.

What proves it:

- The loop of `sort` keeps `kahn`: the place of each node of the order is in `rank`, an edge to a node of the order goes from a node before it, and each node is in the order or in `remaining`. `kahn_next` says that a round keeps it, of the values after the round written as terms, `order + [x]`, `rank + {x => order.size}`, and `remaining - {x}`, and the body asserts it before it changes them, so the loop only has to see that the objects have those values. `kahn_done` says that the order is a `permutation` and `forward` where `remaining` is empty. The loop ends, as `remaining` is smaller each round.
- The loop of `next_node` keeps `walked`: an edge goes from each node of the walk to the one before it, and `at` has where each node is in it. `walk_next` says that a round keeps it, and the loop ends, as `remaining - at.keys` is smaller each round.
- `closed` writes the cycle from the node that the walk reached again, to the last node of the walk, and back along the walk, and `chain_next` says that an edge goes from each node to the next after each node that it adds, so `new Cycle` proves its invariant.
- `order_of` copies the order, and `same_permutation` and `same_forward` say that the copy, which has the same elements, is a `permutation` and `forward` too, so `new Order` proves its invariant.
- `incoming` and `member` look through `to_a` of a set, which `Set#to_a` of the prelude says has every member.

What the checker proves and what it does not, of what was tried:

- A graph of sets, not of arrays. `x ∈ s` of a set is a value that Z3 looks up, but of a sequence it is `∃ i ∈ 0...s.size. s[i] = x`, with a new index, and the checker writes each `∀` over a range for each index that the query has, so the queries of the loops grew to megabytes, and Z3 did not decide them, where the nodes and the edges were arrays.
- `forward` with the indexes, `Edge(order[i], order[j]) ∉ edges` of `j ≤ i`, and not with `order.first(i)`, whose equalities Z3 does not decide well.
- A measure for the invariant of each loop, and a lemma for its round, which the body calls before the changes. The place of each node is in a `Hash`, as an assignment of an element of an `Array` has no term of the array after it, and the invariants say `order[rank[w]] = w` and `walk[at[w]] = w`, not `w ∈ order`, which would be `∃` again.
- A loop that calls `<<` of an array forgets what is known of every object with a method `<<`, a set too, as the checker finds what a call changes by the name of the method. So the postconditions of `next_node` read `remaining->elements′`, which is the set where it returns, `closed` takes a frozen copy of the walk, `walk.dup`, and the loop of `next_node` changes no set, and says that `remaining - at.keys` is smaller, not a set of the nodes that it has not passed.

```bash
bundle exec exe/parfe check examples/topological_sort/parfe.yml
bundle exec exe/parfe build examples/topological_sort/parfe.yml
ruby examples/topological_sort/build/loader.rb
```

## Changes of the bodies

Each row is one change of `topological_sort.parfeb`, and "Rejected by" is the clause of the first error that `parfe check` reports, or "accepted" of a change that sorts in another order. `test/examples_test.rb` checks every row.

| Change | Rejected by |
| --- | --- |
| `member` takes the last member | accepted |
| `member` gives nil of a set of one member | `ensures result = nil ⇒ (∀ v ∈ set->elements. false)` of `member` |
| `incoming` takes an edge from a node that is sorted | `ensures result ≠ nil ⇒ result ∈ edges->elements ∧ result.to = node ∧ result.from ∈ remaining->elements` of `incoming` |
| `incoming` does not look at the last edge | `ensures result = nil ⇒ (∀ e ∈ edges->elements. e.to = node ⇒ e.from ∉ remaining->elements)` of `incoming` |
| `next_node` takes a node that an edge from a node that is not sorted goes to | `ensures result is Symbol ⇒ …` of `next_node` |
| `next_node` goes along the edge, and not back | `requires 0 ≤ seen < walk.size ∧ Edge(walk->elements[seen], walk->elements[walk.size - 1]) ∈ graph.edges->elements` of `closed` |
| `closed` begins the cycle at the last node of the walk | `requires chain(edges, path) ∧ path.size ≥ 1 ∧ Edge(path[path.size - 1], x) ∈ edges` of `chain_next` |
| `closed` stops a node before the node that it began with | `invariant cycle(graph.edges->elements, nodes->elements)` of `Cycle`, where `new` makes the value |
