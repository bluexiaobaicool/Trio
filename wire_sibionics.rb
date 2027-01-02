require 'xcodeproj'

# Compile the vendored SiBionics kit sources inside the Trio app target.
# Trio registers every kit statically in DeviceCatalog.swift, so no new framework
# target, no .loopplugin bundle and no embed phase is needed here.

PROJECT = 'Trio.xcodeproj'
APP_TARGET = 'Trio'

SOURCE_DIRS = %w[
  SibionicsKit/SibionicsKit
  SibionicsKit/SibionicsCore/Sources/SibionicsCore
  SibionicsKit/SibionicsKitUI
].freeze

proj = Xcodeproj::Project.open(PROJECT)
app = proj.targets.find { |t| t.name == APP_TARGET } or raise "#{APP_TARGET} target missing"

sources = SOURCE_DIRS.flat_map { |dir| Dir.glob("#{dir}/**/*.swift") }.sort
raise 'no SiBionics sources found - submodule not checked out?' if sources.empty?

existing = app.source_build_phase.files.map { |bf| bf.file_ref && bf.file_ref.path }.compact
added = 0

sources.each do |rel|
  next if existing.include?(rel)
  ref = proj.main_group.new_file(rel)
  app.source_build_phase.add_file_reference(ref, true)
  added += 1
end

proj.save

puts "SiBionics sources in Trio target: #{sources.size} (added #{added})"
