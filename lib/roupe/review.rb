# shareable_constant_value: literal

module Roupe
  # What a person reads to review a project, which `roupe review` prints: the specifications; what their proofs trust,
  # the methods of `extern` that the bodies of the methods call, with their contracts, the `trusted` methods, whose
  # `pure` is not checked, the `redefine` methods, which the methods that their classes inherit call unchecked, and the
  # methods and the loops with `decreases trusted`, whose end is not proved; the public methods of the specifications
  # that say nothing of what they return or change; and the code without a specification, at the top of the files.
  class Review
    # A method that the proofs trust: where it is declared, as `prelude` or the path of the file, its name, as
    # `Array#last(count)`, and what is trusted of it, in lines: what it returns, with `pure` of one that changes
    # nothing, and the clauses of its contract, as they are written
    Trusted = ::Data.define(:origin, :name, :clauses)

    PRELUDE = "prelude"

    # The statements at the top of a file that are not code
    DECLARATIONS = [
      AST::ClassNode, AST::ModuleNode, AST::DataNode, AST::InterfaceNode, AST::ExtensionNode,
      AST::ImportNode, AST::TypeAliasNode, AST::MeasureNode, AST::LemmaNode, AST::ExternNode
    ]

    # `checked` is what the type checker gives for the files of `loaded`
    def initialize(project, loaded, checked)
      @project = project
      @loaded = loaded
      @checked = checked
    end

    # The lines of the review
    def lines
      report = ["Specifications (read these):"]
      report.concat(listed(specifications.map { |unit| [unit.name] }))
      report << ""
      report << "Trusted, used by the proofs:"
      rows = trusted_methods.flat_map do |method|
        method.clauses.each_with_index.map { |clause, index| index == 0 ? [method.origin, method.name, clause] : ["", "", clause] }
      end
      report.concat(listed(rows))
      report << ""
      report << "Thin specifications:"
      report.concat(listed(thin_methods))
      report << ""
      report << "Without a specification:"
      report.concat(listed(unspecified))
      report
    end

    # The rows in columns, or `(none)`
    private def listed(rows)
      if rows.empty?
        return ["  (none)"]
      end
      widths = []
      rows.each do |row|
        row.each_with_index { |cell, index| widths[index] = [widths[index] || 0, cell.length].max }
      end
      rows.map do |row|
        cells = row.each_with_index.map { |cell, index| index == row.size - 1 ? cell : cell.ljust(widths.fetch(index)) }
        "  #{cells.join("  ")}".rstrip
      end
    end

    private def specifications
      @loaded.units.select { |unit| unit.name.end_with?(Builder::SPECIFICATION) }
    end

    private def implementations
      @loaded.units.select { |unit| unit.name.end_with?(Builder::IMPLEMENTATION) }
    end

    # The methods of `extern` that the proofs called, the `trusted` methods of the specifications, the `redefine`
    # methods of the specifications and of the internal classes: a class with one is not a subtype of its superclass,
    # but the methods that it inherits run with its objects as `self`, and call it, which is not checked; and the
    # methods and the loops with `decreases trusted`, of the files where it is written
    private def trusted_methods
      called = @checked.trusted.map do |method|
        node = method.node
        Trusted.new(
          origin: origin(node.location.source.name), name: method_name(method.owner, node),
          clauses: [signature(node)] + node.contract.map { |clause| one_line(clause.location.text) }
        )
      end
      declared = []
      specifications.each do |unit|
        declared_methods(unit.program.statements, [], false).each do |path, node|
          if node.trusted
            declared << Trusted.new(origin: unit.name, name: method_name(path, node), clauses: ["trusted pure, which is not checked"])
          end
        end
      end
      (specifications + implementations).each do |unit|
        declared_methods(unit.program.statements, [], false).each do |path, node|
          if node.modifier == :redefine
            declared << Trusted.new(
              origin: unit.name, name: method_name(path, node),
              clauses: ["redefine, which the methods that the class inherits call unchecked"]
            )
          end
        end
      end
      (specifications + implementations).each do |unit|
        declared_methods(unit.program.statements, [], false).each do |path, node|
          if node.contract.any? { |clause| clause.is_a?(AST::DecreasesNode) && clause.trusted }
            declared << Trusted.new(origin: unit.name, name: method_name(path, node), clauses: ["decreases trusted, whose end is not proved"])
          end
        end
      end
      @checked.loops.each do |location|
        file = origin(location.source.name)
        declared << Trusted.new(
          origin: "#{file}:#{location.start_line}", name: loop_place(file, location),
          clauses: ["a loop with decreases trusted, whose end is not proved"]
        )
      end
      declared + called.sort_by { |method| [method.origin == PRELUDE ? 1 : 0, method.origin, method.name] }
    end

    # The method whose body has the loop, or the code outside the methods
    private def loop_place(file, location)
      unit = @loaded.units.find { |candidate| candidate.name == file }
      found = unit ? declared_methods(unit.program.statements, [], false).find { |_, node| contains?(node.location, location) } : nil
      found ? method_name(found.fetch(0), found.fetch(1)) : "code outside the methods"
    end

    private def contains?(outer, inner)
      outer.start_pos <= inner.start_pos && inner.end_pos <= outer.end_pos
    end

    private def origin(path)
      path == Project::CORE ? PRELUDE : @project.relative(path)
    end

    # `Array#last(count)`, `Email.parse(text)`
    private def method_name(path, node)
      parameters = node.parameters
      names = []
      if parameters
        names.concat(parameters.requireds.filter_map { |parameter| parameter.is_a?(AST::RequiredParameterNode) ? parameter.name.to_s : nil })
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
      "#{path.join("::")}#{node.singleton ? "." : "#"}#{node.name}#{names.empty? ? "" : "(#{names.join(", ")})"}"
    end

    # What the declaration says before its contract: `pure → fresh Array⟨T⟩`
    private def signature(node)
      return_type = node.return_type
      words = []
      if node.pure
        words << "pure"
      end
      if return_type
        words << "→ #{one_line(return_type.location.text)}"
      end
      words.empty? ? "def" : words.join(" ")
    end

    private def one_line(text)
      text.split.join(" ")
    end

    # The methods that the statements declare, with the paths of their classes. Those of `extern` are not of the
    # program, unless `extern` is true.
    private def declared_methods(statements, namespace, external)
      found = []
      statements.body.each do |statement|
        case statement
        when AST::ClassNode, AST::ModuleNode, AST::DataNode, AST::InterfaceNode
          found.concat(declared_methods(statement.body, namespace + [statement.name], external))
        when AST::ExternNode
          if external
            found.concat(declared_methods(statement.statements, namespace, external))
          end
        when AST::DefNode
          found << [namespace, statement]
        end
      end
      found
    end

    # The public methods of the specifications that say nothing: without a formula, and without an `ensures` that reads
    # `result` or a state after the method, `x′`. A `pure` method that returns nothing has nothing to say.
    private def thin_methods
      rows = []
      specifications.each do |unit|
        declared_methods(unit.program.statements, [], false).each do |path, node|
          if node.visibility == :public && thin?(node)
            rows << ["#{unit.name}:#{node.name_location.start_line}", method_name(path, node)]
          end
        end
      end
      rows
    end

    private def thin?(node)
      if node.formula
        return false
      end
      return_type = node.return_type
      if node.pure && (return_type.nil? || return_type.location.text == "void")
        return false
      end
      node.contract.none? do |clause|
        clause.is_a?(AST::EnsuresNode) && clause.location.text.match?(/\bresult\b|′/)
      end
    end

    # The files with code at the top, which no specification says anything of
    private def unspecified
      implementations.filter_map do |unit|
        code = unit.program.statements.body.any? { |statement| DECLARATIONS.none? { |klass| statement.is_a?(klass) } }
        code ? [unit.name, "top-level code"] : nil
      end
    end
  end
end
