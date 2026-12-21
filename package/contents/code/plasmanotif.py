#!/usr/bin/env python3
"""Does Plasma itself show notifications here?

Prints "plasma=1" when the panel layout has Plasma's own Notifications applet
somewhere it gets loaded: directly in a panel or on the desktop, or inside a
standard System Tray that sits in a panel. Otherwise prints "plasma=0".
Optional argument: the number of connected screens; containments whose
lastScreen is beyond that aren't shown by Plasma, so they don't count.
ElevenQuick then knows whether to show notification popups itself.
"""
import configparser
import os
import re
import sys

NOTIF = "org.kde.plasma.notifications"
TRAYS = ("org.kde.plasma.systemtray", "org.kde.plasma.private.systemtray")


def main():
    path = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"),
                        "plasma-org.kde.plasma.desktop-appletsrc")
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    try:
        cp.read(path, encoding="utf-8")
    except (configparser.Error, OSError, UnicodeDecodeError):
        return      # unknown: print nothing, so no double popups

    try:
        screens = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    except ValueError:
        screens = 0
    plugin = {}        # containment id -> plugin
    on_screen = {}     # containment id -> shown on a connected screen
    applets = {}       # (containment id, applet id) -> plugin
    systray_ids = {}   # (containment id, applet id) -> SystrayContainmentId (older layout)
    nested = {}        # (containment id, applet id) -> plugins of the applets inside it
    for sec in cp.sections():
        m = re.fullmatch(r"Containments\]\[(\d+)", sec)
        if m:
            plugin[m.group(1)] = cp.get(sec, "plugin", fallback="")
            try:
                last = int(cp.get(sec, "lastScreen", fallback="0"))
            except ValueError:
                last = 0
            on_screen[m.group(1)] = screens <= 0 or 0 <= last < screens
            continue
        m = re.fullmatch(r"Containments\]\[(\d+)\]\[Applets\]\[(\d+)", sec)
        if m:
            applets[(m.group(1), m.group(2))] = cp.get(sec, "plugin", fallback="")
            continue
        # Plasma 6: a System Tray's own applets are nested under it.
        m = re.fullmatch(r"Containments\]\[(\d+)\]\[Applets\]\[(\d+)\]\[Applets\]\[(\d+)", sec)
        if m:
            nested.setdefault((m.group(1), m.group(2)), []).append(cp.get(sec, "plugin", fallback=""))
            continue
        m = re.fullmatch(r"Containments\]\[(\d+)\]\[Applets\]\[(\d+)\]\[Configuration", sec)
        if m and cp.has_option(sec, "SystrayContainmentId"):
            systray_ids[(m.group(1), m.group(2))] = cp.get(sec, "SystrayContainmentId")

    # Containments that Plasma actually shows: panels and desktops, plus the
    # inner containment of every System Tray widget placed in one of those.
    shown = {c for c, p in plugin.items() if p not in TRAYS and on_screen.get(c, True)}
    for (c, a), p in applets.items():
        if p in TRAYS and c in shown and (c, a) in systray_ids:
            shown.add(systray_ids[(c, a)])

    found = any(p == NOTIF and c in shown for (c, _), p in applets.items())
    found = found or any(NOTIF in kids and applets.get(key) in TRAYS and key[0] in shown
                         for key, kids in nested.items())
    print("plasma=1" if found else "plasma=0")


if __name__ == "__main__":
    main()
