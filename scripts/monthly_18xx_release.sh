#!/usr/bin/env bash
set -Eeuo pipefail

# Monthly 18xx.games Desktop Dashboard release preparation.
#
# Reuses the verified v1.6.19 release machinery:
#   1. Preflight checks (branch, clean tree, tools, no overwrite)
#   2. Fetch and merge upstream/master (stops safely on merge conflicts)
#   3. Verify Bundler dependencies inside Docker
#   4. Align manifest.json and dashboard_help_overlay.rb to target version
#   5. Clean stale g_*.js and compile main.js + ALL g_*.js atomically via Assets
#   6. Sync 18xx-extension/, regenerate rules.json, verify SHA-256 & bundle parity
#   7. Run architecture check, syntax checks, full all-games Opal/Node + fixture
#      audit, and Ruby dashboard regression tests (stops safely on any failure)
#   8. Build and audit 18xx-dashboard-v<VERSION>.zip
#
# Safety guarantees:
#   - Never overwrites an existing release ZIP
#   - Creates a timestamped backup of 18xx-extension/ before updating it
#   - Never commits, pushes, tags, or publishes to Chrome Web Store
#
# Usage:
#   bash scripts/monthly_18xx_release.sh MAJOR.MINOR.PATCH [--output-dir DIR]

VERSION=""
OUTPUT_DIR=""
SKIP_BRANCH_CHECK=0

while [ $# -gt 0 ]; do
  case "$1" in
    --output-dir)
      shift
      [ $# -gt 0 ] || { echo "ERROR: --output-dir requires a path" >&2; exit 2; }
      OUTPUT_DIR="$1"
      ;;
    --allow-any-branch)
      SKIP_BRANCH_CHECK=1
      ;;
    -h|--help)
      sed -n '4,24p' "$0"
      exit 0
      ;;
    -*)
      echo "ERROR: Unknown option: $1" >&2
      exit 2
      ;;
    *)
      if [ -z "$VERSION" ]; then
        VERSION="$1"
      else
        echo "ERROR: Unexpected argument: $1" >&2
        exit 2
      fi
      ;;
  esac
  shift
done

if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: bash $0 MAJOR.MINOR.PATCH (e.g. 1.6.20) [--output-dir DIR]" >&2
  exit 2
fi

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
[ -n "$ROOT" ] || { echo "ERROR: Must be run inside the 18xx-dashboard Git repository." >&2; exit 1; }
cd "$ROOT"

EXT="$ROOT/18xx-extension"
MANIFEST="$EXT/manifest.json"
RULES="$EXT/rules.json"
HELP="$ROOT/assets/app/view/game/dashboard/dashboard_help_overlay.rb"
PUBLIC_MAIN="$ROOT/public/assets/main.js"
PUBLIC_DEPS="$ROOT/public/assets/deps.js"
EXT_MAIN="$EXT/main.js"
DOCKER_COMPOSE=(docker compose -f docker-compose.yml -f docker-compose.dev.yml)

if [ -z "$OUTPUT_DIR" ]; then
  OUTPUT_DIR="$ROOT"
else
  mkdir -p "$OUTPUT_DIR"
  OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
fi
ZIP="${OUTPUT_DIR}/18xx-dashboard-v${VERSION}.zip"

STEP="preflight"
BACKUP="none"

on_error() {
  local status=$?
  echo >&2
  echo "============================================================" >&2
  echo "STOPPED SAFELY during: ${STEP} (exit ${status})" >&2
  echo "No commit, push, tag, or Chrome Web Store publication was performed." >&2
  if [ "$BACKUP" != "none" ] && [ -f "$BACKUP" ]; then
    echo "Pre-build backup of 18xx-extension/: ${BACKUP}" >&2
  fi
  echo "============================================================" >&2
  exit "$status"
}
trap on_error ERR

echo "==> [1/8] Preflight checks (target v${VERSION})..."
if [ "$SKIP_BRANCH_CHECK" -eq 0 ]; then
  CURRENT_BRANCH="$(git branch --show-current)"
  [ "$CURRENT_BRANCH" = "dashboard" ] || {
    echo "ERROR: Expected branch 'dashboard' (currently on '${CURRENT_BRANCH}')." >&2
    exit 1
  }
fi

