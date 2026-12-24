# shareable_constant_value: literal

module Parfe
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
        # Whether each file is an implementation, by its name
        @sources = ::Hash.new()
      end

      # The digest of what is written
      def digest
        ::Digest::SHA256.hexdigest(@text)
      end

      # Writes the value, and returns the fingerprint
      def write(value)

        write_value(value, ::Parfe::TypeChecker::Fingerprint::DEPTH)
        self
      end

      # How deep a value is written: one that is deeper is an error of the checker, which stops
      DEPTH = 100_000

      private def write_value(value, depth)


        if depth <= 0
          raise "the value is deeper than #{::Parfe::TypeChecker::Fingerprint::DEPTH}"
        end
        case value
        when nil
          @text << "n".freeze
        when true
          @text << "t".freeze
        when false
          @text << "f".freeze
        when ::Symbol
          name = value.to_s
          @text.append_as_bytes("y".freeze, name.bytesize.to_s, ":".freeze, name)
        when ::String
          @text.append_as_bytes("s".freeze, value.bytesize.to_s, ":".freeze, value)
        when ::Integer
          @text.append_as_bytes("i".freeze, value.to_s, ";".freeze)
        when ::Float
          @text.append_as_bytes("r".freeze, value.to_s, ";".freeze)
        when ::Array
          @text.append_as_bytes("a".freeze, value.size.to_s, ":".freeze)
          elements = value.dup.freeze
          elements.each { |element| write_value(element, depth - 1) }
        when ::Hash
          @text.append_as_bytes("h".freeze, value.size.to_s, ":".freeze)
          entries = value.to_a.freeze
          entries.each do |entry|
            key, element = entry
            write_value(key, depth - 1)
            write_value(element, depth - 1)
          end
        when ::Parfe::Location
          write_source(value.source)
        when ::Parfe::AST::ElidedNode
          @text << "e".freeze
        when ::Parfe::AST::DefNode, ::Parfe::AST::LemmaNode
          unless @bodies
            check_elided(value)
          end
          write_fields(value.class.name || "".freeze, value.to_h.values, depth)
        when ::Data
          write_fields(value.class.name || "".freeze, value.to_h.values, depth)
        when ::Parfe::Shared::Table
          write_fields("table".freeze, [value.to_h].freeze, depth)
        when ::Parfe::Shared::Log
          write_fields("log".freeze, [value.to_a].freeze, depth)
        when ::Parfe::Shared::Counter
          write_fields("counter".freeze, [value.value].freeze, depth)
        when ::Parfe::TypeChecker::Definitions
          write_fields("definitions".freeze, value.contents, depth)
        when ::Parfe::Environment
          write_fields("environment".freeze, value.contents, depth)
        when ::Object
          raise "no digest of #{value.class}"
        else
          raise "no digest of the value".freeze
        end
      end

      private def write_fields(name, fields, depth); fields.freeze



        @text.append_as_bytes("d".freeze, name.bytesize.to_s, ":".freeze, name, fields.size.to_s, ":".freeze)
        fields.each { |field| write_value(field, depth - 1) }
      end

      private def write_source(source)

        known = @sources[source.name]
        if known.nil?
          known = @environment.implementation_source?(source)
          @sources[source.name] = known
        end
        @text << (known ? "b".freeze : "l".freeze)
      end

      # The declarations have no body of a method and no proof of a lemma
      private def check_elided(node)
        body = node.body
        if body && !body.is_a?(::Parfe::AST::ElidedNode)
          raise "the body at #{node.location} is in the declarations"
        end
      end
    end
  end
end
