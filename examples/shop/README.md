# Shop

A cart that is open until it is ordered, which shows what the type checker proves now:

- `data` types and the union `item`, which `case` covers.
- The refinement type `cents`, a price that is not negative, which `new` proves for each item.
- An invariant of the class that links two instance variables: `@state = :open ⇔ @order_number = nil`.
- `requires @state = :open` of `add` and `order`, which `main.roupe` proves outside the class: `initialize` ensures that a new cart is open, and the `ensures` of the pure `open?` tells the state after `order`.
- `modifies`, and the postconditions of `order` when it returns and when it raises `EmptyCart`.
- With the invariant, `order_number` returns `@order_number` as an `Integer`.

```bash
bundle exec exe/roupe check examples/shop/roupe.yml
bundle exec exe/roupe build examples/shop/roupe.yml
ruby examples/shop/build/loader.rb
```