if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: Working tree is not clean. Commit or stash changes first:" >&2
  git status --short >&2
  exit 1
fi

MERGE_HEAD_PATH="$(git rev-parse --git-path MERGE_HEAD)"
if [ -f "$MERGE_HEAD_PATH" ]; then
  echo "ERROR: Unfinished Git merge detected (${MERGE_HEAD_PATH}). Resolve or abort it first." >&2
  exit 1
fi

for req_file in "$MANIFEST" "$RULES" "$HELP" scripts/check_architecture.py scripts/verify_extension_release.js scripts/verify_dashboard_regressions.rb; do
  [ -f "$req_file" ] || { echo "ERROR: Missing required file: $req_file" >&2; exit 1; }
done

for cmd in git docker ruby python3 node zip unzip shasum; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: Required command missing: $cmd" >&2; exit 1; }
done

if [ -e "$ZIP" ]; then
  echo "ERROR: ${ZIP} already exists; refusing to overwrite an existing release package." >&2
  exit 1
fi

CURRENT_VERSION="$(ruby -rjson -e 'print JSON.parse(File.read(ARGV[0])).fetch("version")' "$MANIFEST")"
echo "  Current manifest version: ${CURRENT_VERSION}"
echo "  Target release version:   ${VERSION}"
echo "  Output ZIP:               ${ZIP}"

STEP="synchronizing upstream/master"
echo
echo "==> [2/8] Fetching and synchronizing upstream/master..."
git fetch upstream master
LOCAL_HEAD="$(git rev-parse HEAD)"
UPSTREAM_HEAD="$(git rev-parse upstream/master)"
BEHIND_COUNT="$(git rev-list --count HEAD..upstream/master)"
echo "  Local HEAD:      ${LOCAL_HEAD}"
echo "  upstream/master: ${UPSTREAM_HEAD}"
echo "  Commits behind:  ${BEHIND_COUNT}"

MERGED_UPSTREAM=0
if ! git merge-base --is-ancestor upstream/master HEAD; then
  echo "  Integrating upstream/master (--no-commit --no-ff)..."
  if ! git merge --no-commit --no-ff upstream/master; then
    echo >&2
    echo "ERROR: Merge conflicts detected while merging upstream/master (${UPSTREAM_HEAD})." >&2
    echo "Conflicting files:" >&2
    git diff --name-only --diff-filter=U >&2
    echo "Resolve conflicts manually (or run 'git merge --abort') before recompiling." >&2
    exit 1
  fi
  MERGED_UPSTREAM=1
  echo "  Upstream merged cleanly into the working tree (uncommitted)."
else
  echo "  Already up to date with upstream/master."
fi

STEP="verifying Docker and Bundler dependencies"
echo
echo "==> [3/8] Checking Docker rack container and Bundler dependencies..."
"${DOCKER_COMPOSE[@]}" exec -T rack bundle check

STEP="backing up 18xx-extension and aligning version"
echo
echo "==> [4/8] Backing up 18xx-extension/ and aligning version to ${VERSION}..."
BACKUP="/tmp/18xx-extension-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
tar -czf "$BACKUP" -C "$ROOT" 18xx-extension
echo "  Backup saved: ${BACKUP}"

python3 - "$MANIFEST" "$HELP" "$VERSION" <<'PY'
from pathlib import Path
import json, re, sys

manifest_path = Path(sys.argv[1])
help_path = Path(sys.argv[2])
version = sys.argv[3]

manifest = json.loads(manifest_path.read_text())
manifest["version"] = version
manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")

help_src = help_path.read_text()
updated, count = re.subn(
    r"(?m)^(\s*VERSION\s*=\s*)'[^']*'",
    lambda m: m.group(1) + f"'{version}'",
    help_src,
    count=1,
)
if count != 1:
    raise SystemExit("ERROR: VERSION constant not found in dashboard_help_overlay.rb")
help_path.write_text(updated)
PY
echo "  Updated manifest.json and dashboard_help_overlay.rb to ${VERSION}."

STEP="compiling main.js and all game bundles"
echo
echo "==> [5/8] Cleaning stale bundles and compiling main.js + ALL g_*.js atomically..."
COMPILE_LOG="/tmp/18xx-monthly-compile-${VERSION}.log"
rm -f "$PUBLIC_MAIN"
find "$ROOT/public/assets" -maxdepth 1 -type f -name 'g_*.js' -delete
if ! "${DOCKER_COMPOSE[@]}" exec -T rack bundle exec ruby -Ilib -rassets -e 'Assets.new(cache: false).combine(:all)' > "$COMPILE_LOG" 2>&1; then
  tail -n 40 "$COMPILE_LOG" >&2
  exit 1
