# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # What a check reads, written out for a digest: the values, with the syntax trees and the definitions, as their
    # classes and all their fields, in their order, so that two of them with the same digest are read the same by a
    # check. A location is written as whether its file is an implementation, which is all that a check reads of it but
    # for the messages: the digest of a declaration or of a body is the same wherever it is in its file, with any
    # spaces and comments, and whatever the name of the file is.
    #
    # With `bodies`, the bodies of the methods and the proofs of the lemmas are written, as of the code of a task.
    # Without it, as of the declarations, one that is not left out is an error of the checker, which stops.
    class Fingerprint





      def initialize(environment, bodies)
        @environment = environment
        @bodies = bodies
        @text = ::String.new(capacity: 4096, encoding: ::Encoding::BINARY)
        # Whether each file is an implementation
        @sources = ::Hash.new()
        @sources.compare_by_identity
      end

      # The digest of what is written
      def digest
        ::Digest::SHA256.hexdigest(@text)
      end

      def write(value)
        case value
        when nil
          @text << "n".freeze
        when true
          @text << "t".freeze
        when false
          @text << "f".freeze
        when ::Symbol
          name = value.name
          @text.append_as_bytes("y".freeze, name.bytesize.to_s, ":".freeze, name)
        when ::String
          @text.append_as_bytes("s".freeze, value.bytesize.to_s, ":".freeze, value)
        when ::Integer
          @text.append_as_bytes("i".freeze, value.to_s, ";".freeze)
        when ::Float
          @text.append_as_bytes("r".freeze, value.to_s, ";".freeze)
        when ::Array
          @text.append_as_bytes("a".freeze, value.size.to_s, ":".freeze)
          value.each { |element| write(element) }
        when ::Hash
          @text.append_as_bytes("h".freeze, value.size.to_s, ":".freeze)
          value.each do |key, element|
            write(key)
            write(element)
          end
        when ::Roupe::Location
          write_source(value.source)
        when ::Roupe::AST::ElidedNode
          @text << "e".freeze
        when ::Data
          unless @bodies
            check_elided(value)
          end
          write_fields(value.class.name, value.to_h.values)
        when ::Roupe::TypeChecker::ClassDefinition
          write_fields("class".freeze, value.contents)
        when ::Roupe::TypeChecker::Definitions
          write_fields("definitions".freeze, value.contents)
        when ::Roupe::Environment
          write_fields("environment".freeze, value.contents)
        else
          raise "no digest of #{value.class}"
        end
        self
      end

      private def write_fields(name, fields)
        @text.append_as_bytes("d".freeze, name.bytesize.to_s, ":".freeze, name, fields.size.to_s, ":".freeze)
        fields.each { |field| write(field) }
      end

      private def write_source(source)
        known = @sources[source]
        if known.nil?
          known = @environment.implementation_source?(source)
          @sources[source] = known
        end
        @text << (known ? "b".freeze : "l".freeze)
      end

      # The declarations have no body of a method and no proof of a lemma
      private def check_elided(node)
        if (node.is_a?(::Roupe::AST::DefNode) || node.is_a?(::Roupe::AST::LemmaNode)) && node.body
          unless node.body.is_a?(::Roupe::AST::ElidedNode)
            raise "the body at #{node.location} is in the declarations"
          end
        end
      end
    end
  end
end
