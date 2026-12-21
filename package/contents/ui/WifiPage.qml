// Wi-Fi networks inside the popup, straight from Plasma's NetworkManager
// module: the list updates live, connecting goes through NetworkManager
// (the password is handed over in-process, never on a command line).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import "backends"

ColumnLayout {
    id: pg

    property var qs
    readonly property var nw: qs.nw
    // Without a Wi-Fi adapter this page only has the cable(s) and the VPNs.
    readonly property bool wifiHw: qs.wifiHw
    readonly property bool on: wifiHw && qs.wifiOn

    property string selected: ""   // expanded row (unique name)
    property string askPw: ""      // row showing the password box
    // Kept here, not in the row: a re-sort hands the box to another delegate.
    property string pwText: ""
    property int shownCount: 0

    // ---- Right-click menu on a network row: connect/disconnect and forget
    // without having to connect or open the row first.
    // ---- "Are you sure?" before joining a network with a red label.
    property var riskRow: null
    property string riskPw: ""
    function confirmRisk(r, pw) {
        riskRow = r;
        riskPw = pw || "";
        riskDlg.open();
    }
    PC3.Popup {
        id: riskDlg
        modal: true
        focus: true
        width: Math.min(pg.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 20)
        x: Math.round((pg.width - width) / 2)
        y: Math.round((pg.height - height) / 3)
        padding: Kirigami.Units.largeSpacing
        onClosed: { pg.riskRow = null; pg.riskPw = ""; }
        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing
            RowLayout {
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    source: "dialog-warning"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    Layout.alignment: Qt.AlignTop
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    Kirigami.Heading {
                        Layout.fillWidth: true
                        level: 4
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: pg.riskRow ? i18n("Connect to %1?", pg.riskRow.ssid) : ""
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.85
                        text: !pg.riskRow ? ""
                            : (pg.riskRow.badgeTip + ". ")
                              + (pg.riskRow.twin ? i18n("Others may be able to see what you send. Only continue if you trust this network.")
                                                 : i18n("Others nearby may be able to read your traffic."))
                    }
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                PC3.Button {
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                    focus: true
                    onClicked: riskDlg.close()
                }
                PC3.Button {
                    text: i18n("Connect anyway")
                    icon.name: "network-connect"
                    onClicked: {
                        const r = pg.riskRow, pw = pg.riskPw;
                        riskDlg.close();
                        if (r) r.connectNow(pw, true);
                    }
                }
            }
        }
    }

    property var menuRow: null
    function openMenu(r, x, y) {
        menuRow = r;
        netMenu.visualParent = r;
        netMenu.open(x, y);
    }
    PlasmaExtras.Menu {
        id: netMenu
        PlasmaExtras.MenuItem {
            readonly property var r: pg.menuRow
            text: !r ? "" : r.connecting ? i18n("Cancel") : r.active ? i18n("Disconnect") : i18n("Connect")
            icon: !r ? "" : r.active || r.connecting ? "network-disconnect" : "network-connect"
            onClicked: {
                if (!r) return;
                if (r.connecting) { pg.nw.stop(r.net); return; }
                if (r.active) { pg.nw.disconnectFrom(r.net); return; }
                // Needs a password first: open the row with the password box.
                if (r.secure && !r.known && !pg.nw.isEnterprise(r.securityType)) {
                    pg.nw.lastError = "";
                    pg.pwText = "";
                    pg.selected = r.uniqueName;
                    pg.askPw = r.uniqueName;
                    return;
                }
                r.connectNow("");
            }
        }
        PlasmaExtras.MenuItem {
            visible: !!pg.menuRow && pg.menuRow.known
            text: i18n("Forget this network")
            icon: "edit-delete"
            onClicked: {
                const r = pg.menuRow;
                if (!r) return;
                if (pg.selected === r.uniqueName) pg.selected = "";
                pg.nw.forget(r.net);
            }
        }
        PlasmaExtras.MenuItem {
            text: i18n("Network settings…")
            icon: "configure"
            onClicked: pg.qs.openSettings("kcm_networkmanagement")
        }
    }

    spacing: Kirigami.Units.smallSpacing

    function recount() { countTimer.restart(); }
    Timer {
        id: countTimer
        interval: 30
        onTriggered: {
            let n = 0;
            const sec = {};
            for (let i = 0; i < rows.count; i++) {
                const r = rows.itemAt(i);
                if (r && r.wanted) n++;
                // Every secured name, also saved profiles out of range and
                // hidden duplicates: an open network using one is suspicious.
                if (r && r.ssid && r.type === pg.nw.wirelessType && r.secure)
                    sec[r.ssid] = true;
            }
            pg.shownCount = n;
            if (JSON.stringify(sec) !== JSON.stringify(pg.secureSsids))
                pg.secureSsids = sec;
            if (!secTimer.running) secTimer.start();
        }
    }

    // ---- Security details the network model doesn't give (WPA1 on saved
    // networks, TKIP-only): read from the last scan, at most every few seconds.
    property var secureSsids: ({})
    property var scanWeak: ({})        // ssid -> "WPA" / "TKIP"
    property var scanGen: ({})         // ssid -> 6 / 7 (Wi-Fi generation)
    // iw writes non-ASCII bytes as \xNN.
    function unescapeSsid(s) {
        if (s.indexOf("\\x") < 0) return s;
        try { return decodeURIComponent(s.replace(/%/g, "%25").replace(/\\x([0-9a-fA-F]{2})/g, "%$1")); }
        catch (e) { return s; }
    }
    Timer { id: secTimer; interval: 3000; onTriggered: pg.readSecurity() }
    function readSecurity() {
        if (!on) return;
        sh("wifisec", out => {
            const m = {}, gen = {};
            out.split("\n").forEach(l => {
                const t = l.indexOf("\t");
                if (t <= 0) return;
                const k = l.slice(0, t), name = l.slice(t + 1);
                if (k[0] === "G") gen[pg.unescapeSsid(name)] = parseInt(k.slice(1));
                else m[name] = k;
            });
            if (JSON.stringify(m) !== JSON.stringify(pg.scanWeak))
                pg.scanWeak = m;
            if (JSON.stringify(gen) !== JSON.stringify(pg.scanGen))
                pg.scanGen = gen;
        });
    }
    Component.onCompleted: { readSecurity(); refreshWan(); }

    // NetworkManager rate-limits scans (and Plasma skips a scan that came
    // too soon after the last one), so "scanning" can stay false or flip
    // back almost at once. Show the bar for a moment on every request anyway.
    function scan() { nw.rescan(); scanHold.restart(); }
    Timer { id: scanHold; interval: 2500 }
    readonly property bool scanning: on && (nw.scanning || scanHold.running)

    // The page's own runner, so answers still under way when it closes are
    // dropped instead of landing on a destroyed page.
    Exec { id: exec }
    function sh(args, cb) { exec.run("sh " + qs.q(qs.scriptPath) + " " + args, cb); }

    // ---- Latency: ping 1.1.1.1 while this page is open and you're online.
    // Shown as a pill on the row of the connection the internet goes through (VPN rows show a quality pill).
    readonly property bool online: qs.netType !== ""
    Pinger { id: netPing; visible: false; qs: pg.qs; host: "1.1.1.1"; altHost: "2606:4700:4700::1111"; running: pg.online }

    // ---- Details of the connected network: LAN/WAN address and band.
    property string wifiDev: ""        // interface of the connected Wi-Fi
    property string lanIp: ""
    property string wanIp: ""
    property bool wanFailed: false
    property int freq: 0               // MHz
    property int wanSerial: 0
    readonly property string band: freq <= 0 ? "" : freq < 3000 ? "2.4 GHz" : freq < 5925 ? "5 GHz"
                                 : freq < 7125 ? "6 GHz" : "60 GHz"
    function readWifi() {
        const dev = wifiDev;
        if (!dev)
            return;
        sh("wifiinfo " + qs.q(dev), out => {
            if (dev !== pg.wifiDev)
                return;
            const lan = /^lan=(.*)$/m.exec(out), f = /^freq=(\d+)/m.exec(out);
            pg.lanIp = lan ? lan[1] : "";
            pg.freq = f ? parseInt(f[1]) : 0;
        });
    }
    function readWan() {
        const n = ++wanSerial;      // only the newest answer counts
        sh("wanip", out => {
            if (n !== pg.wanSerial)
                return;
            const m = /^wan=([0-9a-fA-F.:]+)/m.exec(out);
            pg.wanIp = m ? m[1] : "";
            pg.wanFailed = !m;
        });
    }
    // The route changes with the network and with a VPN, so ask again then,
    // after a moment for addresses and routes to settle.
    function refreshWan() { wanSerial++; wanIp = ""; wanFailed = false; wanDelay.restart(); }
    Timer { id: wanDelay; interval: 1200; onTriggered: if (pg.online) pg.readWan() }
    onWifiDevChanged: { lanIp = ""; freq = 0; readWifi(); }
    Connections {
        target: pg.qs
        function onVpnNameChanged() { pg.refreshWan(); }
        function onNetNameChanged() { pg.refreshWan(); }
        function onNetTypeChanged() { pg.refreshWan(); }
    }
    // Roaming and DHCP can change things while the page stays open.
    Timer { interval: 15000; repeat: true; running: pg.wifiDev !== ""; onTriggered: pg.readWifi() }
    Timer { interval: 30000; repeat: true; running: pg.online; onTriggered: pg.readWan() }

    // Not during the slide-in: the scan's model updates would cost it frames.
    Timer { interval: 350; running: true; onTriggered: if (pg.on) pg.scan() }
    onOnChanged: if (on) scan()

    PageHeader {
        Layout.fillWidth: true
        title: pg.wifiHw ? i18n("Wi-Fi") : i18n("Network")
        showSwitch: pg.wifiHw
        checked: pg.on
        onBack: pg.qs.page = ""
        onToggled: pg.qs.toggleTile("wifi")
    }

    ScanBar {
        Layout.fillWidth: true
        running: pg.scanning
        color: pg.qs.accent
    }

    PC3.ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        // Rows always fit the width; never show a horizontal bar.
        PC3.ScrollBar.horizontal.policy: PC3.ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: 2

            Timer {
                id: devTimer
                interval: 0
                onTriggered: {
                    let dev = "";
                    for (let i = 0; i < rows.count && !dev; i++) {
                        const r = rows.itemAt(i);
                        if (r) dev = r.device;
                    }
                    pg.wifiDev = dev;
                }
            }

            // ---- Network cables, above the Wi-Fi networks.
            Repeater {
                model: pg.nw.wired

                delegate: ListRow {
                    id: wrow
                    readonly property int connState: model.connState
                    readonly property string device: model.device
                    readonly property bool active: connState === pg.nw.activated
                    readonly property bool connecting: connState === pg.nw.activating
                    readonly property bool main: active && device === pg.nw.netDevice
                    readonly property var net: ({ itemType: model.itemType, connectionPath: model.path,
                                                  devicePath: model.devicePath, specificPath: model.specificPath,
                                                  uuid: model.uuid, ssid: "" })
                    property string lan: ""
                    readonly property string lanDev: active ? device : ""
                    onLanDevChanged: { lan = ""; readLan(); }
                    function readLan() {
                        const dev = lanDev;
                        if (dev)
                            wexec.run("sh " + pg.qs.q(pg.qs.scriptPath) + " wifiinfo " + pg.qs.q(dev), out => {
                                const m = /^lan=(.*)$/m.exec(out || "");
                                if (dev === wrow.lanDev) wrow.lan = m ? m[1] : "";
                            });
                    }
                    Item {
                        visible: false
                        Exec { id: wexec }
                        Timer { interval: 15000; repeat: true; running: wrow.lanDev !== ""; onTriggered: wrow.readLan() }
                    }

                    qs: pg.qs
                    icon: active ? "network-wired-activated" : "network-wired"
                    title: model.name || i18n("Ethernet")
                    highlighted: active
                    badge: main ? netPing.text : ""
                    badgeLevel: netPing.level
                    badgeTip: i18n("Delay to the internet (ping)")
                    actionIcon: main ? Qt.resolvedUrl("../icons/speedtest.svg") : ""
                    actionTip: i18n("Speedtest")
                    onActionClicked: pg.qs.page = "speedtest"
                    busy: connecting || connState === pg.nw.deactivating
                    cancellable: connecting
                    onCancel: pg.nw.stop(net)
                    subtitle: (connecting ? i18n("Connecting…")
                             : connState === pg.nw.deactivating ? i18n("Disconnecting…")
                             : active ? i18n("Connected") : i18n("Not connected"))
                             + (device ? "  ·  " + device : "")
                    details: active ? wiredDetails : null
                    Component {
                        id: wiredDetails
                        ColumnLayout {
                            spacing: 0
                            CopyRow { label: i18n("LAN IP"); value: wrow.lan }
                            CopyRow {
                                visible: wrow.main
                                label: i18n("WAN IP")
                                value: pg.wanIp
                                placeholder: pg.wanFailed ? i18n("unavailable") : "…"
                            }
                        }
                    }
                    readonly property string rowKey: "wired:" + model.key
                    open: pg.selected === rowKey
                    onClicked: {
                        pg.nw.lastError = "";
                        pg.selected = open ? "" : rowKey;
                    }
                    Item { Layout.fillWidth: true }
                    PC3.Button {
                        enabled: !wrow.busy
                        text: wrow.active ? i18n("Disconnect") : i18n("Connect")
                        onClicked: {
                            pg.selected = "";
                            if (wrow.active) pg.nw.disconnectFrom(wrow.net);
                            else pg.nw.connectTo(wrow.net);
                        }
                    }
                }
            }
            Repeater {
                id: rows
                model: pg.on ? pg.nw.model : null
                onCountChanged: { pg.recount(); devTimer.start(); }

                delegate: ListRow {
                    id: row
                    readonly property int itemType: model.ItemType
                    readonly property int type: model.Type
                    readonly property string ssid: model.Ssid || ""
                    readonly property int strength: model.Signal || 0
                    readonly property int securityType: model.SecurityType
                    readonly property int connState: model.ConnectionState
                    readonly property string uniqueName: model.ItemUniqueName || ""

                    readonly property bool wanted: type === pg.nw.wirelessType && itemType !== pg.nw.unavailableItem
                                                   // With two Wi-Fi adapters the connected one can be the duplicate.
                                                   && (!model.Duplicate || active) && ssid !== ""
                    readonly property bool active: connState === pg.nw.activated
                    readonly property bool connecting: connState === pg.nw.activating
                    readonly property bool known: itemType === pg.nw.savedItem
                    readonly property bool secure: !pg.nw.isOpen(securityType, known)
                    readonly property string weak: pg.nw.weakness(securityType, known, pg.scanWeak[ssid] || "")
                    // Open, never used here, but the same name is also a secured network:
                    // a classic fake hotspot.
                    readonly property bool twin: !secure && !known && !pg.nw.isOwe(securityType) && !!pg.secureSsids[ssid]
                    onSecureChanged: pg.recount()
                    // Pills: only interesting for the network you're on.
                    readonly property int gen: pg.scanGen[ssid] || 0
                    tag: active && gen >= 6 ? "Wi-Fi " + gen : ""
                    tagTip: gen >= 7 ? i18n("Wi-Fi 7: newest standard, fastest and lowest delay")
                          : i18n("Wi-Fi 6: modern standard, faster and better on busy networks")
                    readonly property string secPill: !active ? "" : pg.nw.isWpa3(securityType) ? "wpa3"
                                                    : pg.nw.isOwe(securityType) ? "owe" : ""
                    pillIcon: secPill ? Qt.resolvedUrl("../icons/sec-" + secPill + ".svg") : ""
                    pillTip: secPill === "wpa3" ? i18n("WPA3: the strongest Wi-Fi security")
                           : secPill === "owe" ? i18n("Open network, but your connection is still encrypted") : ""
                    readonly property string bars: strength > 80 ? "100" : strength > 60 ? "80" : strength > 40 ? "60" : strength > 20 ? "40" : "20"
                    readonly property var net: ({ itemType: model.ItemType, connectionPath: model.ConnectionPath || "",
                                                  devicePath: model.DevicePath || "", specificPath: model.SpecificPath || "",
                                                  uuid: model.Uuid || "", ssid: model.Ssid || "" })

                    visible: wanted
                    onWantedChanged: pg.recount()

                    qs: pg.qs
                    icon: "network-wireless-" + bars + (secure ? "-locked" : "")
                    title: ssid
                    highlighted: active
                    // Not when the internet goes through a cable instead.
                    readonly property bool main: active && pg.qs.netType === "wifi"
                                                 && (model.DeviceName || "") === pg.nw.netDevice
                    badge: main ? netPing.text : active ? "" : twin ? i18n("Suspicious") : weak
                    badgeLevel: active ? netPing.level : "bad"
                    actionIcon: main ? Qt.resolvedUrl("../icons/speedtest.svg") : ""
                    actionTip: i18n("Speedtest")
                    onActionClicked: pg.qs.page = "speedtest"
                    badgeTip: active ? i18n("Delay to the internet (ping)")
                            : twin ? i18n("Open network with the name of a secured one: may be a fake hotspot")
                            : weak === "WEP" ? i18n("WEP: outdated, can be cracked in minutes")
                            : weak === "TKIP" ? i18n("TKIP: outdated encryption, easy to attack")
                            : weak === "WPA" ? i18n("WPA (first version): outdated, easy to attack") : ""

                    readonly property string device: wanted && active ? model.DeviceName || "" : ""
                    onDeviceChanged: devTimer.start()
                    Component.onCompleted: if (device) devTimer.start()

                    details: active ? wifiDetails : null
                    Component {
                        id: wifiDetails
                        ColumnLayout {
                            spacing: 0
                            PC3.Label {
                                Layout.fillWidth: true
                                Layout.bottomMargin: Kirigami.Units.smallSpacing
                                opacity: 0.8
                                font: Kirigami.Theme.smallFont
                                text: i18n("Signal %1%", row.strength) + (pg.band ? "  ·  " + pg.band : "")
                            }
                            CopyRow { label: i18n("LAN IP"); value: pg.lanIp }
                            CopyRow {
                                visible: row.main
                                label: i18n("WAN IP")
                                value: pg.wanIp
                                placeholder: pg.wanFailed ? i18n("unavailable") : "…"
                            }
                        }
                    }
                    open: pg.selected === uniqueName
                    busy: connecting || connState === pg.nw.deactivating
                    cancellable: connecting
                    onCancel: pg.nw.stop(net)
                    subtitle: (connState === pg.nw.activating ? i18n("Connecting…")
                            : connState === pg.nw.deactivating ? i18n("Disconnecting…")
                            : active ? i18n("Connected")
                            : known ? i18n("Saved")
                            : twin ? i18n("Open copy of a secured network")
                            : weak ? "" : secure ? i18n("Secured")
                            : pg.nw.isOwe(securityType) ? i18n("Open, encrypted") : i18n("Open"))
                            + (!weak ? "" : (known || active || connState === pg.nw.activating
                                             || connState === pg.nw.deactivating ? "  ·  " : "")
                                            + i18nc("%1 is WEP or WPA", "Outdated security (%1)", weak))

                    // confirmed: the user said "connect anyway" to the warning.
                    function connectNow(pw, confirmed) {
                        if (!known && pg.nw.isEnterprise(securityType)) {
                            pg.qs.openSettings("kcm_networkmanagement");
                            return;
                        }
                        // A red label on a network you haven't used yet: ask first.
                        // Saved networks don't ask, you chose those before.
                        if (!confirmed && !known && !active && (twin || weak)) {
                            pg.confirmRisk(row, pw);
                            return;
                        }
                        pg.nw.connectTo(net, pw);
                        pg.pwText = "";
                        pg.askPw = "";
                        pg.selected = "";
                    }

                    onContextMenu: (x, y) => pg.openMenu(row, x, y)

                    onClicked: {
                        pg.nw.lastError = "";
                        pg.pwText = "";
                        if (open) { pg.selected = ""; return; }
                        pg.selected = uniqueName;
                        pg.askPw = (secure && !known && !active && !pg.nw.isEnterprise(securityType)) ? uniqueName : "";
                    }

                    // Only built for the open row; with many networks, building
                    // these for every row made the page slow to open.
                    Loader {
                        Layout.fillWidth: true
                        active: row.open
                        visible: active
                        sourceComponent: RowLayout {
                            spacing: Kirigami.Units.smallSpacing

                            PC3.TextField {
                                id: pw
                                visible: pg.askPw === row.uniqueName
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                placeholderText: i18n("Password")
                                function restore() {
                                    text = visible ? pg.pwText : "";
                                    if (visible) forceActiveFocus();
                                }
                                onVisibleChanged: restore()
                                Component.onCompleted: Qt.callLater(restore)
                                onTextEdited: pg.pwText = text
                                // Not onAccepted: that lets Return through to the
                                // row, which would open it again.
                                function submit(event) {
                                    event.accepted = true;
                                    if (text.length >= pg.nw.minPassword(row.securityType)) row.connectNow(text);
                                }
                                Keys.onReturnPressed: event => submit(event)
                                Keys.onEnterPressed: event => submit(event)
                            }
                            Item { visible: !pw.visible; Layout.fillWidth: true }
                            PC3.ToolButton {
                                visible: row.known
                                icon.name: "edit-delete"
                                PC3.ToolTip.text: i18n("Forget this network")
                                PC3.ToolTip.visible: hovered
                                onClicked: { pg.nw.forget(row.net); pg.selected = ""; }
                            }
                            PC3.Button {
                                enabled: row.connecting || row.active
                                         || (!row.busy && (!pw.visible || pw.text.length >= pg.nw.minPassword(row.securityType)))
                                text: row.connecting ? i18n("Cancel") : row.active ? i18n("Disconnect") : i18n("Connect")
                                onClicked: row.connecting ? pg.nw.stop(row.net)
                                         : row.active ? pg.nw.disconnectFrom(row.net)
                                         : row.connectNow(pw.visible ? pw.text : "")
                            }
                        }
                    }
                }
            }

            PC3.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                visible: pg.wifiHw ? !pg.on || pg.shownCount === 0 : pg.nw.wired.count === 0
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.7
                text: !pg.wifiHw ? i18n("Not connected")
                    : pg.nw.wifiBlocked ? i18n("Wi-Fi is blocked by a hardware switch")
                    : !pg.on ? i18n("Wi-Fi is off")
                    : pg.scanning ? i18n("Looking for networks…")
                    : i18n("No networks found")
            }
        }
    }

    // ---- VPN profiles, fixed at the bottom (they work on any connection,
    // so they stay here even with Wi-Fi off). Click a row to switch it.
    // Collapsed by default: then only connected (or connecting) VPNs show.
    readonly property int vpnCount: nw.vpns.count
    readonly property int vpnLive: nw.vpnLive
    property bool vpnOpen: false

    ColumnLayout {
        Layout.fillWidth: true
        // Never squeezed away by a long network list above it.
        Layout.minimumHeight: implicitHeight
        visible: pg.vpnCount > 0
        spacing: 2

        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Kirigami.Theme.textColor; opacity: 0.1 }
        // Header: click to fold out all profiles
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: vpnHead.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Math.min(Plasmoid.configuration.cornerRadius, 12)
            color: vpnHeadMa.containsMouse ? pg.qs.tileBg : "transparent"
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

            RowLayout {
                id: vpnHead
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: Kirigami.Units.smallSpacing; rightMargin: Kirigami.Units.smallSpacing }
                spacing: Kirigami.Units.smallSpacing
                PC3.Label {
                    text: i18n("VPN")
                    font.weight: Font.DemiBold
                    opacity: 0.8
                }
                PC3.Label {
                    Layout.fillWidth: true
                    opacity: 0.6
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideRight
                    text: pg.vpnLive > 0 ? i18np("1 connected", "%1 connected", pg.vpnLive)
                                         : i18np("1 profile", "%1 profiles", pg.vpnCount)
                }
                Kirigami.Icon {
                    source: "arrow-down"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    rotation: pg.vpnOpen ? 180 : 0
                    Behavior on rotation { RotationAnimator { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                }
            }
            MouseArea {
                id: vpnHeadMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pg.vpnOpen = !pg.vpnOpen
            }
        }

        Repeater {
            model: pg.nw.vpns

            delegate: ListRow {
                id: vrow
                readonly property int connState: model.connState
                readonly property bool active: connState === pg.nw.activated
                readonly property bool connecting: connState === pg.nw.activating

                // Address to ping through this VPN; looked up once it's up,
                // and retried while nothing in the tunnel answers.
                property string pingIp: ""
                property bool pingNone: false
                property bool resolving: false
                function resolvePing() {
                    if (!active || resolving)
                        return;
                    resolving = true;
                    vexec.run("sh " + pg.qs.q(pg.qs.scriptPath) + " vpnip " + pg.qs.q(model.uuid), out => {
                        vrow.resolving = false;
                        if (!vrow.active)
                            return;
                        const m = /^ip=([\d.]+)/m.exec(out);
                        vrow.pingIp = m ? m[1] : "";
                        vrow.pingNone = !m;
                    });
                }
                function net() {
                    return { connectionPath: model.path, devicePath: model.devicePath,
                             specificPath: model.specificPath, uuid: model.uuid };
                }
                Item {
                    visible: false
                    Exec { id: vexec }
                    Timer {
                        interval: vrow.pingNone ? 10000 : 1000
                        repeat: true
                        running: vrow.active && vrow.pingIp === ""
                        onTriggered: vrow.resolvePing()
                    }
                    Pinger { id: vpnPing; qs: pg.qs; host: vrow.pingIp; running: vrow.active }
                }
                onActiveChanged: {
                    pingIp = "";
                    pingNone = false;
                    // Connected: fold the list again, leaving just this one.
                    if (active) pg.vpnOpen = false;
                }

                // Folded: only the VPNs that are on (or switching) stay visible.
                visible: pg.vpnOpen || active || busy
                qs: pg.qs
                icon: "network-vpn"
                title: model.name
                highlighted: active
                // Connection quality, measured by pinging into the tunnel.
                readonly property string quality: pingNone ? "none" : vpnPing.quality
                badge: !active ? "" : quality === "good" ? i18n("Good")
                     : quality === "fair" ? i18n("Fair") : quality === "bad" ? i18n("Poor")
                     : quality === "none" ? i18n("None") : "…"
                badgeLevel: quality || "none"
                busy: connecting || connState === pg.nw.deactivating
                cancellable: connecting
                onCancel: pg.nw.stop(net())
                subtitle: connecting ? i18n("Connecting…")
                        : connState === pg.nw.deactivating ? i18n("Disconnecting…")
                        : active ? i18n("Connected") : i18n("Not connected")

                // While busy a click does nothing: the stop button cancels.
                onClicked: {
                    if (busy)
                        return;
                    if (active) pg.nw.stop(net());
                    else pg.nw.connectVpn(net());
                }
            }
        }
    }

    PC3.Label {
        Layout.fillWidth: true
        visible: text.length > 0
        text: pg.nw.lastError
        textFormat: Text.PlainText
        color: Kirigami.Theme.negativeTextColor
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
    }

    RowLayout {
        Layout.fillWidth: true
        PC3.ToolButton {
            icon.name: "view-refresh"
            text: i18n("Rescan")
            visible: pg.wifiHw
            enabled: pg.on && !pg.scanning
            onClicked: pg.scan()
        }
        Item { Layout.fillWidth: true }
        PC3.ToolButton {
            icon.name: "configure"
            text: pg.wifiHw ? i18n("More Wi-Fi settings") : i18n("Network settings…")
            onClicked: pg.qs.openSettings("kcm_networkmanagement")
        }
    }
}