fi
[ -s "$PUBLIC_MAIN" ] && [ -s "$PUBLIC_DEPS" ] || {
  echo "ERROR: Compilation did not produce non-empty public/assets/main.js and deps.js" >&2
  exit 1
}
echo "  Compilation succeeded (log: ${COMPILE_LOG})."

STEP="syncing extension bundles and regenerating rules.json"
echo
echo "==> [6/8] Syncing 18xx-extension/ bundles, regenerating rules.json, and checking parity..."
cp "$PUBLIC_MAIN" "$EXT_MAIN"
mkdir -p "$EXT/assets"
find "$EXT/assets" -maxdepth 1 -type f -name 'g_*.js' -delete
cp "$ROOT"/public/assets/g_*.js "$EXT/assets/"

python3 - "$EXT" "$ROOT" <<'PY'
from pathlib import Path
import json, re, sys

ext = Path(sys.argv[1])
root = Path(sys.argv[2])

expected = sorted(f"{p.parent.name}.js" for p in (root / "lib/engine/game").glob("*/game.rb"))
files = sorted((ext / "assets").glob("g_*.js"))
actual = [f.name for f in files]

if not files or any(f.stat().st_size == 0 for f in files):
    raise SystemExit("ERROR: Missing or empty game bundles in 18xx-extension/assets/")
if actual != expected:
    missing = sorted(set(expected) - set(actual))
    extra = sorted(set(actual) - set(expected))
    raise SystemExit(f"ERROR: Game bundle mismatch: missing={missing[:10]} extra={extra[:10]}")

stale = [f.name for f in files if "Opal.load('engine/game/" in f.read_text(errors="ignore")]
if stale:
    raise SystemExit(f"ERROR: Stale Opal.load stub found in: {stale[:5]}")

rules_path = ext / "rules.json"
rules = json.loads(rules_path.read_text())
base = [r for r in rules if r.get("id") in (1, 2)]
if len(base) != 2 or {r["id"] for r in base} != {1, 2}:
    raise SystemExit("ERROR: Original base rules (id 1 and 2) missing from rules.json")

for idx, f in enumerate(files, 3):
    base.append({
        "id": idx,
        "priority": 1,
        "action": {"type": "redirect", "redirect": {"extensionPath": f"/assets/{f.name}"}},
        "condition": {
            "regexFilter": r"^https://18xx\.games/assets/" + re.escape(f.name) + r"(?:\?.*)?$",
            "resourceTypes": ["script"],
        },
    })
rules_path.write_text(json.dumps(base, indent=2) + "\n")

manifest_path = ext / "manifest.json"
manifest = json.loads(manifest_path.read_text())
manifest["web_accessible_resources"][0]["resources"] = ["main.js", "assets/g_*.js"]
manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")

print(f"  Synced {len(files)} game bundles and regenerated {len(base)} declarativeNetRequest rules.")
PY

MAIN_PUB_SHA="$(shasum -a 256 "$PUBLIC_MAIN" | awk '{print $1}')"
MAIN_EXT_SHA="$(shasum -a 256 "$EXT_MAIN" | awk '{print $1}')"
[ "$MAIN_PUB_SHA" = "$MAIN_EXT_SHA" ] || {
  echo "ERROR: 18xx-extension/main.js SHA-256 does not match public/assets/main.js" >&2
  exit 1
}
for f in "$ROOT"/public/assets/g_*.js; do
  b="$(basename "$f")"
  h1="$(shasum -a 256 "$f" | awk '{print $1}')"
  h2="$(shasum -a 256 "$EXT/assets/$b" | awk '{print $1}')"
  [ "$h1" = "$h2" ] || {
    echo "ERROR: SHA-256 mismatch for 18xx-extension/assets/${b}" >&2
    exit 1
  }
done
echo "  Verified SHA-256 parity for main.js and all game bundles."

