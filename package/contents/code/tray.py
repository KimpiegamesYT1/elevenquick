#!/usr/bin/env python3
"""Eleven Quick Settings - system tray helper.

Talks to the StatusNotifierWatcher / StatusNotifierItems / dbusmenu over
D-Bus using `busctl --json`, so it needs nothing beyond systemd + python.

  tray.py list                         -> JSON list of tray items
  tray.py menu SERVICE MENUPATH        -> JSON menu tree
  tray.py event SERVICE MENUPATH ID    -> click a menu entry
  tray.py activate SERVICE PATH X Y    -> prints ok / fail
  tray.py secondary SERVICE PATH X Y
  tray.py context SERVICE PATH X Y
  tray.py scroll SERVICE PATH DELTA vertical|horizontal
  tray.py host                         -> make sure a tray host is registered
"""
import glob
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
import zlib

W_SVC = "org.kde.StatusNotifierWatcher"
W_PATH = "/StatusNotifierWatcher"
SNI = "org.kde.StatusNotifierItem"
MENU = "com.canonical.dbusmenu"
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"),
                     "elevenquick", "tray")
NAMES_CACHE = os.path.join(CACHE, "names.json")


def bus(*args, as_json=True, timeout=1):
    cmd = ["busctl", "--user", "--timeout=%d" % timeout]
    if as_json:
        cmd.append("--json=short")
    cmd += [str(a) for a in args]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout + 1)
    except Exception:
        return None
    if r.returncode != 0:
        return None
    if not as_json:
        return r.stdout
    try:
        return json.loads(r.stdout)
    except Exception:
        return None


def unwrap(x):
    if isinstance(x, dict) and "type" in x and "data" in x:
        return x["data"]
    return x


# ------------------------------------------------------------------ icons
def write_png(w, h, rgba):
    raw = b"".join(b"\x00" + rgba[y * w * 4:(y + 1) * w * 4] for y in range(h))

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw))
            + chunk(b"IEND", b""))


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
    path = os.path.join(CACHE, hashlib.sha1(b).hexdigest()[:20] + ".png")
    if not os.path.exists(path):
        rgba = bytearray(len(b))           # ARGB (network order) -> RGBA
        rgba[0::4] = b[1::4]
        rgba[1::4] = b[2::4]
        rgba[2::4] = b[3::4]
        rgba[3::4] = b[0::4]
        os.makedirs(CACHE, exist_ok=True)
        tmp = path + ".tmp"
        with open(tmp, "wb") as f:
            f.write(write_png(w, h, bytes(rgba)))
        os.replace(tmp, path)
    return "file://" + path


def _size_key(p):
    nums = [int(n) for n in re.findall(r"(\d+)x\d+", p)] or [0]
    return (p.endswith((".svg", ".svgz")), max(nums))


def in_theme_path(name, tp):
    if not tp or not os.path.isdir(tp):
        return ""
    hits = [h for h in glob.glob(os.path.join(glob.escape(tp), "**", name + ".*"), recursive=True)
            if h.endswith((".png", ".svg", ".svgz", ".xpm"))]
    if not hits:
        return ""
    hits.sort(key=_size_key)
    return "file://" + hits[-1]


_names = None


def in_system_theme(name):
    """Is `name` an icon the desktop icon themes can find?"""
    global _names
    if _names is None:
        try:
            with open(NAMES_CACHE) as f:
                _names = json.load(f)
        except Exception:
            _names = {}
    if name in _names:
        return _names[name]
    dirs = ["/usr/share/icons", os.path.expanduser("~/.local/share/icons"), "/usr/share/pixmaps",
            "/var/lib/flatpak/exports/share/icons", os.path.expanduser("~/.local/share/flatpak/exports/share/icons")]
    found = False
    for d in dirs:
        if glob.glob(os.path.join(d, name + ".*")) or glob.glob(os.path.join(d, "*", "*", "*", name + ".*")) \
                or glob.glob(os.path.join(d, "*", "*", "*", "*", name + ".*")):
            found = True
            break
    _names[name] = found
    try:
        os.makedirs(CACHE, exist_ok=True)
        with open(NAMES_CACHE, "w") as f:
            json.dump(_names, f)
    except Exception:
        pass
    return found


def resolve_icon(name, pixmaps, tp):
    if name:
        if name.startswith("/") and os.path.exists(name):
            return "file://" + name
        f = in_theme_path(name, tp)
        if f:
            return f
        if not pixmaps or in_system_theme(name):
            return name
    return pixmap_file(pixmaps)


# ------------------------------------------------------------------- list
def split_entry(e):
    i = e.find("/")
    if i <= 0:
        return e, "/StatusNotifierItem"
    return e[:i], e[i:]


