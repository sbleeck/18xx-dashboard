#!/usr/bin/env python3
"""Guard 18xx Dashboard architecture against unauthorized changes.

Checks changes actually introduced by the current commit (--staged) or working
tree (default) instead of diffing against a stale historical commit.

Modes:
  python3 scripts/check_architecture.py          Check staged + unstaged + untracked changes
  python3 scripts/check_architecture.py --staged Check staged index changes (used by pre-commit)
"""

import argparse
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
errors: list[str] = []

ALLOWED_PREFIXES = (
    "assets/app/view/game/dashboard/",
    "18xx-extension/",
    "18xx-extension-hook-test/",
    "18xx-extension-overlay-test/",
    "scripts/",
    "experiments/",
)

ALLOWED_ROOT_FILES = {
    "ARCHITECTURE.md",
    ".gitignore",
}

# Files allowed to carry local conflict-resolution adjustments during an
# authentic upstream merge (never engine or game-rule files).
UPSTREAM_MERGE_COMPAT_FILES = {
    "Gemfile",
    "Gemfile.lock",
    ".gitignore",
}

# Legitimate files inside 18xx-extension/ (main.js is gitignored and must not be committed).
ALLOWED_EXTENSION_ROOT_FILES = {
    "manifest.json",
    "rules.json",
    "icon16.png",
    "icon48.png",
    "icon128.png",
    "icon512.png",
}

MONKEY_PATCH_PATTERNS = {
    r"\bclass_eval\b": "class_eval",
    r"\bmodule_eval\b": "module_eval",
    r"\binstance_eval\b": "instance_eval",
    r"\balias_method\b": "alias_method",
    r"\bdefine_method\b": "define_method",
    r"\bdefine_singleton_method\b": "define_singleton_method",
    r"\bprepend\b": "prepend",
    r"\brefine\b": "Ruby refinement",
    r"^\s*module\s+Engine\b": "Engine namespace modification",
    r"^\s*class\s+GamePage\b": "GamePage reopening",
    r"^\s*class\s+(?:String|Array|Hash|Object|Kernel)\b": "Ruby core class reopening",
    r"^\s*class\s+(?:Token|Track|Hex|Game|Base|Corporation|Player|Depot|Train)\s*(?:<|$)": (
        "Engine/view class reopening"
    ),
    r"Object\.defineProperty\s*\(": "Object.defineProperty global override",
    r"\.prototype\s*\.": "JavaScript prototype modification",
    r"Opal\.App\.\$attach\s*\(": "Second Opal application attachment",
    r"window\.__18xx_extensions\s*=": "Global GamePage hook override",
}

GAME_HACK_PATTERNS = {
    r"\bEngine::Game::G(?:18\w+|2038|21Moon|RollingStock\w*|SteamOverHolland|System18|Frost1831)\b": (
        "Direct game-class reference"
    ),
    r"\b(?:@?game|meta)\.title\s*(?:==|!=|=~|===|\.include\?|\.start_with\?)\s*['\"/]": (
        "Hardcoded game.title conditional"
    ),
    r"\b(?:@?game|meta)\.fs_name\s*(?:==|!=|=~|===)\s*['\"/]g_": (
        "Hardcoded game.fs_name conditional"
    ),
    r"\.is_a\?\s*\(\s*(?:Engine::Game::)?G(?:18\w+|2038|21Moon|RollingStock\w*|SteamOverHolland|System18|Frost1831)\b": (
        "Game-specific is_a? branch"
    ),
    r"^\s*case\s+(?:@?game|meta)\.(?:title|fs_name|class)\b": (
        "Game-specific case dispatch"
    ),
}

JS_INTERCEPTION_PATTERNS = {
    r"\bdeclarativeNetRequest\b": "declarativeNetRequest interception",
    r"\bwebRequest\b": "webRequest interception",
    r"\bredirectUrl\b": "URL bundle redirection",
    r"chrome\.debugger\b": "chrome.debugger interception",
}

DASHBOARD_DATA_EXEMPT_FILES = {
    "assets/app/view/game/dashboard/trains_data.rb",
    "assets/app/view/game/dashboard/trains.json",
}

SCRIPT_EXEMPT_FROM_INTERCEPTION_SCAN = {
    "scripts/check_architecture.py",
    "scripts/release_dashboard.sh",
    "scripts/release_extension.sh",
    "scripts/monthly_18xx_release.sh",
}


