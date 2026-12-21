<div align="center">

<img src="docs/art/banner.svg" alt="Eleven Quick Settings: a quick settings popup for KDE Plasma 6" width="100%">

**A modern quick settings panel and system tray for KDE Plasma 6**

![Plasma 6.4+](https://img.shields.io/badge/KDE%20Plasma-6.4%2B-1d99f3?logo=kde&logoColor=white)
![License](https://img.shields.io/badge/license-GPL--2.0--or--later-blue)
![Fork](https://img.shields.io/badge/fork%20of-flesheatingbug%2Felevenquick-555)

<a href="docs/demo.mp4"><img src="docs/demo.gif" alt="A short tour of every feature: quick settings, Wi-Fi and VPN, power and battery, sound, notifications, USB drives, system tray, themes and updates" width="100%"></a>

<sub>▶ A 50-second tour of every feature. Click it for the <a href="docs/demo.mp4">full-quality video</a>.</sub>

</div>

---

## 📦 Install

```sh
curl -fsSL https://raw.githubusercontent.com/KimpiegamesYT1/elevenquick/main/install.sh | sh
```

The installer downloads the latest release, checks its SHA-256, installs it, puts it on your panel and restarts Plasma when an update needs it. After that the widget **keeps itself up to date**.

**Requirements:** Plasma 6.4 or newer. Nothing extra to install: everything comes from Plasma's own modules and D-Bus. `curl` is used for installing and updating, `python3` for tray icons that come as raw images, `spectacle` for the screenshot tile. A tile whose feature your PC doesn't have hides itself.

> 💡 The widget has its own system tray. If you also keep Plasma's System Tray, app icons show up twice. Remove that one, or hide its app entries (System Tray settings → Entries).

<details>
<summary><b>Install from a checkout, options, uninstall</b></summary>

```sh
git clone https://github.com/KimpiegamesYT1/elevenquick
cd elevenquick
sh install.sh
```

Add options after `sh`, e.g. `... | sh -s -- --no-panel`

| Option | What it does |
|---|---|
| `--no-panel` | Install only; don't add it to a panel |
| `--no-restart` | Don't restart Plasma after an update |
| `--uninstall` | Take it off your panels and remove it |

</details>

## ✨ What this fork adds

Everything below is new compared to the original [flesheatingbug/elevenquick](https://github.com/flesheatingbug/elevenquick) v1.6.

| | Feature | In short |
|:-:|---|---|
| ⚡ | [Quick settings](#-quick-settings) | Tiles open their own page, glide-in sliders, merged Network/Wi-Fi tile |
| 📶 | [Wi-Fi & VPN](#-wi-fi--vpn) | Live ping, LAN/WAN IP, WireGuard and VPN profiles |
| 🔋 | [Power & battery](#-power--battery) | Live watts, battery health, power modes, automatic mode with game detection |
| 🔊 | [Sound & microphone](#-sound--microphone) | Output and input pickers, AirPlay, left/right speaker test |
| 🔔 | [Notifications](#-notifications) | Own popups and history, GIF previews, two-step codes with a copy button |
| 💾 | [USB drives](#-usb-drives) | Safe eject from the popup |
| 🧩 | [System tray](#-system-tray) | Drag and drop icons, the arrow box opens while you drag |
| 🚀 | [Install & updates](#-install--updates) | One-line installer, self-updating, "what's new" after each update |
| 🏎️ | [Performance](#%EF%B8%8F-performance) | ~0.4% CPU in the background instead of ~33% |

### ⚡ Quick settings
- Wi-Fi, Bluetooth, Airplane mode, Night light, Dark mode, Do not disturb, Microphone, Power mode, Screenshot and Lock tiles
- **Tiles with more to show open a page** inside the popup; plain on/off tiles just switch. Right-click a tile for its System Settings page
- **Media player card** with cover, playback buttons and a seek bar while something is playing (can be turned off)
- **Brightness and volume sliders glide** when you drag, scroll or use your keyboard keys
- With only Wi-Fi in use, the Network and Wi-Fi tiles **merge into one wide tile**
- The panel battery icon shows your power mode; clicking the battery opens the battery page
- Escape on a page goes back to the main page

### 📶 Wi-Fi & VPN
- Pick a network and connect right in the popup, password box included, with a **scan bar** while it searches
- **Live ping** (to 1.1.1.1) on the connected network, plus your **LAN and WAN IP** with a copy button
- **VPN and WireGuard profiles** at the bottom, folded away until you need them, each with its own live ping
- Cancel a connection while it's connecting; failures are shown and a wrong password is asked again

### 🔋 Power & battery
- Battery level, charge state, time left and **live power draw in watts**
- **Battery health card**: health %, charge cycles and capacity compared to new
- **Power saver / Balanced / Performance** in a colour-coded switch (green, accent, orange) with a sliding animation
- **Automatic switching** with three modes:
  - **Off**: you choose
  - **Auto**: one mode on the charger, another on battery
  - **AI**: also switches to Performance while a **game** runs or the processor is busy, and to Power saver when the battery runs low. Add your own games by name

### 🔊 Sound & microphone
- The volume arrow opens an **output picker**, with AirPlay devices labelled
- **Left/right speaker test** to check your channels
- The Microphone tile opens an on/off switch and an **input picker**

### 🔔 Notifications
- **Own notification popups and history page**, for setups without Plasma's Notifications widget (or leave them to Plasma)
- Popups appear in the real screen corner; hovering pauses the timer
- Close after a fixed time, or **dynamically by how much text** there is
- **GIF and picture previews** for links from Discord, Tenor, Giphy, Imgur and Klipy
- **Two-step codes shown large with a copy button** (optional)

### 💾 USB drives
- A card shows up when you plug in a USB drive, with **safe eject** (also for card readers and encrypted sticks)

### 🧩 System tray
- App tray icons (Steam, Discord, KDE Connect and so on) right in the panel
- **Drag icons** between the panel and the arrow box to pin or unpin them; **dragging over the arrow opens the box**
- Per app: *Show*, *Only when it needs attention*, or *Hide*
- Clicks, menus, middle-click and scrolling all go to the app; Escape closes the arrow box

### 🎨 Make it yours
- Theme presets: **Modern, Breeze, Windows 11 and Minimal**
- Columns, tile height, icon size, roundness, spacing, width, accent colour, light/dark colour schemes
- An app shortcut grid (can be hidden) and **custom tiles** that run your own commands

<details>
<summary><b>Custom tile examples</b></summary>

| Name | On | Off | State check |
|---|---|---|---|
| Syncthing | `systemctl --user start syncthing` | `systemctl --user stop syncthing` | `systemctl --user is-active syncthing` |
| Caffeine | `systemd-inhibit --what=idle sleep infinity &` | `pkill -f "systemd-inhibit --what=idle"` | `pgrep -f "systemd-inhibit --what=idle"` |
| Docker stack | `docker compose -f ~/stack.yml up -d` | `docker compose -f ~/stack.yml down` | `docker compose -f ~/stack.yml ps -q \| grep -q .` |

</details>

### 🚀 Install & updates
- **One-line installer** that also places the widget on your panel
- **Updates itself**: a banner appears at the bottom of the popup when a new version is out. Click **Update**, then **Restart**. Every download is checked against its SHA-256
- A **"What's new" window** shows once after each update

### 🏎️ Performance

| Popup closed | Original v1.5.0 | This fork |
|---|:---:|:---:|
| Background CPU | ~33% of a core | **~0.4%** |
| Helper processes / min | 33 | **5** |
| Change shows up | after up to 20 s | **instantly** |

<sub>Ryzen 7 7435HS · Plasma 6.8.3 · 2026-12-01. v1.5.0: its helper scripts timed on this machine, times how often its code runs them. Fork (v2.0.0): every process Plasma started, traced live for 60 s.</sub>

## ⚙️ How it works

| Part | Where |
|---|---|
| Tiles, sliders, battery | `package/contents/ui/backends/`: Plasma's own modules plus D-Bus (UPower, power-profiles-daemon). Everything updates on change; nothing polls in the background |
| Popup pages | `WifiPage.qml`, `BluetoothPage.qml`, `PowerPage.qml`, `SoundPage.qml`, `NotifPage.qml` |
| System tray | `TrayModel.qml` talks to apps over D-Bus inside the widget; `code/tray.py` only helps with raw-image icons and Electron apps |
| Actions & fallbacks | `code/eqs.sh` |
| Updates | `code/update.sh` reads `releases/latest.json` from this repo, checks the SHA-256 and installs with `kpackagetool6` |
| Demo video | `docs/demo/demo.html`, rendered with `python3 docs/demo/render.py` (needs Chromium and ffmpeg) |

<details>
<summary><b>🚢 Publishing an update (maintainer)</b></summary>

A plain `git push` does **not** reach anyone. Installed widgets only look at the version in `releases/latest.json`, so code changes go out when you make a release.

**1. Test it on your own desktop**

```sh
sh install.sh --no-restart
rm -rf ~/.cache/plasmashell/qmlcache && systemctl --user restart plasma-plasmashell
journalctl --user -b | grep -i elevenquick    # QML errors show up here
```

**2. Write the release notes** in `releases/notes.md` (`## New` / `## Changed` / `## Fixed`, short and for users), and commit your changes. `make-release.sh` only commits `package/` and `releases/`, so commit everything else yourself first.

**3. Release**

```sh
sh make-release.sh 2.1.0
```

This sets the version in `package/metadata.json`, builds `releases/elevenquick.plasmoid`, writes `releases/latest.json` with its SHA-256, commits and pushes to `main`. The GitHub workflow then publishes a release with the notes.

**Rules that keep updates working**

- **Always pick a higher version** than the last one. Widgets only offer an update when the number goes up.
- **Don't edit `releases/` by hand.** The checksum in `latest.json` has to match the `.plasmoid` exactly, or the update is refused.
- **Release from `main`.** Widgets and the installer download from the `main` branch.
- **Keep the plasmoid Id** (`com.github.flesheatingbug.elevenquick`). A new Id installs as a separate widget, and existing users lose their settings.

Widgets see the new version within about 6 hours, or right away via *Configure → Updates → Check now*.

</details>

## 🍴 About this fork

This is a fork of **[flesheatingbug/elevenquick](https://github.com/flesheatingbug/elevenquick)**. The original design and much of the code are theirs. Many thanks! It's released under the GPL-2.0-or-later, which allows forks like this one as long as they stay under the same licence and credit the original.

## 📄 Licence

GPL-2.0-or-later. See [LICENSE](LICENSE).
Original work © flesheatingbug, changes © KimpiegamesYT1.
