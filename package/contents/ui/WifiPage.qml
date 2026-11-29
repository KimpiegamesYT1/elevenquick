// Wi-Fi network list inside the popup: pick a network and connect on the spot.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: pg

    property var qs
    readonly property var cfg: Plasmoid.configuration
    readonly property bool on: qs.st.wifi === "1"

    property var nets: qs.wifiCache   // last list, shown instantly while refreshing
    property bool scanning: false
    property bool loadedOnce: false
    property string selected: ""   // expanded row
    property string busySsid: ""
    property string askPw: ""      // row showing the password box
    property string error: ""

    spacing: Kirigami.Units.smallSpacing

    function load(rescan) {
        if (scanning || !on) return;
        scanning = true;
        qs.net("wifi-list" + (rescan ? " rescan" : ""), out => {
            scanning = false;
            loadedOnce = true;
            try { const a = JSON.parse(out); if (Array.isArray(a)) { nets = a; qs.wifiCache = a; } } catch (e) {}
        });
    }

    // Open instantly from what's known, then pick up background scan results.
    function scan() {
        load(true);
        followUp1.restart();
        followUp2.restart();
    }
    Timer { id: followUp1; interval: 2500; onTriggered: pg.load(false) }
    Timer { id: followUp2; interval: 6000; onTriggered: pg.load(false) }

    function b64(s) {
        try { return Qt.btoa(unescape(encodeURIComponent(s))); } catch (e) { return Qt.btoa(s); }
    }

    function connect(n, pw) {
        error = "";
        busySsid = n.ssid;
        qs.net("wifi-connect " + qs.q(n.ssid) + (pw ? " " + qs.q(b64(pw)) : ""), out => {
            busySsid = "";
            const r = out.trim();
            if (r === "ok") {
                askPw = ""; selected = "";
                qs.refresh(); load(false);
            } else if (r === "needpw") {
                askPw = n.ssid; selected = n.ssid;
            } else {
                error = r.replace(/^error=/, "") || i18n("Could not connect");
            }
        });
    }

    function disconnect(n) {
        error = "";
        busySsid = n.ssid;
        qs.net("wifi-disconnect", out => {
            busySsid = "";
            if (out.trim() !== "ok") error = out.trim().replace(/^error=/, "");
            qs.refresh(); load(false);
        });
    }

    function forget(n) {
        qs.net("wifi-forget " + qs.q(n.ssid), () => { selected = ""; load(false); });
    }

    onOnChanged: if (on) scan(); else nets = []
    Component.onCompleted: scan()
    Timer { interval: 8000; repeat: true; running: pg.on && pg.visible; onTriggered: pg.load(false) }

    PageHeader {
        Layout.fillWidth: true
        title: i18n("Wi-Fi")
        busy: pg.scanning || followUp2.running
        checked: pg.on
        onBack: pg.qs.page = ""
        onToggled: pg.qs.toggleTile("wifi")
    }

    PC3.ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth

        ColumnLayout {
            width: scroll.availableWidth
            spacing: 2

            Repeater {
                model: pg.nets
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property var n: modelData
                    readonly property bool open: pg.selected === n.ssid
                    readonly property bool busy: pg.busySsid === n.ssid
                    readonly property string bars: n.signal > 80 ? "100" : n.signal > 60 ? "80" : n.signal > 40 ? "60" : n.signal > 20 ? "40" : "20"

                    Layout.fillWidth: true
                    implicitHeight: col.implicitHeight + Kirigami.Units.smallSpacing * 2
                    radius: Math.min(pg.cfg.cornerRadius, 12)
                    color: n.active ? Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.16)
                         : (open || ma.containsMouse) ? pg.qs.tileBg : "transparent"
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

                    ColumnLayout {
                        id: col
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.smallSpacing }
                        spacing: Kirigami.Units.smallSpacing

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: topRow.implicitHeight
                            RowLayout {
                                id: topRow
                                anchors { left: parent.left; right: parent.right; leftMargin: Kirigami.Units.smallSpacing }
                                spacing: Kirigami.Units.largeSpacing
                                Kirigami.Icon {
                                    source: "network-wireless-" + row.bars + (row.n.secure ? "-locked" : "")
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    PC3.Label {
                                        Layout.fillWidth: true
                                        text: row.n.ssid
                                        elide: Text.ElideRight
                                        font.weight: row.n.active ? Font.DemiBold : Font.Normal
                                    }
                                    PC3.Label {
                                        Layout.fillWidth: true
                                        opacity: 0.7
                                        font: Kirigami.Theme.smallFont
                                        text: row.busy ? i18n("Connecting…")
                                            : row.n.active ? i18n("Connected")
                                            : row.n.known ? i18n("Saved")
                                            : row.n.secure ? i18n("Secured") : i18n("Open")
                                    }
                                }
                                PC3.BusyIndicator {
                                    visible: row.busy
                                    running: visible
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                }
                            }
                            MouseArea {
                                id: ma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    pg.error = "";
                                    if (row.open) { pg.selected = ""; return; }
                                    pg.selected = row.n.ssid;
                                    pg.askPw = (row.n.secure && !row.n.known && !row.n.active) ? row.n.ssid : "";
                                }
                            }
                        }

                        RowLayout {
                            visible: row.open
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            PC3.TextField {
                                id: pw
                                visible: pg.askPw === row.n.ssid
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                placeholderText: i18n("Password")
                                onVisibleChanged: if (visible) forceActiveFocus()
                                onAccepted: if (text.length > 0) pg.connect(row.n, text)
                            }
                            Item { visible: !pw.visible; Layout.fillWidth: true }
                            PC3.ToolButton {
                                visible: row.n.known && !row.n.active
                                icon.name: "edit-delete"
                                onClicked: pg.forget(row.n)
                            }
                            PC3.Button {
                                enabled: !row.busy && (!pw.visible || pw.text.length > 0)
                                text: row.n.active ? i18n("Disconnect") : i18n("Connect")
                                onClicked: row.n.active ? pg.disconnect(row.n)
                                                        : pg.connect(row.n, pw.visible ? pw.text : "")
                            }
                        }
                    }
                }
            }

            PC3.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                visible: pg.nets.length === 0
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.7
                text: !pg.on ? i18n("Wi-Fi is off")
                    : (pg.scanning || !pg.loadedOnce || followUp2.running) ? i18n("Looking for networks…")
                    : i18n("No networks found")
            }
        }
    }

    PC3.Label {
        Layout.fillWidth: true
        visible: pg.error.length > 0
        text: pg.error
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
