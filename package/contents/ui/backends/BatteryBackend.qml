// Battery level through Plasma's battery module (UPower). Live, no polling.
// The power draw (watts) comes straight from UPower's combined battery
// device over D-Bus. Loaded through a Loader.
import QtQuick
import org.kde.plasma.private.battery as Bat
import org.kde.plasma.workspace.dbus as DBus
import "../lib/util.js" as U

Item {
    id: bb

    readonly property bool hasBattery: model.hasInternalBatteries
    readonly property int percent: model.percent
    readonly property bool charging: model.state === Bat.BatteryControlModel.Charging
                                     || model.state === Bat.BatteryControlModel.FullyCharged
    readonly property bool full: model.state === Bat.BatteryControlModel.FullyCharged
    readonly property bool pluggedIn: model.pluggedIn
    // Time until empty (on battery) or full (charging), 0 when unknown.
    readonly property real remainingMsec: model.smoothedRemainingMsec || model.remainingMsec || 0

    // Watts flowing into (charging) or out of (on battery) the battery; 0 when unknown.
    property int rev: 0
    readonly property real watts: { bb.rev; return Math.abs(Number(U.unwrap(upower.properties.EnergyRate)) || 0); }

    Bat.BatteryControlModel { id: model }

    DBus.Properties {
        id: upower
        busType: DBus.BusType.System
        service: "org.freedesktop.UPower"
        path: "/org/freedesktop/UPower/devices/DisplayDevice"
        iface: "org.freedesktop.UPower.Device"
        onPropertiesChanged: bb.rev++
        onRefreshed: bb.rev++
    }

    // UPower only announces a new rate now and then; ask while someone looks.
    function refreshRate() { upower.update("EnergyRate"); }

    // ---- Battery health, from the real battery device (battery_BAT0/1/...)
    property string batteryPath: ""
    readonly property var hp: { bb.rev; return (batInst.object && batInst.object.properties) || {}; }
    function num(x) { return Number(U.unwrap(x)) || 0; }
    readonly property real health: num(hp.Capacity)                 // % of design capacity left
    readonly property real energyFull: num(hp.EnergyFull)           // Wh
    readonly property real energyDesign: num(hp.EnergyFullDesign)   // Wh
    readonly property int cycles: num(hp.ChargeCycles)              // -1 / 0 when unknown
    readonly property string vendor: U.str(hp.Vendor).trim()
    readonly property string modelName: U.str(hp.Model).trim()
    readonly property int technology: num(hp.Technology)

    // Created once the battery's D-Bus path is known (an empty path is invalid).
    Instantiator {
        id: batInst
        active: bb.batteryPath !== ""
        onObjectChanged: bb.rev++
        delegate: DBus.Properties {
            busType: DBus.BusType.System
            service: "org.freedesktop.UPower"
            path: bb.batteryPath
            iface: "org.freedesktop.UPower.Device"
            onPropertiesChanged: bb.rev++
            onRefreshed: bb.rev++
        }
    }

    Component.onCompleted: {
        const r = DBus.SystemBus.asyncCall({
            service: "org.freedesktop.UPower", path: "/org/freedesktop/UPower",
            iface: "org.freedesktop.UPower", member: "EnumerateDevices"
        });
        r.finished.connect(() => {
            if (r.isError)
                return;
            let list = U.unwrap(r.value);
            if (U.isList(list) && list.length === 1 && U.isList(list[0]))
                list = list[0];     // some versions wrap the out argument
            for (let i = 0; U.isList(list) && i < list.length; i++) {
                const p = U.str(list[i]);
                if (p.indexOf("/battery_") >= 0) { bb.batteryPath = p; break; }
            }
        });
    }
}
