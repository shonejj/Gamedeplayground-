#!/usr/bin/env bash
# Prepare a release: set the version, write the changelog, commit and tag.
#   tools/release.sh 0.2.0
#   git push --atomic origin main v0.2.0      <- this starts the builds
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:?usage: tools/release.sh 0.2.0}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] || { echo "Version must look like 0.2.0"; exit 1; }
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "Commit your changes first."; exit 1; }
if git rev-parse -q --verify "refs/tags/v$VERSION" > /dev/null; then echo "v$VERSION already exists."; exit 1; fi
CLIFF=git-cliff
[ -x .venv/bin/git-cliff ] && CLIFF=.venv/bin/git-cliff

sed -i "s/^config\/version=.*/config\/version=\"$VERSION\"/" game/project.godot
# Android needs a whole number that goes up with every release.
code=$(($(git tag --list 'v*' | wc -l) + 1))
sed -i "s/^version\/code=.*/version\/code=$code/" game/export_presets.cfg
"$CLIFF" --tag "v$VERSION" --output CHANGELOG.md 2> /dev/null

git add game/project.godot game/export_presets.cfg CHANGELOG.md
git diff --cached --quiet || git commit -q -m "chore(release): v$VERSION"
git tag -a "v$VERSION" -m "v$VERSION"
echo "Tagged v$VERSION"
