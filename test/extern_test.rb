require_relative "test_helper"

# The `extern` declarations of the Ruby parts of Roupe, which the parts in Roupe use
class ExternTest < Minitest::Test
  ROOT = ::File.expand_path("..", __dir__)

  def parse(path)
    ::Roupe::Parser.parse(::Roupe::Source.from_string(::File.read(::File.join(ROOT, path)), name: path)).program
  end

  # The fields of the `data` in the statements, by their names
  def data_fields(statements, namespace, fields)
    statements.body.each do |statement|
      case statement
      when ::Roupe::AST::ExternNode
        data_fields(statement.statements, namespace, fields)
      when ::Roupe::AST::ModuleNode, ::Roupe::AST::ClassNode
        data_fields(statement.body, "#{namespace}::#{statement.name}", fields)
      when ::Roupe::AST::DataNode
        fields["#{namespace}::#{statement.name}"] = statement.fields.map { |field| field.name }
        data_fields(statement.body, "#{namespace}::#{statement.name}", fields)
      end
    end
    fields
  end

  def test_ast_nodes
    declared = {}
    data_fields(parse("extern/roupe/ast.roupe").statements, "", declared)
    data_fields(parse("extern/roupe/ast/types.roupe").statements, "", declared)
    data_fields(parse("extern/roupe/ast/spec.roupe").statements, "", declared)
    defined = {}
    [::Roupe::AST, ::Roupe::AST::Types, ::Roupe::AST::Spec].each do |namespace|
      namespace.constants.each do |name|
        value = namespace.const_get(name)
        if value.is_a?(::Class) && value < ::Data
          defined["::#{value.name}"] = value.members
        end
      end
    end
    assert_equal defined.sort, declared.sort
  end

  def test_project_builds
    project = ::Roupe::Project.load(::File.join(ROOT, "roupe.yml"))
    ::Dir.mktmpdir do |dir|
      result = ::Roupe::Builder.new(project.with(output: dir)).build
      assert_equal [], result.diagnostics.map { |diagnostic| diagnostic.to_s }
    end
  end
end
