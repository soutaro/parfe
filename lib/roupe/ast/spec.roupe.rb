# shareable_constant_value: literal

module Roupe
  module AST
    # The syntax of specifications: the formulas of contracts and the terms in them, which share one grammar. The type
    # checker tells the formulas from the terms.
    module Spec
      # A formula or a term




      # `∀ i ∈ 0...xs.size. φ` and `∃ s ∈ shapes. s is Circle`. `kind` is `:forall` or `:exists`.
      ::Roupe::AST::Spec::Quantifier = ::Data.define(:kind, :binders, :body, :location); class ::Roupe::AST::Spec::Quantifier; def initialize(kind:, binders:, body:, location:) = super(kind: kind, binders: binders.freeze, body: body, location: location)
      end

      # `Σ entry ∈ entries. entry.amount`: the terms of the elements of a sequence, added up. With several binders, it
      # is the sum of the sums: `Σ x ∈ s, y ∈ t. x + y` is `Σ x ∈ s. Σ y ∈ t. x + y`.
      ::Roupe::AST::Spec::Sum = ::Data.define(:binders, :body, :location); class ::Roupe::AST::Spec::Sum; def initialize(binders:, body:, location:) = super(binders: binders.freeze, body: body, location: location)
      end

      # `i ∈ 0...xs.size` and `x :: Integer ∈ s`. `type` is the type that is written, or nil, and `domain` is a `Range`,
      # or a term of a sequence, a set, or a map.
      ::Roupe::AST::Spec::Binder = ::Data.define(:name, :name_location, :type, :domain, :location); class ::Roupe::AST::Spec::Binder; def initialize(name:, name_location:, type: nil, domain:, location:) = super(name: name, name_location: name_location, type: type, domain: domain, location: location)
      end

      # `0...xs.size` in a binder
      ::Roupe::AST::Spec::Range = ::Data.define(:left, :right, :exclude_end, :location); class ::Roupe::AST::Spec::Range
      end

      # `a ⇔ b`, `a ⇒ b`, `a ∨ b`, `a ∧ b`, `a + b`, `s ∪ t`, `x ∈ s`, `s ⊆ t`. `operator` is the Unicode symbol:
      # `:"∧"`, `:+`, and so on.
      ::Roupe::AST::Spec::Binary = ::Data.define(:operator, :left, :right, :location); class ::Roupe::AST::Spec::Binary
      end

      # `¬a` and `-n`. `operator` is `:"¬"` or `:-`.
      ::Roupe::AST::Spec::Unary = ::Data.define(:operator, :operand, :location); class ::Roupe::AST::Spec::Unary
      end

      # `x = nil`, `0 ≤ i < n`. `operators` are the relations between the `operands`: `:"="`, `:"≠"`, `:<`, `:"≤"`,
      # `:>`, and `:"≥"`.
      ::Roupe::AST::Spec::Comparison = ::Data.define(:operands, :operators, :location); class ::Roupe::AST::Spec::Comparison; def initialize(operands:, operators:, location:) = super(operands: operands.freeze, operators: operators.freeze, location: location)
      end

      # `s is Circle`. `type` is a `Types::Name`.
      ::Roupe::AST::Spec::Is = ::Data.define(:subject, :type, :location); class ::Roupe::AST::Spec::Is
      end

      # `if φ then a else b`
      ::Roupe::AST::Spec::If = ::Data.define(:condition, :then_branch, :else_branch, :location); class ::Roupe::AST::Spec::If
      end

      # `let x = e in φ`
      ::Roupe::AST::Spec::Let = ::Data.define(:name, :name_location, :value, :body, :location); class ::Roupe::AST::Spec::Let






      end

      # `x`: a parameter, a local variable, a bound variable, or a measure without arguments
      ::Roupe::AST::Spec::Variable = ::Data.define(:name, :location); class ::Roupe::AST::Spec::Variable
      end

      # `@balance`, and `from.@balance` and `@cart.@state` in `modifies`, whose `receiver` is the `Variable` or the
      # `InstanceVariable`
      ::Roupe::AST::Spec::InstanceVariable = ::Data.define(:receiver, :name, :location); class ::Roupe::AST::Spec::InstanceVariable; def initialize(receiver: nil, name:, location:) = super(receiver: receiver, name: name, location: location)
      end

      # `xs.size`, `o.paid?`, `xs[i]` (`:[]`), and `signed(entry)` of a measure, whose `receiver` is nil
      ::Roupe::AST::Spec::Call = ::Data.define(:receiver, :name, :name_location, :arguments, :location); class ::Roupe::AST::Spec::Call; def initialize(receiver: nil, name:, name_location:, arguments:, location:) = super(receiver: receiver, name: name, name_location: name_location, arguments: arguments.freeze, location: location)






      end

      # `@balance′`, the value after the method
      ::Roupe::AST::Spec::Post = ::Data.define(:subject, :location); class ::Roupe::AST::Spec::Post
      end

      # `⟦price <= limit⟧`. `expression` is the node of the Ruby expression, where `result` is a `LocalVariableReadNode`.
      ::Roupe::AST::Spec::RubyExpression = ::Data.define(:expression, :location); class ::Roupe::AST::Spec::RubyExpression
      end

      # `1`, `:paid`, `"a"`, `true`, and `false`
      ::Roupe::AST::Spec::Literal = ::Data.define(:value, :location); class ::Roupe::AST::Spec::Literal; def initialize(value:, location:) = super(value: value.freeze, location: location)
      end

      # `[a, b]` and `[]`: the sequence of the values
      ::Roupe::AST::Spec::Sequence = ::Data.define(:elements, :location); class ::Roupe::AST::Spec::Sequence; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
      end

      # `[line(entry) | entry ∈ entries]`: the sequence of the term `body` for the elements of a sequence, in their
      # order. `binder` is the `Binder` of the element, whose `domain` is the term of the sequence.
      ::Roupe::AST::Spec::Comprehension = ::Data.define(:body, :binder, :location); class ::Roupe::AST::Spec::Comprehension
      end

      # `{k => v, l => w}` and `{}`: the map of the keys to the values. `entries` are the `MapEntry`s, in the order they
      # are written, where a later one of a key takes the place of an earlier one.
      ::Roupe::AST::Spec::Map = ::Data.define(:entries, :location); class ::Roupe::AST::Spec::Map; def initialize(entries:, location:) = super(entries: entries.freeze, location: location)
      end

      # `k => v` of a map
      ::Roupe::AST::Spec::MapEntry = ::Data.define(:key, :value, :location); class ::Roupe::AST::Spec::MapEntry
      end

      # `{a, b}`: the set of the elements, which is not empty. `∅` is the empty one.
      ::Roupe::AST::Spec::Set = ::Data.define(:elements, :location); class ::Roupe::AST::Spec::Set; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
      end

      # `Entry(:deposit, amount, memo)`: the value of the `data` with the fields, in the order of its declaration. `type`
      # is the `Types::Name` of the `data`.
      ::Roupe::AST::Spec::Data = ::Data.define(:type, :arguments, :location); class ::Roupe::AST::Spec::Data; def initialize(type:, arguments:, location:) = super(type: type, arguments: arguments.freeze, location: location)
      end

      ::Roupe::AST::Spec::Nil = ::Data.define(:location); class ::Roupe::AST::Spec::Nil
      end
      ::Roupe::AST::Spec::Self = ::Data.define(:location); class ::Roupe::AST::Spec::Self
      end

      # The value that the method returns
      ::Roupe::AST::Spec::Result = ::Data.define(:location); class ::Roupe::AST::Spec::Result
      end

      # `∅`
      ::Roupe::AST::Spec::EmptySet = ::Data.define(:location); class ::Roupe::AST::Spec::EmptySet
      end
    end
  end
end
