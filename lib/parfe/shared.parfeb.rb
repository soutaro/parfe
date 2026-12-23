# shareable_constant_value: literal

module Parfe
  module Shared
    class Table


      def initialize
        @entries = ::Hash.new()
      end

      def [](key)
        @entries[key]
      end

      def fetch(key)
        @entries.fetch(key)
      end

      def key?(key)
        @entries.key?(key)
      end

      def size
        @entries.size
      end

      def empty?
        @entries.empty?
      end

      def keys
        @entries.keys
      end

      def values
        @entries.values
      end

      def to_h
        @entries.dup
      end

      def []=(key, value)
        @entries[key] = value
      end

      def delete(key)
        @entries.delete(key)
      end

      def clear
        @entries.clear
      end
    end

    class Log


      def initialize
        @elements = ::Array.new()
      end

      def size
        @elements.size
      end

      def empty?
        @elements.empty?
      end

      def to_a
        @elements.dup
      end

      def include?(element)
        @elements.include?(element)
      end

      def fetch(index)
        @elements.fetch(index)
      end

      def <<(element)
        @elements << element
      end

      def replace(index, element)
        if 0 <= index && index < @elements.size
          @elements[index] = element
        end
      end

      def delete_at(index)
        @elements.delete_at(index)
      end

      def truncate(count)
        taken = @elements.drop(count)
        length = @elements.size - count
        if length > 0
          @elements.slice!(count, length)
        end
        taken
      end
    end

    class Counter


      def initialize
        @count = 0
      end

      def value
        @count
      end

      def count_up

        @count += 1
        @count
      end

      def set(value)

        @count = value
      end
    end

    class Pipe





      # The most lines of an answer, which the program writes before the line that ends it
      LINES = 10_000_000

      def initialize(command, prelude); command.freeze; prelude.freeze
        @command = (command).freeze
        @prelude = (prelude).freeze
        @io = nil
        @failure = (nil).freeze
      end

      def ask(text, ending)

        io = start
        unless io
          return nil
        end
        lines = ::Array.new()
        begin
          io.write(text)
          io.flush
          line = io.gets
          left = ::Parfe::Shared::Pipe::LINES
          while line && line.chomp != ending && left > 0

            left -= 1
            lines << line.chomp
            line = io.gets
          end
          if line && left > 0
            return lines
          end
          stop(io, lines.join("\n".freeze))
          nil
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ($stdout.flush rescue nil); (::Kernel.warn($!.full_message) rescue nil) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::IOError, ::SystemCallError => error
          stop(io, error.message)
          nil
        end
      end

      def tell(text)

        io = @io
        if io
          begin
            io.write(text)
            io.flush
          rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ($stdout.flush rescue nil); (::Kernel.warn($!.full_message) rescue nil) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::IOError, ::SystemCallError => error
            stop(io, error.message)
          end
        end
      end

      def failure
        (@failure).freeze
      end

      def close

        io = @io
        @io = nil
        if io
          begin
            io.close
          rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ($stdout.flush rescue nil); (::Kernel.warn($!.full_message) rescue nil) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::IOError, ::SystemCallError
            # The program has stopped
            nil
          end
        end
      end

      private def start

        current = @io
        if current || @failure
          return current
        end
        begin
          io = ::IO.popen(@command, "r+".freeze)
          io.write(@prelude)
          @io = io
          io
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ($stdout.flush rescue nil); (::Kernel.warn($!.full_message) rescue nil) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::IOError, ::SystemCallError => error
          @failure = ("cannot run `#{@command.join(" ".freeze)}`: #{error.message}".freeze).freeze
          nil
        end
      end

      # The program does not answer any more, after `output`
      private def stop(io, output)

        @io = nil
        @failure = (output.empty? ? "`#{@command.join(" ".freeze)}` stopped".freeze : "`#{@command.join(" ".freeze)}` stopped: #{output}".freeze).freeze
        begin
          io.close
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); ($stdout.flush rescue nil); (::Kernel.warn($!.full_message) rescue nil) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::IOError, ::SystemCallError
          nil
        end
      end
    end
  end
end
