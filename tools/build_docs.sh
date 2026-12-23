#!/usr/bin/env bash
# Build the documentation site into site/. Preview it with: .venv/bin/zensical serve
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=""
[ -d .venv/bin ] && BIN=".venv/bin/"
cp CHANGELOG.md docs/changelog.md
"${BIN}zensical" build --clean --strict
python3 tools/check_links.py site
