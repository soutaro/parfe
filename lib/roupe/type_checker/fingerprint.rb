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
        @text = String.new(capacity: 4096, encoding: Encoding::BINARY)
        # Whether each file is an implementation
        @sources = {}
        @sources.compare_by_identity
      end

      # The digest of what is written
      def digest
        Digest::SHA256.hexdigest(@text)
      end

      def write(value)
        case value
        when nil
          @text << "n"
        when true
          @text << "t"
        when false
          @text << "f"
        when Symbol
          name = value.name
          @text.append_as_bytes("y", name.bytesize.to_s, ":", name)
        when String
          @text.append_as_bytes("s", value.bytesize.to_s, ":", value)
        when Integer
          @text.append_as_bytes("i", value.to_s, ";")
        when Float
          @text.append_as_bytes("r", value.to_s, ";")
        when Array
          @text.append_as_bytes("a", value.size.to_s, ":")
          value.each { |element| write(element) }
        when Hash
          @text.append_as_bytes("h", value.size.to_s, ":")
          value.each do |key, element|
            write(key)
            write(element)
          end
        when Location
          write_source(value.source)
        when AST::ElidedNode
          @text << "e"
        when Data
          unless @bodies
            check_elided(value)
          end
          write_fields(value.class.name, value.to_h.values)
        when ClassDefinition
          write_fields("class", value.contents)
        when Definitions
          write_fields("definitions", value.contents)
        when Environment
          write_fields("environment", value.contents)
        else
          raise "no digest of #{value.class}"
        end
        self
      end

      private def write_fields(name, fields)
        @text.append_as_bytes("d", name.bytesize.to_s, ":", name, fields.size.to_s, ":")
        fields.each { |field| write(field) }
      end

      private def write_source(source)
        known = @sources[source]
        if known.nil?
          known = @environment.implementation_source?(source)
          @sources[source] = known
        end
        @text << (known ? "b" : "l")
      end

      # The declarations have no body of a method and no proof of a lemma
      private def check_elided(node)
        if (node.is_a?(AST::DefNode) || node.is_a?(AST::LemmaNode)) && node.body
          unless node.body.is_a?(AST::ElidedNode)
            raise "the body at #{node.location} is in the declarations"
          end
        end
      end
    end
  end
end
