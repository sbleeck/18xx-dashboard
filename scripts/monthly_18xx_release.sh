#!/usr/bin/env bash
set -Eeuo pipefail

# Monthly 18xx Desktop Dashboard release preparation.
# Run: bash monthly_18xx_release.sh 1.6.20
# No commit, push, tag, or Chrome Web Store submission is performed.

ROOT="${HOME}/18xx-dashboard"
VERSION="${1:-}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage: bash $0 MAJOR.MINOR.PATCH (e.g. 1.6.20)" >&2; exit 2; }
cd "$ROOT"
[[ "$(git branch --show-current)" == dashboard ]] || { echo 'ERROR: Expected branch dashboard.' >&2; exit 1; }
[[ -z "$(git status --porcelain)" ]] || { echo 'ERROR: Working tree is not clean. Commit or stash changes first.' >&2; exit 1; }
[[ ! -f .git/MERGE_HEAD ]] || { echo 'ERROR: Unfinished merge.' >&2; exit 1; }
[[ -f scripts/release_extension.sh && -f 18xx-extension/manifest.json ]] || { echo 'ERROR: Expected release files missing.' >&2; exit 1; }
command -v docker >/dev/null || { echo 'ERROR: Docker is required.' >&2; exit 1; }
command -v ruby >/dev/null || { echo 'ERROR: Ruby is required.' >&2; exit 1; }
command -v python3 >/dev/null || { echo 'ERROR: Python 3 is required.' >&2; exit 1; }
command -v zip >/dev/null || { echo 'ERROR: zip is required.' >&2; exit 1; }
ZIP="$ROOT/18xx-dashboard-v${VERSION}.zip"
[[ ! -e "$ZIP" ]] || { echo "ERROR: $ZIP already exists; refusing overwrite." >&2; exit 1; }

printf '\n== Fetch upstream ==\n'
git fetch upstream master
printf 'Local: '; git rev-parse --short HEAD
printf 'Upstream: '; git rev-parse --short upstream/master
if ! git merge-base --is-ancestor upstream/master HEAD; then
  echo 'Upstream needs integration. Checking for conflicts...'
  # Stop rather than attempting a risky automatic dependency conflict resolution.
  if ! git merge --no-commit --no-ff upstream/master; then
    echo 'ERROR: Merge needs manual conflict resolution. No compilation attempted.' >&2
    exit 1
  fi
  echo 'Upstream merged in the working tree; merge is deliberately uncommitted.'
fi

printf '\n== Dependency check ==\n'
docker compose exec -T rack bundle check

printf '\n== Compile all assets ==\n'
# Compile from one source revision, rather than mixing old and new game bundles.
rm -f public/assets/g_*.js
# Assets is the repository compiler used for the verified v1.6.19 release.
docker compose exec -T rack bundle exec ruby -Ilib -rassets -e 'Assets.new(cache: false).combine(:all)'

printf '\n== Sync and validate extension ==\n'
# Existing v1.6.19 release script contains the project-specific rules generator
# and SHA-256 parity checks. Its interface must be inspected before running.
echo 'STOP: Compilation completed. Before automatic packaging, verify the'
echo 'current scripts/release_extension.sh options and side effects.'
echo 'This conservative script intentionally does not guess that interface.'
echo 'No ZIP was created and nothing was published.'
