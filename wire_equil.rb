require 'xcodeproj'
app_proj = Xcodeproj::Project.open('Trio.xcodeproj')
sub = Xcodeproj::Project.open('EquilKit/EquilKit.xcodeproj')
app = app_proj.targets.find { |t| t.name == 'Trio' }
raise 'Trio target missing' unless app
ref = app_proj.main_group.files.find { |f| f.path.to_s.include?('EquilKit.xcodeproj') }
ref ||= app_proj.main_group.new_file('EquilKit/EquilKit.xcodeproj')
%w[EquilKit EquilKitUI].each do |name|
  st = sub.targets.find { |t| t.name == name }
  raise "target #{name} missing" unless st
  app.add_dependency(st) unless app.dependencies.any? { |d| d.target_proxy.remote_global_id_string == st.uuid }
  app.frameworks_build_phase.add_file_reference(st.product_reference, true)
  embed = app.copy_files_build_phases.find { |p| p.name == 'Embed Frameworks' }
  embed ||= app.new_copy_files_build_phase('Embed Frameworks')
  embed.dst_subfolder_spec = '10'
  embed.add_file_reference(st.product_reference, true)
  embed.files.each do |bf|
    bf.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] } if bf.file_ref == st.product_reference
  end
end
app_proj.save
puts 'EquilKit wired into Trio target'