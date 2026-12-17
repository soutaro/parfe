# shareable_constant_value: literal

module Roupe
  module AST
    # The syntax of specifications: the formulas of contracts and the terms in them, which share one grammar. The type
    # checker tells the formulas from the terms.
    module Spec
      # `∀ i ∈ 0...xs.size. φ` and `∃ s ∈ shapes. s is Circle`. `kind` is `:forall` or `:exists`.
      Quantifier = ::Data.define(:kind, :binders, :body, :location)

      # `Σ entry ∈ entries. entry.amount`: the terms of the elements of a sequence, added up. With several binders, it
      # is the sum of the sums: `Σ x ∈ s, y ∈ t. x + y` is `Σ x ∈ s. Σ y ∈ t. x + y`.
      Sum = ::Data.define(:binders, :body, :location)

      # `i ∈ 0...xs.size`. `domain` is a `Range`, or a term of a set.
      Binder = ::Data.define(:name, :name_location, :domain, :location)

      # `0...xs.size` in a binder
      Range = ::Data.define(:left, :right, :exclude_end, :location)

      # `a ⇔ b`, `a ⇒ b`, `a ∨ b`, `a ∧ b`, `a + b`, `s ∪ t`, `x ∈ s`, `s ⊆ t`. `operator` is the Unicode symbol:
      # `:"∧"`, `:+`, and so on.
      Binary = ::Data.define(:operator, :left, :right, :location)

      # `¬a` and `-n`. `operator` is `:"¬"` or `:-`.
      Unary = ::Data.define(:operator, :operand, :location)

      # `x = nil`, `0 ≤ i < n`. `operators` are the relations between the `operands`: `:"="`, `:"≠"`, `:<`, `:"≤"`,
      # `:>`, and `:"≥"`.
      Comparison = ::Data.define(:operands, :operators, :location)

      # `s is Circle`. `type` is a `Types::Name`.
      Is = ::Data.define(:subject, :type, :location)

      # `if φ then a else b`
      If = ::Data.define(:condition, :then_branch, :else_branch, :location)

      # `let x = e in φ`
      Let = ::Data.define(:name, :name_location, :value, :body, :location)

      # `x`: a parameter, a local variable, a bound variable, or a measure without arguments
      Variable = ::Data.define(:name, :location)

      # `@balance`, and `from.@balance` and `@cart.@state` in `modifies`, whose `receiver` is the `Variable` or the
      # `InstanceVariable`
      InstanceVariable = ::Data.define(:receiver, :name, :location)

      # `xs.size`, `o.paid?`, `xs[i]` (`:[]`), and `signed(entry)` of a measure, whose `receiver` is nil
      Call = ::Data.define(:receiver, :name, :name_location, :arguments, :location)

      # `@balance′`, the value after the method
      Post = ::Data.define(:subject, :location)

      # `⟦price <= limit⟧`. `expression` is the node of the Ruby expression, where `result` is a `LocalVariableReadNode`.
      RubyExpression = ::Data.define(:expression, :location)

      # `1`, `:paid`, `"a"`, `true`, and `false`
      Literal = ::Data.define(:value, :location)

      # `[a, b]` and `[]`: the sequence of the values
      Sequence = ::Data.define(:elements, :location)

      # `[line(entry) | entry ∈ entries]`: the sequence of the term `body` for the elements of a sequence, in their
      # order. `binder` is the `Binder` of the element, whose `domain` is the term of the sequence.
      Comprehension = ::Data.define(:body, :binder, :location)

      # `{k => v, l => w}` and `{}`: the map of the keys to the values. `entries` are the `MapEntry`s, in the order they
      # are written, where a later one of a key takes the place of an earlier one.
      Map = ::Data.define(:entries, :location)

      # `k => v` of a map
      MapEntry = ::Data.define(:key, :value, :location)

      # `{a, b}`: the set of the elements, which is not empty. `∅` is the empty one.
      Set = ::Data.define(:elements, :location)

      # `Entry(:deposit, amount, memo)`: the value of the `data` with the fields, in the order of its declaration. `type`
      # is the `Types::Name` of the `data`.
      Data = ::Data.define(:type, :arguments, :location)

      Nil = ::Data.define(:location)
      Self = ::Data.define(:location)

      # The value that the method returns
      Result = ::Data.define(:location)

      # `∅`
      EmptySet = ::Data.define(:location)
    end
  end
end
