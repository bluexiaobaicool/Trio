require 'xcodeproj'

sub = Xcodeproj::Project.open('EquilKit/EquilKit.xcodeproj')
(sub.build_configurations + sub.targets.flat_map(&:build_configurations)).each do |cfg|
  cfg.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.6'
end

kit = sub.targets.find { |t| t.name == 'EquilKit' } or raise 'EquilKit target missing'
plugin = sub.targets.find { |t| t.name == 'EquilKitPlugin' } or raise 'EquilKitPlugin target missing'

existing = kit.source_build_phase.files.map { |bf| bf.file_ref && bf.file_ref.path }.compact
moved = []
plugin.source_build_phase.files.each do |bf|
  ref = bf.file_ref
  next unless ref && ref.path
  next if existing.include?(ref.path)
  kit.source_build_phase.add_file_reference(ref, true)
  moved << ref.path
end

moved.each do |rel|
  f = File.join('EquilKit', rel)
  next unless File.exist?(f)
  src = File.read(f)
  fixed = src.gsub(/^[ \t]*import EquilKit[ \t]*\n/, '')
  File.write(f, fixed) if fixed != src
end

plugin.resources_build_phase.files.each do |bf|
  ref = bf.file_ref
  next unless ref
  kit.resources_build_phase.add_file_reference(ref, true)
end

compat = sub.main_group.files.find { |f| f.path.to_s.include?('EquilCompat.swift') }
compat ||= sub.main_group.new_file('Common/EquilCompat.swift')
kit.source_build_phase.add_file_reference(compat, true)

%w[LoopKit.framework LoopKitUI.framework].each do |fw|
  fref = sub.frameworks_group.files.find { |f| f.path == fw }
  fref ||= sub.frameworks_group.new_file(fw, :built_products)
  kit.frameworks_build_phase.add_file_reference(fref, true)
end

# make sure EquilKit embeds nothing weird, and its own settings are dynamic
kit.build_configurations.each do |cfg|
  cfg.build_settings['MACH_O_TYPE'] = 'mh_dylib'
  cfg.build_settings['SKIP_INSTALL'] = 'YES'
end

sub.save
puts "EquilKit sources: #{kit.source_build_phase.files.size} (added #{moved.size})"

app_proj = Xcodeproj::Project.open('Trio.xcodeproj')
app = app_proj.targets.find { |t| t.name == 'Trio' } or raise 'Trio target missing'
app_proj.main_group.files.find { |f| f.path.to_s.include?('EquilKit.xcodeproj') } || app_proj.main_group.new_file('EquilKit/EquilKit.xcodeproj')
app.add_dependency(kit) unless app.dependencies.any? { |d| d.target_proxy.remote_global_id_string == kit.uuid }
app.frameworks_build_phase.add_file_reference(kit.product_reference, true)

embed = app_proj.objects.select { |o| o.is_a?(Xcodeproj::Project::Object::PBXCopyFilesBuildPhase) && o.name == 'Embed Frameworks' }.first
unless embed
  embed = Xcodeproj::Project::Object::PBXCopyFilesBuildPhase.new(app_proj)
  embed.name = 'Embed Frameworks'
  app_proj.objects << embed
end
embed.dst_subfolder_spec = '10'
embed.dst_path = ''
unless app.build_phases.include?(embed)
  app.attributes['buildPhases'] ||= []
  app.attributes['buildPhases'] << embed.uuid
end
unless embed.files.any? { |bf| bf.file_ref == kit.product_reference }
  embed.add_file_reference(kit.product_reference, true)
end
embed.files.each do |bf|
  bf.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] } if bf.file_ref == kit.product_reference
end

app_proj.save
puts "Trio build phases: #{app.build_phases.map { |p| p.display_name }.join(', ')}"
puts "Embed Frameworks files: #{embed.files.map { |f| f.file_ref && f.file_ref.path }.join(', ')}"
puts 'EquilKit.framework linked+embedded into Trio'
