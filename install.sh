#!/bin/sh
# Install or update Eleven Quick Settings for the current user.
set -e
cd "$(dirname "$0")"
ID=com.github.flesheatingbug.elevenquick

if kpackagetool6 -t Plasma/Applet -s "$ID" >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Applet -u package
    echo "Updated. Restart Plasma to load the new version:"
    echo "  systemctl --user restart plasma-plasmashell"
else
    kpackagetool6 -t Plasma/Applet -i package
    echo "Installed. Right-click your panel > Add Widgets > search 'Eleven Quick Settings'."
fi
