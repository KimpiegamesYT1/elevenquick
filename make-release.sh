#!/bin/sh
# Publish a new version: bump the version, build the .plasmoid into releases/,
# update releases/latest.json (with the file's SHA-256) and push.
# Installed widgets pick it up from there.
# Usage: sh make-release.sh 1.4.0
set -e
cd "$(dirname "$0")"
NEW=$1
# Only plain x.y.z: installed widgets can't compare anything else ("v1.4.0").
echo "$NEW" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+' || { echo "Usage: sh make-release.sh <new version, e.g. 1.4.0>"; exit 1; }
# Installed widgets only read main.
[ "$(git branch --show-current)" = main ] || { echo "Releases are made from the main branch."; exit 1; }

# The GitHub release shows these notes, so they must be rewritten each time.
if git diff --quiet HEAD -- releases/notes.md; then
    echo "First describe what is new in releases/notes.md."; exit 1
fi

sed -i "s/\"Version\": *\"[^\"]*\"/\"Version\": \"$NEW\"/" package/metadata.json
mkdir -p releases
# Shipped with the widget, for the "what's new" window after an update.
cp releases/notes.md package/contents/notes.md
rm -f releases/elevenquick.plasmoid
(cd package && zip -qr ../releases/elevenquick.plasmoid . -x '*/__pycache__/*' '*.pyc')
SUM=$(sha256sum releases/elevenquick.plasmoid | cut -d' ' -f1)
printf '{\n    "version": "%s",\n    "date": "%s",\n    "sha256": "%s"\n}\n' "$NEW" "$(date -u +%Y-%m-%d)" "$SUM" > releases/latest.json

# Installed widgets update straight from main, so check before pushing.
sh check.sh

git add package releases
git commit -m "Release v$NEW"
git push
echo "Pushed v$NEW. Installed widgets will offer it within a few hours (or straight away with Check now)."
