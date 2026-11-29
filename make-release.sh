#!/bin/sh
# Build elevenquick.plasmoid and publish it as a GitHub release (needs the gh CLI).
# Usage: sh make-release.sh            (uses the version in package/metadata.json)
set -e
cd "$(dirname "$0")"
VER=$(sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' package/metadata.json | head -n1)
[ -n "$VER" ] || { echo "No version in package/metadata.json"; exit 1; }

rm -f elevenquick.plasmoid
(cd package && zip -qr ../elevenquick.plasmoid .)
echo "Built elevenquick.plasmoid ($VER)"

git add -A
git commit -m "Release v$VER" || true
git tag -a "v$VER" -m "v$VER" 2>/dev/null || echo "Tag v$VER already exists"
git push && git push origin "v$VER"

gh release create "v$VER" elevenquick.plasmoid --title "v$VER" --generate-notes
echo "Released v$VER. Installed widgets will offer the update within a few hours."