def git(*args: str, check: bool = True) -> str:
    result = subprocess.run(
        ["git", *args],
        cwd=ROOT,
        text=True,
        capture_output=True,
    )
    if check and result.returncode != 0:
        raise subprocess.CalledProcessError(
            result.returncode, ["git", *args], result.stdout, result.stderr
        )
    return result.stdout


def git_bytes(*args: str) -> bytes | None:
    result = subprocess.run(
        ["git", *args],
        cwd=ROOT,
        capture_output=True,
    )
    if result.returncode != 0:
        return None
    return result.stdout


def fail(message: str) -> None:
    errors.append(message)


def detect_upstream_merge_head() -> str | None:
    """Return MERGE_HEAD commit SHA if currently merging an authentic upstream commit."""
    merge_head_rel = git("rev-parse", "--git-path", "MERGE_HEAD").strip()
    merge_head_file = Path(merge_head_rel)
    if not merge_head_file.is_absolute():
        merge_head_file = ROOT / merge_head_file
    if not merge_head_file.is_file():
        return None

    merge_sha = merge_head_file.read_text().strip().splitlines()[0].strip()
    if not merge_sha:
        return None

    # Confirm MERGE_HEAD is on or an ancestor of upstream/master (or upstream/HEAD).
    for ref in ("upstream/master", "upstream/HEAD"):
        res = subprocess.run(
            ["git", "merge-base", "--is-ancestor", merge_sha, ref],
            cwd=ROOT,
            capture_output=True,
        )
        if res.returncode == 0:
            return merge_sha
    return None


def get_changed_files(staged_only: bool) -> list[tuple[str, str]]:
    """Return list of (status, path) for files changed relative to HEAD."""
    entries: dict[str, str] = {}

    diff_args = ["diff", "--name-status", "--no-renames"]
    if staged_only:
        diff_args.append("--cached")
    else:
        diff_args.append("HEAD")

    output = git(*diff_args).strip()
    for line in output.splitlines():
        if not line.strip():
            continue
        parts = line.split("\t", 1)
        if len(parts) == 2:
            status, path = parts[0].strip(), parts[1].strip()
            entries[path] = status

    if not staged_only:
        untracked = git("ls-files", "--others", "--exclude-standard").strip()
        for path in untracked.splitlines():
            path = path.strip()
            if path and path not in entries:
                entries[path] = "??"

    return sorted(entries.items(), key=lambda item: item[0])


def file_matches_merge_head(path: str, status: str, merge_head: str, staged_only: bool) -> bool:
    """Verify a file outside dashboard paths matches MERGE_HEAD or a clean 3-way merge."""
    upstream_blob = git_bytes("show", f"{merge_head}:{path}")

    if status == "D":
        return upstream_blob is None

    if upstream_blob is None:
        return False

    if staged_only:
        current_blob = git_bytes("show", f":{path}")
    else:
        full_path = ROOT / path
        current_blob = full_path.read_bytes() if full_path.is_file() else None

    if current_blob == upstream_blob:
        return True

    # If the file was already customized on HEAD before this merge (e.g. game_page.rb)
    # and auto-merged cleanly with upstream/master, verify current_blob equals the exact
    # clean 3-way merge of (merge_base, HEAD, MERGE_HEAD) with zero extra local edits.
    merge_base = git("merge-base", "HEAD", merge_head).strip()
    base_blob = git_bytes("show", f"{merge_base}:{path}") or b""
    head_blob = git_bytes("show", f"HEAD:{path}")
    if head_blob is None or current_blob is None:
        return False

    with tempfile.TemporaryDirectory(prefix="arch-3way-") as tmpdir:
        tmp = Path(tmpdir)
        f_head = tmp / "head"
        f_base = tmp / "base"
        f_up = tmp / "upstream"
        f_head.write_bytes(head_blob)
        f_base.write_bytes(base_blob)
        f_up.write_bytes(upstream_blob)
        res = subprocess.run(
            ["git", "merge-file", "-p", str(f_head), str(f_base), str(f_up)],
            cwd=ROOT,
            capture_output=True,
        )
        return res.returncode == 0 and res.stdout == current_blob


