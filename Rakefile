require "bundler/gem_tasks"
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
end

# The tests in two parts, which CI runs on runners of their own
EXAMPLES = "test/examples_test.rb"

desc "Run the tests of the examples"
Rake::TestTask.new("test:examples") do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = [EXAMPLES]
end

desc "Run the tests but those of the examples"
Rake::TestTask.new("test:others") do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"].exclude(EXAMPLES)
end

task default: :test
