#!/usr/bin/env python3
"""Eleven Quick Settings - tray icon resolver.

The widget talks to tray apps over D-Bus itself. This helper only runs when
an app's icon changes and the icon is not a plain theme icon: it finds icons
in an app's own IconThemePath, or turns the raw pixmap the app sends into a
PNG file (cached by content).

  tray.py icon SERVICE PATH       -> {"icon": "<name or file:// URL>"}
  tray.py attention SERVICE PATH  -> {"icon": "..."} for the attention icon

Some apps (Electron: Discord, Vesktop, Slack, ...) publish an empty D-Bus
introspection, which the in-process D-Bus module refuses to call. For those
items the widget falls back to these:

  tray.py meta SERVICE PATH       -> {"Id": .., "Title": .., ...}
  tray.py prop SERVICE PATH NAME  -> {"v": value}
  tray.py call SERVICE PATH IFACE MEMBER [SIGNATURE ARGS...]
                                  -> {"ok": bool, "data": [out args]}
"""
import glob
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import time
import zlib

SNI = "org.kde.StatusNotifierItem"
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"),
                     "elevenquick", "tray")
NAMES_CACHE = os.path.join(CACHE, "names.json")
MAX_CACHE_FILES = 300


def prop(svc, path, name, timeout=2):
    """Read one property with busctl. Returns the decoded value or None."""
    cmd = ["busctl", "--user", "--timeout=%d" % timeout, "--json=short",
           "get-property", svc, path, SNI, name]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout + 1)
    except Exception:
        return None
    if r.returncode != 0:
        return None
    try:
        v = json.loads(r.stdout)
    except Exception:
        return None
    return v.get("data") if isinstance(v, dict) else v


# ------------------------------------------------------------------- PNG
def write_png(w, h, rgba):
    raw = b"".join(b"\x00" + rgba[y * w * 4:(y + 1) * w * 4] for y in range(h))

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw))
            + chunk(b"IEND", b""))


def prune_cache():
    try:
        files = [os.path.join(CACHE, f) for f in os.listdir(CACHE) if f.endswith(".png")]
    except OSError:
        return
    if len(files) <= MAX_CACHE_FILES:
        return
    files.sort(key=lambda p: os.path.getmtime(p))
    for p in files[:len(files) - MAX_CACHE_FILES]:
        try:
            os.unlink(p)
        except OSError:
            pass


def pixmap_file(pixmaps, want=64):
    cands = []
    for p in pixmaps or []:
        try:
            w, h, data = int(p[0]), int(p[1]), p[2]
        except Exception:
            continue
        if w > 0 and h > 0 and len(data) >= w * h * 4:
            cands.append((w, h, data))
    if not cands:
        return ""
    big = [c for c in cands if c[0] >= want]
    w, h, data = min(big, key=lambda c: c[0]) if big else max(cands, key=lambda c: c[0])
    b = bytes(data[:w * h * 4])
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, hashlib.sha1(b).hexdigest()[:20] + ".png")
    if os.path.exists(path):
        os.utime(path)
    else:
        rgba = bytearray(len(b))           # ARGB (network byte order) -> RGBA
        rgba[0::4] = b[1::4]
        rgba[1::4] = b[2::4]
        rgba[2::4] = b[3::4]
        rgba[3::4] = b[0::4]
        tmp = path + ".tmp%d" % os.getpid()
        with open(tmp, "wb") as f:
            f.write(write_png(w, h, bytes(rgba)))
        os.replace(tmp, path)
        prune_cache()
    return "file://" + path


# ----------------------------------------------------------------- names
def _size_key(p):
    nums = [int(n) for n in re.findall(r"(\d+)x\d+", p)] or [0]
    return (p.endswith((".svg", ".svgz")), max(nums))


