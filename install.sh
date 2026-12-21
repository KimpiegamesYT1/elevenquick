#!/bin/sh
# Eleven Quick Settings - automatic installer.
#
#   curl -fsSL https://raw.githubusercontent.com/KimpiegamesYT1/elevenquick/main/install.sh | sh
#
# Downloads the latest release, checks its SHA-256, installs (or updates) it
# for the current user and puts it on your panel. Run from a git checkout
# (sh install.sh) it installs the local package/ folder instead.
#
# Options:  --no-panel    don't add the widget to a panel
#           --no-restart  don't restart Plasma after an update
#           --uninstall   remove the widget again
set -e

REPO=KimpiegamesYT1/elevenquick
ID=com.github.flesheatingbug.elevenquick
RAW="https://raw.githubusercontent.com/$REPO/main/releases"

PANEL=1
RESTART=1
UNINSTALL=0
for a in "$@"; do
    case "$a" in
        --no-panel) PANEL=0 ;;
        --no-restart) RESTART=0 ;;
        --uninstall) UNINSTALL=1 ;;
        *) echo "Unknown option: $a" >&2; exit 1 ;;
    esac
done

say()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m✓\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
has()  { command -v "$1" >/dev/null 2>&1; }

has kpackagetool6 || die "kpackagetool6 not found. Eleven Quick Settings needs KDE Plasma 6."

installed() { kpackagetool6 -t Plasma/Applet -s "$ID" >/dev/null 2>&1; }

# Run a Plasma desktop script (used to put the widget on a panel).
plasma_eval() {
    for q in qdbus6 qdbus-qt6 qdbus; do
        if has "$q"; then
            "$q" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1" 2>/dev/null && return 0
        fi
    done
    if has gdbus; then
        gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
            --method org.kde.PlasmaShell.evaluateScript "$1" >/dev/null 2>&1 && return 0
    fi
    return 1
}

restart_plasma() {
    if has systemctl && systemctl --user is-active -q plasma-plasmashell 2>/dev/null; then
        setsid -f sh -c 'sleep 1; systemctl --user restart plasma-plasmashell' >/dev/null 2>&1 </dev/null
    elif has kquitapp6 && has kstart; then
        setsid -f sh -c 'kquitapp6 plasmashell; sleep 1; kstart plasmashell' >/dev/null 2>&1 </dev/null
    else
        return 1
    fi
}

# ---------------------------------------------------------------- uninstall
if [ "$UNINSTALL" = 1 ]; then
    installed || die "Eleven Quick Settings is not installed."
    plasma_eval "panels().forEach(function (p) { p.widgets('$ID').forEach(function (w) { w.remove(); }); });" || true
    kpackagetool6 -t Plasma/Applet -r "$ID" >/dev/null
    rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/plasmashell/qmlcache"
    ok "Removed."
    exit 0
fi

# ------------------------------------------------------------------- source
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Started as "sh install.sh" inside a checkout? Then use that checkout.
here=""
case "$0" in
    *install.sh) here=$(cd "$(dirname "$0")" && pwd) ;;
esac

if [ -n "$here" ] && [ -f "$here/package/metadata.json" ]; then
    SRC="$here/package"
    say "Installing from $SRC"
else
    has curl || die "curl is needed to download the widget."
    say "Downloading the latest release..."
    curl -fsSL "$RAW/latest.json?t=$(date +%s)" -o "$tmp/latest.json" \
        || die "Could not reach GitHub. Check your internet connection."
    curl -fsSL "$RAW/elevenquick.plasmoid?t=$(date +%s)" -o "$tmp/elevenquick.plasmoid" \
        || die "Download failed."
    want=$(sed -n 's/.*"sha256": *"\([^"]*\)".*/\1/p' "$tmp/latest.json" | head -n1)
    ver=$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$tmp/latest.json" | head -n1)
    [ -n "$want" ] || die "The release has no checksum. Not installing it."
    got=$(sha256sum "$tmp/elevenquick.plasmoid" | cut -d' ' -f1)
    [ "$got" = "$want" ] || die "The download does not match its checksum. Try again in a few minutes."
    ok "Downloaded v$ver, checksum OK"
    SRC="$tmp/elevenquick.plasmoid"
fi

# ------------------------------------------------------------------ install
if installed; then
    kpackagetool6 -t Plasma/Applet -u "$SRC" >/dev/null
    UPDATED=1
    ok "Updated Eleven Quick Settings"
else
    kpackagetool6 -t Plasma/Applet -i "$SRC" >/dev/null
    UPDATED=0
    ok "Installed Eleven Quick Settings"
fi
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/plasmashell/qmlcache"

# -------------------------------------------------------------------- panel
if [ "$PANEL" = 1 ]; then
    script="var id = '$ID', found = false, ps = panels();
for (var i = 0; i < ps.length; i++) if (ps[i].widgets(id).length > 0) found = true;
if (!found && ps.length > 0) {
    var best = ps[0];
    for (var i = 0; i < ps.length; i++) if (ps[i].location === 'bottom') { best = ps[i]; break; }
    best.addWidget(id);
}"
    if plasma_eval "$script"; then
        ok "On your panel (it sits at the end; drag it where you like in Edit Mode)"
    else
        say "Could not reach Plasma to add it to a panel."
        say "Right-click your panel > Add Widgets > search 'Eleven Quick Settings'."
    fi
fi

# ------------------------------------------------------------------ restart
# A fresh install loads right away; an update needs Plasma to restart.
if [ "$UPDATED" = 1 ]; then
    if [ "$RESTART" = 1 ] && restart_plasma; then
        ok "Restarting Plasma to load the new version..."
    else
        say "Restart Plasma to load the new version:  systemctl --user restart plasma-plasmashell"
    fi
fi

cat <<'EOF'

  Tip: this widget includes its own system tray. If you keep Plasma's System
  Tray as well, app icons show up twice; hide its app entries in
  System Tray settings > Entries, or remove it.

EOF
