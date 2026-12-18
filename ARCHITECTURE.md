# 18xx.games Desktop Dashboard Architecture (`dashboard` branch)

## Core Principles

1. **Upstream engine & game rules are read-only.**
   Never modify `lib/engine/**`, upstream game rules, or non-dashboard views
   under `assets/app/view/` in dashboard commits. Upstream changes enter this
   repository only via clean `git merge upstream/master` commits.
2. **Keep all dashboard code isolated.**
   Dashboard source code lives strictly under
   `assets/app/view/game/dashboard/`, with release/tooling scripts under
   `scripts/`.
3. **No new monkey patches or global overrides.**
   Do not introduce `class_eval`, `module_eval`, `instance_eval`,
   `alias_method`, `define_method`, `prepend`, Ruby core/Engine class
   reopening, `Object.defineProperty`, or JavaScript prototype overrides.
4. **No game-specific compatibility hacks.**
   Dashboard components must remain generic across all registered 18xx games
   and drive behaviour from the engine's public interfaces rather than
   hardcoding game titles, IDs, or `Engine::Game::G*` classes.
5. **Preserve legitimate extension packaging without unauthorized JS replacement.**
   The published Chrome extension (`18xx-extension/`) packages:
   - `manifest.json` (Manifest V3; `web_accessible_resources` restricted to
     `main.js` and `assets/g_*.js`)
   - `rules.json` (rule 1: `main.js`, rule 2: CSP header, rules 3+: 1-to-1
     redirect for every `lib/engine/game/*/game.rb` bundle)
   - `assets/g_*.js` (compiled atomically alongside `main.js` via
     `Assets.new(cache: false).combine(:all)`)
   - `main.js` (gitignored, built locally and included in the Chrome Web Store
     ZIP at release time)

   Replacing or redirecting `deps.js`, hand-editing compiled JavaScript, or
   committing `public/assets/*.js` or `18xx-extension/main.js` is forbidden.

## Repository Separation

- `~/18xx-dashboard`: Ruby/Opal Desktop Dashboard Chrome extension (`dashboard`
  branch).
- `~/18xx-hook-pr`: Separate upstream extension-hook PR repository. Never mix
  dashboard changes into the upstream PR repository.

## Automated Enforcement

- Run manually against the working tree:
  ```bash
  python3 scripts/check_architecture.py
  ```
- Pre-commit hook (`.git/hooks/pre-commit`), invoked automatically by `git commit`
  and the VS Code Commit button:
  ```sh
  #!/bin/sh
  cd "$(git rev-parse --show-toplevel)" || exit 1
  python3 scripts/check_architecture.py --staged || exit 1
  git diff --cached --check -- ':!18xx-extension/assets/g_*.js' || exit 1
  ```
- During an authentic `git merge upstream/master` (`MERGE_HEAD` is an ancestor
  of `upstream/master`), upstream files whose staged contents match
  `MERGE_HEAD` verbatim are accepted while unauthorized local edits to upstream
  files remain blocked.
