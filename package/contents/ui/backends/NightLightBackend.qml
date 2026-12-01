// Night light state, read live from KWin over D-Bus. Loaded through a Loader.
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: nl

    property int rev: 0
    readonly property bool available: { nl.rev; return props.properties.available === true; }
    readonly property bool on: { nl.rev; return props.properties.enabled === true; }

    DBus.Properties {
        id: props
        busType: DBus.BusType.Session
        service: "org.kde.KWin"
        path: "/org/kde/KWin/NightLight"
        iface: "org.kde.KWin.NightLight"
        onPropertiesChanged: nl.rev++
        onRefreshed: nl.rev++
    }

    function refresh() {
        props.update("enabled");
    }
}
