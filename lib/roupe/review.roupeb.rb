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
    ::Roupe::Review::Trusted = ::Data.define(:origin, :name, :clauses); class ::Roupe::Review::Trusted; def initialize(**fields); super(**fields, origin: fields.fetch(:origin).freeze, name: fields.fetch(:name).freeze, clauses: fields.fetch(:clauses).freeze); end
    end

    PRELUDE = "prelude".freeze

    # The statements at the top of a file that are not code
    def self.declaration?(node)
      case node
      when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode, ::Roupe::AST::InterfaceNode, ::Roupe::AST::ExtensionNode, ::Roupe::AST::ImportNode,
        ::Roupe::AST::TypeAliasNode, ::Roupe::AST::MeasureNode, ::Roupe::AST::LemmaNode, ::Roupe::AST::ExternNode then true
      else false
      end
    end

    # `checked` is what the type checker gives for the files of `loaded`
    def initialize(project, loaded, checked)
      @project = project
      @loaded = loaded
      @checked = checked
    end

    # The lines of the review
    def lines
      report = (["Specifications (read these):".freeze].freeze).dup
      report.concat(listed(specifications.map { |unit| [unit.name].freeze }))
      report << "".freeze
      report << "Trusted, used by the proofs:".freeze
      rows = trusted_methods.flat_map do |method|
        method.clauses.each_with_index.map { |clause, index| index == 0 ? [method.origin, method.name, clause].freeze : ["".freeze, "".freeze, clause].freeze }
      end
      report.concat(listed(rows))
      report << "".freeze
      report << "Thin specifications:".freeze
      report.concat(listed(thin_methods))
      report << "".freeze
      report << "Without a specification:".freeze
      report.concat(listed(unspecified))
      report
    end

    # The rows in columns, or `(none)`
    private def listed(rows)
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

    private def specifications
      @loaded.units.select { |unit| unit.name.end_with?(::Roupe::Builder::SPECIFICATION) }
    end

    private def implementations
      @loaded.units.select { |unit| unit.name.end_with?(::Roupe::Builder::IMPLEMENTATION) }
    end

    # The methods of `extern` that the proofs called, the `trusted` methods of the specifications, the `redefine`
    # methods of the specifications and of the internal classes: a class with one is not a subtype of its superclass,
    # but the methods that it inherits run with its objects as `self`, and call it, which is not checked; and the
    # methods and the loops with `decreases trusted`, of the files where it is written
    private def trusted_methods
      called = @checked.trusted.filter_map do |method|
        node = method.node
        if node
          ::Roupe::Review::Trusted.new(
            origin: origin(node.location.source.name), name: method_name(method.owner, node),
            clauses: [signature(node).freeze].freeze + node.contract.map { |clause| one_line(clause.location.text).freeze }
          )
        end
      end
      declared = ::Array.new()
      specified = specifications
      specified.each do |unit|
        methods = declared_methods(unit.program.statements, [].freeze, false)
        methods.each do |pair|
          path, node = pair
          if node.trusted
            declared << ::Roupe::Review::Trusted.new(origin: unit.name, name: method_name(path, node), clauses: ["trusted pure, which is not checked".freeze].freeze)
          end
        end
      end
      units = specified + implementations
      units.each do |unit|
        methods = declared_methods(unit.program.statements, [].freeze, false)
        methods.each do |pair|
          path, node = pair
          if node.modifier == :redefine
            declared << ::Roupe::Review::Trusted.new(
              origin: unit.name, name: method_name(path, node),
              clauses: ["redefine, which the methods that the class inherits call unchecked".freeze].freeze
            )
          end
        end
      end
      units.each do |unit|
        methods = declared_methods(unit.program.statements, [].freeze, false)
        methods.each do |pair|
          path, node = pair
          if node.contract.any? { |clause| clause.is_a?(::Roupe::AST::DecreasesNode) && clause.trusted }
            declared << ::Roupe::Review::Trusted.new(origin: unit.name, name: method_name(path, node), clauses: ["decreases trusted, whose end is not proved".freeze].freeze)
          end
        end
      end
      @checked.loops.each do |location|
        file = origin(location.source.name)
        declared << ::Roupe::Review::Trusted.new(
          origin: "#{file}:#{location.start_line}", name: loop_place(file, location),
          clauses: ["a loop with decreases trusted, whose end is not proved".freeze].freeze
        )
      end
      declared + called.sort_by { |method| [method.origin == ::Roupe::Review::PRELUDE ? 1 : 0, method.origin, method.name].freeze }
    end

    # The method whose body has the loop, or the code outside the methods
    private def loop_place(file, location)
      unit = @loaded.units.find { |candidate| candidate.name == file }
      unless unit
        return "code outside the methods".freeze
      end
      methods = declared_methods(unit.program.statements, [].freeze, false)
      found = methods.find { |_path, method_node| contains?(method_node.location, location) }
      unless found
        return "code outside the methods".freeze
      end
      path, node = found
      (method_name(path, node).freeze).freeze
    end

    private def contains?(outer, inner)
      outer.start_pos <= inner.start_pos && inner.end_pos <= outer.end_pos
    end

    private def origin(path)
      path == ::Roupe::Project::CORE ? (::Roupe::Review::PRELUDE).freeze : (@project.relative(path)).freeze
    end

    # `Array#last(count)`, `Email.parse(text)`
    private def method_name(path, node)
      parameters = node.parameters
      names = ::Array.new()
      if parameters
        names.concat(parameters.requireds.filter_map { |parameter| parameter.is_a?(::Roupe::AST::RequiredParameterNode) ? parameter.name.to_s : nil })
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

    # What the declaration says before its contract: `pure → fresh Array⟨T⟩`
    private def signature(node)
      return_type = node.return_type
      words = ::Array.new()
      if node.pure
        words << "pure".freeze
      end
      if return_type
        words << "→ #{one_line(return_type.location.text)}"
      end
      words.empty? ? "def".freeze.dup : words.join(" ".freeze)
    end

    private def one_line(text)
      text.split.join(" ".freeze)
    end

    # The methods that the statements declare, with the paths of their classes. Those of `extern` are not of the
    # program, unless `extern` is true.
    private def declared_methods(statements, namespace, external); namespace.freeze

      found = ::Array.new()
      statements.body.each do |statement|
        case statement
        when ::Roupe::AST::ClassNode, ::Roupe::AST::ModuleNode, ::Roupe::AST::DataNode, ::Roupe::AST::InterfaceNode
          found.concat(declared_methods(statement.body, (namespace + [statement.name].freeze).freeze, external))
        when ::Roupe::AST::ExternNode
          if external
            found.concat(declared_methods(statement.statements, namespace, external))
          end
        when ::Roupe::AST::DefNode
          found << [namespace, statement].freeze
        end
      end
      found
    end

    # The public methods of the specifications that say nothing: without a formula, and without an `ensures` that reads
    # `result` or a state after the method, `x′`. A `pure` method that returns nothing has nothing to say.
    private def thin_methods
      specifications.flat_map do |unit|
        declared_methods(unit.program.statements, [].freeze, false).filter_map do |pair|
          path, node = pair
          if node.visibility == :public && thin?(node)
            ["#{unit.name}:#{node.name_location.start_line}", method_name(path, node)].freeze
          end
        end
      end
    end

    private def thin?(node)
      if node.formula
        return false
      end
      return_type = node.return_type
      if node.pure && (return_type.nil? || return_type.location.text == "void".freeze)
        return false
      end
      node.contract.none? do |clause|
        clause.is_a?(::Roupe::AST::EnsuresNode) && clause.location.text.match?(/\bresult\b|′/)
      end
    end

    # The files with code at the top, which no specification says anything of
    private def unspecified
      implementations.filter_map do |unit|
        code = unit.program.statements.body.any? { |statement| !::Roupe::Review.declaration?(statement) }
        code ? [unit.name, "top-level code".freeze].freeze : nil
      end
    end
  end
end
