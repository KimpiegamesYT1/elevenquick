import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "lib/util.js" as U
import "backends"
import "shared"

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property string scriptPath: U.localPath(Qt.resolvedUrl("../code/eqs.sh"))

    readonly property var shortcuts: U.parseList(cfg.shortcuts)
    readonly property var customTiles: U.parseList(cfg.customTiles)
    readonly property var tileKeys: String(cfg.tileOrder).split(",")
        .map(s => s.trim()).filter(s => s.length > 0)
        .concat(customTiles.map((t, i) => "custom:" + i))

    // ------------------------------------------------------------------- look
    readonly property color accent: cfg.useCustomAccent ? cfg.accentColor : Kirigami.Theme.highlightColor
    readonly property color onAccent: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.62 ? "#1a1a1a" : "#ffffff"
    // Tile colours: 0 = tinted (modern), 1 = Breeze buttons
    readonly property bool breeze: cfg.tileColorMode === 1
    Item { id: btnTheme; visible: false; Kirigami.Theme.colorSet: Kirigami.Theme.Button; Kirigami.Theme.inherit: false }
    readonly property color buttonBg: btnTheme.Kirigami.Theme.backgroundColor
    readonly property color tileBg: breeze ? buttonBg : alpha(Kirigami.Theme.textColor, cfg.tileOpacity / 100)
    readonly property color tileBgStrong: breeze ? alpha(Kirigami.Theme.textColor, 0.18)
                                                 : alpha(Kirigami.Theme.textColor, Math.min(0.4, cfg.tileOpacity / 100 + 0.1))
    readonly property color tileBorder: alpha(Kirigami.Theme.textColor, breeze ? 0.22 : 0.07)
    readonly property color hoverBorder: breeze ? accent : tileBorder
    readonly property color activeBg: breeze ? Qt.tint(buttonBg, alpha(accent, 0.35)) : accent
    readonly property color activeFg: breeze ? Kirigami.Theme.textColor : onAccent
    readonly property color activeBorder: breeze ? accent : Qt.darker(accent, 1.12)
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    // --------------------------------------------------------------- backends
    // Each one sits in a Loader: if its Plasma module is missing, only that
    // feature drops back to the helper script (or hides), the rest keeps working.
    Loader { id: netL; source: "backends/NetworkBackend.qml" }
    Loader { id: btL; source: "backends/BluetoothBackend.qml" }
    Loader { id: brightL; source: "backends/BrightnessBackend.qml" }
    Loader { id: darkL; source: "backends/DarkModeBackend.qml" }
    Loader { id: nightL; source: "backends/NightLightBackend.qml" }
    Loader { id: powerL; source: "backends/PowerProfileBackend.qml" }
    Loader { id: batL; source: "backends/BatteryBackend.qml" }
    Loader { id: paL; source: "backends/AudioBackend.qml" }
    Loader { id: mediaL; source: "backends/MediaBackend.qml"; active: root.cfg.showMedia }
    Loader { id: notifL; source: "backends/NotifBackend.qml" }
    // Notification server + popups + history (see NotifHost.qml).
    Loader { id: notifHostL; source: "backends/NotifHost.qml"; onLoaded: item.qs = root }

    function ready(l) { return l.status === Loader.Ready && l.item ? l.item : null; }
    readonly property var nw: ready(netL)
    readonly property var bt: ready(btL)
    readonly property var bright: ready(brightL)
    readonly property var darkB: { const d = ready(darkL); return d && d.supported ? d : null; }
    readonly property var nightB: ready(nightL)
    readonly property var power: ready(powerL)
    readonly property var bat: ready(batL)
    readonly property var pa: { const p = ready(paL); return p && p.hasSink ? p : null; }
    readonly property var media: ready(mediaL)
    readonly property var notif: ready(notifL)
    readonly property var notifHost: ready(notifHostL)

    // App tray icons (StatusNotifierItems), shown in the panel
    TrayModel { id: trayModel; qs: root }
    property alias tray: trayModel

    readonly property var updater: Updater
    Binding { target: Updater; property: "autoCheck"; value: root.cfg.autoCheckUpdates }

    // Once after an update: show what changed. The delay lets the panel settle.
    property var whatsNew: null     // {version, notes}
    Timer {
        interval: 3000
        running: true
        onTriggered: root.run("sh " + U.q(updater.script) + " whatsnew", out => {
            const m = /^version=(.*)\n([\s\S]*\S)/.exec(out);
            if (m)
                root.whatsNew = { version: m[1], notes: m[2] };
        })
    }
    Loader {
        active: root.whatsNew !== null
        sourceComponent: Component {
            WhatsNew {
                version: root.whatsNew.version
                accent: root.accent
                notes: root.whatsNew.notes
                screenRect: {
                    const c = Plasmoid.containment;
                    return Qt.rect(c.screenGeometry.x + c.availableScreenRect.x, c.screenGeometry.y + c.availableScreenRect.y,
                                   c.availableScreenRect.width, c.availableScreenRect.height);
                }
                visible: true
                onDismissed: root.whatsNew = null
            }
        }
    }

    Exec { id: exec }
    function run(cmd, cb) { exec.run(cmd, cb); }
    function sh(args, cb) { exec.run("sh " + U.q(scriptPath) + " " + args, cb); }
    function q(s) { return U.q(s); }
    // A custom tile's own command goes in the environment: as an argument it
    // would be on a command line that its own "pgrep -f" / "pkill -f" matches.
    function shUser(action, cmd, cb) {
        exec.run("EQS_CMD=" + U.q(cmd) + " exec sh " + U.q(scriptPath) + " " + action, cb);
    }

    // ------------------------------------------------- fallback (script) state
    // Only read for features whose Plasma module could not be loaded.
    function failed(l) { return l.status === Loader.Error; }
    readonly property string fallbackSections: [
        failed(netL) ? "net" : "", failed(btL) ? "bt" : "", failed(brightL) ? "bright" : "",
        (failed(darkL) || (darkL.item && !darkL.item.supported)) ? "dark" : "", failed(nightL) ? "night" : "", failed(powerL) ? "saver" : "",
        failed(batL) ? "bat" : "", (failed(paL) || (audioSettled && paL.item && !paL.item.hasSink)) ? "audio" : ""
    ].filter(s => s).join(" ")
    // PipeWire needs a moment to report the default device after start-up.
    property bool audioSettled: false
    Timer { interval: 2000; running: true; onTriggered: root.audioSettled = true }
    property var st: ({})
    property bool stBusy: false
    property bool stAgain: false     // asked again while one was running
    function refreshFallback() {
        if (fallbackSections === "")
            return;
        if (stBusy) {
            stAgain = true;
            return;
        }
        stBusy = true;
        sh("state " + U.q(fallbackSections) + " " + U.q(cfg.darkScheme), out => {
            stBusy = false;
            // That answer may predate a change made meanwhile: read once more.
            if (stAgain) {
                stAgain = false;
                refreshFallback();
                return;
            }
            const n = U.parseKv(out);
            if (JSON.stringify(n) !== JSON.stringify(st))
                st = n;
        });
    }
    Timer {
        interval: root.expanded ? 3000 : 30000
        repeat: true
        running: root.fallbackSections !== ""
        triggeredOnStart: true
        onTriggered: root.refreshFallback()
    }

    // ------------------------------------------------- optimistic toggles
    // After a click the tile flips at once; the real state takes over as soon
    // as it agrees, or after a few seconds.
    property var pending: ({})
    function expect(k, v) {
        const p = Object.assign({}, pending);
        p[k] = { value: v, until: Date.now() + 5000 };
        pending = p;
        pendingTimer.start();
    }
    function shown(k, real) {
        const p = pending[k];
        return p ? p.value : real;
    }
    Timer {
        id: pendingTimer
        interval: 250
        repeat: true
        onTriggered: {
            const now = Date.now();
            const reals = { wifi: root.realWifi, bt: root.realBt, airplane: root.realAirplane,
                            night: root.realNight, dark: root.realDark, saver: root.realSaver };
            const p = {};
            let changed = false;
            for (const k in root.pending) {
                const e = root.pending[k];
                if (e.until > now && reals[k] !== e.value)
                    p[k] = e;
                else
                    changed = true;
            }
            if (changed)
                root.pending = p;
            if (Object.keys(p).length === 0)
                stop();
        }
    }

    // ------------------------------------------------------------ state
    readonly property bool netHw: nw ? nw.running : st.nethw === "1"
    readonly property bool wifiHw: nw ? nw.wifiHw : st.wifihw === "1"
    readonly property bool realWifi: nw ? nw.wifiOn : st.wifi === "1"
    readonly property bool wifiOn: shown("wifi", realWifi)
    readonly property bool realAirplane: nw ? nw.airplane : st.airplane === "1"
    readonly property bool airplane: shown("airplane", realAirplane)
    readonly property string netType: nw ? nw.netType : (() => {
        const t = String(st.net || "").split(":")[0];
        return t === "802-11-wireless" ? "wifi" : t === "802-3-ethernet" ? "ethernet" : t ? "other" : "";
    })()
    readonly property string netName: nw ? nw.netName : (() => {
        const s = String(st.net || ""); const i = s.indexOf(":");
        return i < 0 ? "" : s.slice(i + 1).replace(/\\:/g, ":");
    })()
    readonly property string vpnName: nw ? nw.vpnName : String(st.vpn || "").replace(/\\:/g, ":")
    readonly property bool vpnOn: vpnName !== ""
    // Appended to the network/Wi-Fi subtitle so an active VPN is always visible.
    readonly property string vpnSuffix: vpnOn ? "  ·  " + i18n("VPN") : ""
    readonly property string netIcon: airplane && netType !== "ethernet" ? "network-flightmode-on"
        : netType === "wifi" ? "network-wireless"
        : netType === "ethernet" ? "network-wired-activated"
        : netType !== "" ? "network-connect" : "network-disconnect"

    // With only Wi-Fi (or nothing) connected, the Network tile would just repeat
    // the Wi-Fi tile: hide it and let the Wi-Fi tile take both columns.
    // On ethernet/VPN both stay, side by side.
    readonly property bool mergeNet: wifiHw && (netType === "wifi" || netType === "")
        && tileKeys.indexOf("network") >= 0 && tileKeys.indexOf("wifi") >= 0

    readonly property bool btHw: bt ? bt.hw : st.bthw === "1"
    readonly property bool realBt: bt ? bt.on : st.bt === "1"
    readonly property bool btOn: shown("bt", realBt)

    readonly property bool nightHw: nightB ? nightB.available : st.night !== undefined
    readonly property bool realNight: nightB ? nightB.on : st.night === "1"
    readonly property bool nightOn: shown("night", realNight)

    readonly property bool darkHw: darkB ? true : st.dark !== undefined
    readonly property bool realDark: darkB ? darkB.dark : st.dark === "1"
    readonly property bool darkOn: shown("dark", realDark)

    readonly property bool saverHw: power ? power.available : st.saverhw === "1"
    readonly property bool realSaver: power ? power.saver : st.saver === "1"
    readonly property bool saverOn: shown("saver", realSaver)

    // Power profile: "power-saver", "balanced", "performance" (or "" when unknown)
    // After a click the chosen profile shows at once (no detour via an
    // in-between value); the real one takes over when it agrees or after 4 s.
    readonly property string realProfile: power ? power.active : (realSaver ? "power-saver" : saverHw ? "balanced" : "")
    property string wantProfile: ""
    onRealProfileChanged: if (realProfile === wantProfile) wantProfile = ""
    Timer { id: profileHold; interval: 4000; onTriggered: root.wantProfile = "" }
    readonly property string profile: wantProfile || realProfile
    readonly property var profiles: power ? power.profiles : saverHw ? ["power-saver", "balanced"] : []
    function profileName(p) {
        return p === "power-saver" ? i18n("Power saver") : p === "performance" ? i18n("Performance")
             : p === "balanced" ? i18n("Balanced") : p;
    }
    function profileIcon(p) {
        return p === "power-saver" ? "battery-profile-powersave" : p === "performance" ? "battery-profile-performance"
             : "battery-profile-balanced";
    }
    function setProfile(p) {
        if (p === realProfile) { wantProfile = ""; return; }
        // The switch animates right away from wantProfile; the real change is
        // sent a moment later so it never competes with the first frames.
        // If the system refuses, the switch snaps back at once.
        wantProfile = p;
        profileHold.restart();
        Qt.callLater(() => {
            if (wantProfile !== p)
                return;
            if (power) power.setProfile(p, err => { if (err && wantProfile === p) wantProfile = ""; });
            else sh("saver " + (p === "power-saver" ? "on" : "off"), () => refreshFallback());
        });
    }

    // Automatic power mode (cfg.autoProfileMode): 0 off, 1 auto, 2 AI.
    // Auto: one profile on the charger, another on battery (optionally only
    // below a battery level). AI adds: performance while a game runs or the
    // CPU is busy on the charger, power saver when the battery runs low.
    // It only acts when the target changes, so a mode picked by hand stays
    // until the next change (unplugging, a game starting, ...).
    readonly property int autoMode: cfg.autoProfileMode
    readonly property bool pluggedIn: !hasBattery || (bat ? bat.pluggedIn : (st.ac === "1" || charging))
    readonly property bool autoOnBattery: !pluggedIn && (cfg.autoProfileBelow >= 100 || batteryPercent < cfg.autoProfileBelow)
    property bool gameRunning: false
    property bool heavyLoad: false
    readonly property string autoTarget: {
        if (profiles.length < 2 || autoMode === 0 || (autoMode === 1 && !hasBattery))
            return "";
        let p = autoOnBattery ? cfg.autoProfileBattery : cfg.autoProfileAc;
        if (autoMode === 2) {
            const low = !pluggedIn && cfg.smartLowBattery > 0 && batteryPercent <= cfg.smartLowBattery;
            if (low)
                p = "power-saver";
            else if (cfg.smartGames && gameRunning)
                p = pluggedIn || cfg.smartGamesOnBattery ? "performance" : cfg.autoProfileAc;
            else if (cfg.smartLoad && pluggedIn && heavyLoad)
                p = "performance";
        }
        return profiles.indexOf(p) >= 0 ? p : "balanced";
    }
    // Short delay: rides out the backends settling at login and a flaky plug contact.
    onAutoTargetChanged: autoApply.restart()
    Timer {
        id: autoApply
        interval: 2500
        onTriggered: if (root.autoTarget && root.autoTarget !== root.realProfile) root.setProfile(root.autoTarget)
    }
    function setAutoMode(m) {
        cfg.autoProfileMode = m;
        if (m !== 2) { gameRunning = false; heavyLoad = false; }
        if (m !== 0) autoApply.restart();
    }
    // AI: look for games and CPU load every few seconds.
    // Extra game names from the settings become a case-insensitive regex.
    readonly property string gamePattern: String(cfg.smartGameNames).split(",")
        .map(s => s.trim()).filter(s => s)
        .map(s => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("|")
    Timer {
        interval: 8000
        repeat: true
        triggeredOnStart: true
        running: root.autoMode === 2 && root.profiles.length > 1 && (root.cfg.smartGames || root.cfg.smartLoad)
        onTriggered: root.sh("activity " + U.q(root.gamePattern) + (root.cfg.smartGames ? " 1" : " 0"), out => {
            const kv = U.parseKv(out);
            root.gameRunning = kv.game === "1";
            const load = Number(kv.load) || 0;
            // Hysteresis, so a build hovering around the limit doesn't flip-flop.
            root.heavyLoad = root.heavyLoad ? load > 0.45 : load > 0.75;
        })
    }

    readonly property bool brightHw: bright ? bright.available : st.brighthw === "1"
    property real pendingBright: -1
    readonly property real brightness: pendingBright >= 0 ? pendingBright
        : bright ? bright.value : Number(st.bright || 0) / 100

    // Power draw in watts (0 = unknown), refreshed every few seconds while the popup is open.
    readonly property real batteryWatts: bat && bat.hasBattery ? bat.watts : 0
    readonly property string wattsText: batteryWatts >= 0.1 ? i18n("%1 W", batteryWatts.toFixed(1)) : ""
    Timer {
        interval: 3000
        repeat: true
        triggeredOnStart: true
        running: root.expanded && root.bat !== null && root.bat.hasBattery
        onTriggered: root.bat.refreshRate()
    }

    readonly property bool hasBattery: bat ? bat.hasBattery : (st.bat !== undefined && st.bat !== "")
    readonly property int batteryPercent: bat ? bat.percent : Number(st.bat || 0)
    readonly property bool charging: bat ? bat.charging : st.charging === "1"
    readonly property string batteryIcon: hasBattery
        ? "battery-" + ("00" + Math.round(batteryPercent / 10) * 10).slice(-3) + ((charging || (bat && bat.full && bat.pluggedIn)) ? "-charging" : "")
        : "battery-missing"

    property real pendingVol: -1
    readonly property bool hasVolume: pa !== null || st.vol !== undefined
    readonly property real volume: pa ? pa.volume : pendingVol >= 0 ? pendingVol : Number(st.vol || 0)
    readonly property real maxVolume: pa ? pa.maxVolume : 1
    readonly property bool muted: pa ? pa.muted : st.mute === "1"
    readonly property bool hasMic: pa ? pa.hasSource : st.micmute !== undefined
    readonly property bool micMuted: pa ? pa.micMuted : st.micmute === "1"
    readonly property string volumeIcon: (muted || volume <= 0) ? "audio-volume-muted"
        : volume < 0.34 ? "audio-volume-low" : volume < 0.67 ? "audio-volume-medium" : "audio-volume-high"

    // ------------------------------------------------------- USB drives
    // Checked every few seconds while the popup's main page is showing (lsblk is
    // cheap); nothing runs otherwise. The eject button only shows with a drive in.
    readonly property bool onMainPage: expanded && page === ""
    property var usbDrives: []
    property bool usbBusy: false
    property string usbMsg: ""
    property bool usbMsgBad: false
    property bool usbPolling: false
    function refreshUsb() {
        if (usbPolling)
            return;
        usbPolling = true;
        sh("usb", out => {
            usbPolling = false;
            const a = String(out || "").split("\n").filter(l => l.startsWith("drive=")).map(l => l.slice(6).trim());
            if (JSON.stringify(a) !== JSON.stringify(usbDrives))
                usbDrives = a;
        });
    }
    function ejectUsb() {
        if (usbBusy || usbDrives.length === 0)
            return;
        usbBusy = true;
        usbMsg = "";
        sh("usb-eject", out => {
            usbBusy = false;
            const lines = String(out || "").split("\n");
            const fails = lines.filter(l => l.startsWith("fail=")).map(l => l.slice(5).trim() || i18n("a drive"));
            const ok = parseInt((lines.find(l => l.startsWith("ok=")) || "ok=0").slice(3)) || 0;
            usbMsgBad = fails.length > 0;
            usbMsg = fails.length > 0
                ? i18n("Could not eject %1. Is a file still open?", fails.join(", "))
                : i18np("USB drive can be removed", "%1 USB drives can be removed", ok);
            usbMsgTimer.restart();
            refreshUsb();
        });
    }
    Timer { id: usbMsgTimer; interval: 5000; onTriggered: root.usbMsg = "" }
    Timer {
        interval: 3000
        repeat: true
        triggeredOnStart: true
        running: root.onMainPage
        onTriggered: if (!root.usbBusy) root.refreshUsb()
    }

    // --------------------------------------------------- custom tile state
    property var customState: ({})   // index -> bool
    property var customBusy: ({})    // index -> true while its check runs
    property var customHold: ({})    // index -> time until a click's value stays
    onCustomTilesChanged: { customState = ({}); customHold = ({}); }
    function refreshCustom() {
        customTiles.forEach((t, i) => {
            if (!t.stateCmd || customBusy[i])
                return;
            customBusy[i] = true;
            const cmd = t.stateCmd;
            shUser("check", cmd, out => {
                customBusy[i] = false;
                // Tile list edited meanwhile, or just clicked: ignore this result.
                const now = customTiles[i];
                if (!now || now.stateCmd !== cmd || (customHold[i] || 0) > Date.now())
                    return;
                const v = out.trim() === "1";
                if (customState[i] === v)
                    return;
                const o = Object.assign({}, customState);
                o[i] = v;
                customState = o;
            });
        });
    }
    readonly property bool hasStateChecks: customTiles.some(t => !!t.stateCmd)
    Timer {
        interval: 3000
        repeat: true
        running: root.onMainPage && root.hasStateChecks
        triggeredOnStart: true
        onTriggered: root.refreshCustom()
    }

    // ------------------------------------------------- popup sub-pages
    property string page: ""
    onExpandedChanged: {
        if (!root.expanded)
            root.page = "";
        else
            refreshFallback();    // don't show state from up to 30 s ago
    }
    function openMore(info) {
        if (info.page)
            page = info.page;
        else if (info.settings)
            openSettings(info.settings);
    }

    // ---------------------------------------------------------------- actions
    function launch(cmd) {
        if (!cmd)
            return;
        sh("launch " + U.q(cmd));
        if (cfg.closeOnLaunch)
            expanded = false;
    }
    function openSettings(kcm) { launch("systemsettings " + kcm); }
    function configure() {
        expanded = false;
        Plasmoid.internalAction("configure").trigger();
    }
    function powerMenu() { expanded = false; sh("logout"); }

    function setWifi(on) {
        expect("wifi", on);
        if (nw) nw.setWifi(on); else sh("wifi " + (on ? "on" : "off"), () => refreshFallback());
    }
    function setBluetooth(on) {
        expect("bt", on);
        if (bt) bt.setOn(on); else sh("bt " + (on ? "on" : "off"), () => refreshFallback());
    }
    function setAirplane(on) {
        expect("airplane", on);
        if (nw) {
            nw.setAirplane(on);
            if (on && bt) { expect("bt", false); bt.setOn(false); }
        } else {
            sh("airplane " + (on ? "on" : "off"), () => refreshFallback());
        }
    }
    function setNight(on) {
        expect("night", on);
        sh("night " + (on ? "on" : "off"), () => { if (nightB) nightB.refresh(); else refreshFallback(); });
    }
    function setDark(on) {
        expect("dark", on);
        sh("scheme " + U.q(on ? cfg.darkScheme : cfg.lightScheme), () => { if (!darkB) refreshFallback(); });
    }
    function setSaver(on) {
        expect("saver", on);
        if (power) power.setProfile(on ? "power-saver" : "balanced");
        else sh("saver " + (on ? "on" : "off"), () => refreshFallback());
    }

    function toggleMute() {
        if (pa) { pa.toggleMute(); return; }
        st = Object.assign({}, st, { mute: muted ? "0" : "1" });
        sh("mute", () => refreshFallback());
    }
    function setMicMuted(m) { if (pa) pa.setMicMuted(m); }    // mic page, module only
    function toggleMic() {
        if (pa) { pa.toggleMic(); return; }
        st = Object.assign({}, st, { micmute: micMuted ? "0" : "1" });
        sh("micmute", () => refreshFallback());
    }

    // Slider moves are coalesced so dragging never floods the system.
    Timer {
        id: volTimer
        interval: 60
        onTriggered: {
            const f = root.pendingVol;
            if (f < 0)
                return;
            // Only let go of the value if no newer one was set meanwhile.
            root.sh("vol " + Math.round(f * 100), () => {
                if (root.pendingVol === f) root.pendingVol = -1;
                root.refreshFallback();
            });
        }
    }
    Timer {
        id: brightTimer
        interval: 40
        onTriggered: {
            const f = root.pendingBright;
            if (root.bright) root.bright.set(f);
            else root.sh("brightness " + Math.round(f * 100), () => root.refreshFallback());
            brightRelease.restart();
        }
    }
    // Keep showing the value we set until the system has caught up.
    Timer { id: brightRelease; interval: 600; onTriggered: root.pendingBright = -1 }

    // Play KDE's volume click while the user drags, at most once per interval.
    Timer {
        id: volFeedbackTimer
        interval: 120
        onTriggered: {
            if (root.pa) root.pa.playFeedback();
            else if (!root.muted && root.volume > 0) root.sh("volfeedback");
        }
    }

    function setVolume(f) {
        f = Math.max(0, Math.min(Math.max(maxVolume, volume), f));
        if (!volFeedbackTimer.running) volFeedbackTimer.start();
        if (pa) { pa.setVolume(f); return; }
        pendingVol = f;
        if (!volTimer.running) volTimer.start();
    }
    function setBrightness(f) {
        f = Math.max(0.01, Math.min(1, f));
        pendingBright = f;
        brightRelease.stop();
        if (!brightTimer.running) brightTimer.start();
    }

    function toggleCustom(i) {
        const t = customTiles[i];
        if (!t)
            return;
        const isToggle = !!(t.offCmd || t.stateCmd);
        if (!isToggle) { launch(t.onCmd || ""); return; }
        const on = !!customState[i];
        const c = on ? t.offCmd : t.onCmd;
        const o = Object.assign({}, customState);
        o[i] = !on;
        customState = o;
        customHold[i] = Date.now() + 5000;
        if (c) shUser("run", c, () => { customHold[i] = 0; if (t.stateCmd) refreshCustom(); });
    }

    function toggleTile(key) {
        if (key.startsWith("custom:")) { toggleCustom(parseInt(key.slice(7))); return; }
        switch (key) {
        case "network": openSettings("kcm_networkmanagement"); break;
        case "wifi": setWifi(!wifiOn); break;
        case "bluetooth": setBluetooth(!btOn); break;
        case "airplane": setAirplane(!airplane); break;
        case "nightlight": setNight(!nightOn); break;
        case "saver": setSaver(!saverOn); break;
        case "darkmode": setDark(!darkOn); break;
        case "dnd": if (notif) notif.toggle(); break;
        case "mic": toggleMic(); break;
        case "screenshot": expanded = false; sh("launch " + U.q("sleep 0.4; spectacle -r")); break;
        case "settings": launch("systemsettings"); break;
        case "lock": expanded = false; sh("launch " + U.q("loginctl lock-session")); break;
        }
    }

    // ------------------------------------------------------------- tile info
    function onOff(b) { return b ? i18n("On") : i18n("Off"); }

    function tileInfo(key) {
        if (key.startsWith("custom:")) {
            const i = parseInt(key.slice(7));
            const t = customTiles[i] || {};
            const toggle = !!(t.offCmd || t.stateCmd);
            return { label: t.name || i18n("Custom"), sub: toggle ? onOff(!!customState[i]) : "",
                     icon: t.icon || "run-build", active: toggle && !!customState[i], available: true, settings: "" };
        }
        switch (key) {
        case "network": {
            const c = netType !== "";
            const kind = netType === "wifi" ? i18n("Wi-Fi") : netType === "ethernet" ? i18n("Ethernet") : i18n("Connected");
            return { label: c ? netName : i18n("Network"), sub: (c ? kind : i18n("Not connected")) + vpnSuffix, icon: netIcon,
                     active: c, available: netHw, settings: "kcm_networkmanagement",
                     page: nw ? "wifi" : "", hidden: mergeNet };
        }
        case "wifi":
            return { label: i18n("Wi-Fi"), sub: (nw && nw.wifiBlocked ? i18n("Blocked by hardware switch")
                                                 : wifiOn && netType === "wifi" ? netName : onOff(wifiOn)) + (mergeNet ? vpnSuffix : ""),
                     icon: wifiOn ? "network-wireless" : "network-wireless-disconnected",
                     active: wifiOn, available: wifiHw, settings: "kcm_networkmanagement", page: nw ? "wifi" : "",
                     span: mergeNet ? 2 : 1 };
        case "bluetooth":
            return { label: i18n("Bluetooth"), sub: onOff(btOn), icon: "network-bluetooth",
                     active: btOn, available: btHw, settings: "kcm_bluetooth", page: bt ? "bluetooth" : "" };
        case "airplane":
            return { label: i18n("Airplane mode"), sub: onOff(airplane), icon: "network-flightmode-on",
                     active: airplane, available: netHw && (!nw || wifiHw || btHw || nw.modemHw), settings: "" };
        case "saver": {
            // "Power & battery": battery level and power profile, opens its own page.
            // Lit up (accent) whenever the profile is not the normal "balanced" one.
            const special = profile !== "" && profile !== "balanced";
            const suffix = profile === "power-saver" ? "-profile-powersave"
                         : profile === "performance" ? "-profile-performance" : "";
            const sub = special ? profileName(profile)
                      : !hasBattery ? profileName(profile)
                      : (bat && bat.full) ? i18n("Fully charged")
                      : charging ? i18n("Charging")
                      : (bat && bat.pluggedIn) ? i18n("Plugged in") : i18n("On battery");
            return { label: hasBattery ? i18n("%1%", batteryPercent) : i18n("Power"), sub: sub,
                     icon: hasBattery ? batteryIcon + suffix : profileIcon(profile),
                     fallback: hasBattery ? batteryIcon : "battery-profile-balanced",
                     active: special, available: saverHw || hasBattery,
                     settings: "kcm_powerdevilprofilesconfig", page: "power" };
        }
        case "nightlight":
            return { label: i18n("Night light"), sub: onOff(nightOn), icon: "redshift-status-on",
                     active: nightOn, available: nightHw, settings: "kcm_nightlight" };
        case "darkmode":
            return { label: i18n("Dark mode"), sub: darkOn ? i18n("Dark") : i18n("Light"), icon: "weather-clear-night",
                     active: darkOn, available: darkHw, settings: "kcm_colors" };
        case "dnd": {
            const on = notif ? notif.active : false;
            const unread = notifHost ? notifHost.unreadCount : 0;
            return { label: i18n("Do not disturb"),
                     sub: !on && unread > 0 ? i18np("1 new notification", "%1 new notifications", unread) : onOff(on),
                     icon: on ? "notifications-disabled" : "notifications",
                     active: on, available: notif !== null, settings: "kcm_notifications",
                     page: notifHost ? "notifications" : "" };
        }
        case "mic":
            return { label: i18n("Microphone"), sub: micMuted ? i18n("Muted") : i18n("On"),
                     icon: micMuted ? "microphone-sensitivity-muted" : "audio-input-microphone",
                     active: !micMuted, available: hasMic, settings: "kcm_pulseaudio", page: pa ? "mic" : "" };
        case "screenshot":
            return { label: i18n("Screenshot"), sub: i18n("Select region"), icon: "spectacle",
                     active: false, available: true, settings: "" };
        case "settings":
            return { label: i18n("Settings"), sub: "", icon: "systemsettings", active: false, available: true, settings: "" };
        case "lock":
            return { label: i18n("Lock"), sub: "", icon: "system-lock-screen", active: false, available: true, settings: "" };
        }
        return { label: key, sub: "", icon: "unknown", active: false, available: false, settings: "" };
    }

    // -------------------------------------------------------- representations
    Plasmoid.icon: cfg.compactIcon || "preferences-system"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    preferredRepresentation: compactRepresentation
    compactRepresentation: CompactRep { qs: root }
    fullRepresentation: FullRep { qs: root }

    toolTipMainText: i18n("Quick Settings")
    toolTipTextFormat: Text.PlainText     // it can hold a network name
    toolTipSubText: {
        const parts = [];
        if (netName) parts.push(netName);
        if (vpnOn) parts.push(i18n("VPN: %1", vpnName));
        if (hasVolume) parts.push(i18n("Volume %1%", Math.round(volume * 100)) + (muted ? " (" + i18n("muted") + ")" : ""));
        if (hasBattery) parts.push(i18n("Battery %1%", batteryPercent));
        return parts.join("  ·  ");
    }
}
