# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Eleven Quick Settings: a KDE Plasma 6 (6.2+) plasmoid, written in QML/JS with small POSIX `sh` and Python helpers. It combines quick-settings tiles, sliders, app shortcuts, custom command tiles and a full system tray (StatusNotifierItem host). The widget id is `com.github.flesheatingbug.elevenquick`. There is no build step: the `package/` directory *is* the plasmoid. `check.sh` runs ShellCheck, syntax checks, the `util.js` tests in `tests/` and the release checksum; CI and `make-release.sh` run it.

## Commands

```sh
sh check.sh                       # lint and tests (missing tools are skipped locally)
sh install.sh --no-restart        # install/update from package/, add to panel if missing
rm -rf ~/.cache/plasmashell/qmlcache && systemctl --user restart plasma-plasmashell   # load the new code
plasmoidviewer -a package         # optional: run it standalone, if plasma-sdk is installed
journalctl --user -f -u plasma-plasmashell   # QML errors / console.log output
sh package/contents/code/eqs.sh state "net bt dark" BreezeDark   # try a helper by hand
sh package/contents/code/update.sh check
kpackagetool6 -t Plasma/Applet -r com.github.flesheatingbug.elevenquick   # uninstall
sh make-release.sh 2.1.0          # maintainer release (see below)
```

Changes only show up after reinstalling and restarting plasmashell; stale QML is served from the qmlcache otherwise.

## Architecture

**`ui/main.qml` is the hub.** The root `PlasmoidItem` (passed to children as `qs`) owns all state and actions: tile list (`tileKeys` from `cfg.tileOrder` plus `custom:<i>` keys), the colour tokens derived from the theme/preset, `tileInfo(key)` (label/sub/icon/active/available/settings/page for every tile) and `toggleTile(key)`. `CompactRep` (panel) and `FullRep` (popup; also hosts the `wifi`/`bluetooth` sub-pages via `qs.page`) only render what `qs` exposes. Adding a tile means adding a case to both `tileInfo` and `toggleTile`, plus its key to the default `tileOrder` in `config/main.xml`.

**Backends with a script fallback.** Each `ui/backends/*Backend.qml` wraps one Plasma module (NetworkManager, BluezQt, audio, brightness, battery, D-Bus for night light/power profiles/notifications) and is loaded through a `Loader`. If the module import fails on a system, only that feature falls back: `fallbackSections` lists the failed ones and `refreshFallback()` polls `code/eqs.sh state …`, which prints `key=value` lines into `qs.st`. Every state property in main.qml therefore has the form `backend ? backend.x : st.x === "1"`. Keep both paths working when changing a feature; a tile whose `available` is false hides itself.

**Optimistic toggles.** `expect(key, value)` makes a tile flip immediately; `shown(key, real)` returns the expected value until the real state agrees or 5 s pass. Sliders coalesce writes through short timers (`volTimer`, `brightTimer`).

**Running commands.** All shell access goes through `backends/Exec.qml` (a `plasma5support` executable DataSource; callback gets `(stdout, exitCode)`). Always quote arguments with `U.q()` from `ui/lib/util.js`; `qs.sh(args)` calls `eqs.sh`. Helper output is `key=value` lines (`U.parseKv`) or JSON.

**System tray.** `TrayModel.qml` is an in-process SNI host using `org.kde.plasma.workspace.dbus`: it listens to the StatusNotifierWatcher, keeps one `backends/TrayItem.qml` per app, and splits items into `shown` (panel) and `hidden` (overflow popup) from per-app modes in `cfg.trayModes`. `code/tray.py` is only spawned for raw pixmap icons / IconThemePath lookups and for Electron apps whose empty D-Bus introspection the QML D-Bus module refuses to call (`meta`/`prop`/`call` subcommands).

**Config.** Schema in `config/main.xml`; pages registered in `config/config.qml` (`ui/config*.qml`). Lists/maps (shortcuts, customTiles, trayModes) are stored as JSON strings and read with `U.parseList`/`U.parseMap`. Theme presets in `configAppearance.qml` just fill in the other appearance settings.

**Updates.** `ui/shared/Updater.qml` (a singleton, so popup and settings page share its state) + `code/update.sh` fetch `releases/latest.json` and `releases/elevenquick.plasmoid` from raw.githubusercontent.com on `main` (no GitHub API), verify the SHA-256 from latest.json, and install with `kpackagetool6`. The installer runs a temp copy of update.sh so it isn't replaced mid-run.

## Releasing

`make-release.sh <version>` bumps `package/metadata.json`, zips `package/` into `releases/elevenquick.plasmoid` (excluding `__pycache__`/`*.pyc`), writes `releases/latest.json` with the checksum, commits and pushes. Installed widgets update from those committed files, so `releases/` must stay in the repo. The `Release` GitHub workflow runs the CI checks and publishes the committed `.plasmoid` as a GitHub release when the version in metadata.json changes on `main` (or on manual dispatch).

**Release notes are required.** Before every release, rewrite `releases/notes.md`: a short, to-the-point list in English, written for users, of what is new and what changed since the previous version (`- ` bullets under `## New` / `## Changed` / `## Fixed`, no commit hashes or internal details). It becomes the text of the GitHub release, and `make-release.sh` copies it to `package/contents/notes.md` for the "what's new" window (`WhatsNew.qml`) shown once after an update from the widget.

## Fork

This repo is a fork of flesheatingbug/elevenquick (remote `upstream`); `origin` is KimpiegamesYT1/elevenquick. The plasmoid Id stays `com.github.flesheatingbug.elevenquick` so existing installs and their settings carry over. `install.sh`, `code/update.sh` and `Updater.qml` point at the fork; keep them in sync if the repo moves. README art lives in `docs/art/*.svg`.