def in_theme_path(name, tp):
    if not tp or not os.path.isdir(tp):
        return ""
    hits = [h for h in glob.glob(os.path.join(glob.escape(tp), "**", glob.escape(name) + ".*"), recursive=True)
            if h.endswith((".png", ".svg", ".svgz", ".xpm"))]
    if not hits:
        return ""
    hits.sort(key=_size_key)
    return "file://" + hits[-1]


_names = None


def in_system_theme(name):
    """Can the desktop icon themes find `name`? Cached, the scan is slow."""
    global _names
    if _names is None:
        try:
            with open(NAMES_CACHE) as f:
                _names = json.load(f)
        except Exception:
            _names = {}
    # True, or the time of a failed search: the icon may get installed later.
    known = _names.get(name)
    if known is True:
        return True
    if known and time.time() - known < 86400:
        return False
    home = os.path.expanduser("~")
    dirs = [os.path.join(home, ".local/share/icons"), os.path.join(home, ".icons"),
            "/usr/share/pixmaps", "/var/lib/flatpak/exports/share/icons",
            os.path.join(home, ".local/share/flatpak/exports/share/icons")]
    data_dirs = (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    dirs += [os.path.join(d, "icons") for d in data_dirs if d]
    n = glob.escape(name)
    found = False
    for d in dirs:
        if not os.path.isdir(d):
            continue
        if (glob.glob(os.path.join(d, n + ".*")) or glob.glob(os.path.join(d, "*", "*", "*", n + ".*"))
                or glob.glob(os.path.join(d, "*", "*", "*", "*", n + ".*"))):
            found = True
            break
    _names[name] = found or time.time()
    try:
        os.makedirs(CACHE, exist_ok=True)
        tmp = NAMES_CACHE + ".tmp%d" % os.getpid()
        with open(tmp, "w") as f:
            json.dump(_names, f)
        os.replace(tmp, NAMES_CACHE)
    except Exception:
        pass
    return found


def resolve(svc, path, name_prop, pixmap_prop):
    name = prop(svc, path, name_prop) or ""
    if name:
        if name.startswith("/") and os.path.exists(name):
            return "file://" + name
        f = in_theme_path(name, prop(svc, path, "IconThemePath") or "")
        if f:
            return f
        if in_system_theme(name):
            return name
    # No usable name: fall back to the pixmap the app sends (only read now,
    # because it can be large).
    return pixmap_file(prop(svc, path, pixmap_prop)) or name


def strip(v):
    """busctl JSON wraps variants as {"type": .., "data": ..}; unwrap them."""
    if isinstance(v, dict):
        if set(v) == {"type", "data"} and isinstance(v["type"], str):
            return strip(v["data"])
        return {k: strip(x) for k, x in v.items()}
    if isinstance(v, list):
        return [strip(x) for x in v]
    return v


META = ["Id", "Title", "Status", "Category", "ItemIsMenu", "Menu"]


def call(svc, path, iface, member, rest):
    cmd = ["busctl", "--user", "--timeout=3", "--json=short", "call", "--", svc, path, iface, member] + rest
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
    except Exception:
        return {"ok": False, "data": []}
    data = []
    if r.returncode == 0 and r.stdout.strip():
        try:
            data = strip(json.loads(r.stdout).get("data", []))
        except Exception:
            data = []
    return {"ok": r.returncode == 0, "data": data}


def main(a):
    if len(a) < 3:
        return
    c, svc, path = a[0], a[1], a[2]
    if c == "meta":
        print(json.dumps({n: strip(prop(svc, path, n)) for n in META}))
    elif c == "prop" and len(a) > 3:
        print(json.dumps({"v": strip(prop(svc, path, a[3]))}))
    elif c == "call" and len(a) > 4:
        print(json.dumps(call(svc, path, a[3], a[4], a[5:])))
    elif c == "icon":
        print(json.dumps({"icon": resolve(svc, path, "IconName", "IconPixmap")}))
    elif c == "attention":
        print(json.dumps({"icon": resolve(svc, path, "AttentionIconName", "AttentionIconPixmap")}))


if __name__ == "__main__":
    main(sys.argv[1:])
