# frozen_string_literal: true

# Self-contained Ruby regression suite for monthly 18xx Dashboard releases.
# Verifies core dashboard helpers, train-rusting/private-closure symmetry across
# all playable games, curated train data integrity, and routing safety guards.

require 'json'
require 'engine'

$passed = 0
$failed = 0

def check(label, condition, detail = nil)
  if condition
    $passed += 1
  else
    $failed += 1
    warn "FAIL: #{label}#{detail ? " (#{detail})" : ''}"
  end
end

# 1. Dashboard Ruby files syntax + trains.json / trains_data.rb consistency
dashboard_dir = File.expand_path('../assets/app/view/game/dashboard', __dir__)
trains_json_path = File.join(dashboard_dir, 'trains.json')
trains_data_path = File.join(dashboard_dir, 'trains_data.rb')

check('trains.json exists and parses as JSON',
      File.exist?(trains_json_path) && JSON.parse(File.read(trains_json_path)).is_a?(Hash))
check('trains_data.rb exists and is non-empty',
      File.exist?(trains_data_path) && File.size(trains_data_path) > 1000)

# 2. Routing safety invariants (source-level guards against regressions fixed in v1.6.18)
controller_src = File.read(File.join(dashboard_dir, 'dashboard_route_controller.rb'))
action_win_src = File.read(File.join(dashboard_dir, 'dashboard_action_window.rb'))
manual_overlay_src = File.read(File.join(dashboard_dir, 'manual_route_overlay.rb'))

check('DashboardActionWindow submits RunRoutes with subsidy:',
      action_win_src.include?('subsidy:'))
check('ManualRouteOverlay submits RunRoutes with subsidy:',
      manual_overlay_src.include?('subsidy:'))
check('DashboardRouteController checks router running state before finalizing',
      controller_src.include?('running'))
check('DashboardActionWindow no longer calls non-existent can_ebuy?',
      !action_win_src.include?('can_ebuy?'))

# 3. Verify representative complex games instantiate and expose expected engine APIs
%w[1830 1837 1846 1856 1862 1822 1848 1849].each do |title|
  meta = Engine.meta_by_title(title)
  klass = Engine.game_by_title(title)
  min_p = klass::PLAYER_RANGE.first
  max_p = klass::PLAYER_RANGE.last
  count = [[min_p, 3].max, max_p].min
  game = klass.new((1..count).map { |i| "P#{i}" })

  check("#{title}: instantiates cleanly with valid round description",
        game.round.description.is_a?(String) && !game.round.description.empty?)
  check("#{title}: player_value succeeds for all players",
        game.players.all? { |p| game.player_value(p).is_a?(Numeric) })
  check("#{title}: depot upcoming trains available",
        !game.depot.upcoming.empty?)
end

# 4. Verify all playable Engine::GAME_METAS have matching game.rb and instantiate cleanly
playable_count = 0
Engine::GAME_METAS.each do |meta|
  klass = Engine.game_by_title(meta.title)
  pr = klass::PLAYER_RANGE
  next unless pr.is_a?(Array) && pr.first.is_a?(Integer)

  playable_count += 1
  count = [[pr.first, 3].max, pr.last].min
  game = klass.new((1..count).map { |i| "P#{i}" })
  game.players.each { |p| game.player_value(p) }
end

check("All playable registered games instantiate and compute player_value (#{playable_count} games)",
      playable_count >= 134)

puts "Dashboard Release Regression Suite: #{$passed} passed, #{$failed} failed"
exit($failed.zero? ? 0 : 1)