def get_added_lines(path: str, status: str, staged_only: bool) -> list[tuple[int, str]]:
    """Return list of (approx_line_number, line_text) for added lines in a file."""
    if status == "D":
        return []

    if status == "??":
        full_path = ROOT / path
        if not full_path.is_file():
            return []
        text = full_path.read_text(errors="replace")
        return [(idx, line) for idx, line in enumerate(text.splitlines(), 1)]

    diff_args = ["diff", "-U0", "--no-color"]
    if staged_only:
        diff_args.append("--cached")
    else:
        diff_args.append("HEAD")
    diff_args.extend(["--", path])

    diff_text = git(*diff_args)
    added: list[tuple[int, str]] = []
    current_line = 0
    for line in diff_text.splitlines():
        if line.startswith("@@ "):
            match = re.search(r"\+(\d+)", line)
            current_line = int(match.group(1)) if match else 0
        elif line.startswith("+") and not line.startswith("+++"):
            added.append((current_line, line[1:]))
            current_line += 1
    return added


def is_comment_line(path: str, line: str) -> bool:
    stripped = line.lstrip()
    if not stripped:
        return True
    if path.endswith(".rb") or path.endswith(".py") or path.endswith(".sh"):
        return stripped.startswith("#")
    if path.endswith(".js"):
        return stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*")
    return False


def read_target_text(path: str, staged_only: bool) -> str | None:
    if staged_only:
        data = git_bytes("show", f":{path}")
        return data.decode("utf-8", errors="replace") if data is not None else None
    full_path = ROOT / path
    if not full_path.is_file():
        return None
    return full_path.read_text(errors="replace")


def check_file_scope(changed: list[tuple[str, str]], merge_head: str | None, staged_only: bool) -> None:
    """Reject unauthorized modifications to upstream files or compiled JS outputs."""
    for path, status in changed:
        # Never commit compiled public/assets JS bundles.
        if path.startswith("public/assets/") and path.endswith(".js"):
            fail(f"Unauthorized JavaScript bundle replacement in public/assets: {path}")
            continue

        # Never commit gitignored main.js or any deps.js inside 18xx-extension/.
        if path == "18xx-extension/main.js":
            fail("18xx-extension/main.js is generated/gitignored and must not be committed")
            continue
        if path.startswith("18xx-extension/") and path.endswith("deps.js"):
            fail(f"Forbidden deps.js replacement in extension: {path}")
            continue

        # Enforce strict file allowlist inside 18xx-extension/.
        if path.startswith("18xx-extension/"):
            rel = path[len("18xx-extension/"):]
            if rel in ALLOWED_EXTENSION_ROOT_FILES:
                continue
            if re.fullmatch(r"assets/g_[a-z0-9_]+\.js", rel):
                continue
            fail(f"Unauthorized file inside 18xx-extension/: {path}")
            continue

        if path in ALLOWED_ROOT_FILES:
            continue
        if any(path.startswith(prefix) for prefix in ALLOWED_PREFIXES):
            continue

        # Outside dashboard-owned paths: only permitted during an authentic upstream merge.
        if merge_head is not None:
            if path in UPSTREAM_MERGE_COMPAT_FILES:
                continue
            if file_matches_merge_head(path, status, merge_head, staged_only):
                continue
            fail(
                f"Unauthorized local edit to upstream file during merge "
                f"(does not match MERGE_HEAD {merge_head[:9]}): {path}"
            )
            continue

        fail(f"Unauthorized upstream change: {path}")


def check_added_code_violations(changed: list[tuple[str, str]], staged_only: bool) -> None:
    """Scan newly added lines in dashboard/script files for monkey patches, hacks, and JS hijacking."""
    for path, status in changed:
        if status == "D":
            continue
        if path == "scripts/check_architecture.py":
            continue
        if path.startswith("18xx-extension/assets/g_") and path.endswith(".js"):
            # Validated separately as Opal-compiled game bundles.
            continue
        if not (path.endswith(".rb") or path.endswith(".js")):
            continue

        in_dashboard = path.startswith("assets/app/view/game/dashboard/")
        in_scripts = path.startswith("scripts/")
        if not (in_dashboard or in_scripts):
            continue

        added_lines = get_added_lines(path, status, staged_only)
        if not added_lines:
            continue

        reported: set[tuple[str, str]] = set()
        for line_no, line in added_lines:
            if is_comment_line(path, line):
                continue

            # 1. New monkey patches / global overrides
            if path not in DASHBOARD_DATA_EXEMPT_FILES:
                for pattern, desc in MONKEY_PATCH_PATTERNS.items():
                    if re.search(pattern, line):
                        key = (path, desc)
                        if key not in reported:
                            reported.add(key)
                            fail(f"New monkey patch / global override in {path}:{line_no}: {desc}")

            # 2. Game-specific compatibility hacks in dashboard Ruby files
            if in_dashboard and path.endswith(".rb") and path not in DASHBOARD_DATA_EXEMPT_FILES:
                for pattern, desc in GAME_HACK_PATTERNS.items():
                    if re.search(pattern, line):
                        key = (path, desc)
                        if key not in reported:
                            reported.add(key)
                            fail(f"Game-specific compatibility hack in {path}:{line_no}: {desc}")

            # 3. Unauthorized JS bundle interception outside release scripts
            if path not in SCRIPT_EXEMPT_FROM_INTERCEPTION_SCAN:
                for pattern, desc in JS_INTERCEPTION_PATTERNS.items():
                    if re.search(pattern, line):
                        key = (path, desc)
                        if key not in reported:
                            reported.add(key)
                            fail(f"Unauthorized JS interception in {path}:{line_no}: {desc}")


