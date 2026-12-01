// Bluetooth through BluezQt, the library Plasma's own Bluetooth applet uses.
// Live: BlueZ tells us about changes, nothing polls.
// Loaded through a Loader, so a missing module only disables these tiles.
import QtQuick
import org.kde.bluezqt as BluezQt

Item {
    id: bb

    readonly property var manager: BluezQt.Manager
    readonly property bool hw: manager.operational && manager.adapters.length > 0
    readonly property bool on: manager.bluetoothOperational

    // Paired devices, connected first: [{address, name, icon, connected, battery}]
    property var devices: []

    // Turning Bluetooth on can unblock the radio first; the adapter then
    // shows up a moment later and is powered on when it does.
    property bool wantOn: false

    // Creating the model also starts BluezQt's manager.
    BluezQt.DevicesModel { id: devModel }

    Instantiator {
        id: rows
        model: devModel
        delegate: QtObject {
            readonly property string address: model.Address || ""
            readonly property string name: model.Name || model.Address || ""
            readonly property string icon: model.Icon || ""
            readonly property bool paired: !!model.Paired || !!model.Trusted
            readonly property bool connected: !!model.Connected
            readonly property var batteryObj: model.Battery
            readonly property int battery: batteryObj ? batteryObj.percentage : -1
            onNameChanged: rebuild.restart()
            onPairedChanged: rebuild.restart()
            onConnectedChanged: rebuild.restart()
            onBatteryChanged: rebuild.restart()
            onIconChanged: rebuild.restart()
        }
        onObjectAdded: rebuild.restart()
        onObjectRemoved: rebuild.restart()
    }

    Timer {
        id: rebuild
        interval: 50
        onTriggered: {
            const a = [];
            for (let i = 0; i < rows.count; i++) {
                const r = rows.objectAt(i);
                if (!r || !r.paired || !r.address)
                    continue;
                a.push({ address: r.address, name: r.name, icon: r.icon || "preferences-system-bluetooth",
                         connected: r.connected, battery: r.battery });
            }
            a.sort((x, y) => (x.connected === y.connected) ? x.name.toLowerCase().localeCompare(y.name.toLowerCase())
                                                           : (x.connected ? -1 : 1));
            if (JSON.stringify(a) !== JSON.stringify(bb.devices))
                bb.devices = a;
        }
    }

    Connections {
        target: bb.manager
        function onAdapterAdded(adapter) {
            if (bb.wantOn)
                adapter.powered = true;
        }
    }
    Timer { id: wantOnReset; interval: 10000; onTriggered: bb.wantOn = false }

    function setOn(on) {
        wantOn = on;
        if (on) {
            wantOnReset.restart();
            if (manager.bluetoothBlocked)
                manager.bluetoothBlocked = false;
        }
        const ads = manager.adapters;
        for (let i = 0; i < ads.length; i++)
            ads[i].powered = on;
    }

    // cb(errorText): "" on success.
    function toggleConnection(address, cb) {
        const d = manager.deviceForAddress(address);
        if (!d) {
            cb("not found");
            return;
        }
        const call = d.connected ? d.disconnectFromDevice() : d.connectToDevice();
        call.finished.connect(() => cb(call.error ? (call.errorText || "error") : ""));
    }
}
