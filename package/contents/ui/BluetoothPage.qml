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
    property var busy: ({})      // address -> "connect" or "disconnect" while under way
    property string error: ""

    spacing: Kirigami.Units.smallSpacing

    // The backend hands over a new array on every change; as a model that would
    // rebuild every row (losing hover and focus), so only the changes go in here.
    ListModel { id: rowModel }
    function syncRows() {
        const list = on ? bt.devices : [];
        for (let i = rowModel.count - 1; i >= 0; i--) {
            const a = rowModel.get(i).address;
            if (!list.some(d => d.address === a))
                rowModel.remove(i);
        }
        list.forEach((d, i) => {
            let at = i;
            while (at < rowModel.count && rowModel.get(at).address !== d.address)
                at++;
            if (at >= rowModel.count) {
                rowModel.insert(i, d);
                return;
            }
            if (at !== i)
                rowModel.move(at, i, 1);
            rowModel.set(i, d);
        });
    }
    onOnChanged: syncRows()
    Component.onCompleted: syncRows()
    Connections {
        target: pg.bt
        function onDevicesChanged() { pg.syncRows(); }
    }

    function setBusy(addr, action) {
        const o = Object.assign({}, busy);
        if (action) o[addr] = action; else delete o[addr];
        busy = o;
    }

    function toggleConn(d) {
        error = "";
        // Copied now: the row may show something else by the time it answers.
        const address = d.address, name = d.name, wasConnected = d.connected;
        setBusy(address, wasConnected ? "disconnect" : "connect");
        bt.toggleConnection(address, err => {
            setBusy(address, "");
            if (err)
                error = wasConnected ? i18n("Could not disconnect %1", name)
                                     : i18n("Could not connect to %1. Is it switched on and nearby?", name);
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
                model: rowModel
                delegate: ListRow {
                    id: row
                    required property var model
                    readonly property var d: model
                    readonly property string action: pg.busy[d.address] || ""
                    readonly property bool working: action !== ""

                    qs: pg.qs
                    icon: d.icon
                    title: d.name
                    highlighted: d.connected
                    open: pg.selected === d.address
                    busy: working
                    subtitle: working ? (action === "disconnect" ? i18n("Disconnecting…") : i18n("Connecting…"))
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
