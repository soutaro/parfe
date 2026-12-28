# shareable_constant_value: literal

module Parfe
  module Review
    # A line of what the proofs trust: where it is declared, as `prelude` or the path of the file, its name, as
    # `Array#last(count)`, and what is trusted of it, in lines: what it returns, and the clauses of its contract, as
    # they are written
    ::Parfe::Review::Trusted = ::Data.define(:origin, :name, :clauses); class ::Parfe::Review::Trusted; def initialize(origin:, name:, clauses:) = super(origin: origin.freeze, name: name.freeze, clauses: clauses.freeze)
    end

    PRELUDE = "prelude".freeze

    def self.report(specifications, implementations, called, loops, functions, changes); specifications.freeze; implementations.freeze; called.freeze; loops.freeze; functions.freeze; changes.freeze
      files = specifications + implementations

      untracked = untracked_rows(files, files.size)

      ::Parfe::Review::Report.new(
        specifications: specifications,
        redefined: trusted_rows(files, files.size, :redefine),
        decreasing: trusted_rows(files, files.size, :decreases),
        loops: placed(loops, files),
        functions: placed(functions, files),
        called: called,
        untracked: untracked,
        changes: changed(changes, files),
        thin: thin_methods(specifications),
        unspecified: files_with_code(implementations)
      )
    end

    # --- The methods that the proofs trust

    # The methods of the first `count` files that the proofs trust for the reason
    private_class_method def self.trusted_rows(programs, count, reason); programs.freeze



      if count == 0
        return ::Array.new()
      end
      rows = trusted_rows(programs, count - 1, reason)

      program = programs.fetch(count - 1)
      rows + rows_in(program.statements, program.statements.body.size, nil, reason)
    end

    # Those of the first `count` statements, which are in `namespace`
    private_class_method def self.rows_in(statements, count, namespace, reason)



      if count == 0
        return ::Array.new()
      end
      rows = rows_in(statements, count - 1, namespace, reason)

      rows + rows_of(statements.body.fetch(count - 1), namespace, reason)
    end

    # Those of the statement
    private_class_method def self.rows_of(node, namespace, reason)


      case node
      when ::Parfe::AST::DefNode
        rows = ::Array.new()
        if trusts?(node, reason)
          rows << ::Parfe::Review::Declared.new(namespace: namespace, node: node)
        end
        rows
      when ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode
        rows_in(node.body, node.body.body.size, ::Parfe::Review::Namespace.new(outer: namespace, name: node.name), reason)
      else
        ::Array.new()
      end
    end

    private_class_method def self.trusts?(method, reason)

      case reason
      when :redefine then method.modifier == :redefine
      else ends_trusted?(method.contract)
      end
    end

    # One of the clauses is `decreases trusted`
    private_class_method def self.ends_trusted?(clauses); clauses.freeze

      index = 0
      while index < clauses.size



        clause = clauses.fetch(index)
        if clause.is_a?(::Parfe::AST::DecreasesNode)
          if clause.trusted
            return true
          end
        end
        index += 1
      end
      false
    end

    # --- The `untracked` instance variables

    # The `untracked` instance variables of the first `count` files
    private_class_method def self.untracked_rows(programs, count); programs.freeze



      if count == 0
        return ::Array.new()
      end
      rows = untracked_rows(programs, count - 1)

      program = programs.fetch(count - 1)
      rows + variables_in(program.statements, program.statements.body.size, nil)
    end

    # Those of the first `count` statements, which are in `namespace`
    private_class_method def self.variables_in(statements, count, namespace)



      if count == 0
        return ::Array.new()
      end
      rows = variables_in(statements, count - 1, namespace)

      rows + variables_of(statements.body.fetch(count - 1), namespace)
    end

    # Those of the statement
    private_class_method def self.variables_of(node, namespace)


      case node
      when ::Parfe::AST::InstanceVariableDeclarationNode
        rows = ::Array.new()
        if node.untracked
          rows << ::Parfe::Review::Untracked.new(namespace: namespace, node: node)
        end
        rows
      when ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode
        variables_in(node.body, node.body.body.size, ::Parfe::Review::Namespace.new(outer: namespace, name: node.name))
      else
        ::Array.new()
      end
    end

    # The changes, each with the method of the files whose body has it
    private_class_method def self.changed(changes, programs); changes.freeze; programs.freeze

      rows = ::Array.new()
      index = 0
      while index < changes.size




        change = changes.fetch(index)
        rows << ::Parfe::Review::Changed.new(change: change, place: place_of(change.location, programs))
        index += 1
      end
      rows
    end

    # --- The loops and the calls of the lambdas

    # The loops or the calls, each with the method of the files whose body has it
    private_class_method def self.placed(locations, programs); locations.freeze; programs.freeze

      rows = ::Array.new()
      index = 0
      while index < locations.size




        location = locations.fetch(index)
        rows << ::Parfe::Review::Placed.new(location: location, place: place_of(location, programs))
        index += 1
      end
      rows
    end

    # The method whose body has the place, or nil of one in the code outside the methods
    private_class_method def self.place_of(location, programs); programs.freeze
      program = programs.find { |candidate| candidate.location.source.name == location.source.name }
      unless program
        return nil
      end
      declared_methods(program.statements, nil).find { |method| contains?(method.node.location, location) }
    end

    private_class_method def self.contains?(outer, inner)
      outer.start_pos <= inner.start_pos && inner.end_pos <= outer.end_pos
    end

    # The methods that the statements declare, with their classes
    private_class_method def self.declared_methods(statements, namespace)

      found = ::Array.new()
      statements.body.each do |statement|
        case statement
        when ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode
          found.concat(declared_methods(statement.body, ::Parfe::Review::Namespace.new(outer: namespace, name: statement.name)))
        when ::Parfe::AST::DefNode
          found << ::Parfe::Review::Declared.new(namespace: namespace, node: statement)
        end
      end
      found
    end

    # --- The thin specifications

    # The public methods of the specifications that say nothing: without a formula, and without an `ensures` that reads
    # `result` or a state after the method, `x′`.
    private_class_method def self.thin_methods(specifications); specifications.freeze
      specifications.flat_map do |program|
        declared_methods(program.statements, nil).select { |method| method.node.visibility == :public && thin?(method.node) }
      end
    end

    private_class_method def self.thin?(node)
      if node.formula
        return false
      end
      node.contract.none? do |clause|
        clause.is_a?(::Parfe::AST::EnsuresNode) && clause.location.text.match?(/\bresult\b|′/)
      end
    end

    # --- The code without a specification

    # The files with code at the top, which no specification says anything of
    private_class_method def self.files_with_code(programs); programs.freeze

      found = ::Array.new()
      index = 0
      while index < programs.size




        program = programs.fetch(index)
        if code?(program.statements.body)
          found << program
        end
        index += 1
      end
      found
    end

    private_class_method def self.code?(statements); statements.freeze

      found = false
      index = 0
      while index < statements.size




        unless declaration?(statements.fetch(index))
          found = true
        end
        index += 1
      end
      found
    end

    private_class_method def self.declaration?(node)

      case node
      when ::Parfe::AST::ClassNode, ::Parfe::AST::ModuleNode, ::Parfe::AST::DataNode, ::Parfe::AST::InterfaceNode, ::Parfe::AST::ImportNode,
        ::Parfe::AST::TypeAliasNode, ::Parfe::AST::MeasureNode, ::Parfe::AST::LemmaNode, ::Parfe::AST::ModelDataNode, ::Parfe::AST::ExternNode then true
      else false
      end
    end

    # --- The lines

    def self.lines(project, report)
      lines = (["Specifications (read these):".freeze].freeze).dup
      lines.concat(listed(report.specifications.map { |program| [origin(project, program.location.source.name)].freeze }))
      lines << "".freeze
      lines << "Trusted, used by the proofs:".freeze
      rows = trusted_rows_of(project, report).flat_map do |method|
        method.clauses.each_with_index.map { |clause, index| index == 0 ? [method.origin, method.name, clause].freeze : ["".freeze, "".freeze, clause].freeze }
      end
      lines.concat(listed(rows))
      lines << "".freeze
      lines << "Untracked, changed by methods whose `modifies` does not say it, and read by no contract:".freeze
      lines.concat(listed(report.untracked.flat_map { |variable| untracked_lines(project, variable, report.changes) }))
      lines << "".freeze
      lines << "Thin specifications:".freeze
      thin = report.thin.map do |method|
        file = origin(project, method.node.location.source.name)
        ["#{file}:#{method.node.name_location.start_line}", method_name(names(method.namespace), method.node)].freeze
      end
      lines.concat(listed(thin))
      lines << "".freeze
      lines << "Without a specification:".freeze
      lines.concat(listed(report.unspecified.map { |program| [origin(project, program.location.source.name), "top-level code".freeze].freeze }))
      lines
    end

    # An `untracked` instance variable, as it is declared, and the methods that change it, in their order
    private_class_method def self.untracked_lines(project, variable, changes); changes.freeze
      node = variable.node
      field = "#{names(variable.namespace).join("::".freeze)}#{node.name}".freeze
      methods = changes.select { |row| row.change.field == field }.map do |row|
        place = row.place
        place ? "#{place.node.singleton ? ".".freeze : "#".freeze}#{place.node.name}" : "code outside the methods".freeze.dup
      end
      [
        ["#{origin(project, node.location.source.name)}:#{node.location.start_line}", field, one_line(node.location.text)].freeze,
        ["".freeze, "".freeze, methods.empty? ? "changed by no method".freeze : "changed by #{methods.uniq.join(", ".freeze)}"].freeze
      ].freeze
    end

    # The `redefine` methods of the files: a class with one is not a subtype of its superclass, but the methods that it
    # inherits run with its objects as `self`, and call it, which is not checked; the methods and the loops with
    # `decreases trusted`; the calls of the lambdas and of the `escaping` blocks; and the methods of `extern` that the
    # proofs called, those of the prelude after the others
    private_class_method def self.trusted_rows_of(project, report)
      declared = ::Array.new()
      declared.concat(trusted_lines(project, report.redefined, "redefine, which the methods that the class inherits call unchecked".freeze))
      declared.concat(trusted_lines(project, report.decreasing, "decreases trusted, whose end is not proved".freeze))
      declared.concat(placed_lines(project, report.loops, "a loop with decreases trusted, whose end is not proved".freeze))
      declared.concat(placed_lines(project, report.functions, "a call of a lambda or an escaping block, whose end is not proved".freeze))
      called = report.called.map do |method|
        ::Parfe::Review::Trusted.new(
          origin: origin(project, method.node.location.source.name), name: method_name(method.owner, method.node),
          clauses: [signature(method.node).freeze].freeze + method.node.contract.map { |clause| one_line(clause.location.text).freeze }
        )
      end
      declared + called.sort_by { |method| [method.origin == ::Parfe::Review::PRELUDE ? 1 : 0, method.origin, method.name].freeze }
    end

    # The methods, with what is trusted of each
    private_class_method def self.trusted_lines(project, methods, clause); methods.freeze; clause.freeze
      methods.map do |method|
        ::Parfe::Review::Trusted.new(
          origin: origin(project, method.node.location.source.name), name: method_name(names(method.namespace), method.node), clauses: [clause].freeze
        )
      end
    end

    # The places, with the methods whose bodies have them, and what is trusted of each
    private_class_method def self.placed_lines(project, rows, clause); rows.freeze; clause.freeze
      rows.map do |row|
        file = origin(project, row.location.source.name)
        place = row.place
        ::Parfe::Review::Trusted.new(
          origin: "#{file}:#{row.location.start_line}",
          name: place ? method_name(names(place.namespace), place.node) : "code outside the methods".freeze.dup,
          clauses: [clause].freeze
        )
      end
    end

    # The rows in columns, or `(none)`
    private_class_method def self.listed(rows)
      if rows.empty?
        return ["  (none)".freeze.dup].freeze.dup
      end
      widths = ::Hash.new()
      rows.each do |row|
        row.each_with_index do |cell, index|
          width = widths[index] || 0
          widths[index] = cell.length > width ? cell.length : width
        end
      end
      rows.map do |row|
        cells = row.each_with_index.map { |cell, index| index == row.size - 1 ? cell : cell.ljust(widths.fetch(index)) }
        "  #{cells.join("  ".freeze)}".rstrip
      end
    end

    # `prelude`, or the path of the file as the project shows it
    private_class_method def self.origin(project, path)
      path == ::Parfe::Project::CORE ? (::Parfe::Review::PRELUDE).freeze : (project.relative(path)).freeze
    end

    # The names of the namespace, from the top
    private_class_method def self.names(namespace)

      if namespace.nil?
        return ::Array.new()
      end
      path = names(namespace.outer)
      path << namespace.name
      path
    end

    # `Array#last(count)`, `Email.parse(text)`
    private_class_method def self.method_name(path, node)
      parameters = node.parameters
      names = ::Array.new()
      if parameters
        names.concat(parameters.requireds.filter_map { |parameter| parameter.is_a?(::Parfe::AST::RequiredParameterNode) ? parameter.name.to_s : nil })
        names.concat(parameters.optionals.map { |parameter| parameter.name.to_s })
        rest = parameters.rest
        if rest
          names << "*#{rest.name}"
        end
        names.concat(parameters.keywords.map { |parameter| "#{parameter.name}:" })
        block = parameters.block
        if block
          names << "&#{block.name}"
        end
      end
      "#{path.join("::".freeze)}#{node.singleton ? ".".freeze : "#".freeze}#{node.name}#{names.empty? ? "".freeze : "(#{names.join(", ".freeze)})"}"
    end

    # What the declaration says before its contract: `→ fresh Array⟨T⟩`
    private_class_method def self.signature(node)
      return_type = node.return_type
      return_type ? "→ #{one_line(return_type.location.text)}" : "def".freeze.dup
    end

    private_class_method def self.one_line(text)
      text.split.join(" ".freeze)
    end
  end
end