def check_extension_packaging(
    changed: list[tuple[str, str]],
    staged_only: bool,
    merge_head: str | None = None,
) -> list[str]:
    """Validate legitimate 18xx-extension packaging (manifest.json, rules.json, g_*.js)."""
    notes: list[str] = []
    ext = ROOT / "18xx-extension"
    if not ext.exists():
        return notes

    ext_touched = any(p.startswith("18xx-extension/") for p, _ in changed)
    # During a pure upstream merge (before recompiling extension bundles), defer
    # game-count parity to the subsequent rebuild/release commit, while still
    # validating manifest/rules syntax and forbidding deps.js or bad rules.
    defer_bundle_sync = merge_head is not None and not ext_touched

    # Reject forbidden deps.js on disk inside 18xx-extension/.
    for forbidden_deps in ext.rglob("deps.js"):
        fail(f"Forbidden deps.js found in extension: {forbidden_deps.relative_to(ROOT)}")

    # Determine expected game bundles from lib/engine/game/*/game.rb.
    if staged_only:
        game_files = [
            p for p in git("ls-files", "lib/engine/game/*/game.rb").splitlines() if p.strip()
        ]
    else:
        game_files = [
            str(p.relative_to(ROOT)) for p in sorted((ROOT / "lib/engine/game").glob("*/game.rb"))
        ]
    expected_bundles = sorted(f"{Path(p).parent.name}.js" for p in game_files)

    # Validate manifest.json
    manifest_text = read_target_text("18xx-extension/manifest.json", staged_only)
    if manifest_text is None:
        fail("Missing 18xx-extension/manifest.json")
    else:
        try:
            manifest = json.loads(manifest_text)
        except json.JSONDecodeError as exc:
            fail(f"Invalid JSON in 18xx-extension/manifest.json: {exc}")
            manifest = {}

        if manifest.get("manifest_version") != 3:
            fail("18xx-extension/manifest.json must use Manifest V3")

        if manifest.get("background"):
            fail("18xx-extension/manifest.json must not define a background script")

        if manifest.get("content_scripts"):
            fail("18xx-extension/manifest.json must not inject content_scripts")

        allowed_war = {"main.js", "assets/g_*.js"}
        for entry in manifest.get("web_accessible_resources", []):
            for res in entry.get("resources", []):
                if res not in allowed_war:
                    fail(f"Unauthorized web_accessible_resource in 18xx-extension/manifest.json: {res}")

    # Validate rules.json
    rules_text = read_target_text("18xx-extension/rules.json", staged_only)
    if rules_text is None:
        fail("Missing 18xx-extension/rules.json")
    else:
        try:
            rules = json.loads(rules_text)
        except json.JSONDecodeError as exc:
            fail(f"Invalid JSON in 18xx-extension/rules.json: {exc}")
            rules = []

        if not isinstance(rules, list):
            fail("18xx-extension/rules.json must be a JSON array")
        else:
            rule_bundles: list[str] = []
            seen_ids: set[int] = set()
            for rule in rules:
                rid = rule.get("id")
                if rid in seen_ids:
                    fail(f"Duplicate rule id in 18xx-extension/rules.json: {rid}")
                seen_ids.add(rid)

                action = rule.get("action", {})
                cond = rule.get("condition", {})
                if rid == 1:
                    ext_path = action.get("redirect", {}).get("extensionPath")
                    if action.get("type") != "redirect" or ext_path != "/main.js":
                        fail(f"Rule 1 in rules.json must redirect to /main.js (got {ext_path!r})")
                    url_filter = cond.get("urlFilter", "")
                    if url_filter != "||18xx.games/assets/main.js*":
                        fail(f"Rule 1 urlFilter mismatch in rules.json: {url_filter!r}")
                elif rid == 2:
                    if action.get("type") != "modifyHeaders":
                        fail("Rule 2 in rules.json must be the CSP modifyHeaders rule")
                else:
                    ext_path = action.get("redirect", {}).get("extensionPath", "")
                    regex_filter = cond.get("regexFilter", "")
                    m = re.fullmatch(r"/assets/(g_[a-z0-9_]+\.js)", ext_path)
                    if action.get("type") != "redirect" or not m:
                        fail(
                            f"Unauthorized redirect rule id={rid} in rules.json: "
                            f"extensionPath={ext_path!r}"
                        )
                        continue
                    bundle_name = m.group(1)
                    expected_regex = (
                        r"^https://18xx\.games/assets/"
                        + re.escape(bundle_name)
                        + r"(?:\?.*)?$"
                    )
                    if regex_filter != expected_regex:
                        fail(
                            f"Unexpected regexFilter for {bundle_name} in rules.json: "
                            f"{regex_filter!r}"
                        )
                    rule_bundles.append(bundle_name)

            if {1, 2} - seen_ids:
                fail("18xx-extension/rules.json is missing required base rules (id 1 and 2)")

            if sorted(rule_bundles) != expected_bundles:
                missing = sorted(set(expected_bundles) - set(rule_bundles))
                extra = sorted(set(rule_bundles) - set(expected_bundles))
                msg = (
                    f"18xx-extension/rules.json game rules out of sync with engine "
                    f"(missing={missing[:5]}, extra={extra[:5]})"
                )
                if defer_bundle_sync:
                    notes.append(f"{msg} — recompile and sync extension bundles after merge")
                else:
                    fail(msg)

    # Validate 18xx-extension/assets/g_*.js parity & Opal provenance
    if staged_only:
        actual_bundles = sorted(
            Path(p).name
            for p in git("ls-files", "18xx-extension/assets/g_*.js").splitlines()
            if p.strip()
        )
    else:
        actual_bundles = sorted(p.name for p in (ext / "assets").glob("g_*.js"))

    if actual_bundles != expected_bundles:
        missing = sorted(set(expected_bundles) - set(actual_bundles))
        extra = sorted(set(actual_bundles) - set(expected_bundles))
        msg = (
            f"18xx-extension/assets/g_*.js out of sync with lib/engine/game/*/game.rb "
            f"(missing={missing[:5]}, extra={extra[:5]})"
        )
        if defer_bundle_sync:
            notes.append(f"{msg} — recompile and sync extension bundles after merge")
        else:
            fail(msg)

    # Check any added/modified g_*.js bundles (or all bundles when running full check)
    changed_map = dict(changed)
    bundles_to_inspect = (
        [
            p[len("18xx-extension/assets/"):]
            for p, st in changed
            if st != "D" and p.startswith("18xx-extension/assets/g_") and p.endswith(".js")
        ]
        if staged_only
        else actual_bundles
    )

    for bundle in bundles_to_inspect:
        rel_path = f"18xx-extension/assets/{bundle}"
        if changed_map.get(rel_path) == "D":
            continue
        text = read_target_text(rel_path, staged_only)
        if not text or not text.strip():
            fail(f"Empty game bundle: {rel_path}")
            continue
        stem = bundle[:-3]
        if f'Opal.modules["engine/game/{stem}/' not in text:
            fail(
                f"Suspicious non-Opal JavaScript bundle replacement in {rel_path} "
                f"(missing Opal.modules[\"engine/game/{stem}/...\"])"
            )
        if "Opal.load('engine/game/" in text or 'Opal.load("engine/game/' in text:
            fail(f"Stale pre-PR-#13242 Opal.load('engine/game/...') stub in {rel_path}")

    return notes


