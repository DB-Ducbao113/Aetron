require 'tmpdir'
require 'xcodeproj'

simulator = ARGV.fetch(0)
abort 'Provide the UUID of a dedicated booted iOS Simulator.' unless simulator.match?(/\A[0-9A-Fa-f-]{36}\z/)

Dir.mktmpdir('aetron-permission-ui-') do |directory|
  project_path = File.join(directory, 'WorkoutPermission.xcodeproj')
  project = Xcodeproj::Project.new(project_path)
  target = project.new_target(:ui_test_bundle, 'WorkoutPermission', :ios, '17.0')
  source = project.main_group.new_file(File.join(__dir__, 'WorkoutPermissionUITests.swift'))
  target.source_build_phase.add_file_reference(source)
  target.build_configurations.each do |config|
    config.build_settings.merge!({
      'PRODUCT_BUNDLE_IDENTIFIER' => 'app.aetron.workout-permission-test',
      'SWIFT_VERSION' => '5.0',
      'GENERATE_INFOPLIST_FILE' => 'YES',
      'CODE_SIGNING_ALLOWED' => 'NO'
    })
  end
  project.save
  scheme = Xcodeproj::XCScheme.new
  scheme.configure_with_targets(nil, target)
  scheme.save_as(project.path, target.name, true)

  succeeded = system(
    'xcodebuild', 'test', '-project', project_path, '-scheme', target.name,
    '-destination', "platform=iOS Simulator,id=#{simulator}",
    '-parallel-testing-enabled', 'NO', '-derivedDataPath', File.join(directory, 'build')
  )
  abort 'Workout permission UI test failed.' unless succeeded
end
