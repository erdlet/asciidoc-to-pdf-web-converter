# Runs the whole test suite in one process: ruby test/all.rb
Dir.glob(File.join(__dir__, "*_test.rb")).sort.each { |file| require file }
