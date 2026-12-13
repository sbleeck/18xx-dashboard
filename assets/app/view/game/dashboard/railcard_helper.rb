# frozen_string_literal: true

# rubocop:disable Layout/LineLength
require 'view/game/corporation'
require 'view/game/dashboard/trains_data'

module View
  module Game
    module Dashboard
      module RailcardHelper
        FONT_MONEY = '"Courier New", Courier, monospace'
        COLOR_MONEY = '#4c1d95'

        TOOLTIP_CSS = '
          #viz-master-frame .cmd-company-tooltip,
          #viz-master-frame .status-company-tooltip,
          #viz-master-frame .cmd-corp-tooltip,
          #viz-master-frame .status-corp-tooltip {
            display: none !important;
          }
        '

        def self.closure_map_cache
          @closure_map_cache ||= {}
        end

        def minor_entity?(entity)
          return false unless entity

          (entity.respond_to?(:minor?) && entity.minor?) ||
            (defined?(Engine::Minor) && entity.is_a?(Engine::Minor)) ||
            (entity.respond_to?(:type) && entity.type.to_s == 'minor') ||
            (@game.respond_to?(:minors) && @game.minors&.include?(entity))
        end

        def resolve_target_hexes(target)
          return [] unless target
          return [] if target.is_a?(Engine::Train) || target.respond_to?(:rusts_on)

          # If the entity already has physical tokens placed on the board,
          # return no hexes so the hex itself is not highlighted (pulsing token handles location).
          if (target.respond_to?(:corporation?) && target.corporation?) || (target.respond_to?(:minor?) && target.minor?)
            has_placed = false
            if target.respond_to?(:tokens) && target.tokens
              has_placed = target.tokens.any? do |t|
                (t.respond_to?(:placed?) && t.placed?) || (t.respond_to?(:city) && t.city&.hex) || (t.respond_to?(:hex) && t.hex)
              end
            end
            return [] if has_placed
          end

          hexes = []
          abilities = []
          abilities.concat(target.all_abilities) if target.respond_to?(:all_abilities) && target.all_abilities
          abilities.concat(Array(target.abilities)) if target.respond_to?(:abilities) && target.abilities

          if @game.respond_to?(:abilities) && target.respond_to?(:all_abilities)
            %i[blocks_hexes teleport tile_lay hex_bonus assign_hexes reservation close].each do |type|
              ab = begin
                @game.abilities(target, type)
              rescue StandardError
                nil
              end
              abilities.concat(Array(ab)) if ab
            end
          end

          if @game&.class&.const_defined?(:COMPANIES)
            t_sym = target.respond_to?(:sym) ? target.sym.to_s : target.to_s
            t_name = target.respond_to?(:name) ? target.name.to_s : target.to_s
            raw_def = @game.class::COMPANIES.find { |c_def| c_def[:sym].to_s == t_sym || c_def[:name].to_s == t_name }
            if raw_def && raw_def[:abilities]
              raw_def[:abilities].each do |raw_ab|
                hexes.concat(Array(raw_ab[:hexes])) if raw_ab[:hexes]
                hexes << raw_ab[:hex] if raw_ab[:hex]
              end
            end
          end

          abilities.compact.uniq.each do |a|
            if a.respond_to?(:hexes) && a.hexes
              hexes.concat(Array(a.hexes))
            elsif a.respond_to?(:hex) && a.hex
              hex_id = a.hex.respond_to?(:id) ? a.hex.id : a.hex
              hexes << hex_id
            elsif a.respond_to?(:coordinates) && a.coordinates
              hexes.concat(Array(a.coordinates))
            end

            target_corp = nil
            if a.respond_to?(:corporation) && a.corporation
              target_corp = @game.corporation_by_id(a.corporation) || a.corporation
            elsif a.respond_to?(:minor) && a.minor
              target_corp = (@game.respond_to?(:minor_by_id) ? @game.minor_by_id(a.minor) : nil) || a.minor
            end

            hexes.concat(Array(target_corp.coordinates)) if target_corp.respond_to?(:coordinates) && target_corp&.coordinates
          end

          hexes.concat(Array(target.coordinates)) if target.respond_to?(:coordinates) && target.coordinates

          hexes << target.city.hex.id if target.respond_to?(:city) && target.city.respond_to?(:hex) && target.city&.hex

          if (target.respond_to?(:corporation?) && target.corporation?) || (target.respond_to?(:minor?) && target.minor?)
            placed_tokens = []
            if target.respond_to?(:tokens) && target.tokens
              placed_tokens = target.tokens.map { |t| t.city&.hex&.id || (t.respond_to?(:hex) && t.hex&.id) }.compact
            end

            if placed_tokens.any?
              hexes.concat(placed_tokens)
            elsif target.respond_to?(:coordinates) && target.coordinates
              hexes.concat(Array(target.coordinates))
            end
          end

          if target.respond_to?(:desc) && target.desc && @game.respond_to?(:hex_by_id)
            target.desc.scan(/\b[A-Za-z]\d{1,2}\b/).each do |h_id|
              hexes << h_id.upcase if @game.hex_by_id(h_id) || @game.hex_by_id(h_id.upcase)
            end
          end

          hexes.compact.map(&:to_s).uniq
        end

        def render_tooltip_style
          h(:style, {}, '
            .cmd-company-wrapper:hover .cmd-company-tooltip,
            .cmd-company-wrapper:hover .status-company-tooltip,
            .status-company-wrapper:hover .status-company-tooltip,
            .status-company-wrapper:hover .cmd-company-tooltip,
            .cmd-corp-wrapper:hover .cmd-corp-tooltip,
            .cmd-corp-wrapper:hover .status-corp-tooltip,
            .status-corp-wrapper:hover .status-corp-tooltip,
            .status-corp-wrapper:hover .cmd-corp-tooltip,
            #viz-master-frame .cmd-company-tooltip,
            #viz-master-frame .status-company-tooltip,
            #viz-master-frame .cmd-corp-tooltip,
            #viz-master-frame .status-corp-tooltip {
              display: none !important;
            }
          ')
        end

        def render_company_tooltip(title, subtitle, desc, val, rev, owner, hexes = [], price = nil, closure_text = nil)
          bottom_row = [
            h(:span, ['Value: ', h(:span, { style: { fontFamily: FONT_MONEY, fontWeight: 'bold', color: COLOR_MONEY } }, val)]),
          ]
          if price && !price.to_s.strip.empty?
            bottom_row << h(:span, ['Price: ', h(:span, { style: { fontFamily: FONT_MONEY, fontWeight: 'bold', color: COLOR_MONEY } }, price)])
          end
          bottom_row << h(:span, ['Revenue: ', h(:span, { style: { fontFamily: FONT_MONEY, fontWeight: 'bold', color: COLOR_MONEY } }, rev)])
          clean_desc = desc.to_s.gsub(%r{<br\s*/?>}i, ' ').gsub(%r{</?[^>]+>}, '').strip

          closure_banner =
            if closure_text && !closure_text.to_s.strip.empty?
              h(:div, {
                  style: {
                    marginTop: '6px',
                    padding: '4px 8px',
                    borderRadius: '4px',
                    backgroundColor: '#f5f3ff',
                    border: '1px solid #c4b5fd',
                    color: '#5b21b6',
                    fontSize: '0.75rem',
                    fontWeight: 'bold',
                    textAlign: 'center',
                    lineHeight: '1.25',
                  },
                }, closure_text.to_s)
            end

          card_container = h(:div, {
                               style: {
                                 width: '300px',
                                 maxWidth: '90vw',
                                 backgroundColor: '#ffffff',
                                 border: '2px solid #333333',
                                 borderRadius: '8px',
                                 boxShadow: '0 8px 24px rgba(0,0,0,0.35)',
                                 overflow: 'hidden',
                                 textAlign: 'left',
                                 boxSizing: 'border-box',
                                 fontFamily: '"Helvetica Neue", Helvetica, Arial, sans-serif',
                                 pointerEvents: 'none',
                               },
                             }, [
            h(:div, {
                style: {
                  backgroundColor: '#ffff00',
                  borderBottom: '2px solid #333333',
                  fontWeight: 'bold',
                  fontSize: '0.8rem',
                  textAlign: 'center',
                  padding: '5px 8px',
                  textTransform: 'uppercase',
                  color: '#000000',
                  letterSpacing: '0.04em',
                },
              }, title),
            h(:div, {
                style: {
                  padding: '10px 12px',
                  backgroundColor: '#ffffff',
                },
              }, [
              h(:div, {
                  style: {
                    fontWeight: 'bold',
                    fontSize: '0.95rem',
                    textAlign: 'center',
                    marginBottom: '6px',
                    color: '#111827',
                    lineHeight: '1.25',
                  },
                }, subtitle),
              h(:div, {
                  style: {
                    fontSize: '0.8rem',
                    lineHeight: '1.35',
                    marginBottom: '10px',
                    color: '#222222',
                    whiteSpace: 'normal',
                    wordBreak: 'break-word',
                  },
                }, clean_desc),
              h(:div, {
                  style: {
                    display: 'flex',
                    justifyContent: 'space-between',
                    fontSize: '0.78rem',
                    fontWeight: 'bold',
                    borderTop: '1px solid #e5e7eb',
                    paddingTop: '6px',
                    marginBottom: '4px',
                    color: '#111827',
                  },
                }, bottom_row),
              h(:div, {
                  style: {
                    fontSize: '0.78rem',
                    fontWeight: 'bold',
                    textAlign: 'center',
                    color: '#4b5563',
                  },
                }, "Owner: #{owner}"),
              closure_banner,
            ].compact),
          ])

          h(:div, {
              attrs: {
                class: 'status-company-tooltip cmd-company-tooltip',
                'data-hexes': Array(hexes).join(','),
              },
              style: {
                display: 'none',
              },
            }, [card_container])
        end

        def build_company_tooltip(c, price: nil)
          owner_name = c.owner&.name || 'Bank'
          desc_text = if c.respond_to?(:desc) && c.desc && !c.desc.to_s.strip.empty?
                        c.desc
                      elsif c.respond_to?(:abilities) && c.abilities&.any?
                        ability_descs = c.abilities.map do |a|
                          desc = nil
                          if a.respond_to?(:description)
                            begin
                              desc = a.description
                            rescue ScriptError, StandardError
                              desc = nil
                            end
                          end
                          desc ||= a.type.to_s.tr('_', ' ').capitalize if a.respond_to?(:type) && a.type
                          desc
                        end.compact
                        ability_descs.any? ? ability_descs.join(' ') : 'No special abilities.'
                      else
                        'No special abilities.'
                      end

          value_str = @game.format_currency(c.value || 0)
          revenue_str = @game.format_currency(c.revenue || 0)
          target_hexes = resolve_target_hexes(c)

          price_val = price
          if price_val.nil?
            if c.respond_to?(:discount) && c.discount && !c.discount.zero?
              price_val = c.respond_to?(:min_bid) ? c.min_bid : (c.value - c.discount)
            elsif c.respond_to?(:min_bid) && c.min_bid && c.respond_to?(:value) && c.min_bid != c.value
              price_val = c.min_bid
            elsif c.respond_to?(:min_price) && c.min_price && c.respond_to?(:value) && c.min_price != c.value
              price_val = c.min_price
            end
          end
          price_str = if price_val
                        price_val.is_a?(Numeric) ? @game.format_currency(price_val) : price_val.to_s
                      end

          closure_text = company_closure_summary(c)
          render_company_tooltip('Private Company', c.name, desc_text, value_str, revenue_str, owner_name, target_hexes, price_str, closure_text)
        end

        def company_hover_text(c, price: nil)
          return nil unless c

          owner_name = c.owner&.name || 'Bank'
          raw_desc = if c.respond_to?(:desc) && c.desc && !c.desc.to_s.strip.empty?
                       c.desc
                     elsif c.respond_to?(:abilities) && c.abilities&.any?
                       ability_descs = c.abilities.map do |a|
                         desc = nil
                         if a.respond_to?(:description)
                           begin
                             desc = a.description
                           rescue ScriptError, StandardError
                             desc = nil
                           end
                         end
                         desc ||= a.type.to_s.tr('_', ' ').capitalize if a.respond_to?(:type) && a.type
                         desc
                       end.compact
                       ability_descs.any? ? ability_descs.join(' ') : 'No special abilities.'
                     else
                       'No special abilities.'
                     end

          clean_desc = raw_desc.to_s.gsub(%r{<br\s*/?>}i, "\n").gsub(%r{</?[^>]+>}, '').strip

          value_str = @game.format_currency(c.value || 0)
          revenue_str = @game.format_currency(c.revenue || 0)

          price_val = price
          if price_val.nil?
            if c.respond_to?(:discount) && c.discount && !c.discount.zero?
              price_val = c.respond_to?(:min_bid) ? c.min_bid : (c.value - c.discount)
            elsif c.respond_to?(:min_bid) && c.min_bid && c.respond_to?(:value) && c.min_bid != c.value
              price_val = c.min_bid
            elsif c.respond_to?(:min_price) && c.min_price && c.respond_to?(:value) && c.min_price != c.value
              price_val = c.min_price
            end
          end
          price_str = if price_val
                        price_val.is_a?(Numeric) ? @game.format_currency(price_val) : price_val.to_s
                      end

          lines = [c.name.to_s]
          lines << clean_desc unless clean_desc.empty?
          finance = ["Value: #{value_str}"]
          finance << "Price: #{price_str}" if price_str && !price_str.strip.empty?
          finance << "Revenue: #{revenue_str}"
          lines << finance.join(' | ')
          lines << "Owner: #{owner_name}"
          closure_text = company_closure_summary(c)
          lines << "Closes: #{closure_text.sub(/^Closes\s+/i, '')}" if closure_text && !closure_text.empty?
          lines.join("\n")
        end

        def render_price_dialog(title, storage_key, min_price, max_price, on_confirm, on_cancel)
          stored = Lib::Storage[storage_key]
          val_i = stored ? stored.to_i : min_price
          val_i = min_price if val_i < min_price
          val_i = max_price if val_i > max_price
          current_val = val_i.to_s

          modal_box = h(:div, {
                          style: {
                            backgroundColor: '#ffffff',
                            border: '2px solid #333333',
                            borderRadius: '8px',
                            padding: '1.5rem',
                            boxShadow: '0px 10px 30px rgba(0,0,0,0.5)',
                            color: '#000000',
                            minWidth: '260px',
                            textAlign: 'center',
                            boxSizing: 'border-box',
                          },
                        }, [
            h(:div, { style: { fontSize: '0.85rem', fontWeight: 'bold', marginBottom: '0.8rem', whiteSpace: 'nowrap' } }, title),
            h(:input, {
                key: storage_key,
                style: {
                  display: 'block',
                  width: '100%',
                  marginBottom: '0.8rem',
                  boxSizing: 'border-box',
                  padding: '5px 8px',
                  fontSize: '1rem',
                  fontFamily: FONT_MONEY,
                  fontWeight: 'bold',
                  color: COLOR_MONEY,
                },
                props: {
                  value: current_val,
                },
                attrs: {
                  type: 'number',
                  min: min_price.to_s,
                  max: max_price.to_s,
                },
                on: {
                  input: lambda { |event|
                    Lib::Storage[storage_key] = `#{event}.target.value`
                    update
                  },
                },
              }),
            h(:button, {
                style: {
                  display: 'block',
                  width: '100%',
                  marginBottom: '0.2rem',
                  cursor: 'pointer',
                  fontSize: '0.75rem',
                  fontWeight: 'bold',
                  padding: '3px 6px',
                  backgroundColor: '#007bff',
                  border: '1px solid #0056b3',
                  color: '#ffffff',
                  borderRadius: '3px',
                },
                on: {
                  click: lambda {
                    price_value = Lib::Storage[storage_key].to_i
                    price_value = min_price if price_value < min_price
                    price_value = max_price if price_value > max_price

                    Lib::Storage[storage_key] = nil
                    on_confirm.call(price_value)
                  },
                },
              }, 'Confirm'),
            h(:button, {
                style: {
                  display: 'block',
                  width: '100%',
                  cursor: 'pointer',
                  fontSize: '0.75rem',
                  padding: '3px 6px',
                  backgroundColor: '#e0e0e0',
                  border: '1px solid #999',
                  borderRadius: '3px',
                },
                on: {
                  click: lambda {
                    Lib::Storage[storage_key] = nil
                    on_cancel.call
                  },
                },
              }, 'Cancel'),
          ])

          h(:div, {
              attrs: { id: "dialog_#{storage_key}" },
              style: {
                position: 'fixed',
                top: '0',
                left: '0',
                width: '100vw',
                height: '100vh',
                backgroundColor: 'rgba(0, 0, 0, 0.4)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                zIndex: '2147483647',
              },
            }, [modal_box])
        end

        def show_price_dialog(title, min_price, max_price, default_val, on_confirm, on_cancel = nil)
          %x{
            var dashboardRoot = document.getElementById('viz-master-frame');
            if (!dashboardRoot) return;
            var existing = dashboardRoot.querySelector('#railcard-dialog-portal');
            if (existing) { existing.remove(); }

            var overlay = document.createElement('div');
            overlay.id = 'railcard-dialog-portal';
            overlay.style.cssText = 'position:fixed;top:0;left:0;width:100vw;height:100vh;background:transparent;display:flex;align-items:center;justify-content:center;z-index:2147483647;box-sizing:border-box;';

            var box = document.createElement('div');
            box.style.cssText = 'background:#ffffff;border:2px solid #333333;border-radius:8px;padding:1.5rem;box-shadow:0px 12px 36px rgba(0,0,0,0.6);color:#000000;min-width:280px;max-width:90vw;text-align:center;box-sizing:border-box;';

            var titleEl = document.createElement('div');
            titleEl.style.cssText = 'font-size:0.95rem;font-weight:bold;margin-bottom:0.8rem;color:#111;word-break:break-word;cursor:move;user-select:none;';
            titleEl.title = 'Drag to move';
            titleEl.innerText = #{title};
            box.appendChild(titleEl);

            var inputEl = document.createElement('input');
            inputEl.type = 'number';
            inputEl.min = String(#{min_price});
            inputEl.max = String(#{max_price});
            inputEl.value = String(#{default_val});
            inputEl.style.cssText = 'display:block;width:100%;margin-bottom:0.8rem;box-sizing:border-box;padding:6px 10px;font-size:1.1rem;font-family:"Courier New",Courier,monospace;font-weight:bold;color:#4c1d95;text-align:center;border:1px solid #999;border-radius:4px;';
            box.appendChild(inputEl);

            var confirmBtn = document.createElement('button');
            confirmBtn.innerText = 'Confirm';
            confirmBtn.style.cssText = 'display:block;width:100%;margin-bottom:0.4rem;cursor:pointer;font-size:0.85rem;font-weight:bold;padding:6px 12px;background-color:#007bff;border:1px solid #0056b3;color:#ffffff;border-radius:4px;';
            confirmBtn.onclick = function() {
              var val = parseInt(inputEl.value, 10);
              if (isNaN(val) || val < #{min_price}) val = #{min_price};
              if (val > #{max_price}) val = #{max_price};
              overlay.remove();
              if (#{on_confirm}) {
                if (typeof #{on_confirm} === 'function') {
                  #{on_confirm}(val);
                } else if (#{on_confirm}['$call']) {
                  #{on_confirm}['$call'](val);
                }
              }
            };
            box.appendChild(confirmBtn);

            var cancelBtn = document.createElement('button');
            cancelBtn.innerText = 'Cancel';
            cancelBtn.style.cssText = 'display:block;width:100%;cursor:pointer;font-size:0.85rem;padding:6px 12px;background-color:#e0e0e0;border:1px solid #999;border-radius:4px;color:#333;';
            cancelBtn.onclick = function() {
              overlay.remove();
              if (#{on_cancel}) {
                if (typeof #{on_cancel} === 'function') {
                  #{on_cancel}();
                } else if (#{on_cancel}['$call']) {
                  #{on_cancel}['$call']();
                }
              }
            };
            box.appendChild(cancelBtn);

            inputEl.onkeydown = function(e) {
              if (e.key === 'Enter') { confirmBtn.click(); }
              else if (e.key === 'Escape') { cancelBtn.click(); }
            };

            overlay.onclick = function(e) {
              if (e.target === overlay) { cancelBtn.click(); }
            };

            box.onmousedown = function(e) {
              if (e.target === inputEl || e.target === confirmBtn || e.target === cancelBtn) return;
              e.preventDefault();

              var rect = box.getBoundingClientRect();
              box.style.position = 'fixed';
              box.style.left = rect.left + 'px';
              box.style.top = rect.top + 'px';
              box.style.transform = 'none';
              box.style.margin = '0';
              overlay.style.display = 'block';

              var startX = e.clientX;
              var startY = e.clientY;
              var initialLeft = rect.left;
              var initialTop = rect.top;

              var onMouseMove = function(moveEvent) {
                var dx = moveEvent.clientX - startX;
                var dy = moveEvent.clientY - startY;
                var newLeft = initialLeft + dx;
                var newTop = initialTop + dy;

                newLeft = Math.max(10, Math.min(window.innerWidth - box.offsetWidth - 10, newLeft));
                newTop = Math.max(10, Math.min(window.innerHeight - box.offsetHeight - 10, newTop));

                box.style.left = newLeft + 'px';
                box.style.top = newTop + 'px';
              };

              var onMouseUp = function() {
                document.removeEventListener('mousemove', onMouseMove);
                document.removeEventListener('mouseup', onMouseUp);
              };

              document.addEventListener('mousemove', onMouseMove);
              document.addEventListener('mouseup', onMouseUp);
            };

            overlay.appendChild(box);
            dashboardRoot.appendChild(overlay);

            setTimeout(function() {
              inputEl.focus();
              inputEl.select();
            }, 50);
          }
          nil
        end

        def major_corporation?(entity)
          return false unless entity

          is_corporation = (entity.respond_to?(:corporation?) && entity.corporation?) ||
                           (defined?(Engine::Corporation) && entity.is_a?(Engine::Corporation))
          return false unless is_corporation

          # If the entity has an explicit logo or operates as a corporation (like 1846 minors),
          # retain major display status so logos and status cards render correctly.
          has_logo = entity.respond_to?(:logo) && entity.logo && !entity.logo.to_s.empty?
          return true if has_logo

          # Otherwise exclude entities explicitly tagged as pure minors without corporate logos
          !minor_entity?(entity)
        end

        def build_entity_tooltip(entity, price: nil)
          return nil unless entity

          is_company =
            (entity.respond_to?(:company?) && entity.company?) ||
            (defined?(Engine::Company) && entity.is_a?(Engine::Company))

          if is_company
            build_company_tooltip(entity, price: price)
          elsif minor_entity?(entity) || major_corporation?(entity)
            render_corp_tooltip(entity)
          end
        end

        def tooltip_last_laid_hexes(entity)
          return [] unless entity && @game
          if @game.round.respond_to?(:laid_hexes) &&
             ((@game.respond_to?(:current_entity) && @game.current_entity == entity) ||
              (@game.round.respond_to?(:current_entity) && @game.round.current_entity == entity)) &&
             @game.round.laid_hexes&.any?
            return @game.round.laid_hexes.map { |h| h.respond_to?(:id) ? h.id.to_s : h.to_s }.uniq
          end

          if entity.respond_to?(:operating_history) && entity.operating_history&.any?
            info = entity.operating_history.values.reverse.find do |entry|
              entry.respond_to?(:laid_hexes) && entry.laid_hexes&.any?
            end
            return info.laid_hexes.map { |h| h.respond_to?(:id) ? h.id.to_s : h.to_s }.uniq if info
          end
          []
        rescue StandardError
          []
        end

        def tooltip_last_run(entity)
          return ['No recorded run', nil] unless entity.respond_to?(:operating_history) && entity.operating_history&.any?

          run = entity.operating_history.values.last
          revenue = if run.respond_to?(:revenue)
                      run.revenue
                    else
                      (run.is_a?(Hash) ? (run[:revenue] || run['revenue']) : nil)
                    end
          dividend = if run.respond_to?(:dividend)
                       run.dividend
                     else
                       (run.is_a?(Hash) ? (run[:dividend] || run['dividend']) : nil)
                     end
          kind = (dividend.respond_to?(:kind) ? dividend.kind : dividend).to_s.downcase
          held = if run.respond_to?(:withheld?)
                   run.withheld?
                 elsif run.respond_to?(:withhold?)
                   run.withhold?
                 else
                   kind.start_with?('withhold', 'held', 'hold')
                 end
          half = run.respond_to?(:half?) ? run.half? : kind.start_with?('half', 'split')
          amount = revenue.nil? ? nil : @game.format_currency(revenue)
          label = if amount.nil?
                    'No recorded revenue'
                  elsif held
                    "Withheld (#{amount})"
                  elsif half
                    "Half paid (#{amount})"
                  elsif kind.empty?
                    amount
                  else
                    "#{kind.split('_').map(&:capitalize).join(' ')} (#{amount})"
                  end
          [label, revenue]
        rescue StandardError
          ['No recorded run', nil]
        end

        def render_corp_tooltip(entity)
          return nil unless entity

          is_corporation =
            (entity.respond_to?(:corporation?) && entity.corporation?) ||
            (defined?(Engine::Corporation) && entity.is_a?(Engine::Corporation))

          is_minor =
            (entity.respond_to?(:minor?) && entity.minor?) ||
            (defined?(Engine::Minor) && entity.is_a?(Engine::Minor))

          return nil unless is_corporation || is_minor

          last_laid_hexes = tooltip_last_laid_hexes(entity)
          target_hexes = (resolve_target_hexes(entity) + last_laid_hexes).uniq

          corp_name = if entity.respond_to?(:full_name) && entity.full_name && !entity.full_name.to_s.empty?
                        entity.full_name.to_s
                      elsif entity.respond_to?(:name) && entity.name && !entity.name.to_s.empty?
                        entity.name.to_s
                      else
                        entity.id.to_s
                      end

          corp_symbol = (entity.respond_to?(:sym) && entity.sym ? entity.sym : entity.id).to_s
          corp_bg = entity.respond_to?(:color) && entity.color ? entity.color : '#4169e1'
          corp_text = entity.respond_to?(:text_color) && entity.text_color ? entity.text_color : '#ffffff'

          logo_src = if entity.respond_to?(:logo) && entity.logo && !entity.logo.to_s.empty?
                       entity.logo
                     elsif entity.respond_to?(:simple_logo) && entity.simple_logo && !entity.simple_logo.to_s.empty?
                       entity.simple_logo
                     end

          logo_node = if logo_src
                        h(:img, {
                            attrs: { src: logo_src, alt: corp_name },
                            style: {
                              width: '34px',
                              height: '34px',
                              minWidth: '34px',
                              objectFit: 'contain',
                              display: 'block',
                              borderRadius: '4px',
                            },
                          })
                      else
                        sym_text = (entity.respond_to?(:sym) ? entity.sym : entity.id).to_s
                        h(:div, {
                            style: {
                              width: '32px',
                              height: '32px',
                              minWidth: '32px',
                              borderRadius: '4px',
                              backgroundColor: '#ffffff',
                              color: corp_bg,
                              fontSize: '0.9rem',
                              fontWeight: 'bold',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              boxShadow: '0 1px 3px rgba(0,0,0,0.25)',
                            },
                          }, sym_text)
                      end

          header_node = h(:div, {
                            style: {
                              backgroundColor: corp_bg,
                              color: corp_text,
                              padding: '8px 12px',
                              display: 'flex',
                              alignItems: 'center',
                              gap: '10px',
                              borderTopLeftRadius: '6px',
                              borderTopRightRadius: '6px',
                            },
                          }, [
                            logo_node,
                            h(:div, {
                                style: {
                                  fontSize: '0.95rem',
                                  fontWeight: 'bold',
                                  lineHeight: '1.25',
                                  color: corp_text,
                                  wordBreak: 'break-word',
                                },
                              }, [
                                h(:div, { style: { fontSize: '1rem', fontWeight: '900', lineHeight: '1.15', whiteSpace: 'normal', overflowWrap: 'anywhere' } }, corp_name),
                                h(:div, { style: { fontSize: '0.72rem', fontWeight: '700', opacity: '0.9', marginTop: '2px' } }, "Symbol: #{corp_symbol}"),
                              ]),
                          ])

          director_name = if entity.respond_to?(:owner) && entity.owner
                            entity.owner.name.to_s
                          elsif entity.respond_to?(:closed?) && entity.closed?
                            'Closed'
                          else
                            'None (Unfloated)'
                          end

          director_row = h(:div, {
                             style: {
                               fontSize: '0.82rem',
                               marginBottom: '8px',
                               display: 'flex',
                               alignItems: 'center',
                               gap: '4px',
                             },
                           }, [
                             h(:span, { style: { fontWeight: 'bold', color: '#111827' } }, 'Director: '),
                             h(:span, { style: { color: '#374151' } }, director_name),
                           ])

          abilities = []
          abilities.concat(entity.all_abilities) if entity.respond_to?(:all_abilities) && entity.all_abilities
          abilities.concat(Array(entity.abilities)) if entity.respond_to?(:abilities) && entity.abilities

          if @game.respond_to?(:abilities)
            %i[blocks_hexes teleport tile_lay hex_bonus assign_hexes reservation close base description borrow_train train_limit].each do |type|
              ab = begin; @game.abilities(entity, type); rescue StandardError; nil; end
              abilities.concat(Array(ab)) if ab
            end
          end

          ability_descs = abilities.compact.uniq.map do |a|
            desc = nil
            begin; desc = a.description; rescue StandardError; nil; end if a.respond_to?(:description)
            begin; desc = a.desc; rescue StandardError; nil; end if !desc && a.respond_to?(:desc)
            desc ||= a.type.to_s.tr('_', ' ').capitalize if a.respond_to?(:type) && a.type
            desc ? desc.to_s.gsub(%r{<br\s*/?>}i, ' ').gsub(%r{</?[^>]+>}, '').strip : nil
          end.compact.reject(&:empty?).uniq

          abilities_content = [
            h(:div, {
                style: {
                  fontSize: '0.82rem',
                  fontWeight: 'bold',
                  color: '#111827',
                  marginBottom: '4px',
                },
              }, 'Abilities:'),
          ]

          if ability_descs.any?
            ability_descs.each do |desc|
              abilities_content << h(:div, {
                                       style: {
                                         fontSize: '0.78rem',
                                         lineHeight: '1.35',
                                         color: '#374151',
                                         paddingLeft: '8px',
                                         borderLeft: "3px solid #{corp_bg}",
                                         marginBottom: '4px',
                                       },
                                     }, desc)
            end
          else
            abilities_content << h(:div, {
                                     style: {
                                       fontSize: '0.78rem',
                                       fontStyle: 'italic',
                                       color: '#6b7280',
                                       paddingLeft: '8px',
                                     },
                                   }, 'None')
          end

          last_run_label, last_run_revenue = tooltip_last_run(entity)
          last_hex_text = last_laid_hexes.any? ? last_laid_hexes.join(', ') : 'None recorded'
          run_color = last_run_label.start_with?('Withheld') ? '#b91c1c' : COLOR_MONEY
          operations_content = [
            h(:div, { style: { borderTop: '1px solid #e5e7eb', marginTop: '8px', paddingTop: '8px' } }, [
              h(:div, { style: { fontSize: '0.72rem', fontWeight: '800', color: '#6b7280', textTransform: 'uppercase', letterSpacing: '0.05em', marginBottom: '3px' } }, 'Last run'),
              h(:div, { style: { fontFamily: FONT_MONEY, fontSize: '0.82rem', fontWeight: 'bold', color: run_color, whiteSpace: 'normal', overflowWrap: 'anywhere' } }, last_run_label),
            ]),
            h(:div, { style: { marginTop: '8px' } }, [
              h(:div, { style: { fontSize: '0.72rem', fontWeight: '800', color: '#6b7280', textTransform: 'uppercase', letterSpacing: '0.05em', marginBottom: '3px' } }, 'Last hex built'),
              h(:div, { style: { fontFamily: FONT_MONEY, fontSize: '0.82rem', fontWeight: 'bold', color: corp_bg, whiteSpace: 'normal', overflowWrap: 'anywhere' } }, last_hex_text),
            ]),
            h(:div, { style: { marginTop: '9px', padding: '6px 8px', borderRadius: '5px', backgroundColor: '#eff6ff', color: '#1d4ed8', fontSize: '0.72rem', lineHeight: '1.3', whiteSpace: 'normal', overflowWrap: 'anywhere' } }, ''),
          ]

          body_node = h(:div, {
                          style: {
                            padding: '10px 12px',
                            backgroundColor: '#ffffff',
                          },
                        }, [
                          director_row,
                          *abilities_content,
                          *operations_content,
                        ])

          card_container = h(:div, {
                               style: {
                                 width: '320px',
                                 maxWidth: '90vw',
                                 backgroundColor: '#ffffff',
                                 border: '2px solid #333333',
                                 borderRadius: '8px',
                                 boxShadow: '0 8px 24px rgba(0,0,0,0.35)',
                                 overflow: 'hidden',
                                 textAlign: 'left',
                                 boxSizing: 'border-box',
                                 fontFamily: '"Helvetica Neue", Helvetica, Arial, sans-serif',
                                 pointerEvents: 'none',
                               },
                             }, [header_node, body_node])

          h(:div, {
              attrs: {
                class: 'status-corp-tooltip cmd-corp-tooltip',
                'data-hexes': target_hexes.join(','),
              },
              style: {
                display: 'none',
              },
            }, [card_container])
        end

        def game_id_str
          return @game.title.to_s.downcase if @game.respond_to?(:title) && @game.title

          mod = @game.class.name.split('::')[2]
          mod ? mod.sub(/^G/, '').downcase : ''
        end

        def game_fs_key
          return '' unless @game
          return @railcard_game_fs_key if defined?(@railcard_game_fs_key) && @railcard_game_fs_key_game_id == @game.object_id

          @railcard_game_fs_key_game_id = @game.object_id
          key = if @game.class.respond_to?(:meta) && @game.class.meta.respond_to?(:fs_name) && @game.class.meta.fs_name
                  @game.class.meta.fs_name.to_s.sub(/^g_/, '')
                elsif @game.respond_to?(:meta) && @game.meta.respond_to?(:fs_name) && @game.meta.fs_name
                  @game.meta.fs_name.to_s.sub(/^g_/, '')
                else
                  mod = @game.class.name.to_s.split('::')[2]
                  if mod
                    mod.sub(/^G/, '')
                       .gsub(/([A-Z\d]+)([A-Z][a-z])/, '\1_\2')
                       .gsub(/([a-z\d])([A-Z])/, '\1_\2')
                       .downcase
                  else
                    game_id_str.tr(' -', '__')
                  end
                end
          @railcard_game_fs_key = key
        end

        def curated_game_trains
          return {} unless @game
          return @railcard_curated_trains if defined?(@railcard_curated_trains) && @railcard_curated_trains_game_id == @game.object_id

          @railcard_curated_trains_game_id = @game.object_id
          store = (Engine::TRAINS_DATA if defined?(Engine::TRAINS_DATA)) || {}
          games_map = store['games'] || store[:games] || {}
          return @railcard_curated_trains = {} unless games_map.is_a?(Hash) && !games_map.empty?

          resolved = {}
          chain = []
          visited = {}
          cur_key = game_fs_key
          while cur_key && !cur_key.empty? && !visited[cur_key]
            visited[cur_key] = true
            cfg = games_map[cur_key] || games_map[cur_key.to_sym]
            break unless cfg.is_a?(Hash)

            chain.unshift(cfg)
            cur_key = (cfg['inherits'] || cfg[:inherits]).to_s
          end

          chain.each do |cfg|
            trains_hash = cfg['trains'] || cfg[:trains]
            next unless trains_hash.is_a?(Hash)

            trains_hash.each do |t_name, t_data|
              resolved[t_name.to_s] = t_data if t_data.is_a?(Hash)
            end
          end

          @railcard_curated_trains = resolved
        end

        def curated_train_entry(train_name)
          table = curated_game_trains
          return nil if table.empty? || train_name.nil?

          raw = train_name.to_s.tr('()', '').strip
          return nil if raw.empty?

          return table[raw] if table.key?(raw)

          table.each do |k, v|
            return v if k.casecmp?(raw)
          end

          clean = raw.sub(/\*+$/, '').strip
          if clean != raw
            return table[clean] if table.key?(clean)

            table.each do |k, v|
              return v if k.casecmp?(clean)
            end
          end

          nil
        end

        def resolve_train_entity(train_or_name)
          return nil unless train_or_name && @game
          return train_or_name if train_or_name.respond_to?(:rusts_on) || train_or_name.respond_to?(:distance)

          name_str = train_or_name.to_s.tr('()', '').strip
          depot_trains = @game.respond_to?(:depot) && @game.depot.respond_to?(:trains) ? (@game.depot.trains || []) : []
          all_corps = @game.respond_to?(:all_corporations) ? (@game.all_corporations || []) : []
          corp_trains = all_corps.flat_map { |c| c.trains || [] }

          (depot_trains + corp_trains).find { |t| t.name.to_s == name_str || t.sym.to_s == name_str }
        end

        def game_phases
          if @game.respond_to?(:phases) && @game.phases.is_a?(Array)
            @game.phases
          elsif @game.respond_to?(:phase) && @game.phase.respond_to?(:phases)
            @game.phase.phases
          else
            []
          end
        end

        def all_game_train_definitions
          return @all_game_train_definitions if @all_game_train_definitions && @cached_game_trains == @game

          @cached_game_trains = @game
          list = []

          list.concat(@game.depot.trains) if @game.respond_to?(:depot) && @game.depot.respond_to?(:trains) && @game.depot.trains
          if @game.respond_to?(:all_corporations) && @game.all_corporations
            list.concat(@game.all_corporations.flat_map { |c| c.trains || [] })
          elsif @game.respond_to?(:corporations) && @game.corporations
            list.concat(@game.corporations.flat_map { |c| c.trains || [] })
          end
          list.concat(@game.minors.flat_map { |m| m.trains || [] }) if @game.respond_to?(:minors) && @game.minors
          list.concat(@game.class::TRAINS) if @game.class.const_defined?(:TRAINS) && @game.class::TRAINS.is_a?(Array)

          @all_game_train_definitions = list.compact.uniq do |t|
            (if t.is_a?(Hash)
               t[:name]
             else
               (t.respond_to?(:name) ? t.name : t.to_s)
             end).to_s
          end
        end

        def train_phase_name(train_or_name)
          return nil unless train_or_name && @game

          phases = game_phases
          return nil if phases.empty?

          train = resolve_train_entity(train_or_name)

          if train
            if train.respond_to?(:available_on) && train.available_on
              av = train.available_on.to_s
              return av if phases.any? { |p| p[:name].to_s == av }
            end
            if train.respond_to?(:phase) && train.phase
              ph = train.phase
              ph_name = if ph.respond_to?(:name)
                          ph.name.to_s
                        else
                          (ph.is_a?(Hash) ? (ph[:name] || ph['name']).to_s : ph.to_s)
                        end
              return ph_name if phases.any? { |p| p[:name].to_s == ph_name }
            end
          end

          raw_str = (if train.respond_to?(:name)
                       train.name
                     elsif train_or_name.is_a?(Hash)
                       train_or_name[:name]
                     else
                       train_or_name.to_s
                     end).tr('()', '').strip
          sym_str = (if train.respond_to?(:sym)
                       train.sym
                     elsif train_or_name.is_a?(Hash)
                       train_or_name[:sym] || train_or_name[:name]
                     else
                       raw_str
                     end).to_s

          matching = phases.find do |p|
            p[:name].to_s == raw_str ||
              p[:name].to_s == sym_str ||
              p[:train].to_s == sym_str ||
              p[:train].to_s == raw_str ||
              (p[:trains] && Array(p[:trains]).map(&:to_s).any? { |s| [sym_str, raw_str].include?(s) })
          end
          return matching[:name].to_s if matching

          if raw_str =~ /^(\d+)[^0-9]/
            base = Regexp.last_match(1)
            return base if phases.any? { |p| p[:name].to_s == base }
          end

          nil
        end

        def phase_index(train_or_name)
          return -1 unless train_or_name && @game

          ph_name = train_phase_name(train_or_name)
          if ph_name
            idx = game_phases.index { |p| p[:name].to_s == ph_name }
            return idx if idx
          end

          str = (if train_or_name.is_a?(Hash)
                   train_or_name[:name]
                 else
                   (train_or_name.respond_to?(:name) ? train_or_name.name : train_or_name.to_s)
                 end).to_s.tr('()', '').strip.downcase
          protos = all_game_train_definitions
          idx = protos.index do |t|
            n = (if t.is_a?(Hash)
                   t[:name]
                 else
                   (t.respond_to?(:name) ? t.name : t.to_s)
                 end).to_s.tr('()', '').strip.downcase
            s = (if t.is_a?(Hash)
                   t[:sym] || t[:name]
                 else
                   (t.respond_to?(:sym) ? t.sym : t.to_s)
                 end).to_s.tr('()', '').strip.downcase
            n == str || s == str || n.start_with?(str)
          end
          return idx if idx

          -1
        end

        def train_dom_slug(raw)
          raw.to_s.tr('()', '').strip.downcase.tr('+/ ', 'p__').gsub(/[^a-z0-9_]/, '')
        end

        def train_entity_for_variant(train, variant_name, price = nil)
          return train unless train
          return train if variant_name.nil? || variant_name.to_s == train.name.to_s

          variant_train = train.dup
          if variant_train.respond_to?(:variant=) &&
             variant_train.respond_to?(:variants) &&
             variant_train.variants&.key?(variant_name.to_s)
            begin
              variant_train.variant = variant_name.to_s
              return variant_train
            rescue StandardError
            end
          end

          v_spec = nil
          if train.respond_to?(:variants) && train.variants
            v_spec = train.variants[variant_name.to_s] || train.variants[variant_name]
          end
          variant_train.instance_variable_set(:@name, variant_name.to_s)
          variant_train.instance_variable_set(:@price, price) if price
          if v_spec.is_a?(Hash)
            variant_train.instance_variable_set(:@distance, v_spec[:distance]) if v_spec.key?(:distance)
            variant_train.instance_variable_set(:@rusts_on, v_spec[:rusts_on]) if v_spec.key?(:rusts_on)
            variant_train.instance_variable_set(:@obsolete_on, v_spec[:obsolete_on]) if v_spec.key?(:obsolete_on)
            variant_train.instance_variable_set(:@discount, v_spec[:discount]) if v_spec.key?(:discount)
          end
          variant_train
        rescue StandardError
          train
        end

        def all_game_train_variants
          return @all_game_train_variants if @all_game_train_variants && @cached_game_train_variants == @game

          @cached_game_train_variants = @game
          entries = []
          seen = {}

          add_entry = lambda do |name, sym, rusts_on, obsolete_on, train_obj = nil|
            n_str = name.to_s.tr('()', '').strip
            s_str = (sym || n_str).to_s.tr('()', '').strip
            return if n_str.empty?

            key = "#{s_str}::#{n_str}"
            return if seen[key]

            seen[key] = true
            entries << {
              name: n_str,
              sym: s_str,
              rusts_on: Array(rusts_on).compact.map(&:to_s).reject(&:empty?),
              obsolete_on: Array(obsolete_on).compact.map(&:to_s).reject(&:empty?),
              train: train_obj,
            }
          end

          raw_trains = []
          raw_trains.concat(@game.depot.trains) if @game.respond_to?(:depot) && @game.depot.respond_to?(:trains) && @game.depot.trains
          if @game.respond_to?(:all_corporations) && @game.all_corporations
            raw_trains.concat(@game.all_corporations.flat_map { |c| c.trains || [] })
          elsif @game.respond_to?(:corporations) && @game.corporations
            raw_trains.concat(@game.corporations.flat_map { |c| c.trains || [] })
          end
          raw_trains.concat(@game.minors.flat_map { |m| m.trains || [] }) if @game.respond_to?(:minors) && @game.minors

          raw_trains.compact.each do |t|
            base_sym = t.respond_to?(:sym) && t.sym ? t.sym.to_s : t.name.to_s
            add_entry.call(
              t.name,
              base_sym,
              (t.respond_to?(:rusts_on) ? t.rusts_on : nil),
              (t.respond_to?(:obsolete_on) ? t.obsolete_on : nil),
              t
            )

            next unless t.respond_to?(:variants) && t.variants.is_a?(Hash) && t.variants.size > 1

            t.variants.each do |v_key, v_data|
              v_name = if v_data.is_a?(Hash)
                         (v_data[:name] || v_data['name'] || v_key).to_s
                       else
                         v_key.to_s
                       end
              v_train = train_entity_for_variant(t, v_name)
              add_entry.call(
                v_name,
                base_sym,
                (v_train.respond_to?(:rusts_on) ? v_train.rusts_on : nil),
                (v_train.respond_to?(:obsolete_on) ? v_train.obsolete_on : nil),
                v_train
              )
            end
          end

          if @game.class.const_defined?(:TRAINS) && @game.class::TRAINS.is_a?(Array)
            @game.class::TRAINS.each do |td|
              next unless td.is_a?(Hash)

              base_name = (td[:name] || td['name']).to_s
              base_sym = (td[:sym] || td['sym'] || base_name).to_s
              base_rusts = td[:rusts_on] || td['rusts_on']
              base_obs = td[:obsolete_on] || td['obsolete_on']
              add_entry.call(base_name, base_sym, base_rusts, base_obs, nil)

              variants = td[:variants] || td['variants']
              next unless variants.is_a?(Array)

              variants.each do |vd|
                next unless vd.is_a?(Hash)

                v_name = (vd[:name] || vd['name']).to_s
                v_rusts = vd.key?(:rusts_on) ? vd[:rusts_on] : (vd.key?('rusts_on') ? vd['rusts_on'] : base_rusts)
                v_obs = vd.key?(:obsolete_on) ? vd[:obsolete_on] : (vd.key?('obsolete_on') ? vd['obsolete_on'] : base_obs)
                add_entry.call(v_name, base_sym, v_rusts, v_obs, nil)
              end
            end
          end

          @all_game_train_variants = entries
        end

        def train_non_sym_triggers
          return @train_non_sym_triggers if @train_non_sym_triggers && @cached_non_sym_triggers_game == @game

          @cached_non_sym_triggers_game = @game
          entries = all_game_train_variants
          non_sym_names = {}
          entries.each do |e|
            non_sym_names[e[:name]] = true if e[:name] != e[:sym]
          end

          triggers = {}
          entries.each do |e|
            (e[:rusts_on] + e[:obsolete_on]).each do |r|
              triggers[r] = true if non_sym_names[r]
            end
          end
          @train_non_sym_triggers = triggers
        end

        def resolve_train_variant_entry(train_or_name)
          return nil unless train_or_name && @game

          if train_or_name.is_a?(Hash) && train_or_name.key?(:sym) && train_or_name.key?(:rusts_on)
            return train_or_name
          end

          entries = all_game_train_variants
          if train_or_name.respond_to?(:name) && train_or_name.respond_to?(:sym)
            t_name = train_or_name.name.to_s.tr('()', '').strip
            t_sym = train_or_name.sym.to_s.tr('()', '').strip
            matched = entries.find { |e| e[:name] == t_name && e[:sym] == t_sym } ||
                      entries.find { |e| e[:name] == t_name }
            return matched if matched

            return {
              name: t_name,
              sym: t_sym,
              rusts_on: Array(train_or_name.respond_to?(:rusts_on) ? train_or_name.rusts_on : nil).compact.map(&:to_s).reject(&:empty?),
              obsolete_on: Array(train_or_name.respond_to?(:obsolete_on) ? train_or_name.obsolete_on : nil).compact.map(&:to_s).reject(&:empty?),
              train: train_or_name,
            }
          end

          raw = train_or_name.to_s.tr('()', '').strip
          entries.find { |e| e[:name] == raw } ||
            entries.find { |e| e[:sym] == raw } ||
            entries.find { |e| e[:name].casecmp?(raw) || e[:sym].casecmp?(raw) }
        end

        # Exact engine-driven rust/obsolete matching:
        # 1. Exact train/variant name match (handles 1837 4->2, 3G->1G, 5+2->3+1, 18CZ 4+4f->2+2b, 2038, 1833NE).
        # 2. Parent sym match for multi-variant trains (1846 7/8 -> sym 6, 1862 3F -> sym C, 1822 E -> sym 7),
        #    except when the variant name itself is an explicit variant-keyed trigger (e.g. 18CZ 4+4f != 4f).
        def train_triggers_relation?(victim_triggers, trigger_entry)
          return false if victim_triggers.nil? || victim_triggers.empty? || trigger_entry.nil?

          t_name = trigger_entry[:name].to_s
          t_sym = trigger_entry[:sym].to_s
          return true if victim_triggers.include?(t_name)

          if t_name != t_sym && victim_triggers.include?(t_sym)
            return !train_non_sym_triggers[t_name]
          end

          false
        end

        def train_rusts_entries(train_or_name)
          trigger = resolve_train_variant_entry(train_or_name)
          return [] unless trigger

          all_game_train_variants.select do |cand|
            next false if cand[:name] == trigger[:name] && cand[:sym] == trigger[:sym]

            train_triggers_relation?(cand[:rusts_on], trigger)
          end
        end

        def train_obsoletes_entries(train_or_name)
          trigger = resolve_train_variant_entry(train_or_name)
          return [] unless trigger

          all_game_train_variants.select do |cand|
            next false if cand[:name] == trigger[:name] && cand[:sym] == trigger[:sym]

            train_triggers_relation?(cand[:obsolete_on], trigger)
          end
        end

        def train_rusted_by_entries(train_or_name)
          victim = resolve_train_variant_entry(train_or_name)
          return [] unless victim && !victim[:rusts_on].empty?

          all_game_train_variants.select do |trig|
            next false if trig[:name] == victim[:name] && trig[:sym] == victim[:sym]

            train_triggers_relation?(victim[:rusts_on], trig)
          end
        end

        def train_obsoleted_by_entries(train_or_name)
          victim = resolve_train_variant_entry(train_or_name)
          return [] unless victim && !victim[:obsolete_on].empty?

          all_game_train_variants.select do |trig|
            next false if trig[:name] == victim[:name] && trig[:sym] == victim[:sym]

            train_triggers_relation?(victim[:obsolete_on], trig)
          end
        end

        def train_rust_slugs(train_or_name)
          return [] unless train_or_name && @game

          train_rusts_entries(train_or_name).map { |e| train_dom_slug(e[:name]) }.reject(&:empty?).uniq
        end

        def train_obsolete_slugs(train_or_name)
          return [] unless train_or_name && @game

          train_obsoletes_entries(train_or_name).map { |e| train_dom_slug(e[:name]) }.reject(&:empty?).uniq
        end

        def train_rusted_by_slugs(train_or_name)
          return [] unless train_or_name && @game

          victim = resolve_train_variant_entry(train_or_name)
          return [] unless victim && !victim[:rusts_on].empty?

          matched_slugs = train_rusted_by_entries(victim).map { |e| train_dom_slug(e[:name]) }
          fallback_slugs = victim[:rusts_on].map { |r| train_dom_slug(r) }
          (matched_slugs + fallback_slugs).reject(&:empty?).uniq
        end

        def train_obsoleted_by_slugs(train_or_name)
          return [] unless train_or_name && @game

          victim = resolve_train_variant_entry(train_or_name)
          return [] unless victim && !victim[:obsolete_on].empty?

          matched_slugs = train_obsoleted_by_entries(victim).map { |e| train_dom_slug(e[:name]) }
          fallback_slugs = victim[:obsolete_on].map { |r| train_dom_slug(r) }
          (matched_slugs + fallback_slugs).reject(&:empty?).uniq
        end

        def train_will_rust_now?(train, source_type)
          return false unless train && @game
          return false if source_type.to_s == 'pool'

          slugs = train_rust_slugs(train)
          return false if slugs.empty?

          corps = (@game.respond_to?(:all_corporations) && @game.all_corporations) || (@game.respond_to?(:corporations) && @game.corporations) || []
          minors = @game.respond_to?(:minors) && @game.minors ? @game.minors : []
          pool = @game.respond_to?(:depot) && @game.depot.respond_to?(:discarded) ? (@game.depot.discarded || []) : []
          active_trains = (corps.flat_map { |c| c.trains || [] } + minors.flat_map { |m| m.trains || [] } + pool)
                          .reject { |t| t.respond_to?(:rusted) && t.rusted }
          active_slugs = active_trains.map { |t| train_dom_slug(t.respond_to?(:name) ? t.name : t.to_s) }

          (slugs & active_slugs).any?
        end

        def company_dom_slug(raw)
          id_str = if raw.respond_to?(:id) && raw.id
                     raw.id.to_s
                   elsif raw.respond_to?(:sym) && raw.sym
                     raw.sym.to_s
                   else
                     raw.to_s
                   end
          id_str.strip.downcase.tr('+/ ', 'p__').gsub(/[^a-z0-9_-]/, '')
        end

        def open_game_companies
          return [] unless @game.respond_to?(:companies) && @game.companies

          @game.companies.reject { |c| c.respond_to?(:closed?) && c.closed? }
        end

        def company_close_abilities(company)
          return [] unless company

          abs = if company.respond_to?(:all_abilities)
                  Array(company.all_abilities)
                elsif company.respond_to?(:abilities)
                  Array(company.abilities)
                else
                  []
                end
          abs.select { |ab| ab.respond_to?(:type) && ab.type == :close }
        end

        def current_phase_index
          phases = game_phases
          return -1 if phases.empty?

          cur_name = if @game.respond_to?(:phase) && @game.phase
                       @game.phase.respond_to?(:name) ? @game.phase.name.to_s : @game.phase.to_s
                     end
          return -1 unless cur_name && !cur_name.empty?

          phases.index { |p| p[:name].to_s == cur_name } || -1
        end

        def phase_index_by_name(phase_name)
          return -1 unless phase_name

          p_str = phase_name.to_s
          game_phases.index { |p| p[:name].to_s == p_str } || -1
        end

        def phase_triggered_by_train?(phase_hash, train_entry)
          return false unless phase_hash.is_a?(Hash) && train_entry

          ons = Array(phase_hash[:on]).compact.map(&:to_s).reject(&:empty?)
          return false if ons.empty?

          t_sym = train_entry[:sym].to_s
          t_name = train_entry[:name].to_s
          t_id = train_entry[:train].respond_to?(:id) ? train_entry[:train].id.to_s : nil
          ons.include?(t_sym) || ons.include?(t_name) || (t_id && ons.include?(t_id))
        end

        def phase_index_after_buying_train(train_entry)
          phases = game_phases
          idx = current_phase_index
          return idx if phases.empty? || idx.negative? || train_entry.nil?

          while (next_phase = phases[idx + 1])
            break unless phase_triggered_by_train?(next_phase, train_entry)

            idx += 1
          end
          idx
        end

        def pending_depot_trains_with_events
          return [] unless @game.respond_to?(:depot) && @game.depot

          depot = @game.depot
          candidates = []
          candidates.concat(Array(depot.upcoming)) if depot.respond_to?(:upcoming)
          if depot.respond_to?(:trains)
            candidates.concat(Array(depot.trains).select { |t| t.owner == depot })
          end

          seen_ids = {}
          results = []
          candidates.compact.each do |t|
            next if t.respond_to?(:rusted) && t.rusted
            next if depot.respond_to?(:discarded) && Array(depot.discarded).include?(t)

            tid = t.respond_to?(:id) ? t.id.to_s : t.object_id.to_s
            next if seen_ids[tid]

            seen_ids[tid] = true
            evs = t.respond_to?(:events) ? Array(t.events).compact : []
            next if evs.empty?

            results << { train: t, events: evs }
          end
          results
        end

        def pending_depot_trains_with_event(event_type)
          target = event_type.to_s
          results = []
          pending_depot_trains_with_events.each do |item|
            t = item[:train]
            matched_ev = item[:events].find do |ev|
              ev_t = ev.is_a?(Hash) ? (ev['type'] || ev[:type]).to_s : ev.to_s
              ev_t == target
            end
            next unless matched_ev

            ord = if matched_ev.is_a?(Hash) && (matched_ev['when'] || matched_ev[:when])
                    (matched_ev['when'] || matched_ev[:when]).to_i
                  elsif t.respond_to?(:index) && t.index
                    t.index.to_i + 1
                  else
                    1
                  end
            results << { train: t, ordinal: ord }
          end
          results
        end

        def event_close_companies_overridden?
          return false unless @game.respond_to?(:event_close_companies!)

          @game.method(:event_close_companies!).owner != Engine::Game::Base
        rescue StandardError
          true
        end

        def train_entries_for_depot_train(depot_train)
          return [] unless depot_train

          t_sym = depot_train.respond_to?(:sym) && depot_train.sym ? depot_train.sym.to_s : depot_train.name.to_s
          matched = all_game_train_variants.select { |e| e[:sym] == t_sym }
          if matched.empty?
            ent = resolve_train_variant_entry(depot_train)
            matched = [ent] if ent
          end
          matched
        end

        def format_ordinal_word(num)
          n = num.to_i
          return 'first' if n <= 1
          return '2nd' if n == 2
          return '3rd' if n == 3

          "#{n}th"
        end

        # Computes a cached, bidirectional closure map between depot trains and open private companies.
        # 1. Declarative phase-change Ability::Close(on_phase: P) resolved via Phase[:on].
        # 2. Declarative standard `'close_companies'` / `'close_remaining_companies'` events.
        # 3. Single detached-clone speculative probe for any non-standard train event (e.g.
        #    `close_mountain_railways`, `close_concessions`, `phase_revenue`, `close_privates`,
        #    `eva_closed`, `communist_takeover`, `nationalization`, etc.) or overridden
        #    `event_close_companies!` (e.g. 1848, 1850, 18RoyalGorge), without mutating `@game`.
        def private_closure_map
          empty_map = { by_company_id: {}, by_train_slug: {} }
          return empty_map unless @game

          open_companies = open_game_companies
          return empty_map if open_companies.empty?

          cur_p_idx = current_phase_index
          event_trains = pending_depot_trains_with_events
          actions_len = @game.respond_to?(:raw_actions) ? Array(@game.raw_actions).size : 0
          open_ids_sig = open_companies.map { |c| c.id.to_s }.join(',')
          ev_sig = event_trains.map do |et|
            t_id = et[:train].respond_to?(:id) ? et[:train].id.to_s : et[:train].name.to_s
            ev_names = et[:events].map { |e| e.is_a?(Hash) ? (e['type'] || e[:type]).to_s : e.to_s }.join('+')
            "#{t_id}:#{ev_names}"
          end.join('|')

          cache_key = [@game.object_id, actions_len, cur_p_idx, open_ids_sig, ev_sig]
          cache = View::Game::Dashboard::RailcardHelper.closure_map_cache
          return cache[:data] if cache[:key] == cache_key && cache[:data]

          phases = game_phases
          all_variants = all_game_train_variants
          open_by_id = {}
          open_companies.each { |c| open_by_id[c.id.to_s] = c }

          by_company_id = {}
          seen_per_company = {}
          never_closes_ids = {}
          future_phase_by_cid = {}

          add_company_trigger = lambda do |cid, entries, reason, ordinal, phase_name = nil|
            return unless open_by_id[cid]

            valid_entries = Array(entries).compact.uniq { |e| e[:name] }
            return if valid_entries.empty?

            slugs = valid_entries.map { |e| train_dom_slug(e[:name]) }.reject(&:empty?).uniq.sort
            return if slugs.empty?

            seen_per_company[cid] ||= {}
            dedup_key = "#{slugs.join(',')}|#{ordinal}"
            return if seen_per_company[cid][dedup_key]

            seen_per_company[cid][dedup_key] = true
            by_company_id[cid] ||= []
            by_company_id[cid] << {
              train_entries: valid_entries,
              train_slugs: slugs,
              display_names: valid_entries.map { |e| e[:name] }.uniq,
              reason: reason,
              ordinal: ordinal,
              phase_name: phase_name,
            }
          end

          # Step 1: Declarative Ability::Close(on_phase: ...)
          open_companies.each do |c|
            cid = c.id.to_s
            close_abs = company_close_abilities(c)
            never_closes_ids[cid] = true if close_abs.any? { |ab| ab.on_phase.to_s == 'never' }
            future_phase_by_cid[cid] = []

            close_abs.each do |ab|
              on_p = ab.on_phase
              next if on_p.nil? || on_p.to_s.empty? || %w[never any].include?(on_p.to_s)

              p_idx = phase_index_by_name(on_p)
              next if p_idx.negative?
              next if cur_p_idx >= 0 && p_idx <= cur_p_idx

              future_phase_by_cid[cid] << p_idx
              target_phase = phases[p_idx]
              matched = all_variants.select { |e| phase_triggered_by_train?(target_phase, e) }
              add_company_trigger.call(cid, matched, :phase_change, 1, target_phase[:name].to_s)
            end
          end

          # Helper for standard Base#event_close_companies! declarative fallback
          apply_standard_close_companies = lambda do |entries, ordinal|
            post_p_idx = phase_index_after_buying_train(entries.first)
            open_companies.each do |c|
              cid = c.id.to_s
              next if never_closes_ids[cid]
              next if (future_phase_by_cid[cid] || []).any? { |f_idx| f_idx > post_p_idx }

              add_company_trigger.call(cid, entries, :train_event, ordinal, nil)
            end
          end

          # Determine if any pending train event requires a detached engine clone probe
          cc_overridden = event_close_companies_overridden?
          needs_clone_probe = event_trains.any? do |item|
            item[:events].any? do |ev|
              et = ev.is_a?(Hash) ? (ev['type'] || ev[:type]).to_s : ev.to_s
              next false if et.empty?
              next true if et == 'close_companies' && cc_overridden
              next false if %w[close_companies close_remaining_companies].include?(et)

              @game.respond_to?("event_#{et}!")
            end
          end

          probe = nil
          if needs_clone_probe && @game.respond_to?(:clone) && @game.respond_to?(:raw_actions)
            begin
              probe = @game.clone(Array(@game.raw_actions))
            rescue StandardError
              probe = nil
            end
          end

          # Step 2: Process pending depot train events in chronological depot order
          event_trains.each do |item|
            t = item[:train]
            entries = train_entries_for_depot_train(t)
            next if entries.empty?

            if probe && probe.respond_to?(:phase) && probe.phase
              begin
                p_list = probe.phase.phases || []
                t_sym = t.respond_to?(:sym) ? t.sym.to_s : t.name.to_s
                t_id = t.respond_to?(:id) ? t.id.to_s : nil
                target_idx = p_list.index do |p|
                  ons = Array(p[:on]).compact.map(&:to_s)
                  ons.include?(t_sym) || (t_id && ons.include?(t_id))
                end
                if target_idx
                  probe_cur_idx = p_list.index { |p| p[:name].to_s == probe.phase.name.to_s } || 0
                  (target_idx - probe_cur_idx).times { probe.phase.next! } if target_idx > probe_cur_idx
                end
              rescue StandardError
              end
            end

            item[:events].each do |ev|
              ev_type = ev.is_a?(Hash) ? (ev['type'] || ev[:type]).to_s : ev.to_s
              next if ev_type.empty?

              ordinal = if ev.is_a?(Hash) && (ev['when'] || ev[:when])
                          (ev['when'] || ev[:when]).to_i
                        elsif t.respond_to?(:index) && t.index
                          t.index.to_i + 1
                        else
                          1
                        end

              if ev_type == 'close_companies' && !cc_overridden
                apply_standard_close_companies.call(entries, ordinal)
                next
              end

              if ev_type == 'close_remaining_companies' && probe.nil?
                open_companies.each do |c|
                  add_company_trigger.call(c.id.to_s, entries, :train_event, ordinal, nil)
                end
                next
              end

              method_name = "event_#{ev_type}!"
              if probe && probe.respond_to?(method_name)
                open_before = probe.companies.reject(&:closed?).map { |c| c.id.to_s }
                probed_ok = false
                begin
                  probe.send(method_name)
                  probed_ok = true
                rescue StandardError
                  probed_ok = false
                end

                if probed_ok
                  open_after = probe.companies.reject(&:closed?).map { |c| c.id.to_s }
                  closed_ids = open_before - open_after
                  post_p_idx = phase_index_after_buying_train(entries.first)
                  closed_ids.each do |cid|
                    if ev_type == 'close_companies'
                      next if never_closes_ids[cid]
                      next if (future_phase_by_cid[cid] || []).any? { |f_idx| f_idx > post_p_idx }
                    end
                    add_company_trigger.call(cid, entries, :train_event, ordinal, nil)
                  end
                elsif ev_type == 'close_companies'
                  apply_standard_close_companies.call(entries, ordinal)
                elsif ev_type == 'close_remaining_companies'
                  open_companies.each do |c|
                    add_company_trigger.call(c.id.to_s, entries, :train_event, ordinal, nil)
                  end
                end
              elsif ev_type == 'close_companies'
                apply_standard_close_companies.call(entries, ordinal)
              end
            end
          end

          # Step 3: Build symmetric reverse map train_slug -> [Company, ...]
          by_train_slug = {}
          by_company_id.each do |cid, triggers|
            comp = open_by_id[cid]
            next unless comp

            triggers.flat_map { |tr| tr[:train_slugs] }.uniq.each do |t_slug|
              by_train_slug[t_slug] ||= []
              by_train_slug[t_slug] << comp unless by_train_slug[t_slug].include?(comp)
            end
          end

          data = { by_company_id: by_company_id, by_train_slug: by_train_slug }
          cache[:key] = cache_key
          cache[:data] = data
          data
        end

        def company_closure_triggers(company)
          return [] unless company && @game
          return [] if company.respond_to?(:closed?) && company.closed?

          private_closure_map[:by_company_id][company.id.to_s] || []
        end

        def company_closed_by_train_slugs(company)
          company_closure_triggers(company).flat_map { |t| t[:train_slugs] }.uniq
        end

        def company_closure_summary(company)
          return nil unless company && @game
          return nil if company.respond_to?(:closed?) && company.closed?

          triggers = company_closure_triggers(company)
          if triggers.empty?
            close_abs = company_close_abilities(company)
            return 'Never closes on train/phase events' if close_abs.any? { |ab| ab.on_phase.to_s == 'never' }

            return nil
          end

          phrases = triggers.map do |tr|
            ord = format_ordinal_word(tr[:ordinal])
            names = tr[:display_names].join(' / ')
            if tr[:reason] == :phase_change && tr[:phase_name] && !tr[:display_names].include?(tr[:phase_name])
              "in Phase #{tr[:phase_name]} (when the #{ord} #{names} train is purchased)"
            else
              "when the #{ord} #{names} train is purchased"
            end
          end.uniq

          "Closes #{phrases.join(' or ')}"
        end

        def train_closes_companies(train_or_name)
          return [] unless train_or_name && @game

          entry = resolve_train_variant_entry(train_or_name)
          t_slug = train_dom_slug(entry ? entry[:name] : (train_or_name.respond_to?(:name) ? train_or_name.name : train_or_name.to_s))
          return [] if t_slug.empty?

          private_closure_map[:by_train_slug][t_slug] || []
        end

        def train_closes_private_slugs(train_or_name)
          train_closes_companies(train_or_name).map { |c| company_dom_slug(c) }.reject(&:empty?).uniq
        end

        def game_has_narrow_gauge_trains?
          return @railcard_has_narrow_gauge if defined?(@railcard_has_narrow_gauge) && @railcard_narrow_game_id == @game.object_id

          @railcard_narrow_game_id = @game.object_id
          @railcard_has_narrow_gauge = all_game_train_variants.any? do |e|
            tr = e[:train]
            tr && tr.respond_to?(:track_type) && tr.track_type.to_s == 'narrow'
          end
        end

        def format_distance_node_label(nodes, plural = true)
          sorted = Array(nodes).map(&:to_s).sort
          case sorted
          when %w[city offboard town], %w[city halt offboard town]
            plural ? 'stops' : 'stop'
          when %w[city offboard]
            plural ? 'cities/off-boards' : 'city/off-board'
          when %w[city offboard pass]
            plural ? 'cities/off-boards/passes' : 'city/off-board/pass'
          when %w[city town]
            plural ? 'cities/towns' : 'city/town'
          when %w[city]
            plural ? 'cities' : 'city'
          when %w[offboard]
            plural ? 'off-boards' : 'off-board'
          when %w[town]
            plural ? 'towns' : 'town'
          when %w[halt town]
            plural ? 'towns/halts' : 'town/halt'
          when %w[pass town]
            plural ? 'towns/passes' : 'town/pass'
          when %w[grain_elevator]
            plural ? 'grain elevators' : 'grain elevator'
          else
            sorted.map { |n| n.tr('_', ' ') }.join('/')
          end
        end

        def format_train_distance(distance, train: nil)
          return nil if distance.nil?

          if distance.is_a?(Array)
            primary_parts = []
            secondary_parts = []
            skip_parts = []

            distance.each do |spec|
              next unless spec.is_a?(Hash)

              nodes = Array(spec['nodes'] || spec[:nodes]).map(&:to_s)
              pay = (spec['pay'] || spec[:pay]).to_i
              visit = (spec['visit'] || spec[:visit] || pay).to_i
              mult = spec['multiplier'] || spec[:multiplier]
              mult_num = mult.nil? ? nil : mult.to_i
              mult_tag = mult_num && mult_num > 1 ? " (#{mult_num}×)" : ''

              is_primary = nodes.include?('city') || nodes.include?('offboard') || nodes.include?('grain_elevator')

              if pay.zero? || (!mult_num.nil? && mult_num.zero?)
                label = format_distance_node_label(nodes, true)
                skip_parts << (visit >= 99 ? "skips #{label}" : "passes #{visit} #{label} (no revenue)")
              elsif pay >= 99 && visit >= 99
                label = format_distance_node_label(nodes, true)
                if is_primary
                  primary_parts << "Unlimited #{label}#{mult_tag}"
                else
                  secondary_parts << "all #{label}#{mult_tag}"
                end
              elsif visit >= 99
                label = format_distance_node_label(nodes, pay != 1)
                clause = "scores best #{pay} #{label}#{mult_tag}"
                if is_primary
                  primary_parts << "#{clause} (unlimited visits)"
                else
                  secondary_parts << "up to #{pay} #{label}#{mult_tag} (may skip extra)"
                end
              elsif visit > pay
                label = format_distance_node_label(nodes, true)
                clause = "visits up to #{visit} #{label}, scores best #{pay}#{mult_tag}"
                if is_primary
                  primary_parts << clause
                else
                  secondary_parts << clause
                end
              else
                label = format_distance_node_label(nodes, pay != 1)
                clause = "up to #{pay} #{label}#{mult_tag}"
                if is_primary
                  primary_parts << clause
                else
                  secondary_parts << clause
                end
              end
            end

            main_parts = primary_parts + secondary_parts
            text = main_parts.join(' + ')
            text = text[0].upcase + text[1..-1] if !text.empty? && text[0] =~ /[a-z]/
            if skip_parts.any?
              skip_str = skip_parts.uniq.join('; ')
              text = text.empty? ? (skip_str[0].upcase + skip_str[1..-1]) : "#{text} (#{skip_str})"
            end
            return text.empty? ? nil : text
          end

          dist_i = distance.is_a?(Numeric) ? distance.to_i : (distance.to_s =~ /\A\d+\z/ ? distance.to_i : nil)
          return nil unless dist_i

          if dist_i.zero?
            return 'Auxiliary car (attaches to another train)'
          end

          if dist_i >= 99
            if train && train.respond_to?(:variants) && train.variants.is_a?(Hash) && train.variants.size > 1 &&
               train.name.to_s == train.sym.to_s
              other_vars = train.variants.keys.reject { |vk| vk.to_s == train.name.to_s }
              return "Multi-variant card (#{other_vars.join(', ')})" unless other_vars.empty?
            end
            return 'Unlimited revenue stops'
          end

          is_hex_edge = if @game.respond_to?(:hex_train?) && train
                          begin
                            @game.hex_train?(train)
                          rescue StandardError
                            false
                          end
                        elsif @game.respond_to?(:hex_edge_cost)
                          true
                        else
                          false
                        end

          if is_hex_edge
            "Up to #{dist_i} hex #{dist_i == 1 ? 'edge' : 'edges'}"
          else
            "Up to #{dist_i} revenue #{dist_i == 1 ? 'stop' : 'stops'}"
          end
        end

        def format_train_discounts(discount)
          return nil unless discount.is_a?(Hash) && !discount.empty?

          grouped = {}
          discount.each do |from_name, amt|
            next unless amt

            grouped[amt] ||= []
            grouped[amt] << from_name.to_s
          end
          return nil if grouped.empty?

          grouped.map do |amt, names|
            "#{names.join('/')} → #{@game.format_currency(amt)} off"
          end.join('; ')
        end

        def format_train_events(train, has_private_closures: false)
          return nil unless train && train.respond_to?(:events) && train.events.is_a?(Array) && !train.events.empty?

          events_text = @game.class.const_defined?(:EVENTS_TEXT) ? @game.class::EVENTS_TEXT : {}
          labels = []
          train.events.each do |ev|
            ev_type = (ev.is_a?(Hash) ? (ev['type'] || ev[:type]) : ev).to_s
            next if ev_type.empty?
            next if has_private_closures && %w[close_companies close_mountain_railways].include?(ev_type)

            info = events_text[ev_type] || events_text[ev_type.to_sym]
            label = if info.is_a?(Array) && !info.empty?
                      info[0].to_s.strip
                    else
                      ev_type.tr('_', ' ').split.map(&:capitalize).join(' ')
                    end
            labels << label unless label.empty? || labels.include?(label)
          end
          labels.empty? ? nil : labels.join('; ')
        end

        def format_phase_train_limit(limit)
          if limit.is_a?(Hash)
            limit.map { |k, v| "#{k} #{v}" }.join('/')
          else
            limit.to_s
          end
        end

        def format_train_phase_unlocks(train_name, train_sym)
          return nil unless @game.respond_to?(:phase) && @game.phase.respond_to?(:phases)

          phases = @game.phase.phases
          return nil unless phases.is_a?(Array) && phases.size > 1

          triggers = [train_name.to_s, train_sym.to_s].reject(&:empty?).uniq
          matching_idx = phases.each_with_index.select do |p, idx|
            next false if idx.zero?

            on_vals = Array(p[:on]).compact.map(&:to_s)
            !(on_vals & triggers).empty?
          end.last
          return nil unless matching_idx

          phase, idx = matching_idx
          prev = phases[idx - 1]
          changes = []

          new_tiles = Array(phase[:tiles]).map(&:to_s) - Array(prev[:tiles]).map(&:to_s)
          if new_tiles.any?
            changes << "#{new_tiles.map(&:capitalize).join('/')} tiles"
          end

          if phase[:operating_rounds] && phase[:operating_rounds] != prev[:operating_rounds]
            or_n = phase[:operating_rounds].to_i
            changes << "#{or_n} #{or_n == 1 ? 'OR' : 'ORs'}"
          end

          if phase[:train_limit] && phase[:train_limit] != prev[:train_limit]
            changes << "train limit #{format_phase_train_limit(phase[:train_limit])}"
          end

          return nil if changes.empty?

          "Phase #{phase[:name]}: #{changes.join(', ')}"
        rescue StandardError
          nil
        end

        def train_hover_text(train_or_name)
          return nil unless train_or_name && @game

          train = nil
          raw_name = nil

          if train_or_name.respond_to?(:distance) || train_or_name.respond_to?(:rusts_on)
            train = train_or_name
            raw_name = train.name.to_s
          else
            raw_name = train_or_name.to_s.tr('()', '').strip
          end

          return nil if raw_name.empty?

          variant_entry = resolve_train_variant_entry(train || raw_name)
          if train.nil? && variant_entry && variant_entry[:train]
            train = variant_entry[:train]
          elsif train.nil?
            if @game.respond_to?(:depot) && @game.depot.respond_to?(:trains)
              train = @game.depot.trains.find { |t| t.name == raw_name }
            end
            if !train && @game.respond_to?(:all_corporations)
              train = @game.all_corporations.flat_map { |c| c.trains || [] }.find { |t| t.name == raw_name }
            end
          end

          clean_name = raw_name.tr('()', '').strip
          train_sym = if variant_entry && variant_entry[:sym]
                        variant_entry[:sym].to_s
                      elsif train.respond_to?(:sym) && train.sym
                        train.sym.to_s
                      else
                        clean_name
                      end

          is_obsolete = train.respond_to?(:obsolete) && train&.obsolete
          cache_key = "#{@game.object_id}::#{train_sym}::#{clean_name}::#{train&.price}::#{is_obsolete ? 1 : 0}::#{@game.respond_to?(:phase) ? @game.phase&.name : ''}"
          @railcard_train_hover_cache ||= {}
          @railcard_train_hover_cache.clear if @railcard_train_hover_cache.size > 400
          return @railcard_train_hover_cache[cache_key] if @railcard_train_hover_cache.key?(cache_key)

          curated = curated_train_entry(clean_name)

          price = train.respond_to?(:price) ? train.price : nil
          distance = train.respond_to?(:distance) ? train.distance : nil

          raw_rusts_on = if variant_entry && !variant_entry[:rusts_on].empty?
                           variant_entry[:rusts_on]
                         elsif train && train.respond_to?(:rusts_on) && train.rusts_on
                           Array(train.rusts_on)
                         else
                           []
                         end
          rusts_on_list = raw_rusts_on.compact.map(&:to_s).map(&:strip).reject(&:empty?).uniq
          rusts_on = rusts_on_list.empty? ? nil : rusts_on_list.join(', ')

          raw_obsolete_on = if variant_entry && !variant_entry[:obsolete_on].empty?
                              variant_entry[:obsolete_on]
                            elsif train && train.respond_to?(:obsolete_on) && train.obsolete_on
                              Array(train.obsolete_on)
                            else
                              []
                            end
          obsolete_on_list = raw_obsolete_on.compact.map(&:to_s).map(&:strip).reject(&:empty?).uniq
          obsolete_on = obsolete_on_list.empty? ? nil : obsolete_on_list.join(', ')

          available_on = train.respond_to?(:available_on) ? train.available_on : nil
          available_on = Array(available_on).compact.map(&:to_s).map(&:strip).reject(&:empty?).join(', ')
          available_on = nil if available_on.empty?

          rusts_victims = train_rusts_entries(variant_entry || train || clean_name).map { |e| e[:name] }.uniq
          obsoletes_victims = train_obsoletes_entries(variant_entry || train || clean_name).map { |e| e[:name] }.uniq
          closes_privs = train_closes_companies(variant_entry || train || clean_name).map { |c| (c.respond_to?(:sym) && c.sym ? c.sym : c.name).to_s }.uniq

          has_warranty = clean_name.end_with?('*')

          lines = []

          # 1. Header: Train name, parent band (for variants), live price, obsolete tag
          cost_str = price&.positive? ? @game.format_currency(price) : nil
          status_tag = is_obsolete ? ' [Obsolete]' : ''
          parent_tag = if train_sym != clean_name && !train_sym.empty?
                         cost_str ? " (Band #{train_sym}, #{cost_str})" : " (Band #{train_sym})"
                       elsif cost_str
                         " (#{cost_str})"
                       else
                         ''
                       end
          lines << "#{clean_name} Train#{parent_tag}#{status_tag}"

          if has_warranty
            lines << 'Status: Warrantied'
          elsif rusts_on.nil? && obsolete_on.nil? && !is_obsolete
            lines << 'Status: Permanent'
          end

          # 2. Operational rules (curated permit + summary or engine-derived distance + curated rules)
          permit = curated ? (curated['permit'] || curated[:permit]) : nil
          lines << "Permit: #{permit}" if permit && !permit.to_s.empty?

          summary = curated ? (curated['summary'] || curated[:summary]) : nil
          if summary && !summary.to_s.empty?
            lines << "Route: #{summary}"
          else
            dist_line = format_train_distance(distance, train: train)
            lines << "Route: #{dist_line}" if dist_line
          end

          curated_rules = curated ? (curated['rules'] || curated[:rules]) : nil
          curated_text_blob = [summary, *Array(curated_rules)].compact.join(' ').downcase

          if train && train.respond_to?(:track_type) && train.track_type &&
             !curated_text_blob.include?('gauge')
            tt = train.track_type.to_s
            if tt == 'narrow'
              lines << 'Gauge: Narrow gauge only'
            elsif tt == 'broad' && game_has_narrow_gauge_trains?
              lines << 'Gauge: Broad gauge only'
            end
          end

          if train && train.respond_to?(:no_local) && train.no_local && !curated_text_blob.include?('local')
            lines << 'Restriction: Cannot run a 1-stop local route'
          end

          if train && train.respond_to?(:requires_token) && train.requires_token == false
            lines << 'Special: Does not require a company token'
          end

          if train && train.respond_to?(:extra) && train.extra && !curated_text_blob.include?('train limit')
            lines << 'Limit: Extra train (does not count toward train limit)'
          end

          # 3. Special effects (engine-derived multiplier, discount, salvage + curated rules/notes)
          mult = train.respond_to?(:multiplier) ? train.multiplier : nil
          if mult && mult.to_i > 1 && !curated_text_blob.include?("#{mult.to_i}×") && !curated_text_blob.include?("#{mult.to_i}x") && !curated_text_blob.include?('double')
            lines << "Multiplier: #{mult.to_i}× revenue"
          end

          disc_str = train.respond_to?(:discount) ? format_train_discounts(train.discount) : nil
          lines << "Trade-in: #{disc_str}" if disc_str

          salvage = train.respond_to?(:salvage) ? train.salvage : nil
          lines << "Salvage: #{@game.format_currency(salvage)}" if salvage && salvage.to_i.positive?

          curated_rules.each { |r| lines << "• #{r}" } if curated_rules.is_a?(Array)

          curated_notes = curated ? (curated['notes'] || curated[:notes]) : nil
          lines << "Note: #{curated_notes}" if curated_notes && !curated_notes.to_s.empty?

          # 4. Lifecycle (exact engine rusts, obsoletes, private closures, phase unlocks, events)
          lines << "Rusts: #{rusts_victims.join(', ')}" if rusts_victims.any?
          lines << "Obsoletes: #{obsoletes_victims.join(', ')}" if obsoletes_victims.any?
          lines << "Closes privates: #{closes_privs.join(', ')}" if closes_privs.any?

          phase_str = format_train_phase_unlocks(clean_name, train_sym)
          lines << phase_str if phase_str

          events_str = format_train_events(train, has_private_closures: closes_privs.any?)
          lines << "Events: #{events_str}" if events_str

          lines << "Obsoletes on: #{obsolete_on}" if obsolete_on
          if rusts_on
            lines << (has_warranty ? "Rusts on: #{rusts_on} (Delayed by Warranty)" : "Rusts on: #{rusts_on}")
          end
          lines << "Available on: #{available_on}" if available_on

          result = lines.join("\n")
          @railcard_train_hover_cache[cache_key] = result
          result
        end

        def render_major_railcard(corporation, click_handler = nil, card_classes = ['major-railcard'], wrapper_id = nil)
          return nil unless major_corporation?(corporation) || minor_entity?(corporation)

          classes = Array(card_classes).compact.map(&:to_s)
          classes << 'major-railcard' unless classes.include?('major-railcard')
          classes << 'clickable' if click_handler && !classes.include?('clickable')

          tooltip = render_corp_tooltip(corporation)

          text = if corporation.respond_to?(:sym) && corporation.sym && !corporation.sym.to_s.empty?
                   corporation.sym.to_s
                 else
                   corporation.id.to_s
                 end

          bg_color = corporation.respond_to?(:color) && corporation.color ? corporation.color : '#4169e1'
          text_color = corporation.respond_to?(:text_color) && corporation.text_color ? corporation.text_color : '#ffffff'
          is_buy = classes.include?('action-buy')
          is_sell = classes.include?('action-sell')
          edge_color = if is_buy
                         '#16a34a'
                       elsif is_sell
                         '#dc2626'
                       else
                         '#333333'
                       end

          card_props = {
            attrs: {
              class: classes.join(' '),
              'data-corp': corporation.id,
            },
            style: {
              minWidth: '3.2rem',
              height: '1.45rem',
              padding: '0 5px',
              margin: '0',
              boxSizing: 'border-box',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              borderRadius: '0',
              fontSize: '0.85rem',
              fontFamily: '"Helvetica Neue", Helvetica, Arial, sans-serif',
              fontWeight: '800',
              lineHeight: '1',
              letterSpacing: '0',
              color: text_color,
              backgroundColor: bg_color,
              border: "2px solid #{edge_color}",
              boxShadow: is_buy || is_sell ? "0 0 0 1px #{edge_color}" : 'none',
              cursor: click_handler ? 'pointer' : 'help',
              whiteSpace: 'nowrap',
            },
          }

          card_props[:on] = { click: click_handler } if click_handler

          wrapper_attrs = {
            class: 'major-railcard-wrapper status-corp-wrapper cmd-corp-wrapper',
            'data-corp': corporation.id,
          }
          wrapper_attrs[:id] = wrapper_id if wrapper_id && !wrapper_id.to_s.empty?

          h(:div, {
              attrs: wrapper_attrs,
              style: {
                display: 'inline-flex',
                position: 'relative',
                alignItems: 'center',
                justifyContent: 'center',
                verticalAlign: 'middle',
              },
            }, [
              tooltip,
              h(:div, card_props, text),
            ].compact)
        end

        # Canonical short-share card. Formatted as a distinct reddish liability share
        # with an explicit minus symbol and action borders:
        # - Green (.action-buy): Covers the short position (pays cash to clear debt).
        # - Red (.action-sell): Expands the short position (sells borrowed stock).
        def render_short_railcard(corporation, percent: nil, shorted: nil, maximum: nil, click_handler: nil, dropdown: nil, wrapper_id: nil, card_classes: nil, **_unused)
          short_percent = if percent.nil?
                            share_percent = if corporation.respond_to?(:share_percent) && corporation.share_percent
                                              corporation.share_percent.to_i
                                            else
                                              10
                                            end
                            shorted.to_i.abs * share_percent
                          else
                            percent.to_i.abs
                          end
          return nil unless short_percent.positive? || click_handler

          classes = %w[game-card short-railcard]
          if card_classes
            Array(card_classes).each do |cls|
              classes << cls.to_s unless classes.include?(cls.to_s)
            end
          end
          classes << 'clickable' if click_handler && !classes.include?('clickable')

          is_buy = classes.include?('action-buy')
          is_sell = classes.include?('action-sell')

          border_color = if is_buy
                           '#16a34a'
                         elsif is_sell
                           '#dc2626'
                         elsif click_handler
                           '#dc2626'
                         else
                           '#f87171'
                         end

          box_shadow = if is_buy
                         '0 0 0 1px #16a34a'
                       elsif is_sell || (click_handler && is_sell)
                         '0 0 0 1px #dc2626'
                       else
                         'none'
                       end

          corp_label = corporation.respond_to?(:name) ? corporation.name.to_s : corporation.id.to_s
          card_props = {
            attrs: {
              class: classes.join(' '),
              title: "#{corp_label} Short Liability: −#{short_percent}%",
              'data-corp': corporation.id,
            },
            style: {
              minWidth: '3.5rem',
              height: '1.45rem',
              padding: '0 6px',
              margin: '2px',
              boxSizing: 'border-box',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              borderRadius: '4px',
              fontSize: '0.85rem',
              fontFamily: '"Helvetica Neue", Helvetica, Arial, sans-serif',
              fontWeight: 'bold',
              lineHeight: '1',
              color: '#991b1b',
              backgroundColor: '#fee2e2',
              border: "2px solid #{border_color}",
              boxShadow: box_shadow,
              cursor: click_handler ? 'pointer' : 'default',
              whiteSpace: 'nowrap',
            },
          }
          card_props[:on] = { click: click_handler } if click_handler

          card = h(:div, card_props, "−#{short_percent}%")
          dropdown_items = Array(dropdown).compact
          return card if !wrapper_id && dropdown_items.empty?

          wrapper_attrs = { class: 'short-railcard-wrapper', 'data-corp': corporation.id }
          wrapper_attrs[:id] = wrapper_id if wrapper_id && !wrapper_id.to_s.empty?

          h(:div, {
              attrs: wrapper_attrs,
              style: {
                display: 'inline-flex',
                position: 'relative',
                alignItems: 'center',
                justifyContent: 'center',
                verticalAlign: 'middle',
              },
            }, [card, *dropdown_items])
        end

        # Player-cell short convenience wrapper.
        def render_short_position_railcard(corporation, percent:, click_handler: nil, dropdown: nil, wrapper_id: nil, card_classes: nil)
          render_short_railcard(
            corporation,
            percent: percent,
            click_handler: click_handler,
            dropdown: dropdown,
            wrapper_id: wrapper_id,
            card_classes: card_classes
          )
        end

        def render_railcard(text, card_classes = ['game-card'], click_handler = nil, tooltip = nil, dropdown = nil, wrapper_id = nil, wrapper_classes = nil, entity: nil)
          classes = []
          if card_classes
            `if (Array.isArray(#{card_classes})) {`
            classes = card_classes
            `} else {`
            classes = [card_classes]
            `}`
          else
            classes = ['game-card']
          end

          classes_str = classes.join(' ')
          is_buy = classes.include?('action-buy')
          is_sell = classes.include?('action-sell')
          is_clickable = click_handler ? true : false

          border_color = if is_buy
                           '#16a34a'
                         elsif is_sell
                           '#dc2626'
                         else
                           '#888888'
                         end

          bg_color = if is_buy
                       '#e6f4ea'
                     elsif is_sell
                       '#fef2f2'
                     else
                       '#fdfbf7'
                     end

          %x(
          if (typeof window !== 'undefined') {
            var ensureTokenPulseStyle = function() {
              if (!document.getElementById('corp-token-pulse-style')) {
                var s = document.createElement('style');
                s.id = 'corp-token-pulse-style';
                s.innerHTML = '@keyframes corp-breathing-sync { ' +
                  '0% { transform: scale(1); } ' +
                  '50% { transform: scale(1.45); } ' +
                  '100% { transform: scale(1); } ' +
                  '} ' +
                  '@keyframes corp-status-card-breathing-sync { ' +
                  '0% { transform: scale(1); } ' +
                  '50% { transform: scale(1.15); } ' +
                  '100% { transform: scale(1); } ' +
                  '} ' +
                  '@keyframes rust-corrode-shiver { ' +
                  '0% { transform: scale(1) translate(0, 0) rotate(0deg); } ' +
                  '20% { transform: scale(1.02) translate(-0.8px, 0.6px) rotate(-0.8deg); } ' +
                  '40% { transform: scale(1.01) translate(0.8px, -0.6px) rotate(0.8deg); } ' +
                  '60% { transform: scale(1.03) translate(-0.6px, -0.6px) rotate(-0.5deg); } ' +
                  '80% { transform: scale(1.01) translate(0.6px, 0.6px) rotate(0.5deg); } ' +
                  '100% { transform: scale(1) translate(0, 0) rotate(0deg); } ' +
                  '} ' +
                  '@keyframes rust-corrode-glow { ' +
                  '0% { border-color: #b45309 !important; box-shadow: 0 0 5px #ea580c, inset 0 0 4px #78350f !important; } ' +
                  '50% { border-color: #dc2626 !important; box-shadow: 0 0 12px #ef4444, inset 0 0 8px #991b1b !important; } ' +
                  '100% { border-color: #b45309 !important; box-shadow: 0 0 5px #ea580c, inset 0 0 4px #78350f !important; } ' +
                  '} ' +
                  '@keyframes rust-trigger-beacon { ' +
                  '0% { border-color: #dc2626 !important; box-shadow: 0 0 0 0 rgba(220, 38, 38, 0.7) !important; transform: scale(1); } ' +
                  '50% { border-color: #b91c1c !important; box-shadow: 0 0 0 4px rgba(220, 38, 38, 0.35), 0 0 10px #ea580c !important; transform: scale(1.08); } ' +
                  '100% { border-color: #dc2626 !important; box-shadow: 0 0 0 0 rgba(220, 38, 38, 0) !important; transform: scale(1); } ' +
                  '} ' +
                  '@keyframes rust-cloud-expand { ' +
                  '0% { transform: scale(0.3); opacity: 0.95; } ' +
                  '40% { transform: scale(1.6); opacity: 0.85; } ' +
                  '100% { transform: scale(2.6); opacity: 0; } ' +
                  '} ' +
                  '@keyframes rust-card-shatter { ' +
                  '0% { transform: scale(1); filter: brightness(2) contrast(2); box-shadow: 0 0 15px #ea580c; opacity: 1; } ' +
                  '30% { transform: scale(1.15) rotate(2deg); filter: sepia(1) saturate(4) hue-rotate(-30deg); box-shadow: 0 0 25px #c2410c; opacity: 0.9; } ' +
                  '100% { transform: scale(0.4) rotate(-12deg); filter: brightness(0.2) blur(4px); opacity: 0; } ' +
                  '} ' +
                  '@keyframes rust-debris-scatter { ' +
                  '0% { transform: translate(0, 0) scale(1) rotate(0deg); opacity: 1; } ' +
                  '100% { transform: translate(var(--tx), var(--ty)) scale(0.2) rotate(360deg); opacity: 0; } ' +
                  '} ' +
                  '#viz-master-frame .stock-market-token, .map-token, .major-railcard, .status-corp-wrapper, .cmd-corp-wrapper, .entity-order-token, .active-turn-corp-marker { ' +
                  'transform: scale(1); ' +
                  'transform-origin: center center !important; ' +
                  'transform-box: fill-box !important; ' +
                  'transition: transform 0.22s ease-out, filter 0.22s ease-out !important; ' +
                  '} ' +
                  '#viz-master-frame .stock-market-token-highlight { ' +
                  'animation: corp-breathing-sync 0.85s ease-in-out infinite !important; ' +
                  'transform-origin: center center !important; ' +
                  'transform-box: fill-box !important; ' +
                  'z-index: 999999 !important; ' +
                  'filter: drop-shadow(0 0 6px rgba(0, 0, 0, 0.85)) drop-shadow(0 0 3px #00ffff) !important; ' +
                  '} ' +
                  '#viz-master-frame .map-token.stock-market-token-highlight { ' +
                  'animation: corp-breathing-sync 0.85s ease-in-out infinite !important; ' +
                  'transform-origin: center center !important; ' +
                  'transform-box: fill-box !important; ' +
                  'filter: drop-shadow(0 0 8px rgba(0, 0, 0, 0.9)) drop-shadow(0 0 4px #00ffff) !important; ' +
                  '} ' +
                  '#viz-master-frame .status-corp-highlight { ' +
                  'animation: corp-status-card-breathing-sync 0.85s ease-in-out infinite !important; ' +
                  'transform-origin: center center !important; ' +
                  'z-index: 99999 !important; ' +
                  'filter: drop-shadow(0 0 6px rgba(0, 255, 255, 0.8)) !important; ' +
                  '} ' +
                  '#viz-master-frame .card-train.train-rust-victim { ' +
                  'animation: rust-corrode-shiver 0.22s infinite linear, rust-corrode-glow 0.8s infinite ease-in-out !important; ' +
                  'filter: sepia(0.85) saturate(3) hue-rotate(-25deg) contrast(1.15) !important; ' +
                  'background-color: #fef3c7 !important; ' +
                  'color: #78350f !important; ' +
                  'z-index: 9999 !important; ' +
                  '} ' +
                  '#viz-master-frame .card-train.train-rust-trigger { ' +
                  'animation: rust-trigger-beacon 0.85s infinite ease-in-out !important; ' +
                  'border: 2px solid #dc2626 !important; ' +
                  'background-color: #fef2f2 !important; ' +
                  'color: #991b1b !important; ' +
                  'z-index: 99999 !important; ' +
                  '} ' +
                  '@keyframes obsolete-pulse-glow { ' +
                  '0% { border-color: #d97706 !important; box-shadow: 0 0 4px rgba(245, 158, 11, 0.7) !important; } ' +
                  '50% { border-color: #f59e0b !important; box-shadow: 0 0 11px rgba(245, 158, 11, 0.95), inset 0 0 5px rgba(217, 119, 6, 0.4) !important; } ' +
                  '100% { border-color: #d97706 !important; box-shadow: 0 0 4px rgba(245, 158, 11, 0.7) !important; } ' +
                  '} ' +
                  '#viz-master-frame .card-train.train-obsolete-victim { ' +
                  'animation: obsolete-pulse-glow 0.95s infinite ease-in-out !important; ' +
                  'border-style: dashed !important; ' +
                  'background-color: #fffbeb !important; ' +
                  'color: #92400e !important; ' +
                  'z-index: 9998 !important; ' +
                  '} ' +
                  '#viz-master-frame .card-train.train-obsolete-trigger { ' +
                  'animation: obsolete-pulse-glow 0.95s infinite ease-in-out !important; ' +
                  'border: 2px solid #d97706 !important; ' +
                  'background-color: #fef3c7 !important; ' +
                  'color: #92400e !important; ' +
                  'z-index: 99998 !important; ' +
                  '} ' +
                  '@keyframes private-close-glow { ' +
                  '0% { border-color: #7c3aed !important; box-shadow: 0 0 5px rgba(124, 58, 237, 0.75), inset 0 0 4px rgba(109, 40, 217, 0.35) !important; } ' +
                  '50% { border-color: #6d28d9 !important; box-shadow: 0 0 12px rgba(139, 92, 246, 0.95), inset 0 0 7px rgba(91, 33, 182, 0.45) !important; } ' +
                  '100% { border-color: #7c3aed !important; box-shadow: 0 0 5px rgba(124, 58, 237, 0.75), inset 0 0 4px rgba(109, 40, 217, 0.35) !important; } ' +
                  '} ' +
                  '#viz-master-frame .game-card.card-private.private-close-victim, #viz-master-frame .card-private.private-close-victim { ' +
                  'animation: rust-corrode-shiver 0.22s infinite linear, private-close-glow 0.85s infinite ease-in-out !important; ' +
                  'border: 2px solid #7c3aed !important; ' +
                  'background-color: #f5f3ff !important; ' +
                  'color: #4c1d95 !important; ' +
                  'z-index: 9999 !important; ' +
                  '} ' +
                  '#viz-master-frame .card-train.train-close-trigger { ' +
                  'animation: rust-corrode-shiver 0.22s infinite linear, private-close-glow 0.85s infinite ease-in-out !important; ' +
                  'border: 2px solid #7c3aed !important; ' +
                  'background-color: #f5f3ff !important; ' +
                  'color: #4c1d95 !important; ' +
                  'z-index: 99998 !important; ' +
                  '} ' +
                  '#dash-fast-tooltip { ' +
                  'position: fixed; z-index: 2147483647; pointer-events: none; ' +
                  'max-width: 315px; min-width: 80px; ' +
                  'background: linear-gradient(160deg, rgba(15, 23, 42, 0.97), rgba(30, 41, 59, 0.97)); ' +
                  'color: #f1f5f9; border: 1px solid rgba(148, 163, 184, 0.35); ' +
                  'border-radius: 8px; padding: 7px 11px; ' +
                  'box-shadow: 0 12px 30px rgba(2, 6, 23, 0.48), 0 2px 6px rgba(0, 0, 0, 0.25); ' +
                  'font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; ' +
                  'font-size: 12px; line-height: 1.4; letter-spacing: 0.01em; ' +
                  'backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px); ' +
                  'opacity: 0; transform: translateY(4px) scale(0.985); ' +
                  'transition: opacity 0.11s cubic-bezier(0.16, 1, 0.3, 1), transform 0.11s cubic-bezier(0.16, 1, 0.3, 1); ' +
                  'visibility: hidden; word-wrap: break-word; text-align: left; ' +
                  '} ' +
                  '#dash-fast-tooltip.visible { opacity: 1; transform: translateY(0) scale(1); visibility: visible; } ' +
                  '#dash-fast-tooltip .dft-header { font-size: 12.5px; font-weight: 700; color: #f8fafc; padding-bottom: 5px; margin-bottom: 5px; border-bottom: 1px solid rgba(148, 163, 184, 0.24); display: flex; align-items: center; justify-content: space-between; gap: 8px; } ' +
                  '#dash-fast-tooltip .dft-badge { font-size: 10px; font-weight: 700; padding: 1px 6px; border-radius: 999px; letter-spacing: 0.03em; text-transform: uppercase; white-space: nowrap; } ' +
                  '#dash-fast-tooltip .dft-badge-perm { background: rgba(16, 185, 129, 0.2); color: #6ee7b7; border: 1px solid rgba(16, 185, 129, 0.4); } ' +
                  '#dash-fast-tooltip .dft-badge-obs { background: rgba(245, 158, 11, 0.2); color: #fcd34d; border: 1px solid rgba(245, 158, 11, 0.45); } ' +
                  '#dash-fast-tooltip .dft-badge-warr { background: rgba(99, 102, 241, 0.22); color: #c7d2fe; border: 1px solid rgba(129, 140, 248, 0.45); } ' +
                  '#dash-fast-tooltip .dft-row { display: flex; align-items: baseline; gap: 6px; margin-top: 3px; } ' +
                  '#dash-fast-tooltip .dft-key { font-weight: 600; color: #94a3b8; white-space: nowrap; flex-shrink: 0; font-size: 11.5px; } ' +
                  '#dash-fast-tooltip .dft-val { color: #e2e8f0; } ' +
                  '#dash-fast-tooltip .dft-row-rust { background: rgba(239, 68, 68, 0.14); border: 1px solid rgba(248, 113, 113, 0.3); border-radius: 5px; padding: 2px 6px; margin-top: 4px; } ' +
                  '#dash-fast-tooltip .dft-row-rust .dft-key { color: #fca5a5; } ' +
                  '#dash-fast-tooltip .dft-row-rust .dft-val { color: #fee2e2; font-weight: 700; } ' +
                  '#dash-fast-tooltip .dft-row-obs { background: rgba(245, 158, 11, 0.14); border: 1px solid rgba(251, 191, 36, 0.3); border-radius: 5px; padding: 2px 6px; margin-top: 4px; } ' +
                  '#dash-fast-tooltip .dft-row-obs .dft-key { color: #fcd34d; } ' +
                  '#dash-fast-tooltip .dft-row-obs .dft-val { color: #fef3c7; font-weight: 700; } ' +
                  '#dash-fast-tooltip .dft-row-close { background: rgba(139, 92, 246, 0.18); border: 1px solid rgba(167, 139, 250, 0.38); border-radius: 5px; padding: 2px 6px; margin-top: 4px; } ' +
                  '#dash-fast-tooltip .dft-row-close .dft-key { color: #c4b5fd; } ' +
                  '#dash-fast-tooltip .dft-row-close .dft-val { color: #ede9fe; font-weight: 700; } ' +
                  '#dash-fast-tooltip .dft-bullet { color: #cbd5e1; padding-left: 8px; margin-top: 2px; font-size: 11.5px; } ' +
                  '#dash-fast-tooltip .dft-line { color: #e2e8f0; margin-top: 2px; } ' +
                  '#viz-master-frame :has(> .stock-market-token-highlight), #viz-master-frame :has(.stock-market-token-highlight) { z-index: 99999 !important; }';
                document.head.appendChild(s);
              }
            };
            ensureTokenPulseStyle();

            window.highlightStockMarketToken = function(corpId) {
              var root = document.getElementById('viz-master-frame');
              if (!corpId || !root) return;
              if (window._highlightedMarketCorp === corpId) return;
              window.clearStockMarketTokenHighlight();
              window._highlightedMarketCorp = corpId;

              var safeCorpAttr = String(corpId).replace(/["\\]/g, '\\$&');

              var stockTokens = root.querySelectorAll(
                '.stock-market-token[data-corp="' + safeCorpAttr + '"], [id="stock-token-' + safeCorpAttr + '"]'
              );
              for (var i = 0; i < stockTokens.length; i++) {
                var st = stockTokens[i];
                st.classList.add('stock-market-token-highlight');
                var cell = st.closest('div');
                if (cell) {
                  cell.style.zIndex = '99999';
                  window._elevatedMarketCell = cell;
                }
              }

              var mapTokens = root.querySelectorAll(
                '.map-token[data-corp="' + safeCorpAttr + '"], [data-corp="' + safeCorpAttr + '"].map-token'
              );
              for (var j = 0; j < mapTokens.length; j++) {
                var mt = mapTokens[j];
                mt.classList.add('stock-market-token-highlight');
                var hexContainer = mt.closest('.map-hex-container');
                if (hexContainer && hexContainer.parentNode && hexContainer.parentNode.lastElementChild !== hexContainer) {
                  hexContainer.parentNode.appendChild(hexContainer);
                }
              }

              var statusCards = root.querySelectorAll(
                '.major-railcard[data-corp="' + safeCorpAttr + '"], ' +
                '.status-corp-wrapper[data-corp="' + safeCorpAttr + '"], ' +
                '.cmd-corp-wrapper[data-corp="' + safeCorpAttr + '"], ' +
                '.entity-order-token[data-corp="' + safeCorpAttr + '"], ' +
                '.active-turn-corp-marker[data-corp="' + safeCorpAttr + '"], ' +
                '[data-corp="' + safeCorpAttr + '"] .major-railcard'
              );
              for (var k = 0; k < statusCards.length; k++) {
                statusCards[k].classList.add('status-corp-highlight');
              }
            };

            window.clearStockMarketTokenHighlight = function() {
              window._highlightedMarketCorp = null;
              if (window._elevatedMarketCell) {
                window._elevatedMarketCell.style.zIndex = '';
                window._elevatedMarketCell = null;
              }
              var root = document.getElementById('viz-master-frame') || document;
              var highlightedTokens = root.querySelectorAll('.stock-market-token-highlight');
              for (var i = 0; i < highlightedTokens.length; i++) {
                highlightedTokens[i].classList.remove('stock-market-token-highlight');
              }
              var highlightedCards = root.querySelectorAll('.status-corp-highlight');
              for (var j = 0; j < highlightedCards.length; j++) {
                highlightedCards[j].classList.remove('status-corp-highlight');
              }
            };

            if (!window._train_rust_hover_installed) {
              window._train_rust_hover_installed = true;

              var clearRustHighlights = function() {
                var root = document.getElementById('viz-master-frame') || document;
                var classes = [
                  'train-rust-victim', 'train-rust-trigger',
                  'train-obsolete-victim', 'train-obsolete-trigger',
                  'private-close-victim', 'train-close-trigger'
                ];
                for (var c = 0; c < classes.length; c++) {
                  var els = root.querySelectorAll('.' + classes[c]);
                  for (var i = 0; i < els.length; i++) {
                    els[i].classList.remove(classes[c]);
                  }
                }
              };

              document.addEventListener('mouseover', function(e) {
                if (!e.target || !e.target.closest) return;
                var trainCard = e.target.closest('#viz-master-frame .card-train');
                var privateCard = !trainCard ? e.target.closest('#viz-master-frame .card-private') : null;

                if (!trainCard && !privateCard) {
                  if (!e.target.closest('#viz-master-frame .train-rust-victim, #viz-master-frame .train-rust-trigger, #viz-master-frame .train-obsolete-victim, #viz-master-frame .train-obsolete-trigger, #viz-master-frame .private-close-victim, #viz-master-frame .train-close-trigger')) {
                    clearRustHighlights();
                  }
                  return;
                }

                clearRustHighlights();
                var root = document.getElementById('viz-master-frame') || document;

                if (trainCard) {
                  var rustsThese = trainCard.getAttribute('data-rusts-these');
                  if (rustsThese) {
                    var targetSlugs = rustsThese.split(',').filter(Boolean);
                    for (var i = 0; i < targetSlugs.length; i++) {
                      var matchingVictims = root.querySelectorAll('.card-train[data-train="' + targetSlugs[i] + '"]');
                      for (var k = 0; k < matchingVictims.length; k++) {
                        matchingVictims[k].classList.add('train-rust-victim');
                      }
                    }
                  }

                  var obsoletesThese = trainCard.getAttribute('data-obsoletes-these');
                  if (obsoletesThese) {
                    var obsTargetSlugs = obsoletesThese.split(',').filter(Boolean);
                    for (var oi = 0; oi < obsTargetSlugs.length; oi++) {
                      var obsVictims = root.querySelectorAll('.card-train[data-train="' + obsTargetSlugs[oi] + '"]');
                      for (var ok = 0; ok < obsVictims.length; ok++) {
                        if (!obsVictims[ok].classList.contains('train-rust-victim')) {
                          obsVictims[ok].classList.add('train-obsolete-victim');
                        }
                      }
                    }
                  }

                  var closesPrivates = trainCard.getAttribute('data-closes-privates');
                  if (closesPrivates) {
                    var privSlugs = closesPrivates.split(',').filter(Boolean);
                    for (var pi = 0; pi < privSlugs.length; pi++) {
                      var matchingPrivs = root.querySelectorAll('.card-private[data-private="' + privSlugs[pi] + '"]');
                      for (var pk = 0; pk < matchingPrivs.length; pk++) {
                        matchingPrivs[pk].classList.add('private-close-victim');
                      }
                    }
                  }

                  var rustedBy = trainCard.getAttribute('data-rusted-by');
                  if (rustedBy) {
                    var triggerSlugs = rustedBy.split(',').filter(Boolean);
                    for (var j = 0; j < triggerSlugs.length; j++) {
                      var matchingTriggers = root.querySelectorAll(
                        '#upcoming_trains .card-train[data-train="' + triggerSlugs[j] + '"], ' +
                        '#bank .card-train[data-train="' + triggerSlugs[j] + '"], ' +
                        '[id^="cmd_train_"].card-train[data-train="' + triggerSlugs[j] + '"]'
                      );
                      for (var m = 0; m < matchingTriggers.length; m++) {
                        matchingTriggers[m].classList.add('train-rust-trigger');
                      }
                    }
                  }

                  var obsoletedBy = trainCard.getAttribute('data-obsoleted-by');
                  if (obsoletedBy) {
                    var obsTriggerSlugs = obsoletedBy.split(',').filter(Boolean);
                    for (var oj = 0; oj < obsTriggerSlugs.length; oj++) {
                      var obsTriggers = root.querySelectorAll(
                        '#upcoming_trains .card-train[data-train="' + obsTriggerSlugs[oj] + '"], ' +
                        '#bank .card-train[data-train="' + obsTriggerSlugs[oj] + '"], ' +
                        '[id^="cmd_train_"].card-train[data-train="' + obsTriggerSlugs[oj] + '"]'
                      );
                      for (var om = 0; om < obsTriggers.length; om++) {
                        if (!obsTriggers[om].classList.contains('train-rust-trigger')) {
                          obsTriggers[om].classList.add('train-obsolete-trigger');
                        }
                      }
                    }
                  }
                } else if (privateCard) {
                  var closedByTrains = privateCard.getAttribute('data-closed-by-trains');
                  if (closedByTrains) {
                    var closeTrainSlugs = closedByTrains.split(',').filter(Boolean);
                    for (var ci = 0; ci < closeTrainSlugs.length; ci++) {
                      var closeTriggers = root.querySelectorAll(
                        '#upcoming_trains .card-train[data-train="' + closeTrainSlugs[ci] + '"], ' +
                        '#bank .card-train[data-train="' + closeTrainSlugs[ci] + '"], ' +
                        '[id^="cmd_train_"].card-train[data-train="' + closeTrainSlugs[ci] + '"]'
                      );
                      for (var cm = 0; cm < closeTriggers.length; cm++) {
                        closeTriggers[cm].classList.add('train-close-trigger');
                      }
                    }
                  }
                }
              });

              document.addEventListener('mouseout', function(e) {
                if (!e.target || !e.target.closest) return;
                var relCard = e.target.closest('#viz-master-frame .card-train, #viz-master-frame .card-private');
                if (relCard) {
                  var rel = e.relatedTarget && e.relatedTarget.closest && e.relatedTarget.closest('#viz-master-frame .card-train, #viz-master-frame .card-private');
                  if (rel !== relCard) {
                    clearRustHighlights();
                  }
                }
              });

              window.addEventListener('scroll', clearRustHighlights, true);
              window.addEventListener('click', clearRustHighlights, true);
            }

            if (!window._dash_custom_tooltip_installed) {
              window._dash_custom_tooltip_installed = true;
              var ttTimer = null;
              var ttActiveTarget = null;
              var ttLastHideTime = 0;
              var ttLastEvent = null;

              var ensureFastTooltip = function() {
                var el = document.getElementById('dash-fast-tooltip');
                if (!el) {
                  el = document.createElement('div');
                  el.id = 'dash-fast-tooltip';
                  el.setAttribute('role', 'tooltip');
                  document.body.appendChild(el);
                }
                return el;
              };

              var hideFastTooltip = function() {
                if (ttTimer) {
                  clearTimeout(ttTimer);
                  ttTimer = null;
                }
                var el = document.getElementById('dash-fast-tooltip');
                if (el && el.classList.contains('visible')) {
                  el.classList.remove('visible');
                  ttLastHideTime = Date.now();
                }
                ttActiveTarget = null;
              };

              var positionFastTooltip = function(e, tip) {
                if (!e || !tip) return;
                var offsetX = 14;
                var offsetY = 18;
                var rect = tip.getBoundingClientRect();
                var w = rect.width || 220;
                var h = rect.height || 40;
                var vw = window.innerWidth;
                var vh = window.innerHeight;

                var x = e.clientX + offsetX;
                var y = e.clientY + offsetY;
                if (x + w > vw - 10) x = e.clientX - w - 12;
                if (x < 10) x = 10;
                if (y + h > vh - 10) y = e.clientY - h - 12;
                if (y < 10) y = 10;

                tip.style.left = Math.round(x) + 'px';
                tip.style.top = Math.round(y) + 'px';
              };

              var renderFastTooltipContent = function(tip, rawText) {
                while (tip.firstChild) tip.removeChild(tip.firstChild);
                var lines = String(rawText).split(/\r?\n/).map(function(l) { return l.trim(); }).filter(Boolean);
                if (lines.length === 0) return;

                if (lines.length === 1) {
                  var single = document.createElement('div');
                  single.textContent = lines[0];
                  tip.appendChild(single);
                  return;
                }

                var headerText = lines[0];
                var headerBadge = null;
                if (/\[Obsolete\]/i.test(headerText)) {
                  headerText = headerText.replace(/\s*\[Obsolete\]/i, '').trim();
                  headerBadge = { label: 'Obsolete', cls: 'dft-badge-obs' };
                }

                var headerEl = document.createElement('div');
                headerEl.className = 'dft-header';
                var titleSpan = document.createElement('span');
                titleSpan.textContent = headerText;
                headerEl.appendChild(titleSpan);

                for (var idx = 1; idx < lines.length; idx++) {
                  var ln = lines[idx];
                  if (/^Status:\s*Permanent/i.test(ln) && !headerBadge) {
                    headerBadge = { label: 'Permanent', cls: 'dft-badge-perm' };
                    lines[idx] = null;
                  } else if (/^Status:\s*Warrantied/i.test(ln) && !headerBadge) {
                    headerBadge = { label: 'Warrantied', cls: 'dft-badge-warr' };
                    lines[idx] = null;
                  }
                }

                if (headerBadge) {
                  var b = document.createElement('span');
                  b.className = 'dft-badge ' + headerBadge.cls;
                  b.textContent = headerBadge.label;
                  headerEl.appendChild(b);
                }
                tip.appendChild(headerEl);

                for (var i = 1; i < lines.length; i++) {
                  var line = lines[i];
                  if (!line) continue;

                  if (line.indexOf('•') === 0 || line.indexOf('- ') === 0) {
                    var bul = document.createElement('div');
                    bul.className = 'dft-bullet';
                    bul.textContent = line;
                    tip.appendChild(bul);
                    continue;
                  }

                  var colonIdx = line.indexOf(':');
                  if (colonIdx > 0 && colonIdx <= 22) {
                    var key = line.slice(0, colonIdx).trim();
                    var val = line.slice(colonIdx + 1).trim();
                    var row = document.createElement('div');
                    var rowCls = 'dft-row';
                    if (/^(Rusts|Rusts on|Rusted by)$/i.test(key)) {
                      rowCls += ' dft-row-rust';
                    } else if (/^(Obsoletes|Obsoletes on|Obsoleted by|Phases out)$/i.test(key)) {
                      rowCls += ' dft-row-obs';
                    } else if (/^(Closes|Closes privates)$/i.test(key)) {
                      rowCls += ' dft-row-close';
                    }
                    row.className = rowCls;

                    var kSpan = document.createElement('span');
                    kSpan.className = 'dft-key';
                    kSpan.textContent = key + ':';
                    var vSpan = document.createElement('span');
                    vSpan.className = 'dft-val';
                    vSpan.textContent = val;
                    row.appendChild(kSpan);
                    row.appendChild(vSpan);
                    tip.appendChild(row);
                  } else {
                    var plain = document.createElement('div');
                    plain.className = 'dft-line';
                    plain.textContent = line;
                    tip.appendChild(plain);
                  }
                }
              };

              var findTooltipTarget = function(startNode) {
                var node = startNode;
                while (node && node !== document.body && node !== document.documentElement) {
                  if (node.nodeType === 1) {
                    if (node.hasAttribute('title')) {
                      var tVal = node.getAttribute('title');
                      node.removeAttribute('title');
                      if (tVal && tVal.trim().length > 0) {
                        node.setAttribute('data-dash-tooltip', tVal);
                      } else {
                        node.removeAttribute('data-dash-tooltip');
                      }
                    }
                    var cached = node.getAttribute('data-dash-tooltip');
                    if (cached && cached.trim().length > 0) {
                      return node;
                    }
                  }
                  node = node.parentNode;
                }
                return null;
              };

              document.addEventListener('mouseover', function(e) {
                if (!e.target || !e.target.closest) return;
                if (!e.target.closest('#viz-master-frame, .dashboard-overlay, [id*="overlay"]')) {
                  hideFastTooltip();
                  return;
                }
                var portal = document.getElementById('railcard-portal');
                if (portal && portal.style.display !== 'none' && portal.innerHTML) {
                  hideFastTooltip();
                  return;
                }

                var target = findTooltipTarget(e.target);
                if (!target) {
                  hideFastTooltip();
                  return;
                }
                if (target === ttActiveTarget) return;

                var text = target.getAttribute('data-dash-tooltip');
                if (!text || !text.trim()) {
                  hideFastTooltip();
                  return;
                }

                if (ttTimer) clearTimeout(ttTimer);
                ttActiveTarget = target;
                ttLastEvent = e;
                var isWarm = (Date.now() - ttLastHideTime) < 350;
                var delay = isWarm ? 30 : 110;

                ttTimer = setTimeout(function() {
                  ttTimer = null;
                  if (ttActiveTarget !== target) return;
                  var pCheck = document.getElementById('railcard-portal');
                  if (pCheck && pCheck.style.display !== 'none' && pCheck.innerHTML) {
                    hideFastTooltip();
                    return;
                  }
                  var tip = ensureFastTooltip();
                  renderFastTooltipContent(tip, text);
                  tip.classList.add('visible');
                  positionFastTooltip(ttLastEvent || e, tip);
                }, delay);
              }, true);

              document.addEventListener('mousemove', function(e) {
                if (!ttActiveTarget) return;
                ttLastEvent = e;
                var tip = document.getElementById('dash-fast-tooltip');
                if (tip && tip.classList.contains('visible')) {
                  positionFastTooltip(e, tip);
                }
              }, true);

              document.addEventListener('mouseout', function(e) {
                if (!ttActiveTarget) return;
                var rel = e.relatedTarget;
                if (!rel || !ttActiveTarget.contains(rel)) {
                  hideFastTooltip();
                }
              }, true);

              window.addEventListener('mousedown', hideFastTooltip, true);
              window.addEventListener('scroll', hideFastTooltip, true);
              window.addEventListener('blur', hideFastTooltip, true);
              window.addEventListener('keydown', function(e) {
                if (e.key === 'Escape') hideFastTooltip();
              }, true);
            }

            if (!window.triggerRustExplosion) {

          window.triggerRustExplosion = function(slugs) {
                if (!slugs || slugs.length === 0) return;
                var root = document.getElementById('viz-master-frame') || document;

                var targetCards = [];
                for (var s = 0; s < slugs.length; s++) {
                  var matches = root.querySelectorAll(
                    '.corporation-trains .card-train[data-train="' + slugs[s] + '"], ' +
                    '#bank [id^="bank_train_pool_"] .card-train[data-train="' + slugs[s] + '"]'
                  );
                  for (var m = 0; m < matches.length; m++) {
                    targetCards.push(matches[m]);
                  }
                }
                if (targetCards.length === 0) return;

                var explosionLayer = document.getElementById('rust-explosion-layer');
                if (!explosionLayer) {
                  explosionLayer = document.createElement('div');
                  explosionLayer.id = 'rust-explosion-layer';
                  explosionLayer.style.cssText = 'position:fixed;top:0;left:0;width:100vw;height:100vh;pointer-events:none;z-index:2147483646;overflow:hidden;';
                  document.body.appendChild(explosionLayer);
                }

                var hiddenCards = [];

                for (var i = 0; i < targetCards.length; i++) {
                  var card = targetCards[i];
                  var rect = card.getBoundingClientRect();
                  if (rect.width === 0 || rect.height === 0) continue;

                  card.style.opacity = '0';
                  card.style.visibility = 'hidden';
                  hiddenCards.push(card);

                  var cloud = document.createElement('div');
                  cloud.className = 'rust-smoke-cloud';
                  cloud.style.cssText = 'position:fixed;left:' + (rect.left + rect.width / 2) + 'px;top:' + (rect.top + rect.height / 2) + 'px;width:' + rect.width + 'px;height:' + rect.height + 'px;margin-left:-' + (rect.width / 2) + 'px;margin-top:-' + (rect.height / 2) + 'px;border-radius:50%;background:radial-gradient(circle, rgba(234,88,12,0.95) 0%, rgba(180,83,9,0.8) 35%, rgba(120,53,15,0.6) 60%, rgba(71,85,105,0) 80%);filter:blur(3px);animation:rust-cloud-expand 0.75s cubic-bezier(0.1, 0.8, 0.3, 1) forwards;pointer-events:none;';
                  explosionLayer.appendChild(cloud);

                  var flashCard = card.cloneNode(true);
                  flashCard.style.cssText = 'position:fixed;left:' + rect.left + 'px;top:' + rect.top + 'px;width:' + rect.width + 'px;height:' + rect.height + 'px;margin:0;opacity:1;visibility:visible;pointer-events:none;animation:rust-card-shatter 0.65s ease-out forwards;z-index:2147483647;';
                  explosionLayer.appendChild(flashCard);

                  var particleCount = 12;
                  for (var p = 0; p < particleCount; p++) {
                    var particle = document.createElement('div');
                    var angle = (Math.PI * 2 * p) / particleCount + (Math.random() - 0.5) * 0.5;
                    var distance = 25 + Math.random() * 45;
                    var tx = Math.cos(angle) * distance;
                    var ty = Math.sin(angle) * distance;
                    var size = 6 + Math.random() * 8;
                    var colors = ['#b45309', '#ea580c', '#78350f', '#9a3412', '#475569', '#334155'];
                    var color = colors[Math.floor(Math.random() * colors.length)];

                    particle.style.cssText = 'position:fixed;left:' + (rect.left + rect.width / 2) + 'px;top:' + (rect.top + rect.height / 2) + 'px;width:' + size + 'px;height:' + size + 'px;border-radius:' + (Math.random() > 0.4 ? '50%' : '2px') + ';background-color:' + color + ';opacity:0.95;pointer-events:none;--tx:' + tx + 'px;--ty:' + ty + 'px;animation:rust-debris-scatter 0.75s ease-out forwards;';
                    explosionLayer.appendChild(particle);
                  }
                }

                setTimeout(function() {
                  if (explosionLayer && explosionLayer.parentNode) {
                    explosionLayer.innerHTML = '';
                  }
                  for (var h = 0; h < hiddenCards.length; h++) {
                    hiddenCards[h].style.opacity = '';
                    hiddenCards[h].style.visibility = '';
                  }
                }, 750);
              };
            }

            var dashboardRoot = document.getElementById('viz-master-frame');
            if (dashboardRoot && !dashboardRoot.querySelector('#railcard-portal')) {
              var portal = document.createElement('div');
              portal.id = 'railcard-portal';
              portal.style.cssText = 'position:fixed;top:0;left:0;pointer-events:none !important;z-index:2147483647;display:none;background:transparent;border:none;padding:0;box-shadow:none;box-sizing:border-box;';
              dashboardRoot.appendChild(portal);
            }

            if (!window._railcard_portal_installed) {
              var styleEl = document.createElement('style');
              styleEl.innerHTML = '#viz-master-frame .short-railcard { background-color: #fee2e2 !important; color: #991b1b !important; } #viz-master-frame .ghost-short-card { opacity: 0.35 !important; border: 1.5px dotted #dc2626 !important; background-color: transparent !important; box-shadow: none !important; color: #dc2626 !important; } #viz-master-frame .ghost-short-card:hover { opacity: 0.85 !important; background-color: rgba(254, 226, 226, 0.35) !important; transform: translateY(-1px); }';
              document.head.appendChild(styleEl);

              window._railcard_portal_installed = true;

              var ensurePortalEl = function() {
                var p = document.getElementById('railcard-portal');
                if (!p) {
                  var root = document.getElementById('viz-master-frame');
                  if (root) {
                    p = document.createElement('div');
                    p.id = 'railcard-portal';
                    p.style.cssText = 'position:fixed;top:0;left:0;pointer-events:none !important;z-index:2147483647;display:none;background:transparent;border:none;padding:0;box-shadow:none;box-sizing:border-box;';
                    root.appendChild(p);
                  }
                }
                if (p) {
                  p.style.background = 'transparent';
                  p.style.border = 'none';
                  p.style.padding = '0';
                  p.style.boxShadow = 'none';
                  p.style.pointerEvents = 'none';
                }
                return p;
              };

              var hidePortal = function() {
                var p = document.getElementById('railcard-portal');
                if (p && p.style.display !== 'none') {
                  p.style.display = 'none';
                  p.innerHTML = '';
                }
                if (typeof window !== 'undefined' && window.clearMapHexHighlights) {
                  window.clearMapHexHighlights();
                }
              };

              var positionPortal = function(e, p) {
                if (!p || p.style.display === 'none') return;
                var marginX = 24;
                var marginY = 28;
                var rect = p.getBoundingClientRect();
                var w = rect.width || 300;
                var h = rect.height || 180;
                var vw = window.innerWidth;
                var vh = window.innerHeight;

                var x = e.clientX + marginX;
                var y = e.clientY + marginY;

                if (x + w > vw - 12) {
                  x = e.clientX - w - 12;
                }
                if (x < 12) {
                  x = Math.max(12, vw - w - 12);
                }

                if (y + h > vh - 12) {
                  y = e.clientY - h - 12;
                }
                if (y < 12) {
                  y = Math.max(12, vh - h - 12);
                }

                p.style.left = x + 'px';
                p.style.top = y + 'px';
                p.style.transform = 'none';
              };

              document.addEventListener('mouseover', function(e) {
                if (!e.target || !e.target.closest || !e.target.closest('#viz-master-frame')) return;
                var wrapper = e.target.closest && e.target.closest('.cmd-company-wrapper, .status-company-wrapper, .cmd-corp-wrapper, .status-corp-wrapper');
                if (wrapper) {
                  var tt = wrapper.querySelector('.cmd-company-tooltip, .status-company-tooltip, .cmd-corp-tooltip, .status-corp-tooltip');
                  if (tt) {
                    var p = ensurePortalEl();
                    if (p) {
                      p.innerHTML = tt.innerHTML;
                      p.style.display = 'block';
                      positionPortal(e, p);
                    }
                    var hexAttr = tt.getAttribute('data-hexes');
                    if (hexAttr && typeof window !== 'undefined' && window.highlightMapHexes) {
                      var hexList = hexAttr.split(',').filter(Boolean);
                      if (hexList.length > 0) {
                        window.highlightMapHexes(hexList);
                      }
                    }
                  }
                } else {
                  hidePortal();
                }
              });

              document.addEventListener('mousemove', function(e) {
                if (!e.target || !e.target.closest || !e.target.closest('#viz-master-frame')) return;
                var p = document.getElementById('railcard-portal');
                if (p && p.style.display !== 'none') {
                  var wrapper = e.target.closest && e.target.closest('.cmd-company-wrapper, .status-company-wrapper, .cmd-corp-wrapper, .status-corp-wrapper');
                  if (wrapper) {
                    positionPortal(e, p);
                  } else {
                    hidePortal();
                  }
                }
              });

              document.addEventListener('mouseout', function(e) {
                if (!e.target || !e.target.closest || !e.target.closest('#viz-master-frame')) return;
                var wrapper = e.target.closest && e.target.closest('.cmd-company-wrapper, .status-company-wrapper, .cmd-corp-wrapper, .status-corp-wrapper');
                if (wrapper) {
                  var related = e.relatedTarget && e.relatedTarget.closest && e.relatedTarget.closest('.cmd-company-wrapper, .status-company-wrapper, .cmd-corp-wrapper, .status-corp-wrapper');
                  if (related !== wrapper) {
                    hidePortal();
                  }
                }
              });

              window.addEventListener('scroll', hidePortal, true);
              window.addEventListener('click', hidePortal, true);
            }

            if (!window._market_token_hover_installed) {
              window._market_token_hover_installed = true;

              var getCorpFromElement = function(el) {
                if (!el || !el.closest) return null;

                var stockToken = el.closest('.stock-market-token');
                if (stockToken) {
                  var stCorp = stockToken.getAttribute('data-corp');
                  if (stCorp) return stCorp;
                  if (stockToken.id && stockToken.id.indexOf('stock-token-') === 0) {
                    return stockToken.id.substring(12);
                  }
                }

                var mapToken = el.closest('.map-token');
                if (mapToken) {
                  var mtCorp = mapToken.getAttribute('data-corp');
                  if (mtCorp) return mtCorp;
                }
                var orderToken = el.closest('.entity-order-token, .active-turn-corp-marker, .cmd-corp-wrapper, .status-corp-wrapper');
                if (orderToken) {
                  var otCorp = orderToken.getAttribute('data-corp');
                  if (otCorp) return otCorp;
                }

                if (el.closest('.corporation-trains, .corporation-cash, .empty-train-slot, [id^="trains_"], [id^="tokens_"]')) {
                  return null;
                }

                var certEl = el.closest('.cert-share-card, .game-card, .major-railcard, .short-card, .ghost-short-card, .major-railcard-wrapper');
                if (!certEl) return null;

                var explicitCorpEl = certEl.closest('[data-corp]');
                if (explicitCorpEl && !explicitCorpEl.matches('tr')) {
                  var c = explicitCorpEl.getAttribute('data-corp');
                  if (c && c !== '') return c;
                }

                var cell = certEl.closest('td[id], th[id]');
                if (cell && cell.id) {
                  var id = cell.id;
                  if (id.indexOf('pool_shares_') === 0) return id.substring(12);
                  if (id.indexOf('ipo_shares_') === 0) return id.substring(11);
                  if (id.indexOf('treasury_shares_') === 0) return id.substring(16);
                  if (id.indexOf('status_major_') === 0) return id.substring(13);
                  if (id.indexOf('player_shares_') === 0) {
                    var parts = id.split('_');
                    return parts[parts.length - 1];
                  }
                }

                var row = certEl.closest('tr');
                if (row && row.getAttribute('data-corp')) {
                  return row.getAttribute('data-corp');
                }

                return null;
              };

              document.addEventListener('mouseover', function(e) {
                if (!e.target || !e.target.closest || !e.target.closest('#viz-master-frame')) return;
                var corpId = getCorpFromElement(e.target);
                if (corpId) {
                  if (window.highlightStockMarketToken) {
                    window.highlightStockMarketToken(corpId);
                  }
                } else if (!e.target.closest || !e.target.closest('#viz-master-frame .stock-market-token, .map-token, .cert-share-card, .major-railcard')) {
                  if (window.clearStockMarketTokenHighlight) {
                    window.clearStockMarketTokenHighlight();
                  }
                }
              });

              document.addEventListener('mouseout', function(e) {
                if (!e.target || !e.target.closest || !e.target.closest('#viz-master-frame')) return;
                var fromCorp = getCorpFromElement(e.target);
                if (fromCorp) {
                  var toCorp = getCorpFromElement(e.relatedTarget);
                  if (toCorp !== fromCorp && window.clearStockMarketTokenHighlight) {
                    window.clearStockMarketTokenHighlight();
                  }
                }
              });

              window.addEventListener('scroll', function() {
                if (window.clearStockMarketTokenHighlight) window.clearStockMarketTokenHighlight();
              }, true);
              window.addEventListener('click', function() {
                if (window.clearStockMarketTokenHighlight) window.clearStockMarketTokenHighlight();
              }, true);
            }
          }
          )
          resolved_entity = entity
          if !resolved_entity && @game && text && !text.to_s.strip.empty?
            t_str = text.to_s
            first_part = t_str.split('(').first
            t_clean = first_part ? first_part.strip : ''
            t_clean = t_clean.sub(/\s+[$£€\d].*$/, '').strip

            resolved_entity = (@game.respond_to?(:companies) ? @game.companies.find { |c| c.id.to_s == t_clean || (c.respond_to?(:sym) && c.sym.to_s == t_clean) || c.name.to_s == t_clean } : nil) ||
                              (@game.respond_to?(:corporations) ? @game.corporations.find { |c| c.id.to_s == t_clean || (c.respond_to?(:sym) && c.sym.to_s == t_clean) || c.name.to_s == t_clean } : nil) ||
                              (@game.respond_to?(:minors) ? @game.minors.find { |m| m.id.to_s == t_clean || (m.respond_to?(:sym) && m.sym.to_s == t_clean) || m.name.to_s == t_clean } : nil)
          end

          target_hexes = resolved_entity ? resolve_target_hexes(resolved_entity) : []

          hover_events = {}
          if target_hexes.any?
            hover_events[:mouseenter] = lambda {
              %x{
                if (typeof window !== 'undefined' && window.highlightMapHexes) {
                  window.highlightMapHexes(#{target_hexes});
                }
              }
              nil
            }
            hover_events[:mouseleave] = lambda {
              %x{
                if (typeof window !== 'undefined' && window.clearMapHexHighlights) {
                  window.clearMapHexHighlights();
                }
              }
              nil
            }
          end

          has_tooltip = tooltip ? true : false
          valid_classes = []
          valid_classes.concat(%w[cmd-company-wrapper status-company-wrapper cmd-corp-wrapper status-corp-wrapper]) if has_tooltip

          if wrapper_classes
            `if (Array.isArray(#{wrapper_classes})) {`
            wrapper_classes.each do |cls|
              if cls
                c_str = `String(#{cls})`
                valid_classes << c_str unless valid_classes.include?(c_str)
              end
            end
            `} else {`
            c_str = `String(#{wrapper_classes})`
            valid_classes << c_str unless valid_classes.include?(c_str)
            `}`
          end

          has_wrapper_classes = !valid_classes.empty?
          clean_wrapper_classes = valid_classes.join(' ')

          has_wrapper_id = wrapper_id && !wrapper_id.to_s.empty?
          clean_wrapper_id = wrapper_id.to_s if has_wrapper_id

          dropdown_items = []
          if dropdown
            `if (Array.isArray(#{dropdown})) {`
            dropdown_items = dropdown
            `} else {`
            dropdown_items = [dropdown]
            `}`
          end
          has_dropdown = !dropdown_items.empty?

          is_train = classes.include?('card-train') || wrapper_id.to_s.include?('train') || entity.respond_to?(:rusts_on)
          if is_train && !classes.include?('card-train')
            classes << 'card-train'
            classes_str = classes.join(' ')
          end

          is_private = !is_train && (
            classes.include?('card-private') ||
            classes.include?('company-card') ||
            wrapper_classes.to_s.include?('company') ||
            (resolved_entity && ((resolved_entity.respond_to?(:company?) && resolved_entity.company?) || (defined?(Engine::Company) && resolved_entity.is_a?(Engine::Company))))
          )
          if is_private && !classes.include?('card-private')
            classes << 'card-private'
            classes_str = classes.join(' ')
          end

          card_radius = if is_train
                          '12px'
                        elsif is_private
                          '2px 11px 11px 2px'
                        else
                          '3px'
                        end

          train_title = nil
          train_target = nil
          if is_train
            train_target = entity
            if !train_target && wrapper_id.to_s =~ /train_wrapper_([^_]+)_(.+)/
              corp_id = Regexp.last_match(1)
              train_id = Regexp.last_match(2)
              corp = (@game.respond_to?(:corporation_by_id) ? @game.corporation_by_id(corp_id) : nil) ||
                     (@game.respond_to?(:all_corporations) ? @game.all_corporations.find { |c| c.id.to_s == corp_id } : nil)
              train_target = corp&.trains&.find { |tr| tr.id.to_s == train_id }
            end
            train_target ||= text
            train_title = train_hover_text(train_target)
          end

          company_title = nil
          comp_target = nil
          if is_private
            comp_target = if entity && entity.respond_to?(:company?) && entity.company?
                            entity
                          elsif resolved_entity && resolved_entity.respond_to?(:company?) && resolved_entity.company?
                            resolved_entity
                          end
            company_title = company_hover_text(comp_target) if comp_target && !has_tooltip
          end

          hover_title = train_title || (company_title unless has_tooltip)
          hover_title = nil if has_tooltip
          needs_wrapper = has_tooltip || has_dropdown || (!is_train && has_wrapper_id) || has_wrapper_classes

          style_props = {
            minWidth: '3.2rem',
            height: '1.45rem',
            padding: '0 4px',
            margin: '2px',
            boxSizing: 'border-box',
            display: 'inline-flex',
            alignItems: 'center',
            justifyContent: 'center',
            borderRadius: card_radius,
            fontSize: '0.85rem',
            fontFamily: '"Helvetica Neue", Helvetica, Arial, sans-serif',
            opacity: '1',
            visibility: 'visible',
            color: '#000000',
            backgroundColor: bg_color,
            border: "2px solid #{border_color}",
            cursor: is_clickable ? 'pointer' : 'default',
            whiteSpace: 'nowrap',
          }

          card_props = {
            attrs: { class: classes_str },
            style: style_props,
          }
          card_props[:attrs][:id] = clean_wrapper_id if has_wrapper_id
          card_props[:attrs][:title] = hover_title if hover_title && !needs_wrapper
          if is_train
            t_slug = train_dom_slug(train_target.respond_to?(:name) ? train_target.name : text)
            card_props[:attrs]['data-train'] = t_slug unless t_slug.empty?

            r_these = train_rust_slugs(train_target)
            card_props[:attrs]['data-rusts-these'] = r_these.join(',') unless r_these.empty?

            r_by = train_rusted_by_slugs(train_target)
            card_props[:attrs]['data-rusted-by'] = r_by.join(',') unless r_by.empty?

            o_these = train_obsolete_slugs(train_target)
            card_props[:attrs]['data-obsoletes-these'] = o_these.join(',') unless o_these.empty?

            o_by = train_obsoleted_by_slugs(train_target)
            card_props[:attrs]['data-obsoleted-by'] = o_by.join(',') unless o_by.empty?

            c_privs = train_closes_private_slugs(train_target)
            card_props[:attrs]['data-closes-privates'] = c_privs.join(',') unless c_privs.empty?
          elsif is_private && comp_target
            p_slug = company_dom_slug(comp_target)
            card_props[:attrs]['data-private'] = p_slug unless p_slug.empty?

            closed_by = company_closed_by_train_slugs(comp_target)
            card_props[:attrs]['data-closed-by-trains'] = closed_by.join(',') unless closed_by.empty?
          end
          card_props[:on] = { click: click_handler } if is_clickable

          corp_id_str = nil
          if resolved_entity && ((resolved_entity.respond_to?(:corporation?) && resolved_entity.corporation?) || (resolved_entity.respond_to?(:minor?) && resolved_entity.minor?))
            corp_id_str = resolved_entity.id.to_s
            card_props[:attrs]['data-corp'] = corp_id_str
          end

          if needs_wrapper
            w_attrs = {}
            w_attrs[:id] = clean_wrapper_id if has_wrapper_id && !is_train
            w_attrs[:class] = clean_wrapper_classes if has_wrapper_classes
            w_attrs['data-corp'] = corp_id_str if corp_id_str
            w_attrs[:title] = hover_title if hover_title && !has_tooltip

            children = []
            children << tooltip if has_tooltip
            children << h(:div, card_props, text.to_s)
            children.concat(dropdown_items) if has_dropdown

            h(:div, {
                attrs: w_attrs,
                style: { display: 'inline-block', position: 'relative' },
                on: hover_events,
              }, children.compact)
          else
            card_props[:on] ||= {}
            card_props[:on].merge!(hover_events)
            h(:div, card_props, text.to_s)
          end
        end

        # Contextual affordance in eligible empty cells.
        # Dotted edge, low opacity (0.35), transparent background, no action-sell class collision.
        def render_ghost_short_railcard(corporation, percent: nil, click_handler: nil, dropdown: nil, wrapper_id: nil)
          return nil unless corporation

          share_percent = if percent
                            percent.to_i.abs
                          else
                            (corporation.respond_to?(:share_percent) && corporation.share_percent ? corporation.share_percent.to_i : 10)
                          end

          classes = %w[game-card ghost-short-card]
          classes << 'clickable' if click_handler

          card_props = {
            attrs: {
              class: classes.join(' '),
              title: "Sell Short #{corporation.name} (−#{share_percent}%)",
              'data-corp': corporation.id,
            },
            style: {
              minWidth: '3.5rem',
              height: '1.45rem',
              padding: '0 6px',
              margin: '2px',
              boxSizing: 'border-box',
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              borderRadius: '4px',
              fontSize: '0.85rem',
              fontFamily: '"Helvetica Neue", Helvetica, Arial, sans-serif',
              fontWeight: 'bold',
              lineHeight: '1',
              color: '#dc2626',
              backgroundColor: 'transparent',
              border: '1.5px dotted #dc2626',
              boxShadow: 'none',
              cursor: click_handler ? 'pointer' : 'default',
              whiteSpace: 'nowrap',
              opacity: '0.35',
              transition: 'opacity 0.15s ease, background-color 0.15s ease, transform 0.15s ease',
            },
          }
          card_props[:on] = { click: click_handler } if click_handler

          card = h(:div, card_props, "−#{share_percent}%")
          dropdown_items = Array(dropdown).compact
          return card if !wrapper_id && dropdown_items.empty?

          h(:div, {

              attrs: { id: wrapper_id, class: 'ghost-short-card-wrapper', 'data-corp': corporation.id },
              style: {
                display: 'inline-flex',
                position: 'relative',
                alignItems: 'center',
                justifyContent: 'center',
                verticalAlign: 'middle',
              },
            }, [card, *dropdown_items])
        end

        alias render_ghost_short_card render_ghost_short_railcard
      end
    end
  end
end

# rubocop:enable Layout/LineLength