STEP="running architecture and regression test suites"
echo
echo "==> [7/8] Running architecture checks, syntax checks, all-games compatibility audit, and Ruby regressions..."
python3 scripts/check_architecture.py
bash -n scripts/monthly_18xx_release.sh scripts/release_extension.sh scripts/release_dashboard.sh
for rb in "$ROOT"/assets/app/view/game/dashboard/*.rb; do
  ruby -c "$rb" >/dev/null
done
echo "  Ruby dashboard and shell script syntax checks passed."

node scripts/verify_extension_release.js
"${DOCKER_COMPOSE[@]}" exec -T rack bundle exec ruby -Ilib -Iassets/app scripts/verify_dashboard_regressions.rb

STEP="building and verifying Chrome Web Store ZIP"
echo
echo "==> [8/8] Building and verifying ${ZIP}..."
(
  cd "$EXT"
  zip -qr "$ZIP" . \
    -x '.DS_Store' '*/.DS_Store' '*__MACOSX*' '*.git*' '*.map' '*.zip' '*.pem' '*.key' '_metadata*'
)

ZIP_VERSION="$(unzip -p "$ZIP" manifest.json | ruby -rjson -e 'print JSON.parse(STDIN.read).fetch("version")')"
[ "$ZIP_VERSION" = "$VERSION" ] || { echo "ERROR: ZIP manifest version mismatch: ${ZIP_VERSION}" >&2; exit 1; }

ZIP_MAIN_SHA="$(unzip -p "$ZIP" main.js | shasum -a 256 | awk '{print $1}')"
[ "$ZIP_MAIN_SHA" = "$MAIN_PUB_SHA" ] || { echo "ERROR: ZIP main.js SHA-256 mismatch" >&2; exit 1; }

EXPECTED_GAMES="$(find "$ROOT/lib/engine/game" -mindepth 2 -maxdepth 2 -name 'game.rb' | wc -l | tr -d ' ')"
ZIP_GAMES="$(unzip -Z1 "$ZIP" | grep -Ec '^assets/g_.*\.js$')"
[ "$ZIP_GAMES" = "$EXPECTED_GAMES" ] || {
  echo "ERROR: ZIP game bundle count (${ZIP_GAMES}) != engine game count (${EXPECTED_GAMES})" >&2
  exit 1
}

ZIP_RULES="$(unzip -p "$ZIP" rules.json | ruby -rjson -e 'print JSON.parse(STDIN.read).size')"
EXPECTED_RULES="$((EXPECTED_GAMES + 2))"
[ "$ZIP_RULES" = "$EXPECTED_RULES" ] || {
  echo "ERROR: ZIP rules.json count (${ZIP_RULES}) != expected (${EXPECTED_RULES})" >&2
  exit 1
}

BAD_ENTRIES="$(unzip -Z1 "$ZIP" | grep -Ei '(^|/)deps\.js$|\.DS_Store|\.git|\.map$|\.pem$|\.key$|_metadata' || true)"
if [ -n "$BAD_ENTRIES" ]; then
  echo "ERROR: Forbidden entries found in ZIP:" >&2
  echo "$BAD_ENTRIES" >&2
  exit 1
fi

ZIP_SHA="$(shasum -a 256 "$ZIP" | awk '{print $1}')"

echo
echo "============================================================"
echo "READY FOR MANUAL TESTING & RELEASE: v${VERSION}"
echo "============================================================"
echo "  Upstream commit:   ${UPSTREAM_HEAD} (merged_now=${MERGED_UPSTREAM})"
echo "  Game bundles:      ${ZIP_GAMES} (rules.json: ${ZIP_RULES})"
echo "  main.js SHA-256:   ${MAIN_PUB_SHA}"
echo "  ZIP package:       ${ZIP}"
echo "  ZIP SHA-256:       ${ZIP_SHA}"
echo "  Pre-build backup:  ${BACKUP}"
echo
echo "No Git commits, pushes, tags, or Chrome Web Store submissions were performed."
echo "Next manual steps:"
echo "  1. Reload unpacked 18xx-extension/ in Chrome and smoke-test live https://18xx.games (including 1856)."
echo "  2. Review 'git status' and 'git diff'."
echo "  3. Commit (via normal pre-commit hook), tag v${VERSION}, and push to origin/dashboard."
echo "  4. Upload ${ZIP} manually in the Chrome Web Store Developer Dashboard."
echo "============================================================"
