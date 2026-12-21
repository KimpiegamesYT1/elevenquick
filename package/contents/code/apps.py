#!/usr/bin/env python3
"""List installed desktop applications as JSON: [{id, name, icon, exec, comment}]."""
import glob
import json
import os
import re
import shutil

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
    # Field codes (%U, %f, ...) go, "%%" is a literal percent sign.
    cmd = re.sub(r"%(.)", lambda m: "%" if m[1] == "%" else "", cmd)
    return re.sub(r"\s+", " ", cmd).strip()


def locales():
    """Name[...] suffixes to try, best first: nl_NL, nl."""
    env = os.environ
    lang = env.get("LC_ALL") or env.get("LC_MESSAGES") or env.get("LANG") or ""
    out = []
    # LANGUAGE is a priority list, but doesn't count in the C locale.
    wanted = [] if lang.split(".")[0] in ("", "C", "POSIX") else (env.get("LANGUAGE") or "").split(":") + [lang]
    for code in wanted:
        code = re.sub(r"[.].*?(?=@|$)", "", code)
        base = code.split("@")[0]
        for c in (code, base, base.split("_")[0]):
            if c and c not in out:
                out.append(c)
    return out


LOCALES = locales()


def translated(entry, key):
    for loc in LOCALES:
        # Plain keys are English: stop there rather than at a later language.
        if loc in ("en", "en_US"):
            break
        if entry.get("%s[%s]" % (key, loc)):
            return entry["%s[%s]" % (key, loc)]
    return entry.get(key, "")


# How to run a command-line program (Terminal=true) in a window.
TERMINAL = next((t + a for t, a in (("konsole", " -e "), ("kitty", " "), ("alacritty", " -e "),
                                    ("foot", " "), ("xterm", " -e ")) if shutil.which(t)), None)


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
        cmd = clean_exec(e["Exec"])
        if e.get("Terminal", "").lower() == "true":
            if not TERMINAL:
                continue
            cmd = TERMINAL + cmd
        apps.append({
            "id": did,
            "name": translated(e, "Name"),
            "icon": e.get("Icon", "") or "application-x-executable",
            "exec": cmd,
            "comment": translated(e, "Comment") or translated(e, "GenericName"),
        })

apps.sort(key=lambda a: a["name"].lower())
print(json.dumps(apps))
