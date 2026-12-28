# shareable_constant_value: literal

module Parfe
  module TypeChecker
    # What the check of the files gives: the errors, and the methods of `extern` that the bodies of the methods call,
    # whose types and contracts the proofs take as they are declared. `loops` are the locations of the loops with
    # `decreases trusted`, which are taken to end, and `functions` those of the calls of the lambdas and of the `escaping`
    # blocks, which are taken to end too, by their files and their places. `changes` are where the methods change the
    # `untracked` instance variables. `tasks` is the number of the method
    # bodies, the lemmas, and the measures, and `known` the number of those that the cache had as proved, which were not
    # checked.
    ::Parfe::TypeChecker::Checked = ::Data.define(:diagnostics, :trusted, :loops, :functions, :changes, :tasks, :known); class ::Parfe::TypeChecker::Checked; def initialize(diagnostics:, trusted:, loops:, functions:, changes:, tasks:, known:) = super(diagnostics: diagnostics.freeze, trusted: trusted.freeze, loops: loops.freeze, functions: functions.freeze, changes: changes.freeze, tasks: tasks, known: known)








    end

    # The tasks that were proved, which a later check does not prove again: a directory with a file for each, named by
    # its key, the digest of all that its check read, with what the check keeps of what it found. So a file says that
    # Z3 proved the task of its key, in any run, of any project, and nothing is kept of a task with an error. The files
    # are not protected: whoever writes one has a check take its task as proved.
    #
    # A proof that no check has read for 30 days is removed. The errors of the files are not reported: a cache that
    # cannot be read has nothing, and one that cannot be written keeps nothing.
    class Cache


      # What is kept of the task of the key, which is read now, or nil of a task that is not kept


      # The task of the key is proved, and `content` is kept of it. The file is whole when it has its name.


      # Removes the proofs that no check has read for 30 days before `now`, once a day

    end

    # Checks the files in `sources`, with the declarations of `programs`, which are the `extern` declarations and all
    # the files, the specifications before the implementations. `linkage` has the methods of the implementations for
    # their declarations in the specifications. Returns the errors. The method bodies, the lemmas, and the measures
    # are checked in `jobs` Ractors at the same time, or one after another with one: the errors are the same. The
    # syntax trees do not change, and the Ractors read them where they are.
    #
    # With `cache`, a task that it has as proved is not checked, and a task that is checked with no error is kept in it
    # as proved, with the calls of the methods of the program in its body, which tell the methods that call each other.










    # Checks the files as `check` does, and returns what the proofs trusted with the errors. With a cache, the methods
    # that the bodies of the tasks that it has call, their loops, and their calls of lambdas are not among them.









  end
end
