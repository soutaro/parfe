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

# Parfe is written in Parfe: spec/ and src/, the specifications and the implementations, are compiled to lib/parfe by the
# compiler of lib/, the Ruby that the last compile wrote, which is committed. Run it again where a change of src/
# changes what the compiler writes, until lib/ does not change: lib/ is then what it writes of spec/ and src/. It writes
# the RBS of spec/ to sig/parfe too.
desc "Compile spec/ and src/ into lib/parfe, and the RBS of spec/ into sig/parfe, with the compiler in lib/"
task :compile do
  ruby "exe/parfe", "build", "parfe.yml"
  # The Ruby of a file that spec/ and src/ no longer have
  sources = (Dir.glob("**/*.parfe", base: "spec") + Dir.glob("**/*.parfeb", base: "src")).map { |name| "#{name}.rb" }
  Dir.glob("**/*.parfe{,b}.rb", base: "lib/parfe").each do |name|
    rm File.join("lib/parfe", name) unless sources.include?(name)
  end
  # The RBS of a specification that spec/ no longer has
  Dir.glob("**/*.rbs", base: "sig/parfe").each do |name|
    rm File.join("sig/parfe", name) unless File.file?(File.join("spec", name.sub(/\.rbs\z/, ".parfe")))
  end
end

task default: :test
