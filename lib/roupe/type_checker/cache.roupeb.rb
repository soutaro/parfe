# shareable_constant_value: literal

module Roupe
  module TypeChecker
    # The tasks that were proved, which a later check does not prove again: a directory with a file for each, named by
    # its key, the digest of all that its check read, with what the check keeps of what it found. So a file says that
    # Z3 proved the task of its key, in any run, of any project, and nothing is kept of a task with an error. The files
    # are not protected: whoever writes one has a check take its task as proved.
    #
    # A proof that no check has read for `DAYS` days is removed. The errors of the files are not reported: a cache that
    # cannot be read has nothing, and one that cannot be written keeps nothing.
    class Cache


      # The days that a proof is kept after a check read it last
      DAYS = 30

      # The seconds of a day
      DAY = 86_400

      def initialize(directory)
        @directory = (directory.dup.freeze).freeze
      end

      # What is kept of the task of the key, which is read now, or nil of a task that is not kept
      def read(key)
        path = path(key)
        begin
          content = ::File.read(path, encoding: "UTF-8".freeze)
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
          return nil
        end
        begin
          ::FileUtils.touch(path)
        rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
          # It is kept as long as it is
          nil
        end
        content
      end

      # The task of the key is proved, and `content` is kept of it. The file is whole when it has its name.
      def store(key, content)
        path = path(key)
        partial = "#{path}.#{::Process.pid}"
        ::FileUtils.mkdir_p(::File.dirname(path))
        ::File.write(partial, content)
        ::File.rename(partial, path)
      rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
        nil
      end

      # Removes the proofs that no check has read for `DAYS` days before `now`, once a day
      def prune(now)
        stamp = ::File.join(@directory, "pruned".freeze)
        if ::File.file?(stamp) && ::File.mtime(stamp) > now - ::Roupe::TypeChecker::Cache::DAY
          return
        end
        ::FileUtils.mkdir_p(@directory)
        ::FileUtils.touch(stamp)
        ::Dir.glob(::File.join(@directory, "proved".freeze, "*".freeze, "*".freeze)).each do |path|
          if ::File.mtime(path) < now - ::Roupe::TypeChecker::Cache::DAYS * ::Roupe::TypeChecker::Cache::DAY
            ::File.delete(path)
          end
        end
      rescue *((!$!.is_a?(::StandardError) || [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError].include?($!.class.ancestors.find { |ancestor| [::ArgumentError, ::EncodingError, ::FiberError, ::IndexError, *(defined?(::JSON::GeneratorError) ? [::JSON::GeneratorError] : []), ::LocalJumpError, ::Math::DomainError, ::NameError, ::NoMatchingPatternError, ::RangeError, ::RegexpError, ::RuntimeError, ::ThreadError, ::TypeError, ::ZeroDivisionError, *(defined?(::Psych::Exception) ? [::Psych::Exception] : []), ::Ractor::ClosedError].include?(ancestor) })) ? [::Exception] : []); $stdout.flush; ::Kernel.warn($!.full_message) unless $!.is_a?(::SystemExit); ::Kernel.exit!($!.is_a?(::SystemExit) ? $!.status : 1); rescue ::SystemCallError
        # Another check removes them too
        nil
      end

      private def path(key)
        ::File.join(@directory, "proved".freeze, key[0, 2] || "".freeze, key[2..] || "".freeze)
      end
    end
  end
end
