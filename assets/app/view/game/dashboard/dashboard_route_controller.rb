# frozen_string_literal: true

# backtick_javascript: true

require 'engine/auto_router'
require 'engine/route'

module View
  module Game
    module Dashboard
      # Generic, engine-driven automatic route lifecycle controller for the
      # Dashboard Action Hub and Manual Route Overlay.
      #
      # Responsibilities:
      # 1. Reconstruct and validate previous OR routes from entity.operating_history.
      # 2. Detect demonstrably unchanged board/entity state to skip redundant searches.
      # 3. Run Engine::AutoRouter with a bounded 10-second total budget (3s path +
      #    6s route + 10s watchdog), keeping the best legal combination found.
      # 4. Track generation/run tokens and cancel active routers cooperatively
      #    (router.running = false) whenever the game advances, entity changes,
      #    Undo/Redo occurs, or the user switches modes.
      # 5. Never modify upstream Engine::AutoRouter or game rules.
      module DashboardRouteController
        TOTAL_BUDGET_MS = 10_000
        DEFAULT_PATH_TIMEOUT_S = 3
        DEFAULT_ROUTE_TIMEOUT_S = 6

        def self.state
          @state ||= {
            run_id: 0,
            active_router: nil,
            active_run_id: nil,
            watchdog_id: nil,
            start_timer_id: nil,
            optimal_signatures: {},
          }
        end

        # Cancels any in-flight AutoRouter calculation and invalidates pending
        # callbacks or timers. Safe to call repeatedly.
        def self.cancel_active_run!
          st = state
          st[:run_id] += 1
          st[:active_run_id] = nil

          router = st[:active_router]
          st[:active_router] = nil
          if router
            begin
              router.running = false if router.respond_to?(:running=)
            rescue StandardError
            end
          end

          if RUBY_ENGINE == 'opal'
            %x{
              if (typeof window !== 'undefined' && typeof clearTimeout !== 'undefined') {
                if (window._dash_route_start_timer) {
                  clearTimeout(window._dash_route_start_timer);
                  window._dash_route_start_timer = null;
                }
                if (window._dash_route_watchdog_timer) {
                  clearTimeout(window._dash_route_watchdog_timer);
                  window._dash_route_watchdog_timer = null;
                }
              }
            }
          end

          st[:run_id]
        end

        def self.record_optimal_signature(game, entity, signature)
          return unless game && entity && signature

          key = "#{game.respond_to?(:id) ? game.id : game.object_id}::#{entity.id}"
          sigs = state[:optimal_signatures]
          sigs.clear if sigs.size > 200
          sigs[key] = signature
        end

        def self.optimal_signature_for(game, entity)
          return nil unless game && entity

          key = "#{game.respond_to?(:id) ? game.id : game.object_id}::#{entity.id}"
          state[:optimal_signatures][key]
        end

        def self.clear_optimal_signatures!
          state[:optimal_signatures].clear
        end

        # Safely fetch runnable trains for an entity through the engine.
        def route_controller_trains(entity)
          return [] unless entity && @game

          trains = begin
            if @game.respond_to?(:route_trains)
              @game.route_trains(entity)
            elsif entity.respond_to?(:trains)
              entity.trains
            else
              []
            end
          rescue StandardError
            entity.respond_to?(:trains) ? entity.trains : []
          end
          Array(trains).compact
        end

        # Generic, engine-driven validation of a candidate route combination.
        # Returns { valid: true/false, routes: Array, revenue: Integer, subsidy: Integer, error: String|nil }
        def validate_route_combination(routes, entity = nil)
          list = Array(routes).compact.select { |r| r.respond_to?(:chains) && r.chains&.any? }
          return { valid: true, routes: [], revenue: 0, subsidy: 0, error: nil } if list.empty?

          allowed_trains = entity ? route_controller_trains(entity) : nil
          seen_trains = {}
          list.each do |r|
            train = r.train
            if allowed_trains && !allowed_trains.include?(train)
              return { valid: false, routes: [], revenue: 0, subsidy: 0, error: "Train #{train&.name} cannot be run by #{entity.name}" }
            end
            if entity && train&.owner && @game.respond_to?(:train_owner) && @game.train_owner(train) != entity
              return { valid: false, routes: [], revenue: 0, subsidy: 0, error: "Cannot run another corporation's train (#{train.name})" }
            end
            if train.respond_to?(:operated) && train.operated
              return { valid: false, routes: [], revenue: 0, subsidy: 0, error: "Train #{train.name} has already operated" }
            end
            if seen_trains[train]
              return { valid: false, routes: [], revenue: 0, subsidy: 0, error: "Cannot run train #{train.name} twice" }
            end
            seen_trains[train] = true
          end

          list.each do |r|
            r.routes = list
            r.clear_cache!(only_routes: true) if r.respond_to?(:clear_cache!)
          end

          list.each(&:revenue)
          rev = @game.routes_revenue(list).to_i
          sub = @game.respond_to?(:routes_subsidy) ? @game.routes_subsidy(list).to_i : 0

          { valid: true, routes: list, revenue: rev, subsidy: sub, error: nil }
        rescue Engine::GameError, StandardError => e
          { valid: false, routes: [], revenue: 0, subsidy: 0, error: e.message.to_s }
        end

        # Computes a deterministic signature of all board and entity state that can
        # affect route legality or revenue. Used solely to skip redundant searches
        # when nothing has changed since a previously completed optimal run.
        def compute_route_state_signature(entity)
          return nil unless @game && entity

          trains_sig = route_controller_trains(entity).map do |t|
            [t.id, t.name, t.distance, (t.respond_to?(:obsolete) ? t.obsolete : nil)]
          end

          hexes_sig = if @game.respond_to?(:hexes) && @game.hexes
                        @game.hexes.map do |hex|
                          tile = hex.tile
                          tokens_sig = tile&.cities ? tile.cities.map { |c| c.tokens.map { |tk| tk ? [tk.corporation&.id, tk.type, tk.status] : nil } } : []
                          assigns = hex.respond_to?(:assignments) && hex.assignments ? hex.assignments.keys.sort : []
                          [hex.id, tile&.name, tile&.rotation, tokens_sig, assigns]
                        end
                      else
                        []
                      end

          entity_assigns = entity.respond_to?(:assignments) && entity.assignments ? entity.assignments.keys.sort : []
          entity_companies = entity.respond_to?(:companies) && entity.companies ? entity.companies.map(&:id).sort : []
          active_company = (@selected_company.id if defined?(@selected_company) && @selected_company&.owner == entity)
          phase_name = @game.respond_to?(:phase) && @game.phase ? @game.phase.name : nil

          [phase_name, entity.id, trains_sig, entity_assigns, entity_companies, active_company, hexes_sig].hash
        rescue StandardError
          nil
        end

        # Reconstructs candidate routes from the corporation's previous operating
        # round (mirroring upstream View::Game::RouteSelector#generate_last_routes!),
        # validates them against the current board using the engine's own checks,
        # and returns the best legal full set or largest useful legal subset.
        #
        # Returns { routes: Array, revenue: Integer, subsidy: Integer, full_match: Boolean }
        def reconstruct_valid_previous_routes(entity)
          empty = { routes: [], revenue: 0, subsidy: 0, full_match: false }
          return empty unless @game && entity && entity.respond_to?(:operating_history)

          # Match upstream RouteSelector: skip auto-reuse if route-time company ability is active
          if defined?(@selected_company) && @selected_company&.owner == entity &&
             @game.respond_to?(:abilities) && @game.abilities(@selected_company, :hex_bonus, time: 'route')
            return empty
          end

          operating = entity.operating_history
          return empty unless operating.is_a?(Hash) && !operating.empty?

          last_key = operating.keys.max
          last_info = operating[last_key]
          last_run = last_info&.routes
          return empty unless last_run.is_a?(Hash) && !last_run.empty?

          trains = route_controller_trains(entity)
          return empty if trains.empty?

          halts = last_info.respond_to?(:halts) && last_info.halts ? last_info.halts : {}
          nodes = last_info.respond_to?(:nodes) && last_info.nodes ? last_info.nodes : {}

          reconstructed = []
          last_run.each do |train, connection_hexes|
            next unless trains.include?(train)
            next if connection_hexes.nil? || connection_hexes.empty?

            begin
              route = Engine::Route.new(
                @game,
                @game.phase,
                train,
                connection_hexes: connection_hexes,
                routes: reconstructed,
                halts: halts[train],
                nodes: nodes[train],
              )
              reconstructed << route if route.chains.any?
            rescue Engine::GameError, StandardError
              # Route could not be reconstructed against current track; drop it
            end
          end

          return empty if reconstructed.empty?

          # 1. Try full reconstructed combination first
          full_check = validate_route_combination(reconstructed, entity)
          if full_check[:valid] && full_check[:routes].any?
            return {
              routes: full_check[:routes],
              revenue: full_check[:revenue],
              subsidy: full_check[:subsidy],
              full_match: full_check[:routes].size == last_run.size && full_check[:routes].size == trains.size,
            }
          end

          # 2. Full set failed (e.g. one train's route became illegal/blocked);
          #    preserve the highest-revenue mutually legal subset.
          solo_valid = []
          reconstructed.each do |r|
            single = validate_route_combination([r], entity)
            solo_valid << [r, single[:revenue] + single[:subsidy]] if single[:valid] && single[:routes].any?
          end
          return empty if solo_valid.empty?

          solo_valid.sort_by! { |_, score| -score }
          best_subset = []
          solo_valid.each do |route, _|
            trial = best_subset + [route]
            check = validate_route_combination(trial, entity)
            best_subset = trial if check[:valid]
          end

          return empty if best_subset.empty?

          final_check = validate_route_combination(best_subset, entity)
          return empty unless final_check[:valid]

          {
            routes: final_check[:routes],
            revenue: final_check[:revenue],
            subsidy: final_check[:subsidy],
            full_match: false,
          }
        rescue StandardError
          empty
        end

        def route_combination_score(revenue, subsidy)
          revenue.to_i + subsidy.to_i
        end

        def route_combination_revenue_and_subsidy(routes)
          list = Array(routes).compact.select { |r| r.respond_to?(:chains) && r.chains&.any? }
          return [0, 0] if list.empty?

          rev = begin
            @game.routes_revenue(list).to_i
          rescue Engine::GameError, StandardError
            list.sum do |r|
              r.revenue.to_i
            rescue Engine::GameError, StandardError
              0
            end
          end
          sub = begin
            @game.respond_to?(:routes_subsidy) ? @game.routes_subsidy(list).to_i : 0
          rescue Engine::GameError, StandardError
            0
          end
          [rev, sub]
        end

        # Helper to build a safe Route list for manual editing: preserves any
        # existing active routes and adds empty Engine::Route entries for any
        # runnable trains not yet represented.
        def ensure_manual_routes_for(entity, existing_routes = nil)
          trains = route_controller_trains(entity)
          return [] if trains.empty?

          kept = Array(existing_routes).compact.select { |r| r.respond_to?(:train) && trains.include?(r.train) }
          routes_list = kept.dup
          trains.each do |train|
            next if routes_list.any? { |r| r.train == train }

            routes_list << Engine::Route.new(@game, @game.phase, train, routes: routes_list)
          end
          routes_list.each { |r| r.routes = routes_list }
          routes_list
        end

        # Starts a safe, bounded automatic route calculation with:
        # - Validated previous-route baseline (never cleared destructively)
        # - Unchanged-state fast-path reuse (unless force_recompute: true)
        # - Cooperative cancellation & generation guard against stale callbacks
        # - 10-second total budget (3s path + 6s route + 10s watchdog)
        # - Explicit differentiation between normal completion and timeout
        def start_safe_auto_route(
          entity,
          force_recompute: false,
          path_timeout: DEFAULT_PATH_TIMEOUT_S,
          route_timeout: DEFAULT_ROUTE_TIMEOUT_S,
          total_budget_ms: TOTAL_BUDGET_MS,
          on_progress: nil,
          on_complete: nil
        )
          return unless @game && entity

          # Cancel any previous in-flight search cleanly before starting
          run_id = DashboardRouteController.cancel_active_run!
          router_game = @game
          router_action_count = @game.respond_to?(:raw_actions) && @game.raw_actions ? @game.raw_actions.size : 0
          initial_game_entity_id = begin
            @game.current_entity&.id
          rescue StandardError
            nil
          end

          if route_controller_trains(entity).empty?
            on_complete&.call(
              routes: [],
              revenue: 0,
              subsidy: 0,
              timed_out: false,
              reused: false,
              error: nil
            )
            return
          end

          # Sanitize timeout budgets in seconds (never allow millisecond-scale values)
          safe_path_s = path_timeout.to_i
          safe_path_s = DEFAULT_PATH_TIMEOUT_S if safe_path_s <= 0
          safe_path_s = [safe_path_s, 4].min

          safe_route_s = route_timeout.to_i
          safe_route_s = DEFAULT_ROUTE_TIMEOUT_S if safe_route_s <= 0
          safe_route_s = [safe_route_s, 7].min

          safe_budget_ms = total_budget_ms.to_i
          safe_budget_ms = TOTAL_BUDGET_MS if safe_budget_ms <= 0

          # 1. Reconstruct and validate previous OR routes (plus any currently valid routes)
          baseline = reconstruct_valid_previous_routes(entity)
          if baseline[:routes].empty? && defined?(@routes) && @routes&.any?
            current_check = validate_route_combination(@routes, entity)
            if current_check[:valid] && current_check[:routes].any?
              baseline = {
                routes: current_check[:routes],
                revenue: current_check[:revenue],
                subsidy: current_check[:subsidy],
                full_match: false,
              }
            end
          end

          # 2. Fast-path reuse if board/entity state is demonstrably unchanged since
          #    the last completed optimal calculation for this corporation
          state_sig = compute_route_state_signature(entity)
          cached_sig = DashboardRouteController.optimal_signature_for(@game, entity)
          if !force_recompute &&
             baseline[:routes].any? &&
             baseline[:full_match] &&
             state_sig &&
             cached_sig &&
             state_sig == cached_sig
            on_complete&.call(
              routes: baseline[:routes],
              revenue: baseline[:revenue],
              subsidy: baseline[:subsidy],
              timed_out: false,
              reused: true,
              error: nil
            )
            return
          end

          # 3. Prepare bounded anytime search state
          best_routes = baseline[:routes].map { |r| r.respond_to?(:clone) ? r.clone : r }
          best_rev = baseline[:revenue]
          best_sub = baseline[:subsidy]
          best_score = route_combination_score(best_rev, best_sub)
          timed_out = false
          finished = false

          stale_run = lambda do
            cur_actions = router_game.respond_to?(:raw_actions) && router_game.raw_actions ? router_game.raw_actions.size : 0
            cur_entity = begin
              router_game.current_entity
            rescue StandardError
              nil
            end
            DashboardRouteController.state[:active_run_id] != run_id ||
              !@game.equal?(router_game) ||
              cur_actions != router_action_count ||
              (initial_game_entity_id && cur_entity && cur_entity.id != initial_game_entity_id)
          end

          finalize = lambda do |is_timeout:, err_msg: nil|
            next if finished

            finished = true
            st = DashboardRouteController.state
            if st[:active_run_id] == run_id
              if RUBY_ENGINE == 'opal'
                %x{
                  if (typeof window !== 'undefined' && typeof clearTimeout !== 'undefined' && window._dash_route_watchdog_timer) {
                    clearTimeout(window._dash_route_watchdog_timer);
                    window._dash_route_watchdog_timer = null;
                  }
                }
              end
              active_r = st[:active_router]
              st[:active_router] = nil
              st[:active_run_id] = nil
              if active_r
                begin
                  active_r.running = false if active_r.respond_to?(:running=)
                rescue StandardError
                end
              end
            end

            next if !@game.equal?(router_game) ||
                    (router_game.respond_to?(:raw_actions) && router_game.raw_actions && router_game.raw_actions.size != router_action_count)

            # Re-validate final best_routes before returning to UI
            final_check = validate_route_combination(best_routes, entity)
            final_routes = final_check[:valid] ? final_check[:routes] : []
            final_rev = final_check[:valid] ? final_check[:revenue] : 0
            final_sub = final_check[:valid] ? final_check[:subsidy] : 0

            # Only cache optimal signature when search finished naturally without timeout/error
            if !is_timeout && err_msg.nil? && state_sig
              DashboardRouteController.record_optimal_signature(@game, entity, state_sig)
            end

            on_complete&.call(
              routes: final_routes,
              revenue: final_rev,
              subsidy: final_sub,
              timed_out: is_timeout,
              reused: false,
              error: err_msg
            )
          end

          # Expose validated baseline immediately if we have one (never wipe routes!)
          if best_routes.any?
            on_progress&.call(routes: best_routes, revenue: best_rev, subsidy: best_sub)
          end

          DashboardRouteController.state[:active_run_id] = run_id

          start_search = lambda do
            DashboardRouteController.state[:start_timer_id] = nil
            next if stale_run.call || finished

            # Install 10-second hard watchdog timer.
            # Note: cannot preempt synchronous Phase A (path walk) while main thread is busy,
            # but guarantees recovery as soon as control returns to the event loop and
            # interrupts Phase B (async combination search) within ~30ms via router.running = false.
            wd_cb = lambda do
              next if finished || DashboardRouteController.state[:active_run_id] != run_id

              timed_out = true
              finalize.call(is_timeout: true)
            end
            if RUBY_ENGINE == 'opal'
              %x{
                if (typeof window !== 'undefined' && typeof setTimeout !== 'undefined') {
                  if (window._dash_route_watchdog_timer) {
                    clearTimeout(window._dash_route_watchdog_timer);
                  }
                  window._dash_route_watchdog_timer = setTimeout(function() {
                    window._dash_route_watchdog_timer = null;
                    (#{wd_cb}).$call();
                  }, #{safe_budget_ms});
                }
              }
            end

            begin
              flash_cb = lambda do |msg|
                msg_s = msg.to_s
                if msg_s.include?('PATH TIMEOUT') || msg_s.include?('ROUTE_TIMEOUT') || msg_s.include?('failed to complete')
                  timed_out = true
                end
              end

              router = Engine::AutoRouter.new(@game, flash_cb)
              DashboardRouteController.state[:active_router] = router

              router.compute(
                entity,
                routes: [],
                path_timeout: safe_path_s,
                route_timeout: safe_route_s,
                callback: lambda do |computed_routes|
                  if stale_run.call
                    begin
                      router.running = false if router.respond_to?(:running=)
                    rescue StandardError
                    end
                    next
                  end
                  next if finished

                  cand_check = validate_route_combination(computed_routes, entity)
                  if cand_check[:valid] && cand_check[:routes].any?
                    cand_score = route_combination_score(cand_check[:revenue], cand_check[:subsidy])
                    if cand_score > best_score || (best_routes.empty? && cand_score >= 0)
                      best_routes = cand_check[:routes].map { |r| r.respond_to?(:clone) ? r.clone : r }
                      best_rev = cand_check[:revenue]
                      best_sub = cand_check[:subsidy]
                      best_score = cand_score
                      on_progress&.call(routes: best_routes, revenue: best_rev, subsidy: best_sub)
                    end
                  end

                  # Only finalize when upstream AutoRouter actually finished (router.running == false).
                  # Intermediate 30ms progress callbacks arrive while router.running == true!
                  unless router.running
                    finalize.call(is_timeout: timed_out)
                  end
                end
              )
            rescue StandardError => e
              finalize.call(is_timeout: timed_out, err_msg: e.message.to_s)
            end
          end

          # Defer 30ms in browser so the computing UI state renders before synchronous Phase A starts
          if RUBY_ENGINE == 'opal'
            scheduled = %x{
              (typeof window !== 'undefined' && typeof setTimeout !== 'undefined')
                ? (window._dash_route_start_timer = setTimeout(function() {
                    window._dash_route_start_timer = null;
                    (#{start_search}).$call();
                  }, 30), true)
                : false
            }
            start_search.call unless scheduled
          else
            start_search.call
          end
        end
      end
    end
  end
end
