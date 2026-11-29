#!/usr/bin/env python3
"""Eleven Quick Settings - Wi-Fi / Bluetooth helper (nmcli + bluetoothctl).

  net.py wifi-list [rescan]          -> JSON [{ssid, signal, secure, active, known}]
  net.py wifi-connect SSID [PW_B64]  -> ok | needpw | error=...
  net.py wifi-disconnect             -> ok | error=...
  net.py wifi-forget SSID            -> ok | error=...
  net.py bt-list                     -> JSON [{mac, name, icon, connected, battery}]
  net.py bt-connect MAC | bt-disconnect MAC -> ok | error=...
"""
import base64
import json
import os
import re
import subprocess
import sys
import tempfile


def run(cmd, timeout=20):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return r.returncode, r.stdout, r.stderr
    except Exception as e:
        return 1, "", str(e)


def split_terse(line):
    """Split an `nmcli -t -e yes` line on unescaped colons."""
    out, cur, esc = [], "", False
    for ch in line:
        if esc:
            cur += ch
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == ":":
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return out


def saved_wifi():
    rc, out, _ = run(["nmcli", "-t", "-e", "yes", "-f", "NAME,TYPE", "connection", "show"])
    names = set()
    for line in out.splitlines():
        f = split_terse(line)
        if len(f) >= 2 and f[1] == "802-11-wireless":
            names.add(f[0])
    return names


def wifi_list(rescan):
    # Never wait for a scan: list what NetworkManager already knows (instant),
    # and if asked, kick off a background scan whose results show up next time.
    if rescan:
        run(["nmcli", "device", "wifi", "rescan"], timeout=5)
    rc, out, _ = run(["nmcli", "-t", "-e", "yes", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
                      "device", "wifi", "list", "--rescan", "no"], timeout=10)
    known = saved_wifi()
    nets = {}
    for line in out.splitlines():
        f = split_terse(line)
        if len(f) < 4 or not f[1]:
            continue
        ssid = f[1]
        n = {
            "ssid": ssid,
            "signal": int(f[2] or 0),
            "secure": f[3] not in ("", "--"),
            "active": f[0] == "*",
            "known": ssid in known,
        }
        old = nets.get(ssid)
        if not old or n["active"] or (not old["active"] and n["signal"] > old["signal"]):
            nets[ssid] = n
    lst = sorted(nets.values(), key=lambda n: (not n["active"], not n["known"], -n["signal"]))
    print(json.dumps(lst))


def wifi_device():
    rc, out, _ = run(["nmcli", "-t", "-f", "DEVICE,TYPE", "device"])
    for line in out.splitlines():
        f = line.split(":")
        if len(f) >= 2 and f[1] == "wifi":
            return f[0]
    return ""


def needs_secrets(msg):
    m = msg.lower()
    return "secrets were required" in m or "no secrets" in m or "password" in m or "802-1x" in m


def wifi_connect(ssid, pw_b64=""):
    pw = base64.b64decode(pw_b64).decode() if pw_b64 else ""
    known = saved_wifi()

    if ssid in known and not pw:
        rc, out, err = run(["nmcli", "connection", "up", "id", ssid], timeout=45)
        if rc == 0:
            print("ok"); return
        msg = (err or out).strip()
        print("needpw" if needs_secrets(msg) else "error=" + (msg.splitlines()[-1] if msg else "Could not connect"))
        return

    if not pw:
        # Open network, or let NetworkManager tell us a password is needed.
        rc, out, err = run(["nmcli", "device", "wifi", "connect", ssid], timeout=45)
        if rc == 0:
            print("ok"); return
        msg = (err or out).strip()
        print("needpw" if needs_secrets(msg) else "error=" + (msg.splitlines()[-1] if msg else "Could not connect"))
        return

    # Secured network with a password: create/refresh a profile, then activate it
    # with the secret passed through a private file (not on the command line).
    if ssid not in known:
        rc, out, err = run(["nmcli", "connection", "add", "type", "wifi", "con-name", ssid,
                            "ssid", ssid, "wifi-sec.key-mgmt", "wpa-psk"])
        if rc != 0:
            print("error=" + ((err or out).strip().splitlines() or ["Could not create the connection"])[-1]); return
    fd, path = tempfile.mkstemp(prefix="eqs-")
    try:
        with os.fdopen(fd, "w") as f:
            f.write("802-11-wireless-security.psk:" + pw.replace("\\", "\\\\") + "\n")
        os.chmod(path, 0o600)
        rc, out, err = run(["nmcli", "connection", "up", "id", ssid, "passwd-file", path], timeout=45)
    finally:
        try:
            os.unlink(path)
        except OSError:
            pass
    if rc == 0:
        # Keep the password so the network reconnects by itself next time.
        run(["nmcli", "connection", "modify", "id", ssid, "wifi-sec.psk-flags", "0"])
        print("ok")
    else:
        if ssid not in known:
            run(["nmcli", "connection", "delete", "id", ssid])
        msg = (err or out).strip()
        print("error=" + ("Wrong password?" if needs_secrets(msg) or "timeout" in msg.lower()
                          else (msg.splitlines()[-1] if msg else "Could not connect")))


def wifi_disconnect():
    dev = wifi_device()
    if not dev:
        print("error=No Wi-Fi device"); return
    rc, out, err = run(["nmcli", "device", "disconnect", dev])
    print("ok" if rc == 0 else "error=" + (err or out).strip())


def wifi_forget(ssid):
    rc, out, err = run(["nmcli", "connection", "delete", "id", ssid])
    print("ok" if rc == 0 else "error=" + (err or out).strip())


def bt_list():
    rc, out, _ = run(["bluetoothctl", "devices"], timeout=5)
    devs = []
    for line in out.splitlines():
        m = re.match(r"Device ([0-9A-F:]{17}) (.*)", line.strip())
        if not m:
            continue
        mac, name = m.group(1), m.group(2)
        rc, info, _ = run(["bluetoothctl", "info", mac], timeout=5)

        def field(k):
            mm = re.search(r"^\s*" + re.escape(k) + r":\s*(.*)$", info, re.M)
            return mm.group(1).strip() if mm else ""

        if field("Paired") != "yes" and field("Bonded") != "yes":
            continue
        bat = re.search(r"Battery Percentage:.*\((\d+)\)", info)
        devs.append({
            "mac": mac,
            "name": field("Alias") or name,
            "icon": field("Icon") or "preferences-system-bluetooth",
            "connected": field("Connected") == "yes",
            "battery": int(bat.group(1)) if bat else -1,
        })
    devs.sort(key=lambda d: (not d["connected"], d["name"].lower()))
    print(json.dumps(devs))


def bt(action, mac):
    rc, out, err = run(["bluetoothctl", action, mac], timeout=20)
    text = out + err
    ok = rc == 0 and ("successful" in text.lower() or action == "disconnect")
    print("ok" if ok else "error=" + ("Could not %s" % action))


def main(a):
    if not a:
        return
    c = a[0]
    if c == "wifi-list":
        wifi_list(len(a) > 1 and a[1] == "rescan")
    elif c == "wifi-connect" and len(a) >= 2:
        wifi_connect(a[1], a[2] if len(a) > 2 else "")
    elif c == "wifi-disconnect":
        wifi_disconnect()
    elif c == "wifi-forget" and len(a) >= 2:
        wifi_forget(a[1])
    elif c == "bt-list":
        bt_list()
    elif c in ("bt-connect", "bt-disconnect") and len(a) >= 2:
        bt(c[3:], a[1])


if __name__ == "__main__":
    main(sys.argv[1:])
