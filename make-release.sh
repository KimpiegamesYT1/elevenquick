#!/bin/sh
# Bump the version and push; GitHub Actions builds and publishes the release.
# Usage: sh make-release.sh 1.4.0
set -e
cd "$(dirname "$0")"
NEW=$1
[ -n "$NEW" ] || { echo "Usage: sh make-release.sh <new version, e.g. 1.4.0>"; exit 1; }
sed -i "s/\"Version\": *\"[^\"]*\"/\"Version\": \"$NEW\"/" package/metadata.json
git add -A
git commit -m "Release v$NEW"
git push
echo "Pushed v$NEW. GitHub Actions will publish the release in about a minute."
