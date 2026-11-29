import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property string scriptPath: decodeURIComponent(
        Qt.resolvedUrl("../code/eqs.sh").toString().replace(/^file:\/\//, ""))

    // ------------------------------------------------------------------ state
    property var st: ({})            // key=value output of `eqs.sh state`
    property var customState: ({})   // index -> bool for custom toggle tiles
    property var holds: ({})         // key -> timestamp; keeps optimistic values
    property bool refreshing: false

    readonly property var shortcuts: parseList(cfg.shortcuts)
    readonly property var customTiles: parseList(cfg.customTiles)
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
    Loader { id: paLoader; source: "backends/AudioBackend.qml" }
    Loader { id: notifLoader; source: "backends/NotifBackend.qml" }
    readonly property var pa: paLoader.status === Loader.Ready && paLoader.item && paLoader.item.hasSink ? paLoader.item : null
    readonly property var notif: notifLoader.status === Loader.Ready ? notifLoader.item : null

    // App tray icons (StatusNotifierItems), shown in the panel
    TrayModel { id: trayModel; qs: root }
    property alias tray: trayModel

    // ------------------------------------------------------------------ audio
    readonly property bool hasVolume: pa !== null || st.vol !== undefined
    readonly property real volume: pa ? pa.volume : Number(st.vol || 0)
    readonly property bool muted: pa ? pa.muted : st.mute === "1"
    readonly property bool hasMic: pa ? pa.hasSource : st.micmute !== undefined
    readonly property bool micMuted: pa ? pa.micMuted : st.micmute === "1"
    readonly property string volumeIcon: (muted || volume <= 0) ? "audio-volume-muted"
        : volume < 0.34 ? "audio-volume-low" : volume < 0.67 ? "audio-volume-medium" : "audio-volume-high"

    // ------------------------------------------------------- network / battery
    readonly property string netType: { const s = st.net || ""; const i = s.indexOf(":"); return i < 0 ? "" : s.slice(0, i); }
    readonly property string netName: { const s = st.net || ""; const i = s.indexOf(":"); return i < 0 ? "" : s.slice(i + 1).replace(/\\:/g, ":"); }
    readonly property string netIcon: st.airplane === "1" ? "network-flightmode-on"
        : netType === "802-11-wireless" ? "network-wireless"
        : netType === "802-3-ethernet" ? "network-wired-activated"
        : netType !== "" ? "network-connect" : "network-disconnect"
    readonly property bool hasBattery: st.bat !== undefined && st.bat !== ""
    readonly property string batteryIcon: hasBattery
        ? "battery-" + ("00" + Math.round(Number(st.bat) / 10) * 10).slice(-3) + (st.charging === "1" ? "-charging" : "")
        : "battery-missing"

    // ------------------------------------------------------------------- exec
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var cbs: ({})
        property int n: 0
        onNewData: (sourceName, data) => {
            const cb = cbs[sourceName];
            delete cbs[sourceName];
            disconnectSource(sourceName);
            if (cb) cb(data["stdout"] || "", data["exit code"]);
        }
        function run(cmd, cb) {
            n += 1;
            const src = cmd + " #eqs" + n;   // unique source -> commands never collapse
            if (cb) cbs[src] = cb;
            connectSource(src);
        }
    }

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    function run(cmd, cb) { exec.run(cmd, cb); }
    function sh(args, cb) { exec.run("sh " + q(scriptPath) + " " + args, cb); }
    function parseList(s) {
        try { const a = JSON.parse(s || "[]"); return Array.isArray(a) ? a : []; } catch (e) { return []; }
    }
    function patch(k, v) { const o = Object.assign({}, st); o[k] = v; st = o; }
    function hold(k) { holds[k] = Date.now() + 4000; }
    function release(k) { delete holds[k]; }

    function refresh() {
        if (refreshing) return;
        refreshing = true;
        sh("state " + q(cfg.darkScheme), out => {
            refreshing = false;
            const o = {};
            out.split("\n").forEach(l => {
                const i = l.indexOf("=");
                if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim();
            });
            const now = Date.now();
            for (const k in holds) {
                if (holds[k] > now && st[k] !== undefined) o[k] = st[k];
            }
            st = o;
        });
        if (expanded) refreshCustom();
    }

    function refreshCustom() {
        customTiles.forEach((t, i) => {
            if (t.stateCmd) sh("check " + q(t.stateCmd), out => {
                const o = Object.assign({}, customState);
                o[i] = out.trim() === "1";
                customState = o;
            });
        });
    }

    Timer { interval: 2500; repeat: true; running: root.expanded; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { interval: 20000; repeat: true; running: !root.expanded; triggeredOnStart: true; onTriggered: root.refresh() }

    // ------------------------------------------------- popup sub-pages (wifi, bt)
    property string page: ""
    property var wifiCache: []
    onExpandedChanged: if (!expanded) page = ""
    readonly property string netHelper: decodeURIComponent(
        Qt.resolvedUrl("../code/net.py").toString().replace(/^file:\/\//, ""))
    function net(args, cb) { run("python3 " + q(netHelper) + " " + args, cb); }
    function openMore(info) {
        if (info.page) page = info.page;
        else if (info.settings) openSettings(info.settings);
    }

    // ---------------------------------------------------------------- actions
    function launch(cmd) {
        if (!cmd) return;
        sh("launch " + q(cmd));
        if (cfg.closeOnLaunch) expanded = false;
    }
    function openSettings(kcm) { launch("systemsettings " + kcm); }
    function configure() {
        expanded = false;
        Plasmoid.internalAction("configure").trigger();
    }
    function powerMenu() { expanded = false; sh("logout"); }

    // Toggle something handled by the script with optimistic UI.
    function flip(k, cmd) {
        const on = st[k] === "1";
        hold(k);
        patch(k, on ? "0" : "1");
        sh(cmd + (on ? " off" : " on"), () => { release(k); refresh(); });
    }

    function toggleMute() {
        if (pa) { pa.toggleMute(); return; }
        hold("mute"); patch("mute", muted ? "0" : "1");
        sh("mute", () => { release("mute"); refresh(); });
    }
    function toggleMic() {
        if (pa) { pa.toggleMic(); return; }
        hold("micmute"); patch("micmute", micMuted ? "0" : "1");
        sh("micmute", () => { release("micmute"); refresh(); });
    }

    property real pendingVol: 0
    property real pendingBright: 0
    Timer { id: volTimer; interval: 70; onTriggered: root.sh("vol " + Math.round(root.pendingVol * 100)) }
    Timer { id: brightTimer; interval: 70; onTriggered: root.sh("brightness " + Math.round(root.pendingBright * 100)) }

    function setVolume(f) {
        f = Math.max(0, Math.min(1, f));
        if (pa) { pa.setVolume(f); return; }
        hold("vol"); patch("vol", String(f));
        pendingVol = f;
        if (!volTimer.running) volTimer.start();
    }
    function setBrightness(f) {
        f = Math.max(0.01, Math.min(1, f));
        hold("bright"); patch("bright", String(Math.round(f * 100)));
        pendingBright = f;
        if (!brightTimer.running) brightTimer.start();
    }

    function toggleCustom(i) {
        const t = customTiles[i];
        if (!t) return;
        const isToggle = !!(t.offCmd || t.stateCmd);
        if (!isToggle) { launch(t.onCmd || ""); return; }
        const on = !!customState[i];
        const c = on ? t.offCmd : t.onCmd;
        const o = Object.assign({}, customState);
        o[i] = !on;
        customState = o;
        if (c) sh("run " + q(c), () => { if (t.stateCmd) refreshCustom(); });
    }

    function toggleTile(key) {
        if (key.startsWith("custom:")) { toggleCustom(parseInt(key.slice(7))); return; }
        switch (key) {
        case "network": openSettings("kcm_networkmanagement"); break;
        case "wifi": flip("wifi", "wifi"); break;
        case "bluetooth": flip("bt", "bt"); break;
        case "airplane": flip("airplane", "airplane"); break;
        case "nightlight": flip("night", "night"); break;
        case "saver": flip("saver", "saver"); break;
        case "darkmode": {
            const on = st.dark === "1";
            hold("dark"); patch("dark", on ? "0" : "1");
            sh("scheme " + q(on ? cfg.lightScheme : cfg.darkScheme), () => { release("dark"); refresh(); });
            break;
        }
        case "dnd": if (notif) notif.toggle(); break;
        case "mic": toggleMic(); break;
        case "screenshot": expanded = false; sh("launch " + q("sleep 0.4; spectacle -r")); break;
        case "settings": launch("systemsettings"); break;
        case "lock": expanded = false; sh("launch " + q("loginctl lock-session")); break;
        }
    }

    // ------------------------------------------------------------- tile info
    function onOff(b) { return b ? i18n("On") : i18n("Off"); }

    function tileInfo(key) {
        const s = st;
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
            const kind = netType === "802-11-wireless" ? i18n("Wi-Fi") : netType === "802-3-ethernet" ? i18n("Ethernet") : i18n("Connected");
            return { label: c ? netName : i18n("Network"), sub: c ? kind : i18n("Not connected"), icon: netIcon,
                     active: c, available: s.nethw === "1", settings: "kcm_networkmanagement",
                     page: s.wifihw === "1" ? "wifi" : "" };
        }
        case "wifi": {
            const on = s.wifi === "1";
            return { label: i18n("Wi-Fi"), sub: on && netType === "802-11-wireless" ? netName : onOff(on),
                     icon: on ? "network-wireless" : "network-wireless-disconnected",
                     active: on, available: s.wifihw === "1", settings: "kcm_networkmanagement", page: "wifi" };
        }
        case "bluetooth":
            return { label: i18n("Bluetooth"), sub: onOff(s.bt === "1"), icon: "network-bluetooth",
                     active: s.bt === "1", available: s.bthw === "1", settings: "kcm_bluetooth", page: "bluetooth" };
        case "airplane":
            return { label: i18n("Airplane mode"), sub: onOff(s.airplane === "1"), icon: "network-flightmode-on",
                     active: s.airplane === "1", available: s.airplanehw === "1", settings: "" };
        case "saver":
            return { label: i18n("Power saver"), sub: onOff(s.saver === "1"), icon: "battery-profile-powersave",
                     active: s.saver === "1", available: s.saverhw === "1", settings: "kcm_powerdevilprofilesconfig" };
        case "nightlight":
            return { label: i18n("Night light"), sub: onOff(s.night === "1"), icon: "redshift-status-on",
                     active: s.night === "1", available: s.night !== undefined, settings: "kcm_nightlight" };
        case "darkmode":
            return { label: i18n("Dark mode"), sub: s.dark === "1" ? i18n("Dark") : i18n("Light"), icon: "weather-clear-night",
                     active: s.dark === "1", available: s.dark !== undefined, settings: "kcm_colors" };
        case "dnd": {
            const on = notif ? notif.active : false;
            return { label: i18n("Do not disturb"), sub: onOff(on), icon: on ? "notifications-disabled" : "notifications",
                     active: on, available: notif !== null, settings: "kcm_notifications" };
        }
        case "mic":
            return { label: i18n("Microphone"), sub: micMuted ? i18n("Muted") : i18n("On"),
                     icon: micMuted ? "microphone-sensitivity-muted" : "audio-input-microphone",
                     active: !micMuted, available: hasMic, settings: "kcm_pulseaudio" };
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

    // ---------------------------------------------------------------- updates
    readonly property string updScript: decodeURIComponent(
        Qt.resolvedUrl("../code/update.sh").toString().replace(/^file:\/\//, ""))
    property string updCurrent: ""
    property string updLatest: ""
    property string updPage: ""
    property string updState: ""     // "", checking, installing, installed, error
    property string updError: ""
    readonly property bool updateAvailable: updLatest !== "" && updCurrent !== "" && versionGreater(updLatest, updCurrent)

    function versionGreater(a, b) {
        const x = String(a).split(".").map(n => parseInt(n) || 0);
        const y = String(b).split(".").map(n => parseInt(n) || 0);
        for (let i = 0; i < Math.max(x.length, y.length); i++) {
            if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) > (y[i] || 0);
        }
        return false;
    }
    function checkUpdates() {
        if (updState === "installing" || updState === "installed") return;
        updState = "checking";
        run("sh " + q(updScript) + " check", out => {
            const o = {};
            out.split("\n").forEach(l => { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim(); });
            updCurrent = o.current || updCurrent;
            updLatest = o.latest || "";
            updPage = o.page || "";
            updError = o.error || "";
            updState = o.error ? "error" : "";
        });
    }
    function installUpdate() {
        updState = "installing";
        // Run a copy so the script isn't replaced while it is running.
        run("t=$(mktemp) && cp " + q(updScript) + " \"$t\" && sh \"$t\" install; rm -f \"$t\"", out => {
            const last = out.trim().split("\n").pop() || "";
            if (last === "ok") { updState = "installed"; }
            else { updState = "error"; updError = last.replace(/^error=/, "") || i18n("Update failed"); }
        });
    }
    function restartPlasma() {
        run("setsid -f sh -c 'sleep 1; systemctl --user restart plasma-plasmashell' >/dev/null 2>&1 </dev/null");
    }
    Timer { interval: 90 * 1000; running: root.cfg.autoCheckUpdates; onTriggered: root.checkUpdates() }
    Timer { interval: 6 * 3600 * 1000; repeat: true; running: root.cfg.autoCheckUpdates; onTriggered: root.checkUpdates() }

    // -------------------------------------------------------- representations
    Plasmoid.icon: cfg.compactIcon || "preferences-system"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    preferredRepresentation: compactRepresentation
    compactRepresentation: CompactRep { qs: root }
    fullRepresentation: FullRep { qs: root }

    toolTipMainText: i18n("Quick Settings")
    toolTipSubText: {
        const parts = [];
        if (netName) parts.push(netName);
        if (hasVolume) parts.push(i18n("Volume %1%", Math.round(volume * 100)) + (muted ? " (" + i18n("muted") + ")" : ""));
        if (hasBattery) parts.push(i18n("Battery %1%", st.bat));
        return parts.join("  ·  ");
    }
}
