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
ls -l build/web
