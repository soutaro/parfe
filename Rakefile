require "bundler/gem_tasks"
require "rake/testtask"

desc "Compile the Roupe files in src into build, without type checking"
task :compile do
  ruby "-Ilib", "exe/roupe", "build"
end

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
end

task test: :compile
task build: :compile

task default: :test