def cmd_list():
    r = bus("get-property", W_SVC, W_PATH, W_SVC, "RegisteredStatusNotifierItems")
    entries = unwrap(r) if r else []
    out = []
    for e in entries or []:
        svc, path = split_entry(e)
        g = bus("call", svc, path, "org.freedesktop.DBus.Properties", "GetAll", "s", SNI)
        if not g:
            continue
        try:
            props = {k: unwrap(v) for k, v in unwrap(g)[0].items()}
        except Exception:
            continue
        tp = props.get("IconThemePath", "") or ""
        tip = props.get("ToolTip") or ["", [], "", ""]
        try:
            tip_title, tip_text = tip[2], tip[3]
        except Exception:
            tip_title, tip_text = "", ""
        menu = props.get("Menu", "") or ""
        if menu == "/":
            menu = ""
        out.append({
            "key": svc + path,
            "service": svc,
            "path": path,
            "id": props.get("Id", "") or "",
            "title": props.get("Title", "") or "",
            "category": props.get("Category", "") or "",
            "status": props.get("Status", "Active") or "Active",
            "icon": resolve_icon(props.get("IconName", ""), props.get("IconPixmap"), tp) or "application-x-executable",
            "attention": resolve_icon(props.get("AttentionIconName", ""), props.get("AttentionIconPixmap"), tp),
            "tip": tip_title,
            "sub": re.sub(r"<[^>]+>", "", tip_text or ""),
            "isMenu": bool(props.get("ItemIsMenu", False)),
            "menu": menu,
        })
    print(json.dumps(out))


# ------------------------------------------------------------------- menu
def clean_label(s):
    return s.replace("__", "\0").replace("_", "").replace("\0", "_")


def conv(node):
    try:
        nid, props, kids = node[0], node[1], node[2]
    except Exception:
        return None
    p = {k: unwrap(v) for k, v in (props or {}).items()}
    if not p.get("visible", True):
        return None
    return {
        "id": nid,
        "type": p.get("type", "standard"),
        "label": clean_label(p.get("label", "")),
        "enabled": bool(p.get("enabled", True)),
        "icon": p.get("icon-name", "") or "",
        "toggle": p.get("toggle-type", "") or "",
        "checked": p.get("toggle-state", 0) == 1,
        "children": conv_children(kids),
    }


def conv_children(kids):
    out = []
    for k in kids or []:
        n = conv(unwrap(k))
        if n:
            out.append(n)
    return out


def submenu_ids(nodes, acc):
    for n in nodes:
        if n["children"]:
            acc.append(n["id"])
            submenu_ids(n["children"], acc)
    return acc


def get_layout(svc, mpath):
    r = bus("call", "--", svc, mpath, MENU, "GetLayout", "iias", 0, -1, 0)
    if not r:
        return []
    try:
        return conv_children(unwrap(r)[1][2])
    except Exception:
        return []


def cmd_menu(svc, mpath):
    bus("call", "--", svc, mpath, MENU, "AboutToShow", "i", 0, as_json=False)
    tree = get_layout(svc, mpath)
    subs = submenu_ids(tree, [])
    if subs:
        for i in subs:
            bus("call", "--", svc, mpath, MENU, "AboutToShow", "i", i, as_json=False)
        tree = get_layout(svc, mpath) or tree
    print(json.dumps(tree))


def cmd_event(svc, mpath, nid):
    bus("call", "--", svc, mpath, MENU, "Event", "isvu", nid, "clicked", "i", 0, 0, as_json=False)


def call_sni(svc, path, method, sig, *args):
    return bus("call", "--", svc, path, SNI, method, sig, *args, as_json=False) is not None


def cmd_host():
    r = bus("get-property", W_SVC, W_PATH, W_SVC, "IsStatusNotifierHostRegistered")
    if r is not None and unwrap(r) is True:
        return
    bus("call", W_SVC, W_PATH, W_SVC, "RegisterStatusNotifierHost", "s", "org.kde.plasmashell", as_json=False)


def main(a):
    if not a:
        return
    c = a[0]
    if c == "list":
        cmd_list()
    elif c == "menu" and len(a) >= 3:
        cmd_menu(a[1], a[2])
    elif c == "event" and len(a) >= 4:
        cmd_event(a[1], a[2], a[3])
    elif c == "activate" and len(a) >= 5:
        print("ok" if call_sni(a[1], a[2], "Activate", "ii", a[3], a[4]) else "fail")
    elif c == "secondary" and len(a) >= 5:
        call_sni(a[1], a[2], "SecondaryActivate", "ii", a[3], a[4])
    elif c == "context" and len(a) >= 5:
        call_sni(a[1], a[2], "ContextMenu", "ii", a[3], a[4])
    elif c == "scroll" and len(a) >= 5:
        call_sni(a[1], a[2], "Scroll", "is", a[3], a[4])
    elif c == "host":
        cmd_host()


if __name__ == "__main__":
    main(sys.argv[1:])
