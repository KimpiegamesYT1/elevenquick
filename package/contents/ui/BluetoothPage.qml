// Bluetooth devices inside the popup: connect / disconnect paired devices,
// "Add device…" opens KDE's own pairing wizard.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: pg

    property var qs
    readonly property var cfg: Plasmoid.configuration
    readonly property bool on: qs.st.bt === "1"

    property var devs: []
    property bool loading: false
    property bool loadedOnce: false
    property string selected: ""
    property string busyMac: ""
    property string error: ""

    spacing: Kirigami.Units.smallSpacing

    function load() {
        if (loading) return;
        loading = true;
        qs.net("bt-list", out => {
            loading = false;
            loadedOnce = true;
            try { const a = JSON.parse(out); if (Array.isArray(a)) devs = a; } catch (e) {}
        });
    }

    function toggleConn(d) {
        error = "";
        busyMac = d.mac;
        qs.net((d.connected ? "bt-disconnect " : "bt-connect ") + qs.q(d.mac), out => {
            busyMac = "";
            if (out.trim() !== "ok") error = d.connected ? i18n("Could not disconnect %1", d.name)
                                                         : i18n("Could not connect to %1. Is it switched on and nearby?", d.name);
            load();
        });
    }

    onOnChanged: load()
    Component.onCompleted: load()
    Timer { interval: 4000; repeat: true; running: pg.visible; onTriggered: pg.load() }

    PageHeader {
        Layout.fillWidth: true
        title: i18n("Bluetooth")
        busy: pg.loading && !pg.loadedOnce
        checked: pg.on
        onBack: pg.qs.page = ""
        onToggled: pg.qs.toggleTile("bluetooth")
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
                model: pg.on ? pg.devs : []
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property var d: modelData
                    readonly property bool open: pg.selected === d.mac
                    readonly property bool busy: pg.busyMac === d.mac

                    Layout.fillWidth: true
                    implicitHeight: col.implicitHeight + Kirigami.Units.smallSpacing * 2
                    radius: Math.min(pg.cfg.cornerRadius, 12)
                    color: d.connected ? Qt.rgba(pg.qs.accent.r, pg.qs.accent.g, pg.qs.accent.b, 0.16)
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
                                    source: row.d.icon || "preferences-system-bluetooth"
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    PC3.Label {
                                        Layout.fillWidth: true
                                        text: row.d.name
                                        elide: Text.ElideRight
                                        font.weight: row.d.connected ? Font.DemiBold : Font.Normal
                                    }
                                    PC3.Label {
                                        Layout.fillWidth: true
                                        opacity: 0.7
                                        font: Kirigami.Theme.smallFont
                                        text: row.busy ? (row.d.connected ? i18n("Disconnecting…") : i18n("Connecting…"))
                                            : row.d.connected ? (row.d.battery >= 0 ? i18n("Connected · %1% battery", row.d.battery) : i18n("Connected"))
                                            : i18n("Paired")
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
                                onClicked: { pg.error = ""; pg.selected = row.open ? "" : row.d.mac; }
                            }
                        }

                        RowLayout {
                            visible: row.open
                            Layout.fillWidth: true
                            Item { Layout.fillWidth: true }
                            PC3.Button {
                                enabled: !row.busy
                                text: row.d.connected ? i18n("Disconnect") : i18n("Connect")
                                onClicked: pg.toggleConn(row.d)
                            }
                        }
                    }
                }
            }

            PC3.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                visible: !pg.on || pg.devs.length === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                opacity: 0.7
                text: !pg.on ? i18n("Bluetooth is off")
                    : !pg.loadedOnce ? i18n("Loading devices…")
                    : i18n("No paired devices yet. Use 'Add device' to pair one.")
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
        PC3.Button {
            icon.name: "list-add"
            text: i18n("Add device…")
            enabled: pg.on
            onClicked: pg.qs.launch("bluedevil-wizard")
        }
        Item { Layout.fillWidth: true }
        PC3.ToolButton {
            icon.name: "configure"
            text: i18n("More settings")
            onClicked: pg.qs.openSettings("kcm_bluetooth")
        }
    }
}
