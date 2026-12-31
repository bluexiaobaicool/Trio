require 'xcodeproj'

sub = Xcodeproj::Project.open('EquilKit/EquilKit.xcodeproj')
kit = sub.targets.find { |t| t.name == 'EquilKit' } or raise 'EquilKit target missing'
plugin = sub.targets.find { |t| t.name == 'EquilKitPlugin' } or raise 'EquilKitPlugin target missing'

# 1) move plugin's sources + resources into EquilKit framework target
moved = []
plugin.source_build_phase.files_references.each do |ref|
  next if ref.nil? || ref.path.nil?
  path = ref.real_path.to_s
  next if kit.source_build_phase.files_references.any? { |e| e && e.real_path.to_s == path }
  kit.source_build_phase.add_file_reference(ref, true)
  moved << ref.path
end
moved.each do |rel|
  f = File.join('EquilKit', rel)
  next unless File.exist?(f)
  src = File.read(f)
  fixed = src.gsub(/^\s*import EquilKit\s*$\n/, '')
  File.write(f, fixed) if fixed != src
end

plugin.resources_build_phase.files_references.each do |ref|
  next if ref.nil?
  kit.resources_build_phase.add_file_reference(ref, true)
end

# 2) EquilKit needs LoopKitUI
%w[LoopKit.framework LoopKitUI.framework].each do |fw|
  fref = sub.frameworks_group.files.find { |f| f.path == fw } || sub.frameworks_group.new_file(fw, :built_products)
  kit.frameworks_build_phase.add_file_reference(fref, true)
end
sub.save
puts "EquilKit sources now: #{kit.source_build_phase.files_references.size} (added #{moved.size})"

# 3) wire EquilKit.framework into Trio app target
app_proj = Xcodeproj::Project.open('Trio.xcodeproj')
app = app_proj.targets.find { |t| t.name == 'Trio' } or raise 'Trio target missing'
app_proj.main_group.files.find { |f| f.path.to_s.include?('EquilKit.xcodeproj') } || app_proj.main_group.new_file('EquilKit/EquilKit.xcodeproj')
app.add_dependency(kit) unless app.dependencies.any? { |d| d.target_proxy.remote_global_id_string == kit.uuid }
app.frameworks_build_phase.add_file_reference(kit.product_reference, true)
embed = app.copy_files_build_phases.find { |p| p.name == 'Embed Frameworks' } || app.new_copy_files_build_phase('Embed Frameworks')
embed.dst_subfolder_spec = '10'
embed.add_file_reference(kit.product_reference, true)
embed.files.each do |bf|
  bf.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] } if bf.file_ref == kit.product_reference
end
app_proj.save
puts 'EquilKit.framework linked+embedded into Trio'