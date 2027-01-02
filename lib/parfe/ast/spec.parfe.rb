# shareable_constant_value: literal

module Parfe
  module AST
    # The syntax of specifications: the formulas of contracts and the terms in them, which share one grammar. The type
    # checker tells the formulas from the terms.
    module Spec
      # A formula or a term




      # `∀ i ∈ 0...xs.size. φ` and `∃ s ∈ shapes. s is Circle`. `kind` is `:forall` or `:exists`.
      ::Parfe::AST::Spec::Quantifier = ::Data.define(:kind, :binders, :body, :location); class ::Parfe::AST::Spec::Quantifier; def initialize(kind:, binders:, body:, location:) = super(kind: kind, binders: binders.freeze, body: body, location: location)
      end

      # `Σ entry ∈ entries. entry.amount`: the terms of the elements of a sequence, added up. With several binders, it
      # is the sum of the sums: `Σ x ∈ s, y ∈ t. x + y` is `Σ x ∈ s. Σ y ∈ t. x + y`.
      ::Parfe::AST::Spec::Sum = ::Data.define(:binders, :body, :location); class ::Parfe::AST::Spec::Sum; def initialize(binders:, body:, location:) = super(binders: binders.freeze, body: body, location: location)
      end

      # `i ∈ 0...xs.size` and `x :: Integer ∈ s`. `type` is the type that is written, or nil, and `domain` is a `Range`,
      # or a term of a sequence, a set, or a map, or the `Every` of `y :: node`, whose `type` is nil.
      ::Parfe::AST::Spec::Binder = ::Data.define(:name, :name_location, :type, :domain, :location); class ::Parfe::AST::Spec::Binder; def initialize(name:, name_location:, type: nil, domain:, location:) = super(name: name, name_location: name_location, type: type, domain: domain, location: location)
      end

      # `0...xs.size` in a binder
      ::Parfe::AST::Spec::Range = ::Data.define(:left, :right, :exclude_end, :location); class ::Parfe::AST::Spec::Range
      end

      # Every value of the type, of `y :: node` in the binders of `∃ y :: node. φ`
      ::Parfe::AST::Spec::Every = ::Data.define(:type, :location); class ::Parfe::AST::Spec::Every
      end

      # `a ⇔ b`, `a ⇒ b`, `a ∨ b`, `a ∧ b`, `a + b`, `s ∪ t`, `x ∈ s`, `s ⊆ t`. `operator` is the Unicode symbol:
      # `:"∧"`, `:+`, and so on.
      ::Parfe::AST::Spec::Binary = ::Data.define(:operator, :left, :right, :location); class ::Parfe::AST::Spec::Binary
      end

      # `¬a` and `-n`. `operator` is `:"¬"` or `:-`.
      ::Parfe::AST::Spec::Unary = ::Data.define(:operator, :operand, :location); class ::Parfe::AST::Spec::Unary
      end

      # `x = nil`, `0 ≤ i < n`. `operators` are the relations between the `operands`: `:"="`, `:"≠"`, `:<`, `:"≤"`,
      # `:>`, and `:"≥"`.
      ::Parfe::AST::Spec::Comparison = ::Data.define(:operands, :operators, :location); class ::Parfe::AST::Spec::Comparison; def initialize(operands:, operators:, location:) = super(operands: operands.freeze, operators: operators.freeze, location: location)
      end

      # `s is Circle`. `type` is a `Types::Name`.
      ::Parfe::AST::Spec::Is = ::Data.define(:subject, :type, :location); class ::Parfe::AST::Spec::Is
      end

      # `if φ then a else b`
      ::Parfe::AST::Spec::If = ::Data.define(:condition, :then_branch, :else_branch, :location); class ::Parfe::AST::Spec::If
      end

      # `let x = e in φ`
      ::Parfe::AST::Spec::Let = ::Data.define(:name, :name_location, :value, :body, :location); class ::Parfe::AST::Spec::Let






      end

      # `x`: a parameter, a local variable, a bound variable, or a measure without arguments
      ::Parfe::AST::Spec::Variable = ::Data.define(:name, :location); class ::Parfe::AST::Spec::Variable
      end

      # `@balance`, and `from.@balance` and `@cart.@state` in `modifies`, whose `receiver` is the `Variable` or the
      # `InstanceVariable`
      ::Parfe::AST::Spec::InstanceVariable = ::Data.define(:receiver, :name, :location); class ::Parfe::AST::Spec::InstanceVariable; def initialize(receiver: nil, name:, location:) = super(receiver: receiver, name: name, location: location)
      end

      # `xs.size`, `o.paid?`, `xs[i]` (`:[]`), and `signed(entry)` of a measure, whose `receiver` is nil. `model` is of
      # `xs->elements`, a model of the state of the object, which is not a method.
      ::Parfe::AST::Spec::Call = ::Data.define(:receiver, :name, :name_location, :arguments, :location, :model); class ::Parfe::AST::Spec::Call; def initialize(receiver: nil, name:, name_location:, arguments:, location:, model: false) = super(receiver: receiver, name: name, name_location: name_location, arguments: arguments.freeze, location: location, model: model)







      end

      # `@balance′`, the value after the method
      ::Parfe::AST::Spec::Post = ::Data.define(:subject, :location); class ::Parfe::AST::Spec::Post
      end

      # `⟦price <= limit⟧`. `expression` is the node of the Ruby expression, where `result` is a `LocalVariableReadNode`.
      ::Parfe::AST::Spec::RubyExpression = ::Data.define(:expression, :location); class ::Parfe::AST::Spec::RubyExpression
      end

      # `1`, `:paid`, `"a"`, `true`, and `false`
      ::Parfe::AST::Spec::Literal = ::Data.define(:value, :location); class ::Parfe::AST::Spec::Literal; def initialize(value:, location:) = super(value: value.freeze, location: location)
      end

      # `[a, b]` and `[]`: the sequence of the values
      ::Parfe::AST::Spec::Sequence = ::Data.define(:elements, :location); class ::Parfe::AST::Spec::Sequence; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
      end

      # `[line(entry) | entry ∈ entries]`: the sequence of the term `body` for the elements of a sequence, in their
      # order. `binder` is the `Binder` of the element, whose `domain` is the term of the sequence.
      ::Parfe::AST::Spec::Comprehension = ::Data.define(:body, :binder, :location); class ::Parfe::AST::Spec::Comprehension
      end

      # `{k => t | k ∈ s}` and `{k => t | k => v ∈ m}`: the map of the keys, which are the elements of a sequence or the
      # members of a set, or the keys of a map, to the term `body`. `binder` is the `Binder` of the
      # key, whose `domain` is the term after `∈`, and `value` the name of the value of the key, or nil.
      ::Parfe::AST::Spec::Entries = ::Data.define(:body, :binder, :value, :location); class ::Parfe::AST::Spec::Entries; def initialize(body:, binder:, value: nil, location:) = super(body: body, binder: binder, value: value, location: location)
      end

      # `{k => v, l => w}` and `{}`: the map of the keys to the values. `entries` are the `MapEntry`s, in the order they
      # are written, where a later one of a key takes the place of an earlier one.
      ::Parfe::AST::Spec::Map = ::Data.define(:entries, :location); class ::Parfe::AST::Spec::Map; def initialize(entries:, location:) = super(entries: entries.freeze, location: location)
      end

      # `k => v` of a map
      ::Parfe::AST::Spec::MapEntry = ::Data.define(:key, :value, :location); class ::Parfe::AST::Spec::MapEntry
      end

      # `{a, b}`: the set of the elements, which is not empty. `∅` is the empty one.
      ::Parfe::AST::Spec::Set = ::Data.define(:elements, :location); class ::Parfe::AST::Spec::Set; def initialize(elements:, location:) = super(elements: elements.freeze, location: location)
      end

      # `Entry(:deposit, amount, memo)`: the value of the `data` with the fields, in the order of its declaration. `type`
      # is the `Types::Name` of the `data`. `created` is of a value that the code of a block makes with `new`.
      ::Parfe::AST::Spec::Data = ::Data.define(:type, :arguments, :location, :created); class ::Parfe::AST::Spec::Data; def initialize(type:, arguments:, location:, created: false) = super(type: type, arguments: arguments.freeze, location: location, created: created)
      end

      # `Type` of `Type.union(s, t)`: the class or the module whose method with a formula is called. `type` is its name,
      # a `Types::Name`.
      ::Parfe::AST::Spec::Constant = ::Data.define(:type, :location); class ::Parfe::AST::Spec::Constant
      end

      ::Parfe::AST::Spec::Nil = ::Data.define(:location); class ::Parfe::AST::Spec::Nil
      end
      ::Parfe::AST::Spec::Self = ::Data.define(:location); class ::Parfe::AST::Spec::Self
      end

      # The value that the method returns
      ::Parfe::AST::Spec::Result = ::Data.define(:location); class ::Parfe::AST::Spec::Result
      end

      # `∅`
      ::Parfe::AST::Spec::EmptySet = ::Data.define(:location); class ::Parfe::AST::Spec::EmptySet
      end
    end
  end
end
