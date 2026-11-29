#!/usr/bin/env python3
"""List installed desktop applications as JSON: [{id, name, icon, exec, comment}]."""
import glob
import json
import os
import re

home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
dirs = [home, os.path.join(home, "flatpak/exports/share"), "/var/lib/flatpak/exports/share"]
dirs += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")


def parse(path):
    entry, in_main = {}, False
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                line = line.strip()
                if line.startswith("["):
                    in_main = line == "[Desktop Entry]"
                    continue
                if in_main and "=" in line and not line.startswith("#"):
                    k, v = line.split("=", 1)
                    entry.setdefault(k.strip(), v.strip())
    except Exception:
        return None
    return entry


def clean_exec(cmd):
    cmd = re.sub(r"%[a-zA-Z]", "", cmd).replace("%%", "%")
    return re.sub(r"\s+", " ", cmd).strip()


apps, seen = [], set()
for d in dirs:
    base = os.path.join(d, "applications")
    if not os.path.isdir(base):
        continue
    for path in glob.glob(os.path.join(base, "**", "*.desktop"), recursive=True):
        did = os.path.relpath(path, base).replace("/", "-")
        if did in seen:
            continue
        seen.add(did)
        e = parse(path)
        if not e or e.get("Type", "Application") != "Application":
            continue
        if e.get("NoDisplay", "").lower() == "true" or e.get("Hidden", "").lower() == "true":
            continue
        only = [x for x in e.get("OnlyShowIn", "").split(";") if x]
        if only and "KDE" not in only:
            continue
        if "KDE" in e.get("NotShowIn", "").split(";"):
            continue
        if not e.get("Exec") or not e.get("Name"):
            continue
        apps.append({
            "id": did,
            "name": e["Name"],
            "icon": e.get("Icon", "") or "application-x-executable",
            "exec": clean_exec(e["Exec"]),
            "comment": e.get("Comment", "") or e.get("GenericName", ""),
        })

apps.sort(key=lambda a: a["name"].lower())
print(json.dumps(apps))
