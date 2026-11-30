<div align="center">

# Eleven Quick Settings

<p align="center"><a href="https://flesheatingbug.github.io/elevenquick/"><b>🌐 Website</b></a></p>

**A sleek, modern quick settings panel and system tray for KDE Plasma 6**

Toggles, sliders, app shortcuts and your tray icons in one tidy, fully configurable widget.

![Plasma 6](https://img.shields.io/badge/KDE%20Plasma-6-1d99f3?logo=kde&logoColor=white)
![License](https://img.shields.io/badge/license-GPL--2.0--or--later-blue)
![Release](https://img.shields.io/github/v/release/flesheatingbug/elevenquick)

<img src="docs/hero.png" alt="Eleven Quick Settings popup and system tray" width="820">

</div>

---

## ✨ Features

<table>
<tr>
<td width="50%" valign="top">

### ⚡ Quick settings
- Network, Wi-Fi, Bluetooth, Airplane mode
- Power saver, Night light, Dark mode
- Do not disturb, Microphone, Screenshot, Lock
- Live status on each tile, e.g. your connection name
- **Pick a Wi-Fi network** and connect right in the popup, password box included
- **Connect Bluetooth devices** in the popup, and *Add device…* opens KDE's pairing wizard
- Right-click any tile to open its System Settings page
- Brightness and volume sliders, with scroll support
- Tiles your PC can't use hide themselves, e.g. Wi-Fi on a desktop

</td>
<td width="50%" valign="top">

### 🧩 System tray
- App tray icons (Bitwarden, Steam, Discord, KDE Connect and so on) right in the panel
- Icons you don't pin hide behind a neat **overflow arrow**
- Pin an icon with one click from the arrow box
- Per-app: *Show*, *Only when it needs attention*, or *Hide*
- Left-click, right-click menus, middle-click and scrolling all go to the app
- Icons pulse when an app needs your attention

</td>
</tr>
<tr>
<td valign="top">

### 🚀 Shortcuts and custom tiles
- App shortcut grid: pick apps from a **searchable list**
- Custom toggle tiles with on, off and state commands (VPNs, services, Docker stacks…)

</td>
<td valign="top">

### 🎨 Make it yours
- **Theme presets:** Modern, **Breeze** (matches Plasma's default look), Windows 11 and Minimal
- Pill or Windows 11-style tiles
- Columns, tile height, icon size, roundness, spacing, width
- System or custom accent colour
- **Built-in updater**: update from inside the widget

</td>
</tr>
</table>

## 📸 Screenshots

<div align="center">

| Quick settings | System tray overflow |
|:---:|:---:|
| <img src="docs/popup.png" width="400"> | <img src="docs/tray.png" width="400"> |

<img src="docs/settings.png" alt="Settings" width="700">

</div>

## 📦 Install

**Option 1: release file (easiest)**

1. Download **[elevenquick.plasmoid](https://github.com/flesheatingbug/elevenquick/raw/main/releases/elevenquick.plasmoid)** (always the latest version).
2. Run:
   ```sh
   kpackagetool6 -t Plasma/Applet -i elevenquick.plasmoid
   ```
3. Right-click your panel → **Add Widgets** → **Eleven Quick Settings**.

**Option 2: from source**

```sh
git clone https://github.com/flesheatingbug/elevenquick
cd elevenquick
sh install.sh
```

> 💡 This widget can replace Plasma's own System Tray. If you keep both, app icons show up twice. Either remove Plasma's tray, or keep it just for the clipboard and notifications and hide its app entries (System Tray settings → Entries).

### Requirements

Plasma 6 (brightness needs Plasma 6.2+). It uses tools CachyOS and Arch already ship:
`python3`, `busctl`, `curl`, `nmcli`, `bluetoothctl`, `powerprofilesctl`, `wpctl`, `spectacle`.
If one is missing, its tile just hides.

## 🔄 Updating

When a new version comes out, a banner appears at the bottom of the popup. Click **Update**, then **Restart**.
You can also go to *Configure → Updates* to check now or turn off automatic checks.

To update by hand:

```sh
git pull && sh install.sh
rm -rf ~/.cache/plasmashell/qmlcache && systemctl --user restart plasma-plasmashell
```

### Uninstall

```sh
kpackagetool6 -t Plasma/Applet -r com.github.flesheatingbug.elevenquick
```

## 🛠️ Custom tile examples

| Name | On | Off | State check |
|---|---|---|---|
| VPN | `nmcli con up MyVPN` | `nmcli con down MyVPN` | `nmcli -t con show --active \| grep -q MyVPN` |
| Syncthing | `systemctl --user start syncthing` | `systemctl --user stop syncthing` | `systemctl --user is-active syncthing` |
| Caffeine | `systemd-inhibit --what=idle sleep infinity &` | `pkill -f "systemd-inhibit --what=idle"` | `pgrep -f "systemd-inhibit --what=idle"` |
| Cachy Update *(action)* | `cachy-update` | | |

## ⚙️ How it works

| Part | How |
|---|---|
| Toggles | `package/contents/code/eqs.sh`: one small, readable shell script |
| Wi-Fi / Bluetooth pages | `package/contents/code/net.py`: `nmcli` and `bluetoothctl` |
| System tray | `package/contents/code/tray.py`: talks to apps over D-Bus with `busctl`. Plasma 6 no longer gives widgets a tray service to use. |
| App list | `package/contents/code/apps.py`: reads your installed `.desktop` files |
| Updates | `package/contents/code/update.sh`: checks the latest GitHub release (no API, so no rate limit), installs with `kpackagetool6` |
| Volume / mic | Plasma's own audio module, with `wpctl` as a fallback |

## 🚢 Releasing (maintainer)

```sh
sh make-release.sh 1.4.0
```

This bumps the version, builds `releases/elevenquick.plasmoid`, updates `releases/latest.json` and pushes. Installed widgets offer the update from their popup. To also make an entry on the GitHub Releases page, run the **Release** workflow from the Actions tab.

## 📄 Licence

GPL-2.0-or-later
