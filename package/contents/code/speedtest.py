#!/usr/bin/env python3
"""Speed test against OVHcloud's public OpenSpeedTest endpoint.

One server for ping, download and upload; writes live progress to a file so
the widget can animate while it runs, then prints a single result line.
"""
import http.client
import os
import re
import socket
import statistics
import subprocess
import sys
import time

UA = "ElevenQuick/1.0"
SERVER_HOST = "proof.ovh.net"
DOWNLOAD_PATH = "/speedtest/downloading"
UPLOAD_PATH = "/speedtest/upload"
CHUNK_BYTES = 25_000_000
READ_BYTES = 262144
PHASE_SECONDS = 6.0
CONNECT_TIMEOUT = 4
PING_HOST = "1.1.1.1"


def progress(path, **kw):
    if not path:
        return
    try:
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="ascii") as f:
            f.write("\n".join("%s=%s" % (k, v) for k, v in kw.items()))
        os.replace(tmp, path)
    except OSError:
        pass


def stopped(path):
    return bool(path) and os.path.exists(path + ".stop")


def cleanup(path):
    for p in (path, path + ".tmp", path + ".stop"):
        if p:
            try:
                os.remove(p)
            except OSError:
                pass


def latency(path):
    vals = []
    p = None
    try:
        p = subprocess.Popen(["ping", "-c", "3", "-i", "0.2", "-W", "1", "-n", PING_HOST],
                             stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                             text=True, env=dict(os.environ, LC_ALL="C"))
        for line in p.stdout:
            if stopped(path):
                p.kill()
                p.wait()
                return -1
            m = re.search(r"time[=<]\s*([\d.,]+)\s*ms", line)
            if m:
                vals.append(float(m.group(1).replace(",", ".")))
                progress(path, phase="latency", speed=0,
                         progress=round(min(1.0, len(vals) / 3.0), 2),
                         ping="%.0f" % statistics.median(vals))
        p.wait(timeout=2)
    except Exception:
        if p is not None:
            try:
                p.kill()
                p.wait()
            except Exception:
                pass
    if vals:
        return statistics.median(vals)
    # Fallback if ping is missing: TCP handshake to the test server.
    vals = []
    for i in range(3):
        if stopped(path):
            return -1
        t0 = time.perf_counter()
        try:
            s = socket.create_connection((SERVER_HOST, 443), timeout=3)
            vals.append((time.perf_counter() - t0) * 1000.0)
            s.close()
        except OSError:
            break
    return statistics.median(vals) if vals else -1


def download(path, ping_txt):
    total = 0
    wall0 = time.perf_counter()
    transfer_start = None
    last = wall0
    got_ok = False
    progress(path, phase="download", speed=0, progress=0, ping=ping_txt)
    try:
        while time.perf_counter() - wall0 < PHASE_SECONDS and not stopped(path):
            conn = http.client.HTTPSConnection(SERVER_HOST, timeout=CONNECT_TIMEOUT)
            try:
                conn.request("GET", DOWNLOAD_PATH,
                             headers={"User-Agent": UA, "Cache-Control": "no-cache"})
                resp = conn.getresponse()
                if resp.status not in (200, 206):
                    break
                got_ok = True
                while True:
                    now = time.perf_counter()
                    if now - wall0 >= PHASE_SECONDS or stopped(path):
                        break
                    chunk = resp.read(READ_BYTES)
                    if not chunk:
                        break
                    if transfer_start is None:
                        transfer_start = time.perf_counter()
                    total += len(chunk)
                    now = time.perf_counter()
                    if now - last >= 0.12:
                        speed = total * 8.0 / max(now - transfer_start, 0.001) / 1e6
                        progress(path, phase="download", speed="%.1f" % speed,
                                 progress=round(min(1.0, (now - wall0) / PHASE_SECONDS), 3),
                                 ping=ping_txt)
                        last = now
            finally:
                conn.close()
    except Exception:
        pass
    if not got_ok or total == 0 or transfer_start is None:
        return -1
    elapsed = time.perf_counter() - transfer_start
    if elapsed <= 0:
        return -1
    return total * 8.0 / elapsed / 1e6


def upload(path, ping_txt, down_txt):
    payload = memoryview(os.urandom(256 * 1024))
    total = 0
    wall0 = time.perf_counter()
    transfer_start = None
    last = wall0
    got_ok = False
    progress(path, phase="upload", speed=0, progress=0,
             ping=ping_txt, down=down_txt)
    try:
        while time.perf_counter() - wall0 < PHASE_SECONDS and not stopped(path):
            conn = http.client.HTTPSConnection(SERVER_HOST, timeout=CONNECT_TIMEOUT)
            try:
                conn.putrequest("POST", UPLOAD_PATH)
                conn.putheader("User-Agent", UA)
                conn.putheader("Content-Type", "application/octet-stream")
                conn.putheader("Content-Length", str(CHUNK_BYTES))
                conn.endheaders()
                if transfer_start is None:
                    transfer_start = time.perf_counter()
                sent = 0
                while sent < CHUNK_BYTES:
                    now = time.perf_counter()
                    if now - wall0 >= PHASE_SECONDS or stopped(path):
                        break
                    n = min(len(payload), CHUNK_BYTES - sent)
                    conn.send(payload[:n])
                    sent += n
                    total += n
                    now = time.perf_counter()
                    if now - last >= 0.12:
                        speed = total * 8.0 / max(now - transfer_start, 0.001) / 1e6
                        progress(path, phase="upload", speed="%.1f" % speed,
                                 progress=round(min(1.0, (now - wall0) / PHASE_SECONDS), 3),
                                 ping=ping_txt, down=down_txt)
                        last = now
                if sent == CHUNK_BYTES:
                    resp = conn.getresponse()
                    resp.read()
                    if resp.status not in (200, 201, 204):
                        break
                    got_ok = True
                else:
                    got_ok = total > 0
                    break
            except Exception:
                break
            finally:
                conn.close()
    except Exception:
        pass
    if not got_ok or total == 0 or transfer_start is None:
        return -1
    elapsed = time.perf_counter() - transfer_start
    if elapsed <= 0:
        return -1
    return total * 8.0 / elapsed / 1e6


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else ""
    progress(path, phase="latency", speed=0, progress=0)
    ping = latency(path)
    if stopped(path):
        cleanup(path)
        return 0
    ping_txt = "%.0f" % ping if ping >= 0 else ""
    progress(path, phase="download", speed=0, progress=0, ping=ping_txt)
    down = download(path, ping_txt)
    if stopped(path):
        cleanup(path)
        return 0
    down_txt = "%.1f" % down if down >= 0 else ""
    progress(path, phase="upload", speed=0, progress=0, ping=ping_txt,
             down=down_txt)
    up = upload(path, ping_txt, down_txt)
    if stopped(path):
        cleanup(path)
        return 0
    if down < 0 and up < 0:
        cleanup(path)
        print("ok=0")
        return 1
    progress(path, phase="done", speed="%.1f" % max(down, 0), progress=1,
             ping=ping_txt, down=down_txt)
    cleanup(path)
    # One key=value per line: the widget parses this with parseKv().
    print("ok=1")
    print("ping=%.0f" % ping)
    print("down=%.1f" % down)
    print("up=%.1f" % up)
    return 0


if __name__ == "__main__":
    sys.exit(main())
