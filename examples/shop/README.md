# Shop

A cart that is open until it is ordered, which shows what the type checker proves now. `spec/shop/cart.parfe` is the specification of the cart, which a reviewer reads, and `src/shop/cart.parfeb` its implementation, which the type checker proves against it:

- `data` types and the union `item`, which `case` covers.
- The refinement type `cents`, a price that is not negative, which `new` proves for each item.
- The models `state` and `items`, which the specification reads in place of the instance variables: the implementation says `model state = @state`. `items` is a sequence, `seq⟨item⟩`, which is the elements of the array `@items`: `add` ensures `items′ = items + [item]`, which the contract of `Array#<<` proves, and which rejects a body that puts the item first.
- An invariant of the implementation that links two instance variables: `@state = :open ⇔ @order_number = nil`.
- `requires state = :open` of `add` and `order`, which `main.parfeb` proves outside the class: `initialize` ensures that a new cart is open, and the `ensures` of the pure `open?` tells the state after `order`.
- `modifies`, and the postconditions of `order` when it returns and when it raises `EmptyCart`.
- With the invariant, `order_number` returns `@order_number` as an `Integer`.

```bash
bundle exec exe/parfe check examples/shop/parfe.yml
bundle exec exe/parfe build examples/shop/parfe.yml
ruby examples/shop/build/loader.rb
```
