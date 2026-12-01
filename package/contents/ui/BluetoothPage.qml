// Bluetooth devices inside the popup: connect / disconnect paired devices,
// "Add device…" opens KDE's own pairing wizard. Live through BluezQt.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: pg

    property var qs
    readonly property var bt: qs.bt
    readonly property bool on: qs.btOn && bt.on

    property string selected: ""
    property var busy: ({})      // address -> true while connecting / disconnecting
    property string error: ""

    spacing: Kirigami.Units.smallSpacing

    function setBusy(addr, b) {
        const o = Object.assign({}, busy);
        if (b) o[addr] = true; else delete o[addr];
        busy = o;
    }

    function toggleConn(d) {
        error = "";
        setBusy(d.address, true);
        const wasConnected = d.connected;
        bt.toggleConnection(d.address, err => {
            setBusy(d.address, false);
            if (err)
                error = wasConnected ? i18n("Could not disconnect %1", d.name)
                                     : i18n("Could not connect to %1. Is it switched on and nearby?", d.name);
        });
    }

    PageHeader {
        Layout.fillWidth: true
        title: i18n("Bluetooth")
        checked: pg.qs.btOn
        onBack: pg.qs.page = ""
        onToggled: pg.qs.toggleTile("bluetooth")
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
                model: pg.on ? pg.bt.devices : []
                delegate: ListRow {
                    id: row
                    required property var modelData
                    readonly property var d: modelData
                    readonly property bool working: !!pg.busy[d.address]

                    qs: pg.qs
                    icon: d.icon
                    title: d.name
                    highlighted: d.connected
                    open: pg.selected === d.address
                    busy: working
                    subtitle: working ? (d.connected ? i18n("Disconnecting…") : i18n("Connecting…"))
                            : d.connected ? (d.battery >= 0 ? i18n("Connected · %1% battery", d.battery) : i18n("Connected"))
                            : i18n("Paired")
                    onClicked: { pg.error = ""; pg.selected = open ? "" : d.address; }

                    Item { Layout.fillWidth: true }
                    PC3.Button {
                        enabled: !row.working
                        text: row.d.connected ? i18n("Disconnect") : i18n("Connect")
                        onClicked: pg.toggleConn(row.d)
                    }
                }
            }

            PC3.Label {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                visible: !pg.on || pg.bt.devices.length === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                opacity: 0.7
                text: !pg.on ? i18n("Bluetooth is off")
                    : i18n("No paired devices yet. Use 'Add device' to pair one.")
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
