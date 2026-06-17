begin
  require 'voxpupuli/test/rake'
rescue LoadError
  # only available if gem group test is installed
end

begin
  require 'voxpupuli/acceptance/rake'
rescue LoadError
  # only available if gem group acceptance is installed
end

begin
  require 'voxpupuli/release/rake_tasks'
rescue LoadError
  # only available if gem group releases is installed
else
  # Github Changelog Generator configuration
  GCGConfig.user = 'Tonguechaude' # your GitHub namespace
  GCGConfig.project = 'Tonguechaude-puppet-vaultwarden' # the module repository name
end

desc "Run main 'test' task and report merged results to coveralls"
task test_with_coveralls: [:test] do
  if Dir.exist?(File.expand_path('lib', __dir__))
    require 'coveralls/rake/task'
    Coveralls::RakeTask.new
    Rake::Task['coveralls:push'].invoke
  else
    puts 'Skipping reporting to coveralls.  Module has no lib dir'
  end
end

# see : https://github.com/voxpupuli/voxpupuli-acceptance/tree/master?tab=readme-ov-file#fixtures
# We use fixtures in our modules, which is not the default
task beaker: 'fixtures:prep'

# vim: syntax=ruby
