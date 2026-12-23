#!/usr/bin/env bash
# Set up everything needed to build the game and its assets on Linux (or WSL).
#   tools/setup.sh              editor + asset tools
#   tools/setup.sh --templates  also the export templates (1.3 GB download)
# Everything goes into .tools/ and .venv/ inside the repo. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."

need() { command -v "$1" >/dev/null || { echo "Missing '$1'. $2"; exit 1; }; }
need curl "Install it with: sudo apt install curl"
need unzip "Install it with: sudo apt install unzip"
need uv "Install it from https://docs.astral.sh/uv/ (it also downloads the right Python)"
need npm "Install Node.js 22 or newer from https://nodejs.org"

tools/install_godot.sh .tools "${1:-}"
[ -x .venv/bin/python ] || uv venv -q --python 3.13 .venv
uv pip install -q --python .venv/bin/python -r tools/requirements.txt
(cd tools/sfx && npm ci --silent --no-fund --no-audit)
.tools/godot --headless --path game --import >/dev/null 2>&1 || true

echo
echo "Ready."
echo "  Open the game:      .tools/godot --path game --editor"
echo "  Rebuild all assets: tools/build_assets.sh"
echo "  Run the checks:     tools/check.sh"
