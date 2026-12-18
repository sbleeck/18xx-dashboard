#!/usr/bin/env python3
"""Guard dashboard architecture against common upstream modifications."""

import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = "ac9f8fbf8"
errors = []

def git(*args):
    return subprocess.check_output(
        ["git", *args], cwd=ROOT, text=True
    ).strip()

def fail(message):
    errors.append(message)

# Detect changes to upstream files after the approved baseline.
allowed_prefixes = (
    "assets/app/view/game/dashboard/",
    "18xx-extension-hook-test/",
    "18xx-extension-overlay-test/",
    "scripts/",
    "experiments/",
)

allowed_files = {
    "ARCHITECTURE.md",
    ".gitignore",
}

changed = set()

for args in [
    ("diff", "--name-only", BASELINE),
    ("ls-files", "--others", "--exclude-standard"),
]:
    output = git(*args)
    changed.update(output.splitlines())

for path in sorted(changed):
    if path in allowed_files:
        continue
    if any(path.startswith(prefix) for prefix in allowed_prefixes):
        continue
    fail(f"Unauthorized upstream change: {path}")

# Check dashboard Ruby files for common monkey-patching mechanisms.
dashboard = ROOT / "assets/app/view/game/dashboard"

for path in dashboard.rglob("*.rb"):
    text = path.read_text()

    patterns = {
        r"\bclass_eval\b": "class_eval",
        r"\bmodule_eval\b": "module_eval",
        r"\balias_method\b": "alias_method",
        r"\bdefine_method\b": "define_method",
        r"\bprepend\b": "prepend",
        r"^\s*module Engine\b": "Engine namespace modification",
        r"^\s*class GamePage\b": "GamePage reopening",
        r"^\s*class String\b": "String reopening",
        r"^\s*class Token\s*<": "Token class reopening",
        r"^\s*class Track\s*<": "Track class reopening",
    }

    for pattern, description in patterns.items():
        if re.search(pattern, text, re.MULTILINE):
            fail(f"{path.relative_to(ROOT)}: {description}")

# Validate the standalone extension manifest.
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
                fail(f"Forbidden bundled resource: {name}")

    for entry in manifest.get("content_scripts", []):
        if any(not match.startswith("http://localhost:9292/")
               for match in entry.get("matches", [])):
            fail("Test extension must target localhost only")

# Inspect extension loader files for redirection mechanisms.
for path in extension.glob("*.js"):
    if path.name == "dashboard.js":
        continue

    text = path.read_text()

    if re.search(
        r"declarativeNetRequest|webRequest|redirectUrl|"
        r"chrome\.debugger|Object\.defineProperty\s*\(",
        text,
    ):
        fail(f"Suspicious interception mechanism: {path.name}")


# Hook-free overlay architecture checks.
overlay = ROOT / "18xx-extension-overlay-test"
overlay_manifest = overlay / "manifest.json"

if overlay_manifest.exists():
    manifest = json.loads(overlay_manifest.read_text())

    if manifest.get("manifest_version") != 3:
        fail("Overlay must use Manifest V3")

    if manifest.get("permissions"):
        fail("Overlay must not request extension permissions")

    if manifest.get("host_permissions"):
        fail("Overlay must not request additional host permissions")

    if manifest.get("background"):
        fail("Overlay must not install background scripts")

    if manifest.get("web_accessible_resources"):
        fail("Overlay must not expose replacement scripts")

    for entry in manifest.get("content_scripts", []):
        if entry.get("matches") != ["http://localhost:9292/*"]:
            fail("Overlay must target localhost only")

        if entry.get("world", "ISOLATED") != "ISOLATED":
            fail("Overlay must use Chrome's isolated world")

        if entry.get("js") != ["game-observer.js", "overlay.js"]:
            fail("Unexpected overlay content scripts")

for path in overlay.rglob("*.js"):
    source = path.read_text()

    forbidden = {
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

    for pattern, description in forbidden.items():
        if re.search(pattern, source):
            fail(f"Overlay {path.name}: {description}")

# Ensure the standalone bundle is not a replacement application.
bundle = extension / "dashboard.js"

if bundle.exists():
    text = bundle.read_text()

    if "Opal.App.$attach(" in text:
        fail("Dashboard bundle contains application attachment")

    if "Generated by Opal" not in text:
        fail("Dashboard bundle does not appear to contain Opal modules")

print("18xx Dashboard Architecture Check")
print("=" * 35)

if errors:
    for error in errors:
        print("FAIL:", error)
    sys.exit(1)

print("PASS: No unauthorized upstream changes")
print("PASS: No detected monkey-patching mechanisms")
print("PASS: No JavaScript bundle redirects")
print("PASS: Standalone extension configuration")
print("PASS: Architecture checks completed")
