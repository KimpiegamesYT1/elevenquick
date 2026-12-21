#!/bin/sh
# Eleven Quick Settings - updater.
#   update.sh check    -> current=X / latest=Y / url=... / page=...  (or error=...)
#   update.sh install  -> downloads the latest .plasmoid, checks it and installs it; prints ok / error=...
#   update.sh restart  -> restarts plasmashell so the new version loads
#   update.sh whatsnew -> once after an install: version=X and the release notes
#
# The latest build lives in the repo itself: releases/latest.json holds the
# version (and the file's SHA-256) and releases/elevenquick.plasmoid is the
# file. Plain raw downloads, no GitHub API, so no rate limit.
REPO=KimpiegamesYT1/elevenquick
DIR=$(cd "$(dirname "$0")/../.." && pwd)
RAW="https://raw.githubusercontent.com/$REPO/main/releases"
ASSET="$RAW/elevenquick.plasmoid"
PAGE="https://github.com/$REPO/commits/main"
# Left behind by install, picked up by the new version after the restart.
MARKER="${XDG_STATE_HOME:-$HOME/.local/state}/elevenquick-updated"

current() {
    sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' "$DIR/metadata.json" | head -n1
}

field() {   # field NAME < json
    sed -n "s/.*\"$1\": *\"\([^\"]*\)\".*/\1/p" | head -n1
}

# Prints the body of latest.json, or error=... and returns 1.
latest_json() {
    command -v curl >/dev/null 2>&1 || { echo "error=curl is needed to check for updates"; return 1; }
    res=$(curl -sL --max-time 15 -w '\n%{http_code}' "$RAW/latest.json?t=$(date +%s)")
    rc=$?
    if [ $rc -ne 0 ]; then
        echo "error=Could not reach GitHub (curl error $rc)"; return 1
    fi
    code=$(printf '%s' "$res" | tail -n1)
    body=$(printf '%s' "$res" | sed '$d')
    if [ "$code" != 200 ] || [ -z "$(printf '%s' "$body" | field version)" ]; then
        echo "error=GitHub answered HTTP $code - try again later"; return 1
    fi
    printf '%s\n' "$body"
}

case "$1" in
    check)
        echo "current=$(current)"
        body=$(latest_json) || { echo "$body"; exit 0; }
        echo "latest=$(printf '%s' "$body" | field version)"
        echo "url=$ASSET"
        echo "page=$PAGE" ;;
    install)
        body=$(latest_json) || { echo "$body"; exit 0; }
        want=$(printf '%s' "$body" | field sha256)
        [ -n "$want" ] || { echo "error=The release has no checksum, not installing it"; exit 0; }
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        code=$(curl -sL --max-time 120 -o "$tmp/elevenquick.plasmoid" -w '%{http_code}' "$ASSET?t=$(date +%s)")
        if [ "$code" != 200 ] || [ ! -s "$tmp/elevenquick.plasmoid" ]; then
            echo "error=Download failed (HTTP $code)"; exit 0
        fi
        got=$(sha256sum "$tmp/elevenquick.plasmoid" | cut -d' ' -f1)
        if [ "$got" != "$want" ]; then
            echo "error=The download did not match the release checksum. Try again in a few minutes."; exit 0
        fi
        if kpackagetool6 -t Plasma/Applet -u "$tmp/elevenquick.plasmoid" >/dev/null 2>&1 \
            || kpackagetool6 -t Plasma/Applet -i "$tmp/elevenquick.plasmoid" >/dev/null 2>&1; then
            rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/plasmashell/qmlcache"
            mkdir -p "$(dirname "$MARKER")" && : > "$MARKER"
            echo ok
        else
            echo "error=kpackagetool6 could not install the update"
        fi ;;
    whatsnew)
        # Removing it first means only one widget instance shows the notes.
        rm "$MARKER" 2>/dev/null || exit 0
        echo "version=$(current)"
        cat "$DIR/contents/notes.md" ;;
    restart)
        # Without systemd, or with Plasma started outside it, the service isn't
        # running: restarting that would do nothing, or start a second Plasma.
        setsid -f sh -c 'sleep 1
            if systemctl --user is-active -q plasma-plasmashell; then
                systemctl --user restart plasma-plasmashell
            else
                kquitapp6 plasmashell; sleep 1; kstart plasmashell
            fi' >/dev/null 2>&1 </dev/null ;;
esac
