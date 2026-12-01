// Wi-Fi networks inside the popup, straight from Plasma's NetworkManager
// module: the list updates live, connecting goes through NetworkManager
// (the password is handed over in-process, never on a command line).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "backends"

ColumnLayout {
    id: pg

    property var qs
    readonly property var nw: qs.nw
    readonly property bool on: qs.wifiOn

    property string selected: ""   // expanded row (unique name)
    property string askPw: ""      // row showing the password box
    // Kept here, not in the row: a re-sort hands the box to another delegate.
    property string pwText: ""
    property string error: ""
    property int shownCount: 0

    spacing: Kirigami.Units.smallSpacing

    function recount() { countTimer.restart(); }
    Timer {
        id: countTimer
        interval: 30
        onTriggered: {
            let n = 0;
            for (let i = 0; i < rows.count; i++) {
                const r = rows.itemAt(i);
                if (r && r.wanted) n++;
            }
            pg.shownCount = n;
        }
    }

    Connections {
        target: pg.nw
        function onActivationFailed(path, message) {
            pg.error = message || i18n("Could not connect");
        }
    }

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
    // Shown as a pill on the connected network's row (VPN rows show a quality pill).
    readonly property bool online: qs.netType !== ""
    Pinger { id: netPing; visible: false; qs: pg.qs; host: "1.1.1.1"; running: pg.online }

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
    Timer { id: wanDelay; interval: 1200; onTriggered: if (pg.wifiDev) pg.readWan() }
    onWifiDevChanged: { lanIp = ""; freq = 0; readWifi(); refreshWan(); }
    Connections {
        target: pg.qs
        function onVpnNameChanged() { pg.refreshWan(); }
        function onNetNameChanged() { pg.refreshWan(); }
    }
    // Roaming and DHCP can change things while the page stays open.
    Timer { interval: 15000; repeat: true; running: pg.wifiDev !== ""; onTriggered: pg.readWifi() }
    Timer { interval: 30000; repeat: true; running: pg.wifiDev !== ""; onTriggered: pg.readWan() }

    // Not during the slide-in: the scan's model updates would cost it frames.
    Timer { interval: 350; running: true; onTriggered: if (pg.on) pg.scan() }
    onOnChanged: if (on) scan()

    PageHeader {
        Layout.fillWidth: true
        title: i18n("Wi-Fi")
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
                                                   && !model.Duplicate && ssid !== ""
                    readonly property bool active: connState === pg.nw.activated
                    readonly property bool known: itemType === pg.nw.savedItem
                    readonly property bool secure: !pg.nw.isOpen(securityType)
                    readonly property string bars: strength > 80 ? "100" : strength > 60 ? "80" : strength > 40 ? "60" : strength > 20 ? "40" : "20"
                    readonly property var net: ({ itemType: model.ItemType, connectionPath: model.ConnectionPath || "",
                                                  devicePath: model.DevicePath || "", specificPath: model.SpecificPath || "" })

                    visible: wanted
                    onWantedChanged: pg.recount()

                    qs: pg.qs
                    icon: "network-wireless-" + bars + (secure ? "-locked" : "")
                    title: ssid
                    highlighted: active
                    badge: active ? netPing.text : ""
                    badgeLevel: netPing.level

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
                                label: i18n("WAN IP")
                                value: pg.wanIp
                                placeholder: pg.wanFailed ? i18n("unavailable") : "…"
                            }
                        }
                    }
                    open: pg.selected === uniqueName
                    busy: connState === pg.nw.activating || connState === pg.nw.deactivating
                    subtitle: connState === pg.nw.activating ? i18n("Connecting…")
                            : connState === pg.nw.deactivating ? i18n("Disconnecting…")
                            : active ? i18n("Connected")
                            : known ? i18n("Saved")
                            : secure ? i18n("Secured") : i18n("Open")

                    function connectNow(pw) {
                        pg.error = "";
                        if (!known && pg.nw.isEnterprise(securityType)) {
                            pg.qs.openSettings("kcm_networkmanagement");
                            return;
                        }
                        pg.nw.connectTo(net, pw);
                        pg.pwText = "";
                        pg.askPw = "";
                        pg.selected = "";
                    }

                    onClicked: {
                        pg.error = "";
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
                                    if (text.length > 0) row.connectNow(text);
                                }
                                Keys.onReturnPressed: event => submit(event)
                                Keys.onEnterPressed: event => submit(event)
                            }
                            Item { visible: !pw.visible; Layout.fillWidth: true }
                            PC3.ToolButton {
                                visible: row.known && !row.active
                                icon.name: "edit-delete"
                                PC3.ToolTip.text: i18n("Forget this network")
                                PC3.ToolTip.visible: hovered
                                onClicked: { pg.nw.forget(row.net); pg.selected = ""; }
                            }
                            PC3.Button {
                                enabled: !row.busy && (!pw.visible || pw.text.length > 0)
                                text: row.active ? i18n("Disconnect") : i18n("Connect")
                                onClicked: row.active ? pg.nw.disconnectFrom(row.net)
                                                      : row.connectNow(pw.visible ? pw.text : "")
                            }
                        }
                    }
                }
            }

            PC3.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                visible: !pg.on || pg.shownCount === 0
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.7
                text: !pg.on ? i18n("Wi-Fi is off")
                    : pg.scanning ? i18n("Looking for networks…")
                    : i18n("No networks found")
            }
        }
    }

    // ---- VPN profiles, fixed at the bottom (they work on any connection,
    // so they stay here even with Wi-Fi off). Click a row to switch it.
    // Collapsed by default: then only connected (or connecting) VPNs show.
    property int vpnCount: 0
    property int vpnLive: 0            // connected or busy
    property bool vpnOpen: false
    Timer {
        id: vpnCountTimer
        interval: 30
        // start(), never restart(): with many networks the model changes all
        // the time, and a restarting timer would never get to count.
        onTriggered: {
            let n = 0, live = 0;
            for (let i = 0; i < vpnRows.count; i++) {
                const r = vpnRows.itemAt(i);
                if (r && r.wanted) { n++; if (r.active || r.busy) live++; }
            }
            pg.vpnCount = n;
            pg.vpnLive = live;
        }
    }

    // Safety net: recount now and then while the page is open.
    Timer { interval: 1500; repeat: true; running: true; onTriggered: vpnCountTimer.start() }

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
            id: vpnRows
            model: pg.nw.model
            onCountChanged: vpnCountTimer.start()

            // The model holds every network; only VPN entries get a real row,
            // the rest stay an empty Item so the list isn't built twice.
            delegate: Item {
                id: vrow
                readonly property int connState: model.ConnectionState
                readonly property bool wanted: pg.nw.isVpn(model.Type, model.ConnectionIcon || "")
                                               && !model.Duplicate && !!model.ConnectionPath
                readonly property bool active: connState === pg.nw.activated
                readonly property bool busy: connState === pg.nw.activating || connState === pg.nw.deactivating
                readonly property string name: model.Name || ""
                readonly property string uuid: model.Uuid || ""

                // Address to ping through this VPN; looked up once it's up,
                // and retried while nothing in the tunnel answers.
                property string pingIp: ""
                property bool pingNone: false
                property bool resolving: false
                function resolvePing() {
                    if (!wanted || !active || !uuid || resolving)
                        return;
                    resolving = true;
                    vexec.run("sh " + pg.qs.q(pg.qs.scriptPath) + " vpnip " + pg.qs.q(uuid), out => {
                        vrow.resolving = false;
                        if (!vrow.active)
                            return;
                        const m = /^ip=([\d.]+)/m.exec(out);
                        vrow.pingIp = m ? m[1] : "";
                        vrow.pingNone = !m;
                    });
                }
                Exec { id: vexec }
                function net() {
                    return { itemType: model.ItemType, connectionPath: model.ConnectionPath || "",
                             devicePath: model.DevicePath || "", specificPath: model.SpecificPath || "" };
                }

                // Folded: only the VPNs that are on (or switching) stay visible.
                visible: wanted && (pg.vpnOpen || active || busy)
                Layout.fillWidth: true
                implicitHeight: rowL.item ? rowL.item.implicitHeight : 0
                onWantedChanged: vpnCountTimer.start()
                onActiveChanged: {
                    vpnCountTimer.start();
                    pingIp = "";
                    pingNone = false;
                    // Connected: fold the list again, leaving just this one.
                    if (active) pg.vpnOpen = false;
                }
                onBusyChanged: vpnCountTimer.start()
                Component.onCompleted: vpnCountTimer.start()

                Loader {
                    id: rowL
                    width: parent.width
                    active: vrow.wanted
                    sourceComponent: ListRow {
                        qs: pg.qs
                        icon: "network-vpn"
                        Timer {
                            interval: vrow.pingNone ? 10000 : 1000
                            repeat: true
                            running: vrow.active && vrow.pingIp === ""
                            onTriggered: vrow.resolvePing()
                        }
                        Pinger { id: vpnPing; visible: false; qs: pg.qs; host: vrow.pingIp; running: vrow.active }
                        title: vrow.name
                        highlighted: vrow.active
                        // Connection quality, measured by pinging into the tunnel.
                        readonly property string quality: vrow.pingNone ? "none" : vpnPing.quality
                        badge: !vrow.active ? "" : quality === "good" ? i18n("Good")
                             : quality === "fair" ? i18n("Fair") : quality === "bad" ? i18n("Poor")
                             : quality === "none" ? i18n("None") : "…"
                        badgeLevel: quality || "none"
                        busy: vrow.busy
                        subtitle: vrow.connState === pg.nw.activating ? i18n("Connecting…")
                                : vrow.connState === pg.nw.deactivating ? i18n("Disconnecting…")
                                : vrow.active ? i18n("Connected") : i18n("Not connected")

                        onClicked: {
                            if (vrow.busy)
                                return;
                            pg.error = "";
                            if (vrow.active) pg.nw.disconnectFrom(vrow.net());
                            else pg.nw.connectVpn(vrow.net());
                        }
                    }
                }
            }
        }
    }

    PC3.Label {
        Layout.fillWidth: true
        visible: pg.error.length > 0
        text: pg.error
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
            enabled: pg.on && !pg.scanning
            onClicked: pg.scan()
        }
        Item { Layout.fillWidth: true }
        PC3.ToolButton {
            icon.name: "configure"
            text: i18n("More Wi-Fi settings")
            onClicked: pg.qs.openSettings("kcm_networkmanagement")
        }
    }
}