def check_standalone_test_extensions() -> None:
    """Keep strict checks on experimental hook/overlay test extensions if present."""
    extension = ROOT / "18xx-extension-hook-test"
    manifest_path = extension / "manifest.json"
    if manifest_path.exists():
        manifest = json.loads(manifest_path.read_text())
        if "declarative_net_request" in manifest:
            fail("Test extension contains declarativeNetRequest rules")
        if "declarativeNetRequest" in manifest.get("permissions", []):
            fail("Test extension requests declarativeNetRequest permission")
        for resource in manifest.get("web_accessible_resources", []):
            for name in resource.get("resources", []):
                if name == "main.js" or name == "deps.js" or name.startswith("g_"):
                    fail(f"Forbidden bundled resource in test extension: {name}")
        for entry in manifest.get("content_scripts", []):
            if any(not m.startswith("http://localhost:9292/") for m in entry.get("matches", [])):
                fail("Test extension must target localhost only")

        for path in extension.glob("*.js"):
            if path.name == "dashboard.js":
                continue
            text = path.read_text(errors="replace")
            if re.search(
                r"declarativeNetRequest|webRequest|redirectUrl|chrome\.debugger|Object\.defineProperty\s*\(",
                text,
            ):
                fail(f"Suspicious interception mechanism in test extension: {path.name}")

        bundle = extension / "dashboard.js"
        if bundle.exists():
            text = bundle.read_text(errors="replace")
            if "Opal.App.$attach(" in text:
                fail("Standalone dashboard.js contains application attachment")
            if "Generated by Opal" not in text:
                fail("Standalone dashboard.js does not appear to contain Opal modules")

    overlay = ROOT / "18xx-extension-overlay-test"
    overlay_manifest = overlay / "manifest.json"
    if overlay_manifest.exists():
        manifest = json.loads(overlay_manifest.read_text())
        if manifest.get("manifest_version") != 3:
            fail("Overlay must use Manifest V3")
        for forbidden_key in ("permissions", "host_permissions", "background", "web_accessible_resources"):
            if manifest.get(forbidden_key):
                fail(f"Overlay must not declare {forbidden_key}")
        for entry in manifest.get("content_scripts", []):
            if entry.get("matches") != ["http://localhost:9292/*"]:
                fail("Overlay must target localhost only")
            if entry.get("world", "ISOLATED") != "ISOLATED":
                fail("Overlay must use Chrome's isolated world")
            if entry.get("js") != ["game-observer.js", "overlay.js"]:
                fail("Unexpected overlay content scripts")

        overlay_forbidden = {
            r"Engine\.Game\.load": "Second game loading",
            r"Opal\.App\.\$attach": "Second application attachment",
            r"declarativeNetRequest": "Network interception",
            r"webRequest": "Network interception",
            r"redirectUrl": "Bundle redirection",
            r"chrome\.debugger": "Debugger interception",
            r"Object\.defineProperty\s*\(": "Global property interception",
            r"\.prototype\s*\.": "Prototype modification",
            r"window\.__18xx_extensions\s*=": "GamePage hook registration",
        }
        for path in overlay.rglob("*.js"):
            source = path.read_text(errors="replace")
            for pattern, desc in overlay_forbidden.items():
                if re.search(pattern, source):
                    fail(f"Overlay {path.name}: {desc}")


