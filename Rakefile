require "bundler/gem_tasks"
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
end

# The tests in three parts that CI runs on runners of their own. The test of the changes of the bodies of
# `examples/rbs_type_names` is a part of its own, as each change has a slow proof that fails.
EXAMPLES = "test/examples_test.rb"
TYPE_CHECKER = "test/type_checker_test.rb"
RBS_CHANGES = "test_rbs_type_names_rejects_the_changes_of_the_bodies"

desc "Run the test of the changes of the bodies of examples/rbs_type_names"
Rake::TestTask.new("test:rbs_changes") do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = [EXAMPLES]
  t.options = "--name=#{RBS_CHANGES}"
end

desc "Run the tests of the type checker"
Rake::TestTask.new("test:type_checker") do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = [TYPE_CHECKER]
end

Rake::TestTask.new("test:other_examples") do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = [EXAMPLES]
  t.options = "--exclude=#{RBS_CHANGES}"
end

Rake::TestTask.new("test:other_files") do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"].exclude(EXAMPLES, TYPE_CHECKER)
end

desc "Run the tests but those of test:rbs_changes and test:type_checker"
task "test:others" => ["test:other_examples", "test:other_files"]

task default: :test
