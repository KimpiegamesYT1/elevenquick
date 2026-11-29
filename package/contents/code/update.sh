#!/bin/sh
# Eleven Quick Settings - updater.
#   update.sh check    -> current=X / latest=Y / url=... / page=...  (or error=...)
#   update.sh install  -> downloads the latest .plasmoid and installs it, prints ok / error=...
#   update.sh restart  -> restarts plasmashell so the new version loads
#
# The latest build lives in the repo itself: releases/latest.json holds the
# version and releases/elevenquick.plasmoid is the file. Plain raw downloads,
# no GitHub API, so no rate limit.
REPO=flesheatingbug/elevenquick
DIR=$(cd "$(dirname "$0")/../.." && pwd)
RAW="https://raw.githubusercontent.com/$REPO/main/releases"
ASSET="$RAW/elevenquick.plasmoid"
PAGE="https://github.com/$REPO/commits/main"

current() {
    sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' "$DIR/metadata.json" | head -n1
}

case "$1" in
    check)
        echo "current=$(current)"
        res=$(curl -sL --max-time 15 -w '\n%{http_code}' "$RAW/latest.json?t=$(date +%s)")
        rc=$?
        if [ $rc -ne 0 ]; then
            echo "error=Could not reach GitHub (curl error $rc)"; exit 0
        fi
        code=$(printf '%s' "$res" | tail -n1)
        body=$(printf '%s' "$res" | sed '$d')
        ver=$(printf '%s' "$body" | sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' | head -n1)
        if [ "$code" != 200 ] || [ -z "$ver" ]; then
            echo "error=GitHub answered HTTP $code - try again later"; exit 0
        fi
        echo "latest=$ver"
        echo "url=$ASSET"
        echo "page=$PAGE" ;;
    install)
        tmp=$(mktemp -d)
        code=$(curl -sL --max-time 120 -o "$tmp/elevenquick.plasmoid" -w '%{http_code}' "$ASSET?t=$(date +%s)")
        if [ "$code" != 200 ] || [ ! -s "$tmp/elevenquick.plasmoid" ]; then
            echo "error=Download failed (HTTP $code)"; rm -rf "$tmp"; exit 0
        fi
        if kpackagetool6 -t Plasma/Applet -u "$tmp/elevenquick.plasmoid" >/dev/null 2>&1 \
            || kpackagetool6 -t Plasma/Applet -i "$tmp/elevenquick.plasmoid" >/dev/null 2>&1; then
            rm -rf "$HOME/.cache/plasmashell/qmlcache"
            echo ok
        else
            echo "error=kpackagetool6 could not install the update"
        fi
        rm -rf "$tmp" ;;
    restart)
        setsid -f sh -c 'sleep 1; systemctl --user restart plasma-plasmashell' >/dev/null 2>&1 </dev/null ;;
esac
