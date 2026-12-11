# frozen_string_literal: true

require 'opal'
require 'fileutils'

root = File.expand_path('..', __dir__)
Dir.chdir(root)

source_dir = 'assets/app/view/game/dashboard'
output = 'public/assets/dashboard.js'

files = Dir["#{source_dir}/**/*.rb"].sort
# Legacy component constructs actions independently and is not used.
files.reject! { |file| File.basename(file) == 'actions_monitor_overlay.rb' }
abort 'No dashboard files found' if files.empty?

FileUtils.mkdir_p(File.dirname(output))

compiled = files.map do |path|
  module_name = path.delete_prefix('assets/app/').delete_suffix('.rb')
  source = File.read(path)

  Opal::Compiler.new(
    source,
    file: module_name,
    requirable: true
  ).compile
end

registration = <<~JS
  Opal.load('view/game/dashboard/dashboard_visualizer');
  window.__18xx_extensions = window.__18xx_extensions || {};
  window.__18xx_extensions.dashboard = {
    label: 'D|ashboard',
    component: Opal.View.Game.DashboardVisualizer
  };
  window.__18xx_refresh_extensions?.();
JS

File.write(output, compiled.join("\n") + "\n" + registration)

puts "Compiled #{files.size} dashboard files"
puts "Output: #{output}"
puts "Size: #{File.size(output)} bytes"
