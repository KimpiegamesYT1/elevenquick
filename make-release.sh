#!/bin/sh
# Publish a new version: bump the version, build the .plasmoid into releases/,
# update releases/latest.json and push. Installed widgets pick it up from there.
# Usage: sh make-release.sh 1.4.0
set -e
cd "$(dirname "$0")"
NEW=$1
[ -n "$NEW" ] || { echo "Usage: sh make-release.sh <new version, e.g. 1.4.0>"; exit 1; }

sed -i "s/\"Version\": *\"[^\"]*\"/\"Version\": \"$NEW\"/" package/metadata.json
mkdir -p releases
rm -f releases/elevenquick.plasmoid
(cd package && zip -qr ../releases/elevenquick.plasmoid .)
printf '{\n    "version": "%s",\n    "date": "%s"\n}\n' "$NEW" "$(date -u +%Y-%m-%d)" > releases/latest.json

git add -A
git commit -m "Release v$NEW"
git push
echo "Pushed v$NEW. Installed widgets will offer it within a few hours (or straight away with Check now)."
