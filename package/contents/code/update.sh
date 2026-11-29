#!/bin/sh
# Eleven Quick Settings - updater.
#   update.sh check    -> current=X / latest=Y / url=... / page=...  (or error=...)
#   update.sh install  -> downloads the latest .plasmoid and installs it, prints ok / error=...
#   update.sh restart  -> restarts plasmashell so the new version loads
#
# Uses github.com's "latest release" redirect and download links rather than the
# REST API, so it isn't subject to the API's 60-requests-per-hour limit.
REPO=flesheatingbug/elevenquick
DIR=$(cd "$(dirname "$0")/../.." && pwd)
LATEST="https://github.com/$REPO/releases/latest"
ASSET="$LATEST/download/elevenquick.plasmoid"

current() {
    sed -n 's/.*"Version": *"\([^"]*\)".*/\1/p' "$DIR/metadata.json" | head -n1
}

case "$1" in
    check)
        echo "current=$(current)"
        # /releases/latest redirects to /releases/tag/vX.Y.Z (or to /releases if there are none).
        res=$(curl -sL -o /dev/null --max-time 15 -w '%{http_code} %{url_effective}' "$LATEST")
        rc=$?
        code=${res%% *}
        eff=${res#* }
        if [ $rc -ne 0 ]; then
            echo "error=Could not reach GitHub (curl error $rc)"; exit 0
        fi
        case "$eff" in
            */releases/tag/*)
                tag=${eff##*/releases/tag/}
                echo "latest=${tag#v}"
                echo "url=$ASSET"
                echo "page=$eff" ;;
            *)
                if [ "$code" = 200 ] || [ "$code" = 404 ]; then
                    echo "error=No release has been published on GitHub yet"
                else
                    echo "error=GitHub answered HTTP $code - try again later"
                fi ;;
        esac ;;
    install)
        tmp=$(mktemp -d)
        code=$(curl -sL --max-time 120 -o "$tmp/elevenquick.plasmoid" -w '%{http_code}' "$ASSET")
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
