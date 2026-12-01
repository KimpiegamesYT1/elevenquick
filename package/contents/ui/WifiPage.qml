// Wi-Fi networks inside the popup, straight from Plasma's NetworkManager
// module: the list updates live, connecting goes through NetworkManager
// (the password is handed over in-process, never on a command line).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: pg

    property var qs
    readonly property var nw: qs.nw
    readonly property bool on: qs.wifiOn

    property string selected: ""   // expanded row (unique name)
    property string askPw: ""      // row showing the password box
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

    // ---- Latency: ping 1.1.1.1 once a second while this page is open and
    // you're online. Shown as a pill on the connected network's row.
    property real pingMs: -1          // -1 = no answer yet
    property bool pingLost: false
    property bool pingBusy: false
    readonly property bool online: qs.netType !== ""
    readonly property string pingText: !online ? "" : pingLost ? i18n("timeout")
                                     : pingMs < 0 ? "…" : pingMs < 10 ? i18n("%1 ms", pingMs.toFixed(1))
                                     : i18n("%1 ms", Math.round(pingMs))
    readonly property color pingColor: pingLost ? Kirigami.Theme.negativeTextColor
                                     : pingMs < 0 ? Kirigami.Theme.disabledTextColor
                                     : pingMs < 60 ? Kirigami.Theme.positiveTextColor
                                     : pingMs < 150 ? Kirigami.Theme.neutralTextColor
                                     : Kirigami.Theme.negativeTextColor
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: pg.online
        onTriggered: {
            if (pg.pingBusy)
                return;
            pg.pingBusy = true;
            pg.qs.run("ping -c1 -W1 -n 1.1.1.1 2>/dev/null", out => {
                pg.pingBusy = false;
                const m = /time[=<]([\d.]+)/.exec(out || "");
                pg.pingLost = !m;
                if (m) pg.pingMs = parseFloat(m[1]);
            });
        }
    }
    onOnlineChanged: { pingMs = -1; pingLost = false; }

    Component.onCompleted: if (on) scan()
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

            Repeater {
                id: rows
                model: pg.on ? pg.nw.model : null
                onCountChanged: pg.recount()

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
                    badge: active ? pg.pingText : ""
                    badgeColor: pg.pingColor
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
                        pg.askPw = "";
                        pg.selected = "";
                    }

                    onClicked: {
                        pg.error = "";
                        if (open) { pg.selected = ""; return; }
                        pg.selected = uniqueName;
                        pg.askPw = (secure && !known && !active && !pg.nw.isEnterprise(securityType)) ? uniqueName : "";
                    }

                    PC3.TextField {
                        id: pw
                        visible: pg.askPw === row.uniqueName
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        placeholderText: i18n("Password")
                        onVisibleChanged: { text = ""; if (visible) forceActiveFocus(); }
                        onAccepted: if (text.length > 0) row.connectNow(text)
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

            delegate: ListRow {
                id: vrow
                readonly property int connState: model.ConnectionState
                readonly property bool wanted: pg.nw.isVpn(model.Type, model.ConnectionIcon || "")
                                               && !model.Duplicate && !!model.ConnectionPath
                readonly property bool active: connState === pg.nw.activated
                readonly property var net: ({ itemType: model.ItemType, connectionPath: model.ConnectionPath || "",
                                              devicePath: model.DevicePath || "", specificPath: model.SpecificPath || "" })

                // Folded: only the VPNs that are on (or switching) stay visible.
                visible: wanted && (pg.vpnOpen || active || busy)
                onWantedChanged: vpnCountTimer.start()
                onActiveChanged: {
                    vpnCountTimer.start();
                    // Connected: fold the list again, leaving just this one.
                    if (active) pg.vpnOpen = false;
                }
                onBusyChanged: vpnCountTimer.start()
                Component.onCompleted: vpnCountTimer.start()

                qs: pg.qs
                icon: "network-vpn"
                title: model.Name || ""
                highlighted: active
                busy: connState === pg.nw.activating || connState === pg.nw.deactivating
                subtitle: connState === pg.nw.activating ? i18n("Connecting…")
                        : connState === pg.nw.deactivating ? i18n("Disconnecting…")
                        : active ? i18n("Connected") : i18n("Not connected")

                onClicked: {
                    if (busy)
                        return;
                    pg.error = "";
                    if (active) pg.nw.disconnectFrom(net);
                    else pg.nw.connectVpn(net);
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
