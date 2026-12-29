#!/usr/bin/env bash
# Builds the browser version of the game into build/web/.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="$(godot --version | cut -d. -f1-2)"
TEMPLATES="$HOME/.local/share/godot/export_templates/$VERSION.stable"
[ -f "$TEMPLATES/web_nothreads_release.zip" ] || python3 tools/fetch_web_template.py "$VERSION" "$TEMPLATES"
rm -rf build/web && mkdir -p build/web
godot --headless --import >/dev/null 2>&1 || true
godot --headless --export-release Web build/web/index.html
# The private page we play on refuses .pck files, so the game data travels as base64 text.
python3 - <<'PY'
import base64, json, os
data = open("build/web/index.pck", "rb").read()
with open("build/web/game-data.json", "w") as f:
    json.dump({"pack": base64.b64encode(data).decode()}, f)
os.remove("build/web/index.pck")
os.remove("build/web/index.png")
PY
ls -l build/web
