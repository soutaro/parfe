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
        @directory = directory
      end

      # What is kept of the task of the key, which is read now, or nil of a task that is not kept
      def read(key)
        path = path(key)
        begin
          content = File.read(path, encoding: "UTF-8")
        rescue SystemCallError
          return nil
        end
        begin
          FileUtils.touch(path)
        rescue SystemCallError
          # It is kept as long as it is
          nil
        end
        content
      end

      # The task of the key is proved, and `content` is kept of it. The file is whole when it has its name.
      def store(key, content)
        path = path(key)
        partial = "#{path}.#{Process.pid}"
        FileUtils.mkdir_p(File.dirname(path))
        File.write(partial, content)
        File.rename(partial, path)
      rescue SystemCallError
        nil
      end

      # Removes the proofs that no check has read for `DAYS` days before `now`, once a day
      def prune(now)
        stamp = File.join(@directory, "pruned")
        if File.file?(stamp) && File.mtime(stamp) > now - DAY
          return
        end
        FileUtils.mkdir_p(@directory)
        FileUtils.touch(stamp)
        Dir.glob(File.join(@directory, "proved", "*", "*")).each do |path|
          if File.mtime(path) < now - DAYS * DAY
            File.delete(path)
          end
        end
      rescue SystemCallError
        # Another check removes them too
        nil
      end

      private def path(key)
        File.join(@directory, "proved", key[0, 2], key[2..])
      end
    end
  end
end
