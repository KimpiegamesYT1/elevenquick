#!/bin/sh
# Eleven Quick Settings - updater.
#   update.sh check    -> current=X / latest=Y / url=... / notes=...
#   update.sh install  -> downloads the latest .plasmoid and installs it, prints ok / error=...
#   update.sh restart  -> restarts plasmashell so the new version loads
REPO=flesheatingbug/elevenquick
ID=com.github.flesheatingbug.elevenquick
DIR=$(cd "$(dirname "$0")/../.." && pwd)

current() {
    sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' "$DIR/metadata.json" | head -n1
}

latest_json() {
    curl -fsL --max-time 15 -H "Accept: application/vnd.github+json" \
        "https://api.github.com/repos/$REPO/releases/latest"
}

case "$1" in
    check)
        echo "current=$(current)"
        j=$(latest_json) || { echo "error=Could not reach GitHub"; exit 0; }
        tag=$(printf '%s' "$j" | sed -n 's/.*"tag_name": *"v\{0,1\}\([^"]*\)".*/\1/p' | head -n1)
        url=$(printf '%s' "$j" | grep -o '"browser_download_url": *"[^"]*\.plasmoid"' | head -n1 | sed 's/.*"\(http[^"]*\)"/\1/')
        echo "latest=$tag"
        echo "url=$url"
        echo "page=https://github.com/$REPO/releases/latest" ;;
    install)
        j=$(latest_json) || { echo "error=Could not reach GitHub"; exit 0; }
        url=$(printf '%s' "$j" | grep -o '"browser_download_url": *"[^"]*\.plasmoid"' | head -n1 | sed 's/.*"\(http[^"]*\)"/\1/')
        [ -n "$url" ] || { echo "error=The latest release has no .plasmoid file"; exit 0; }
        tmp=$(mktemp -d)
        if ! curl -fsL --max-time 120 -o "$tmp/elevenquick.plasmoid" "$url"; then
            echo "error=Download failed"; rm -rf "$tmp"; exit 0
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
