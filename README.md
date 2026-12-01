<div align="center">

<img src="docs/art/banner.svg" alt="Eleven Quick Settings: a quick settings popup for KDE Plasma 6" width="100%">

**A modern quick settings panel and system tray for KDE Plasma 6**

![Plasma 6.2+](https://img.shields.io/badge/KDE%20Plasma-6.2%2B-1d99f3?logo=kde&logoColor=white)
![License](https://img.shields.io/badge/license-GPL--2.0--or--later-blue)
![Fork](https://img.shields.io/badge/fork%20of-flesheatingbug%2Felevenquick-555)

</div>

---

## 📦 Install

Paste this in a terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/KimpiegamesYT1/elevenquick/main/install.sh | sh
```

That's it. The installer:

1. downloads the latest release and checks its SHA-256,
2. installs it for your user (or updates it if it's already there),
3. puts it on your panel,
4. restarts Plasma when that's needed to load an update.

After that the widget keeps itself up to date: when a new version is out, a banner shows at the bottom of the popup. Click **Update**, then **Restart**.

<details>
<summary><b>Other ways to install and remove</b></summary>

**From a checkout**

```sh
git clone https://github.com/KimpiegamesYT1/elevenquick
cd elevenquick
sh install.sh
```

**Options**: add them after `sh`, e.g. `... | sh -s -- --no-panel`

| Option | What it does |
|---|---|
| `--no-panel` | Install only; don't add it to a panel |
| `--no-restart` | Don't restart Plasma after an update |
| `--uninstall` | Take it off your panels and remove it |

**Uninstall**

```sh
curl -fsSL https://raw.githubusercontent.com/KimpiegamesYT1/elevenquick/main/install.sh | sh -s -- --uninstall
```

</details>

> 💡 The widget has its own system tray. If you also keep Plasma's System Tray, app icons show up twice. Remove that one, or hide its app entries (System Tray settings → Entries).

**Requirements:** Plasma 6.2 or newer. Everything is read live through Plasma's own modules (NetworkManager, Bluetooth, audio, brightness, battery) and D-Bus, so there's nothing extra to install. `curl` is used for installing and updating, `python3` for tray icons that come as raw images, and `spectacle` for the screenshot tile. A tile whose feature your PC doesn't have hides itself.

## ✨ What it does

<img src="docs/art/features.svg" alt="Wi-Fi and VPN page, power and battery page, and the system tray" width="100%">

### ⚡ Quick settings
- Wi-Fi, Bluetooth, Airplane mode, Night light, Dark mode, Do not disturb, Microphone, Screenshot, Lock
- Tiles with more to show open a page; plain on/off tiles just switch. Right-click any tile for its System Settings page
- Brightness and volume sliders: drag, scroll, or use your keyboard keys and watch them glide

### 📶 Wi-Fi & VPN
- Pick a network and connect in the popup, password box included
- A scan bar shows while it looks for networks
- Your VPN and WireGuard profiles sit at the bottom: folded away until you need them, with the connected one always in view
- With only Wi-Fi in use, the Network and Wi-Fi tiles merge into one wide tile

### 🔋 Power & battery
- Battery level, charge state, time left and **live power draw in watts**
- Power saver / Balanced / Performance in a colour-coded switch (green, accent, orange) with a smooth sliding animation
- The tile lights up when you're not on Balanced, so you can see it at a glance

### 🧩 System tray
- App tray icons (Steam, Discord, KDE Connect and so on) right in the panel
- **Drag icons** between the panel and the arrow box to pin or unpin them
- Per app: *Show*, *Only when it needs attention*, or *Hide*
- Clicks, menus, middle-click and scrolling all go to the app

### 🎨 Make it yours
- Theme presets: Modern, Breeze, Windows 11 and Minimal
- Columns, tile height, icon size, roundness, spacing, width, accent colour
- App shortcut grid and custom tiles that run your own commands (VPNs, services, Docker…)

## 🛠️ Custom tile examples

| Name | On | Off | State check |
|---|---|---|---|
| Syncthing | `systemctl --user start syncthing` | `systemctl --user stop syncthing` | `systemctl --user is-active syncthing` |
| Caffeine | `systemd-inhibit --what=idle sleep infinity &` | `pkill -f "systemd-inhibit --what=idle"` | `pgrep -f "systemd-inhibit --what=idle"` |
| Docker stack | `docker compose -f ~/stack.yml up -d` | `docker compose -f ~/stack.yml down` | `docker compose -f ~/stack.yml ps -q \| grep -q .` |

## ⚙️ How it works

| Part | Where |
|---|---|
| Tiles, sliders, battery | `package/contents/ui/backends/`: Plasma's own modules plus D-Bus (UPower, power-profiles-daemon). Everything updates on change; nothing polls in the background |
| Popup pages | `WifiPage.qml`, `BluetoothPage.qml`, `PowerPage.qml` |
| System tray | `TrayModel.qml` talks to apps over D-Bus inside the widget; `code/tray.py` only helps with raw-image icons and Electron apps |
| Actions & fallbacks | `code/eqs.sh` |
| Updates | `code/update.sh` reads `releases/latest.json` from this repo, checks the SHA-256 and installs with `kpackagetool6` |

## 🚢 Publishing an update (maintainer)

A plain `git push` does **not** reach anyone. Installed widgets only look at the version in `releases/latest.json`, so code changes go out when you make a release.

**1. Test it on your own desktop**

```sh
sh install.sh --no-restart
rm -rf ~/.cache/plasmashell/qmlcache && systemctl --user restart plasma-plasmashell
journalctl --user -b | grep -i elevenquick    # QML errors show up here
```

**2. Commit your changes**

```sh
git add -A
git commit -m "Describe what changed"
```

`make-release.sh` only commits `package/` and `releases/`, so commit everything else (README, install.sh, art…) yourself first.

**3. Release**

```sh
sh make-release.sh 2.1.0
```

This sets the version in `package/metadata.json`, builds `releases/elevenquick.plasmoid`, writes `releases/latest.json` with its SHA-256, commits and pushes to `main`.

**Rules that keep updates working**

- **Always pick a higher version** than the last one (`2.0.0` → `2.0.1` / `2.1.0` / `3.0.0`). Widgets only offer an update when the number goes up.
- **Don't edit `releases/` by hand.** The checksum in `latest.json` has to match the `.plasmoid` exactly, or the update is refused.
- **Release from `main`.** Widgets and the installer download from the `main` branch.
- **Keep the plasmoid Id** (`com.github.flesheatingbug.elevenquick` in `metadata.json`). A new Id installs as a separate widget, and existing users lose their settings.

**What users see:** within about 6 hours (or right away via *Configure → Updates → Check now*), a banner appears at the bottom of the popup: **Update**, then **Restart**. Running the one-line installer again also fetches the newest release.

## 🏎️ Performance: original vs this fork

Measured on 2026-12-01 on the same machine (AMD Ryzen 7 7435HS, 16 threads, Fedora 45, Plasma 6.8.3, kernel 7.3.6, Python 3.15), with the same tray apps running.

| | Original **v1.5.0** ([flesheatingbug](https://github.com/flesheatingbug/elevenquick/tree/2215215)) | This fork **v2.0.0** |
|---|---|---|
| How state is read | Polls helper scripts on a timer | Plasma modules and D-Bus signals, in-process |
| Helper processes started per minute, popup closed | **33** (3× `eqs.sh state`, 30× `tray.py list`) | **5** (only when a tray app changes its icon) |
| CPU time per helper run | `eqs.sh state`: 135 ms<br>`tray.py list`: 657 ms | `tray.py icon`: 47 ms |
| Background CPU per minute, popup closed | **≈ 20.1 s** (≈ 33% of one core) | **≈ 0.24 s** (≈ 0.4% of one core) |
| Background CPU per minute, popup open | ≈ 23.0 s (`eqs.sh state` every 2.5 s) | No extra helpers (only custom tiles with a state check run one) |
| Time until a change shows up | Up to 20 s (closed) / 2.5 s (open): the poll interval | Immediate: the system announces the change |

That's about **85× less background CPU** with the popup closed.

<details>
<summary>How this was measured</summary>

- **Original:** its two periodic helpers, taken from commit `2215215` (v1.5.0), each run 15 times on this machine. The table shows the median CPU time, multiplied by how often v1.5.0's code starts them: `eqs.sh state` every 20 s closed / 2.5 s open, `tray.py list` every 2 s.
- **Fork:** every process `plasmashell` started was traced for 60 s with `strace -f -e trace=execve` while v2.0.0 was running with the popup closed. The widget started 5 `tray.py icon` runs (one app animating its tray icon), and nothing else. One such run costs 47 ms of CPU (median of 15).
- The fork's count depends on your tray apps: apps that never change their icon cause no runs at all.
- The "popup open" numbers come from the poll intervals in each version's code, not from a live trace.
- The original was not traced live inside Plasma (that would have meant swapping versions and restarting Plasma twice). Its numbers are worked out from real runs of its own helpers at the intervals its code uses. The fork's numbers are a live measurement.

</details>

## 🍴 About this fork

This is a fork of **[flesheatingbug/elevenquick](https://github.com/flesheatingbug/elevenquick)**. The original design and most of the code are theirs. Many thanks! It's released under the GPL-2.0-or-later, which allows forks like this one as long as they stay under the same licence and credit the original.

Changes in this fork (v2.0):
- Automatic one-line installer that also places the widget on your panel
- Power & battery page with live watts and an animated, colour-coded power-mode switch
- VPN / WireGuard profiles on the Wi-Fi page, folding away dynamically
- Wi-Fi scan bar, and tiles open their page on click
- Drag-and-drop pinning for tray icons
- Restyled sliders, merged Network/Wi-Fi tile, and fixes such as sliders disappearing after a Plasma restart
- Updates come from this repository

## 📄 Licence

GPL-2.0-or-later. See [LICENSE](LICENSE).
Original work © flesheatingbug, changes © KimpiegamesYT1.
