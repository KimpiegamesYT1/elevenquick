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
}
