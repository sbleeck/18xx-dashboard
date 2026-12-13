# frozen_string_literal: true

# AUTO-GENERATED FILE — DO NOT EDIT DIRECTLY.
# Source: assets/app/view/game/dashboard/trains.json
# Regenerate with:
#   ruby compile_trains_data.rb assets/app/view/game/dashboard/trains.json assets/app/view/game/dashboard/trains_data.rb
#
# Schema v2: Curated train rule explanations keyed by canonical game fs_key
# (e.g. "1862", "1822_ca", "18_cz") and exact engine train/variant name.
# Authoritative engine fields (price, distance, rusts_on, obsolete_on,
# available_on, multiplier, discount, salvage, track_type, events, phases)
# are derived live from the engine in railcard_helper.rb.

module Engine
  TRAINS_DATA = {
    "_meta" => {
      "schema_version" => 2,
      "description" => "Curated 18xx train rule explanations supplementing live engine-derived facts. Only includes special rules not directly derivable from Engine::Train, Phase, or EVENTS_TEXT.",
      "compiled_to" => "assets/app/view/game/dashboard/trains_data.rb",
      "build_command" => "ruby compile_trains_data.rb assets/app/view/game/dashboard/trains.json assets/app/view/game/dashboard/trains_data.rb",
    },
    "games" => {
      "1862" => {
        "trains" => {
          "A" => {
            "summary" => "Band A multi-variant card (1F*, 2L*, or 2E*)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Includes 1 free Warranty token (up to 2 additional at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "1F*" => {
            "permit" => "Freight",
            "summary" => "Freight 1 (up to 1 hex step / 2 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
              "Includes 1 free Warranty token (delays rusting by 1 OR per token).",
            ],
          },
          "2L*" => {
            "permit" => "Local",
            "summary" => "Local 2 (up to 2 major stations + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
              "Includes 1 free Warranty token (delays rusting by 1 OR per token).",
            ],
          },
          "2E*" => {
            "permit" => "Express",
            "summary" => "Express 2 (up to 2 major stations, ports, or off-boards (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
              "Includes 1 free Warranty token (delays rusting by 1 OR per token).",
            ],
          },
          "B" => {
            "summary" => "Band B multi-variant card (2F, 2/3L, or 2/3E)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Optional Warranties may be purchased (up to 3 at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "2F" => {
            "permit" => "Freight",
            "summary" => "Freight 2 (up to 2 hex steps / 3 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
            ],
          },
          "2/3L" => {
            "permit" => "Local",
            "summary" => "Local 2/3 (visits up to 3 major stations, scores best 2 + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "2/3E" => {
            "permit" => "Express",
            "summary" => "Express 2/3 (visits up to 3 major stops, scores best 2 (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "C" => {
            "summary" => "Band C multi-variant card (3F, 3L, or 3E)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Optional Warranties may be purchased (up to 3 at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "3F" => {
            "permit" => "Freight",
            "summary" => "Freight 3 (up to 3 hex steps / 4 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
            ],
          },
          "3L" => {
            "permit" => "Local",
            "summary" => "Local 3 (up to 3 major stations + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "3E" => {
            "permit" => "Express",
            "summary" => "Express 3 (up to 3 major stations, ports, or off-boards (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "D" => {
            "summary" => "Band D multi-variant card (5F*, 4L*, or 4E*)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Includes 1 free Warranty token (up to 2 additional at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "5F*" => {
            "permit" => "Freight",
            "summary" => "Freight 5 (up to 5 hex steps / 6 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
              "Includes 1 free Warranty token (delays rusting by 1 OR per token).",
            ],
          },
          "4L*" => {
            "permit" => "Local",
            "summary" => "Local 4 (up to 4 major stations + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
              "Includes 1 free Warranty token (delays rusting by 1 OR per token).",
            ],
          },
          "4E*" => {
            "permit" => "Express",
            "summary" => "Express 4 (up to 4 major stations, ports, or off-boards (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
              "Includes 1 free Warranty token (delays rusting by 1 OR per token).",
            ],
          },
          "E" => {
            "summary" => "Band E multi-variant card (6F, 4/5L, or 4/5E)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Optional Warranties may be purchased (up to 3 at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "6F" => {
            "permit" => "Freight",
            "summary" => "Freight 6 (up to 6 hex steps / 7 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
            ],
          },
          "4/5L" => {
            "permit" => "Local",
            "summary" => "Local 4/5 (visits up to 5 major stations, scores best 4 + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "4/5E" => {
            "permit" => "Express",
            "summary" => "Express 4/5 (visits up to 5 major stops, scores best 4 (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "F" => {
            "summary" => "Band F multi-variant card (7F, 5L, or 5E)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Optional Warranties may be purchased (up to 3 at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "7F" => {
            "permit" => "Freight",
            "summary" => "Freight 7 (up to 7 hex steps / 8 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
            ],
          },
          "5L" => {
            "permit" => "Local",
            "summary" => "Local 5 (up to 5 major stations + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "5E" => {
            "permit" => "Express",
            "summary" => "Express 5 (up to 5 major stations, ports, or off-boards (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "G" => {
            "summary" => "Band G multi-variant card (8F, 5/6L, or 5/6E)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Optional Warranties may be purchased (up to 3 at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "8F" => {
            "permit" => "Freight",
            "summary" => "Freight 8 (up to 8 hex steps / 9 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
            ],
          },
          "5/6L" => {
            "permit" => "Local",
            "summary" => "Local 5/6 (visits up to 6 major stations, scores best 5 + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "5/6E" => {
            "permit" => "Express",
            "summary" => "Express 5/6 (visits up to 6 major stops, scores best 5 (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "H" => {
            "summary" => "Band H multi-variant card (9F, 6L, or 6E)",
            "rules" => [
              "Choose Freight, Local, or Express matching a permit held by the company.",
              "Optional Warranties may be purchased (up to 3 at £50 each).",
              "All company routes must form a connected network including the home token; routes may overlap track, but each stop pays once.",
            ],
          },
          "9F" => {
            "permit" => "Freight",
            "summary" => "Freight 9 (up to 9 hex steps / 10 hexes)",
            "rules" => [
              "Scores start and end stations, ports, or off-boards only (ignores towns).",
              "Crow-flies distance bonus: +£20 per intervening hex (+£30/hex if an endpoint is a blue port).",
              "Multiple Freight trains may chain end-to-end into a single freight route.",
              "Cannot visit two red off-boards or two blue ports on one route.",
            ],
          },
          "6L" => {
            "permit" => "Local",
            "summary" => "Local 6 (up to 6 major stations + all towns)",
            "rules" => [
              "Cannot visit red off-boards or blue ports; cannot start or end in a town.",
              "Treasury subsidy: £10 per hex visited by Local trains (each hex counted once across Local routes).",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
          "6E" => {
            "permit" => "Express",
            "summary" => "Express 6 (up to 6 major stations, ports, or off-boards (skips towns))",
            "rules" => [
              "Cannot start or end in a town; cannot visit two red off-boards or two blue ports.",
              "Company routes may overlap track, but each stop pays once.",
            ],
          },
        },
      },
      "1862_solo" => {
        "inherits" => "1862",
      },
      "1837" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "3" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "3+1" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "4" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "4+1" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "4+2" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "5" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "5+2" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "5+3" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "5+4" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
            ],
          },
          "4E" => {
            "rules" => [
              "Express train: must include at least 2 cities; skips towns.",
              "Cannot visit coal mines.",
            ],
          },
          "5E" => {
            "rules" => [
              "Express train: must include at least 2 cities; skips towns.",
              "Cannot visit coal mines.",
            ],
          },
          "1G" => {
            "summary" => "Goods train (1 coal mine + up to 1 city/off-board + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy (not dividends).",
            ],
          },
          "2G" => {
            "summary" => "Goods train (1 coal mine + up to 2 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy (not dividends).",
            ],
          },
          "3G" => {
            "summary" => "Goods train (1 coal mine + up to 3 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy (not dividends).",
            ],
          },
          "4G" => {
            "summary" => "Goods train (1 coal mine + up to 4 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy (not dividends).",
            ],
          },
        },
      },
      "1824" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "3" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "4" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "5" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "6" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "8" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "10" => {
            "rules" => [
              "Passenger train: cannot visit coal mines.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "1g" => {
            "summary" => "Goods train (1 coal mine + up to 1 city/off-board + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "2g" => {
            "summary" => "Goods train (1 coal mine + up to 2 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "3g" => {
            "summary" => "Goods train (1 coal mine + up to 3 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "4g" => {
            "summary" => "Goods train (1 coal mine + up to 4 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
          "5g" => {
            "summary" => "Goods train (1 coal mine + up to 5 cities/off-boards + all towns)",
            "rules" => [
              "Must visit exactly 1 coal mine on its route.",
              "Coal mine revenue is paid directly to the company treasury as a subsidy.",
              "Cannot visit the same city revenue center twice.",
            ],
          },
        },
      },
      "1824_cisleithania" => {
        "inherits" => "1824",
      },
      "1846" => {
        "trains" => {
          "3/5" => {
            "rules" => [
              "One of the 3 paying locations must contain an owned company token.",
              "East-West bonus requires both ends to be among the 3 paying locations.",
            ],
          },
          "4/6" => {
            "rules" => [
              "One of the 4 paying locations must contain an owned company token.",
              "East-West bonus requires both ends to be among the 4 paying locations.",
            ],
          },
          "7/8" => {
            "rules" => [
              "One of the 7 paying locations must contain an owned company token.",
              "East-West bonus requires both ends to be among the 7 paying locations.",
            ],
          },
        },
      },
      "1846_two_player_variant" => {
        "inherits" => "1846",
      },
      "18_los_angeles" => {
        "inherits" => "1846",
        "trains" => {
          "3/5" => {
            "rules" => [
              "Freight train: one of the 3 paying locations must contain an owned token.",
              "Freight (N/M) routes may overlap with Passenger (N) routes.",
              "East-West bonus requires both ends among the 3 paying locations.",
            ],
          },
          "4/6" => {
            "rules" => [
              "Freight train: one of the 4 paying locations must contain an owned token.",
              "Freight (N/M) routes may overlap with Passenger (N) routes.",
              "East-West bonus requires both ends among the 4 paying locations.",
            ],
          },
          "7/8" => {
            "rules" => [
              "Freight train: one of the 7 paying locations must contain an owned token.",
              "Freight (N/M) routes may overlap with Passenger (N) routes.",
              "East-West bonus requires both ends among the 7 paying locations.",
            ],
          },
        },
      },
      "18_los_angeles1" => {
        "inherits" => "18_los_angeles",
      },
      "1822" => {
        "trains" => {
          "L" => {
            "summary" => "Local train (1 tokened city + optionally 1 town)",
            "rules" => [
              "Runs in a single city with an owned token and may optionally include 1 town.",
              "Only one L-train may operate on each station token.",
              "May upgrade to a 2-train by paying the price difference.",
            ],
          },
          "E" => {
            "summary" => "Express train (unlimited distance; tokened cities only; 2× revenue)",
            "rules" => [
              "Only scores cities containing an owned station token (minimum 2 tokened cities).",
              "Doubles the revenue of every scored tokened city.",
            ],
          },
          "P+" => {
            "summary" => "Pullman car (attaches to a standard train; all towns free)",
            "rules" => [
              "Cannot run alone; attaches to one non-L, non-E train each OR.",
              "Attached train counts all towns along its route in addition to its city limit.",
              "Does not count toward the normal train limit (max 1 Pullman per company).",
            ],
          },
          "2P" => {
            "summary" => "Permanent 2-train (extra train from private)",
            "rules" => [
              "Does not count toward the normal train limit (max 1 extra permanent train per company).",
            ],
          },
          "LP" => {
            "summary" => "Permanent Local train (1 tokened city + optionally 1 town)",
            "rules" => [
              "Only one L/LP train may operate on each station token.",
              "Does not count toward the normal train limit (max 1 extra permanent train per company).",
            ],
          },
          "5P" => {
            "summary" => "Permanent 5-train (from private company)",
            "rules" => [
              "Never rusts; counts toward the normal train limit.",
            ],
          },
        },
      },
      "1822_mrs" => {
        "inherits" => "1822",
      },
      "1822_nrs" => {
        "inherits" => "1822",
      },
      "1822_pnw" => {
        "inherits" => "1822",
      },
      "1822_pnw_short" => {
        "inherits" => "1822",
      },
      "1822_pnw_srs" => {
        "inherits" => "1822",
      },
      "1887" => {
        "inherits" => "1822",
      },
      "1822_mx" => {
        "inherits" => "1822",
        "trains" => {
          "3/2P" => {
            "summary" => "Permanent 3-train (extra train from private)",
            "rules" => [
              "Does not count toward the normal train limit (max 1 extra permanent train per company).",
            ],
          },
        },
      },
      "1822_ca" => {
        "inherits" => "1822",
        "trains" => {
          "P" => {
            "summary" => "Pullman car (attaches to a standard train; all towns free)",
            "rules" => [
              "Cannot run alone; attaches to one non-L, non-E train each OR.",
              "Attached train counts all towns free, but cannot score Grain Elevator or Port bonuses.",
              "Does not count toward the normal train limit (max 1 Pullman per company).",
            ],
          },
          "G" => {
            "summary" => "Grain train (attaches to a standard train; scores grain elevators & 2× ports)",
            "rules" => [
              "Cannot run alone; attaches to one non-L, non-E, non-Pullman train of a major company.",
              "Counts all Grain Elevators free and doubles Port bonuses to +$20 per East/West port.",
              "Does not count toward the normal train limit.",
            ],
          },
        },
      },
      "1822_ca_ers" => {
        "inherits" => "1822_ca",
      },
      "1822_ca_wrs" => {
        "inherits" => "1822_ca",
      },
      "1822_africa" => {
        "inherits" => "1822",
        "trains" => {
          "5/E" => {
            "summary" => "Hybrid 5-train or Express",
            "rules" => [
              "May run as a standard 5-train OR as an Express.",
              "As Express: unlimited distance, counts only cities with an owned token, and doubles revenue.",
            ],
          },
          "6/E" => {
            "summary" => "Hybrid 6-train or Express",
            "rules" => [
              "May run as a standard 6-train OR as an Express.",
              "As Express: unlimited distance, counts only cities with an owned token, and doubles revenue.",
            ],
          },
          "S" => {
            "summary" => "Safari train (extra train)",
            "rules" => [
              "Cannot run as an independent route; special extra train from private company.",
            ],
          },
        },
      },
      "18_cz" => {
        "trains" => {
          "2a" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "2b" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "3c" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "3d" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "4e" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "4f" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "5g" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "5h" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "5i" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "5j" => {
            "permit" => "Small Corporation",
            "rules" => [
              "May only be operated by Small corporations.",
            ],
          },
          "2+2b" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "2+2c" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "3+3d" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "3+3e" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "4+4f" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "4+4g" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "5+5h" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "5+5i" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "5+5j" => {
            "permit" => "Medium Corporation",
            "rules" => [
              "May only be operated by Medium corporations.",
            ],
          },
          "3Ed" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 3 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 3 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
          "3Ee" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 3 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 3 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
          "4Ef" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 4 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 4 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
          "4Eg" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 4 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 4 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
          "5Eh" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 5 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 5 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
          "6Ei" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 6 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 6 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
          "8Ej" => {
            "permit" => "Large Corporation",
            "summary" => "Large Express (scores best 8 stops overall; skips intermediate towns)",
            "rules" => [
              "May only be operated by Large corporations.",
              "Scores the best 8 revenue stops across cities, off-boards, and towns visited.",
              "+50 Kč bonus if the route stops at this corporation's labeled home city.",
            ],
          },
        },
      },
      "1849" => {
        "trains" => {
          "4H" => {
            "summary" => "Up to 4 hex edges (broad gauge = 1, narrow gauge = 2)",
            "rules" => [
              "Counts hex edges crossed: broad/dual gauge costs 1 edge; narrow gauge costs 2 edges.",
            ],
          },
          "6H" => {
            "summary" => "Up to 6 hex edges (broad gauge = 1, narrow gauge = 2)",
            "rules" => [
              "Counts hex edges crossed: broad/dual gauge costs 1 edge; narrow gauge costs 2 edges.",
            ],
          },
          "8H" => {
            "summary" => "Up to 8 hex edges (broad gauge = 1, narrow gauge = 2)",
            "rules" => [
              "Counts hex edges crossed: broad/dual gauge costs 1 edge; narrow gauge costs 2 edges.",
            ],
          },
          "10H" => {
            "summary" => "Up to 10 hex edges (broad gauge = 1, narrow gauge = 2)",
            "rules" => [
              "Counts hex edges crossed: broad/dual gauge costs 1 edge; narrow gauge costs 2 edges.",
            ],
          },
          "12H" => {
            "summary" => "Up to 12 hex edges (broad gauge = 1, narrow gauge = 2)",
            "rules" => [
              "Counts hex edges crossed: broad/dual gauge costs 1 edge; narrow gauge costs 2 edges.",
            ],
          },
          "16H" => {
            "summary" => "Up to 16 hex edges (broad gauge = 1, narrow gauge = 2)",
            "rules" => [
              "Counts hex edges crossed: broad/dual gauge costs 1 edge; narrow gauge costs 2 edges.",
            ],
          },
          "R6H" => {
            "summary" => "Reversed-gauge 6H (narrow gauge = 1 edge, broad gauge = 2 edges)",
            "rules" => [
              "Counts hex edges crossed: narrow gauge costs 1 edge; broad gauge costs 2 edges.",
            ],
          },
          "E" => {
            "summary" => "Electric Express (unlimited broad-gauge distance; doubles designated cities)",
            "rules" => [
              "Broad-gauge track only; cannot use narrow-gauge track.",
              "Doubles revenue at designated E-train bonus cities (requires an E-train token to purchase).",
            ],
          },
        },
      },
      "1849_boot" => {
        "inherits" => "1849",
      },
      "1858" => {
        "trains" => {
          "2H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "When obsolete, runs for half revenue.",
            ],
          },
          "4H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "When obsolete, runs for half revenue.",
            ],
          },
          "6H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "When obsolete, runs for half revenue.",
            ],
          },
          "2M" => {
            "rules" => [
              "Metre-gauge (narrow) track only; cannot use broad-gauge track.",
            ],
          },
          "3M" => {
            "rules" => [
              "Metre-gauge (narrow) track only; cannot use broad-gauge track.",
            ],
          },
          "4M" => {
            "rules" => [
              "Metre-gauge (narrow) track only; cannot use broad-gauge track.",
            ],
          },
          "5M" => {
            "rules" => [
              "Metre-gauge (narrow) track only; cannot use broad-gauge track.",
            ],
          },
          "6M" => {
            "rules" => [
              "Metre-gauge (narrow) track only; cannot use broad-gauge track.",
            ],
          },
          "5E" => {
            "rules" => [
              "Broad-gauge track only; skips all towns.",
            ],
          },
          "6E" => {
            "rules" => [
              "Broad-gauge track only; skips all towns.",
            ],
          },
          "7E" => {
            "rules" => [
              "Broad-gauge track only; skips all towns.",
            ],
          },
        },
      },
      "1858_india" => {
        "inherits" => "1858",
      },
      "1858_switzerland" => {
        "inherits" => "1858",
      },
      "1860" => {
        "trains" => {
          "2+1" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "3+2" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "4+2" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "5+3" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "6+3" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "7+4" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "8+4" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
          "9+5" => {
            "rules" => [
              "Unused city/off-board allowance may be used for additional towns or halts.",
              "Cannot start or end a route in a halt.",
              "Each halt visited earns a £10 treasury subsidy.",
            ],
          },
        },
      },
      "1866" => {
        "trains" => {
          "L" => {
            "summary" => "Local train (1 tokened city + optionally 1 town)",
            "rules" => [
              "May upgrade to a 2-train by paying the price difference.",
            ],
          },
          "P" => {
            "summary" => "Palace Car infrastructure (+£10 treasury per town)",
            "rules" => [
              "Pays £10 to the corporate treasury for each town visited by one train.",
              "Does not work with E-trains.",
            ],
          },
          "H" => {
            "summary" => "Transit Hub infrastructure (1 tokened city value to treasury)",
            "rules" => [
              "Pays the value of one tokened city on a route directly to the corporate treasury.",
            ],
          },
          "M" => {
            "summary" => "Mail infrastructure (start + end tokened cities to treasury)",
            "rules" => [
              "Pays the sum of the start and end tokened cities of a route directly to the corporate treasury.",
            ],
          },
          "INF" => {
            "summary" => "National corporation infinite train",
            "rules" => [
              "Runs unlimited distance within the national corporation's national boundaries.",
              "May run a route of just a single city.",
            ],
          },
        },
      },
      "1880" => {
        "trains" => {
          "2R" => {
            "summary" => "Permanent auxiliary 2-train",
            "rules" => [
              "Does not advance the Train Purchase Marker or trigger a Stock Round when sold out.",
              "Does not satisfy mandatory train ownership on its own.",
              "Deducts ¥10 per ferry hex unless president owns the Ferry company.",
            ],
          },
          "6E" => {
            "rules" => [
              "Express: may skip any number of intermediate stops.",
              "Deducts ¥10 per ferry hex unless president owns the Ferry company; +¥50 Trans-Siberian bonus if connecting Russia and Vladivostok.",
            ],
          },
          "8E" => {
            "rules" => [
              "Express: may skip any number of intermediate stops.",
              "Does not trigger a Stock Round when sold out.",
              "Deducts ¥10 per ferry hex unless president owns the Ferry company; +¥50 Trans-Siberian bonus if connecting Russia and Vladivostok.",
            ],
          },
          "10" => {
            "rules" => [
              "Does not trigger a Stock Round when purchased.",
              "Deducts ¥10 per ferry hex unless president owns the Ferry company; +¥50 Trans-Siberian bonus if connecting Russia and Vladivostok.",
            ],
          },
        },
      },
      "18_va" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Passenger train: ignores towns; doubles tokened off-boards.",
              "Must visit at least 2 paying non-port stops.",
            ],
          },
          "3" => {
            "rules" => [
              "Passenger train: ignores towns; doubles tokened off-boards.",
              "Must visit at least 2 paying non-port stops.",
            ],
          },
          "4" => {
            "rules" => [
              "Passenger train: ignores towns; doubles tokened off-boards.",
              "Must visit at least 2 paying non-port stops.",
            ],
          },
          "5" => {
            "rules" => [
              "Passenger train: ignores towns; doubles tokened off-boards.",
              "Must visit at least 2 paying non-port stops.",
            ],
          },
          "6" => {
            "rules" => [
              "Passenger train: ignores towns; doubles tokened off-boards.",
              "Must visit at least 2 paying non-port stops.",
            ],
          },
          "1G" => {
            "summary" => "Goods train (up to 1 city + 2 off-boards + all towns)",
            "rules" => [
              "Doubles port revenue and tokened off-boards.",
              "Coal Mine Depot (CMD): +$0 revenue (base); +$20 treasury subsidy if tokened during CMD bonus phase.",
            ],
          },
          "2G" => {
            "summary" => "Goods train (up to 2 cities + 2 off-boards + all towns)",
            "rules" => [
              "Doubles port revenue and tokened off-boards.",
              "Coal Mine Depot (CMD): +$20 revenue; +$40 treasury subsidy if tokened during CMD bonus phase.",
            ],
          },
          "3G" => {
            "summary" => "Goods train (up to 3 cities + 2 off-boards + all towns)",
            "rules" => [
              "Doubles port revenue and tokened off-boards.",
              "Coal Mine Depot (CMD): +$40 revenue; +$60 treasury subsidy if tokened during CMD bonus phase.",
            ],
          },
          "4G" => {
            "summary" => "Goods train (up to 4 cities + 2 off-boards + all towns)",
            "rules" => [
              "Doubles port revenue and tokened off-boards.",
              "Coal Mine Depot (CMD): +$60 revenue; +$80 treasury subsidy if tokened during CMD bonus phase.",
            ],
          },
          "5G" => {
            "summary" => "Goods train (up to 5 cities + 2 off-boards + all towns)",
            "rules" => [
              "Doubles port revenue and tokened off-boards.",
              "Coal Mine Depot (CMD): +$80 revenue; +$100 treasury subsidy if tokened during CMD bonus phase.",
            ],
          },
          "4D" => {
            "summary" => "Doubler 4-train (doubles plain cities & ports; quadruples tokened off-boards)",
            "rules" => [
              "Ignores towns; doubles plain cities, ports, untokened off-boards, and Steamboat bonus.",
              "Quadruples revenue of tokened off-boards.",
            ],
          },
        },
      },
      "18_esp" => {
        "trains" => {
          "2P" => {
            "summary" => "Permanent 2-train (extra train)",
            "rules" => [
              "First run must include Aranjuez and Madrid.",
            ],
          },
          "2" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "1+2" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "3" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "2+3" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "4" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "3+4" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "5" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "4+5" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "6" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "5+6" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "8" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
          "6+8" => {
            "rules" => [
              "Minors cannot run to off-board locations; routes may use at most 1 mountain pass.",
              "Halts and blue harbors pay revenue as a treasury subsidy rather than dividends.",
            ],
          },
        },
      },
      "18_gb" => {
        "trains" => {
          "4X" => {
            "rules" => [
              "Express: ignores all towns.",
              "Adds a bonus of £10 per hex as-the-crow-flies between start and end of the route.",
            ],
          },
          "5X" => {
            "rules" => [
              "Express: ignores all towns.",
              "Adds a bonus of £10 per hex as-the-crow-flies between start and end of the route.",
            ],
          },
          "6X" => {
            "rules" => [
              "Express: ignores all towns.",
              "Adds a bonus of £10 per hex as-the-crow-flies between start and end of the route.",
            ],
          },
        },
      },
      "18_ireland" => {
        "trains" => {
          "2H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "1H'" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "4H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "2H'" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "6H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "3H'" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "8H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "10H" => {
            "rules" => [
              "Broad-gauge track only; counts hex edges crossed.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
          "D" => {
            "rules" => [
              "Broad-gauge track only; unlimited hex edges.",
              "Connected narrow-gauge-only revenue centers automatically add bonus revenue.",
            ],
          },
        },
      },
      "2038" => {
        "trains" => {
          "probe" => {
            "summary" => "Scout Probe (range 4 hexes; 0 cargo holds)",
            "rules" => [
              "Used for scouting and claiming space hexes; carries no cargo.",
            ],
          },
          "3/2" => {
            "summary" => "Spaceship (range 3, 2 cargo holds)",
            "rules" => [
              "Operates up to range 3 and hauls up to 2 mine loads.",
            ],
          },
          "5/1" => {
            "summary" => "Spaceship (range 5, 1 cargo hold)",
            "rules" => [
              "Operates up to range 5 and hauls up to 1 mine load.",
            ],
          },
          "4/3" => {
            "summary" => "Spaceship (range 4, 3 cargo holds)",
            "rules" => [
              "Operates up to range 4 and hauls up to 3 mine loads.",
            ],
          },
          "6/2" => {
            "summary" => "Spaceship (range 6, 2 cargo holds)",
            "rules" => [
              "Operates up to range 6 and hauls up to 2 mine loads.",
            ],
          },
          "5/4" => {
            "summary" => "Spaceship (range 5, 4 cargo holds)",
            "rules" => [
              "Operates up to range 5 and hauls up to 4 mine loads.",
            ],
          },
          "7/3" => {
            "summary" => "Spaceship (range 7, 3 cargo holds)",
            "rules" => [
              "Operates up to range 7 and hauls up to 3 mine loads.",
            ],
          },
          "6/5" => {
            "summary" => "Spaceship (range 6, 5 cargo holds)",
            "rules" => [
              "Operates up to range 6 and hauls up to 5 mine loads.",
            ],
          },
          "8/4" => {
            "summary" => "Spaceship (range 8, 4 cargo holds)",
            "rules" => [
              "Operates up to range 8 and hauls up to 4 mine loads.",
            ],
          },
          "7/6" => {
            "summary" => "Spaceship (range 7, 6 cargo holds)",
            "rules" => [
              "Operates up to range 7 and hauls up to 6 mine loads.",
            ],
          },
          "9/5" => {
            "summary" => "Spaceship (range 9, 5 cargo holds)",
            "rules" => [
              "Operates up to range 9 and hauls up to 5 mine loads.",
            ],
          },
          "9/7" => {
            "summary" => "Spaceship (range 9, 7 cargo holds)",
            "rules" => [
              "Operates up to range 9 and hauls up to 7 mine loads.",
            ],
          },
        },
      },
      "1840" => {
        "trains" => {
          "Y1" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "Y2" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "O1" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "O2" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "O3" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "R1" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "R2" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "R3" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "Pi1" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "Pi2" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "Pi3" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "Pu1" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "Pu2" => {
            "summary" => "Vienna tramway card (operates tram lines; era-based maintenance)",
            "rules" => [
              "Runs tramway lines rather than fixed stop counts; older trams incur increasing maintenance costs in later eras.",
            ],
          },
          "City" => {
            "summary" => "City tramway card (free)",
            "rules" => [
              "Operates city tramway routes with no purchase cost.",
            ],
          },
        },
      },
      "18_usa" => {
        "trains" => {
          "P" => {
            "summary" => "Pullman car (attaches to a train for +$20 per paying non-rural stop)",
            "rules" => [
              "Cannot run alone; attaches to one runnable train each OR.",
              "Adds +$20 for each paying non-rural stop on the attached train's route.",
              "Maximum 1 Pullman per corporation.",
            ],
          },
        },
      },
      "18_oe" => {
        "trains" => {
          "Pullman" => {
            "summary" => "Pullman car (attaches to a train for level-based revenue bonus)",
            "rules" => [
              "Cannot run alone; attaches to one train each OR for bonus revenue per train level.",
              "Does not count toward the normal train limit.",
            ],
          },
        },
      },
      "18_oe_uk_fr" => {
        "inherits" => "18_oe",
      },
      "1871" => {
        "trains" => {
          "7" => {
            "summary" => "Up to 7 revenue stops (not hex-edge)",
          },
        },
      },
      "21_moon" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Visiting the Terminal hex on an East route grants +1 free stop.",
            ],
          },
          "3" => {
            "rules" => [
              "Visiting the Terminal hex on an East route grants +1 free stop.",
            ],
          },
          "4" => {
            "rules" => [
              "Visiting the Terminal hex on an East route grants +1 free stop.",
            ],
          },
          "5" => {
            "rules" => [
              "Visiting the Terminal hex on an East route grants +1 free stop.",
            ],
          },
          "6" => {
            "rules" => [
              "Visiting the Terminal hex on an East route grants +1 free stop.",
            ],
          },
          "10" => {
            "rules" => [
              "Visiting the Terminal hex on an East route grants +1 free stop.",
            ],
          },
        },
      },
      "1844" => {
        "trains" => {
          "2H" => {
            "summary" => "Hex train (up to 2 hexes entered along route)",
            "rules" => [
              "Counts hexes entered along the route (hex edges crossed + 1) rather than revenue stops.",
            ],
          },
          "3H" => {
            "summary" => "Hex train (up to 3 hexes entered along route)",
            "rules" => [
              "Counts hexes entered along the route (hex edges crossed + 1) rather than revenue stops.",
            ],
          },
          "4H" => {
            "summary" => "Hex train (up to 4 hexes entered along route)",
            "rules" => [
              "Counts hexes entered along the route (hex edges crossed + 1) rather than revenue stops.",
            ],
          },
          "5H" => {
            "summary" => "Hex train (up to 5 hexes entered along route)",
            "rules" => [
              "Counts hexes entered along the route (hex edges crossed + 1) rather than revenue stops.",
            ],
          },
          "6H" => {
            "summary" => "Hex train (up to 6 hexes entered along route)",
            "rules" => [
              "Counts hexes entered along the route (hex edges crossed + 1) rather than revenue stops.",
            ],
          },
          "8H" => {
            "summary" => "Hex train (up to 8 hexes entered along route)",
            "rules" => [
              "Counts hexes entered along the route (hex edges crossed + 1) rather than revenue stops.",
            ],
          },
        },
      },
      "18_ny" => {
        "trains" => {
          "2H" => {
            "summary" => "Up to 2 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "4H" => {
            "summary" => "Up to 4 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "6H" => {
            "summary" => "Up to 6 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "12H" => {
            "summary" => "Up to 12 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "D" => {
            "summary" => "Diesel (unlimited hex edges)",
            "rules" => [
              "Unlimited hex-edge distance across the map.",
            ],
          },
          "4DE" => {
            "summary" => "Diesel Express (unlimited hex edges; scores best 4 stops at 2× revenue)",
            "rules" => [
              "Unlimited hex-edge distance; doubles the revenue of the best 4 stops visited (must include an owned token).",
            ],
          },
          "5DE" => {
            "summary" => "Diesel Express (unlimited hex edges; scores best 5 stops at 2× revenue)",
            "rules" => [
              "Unlimited hex-edge distance; doubles the revenue of the best 5 stops visited (must include an owned token).",
            ],
          },
        },
      },
      "18_ny_1e" => {
        "trains" => {
          "2H" => {
            "summary" => "Up to 2 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "4H" => {
            "summary" => "Up to 4 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "6H" => {
            "summary" => "Up to 6 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "12H" => {
            "summary" => "Up to 12 hex edges",
            "rules" => [
              "Counts hex edges crossed rather than stations (Springfield counts as a single hex).",
            ],
          },
          "D" => {
            "summary" => "Diesel (unlimited hex edges)",
            "rules" => [
              "Unlimited hex-edge distance across the map.",
            ],
          },
          "5DE" => {
            "summary" => "Diesel Express (unlimited hex edges; scores best 5 stops at 2× revenue)",
            "rules" => [
              "Unlimited hex-edge distance; doubles the revenue of the best 5 stops visited (must include an owned token).",
            ],
          },
        },
      },
      "1825" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Cannot visit multiple stops in the same hex.",
              "Cannot begin or end in a town (except when double-heading with another 2-train).",
            ],
          },
          "3" => {
            "rules" => [
              "Cannot visit multiple stops in the same hex.",
              "Cannot begin or end in a town.",
            ],
          },
          "4" => {
            "rules" => [
              "Cannot visit multiple stops in the same hex.",
              "Cannot begin or end in a town.",
            ],
          },
          "5" => {
            "rules" => [
              "Cannot visit multiple stops in the same hex.",
              "Cannot begin or end in a town.",
            ],
          },
          "7" => {
            "rules" => [
              "Cannot visit multiple stops in the same hex.",
              "Cannot begin or end in a town.",
            ],
          },
          "3T" => {
            "rules" => [
              "May begin or end in a town.",
              "May visit multiple towns in the same hex.",
            ],
          },
          "U3" => {
            "rules" => [
              "May begin or end in a town.",
              "Cannot visit multiple stops in the same hex.",
            ],
          },
        },
      },
      "1848" => {
        "trains" => {
          "2E" => {
            "rules" => [
              "The Ghan: route must begin or end in Alice Springs.",
            ],
          },
        },
      },
      "1873" => {
        "trains" => {
          "1T" => {
            "summary" => "Harz Train 1T (termini route; cannot pass through framed towns)",
            "rules" => [
              "Route must begin and end at an owned token or an unblocked open mine/factory.",
              "Cannot pass through a framed town hex; subject to phase maintenance costs.",
            ],
          },
          "2T" => {
            "summary" => "Harz Train 2T (termini route; cannot pass through framed towns)",
            "rules" => [
              "Route must begin and end at an owned token or an unblocked open mine/factory.",
              "Cannot pass through a framed town hex; subject to phase maintenance costs.",
            ],
          },
          "3T" => {
            "summary" => "Harz Train 3T (termini route; cannot pass through framed towns)",
            "rules" => [
              "Route must begin and end at an owned token or an unblocked open mine/factory.",
              "Cannot pass through a framed town hex; subject to phase maintenance costs.",
            ],
          },
          "4T" => {
            "summary" => "Harz Train 4T (termini route; cannot pass through framed towns)",
            "rules" => [
              "Route must begin and end at an owned token or an unblocked open mine/factory.",
              "Cannot pass through a framed town hex; subject to phase maintenance costs.",
            ],
          },
          "5T" => {
            "summary" => "Harz Train 5T (termini route; cannot pass through framed towns)",
            "rules" => [
              "Route must begin and end at an owned token or an unblocked open mine/factory.",
              "Cannot pass through a framed town hex; subject to phase maintenance costs.",
            ],
          },
          "2M" => {
            "summary" => "Mining Machine 2M (mine equipment)",
            "rules" => [
              "Mining equipment subject to phase maintenance costs.",
            ],
          },
          "3M" => {
            "summary" => "Mining Machine 3M (mine equipment)",
            "rules" => [
              "Mining equipment subject to phase maintenance costs.",
            ],
          },
          "4M" => {
            "summary" => "Mining Machine 4M (mine equipment)",
            "rules" => [
              "Mining equipment subject to phase maintenance costs.",
            ],
          },
          "5M" => {
            "summary" => "Mining Machine 5M (mine equipment)",
            "rules" => [
              "Mining equipment subject to phase maintenance costs.",
            ],
          },
          "D" => {
            "summary" => "Diesel (termini route between owned tokens; cannot pass through framed towns)",
            "rules" => [
              "Route must begin and end at owned company tokens.",
              "Cannot pass through a framed town hex.",
            ],
          },
        },
      },
      "18_co" => {
        "trains" => {
          "4D" => {
            "rules" => [
              "Towns at the start or end of a route count against the city stop limit.",
            ],
          },
          "5D" => {
            "rules" => [
              "Towns at the start or end of a route count against the city stop limit.",
            ],
          },
          "E" => {
            "rules" => [
              "Towns at the start or end of a route count against the city stop limit.",
            ],
          },
        },
      },
      "18_mt" => {
        "trains" => {
          "E" => {
            "rules" => [
              "Towns at the start or end of a route count against the city stop limit.",
            ],
          },
        },
      },
      "18_carolinas" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "3" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "4" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "5" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "6" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "7" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "8" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "9" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "10" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "11" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "12" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "13" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "14" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "15" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "16" => {
            "rules" => [
              "Cannot begin or end in a town; cannot visit multiple stops in the same hex.",
            ],
          },
          "Convert" => {
            "summary" => "Track-conversion train",
            "rules" => [
              "Used to convert track gauge along its specified route; cannot begin or end in a town.",
            ],
          },
        },
      },
      "18_new_england" => {
        "trains" => {
          "5E" => {
            "summary" => "Express (up to 5 cities/off-boards; ignores towns)",
            "rules" => [
              "Express train: ignores all towns and counts only cities and off-boards.",
            ],
          },
          "6E" => {
            "summary" => "Express (up to 6 cities/off-boards; ignores towns)",
            "rules" => [
              "Express train: ignores all towns and counts only cities and off-boards.",
            ],
          },
          "8E" => {
            "summary" => "Express (up to 8 cities/off-boards; ignores towns)",
            "rules" => [
              "Express train: ignores all towns and counts only cities and off-boards.",
            ],
          },
        },
      },
      "18_new_england_north" => {
        "inherits" => "18_new_england",
      },
      "18_rhl" => {
        "trains" => {
          "2" => {
            "rules" => ["Cannot begin or end in a town."],
          },
          "3" => {
            "rules" => ["Cannot begin or end in a town."],
          },
          "4" => {
            "rules" => ["Cannot begin or end in a town."],
          },
          "5" => {
            "rules" => ["Cannot begin or end in a town."],
          },
          "6" => {
            "rules" => ["Cannot begin or end in a town."],
          },
          "8" => {
            "summary" => "RGE Express (up to 8 stops; must include an RGE terminus)",
            "rules" => [
              "Must begin and/or end in an RGE hex.",
              "Cannot visit any red off-board hexes outside the RGE hexes.",
            ],
          },
        },
      },
      "18_uruguay" => {
        "trains" => {
          "Ship 1" => {
            "summary" => "Shipping line (capacity: 1 goods load)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "Ship 2" => {
            "summary" => "Shipping line (capacity: 1 goods load)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "Ship 3" => {
            "summary" => "Shipping line (capacity: 2 goods loads)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "Ship 4" => {
            "summary" => "Shipping line (capacity: 2 goods loads)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "Ship 5" => {
            "summary" => "Shipping line (capacity: 3 goods loads)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "Ship 6" => {
            "summary" => "Shipping line (capacity: 3 goods loads)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "Ship 7" => {
            "summary" => "Shipping line (capacity: 3 goods loads)",
            "rules" => [
              "Operated by RPTLA to ship goods from port hexes.",
            ],
          },
          "2" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "3" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "4" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "5" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "6" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "7" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "D" => {
            "rules" => [
              "Prior to nationalization, running to a port requires carrying goods (and loaded goods must be delivered to a port).",
            ],
          },
          "4D" => {
            "rules" => [
              "Cannot deliver goods and cannot visit port hexes.",
            ],
          },
        },
      },
      "18_zoo_map_a" => {
        "trains" => {
          "1S" => {
            "summary" => "Patch train (at most 1 stop)",
            "rules" => [
              "Visits at most 1 stop; each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "2S" => {
            "summary" => "Up to 2 cities/off-boards (towns do not count toward limit)",
            "rules" => [
              "Water and external gray tiles do not count as cities/off-boards (minimum 2 cities/off-boards).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "3S" => {
            "summary" => "Up to 3 cities/off-boards (towns do not count toward limit)",
            "rules" => [
              "Water and external gray tiles do not count as cities/off-boards (minimum 2 cities/off-boards).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "3S Long" => {
            "summary" => "Up to 3 cities/off-boards (towns do not count toward limit)",
            "rules" => [
              "Water and external gray tiles do not count as cities/off-boards (minimum 2 cities/off-boards).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "4S" => {
            "summary" => "Up to 4 cities/off-boards (towns do not count toward limit)",
            "rules" => [
              "Water and external gray tiles do not count as cities/off-boards (minimum 2 cities/off-boards).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "4S Perm" => {
            "summary" => "Up to 4 cities/off-boards (towns do not count toward limit)",
            "rules" => [
              "Water and external gray tiles do not count as cities/off-boards (minimum 2 cities/off-boards).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "5S" => {
            "summary" => "Up to 5 cities/off-boards (towns do not count toward limit)",
            "rules" => [
              "Water and external gray tiles do not count as cities/off-boards (minimum 2 cities/off-boards).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "2J" => {
            "summary" => "Jumper train (up to 2 stops including towns)",
            "rules" => [
              "Unlike S-trains, towns count toward the stop limit (and A Tip of Sugar does not extend J-trains).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
          "4J" => {
            "summary" => "Jumper train (up to 4 stops including towns)",
            "rules" => [
              "Unlike S-trains, towns count toward the stop limit (and A Tip of Sugar does not extend J-trains).",
              "Each town visited pays a 1$N treasury subsidy (unless using Two Barrels).",
            ],
          },
        },
      },
      "18_zoo_map_b" => {
        "inherits" => "18_zoo_map_a",
      },
      "18_zoo_map_c" => {
        "inherits" => "18_zoo_map_a",
      },
      "18_zoo_map_d" => {
        "inherits" => "18_zoo_map_a",
      },
      "18_zoo_map_e" => {
        "inherits" => "18_zoo_map_a",
      },
      "18_zoo_map_f" => {
        "inherits" => "18_zoo_map_a",
      },
      "steam_over_holland" => {
        "trains" => {
          "2" => {
            "rules" => [
              "Route cannot begin or end in a town.",
            ],
          },
          "3" => {
            "rules" => [
              "Route cannot begin or end in a town.",
            ],
          },
          "4" => {
            "rules" => [
              "Route cannot begin or end in a town.",
            ],
          },
          "5" => {
            "rules" => [
              "Route cannot begin or end in a town.",
            ],
          },
          "6" => {
            "rules" => [
              "Route cannot begin or end in a town.",
            ],
          },
          "3E" => {
            "rules" => [
              "Route cannot begin or end in a town.",
            ],
          },
        },
      },
    },
  }.freeze
end
