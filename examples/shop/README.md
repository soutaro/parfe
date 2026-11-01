# Shop

A cart that is open until it is ordered, which shows what the type checker proves now:

- `data` types and the union `item`, which `case` covers.
- An invariant of the class that links two instance variables: `@state = :open ⇔ @order_number = nil`.
- `modifies`, and the postconditions of `order` when it returns and when it raises each checked exception.
- `requires` of `order_number`, which `summary` proves by `open?`, whose `ensures` describes the state. With the invariant, `order_number` returns `@order_number` as an `Integer`.
- Checked exceptions, which `main.roupe` rescues.

```bash
bundle exec exe/roupe check examples/shop/roupe.yml
bundle exec exe/roupe build examples/shop/roupe.yml
ruby examples/shop/build/loader.rb
```

The contracts are about `self`: the callers outside the class cannot prove a precondition about the state of a cart, as `add` with `requires @state = :open`. `add` and `order` check the state and raise `Ordered` instead.