def main() -> int:
    parser = argparse.ArgumentParser(description="18xx Dashboard architecture checker")
    parser.add_argument(
        "--staged",
        action="store_true",
        help="Check only staged index changes (intended for .git/hooks/pre-commit)",
    )
    args = parser.parse_args()

    merge_head = detect_upstream_merge_head()
    changed = get_changed_files(staged_only=args.staged)

    check_file_scope(changed, merge_head, staged_only=args.staged)
    check_added_code_violations(changed, staged_only=args.staged)
    notes = check_extension_packaging(changed, staged_only=args.staged, merge_head=merge_head)
    check_standalone_test_extensions()

    mode_label = "staged commit" if args.staged else "working tree"
    print(f"18xx Dashboard Architecture Check ({mode_label})")
    print("=" * 50)
    if merge_head:
        print(f"Upstream merge detected: MERGE_HEAD={merge_head[:9]}")
    for note in notes:
        print("NOTE:", note)

    if errors:
        for err in errors:
            print("FAIL:", err)
        print(f"\nFAILED with {len(errors)} architecture violation(s).")
        return 1

    print(f"PASS: Checked {len(changed)} changed file(s) — no unauthorized upstream modifications")
    print("PASS: No new monkey patches, global overrides, or game-specific hacks")
    print("PASS: Legitimate 18xx-extension packaging verified (manifest, rules, game bundles)")
    print("PASS: Architecture checks completed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
