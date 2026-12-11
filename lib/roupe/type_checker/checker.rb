module Roupe
  module TypeChecker
    # Where the code is: the class whose instance variables it sees, `self`, the namespaces of the names, the type
    # parameters, and the method with its return type and block
    #
    # - `raised` collects the checked exceptions that the code raises, and `rescued` is the exception of the `rescue` clause.
    # - `breaks` collects the values of `break` in the loop or the block, and `nexts` the values of `next` in the block,
    #   which `next_type` checks when the type of the block is known.
    # - In an escaping block or a lambda, `escaping` is `:block` or `:lambda`, and `outer` has the variables outside it.
    # - In a method, `frame` has what its contract needs. `rescues` are the exceptions that the enclosing `rescue`
    #   clauses take, `cleanup` the instance variables that the enclosing `ensure` clauses assign, and
    #   `loop_invariants` the invariants of the enclosing loop.
    Context = ::Data.define(:class_name, :self_type, :scopes, :variables, :method_name, :return_type, :block, :raised, :rescued, :breaks, :nexts, :next_type, :escaping, :outer, :frame, :rescues, :cleanup, :loop_invariants) do
      def initialize(class_name: nil, method_name: nil, return_type: nil, block: nil, rescued: nil, breaks: nil, nexts: nil, next_type: nil, escaping: nil, frame: nil, loop_invariants: nil, **fields)
        super
      end
    end

    # The method whose body is checked, with what its contract needs: the state at its entry, the instance variables it
    # can assign, which `initialize` does not declare, the invariants of its class, and the context of the types in its
    # contract
    Frame = ::Data.define(:method, :node, :entry, :footprint, :initializer, :invariants, :type_context, :return_type)

    # What `modifies` lists: the `var` instance variables of `self`, the parameters whose objects change, the instance
    # variables of the parameters (`from.@balance`), and those of the objects in the instance variables
    # (`@cart.@state`)
    Footprint = ::Data.define(:fields, :objects, :object_fields, :field_paths, :held)

    # A checked exception raised at the location
    Raised = ::Data.define(:type, :location)

    # A method found for a call, with the type arguments of its class
    Found = ::Data.define(:method, :mapping)

    # The type of a call, the variables after it, the types inferred for the type parameters, the overload that the
    # arguments chose, and the values of the arguments that the checker knows
    Called = ::Data.define(:type, :locals, :inferred, :overload, :values)

    # Checks the code of the files: the method bodies, and the statements in class bodies and at the top level
    class Checker
      # The calls in class bodies that declare members, which the definitions have read
      DECLARING_CALLS = [:attr_reader, :attr_writer, :attr_accessor, :private_constant]

      # The exceptions that a caller causes, which are not checked: they become preconditions with refinements
      UNCHECKED = [:ArgumentError, :TypeError, :ZeroDivisionError, :IndexError, :RangeError, :FrozenError]

      def initialize(definitions)
        @definitions = definitions
        # The subtyping with the type parameters where the checked code is
        @subtyping = ::Roupe::TypeChecker::Subtyping.new(definitions)
        @diagnostics = []
        @counter = 0
        @values = ::Roupe::TypeChecker::Values.new
        # The contracts are read without the type parameters of the code
        @verifier = ::Roupe::TypeChecker::Verifier.new(definitions, ::Roupe::TypeChecker::Subtyping.new(definitions), @values, @diagnostics)
        # The fields of the objects that the objects of each class own, which a call that changes the object can change
        @represented = {}
        # The classes that are related to each class by inheritance, and the fields that the calls of the methods of each
        # name can change, which are computed once
        @related = {}
        @called = {}
      end

      attr_reader :diagnostics

      # Stops Z3
      def close
        @verifier.close
      end

      def check_program(program)
        body(program.statements, ::Roupe::TypeChecker::Locals.empty(@values), body_context(nil, class_type(:Object), @definitions.top_scopes, []))
      end

      # The context of the code in a file or a class body, outside methods
      private def body_context(class_name, self_type, scopes, variables)
        ::Roupe::TypeChecker::Context.new(
          class_name: class_name, self_type: self_type, scopes: scopes, variables: variables, method_name: nil, return_type: nil,
          block: nil, raised: [], rescued: nil, breaks: nil, nexts: nil, next_type: nil, escaping: nil, outer: [], frame: nil,
          rescues: [], cleanup: [], loop_invariants: nil
        )
      end

      private def error(message, location)
        @diagnostics << ::Roupe::Diagnostic.new(message: message, location: location)
      end

      private def class_type(name)
        ::Roupe::TypeChecker::Types::ClassInstance.new(name: [name], arguments: [])
      end

      private def nil_type
        ::Roupe::TypeChecker::Types::Nil.new
      end

      private def unknown_type
        ::Roupe::TypeChecker::Types::Unknown.new
      end

      # The type of an expression with an error
      private def invalid
        ::Roupe::TypeChecker::Types::Invalid.new
      end

      private def subtype?(sub, sup)
        @subtyping.subtype?(sub, sup)
      end

      # --- Declarations

      # The statements of a file or a class body, where `import` adds names for the statements after it
      private def body(statements, locals, context)
        current_context = context
        current_locals = locals
        statements.body.each do |statement|
          # A class and a method in the statements before this one have set the type parameters of their own
          scope(context, [])
          case statement
          when ::Roupe::AST::ImportNode
            current_context = current_context.with(scopes: @definitions.with_import(statement, current_context.scopes))
          when ::Roupe::AST::ClassNode
            check_header(statement.name, statement.type_parameters, statement.superclass, current_context)
            class_body(statement.name, statement.body, current_context)
          when ::Roupe::AST::ModuleNode, ::Roupe::AST::InterfaceNode
            check_header(statement.name, statement.type_parameters, nil, current_context)
            class_body(statement.name, statement.body, current_context)
          when ::Roupe::AST::DataNode
            # The fields are read with the type parameters of the data
            check_header(statement.name, statement.type_parameters, nil, current_context)
            parameters = statement.type_parameters.map { |parameter| parameter.name }
            statement.fields.each { |field| check_refinements(field.type, current_context, parameters) }
            class_body(statement.name, statement.body, current_context)
          when ::Roupe::AST::ExtensionNode
            extension_body(statement, current_context)
          when ::Roupe::AST::DefNode
            check_signature(statement, current_context)
            check_override(statement, current_context)
            method_body(statement, current_context)
          when ::Roupe::AST::ImplementsNode
            check_implements(statement, current_context)
          when ::Roupe::AST::InvariantNode
            check_invariant_formula(statement, current_context)
          when ::Roupe::AST::InstanceVariableDeclarationNode
            check_refinements(statement.type, current_context, [])
          when ::Roupe::AST::TypeAliasNode
            # The definitions read the type of an alias where it is used
            check_refinements(statement.type, current_context, statement.type_parameters.map { |parameter| parameter.name }, false)
          when ::Roupe::AST::MixNode, ::Roupe::AST::ConstantDeclarationNode
            check_declared(statement.type, type_context(current_context))
          when ::Roupe::AST::SelfTypeNode, ::Roupe::AST::ExternNode
            nil
          when ::Roupe::AST::CallNode
            unless statement.receiver.nil? && ::Roupe::TypeChecker::Checker::DECLARING_CALLS.include?(statement.name)
              current_locals = synthesize(statement, current_locals, current_context).locals
            end
          else
            current_locals = synthesize(statement, current_locals, current_context).locals
          end
        end
      end

      # The type parameters where the code is checked from here on: those of the class of the context, and those of a
      # method
      private def scope(context, parameters)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        class_parameters = definition ? definition.type_parameters : []
        @subtyping.scope(class_parameters, parameters)
      end

      # Reports the errors of the formulas of the refinements in a declared type, and of its type arguments
      private def check_refinements(node, context, parameters, defined = true)
        resolved = check_declared(node, ::Roupe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: context.variables + parameters), defined)
        deep_refinements(resolved).each { |refinement| @verifier.check_refinement(refinement) }
      end

      # A type in a declaration, whose type arguments are subtypes of the upper bounds of the type parameters. The
      # definitions have reported the errors of the type that they read, which is `defined`.
      private def check_declared(node, type_context, defined = true)
        count = @definitions.diagnostics.size
        resolved = @definitions.resolve(node, type_context)
        if defined
          @definitions.diagnostics.slice!(count..)
        end
        check_type_arguments(resolved, node.location)
        resolved
      end

      # The type of the syntax in the code
      private def resolve(node, context)
        resolved = @definitions.resolve(node, type_context(context))
        check_type_arguments(resolved, node.location)
        resolved
      end

      # The type arguments of the classes in the type are subtypes of the upper bounds of the type parameters, which
      # the code of the classes relies on. The bounds can refer to the type parameters.
      private def check_type_arguments(subject, location)
        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance, ::Roupe::TypeChecker::Types::Interface
          definition = @definitions.class_definition(subject.name)
          if definition
            mapping = @subtyping.mapping(definition.type_parameters, subject.arguments)
            definition.type_parameters.each_with_index do |parameter, index|
              bound = parameter.upper_bound
              argument = subject.arguments[index]
              if bound && argument
                expected = ::Roupe::TypeChecker::Types.substitute(bound, mapping)
                unless subtype?(argument, expected)
                  error("the type parameter `#{parameter.name}` of `#{subject.name.join("::")}` is `#{argument}`, which is not `#{expected}`", location)
                end
              end
            end
          end
          subject.arguments.each { |argument| check_type_arguments(argument, location) }
        when ::Roupe::TypeChecker::Types::Alias
          subject.arguments.each { |argument| check_type_arguments(argument, location) }
        when ::Roupe::TypeChecker::Types::Union, ::Roupe::TypeChecker::Types::Tuple
          subject.types.each { |member| check_type_arguments(member, location) }
        when ::Roupe::TypeChecker::Types::Record
          subject.fields.each_value { |field| check_type_arguments(field, location) }
        when ::Roupe::TypeChecker::Types::Refinement
          check_type_arguments(subject.base, location)
        when ::Roupe::TypeChecker::Types::Function
          subject.parameters.each { |parameter| check_type_arguments(parameter, location) }
          binding = subject.self_type
          if binding
            check_type_arguments(binding, location)
          end
          check_type_arguments(subject.return_type, location)
          subject.raises.each { |exception| check_type_arguments(exception, location) }
        end
      end

      # The types in the header of a class: the upper bounds of its type parameters, and its superclass
      private def check_header(name, parameters, superclass, context)
        path = context.scopes.fetch(0).namespace + [name]
        definition = @definitions.class_definition(path)
        unless definition
          return
        end
        @subtyping.scope(definition.type_parameters, [])
        variables = definition.type_parameters.map { |parameter| parameter.name }
        inner = ::Roupe::TypeChecker::TypeContext.new(scopes: @definitions.inner_scopes(path, context.scopes), variables: variables)
        parameters.each do |parameter|
          bound = parameter.upper_bound
          if bound
            check_declared(bound, inner)
          end
        end
        if superclass
          check_declared(superclass, ::Roupe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: variables))
        end
      end

      # The types of a method: of its parameters, its result, and its exceptions, and the upper bounds of its type
      # parameters
      private def check_signature(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        found = definition ? (node.singleton ? definition.singleton_methods[node.name] : definition.methods[node.name]) : nil
        type_context = found ? found.type_context : nil
        unless found && found.node == node && type_context
          return
        end
        scope(context, found.overloads.fetch(0).type_parameters)
        written = []
        node.type_parameters.each { |parameter| written << parameter.upper_bound }
        parameters = node.parameters
        if parameters
          parameters.requireds.each { |parameter| written << (parameter.is_a?(::Roupe::AST::RequiredParameterNode) ? parameter.type : nil) }
          parameters.optionals.each { |parameter| written << parameter.type }
          parameters.keywords.each { |parameter| written << parameter.type }
          written << parameters.rest&.type
          written << parameters.keyword_rest&.type
          written << parameters.block&.type
        end
        written << node.return_type
        node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::RaisesNode)
            clause.types.each { |exception| written << exception }
          end
        end
        written.each do |type_node|
          if type_node
            check_declared(type_node, type_context)
          end
        end
      end

      # The refinements in the type and in its type arguments, but not in the aliases
      private def deep_refinements(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Refinement
          [subject] + deep_refinements(subject.base)
        when ::Roupe::TypeChecker::Types::ClassInstance, ::Roupe::TypeChecker::Types::Interface, ::Roupe::TypeChecker::Types::Alias
          subject.arguments.flat_map { |argument| deep_refinements(argument) }
        when ::Roupe::TypeChecker::Types::Union, ::Roupe::TypeChecker::Types::Tuple
          subject.types.flat_map { |member| deep_refinements(member) }
        when ::Roupe::TypeChecker::Types::Record
          subject.fields.values.flat_map { |field| deep_refinements(field) }
        when ::Roupe::TypeChecker::Types::Function
          subject.parameters.flat_map { |parameter| deep_refinements(parameter) } + deep_refinements(subject.return_type)
        else
          []
        end
      end

      # The body of a class runs with the class as `self`
      private def class_body(name, statements, context)
        path = context.scopes.fetch(0).namespace + [name]
        definition = @definitions.class_definition(path)
        variables = definition ? definition.type_parameters.map { |parameter| parameter.name } : []
        inner = body_context(path, ::Roupe::TypeChecker::Types::ClassSingleton.new(name: path), @definitions.inner_scopes(path, context.scopes), variables)
        body(statements, ::Roupe::TypeChecker::Locals.empty(@values), inner)
      end

      private def extension_body(node, context)
        path = @definitions.environment.resolve(node.type.path, node.type.absolute, context.scopes)
        if path
          definition = @definitions.class_definition(path)
          variables = definition ? definition.type_parameters.map { |parameter| parameter.name } : []
          inner = body_context(path, ::Roupe::TypeChecker::Types::ClassSingleton.new(name: path), @definitions.inner_scopes(path, context.scopes), variables)
          body(node.body, ::Roupe::TypeChecker::Locals.empty(@values), inner)
        end
      end

      private def method_body(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        method_body = node.body
        unless definition && method_body
          return
        end
        found = node.singleton ? definition.singleton_methods[node.name] : definition.methods[node.name]
        unless found && found.node == node
          return
        end
        method_type = found.overloads.fetch(0)
        scope(context, method_type.type_parameters)
        parameters = method_type.parameters
        signature = parameters.requireds + parameters.optionals + parameters.required_keywords.values + parameters.optional_keywords.values + [method_type.return_type]
        signature.each { |declared| deep_refinements(declared).each { |refinement| @verifier.check_refinement(refinement) } }
        self_type = node.singleton ? ::Roupe::TypeChecker::Types::ClassSingleton.new(name: definition.name) : definition.self_type
        raised = []
        variables = context.variables + method_type.type_parameters.map { |parameter| parameter.name }
        locals = parameter_locals(node.parameters, method_type, entry_fields(definition, node, self_type))
        frame = ::Roupe::TypeChecker::Frame.new(
          method: found,
          node: node,
          entry: locals,
          footprint: declared_modifies(node, definition, locals),
          initializer: node.name == :initialize,
          invariants: node.singleton ? [] : definition.invariants,
          type_context: found.type_context || ::Roupe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: variables),
          return_type: method_type.return_type
        )
        inner = context.with(
          self_type: self_type,
          variables: variables,
          method_name: node.name,
          return_type: method_type.return_type,
          block: method_type.block,
          raised: raised,
          frame: frame
        )
        return_type = method_type.return_type
        entered = enter(frame, locals)
        typed =
          if return_type.is_a?(::Roupe::TypeChecker::Types::Void)
            body_statements(method_body, entered, inner, nil)
          else
            body_statements(method_body, entered, inner, return_type)
          end
        unless typed.type.is_a?(::Roupe::TypeChecker::Types::Bottom)
          check_exit(frame, typed.locals, typed.value, exit_location(node, method_body), inner)
        end
        # A method declares the checked exceptions it raises
        raised.each do |exception|
          unless method_type.raises.any? { |declared| subtype?(exception.type, declared) }
            error("`#{exception.type}` can be raised: add `raises #{exception.type}` to `#{node.name}`", exception.location)
          end
        end
      end

      # Records the checked exceptions of the type
      private def raise_exception(exception, location, context)
        members(exception).each do |member|
          if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && checked?(member)
            context.raised << ::Roupe::TypeChecker::Raised.new(type: member, location: location)
          end
        end
      end

      # The exceptions of `StandardError` but those a caller causes
      private def checked?(exception)
        subtype?(exception, class_type(:StandardError)) && ::Roupe::TypeChecker::Checker::UNCHECKED.none? { |name| subtype?(exception, class_type(name)) }
      end

      # The parameters are `let` variables with the types of the method
      private def parameter_locals(node, method_type, locals)
        unless node
          return locals
        end
        current = locals
        parameters = method_type.parameters
        node.requireds.each_with_index do |parameter, index|
          if parameter.is_a?(::Roupe::AST::RequiredParameterNode)
            current = current.declare(parameter.name, :let, parameters.requireds[index] || unknown_type)
          end
        end
        node.optionals.each_with_index do |parameter, index|
          current = current.declare(parameter.name, :let, parameters.optionals[index] || unknown_type)
        end
        rest = node.rest
        rest_type = parameters.rest
        if rest
          current = current.declare(rest.name, :let, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [rest_type || unknown_type]))
        end
        node.keywords.each do |parameter|
          keyword_type = parameters.required_keywords[parameter.name] || parameters.optional_keywords[parameter.name] || unknown_type
          current = current.declare(parameter.name, :let, keyword_type)
        end
        keyword_rest = node.keyword_rest
        keyword_rest_type = parameters.keyword_rest
        if keyword_rest
          current = current.declare(keyword_rest.name, :let, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash], arguments: [class_type(:Symbol), keyword_rest_type || unknown_type]))
        end
        block = node.block
        block_type = method_type.block
        if block && block_type
          function = block_type.function
          declared = block_type.required ? function : ::Roupe::TypeChecker::Types.optional(function)
          current = block_type.escaping ? current.declare(block.name, :let, declared) : current.declare_block(block.name, declared)
        end
        current
      end

      # The body of a method or a block, which may have `rescue`
      private def body_statements(node, locals, context, expected)
        case node
        when ::Roupe::AST::BeginNode
          begin_node(node, locals, context, expected)
        else
          statements(node, locals, context, expected)
        end
      end

      # --- Statements

      # The type is of the last statement, which is checked against `expected`
      private def statements(node, locals, context, expected)
        current = locals
        body = node.body
        if body.empty?
          if expected
            unless subtype?(nil_type, expected)
              error("expected `#{expected}`, but the body is empty", node.location)
            end
          end
          return ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: current)
        end
        body.take(body.size - 1).each do |statement|
          current = synthesize(statement, current, context).locals
        end
        last = body.fetch(-1)
        expected ? check(last, expected, current, context) : synthesize(last, current, context)
      end

      # --- Checking against an expected type

      def check(node, expected, locals, context)
        if expected.is_a?(::Roupe::TypeChecker::Types::Void) || expected.is_a?(::Roupe::TypeChecker::Types::Unknown)
          return synthesize(node, locals, context)
        end
        case node
        when ::Roupe::AST::ArrayNode
          size = node.elements.size
          tuple = members(expected).find { |member| member.is_a?(::Roupe::TypeChecker::Types::Tuple) && member.types.size == size }
          if tuple.is_a?(::Roupe::TypeChecker::Types::Tuple) && node.elements.none? { |element| element.is_a?(::Roupe::AST::SplatNode) }
            return tuple_node(node, tuple, locals, context)
          end
          element = collection_argument(expected, :Array, 0)
          if element
            return created(array(node, element, locals, context, expected), "array", literal_size(node.elements))
          end
        when ::Roupe::AST::HashNode
          fields = record_fields(expected)
          if fields
            return created(record(node, fields, locals, context, expected), "record", nil)
          end
          key = collection_argument(expected, :Hash, 0)
          value = collection_argument(expected, :Hash, 1)
          if key && value
            return created(hash_node(node, key, value, locals, context, expected), "hash", node.elements.empty? ? 0 : nil)
          end
        when ::Roupe::AST::SymbolNode, ::Roupe::AST::StringNode, ::Roupe::AST::IntegerNode, ::Roupe::AST::TrueNode, ::Roupe::AST::FalseNode
          literal = literal_value(node)
          members = members(expected)
          if members.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Literal) && member.value == literal }
            return ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Literal.new(value: literal), locals: locals, value: simple_value(node, locals))
          end
        when ::Roupe::AST::LambdaNode
          function = members(expected).find { |member| member.is_a?(::Roupe::TypeChecker::Types::Function) }
          if function.is_a?(::Roupe::TypeChecker::Types::Function)
            return lambda_node(node, function, locals, context)
          end
        when ::Roupe::AST::IfNode
          return if_node(node, locals, context, expected)
        when ::Roupe::AST::UnlessNode
          return unless_node(node, locals, context, expected)
        when ::Roupe::AST::CaseNode
          return case_node(node, locals, context, expected)
        when ::Roupe::AST::ParenthesesNode
          body = node.body
          return body ? statements(body, locals, context, expected) : check_type(nil_type, expected, locals, node.location)
        when ::Roupe::AST::BeginNode
          return begin_node(node, locals, context, expected)
        when ::Roupe::AST::AndNode, ::Roupe::AST::OrNode
          logical_typed = logical(node, locals, context, expected)
          return check_typed(logical_typed, expected, node.location)
        when ::Roupe::AST::CallNode
          return check_typed(call(node, locals, context, expected), expected, node.location)
        when ::Roupe::AST::NewNode
          created = new_instance(node, locals, context, expected)
          return check_typed(created, expected, node.location)
        end
        if node.is_a?(::Roupe::AST::LocalVariableReadNode)
          read = local_read(node, locals)
          checked = check_typed(read, expected, node.location)
          return new?(read.type) ? checked.with(locals: checked.locals.narrow(node.name, transfer(read.type, expected))) : checked
        end
        check_typed(synthesize(node, locals, context), expected, node.location)
      end

      # A local variable as it is, which a receiver reads without taking its object
      private def local_read(node, locals)
        local = locals.get(node.name)
        unless local
          error("`#{node.name}` is not declared", node.location)
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: locals)
        end
        if local.noescape
          error("`#{node.name}` is a block that does not escape: call it, or pass it as a block", node.location)
        end
        ::Roupe::TypeChecker::Typed.new(type: local.current, locals: locals, value: local.value)
      end

      # Whether the type is of a new object
      private def new?(subject)
        members(subject).any? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.ownership == :fresh }
      end

      # The type of a new object after it is given: of the representation, shared, which is nil, or only read
      private def given(subject, ownership)
        ::Roupe::TypeChecker::Types.union(members(subject).map do |member|
          member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.ownership == :fresh ? member.with(ownership: ownership) : member
        end)
      end

      # A new object that is stored or given is, from then on, what the expected type where it goes says: of the
      # representation or shared. A view only reads it, so it stays new. What takes a new object has it, as a parameter
      # of the representation of another object, so it is only read from then on.
      private def transfer(subject, expected)
        target = members(expected).find { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) }
        unless target.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
          return given(subject, nil)
        end
        case target.ownership
        when :view
          subject
        when :fresh
          given(subject, :view)
        else
          given(subject, target.ownership)
        end
      end

      # The variables of new objects among the names are shared, or only read, from then on
      private def release(locals, names, ownership)
        current = locals
        names.uniq.each do |name|
          local = locals.get(name)
          if local && new?(local.current)
            current = current.narrow(name, given(local.current, ownership))
          end
        end
        current
      end

      # The local variables that the code reads as values, and also as the receivers of calls with `receivers`. A
      # lambda and a block can run later, so they have what they read.
      private def collect_read(value, receivers, names)
        case value
        when ::Roupe::AST::LocalVariableReadNode
          names << value.name
        when ::Roupe::AST::LambdaNode, ::Roupe::AST::BlockNode
          value.to_h.each_value { |field| collect_read(field, true, names) }
        when ::Roupe::AST::CallNode
          receiver = value.receiver
          value.to_h.each do |name, field|
            unless name == :receiver && receiver.is_a?(::Roupe::AST::LocalVariableReadNode) && !receivers
              collect_read(field, receivers, names)
            end
          end
        when ::Array
          value.each { |element| collect_read(element, receivers, names) }
        when ::Roupe::Location
          nil
        when ::Data
          value.to_h.each_value { |field| collect_read(field, receivers, names) }
        end
      end

      # Checks the type of a value, which the facts about it can narrow
      private def check_typed(typed, expected, location)
        if subtype?(typed.type, expected)
          return typed
        end
        value = typed.value
        if value
          refined = refine(typed.type, value, typed.locals)
          if subtype?(refined, expected)
            return typed.with(type: refined)
          end
        end
        proved = check_refinement(typed, expected, location)
        if proved
          return proved
        end
        error("expected `#{expected}`, but `#{typed.type}`", location)
        ::Roupe::TypeChecker::Typed.new(type: expected, locals: typed.locals)
      end

      # A new collection, which can become the representation or shared as a new object, and which the method that
      # creates it can change, even if it is `pure`. `size` is the number of its elements, when the literal tells.
      private def created(typed, label, size)
        created_type = typed.type
        fresh_type = created_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && created_type.ownership.nil? ? created_type.with(ownership: :fresh) : created_type
        name = @values.fresh(label, fresh_type)
        current = typed.locals.created(name)
        observed = fresh_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? @verifier.accessor(fresh_type, :size) : nil
        if size && observed
          current = current.assume(::Roupe::TypeChecker::SMT.equality(observed.read(current, ::Roupe::TypeChecker::SMT.name(name)), @verifier.integer_value(size)))
        end
        typed.with(type: fresh_type, locals: current, value: ::Roupe::TypeChecker::SMT.name(name))
      end

      # The number of the elements of an array literal, without splats
      private def literal_size(elements)
        elements.any? { |element| element.is_a?(::Roupe::AST::SplatNode) } ? nil : elements.size
      end

      # The result of a method that returns `fresh T` is a new object, which the caller changes as one that it creates
      private def fresh_result(typed)
        unless members(typed.type).any? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.ownership == :fresh }
          return typed
        end
        value = typed.value
        if value.is_a?(::Roupe::TypeChecker::SMT::Name)
          return typed.with(locals: typed.locals.created(value.name))
        end
        name = @values.fresh("result", typed.type)
        named = value ? typed.locals.assume(::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.name(name), value)) : typed.locals
        typed.with(locals: named.created(name), value: ::Roupe::TypeChecker::SMT.name(name))
      end

      # The members of the type that the value can be, as the facts say
      private def refine(subject, value, locals)
        all = members(subject)
        if all.size < 2 || locals.facts.empty?
          return subject
        end
        ::Roupe::TypeChecker::Types.union(all.select { |member| @verifier.possible?(locals.facts, @verifier.type_fact(value, member)) })
      end

      # The value of a variable or a literal, which the checker knows without checking the node
      private def simple_value(node, locals)
        case node
        when ::Roupe::AST::NilNode
          @verifier.nil_value
        when ::Roupe::AST::TrueNode
          @verifier.true_value
        when ::Roupe::AST::FalseNode
          @verifier.false_value
        when ::Roupe::AST::SymbolNode
          @verifier.symbol_value(node.value)
        when ::Roupe::AST::IntegerNode
          @verifier.integer_value(node.value)
        when ::Roupe::AST::LocalVariableReadNode
          local = locals.get(node.name)
          local ? local.value : nil
        when ::Roupe::AST::InstanceVariableReadNode
          locals.field(node.name)
        when ::Roupe::AST::ParenthesesNode
          body = node.body
          first = body ? body.body[0] : nil
          body && body.body.size == 1 && first ? simple_value(first, locals) : nil
        else
          nil
        end
      end

      # The term of the value, or a new value of its type
      private def value_term(typed, label)
        typed.value || ::Roupe::TypeChecker::SMT.name(@values.fresh(label, typed.type))
      end

      # `[a, b]` against `[A, B]`
      private def tuple_node(node, tuple, locals, context)
        current = locals
        types = node.elements.each_with_index.map do |element, index|
          typed = check(element, tuple.types.fetch(index), current, context)
          current = typed.locals
          typed.type
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Tuple.new(types: types), locals: current)
      end

      private def check_type(actual, expected, locals, location)
        if subtype?(actual, expected)
          return ::Roupe::TypeChecker::Typed.new(type: actual, locals: locals)
        end
        proved = check_refinement(::Roupe::TypeChecker::Typed.new(type: actual, locals: locals), expected, location)
        if proved
          return proved
        end
        error("expected `#{expected}`, but `#{actual}`", location)
        ::Roupe::TypeChecker::Typed.new(type: expected, locals: locals)
      end

      # A value of a refinement: of the base type, and of which Z3 proves the formula. It is nil when the type is not
      # of the base, or the expected type has no refinement.
      private def check_refinement(typed, expected, location)
        found = refinements(expected)
        if found.empty? || !subtype?(typed.type, ::Roupe::TypeChecker::Types.union(members(expected)))
          return nil
        end
        found.each { |refinement| @verifier.check_refinement(refinement) }
        value = typed.value || ::Roupe::TypeChecker::SMT.name(@values.fresh("value", typed.type))
        labels = {}
        text = location.text.gsub(/\s+/, " ")
        unless value.is_a?(::Roupe::TypeChecker::SMT::Apply) && value.function == "v.int"
          labels[text] = value
        end
        goal = @verifier.type_fact(value, expected)
        @verifier.report(@verifier.prove(typed.locals.facts, goal, labels), "`#{text}` may not be `#{expected}`", location, labels)
        typed.with(type: expected, value: value)
      end

      # The members of a union, through the aliases. A refinement is its base, whose values the facts tell.
      private def members(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Alias
          members(@definitions.expand(subject))
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| members(member) }
        when ::Roupe::TypeChecker::Types::Refinement
          members(subject.base)
        else
          [subject]
        end
      end

      # The refinements among the members of the type
      private def refinements(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Alias
          refinements(@definitions.expand(subject))
        when ::Roupe::TypeChecker::Types::Union
          subject.types.flat_map { |member| refinements(member) }
        when ::Roupe::TypeChecker::Types::Refinement
          [subject]
        else
          []
        end
      end

      # `T` of `Array⟨T⟩` in the expected type
      private def collection_argument(expected, name, index)
        members(expected).each do |member|
          if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.name == [name]
            return member.arguments[index] || unknown_type
          end
        end
        nil
      end

      private def record_fields(expected)
        found = members(expected).find { |member| member.is_a?(::Roupe::TypeChecker::Types::Record) }
        found.is_a?(::Roupe::TypeChecker::Types::Record) ? found.fields : nil
      end

      private def literal_value(node)
        case node
        when ::Roupe::AST::SymbolNode, ::Roupe::AST::StringNode, ::Roupe::AST::IntegerNode
          node.value
        when ::Roupe::AST::TrueNode
          true
        else
          false
        end
      end

      # --- Synthesizing types

      def synthesize(node, locals, context)
        case node
        when ::Roupe::AST::NilNode
          ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: locals, value: @verifier.nil_value)
        when ::Roupe::AST::TrueNode
          ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Literal.new(value: true), locals: locals, value: @verifier.true_value)
        when ::Roupe::AST::FalseNode
          ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Literal.new(value: false), locals: locals, value: @verifier.false_value)
        when ::Roupe::AST::SelfNode
          self_value = locals.receiver
          ::Roupe::TypeChecker::Typed.new(type: context.self_type, locals: locals, value: self_value ? ::Roupe::TypeChecker::SMT.name(self_value) : nil)
        when ::Roupe::AST::IntegerNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:Integer), locals: locals, value: @verifier.integer_value(node.value))
        when ::Roupe::AST::FloatNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:Float), locals: locals)
        when ::Roupe::AST::StringNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:String), locals: locals)
        when ::Roupe::AST::InterpolatedStringNode
          # A new string, which a literal without interpolation is not, as it is frozen in the future
          created(::Roupe::TypeChecker::Typed.new(type: class_type(:String), locals: parts(node.parts, locals, context)), "string", nil)
        when ::Roupe::AST::SymbolNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:Symbol), locals: locals, value: @verifier.symbol_value(node.value))
        when ::Roupe::AST::InterpolatedSymbolNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:Symbol), locals: parts(node.parts, locals, context))
        when ::Roupe::AST::RegularExpressionNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:Regexp), locals: locals)
        when ::Roupe::AST::InterpolatedRegularExpressionNode
          ::Roupe::TypeChecker::Typed.new(type: class_type(:Regexp), locals: parts(node.parts, locals, context))
        when ::Roupe::AST::ArrayNode
          created(array(node, nil, locals, context, nil), "array", literal_size(node.elements))
        when ::Roupe::AST::HashNode
          created(hash_node(node, nil, nil, locals, context, nil), "hash", node.elements.empty? ? 0 : nil)
        when ::Roupe::AST::KeywordHashNode
          hash_node(::Roupe::AST::HashNode.new(elements: node.elements, location: node.location), nil, nil, locals, context, nil)
        when ::Roupe::AST::RangeNode
          range(node, locals, context)
        when ::Roupe::AST::LambdaNode
          lambda_node(node, nil, locals, context)
        when ::Roupe::AST::LocalVariableReadNode
          # What takes a new object as a value can keep it, so the variable is shared from then on
          read = local_read(node, locals)
          new?(read.type) ? read.with(type: given(read.type, nil), locals: read.locals.narrow(node.name, given(read.type, nil))) : read
        when ::Roupe::AST::LocalVariableWriteNode
          local_write(node, locals, context)
        when ::Roupe::AST::LocalVariableDeclarationNode
          local_declaration(node, locals, context)
        when ::Roupe::AST::InstanceVariableReadNode
          variable = instance_variable(node.name, node.location, context)
          ::Roupe::TypeChecker::Typed.new(type: variable ? variable.type : invalid, locals: locals, value: simple_value(node, locals))
        when ::Roupe::AST::InstanceVariableWriteNode
          instance_variable_write(node, locals, context)
        when ::Roupe::AST::ConstantReadNode, ::Roupe::AST::ConstantPathNode
          ::Roupe::TypeChecker::Typed.new(type: constant(node, context), locals: locals)
        when ::Roupe::AST::ConstantWriteNode
          path = context.scopes.fetch(0).namespace + [node.name]
          declared = @definitions.constant(path)
          declared ? check(node.value, declared, locals, context) : synthesize(node.value, locals, context)
        when ::Roupe::AST::MultiWriteNode
          multi_write(node, locals, context)
        when ::Roupe::AST::OperatorWriteNode
          operator_write(node, locals, context)
        when ::Roupe::AST::CallNode
          call(node, locals, context, nil)
        when ::Roupe::AST::SplatNode
          synthesize(node.expression, locals, context)
        when ::Roupe::AST::SuperNode
          super_node(node, locals, context)
        when ::Roupe::AST::YieldNode
          yield_node(node, locals, context)
        when ::Roupe::AST::NewNode
          new_instance(node, locals, context, nil)
        when ::Roupe::AST::AnnotationNode
          annotated = resolve(node.type, context)
          typed = check(node.expression, annotated, locals, context)
          ::Roupe::TypeChecker::Typed.new(type: annotated, locals: typed.locals, value: typed.value)
        when ::Roupe::AST::AndNode, ::Roupe::AST::OrNode
          logical(node, locals, context, nil)
        when ::Roupe::AST::ParenthesesNode
          body = node.body
          body ? statements(body, locals, context, nil) : ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        when ::Roupe::AST::IfNode
          if_node(node, locals, context, nil)
        when ::Roupe::AST::UnlessNode
          unless_node(node, locals, context, nil)
        when ::Roupe::AST::CaseNode
          case_node(node, locals, context, nil)
        when ::Roupe::AST::WhileNode, ::Roupe::AST::UntilNode
          loop_node(node.predicate, node.statements, node.contract, node.is_a?(::Roupe::AST::UntilNode), locals, context)
        when ::Roupe::AST::AssertNode
          labels = {}
          term = translate(node.formula, state_scope(locals, type_context(context)), labels, true)
          if term
            @verifier.report(@verifier.prove(locals.facts, term, labels), "cannot prove `#{text_of(node.formula)}`", node.location, labels)
          end
          ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        when ::Roupe::AST::CheckNode
          term = translate(node.formula, state_scope(locals, type_context(context)), {}, true)
          ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: term ? locals.assume(term) : locals)
        when ::Roupe::AST::BreakNode
          break_node(node, locals, context)
        when ::Roupe::AST::NextNode
          next_node(node, locals, context)
        when ::Roupe::AST::ReturnNode
          return_node(node, locals, context)
        when ::Roupe::AST::BeginNode
          begin_node(node, locals, context, nil)
        when ::Roupe::AST::RescueModifierNode
          typed = synthesize(node.expression, locals, context)
          rescued = synthesize(node.rescue_expression, locals, context)
          ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types.union([typed.type, rescued.type]), locals: typed.locals.join(rescued.locals))
        when ::Roupe::AST::DynamicNode
          # The code in `dynamic` is not checked, and its value is `unknown`
          ::Roupe::TypeChecker::Typed.new(type: unknown_type, locals: locals)
        else
          # Declarations in a method are errors of the parser or of the definitions
          ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        end
      end

      private def parts(nodes, locals, context)
        current = locals
        nodes.each do |part|
          if part.is_a?(::Roupe::AST::EmbeddedStatementsNode)
            embedded = part.statements
            only = embedded && embedded.body.size == 1 ? embedded.body[0] : nil
            if only.is_a?(::Roupe::AST::LocalVariableReadNode)
              # An interpolation reads the variable, and does not take its object
              current = local_read(only, current).locals
            elsif embedded
              current = statements(embedded, current, context, nil).locals
            end
          end
        end
        current
      end

      private def noescape_local?(node, locals)
        local = locals.get(node.name)
        local ? local.noescape : false
      end

      # An escaping block or a lambda cannot use a block that does not escape from outside it
      private def check_captured(node, locals, context)
        if context.escaping && context.outer.include?(node.name)
          error("`#{node.name}` does not escape, and cannot be used in an escaping block or a lambda", node.location)
        end
      end

      # An escaping block or a lambda cannot assign the variables outside it
      private def check_outer_assignment(name, location, context)
        if context.escaping && context.outer.include?(name)
          place = context.escaping == :lambda ? "a lambda" : "an escaping block"
          error("`#{name}` is outside #{place}, which cannot assign it", location)
        end
      end

      # The literal type of a value becomes the type of its class when it is the type of a variable, and a new object
      # in a collection or a type argument is shared
      private def widen(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Literal
          value = subject.value
          value == true || value == false ? ::Roupe::TypeChecker::Types::Bool.new : @subtyping.literal_class(subject)
        when ::Roupe::TypeChecker::Types::Union
          ::Roupe::TypeChecker::Types.union(subject.types.map { |member| widen(member) })
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject.ownership == :fresh ? subject.with(ownership: nil) : subject
        else
          subject
        end
      end

      # A variable keeps a new object new, until it is stored as the representation or as a shared object
      private def widen_declared(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Union
          ::Roupe::TypeChecker::Types.union(subject.types.map { |member| widen_declared(member) })
        when ::Roupe::TypeChecker::Types::ClassInstance
          subject
        else
          widen(subject)
        end
      end

      # --- Collections

      private def array(node, element, locals, context, expected)
        current = locals
        types = []
        node.elements.each do |element_node|
          if element_node.is_a?(::Roupe::AST::SplatNode)
            splatted = synthesize(element_node.expression, current, context)
            current = splatted.locals
            types << (collection_argument(splatted.type, :Array, 0) || unknown_type)
          elsif element
            typed = check(element_node, element, current, context)
            current = typed.locals
            types << typed.type
          else
            typed = synthesize(element_node, current, context)
            current = typed.locals
            types << widen(typed.type)
          end
        end
        if expected && element
          return check_type(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [element], ownership: :fresh), expected, current, node.location)
        end
        if types.empty?
          error("the type of an empty array needs an annotation: `[] :: Array⟨T⟩`", node.location)
          return ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [unknown_type]), locals: current)
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [::Roupe::TypeChecker::Types.union(types)]), locals: current)
      end

      private def hash_node(node, key, value, locals, context, expected)
        current = locals
        keys = []
        values = []
        node.elements.each do |element|
          case element
          when ::Roupe::AST::AssocNode
            key_typed = key ? check(element.key, key, current, context) : synthesize(element.key, current, context)
            value_typed = value ? check(element.value, value, key_typed.locals, context) : synthesize(element.value, key_typed.locals, context)
            current = value_typed.locals
            keys << widen(key_typed.type)
            values << widen(value_typed.type)
          when ::Roupe::AST::AssocSplatNode
            splatted = synthesize(element.value, current, context)
            current = splatted.locals
            keys << (collection_argument(splatted.type, :Hash, 0) || unknown_type)
            values << (collection_argument(splatted.type, :Hash, 1) || unknown_type)
          end
        end
        if expected && key && value
          return check_type(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash], arguments: [key, value], ownership: :fresh), expected, current, node.location)
        end
        if keys.empty?
          error("the type of an empty hash needs an annotation: `{} :: Hash⟨K, V⟩`", node.location)
          return ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash], arguments: [unknown_type, unknown_type]), locals: current)
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash], arguments: [::Roupe::TypeChecker::Types.union(keys), ::Roupe::TypeChecker::Types.union(values)]), locals: current)
      end

      # `{ name: "a", age: 1 }` against `{ name: String, age: Integer }`
      private def record(node, fields, locals, context, expected)
        current = locals
        given = []
        node.elements.each do |element|
          key = element.is_a?(::Roupe::AST::AssocNode) ? element.key : nil
          if element.is_a?(::Roupe::AST::AssocNode) && key.is_a?(::Roupe::AST::SymbolNode)
            name = key.value
            field = fields[name]
            if field
              current = check(element.value, field, current, context).locals
              given << name
            else
              error("`#{name}` is not a field of `#{expected}`", key.location)
              current = synthesize(element.value, current, context).locals
            end
          else
            error("a record has symbol keys", element.location)
          end
        end
        missing = fields.keys - given
        unless missing.empty?
          error("the record needs #{missing.map { |name| "`#{name}`" }.join(", ")}", node.location)
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Record.new(fields: fields), locals: current)
      end

      private def range(node, locals, context)
        current = locals
        types = []
        left = node.left
        right = node.right
        if left
          typed = synthesize(left, current, context)
          current = typed.locals
          types << widen(typed.type)
        end
        if right
          typed = synthesize(right, current, context)
          current = typed.locals
          types << widen(typed.type)
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Range], arguments: [::Roupe::TypeChecker::Types.union(types)]), locals: current)
      end

      # `->(x :: Integer) { x + 1 }`, whose parameter types can come from the expected function
      private def lambda_node(node, expected, locals, context)
        parameters = []
        # A lambda has the new objects of the variables that it reads, which are shared from then on
        read = []
        collect_read(node.body, true, read)
        released = release(locals, read, nil)
        inner = escaped(released)
        parameters_node = node.parameters
        if parameters_node
          parameters_node.requireds.each_with_index do |parameter, index|
            if parameter.is_a?(::Roupe::AST::RequiredParameterNode)
              annotation = parameter.type
              expected_parameter = expected ? expected.parameters[index] : nil
              parameter_type =
                if annotation
                  resolve(annotation, context)
                elsif expected_parameter
                  expected_parameter
                else
                  error("the parameter needs its type: `#{parameter.name} :: T`", parameter.name_location)
                  unknown_type
                end
              parameters << parameter_type
              inner = inner.declare(parameter.name, :let, parameter_type)
            end
          end
        end
        # A lambda is a method of its own for `return` and its exceptions, and sees the variables around it without
        # assigning them
        raised = []
        lambda_context = context.with(
          return_type: expected ? expected.return_type : nil, raised: raised, rescued: nil, breaks: nil, nexts: nil, next_type: nil,
          escaping: :lambda, outer: locals.variables.keys, frame: nil, rescues: [], cleanup: [], loop_invariants: nil
        )
        return_type = expected ? expected.return_type : nil
        body = body_statements(node.body, inner, lambda_context, return_type && !return_type.is_a?(::Roupe::TypeChecker::Types::Void) ? return_type : nil)
        exceptions = raised.map { |exception| exception.type }.uniq
        if expected
          raised.each do |exception|
            unless expected.raises.any? { |declared| subtype?(exception.type, declared) }
              error("`#{exception.type}` can be raised in the lambda, but `#{expected}` does not raise it", exception.location)
            end
          end
        end
        function = ::Roupe::TypeChecker::Types::Function.new(
          parameters: parameters, self_type: nil, return_type: return_type || widen(body.type), raises: expected ? expected.raises : exceptions
        )
        ::Roupe::TypeChecker::Typed.new(type: function, locals: released)
      end

      # --- Variables

      private def local_write(node, locals, context)
        local = locals.get(node.name)
        unless local
          error("declare `#{node.name}` with `let` or `var`", node.location)
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize(node.value, locals, context).locals)
        end
        if local.kind == :let
          error("`#{node.name}` is `let`, and cannot be assigned", node.location)
        end
        check_outer_assignment(node.name, node.location, context)
        typed = check(node.value, local.declared, locals, context)
        value = value_term(typed, node.name.to_s)
        ::Roupe::TypeChecker::Typed.new(type: typed.type, locals: typed.locals.assign(node.name, typed.type, value), value: value)
      end

      private def local_declaration(node, locals, context)
        typed = synthesize(node.value, locals, context)
        target = node.target
        case target
        when ::Roupe::AST::LocalVariableTargetNode
          # An annotated value keeps its literal types: `let state = :open :: :open | :closed`
          declared = node.value.is_a?(::Roupe::AST::AnnotationNode) ? typed.type : widen_declared(typed.type)
          declared_locals = declare_local(target.name, node.kind, declared, typed.locals, target.location)
          ::Roupe::TypeChecker::Typed.new(type: typed.type, locals: declared_locals.assign(target.name, declared, value_term(typed, target.name.to_s)))
        else
          ::Roupe::TypeChecker::Typed.new(type: typed.type, locals: declare_targets(target.lefts, target.rest, target.rights, node.kind, typed.type, typed.locals))
        end
      end

      private def declare_local(name, kind, declared, locals, location)
        if locals.get(name)
          error("`#{name}` is already declared", location)
        end
        locals.declare(name, kind, declared)
      end

      # `let a, b = pair` takes the members of a tuple, or the elements of an array
      private def declare_targets(lefts, rest, rights, kind, value, locals)
        current = locals
        targets = lefts + rights
        # An optional tuple gives optional members
        nilable = members(value).any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) }
        tuple = subtract(value, nil_type)
        targets.each_with_index do |target, index|
          member =
            if tuple.is_a?(::Roupe::TypeChecker::Types::Tuple)
              index < lefts.size ? tuple.types[index] : tuple.types[tuple.types.size - targets.size + index]
            else
              collection_argument(value, :Array, 0)
            end
          element = member && nilable ? ::Roupe::TypeChecker::Types.optional(member) : member
          case target
          when ::Roupe::AST::LocalVariableTargetNode, ::Roupe::AST::RequiredParameterNode
            current = declare_local(target.name, kind, widen(element || nil_type), current, target.location)
          when ::Roupe::AST::MultiTargetNode
            current = declare_targets(target.lefts, target.rest, target.rights, kind, element || unknown_type, current)
          end
        end
        if rest
          current = declare_local(rest.name, kind, ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [collection_argument(value, :Array, 0) || unknown_type]), current, rest.location)
        end
        current
      end

      private def multi_write(node, locals, context)
        typed = synthesize(node.value, locals, context)
        current = typed.locals
        (node.lefts + node.rights).each do |target|
          if target.is_a?(::Roupe::AST::LocalVariableTargetNode)
            local = current.get(target.name)
            if local.nil?
              error("declare `#{target.name}` with `let` or `var`", target.location)
            elsif local.kind == :let
              error("`#{target.name}` is `let`, and cannot be assigned", target.location)
            else
              check_outer_assignment(target.name, target.location, context)
              current = current.reset([target.name])
            end
          end
        end
        ::Roupe::TypeChecker::Typed.new(type: typed.type, locals: current)
      end

      private def operator_write(node, locals, context)
        target = node.target
        case target
        when ::Roupe::AST::LocalVariableTargetNode
          local = locals.get(target.name)
          unless local
            error("declare `#{target.name}` with `let` or `var`", target.location)
            return synthesize(node.value, locals, context)
          end
          if local.kind == :let
            error("`#{target.name}` is `let`, and cannot be assigned", target.location)
          end
          check_outer_assignment(target.name, target.location, context)
          assigned = operator_value(local.current, node, locals, context, local.value)
          # The target is the new value
          checked = check_typed(assigned, local.declared, target.location)
          value = assigned.value || ::Roupe::TypeChecker::SMT.name(@values.fresh(target.name.to_s, checked.type))
          ::Roupe::TypeChecker::Typed.new(type: checked.type, locals: checked.locals.assign(target.name, checked.type, value), value: value)
        when ::Roupe::AST::InstanceVariableTargetNode
          variable = instance_variable(target.name, target.location, context)
          unless variable
            return synthesize(node.value, locals, context)
          end
          check_instance_variable_kind(variable, target.location, context)
          check_field_assignment(variable, target.location, context)
          assigned = operator_value(variable.type, node, locals, context, locals.field(target.name))
          checked = check_typed(assigned, variable.type, target.location)
          assigned_value = assigned.value || ::Roupe::TypeChecker::SMT.name(@values.fresh(target.name.to_s, checked.type))
          ::Roupe::TypeChecker::Typed.new(type: checked.type, locals: checked.locals.assign_field(target.name, assigned_value, checked.type), value: assigned_value)
        else
          # `a.b += 1` and `h[k] ||= v` call the methods
          receiver = synthesize(target.receiver, locals, context)
          ::Roupe::TypeChecker::Typed.new(type: synthesize(node.value, receiver.locals, context).type, locals: receiver.locals)
        end
      end

      # The value of `x += v`, `x ||= v`, and `x &&= v`
      private def operator_value(current, node, locals, context, receiver_value)
        case node.operator
        when :"||"
          value = synthesize(node.value, locals, context)
          ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types.union([truthy_part(current), value.type]), locals: value.locals)
        when :"&&"
          value = synthesize(node.value, locals, context)
          ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types.union([falsy_part(current), value.type]), locals: value.locals)
        else
          value = synthesize(node.value, locals, context)
          argument_value = value.value
          # The nodes are the keys by their identity: the hash of a node is of all its tree
          known = {}
          known.compare_by_identity
          if argument_value
            known[node.value] = argument_value
          end
          # The receiver is the variable, and not `self`
          target = node.target
          receiver =
            case target
            when ::Roupe::AST::LocalVariableTargetNode
              ::Roupe::AST::LocalVariableReadNode.new(name: target.name, location: target.location)
            when ::Roupe::AST::InstanceVariableTargetNode
              ::Roupe::AST::InstanceVariableReadNode.new(name: target.name, location: target.location)
            else
              nil
            end
          call_method(current, node.operator, [node.value], [value.type], nil, receiver, node.location, node.location, value.locals, context, nil, receiver_value, known)
        end
      end

      # The instance variables of a class are seen only in its own body
      private def instance_variable(name, location, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        variable = definition && !context.self_type.is_a?(::Roupe::TypeChecker::Types::ClassSingleton) ? definition.instance_variables[name] : nil
        unless variable
          error("`#{name}` is not declared in the class", location)
        end
        variable
      end

      private def instance_variable_write(node, locals, context)
        variable = instance_variable(node.name, node.location, context)
        unless variable
          return synthesize(node.value, locals, context)
        end
        check_instance_variable_kind(variable, node.location, context)
        check_field_assignment(variable, node.location, context)
        typed = check(node.value, variable.type, locals, context)
        value = value_term(typed, node.name.to_s)
        ::Roupe::TypeChecker::Typed.new(type: typed.type, locals: typed.locals.assign_field(node.name, value, typed.type), value: value)
      end

      # A method assigns only the `var` instance variables in its `modifies`, and an escaping block and a lambda,
      # which run after the method, assign none
      private def check_field_assignment(variable, location, context)
        place = context.escaping
        if place
          error("#{place == :lambda ? "a lambda" : "an escaping block"} cannot assign `#{variable.name}`", location)
          return
        end
        frame = context.frame
        if frame && frame.node.pure && !frame.node.trusted
          error("`#{frame.method.name}` is `pure`, and cannot assign `#{variable.name}`", location)
          return
        end
        if frame && variable.kind == :var && !frame.initializer && !frame.footprint.fields.include?(variable.name)
          error("`#{frame.method.name}` assigns `#{variable.name}`: add `modifies #{variable.name}`", location)
        end
      end

      private def check_instance_variable_kind(variable, location, context)
        if variable.kind == :let && context.method_name != :initialize
          error("`#{variable.name}` is `let`, and can be assigned only in `initialize`", location)
        end
      end

      # The class of `Foo`, or the type of the constant
      private def constant(node, context)
        if node.is_a?(::Roupe::AST::ConstantPathNode)
          parent = node.parent
          if parent && !parent.is_a?(::Roupe::AST::ConstantReadNode) && !parent.is_a?(::Roupe::AST::ConstantPathNode)
            error("the namespace of a constant is a constant", parent.location)
            return invalid
          end
        end
        names, absolute = @definitions.constant_names(node)
        path = @definitions.environment.resolve(names, absolute, context.scopes)
        declaration = path ? @definitions.environment.declaration(path) : nil
        unless path && declaration
          error("cannot find `#{names.join("::")}`", node.location)
          return invalid
        end
        @definitions.check_visible(path, node.location, context.scopes)
        case declaration.kind
        when :constant
          @definitions.constant(path) || unknown_type
        when :interface
          error("`#{path.join("::")}` is an interface, which is not a value", node.location)
          invalid
        else
          ::Roupe::TypeChecker::Types::ClassSingleton.new(name: path)
        end
      end

      # --- Control flow

      private def if_node(node, locals, context, expected)
        condition = condition(node.predicate, locals, context)
        then_typed = statements(node.statements, condition.truthy, context, expected)
        subsequent = node.subsequent
        else_typed =
          case subsequent
          when ::Roupe::AST::IfNode
            if_node(subsequent, condition.falsy, context, expected)
          when ::Roupe::AST::ElseNode
            statements(subsequent.statements, condition.falsy, context, expected)
          else
            if expected
              check_type(nil_type, expected, condition.falsy, node.location)
            else
              ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: condition.falsy)
            end
          end
        branches(then_typed, else_typed)
      end

      private def unless_node(node, locals, context, expected)
        condition = condition(node.predicate, locals, context)
        then_typed = statements(node.statements, condition.falsy, context, expected)
        else_clause = node.else_clause
        else_typed = else_clause ? statements(else_clause.statements, condition.truthy, context, expected) : ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: condition.truthy)
        branches(then_typed, else_typed)
      end

      # The branches meet: a branch that does not return leaves no variables. The value is the value of the branch.
      private def branches(first, second)
        first_type = first.type
        second_type = second.type
        joined_type = ::Roupe::TypeChecker::Types.union([first_type, second_type])
        if first_type.is_a?(::Roupe::TypeChecker::Types::Bottom)
          return ::Roupe::TypeChecker::Typed.new(type: joined_type, locals: second.locals, value: second.value)
        end
        if second_type.is_a?(::Roupe::TypeChecker::Types::Bottom)
          return ::Roupe::TypeChecker::Typed.new(type: joined_type, locals: first.locals, value: first.value)
        end
        first_value = first.value
        second_value = second.value
        unless first_value && second_value
          return ::Roupe::TypeChecker::Typed.new(type: joined_type, locals: first.locals.join(second.locals))
        end
        if first_value == second_value
          return ::Roupe::TypeChecker::Typed.new(type: joined_type, locals: first.locals.join(second.locals), value: first_value)
        end
        merged = ::Roupe::TypeChecker::SMT.name(@values.fresh("branch", joined_type))
        joined = first.locals.assume(::Roupe::TypeChecker::SMT.equality(merged, first_value)).join(second.locals.assume(::Roupe::TypeChecker::SMT.equality(merged, second_value)))
        ::Roupe::TypeChecker::Typed.new(type: joined_type, locals: joined, value: merged)
      end

      private def case_node(node, locals, context, expected)
        subject_node = node.predicate
        current = locals
        subject = nil
        if subject_node
          typed = synthesize(subject_node, current, context)
          current = typed.locals
          subject = typed.type
        end
        variable = subject_node.is_a?(::Roupe::AST::LocalVariableReadNode) ? subject_node.name : nil
        remaining = subject
        joined = nil
        node.conditions.each do |clause|
          branch = current
          narrowed = []
          clause.conditions.each do |when_condition|
            typed = subject_node ? synthesize(when_condition, branch, context) : condition(when_condition, branch, context).truthy.then { |truthy| ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: truthy) }
            branch = typed.locals
            checked = typed.type
            if checked.is_a?(::Roupe::TypeChecker::Types::ClassSingleton) && subject
              narrowed << intersect(subject, ::Roupe::TypeChecker::Types::ClassInstance.new(name: checked.name, arguments: []))
            elsif when_condition.is_a?(::Roupe::AST::NilNode) && subject
              narrowed << intersect(subject, nil_type)
            end
          end
          if variable && narrowed.size == clause.conditions.size && !narrowed.empty?
            branch = branch.narrow(variable, ::Roupe::TypeChecker::Types.union(narrowed))
            current_remaining = remaining
            if current_remaining
              remaining = clause.conditions.reduce(current_remaining) { |rest, when_condition| subtract_class(rest, when_condition, context) }
            end
          end
          typed = statements(clause.statements, branch, context, expected)
          previous = joined
          joined = previous ? branches(previous, typed) : typed
        end
        else_clause = node.else_clause
        else_locals = variable && remaining ? current.narrow(variable, remaining) : current
        # The `when`s cover every member of the subject, and the case without `else` does not return nil
        exhaustive = variable && remaining.is_a?(::Roupe::TypeChecker::Types::Bottom)
        else_typed =
          if else_clause
            statements(else_clause.statements, else_locals, context, expected)
          elsif exhaustive
            ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Bottom.new, locals: else_locals)
          elsif expected
            check_type(nil_type, expected, else_locals, node.location)
          else
            ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: else_locals)
          end
        previous = joined
        previous ? branches(previous, else_typed) : else_typed
      end

      # The type without the instances of the class of `when C`, and without nil of `when nil`
      private def subtract_class(subject, condition, context)
        if condition.is_a?(::Roupe::AST::NilNode)
          return subtract(subject, nil_type)
        end
        if condition.is_a?(::Roupe::AST::ConstantReadNode) || condition.is_a?(::Roupe::AST::ConstantPathNode)
          checked = constant(condition, context)
          if checked.is_a?(::Roupe::TypeChecker::Types::ClassSingleton)
            return subtract(subject, ::Roupe::TypeChecker::Types::ClassInstance.new(name: checked.name, arguments: []))
          end
        end
        subject
      end

      private def loop_node(condition_node, body, contract, until_loop, locals, context)
        # The variables and the instance variables assigned in the loop have their declared types and unknown values in
        # it and after it, with the facts of the loop invariants
        assigned = assigned_names(body) + assigned_names(condition_node)
        fields = assigned_fields([condition_node, body], context)
        invariants = contract.filter_map { |clause| clause.is_a?(::Roupe::AST::InvariantNode) ? clause : nil }
        invariants.each { |clause| translate(clause.formula, state_scope(locals, type_context(context)), {}, true) }
        check_loop_invariants(invariants, locals, "before the loop", context)
        # A new object that a round gives is shared, so that the next rounds do not give it again as a new one
        read = []
        collect_read([condition_node, body], false, read)
        entry = release(locals, read, nil).reset(assigned).havoc_fields(fields).havoc_families(changed_families([condition_node, body], context))
        invariants.each do |clause|
          term = translate(clause.formula, state_scope(entry, type_context(context)), {}, false)
          if term
            entry = entry.assume(term)
          end
        end
        condition = condition(condition_node, entry, context)
        breaks = []
        loop_context = context.with(breaks: breaks, nexts: nil, next_type: nil, loop_invariants: invariants)
        body_typed = statements(body, until_loop ? condition.falsy : condition.truthy, loop_context, nil)
        unless body_typed.type.is_a?(::Roupe::TypeChecker::Types::Bottom)
          check_loop_invariants(invariants, body_typed.locals, "at the end of the loop", context)
        end
        # A loop is nil, or the value of a `break`, which leaves it in any round
        finished = until_loop ? condition.truthy : condition.falsy
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types.union([nil_type] + breaks), locals: breaks.empty? ? finished : entry)
      end

      # `break` gives the value of the loop or of the call with the block. In a lambda, it returns from the lambda.
      private def break_node(node, locals, context)
        value = node.value
        breaks = context.breaks
        if breaks.nil? && context.escaping == :lambda
          return to_bottom(jump_value(value, context.return_type, node.location, locals, context))
        end
        typed = value ? synthesize(value, locals, context) : ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: locals)
        if breaks
          breaks << typed.type
        elsif context.escaping == :block
          error("an escaping block cannot `break`", node.location)
        else
          error("`break` is outside a loop or a block", node.location)
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Bottom.new, locals: typed.locals)
      end

      # `next` gives a value of the block, and starts the next round of a loop. In a lambda, it returns from the lambda.
      private def next_node(node, locals, context)
        value = node.value
        nexts = context.nexts
        if nexts.nil? && context.breaks.nil? && context.escaping == :lambda
          return to_bottom(jump_value(value, context.return_type, node.location, locals, context))
        end
        if nexts.nil? && context.breaks.nil?
          error("`next` is outside a loop or a block", node.location)
        end
        typed = jump_value(value, context.next_type, node.location, locals, context)
        if nexts && value
          nexts << typed.type
        end
        invariants = context.loop_invariants
        if invariants && nexts.nil?
          check_loop_invariants(invariants, typed.locals, "at `next`", context)
        end
        to_bottom(typed)
      end

      # The value of `break` and `next`, checked against the expected type
      private def jump_value(value, expected, location, locals, context)
        if value
          return expected && !expected.is_a?(::Roupe::TypeChecker::Types::Void) ? check(value, expected, locals, context) : synthesize(value, locals, context)
        end
        if expected && !expected.is_a?(::Roupe::TypeChecker::Types::Void) && !subtype?(nil_type, expected)
          error("expected `#{expected}`, but nil", location)
        end
        ::Roupe::TypeChecker::Typed.new(type: nil_type, locals: locals)
      end

      # The jump does not return
      private def to_bottom(typed)
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Bottom.new, locals: typed.locals)
      end

      private def return_node(node, locals, context)
        if context.escaping == :block
          error("an escaping block cannot `return`", node.location)
        end
        value = node.value
        return_type = context.return_type
        current = locals
        returned = value ? nil : @verifier.nil_value
        if value
          typed = return_type ? check(value, return_type, locals, context) : synthesize(value, locals, context)
          current = typed.locals
          returned = typed.value
        elsif return_type && !return_type.is_a?(::Roupe::TypeChecker::Types::Void) && !subtype?(nil_type, return_type)
          error("expected `#{return_type}`, but `return` returns nil", node.location)
        end
        frame = context.frame
        if frame && context.escaping.nil?
          check_exit(frame, current, returned, node.location, context)
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Bottom.new, locals: current)
      end

      private def begin_node(node, locals, context, expected)
        else_clause = node.else_clause
        ensure_clause = node.ensure_clause
        # The clauses run in the context of the `ensure` clause, which assigns the instance variables after them
        cleanup = ensure_clause ? assigned_fields(ensure_clause.statements, context) : []
        clause_context = context.with(cleanup: context.cleanup + cleanup)
        # The exceptions of the body that no clause rescues go out of the `begin`
        raised = []
        rescues = node.rescue_clauses.flat_map { |clause| rescued_classes(clause, context) }
        body_context = clause_context.with(raised: raised, rescues: context.rescues + rescues)
        body = statements(node.statements, locals, body_context, else_clause ? nil : expected)
        typed = else_clause ? statements(else_clause.statements, body.locals, clause_context, expected) : body
        # A rescue clause starts with the variables before the body, which may have stopped anywhere: a new object that
        # the body gives is only read in the clause
        read = []
        collect_read(node.statements, false, read)
        rescue_locals = release(locals, read, :view).reset(assigned_names(node.statements)).havoc_fields(assigned_fields(node.statements, context)).havoc_families(changed_families(node.statements, context))
        rescued_types = []
        node.rescue_clauses.each do |clause|
          exceptions = []
          clause.exceptions.each do |exception|
            exception_typed = synthesize(exception, rescue_locals, context)
            members(exception_typed.type).each do |member|
              if member.is_a?(::Roupe::TypeChecker::Types::ClassSingleton)
                exceptions << ::Roupe::TypeChecker::Types::ClassInstance.new(name: member.name, arguments: [])
              else
                element = collection_argument(member, :Array, 0)
                if element.is_a?(::Roupe::TypeChecker::Types::ClassSingleton)
                  exceptions << ::Roupe::TypeChecker::Types::ClassInstance.new(name: element.name, arguments: [])
                else
                  error("`rescue` takes exception classes", exception.location)
                end
              end
            end
          end
          clause_locals = rescue_locals
          exception_type = exceptions.empty? ? class_type(:StandardError) : ::Roupe::TypeChecker::Types.union(exceptions)
          rescued_types << exception_type
          reference = clause.reference
          if reference
            clause_locals = declare_local(reference.name, :let, exception_type, clause_locals, reference.location)
          end
          typed = branches(typed, statements(clause.statements, clause_locals, clause_context.with(rescued: exception_type), expected))
        end
        raised.each do |exception|
          unless rescued_types.any? { |rescued| subtype?(exception.type, rescued) }
            context.raised << exception
          end
        end
        if ensure_clause
          ensured = statements(ensure_clause.statements, typed.locals, context, nil)
          return typed.with(locals: ensured.locals)
        end
        typed
      end

      # The classes of the exceptions that a `rescue` clause takes, read without errors: a clause without them takes
      # `StandardError`
      private def rescued_classes(clause, context)
        if clause.exceptions.empty?
          return [class_type(:StandardError)]
        end
        clause.exceptions.filter_map do |exception|
          path = class_constant(exception, context)
          path ? ::Roupe::TypeChecker::Types::ClassInstance.new(name: path, arguments: []) : nil
        end
      end

      # The names of the local variables that the code assigns
      private def assigned_names(node)
        names = []
        collect_assigned(node, names)
        names.uniq
      end

      private def collect_assigned(value, names)
        case value
        when ::Roupe::AST::LocalVariableWriteNode
          names << value.name
          collect_assigned(value.value, names)
        when ::Roupe::AST::OperatorWriteNode
          target = value.target
          if target.is_a?(::Roupe::AST::LocalVariableTargetNode)
            names << target.name
          end
          collect_assigned(value.value, names)
        when ::Roupe::AST::MultiWriteNode
          (value.lefts + value.rights).each do |target|
            if target.is_a?(::Roupe::AST::LocalVariableTargetNode)
              names << target.name
            end
          end
          collect_assigned(value.value, names)
        when ::Array
          value.each { |element| collect_assigned(element, names) }
        when ::Roupe::Location, ::Roupe::AST::DefNode, ::Roupe::AST::LambdaNode
          nil
        when ::Data
          value.to_h.each_value { |field| collect_assigned(field, names) }
        end
      end

      # --- Conditions

      # The variables when the condition is true and false
      private def condition(node, locals, context)
        case node
        when ::Roupe::AST::LocalVariableReadNode
          local = locals.get(node.name)
          unless local
            error("`#{node.name}` is not declared", node.location)
            return ::Roupe::TypeChecker::Condition.new(type: invalid, truthy: locals, falsy: locals)
          end
          truthy = @verifier.truthy(local.value)
          ::Roupe::TypeChecker::Condition.new(
            type: local.current,
            truthy: locals.narrow(node.name, truthy_part(local.current)).assume(truthy),
            falsy: locals.narrow(node.name, falsy_part(local.current)).assume(::Roupe::TypeChecker::SMT.negation(truthy))
          )
        when ::Roupe::AST::ParenthesesNode
          body = node.body
          if body && body.body.size == 1
            return condition(body.body.fetch(0), locals, context)
          end
          value_condition(synthesize(node, locals, context))
        when ::Roupe::AST::AndNode
          left = condition(node.left, locals, context)
          right = condition(node.right, left.truthy, context)
          ::Roupe::TypeChecker::Condition.new(type: ::Roupe::TypeChecker::Types.union([falsy_part(left.type), right.type]), truthy: right.truthy, falsy: left.falsy.join(right.falsy))
        when ::Roupe::AST::OrNode
          left = condition(node.left, locals, context)
          right = condition(node.right, left.falsy, context)
          ::Roupe::TypeChecker::Condition.new(type: ::Roupe::TypeChecker::Types.union([truthy_part(left.type), right.type]), truthy: left.truthy.join(right.truthy), falsy: right.falsy)
        when ::Roupe::AST::CallNode
          call_condition(node, locals, context)
        else
          value_condition(synthesize(node, locals, context))
        end
      end

      # The facts that the value is truthy and falsy
      private def value_condition(typed)
        value = typed.value
        unless value
          return ::Roupe::TypeChecker::Condition.new(type: typed.type, truthy: typed.locals, falsy: typed.locals)
        end
        truthy = @verifier.truthy(value)
        ::Roupe::TypeChecker::Condition.new(type: typed.type, truthy: typed.locals.assume(truthy), falsy: typed.locals.assume(::Roupe::TypeChecker::SMT.negation(truthy)))
      end

      # `!x`, `x.nil?`, and `x.is_a?(C)` narrow `x`
      private def call_condition(node, locals, context)
        receiver = node.receiver
        if receiver && node.name == :! && node.arguments.empty?
          inner = condition(receiver, locals, context)
          return ::Roupe::TypeChecker::Condition.new(type: ::Roupe::TypeChecker::Types::Bool.new, truthy: inner.falsy, falsy: inner.truthy)
        end
        typed = synthesize(node, locals, context)
        base = value_condition(typed)
        if receiver.is_a?(::Roupe::AST::LocalVariableReadNode)
          local = typed.locals.get(receiver.name)
          if local
            if node.name == :nil? && node.arguments.empty?
              return ::Roupe::TypeChecker::Condition.new(
                type: typed.type,
                truthy: base.truthy.narrow(receiver.name, intersect(local.current, nil_type)),
                falsy: base.falsy.narrow(receiver.name, subtract(local.current, nil_type))
              )
            end
            argument = node.arguments[0]
            if (node.name == :is_a? || node.name == :kind_of? || node.name == :instance_of?) && node.arguments.size == 1 && argument
              checked = synthesize(argument, typed.locals, context).type
              if checked.is_a?(::Roupe::TypeChecker::Types::ClassSingleton)
                instance_type = ::Roupe::TypeChecker::Types::ClassInstance.new(name: checked.name, arguments: [])
                return ::Roupe::TypeChecker::Condition.new(
                  type: typed.type,
                  truthy: base.truthy.narrow(receiver.name, intersect(local.current, instance_type)),
                  falsy: base.falsy.narrow(receiver.name, subtract(local.current, instance_type))
                )
              end
            end
          end
        end
        base
      end

      # `a && b` and `a || b`, whose right side is checked against the expected type. The value is the value of the side
      # that it returns.
      private def logical(node, locals, context, expected)
        left = condition(node.left, locals, context)
        and_node = node.is_a?(::Roupe::AST::AndNode)
        right_locals = and_node ? left.truthy : left.falsy
        right = expected ? check(node.right, expected, right_locals, context) : synthesize(node.right, right_locals, context)
        left_type = and_node ? falsy_part(left.type) : truthy_part(left.type)
        returned = ::Roupe::TypeChecker::Typed.new(type: left_type, locals: and_node ? left.falsy : left.truthy, value: simple_value(node.left, locals))
        branches(returned, right)
      end

      # Without `nil` and `false`
      private def truthy_part(subject)
        ::Roupe::TypeChecker::Types.union(members(subject).filter_map do |member|
          case member
          when ::Roupe::TypeChecker::Types::Nil
            nil
          when ::Roupe::TypeChecker::Types::Literal
            member.value == false ? nil : member
          when ::Roupe::TypeChecker::Types::Bool
            ::Roupe::TypeChecker::Types::Literal.new(value: true)
          else
            member
          end
        end)
      end

      # Only `nil` and `false`
      private def falsy_part(subject)
        ::Roupe::TypeChecker::Types.union(members(subject).filter_map do |member|
          case member
          when ::Roupe::TypeChecker::Types::Nil
            member
          when ::Roupe::TypeChecker::Types::Literal
            member.value == false ? member : nil
          when ::Roupe::TypeChecker::Types::Bool
            ::Roupe::TypeChecker::Types::Literal.new(value: false)
          when ::Roupe::TypeChecker::Types::Unknown
            ::Roupe::TypeChecker::Types.optional(::Roupe::TypeChecker::Types::Literal.new(value: false))
          else
            nil
          end
        end)
      end

      # The members that are `target`, with a member narrowed to `target` when `target` is its subtype. A value of a
      # type parameter that is of `target` is what its upper bound gives, and of `target` without a bound. An object
      # of a class can be of a module or an interface that the class does not have, as a subclass has it.
      private def intersect(subject, target)
        if subject.is_a?(::Roupe::TypeChecker::Types::Unknown)
          return target
        end
        ::Roupe::TypeChecker::Types.union(members(subject).filter_map do |member|
          if subtype?(member, target)
            member
          elsif subtype?(target, member)
            target
          elsif member.is_a?(::Roupe::TypeChecker::Types::Variable)
            bound = @subtyping.upper_bound(member)
            bound ? intersect(bound, target) : target
          elsif (mixed_in?(member) && named?(target)) || (mixed_in?(target) && named?(member))
            target
          else
            nil
          end
        end)
      end

      # A class, a module, or an interface
      private def named?(subject)
        subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) || subject.is_a?(::Roupe::TypeChecker::Types::Interface)
      end

      # A module or an interface, which the objects of classes that are not related can be
      private def mixed_in?(subject)
        case subject
        when ::Roupe::TypeChecker::Types::Interface
          true
        when ::Roupe::TypeChecker::Types::ClassInstance
          definition = @definitions.class_definition(subject.name)
          definition ? definition.kind == :module || definition.kind == :interface : false
        else
          false
        end
      end

      # The members that are not `target`
      private def subtract(subject, target)
        if subject.is_a?(::Roupe::TypeChecker::Types::Unknown)
          return subject
        end
        ::Roupe::TypeChecker::Types.union(members(subject).reject { |member| subtype?(member, target) })
      end

      # --- Calls

      private def call(node, locals, context, expected)
        receiver = node.receiver
        if receiver.nil? && node.name == :raise
          return raise_call(node, locals, context)
        end
        current = locals
        receiver_type = context.self_type
        receiver_value = nil
        block_called = false
        if receiver.is_a?(::Roupe::AST::LocalVariableReadNode) && noescape_local?(receiver, current)
          # A block that does not escape can be called
          check_captured(receiver, current, context)
          local = current.get(receiver.name)
          receiver_type = local ? local.current : invalid
          block_called = true
        elsif receiver
          literal_type = expected ? frozen_literal(node, expected) : nil
          typed =
            if receiver.is_a?(::Roupe::AST::LocalVariableReadNode)
              # A receiver does not take the object of a variable
              local_read(receiver, current)
            elsif literal_type
              check(receiver, literal_type, current, context)
            else
              synthesize(receiver, current, context)
            end
          current = typed.locals
          receiver_type = typed.type
          receiver_value = typed.value
        end
        # The methods of a value of `N < Node` are those of `Node`, which is also the `self` of their types
        receiver_type = @subtyping.bounded(receiver_type)
        optional = false
        if node.safe_navigation
          optional = members(receiver_type).any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) }
          receiver_type = subtract(receiver_type, nil_type)
        end
        # The facts can show that the receiver is not the members without the method
        known_receiver = receiver_value
        if known_receiver && members(receiver_type).any? { |member| lookup(member, node.name).nil? }
          receiver_type = refine(receiver_type, known_receiver, current)
        end
        block = node.block
        returned = call_method(
          receiver_type, node.name, node.arguments, nil, block, receiver, node.name_location, node.location, current, context, expected,
          known_receiver
        )
        # A block that does not escape is the code of the caller, which changes what the caller can: any field
        called = block_called ? returned.with(locals: returned.locals.havoc_families(@values.mutable_families)) : returned
        if receiver && node.name == :freeze && node.arguments.empty? && block.nil? && !optional
          frozen_object = freeze_call(receiver, receiver_type, known_receiver, called, node.location)
          if frozen_object
            return frozen_object
          end
        end
        result_type = optional ? ::Roupe::TypeChecker::Types.optional(called.type) : called.type
        defining = known_receiver ? predicate_fact(node, known_receiver, receiver_type, current, context) : nil
        if defining
          value = @verifier.fresh(node.name.to_s, ::Roupe::TypeChecker::Types::Bool.new)
          defined = ::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.equality(value, @verifier.true_value), defining)
          return ::Roupe::TypeChecker::Typed.new(type: result_type, locals: called.locals.assume(defined), value: value)
        end
        ::Roupe::TypeChecker::Typed.new(type: result_type, locals: called.locals, value: optional ? nil : called.value)
      end

      # The type that the expected type of `[a, b].freeze` or `{ a => b }.freeze` tells of the literal: the array or the
      # hash of the expected type, before it is frozen. It is nil for the other calls, and when no array or hash is
      # expected.
      private def frozen_literal(node, expected)
        unless node.name == :freeze && node.arguments.empty? && node.block.nil? && !node.safe_navigation
          return nil
        end
        receiver = node.receiver
        name = receiver.is_a?(::Roupe::AST::ArrayNode) ? :Array : (receiver.is_a?(::Roupe::AST::HashNode) ? :Hash : nil)
        unless name
          return nil
        end
        found = members(expected).find { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.name == [name] }
        found.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? found.with(ownership: nil) : nil
      end

      # `xs.freeze` of a new array, hash, or string, which does not change from then on, as no other reference can
      # change a new object. Its state is the state at `freeze`. It is nil for the objects of the other classes.
      private def freeze_call(receiver, receiver_type, receiver_value, called, location)
        classes = members(receiver_type)
        unless !classes.empty? && classes.all? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && @verifier.observed?(member.name) }
          return nil
        end
        if classes.all? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.ownership == :frozen }
          return called.with(type: receiver_type, value: receiver_value)
        end
        frozen_type = ::Roupe::TypeChecker::Types.union(classes.map { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? member.with(ownership: :frozen) : member })
        # A string literal without interpolation is an object that nothing else has
        unless new?(receiver_type) && classes.all? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.ownership == :fresh } || receiver.is_a?(::Roupe::AST::StringNode)
          error("only a new object can be frozen, and `#{receiver.location.text.gsub(/\s+/, " ")}` is `#{receiver_type}`", location)
          return called.with(type: frozen_type, value: receiver_value)
        end
        value = receiver_value || ::Roupe::TypeChecker::SMT.name(@values.fresh("frozen", frozen_type))
        current = called.locals
        classes.each do |member|
          if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            family = @verifier.state_family(member.name)
            current = current.assume(::Roupe::TypeChecker::SMT.equality(::Roupe::TypeChecker::SMT.apply(@values.frozen_version(family), [value]), current.read(family, value)))
          end
        end
        if receiver.is_a?(::Roupe::AST::LocalVariableReadNode)
          current = current.narrow(receiver.name, frozen_type)
        end
        ::Roupe::TypeChecker::Typed.new(type: frozen_type, locals: current, value: value)
      end

      # What `x.nil?`, `x.is_a?(C)`, `!x`, `x == y`, and `x != y` say about the values. `==` is of the values that
      # the core compares by identity.
      private def predicate_fact(node, receiver, receiver_type, locals, context)
        arguments = node.arguments
        argument = arguments[0]
        if arguments.empty?
          case node.name
          when :nil?
            return ::Roupe::TypeChecker::SMT.equality(receiver, @verifier.nil_value)
          when :!
            return ::Roupe::TypeChecker::SMT.negation(@verifier.truthy(receiver))
          end
          return nil
        end
        unless arguments.size == 1 && argument
          return nil
        end
        if node.name == :is_a? || node.name == :kind_of?
          path = class_constant(argument, context)
          return path ? @verifier.instance_of(path, receiver) : nil
        end
        if (node.name == :== || node.name == :!=) && members(receiver_type).all? { |member| identity_compared?(member) || identity_equal?(member) }
          other = simple_value(argument, locals)
          unless other
            return nil
          end
          equality = ::Roupe::TypeChecker::SMT.equality(receiver, other)
          return node.name == :== ? equality : ::Roupe::TypeChecker::SMT.negation(equality)
        end
        nil
      end

      # `nil`, `true`, `false`, and the symbols are equal only to themselves
      private def identity_compared?(member)
        case member
        when ::Roupe::TypeChecker::Types::Nil, ::Roupe::TypeChecker::Types::Bool
          true
        when ::Roupe::TypeChecker::Types::Literal
          value = member.value
          value == true || value == false || value.is_a?(::Symbol)
        when ::Roupe::TypeChecker::Types::ClassInstance
          [[:Symbol], [:NilClass], [:TrueClass], [:FalseClass]].include?(member.name)
        else
          false
        end
      end

      # `==` of `BasicObject`, which compares the identities
      private def identity_equal?(member)
        found = lookup(member, :==)
        found ? found.method.owner == [:BasicObject] : false
      end

      # The class of a constant, without reporting errors
      private def class_constant(node, context)
        unless node.is_a?(::Roupe::AST::ConstantReadNode) || node.is_a?(::Roupe::AST::ConstantPathNode)
          return nil
        end
        names, absolute = @definitions.constant_names(node)
        path = @definitions.environment.resolve(names, absolute, context.scopes)
        declaration = path ? @definitions.environment.declaration(path) : nil
        declaration && (declaration.kind == :class || declaration.kind == :module || declaration.kind == :data) ? path : nil
      end

      # `raise` does not return
      # `raise E`, `raise new E(...)`, `raise "message"` (a `RuntimeError`), and `raise` in a `rescue` clause
      private def raise_call(node, locals, context)
        current = locals
        types = []
        node.arguments.each do |argument|
          typed = synthesize(argument, current, context)
          current = typed.locals
          types << typed.type
        end
        first = types[0]
        exception =
          if first.nil?
            context.rescued || class_type(:RuntimeError)
          else
            ::Roupe::TypeChecker::Types.union(members(first).map do |member|
              case member
              when ::Roupe::TypeChecker::Types::ClassSingleton
                ::Roupe::TypeChecker::Types::ClassInstance.new(name: member.name, arguments: [])
              when ::Roupe::TypeChecker::Types::ClassInstance
                member.name == [:String] ? class_type(:RuntimeError) : member.with(ownership: nil)
              when ::Roupe::TypeChecker::Types::Literal
                class_type(:RuntimeError)
              else
                member
              end
            end)
          end
        raise_exception(exception, node.location, context)
        members(exception).each do |member|
          if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && checked?(member)
            exceptional_exit(member, current, node.location, context)
          end
        end
        ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Bottom.new, locals: current)
      end

      # Calls a method of `receiver_type` with the argument nodes, or with the types of the arguments when
      # `argument_types` is given. `receiver` is nil for a call on `self` without a receiver.
      private def call_method(receiver_type, name, arguments, argument_types, block, receiver, name_location, location, locals, context, expected, receiver_value = nil, argument_values = {})
        receivers = members(receiver_type)
        if receivers.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Bottom) }
          return ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types::Bottom.new, locals: locals)
        end
        if receivers.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Invalid) }
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(arguments, block, locals, context))
        end
        found = []
        missing = []
        receivers.each do |member|
          method = lookup(member, name)
          if method
            found << [member, method]
          else
            missing << member
          end
        end
        unless missing.empty?
          report_missing_method(missing, name, receiver_type, name_location)
        end
        if !missing.empty? || found.empty?
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(arguments, block, locals, context))
        end
        first_receiver, first_found = found.fetch(0)
        method = first_found.method
        if method.visibility == :private && receiver && !receiver.is_a?(::Roupe::AST::SelfNode)
          error("`#{name}` is private", name_location)
        end
        # `with` of a data with `private new` is used only in its methods, as `new`
        owner = @definitions.class_definition(method.owner)
        if name == :with && owner && owner.private_new && context.class_name != method.owner
          error("`#{method.owner.join("::")}` has `private new`, and `with` is used only in its methods", name_location)
        end
        foreign = !receiver.nil? && !receiver.is_a?(::Roupe::AST::SelfNode)
        called = call_overloads(first_receiver, first_found, arguments, argument_types, block, name_location, location, locals, context, expected, foreign)
        # The other members of a union receiver use the types inferred for the first
        types = found.map do |member_receiver, member_found|
          if member_receiver == first_receiver
            called.type
          else
            overload = member_found.method.overloads.fetch(0)
            bind_receiver(::Roupe::TypeChecker::Types.substitute(::Roupe::TypeChecker::Types.substitute(overload.return_type, member_found.mapping), called.inferred), member_receiver)
          end
        end
        typed = ::Roupe::TypeChecker::Typed.new(type: ::Roupe::TypeChecker::Types.union(types), locals: called.locals)
        values = called.values.merge(argument_values)
        if found.size == 1
          chosen = method.overload(called.overload)
          element = receiver_value && block.nil? ? element_type(chosen, first_found, first_receiver, receiver_value, arguments, values, called.locals, foreign) : nil
          narrowed = element ? typed.with(type: element) : typed
          return fresh_result(call_contract(chosen, receiver, receiver_type, receiver_value, arguments, values, narrowed, name_location, locals, context))
        end
        # A receiver of a union calls one of the methods, whose postconditions are not known
        found.each do |member_receiver, member_found|
          member_bound = ::Roupe::TypeChecker::Bound.new(term: receiver_value || @verifier.fresh("receiver", member_receiver), type: member_receiver)
          check_requires(member_found.method, member_bound, parameter_bounds(member_found.method, arguments, locals, values), typed.locals, name_location)
        end
        typed
      end

      # The type of `xs[i]`, `xs.first`, and `xs.last` of an `Array`, and of `s[i]` of a `String`, where the facts show
      # that the element is there: the declared `T?` without its `nil`. An index is within the size, from the first or
      # from the last, `-xs.size ≤ i < xs.size`, and the first and the last elements are of `xs.size > 0`. It is nil
      # for the other calls, and where the facts do not show it.
      private def element_type(method, found, receiver_type, receiver, arguments, values, locals, foreign)
        method_type = method.overloads.fetch(0)
        requireds = method_type.parameters.requireds
        parameter = requireds[0]
        argument = arguments[0]
        indexed = method.name == :[] && (method.owner == [:Array] || method.owner == [:String]) && arguments.size == 1 && requireds.size == 1
        ended = (method.name == :first || method.name == :last) && method.owner == [:Array] && arguments.empty? && requireds.empty?
        index = nil
        if indexed && argument && parameter.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && parameter.name == [:Integer]
          index = values[argument]
        end
        unless ended || index
          return nil
        end
        goal = @verifier.within_size(receiver_type, receiver, index, locals)
        unless goal && @verifier.prove(locals.facts, goal, {}).status == :unsat
          return nil
        end
        element = ::Roupe::TypeChecker::Types.union(members(method_type.return_type).reject { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) })
        bind_receiver(::Roupe::TypeChecker::Types.substitute(foreign ? ::Roupe::TypeChecker::Types.adapt(element, :own, :view) : element, found.mapping), receiver_type)
      end

      # One error for the members of the receiver without the method
      private def report_missing_method(missing, name, receiver_type, location)
        if missing.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Nil) }
          error("`#{name}` is called on `#{receiver_type}`, which can be nil", location)
        elsif missing.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Unknown) }
          error("`#{name}` is called on `unknown`: narrow its type first", location)
        elsif missing.any? { |member| member.is_a?(::Roupe::TypeChecker::Types::Void) }
          error("`#{name}` is called on the value of a `void` method", location)
        elsif missing.size == 1 || missing.size == members(receiver_type).size
          error("`#{name}` is not a method of `#{missing.size == 1 ? missing.fetch(0) : receiver_type}`", location)
        else
          shown = missing.take(3).map { |member| "`#{member}`" }.join(", ")
          more = missing.size > 3 ? ", and #{missing.size - 3} more" : ""
          error("`#{name}` is not a method of #{shown}#{more} in `#{receiver_type}`", location)
        end
      end

      private def synthesize_arguments(arguments, block, locals, context)
        current = locals
        arguments.each { |argument| current = synthesize(argument, current, context).locals }
        if block.is_a?(::Roupe::AST::BlockArgumentNode)
          current = synthesize(block.expression, current, context).locals
        end
        current
      end

      # The first overload whose arguments have no error, or the errors of the first one
      private def call_overloads(receiver_type, found, arguments, argument_types, block, name_location, location, locals, context, expected, foreign = false)
        overloads = found.method.overloads
        if overloads.size > 1
          overloads.each_with_index do |overload, index|
            count = @diagnostics.size
            raised_count = context.raised.size
            called = check_arguments(found.method.name, overload, found.mapping, receiver_type, arguments, argument_types, block, name_location, location, locals, context, expected, foreign)
            if @diagnostics.size == count
              return called.with(overload: index)
            end
            @diagnostics.slice!(count..)
            context.raised.slice!(raised_count..)
          end
        end
        check_arguments(found.method.name, overloads.fetch(0), found.mapping, receiver_type, arguments, argument_types, block, name_location, location, locals, context, expected, foreign)
      end

      private def bind_receiver(subject, receiver_type)
        instance_type = receiver_type.is_a?(::Roupe::TypeChecker::Types::ClassSingleton) ? ::Roupe::TypeChecker::Types::ClassInstance.new(name: receiver_type.name, arguments: []) : receiver_type
        ::Roupe::TypeChecker::Types.bind_self(subject, receiver_type, instance_type)
      end

      private def fresh_variable(name)
        ::Roupe::TypeChecker::Types::Variable.new(name: :"#{name}'#{@counter += 1}")
      end

      # Checks the arguments against a method type. The type parameters of the method are inferred from the arguments
      # and the block.
      private def check_arguments(name, method_type, mapping, receiver_type, arguments, argument_types, block, name_location, location, locals, context, expected, foreign = false)
        renaming = mapping.dup
        method_type.type_parameters.each { |parameter| renaming[parameter.name] = fresh_variable(parameter.name) }
        free = method_type.type_parameters.map { |parameter| renaming.fetch(parameter.name) }.filter_map { |variable| variable.is_a?(::Roupe::TypeChecker::Types::Variable) ? variable.name : nil }
        # Another object sees the representation of the receiver, which the method declares with `own`, as views, and
        # gives its parameters of the representation new objects. The `own` in the type arguments of the receiver is
        # of the object whose field it is.
        prepare = ->(subject) do
          declared = foreign ? ::Roupe::TypeChecker::Types.adapt(subject, :own, :fresh) : subject
          bind_receiver(::Roupe::TypeChecker::Types.substitute(declared, renaming), receiver_type)
        end
        prepare_result = ->(subject) do
          declared = foreign ? ::Roupe::TypeChecker::Types.adapt(subject, :own, :view) : subject
          bind_receiver(::Roupe::TypeChecker::Types.substitute(declared, renaming), receiver_type)
        end
        parameters = method_type.parameters
        inferred = {}
        current = locals

        # The keyword arguments are the last argument without braces
        last = arguments[-1]
        keywords = last.is_a?(::Roupe::AST::KeywordHashNode) ? last : nil
        positional = keywords ? arguments.take(arguments.size - 1) : arguments
        positional_parameters = parameters.requireds + parameters.optionals
        splat = positional.any? { |argument| argument.is_a?(::Roupe::AST::SplatNode) }
        if !splat && argument_types.nil?
          maximum = parameters.rest ? nil : positional_parameters.size
          if positional.size < parameters.requireds.size || (maximum && positional.size > maximum)
            expected_count = maximum == parameters.requireds.size ? "#{maximum}" : (maximum ? "#{parameters.requireds.size}..#{maximum}" : "#{parameters.requireds.size} or more")
            error("`#{name}` takes #{expected_count} arguments, but #{positional.size} given", name_location)
          end
        end
        # The nodes are the keys by their identity: the hash of a node is of all its tree
        values = {}
        values.compare_by_identity
        positional.each_with_index do |argument, index|
          parameter = positional_parameters[index] || parameters.rest
          given = argument_types ? argument_types[index] : nil
          if argument.is_a?(::Roupe::AST::SplatNode) || parameter.nil?
            current = given ? current : synthesize(argument, current, context).locals
          else
            checked = check_argument(argument, given, prepare.call(parameter), free, inferred, current, context)
            current = checked.locals
            value = checked.value
            if value
              values[argument] = value
            end
          end
        end

        if keywords
          given_names = []
          keywords.elements.each do |element|
            key = element.is_a?(::Roupe::AST::AssocNode) ? element.key : nil
            if element.is_a?(::Roupe::AST::AssocNode) && key.is_a?(::Roupe::AST::SymbolNode)
              keyword = key.value
              given_names << keyword
              parameter = parameters.required_keywords[keyword] || parameters.optional_keywords[keyword] || parameters.keyword_rest
              if parameter
                checked = check_argument(element.value, nil, prepare.call(parameter), free, inferred, current, context)
                current = checked.locals
                value = checked.value
                if value
                  values[element.value] = value
                end
              else
                error("`#{name}` has no keyword `#{keyword}`", key.location)
                current = synthesize(element.value, current, context).locals
              end
            else
              current = synthesize(element.is_a?(::Roupe::AST::AssocSplatNode) ? element.value : element.key, current, context).locals
            end
          end
          splatted = keywords.elements.any? { |element| element.is_a?(::Roupe::AST::AssocSplatNode) }
          missing = parameters.required_keywords.keys - given_names
          if !splatted && !missing.empty?
            error("`#{name}` needs the keywords #{missing.map { |keyword| "`#{keyword}`" }.join(", ")}", name_location)
          end
        elsif !parameters.required_keywords.empty?
          error("`#{name}` needs the keywords #{parameters.required_keywords.keys.map { |keyword| "`#{keyword}`" }.join(", ")}", name_location)
        end

        # The expected type decides the type parameters that the arguments did not, before the block, as `Array⟨U⟩` of
        # `map`
        if expected && !free.empty? && !expected.is_a?(::Roupe::TypeChecker::Types::Void) && !expected.is_a?(::Roupe::TypeChecker::Types::Unknown)
          infer_expected(prepare_result.call(method_type.return_type), expected, free, inferred)
        end

        method_block = method_type.block
        breaks = []
        case block
        when ::Roupe::AST::BlockNode
          if method_block
            function = ::Roupe::TypeChecker::Types.substitute(prepare_result.call(method_block.function), inferred)
            if function.is_a?(::Roupe::TypeChecker::Types::Function)
              current = block_node(block, function, method_block.escaping, free, inferred, breaks, current, context)
            end
          else
            error("`#{name}` takes no block", block.location)
            current = synthesize_arguments([], nil, current, context)
          end
        when ::Roupe::AST::BlockArgumentNode
          expression = block.expression
          if method_block.nil?
            error("`#{name}` takes no block", block.location)
          elsif expression.is_a?(::Roupe::AST::SymbolNode)
            # `&:name` calls the method of the element
            nil
          elsif expression.is_a?(::Roupe::AST::LocalVariableReadNode) && noescape_local?(expression, current)
            # A block that does not escape is passed only to a parameter that does not escape
            if method_block.escaping
              error("`#{expression.name}` does not escape, and cannot be passed to an escaping block", expression.location)
            end
            check_captured(expression, current, context)
          else
            current = check_argument(expression, nil, prepare.call(::Roupe::TypeChecker::Types.optional(method_block.function)), free, inferred, current, context).locals
          end
        else
          if method_block && method_block.required
            error("`#{name}` needs a block", name_location)
          end
        end

        # The type parameters that nothing decided are their upper bounds, and `unknown` without one. The others are
        # subtypes of their upper bounds, which can refer to the type parameters.
        decided = inferred.keys
        method_type.type_parameters.each_with_index do |parameter, index|
          variable = free.fetch(index)
          declared = parameter.upper_bound
          unless inferred.key?(variable)
            inferred[variable] = declared ? closed_type(::Roupe::TypeChecker::Types.substitute(bind_receiver(::Roupe::TypeChecker::Types.substitute(declared, renaming), receiver_type), inferred), free) : unknown_type
          end
        end
        method_type.type_parameters.each_with_index do |parameter, index|
          variable = free.fetch(index)
          declared = parameter.upper_bound
          argument = inferred[variable]
          if declared && argument && decided.include?(variable)
            bound = ::Roupe::TypeChecker::Types.substitute(bind_receiver(::Roupe::TypeChecker::Types.substitute(declared, renaming), receiver_type), inferred)
            unless subtype?(argument, bound)
              owner = name == :new && receiver_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? receiver_type.name.join("::") : name.to_s
              error("the type parameter `#{parameter.name}` of `#{owner}` is `#{argument}`, which is not `#{bound}`", name_location)
            end
          end
        end
        method_type.raises.each { |exception| raise_exception(::Roupe::TypeChecker::Types.substitute(prepare.call(exception), inferred), name_location, context) }
        # A call with a block is also the value of a `break` in the block
        return_type = ::Roupe::TypeChecker::Types.union([::Roupe::TypeChecker::Types.substitute(prepare_result.call(method_type.return_type), inferred)] + breaks)
        ::Roupe::TypeChecker::Called.new(type: return_type, locals: current, inferred: inferred, overload: 0, values: values)
      end

      # Checks an argument, inferring the free type variables of the parameter. The value is of the argument.
      private def check_argument(argument, given, parameter, free, inferred, locals, context)
        substituted = ::Roupe::TypeChecker::Types.substitute(parameter, inferred)
        open = ::Roupe::TypeChecker::Types.variables(substituted).any? { |variable| free.include?(variable) }
        if given
          infer(substituted, given, free, inferred)
          unless subtype?(given, ::Roupe::TypeChecker::Types.substitute(substituted, inferred))
            error("expected `#{::Roupe::TypeChecker::Types.substitute(substituted, inferred)}`, but `#{given}`", argument.location)
          end
          return ::Roupe::TypeChecker::Typed.new(type: given, locals: locals)
        end
        unless open
          return check(argument, substituted, locals, context)
        end
        typed = synthesize(argument, locals, context)
        infer(substituted, widen(typed.type), free, inferred)
        bound = ::Roupe::TypeChecker::Types.substitute(substituted, inferred)
        unless subtype?(typed.type, bound)
          error("expected `#{bound}`, but `#{typed.type}`", argument.location)
        end
        typed
      end

      # Binds the free variables in `parameter` to make `argument` its subtype
      private def infer(parameter, argument, free, inferred)
        case parameter
        when ::Roupe::TypeChecker::Types::Variable
          if free.include?(parameter.name)
            existing = inferred[parameter.name]
            inferred[parameter.name] =
              if existing.nil?
                argument
              elsif subtype?(argument, existing)
                existing
              elsif subtype?(existing, argument)
                argument
              else
                ::Roupe::TypeChecker::Types.union([existing, argument])
              end
          end
        when ::Roupe::TypeChecker::Types::ClassInstance
          instances = members(argument).filter_map do |member|
            case member
            when ::Roupe::TypeChecker::Types::ClassInstance
              @subtyping.ancestors(member).find { |ancestor| ancestor.name == parameter.name }
            when ::Roupe::TypeChecker::Types::Tuple
              parameter.name == [:Array] ? ::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [::Roupe::TypeChecker::Types.union(member.types)]) : nil
            else
              nil
            end
          end
          instances.each do |ancestor|
            parameter.arguments.each_with_index do |parameter_argument, index|
              argument_argument = ancestor.arguments[index]
              if argument_argument
                infer(parameter_argument, argument_argument, free, inferred)
              end
            end
          end
        when ::Roupe::TypeChecker::Types::Union
          # `T | nil` against `String | nil` binds `T` to `String`
          open = parameter.types.select { |member| ::Roupe::TypeChecker::Types.variables(member).any? { |variable| free.include?(variable) } }
          closed = parameter.types - open
          rest = ::Roupe::TypeChecker::Types.union(members(argument).reject { |member| closed.any? { |closed_member| subtype?(member, closed_member) } })
          if open.size == 1 && !rest.is_a?(::Roupe::TypeChecker::Types::Bottom)
            infer(open.fetch(0), rest, free, inferred)
          end
        when ::Roupe::TypeChecker::Types::Tuple
          if argument.is_a?(::Roupe::TypeChecker::Types::Tuple) && argument.types.size == parameter.types.size
            parameter.types.each_with_index { |member, index| infer(member, argument.types.fetch(index), free, inferred) }
          end
        when ::Roupe::TypeChecker::Types::Function
          if argument.is_a?(::Roupe::TypeChecker::Types::Function)
            parameter.parameters.each_with_index do |member, index|
              argument_parameter = argument.parameters[index]
              if argument_parameter
                infer(member, argument_parameter, free, inferred)
              end
            end
            infer(parameter.return_type, argument.return_type, free, inferred)
          end
        end
      end

      # Binds the free variables in the return type to the members of the expected type
      private def infer_expected(return_type, expected, free, inferred)
        case return_type
        when ::Roupe::TypeChecker::Types::Variable
          if free.include?(return_type.name) && !inferred.key?(return_type.name)
            inferred[return_type.name] = expected
          end
        when ::Roupe::TypeChecker::Types::ClassInstance
          target = members(expected).find { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.name == return_type.name }
          if target.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            return_type.arguments.each_with_index do |argument, index|
              target_argument = target.arguments[index]
              if target_argument
                infer_expected(argument, target_argument, free, inferred)
              end
            end
          end
        when ::Roupe::TypeChecker::Types::Union
          open = return_type.types.select { |member| ::Roupe::TypeChecker::Types.variables(member).any? { |variable| free.include?(variable) } }
          if open.size == 1
            closed = return_type.types - open
            rest = ::Roupe::TypeChecker::Types.union(members(expected).reject { |member| closed.any? { |closed_member| subtype?(member, closed_member) } })
            infer_expected(open.fetch(0), rest, free, inferred)
          end
        end
      end

      # The parameters of a block come from the function of the method, and its value decides the free type variables
      # of the return type. The variables the block assigns have their declared types after it.
      #
      # A block that does not escape raises its exceptions in the method, and collects the values of `break` in `breaks`.
      # An escaping block raises only the exceptions of its function, and cannot assign the variables outside it.
      private def block_node(node, function, escapes, free, inferred, breaks, locals, context)
        parameter_types = function.parameters.map { |parameter| ::Roupe::TypeChecker::Types.substitute(parameter, inferred) }
        # A block runs any number of times: the variables and the instance variables that it assigns have unknown values
        # in it and after it. An escaping block runs after the method, which may have changed anything.
        assigned = assigned_names(node.body)
        fields = escapes ? [] : assigned_fields(node.body, context)
        families = escapes ? [] : changed_families(node.body, context)
        # A new object that a round gives is shared, and an escaping block has the new objects that it reads
        read = []
        collect_read(node.body, escapes, read)
        released = release(locals, read, nil)
        inner = escapes ? escaped(released) : released.havoc(assigned).havoc_fields(fields).havoc_families(families)
        parameters = node.parameters
        if parameters
          requireds = parameters.requireds
          first = parameter_types[0]
          # `|key, value|` takes the members of a tuple
          types = requireds.size > 1 && parameter_types.size == 1 && first.is_a?(::Roupe::TypeChecker::Types::Tuple) ? first.types : parameter_types
          requireds.each_with_index do |parameter, index|
            given = types[index] || nil_type
            parameter_type = closed_type(given, free)
            case parameter
            when ::Roupe::AST::RequiredParameterNode
              annotation = parameter.type
              declared = annotation ? resolve(annotation, context) : parameter_type
              inner = declare_local(parameter.name, :let, declared, inner, parameter.name_location)
            when ::Roupe::AST::MultiTargetNode
              inner = declare_targets(parameter.lefts, parameter.rest, parameter.rights, :let, parameter_type, inner)
            end
          end
        end
        return_type = ::Roupe::TypeChecker::Types.substitute(function.return_type, inferred)
        open = ::Roupe::TypeChecker::Types.variables(return_type).any? { |variable| free.include?(variable) }
        closed = !open && !return_type.is_a?(::Roupe::TypeChecker::Types::Void)
        nexts = []
        raised = []
        block_context =
          if escapes
            context.with(
              raised: raised, breaks: nil, nexts: nexts, next_type: closed ? return_type : nil, escaping: :block,
              outer: locals.variables.keys, frame: nil, rescues: [], cleanup: [], loop_invariants: nil
            )
          else
            context.with(breaks: breaks, nexts: nexts, next_type: closed ? return_type : nil, loop_invariants: nil)
          end
        body = body_statements(node.body, inner, block_context, closed ? return_type : nil)
        if open
          infer(return_type, widen(::Roupe::TypeChecker::Types.union([body.type] + nexts)), free, inferred)
        end
        raised.each do |exception|
          unless function.raises.any? { |declared| subtype?(exception.type, declared) }
            error("`#{exception.type}` can be raised in the escaping block, but `#{function}` does not raise it", exception.location)
          end
        end
        released.reset(assigned).havoc_fields(fields).havoc_families(families)
      end

      # The free variables that are not inferred yet are `unknown`
      private def closed_type(subject, free)
        mapping = {}
        ::Roupe::TypeChecker::Types.variables(subject).each do |variable|
          if free.include?(variable)
            mapping[variable] = unknown_type
          end
        end
        ::Roupe::TypeChecker::Types.substitute(subject, mapping)
      end

      # The method of the receiver type, searched in the ancestors
      private def lookup(receiver_type, name)
        case receiver_type
        when ::Roupe::TypeChecker::Types::ClassInstance
          @subtyping.ancestors(receiver_type).each do |ancestor|
            definition = @definitions.class_definition(ancestor.name)
            method = definition ? definition.methods[name] : nil
            if definition && method
              return ::Roupe::TypeChecker::Found.new(method: method, mapping: @subtyping.mapping(definition.type_parameters, ancestor.arguments))
            end
          end
          nil
        when ::Roupe::TypeChecker::Types::ClassSingleton
          singleton_lookup(receiver_type.name, name) || lookup(class_type(:Class), name)
        when ::Roupe::TypeChecker::Types::Interface
          definition = @definitions.class_definition(receiver_type.name)
          method = definition ? definition.methods[name] : nil
          if definition && method
            ::Roupe::TypeChecker::Found.new(method: method, mapping: @subtyping.mapping(definition.type_parameters, receiver_type.arguments))
          else
            lookup(class_type(:Object), name)
          end
        when ::Roupe::TypeChecker::Types::Nil
          lookup(class_type(:NilClass), name)
        when ::Roupe::TypeChecker::Types::Literal
          lookup(@subtyping.literal_class(receiver_type), name)
        when ::Roupe::TypeChecker::Types::Bool
          lookup(class_type(:TrueClass), name)
        when ::Roupe::TypeChecker::Types::Tuple
          lookup(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Array], arguments: [::Roupe::TypeChecker::Types.union(receiver_type.types)]), name)
        when ::Roupe::TypeChecker::Types::Record
          lookup(::Roupe::TypeChecker::Types::ClassInstance.new(name: [:Hash], arguments: [class_type(:Symbol), ::Roupe::TypeChecker::Types.union(receiver_type.fields.values)]), name)
        when ::Roupe::TypeChecker::Types::Function
          function_method(receiver_type, name) || lookup(class_type(:Proc), name)
        when ::Roupe::TypeChecker::Types::Variable
          lookup(class_type(:Object), name)
        else
          nil
        end
      end

      # The singleton methods of a class and its superclasses
      private def singleton_lookup(class_name, name)
        current = class_name
        seen = []
        while current && !seen.include?(current)
          seen << current
          definition = @definitions.class_definition(current)
          method = definition ? definition.singleton_methods[name] : nil
          if method
            return ::Roupe::TypeChecker::Found.new(method: method, mapping: {})
          end
          superclass = definition ? definition.superclass : nil
          current = superclass ? superclass.name : nil
        end
        nil
      end

      # `call` of a function value
      private def function_method(function, name)
        unless name == :call || name == :[] || name == :===
          return nil
        end
        parameters = ::Roupe::TypeChecker::Parameters.new(
          requireds: function.parameters, optionals: [], rest: nil, required_keywords: {}, optional_keywords: {}, keyword_rest: nil
        )
        method_type = ::Roupe::TypeChecker::MethodType.new(type_parameters: [], parameters: parameters, block: nil, return_type: function.return_type, raises: function.raises)
        ::Roupe::TypeChecker::Found.new(method: ::Roupe::TypeChecker::MethodDefinition.new(name: name, owner: [:Proc], singleton: false, visibility: :public, overloads: [method_type].freeze, node: nil), mapping: {})
      end

      # `new C(...)` calls `initialize`. The type arguments of the class are inferred from the arguments when they are
      # not written.
      private def new_instance(node, locals, context, expected)
        type_node = node.type
        instance_type = nil
        case type_node
        when ::Roupe::AST::Types::Self
          self_type = context.self_type
          instance_type = self_type.is_a?(::Roupe::TypeChecker::Types::ClassSingleton) ? @definitions.class_definition(self_type.name)&.self_type : (self_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? self_type : nil)
        else
          resolved = resolve(type_node, context)
          if resolved.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            instance_type = resolved
          else
            unless resolved.is_a?(::Roupe::TypeChecker::Types::Invalid)
              error("`new` needs a class, but `#{resolved}`", type_node.location)
            end
          end
        end
        resolved_instance = instance_type
        definition = resolved_instance ? @definitions.class_definition(resolved_instance.name) : nil
        unless resolved_instance && definition
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, node.block, locals, context))
        end
        if definition.kind == :module || definition.kind == :interface
          error("`#{resolved_instance}` is a #{definition.kind}, which has no instances", type_node.location)
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, node.block, locals, context))
        end
        if definition.private_new && context.class_name != definition.name
          error("`#{resolved_instance}` has `private new`, and is created only in its methods", type_node.location)
        end
        abstract_names = abstract_methods(resolved_instance)
        unless abstract_names.empty?
          error("`#{resolved_instance}` has abstract methods, and cannot be created: #{abstract_names.map { |name| "`#{name}`" }.join(", ")}", type_node.location)
        end
        # The type arguments that are not written are inferred as the type parameters of `initialize`
        receiver = resolved_instance
        inferring = []
        if resolved_instance.arguments.empty? && !definition.type_parameters.empty?
          definition.type_parameters.each { |parameter| inferring << parameter }
          receiver = ::Roupe::TypeChecker::Types::ClassInstance.new(name: resolved_instance.name, arguments: definition.type_parameters.map { |parameter| ::Roupe::TypeChecker::Types::Variable.new(name: parameter.name) })
        end
        found = lookup(receiver, :initialize)
        unless found
          # What `new` of a class of `extern` takes is not known until its `initialize` is declared
          undeclared = undeclared_initialize(receiver)
          if undeclared
            error("`#{undeclared.join("::")}` does not declare `initialize`, which `new` calls: declare it in `extern`", type_node.location)
            return ::Roupe::TypeChecker::Typed.new(type: receiver.with(ownership: :fresh), locals: synthesize_arguments(node.arguments, node.block, locals, context))
          end
          # A class without `initialize` has the one of `BasicObject`, which takes no arguments
          parameters = ::Roupe::TypeChecker::Parameters.new(requireds: [], optionals: [], rest: nil, required_keywords: {}, optional_keywords: {}, keyword_rest: nil)
          implicit = ::Roupe::TypeChecker::MethodType.new(type_parameters: inferring, parameters: parameters, block: nil, return_type: receiver, raises: [])
          called = check_arguments(:new, implicit, {}, receiver, node.arguments, nil, node.block, type_node.location, node.location, locals, context, expected, true)
          called_type = called.type
          created_type = called_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? called_type.with(ownership: :fresh) : called_type
          name = @values.fresh("new", created_type)
          return ::Roupe::TypeChecker::Typed.new(type: created_type, locals: called.locals.created(name), value: ::Roupe::TypeChecker::SMT.name(name))
        end
        overload = found.method.overloads.fetch(0)
        constructor = overload.with(type_parameters: overload.type_parameters + inferring, return_type: receiver)
        called = check_arguments(:new, constructor, found.mapping, receiver, node.arguments, nil, node.block, type_node.location, node.location, locals, context, expected, true)
        new_object(found.method, definition, node.arguments, called.values, ::Roupe::TypeChecker::Typed.new(type: called.type, locals: called.locals), type_node.location, locals)
      end

      # The first class of `extern` among the class and its superclasses, which declare no `initialize`: what its
      # `initialize` takes is not known. `Object` and `BasicObject` have the one without parameters.
      private def undeclared_initialize(receiver)
        @subtyping.ancestors(receiver).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          declaration = @definitions.environment.declaration(ancestor.name)
          if definition && declaration && definition.kind == :class && declaration.extern && ancestor.name != [:Object] && ancestor.name != [:BasicObject]
            return ancestor.name
          end
        end
        nil
      end

      # A new object, whose `var` instance variables `initialize` assigns, with its postconditions. The fields of a
      # `data` are the values of its keywords.
      private def new_object(method, definition, arguments, values, created, location, before)
        created_type = created.type
        typed = created_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? created.with(type: created_type.with(ownership: :fresh)) : created
        name = @values.fresh("new", typed.type)
        object = ::Roupe::TypeChecker::SMT.name(name)
        pre = typed.locals.created(name)
        bound = ::Roupe::TypeChecker::Bound.new(term: object, type: typed.type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? typed.type : definition.self_type)
        parameters = parameter_bounds(method, arguments, before, values)
        check_requires(method, bound, parameters, pre, location)
        current = pre
        definition.instance_variables.each do |field_name, variable|
          family = @verifier.instance_family(definition.name, field_name)
          if family && variable.kind == :var
            current = current.update(family, object, variable.type)
          end
        end
        last = arguments[-1]
        if definition.kind == :data && last.is_a?(::Roupe::AST::KeywordHashNode)
          last.elements.each do |element|
            key = element.is_a?(::Roupe::AST::AssocNode) ? element.key : nil
            value = element.is_a?(::Roupe::AST::AssocNode) ? simple_value(element.value, before) : nil
            field = key.is_a?(::Roupe::AST::SymbolNode) ? @verifier.accessor(bound.type, key.value) : nil
            if field && value
              current = current.assume(::Roupe::TypeChecker::SMT.equality(current.read(field.family, object), value))
            end
          end
        end
        node = method.node
        type_context = method.type_context
        if node && type_context
          scope = ::Roupe::TypeChecker::SpecScope.new(variables: parameters, receiver: bound, state: pre, post: current, result: nil, type_context: type_context, narrowed: {})
          node.contract.each do |clause|
            if clause.is_a?(::Roupe::AST::EnsuresNode)
              term = translate(clause.formula, scope, {}, false)
              if term
                current = current.assume(term)
              end
            end
          end
        end
        ::Roupe::TypeChecker::Typed.new(type: typed.type, locals: current, value: object)
      end

      private def super_node(node, locals, context)
        class_name = context.class_name
        method_name = context.method_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        superclass = definition ? definition.superclass : nil
        found = superclass && method_name ? lookup(superclass, method_name) : nil
        unless found && method_name
          error("`super` has no method to call", node.location)
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, node.block, locals, context))
        end
        called = call_overloads(context.self_type, found, node.arguments, nil, node.block, node.location, node.location, locals, context, nil)
        frame = context.frame
        if frame
          check_invariants(frame, called.locals, "before calling `super`", node.location)
        end
        ::Roupe::TypeChecker::Typed.new(type: called.type, locals: called.locals)
      end

      # --- Overriding

      # `override` overrides a method of an ancestor that can be overridden, with a compatible type, and a method that
      # overrides one needs `override`. `initialize`, the class methods, and the methods of `extern` are not checked.
      private def check_override(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        declaration = class_name ? @definitions.environment.declaration(class_name) : nil
        if definition.nil? || node.singleton || node.name == :initialize || node.modifier == :redefine || (declaration && declaration.extern)
          return
        end
        parent = inherited_method(definition, node.name)
        unless parent
          if node.modifier == :override
            error("`#{node.name}` overrides no method: remove `override`", node.name_location)
          end
          return
        end
        parent_name = "#{parent.method.owner.join("::")}##{node.name}"
        unless overridable?(parent.method)
          error("`#{parent_name}` cannot be overridden", node.name_location)
          return
        end
        unless node.modifier == :override
          error("`#{node.name}` overrides `#{parent_name}`: write `override`", node.name_location)
          return
        end
        method = definition.methods[node.name]
        if method
          # The types are compared with the type parameters of the method
          scope(context, method.overloads.fetch(0).type_parameters)
          reason = incompatibility(method.overloads.fetch(0), {}, parent.method.overloads.fetch(0), parent.mapping)
          if reason
            error("`#{node.name}` is not compatible with `#{parent_name}`: #{reason}", node.name_location)
          end
        end
      end

      # The method of the ancestors after the class, which the method of the class overrides
      private def inherited_method(definition, name)
        ancestors = @subtyping.ancestors(definition.self_type)
        index = ancestors.index { |ancestor| ancestor.name == definition.name } || 0
        ancestors.drop(index + 1).each do |ancestor|
          ancestor_definition = @definitions.class_definition(ancestor.name)
          method = ancestor_definition ? ancestor_definition.methods[name] : nil
          if ancestor_definition && method
            return ::Roupe::TypeChecker::Found.new(method: method, mapping: @subtyping.mapping(ancestor_definition.type_parameters, ancestor.arguments))
          end
        end
        nil
      end

      # A method of `extern` can be overridden unless it is `final`, and a method of Roupe when it is `overridable`,
      # `abstract`, or `override`
      private def overridable?(method)
        node = method.node
        declaration = @definitions.environment.declaration(method.owner)
        if declaration && declaration.extern
          return !(node && node.final)
        end
        node ? [:overridable, :abstract, :override].include?(node.modifier) : false
      end

      # Why a method of `child` cannot be used as one of `parent`, or nil when it can: it takes the same parameters, which
      # accept the types of the parent's, it returns the parent's type, and it raises the parent's exceptions.
      private def incompatibility(child, child_mapping, parent, parent_mapping)
        if child.type_parameters.size != parent.type_parameters.size
          return "the type parameters are different"
        end
        renaming = parent_mapping.dup
        parent.type_parameters.each_with_index do |parameter, index|
          renaming[parameter.name] = ::Roupe::TypeChecker::Types::Variable.new(name: child.type_parameters.fetch(index).name)
        end
        parent.type_parameters.each_with_index do |parameter, index|
          parent_bound = parameter.upper_bound
          child_bound = child.type_parameters.fetch(index).upper_bound
          expected_bound = parent_bound ? ::Roupe::TypeChecker::Types.substitute(parent_bound, renaming) : nil
          if (child_bound ? ::Roupe::TypeChecker::Types.substitute(child_bound, child_mapping) : nil) != expected_bound
            return "the upper bounds of the type parameters are different"
          end
        end
        parent_parameters = parent.parameters
        child_parameters = child.parameters
        parent_positional = parent_parameters.requireds + parent_parameters.optionals
        child_positional = child_parameters.requireds + child_parameters.optionals
        if child_parameters.requireds.size != parent_parameters.requireds.size || child_positional.size != parent_positional.size ||
            child_parameters.rest.nil? != parent_parameters.rest.nil? ||
            child_parameters.required_keywords.keys.sort != parent_parameters.required_keywords.keys.sort
          return "the parameters are different"
        end
        reasons = []
        parent_positional.each_with_index do |parameter, index|
          parent_type = ::Roupe::TypeChecker::Types.substitute(parameter, renaming)
          child_type = ::Roupe::TypeChecker::Types.substitute(child_positional.fetch(index), child_mapping)
          unless subtype?(parent_type, child_type)
            reasons << "the parameter #{index + 1} takes `#{child_type}`, not `#{parent_type}`"
          end
        end
        parent_keywords = parent_parameters.required_keywords.merge(parent_parameters.optional_keywords)
        child_keywords = child_parameters.required_keywords.merge(child_parameters.optional_keywords)
        parent_keywords.each do |keyword, parameter|
          child_keyword = child_keywords[keyword]
          if child_keyword.nil?
            reasons << "it has no keyword `#{keyword}`"
          else
            parent_type = ::Roupe::TypeChecker::Types.substitute(parameter, renaming)
            child_type = ::Roupe::TypeChecker::Types.substitute(child_keyword, child_mapping)
            unless subtype?(parent_type, child_type)
              reasons << "the keyword `#{keyword}` takes `#{child_type}`, not `#{parent_type}`"
            end
          end
        end
        parent_return = ::Roupe::TypeChecker::Types.substitute(parent.return_type, renaming)
        child_return = ::Roupe::TypeChecker::Types.substitute(child.return_type, child_mapping)
        unless subtype?(child_return, parent_return)
          reasons << "it returns `#{child_return}`, not `#{parent_return}`"
        end
        child.raises.each do |exception|
          child_exception = ::Roupe::TypeChecker::Types.substitute(exception, child_mapping)
          unless parent.raises.any? { |parent_exception| subtype?(child_exception, ::Roupe::TypeChecker::Types.substitute(parent_exception, renaming)) }
            reasons << "it raises `#{child_exception}`, which the parent does not"
          end
        end
        reasons.empty? ? nil : reasons.join(", ")
      end

      # The abstract methods that the class does not implement
      private def abstract_methods(subject)
        seen = []
        abstract_names = []
        @subtyping.ancestors(subject).each do |ancestor|
          definition = @definitions.class_definition(ancestor.name)
          if definition
            definition.methods.each_value do |method|
              unless seen.include?(method.name)
                seen << method.name
                node = method.node
                if node && node.modifier == :abstract && node.body.nil?
                  abstract_names << method.name
                end
              end
            end
          end
        end
        abstract_names
      end

      # `implements I` needs the methods of the interface, with compatible types
      private def check_implements(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        implemented = resolve(node.type, context)
        interface_definition = implemented.is_a?(::Roupe::TypeChecker::Types::Interface) ? @definitions.class_definition(implemented.name) : nil
        unless definition && interface_definition && implemented.is_a?(::Roupe::TypeChecker::Types::Interface)
          return
        end
        mapping = @subtyping.mapping(interface_definition.type_parameters, implemented.arguments)
        interface_definition.methods.each_value do |required|
          found = lookup(definition.self_type, required.name)
          if found
            reason = incompatibility(found.method.overloads.fetch(0), found.mapping, required.overloads.fetch(0), mapping)
            if reason
              error("`#{required.name}` is not compatible with `#{implemented}`: #{reason}", node.location)
            end
          else
            error("`#{definition.name.join("::")}` needs `#{required.name}` of `#{implemented}`", node.location)
          end
        end
      end

      # `yield` calls the block of the method
      private def yield_node(node, locals, context)
        block = context.block
        unless block
          error("`yield` needs a block parameter in the method", node.location)
          return ::Roupe::TypeChecker::Typed.new(type: invalid, locals: synthesize_arguments(node.arguments, nil, locals, context))
        end
        function = block.function
        found = function_method(function, :call)
        unless found
          return ::Roupe::TypeChecker::Typed.new(type: unknown_type, locals: locals)
        end
        called = check_arguments(:yield, found.method.overloads.fetch(0), {}, function, node.arguments, nil, nil, node.location, node.location, locals, context, nil)
        frame = context.frame
        if frame
          check_invariants(frame, called.locals, "before `yield`", node.location)
        end
        ::Roupe::TypeChecker::Typed.new(type: called.type, locals: called.locals)
      end

      # --- Contracts
      #
      # The facts in the state are proved by Z3. A method assumes its precondition and the invariants of its class at
      # its entry, and proves its postconditions and the invariants where it returns or raises. A call proves the
      # precondition of the method and assumes its postconditions, and the fields in its `modifies` change. The calls
      # of the methods of other classes on `self` are assumed not to change the instance variables of `self`.

      # The state at the entry of a method: `self`, whose `var` instance variables are nil in `initialize`
      private def entry_fields(definition, node, self_type)
        empty = ::Roupe::TypeChecker::Locals.empty(@values)
        if node.singleton
          return empty
        end
        current = empty.with(receiver: @values.fresh("self", self_type), owner: definition.name)
        definition.instance_variables.each do |name, variable|
          family = @verifier.instance_family(definition.name, name)
          if family && node.name == :initialize && variable.kind == :var
            current = current.assign_field(name, @verifier.nil_value, nil_type)
          end
        end
        current
      end

      # The locations in `modifies`: the `var` instance variables of `self`, and the objects and their instance
      # variables of the parameters and of the instance variables
      private def declared_modifies(node, definition, locals)
        fields = []
        objects = []
        object_fields = []
        field_paths = []
        held = []
        node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::ModifiesNode)
            clause.targets.each do |target|
              case target
              when ::Roupe::AST::Spec::InstanceVariable
                receiver = target.receiver
                case receiver
                when nil
                  # A `var` instance variable is assigned, and the object in a `let` instance variable is changed
                  variable = definition.instance_variables[target.name]
                  if variable.nil?
                    error("`#{target.name}` is not declared in the class", target.location)
                  elsif variable.kind == :var
                    fields << target.name
                  elsif changeable?(variable.type)
                    held << target.name
                  else
                    error("`#{target.name}` is `let`, which `modifies` does not need", target.location)
                  end
                when ::Roupe::AST::Spec::Variable
                  local = locals.get(receiver.name)
                  if local && var_field?(@subtyping.bounded(local.declared), target.name)
                    object_fields << [receiver.name, target.name]
                  else
                    error("`#{target.location.text}` is not a `var` instance variable of a parameter", target.location)
                  end
                when ::Roupe::AST::Spec::InstanceVariable
                  variable = definition.instance_variables[receiver.name]
                  if variable && var_field?(variable.type, target.name)
                    field_paths << [receiver.name, target.name]
                  else
                    error("`#{target.location.text}` is not a `var` instance variable of an instance variable", target.location)
                  end
                end
              when ::Roupe::AST::Spec::Variable
                local = locals.get(target.name)
                if local && @subtyping.bounded(local.declared).is_a?(::Roupe::TypeChecker::Types::ClassInstance)
                  objects << target.name
                else
                  error("`#{target.name}` is not a parameter of a class", target.location)
                end
              end
            end
          end
        end
        ::Roupe::TypeChecker::Footprint.new(fields: fields, objects: objects, object_fields: object_fields, field_paths: field_paths, held: held)
      end

      # Whether the objects of the type have fields or a state that change
      private def changeable?(subject)
        members(subject).any? do |member|
          definition = member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? @definitions.class_definition(member.name) : nil
          member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (@verifier.observed?(member.name) || !represented(member.name).empty? || (definition ? definition.instance_variables.values.any? { |variable| variable.kind == :var } : false))
        end
      end

      # Whether the objects of the type have the `var` instance variable
      private def var_field?(subject, name)
        definition = subject.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? @definitions.class_definition(subject.name) : nil
        variable = definition ? definition.instance_variables[name] : nil
        variable ? variable.kind == :var : false
      end

      # The state at the entry of the method, with its precondition and the invariants. The formulas of the contract
      # are read here, which reports their errors once.
      private def enter(frame, locals)
        current = locals
        entry_scope = state_scope(locals, frame.type_context)
        returned = ::Roupe::TypeChecker::Bound.new(term: @verifier.fresh("result", frame.return_type), type: @subtyping.bounded(frame.return_type))
        frame.node.contract.each do |clause|
          case clause
          when ::Roupe::AST::RequiresNode
            term = translate(clause.formula, entry_scope, {}, true)
            if term
              current = current.assume(term)
            end
          when ::Roupe::AST::EnsuresNode
            translate(clause.formula, exit_scope(frame, locals, returned), {}, true)
          when ::Roupe::AST::RaisesNode
            formula = clause.formula
            if formula
              translate(formula, exit_scope(frame, locals, nil), {}, true)
            end
          end
        end
        frame.initializer ? current : assume_invariants(frame, current)
      end

      # The postconditions and the invariants hold where the method returns
      private def check_exit(frame, locals, value, location, context)
        current = locals.havoc_fields(context.cleanup)
        returned = ::Roupe::TypeChecker::Bound.new(term: value || @verifier.fresh("result", frame.return_type), type: @subtyping.bounded(frame.return_type))
        scope = exit_scope(frame, current, returned)
        frame.node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::EnsuresNode)
            prove_formula(current, clause.formula, scope, "the postcondition `#{text_of(clause.formula)}` of `#{frame.method.name}` does not hold", location)
          end
        end
        check_invariants(frame, current, "when `#{frame.method.name}` returns", location)
      end

      # A checked exception that leaves the method keeps the postconditions of its `raises` and the invariants
      private def exceptional_exit(exception, locals, location, context)
        frame = context.frame
        if frame.nil? || context.escaping || context.rescues.any? { |rescued| subtype?(exception, rescued) }
          return
        end
        current = locals.havoc_fields(context.cleanup)
        scope = exit_scope(frame, current, nil)
        frame.node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::RaisesNode)
            formula = clause.formula
            if formula && clause.types.any? { |declared| subtype?(exception, @definitions.resolve(declared, frame.type_context)) }
              prove_formula(current, formula, scope, "the postcondition `#{text_of(formula)}` of `#{frame.method.name}` does not hold when it raises `#{exception}`", location)
            end
          end
        end
        check_invariants(frame, current, "when `#{frame.method.name}` raises `#{exception}`", location)
      end

      # The last statement of the body, or the name of the method
      private def exit_location(node, body)
        statements = body.is_a?(::Roupe::AST::BeginNode) ? body.statements : body
        last = statements.body[-1]
        last ? last.location : node.name_location
      end

      # The names of the postconditions: the parameters and the state at the entry, and the state and `result` after
      # the method
      private def exit_scope(frame, locals, returned)
        ::Roupe::TypeChecker::SpecScope.new(
          variables: variable_bounds(frame.entry), receiver: receiver_bound(frame.entry), state: frame.entry, post: locals, result: returned,
          type_context: frame.type_context,
          narrowed: {}
        )
      end

      private def check_invariants(frame, locals, place, location)
        frame.invariants.each do |clause|
          scope = ::Roupe::TypeChecker::SpecScope.new(variables: {}, receiver: receiver_bound(locals), state: locals, post: nil, result: nil, type_context: frame.type_context, narrowed: {})
          prove_formula(locals, clause.formula, scope, "the invariant `#{text_of(clause.formula)}` does not hold #{place}", location)
        end
      end

      private def check_loop_invariants(invariants, locals, place, context)
        invariants.each do |clause|
          prove_formula(locals, clause.formula, state_scope(locals, type_context(context)), "the loop invariant `#{text_of(clause.formula)}` does not hold #{place}", clause.location)
        end
      end

      # The state with the facts of the invariants of the class
      private def assume_invariants(frame, locals)
        current = locals
        frame.invariants.each do |clause|
          scope = ::Roupe::TypeChecker::SpecScope.new(variables: {}, receiver: receiver_bound(current), state: current, post: nil, result: nil, type_context: frame.type_context, narrowed: {})
          term = translate(clause.formula, scope, {}, false)
          if term
            current = current.assume(term)
          end
        end
        current
      end

      # An invariant in a class body is read once, which reports its errors
      private def check_invariant_formula(node, context)
        class_name = context.class_name
        definition = class_name ? @definitions.class_definition(class_name) : nil
        unless definition && definition.kind == :class
          error("an invariant is in the body of a class", node.location)
          return
        end
        state = ::Roupe::TypeChecker::Locals.empty(@values).with(receiver: @values.fresh("self", definition.self_type), owner: definition.name)
        translate(node.formula, state_scope(state, type_context(context)), {}, true)
      end

      # The invariant before a call that is not pure, the precondition, the fields in the `modifies` of the method, and
      # the postconditions, whose `result` is the value of the call. The value of a reader is its field.
      private def call_contract(method, receiver, receiver_type, receiver_value, arguments, values, typed, location, before, context)
        frame = context.frame
        current = typed.locals
        reads = pure_call?(method, receiver_type)
        if frame && !reads
          check_invariants(frame, current, "before calling `#{method.name}`", location)
        end
        self_value = current.receiver
        on_self = receiver.nil? || receiver.is_a?(::Roupe::AST::SelfNode)
        unless reads
          check_impure_call(method, receiver_type, receiver_value, current, location, context)
        end
        object =
          if on_self && self_value
            ::Roupe::TypeChecker::SMT.name(self_value)
          else
            receiver_value || @verifier.fresh("receiver", receiver_type)
          end
        # The class of the receiver, also of a refinement, with its ownership
        receiver_classes = members(receiver_type).select { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) }
        only_class = receiver_classes.size == 1 ? receiver_classes[0] : nil
        object_type = only_class.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? only_class : ::Roupe::TypeChecker::Types::ClassInstance.new(name: method.owner, arguments: [])
        bound = ::Roupe::TypeChecker::Bound.new(term: object, type: object_type)
        parameters = parameter_bounds(method, arguments, before, values)
        check_requires(method, bound, parameters, current, location)
        pre = current
        changes = footprint(method, bound, parameters, current)
        # The methods of other classes on `self` do not change its instance variables
        other_class = on_self && method.owner != context.class_name
        owned = members(receiver_type).any? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (member.ownership == :own || member.ownership == :view || member.ownership == :frozen) }
        unless other_class
          changes.each do |family, changed|
            # The representation of `self` changes with `self`, a view, which is reported, is not changed, and a
            # `pure` method, which changes only what it creates, has the errors of its calls
            if frame && !(owned && changed == object) && !frame.node.pure
              check_covered(frame, current, family, changed, method, location)
            end
            found = @values.family(family)
            current = current.update(family, changed, found ? found.type : unknown_type)
          end
        end
        # The objects in the `modifies` of the method as wholes change with what they own
        wholes = other_class ? [] : changed_objects(method, bound, parameters, pre)
        wholes.each do |whole|
          members(whole.type).each do |member|
            whole_families = member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? represented(member.name) : []
            unless whole_families.empty?
              if frame && !frame.node.pure
                check_object_covered(frame, current, whole.term, method, location)
              end
              current = current.forget_families(whole_families, @verifier.kept(whole.term, false, current))
            end
          end
        end
        unless reads
          # The method can change the representation of its receiver, and not the objects that the receiver does not
          # own. A receiver that is `self`, of its representation, or new does not own `self`.
          classes = members(receiver_type).select { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) }
          inside = on_self || (!classes.empty? && classes.all? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (member.ownership == :own || member.ownership == :fresh) })
          # A method of a class itself changes no object of the class
          receiver_families = method.singleton ? [] : represented(object_type.name)
          # A shared receiver changes with what it owns, which the `modifies` of the caller says
          if frame && !frame.node.pure && !inside && !owned && !receiver_families.empty?
            check_object_covered(frame, current, object, method, location)
          end
          current = current.forget_families(receiver_families, @verifier.kept(object, inside, current))
        end
        if frame && on_self && !changes.empty? && !other_class
          # The method keeps the invariants
          current = assume_invariants(frame, current)
        end
        method.overloads.fetch(0).raises.each do |exception|
          if exception.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && checked?(exception)
            exceptional_exit(exception, current, location, context)
          end
        end
        read = arguments.empty? ? @verifier.accessor(object_type, method.name) : nil
        if read
          return typed.with(locals: current, value: read.read(current, object))
        end
        node = method.node
        postconditions = node ? node.contract.filter_map { |clause| clause.is_a?(::Roupe::AST::EnsuresNode) ? clause : nil } : []
        type_context = method.type_context
        if postconditions.empty? || type_context.nil?
          return typed.with(locals: current)
        end
        returned = @verifier.fresh(method.name.to_s, typed.type)
        scope = ::Roupe::TypeChecker::SpecScope.new(
          variables: parameters, receiver: bound, state: pre, post: current, result: ::Roupe::TypeChecker::Bound.new(term: returned, type: @subtyping.bounded(typed.type)),
          type_context: type_context,
          narrowed: {}
        )
        postconditions.each do |clause|
          term = translate(clause.formula, scope, {}, false)
          if term
            current = current.assume(term)
          end
        end
        typed.with(locals: current, value: returned)
      end

      # A view is only read, and a `pure` method changes only the objects that it creates
      private def check_impure_call(method, receiver_type, receiver_value, locals, location, context)
        read_only = members(receiver_type).find do |member|
          member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && (member.ownership == :view || member.ownership == :frozen) && !@subtyping.immutable?(member.name)
        end
        if read_only.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
          reason = read_only.ownership == :frozen ? "which does not change" : "which is only read"
          error("`#{method.name}` is not pure, and cannot be called on `#{receiver_type}`, #{reason}", location)
          return
        end
        created = receiver_value.is_a?(::Roupe::TypeChecker::SMT::Name) && locals.fresh.include?(receiver_value.name)
        # A lambda and an escaping block run later, where no `modifies` says what they change: they change only the
        # objects that they create
        place = context.escaping
        if place
          unless created
            error("#{place == :lambda ? "a lambda" : "an escaping block"} cannot call `#{method.name}`, which is not pure", location)
          end
          return
        end
        frame = context.frame
        node = frame ? frame.node : nil
        if node && node.pure && !node.trusted
          unless created
            error("`#{node.name}` is `pure`, and cannot call `#{method.name}`, which is not pure", location)
          end
        end
      end

      # The fields of the objects that the objects of the class own, which change when the object changes
      private def represented(path)
        known = @represented[path]
        if known
          return known
        end
        @represented[path] = []
        families = []
        related_classes(path).each do |related|
        definition = @definitions.class_definition(related)
        if definition
          definition.instance_variables.each do |name, variable|
            ::Roupe::TypeChecker::Types.names(variable.type).each do |owned_path|
              if owns?(variable.type, owned_path)
                owned = @definitions.class_definition(owned_path)
                if @verifier.observed?(owned_path)
                  families << @verifier.state_family(owned_path)
                end
                if owned
                  owned.instance_variables.each do |owned_name, owned_variable|
                    family = @verifier.instance_family(owned_path, owned_name)
                    if family && owned_variable.kind == :var
                      families << family
                    end
                  end
                  families.concat(represented(owned_path))
                end
              end
            end
          end
        end
        end
        result_families = families.uniq
        @represented[path] = result_families
        result_families
      end

      # The class with its ancestors and the classes that inherit it: an object of the class can have the instance
      # variables of them
      private def related_classes(path)
        known = @related[path]
        if known
          return known
        end
        related = @subtyping.ancestors(::Roupe::TypeChecker::Types::ClassInstance.new(name: path, arguments: [])).map { |ancestor| ancestor.name }
        @definitions.class_definitions.each do |definition|
          if !related.include?(definition.name) && @subtyping.ancestors(definition.self_type).any? { |ancestor| ancestor.name == path }
            related << definition.name
          end
        end
        @related[path] = related
        related
      end

      # Whether the type has `own` of the class
      private def owns?(subject, path)
        case subject
        when ::Roupe::TypeChecker::Types::ClassInstance
          (subject.name == path && subject.ownership == :own) || subject.arguments.any? { |argument| owns?(argument, path) }
        when ::Roupe::TypeChecker::Types::Union
          subject.types.any? { |member| owns?(member, path) }
        when ::Roupe::TypeChecker::Types::Tuple
          subject.types.any? { |member| owns?(member, path) }
        else
          false
        end
      end

      # The precondition of the called method holds
      private def check_requires(method, receiver, parameters, locals, location)
        node = method.node
        type_context = method.type_context
        unless node && type_context
          return
        end
        scope = ::Roupe::TypeChecker::SpecScope.new(variables: parameters, receiver: receiver, state: locals, post: nil, result: nil, type_context: type_context, narrowed: {})
        node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::RequiresNode)
            prove_formula(locals, clause.formula, scope, "the precondition `#{text_of(clause.formula)}` of `#{method.name}` does not hold", location)
          end
        end
      end

      # The fields and the objects that a call of the method changes: those of its `modifies`, and the one of a writer
      private def footprint(method, receiver, parameters, locals)
        changes = []
        attribute = method.attribute
        receiver_type = receiver.type
        receiver_class = receiver_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? receiver_type.name : method.owner
        if attribute && method.name.to_s.end_with?("=")
          family = @verifier.instance_family(receiver_class, attribute)
          if family
            changes << [family, receiver.term]
          end
          return changes
        end
        node = method.node
        unless node
          return changes
        end
        # A method of an observed class that is not `pure` changes the state of its receiver
        if @verifier.observed?(method.owner) && !node.pure
          changes << [@verifier.state_family(method.owner), receiver.term]
          return changes
        end
        node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::ModifiesNode)
            clause.targets.each do |target|
              case target
              when ::Roupe::AST::Spec::InstanceVariable
                target_receiver = target.receiver
                case target_receiver
                when nil
                  family = @verifier.instance_family(method.owner, target.name)
                  found = family ? @values.family(family) : nil
                  if family && found
                    # A `var` instance variable is assigned, and the object in a `let` one changes
                    if found.mutable
                      changes << [family, receiver.term]
                    else
                      changes.concat(object_changes(found.type, locals.read(family, receiver.term)))
                    end
                  end
                when ::Roupe::AST::Spec::Variable
                  parameter = parameters[target_receiver.name]
                  parameter_type = parameter ? parameter.type : nil
                  family = parameter_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? @verifier.instance_family(parameter_type.name, target.name) : nil
                  if parameter && family
                    changes << [family, parameter.term]
                  end
                when ::Roupe::AST::Spec::InstanceVariable
                  holder = @verifier.instance_family(method.owner, target_receiver.name)
                  found = holder ? @values.family(holder) : nil
                  held_type = found ? found.type : nil
                  family = held_type.is_a?(::Roupe::TypeChecker::Types::ClassInstance) ? @verifier.instance_family(held_type.name, target.name) : nil
                  if holder && family
                    changes << [family, locals.read(holder, receiver.term)]
                  end
                end
              when ::Roupe::AST::Spec::Variable
                parameter = parameters[target.name]
                if parameter
                  changes.concat(object_changes(parameter.type, parameter.term))
                end
              end
            end
          end
        end
        changes
      end

      # The fields of an object of the type, or its state, which change when the object changes
      private def object_changes(subject, object)
        changes = []
        members(subject).each do |member|
          if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            if @verifier.observed?(member.name)
              changes << [@verifier.state_family(member.name), object]
            end
            definition = @definitions.class_definition(member.name)
            if definition
              definition.instance_variables.each do |name, variable|
                family = @verifier.instance_family(definition.name, name)
                if family && variable.kind == :var
                  changes << [family, object]
                end
              end
            end
          end
        end
        changes.uniq
      end

      # The objects that a call of the method changes as wholes, with what they own: the parameters and the objects in
      # the `let` instance variables that its `modifies` names
      private def changed_objects(method, receiver, parameters, locals)
        objects = []
        node = method.node
        unless node
          return objects
        end
        node.contract.each do |clause|
          if clause.is_a?(::Roupe::AST::ModifiesNode)
            clause.targets.each do |target|
              case target
              when ::Roupe::AST::Spec::InstanceVariable
                family = target.receiver.nil? ? @verifier.instance_family(method.owner, target.name) : nil
                found = family ? @values.family(family) : nil
                if family && found && !found.mutable
                  objects << ::Roupe::TypeChecker::Bound.new(term: locals.read(family, receiver.term), type: found.type)
                end
              when ::Roupe::AST::Spec::Variable
                parameter = parameters[target.name]
                if parameter
                  objects << parameter
                end
              end
            end
          end
        end
        objects
      end

      # A method changes what a shared object owns only when it creates the object, or has it in its `modifies` as a
      # whole: a parameter, or the object in a `let` instance variable
      private def check_object_covered(frame, locals, object, method, location)
        if object.is_a?(::Roupe::TypeChecker::SMT::Name) && locals.fresh.include?(object.name)
          return
        end
        entry = frame.entry
        footprint = frame.footprint
        named = nil
        entry.variables.each do |variable, local|
          if local.value == object
            if footprint.objects.include?(variable)
              return
            end
            named = named || variable.to_s
          end
        end
        self_value = entry.receiver
        definition = @definitions.class_definition(frame.method.owner)
        if self_value && definition
          definition.instance_variables.each do |holder, variable|
            holder_family = entry.own_family(holder)
            if holder_family && variable.kind == :let && object == entry.read(holder_family, ::Roupe::TypeChecker::SMT.name(self_value))
              if footprint.held.include?(holder) || owns_all?(variable.type)
                return
              end
              named = named || holder.to_s
            end
          end
        end
        described = named ? "`#{named}`" : "a shared object"
        error("`#{method.name}` changes what #{described} owns, which is not in the `modifies` of `#{frame.method.name}`", location)
      end

      # The method changes only `self`, the objects created in it, and the objects in its `modifies`
      private def check_covered(frame, locals, family, object, method, location)
        state = @verifier.state_class(family)
        field = family.split("@").fetch(-1)
        name = :"@#{field}"
        entry = frame.entry
        self_value = entry.receiver
        if state.nil? && self_value && object == ::Roupe::TypeChecker::SMT.name(self_value)
          if frame.initializer || (entry.own_family(name) == family && frame.footprint.fields.include?(name))
            return
          end
          error("`#{method.name}` modifies `#{name}`: add `modifies #{name}` to `#{frame.method.name}`", location)
          return
        end
        if object.is_a?(::Roupe::TypeChecker::SMT::Name) && locals.fresh.include?(object.name)
          return
        end
        footprint = frame.footprint
        entry.variables.each do |variable, local|
          if local.value == object && (footprint.objects.include?(variable) || (state.nil? && footprint.object_fields.include?([variable, name])))
            return
          end
        end
        footprint.field_paths.each do |holder, held|
          holder_family = entry.own_family(holder)
          if state.nil? && self_value && holder_family && held == name && object == entry.read(holder_family, ::Roupe::TypeChecker::SMT.name(self_value))
            return
          end
        end
        class_name = frame.method.owner
        definition = @definitions.class_definition(class_name)
        if self_value && definition
          receiver = ::Roupe::TypeChecker::SMT.name(self_value)
          covered = definition.instance_variables.any? do |holder, variable|
            holder_family = entry.own_family(holder)
            in_field = holder_family ? object == entry.read(holder_family, receiver) || object == locals.read(holder_family, receiver) : false
            # The object in an instance variable of `modifies`, or of the representation of `self`
            in_field && (footprint.held.include?(holder) || owns_all?(variable.type))
          end
          if covered
            return
          end
        end
        # The parameter or the instance variable of `self` that has the object, which `modifies` can name
        named = nil
        entry.variables.each do |variable, local|
          if named.nil? && local.value == object && local.declared.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
            named = variable.to_s
          end
        end
        if named.nil? && self_value && definition
          definition.instance_variables.each do |holder, variable|
            holder_family = entry.own_family(holder)
            if named.nil? && variable.kind == :let && holder_family && object == entry.read(holder_family, ::Roupe::TypeChecker::SMT.name(self_value))
              named = holder.to_s
            end
          end
        end
        if state
          described = named ? "`#{named}`" : "an object of `#{state.join("::")}`"
          error("`#{method.name}` changes #{described}, which is not in the `modifies` of `#{frame.method.name}`", location)
        else
          error("`#{method.name}` modifies `#{name}` of an object that is not in the `modifies` of `#{frame.method.name}`", location)
        end
      end

      # Whether the objects of the type are of the representation
      private def owns_all?(subject)
        classes = members(subject).select { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) }
        !classes.empty? && classes.all? { |member| member.is_a?(::Roupe::TypeChecker::Types::ClassInstance) && member.ownership == :own }
      end

      # A reader, a method of `extern` marked `pure`, and the methods of the values that do not change
      private def pure_call?(method, receiver_type)
        node = method.node
        if node && node.pure
          return true
        end
        if method.attribute && !method.name.to_s.end_with?("=")
          return true
        end
        # `with` of `data` creates an object
        if method.name == :with && @subtyping.immutable?(method.owner)
          return true
        end
        members(receiver_type).all? do |member|
          case member
          when ::Roupe::TypeChecker::Types::Nil, ::Roupe::TypeChecker::Types::Bool, ::Roupe::TypeChecker::Types::Literal
            true
          when ::Roupe::TypeChecker::Types::ClassInstance
            [[:Integer], [:Float], [:Symbol], [:NilClass], [:TrueClass], [:FalseClass]].include?(member.name)
          else
            false
          end
        end
      end

      # The values of the parameters of the method: the values of the arguments that the checker knows, and new values
      # of the types of the others
      private def parameter_bounds(method, arguments, locals, values)
        bounds = {}
        node = method.node
        parameters = node ? node.parameters : nil
        unless parameters
          return bounds
        end
        method_type = method.overloads.fetch(0)
        method_parameters = method_type.parameters
        # The contract reads a value of a type parameter of the method or its class as one of its upper bound
        owner = @definitions.class_definition(method.owner)
        upper_bounds = @subtyping.bounds(owner ? owner.type_parameters : [], method_type.type_parameters)
        last = arguments[-1]
        keywords = last.is_a?(::Roupe::AST::KeywordHashNode) ? last : nil
        positional = keywords ? arguments.take(arguments.size - 1) : arguments
        splat = positional.any? { |argument| argument.is_a?(::Roupe::AST::SplatNode) }
        types = method_parameters.requireds + method_parameters.optionals
        names = []
        parameters.requireds.each { |parameter| names << (parameter.is_a?(::Roupe::AST::RequiredParameterNode) ? parameter.name : nil) }
        parameters.optionals.each { |parameter| names << parameter.name }
        names.each_with_index do |name, index|
          if name
            declared = @subtyping.bounded_by(types[index] || unknown_type, upper_bounds)
            argument = splat ? nil : positional[index]
            value = argument ? values[argument] || simple_value(argument, locals) : nil
            bounds[name] = ::Roupe::TypeChecker::Bound.new(term: value || @verifier.fresh(name.to_s, declared), type: declared)
          end
        end
        parameters.keywords.each do |parameter|
          declared = @subtyping.bounded_by(method_parameters.required_keywords[parameter.name] || method_parameters.optional_keywords[parameter.name] || unknown_type, upper_bounds)
          value = nil
          if keywords
            keywords.elements.each do |element|
              key = element.is_a?(::Roupe::AST::AssocNode) ? element.key : nil
              if element.is_a?(::Roupe::AST::AssocNode) && key.is_a?(::Roupe::AST::SymbolNode) && key.value == parameter.name
                value = values[element.value] || simple_value(element.value, locals)
              end
            end
          end
          bounds[parameter.name] = ::Roupe::TypeChecker::Bound.new(term: value || @verifier.fresh(parameter.name.to_s, declared), type: declared)
        end
        bounds
      end

      # `self` of the state, whose instance variables `@x` are
      private def receiver_bound(locals)
        receiver = locals.receiver
        owner = locals.owner
        receiver && owner ? ::Roupe::TypeChecker::Bound.new(term: ::Roupe::TypeChecker::SMT.name(receiver), type: ::Roupe::TypeChecker::Types::ClassInstance.new(name: owner, arguments: [])) : nil
      end

      private def variable_bounds(locals)
        bounds = {}
        locals.variables.each do |name, local|
          # The contract reads a value of a type parameter as one of its upper bound
          bounds[name] = ::Roupe::TypeChecker::Bound.new(term: local.value, type: @subtyping.bounded(local.current))
        end
        bounds
      end

      private def type_context(context)
        ::Roupe::TypeChecker::TypeContext.new(scopes: context.scopes, variables: context.variables)
      end

      # The names of a formula in the code: the variables, `self`, and the state there
      private def state_scope(locals, type_context)
        ::Roupe::TypeChecker::SpecScope.new(variables: variable_bounds(locals), receiver: receiver_bound(locals), state: locals, post: nil, result: nil, type_context: type_context, narrowed: {})
      end

      # The term of a formula. With `report`, its errors are reported, and without it, a formula with errors is nil:
      # its errors are reported where it is read first.
      private def translate(node, scope, labels, report)
        count = @diagnostics.size
        term = @verifier.formula(node, scope, labels)
        if !report && @diagnostics.size > count
          @diagnostics.slice!(count..)
          return nil
        end
        term
      end

      # Reports `message` unless the facts imply the formula
      private def prove_formula(locals, node, scope, message, location)
        labels = {}
        term = translate(node, scope, labels, false)
        if term
          @verifier.report(@verifier.prove(locals.facts, term, labels), message, location, labels)
        end
      end

      private def text_of(node)
        node.location.text.gsub(/\s+/, " ")
      end

      # The instance variables of `self` that the code assigns, also by calling the methods of the class on `self`
      private def assigned_fields(node, context)
        names = []
        collect_fields(node, names, context)
        names.uniq
      end

      private def collect_fields(value, names, context)
        case value
        when ::Roupe::AST::InstanceVariableWriteNode
          names << value.name
          collect_fields(value.value, names, context)
        when ::Roupe::AST::OperatorWriteNode
          target = value.target
          if target.is_a?(::Roupe::AST::InstanceVariableTargetNode)
            names << target.name
          end
          collect_fields(value.value, names, context)
        when ::Roupe::AST::CallNode
          receiver = value.receiver
          class_name = context.class_name
          definition = class_name ? @definitions.class_definition(class_name) : nil
          method = definition ? definition.methods[value.name] : nil
          if (receiver.nil? || receiver.is_a?(::Roupe::AST::SelfNode)) && method
            names.concat(own_modifies(method))
          end
          value.to_h.each_value { |field| collect_fields(field, names, context) }
        when ::Array
          value.each { |element| collect_fields(element, names, context) }
        when ::Roupe::Location, ::Roupe::AST::DefNode, ::Roupe::AST::LambdaNode
          nil
        when ::Data
          value.to_h.each_value { |field| collect_fields(field, names, context) }
        end
      end

      # The instance variables of `self` that a method of the class modifies
      private def own_modifies(method)
        attribute = method.attribute
        if attribute && method.name.to_s.end_with?("=")
          return [attribute]
        end
        node = method.node
        names = []
        if node
          node.contract.each do |clause|
            if clause.is_a?(::Roupe::AST::ModifiesNode)
              clause.targets.each do |target|
                if target.is_a?(::Roupe::AST::Spec::InstanceVariable) && target.receiver.nil?
                  names << target.name
                end
              end
            end
          end
        end
        names
      end

      # The fields of the other objects that the calls in the code can change: those of the methods with the names
      private def changed_families(node, context)
        names = []
        self_names = []
        collect_called(node, names, self_names)
        families = []
        names.uniq.each do |name|
          known = @called[name]
          if known
            families.concat(known)
          else
            found = []
            @definitions.class_definitions.each { |definition| found.concat(method_families(definition, name)) }
            unique = found.uniq
            @called[name] = unique
            families.concat(unique)
          end
        end
        # The calls on `self` are of the methods of its class, of its ancestors, and of the classes that inherit it
        class_name = context.class_name
        if class_name
          related_classes(class_name).each do |related|
            definition = @definitions.class_definition(related)
            if definition
              self_names.uniq.each { |name| families.concat(method_families(definition, name)) }
            end
          end
        end
        families.uniq
      end

      # The fields that a call of the method of the class can change: those of its `modifies`, and those of what its
      # receiver and the objects in its `modifies` own, when it is not `pure`
      private def method_families(definition, name)
        families = []
        method = definition.methods[name]
        unless method
          return families
        end
        receiver = ::Roupe::TypeChecker::Bound.new(term: @verifier.fresh("object", definition.self_type), type: definition.self_type)
        parameters = parameter_bounds(method, [], ::Roupe::TypeChecker::Locals.empty(@values), {})
        footprint(method, receiver, parameters, ::Roupe::TypeChecker::Locals.empty(@values)).each do |family, _changed|
          families << family
        end
        node = method.node
        if node && !node.pure
          families.concat(represented(definition.name))
        end
        changed_objects(method, receiver, parameters, ::Roupe::TypeChecker::Locals.empty(@values)).each do |whole|
          members(whole.type).each do |member|
            if member.is_a?(::Roupe::TypeChecker::Types::ClassInstance)
              families.concat(represented(member.name))
            end
          end
        end
        families
      end

      # The names of the methods called on receivers other than `self`, and on `self`
      private def collect_called(value, names, self_names)
        case value
        when ::Roupe::AST::CallNode
          receiver = value.receiver
          if receiver && !receiver.is_a?(::Roupe::AST::SelfNode)
            names << value.name
          else
            self_names << value.name
          end
          value.to_h.each_value { |field| collect_called(field, names, self_names) }
        when ::Array
          value.each { |element| collect_called(element, names, self_names) }
        when ::Roupe::Location, ::Roupe::AST::DefNode, ::Roupe::AST::LambdaNode
          nil
        when ::Data
          value.to_h.each_value { |field| collect_called(field, names, self_names) }
        end
      end

      # An escaping block and a lambda run after the method, which may have changed the `var` variables and the
      # fields: they start without the facts
      private def escaped(locals)
        changed = []
        locals.variables.each do |name, local|
          if local.kind == :var
            changed << name
          end
        end
        locals.with(facts: [], heap: {}, fresh: []).havoc(changed)
      end
    end
  end
end
