# frozen_string_literal: true

# backtick_javascript: true

# rubocop:disable Layout/LineLength

require 'native'
require 'lib/storage'
require 'lib/settings'
require 'view/game/actionable'
require 'view/game/abilities'
require 'view/game/buy_companies'
require 'view/game/dashboard/results_overlay'
require 'view/game/dashboard/dashboard_game_status'
require 'view/game/dashboard/dashboard_card_animation'
require 'view/game/dashboard/dashboard_loan_animation'
require 'view/game/history_and_undo'
require 'view/game/dashboard/railcard_helper'
require 'view/game/round/operating'
require 'view/game/dashboard/actions_monitor_overlay'
require 'view/game/dashboard/manual_route_overlay'
require 'view/game/dashboard/dashboard_route_controller'

class String
  def player?
    false
  end
end

module Engine
  class Minor
    def player?
      false
    end
  end

  class Hex
    def to_s
      if respond_to?(:name) && name
        name.to_s
      else
        (respond_to?(:id) && id ? id.to_s : super)
      end
    end
  end
end

module View
  module Game
    module Dashboard
      ManualRouteOverlay = ::View::Game::Dashboard::ManualRouteOverlay

      class DashboardActionWindow < Snabberb::Component
        include Actionable
        include Lib::Settings
        include View::Game::Dashboard::RailcardHelper
        include View::Game::Dashboard::DashboardRouteController

        FONT_MONEY = '"Courier New", Courier, monospace'
        COLOR_MONEY = '#4c1d95'

        needs :game, store: true
        needs :on_close, default: nil
        needs :game_data, store: true, default: nil
        needs :user, default: nil, store: true
        needs :routes, store: true, default: []
        needs :selected_route, store: true, default: nil
        needs :last_routed_action_id, store: true, default: nil
        needs :last_entity, store: true, default: nil
        needs :cmd_router_running, store: true, default: false
        needs :cmd_route_game_instance, store: true, default: nil
        needs :cmd_router_generation, store: true, default: 0
        needs :cmd_route_timeout_state, store: true, default: nil
        needs :show_manual_routes, store: true, default: false
        needs :show_move_history, store: true, default: false
        needs :show_history_overlay, store: true, default: false
        needs :selected_company, store: true, default: nil
        needs :selected_company, store: true, default: nil
        needs :selected_corporation, store: true, default: nil

        # ==========================================
        # HUD WINDOW LOGIC
        # ==========================================

        def start_drag(e)
          %x{
            var ev = #{e} || window.event;
            if (!ev) return;

            var target = ev.target || ev.srcElement;
            if (target) {
              var tag = (target.tagName || '').toUpperCase();
              if (tag === 'BUTTON' || tag === 'INPUT' || (target.closest && target.closest('button'))) {
                return;
              }
            }

            var header = ev.currentTarget;
            var hud = document.getElementById('action_floating_window') || (header && header.parentElement);
            if (!hud) return;

            if (ev.preventDefault) ev.preventDefault();
            header.style.cursor = 'grabbing';

            var rect = hud.getBoundingClientRect();
            var shiftX = ev.clientX - rect.left;
            var shiftY = ev.clientY - rect.top;

            hud.style.position = 'fixed';
            hud.style.left = rect.left + 'px';
            hud.style.top = rect.top + 'px';
            hud.style.margin = '0';
            hud.style.transform = 'none';

            function onMouseMove(moveEv) {
              var mEv = moveEv || window.event;
              if (mEv.preventDefault) mEv.preventDefault();

              var newLeft = mEv.clientX - shiftX;
              var newTop = mEv.clientY - shiftY;
              var maxLeft = window.innerWidth - 80;
              var maxTop = window.innerHeight - 30;

              if (newLeft < 10) newLeft = 10;
              if (newLeft > maxLeft) newLeft = maxLeft;
              if (newTop < 0) newTop = 0;
              if (newTop > maxTop) newTop = maxTop;

              hud.style.left = newLeft + 'px';
              hud.style.top = newTop + 'px';
            }

            function onMouseUp() {
              document.removeEventListener('mousemove', onMouseMove, true);
              document.removeEventListener('mouseup', onMouseUp, true);
              window.removeEventListener('mousemove', onMouseMove, true);
              window.removeEventListener('mouseup', onMouseUp, true);

              header.style.cursor = 'grab';

              try {
                localStorage.setItem(
                  'action_window_pos',
                  JSON.stringify({
                    left: hud.style.left,
                    top: hud.style.top
                  })
                );
              } catch (err) {}
            }

            document.addEventListener('mousemove', onMouseMove, true);
            document.addEventListener('mouseup', onMouseUp, true);
            window.addEventListener('mousemove', onMouseMove, true);
            window.addEventListener('mouseup', onMouseUp, true);
          }
        end

        def start_resize(e)
          %x{
            var ev = #{e} || window.event;
            if (!ev) return;
            if (ev.native) ev = ev.native;

            if (ev.preventDefault) ev.preventDefault();
            if (ev.stopPropagation) ev.stopPropagation();

            var hud = document.getElementById('action_floating_window');
            if (!hud) return;

            var point = ev.touches && ev.touches.length ? ev.touches[0] : ev;
            var rect = hud.getBoundingClientRect();
            var startX = point.clientX;
            var startY = point.clientY;
            var startW = rect.width;
            var startH = rect.height;

            document.body.style.userSelect = 'none';
            document.body.style.cursor = 'nwse-resize';

            function onMove(moveEv) {
              var movePoint = moveEv.touches && moveEv.touches.length ? moveEv.touches[0] : moveEv;
              if (!movePoint) return;
              if (moveEv.preventDefault) moveEv.preventDefault();

              var maxW = Math.max(300, window.innerWidth - rect.left - 10);
              var maxH = Math.max(160, window.innerHeight - rect.top - 10);
              var newW = Math.max(300, Math.min(maxW, startW + (movePoint.clientX - startX)));
              var newH = Math.max(160, Math.min(maxH, startH + (movePoint.clientY - startY)));

              hud.style.width = newW + 'px';
              hud.style.height = newH + 'px';
              hud.style.maxWidth = 'none';
              hud.style.maxHeight = 'none';
            }

            function onUp() {
              document.removeEventListener('mousemove', onMove, true);
              document.removeEventListener('mouseup', onUp, true);
              document.removeEventListener('touchmove', onMove, true);
              document.removeEventListener('touchend', onUp, true);
              document.removeEventListener('touchcancel', onUp, true);

              document.body.style.userSelect = '';
              document.body.style.cursor = '';

              try {
                localStorage.setItem(
                  'action_window_size',
                  JSON.stringify({
                    width: hud.style.width,
                    height: hud.style.height
                  })
                );
              } catch (err) {}
            }

            document.addEventListener('mousemove', onMove, true);
            document.addEventListener('mouseup', onUp, true);
            document.addEventListener('touchmove', onMove, { capture: true, passive: false });
            document.addEventListener('touchend', onUp, true);
            document.addEventListener('touchcancel', onUp, true);
          }
        end
        # ==========================================
        # COMMAND COLUMN ACTION LOGIC
        # ==========================================

        # --- START FIX ---
        def raw_step_entity
          @game.round.active_step&.current_entity ||
            (@game.round.respond_to?(:current_entity) ? @game.round.current_entity : nil) ||
            @game.current_entity
        rescue NotImplementedError, StandardError
          nil
        end

        def current_entity
          step = @game.round&.active_step
          entity = raw_step_entity
          return nil unless entity
          return entity unless step &&
                               entity.respond_to?(:corporation?) &&
                               entity.corporation? &&
                               entity.respond_to?(:owner) &&
                               entity.owner

          forced_train_purchase = begin
            step.respond_to?(:must_buy_train?) && step.must_buy_train?(entity)
          rescue StandardError
            false
          end
          return entity unless forced_train_purchase

          owner = entity.owner
          owner_actions = begin
            Array(@game.round.actions_for(owner)).map(&:to_s)
          rescue StandardError
            []
          end
          return entity unless owner_actions.include?('sell_shares') && owner.respond_to?(:shares_of)

          has_legal_owner_sale = Array(@game.corporations).any? do |corporation|
            owns_shares = begin
              owner.shares_of(corporation).any?
            rescue StandardError
              false
            end
            next false unless owns_shares

            bundles = begin
              if step.respond_to?(:sellable_bundles)
                Array(step.sellable_bundles(owner, corporation))
              elsif @game.respond_to?(:bundles_for_corporation)
                Array(@game.bundles_for_corporation(owner, corporation))
              else
                []
              end
            rescue StandardError
              []
            end

            bundles.any? do |bundle|
              !step.respond_to?(:can_sell?) || step.can_sell?(owner, bundle)
            rescue StandardError
              false
            end
          end

          has_legal_owner_sale ? owner : entity
        rescue NotImplementedError, StandardError
          raw_step_entity
        end

        def emergency_train_sale_context?(step, entity)
          return false unless step && entity && entity.respond_to?(:player?) && entity.player?

          corp = raw_step_entity
          return false unless corp &&
                              corp.respond_to?(:corporation?) &&
                              corp.corporation? &&
                              corp.respond_to?(:owner) &&
                              corp.owner == entity

          must_buy = step.respond_to?(:must_buy_train?) && step.must_buy_train?(corp)
          return false unless must_buy

          Array(@game.round.actions_for(entity)).map(&:to_s).include?('sell_shares')
        rescue StandardError
          false
        end

        def emergency_train_shortfall(step, entity)
          return 0 unless emergency_train_sale_context?(step, entity)

          corp = raw_step_entity
          trains = step.respond_to?(:buyable_trains) ? Array(step.buyable_trains(corp)) : []
          cheapest = trains.filter_map { |t| t.price.to_i if t.respond_to?(:price) && t.price.to_i.positive? }.min
          if cheapest.nil? && @game.respond_to?(:depot) && @game.depot.respond_to?(:min_depot_price)
            cheapest = @game.depot.min_depot_price.to_i
          end
          return 0 unless cheapest.to_i.positive?

          corp_cash = corp.respond_to?(:cash) ? corp.cash.to_i : 0
          player_cash = entity.respond_to?(:cash) ? entity.cash.to_i : 0
          [cheapest.to_i - corp_cash - player_cash, 0].max
        rescue StandardError
          0
        end

        def render_player_sell_shares(step, entity, label_override: nil)
          player = if entity.respond_to?(:player?) && entity.player?
                     entity
                   else
                     active_player
                   end
          return nil unless player && step && player.respond_to?(:shares_of)

          corporations = Array(@game.corporations).select do |corp|
            player.shares_of(corp).any?
          rescue StandardError
            false
          end
          return nil if corporations.empty?

          sell_items = []
          corporations.each do |corp|
            bundles = []
            if step.respond_to?(:sellable_bundles)
              begin; bundles.concat(Array(step.sellable_bundles(player, corp))); rescue StandardError; end
            end
            if bundles.empty? && step.respond_to?(:bundles_for_corporation)
              begin; bundles.concat(Array(step.bundles_for_corporation(player, corp))); rescue StandardError; end
            end
            if bundles.empty? && @game.respond_to?(:bundles_for_corporation)
              begin; bundles.concat(Array(@game.bundles_for_corporation(player, corp))); rescue StandardError; end
            end
            if bundles.empty? && @game.respond_to?(:sellable_bundles)
              begin; bundles.concat(Array(@game.sellable_bundles(player, corp))); rescue StandardError; end
            end

            bundles.compact.uniq.each do |raw_bundle|
              bundle = raw_bundle.respond_to?(:to_bundle) && !raw_bundle.respond_to?(:num_shares) ? raw_bundle.to_bundle : raw_bundle
              if step.respond_to?(:can_sell?)
                can_sell = begin; step.can_sell?(player, bundle); rescue StandardError; false; end
                next unless can_sell
              end

              shares = bundle.respond_to?(:shares) ? Array(bundle.shares).flatten.compact : Array(bundle).flatten.compact
              next if shares.empty?

              pct = bundle.respond_to?(:percent) && bundle.percent ? bundle.percent : (shares.size * 10)
              price = bundle.respond_to?(:price) ? bundle.price.to_i : 0

              click_handler = lambda do
                kwargs = { shares: shares }
                kwargs[:percent] = bundle.percent if bundle.respond_to?(:percent) && bundle.percent
                kwargs[:share_price] = bundle.share_price if bundle.respond_to?(:share_price) && bundle.share_price
                process_action(Engine::Action::SellShares.new(player, **kwargs))
              end

              card = render_railcard(
                "#{corp.name} #{pct}%",
                %w[game-card action-sell clickable],
                click_handler,
                nil,
                nil,
                "cmd_emergency_sell_#{corp.id}_#{pct}",
                nil,
                entity: corp
              )

              sell_items << h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0 0.2rem' } }, [
                card,
                h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontWeight: 'bold', fontSize: '0.85rem', whiteSpace: 'nowrap' } }, @game.format_currency(price)),
              ])
            end
          end

          return nil if sell_items.empty?

          shortfall = emergency_train_shortfall(step, player)
          row_title = label_override || (shortfall.positive? ? "Raise #{@game.format_currency(shortfall)}:" : 'Sell Shares:')
          render_action_row(row_title, sell_items)
        end
        # --- END FIX ---

        def active_routes
          @routes.select { |r| r.chains.any? }
        end

        def actions_for(entity)
          return [] unless entity

          actions = []
          if @game.round.respond_to?(:actions_for)
            begin
              actions.concat(Array(@game.round.actions_for(entity)))
            rescue NotImplementedError, StandardError
            end
          end

          step = active_step_for(entity) || (@game.round.respond_to?(:active_step) ? @game.round.active_step : nil)
          if step.respond_to?(:actions)
            begin
              actions.concat(Array(step.actions(entity)))
            rescue NotImplementedError, StandardError
            end
          end

          actions.compact.map(&:to_s).uniq
        rescue NotImplementedError, StandardError
          []
        end

        def active_step_for(entity)
          return nil unless @game.round.respond_to?(:active_step)

          begin
            @game.round.active_step(entity)
          rescue ArgumentError
            @game.round.active_step
          rescue NotImplementedError, StandardError
            nil
          end
        end

        def my_turn?
          is_hotseat = @game_data && (@game_data[:mode] == :hotseat || @game_data['mode'] == 'hotseat')
          return true if is_hotseat

          user_id = @user&.dig('id') || @user&.dig(:id)
          user_name = @user&.dig('name') || @user&.dig(:name)
          return false unless user_id || user_name

          if @game.respond_to?(:active_players_id) && @game.active_players_id&.any?
            active_ids = @game.active_players_id.map(&:to_s)
            return true if user_id && active_ids.include?(user_id.to_s)
            return true if user_name && active_ids.include?(user_name.to_s)
          end

          p = active_player
          if p
            p_name = (p.respond_to?(:name) && p.name ? p.name.to_s : '')
            p_id = (p.respond_to?(:id) && p.id ? p.id.to_s : '')

            return true if user_name && !p_name.empty? && p_name.casecmp(user_name.to_s).zero?
            return true if user_id && !p_id.empty? && p_id == user_id.to_s

            players_list = @game_data && (@game_data['players'] || @game_data[:players])
            if players_list.is_a?(Array)
              my_rec = players_list.find { |h| (h['id'] || h[:id]).to_s == user_id.to_s }
              rec_name = my_rec&.dig('name') || my_rec&.dig(:name)
              return true if rec_name && !p_name.empty? && p_name.casecmp(rec_name.to_s).zero?
            end
          end

          false
        end

        ISSUE_SHARE_ACTIONS = %w[
          issue
          issue_shares
          reissue
          reissue_shares
          corporate_sell_shares
          sell_shares
        ].freeze

        REDEEM_SHARE_ACTIONS = %w[
          redeem
          redeem_shares
          corporate_buy_shares
          buy_shares
        ].freeze

        def resolve_issue_step_for(entity, fallback_step = nil)
          return nil unless entity

          if @game.round.respond_to?(:step_for)
            ISSUE_SHARE_ACTIONS.each do |act|
              found = begin
                @game.round.step_for(entity, act)
              rescue StandardError
                nil
              end
              return found if found
            end
          end

          entity_actions = actions_for(entity).compact.map(&:to_s)
          return nil if (entity_actions & ISSUE_SHARE_ACTIONS).empty?

          if fallback_step &&
             (!fallback_step.respond_to?(:active?) || fallback_step.active?) &&
             (fallback_step.respond_to?(:issuable_shares) || fallback_step.respond_to?(:issuable_bundles))
            return fallback_step
          end

          round_steps = @game.round.respond_to?(:steps) ? (@game.round.steps || []) : []
          round_steps.find do |s|
            (!s.respond_to?(:active?) || s.active?) &&
              (s.respond_to?(:issuable_shares) || s.respond_to?(:issuable_bundles))
          end || fallback_step
        end

        def resolve_redeem_step_for(entity, fallback_step = nil)
          return nil unless entity

          if @game.round.respond_to?(:step_for)
            REDEEM_SHARE_ACTIONS.each do |act|
              found = begin
                @game.round.step_for(entity, act)
              rescue StandardError
                nil
              end
              return found if found
            end
          end

          entity_actions = actions_for(entity).compact.map(&:to_s)
          return nil if (entity_actions & REDEEM_SHARE_ACTIONS).empty?

          if fallback_step &&
             (!fallback_step.respond_to?(:active?) || fallback_step.active?) &&
             (fallback_step.respond_to?(:redeemable_shares) ||
              fallback_step.respond_to?(:redeemable_bundles) ||
              fallback_step.respond_to?(:buyable_shares))
            return fallback_step
          end

          round_steps = @game.round.respond_to?(:steps) ? (@game.round.steps || []) : []
          round_steps.find do |s|
            (!s.respond_to?(:active?) || s.active?) &&
              (s.respond_to?(:redeemable_shares) || s.respond_to?(:redeemable_bundles))
          end || fallback_step
        end

        def fetch_issue_bundles_for(issue_step, entity)
          return [] unless issue_step && entity

          raw_bundles =
            if issue_step.respond_to?(:issuable_shares)
              begin
                issue_step.issuable_shares(entity) || []
              rescue ArgumentError
                issue_step.issuable_shares || []
              end
            elsif issue_step.respond_to?(:issuable_bundles)
              begin
                issue_step.issuable_bundles(entity) || []
              rescue ArgumentError
                issue_step.issuable_bundles || []
              end
            elsif @game.respond_to?(:issuable_shares)
              @game.issuable_shares(entity) || []
            else
              []
            end

          raw_bundles.compact.map do |raw|
            if defined?(Engine::ShareBundle) && raw.is_a?(Engine::ShareBundle)
              raw
            elsif raw.respond_to?(:to_bundle)
              raw.to_bundle
            else
              Engine::ShareBundle.new(Array(raw))
            end
          end.uniq do |b|
            corp_id = b.respond_to?(:corporation) && b.corporation.respond_to?(:id) ? b.corporation.id : nil
            [corp_id, b.respond_to?(:percent) ? b.percent : b.shares.size, b.respond_to?(:price) ? b.price : 0]
          end
        rescue StandardError
          []
        end

        def corporate_action_entities
          step = @game.round.active_step
          return [] unless step

          target = current_entity
          target = step.current_entity if !corporation_or_minor?(target) && step.respond_to?(:current_entity)
          return [] unless corporation_or_minor?(target)

          candidate = target
          candidate_step = active_step_for(candidate) || step
          candidate_actions = actions_for(candidate).compact.map(&:to_s).uniq

          issue_step = resolve_issue_step_for(candidate, candidate_step)
          redeem_step = resolve_redeem_step_for(candidate, candidate_step)

          issuable = issue_step ? fetch_issue_bundles_for(issue_step, candidate) : []

          redeemable = begin
            res = []
            if redeem_step
              if redeem_step.respond_to?(:redeemable_shares)
                res = begin; redeem_step.redeemable_shares(candidate) || []; rescue ArgumentError; redeem_step.redeemable_shares || []; end
              elsif redeem_step.respond_to?(:redeemable_bundles)
                res = begin; redeem_step.redeemable_bundles(candidate) || []; rescue ArgumentError; redeem_step.redeemable_bundles || []; end
              elsif @game.respond_to?(:redeemable_shares)
                res = @game.redeemable_shares(candidate) || []
              end
            end
            res
          rescue StandardError
            []
          end

          can_issue = (candidate_actions & ISSUE_SHARE_ACTIONS).any? && issuable.compact.any?
          can_redeem = (candidate_actions & REDEEM_SHARE_ACTIONS).any? && redeemable.compact.any?

          can_issue || can_redeem ? [[candidate, candidate_actions]] : []
        end

        def active_player
          entity = current_entity
          return nil unless entity

          if entity.respond_to?(:player?) && entity.player?
            entity
          elsif entity.respond_to?(:player) && entity.player
            entity.player
          elsif entity.respond_to?(:owner) && entity.owner.respond_to?(:player?) && entity.owner.player?
            entity.owner
          end
        end

        def company?(entity)
          return false unless entity

          entity.is_a?(Engine::Company) ||
            (entity.respond_to?(:company?) && entity.company?) ||
            (!entity.respond_to?(:corporation?) && !entity.respond_to?(:minor?) && (entity.respond_to?(:value) || entity.respond_to?(:desc)))
        end

        def corporation_or_minor?(entity)
          return false unless entity

          (entity.respond_to?(:corporation?) && entity.corporation?) ||
            (entity.respond_to?(:minor?) && entity.minor?) ||
            (defined?(Engine::Corporation) && entity.is_a?(Engine::Corporation)) ||
            (defined?(Engine::Minor) && entity.is_a?(Engine::Minor))
        end

        def step_description(step)
          return nil unless step.respond_to?(:description)

          step.description
        rescue NotImplementedError, ScriptError, StandardError
          nil
        end

        def home_token_step?(step, actions)
          actions.include?('place_token') && (
            step&.class&.name =~ /HomeToken|Home/i ||
            step_description(step) =~ /Home/i ||
            (step.respond_to?(:home_token?) && (begin; step.home_token?; rescue ScriptError, StandardError; false; end))
          )
        end

        def render_action_row(label, children)
          is_arr = `Array.isArray(#{children})`
          items = (is_arr ? children : [children]).compact
          return nil if items.empty?

          h(:div, {
              style: {
                display: 'grid',
                gridTemplateColumns: '7.5rem minmax(0, 1fr)',
                alignItems: 'start',
                columnGap: '0.75rem',
                width: '100%',
                maxWidth: '100%',
                margin: '0',
                padding: '0.35rem 0',
                boxSizing: 'border-box',
              },
            }, [
            h(:span, {
                style: {
                  fontSize: '0.88rem',
                  fontWeight: '650',
                  color: '#334155',
                  textAlign: 'left',
                  paddingTop: '0.28rem',
                  lineHeight: '1.25',
                },
              }, label),
            h(:div, {
                style: {
                  display: 'flex',
                  flexDirection: 'row',
                  flexWrap: 'wrap',
                  alignItems: 'center',
                  gap: '0.45rem',
                  minWidth: '0',
                  maxWidth: '100%',
                },
              }, items),
          ])
        end

        def render_generic_choice(step, entity)
          return nil unless step && entity

          prompt = if step.respond_to?(:choice_name) && step.choice_name
                     step.choice_name
                   elsif (desc = step_description(step))
                     desc
                   else
                     'Choice:'
                   end

          raw_choices = begin
            if step.respond_to?(:choices_for)
              begin
                step.choices_for(entity)
              rescue ArgumentError
                step.choices_for
              end
            elsif step.respond_to?(:choices)
              begin
                step.choices(entity)
              rescue ArgumentError
                step.choices
              end
            end
          rescue StandardError
            nil
          end

          return nil unless raw_choices && !raw_choices.empty?

          label = prompt.to_s.strip
          if step.class.name.to_s.include?('G1835::Step::MinorExchange')
            exchange_name = entity.respond_to?(:name) ? entity.name : entity.id
            label = "#{exchange_name}: #{label}"
          end
          label = "#{label}:" unless label.end_with?(':', '?')

          button_style = {
            padding: '0 12px',
            height: '1.85rem',
            fontSize: '0.85rem',
            fontWeight: 'bold',
            backgroundColor: '#2563eb',
            color: '#ffffff',
            border: '1px solid #1d4ed8',
            borderRadius: '4px',
            cursor: 'pointer',
            boxShadow: '0 1px 2px rgba(0,0,0,0.05)',
            display: 'inline-flex',
            alignItems: 'center',
            justifyContent: 'center',
            lineHeight: '1',
          }

          buttons = case raw_choices
                    when Hash
                      raw_choices.map do |val, text|
                        btn_click = -> { process_action(Engine::Action::Choose.new(entity, choice: val)) }
                        h(:button, {
                            style: button_style,
                            on: { click: btn_click },
                          }, text.to_s)
                      end
                    when Array
                      raw_choices.map do |val|
                        btn_click = -> { process_action(Engine::Action::Choose.new(entity, choice: val)) }
                        h(:button, {
                            style: button_style,
                            on: { click: btn_click },
                          }, val.to_s)
                      end
                    else
                      []
                    end

          return nil if buttons.empty?

          render_action_row(label, buttons)
        end

        # Actions exposed by the engine that are not player-facing turn controls.
        # These must never trigger the native-view fallback warning.
        def background_action?(action)
          name = action.to_s
          %w[end_game log message].include?(name) || name.start_with?('program_')
        end

        def unhandled_actions(actions, handled = [])
          Array(actions)
            .compact
            .map(&:to_s)
            .uniq
            .reject { |action| background_action?(action) }
            .reject { |action| handled.include?(action) }
        end

        # A normal Stock Round turn is status-first. This row deliberately
        # contains neutral text rather than controls.
        def render_possibility_reminder(title, labels, hint: nil)
          labels = Array(labels).compact.uniq
          return nil if labels.empty?

          items = labels.map do |label|
            h(:div, {
                style: {
                  display: 'flex',
                  alignItems: 'baseline',
                  gap: '0.45rem',
                  minHeight: '1.25rem',
                  color: '#475569',
                  fontSize: '0.84rem',
                  fontWeight: '600',
                  lineHeight: '1.25',
                },
              }, [
                h(:span, { style: { color: '#94a3b8', fontWeight: '700', flexShrink: '0' } }, '•'),
                h(:span, label),
              ])
          end

          h(:div, {
              attrs: { title: hint },
              style: {
                width: '100%',
                padding: '0.5rem 0.7rem 0.55rem',
                boxSizing: 'border-box',
                backgroundColor: '#f8fafc',
                border: '1px solid #e2e8f0',
                borderRadius: '5px',
              },
            }, [
              h(:div, {
                  style: {
                    marginBottom: '0.3rem',
                    color: '#64748b',
                    fontSize: '0.78rem',
                    fontWeight: '700',
                    letterSpacing: '0.02em',
                  },
                }, title),
              h(:div, {
                  style: {
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'flex-start',
                    gap: '0.08rem',
                    paddingLeft: '0.1rem',
                  },
                }, items),
            ])
        end

        def render_stock_possibility_reminder(actions)
          all_actions = Array(actions).compact.map(&:to_s)
          player = active_player
          owned_corporations = (@game.respond_to?(:corporations) ? @game.corporations : []).select do |corporation|
            corporation.respond_to?(:owner) && player && corporation.owner == player
          end
          owned_corporations.each do |corporation|
            all_actions.concat(actions_for(corporation).compact.map(&:to_s))
          end
          all_actions.uniq!

          labels = []
          labels << 'Sell shares' if all_actions.include?('sell_shares')
          labels << 'Buy shares' if all_actions.include?('buy_shares')
          labels << 'Par a corporation' if all_actions.include?('par')
          labels << 'Sell short' if (all_actions & %w[short short_shares]).any?
          labels << 'Open / raise a bid' if all_actions.include?('bid')
          labels << 'Issue shares' if (all_actions & %w[issue issue_shares reissue reissue_shares corporate_sell_shares]).any?
          labels << 'Redeem shares' if (all_actions & %w[redeem redeem_shares corporate_buy_shares]).any?
          labels << 'Take a loan' if all_actions.include?('take_loan')
          labels << 'Repay a loan' if all_actions.include?('payoff_loan')

          render_possibility_reminder(
            'Stock Actions',
            labels,
            hint: 'Use the highlighted objects in the Status Table.'
          )
        end

        def render_operating_possibility_reminder(actions, step, entity)
          all_actions = Array(actions).compact.map(&:to_s).uniq
          labels = []

          labels << 'Lay a tile' if all_actions.include?('lay_tile')
          if all_actions.include?('place_token')
            labels << (home_token_step?(step, all_actions) ? 'Place home token' : 'Place a token')
          end
          labels << 'Buy tokens' if all_actions.include?('buy_token')
          labels << 'Run routes' if all_actions.include?('run_routes')
          labels << 'Choose dividend' if (all_actions & %w[dividend payout withhold half split]).any?
          labels << 'Issue shares' if (all_actions & %w[issue issue_shares reissue reissue_shares corporate_sell_shares]).any?
          labels << 'Redeem shares' if (all_actions & %w[redeem redeem_shares corporate_buy_shares]).any?
          labels << 'Buy a train' if all_actions.include?('buy_train')
          labels << 'Discard a train' if all_actions.include?('discard_train')
          labels << 'Buy a private' if all_actions.include?('buy_company')
          labels << 'Take a loan' if all_actions.include?('take_loan')
          labels << 'Repay a loan' if all_actions.include?('payoff_loan')
          labels << 'Use an ability' if entity && (@game.companies || []).any? do |company|
            next false if company.respond_to?(:closed?) && company.closed?

            owned = company.owner == entity || (entity.respond_to?(:owner) && company.owner == entity.owner)
            next false unless owned

            company_actions = actions_for(company)
            !company_actions.empty?
          end

          render_possibility_reminder(
            'Operating Actions',
            labels,
            hint: 'A reminder of the legal action types; use the map and highlighted game objects wherever possible.'
          )
        end

        def render_zone3_abilities(entity)
          return nil unless entity

          active_ability_companies = (@game.companies || []).select do |c|
            next false if c.respond_to?(:closed?) && c.closed?

            is_owner = c.owner == entity || (entity.respond_to?(:owner) && c.owner && c.owner == entity.owner)
            next false unless is_owner

            c_actions = begin
              @game.round.actions_for(c)
            rescue StandardError
              []
            end || []

            next false if c_actions.empty?
            next false if @game.respond_to?(:entity_can_use_company?) && !@game.entity_can_use_company?(entity, c)

            true
          end

          return nil if active_ability_companies.empty?

          ability_boxes = active_ability_companies.map do |c|
            card_text = (c.sym || c.name).to_s
            is_selected = (@selected_company == c)
            click_handler = lambda {
              if @selected_company == c
                (store(:selected_company, nil)
                 `window.clearMapHexHighlights && window.clearMapHexHighlights()`
                 next)
              end
              c_actions = begin
                @game.round.actions_for(c)
              rescue StandardError
                []
              end || []

              # Direct one-click execution only when the company has a single unambiguous action
              if c_actions == ['sell_company']
                process_action(Engine::Action::SellCompany.new(entity, company: c, price: c.value))
                next
              end

              if c_actions == ['purchase_train']
                process_action(Engine::Action::PurchaseTrain.new(c))
                next
              end

              if c_actions == ['manual_close_company']
                process_action(Engine::Action::ManualCloseCompany.new(c))
                next
              end

              store(:selected_company, c)
            }

            c_hexes = resolve_target_hexes(c)
            card_classes = %w[game-card action-buy clickable]
            card_classes << 'active' if is_selected
            wrap_node = render_railcard(
              card_text,
              card_classes,
              click_handler,
              build_company_tooltip(c),
              nil,
              "cmd_company_#{c.id}",
              %w[cmd-company-wrapper status-company-wrapper]
            )
            if c_hexes.any?
              c_hex_names = c_hexes.map do |h|
                if h.respond_to?(:name) && h.name
                  h.name.to_s
                else
                  (h.respond_to?(:id) && h.id ? h.id.to_s : h.to_s)
                end
              end
              h(:div, {
                  style: { display: 'inline-block' },
                  on: {
                    mouseenter: lambda {
                      `window.highlightMapHexes && window.highlightMapHexes(#{c_hex_names})`
                      nil
                    },
                    mouseleave: lambda {
                      `window.clearMapHexHighlights && window.clearMapHexHighlights()` unless @selected_company == c
                      nil
                    },
                  },
                }, [wrap_node])
            else
              wrap_node
            end
          end

          rows = [
            h(:div, {
                style: {
                  width: '100%',
                  display: 'flex',
                  flexDirection: 'row',
                  alignItems: 'center',
                  justifyContent: 'flex-start',
                  gap: '0.4rem',
                },
              }, [
              h(:span, { style: { fontSize: '0.92rem', fontWeight: 'bold', color: '#333', flexShrink: '0' } }, 'Abilities:'),
              h(:div, { style: { display: 'flex', flexDirection: 'row', alignItems: 'center', gap: '0.4rem', flexWrap: 'wrap' } }, ability_boxes),
            ]),
          ]

          if @selected_company && active_ability_companies.include?(@selected_company)
            detail_node = render_selected_company_ability_controls(@selected_company, entity)
            rows << detail_node if detail_node
          end

          return rows.first if rows.size == 1

          h(:div, { style: { width: '100%', display: 'flex', flexDirection: 'column', gap: '0.35rem' } }, rows)
        end

        def render_selected_company_ability_controls(company, entity)
          c_actions = begin
            @game.round.actions_for(company)
          rescue StandardError
            []
          end || []
          return nil if c_actions.empty?

          btn_style = {
            padding: '0.25rem 0.6rem',
            fontSize: '0.82rem',
            fontWeight: 'bold',
            backgroundColor: '#2563eb',
            color: '#ffffff',
            border: 'none',
            borderRadius: '4px',
            cursor: 'pointer',
          }

          action_nodes = []

          if c_actions.include?('choose_ability')
            c_step = @game.round.respond_to?(:step_for) ? @game.round.step_for(company, 'choose_ability') : @game.round.active_step(company)
            choices = begin
              c_step.respond_to?(:choices_ability) ? (c_step.choices_ability(company) || {}) : {}
            rescue StandardError
              {}
            end
            choice_buttons = choices.map do |choice, label|
              text = (label || choice).to_s
              h(:button, {
                  style: btn_style,
                  on: { click: -> { process_action(Engine::Action::ChooseAbility.new(company, choice: choice)) } },
                }, text)
            end
            action_nodes << render_action_row("#{company.sym} Choice:", choice_buttons) if choice_buttons.any?
          end

          if c_actions.include?('assign') && @game.respond_to?(:abilities) && @game.abilities(company, :assign_corporation)
            a_step = @game.round.respond_to?(:step_for) ? @game.round.step_for(company, 'assign') : @game.round.active_step(company)
            corps = begin
              a_step.respond_to?(:assignable_corporations) ? Array(a_step.assignable_corporations(company)) : []
            rescue StandardError
              []
            end
            if corps.any?
              corp_buttons = corps.map do |corp|
                h(:button, {
                    style: btn_style,
                    on: { click: -> { process_action(Engine::Action::Assign.new(company, target: corp)) } },
                  }, "Assign to #{corp.name}")
              end
              action_nodes << render_action_row("#{company.sym} Assign:", corp_buttons)
            end
          end

          if c_actions.include?('buy_shares') && @game.respond_to?(:abilities) && (ability = @game.abilities(company, :exchange))
            ex_step = @game.round.respond_to?(:step_for) ? @game.round.step_for(company, 'buy_shares') : @game.round.active_step(company)
            exchange_buttons = []
            if ex_step.respond_to?(:can_gain?) && @game.respond_to?(:exchange_corporations)
              @game.exchange_corporations(ability).each do |corp|
                candidates = []
                if ability.from.include?(:ipo)
                  ipo_share = corp.shares.find { |s| !s.president }
                  candidates << [ipo_share, 'IPO'] if ipo_share && ex_step.can_gain?(company.owner, ipo_share, exchange: true)
                end
                if ability.from.include?(:market)
                  pool_share = @game.share_pool.shares_by_corporation[corp]&.first
                  candidates << [pool_share, 'Market'] if pool_share && ex_step.can_gain?(company.owner, pool_share, exchange: true)
                end
                if ability.from.include?(:reserved)
                  reserved = corp.reserved_shares&.first
                  candidates << [reserved, 'Reserved'] if reserved && ex_step.can_gain?(company.owner, reserved, exchange: true)
                end

                candidates.each do |share, source_label|
                  exchange_buttons << h(:button, {
                                          style: btn_style,
                                          on: { click: -> { process_action(Engine::Action::BuyShares.new(company, shares: share)) } },
                                        }, "Exchange for #{corp.name} (#{source_label})")
                end
              end
            end
            action_nodes << render_action_row("#{company.sym} Exchange:", exchange_buttons) if exchange_buttons.any?
          end

          direct_buttons = []
          if c_actions.include?('purchase_train')
            ability = @game.respond_to?(:abilities) ? @game.abilities(company, :purchase_train) : nil
            train = @game.respond_to?(:depot) ? @game.depot.depot_trains.first : nil
            text = if train && ability&.free
                     "Acquire #{train.name} train"
                   elsif train
                     "Purchase #{train.name} (#{@game.format_currency(train.price)})"
                   else
                     'Purchase Train'
                   end
            direct_buttons << h(:button, {
                                  style: btn_style,
                                  on: { click: -> { process_action(Engine::Action::PurchaseTrain.new(company)) } },
                                }, text)
          end

          if c_actions.include?('sell_company')
            direct_buttons << h(:button, {
                                  style: btn_style.merge(backgroundColor: '#dc2626'),
                                  on: { click: -> { process_action(Engine::Action::SellCompany.new(entity, company: company, price: company.value)) } },
                                }, "Sell #{company.sym} (#{@game.format_currency(company.value)})")
          end

          if c_actions.include?('manual_close_company')
            direct_buttons << h(:button, {
                                  style: btn_style.merge(backgroundColor: '#dc2626'),
                                  on: { click: -> { process_action(Engine::Action::ManualCloseCompany.new(company)) } },
                                }, "Close #{company.sym}")
          end

          action_nodes << render_action_row("#{company.sym}:", direct_buttons) if direct_buttons.any?

          if c_actions.include?('buy_train') && !@game.round.active_step.respond_to?(:buyable_trains)
            bt_step = @game.round.respond_to?(:step_for) ? @game.round.step_for(company, 'buy_train') : nil
            if bt_step && bt_step.respond_to?(:buyable_trains) && company.owner
              train_node = render_buyable_trains(bt_step, company.owner)
              action_nodes << train_node if train_node
            elsif defined?(BuyTrains)
              action_nodes << h(BuyTrains, show_other_players: false, corporation: company.owner)
            end
          end

          return nil if action_nodes.empty?

          h(:div, {
              style: {
                width: '100%',
                padding: '0.35rem 0.5rem',
                backgroundColor: '#f8fafc',
                border: '1px solid #cbd5e1',
                borderRadius: '6px',
                display: 'flex',
                flexDirection: 'column',
                gap: '0.25rem',
                boxSizing: 'border-box',
              },
            }, action_nodes)
        end

        # --- START FIX ---
        def render_generic_fallback(step, entity, actions)
          return nil unless step && entity

          if actions.include?('choose') && (step.respond_to?(:choices) || step.respond_to?(:choices_for))
            choice_node = render_generic_choice(step, entity)
            return choice_node if choice_node
          end

          supported = %w[
            pass undo redo bankrupt lay_tile place_token hex_token buy_token
            remove_token remove_hex_token remove_border
            run_routes dividend payout withhold half split destination_connection
            buy_train sell_train discard_train swap_train borrow_train buy_power
            scrap_train surrender_train surrender
            issue issue_shares reissue reissue_shares redeem redeem_shares
            buy_shares sell_shares corporate_buy_shares corporate_sell_shares
            short short_shares
            take_loan payoff_loan payoff_debt payoff_player_debt payoff_player_debt_partial
            buy_company buy_companies sell_company acquire_company
            corporate_sell_company corporate_buy_company select_multiple_companies
            choose choose_ability assign special_buy convert switch_trains reassign_trains
            double_head_trains combined_trains merge view_merge_options buy_corporation
            par bid move_bid blind_bid offer respond purchase_train manual_close_company
          ]
          unhandled = unhandled_actions(actions, supported)
          return nil if unhandled.empty?

          step_desc = step_description(step) || step.class.name.to_s.split('::').last
          h(:div, { style: { width: '100%', padding: '0.5rem 0.75rem', marginBottom: '0.5rem', backgroundColor: '#fef3c7', border: '2px solid #f59e0b', borderRadius: '6px', color: '#92400e', fontSize: '0.85rem', fontWeight: 'bold', boxSizing: 'border-box' } },
            "⚠️ Unsupported Dashboard action: [#{unhandled.join(', ')}] (Step: #{step_desc})")
        end

        def render_merger_step(step, entity, actions)
          return nil unless entity && step

          components = []
          top_buttons = []

          if actions.include?('convert')
            top_buttons << h(:button, {
                               style: { padding: '0.3rem 0.6rem', fontSize: '0.9rem', fontWeight: 'bold', backgroundColor: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' },
                               on: { click: -> { process_action(Engine::Action::Convert.new(entity)) } },
                             }, 'Convert')
          end

          components << render_action_row('Action:', top_buttons) if top_buttons.any?

          if actions.include?('merge')
            targets = []
            if step.respond_to?(:mergeable_candidates)
              begin; targets.concat(Array(step.mergeable_candidates(entity))); rescue StandardError; end
            end
            if step.respond_to?(:mergeable)
              begin
                targets.concat(Array(step.mergeable(entity)))
              rescue ArgumentError
                begin; targets.concat(Array(step.mergeable)); rescue StandardError; end
              rescue StandardError
              end
            end
            if step.respond_to?(:mergeable_entities)
              begin
                targets.concat(Array(step.mergeable_entities(entity)))
              rescue ArgumentError
                begin; targets.concat(Array(step.mergeable_entities)); rescue StandardError; end
              rescue StandardError
              end
            end

            mergeables = targets.compact.uniq.reject { |target| target == entity }

            if mergeables.any?
              merge_boxes = mergeables.map do |target|
                click_handler = lambda do
                  is_minor = target.respond_to?(:minor?) && target.minor?
                  begin
                    kwargs = is_minor ? { minor: target } : { corporation: target }
                    process_action(Engine::Action::Merge.new(entity, **kwargs))
                  rescue StandardError
                    alt_kwargs = is_minor ? { corporation: target } : { minor: target }
                    process_action(Engine::Action::Merge.new(entity, **alt_kwargs))
                  end
                end

                render_major_railcard(
                  target,
                  click_handler,
                  %w[major-railcard action-buy clickable],
                  "cmd_merge_target_#{target.id}"
                )
              end
              label = step.respond_to?(:merge_name) ? "#{step.merge_name}:" : 'Merge with:'
              components << render_action_row(label, merge_boxes)
            else
              components << render_action_row('Merge with:', [
                h(:span, { style: { fontStyle: 'italic', color: '#64748b', fontSize: '0.85rem' } }, 'No eligible merge targets available'),
              ])
            end
          end

          if actions.include?('buy_shares') || actions.include?('corporate_buy_shares')
            buyable = if step.respond_to?(:buyable_shares)
                        step.buyable_shares(entity)
                      elsif step.respond_to?(:buyable_bundles)
                        step.buyable_bundles(entity)
                      elsif @game.respond_to?(:redeemable_shares)
                        @game.redeemable_shares(entity)
                      else
                        []
                      end

            if buyable.any? && @game.respond_to?(:corporation_available?)
              buyable = buyable.select do |raw_b|
                b = raw_b.respond_to?(:to_bundle) && !raw_b.respond_to?(:corporation) ? raw_b.to_bundle : raw_b
                c = b.respond_to?(:corporation) ? b.corporation : nil
                next true unless c
                next true if b.respond_to?(:owner) && b.owner != c

                @game.corporation_available?(c)
              end
            end

            if buyable.any?
              buy_boxes = buyable.map do |raw_bundle|
                bundle = raw_bundle.respond_to?(:to_bundle) && !raw_bundle.respond_to?(:num_shares) ? raw_bundle.to_bundle : raw_bundle
                num_shares = if bundle.respond_to?(:num_shares)
                               bundle.num_shares
                             else
                               (bundle.respond_to?(:shares) ? bundle.shares.size : 1)
                             end
                pct = bundle.respond_to?(:percent) ? bundle.percent : (num_shares * 10)
                price = if bundle.respond_to?(:price)
                          bundle.price
                        else
                          (bundle.respond_to?(:share_price) ? bundle.share_price.price * num_shares : 0)
                        end

                click_handler = lambda {
                  action_class = actions.include?('corporate_buy_shares') ? Engine::Action::CorporateBuyShares : Engine::Action::BuyShares
                  process_action(action_class.new(entity, bundle: bundle))
                }
                card = render_railcard("#{pct}%", %w[game-card action-buy clickable], click_handler)
                h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0 0.2rem' } }, [
                  card,
                  h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontWeight: 'bold', fontSize: '0.85rem', whiteSpace: 'nowrap' } }, @game.format_currency(price)),
                ])
              end
              components << render_action_row('Buy Treasury Share:', buy_boxes)
            end
          end

          return nil if components.compact.empty?

          h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.4rem', width: '100%' } }, components.compact)
        end

        def render_special_buy_step(step, entity, actions)
          return nil unless step && entity && actions.include?('special_buy')
          return nil unless step.respond_to?(:buyable_items)

          items = begin; Array(step.buyable_items(entity)); rescue StandardError; []; end
          return nil if items.empty?

          buttons = items.map do |item|
            desc = if step.respond_to?(:item_str)
                     step.item_str(item).to_s
                   else
                     (item.respond_to?(:description) ? item.description.to_s : item.to_s)
                   end
            cost = item.respond_to?(:cost) ? item.cost.to_i : 0
            label = cost.positive? ? "#{desc} (#{@game.format_currency(cost)})" : desc
            can_afford = cost <= 0 || (entity.respond_to?(:cash) ? entity.cash.to_i >= cost : true)

            h(:button, {
                attrs: { disabled: !can_afford },
                style: {
                  padding: '0 10px',
                  height: '1.85rem',
                  fontSize: '0.85rem',
                  fontWeight: 'bold',
                  backgroundColor: can_afford ? '#15803d' : '#e2e8f0',
                  color: can_afford ? '#ffffff' : '#94a3b8',
                  border: can_afford ? '1px solid #166534' : '1px solid #cbd5e1',
                  borderRadius: '4px',
                  cursor: can_afford ? 'pointer' : 'not-allowed',
                  display: 'inline-flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  whiteSpace: 'nowrap',
                },
                on: can_afford ? { click: -> { process_action(Engine::Action::SpecialBuy.new(entity, item: item)) } } : {},
              }, label)
          end

          render_action_row('Special Buy:', buttons)
        end

        def render_acquire_company_step(step, entity, actions)
          return nil unless entity && actions.include?('acquire_company')

          companies = []
          if step.respond_to?(:purchasable_companies)
            begin; companies.concat(Array(step.purchasable_companies(entity))); rescue StandardError; end
          end
          if companies.empty? && @game.respond_to?(:purchasable_companies)
            begin; companies.concat(Array(@game.purchasable_companies(entity))); rescue StandardError; end
          end
          companies = companies.compact.uniq
          return nil if companies.empty?

          boxes = companies.map do |company|
            card_text = (company.sym || company.name).to_s
            price = company.respond_to?(:value) ? company.value.to_i : 0
            click_handler = -> { process_action(Engine::Action::AcquireCompany.new(entity, company: company)) }

            card = render_railcard(
              card_text,
              %w[game-card action-buy clickable card-private],
              click_handler,
              build_company_tooltip(company),
              nil,
              "cmd_acquire_company_#{company.id}",
              %w[cmd-company-wrapper status-company-wrapper],
              entity: company
            )

            h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0 0.2rem' } }, [
              card,
              (h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontWeight: 'bold', fontSize: '0.85rem' } }, @game.format_currency(price)) if price.positive?),
            ].compact)
          end

          render_action_row('Acquire Company:', boxes)
        end

        def render_select_multiple_companies_step(step, entity, actions)
          return nil unless step && entity && actions.include?('select_multiple_companies')

          available = begin; Array(step.available); rescue StandardError; []; end
          return nil if available.empty?

          required_count = begin
            if step.respond_to?(:cards_to_keep)
              step.cards_to_keep.to_i
            elsif step.respond_to?(:selection_count)
              step.selection_count.to_i
            else
              step.instance_variable_get(:@cards_to_keep).to_i
            end
          rescue StandardError
            0
          end

          storage_key = "multi_comp_sel_#{entity.id}"
          raw_selected = Lib::Storage[storage_key].to_s.split(',').reject(&:empty?)
          available_ids = available.map { |c| c.id.to_s }
          selected_ids = raw_selected & available_ids

          toggle_company = lambda do |comp_id|
            cur = selected_ids.dup
            if cur.include?(comp_id)
              cur.delete(comp_id)
            else
              cur << comp_id
            end
            Lib::Storage[storage_key] = cur.join(',')
            update
          end

          cards = available.map do |company|
            cid = company.id.to_s
            is_sel = selected_ids.include?(cid)
            classes = %w[game-card clickable card-private]
            classes << 'action-buy' if is_sel
            render_railcard(
              (company.sym || company.name).to_s,
              classes,
              -> { toggle_company.call(cid) },
              build_company_tooltip(company),
              nil,
              "cmd_multi_company_#{cid}",
              %w[cmd-company-wrapper status-company-wrapper],
              entity: company
            )
          end

          valid_count = required_count.positive? ? (selected_ids.size == required_count) : selected_ids.any?
          submit_selection = lambda do
            next unless valid_count

            chosen = available.select { |c| selected_ids.include?(c.id.to_s) }
            Lib::Storage[storage_key] = ''
            process_action(Engine::Action::SelectMultipleCompanies.new(entity, companies: chosen))
          end

          btn_label = required_count.positive? ? "Confirm (#{selected_ids.size}/#{required_count})" : "Confirm (#{selected_ids.size})"
          confirm_btn = h(:button, {
                            attrs: { disabled: !valid_count },
                            style: {
                              height: '1.85rem',
                              padding: '0 12px',
                              fontSize: '0.85rem',
                              fontWeight: 'bold',
                              backgroundColor: valid_count ? '#2563eb' : '#cbd5e1',
                              color: '#ffffff',
                              border: 'none',
                              borderRadius: '4px',
                              cursor: valid_count ? 'pointer' : 'not-allowed',
                            },
                            on: valid_count ? { click: submit_selection } : {},
                          }, btn_label)

          render_action_row('Select Companies:', [*cards, confirm_btn])
        end

        def render_destination_connection_step(step, entity, actions)
          return nil unless step && entity && actions.include?('destination_connection')
          return nil unless step.respond_to?(:auto_actions)

          candidates = begin
            Array(step.auto_actions(entity)).select { |a| a.is_a?(Engine::Action::DestinationConnection) }
          rescue StandardError
            []
          end
          return nil if candidates.empty?

          buttons = candidates.map do |act|
            corps = act.respond_to?(:corporations) && act.corporations ? Array(act.corporations).map(&:name).join(', ') : entity.name
            h(:button, {
                style: {
                  height: '1.85rem',
                  padding: '0 12px',
                  fontSize: '0.85rem',
                  fontWeight: 'bold',
                  backgroundColor: '#2563eb',
                  color: '#ffffff',
                  border: '1px solid #1d4ed8',
                  borderRadius: '4px',
                  cursor: 'pointer',
                },
                on: { click: -> { process_action(act) } },
              }, "Connect Destination (#{corps})")
          end

          render_action_row('Destination:', buttons)
        end
        # --- END FIX ---

        def render_par_step(step, entity, corporation)
          return h(:div) unless step && corporation

          par_nodes = if step.respond_to?(:get_par_prices_with_help)
                        step.get_par_prices_with_help(entity, corporation)
                      elsif step.respond_to?(:get_par_prices)
                        step.get_par_prices(entity, corporation)
                      elsif step.respond_to?(:par_prices)
                        begin
                          step.par_prices(entity, corporation)
                        rescue ArgumentError
                          step.par_prices(corporation)
                        end
                      elsif @game.respond_to?(:par_prices)
                        @game.par_prices(corporation)
                      else
                        @game.stock_market.par_prices
                      end

          if @game.respond_to?(:par_chart)
            par_nodes = par_nodes.reject do |node|
              p_obj = node.is_a?(Array) ? node.first : node
              slots = @game.par_chart[p_obj]
              slots&.none?(&:nil?)
            end
          end

          corp_badge = render_major_railcard(
            corporation,
            nil,
            ['major-railcard'],
            "cmd_par_corporation_#{corporation.id}"
          )

          is_free_par = step.class.name.include?('CompanyPendingPar') ||
                        (step.respond_to?(:companies_pending_par) && step.companies_pending_par&.any?)

          buttons = par_nodes.map do |node|
            price = node.is_a?(Array) ? node[0] : node
            help = node.is_a?(Array) ? node[1] : nil
            price_val = price.respond_to?(:price) ? price.price : price

            price_str = @game.format_currency(price_val)
            label = help ? "#{price_str} (#{help})" : price_str

            multiplier = if corporation.respond_to?(:presidents_percent) && corporation.respond_to?(:share_percent)
                           (corporation.presidents_percent / corporation.share_percent).to_i
                         elsif corporation.respond_to?(:shares) && corporation.shares.first&.president
                           corporation.shares.first.num_shares || 2
                         else
                           2
                         end
            cost = price_val * multiplier
            can_afford = is_free_par || (entity.respond_to?(:cash) ? entity.cash : 0) >= cost

            click_handler = lambda {
              slot = (@game.par_chart[price].index(nil) if @game.respond_to?(:par_chart) && @game.par_chart[price])
              args = { corporation: corporation, share_price: price }
              args[:slot] = slot if slot
              process_action(Engine::Action::Par.new(entity, **args))
            }

            h(:button, {
                attrs: { disabled: !can_afford },
                style: {
                  height: '1.85rem',
                  padding: '0 8px',
                  fontSize: '0.85rem',
                  fontWeight: 'bold',
                  fontFamily: FONT_MONEY,
                  backgroundColor: can_afford ? '#2563eb' : '#e9ecef',
                  color: can_afford ? '#ffffff' : '#9ca3af',
                  border: can_afford ? '1px solid #1d4ed8' : '1px solid #ced4da',
                  borderRadius: '4px',
                  cursor: can_afford ? 'pointer' : 'not-allowed',
                  opacity: can_afford ? '1' : '0.6',
                  whiteSpace: 'nowrap',
                  display: 'inline-flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  boxShadow: can_afford ? '0 1px 2px rgba(0,0,0,0.05)' : 'none',
                },
                on: can_afford ? { click: click_handler } : {},
              }, label)
          end

          h(:div, {
              style: {
                display: 'flex',
                flexDirection: 'column',
                gap: '0.35rem',
                width: '100%',
                alignItems: 'flex-start',
              },
            }, [
            render_action_row('Select Par Price:', [corp_badge, *buttons]),
          ])
        end

        def resolve_pending_par_corporation(step, _entity = nil)
          return nil unless step

          # 1. Direct corporation pending on step
          if step.respond_to?(:corporation_pending_par) && (corp = step.corporation_pending_par) && (corp.respond_to?(:corporation?) && corp.corporation?)
            return corp
          end

          if step.respond_to?(:par_corporation) && (corp = step.par_corporation) && (corp.respond_to?(:corporation?) && corp.corporation?)
            return corp
          end

          if step.respond_to?(:parring) && (corp = step.parring) && (corp.respond_to?(:corporation?) && corp.corporation?)
            return corp
          end

          # 2. Companies specifically pending par on step (e.g. 1830 B&O in CompanyPendingPar)
          pending_companies = []
          if step.respond_to?(:companies_pending_par) && (cp = step.companies_pending_par)
            pending_companies.concat(Array(cp))
          end

          # If the step is specifically a PendingPar step, also check step.company or step.auctioning
          if step.class.name.to_s.include?('PendingPar')
            %i[company last_company auctioning].each do |m|
              if step.respond_to?(m) && (c = begin; step.send(m); rescue StandardError; nil; end)
                pending_companies.concat(Array(c))
              end
            end
          end

          pending_companies.compact.each do |c|
            abilities = []
            abilities.concat(Array(c.abilities)) if c.respond_to?(:abilities)
            abilities.concat(Array(c.all_abilities)) if c.respond_to?(:all_abilities)

            abilities.each do |a|
              next unless a.respond_to?(:shares)

              Array(a.shares).each do |sh|
                return sh.corporation if sh.respond_to?(:corporation) && sh.corporation && !sh.corporation.ipoed
              end
            end
          end

          # 3. Only if in an auction/draft round with a single auctioning corporation
          if step.respond_to?(:auctioning_corporation) && (corp = step.auctioning_corporation) && (corp.respond_to?(:corporation?) && corp.corporation?)
            return corp
          end

          nil
        end

        # --- START FIX ---
        def render_buyable_companies(step, entity)
          return nil unless entity

          operating_player =
            if entity.respond_to?(:player?) && entity.player?
              entity
            elsif entity.respond_to?(:owner)
              entity.owner
            end

          buy_company_step =
            if @game.round.respond_to?(:steps)
              @game.round.steps.find do |candidate_step|
                next false unless candidate_step.respond_to?(:buyable_companies) ||
                                  candidate_step.respond_to?(:can_buy_company?) ||
                                  candidate_step.respond_to?(:buyable_bank_owned_companies)

                if candidate_step.respond_to?(:actions)
                  (Array(candidate_step.actions(entity)).map(&:to_s) & %w[buy_company buy_companies acquire_company]).any?
                else
                  true
                end
              end || @game.round.steps.find do |candidate_step|
                candidate_step.respond_to?(:buyable_companies) ||
                  candidate_step.respond_to?(:can_buy_company?) ||
                  candidate_step.respond_to?(:buyable_bank_owned_companies)
              end
            end

          buy_company_step ||= step

          all_companies = []
          bank_companies = []

          if buy_company_step.respond_to?(:buyable_companies)
            begin; all_companies.concat(Array(buy_company_step.buyable_companies(entity))); rescue StandardError; end
          end
          if all_companies.empty? && @game.respond_to?(:purchasable_companies)
            begin; all_companies.concat(Array(@game.purchasable_companies(entity))); rescue StandardError; end
          end
          if buy_company_step.respond_to?(:buyable_bank_owned_companies)
            begin; bank_companies.concat(Array(buy_company_step.buyable_bank_owned_companies(entity))); rescue StandardError; end
          elsif @game.respond_to?(:buyable_bank_owned_companies)
            begin; bank_companies.concat(Array(@game.buyable_bank_owned_companies)); rescue StandardError; end
          end

          all_companies.concat(bank_companies)
          all_companies.concat(Array(@game.companies)) if all_companies.empty? && @game.respond_to?(:companies)
          all_companies.uniq!

          companies = all_companies
            .compact
            .reject { |company| company.respond_to?(:closed?) && company.closed? }
            .reject { |company| @game.respond_to?(:abilities) && @game.abilities(company, :no_buy) }
            .select do |company|
              bank_companies.include?(company) ||
                (((operating_player && company.owner == operating_player) || !company.owner&.player?) &&
                  company.owner != entity)
            end

          return nil if companies.empty?

          entity_cash = entity.respond_to?(:cash) ? entity.cash.to_i : 0

          company_boxes = companies.map do |company|
            owner_name = company.owner&.name || 'Bank'
            is_bank_owned = bank_companies.include?(company) || company.owner.nil? || company.owner == @game.bank
            if is_bank_owned && company.respond_to?(:interval) && company.interval
              prices = company.interval.sort
              min_price = prices.first
              max_price = prices.last
            else
              min_price =
                if is_bank_owned && company.respond_to?(:value) && (!buy_company_step.respond_to?(:min_price) || buy_company_step.min_price(company).nil?)
                  company.value.to_i
                elsif buy_company_step.respond_to?(:min_price)
                  begin; buy_company_step.min_price(company); rescue StandardError; company.respond_to?(:min_price) ? company.min_price : 1; end
                elsif company.respond_to?(:min_price)
                  company.min_price
                else
                  1
                end

              max_price =
                if is_bank_owned && company.respond_to?(:value) && (!buy_company_step.respond_to?(:max_price) || buy_company_step.max_price(entity, company).nil?)
                  company.value.to_i
                elsif buy_company_step.respond_to?(:max_price)
                  begin; buy_company_step.max_price(entity, company); rescue StandardError; company.respond_to?(:max_price) ? company.max_price : entity_cash; end
                elsif company.respond_to?(:max_price)
                  company.max_price
                else
                  entity_cash
                end
            end

            next if min_price.nil? || max_price.nil?

            min_price = min_price.to_i
            max_price = [max_price.to_i, entity_cash].min
            next if max_price < min_price

            wrapper_id = "cmd_buy_company_#{company.id}"

            dispatch_purchase = lambda do |price_value|
              source_owner = company.owner
              source_type =
                if source_owner.respond_to?(:player?) && source_owner&.player?
                  :player
                elsif (source_owner.respond_to?(:corporation?) && source_owner&.corporation?) ||
                      (source_owner.respond_to?(:minor?) && source_owner&.minor?)
                  :corporation
                else
                  :bank
                end

              remember_card_transfer(
                kind: :company,
                item_id: company.id,
                source_type: source_type,
                source_id: (source_owner.id if source_owner.respond_to?(:id)),
                source_selector: "[id='#{wrapper_id}']"
              )

              process_action(
                Engine::Action::BuyCompany.new(
                  entity,
                  company: company,
                  price: price_value
                )
              )
            end

            company_click_handler = lambda do
              if min_price == max_price
                dispatch_purchase.call(min_price)
              else
                menu_title = "Buy #{company.name} from #{owner_name} (#{min_price}-#{max_price}):"
                default_price = [[entity_cash, max_price].min, min_price].max
                show_price_dialog(menu_title, min_price, max_price, default_price, dispatch_purchase)
              end
            end

            card_text = (company.sym || company.name).to_s
            tooltip = build_company_tooltip(company)

            card = render_railcard(
              card_text,
              %w[game-card action-buy clickable card-private],
              nil,
              tooltip,
              nil,
              nil,
              %w[cmd-company-wrapper status-company-wrapper],
              entity: company
            )

            price_badge = if min_price == max_price
                            @game.format_currency(min_price)
                          else
                            "#{@game.format_currency(min_price)}–#{@game.format_currency(max_price)}"
                          end

            h(
              :div,
              {
                attrs: {
                  id: wrapper_id,
                  class: 'buy-private-click-target',
                  role: 'button',
                  tabindex: '0',
                  title: "Buy #{company.name} (#{price_badge})",
                },
                style: {
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '0.25rem',
                  position: 'relative',
                  cursor: 'pointer',
                  pointerEvents: 'auto',
                  margin: '0 0.15rem',
                },
                on: {
                  click: company_click_handler,
                  keydown: lambda do |event|
                    key = `#{event}.key`
                    if ['Enter', ' '].include?(key)
                      `#{event}.preventDefault()`
                      company_click_handler.call
                    end
                  end,
                },
              },
              [
                card,
                h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontWeight: 'bold', fontSize: '0.82rem', whiteSpace: 'nowrap' } }, price_badge),
              ]
            )
          end.compact

          return nil if company_boxes.empty?

          render_action_row('Buy Privates:', company_boxes)
        end

        def auction_candidates_for_step(step)
          candidates = []
          if step.respond_to?(:auctioning)
            auc = begin; step.auctioning; rescue StandardError; nil; end
            candidates << auc if auc
          end
          candidates.concat(Array(step.available)) if candidates.empty? && step.respond_to?(:available)
          candidates.concat(Array(step.companies)) if candidates.empty? && step.respond_to?(:companies)
          candidates.concat(Array(@game.companies)) if candidates.empty? && @game.respond_to?(:companies)
          candidates.compact.uniq.reject { |c| c.respond_to?(:closed?) && c.closed? }
        rescue StandardError
          []
        end

        def step_current_bid(step, target)
          values = []
          if step.respond_to?(:highest_bid)
            hb = begin; step.highest_bid(target); rescue ArgumentError; step.highest_bid; rescue StandardError; nil; end
            values << hb.price.to_i if hb.respond_to?(:price)
            values << hb.to_i if hb.is_a?(Numeric)
          end
          if step.respond_to?(:current_bid)
            cb = begin; step.current_bid(target); rescue ArgumentError; step.current_bid; rescue StandardError; nil; end
            values << cb.price.to_i if cb.respond_to?(:price)
            values << cb.to_i if cb.is_a?(Numeric)
          end
          if step.respond_to?(:bids)
            bids = begin; step.bids; rescue StandardError; nil; end
            relevant = bids.is_a?(Hash) ? (bids[target] || (target.respond_to?(:id) && bids[target.id]) || []) : Array(bids)
            Array(relevant).each do |b|
              values << b.price.to_i if b.respond_to?(:price)
              values << b.to_i if b.is_a?(Numeric)
            end
          end
          values.max.to_i
        rescue StandardError
          0
        end

        def render_draft_and_auction_step(step, entity, actions)
          return nil unless step && entity

          rows = []
          cash = entity.respond_to?(:cash) ? entity.cash.to_i : 0

          is_draft_round =
            step.class.name.to_s =~ /Draft/i ||
            @game.round.class.name.to_s =~ /Draft/i ||
            (step.respond_to?(:draft?) && step.draft?)

          if !is_draft_round && (actions & %w[buy_company buy_companies]).any?
            buy_row = render_buyable_companies(step, entity)
            rows << buy_row if buy_row
          end

          if actions.include?('bid')
            candidates = auction_candidates_for_step(step)
            if candidates.any?
              sel_key = "draft_bid_target_#{entity.id}"
              stored_id = Lib::Storage[sel_key]
              active_target = candidates.find { |c| c.respond_to?(:id) && c.id.to_s == stored_id.to_s } || candidates.first

              if candidates.size > 1
                selector_cards = candidates.map do |cand|
                  is_sel = (cand == active_target)
                  is_corp_or_minor = corporation_or_minor?(cand)
                  click_sel = lambda do
                    Lib::Storage[sel_key] = cand.id.to_s
                    update
                  end
                  if is_corp_or_minor
                    cls = %w[major-railcard clickable]
                    cls << 'action-buy' if is_sel
                    render_major_railcard(cand, click_sel, cls, "cmd_draft_cand_#{cand.id}")
                  else
                    cls = %w[game-card clickable card-private]
                    cls << 'action-buy' if is_sel
                    render_railcard(
                      (cand.sym || cand.name).to_s,
                      cls,
                      click_sel,
                      build_company_tooltip(cand),
                      nil,
                      "cmd_draft_cand_#{cand.id}",
                      %w[cmd-company-wrapper status-company-wrapper],
                      entity: cand
                    )
                  end
                end
                rows << render_action_row('Available:', selector_cards)
              end

              if active_target
                is_minor = active_target.respond_to?(:minor?) && active_target.minor?
                is_corp = active_target.respond_to?(:corporation?) && active_target.corporation?
                cur_bid = step_current_bid(step, active_target)
                inc = begin; step.min_increment(active_target) if step.respond_to?(:min_increment); rescue StandardError; nil; end
                inc ||= begin; step.bid_increment(active_target) if step.respond_to?(:bid_increment); rescue StandardError; nil; end
                inc = 5 unless inc.to_i.positive?
                inc = inc.to_i

                open_bid = begin; step.min_bid(active_target) if step.respond_to?(:min_bid); rescue StandardError; nil; end
                open_bid ||= active_target.min_price if active_target.respond_to?(:min_price)
                open_bid ||= active_target.value if active_target.respond_to?(:value)
                min_bid = if is_minor && open_bid.to_i.zero?
                            0
                          else
                            (cur_bid.positive? ? cur_bid + inc : open_bid.to_i)
                          end

                max_b = begin; step.max_bid(entity, active_target) if step.respond_to?(:max_bid); rescue StandardError; nil; end
                max_b ||= begin; step.maximum_bid(entity, active_target) if step.respond_to?(:maximum_bid); rescue StandardError; nil; end
                max_bid = [max_b.nil? ? cash : max_b.to_i, cash].min
                max_bid = [max_bid, min_bid].max

                price_key = "draft_bid_price_#{active_target.id}"
                stored_p = Lib::Storage[price_key]
                current_price = stored_p.nil? ? min_bid : [[stored_p.to_i, min_bid].max, max_bid].min

                set_p = lambda do |v|
                  Lib::Storage[price_key] = [[v.to_i, min_bid].max, max_bid].min
                  update
                end

                place_bid = lambda do
                  kwargs = { price: current_price }
                  if is_minor
                    kwargs[:minor] = active_target
                  elsif is_corp
                    kwargs[:corporation] = active_target
                  else
                    kwargs[:company] = active_target
                  end
                  Lib::Storage[price_key] = nil
                  process_action(Engine::Action::Bid.new(entity, **kwargs))
                end

                btn_style = {
                  height: '1.85rem',
                  padding: '0 9px',
                  fontSize: '0.85rem',
                  fontWeight: 'bold',
                  border: '1px solid #cbd5e1',
                  borderRadius: '4px',
                  backgroundColor: '#ffffff',
                  color: '#0f172a',
                  cursor: 'pointer',
                }

                target_name = active_target.respond_to?(:sym) && active_target.sym ? active_target.sym : active_target.name
                can_afford_bid = current_price <= cash

                bid_controls = [
                  h(:button, {
                      attrs: { disabled: current_price <= min_bid },
                      style: btn_style,
                      on: current_price <= min_bid ? {} : { click: -> { set_p.call(current_price - inc) } },
                    }, "-#{inc}"),
                  h(:input, {
                      attrs: { type: 'number', min: min_bid, max: max_bid, step: inc, value: current_price.to_s },
                      style: {
                        width: '5rem',
                        height: '1.85rem',
                        fontFamily: FONT_MONEY,
                        color: COLOR_MONEY,
                        fontWeight: 'bold',
                        textAlign: 'right',
                        padding: '0 6px',
                        border: '1px solid #cbd5e1',
                        borderRadius: '4px',
                      },
                      on: {
                        change: ->(e) { set_p.call(`#{e}.target.value`) },
                        keydown: ->(e) { place_bid.call if `#{e}.key` == 'Enter' && can_afford_bid },
                      },
                    }),
                  h(:button, {
                      attrs: { disabled: current_price + inc > max_bid },
                      style: btn_style,
                      on: current_price + inc > max_bid ? {} : { click: -> { set_p.call(current_price + inc) } },
                    }, "+#{inc}"),
                  h(:button, {
                      attrs: { disabled: !can_afford_bid },
                      style: btn_style.merge(
                        backgroundColor: can_afford_bid ? '#2563eb' : '#94a3b8',
                        color: '#ffffff',
                        border: 'none'
                      ),
                      on: can_afford_bid ? { click: place_bid } : {},
                    }, "Bid #{target_name} (#{@game.format_currency(current_price)})"),
                ]
                rows << render_action_row('Place Bid:', bid_controls)

                if actions.include?('move_bid') && step.respond_to?(:moveable_bids)
                  move_row = render_move_bid_actions(step, entity, active_target)
                  rows << move_row if move_row
                end
              end
            end
          end

          if actions.include?('blind_bid')
            blind_node = render_blind_bid_step(step, entity)
            rows << blind_node if blind_node
          end

          if actions.include?('offer') || actions.include?('respond')
            offer_node = render_offer_and_respond_step(step, entity, actions)
            rows << offer_node if offer_node
          end

          if actions.include?('choose')
            choice_node = render_generic_choice(step, entity)
            rows << choice_node if choice_node
          end

          if actions.include?('select_multiple_companies')
            multi_node = render_select_multiple_companies_step(step, entity, actions)
            rows << multi_node if multi_node
          end

          return nil if rows.compact.empty?

          h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.35rem', width: '100%' } }, rows.compact)
        end
        # --- END FIX ---

        def render_discard_trains(step, entity)
          return nil unless step

          target_corp = if corporation_or_minor?(entity)
                          entity
                        elsif step.respond_to?(:crowded_corps) && step.crowded_corps&.any?
                          step.crowded_corps.first
                        elsif step.respond_to?(:corporation) && step.corporation
                          step.corporation
                        elsif corporation_or_minor?(current_entity)
                          current_entity
                        elsif entity.respond_to?(:corporations) && entity.corporations&.any?
                          entity.corporations.find { |c| c.trains&.any? }
                        else
                          entity
                        end

          return nil unless target_corp

          discardable = begin
            if step.respond_to?(:discardable_trains)
              begin
                step.discardable_trains(target_corp)
              rescue ArgumentError
                step.discardable_trains
              end
            elsif target_corp.respond_to?(:trains)
              target_corp.trains
            else
              []
            end
          rescue StandardError
            target_corp.respond_to?(:trains) ? target_corp.trains : []
          end

          discardable = target_corp.trains if (discardable.nil? || discardable.empty?) && target_corp.respond_to?(:trains)

          train_boxes = (discardable || []).map do |train|
            wrapper_id = "cmd_discard_train_#{train.id}"

            click_handler = lambda {
              source_corp = (train.respond_to?(:owner) && train.owner) || target_corp
              source_corp_id = if source_corp.respond_to?(:id)
                                 source_corp.id
                               else
                                 (source_corp.respond_to?(:name) ? source_corp.name : nil)
                               end
              status_source_selector = source_corp_id ? "#train_wrapper_#{source_corp_id}_#{train.id}" : nil
              source_selector = [status_source_selector, "##{wrapper_id}"].compact.join(', ')

              remember_card_transfer(
                kind: :train,
                item_id: train.id,
                source_type: :corporation,
                source_id: source_corp_id,
                variant: train.name,
                source_selector: source_selector
              )

              action_entity = source_corp || entity || target_corp
              begin
                process_action(
                  Engine::Action::DiscardTrain.new(
                    action_entity,
                    train: train
                  )
                )
              rescue StandardError
                process_action(
                  Engine::Action::DiscardTrain.new(
                    entity || target_corp,
                    train: train
                  )
                )
              end
            }

            render_railcard(
              train.name,
              %w[game-card action-sell clickable card-train],
              click_handler,
              nil,
              nil,
              wrapper_id,
              nil,
              entity: train
            )
          end

          return nil if train_boxes.empty?

          render_action_row('Discard Trains:', train_boxes)
        end

        def render_move_bid_actions(step, entity, target)
          return nil unless step && entity && target && step.respond_to?(:moveable_bids)

          moveable = begin
            step.moveable_bids(entity, target) || {}
          rescue StandardError
            {}
          end
          return nil if moveable.empty?

          min_b = begin
            step.respond_to?(:min_bid) ? step.min_bid(target).to_i : 0
          rescue StandardError
            0
          end

          move_buttons = []
          moveable.each do |from_comp, bids|
            Array(bids).each do |b|
              from_price = b.respond_to?(:price) ? b.price.to_i : b[:price].to_i
              max_b = begin
                if step.respond_to?(:max_move_bid)
                  step.max_move_bid(entity, target, from_price).to_i
                else
                  (entity.respond_to?(:cash) ? entity.cash.to_i : 0) + from_price
                end
              rescue StandardError
                from_price
              end
              next if max_b < min_b

              from_name = from_comp.respond_to?(:sym) && from_comp.sym ? from_comp.sym : from_comp.name
              target_name = target.respond_to?(:sym) && target.sym ? target.sym : target.name
              click_move = lambda do
                if min_b == max_b
                  process_action(Engine::Action::MoveBid.new(
                    entity,
                    company: target,
                    from_company: from_comp,
                    price: min_b,
                    from_price: from_price
                  ))
                else
                  show_price_dialog(
                    "Move bid from #{from_name} (#{@game.format_currency(from_price)}) to #{target_name}:",
                    min_b,
                    max_b,
                    min_b,
                    lambda do |price_val|
                      process_action(Engine::Action::MoveBid.new(
                        entity,
                        company: target,
                        from_company: from_comp,
                        price: price_val,
                        from_price: from_price
                      ))
                    end
                  )
                end
              end

              move_buttons << h(:button, {
                                  style: {
                                    padding: '0 10px',
                                    height: '1.85rem',
                                    fontSize: '0.82rem',
                                    fontWeight: 'bold',
                                    backgroundColor: '#f8fafc',
                                    color: '#0f172a',
                                    border: '1px solid #94a3b8',
                                    borderRadius: '4px',
                                    cursor: 'pointer',
                                  },
                                  on: { click: click_move },
                                }, "From #{from_name} (#{@game.format_currency(from_price)})")
            end
          end

          return nil if move_buttons.empty?

          render_action_row('Move Bid:', move_buttons)
        end

        def render_blind_bid_step(step, entity)
          return nil unless step && entity && step.respond_to?(:blind_choices)

          choices = begin
            Array(step.blind_choices(entity))
          rescue StandardError
            []
          end
          return nil if choices.empty?

          max_val = begin
            step.respond_to?(:blind_max) ? step.blind_max(entity).to_i : (entity.respond_to?(:cash) ? entity.cash.to_i : 0)
          rescue StandardError
            0
          end

          storage_prefix = "cmd_blind_bid_#{entity.id}_"
          input_nodes = choices.map.with_index do |choice_entity, idx|
            label = begin
              step.respond_to?(:blind_label) ? step.blind_label(choice_entity).to_s : choice_entity.name.to_s
            rescue StandardError
              choice_entity.to_s
            end
            key = "#{storage_prefix}#{idx}"
            val = (Lib::Storage[key] || 0).to_i

            h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0.15rem 0.4rem 0.15rem 0' } }, [
              h(:span, { style: { fontSize: '0.84rem', fontWeight: '600', color: '#334155' } }, "#{label}:"),
              h(:input, {
                  attrs: { type: 'number', min: 0, max: max_val, value: val.to_s },
                  style: {
                    width: '4.5rem',
                    height: '1.75rem',
                    fontFamily: FONT_MONEY,
                    textAlign: 'right',
                    padding: '0 4px',
                    border: '1px solid #cbd5e1',
                    borderRadius: '4px',
                  },
                  on: {
                    input: lambda { |e|
                      v = [[`#{e}.target.value`.to_i, 0].max, max_val].min
                      Lib::Storage[key] = v
                    },
                  },
                }),
            ])
          end

          submit_click = lambda do
            amounts = choices.each_index.map do |idx|
              key = "#{storage_prefix}#{idx}"
              v = (Lib::Storage[key] || 0).to_i
              Lib::Storage[key] = nil
              v
            end
            process_action(Engine::Action::BlindBid.new(entity, bids: amounts))
          end

          submit_btn = h(:button, {
                           style: {
                             padding: '0 12px',
                             height: '1.85rem',
                             fontSize: '0.85rem',
                             fontWeight: 'bold',
                             backgroundColor: '#2563eb',
                             color: '#ffffff',
                             border: 'none',
                             borderRadius: '4px',
                             cursor: 'pointer',
                           },
                           on: { click: submit_click },
                         }, 'Enter Blind Bid')

          render_action_row('Blind Bid:', input_nodes + [submit_btn])
        end

        def render_offer_and_respond_step(step, entity, actions)
          return nil unless step && entity

          rows = []

          if actions.include?('respond') && step.respond_to?(:offers)
            pending_offers = begin
              Array(step.offers).select do |offer|
                !step.respond_to?(:can_respond?) || step.can_respond?(entity, offer)
              end
            rescue StandardError
              []
            end

            pending_offers.each do |offer|
              offer_label = begin
                step.respond_to?(:offer_text) ? step.offer_text(offer).to_s : 'Offer'
              rescue StandardError
                'Offer'
              end
              responder = offer[:responder] || entity

              accept_btn = h(:button, {
                               style: { padding: '0.25rem 0.65rem', fontSize: '0.82rem', fontWeight: 'bold', backgroundColor: '#16a34a', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' },
                               on: { click: -> { process_action(Engine::Action::Respond.new(responder, corporation: offer[:corporation], company: offer[:company], accept: true)) } },
                             }, 'Accept')
              reject_btn = h(:button, {
                               style: { padding: '0.25rem 0.65rem', fontSize: '0.82rem', fontWeight: 'bold', backgroundColor: '#dc2626', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' },
                               on: { click: -> { process_action(Engine::Action::Respond.new(responder, corporation: offer[:corporation], company: offer[:company], accept: false)) } },
                             }, 'Reject')

              rows << render_action_row('Respond:', [
                h(:span, { style: { fontSize: '0.84rem', color: '#1e293b', fontWeight: '600' } }, offer_label),
                accept_btn,
                reject_btn,
              ])
            end
          end

          if actions.include?('offer')
            # Auction-style offer (e.g. offering a company from current player's pile)
            if !step.respond_to?(:price_minmax) && step.respond_to?(:available)
              offerables = begin
                Array(step.available).compact
              rescue StandardError
                []
              end
              if offerables.any?
                offer_cards = offerables.map do |comp|
                  card_text = (comp.respond_to?(:sym) && comp.sym ? comp.sym : comp.name).to_s
                  render_railcard(
                    card_text,
                    %w[game-card action-buy clickable card-private],
                    -> { process_action(Engine::Action::Offer.new(entity, company: comp)) },
                    build_company_tooltip(comp),
                    nil,
                    "cmd_offer_company_#{comp.id}",
                    nil,
                    entity: comp
                  )
                end
                rows << render_action_row('Offer Company:', offer_cards)
              end
            end
          end

          return nil if rows.empty?

          h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.3rem', width: '100%' } }, rows)
        end

        def render_player_debt_actions(_step, entity, actions)
          return nil unless entity && (%w[payoff_player_debt payoff_player_debt_partial] & actions).any?

          buttons = []
          debt = entity.respond_to?(:debt) ? entity.debt.to_i : 0
          cash = entity.respond_to?(:cash) ? entity.cash.to_i : 0

          if actions.include?('payoff_player_debt')
            label = debt.positive? ? "Pay Off Debt (#{@game.format_currency(debt)})" : 'Pay Off Debt'
            buttons << h(:button, {
                           style: {
                             padding: '0 12px',
                             height: '1.85rem',
                             fontSize: '0.85rem',
                             fontWeight: 'bold',
                             backgroundColor: '#2563eb',
                             color: '#ffffff',
                             border: 'none',
                             borderRadius: '4px',
                             cursor: 'pointer',
                           },
                           on: { click: -> { process_action(Engine::Action::PayoffPlayerDebt.new(entity)) } },
                         }, label)
          end

          if actions.include?('payoff_player_debt_partial')
            max_pay = [cash, debt].select(&:positive?).min || cash
            if max_pay.positive?
              click_partial = lambda do
                show_price_dialog(
                  "Pay Partial Debt (1-#{max_pay}):",
                  1,
                  max_pay,
                  max_pay,
                  ->(amount) { process_action(Engine::Action::PayoffPlayerDebtPartial.new(entity, amount: amount)) }
                )
              end
              buttons << h(:button, {
                             style: {
                               padding: '0 12px',
                               height: '1.85rem',
                               fontSize: '0.85rem',
                               fontWeight: 'bold',
                               backgroundColor: '#ffffff',
                               color: '#0f172a',
                               border: '1px solid #94a3b8',
                               borderRadius: '4px',
                               cursor: 'pointer',
                             },
                             on: { click: click_partial },
                           }, 'Pay Partial Debt...')
            end
          end

          return nil if buttons.empty?

          render_action_row('Player Debt:', buttons)
        end

        def render_split_actions(_step, entity, actions)
          return nil unless entity && actions.include?('split')

          splittable = begin
            (@game.corporations || []).select do |corp|
              @game.respond_to?(:can_split?) && @game.can_split?(corp, entity)
            end
          rescue StandardError
            []
          end
          return nil if splittable.empty?

          split_buttons = splittable.map do |corp|
            h(:button, {
                style: {
                  padding: '0 10px',
                  height: '1.85rem',
                  fontSize: '0.84rem',
                  fontWeight: 'bold',
                  backgroundColor: '#2563eb',
                  color: '#ffffff',
                  border: 'none',
                  borderRadius: '4px',
                  cursor: 'pointer',
                },
                on: { click: -> { process_action(Engine::Action::Split.new(entity, corporation: corp)) } },
              }, "Split #{corp.name}")
          end

          render_action_row('Split:', split_buttons)
        end

        def render_map_removal_hint(actions)
          hints = []
          hints << 'Click a token on the map to remove it' if actions.include?('remove_token')
          hints << 'Click a hex on the map to remove its token' if actions.include?('remove_hex_token')
          hints << 'Click a border on the map to remove it' if actions.include?('remove_border')
          return nil if hints.empty?

          render_action_row('Map Action:', [
            h(:span, { style: { fontSize: '0.85rem', color: '#1e293b', fontWeight: '600' } }, hints.join(' · ')),
          ])
        end

        def render_loan_actions(_step, entity, actions)
          owner = entity.respond_to?(:player) && entity.player && entity.player != entity ? entity.player : nil
          owner_actions = owner ? actions_for(owner).compact.map(&:to_s) : []
          has_payoff_debt = actions.include?('payoff_debt') || owner_actions.include?('payoff_debt')
          return nil unless entity && ((%w[take_loan payoff_loan] & actions).any? || has_payoff_debt)

          buttons = []
          escaped_id = entity.id.to_s

          if actions.include?('take_loan') && @game.respond_to?(:loans) && @game.loans&.any?
            loan_amount = @game.respond_to?(:loan_value) ? @game.loan_value(entity) : (@game.loans.first&.amount || 0)
            btn_text = loan_amount.positive? ? "Take Loan (#{@game.format_currency(loan_amount)})" : 'Take Loan'
            click_take = lambda {
              target_selector = "#loan_empty_#{escaped_id}_0, #loans_#{escaped_id}"
              Lib::LoanAnimation.fly('#bank_loan_active', target_selector) do
                process_action(Engine::Action::TakeLoan.new(entity, loan: @game.loans.first))
              end
            }
            buttons << h(:button, {
                           style: {
                             padding: '0 12px',
                             height: '1.85rem',
                             fontSize: '0.85rem',
                             fontWeight: 'bold',
                             fontFamily: loan_amount.positive? ? FONT_MONEY : 'inherit',
                             backgroundColor: '#ffffff',
                             color: '#0f172a',
                             border: '1px solid #94a3b8',
                             borderRadius: '4px',
                             cursor: 'pointer',
                             boxShadow: '0 1px 2px rgba(0,0,0,0.1)',
                             display: 'inline-flex',
                             alignItems: 'center',
                             justifyContent: 'center',
                             lineHeight: '1',
                           },
                           on: { click: click_take },
                         }, btn_text)
          end

          if actions.include?('payoff_loan') && entity.respond_to?(:loans) && entity.loans&.any?
            taken = entity.loans.size
            source_selector = "#loan_dot_#{escaped_id}_#{[taken - 1, 0].max}, #loans_#{escaped_id}"
            loan_to_pay = entity.loans.last || entity.loans.first
            click_payoff = lambda {
              Lib::LoanAnimation.fly(source_selector, '#bank_loan_active') do
                process_action(Engine::Action::PayoffLoan.new(entity, loan: loan_to_pay))
              end
            }
            buttons << h(:button, {
                           style: {
                             padding: '0 12px',
                             height: '1.85rem',
                             fontSize: '0.85rem',
                             fontWeight: 'bold',
                             backgroundColor: '#2563eb',
                             color: '#fff',
                             border: 'none',
                             borderRadius: '4px',
                             cursor: 'pointer',
                             boxShadow: '0 1px 2px rgba(0,0,0,0.1)',
                             display: 'inline-flex',
                             alignItems: 'center',
                             justifyContent: 'center',
                             lineHeight: '1',
                           },
                           on: { click: click_payoff },
                         }, 'Repay Loan')
          end

          if has_payoff_debt
            debt_entity = owner && owner_actions.include?('payoff_debt') ? owner : entity
            may_contribute = if debt_entity == owner && _step.respond_to?(:president_may_contribute?)
                               begin
                                 _step.president_may_contribute?(entity)
                               rescue ArgumentError
                                 true
                               end
                             else
                               true
                             end
            if debt_entity && may_contribute
              buttons << h(:button, {
                             style: {
                               padding: '0 12px',
                               height: '1.85rem',
                               fontSize: '0.85rem',
                               fontWeight: 'bold',
                               backgroundColor: '#dc2626',
                               color: '#fff',
                               border: 'none',
                               borderRadius: '4px',
                               cursor: 'pointer',
                             },
                             on: { click: -> { process_action(Engine::Action::PayoffDebt.new(debt_entity)) } },
                           }, 'Contribute Cash / Pay Debt')
            end
          end

          return nil if buttons.empty?

          render_action_row('Loans:', buttons)
        end

        def render_surrender_trains(actions, step, entity)
          return nil unless entity && step

          trains = if step.respond_to?(:scrappable_trains)
                     step.scrappable_trains(entity)
                   elsif step.respond_to?(:surrenderable_trains)
                     step.surrenderable_trains(entity)
                   elsif step.respond_to?(:trains)
                     step.trains(entity)
                   elsif entity.respond_to?(:trains)
                     entity.trains
                   else
                     []
                   end

          action_class = if actions.include?('surrender_train')
                           Engine::Action::SurrenderTrain
                         elsif actions.include?('surrender')
                           Engine::Action::Surrender
                         else
                           Engine::Action::ScrapTrain
                         end

          train_boxes = (trains || []).map do |train|
            click_handler = -> { process_action(action_class.new(entity, train: train)) }

            btn_text = if step.respond_to?(:button_text)
                         step.button_text(train)
                       elsif step.respond_to?(:surrender_button_text)
                         step.surrender_button_text(train)
                       elsif step.respond_to?(:scrap_button_text)
                         step.scrap_button_text(train)
                       end

            cost_str = ''
            if btn_text
              if (m = btn_text.match(/\(([^)]+)\)/))
                cost_str = "(#{m[1]})"
              elsif (m = btn_text.match(/([+-]?\d+\w*)/))
                cost_str = "(#{m[1]})"
              end
            end

            if cost_str.empty?
              cost = nil
              if step.respond_to?(:surrender_cost)
                cost = step.surrender_cost(train)
              elsif step.respond_to?(:cost)
                cost = step.cost(train)
              elsif step.respond_to?(:scrap_cost)
                cost = step.scrap_cost(train)
              elsif @game.respond_to?(:surrender_cost)
                cost = @game.surrender_cost(train)
              elsif @game.respond_to?(:scrap_cost)
                cost = @game.scrap_cost(train)
              end

              cost_str = "(#{@game.format_currency(cost)})" if cost && !cost.zero?
            end

            card = render_railcard(train.name, %w[game-card action-sell clickable card-train], click_handler, nil, nil, nil, nil, entity: train)
            if cost_str.empty?
              card
            else
              h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0 0.2rem' } }, [
                card,
                h(:span, { style: { fontFamily: FONT_MONEY, color: '#dc2626', fontWeight: 'bold', fontSize: '0.85rem', whiteSpace: 'nowrap' } }, cost_str),
              ])
            end
          end

          return nil if train_boxes.empty?

          render_action_row('Surrender:', train_boxes)
        end

        def render_home_token_step(_step, entity)
          return nil unless entity

          target_hexes = resolve_target_hexes(entity)
          hex_info = target_hexes.any? ? " (#{target_hexes.join(', ')})" : ''

          hover_events = {}
          if target_hexes.any?
            hover_events = {
              mouseenter: lambda {
                `window.highlightMapHexes && window.highlightMapHexes(#{target_hexes})`
                nil
              },
              mouseleave: lambda {
                `window.clearMapHexHighlights && window.clearMapHexHighlights()`
                nil
              },
            }
          end

          instruction = h(:span, {
                            style: {
                              fontSize: '0.88rem',
                              color: '#1e293b',
                              fontWeight: '600',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '0.35rem',
                              cursor: target_hexes.any? ? 'pointer' : 'default',
                            },
                            on: hover_events,
                          }, [
            h(:span, { style: { fontSize: '1rem' } }, '📍'),
            h(:span, "Lay token#{hex_info}"),
          ])

          render_action_row('Home Token:', instruction)
        end

        def render_buy_tokens(step, entity)
          return nil unless entity && step

          if defined?(View::Game::Round::BuyToken)
            return h(View::Game::Round::BuyToken, entity: entity)
          end

          nil
        end

        def render_buyable_trains(step, entity)
          return nil unless entity && step
          return nil unless step.respond_to?(:buyable_trains) || step.respond_to?(:sellable_trains)

          step_buyable =
            if step.respond_to?(:buyable_trains)
              begin
                step.buyable_trains(entity) || []
              rescue StandardError
                []
              end
            else
              []
            end

          depot = @game.depot
          train_boxes = []

          buying_power =
            if step.respond_to?(:buying_power)
              begin
                step.buying_power(entity)
              rescue StandardError
                entity.cash
              end
            elsif @game.respond_to?(:buying_power)
              begin
                @game.buying_power(entity)
              rescue StandardError
                entity.cash
              end
            else
              entity.cash
            end

          buying_power = buying_power.to_i

          must_buy =
            begin
              step.respond_to?(:must_buy_train?) &&
                step.must_buy_train?(entity)
            rescue StandardError
              false
            end

          president_may_contribute =
            if step.respond_to?(:president_may_contribute?)
              begin
                step.president_may_contribute?(entity)
              rescue ArgumentError
                begin
                  step.president_may_contribute?(entity, nil)
                rescue ArgumentError
                  step.president_may_contribute?
                end
              rescue StandardError
                false
              end
            else
              false
            end

          must_issue_before_ebuy =
            begin
              step.respond_to?(:must_issue_before_ebuy?) &&
                step.must_issue_before_ebuy?(entity)
            rescue StandardError
              false
            end

          can_finance =
            begin
              step.respond_to?(:can_finance?) &&
                step.can_finance?(entity)
            rescue StandardError
              false
            end

          must_take_loan =
            begin
              must_buy &&
                step.respond_to?(:must_take_loan?) &&
                step.must_take_loan?(entity)
            rescue StandardError
              false
            end

          can_buy_normal =
            begin
              (!step.respond_to?(:can_buy_train?) || step.can_buy_train?(entity)) &&
                (!step.respond_to?(:room?) || step.room?(entity))
            rescue StandardError
              true
            end

          exchange_row = render_exchange_trains_row(step, entity, buying_power)
          sell_row = render_sellable_trains_row(step, entity)

          if step_buyable.empty? || !(can_buy_normal || must_buy)
            extra_rows = [exchange_row, sell_row].compact
            return nil if extra_rows.empty?
            return extra_rows.first if extra_rows.size == 1

            return h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.25rem', width: '100%' } }, extra_rows)
          end

          ebuy_only_cheapest =
            begin
              if step.respond_to?(:ebuy_offer_only_cheapest_depot_train?)
                step.ebuy_offer_only_cheapest_depot_train?
              elsif @game.class.const_defined?(:EBUY_DEPOT_TRAIN_MUST_BE_CHEAPEST)
                @game.class::EBUY_DEPOT_TRAIN_MUST_BE_CHEAPEST
              else
                false
              end
            rescue StandardError
              false
            end

          cheapest_depot_price =
            if ebuy_only_cheapest
              prices = []
              if step.respond_to?(:cheapest_train_price)
                begin
                  prices << step.cheapest_train_price(entity)
                rescue StandardError
                end
              end
              if depot.respond_to?(:min_depot_price)
                begin
                  prices << depot.min_depot_price
                rescue StandardError
                end
              end
              prices.compact.map(&:to_i).select(&:positive?).max
            end

          depot_trains = []
          other_trains = []

          step_buyable.each do |train|
            from_depot =
              begin
                train.respond_to?(:from_depot?) && train.from_depot?
              rescue StandardError
                false
              end

            from_depot ||= train.owner == depot if depot

            if from_depot
              depot_trains << train
            else
              other_trains << train
            end
          end

          unique_depot_trains = depot_trains.uniq do |train|
            is_pool =
              depot.respond_to?(:discarded) &&
              depot.discarded.include?(train)

            [is_pool ? :pool : :fresh, train.name]
          end

          unique_depot_trains.each do |train|
            variants = []

            variants = []
            variants_are_engine_filtered = false

            if step.respond_to?(:buyable_train_variants) &&
               train.respond_to?(:variants)
              begin
                allowed_variants =
                  step.buyable_train_variants(train, entity) || []

                raw_variants = train.variants || {}

                raw_variants.each do |name, data|
                  next unless allowed_variants.include?(data)

                  variant_name =
                    if data.respond_to?(:[])
                      data[:name] ||
                        data['name'] ||
                        name
                    else
                      name
                    end

                  variant_price =
                    if data.respond_to?(:[])
                      data[:price] ||
                        data['price'] ||
                        train.price
                    else
                      train.price
                    end

                  variants << {
                    name: variant_name,
                    price: variant_price,
                  }
                end

                variants_are_engine_filtered = true
              rescue StandardError
                variants = []
                variants_are_engine_filtered = false
              end
            end

            if variants.empty? &&
               !variants_are_engine_filtered &&
               train.respond_to?(:names_to_prices)
              begin
                names_to_prices = train.names_to_prices

                if names_to_prices && !names_to_prices.empty?
                  variants = names_to_prices.map do |name, price|
                    {
                      name: name,
                      price: price,
                    }
                  end
                end
              rescue StandardError
                variants = []
              end
            end

            if variants.empty? &&
               !variants_are_engine_filtered &&
               train.respond_to?(:variants)
              begin
                raw_variants = train.variants

                if raw_variants.respond_to?(:each)
                  raw_variants.each do |name, data|
                    variant_name =
                      if data.respond_to?(:[])
                        data[:name] ||
                          data['name'] ||
                          name
                      else
                        name
                      end

                    variant_price =
                      if data.respond_to?(:[])
                        data[:price] ||
                          data['price'] ||
                          train.price
                      else
                        train.price
                      end

                    variants << {
                      name: variant_name,
                      price: variant_price,
                    }
                  end
                end
              rescue StandardError
                variants = []
              end
            end

            if variants.empty? && !variants_are_engine_filtered
              variants = [
                {
                  name: train.name,
                  price: train.price,
                },
              ]
            end

            next if variants.empty?

            is_pool =
              depot.respond_to?(:discarded) &&
              depot.discarded.include?(train)

            source_tag = is_pool ? 'Pool' : 'Bank'

            variants.each do |variant_info|
              if variant_info.respond_to?(:[])
                variant_name =
                  variant_info[:name] ||
                  variant_info['name'] ||
                  train.name

                price =
                  variant_info[:price] ||
                  variant_info['price'] ||
                  train.price
              else
                variant_name = train.name
                price = train.price
              end

              price = price.to_i
              can_afford = price <= buying_power

              if !can_afford && must_buy
                if can_finance || must_take_loan
                  can_afford = true
                elsif president_may_contribute && !must_issue_before_ebuy
                  can_afford =
                    !ebuy_only_cheapest ||
                    cheapest_depot_price.nil? ||
                    cheapest_depot_price <= 0 ||
                    price <= cheapest_depot_price
                end
              end

              next unless can_afford

              variant_str = variant_name.to_s

              variant_param =
                variant_str == train.name.to_s ? nil : variant_str

              wrapper_id =
                "cmd_train_#{train.id}_#{variant_str.tr('/', '_')}"

              click_handler = lambda do
                remember_card_transfer(
                  kind: :train,
                  item_id: train.id,
                  source_type: (is_pool ? :train_pool : :train_fresh),
                  variant: variant_str,
                  source_selector: "##{wrapper_id}"
                )

                process_action(
                  Engine::Action::BuyTrain.new(
                    entity,
                    train: train,
                    price: price,
                    variant: variant_param
                  )
                )
              end

              display_train = respond_to?(:train_entity_for_variant) ? train_entity_for_variant(train, variant_str, price) : train
              card = render_railcard(
                variant_str,
                %w[game-card action-buy clickable card-train],
                click_handler,
                nil,
                nil,
                wrapper_id,
                nil,
                entity: display_train
              )

              train_boxes << h(
                :div,
                {
                  style: {
                    display: 'inline-flex',
                    flexDirection: 'row',
                    alignItems: 'center',
                    gap: '0.4rem',
                  },
                },
                [
                  card,
                  h(
                    :span,
                    {
                      style: {
                        fontSize: '0.85rem',
                        color: '#475569',
                        fontWeight: 'bold',
                        whiteSpace: 'nowrap',
                      },
                    },
                    source_tag
                  ),
                  h(
                    :span,
                    {
                      style: {
                        fontFamily: FONT_MONEY,
                        color: COLOR_MONEY,
                        fontWeight: 'bold',
                        fontSize: '0.85rem',
                        whiteSpace: 'nowrap',
                      },
                    },
                    @game.format_currency(price)
                  ),
                ]
              )
            end
          end

          operating_player =
            if entity.respond_to?(:player?) && entity.player?
              entity
            elsif entity.respond_to?(:owner)
              entity.owner
            end

          other_trains.each do |train|
            seller = train.owner

            next unless seller
            next if seller == entity

            if operating_player &&
               seller.respond_to?(:owner) &&
               seller.owner != operating_player
              next
            end

            min_price = 1
            max_price = buying_power
            fixed = begin
              step.respond_to?(:fixed_price) ? step.fixed_price(train) : nil
            rescue StandardError
              nil
            end
            face_value_only = begin
              step.respond_to?(:must_buy_at_face_value?) && step.must_buy_at_face_value?(train, entity)
            rescue StandardError
              false
            end

            if fixed
              min_price = max_price = fixed.to_i
            elsif face_value_only
              min_price = max_price = train.price.to_i
            elsif step.respond_to?(:spend_minmax)
              begin
                min_price, max_price =
                  step.spend_minmax(entity, train)
              rescue StandardError
              end
            elsif step.respond_to?(:max_price)
              begin
                max_price =
                  step.max_price(entity, train)
              rescue StandardError
              end
            end

            next if min_price.nil? || max_price.nil?
            next if max_price < min_price

            wrapper_id =
              "cmd_other_train_#{seller.id}_#{train.id}"

            click_handler = lambda do
              submit_other_buy = lambda do |price_value|
                status_source_selector =
                  "#train_wrapper_#{seller.id}_#{train.id}"
                remember_card_transfer(
                  kind: :train,
                  item_id: train.id,
                  source_type: :corporation,
                  source_id: seller.id,
                  variant: train.name,
                  source_selector: status_source_selector
                )

                process_action(
                  Engine::Action::BuyTrain.new(
                    entity,
                    train: train,
                    price: price_value
                  )
                )
              end

              if min_price == max_price
                submit_other_buy.call(min_price)
              else
                menu_title =
                  "Buy #{train.name} from #{seller.name} " \
                  "(#{min_price}-#{max_price}):"

                show_price_dialog(
                  menu_title,
                  min_price,
                  max_price,
                  min_price,
                  submit_other_buy
                )
              end
            end

            card = render_railcard(
              train.name,
              %w[game-card action-buy clickable card-train],
              click_handler,
              nil,
              nil,
              wrapper_id,
              nil,
              entity: train
            )

            train_boxes << h(
              :div,
              {
                style: {
                  display: 'inline-flex',
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: '0.4rem',
                },
              },
              [
                card,
                h(
                  :span,
                  {
                    style: {
                      fontSize: '0.85rem',
                      color: '#475569',
                      fontWeight: 'bold',
                      whiteSpace: 'nowrap',
                    },
                  },
                  seller.respond_to?(:id) ? seller.id.to_s : seller.name.to_s
                ),
              ]
            )
          end

          rows = []
          rows << render_action_row('Buy Train:', train_boxes) if train_boxes.any?
          rows << exchange_row if exchange_row
          rows << sell_row if sell_row

          return nil if rows.empty?
          return rows.first if rows.size == 1

          h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.25rem', width: '100%' } }, rows)
        end

        def render_exchange_trains_row(step, entity, buying_power)
          return nil unless @game.respond_to?(:discountable_trains_for)

          allowed = begin
            !step.respond_to?(:discountable_trains_allowed?) || step.discountable_trains_allowed?(entity)
          rescue StandardError
            false
          end
          return nil unless allowed

          discountable = begin
            Array(@game.discountable_trains_for(entity))
          rescue StandardError
            []
          end
          return nil if discountable.empty?

          exchange_boxes = []
          seen = {}
          discountable.each do |old_train, discount_train, variant, price|
            price_i = price.to_i
            next if price_i > buying_power

            dedup_key = [old_train.name, variant.to_s, price_i]
            next if seen[dedup_key]

            seen[dedup_key] = true
            click_handler = lambda do
              process_action(
                Engine::Action::BuyTrain.new(
                  entity,
                  train: discount_train,
                  price: price_i,
                  variant: variant,
                  exchange: old_train
                )
              )
            end

            display_discount_train = respond_to?(:train_entity_for_variant) ? train_entity_for_variant(discount_train, variant.to_s, price_i) : discount_train
            card = render_railcard(
              "#{old_train.name}→#{variant}",
              %w[game-card action-buy clickable card-train],
              click_handler,
              nil,
              nil,
              "cmd_exchange_#{old_train.id}_#{discount_train.id}_#{variant.to_s.tr('/', '_')}",
              nil,
              entity: display_discount_train
            )

            exchange_boxes << h(
              :div,
              { style: { display: 'inline-flex', alignItems: 'center', gap: '0.35rem', margin: '0 0.15rem' } },
              [
                card,
                h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontWeight: 'bold', fontSize: '0.85rem', whiteSpace: 'nowrap' } },
                  price_i.zero? ? 'Free' : @game.format_currency(price_i)),
              ]
            )
          end

          return nil if exchange_boxes.empty?

          render_action_row('Exchange Train:', exchange_boxes)
        end

        def render_sellable_trains_row(step, entity)
          return nil unless step.respond_to?(:sellable_trains)

          corp_trains = begin
            Array(step.sellable_trains(entity))
          rescue StandardError
            []
          end
          return nil if corp_trains.empty?

          sell_boxes = corp_trains.map do |train|
            price = begin
              if step.respond_to?(:train_sale_price)
                step.train_sale_price(train) || train.salvage || 0
              else
                train.salvage || 0
              end
            rescue StandardError
              0
            end.to_i

            click_handler = lambda do
              process_action(Engine::Action::SellTrain.new(entity, train: train, price: price))
            end

            card = render_railcard(
              train.name,
              %w[game-card action-sell clickable card-train],
              click_handler,
              nil,
              nil,
              "cmd_sell_train_#{train.id}",
              nil,
              entity: train
            )

            h(
              :div,
              { style: { display: 'inline-flex', alignItems: 'center', gap: '0.35rem', margin: '0 0.15rem' } },
              [
                card,
                h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontWeight: 'bold', fontSize: '0.85rem', whiteSpace: 'nowrap' } },
                  @game.format_currency(price)),
              ]
            )
          end

          return nil if sell_boxes.empty?

          render_action_row('Sell Train:', sell_boxes)
        end

        def render_issue_shares(step, entity)
          entity ||= current_entity
          return nil unless entity && step

          entity_actions = actions_for(entity).compact.map(&:to_s).uniq
          issue_step = resolve_issue_step_for(entity, step)
          redeem_step = resolve_redeem_step_for(entity, step)

          issuable_bundles = issue_step ? fetch_issue_bundles_for(issue_step, entity) : []

          rows = []

          can_issue = (entity_actions & ISSUE_SHARE_ACTIONS).any? && !issue_step.nil?

          if issuable_bundles.any? && can_issue
            is_emergency_issue =
              begin
                (issue_step.respond_to?(:must_buy_train?) && issue_step.must_buy_train?(entity)) ||
                  (step.respond_to?(:must_buy_train?) && step.must_buy_train?(entity)) ||
                  (issue_step.respond_to?(:buyable_trains) && entity.respond_to?(:trains) && entity.trains.empty?)
              rescue StandardError
                false
              end

            issue_buttons = issuable_bundles.map do |bundle|
              shares = bundle.shares.flatten.compact
              num =
                if bundle.respond_to?(:num_shares)
                  bundle.num_shares
                else
                  shares.size
                end

              price =
                if bundle.respond_to?(:price)
                  bundle.price
                elsif bundle.respond_to?(:share_price) && bundle.share_price
                  sp = bundle.share_price
                  (sp.respond_to?(:price) ? sp.price : sp).to_i * num
                elsif entity.respond_to?(:share_price) && entity.share_price
                  entity.share_price.price * num
                else
                  0
                end

              bundle_share_price = bundle.respond_to?(:share_price) ? bundle.share_price : nil
              percent = (bundle.percent if bundle.respond_to?(:percent))
              pct_str = percent ? "#{percent}%" : "#{num}S"
              corp_prefix =
                if issue_step.respond_to?(:issue_corp_name)
                  begin
                    name = issue_step.issue_corp_name(bundle)
                    name && !name.to_s.empty? ? "#{name} " : ''
                  rescue StandardError
                    ''
                  end
                else
                  ''
                end

              card_label =
                if is_emergency_issue
                  "#{corp_prefix}#{num} #{num == 1 ? 'share' : 'shares'}"
                else
                  "#{corp_prefix}#{pct_str}"
                end
              price_str = @game.format_currency(price)

              click_handler = lambda do
                acting_entity =
                  if entity.respond_to?(:corporation?) && entity.corporation?
                    entity
                  else
                    @game.current_entity || current_entity
                  end

                all_actions = actions_for(acting_entity).compact.map(&:to_s).uniq
                action_kwargs = {
                  shares: shares,
                  share_price: bundle_share_price,
                  percent: percent,
                }.compact

                action =
                  if all_actions.include?('reissue_shares') && defined?(Engine::Action::ReissueShares)
                    Engine::Action::ReissueShares.new(acting_entity, **action_kwargs)
                  elsif all_actions.include?('reissue') && defined?(Engine::Action::Reissue)
                    Engine::Action::Reissue.new(acting_entity, **action_kwargs)
                  elsif all_actions.include?('issue_shares') && defined?(Engine::Action::IssueShares)
                    Engine::Action::IssueShares.new(acting_entity, **action_kwargs)
                  elsif all_actions.include?('issue') && defined?(Engine::Action::Issue)
                    Engine::Action::Issue.new(acting_entity, **action_kwargs)
                  elsif all_actions.include?('corporate_sell_shares') && defined?(Engine::Action::CorporateSellShares)
                    Engine::Action::CorporateSellShares.new(acting_entity, **action_kwargs)
                  else
                    Engine::Action::SellShares.new(acting_entity, **action_kwargs)
                  end

                process_action(action)
              end

              card = render_railcard(
                card_label,
                %w[game-card action-sell clickable],
                click_handler
              )

              h(
                :div,
                {
                  style: {
                    display: 'inline-flex',
                    alignItems: 'center',
                    gap: '0.3rem',
                    margin: '0 0.2rem',
                  },
                },
                [
                  card,
                  h(
                    :span,
                    {
                      style: {
                        fontFamily: FONT_MONEY,
                        color: COLOR_MONEY,
                        fontWeight: 'bold',
                        fontSize: '0.85rem',
                        whiteSpace: 'nowrap',
                      },
                    },
                    price_str
                  ),
                ]
              )
            end

            base_issue_label =
              if issue_step.respond_to?(:issue_text)
                begin
                  issue_step.issue_text(entity).to_s.sub(/:\s*\z/, '')
                rescue StandardError
                  is_emergency_issue ? 'Emergency Issue' : 'Issue'
                end
              elsif is_emergency_issue
                'Emergency Issue'
              else
                'Issue'
              end

            corp_tag = @game.round.respond_to?(:stock?) && @game.round.stock? ? " (#{entity.name})" : ''
            rows << render_action_row("#{base_issue_label}#{corp_tag}:", issue_buttons)

            if is_emergency_issue
              cheapest_train_price =
                begin
                  if issue_step.respond_to?(:cheapest_train_price)
                    issue_step.cheapest_train_price(entity)
                  elsif @game.respond_to?(:depot) && @game.depot.respond_to?(:min_depot_price)
                    @game.depot.min_depot_price
                  end
                rescue StandardError
                  @game.respond_to?(:depot) && @game.depot.respond_to?(:min_depot_price) ? @game.depot.min_depot_price : nil
                end

              corp_cash = entity.respond_to?(:cash) ? entity.cash.to_i : 0
              shortfall = cheapest_train_price.to_i > corp_cash ? (cheapest_train_price.to_i - corp_cash) : 0

              must_issue_first =
                begin
                  (issue_step.respond_to?(:must_issue_before_ebuy?) && issue_step.must_issue_before_ebuy?(entity)) ||
                    (step.respond_to?(:must_issue_before_ebuy?) && step.must_issue_before_ebuy?(entity))
                rescue StandardError
                  false
                end

              issue_verb =
                if issue_step.respond_to?(:issue_verb)
                  begin
                    issue_step.issue_verb(entity)
                  rescue StandardError
                    'issue'
                  end
                else
                  'issue'
                end

              hint_parts = []
              hint_parts << "Need #{@game.format_currency(shortfall)} more for cheapest train" if shortfall.positive?
              hint_parts << "must #{issue_verb} shares before president may contribute" if must_issue_first

              if hint_parts.any?
                hint_text =
                  if hint_parts.size == 2
                    "#{hint_parts[0]} (#{hint_parts[1]})."
                  else
                    "#{hint_parts[0].sub(/\A./, &:upcase)}."
                  end

                rows << h(
                  :div,
                  {
                    style: {
                      fontSize: '0.8rem',
                      color: '#b45309',
                      fontWeight: '600',
                      paddingLeft: '0.1rem',
                    },
                  },
                  hint_text
                )
              end
            end
          end

          redeemable_bundles = begin
            bundles = []
            if redeem_step
              if redeem_step.respond_to?(:redeemable_shares)
                bundles = begin
                  redeem_step.redeemable_shares(entity) || []
                rescue ArgumentError
                  redeem_step.redeemable_shares || []
                end
              elsif redeem_step.respond_to?(:redeemable_bundles)
                bundles = begin
                  redeem_step.redeemable_bundles(entity) || []
                rescue ArgumentError
                  redeem_step.redeemable_bundles || []
                end
              elsif @game.respond_to?(:redeemable_shares)
                bundles = @game.redeemable_shares(entity) || []
              end
              if bundles.empty? && redeem_step.respond_to?(:buyable_shares)
                bundles = begin
                  redeem_step.buyable_shares(entity) || []
                rescue ArgumentError
                  redeem_step.buyable_shares || []
                end
              end
            end

            bundles.compact.map do |raw|
              if defined?(Engine::ShareBundle) && raw.is_a?(Engine::ShareBundle)
                raw
              elsif raw.respond_to?(:to_bundle)
                raw.to_bundle
              else
                Engine::ShareBundle.new(Array(raw))
              end
            end.uniq do |b|
              owner_id = b.respond_to?(:owner) && b.owner.respond_to?(:id) ? b.owner.id : nil
              [owner_id, b.respond_to?(:percent) ? b.percent : b.shares.size, b.respond_to?(:price) ? b.price : 0]
            end
          rescue StandardError
            []
          end || []

          can_redeem = (entity_actions & REDEEM_SHARE_ACTIONS).any? && !redeem_step.nil?
          if redeemable_bundles.any? && can_redeem
            redeem_buttons = redeemable_bundles.map do |bundle|
              num = if bundle.respond_to?(:num_shares)
                      bundle.num_shares
                    else
                      (bundle.respond_to?(:shares) ? bundle.shares.size : 1)
                    end
              pct_str = bundle.respond_to?(:percent) && bundle.percent ? "#{bundle.percent}%" : "#{num}S"
              price = if bundle.respond_to?(:price)
                        bundle.price
                      elsif bundle.respond_to?(:share_price) && bundle.share_price
                        bundle.share_price.price * num
                      elsif entity.respond_to?(:share_price) && entity.share_price
                        entity.share_price.price * num
                      else
                        0
                      end

              bundle_share_price = bundle.respond_to?(:share_price) ? bundle.share_price : nil

              percent = (bundle.percent if bundle.respond_to?(:percent))

              owner_label = if bundle.respond_to?(:owner) && bundle.owner && bundle.owner != @game.share_pool
                              " (#{bundle.owner.name})"
                            else
                              ''
                            end
              price_str = "#{@game.format_currency(price)}#{owner_label}"
              can_afford = (entity.respond_to?(:cash) ? entity.cash : 0) >= price

              click_handler = lambda do
                acting_entity = entity.respond_to?(:corporation?) && entity.corporation? ? entity : (@game.current_entity || current_entity)
                all_actions = actions_for(acting_entity).compact.map(&:to_s).uniq

                shares = bundle.shares.flatten.compact
                action_kwargs = {
                  shares: shares,
                  share_price: bundle_share_price,
                  percent: percent,
                }.compact

                action =
                  if all_actions.include?('redeem_shares') && defined?(Engine::Action::RedeemShares)
                    Engine::Action::RedeemShares.new(acting_entity, **action_kwargs)
                  elsif all_actions.include?('redeem') && defined?(Engine::Action::Redeem)
                    Engine::Action::Redeem.new(acting_entity, **action_kwargs)
                  elsif all_actions.include?('corporate_buy_shares') && defined?(Engine::Action::CorporateBuyShares)
                    Engine::Action::CorporateBuyShares.new(acting_entity, **action_kwargs)
                  else
                    Engine::Action::BuyShares.new(acting_entity, **action_kwargs)
                  end

                process_action(action)
              end

              card_classes = %w[game-card action-buy]
              card_classes << 'clickable' if can_afford
              card = render_railcard(pct_str, card_classes, (can_afford ? click_handler : nil))
              h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0 0.2rem' } }, [
                card,
                h(:span, { style: { fontFamily: FONT_MONEY, color: can_afford ? COLOR_MONEY : '#9ca3af', fontWeight: 'bold', fontSize: '0.85rem', whiteSpace: 'nowrap' } }, price_str),
              ])
            end

            corp_tag = @game.round.stock? ? " (#{entity.name})" : ''
            rows << render_action_row("Redeem#{corp_tag}:", redeem_buttons)
          elsif (entity_actions & %w[redeem redeem_shares]).any?
            rows << render_action_row('Redeem:', [
              h(:span, { style: { color: '#888', fontStyle: 'italic', fontSize: '0.85rem' } }, 'No redeemable shares available'),
            ])
          end
          return nil if rows.empty?

          h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.25rem', width: '100%' } }, rows.compact)
        end

        def saved_window_geometry
          geom = %x{
            (function() {
              var res = {
                top: '80px',
                right: '20px',
                left: 'auto',
                width: '400px',
                height: '550px'
              };
              try {
                var savedPos = JSON.parse(localStorage.getItem('action_window_pos') || '{}');
                var savedSize = JSON.parse(localStorage.getItem('action_window_size') || '{}');

                var w = parseFloat(savedSize.width);
                var h = parseFloat(savedSize.height);
                var l = parseFloat(savedPos.left);
                var t = parseFloat(savedPos.top);

                var maxW = Math.max(300, (window.innerWidth || 1200) - 20);
                var maxH = Math.max(160, (window.innerHeight || 800) - 20);

                if (isFinite(w) && w >= 300) {
                  w = Math.min(w, maxW);
                  res.width = Math.round(w) + 'px';
                } else {
                  w = 400;
                }

                if (isFinite(h) && h >= 160) {
                  h = Math.min(h, maxH);
                  res.height = Math.round(h) + 'px';
                } else {
                  h = 550;
                }

                if (isFinite(l)) {
                  var maxLeft = Math.max(10, (window.innerWidth || 1200) - w - 10);
                  l = Math.max(10, Math.min(l, maxLeft));
                  res.left = Math.round(l) + 'px';
                  res.right = 'auto';
                }

                if (isFinite(t)) {
                  var maxTop = Math.max(0, (window.innerHeight || 800) - 40);
                  t = Math.max(0, Math.min(t, maxTop));
                  res.top = Math.round(t) + 'px';
                }
              } catch (e) {}
              return res;
            })()
          }
          Native(geom)
        end

        def apply_saved_geometry_to_dom
          %x{
            try {
              var hud = document.getElementById('action_floating_window');
              if (!hud) return;

              var savedPos = JSON.parse(localStorage.getItem('action_window_pos') || '{}');
              var savedSize = JSON.parse(localStorage.getItem('action_window_size') || '{}');

              var width = parseFloat(savedSize.width);
              var height = parseFloat(savedSize.height);
              var left = parseFloat(savedPos.left);
              var top = parseFloat(savedPos.top);

              if (isFinite(width)) {
                width = Math.max(300, Math.min(width, Math.max(300, window.innerWidth - 20)));
                hud.style.width = Math.round(width) + 'px';
                hud.style.maxWidth = 'none';
              }

              if (isFinite(height)) {
                height = Math.max(160, Math.min(height, Math.max(160, window.innerHeight - 20)));
                hud.style.height = Math.round(height) + 'px';
                hud.style.maxHeight = 'none';
              }

              var currentWidth = hud.getBoundingClientRect().width || width || 400;

              if (isFinite(left)) {
                left = Math.max(10, Math.min(left, Math.max(10, window.innerWidth - currentWidth - 10)));
                hud.style.left = Math.round(left) + 'px';
                hud.style.right = 'auto';
              }

              if (isFinite(top)) {
                top = Math.max(0, Math.min(top, Math.max(0, window.innerHeight - 40)));
                hud.style.top = Math.round(top) + 'px';
              }
            } catch (err) {
              console.warn('Could not restore action window position or size:', err);
            }
          }
        end

        def render
          geom = saved_window_geometry

          h(:div, {
              attrs: { id: 'action_floating_window' },

              hook: {
                insert: lambda do |_vnode|
                  apply_saved_geometry_to_dom
                  %x{
                    if (window._actionHubKeyHandler) {
                      window.removeEventListener('keydown', window._actionHubKeyHandler, true);
                    }
                    window._actionHubKeyHandler = function(e) {
                      if (e.key !== 'Enter' && e.keyCode !== 13 && e.code !== 'Enter' && e.code !== 'NumpadEnter') {
                        return;
                      }
                      if (e.ctrlKey || e.metaKey || e.altKey || e.shiftKey) return;

                      var active = document.activeElement;
                      if (active) {
                        var tag = (active.tagName || '').toUpperCase();
                        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || active.isContentEditable) {
                          return;
                        }
                        if (tag === 'BUTTON' && active.id !== 'btn-action-hub-default') {
                          return;
                        }
                      }

                      var btn = document.getElementById('btn-action-hub-default');
                      if (!btn) return;

                      e.preventDefault();
                      e.stopPropagation();
                      if (e.stopImmediatePropagation) e.stopImmediatePropagation();

                      if (!btn.disabled && btn.offsetParent !== null) {
                        btn.click();
                      }
                    };
                    window.addEventListener('keydown', window._actionHubKeyHandler, true);
                  }
                end,
                postpatch: ->(_old, _vnode) { apply_saved_geometry_to_dom },
                destroy: lambda do |_vnode|
                           %x{
                    if (window._actionHubKeyHandler) {
                      window.removeEventListener('keydown', window._actionHubKeyHandler, true);
                      window._actionHubKeyHandler = null;
                    }
                  }
                         end,
              },

              style: {
                position: 'fixed',
                top: geom['top'],
                left: geom['left'],
                right: geom['right'],
                width: geom['width'],
                height: geom['height'],
                maxWidth: 'none',
                maxHeight: 'none',
                zIndex: '2147483000',
                backgroundColor: '#ffffff',
                border: '2px solid #2563eb',
                borderRadius: '8px',
                overflow: 'visible',
                display: 'flex',
                flexDirection: 'column',
              },
            }, [
              h(:div, {
                  attrs: { id: 'action_hud_handle' },
                  style: {
                    padding: '0.45rem 0.75rem',
                    backgroundColor: '#0f172a',
                    color: '#ffffff',
                    fontWeight: 'bold',
                    flexShrink: '0',
                    cursor: 'grab',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '0.6rem',
                  },
                  on: {
                    mousedown: ->(e) { start_drag(e) },
                  },
                }, [
                  h(:span, 'Action Hub'),
                  h(:button, {
                      attrs: {
                        id: 'btn-action-hub-assist',
                        title: 'Play one computer-assisted action (R)',
                        type: 'button',
                      },
                      style: {
                        marginLeft: 'auto',
                        height: '1.7rem',
                        padding: '0 0.55rem',
                        fontSize: '0.76rem',
                        fontWeight: '700',
                        letterSpacing: '0.01em',
                        color: '#e2e8f0',
                        backgroundColor: 'rgba(255,255,255,0.06)',
                        border: '1px solid #64748b',
                        borderRadius: '4px',
                        cursor: 'pointer',
                        display: 'inline-flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        lineHeight: '1',
                        flexShrink: '0',
                      },
                      on: {
                        click: lambda do |e|
                          `#{e}.preventDefault()`
                          `#{e}.stopPropagation()`
                          %x{
                            var ev = new KeyboardEvent('keydown', {
                              key: 'r', code: 'KeyR', bubbles: true, cancelable: true
                            });
                            window.dispatchEvent(ev);
                          }
                        end,
                        mousedown: lambda do |e|
                          `#{e}.stopPropagation()`
                        end,
                      },
                    }, 'Assist'),
                ]),

              h(:div, {
                  style: {
                    flex: '1',
                    minHeight: '0',
                    overflowY: 'auto',
                  },
                }, [
                  render_command_content,
                ]),

              h(:div, {
                  attrs: {
                    id: 'action_window_resize_grip',
                    title: 'Drag to resize',
                  },
                  style: {
                    position: 'absolute',
                    right: '0',
                    bottom: '0',
                    width: '28px',
                    height: '28px',
                    cursor: 'nwse-resize',
                    background: 'linear-gradient(135deg, transparent 0%, transparent 48%, #94a3b8 49%, #94a3b8 55%, transparent 56%, transparent 65%, #475569 66%, #475569 72%, transparent 73%)',
                    zIndex: '10000010',
                    pointerEvents: 'auto',
                    touchAction: 'none',
                  },
                  on: {
                    mousedown: ->(e) { start_resize(e) },
                    touchstart: ->(e) { start_resize(e) },
                  },
                }),
            ])
        end

        def render_stock_bidding(step, entity, actions)
          return nil unless (actions.include?('bid') || actions.include?('pass')) && entity

          auction_corp = if step.respond_to?(:auctioning_corporation) && step.auctioning_corporation
                           step.auctioning_corporation
                         elsif step.respond_to?(:auctioning)
                           step.auctioning
                         end
          selected_id = Lib::Storage['selected_bid_corp']
          selected_corp = @game.corporations.find { |c| c.id.to_s == selected_id.to_s } if selected_id
          corporation = auction_corp || selected_corp
          return nil unless corporation

          min_bid = if step.respond_to?(:min_bid)
                      begin
                        step.min_bid(corporation)
                      rescue ArgumentError
                        step.min_bid
                      rescue StandardError
                        100
                      end
                    else
                      100
                    end
          min_bid = min_bid.to_i
          min_bid = 0 if min_bid.negative?

          max_bid = if step.respond_to?(:max_bid)
                      begin
                        step.max_bid(entity, corporation)
                      rescue ArgumentError
                        begin
                          step.max_bid(entity)
                        rescue StandardError
                          entity.respond_to?(:cash) ? entity.cash.to_i : 400
                        end
                      rescue StandardError
                        entity.respond_to?(:cash) ? entity.cash.to_i : 400
                      end
                    else
                      entity.respond_to?(:cash) ? entity.cash.to_i : 400
                    end
          max_bid = max_bid.to_i
          max_bid = min_bid if max_bid < min_bid

          price_key = "bid_price_#{corporation.id}"
          stored_price = Lib::Storage[price_key]
          current_bid = stored_price.nil? ? min_bid : stored_price.to_i
          current_bid = [current_bid, max_bid].min
          set_price = lambda do |value, clamp: true|
            val = value.to_i
            if clamp
              val = min_bid if val < min_bid
              val = max_bid if val > max_bid
            elsif val > max_bid
              val = max_bid
            end
            Lib::Storage[price_key] = val
            update
          end

          place_bid = lambda do
            price = current_bid.to_i
            next unless actions.include?('bid') && price >= min_bid && price <= max_bid && (price % 5).zero?

            action = Engine::Action::Bid.new(entity, corporation: corporation, price: price)
            Lib::Storage['selected_bid_corp'] = nil unless auction_corp
            Lib::Storage[price_key] = nil
            process_action(action)
          end

          pass_auction = lambda do
            Lib::Storage[price_key] = nil
            process_action(Engine::Action::Pass.new(entity))
          end

          cancel = lambda do
            Lib::Storage['selected_bid_corp'] = nil
            Lib::Storage[price_key] = nil
            update
          end

          button_style = {
            height: '1.85rem',
            padding: '0 9px',
            fontSize: '0.85rem',
            fontWeight: 'bold',
            border: '1px solid #cbd5e1',
            borderRadius: '4px',
            backgroundColor: '#ffffff',
            color: '#0f172a',
            cursor: 'pointer',
          }

          card = render_major_railcard(
            corporation,
            nil,
            ['major-railcard'],
            "cmd_stock_bid_#{corporation.id}"
          )

          children = [card]

          if actions.include?('bid')
            minus_disabled = current_bid <= min_bid
            plus_disabled = current_bid + 5 > max_bid
            bid_disabled = current_bid < min_bid || current_bid > max_bid || (current_bid % 5) != 0
            children << h(:button, {
                            attrs: { disabled: minus_disabled },
                            style: button_style.merge(cursor: minus_disabled ? 'not-allowed' : 'pointer', color: minus_disabled ? '#94a3b8' : '#0f172a'),
                            on: minus_disabled ? {} : { click: -> { set_price.call(current_bid - 5, clamp: true) } },
                          }, '-5')
            children << h(:input, {
                            attrs: {
                              type: 'number',
                              min: min_bid,
                              max: max_bid,
                              step: 5,
                              value: current_bid.to_s,
                              inputmode: 'numeric',
                              'aria-label': 'Bid amount',
                            },
                            style: {
                              width: '5.5rem',
                              height: '1.85rem',
                              boxSizing: 'border-box',
                              fontFamily: FONT_MONEY,
                              color: COLOR_MONEY,
                              fontSize: '1rem',
                              fontWeight: 'bold',
                              textAlign: 'right',
                              padding: '0 6px',
                              border: '1px solid #cbd5e1',
                              borderRadius: '4px',
                            },
                            on: {
                              input: ->(event) { set_price.call(`#{event}.target.value`, clamp: false) },
                              change: ->(event) { set_price.call(`#{event}.target.value`, clamp: true) },
                              keydown: ->(event) { place_bid.call if `#{event}.key` == 'Enter' },
                            },
                          })
            children << h(:button, {
                            attrs: { disabled: plus_disabled },
                            style: button_style.merge(cursor: plus_disabled ? 'not-allowed' : 'pointer', color: plus_disabled ? '#94a3b8' : '#0f172a'),
                            on: plus_disabled ? {} : { click: -> { set_price.call(current_bid + 5, clamp: true) } },
                          }, '+5')
            children << h(:button, {
                            attrs: { disabled: bid_disabled },
                            style: button_style.merge(
                              backgroundColor: bid_disabled ? '#94a3b8' : '#2563eb',
                              color: '#ffffff',
                              border: bid_disabled ? '1px solid #94a3b8' : '1px solid #1d4ed8',
                              cursor: bid_disabled ? 'not-allowed' : 'pointer',
                            ),
                            on: bid_disabled ? {} : { click: place_bid },

                          }, "Bid on #{corporation.name} (#{@game.format_currency(current_bid)})")
          end

          if auction_corp && actions.include?('pass')
            children << h(:button, {
                            style: button_style.merge(backgroundColor: '#dc2626', color: '#ffffff', border: '1px solid #b91c1c'),
                            on: { click: pass_auction },
                          }, 'Pass')
          elsif !auction_corp
            children << h(:button, {
                            style: button_style.merge(backgroundColor: '#f1f5f9', color: '#64748b'),
                            on: { click: cancel },
                          }, 'Cancel')
          end

          row_label = auction_corp ? "Bid on #{corporation.name}:" : 'Opening Bid:'
          render_action_row(row_label, children)
        end

        def render_offer_for_sale_step(step, entity, actions)
          return nil unless step && entity && actions.include?('assign')

          offer = begin
            step.merger_auto_pass_entity if step.respond_to?(:merger_auto_pass_entity)
          rescue StandardError
            nil
          end
          return nil unless offer.respond_to?(:corporation?) && offer&.corporation?

          offer_card = render_major_railcard(
            offer,
            -> { process_action(Engine::Action::Assign.new(entity, target: offer)) },
            %w[major-railcard action-buy clickable],
            "cmd_offer_for_sale_#{offer.id}"
          )

          instruction = h(:span, {
                            style: {
                              color: '#334155',
                              fontSize: '0.86rem',
                              lineHeight: '1.25',
                              whiteSpace: 'normal',
                            },
                          }, "Choose whether to place #{offer.name} into the acquisition auction.")

          offer_button = h(:button, {
                             style: {
                               height: '1.85rem',
                               padding: '0 12px',
                               fontSize: '0.85rem',
                               fontWeight: 'bold',
                               backgroundColor: '#dc2626',
                               color: '#ffffff',
                               border: '1px solid #b91c1c',
                               borderRadius: '4px',
                               cursor: 'pointer',
                               boxShadow: '0 1px 2px rgba(0,0,0,0.12)',
                               whiteSpace: 'nowrap',
                             },
                             on: {
                               click: -> { process_action(Engine::Action::Assign.new(entity, target: offer)) },
                             },
                           }, 'Offer for Sale')

          h(:div, {
              style: {
                display: 'flex',
                flexDirection: 'column',
                gap: '0.35rem',
                width: '100%',
                alignItems: 'flex-start',
              },
            }, [
              render_action_row('Corporation:', [offer_card, instruction]),
              render_action_row('Decision:', [offer_button]),
            ])
        end

        def remember_card_transfer(kind:, item_id:, source_type:, source_id: nil, variant: nil, source_selector: nil)
          transfer = {
            kind: kind.to_s,
            item_id: item_id.to_s,
            source_type: source_type.to_s,
            source_id: source_id&.to_s,
            variant: variant&.to_s,
          }

          %x{
            if (typeof window !== 'undefined') {
              window._railcard_last_transfer_time = Date.now();
              window._railcard_pending_transfer = #{transfer};

              var selector = String(#{source_selector} || '').trim();

              if (selector) {
                window._railcard_pending_source = selector;

                var el = null;
                var dashboardRoot = document.getElementById('viz-master-frame');

                if (selector.charAt(0) === '#') {
                  var spaceIdx = selector.indexOf(' ');
                  var rawId = spaceIdx === -1 ? selector.substring(1) : selector.substring(1, spaceIdx);
                  el = document.getElementById(rawId);
                }

                if (!el) {
                  try {
                    el = dashboardRoot ? dashboardRoot.querySelector(selector) : null;
                  } catch (err) {
                    el = null;
                  }
                }

                if (el) {
                  var card = (el.matches && el.matches('.game-card')) ? el : (el.querySelector ? el.querySelector('.game-card') : null);

                  if (!card || card.id === 'bank' || card.id === 'extra_cards') {
                    window._railcard_pending_source_rect = null;
                    return;
                  }

                  var r = card.getBoundingClientRect();
                  window._railcard_pending_source_rect = {
                    left: r.left,
                    top: r.top,
                    width: r.width,
                    height: r.height
                  };
                }
              }
            }
          }
        end

        def remaining_subsidiary_cost(step, entity)
          return nil unless step

          %i[remaining remaining_cash remaining_cost needed_cash cash_owed cash_needed cost amount].each do |m|
            next unless step.respond_to?(m)

            val = begin
              step.send(m)
            rescue ArgumentError
              begin; step.send(m, entity); rescue StandardError; nil; end
            rescue StandardError
              nil
            end
            return val.to_i if val.is_a?(Numeric)
          end

          if step.respond_to?(:winning_bid) && step.winning_bid
            wb = step.winning_bid
            bid_val = wb.respond_to?(:price) ? wb.price : wb.to_i
            corp = step.respond_to?(:corporation) ? step.corporation : nil
            assigned_val = corp&.companies ? corp.companies.sum { |c| c.value || 0 } : 0
            return [bid_val - assigned_val, 0].max
          end

          nil
        end

        # --- START FIX ---
        def render_assign_step(step, entity, actions)
          return nil unless step && entity

          # 1. Check for Hex Assignments (e.g. 18Uruguay Farm / Delivery hexes, Steamboat / Bridge hexes)
          hex_targets = []
          if step.respond_to?(:available_hex)
            Array(@game.hexes).each do |hex|
              hex_targets << hex if step.available_hex(entity, hex)
            rescue StandardError
            end
          end

          # 2. Check for Assignable Corporations
          corp_targets = []
          if step.respond_to?(:assignable_corporations)
            begin
              corp_targets.concat(Array(step.assignable_corporations(entity)))
            rescue ArgumentError
              begin; corp_targets.concat(Array(step.assignable_corporations)); rescue StandardError; end
            rescue StandardError
            end
          end

          rows = []

          if hex_targets.any?
            hex_buttons = hex_targets.map do |hex|
              hex_label = hex.respond_to?(:location_name) && hex.location_name && !hex.location_name.to_s.empty? ? "#{hex.name} (#{hex.location_name})" : hex.name.to_s
              h(:button, {
                  style: {
                    height: '1.85rem',
                    padding: '0 10px',
                    fontSize: '0.84rem',
                    fontWeight: 'bold',
                    backgroundColor: '#0891b2',
                    color: '#ffffff',
                    border: '1px solid #0e7490',
                    borderRadius: '4px',
                    cursor: 'pointer',
                  },
                  on: {
                    mouseenter: lambda {
                                  `window.highlightMapHexes && window.highlightMapHexes([#{hex.name}])`
                                  nil
                                },
                    mouseleave: lambda {
                                  `window.clearMapHexHighlights && window.clearMapHexHighlights()`
                                  nil
                                },
                    click: lambda {
                      `window.clearMapHexHighlights && window.clearMapHexHighlights()`
                      process_action(Engine::Action::Assign.new(entity, target: hex))
                    },
                  },
                }, "📍 #{hex_label}")
            end
            rows << render_action_row('Assign Hex:', hex_buttons)
          end

          if corp_targets.any?
            corp_cards = corp_targets.compact.uniq.map do |corp|
              render_major_railcard(
                corp,
                -> { process_action(Engine::Action::Assign.new(entity, target: corp)) },
                %w[major-railcard action-buy clickable],
                "cmd_assign_corp_#{corp.id}"
              )
            end
            rows << render_action_row('Assign To:', corp_cards)
          end

          return h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.35rem', width: '100%' } }, rows) if rows.any?

          # 3. Subsidiary / Private Company Assignments
          player = if entity.respond_to?(:player?) && entity.player?
                     entity
                   elsif entity.respond_to?(:owner) && entity.owner&.player?
                     entity.owner
                   else
                     active_player || entity
                   end
          return nil unless player

          assignable = if step.respond_to?(:available_subsidiaries)
                         begin; step.available_subsidiaries(player); rescue ArgumentError; step.available_subsidiaries; rescue StandardError; nil; end
                       elsif step.respond_to?(:companies)
                         begin; step.companies(player); rescue ArgumentError; step.companies; rescue StandardError; nil; end
                       elsif step.respond_to?(:assignable_companies)
                         begin; step.assignable_companies(player); rescue ArgumentError; step.assignable_companies; rescue StandardError; nil; end
                       elsif step.respond_to?(:available_companies)
                         begin; step.available_companies(player); rescue ArgumentError; step.available_companies; rescue StandardError; nil; end
                       end
          assignable ||= (player.respond_to?(:companies) ? player.companies : [])
          assignable = (assignable || []).reject { |c| c.respond_to?(:closed?) && c.closed? }

          remaining_cost = remaining_subsidiary_cost(step, player)

          items = []
          if remaining_cost
            items << h(:div, {
                         style: {
                           display: 'inline-flex',
                           alignItems: 'center',
                           gap: '0.3rem',
                           padding: '0 8px',
                           height: '1.85rem',
                           backgroundColor: '#f1f5f9',
                           border: '1px solid #cbd5e1',
                           borderRadius: '4px',
                           fontSize: '0.85rem',
                           fontWeight: 'bold',
                           color: '#334155',
                           whiteSpace: 'nowrap',
                         },
                       }, [
              h(:span, 'Cash Due:'),
              h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontSize: '1rem' } }, @game.format_currency(remaining_cost)),
            ])
          end

          assignable.each do |c|
            c_val = c.respond_to?(:value) ? c.value : 0
            click_handler = -> { process_action(Engine::Action::Assign.new(player, target: c)) }
            card_text = (c.sym || c.name).to_s
            tooltip = build_company_tooltip(c)
            wrapper_classes = tooltip ? %w[cmd-company-wrapper status-company-wrapper] : nil

            card = render_railcard(
              card_text,
              %w[game-card action-buy clickable],
              click_handler,
              tooltip,
              nil,
              "cmd_assign_company_#{c.id}",
              wrapper_classes,
              entity: c
            )

            items << h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.3rem', margin: '0 0.2rem' } }, [
              card,
              h(:span, {
                  style: {
                    fontFamily: FONT_MONEY,
                    color: COLOR_MONEY,
                    fontWeight: 'bold',
                    fontSize: '0.85rem',
                    whiteSpace: 'nowrap',
                  },
                }, @game.format_currency(c_val)),
            ])
          end

          if assignable.empty?
            items << h(:span, { style: { fontStyle: 'italic', color: '#64748b', fontSize: '0.85rem' } }, 'No privates available to assign')
          end

          if actions.include?('pass') && !emergency_train_sale_context?(step, entity)
            ok_text = remaining_cost&.positive? ? "OK (Pay #{@game.format_currency(remaining_cost)} Cash)" : 'OK (Done)'
            items << h(:button, {
                         style: {
                           padding: '0 12px',
                           height: '1.85rem',
                           fontSize: '0.85rem',
                           fontWeight: 'bold',
                           backgroundColor: '#2563eb',
                           color: '#ffffff',
                           border: '1px solid #1d4ed8',
                           borderRadius: '4px',
                           cursor: 'pointer',
                           boxShadow: '0 1px 2px rgba(0,0,0,0.1)',
                           display: 'inline-flex',
                           alignItems: 'center',
                           justifyContent: 'center',
                           lineHeight: '1',
                           marginLeft: '0.4rem',
                           whiteSpace: 'nowrap',
                         },
                         on: { click: -> { process_action(Engine::Action::Pass.new(player)) } },
                       }, ok_text)
          end

          label = step_description(step) || 'Assign Privates'
          label = "#{label}:" unless label.end_with?(':')

          render_action_row(label, items)
        end
        # --- END FIX ---

        def render_acquisition_step(step, entity, actions)
          return nil unless step && entity && actions.include?('bid')

          target = nil
          %i[target auctioning corporation target_corporation acquired_corp offered_corporation].each do |m|
            next unless step.respond_to?(m)

            val = begin; step.send(m); rescue StandardError; nil; end
            if val && (val.is_a?(Engine::Corporation) || (val.respond_to?(:corporation?) && val.corporation?))
              target = val
              break
            end
          end

          if !target && step.respond_to?(:targets)
            t_list = begin; step.targets; rescue StandardError; []; end
            target = t_list&.first
          end

          if !target && step.respond_to?(:corporations)
            c_list = begin; step.corporations; rescue StandardError; []; end
            target = c_list.find { |c| (c.respond_to?(:receivership?) && c.receivership?) || c.share_price&.price&.zero? } || c_list.first
          end

          return nil unless target

          potential_buyers = []
          %i[potential_buyers eligible_buyers buyers purchasers bidders mergeable_candidates mergeable].each do |m|
            next unless step.respond_to?(m)

            val = begin
              step.send(m, target)
            rescue ArgumentError
              begin; step.send(m); rescue StandardError; nil; end
            rescue StandardError
              nil
            end
            if val.is_a?(Array) && val.any?
              potential_buyers = val.reject { |b| b == target }
              break if potential_buyers.any?
            end
          end

          if potential_buyers.empty? && step.respond_to?(:entities)
            ents = begin; step.entities; rescue StandardError; []; end
            potential_buyers = ents.select { |e| e.respond_to?(:corporation?) && e.corporation? && e != target }
          end

          if potential_buyers.empty? && step.respond_to?(:corporations)
            corps = begin; step.corporations; rescue StandardError; []; end
            potential_buyers = corps.reject { |c| c == target }
          end

          if potential_buyers.empty?
            all_corps = @game.respond_to?(:corporations) ? @game.corporations : []
            potential_buyers = all_corps.select do |c|
              next false if c == target
              next false if c.respond_to?(:closed?) && c.closed?

              actions_for(c).include?('bid')
            end
          end

          potential_buyers = potential_buyers.uniq

          p = active_player || (entity.respond_to?(:player?) && entity.player? ? entity : entity&.owner)
          player_buyers = potential_buyers.select { |b| b.owner == p }

          selected_buyer_id = Lib::Storage["acq_buyer_#{target.id}"]
          selected_buyer = player_buyers.find { |b| b.id.to_s == selected_buyer_id.to_s } || player_buyers.first || potential_buyers.first

          is_corp_buyer = selected_buyer.respond_to?(:corporation?) && selected_buyer&.corporation? && selected_buyer != target

          min_bid = if step.respond_to?(:min_bid)
                      begin
                        step.min_bid(target)
                      rescue ArgumentError
                        step.min_bid
                      rescue StandardError
                        10
                      end
                    else
                      10
                    end
          min_bid = min_bid.to_i

          max_bid = if is_corp_buyer && step.respond_to?(:max_bid)
                      begin
                        step.max_bid(p, selected_buyer)
                      rescue ArgumentError
                        begin; step.max_bid(selected_buyer); rescue StandardError; nil; end
                      rescue StandardError
                        nil
                      end
                    elsif step.respond_to?(:max_bid)
                      begin
                        step.max_bid(p || entity, target)
                      rescue ArgumentError
                        begin; step.max_bid(p || entity); rescue StandardError; nil; end
                      rescue StandardError
                        nil
                      end
                    end

          max_bid ||= if is_corp_buyer
                        selected_buyer.cash
                      elsif p.respond_to?(:cash)
                        p.cash
                      else
                        (entity.respond_to?(:cash) ? entity.cash : 1000)
                      end

          max_bid = [max_bid.to_i, min_bid].max

          inc = if step.respond_to?(:min_increment)
                  begin; step.min_increment; rescue StandardError; 10; end
                elsif step.respond_to?(:increment)
                  begin; step.increment; rescue StandardError; 10; end
                else
                  10
                end
          inc = 10 if inc.nil? || inc.to_i <= 0
          inc = inc.to_i

          price_key = "acq_bid_price_#{target.id}"
          stored_price = Lib::Storage[price_key]
          current_bid = stored_price.nil? ? min_bid : stored_price.to_i
          current_bid = [current_bid, max_bid].min.to_i

          set_price = lambda do |val, clamp: true|
            v = val.to_i
            if clamp
              v = min_bid if v < min_bid
              v = max_bid if v > max_bid
            elsif v > max_bid
              v = max_bid
            end
            Lib::Storage[price_key] = v
            update
          end

          place_bid = lambda do
            price = current_bid.to_i
            next unless price >= min_bid && price <= max_bid

            action = Engine::Action::Bid.new(p || entity, corporation: target, price: price)
            Lib::Storage[price_key] = nil
            process_action(action)
          end

          button_style = {
            height: '1.85rem',
            padding: '0 9px',
            fontSize: '0.85rem',
            fontWeight: 'bold',
            border: '1px solid #cbd5e1',
            borderRadius: '4px',
            backgroundColor: '#ffffff',
            color: '#0f172a',
            cursor: 'pointer',
          }

          minus_disabled = current_bid <= min_bid
          plus_disabled = current_bid + inc > max_bid
          bid_disabled = current_bid < min_bid || current_bid > max_bid
          minus_btn = h(:button, {
                          attrs: { disabled: minus_disabled },
                          style: button_style.merge(cursor: minus_disabled ? 'not-allowed' : 'pointer', color: minus_disabled ? '#94a3b8' : '#0f172a'),
                          on: minus_disabled ? {} : { click: -> { set_price.call(current_bid - inc) } },
                        }, "-#{inc}")

          plus_btn = h(:button, {
                         attrs: { disabled: plus_disabled },
                         style: button_style.merge(cursor: plus_disabled ? 'not-allowed' : 'pointer', color: plus_disabled ? '#94a3b8' : '#0f172a'),
                         on: plus_disabled ? {} : { click: -> { set_price.call(current_bid + inc) } },
                       }, "+#{inc}")

          price_display = h(:input, {
                              attrs: {
                                type: 'number',
                                min: min_bid,
                                max: max_bid,
                                step: inc,
                                value: current_bid.to_s,
                                inputmode: 'numeric',
                                'aria-label': 'Bid amount',
                              },
                              style: {
                                width: '5.5rem',
                                height: '1.85rem',
                                boxSizing: 'border-box',
                                fontFamily: FONT_MONEY,
                                color: COLOR_MONEY,
                                fontSize: '1rem',
                                fontWeight: 'bold',
                                textAlign: 'right',
                                padding: '0 6px',
                                border: '1px solid #cbd5e1',
                                borderRadius: '4px',
                              },
                              on: {
                                input: ->(event) { set_price.call(`#{event}.target.value`, clamp: false) },
                                change: ->(event) { set_price.call(`#{event}.target.value`, clamp: true) },
                                keydown: ->(event) { place_bid.call if `#{event}.key` == 'Enter' },
                              },
                            })
          submit_btn = h(:button, {
                           attrs: { disabled: bid_disabled },
                           style: button_style.merge(
                             backgroundColor: bid_disabled ? '#94a3b8' : '#2563eb',
                             color: '#ffffff',
                             border: bid_disabled ? '1px solid #94a3b8' : '1px solid #1d4ed8',
                             cursor: bid_disabled ? 'not-allowed' : 'pointer',
                           ),
                           on: bid_disabled ? {} : { click: place_bid },
                         }, 'Place Bid')

          target_badge = render_major_railcard(
            target,
            nil,
            ['major-railcard'],
            "cmd_acquisition_target_#{target.id}"
          )

          row1 = render_action_row('Company for sale:', [
            target_badge,
            minus_btn,
            price_display,
            plus_btn,
            submit_btn,
          ])

          buyer_badges = if potential_buyers.any?
                           potential_buyers.map do |b|
                             is_selected = (b == selected_buyer)
                             card_classes = %w[game-card]

                             is_clickable = player_buyers.size > 1 && player_buyers.include?(b)

                             if is_clickable
                               card_classes << 'action-buy' if is_selected
                               card_classes << 'clickable'
                             end

                             click_cb = if is_clickable
                                          lambda {
                                            Lib::Storage["acq_buyer_#{target.id}"] = b.id
                                            update
                                          }
                                        end

                             badge_wrapper = render_major_railcard(
                               b,
                               click_cb,
                               card_classes.map { |cls| cls == 'game-card' ? 'major-railcard' : cls },
                               "cmd_acquisition_buyer_#{b.id}"
                             )

                             b_cash = b.respond_to?(:cash) ? @game.format_currency(b.cash) : ''
                             h(:div, { style: { display: 'inline-flex', alignItems: 'center', gap: '0.25rem', margin: '0 0.2rem' } }, [
                               badge_wrapper,
                               (h(:span, { style: { fontFamily: FONT_MONEY, color: COLOR_MONEY, fontSize: '0.82rem', fontWeight: 'bold' } }, b_cash) unless b_cash.empty?),
                             ].compact)
                           end
                         else
                           [h(:span, { style: { fontStyle: 'italic', color: '#64748b', fontSize: '0.85rem' } }, 'None')]
                         end

          row2 = render_action_row('Potential buyers:', buyer_badges)

          h(:div, {
              style: {
                display: 'flex',
                flexDirection: 'column',
                gap: '0.35rem',
                width: '100%',
                alignItems: 'flex-start',
              },
            }, [row1, row2].compact)
        end

        # --- START FIX ---
        def render_ground_truth_actions(actions, step)
          return h(:div) if @game.finished

          acting_entity = current_entity || step&.current_entity

          if emergency_train_sale_context?(step, acting_entity)
            emerg_rows = []
            if raw_step_entity
              issue_row = render_issue_shares(step, raw_step_entity)
              emerg_rows << issue_row if issue_row
            end
            sell_row = render_player_sell_shares(step, acting_entity)
            emerg_rows << sell_row if sell_row
            if raw_step_entity && actions_for(raw_step_entity).include?('buy_train')
              train_row = render_buyable_trains(step, raw_step_entity)
              emerg_rows << train_row if train_row
            end
            return h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.3rem', width: '100%' } }, emerg_rows.compact) if emerg_rows.any?
          end

          return h(UpgradeOrDiscardTrains) if actions.include?('discard_train') && actions.include?('swap_train')

          if actions.include?('discard_train') && (actions & %w[lay_tile place_token run_routes dividend buy_train merge convert bid take_loan payoff_loan]).empty?
            discard_node = render_discard_trains(step, acting_entity)
            return discard_node if discard_node
          end

          if actions.include?('select_multiple_companies')
            multi_node = render_select_multiple_companies_step(step, acting_entity, actions)
            return multi_node if multi_node
          end

          if actions.include?('destination_connection')
            dest_node = render_destination_connection_step(step, acting_entity, actions)
            return dest_node if dest_node
          end

          is_acquisition = actions.include?('bid') && (
             @game.round.class.name =~ /Acquisition|Merger/i ||
             step&.class&.name =~ /Acquire|Acquisition/i ||
             (step_description(step) =~ /Acquire/i)
           )
          if actions.include?('assign') && step&.class&.name =~ /Acquire|Acquisition/i
            offer_node = render_offer_for_sale_step(step, acting_entity, actions)
            return offer_node if offer_node
          end
          if is_acquisition
            acq_node = render_acquisition_step(step, acting_entity, actions)
            return acq_node if acq_node
          end

          if actions.include?('par')
            pending_corp = resolve_pending_par_corporation(step, acting_entity)
            return render_par_step(step, acting_entity, pending_corp) if pending_corp
          end

          is_stock_round = (@game.round.respond_to?(:stock?) && @game.round.stock?) ||
                           @game.round.is_a?(Engine::Round::Stock)

          is_draft_or_auction = !is_stock_round && (
                                   (step.respond_to?(:auctioning) && step&.auctioning) ||
                                   (!actions.include?('par') && (
                                     (step&.class&.name =~ /Waterfall|Draft|Auction|Initial/i) ||
                                     (step_description(step) =~ /Draft|Auction/i) ||
                                     (@game.respond_to?(:round) && @game.round.class.name =~ /Draft|Auction/i)
                                   ))
                                 )
          if is_draft_or_auction
            is_draft_round =
              step&.class&.name.to_s =~ /Draft/i ||
              @game.round.class.name.to_s =~ /Draft/i ||
              (step.respond_to?(:draft?) && step.draft?)

            return h(:div) if is_draft_round

            return render_draft_and_auction_step(step, acting_entity, actions)
          end

          case @game.round
          when Engine::Round::Stock
            if actions.include?('assign')
              render_assign_step(step, acting_entity, actions)
            elsif actions.include?('choose')
              render_generic_choice(step, acting_entity)
            else
              stock_components = []

              if actions.include?('sell_shares') && step.respond_to?(:must_sell?) && (begin; step.must_sell?(acting_entity); rescue StandardError; false; end)
                forced_sell_row = render_player_sell_shares(step, acting_entity, label_override: 'Must Sell:')
                stock_components << forced_sell_row if forced_sell_row
              end

              if actions.include?('bid') || (step.respond_to?(:auctioning) && step&.auctioning)
                bidding_row = render_stock_bidding(step, acting_entity, actions)
                stock_components << bidding_row if bidding_row
              end

              if (actions & %w[buy_company buy_companies]).any?
                stock_buy_comp = render_buyable_companies(step, acting_entity)
                stock_components << stock_buy_comp if stock_buy_comp
              end

              if actions.include?('special_buy')
                special_buy_row = render_special_buy_step(step, acting_entity, actions)
                stock_components << special_buy_row if special_buy_row
              end

              if actions.include?('merge') || actions.include?('convert')
                stock_merge_row = render_merger_step(step, acting_entity, actions)
                stock_components << stock_merge_row if stock_merge_row
              end

              corporate_action_entities.each do |corp_ent, _corp_acts|
                corp_step = active_step_for(corp_ent) || step
                issue_node = render_issue_shares(corp_step, corp_ent)
                stock_components << issue_node if issue_node
              end

              if (%w[take_loan payoff_loan payoff_debt] & actions).any?
                loan_row = render_loan_actions(step, acting_entity, actions)
                stock_components << loan_row if loan_row
              end

              if (%w[payoff_player_debt payoff_player_debt_partial] & actions).any?
                debt_row = render_player_debt_actions(step, acting_entity, actions)
                stock_components << debt_row if debt_row
              end

              if actions.include?('split')
                split_row = render_split_actions(step, acting_entity, actions)
                stock_components << split_row if split_row
              end

              if actions.include?('offer') || actions.include?('respond')
                offer_row = render_offer_and_respond_step(step, acting_entity, actions)
                stock_components << offer_row if offer_row
              end

              reminder = render_stock_possibility_reminder(actions)
              stock_components.unshift(reminder) if reminder

              handled_stock_actions = %w[
                buy_shares sell_shares par bid move_bid blind_bid pass undo redo
                buy_company buy_companies sell_company merge convert choose choose_ability assign special_buy
                short short_shares split
                issue issue_shares reissue reissue_shares corporate_sell_shares
                redeem redeem_shares corporate_buy_shares
                take_loan payoff_loan payoff_debt payoff_player_debt payoff_player_debt_partial
                offer respond
              ]
              unhandled_stock = unhandled_actions(actions, handled_stock_actions)
              if unhandled_stock.any?
                stock_components << render_generic_fallback(
                  step,
                  acting_entity,
                  unhandled_stock
                )
              end

              h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.15rem', width: '100%' } }, stock_components.compact)
            end
          when Engine::Round::Operating
            is_pure_merger_step = step.class.name =~ /Merge/i ||
                                   (actions.include?('merge') && (actions & %w[lay_tile place_token run_routes dividend buy_train]).empty?)

            if is_pure_merger_step
              merger_items = [
                render_merger_step(step, acting_entity, actions),
                render_loan_actions(step, acting_entity, actions),
              ].compact
              h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.15rem', width: '100%', alignItems: 'flex-start' } }, merger_items)
            else
              components = []
              convert_track = step.respond_to?(:conversion?) && step&.conversion?
              loans_rendered = false

              if actions.include?('choose')
                choice_item = render_generic_choice(step, acting_entity)
                components << choice_item if choice_item
              end

              if actions.include?('assign')
                assign_item = render_assign_step(step, acting_entity, actions)
                components << assign_item if assign_item
              end

              if actions.include?('special_buy')
                sb_node = render_special_buy_step(step, acting_entity, actions)
                components << (sb_node || h(SpecialBuy))
              end

              components << h(TrackConversion) if actions.include?('run_routes') && convert_track
              if actions.include?('convert')
                conv_node = render_merger_step(step, acting_entity, ['convert'])
                components << (conv_node || h(Convert))
              end
              components << h(SwitchTrains) if actions.include?('switch_trains')
              components << h(ReassignTrains) if actions.include?('reassign_trains')
              components << h(DoubleHeadTrains) if actions.include?('double_head_trains')
              components << h(CombinedTrains) if actions.include?('combined_trains')
              components << render_buy_tokens(step, acting_entity) if actions.include?('buy_token')

              rendered_issue_entities = []
              corporate_action_entities.each do |action_entity, _entity_actions|
                action_step = active_step_for(action_entity) || step
                issue_node = render_issue_shares(action_step, action_entity)
                if issue_node
                  components << issue_node
                  rendered_issue_entities << action_entity
                end
              end

              op_entity = acting_entity

              if actions.include?('buy_train') || actions.include?('sell_train')
                if (actions.include?('sell_shares') || actions.include?('buy_shares')) && !rendered_issue_entities.include?(op_entity)
                  components << if op_entity.respond_to?(:player?) && op_entity.player?
                                  render_player_sell_shares(step, op_entity)
                                else
                                  render_issue_shares(step, op_entity)
                                end
                  rendered_issue_entities << op_entity
                end
              elsif actions.include?('buy_power')
                if actions.include?('sell_shares') && !rendered_issue_entities.include?(op_entity)
                  components << render_issue_shares(step, op_entity)
                  rendered_issue_entities << op_entity
                end
                components << h(BuyPower)
              elsif actions.include?('borrow_train')
                components << h(BorrowTrain)
              elsif step.respond_to?(:cash_crisis?) && step&.cash_crisis?
                components << if actions.include?('sell_shares') && op_entity.respond_to?(:player?) && op_entity.player?
                                render_player_sell_shares(step, op_entity, label_override: 'Cash Crisis Sale:')
                              else
                                h(CashCrisis)
                              end
                loans_rendered = true if (%w[take_loan payoff_loan] & actions).any?
              elsif (actions.include?('buy_shares') || actions.include?('sell_shares')) &&
                    corporation_or_minor?(op_entity) &&
                    !rendered_issue_entities.include?(op_entity)

                price_protection = begin
                  step.price_protection if step.respond_to?(:price_protection)
                rescue StandardError
                  nil
                end

                price_protection_corporation =
                  if price_protection.respond_to?(:corporation)
                    price_protection.corporation
                  elsif corporation_or_minor?(price_protection)
                    price_protection
                  end

                if price_protection_corporation
                  components << h(Corporation, corporation: price_protection_corporation)
                  components << h(BuySellShares, corporation: price_protection_corporation)
                elsif @game.corporations_can_ipo?
                  components << h(CorporateBuySellShares)
                elsif (%w[issue_shares reissue_shares reissue redeem redeem_shares] & actions).none? && !rendered_issue_entities.include?(op_entity)
                  components << render_issue_shares(step, op_entity)
                  rendered_issue_entities << op_entity
                end

                if actions.include?('buy_shares') &&
                   !actions.include?('run_routes') &&
                   corporation_or_minor?(op_entity) &&
                   !rendered_issue_entities.include?(op_entity)
                  components << (render_issue_shares(step, op_entity) || h(CorporateBuyShares))
                end
              elsif actions.include?('corporate_sell_shares') && !rendered_issue_entities.include?(op_entity)
                components << (render_issue_shares(step, op_entity) || h(CorporateSellShares))
              elsif actions.include?('swap_train')
                components << h(SwapTrain)
              elsif actions.include?('buy_corporation')
                if corporation_or_minor?(op_entity)
                  components << h(BuyCorporation)
                else
                  fallback_item = render_generic_fallback(step, op_entity, actions)
                  components << fallback_item if fallback_item
                end
              end

              if actions.include?('scrap_train') || actions.include?('surrender_train') || actions.include?('surrender')
                components << render_surrender_trains(actions, step, op_entity)
              end
              components << render_loan_actions(step, op_entity, actions) if !loans_rendered && (%w[take_loan payoff_loan] & actions).any?
              components << h(ViewMergeOptions, corporation: op_entity) if actions.include?('view_merge_options')

              if actions.include?('bankrupt')
                corp_ent = raw_step_entity || op_entity
                player = corp_ent&.player? ? corp_ent : corp_ent&.owner

                show_bankrupt = false
                if step.respond_to?(:must_buy_train?) && step&.must_buy_train?(corp_ent)
                  show_bankrupt = @game.respond_to?(:can_go_bankrupt?) ? @game.can_go_bankrupt?(player, corp_ent) : true
                elsif @game.round.respond_to?(:stock?) && @game.round.stock? && step.respond_to?(:must_sell?) && step&.must_sell?(player)
                  show_bankrupt = true
                end

                if show_bankrupt
                  b_options = @game.respond_to?(:bankruptcy_options) ? @game.bankruptcy_options(player) : []

                  if b_options.empty?
                    components << h(:button, {
                                      style: { width: '100%', padding: '0.5rem', backgroundColor: '#dc3545', color: 'white', fontWeight: 'bold', border: 'none', borderRadius: '4px', cursor: 'pointer' },
                                      on: { click: -> { process_action(Engine::Action::Bankrupt.new(corp_ent)) } },
                                    }, 'Declare Bankruptcy')
                  else
                    b_options.each do |opt|
                      btn_text = @game.respond_to?(:bankruptcy_button_text) ? @game.bankruptcy_button_text(opt) : 'Declare Bankruptcy'
                      components << h(:button, {
                                        style: { width: '100%', padding: '0.5rem', backgroundColor: '#dc3545', color: 'white', fontWeight: 'bold', border: 'none', borderRadius: '4px', cursor: 'pointer', marginBottom: '0.2rem' },
                                        on: { click: -> { process_action(Engine::Action::Bankrupt.new(corp_ent, option: opt)) } },
                                      }, btn_text)
                    end
                  end
                end
              end

              step_actions = step.respond_to?(:current_actions) ? (step.current_actions || []) : []
              player_actions = active_player ? actions_for(active_player) : []
              all_actions_here = (actions + step_actions + player_actions).compact.map(&:to_s).uniq

              can_buy_companies = (all_actions_here & %w[buy_company buy_companies]).any? ||
                                  (step.respond_to?(:buyable_companies) && step.buyable_companies(op_entity)&.any?) ||
                                  (step.respond_to?(:can_buy_company?) && @game.companies.any? { |c| step.can_buy_company?(op_entity, c) })

              components << render_buyable_companies(step, op_entity) if can_buy_companies
              components << render_buyable_trains(step, raw_step_entity || op_entity) if actions.include?('buy_train') || actions.include?('sell_train')
              components << render_discard_trains(step, op_entity) if actions.include?('discard_train')
              components << render_loan_actions(step, op_entity, actions) if !loans_rendered && (actions.include?('payoff_debt') || (op_entity.respond_to?(:player) && op_entity.player && actions_for(op_entity.player).include?('payoff_debt')))
              components << render_player_debt_actions(step, op_entity, actions) if (%w[payoff_player_debt payoff_player_debt_partial] & actions).any?
              components << render_map_removal_hint(actions) if (%w[remove_token remove_hex_token remove_border] & actions).any?

              if actions.include?('acquire_company')
                acq_comp_node = render_acquire_company_step(step, op_entity, actions)
                components << (acq_comp_node || h(AcquireCompanies))
              end
              components << h(CorporateSellCompanies) if actions.include?('corporate_sell_company')
              components << h(CorporateBuyCompanies) if actions.include?('corporate_buy_company')

              handled_operating_actions = %w[
                pass undo redo destination_connection select_multiple_companies
                choose choose_ability assign special_buy convert switch_trains reassign_trains double_head_trains combined_trains
                lay_tile place_token hex_token buy_token remove_token remove_hex_token remove_border
                run_routes dividend payout withhold half split
                issue issue_shares reissue reissue_shares redeem redeem_shares
                buy_shares sell_shares corporate_buy_shares corporate_sell_shares
                buy_train sell_train discard_train swap_train borrow_train buy_power
                scrap_train surrender_train surrender
                take_loan payoff_loan payoff_debt payoff_player_debt payoff_player_debt_partial
                merge view_merge_options buy_corporation bankrupt
                buy_company buy_companies sell_company acquire_company corporate_sell_company corporate_buy_company
                purchase_train manual_close_company
              ]
              unhandled_operating = unhandled_actions(actions, handled_operating_actions)
              if unhandled_operating.any?
                fallback_item = render_generic_fallback(step, op_entity, unhandled_operating)
                components << fallback_item if fallback_item
              elsif components.compact.empty?
                fallback_item = render_generic_fallback(step, op_entity, actions)
                components << fallback_item if fallback_item
              end

              h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.15rem', width: '100%', alignItems: 'flex-start' } }, components.compact)
            end
          when Engine::Round::Choices
            choice_components = []
            choice_components << render_generic_choice(step, acting_entity) if actions.include?('choose')
            choice_components << render_select_multiple_companies_step(step, acting_entity, actions) if actions.include?('select_multiple_companies')
            choice_components << render_assign_step(step, acting_entity, actions) if actions.include?('assign')
            choice_components.compact!

            if choice_components.any?
              h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.15rem', width: '100%', alignItems: 'flex-start' } }, choice_components)
            else
              defined?(View::Game::Round::Choices) ? h(View::Game::Round::Choices, game: @game) : h(:div)
            end
          when Engine::Round::Merger
            merger_entity = acting_entity
            components = []

            components << render_generic_choice(step, merger_entity) if actions.include?('choose')
            components << render_assign_step(step, merger_entity, actions) if actions.include?('assign')
            components << render_special_buy_step(step, merger_entity, actions) if actions.include?('special_buy')
            components << render_acquire_company_step(step, merger_entity, actions) if actions.include?('acquire_company')
            components << render_discard_trains(step, merger_entity) if actions.include?('discard_train')
            components << render_buyable_trains(step, merger_entity) if actions.include?('buy_train')
            components << render_surrender_trains(actions, step, merger_entity) if (actions & %w[scrap_train surrender_train surrender]).any?
            components << h(ReassignTrains) if actions.include?('reassign_trains')
            components << h(SwapTrain) if actions.include?('swap_train')
            components << render_merger_step(step, merger_entity, actions) if (%w[merge convert buy_shares corporate_buy_shares] & actions).any?
            components << render_loan_actions(step, merger_entity, actions) if (%w[take_loan payoff_loan] & actions).any?
            components << render_player_sell_shares(step, merger_entity) if actions.include?('sell_shares') && merger_entity.respond_to?(:player?) && merger_entity.player?

            if components.compact.any?
              h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.15rem', width: '100%', alignItems: 'flex-start' } }, components.compact)
            elsif defined?(View::Game::Round::Merger)
              h(View::Game::Round::Merger, game: @game)
            else
              h(:div)
            end
          else
            other_components = []
            other_components << render_assign_step(step, acting_entity, actions) if actions.include?('assign')
            other_components << render_generic_choice(step, acting_entity) if actions.include?('choose')
            other_components << render_select_multiple_companies_step(step, acting_entity, actions) if actions.include?('select_multiple_companies')
            other_components << render_special_buy_step(step, acting_entity, actions) if actions.include?('special_buy')
            other_components << render_acquire_company_step(step, acting_entity, actions) if actions.include?('acquire_company')
            other_components << render_discard_trains(step, acting_entity) if actions.include?('discard_train')
            other_components << render_merger_step(step, acting_entity, actions) if (%w[merge convert] & actions).any?
            other_components << render_blind_bid_step(step, acting_entity) if actions.include?('blind_bid')
            other_components << render_offer_and_respond_step(step, acting_entity, actions) if actions.include?('offer') || actions.include?('respond')
            other_components << render_player_debt_actions(step, acting_entity, actions) if (%w[payoff_player_debt payoff_player_debt_partial] & actions).any?
            is_draft_round =
              step&.class&.name.to_s =~ /Draft/i ||
              @game.round.class.name.to_s =~ /Draft/i ||
              (step.respond_to?(:draft?) && step.draft?)

            if !is_draft_round && (%w[bid move_bid buy_company buy_companies] & actions).any?
              other_components << render_draft_and_auction_step(
                step,
                acting_entity,
                actions
              )
            end

            other_components.compact!

            if other_components.any?
              h(:div, { style: { display: 'flex', flexDirection: 'column', gap: '0.15rem', width: '100%', alignItems: 'flex-start' } }, other_components)
            elsif @game.round.respond_to?(:unordered?) && @game.round.unordered?
              is_hotseat = @game_data && (@game_data[:mode] == :hotseat || @game_data['mode'] == 'hotseat')
              defined?(View::Game::Round::Unordered) ? h(View::Game::Round::Unordered, game: @game, user: @user, hotseat: is_hotseat) : h(:div)
            else
              render_generic_fallback(step, acting_entity, actions) || h(:div)
            end
          end
        end
        # --- END FIX ---

        def clean_round_name
          round = @game.round
          return 'Round' unless round
          return 'Stock Round' if round.respond_to?(:stock?) && round.stock?
          return 'Operating Round' if round.respond_to?(:operating?) && round.operating?

          raw_name = round.class.name.to_s.split('::').last.to_s
          described = begin
            @game.round_description(raw_name) if @game.respond_to?(:round_description)
          rescue StandardError
            nil
          end
          name = described.to_s.strip
          name = raw_name.gsub(/([a-z0-9])([A-Z])/, '\1 \2') if name.empty?
          name = name.gsub(%r{\b\d+(?:/\d+)?\b}, '')
          name = name.gsub(/\s*\(\s*(?:part|of)?\s*\)/i, '')
          name = name.gsub(/\s*[.,]\s*$/, '')
          name = name.gsub(/\s+/, ' ').strip
          name = "#{name} Round" unless name.downcase.end_with?('round')
          name
        rescue StandardError
          'Round'
        end

        def render_operating_identity_panel(entity, player_name, _bg_color, _text_color)
          player_label = active_player&.name || player_name
          player_label ||= entity.name if entity.respond_to?(:player?) && entity&.player? && entity.respond_to?(:name)
          player_label = player_label.to_s

          acting_company = corporation_or_minor?(entity) ? entity : nil
          entity_label = if acting_company.respond_to?(:id) && acting_company&.id
                           acting_company.id.to_s
                         elsif acting_company.respond_to?(:name) && acting_company&.name
                           acting_company.name.to_s
                         end

          context_label =
            [player_label, entity_label]
              .compact
              .map(&:to_s)
              .reject(&:empty?)
              .uniq
              .join(' · ')

          context_label = 'Current player' if context_label.empty?

          marker = nil
          if acting_company
            logo_src = begin
              (acting_company.respond_to?(:simple_logo) && acting_company.simple_logo) ||
                (acting_company.respond_to?(:logo) && acting_company.logo)
            rescue StandardError
              nil
            end
            marker_content = if logo_src
                               h(:img, {
                                   attrs: { src: logo_src, alt: entity_label.to_s },
                                   style: { width: '100%', height: '100%', display: 'block', borderRadius: '50%', objectFit: 'contain' },
                                 })
                             else
                               h(:span, {
                                   style: { fontSize: '0.65rem', fontWeight: 'bold', color: acting_company.respond_to?(:text_color) ? (acting_company.text_color || '#ffffff') : '#ffffff' },
                                 }, entity_label.to_s[0..3])
                             end
            marker = h(:div, {
                         attrs: { title: acting_company.respond_to?(:name) ? acting_company.name.to_s : entity_label.to_s },
                         style: {
                           width: '28px',
                           height: '28px',
                           minWidth: '28px',
                           borderRadius: '50%',
                           backgroundColor: acting_company.respond_to?(:color) ? (acting_company.color || '#475569') : '#475569',
                           border: '1px solid #cbd5e1',
                           display: 'flex',
                           alignItems: 'center',
                           justifyContent: 'center',
                           overflow: 'hidden',
                           flexShrink: '0',
                         },
                       }, [marker_content])
          end

          h(:div, {
              style: {
                flex: '0 0 auto',
                display: 'flex',
                flexDirection: 'row',
                alignItems: 'center',
                gap: '0.65rem',
                width: '100%',
                minHeight: '3.7rem',
                padding: '0.65rem 0.9rem',
                boxSizing: 'border-box',
                backgroundColor: '#ffffff',
                borderBottom: '1px solid #e2e8f0',
              },
            }, [
              marker,
              h(:div, { style: { display: 'flex', flexDirection: 'column', minWidth: '0', gap: '0.12rem' } }, [
                h(:div, {
                    style: { fontSize: '1rem', fontWeight: '700', color: '#0f172a', lineHeight: '1.2', whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' },
                  }, context_label),
                h(:div, {
                    style: { fontSize: '0.82rem', fontWeight: '500', color: '#64748b', lineHeight: '1.2' },
                  }, clean_round_name),
              ]),
            ].compact)
        end

        # Deterministically checks whether clicking the Progress Control will finish
        # the player's current turn (no subsequent steps for this entity, and control
        # does not immediately stay with the same player).
        def will_end_player_turn?(step, entity, phase, _actions)
          return false unless entity && step && @game.round

          # 1. Stock Round: Passing in a stock round always finishes the player's turn
          return phase != :par if @game.round.respond_to?(:stock?) && @game.round.stock?

          # 2. Operating Round: Check if any subsequent step in the round will still
          #    activate/block for this same entity after the current step finishes.
          if @game.round.respond_to?(:operating?) && @game.round.operating? && @game.round.respond_to?(:steps)
            steps = @game.round.steps || []
            cur_idx = steps.index(step)
            return false unless cur_idx

            remaining_steps = steps[(cur_idx + 1)..-1] || []

            # Exclude passive company-ability steps that stay open all OR unless they are the only thing left
            has_next_step_for_entity = remaining_steps.any? do |s|
              next false if s.respond_to?(:passed?) && s.passed?
              next false if /Special|Ability|TrackAndToken/i.match?(s.class.name)

              s_actions = begin
                s.actions(entity)
              rescue StandardError
                []
              end
              s_actions && !s_actions.empty?
            end

            return false if has_next_step_for_entity

            # Also check if Dividend will unlock BuyTrain next (since BuyTrain.actions(entity)
            # only activates once Dividend is completed)
            if phase == :dividend
              will_unlock_train_or_post = remaining_steps.any? do |s|
                (s.is_a?(Engine::Step::BuyTrain) && (!s.respond_to?(:can_buy_train?) || s.can_buy_train?(entity))) ||
                  (s.respond_to?(:buyable_companies) && s.buyable_companies(entity)&.any?)
              end
              return false if will_unlock_train_or_post
            end

            # If no steps remain for this corporation, check if the NEXT operating corporation
            # belongs to the exact same player (if so, the player's turn continues!).
            if @game.round.respond_to?(:entities) && @game.round.respond_to?(:entity_index)
              next_ent = @game.round.entities[@game.round.entity_index + 1]
              return false if next_ent && active_player && next_ent.respond_to?(:owner) && next_ent.owner == active_player
            end

            return true
          end

          false
        rescue StandardError
          false
        end

        def render_command_content
          step = @game.round.active_step
          entity = current_entity
          entity_id = entity&.id

          price_dialog_style = h(:style, {}, '
            #viz-master-frame .modal-overlay,
            #viz-master-frame .dialog-overlay,
            #viz-master-frame .price-dialog-overlay,
            #viz-master-frame .snabberb-modal-overlay {
              background: transparent !important;
              background-color: transparent !important;
              backdrop-filter: none !important;
            }

            /* Action Hub manifesto: objects retain identity; controls show meaning. */
            #action_floating_window button {
              transition: background-color 120ms ease, border-color 120ms ease,
                          box-shadow 120ms ease, filter 120ms ease;
            }
            #action_floating_window button:hover:not(:disabled) {
              filter: brightness(0.96);
            }
            #action_floating_window button:focus-visible,
            #action_floating_window .clickable:focus-visible {
              outline: 3px solid rgba(37, 99, 235, 0.28);
              outline-offset: 2px;
            }
            #action_floating_window .action-buy {
              border: 3px solid #15803d !important;
              box-shadow: 0 0 0 1px rgba(21, 128, 61, 0.14) !important;
            }
            #action_floating_window .action-sell {
              border: 3px solid #dc2626 !important;
              box-shadow: 0 0 0 1px rgba(220, 38, 38, 0.14) !important;
            }
          ')

          # Invalidate cached routes and cancel any in-flight AutoRouter when
          # undo/redo reconstructs the game instance.
          if @cmd_route_game_instance && !@cmd_route_game_instance.equal?(@game)
            DashboardRouteController.cancel_active_run!
            DashboardRouteController.clear_optimal_signatures!
            store(:routes, [], skip: true)
            store(:selected_route, nil, skip: true)
            store(:last_routed_action_id, nil, skip: true)
            store(:cmd_router_generation, @cmd_router_generation.to_i + 1, skip: true)
            store(:cmd_router_running, false, skip: true)
            store(:cmd_route_timeout_state, nil, skip: true)
          end
          store(:cmd_route_game_instance, @game, skip: true)

          if Lib::Storage['cmd_last_entity_id']&.to_s != entity_id&.to_s
            DashboardRouteController.cancel_active_run!
            Lib::Storage['cmd_last_entity_id'] = entity_id
            @routes = []
            store(:routes, @routes, skip: true)
            store(:selected_route, nil, skip: true)
            store(:cmd_router_running, false, skip: true)
            store(:cmd_route_timeout_state, nil, skip: true)
            store(:show_manual_routes, false, skip: true)
            Lib::Storage['cmd_manual_routes'] = false
            store(:selected_company, nil, skip: true)
          end

          last_action =
            (@game.raw_actions.last if @game.respond_to?(:raw_actions) && @game.raw_actions)

          last_action_id = if last_action.is_a?(Hash)
                             last_action['id'] || last_action[:id] || 0
                           elsif last_action.respond_to?(:id)
                             last_action.id
                           elsif @game_data && @game_data['actions']
                             @game_data['actions'].last&.fetch('id', 0) || 0

                           else
                             0
                           end

          actions = actions_for(entity)

          is_draft = step&.class&.name =~ /Draft/i ||
                             (step_description(step) =~ /Draft/i) ||
                             (@game.respond_to?(:round) && @game.round.class.name =~ /Draft/i)

          is_home_token = home_token_step?(step, actions)

          phase = :waiting
          if actions.include?('lay_tile')
            phase = :build_track
          elsif is_home_token
            phase = :home_token
          elsif actions.include?('place_token')
            phase = :place_token
          elsif actions.include?('run_routes')
            phase = :run_routes
          elsif actions.include?('dividend') || actions.include?('payout') || actions.include?('withhold') || actions.include?('half') || actions.include?('split')
            phase = :dividend
          elsif actions.include?('buy_train')
            phase = :buy_train
          elsif actions.include?('discard_train')
            phase = :discard_train
          elsif actions.include?('buy_token')
            phase = :buy_token
          elsif actions.include?('issue_shares') || actions.include?('reissue_shares') || actions.include?('reissue')
            phase = :issue_shares
          elsif actions.include?('redeem_shares') || actions.include?('redeem')
            phase = :redeem
          elsif actions.include?('par') && resolve_pending_par_corporation(step, entity)
            phase = :par

          elsif actions.include?('corporate_buy_shares') || actions.include?('buy_shares')
            phase = :buy_shares
          elsif is_draft
            phase = :choose
          elsif actions.include?('choose')
            phase = :choose
          elsif actions.include?('bid')
            is_acq = @game.round.class.name =~ /Acquisition|Merger/i ||
                     step&.class&.name =~ /Acquire|Acquisition/i ||
                     (step.respond_to?(:description) && step.description =~ /Acquire/i)
            phase = is_acq ? :acquisition : :bid
          elsif actions.include?('assign')
            phase = :assign
          elsif actions.include?('merge') || actions.include?('convert')
            phase = :merge
          elsif actions.include?('take_loan') || actions.include?('payoff_loan')
            phase = :loan
          end

          player_name = entity&.owner&.name || ''

          if entity.respond_to?(:color)
            bg_color = entity.color || '#4169e1'
            text_color = entity.text_color || 'white'
          else
            bg_color = '#333333'
            text_color = 'white'
            player_name = entity&.name || ''
          end

          base_revenue = 0
          if active_routes.any? && !@cmd_router_running
            base_revenue, = route_combination_revenue_and_subsidy(active_routes)
          end
          if phase == :dividend && base_revenue.zero? && entity.respond_to?(:operating_history)
            operating = entity.operating_history || {}
            base_revenue = (operating[operating.keys.max]&.revenue || 0).to_i
          end

          storage_key = "rev_override_#{entity&.id}"
          last_base_key = "last_base_rev_#{entity&.id}"
          if Lib::Storage[last_base_key]&.to_i != base_revenue
            Lib::Storage[storage_key] = base_revenue
            Lib::Storage[last_base_key] = base_revenue
          end

          current_revenue = Lib::Storage[storage_key].to_i
          formatted_revenue = @game.respond_to?(:format_revenue_currency) ? @game.format_revenue_currency(current_revenue) : @game.format_currency(current_revenue)

          game_finished = @game.finished

          player_display_name = active_player&.name || (entity.respond_to?(:name) ? entity.name : nil) || player_name
          zone_1 = render_operating_identity_panel(entity, player_display_name, bg_color, text_color)
          show_manual_routes = @show_manual_routes || Lib::Storage['cmd_manual_routes'] == true || Lib::Storage['cmd_manual_routes'] == 'true'
          zone_2_content = []

          # Always expose map-based OR possibilities in the Action Hub. Some games
          # use specialised Operating round subclasses, so this belongs at the
          # command-content level rather than inside Engine::Round::Operating dispatch.
          is_operating_round = (@game.round.respond_to?(:operating?) && @game.round.operating?) ||
                               clean_round_name == 'Operating Round'
          if !game_finished && is_operating_round
            map_possibilities = []
            map_possibilities << 'Lay tile' if actions.include?('lay_tile')
            map_possibilities << 'Lay token' if actions.include?('place_token')
            if map_possibilities.any?
              zone_2_content << render_possibility_reminder(
                'Operating Round Possible Actions',
                map_possibilities,
                hint: 'Use the highlighted locations on the map.'
              )
            end
          end

          if game_finished
            zone_2_content << h(:div, {
                                  style: {
                                    width: '100%',
                                    height: '100%',
                                    display: 'flex',
                                    flexDirection: 'row',
                                    alignItems: 'center',
                                    justifyContent: 'center',
                                    gap: '0.75rem',
                                  },
                                }, [
              h(:strong, { style: { fontSize: '1rem', color: '#0f172a' } }, 'End of Game'),
              h(:button, {
                  style: {
                    height: '1.65rem',
                    padding: '0 12px',
                    fontSize: '0.82rem',
                    fontWeight: 'bold',
                    backgroundColor: '#ffffff',
                    color: '#334155',
                    border: '1px solid #94a3b8',
                    borderRadius: '4px',
                    cursor: 'pointer',
                  },
                  on: {
                    click: lambda {
                      Lib::Storage['show_results_overlay'] = true
                      update
                    },
                  },
                }, 'Show Results'),
              (Lib::Storage['show_results_overlay'] ? h(View::Game::Dashboard::ResultsOverlay, game: @game) : nil),
            ].compact)
          end

          # Cancel any stale background route search if we have left :run_routes
          if phase != :run_routes && (@cmd_router_running || @cmd_route_timeout_state)
            DashboardRouteController.cancel_active_run!
            store(:cmd_router_running, false, skip: true)
            store(:cmd_route_timeout_state, nil, skip: true)
          end

          current_action_id = @game.respond_to?(:raw_actions) && @game.raw_actions ? @game.raw_actions.size : last_action_id
          timeout_state = @cmd_route_timeout_state
          timeout_pending = phase == :run_routes &&
                            timeout_state.is_a?(Hash) &&
                            timeout_state[:entity_id].to_s == entity&.id.to_s &&
                            timeout_state[:action_count].to_i == current_action_id.to_i

          if !game_finished && phase == :run_routes
            if @cmd_router_running
              zone_2_content << h(:div, { style: { padding: '0.2rem', textAlign: 'center', color: '#666', fontStyle: 'italic', fontSize: '0.9rem' } }, '🔄 Computing optimal network tracks...')
            elsif show_manual_routes
              zone_2_content << render_action_row('Revenue:', [
                h(:div, { style: { fontSize: '1.2rem', fontWeight: 'bold', color: COLOR_MONEY, fontFamily: FONT_MONEY, minWidth: '4.5rem', textAlign: 'center', height: '1.8rem', display: 'inline-flex', alignItems: 'center', justifyContent: 'center' } }, formatted_revenue),
                h(:button, {
                    style: {
                      padding: '0 8px',
                      height: '1.8rem',
                      fontSize: '0.8rem',
                      fontWeight: 'bold',
                      backgroundColor: '#ffffff',
                      color: '#334155',
                      border: '1px solid #94a3b8',
                      borderRadius: '4px',
                      cursor: 'pointer',
                      marginLeft: '0.4rem',
                      display: 'inline-flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                    },
                    on: {
                      click: lambda {
                        DashboardRouteController.cancel_active_run!
                        store(:show_manual_routes, false)
                        Lib::Storage['cmd_manual_routes'] = false
                        update
                      },
                    },
                  }, 'Close Manual'),
              ])
            elsif timeout_pending
              has_valid_routes = timeout_state[:has_valid_routes] == true && active_routes.any?
              timeout_buttons = []
              if has_valid_routes
                timeout_buttons << h(:button, {
                                       attrs: { id: 'btn-route-timeout-accept', type: 'button' },
                                       style: {
                                         padding: '0.35rem 0.75rem',
                                         fontSize: '0.85rem',
                                         fontWeight: 'bold',
                                         backgroundColor: '#2563eb',
                                         color: '#ffffff',
                                         border: '1px solid #1d4ed8',
                                         borderRadius: '4px',
                                         cursor: 'pointer',
                                       },
                                       on: {
                                         click: lambda {
                                           store(:cmd_route_timeout_state, nil)
                                           update
                                         },
                                       },
                                     }, 'Accept Routes')
              end
              timeout_buttons << h(:button, {
                                     attrs: { id: 'btn-route-timeout-manual', type: 'button' },
                                     style: {
                                       padding: '0.35rem 0.75rem',
                                       fontSize: '0.85rem',
                                       fontWeight: 'bold',
                                       backgroundColor: '#ffffff',
                                       color: '#334155',
                                       border: '1px solid #94a3b8',
                                       borderRadius: '4px',
                                       cursor: 'pointer',
                                     },
                                     on: {
                                       click: lambda {
                                         DashboardRouteController.cancel_active_run!
                                         manual_list = ensure_manual_routes_for(entity, @routes)
                                         store(:routes, manual_list, skip: true)
                                         store(:selected_route, manual_list.first, skip: true)
                                         store(:cmd_route_timeout_state, nil, skip: true)
                                         store(:show_manual_routes, true)
                                         Lib::Storage['cmd_manual_routes'] = true
                                         update
                                       },
                                     },
                                   }, 'Edit Manually')

              body_lines = if has_valid_routes
                             [
                               h(:div, { style: { fontSize: '0.84rem', color: '#78350f' } }, "I couldn't complete the optimisation within 10 seconds."),
                               h(:div, { style: { fontSize: '0.84rem', color: '#78350f' } }, "These are the best valid routes found (#{formatted_revenue}), but they may not be optimal."),
                               h(:div, { style: { fontSize: '0.84rem', color: '#78350f', fontWeight: '600' } }, 'Would you like to accept these routes or adjust them manually?'),
                             ]
                           else
                             [
                               h(:div, { style: { fontSize: '0.84rem', color: '#78350f' } }, "I couldn't complete the optimisation within 10 seconds."),
                               h(:div, { style: { fontSize: '0.84rem', color: '#78350f', fontWeight: '600' } }, 'No valid routes were found automatically. Please adjust them manually.'),
                             ]
                           end

              zone_2_content << h(:div, {
                                    attrs: { id: 'cmd-route-timeout-dialog' },
                                    style: {
                                      display: 'flex',
                                      flexDirection: 'column',
                                      gap: '0.35rem',
                                      padding: '0.65rem 0.75rem',
                                      backgroundColor: '#fffbeb',
                                      border: '1px solid #f59e0b',
                                      borderRadius: '6px',
                                    },
                                  }, [
                h(:div, { style: { fontSize: '0.92rem', fontWeight: 'bold', color: '#92400e' } }, 'Route calculation timed out'),
                *body_lines,
                h(:div, { style: { display: 'flex', flexDirection: 'row', gap: '0.5rem', marginTop: '0.25rem', flexWrap: 'wrap' } }, timeout_buttons),
              ])
            else
              spinner_items = [
                h(:button, {
                    style: { width: '1.8rem', height: '1.8rem', fontSize: '1.1rem', fontWeight: 'bold', cursor: 'pointer', backgroundColor: '#e0e0e0', border: '1px solid #999', borderRadius: '4px', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', padding: '0', lineHeight: '1' },
                    on: {
                      click: lambda {
                        Lib::Storage[storage_key] = [current_revenue - 10, 0].max
                        update
                      },
                    },
                  }, '-'),
                h(:div, { style: { fontSize: '1.2rem', fontWeight: 'bold', color: COLOR_MONEY, fontFamily: FONT_MONEY, minWidth: '4.5rem', textAlign: 'center', height: '1.8rem', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', lineHeight: '1' } }, formatted_revenue),
                h(:button, {
                    style: { width: '1.8rem', height: '1.8rem', fontSize: '1.1rem', fontWeight: 'bold', cursor: 'pointer', backgroundColor: '#e0e0e0', border: '1px solid #999', borderRadius: '4px', display: 'inline-flex', alignItems: 'center', justifyContent: 'center', padding: '0', lineHeight: '1' },
                    on: {
                      click: lambda {
                        Lib::Storage[storage_key] = current_revenue + 10
                        update
                      },
                    },
                  }, '+'),
                h(:button, {
                    style: {
                      padding: '0 8px',
                      height: '1.8rem',
                      fontSize: '0.8rem',
                      fontWeight: 'bold',
                      backgroundColor: '#ffffff',
                      color: '#334155',
                      border: '1px solid #94a3b8',
                      borderRadius: '4px',
                      cursor: 'pointer',
                      marginLeft: '0.4rem',
                      display: 'inline-flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      lineHeight: '1',
                    },
                    on: {
                      click: lambda {
                        DashboardRouteController.cancel_active_run!
                        manual_list = ensure_manual_routes_for(entity, @routes)
                        store(:routes, manual_list, skip: true)
                        store(:selected_route, manual_list.first, skip: true)
                        store(:cmd_route_timeout_state, nil, skip: true)
                        store(:show_manual_routes, true)
                        Lib::Storage['cmd_manual_routes'] = true
                        update
                      },
                    },
                  }, 'Calculate Manually'),
              ]

              zone_2_content << render_action_row('Revenue:', spinner_items)
            end
          elsif phase == :dividend
            div_types = step.respond_to?(:dividend_types) ? Array(step.dividend_types) : []
            if div_types.include?(:variable) && step.respond_to?(:variable_max)
              mult = step.respond_to?(:variable_share_multiplier) ? step.variable_share_multiplier(entity) : 1
              mult = 1 if mult.to_i <= 0
              max_input = (step.variable_max(entity) / mult).to_i
              input_step = step.respond_to?(:variable_input_step) ? step.variable_input_step : 1
              var_key = "cmd_var_div_#{entity.id}"
              cur_val = Lib::Storage[var_key].nil? ? max_input : [[Lib::Storage[var_key].to_i, 0].max, max_input].min

              submit_var = lambda do
                v = Lib::Storage[var_key].nil? ? max_input : [[Lib::Storage[var_key].to_i, 0].max, max_input].min
                Lib::Storage[var_key] = nil
                process_action(Engine::Action::Dividend.new(entity, kind: 'variable', amount: v * mult))
              end

              var_items = [
                h(:input, {
                    attrs: { type: 'number', min: 0, max: max_input, step: input_step, value: cur_val.to_s },
                    style: { width: '5rem', height: '1.85rem', fontFamily: FONT_MONEY, textAlign: 'right', padding: '0 6px', border: '1px solid #cbd5e1', borderRadius: '4px' },
                    on: {
                      input: ->(e) { Lib::Storage[var_key] = [[`#{e}.target.value`.to_i, 0].max, max_input].min },
                      keydown: ->(e) { submit_var.call if `#{e}.key` == 'Enter' },
                    },
                  }),
                h(:button, {
                    style: { padding: '0.35rem 0.75rem', fontSize: '0.9rem', fontWeight: 'bold', backgroundColor: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' },
                    on: { click: submit_var },
                  }, 'Pay Dividend'),
              ]
              help_txt = step.respond_to?(:help_str) ? (begin; step.help_str(max_input); rescue StandardError; nil; end) : nil
              zone_2_content << h(:div, { style: { fontSize: '0.82rem', color: '#475569' } }, help_txt) if help_txt
              zone_2_content << render_action_row('Dividend:', var_items)
            else
              raw_options = if step.respond_to?(:dividend_options)
                              step.dividend_options(entity)
                            elsif step.respond_to?(:dividend_types)
                              step.dividend_types
                            else
                              []
                            end
              options = (raw_options.is_a?(Hash) ? raw_options.keys : Array(raw_options)).map(&:to_s)
              half_kind = options.include?('split') ? 'split' : 'half'

              div_buttons = [
                (h(:button, { style: { flex: '1', padding: '0.45rem 0.6rem', fontSize: '1.1rem', fontWeight: 'bold', backgroundColor: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' }, on: { click: -> { process_action(Engine::Action::Dividend.new(entity, kind: 'payout')) } } }, 'Pay Out Full') if actions.include?('payout') || options.include?('payout') || (options.empty? && actions.include?('dividend'))),
                (h(:button, { style: { flex: '1', padding: '0.45rem 0.6rem', fontSize: '1.1rem', fontWeight: 'bold', backgroundColor: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' }, on: { click: -> { process_action(Engine::Action::Dividend.new(entity, kind: 'withhold')) } } }, 'Hold Revenue') if actions.include?('withhold') || options.include?('withhold') || (options.empty? && actions.include?('dividend'))),
                (h(:button, { style: { flex: '1', padding: '0.45rem 0.6rem', fontSize: '1.1rem', fontWeight: 'bold', backgroundColor: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' }, on: { click: -> { process_action(Engine::Action::Dividend.new(entity, kind: half_kind)) } } }, 'Split / Half') if actions.include?('half') || actions.include?('split') || options.include?('half') || options.include?('split')),
              ].compact

              # Support any additional engine-provided dividend kinds beyond payout/withhold/half/split
              (options - %w[payout withhold half split]).each do |custom_kind|
                custom_label = if step.respond_to?(:dividend_name)
                                 begin; step.dividend_name(custom_kind.to_sym); rescue StandardError; custom_kind.capitalize; end
                               else
                                 custom_kind.tr('_', ' ').capitalize
                               end
                div_buttons << h(:button, {
                                   style: { flex: '1', padding: '0.45rem 0.6rem', fontSize: '1.0rem', fontWeight: 'bold', backgroundColor: '#2563eb', color: '#fff', border: 'none', borderRadius: '4px', cursor: 'pointer' },
                                   on: { click: -> { process_action(Engine::Action::Dividend.new(entity, kind: custom_kind)) } },
                                 }, custom_label.to_s)
              end

              zone_2_content << h(:div, { style: { display: 'flex', flexDirection: 'row', justifyContent: 'center', gap: '0.5rem', width: '100%', maxWidth: '520px', margin: '0 auto', flexWrap: 'wrap' } }, div_buttons)
            end
          end

          unless game_finished
            ground_truth_actions = begin
              render_ground_truth_actions(actions, step)
            rescue StandardError, NotImplementedError => e
              `console.error("Dashboard command action rendering failed:", #{e.message}, #{e.backtrace})`

              h(
                :div,
                {
                  attrs: { class: 'dashboard-command-render-fallback' },
                  style: {
                    width: '100%',
                    padding: '0.35rem',
                    color: '#64748b',
                    fontSize: '0.85rem',
                    fontStyle: 'italic',
                  },
                },
                'No dashboard action controls available for this step.'
              )
            end

            zone_2_content << ground_truth_actions if ground_truth_actions

          end
          zone_2 = h(:div, {
                       style: {
                         flex: '1 1 auto',
                         width: '100%',
                         display: 'flex',
                         flexDirection: 'column',
                         alignItems: 'stretch',
                         justifyContent: 'flex-start',
                         padding: '0.85rem 1rem',
                         boxSizing: 'border-box',
                         overflowY: 'auto',
                         backgroundColor: '#ffffff',
                       },
                     }, [
              h(:div, {
                  style: {
                    display: 'flex',
                    flexDirection: 'column',
                    gap: '0.55rem',
                    width: '100%',
                    boxSizing: 'border-box',
                  },
                }, zone_2_content.compact),
            ])
          advance_text = 'Pass'
          advance_color = '#e0e0e0'
          advance_text_color = '#a0a0a0'
          advance_disabled = true
          advance_action = -> {}

          if actions.include?('pass') && !emergency_train_sale_context?(step, entity)
            advance_disabled = false

            advance_action = -> { process_action(Engine::Action::Pass.new(entity)) }

            case phase
            when :build_track then advance_text = 'Skip'
            when :place_token then advance_text = 'Skip'
            when :buy_train then advance_text = 'Done'
            when :discard_train then advance_text = 'Done'
            when :issue_shares then advance_text = 'Skip'
            when :redeem then advance_text = 'Skip'
            when :par then advance_text = 'Skip'
            when :merge then advance_text = 'Done / Pass'
            when :loan then advance_text = 'Done'
            when :buy_shares then advance_text = 'Done'
            when :choose, :bid, :acquisition then advance_text = is_draft ? 'Pass / Blank' : 'Pass'
            when :assign
              offer_for_sale = begin
                step.respond_to?(:merger_auto_pass_entity) && step.merger_auto_pass_entity
              rescue StandardError
                nil
              end
              if offer_for_sale && step&.class&.name =~ /Acquire|Acquisition/i
                advance_text = 'Pass (Do Not Offer)'
              else
                rem_val = remaining_subsidiary_cost(step, entity)
                advance_text = rem_val&.positive? ? "OK (Pay #{@game.format_currency(rem_val)})" : 'OK'
              end
            end
          elsif phase == :run_routes && actions.include?('run_routes') && !@cmd_router_running && !timeout_pending
            advance_disabled = false

            advance_text = "Submit #{formatted_revenue}"
            advance_action = lambda {
              DashboardRouteController.cancel_active_run!
              routes_to_submit = active_routes
              check = validate_route_combination(routes_to_submit, entity)
              unless check[:valid]
                store(:flash_opts, { message: "Cannot submit invalid routes: #{check[:error]}" }, skip: false)
                manual_list = ensure_manual_routes_for(entity, @routes)
                store(:routes, manual_list, skip: true)
                store(:selected_route, manual_list.first, skip: true)
                store(:show_manual_routes, true)
                Lib::Storage['cmd_manual_routes'] = true
                update
                next
              end

              valid_routes = check[:routes]
              extra_rev = @game.extra_revenue(entity, valid_routes) + (current_revenue - base_revenue)
              process_action(Engine::Action::RunRoutes.new(
                entity,
                routes: valid_routes,
                extra_revenue: extra_rev,
                subsidy: check[:subsidy],
              ))
              store(:cmd_route_timeout_state, nil, skip: true)
            }
          elsif phase == :dividend
            raw_div_opts = step.respond_to?(:dividend_options) ? step.dividend_options(entity) : []
            dividend_options = (raw_div_opts.is_a?(Hash) ? raw_div_opts.keys : Array(raw_div_opts)).map(&:to_s)
            is_variable_div = step.respond_to?(:dividend_types) && Array(step.dividend_types).include?(:variable)
            if !is_variable_div && (actions.include?('payout') || dividend_options.include?('payout') || (dividend_options.empty? && actions.include?('dividend')))
              advance_disabled = false

              advance_text = 'Pay Out Full'
              advance_action = lambda {
                process_action(Engine::Action::Dividend.new(
                  entity,
                  kind: 'payout'
                ))
              }
            end
          end
          unless advance_disabled
            if my_turn?
              advance_color = '#2563eb'
              advance_text_color = '#ffffff'
            else
              advance_color = '#808080'
              advance_text_color = '#ffffff'

              `console.log("NOT MY TURN", #{active_player&.name}, #{@user&.dig('name')})`
            end
          end

          ends_turn = !advance_disabled && my_turn? && will_end_player_turn?(step, entity, phase, actions)
          button_label = ends_turn ? "#{advance_text} · End Turn" : advance_text
          advance_tooltip = if ends_turn
                              'Clicking this ends your turn (Action Hub will close and you cannot undo once the next player acts).'
                            end

          advance_children = if ends_turn
                               [
                                 h(:span, {
                                     style: {
                                       display: 'inline-flex',
                                       alignItems: 'center',
                                       justifyContent: 'center',
                                       width: '1.25rem',
                                       height: '1.25rem',
                                       borderRadius: '50%',
                                       backgroundColor: '#fbbf24',
                                       color: '#0f172a',
                                       fontWeight: '900',
                                       fontSize: '0.88rem',
                                       lineHeight: '1',
                                       marginRight: '0.45rem',
                                       flexShrink: '0',
                                       boxShadow: '0 0 0 2px rgba(255,255,255,0.35)',
                                     },
                                   }, '!'),
                                 h(:span, "#{advance_text} · End Turn"),
                               ]
                             else
                               [advance_text]
                             end

          advance_tooltip = if ends_turn
                              'Clicking this ends your turn (Action Hub will close and you cannot undo once the next player acts).'
                            end

          has_abilities = !game_finished && !actions.include?('choose') && entity && (@game.companies || []).any? do |c|
            next false if c.respond_to?(:closed?) && c.closed?

            is_owner = c.owner == entity || (entity.respond_to?(:owner) && c.owner && c.owner == entity.owner)
            next false unless is_owner

            abilities = (c.respond_to?(:all_abilities) ? c.all_abilities : []).dup
            abilities.concat(c.abilities || []) if c.respond_to?(:abilities)

            abilities.any? do |a|
              next false if a.respond_to?(:passive?) && a.passive?
              next false if a.respond_to?(:passive) && a.passive
              next false if a.respond_to?(:closed?) && a.closed?
              next false if a.respond_to?(:used?) && a.used? && !(a.respond_to?(:count) && a.count && a.count.positive?)

              true
            end
          end

          zone_3 = h(:div, { style: { flex: '0 0 auto', display: 'flex', flexDirection: 'column', padding: '0.65rem 1rem', boxSizing: 'border-box', gap: '0.65rem', width: '100%', backgroundColor: '#f8fafc', borderTop: '1px solid #e2e8f0' } }, [
            (render_zone3_abilities(entity) if has_abilities),
            h(:div, { style: { display: 'flex', flexDirection: 'row', alignItems: 'center', justifyContent: 'flex-start', gap: '0.6rem', width: '100%' } }, [
              h(:div, {
                  attrs: { class: 'cmd-undo-redo-wrapper' },
                  style: { flex: '0 0 auto' },
                }, [
                h(:style, {}, '
                  .cmd-undo-redo-wrapper #history,
                  .cmd-undo-redo-wrapper .history,
                  .cmd-undo-redo-wrapper input,
                  .cmd-undo-redo-wrapper button:not(#undo):not(#redo) {
                    display: none !important;
                  }
                  .cmd-undo-redo-wrapper,
                  .cmd-undo-redo-wrapper * {
                    box-sizing: border-box !important;
                  }
                  .cmd-undo-redo-wrapper,
                  .cmd-undo-redo-wrapper div,
                  .cmd-undo-redo-wrapper #history_and_undo,
                  .cmd-undo-redo-wrapper .history_and_undo {
                    display: flex !important;
                    flex-direction: row !important;
                    flex-wrap: nowrap !important;
                    align-items: center !important;
                    justify-content: flex-start !important;
                    gap: 0.35rem !important;
                    width: auto !important;
                    min-width: auto !important;
                    max-width: max-content !important;
                    margin: 0 !important;
                    padding: 0 !important;
                    border: none !important;
                    background: transparent !important;
                    box-shadow: none !important;
                  }
                  .cmd-undo-redo-wrapper button#undo,
                  .cmd-undo-redo-wrapper button#redo {
                    display: inline-flex !important;
                    flex: 0 0 3.2rem !important;
                    width: 3.2rem !important;
                    min-width: 3.2rem !important;
                    max-width: 3.2rem !important;
                    height: 2.2rem !important;
                    min-height: 2.2rem !important;
                    max-height: 2.2rem !important;
                    justify-content: center !important;
                    align-items: center !important;
                    padding: 0 4px !important;
                    font-size: 0.85rem !important;
                    font-weight: bold !important;
                    background-color: #ffffff !important;
                    color: #212529 !important;
                    border: 1px solid #ced4da !important;
                    border-radius: 4px !important;
                    cursor: pointer !important;
                    margin: 0 !important;
                    line-height: 1 !important;
                    box-shadow: 0 1px 2px rgba(0,0,0,0.05) !important;
                  }
                  .cmd-undo-redo-wrapper button#undo:hover:not(:disabled),
                  .cmd-undo-redo-wrapper button#redo:hover:not(:disabled) {
                    background-color: #e9ecef !important;
                    border-color: #adb5bd !important;
                  }
                  .cmd-undo-redo-wrapper button#undo:disabled,
                  .cmd-undo-redo-wrapper button#redo:disabled {
                    background-color: #f1f3f5 !important;
                    color: #adb5bd !important;
                    cursor: not-allowed !important;
                    opacity: 0.6 !important;
                    box-shadow: none !important;
                  }
                '),
                h(HistoryAndUndo, last_action_id: last_action_id),
              ]),
              h(:button, { attrs: { id: 'btn-action-hub-history', type: 'button', title: 'Game History' }, style: { height: '2.2rem', padding: '0 10px', fontWeight: 'bold', cursor: 'pointer' }, on: { click: -> { store(:show_history_overlay, @show_history_overlay != true) } } }, 'History'),
              h(:div, { style: { marginLeft: 'auto' } }),
              h(:button, {
                  style: {
                    flex: '0 0 auto',
                    minWidth: '7.5rem',
                    height: '2.35rem',
                    padding: '0 1.1rem',
                    fontSize: '0.9rem',
                    fontWeight: 'bold',
                    backgroundColor: advance_color,
                    color: advance_text_color,
                    border: advance_disabled ? '1px solid #cbd5e1' : '1px solid #1d4ed8',
                    borderRadius: '6px',
                    cursor: advance_disabled ? 'not-allowed' : 'pointer',
                    boxShadow: advance_disabled ? 'none' : '0 2px 5px rgba(15,23,42,0.18)',
                    whiteSpace: 'nowrap',
                  },
                  attrs: {
                    id: 'btn-action-hub-default',
                    disabled: advance_disabled,
                    title: advance_tooltip,
                  }.compact,
                  on: { click: advance_action },
                }, button_label),
            ]),
          ].compact)
          routed_token = "#{entity&.id}_#{current_action_id}"

          # 1. Never compute routes while scrubbing or reviewing historical actions
          is_viewing_history = !Lib::Params['action'].nil? && !Lib::Params['action'].to_s.empty?

          if my_turn? &&
             phase == :run_routes &&
             @last_routed_action_id != routed_token &&
             !@cmd_router_running &&
             !is_viewing_history

            store(:last_routed_action_id, routed_token, skip: true)
            store(:cmd_route_timeout_state, nil, skip: true)
            store(:cmd_router_running, true, skip: true)

            router_entity = @game.current_entity || entity
            sync_completed = false
            start_safe_auto_route(
              router_entity,
              on_progress: lambda do |result|
                prog_routes = result[:routes] || []
                prog_rev = result[:revenue].to_i
                store(:routes, prog_routes, skip: true)
                store(:selected_route, prog_routes.first, skip: true)
                Lib::Storage["rev_override_#{router_entity&.id}"] = prog_rev
                Lib::Storage["last_base_rev_#{router_entity&.id}"] = prog_rev
                update
              end,
              on_complete: lambda do |result|
                sync_completed = true
                final_routes = result[:routes] || []
                final_rev = result[:revenue].to_i
                store(:routes, final_routes, skip: true)
                store(:selected_route, final_routes.first, skip: true)

                Lib::Storage["rev_override_#{router_entity&.id}"] = final_rev
                Lib::Storage["last_base_rev_#{router_entity&.id}"] = final_rev

                if result[:timed_out] || result[:error]
                  store(
                    :cmd_route_timeout_state,
                    {
                      entity_id: router_entity&.id,
                      action_count: current_action_id,
                      has_valid_routes: final_routes.any?,
                      revenue: final_rev,
                      error: result[:error],
                    },
                    skip: true
                  )
                else
                  store(:cmd_route_timeout_state, nil, skip: true)
                end

                store(:cmd_router_running, false)
                update
              end
            )
            update unless sync_completed
          end

          overlays = []
          overlays << h(View::Game::Dashboard::ManualRouteOverlay, game: @game, entity: entity, routes: @routes, selected_route: @selected_route) if show_manual_routes

          h(:div, {
              attrs: { id: 'dashboard-command-panel-bar' },
              style: {
                display: 'flex',
                flexDirection: 'column',
                width: '100%',
                height: '100%',
                boxSizing: 'border-box',
                backgroundColor: '#fff',
                position: 'relative',
                zIndex: 99_999,
                overflow: 'hidden',
                pointerEvents: 'auto',
              },
            }, [
              price_dialog_style,
              zone_1,
              zone_2,
              zone_3,
              *overlays,
            ].compact)
        end
      end
    end
  end
end

# rubocop:enable Layout/LineLength
