// Network, Wi-Fi and airplane mode through Plasma's own NetworkManager module.
// Everything here is live: NetworkManager tells us about changes, nothing polls.
// Loaded through a Loader, so a missing module only disables these tiles.
import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM

Item {
    id: nb

    readonly property bool wifiHw: devices.wirelessDeviceAvailable
    readonly property bool wifiOn: conns.wirelessEnabled
    readonly property bool airplane: !conns.wirelessEnabled && !conns.wwanEnabled
    readonly property bool scanning: handler.scanning

    // Main active connection: "wifi", "ethernet", "other" or "" when offline.
    property string netType: ""
    property string netName: ""
    // Name of the first connected VPN/WireGuard profile, "" when none.
    property string vpnName: ""

    // Sorted list of everything NetworkManager knows; the Wi-Fi page filters it.
    readonly property alias model: proxy

    signal activationFailed(string connectionPath, string message)

    PlasmaNM.NetworkModel { id: netModel }
    PlasmaNM.AppletProxyModel { id: proxy; sourceModel: netModel }
    PlasmaNM.EnabledConnections { id: conns }
    PlasmaNM.AvailableDevices { id: devices }
    PlasmaNM.Handler {
        id: handler
        onConnectionActivationFailed: (path, message) => nb.activationFailed(path, message)
    }

    // ------------------------------------------------ active connection
    Instantiator {
        id: rows
        model: netModel
        delegate: QtObject {
            readonly property int type: model.Type
            readonly property int state: model.ConnectionState
            readonly property string name: model.Name || ""
            readonly property string icon: model.ConnectionIcon || ""
            onStateChanged: recompute.restart()
            onNameChanged: recompute.restart()
            onIconChanged: recompute.restart()
        }
        onObjectAdded: recompute.restart()
        onObjectRemoved: recompute.restart()
    }

    Timer {
        id: recompute
        interval: 50
        onTriggered: {
            const rank = t => t === PlasmaNM.Enums.Wired ? 0
                           : t === PlasmaNM.Enums.Wireless ? 1
                           : (t === PlasmaNM.Enums.Gsm || t === PlasmaNM.Enums.Cdma || t === PlasmaNM.Enums.Bluetooth) ? 2 : -1;
            let best = null;
            let vpn = "";
            for (let i = 0; i < rows.count; i++) {
                const r = rows.objectAt(i);
                if (r && r.state === PlasmaNM.Enums.Activated && !vpn && nb.isVpn(r.type, r.icon))
                    vpn = r.name;
                if (!r || r.state !== PlasmaNM.Enums.Activated || rank(r.type) < 0)
                    continue;
                if (!best || rank(r.type) < rank(best.type))
                    best = r;
            }
            nb.netType = !best ? "" : best.type === PlasmaNM.Enums.Wired ? "ethernet"
                       : best.type === PlasmaNM.Enums.Wireless ? "wifi" : "other";
            nb.netName = best ? best.name : "";
            nb.vpnName = vpn;
        }
    }

    // ------------------------------------------------------- actions
    function setWifi(on) {
        handler.enableWireless(on);
    }

    function setAirplane(on) {
        handler.enableWireless(!on);
        handler.enableWwan(!on);
    }

    function rescan() {
        handler.requestScan();
    }

    function isOpen(securityType) {
        return securityType === PlasmaNM.Enums.NoneSecurity;
    }

    // Networks that need a username/certificate are set up in System Settings.
    function isEnterprise(securityType) {
        return [PlasmaNM.Enums.DynamicWep, PlasmaNM.Enums.Leap, PlasmaNM.Enums.WpaEap,
                PlasmaNM.Enums.Wpa2Eap, PlasmaNM.Enums.Wpa3SuiteB192].indexOf(securityType) >= 0;
    }

    readonly property int wirelessType: PlasmaNM.Enums.Wireless
    readonly property int unavailableItem: PlasmaNM.NetworkModelItem.UnavailableConnection
    readonly property int savedItem: PlasmaNM.NetworkModelItem.AvailableConnection
    readonly property int activated: PlasmaNM.Enums.Activated
    readonly property int activating: PlasmaNM.Enums.Activating
    readonly property int deactivating: PlasmaNM.Enums.Deactivating

    // n: {itemType, connectionPath, devicePath, specificPath}
    function connectTo(n, password) {
        if (n.itemType === savedItem && n.connectionPath)
            handler.activateConnection(n.connectionPath, n.devicePath, n.specificPath);
        else if (password)
            handler.addAndActivateConnection(n.devicePath, n.specificPath, password);
        else
            handler.addAndActivateConnection(n.devicePath, n.specificPath);
    }

    // VPN and WireGuard profiles. The QML enum has no WireGuard entry, but
    // Plasma gives both the "network-vpn" icon.
    function isVpn(type, icon) {
        return type === PlasmaNM.Enums.Vpn || icon === "network-vpn";
    }

    function connectVpn(n) {
        if (n.connectionPath)
            handler.activateConnection(n.connectionPath, n.devicePath || "", n.specificPath || "");
    }

    function disconnectFrom(n) {
        handler.deactivateConnection(n.connectionPath, n.devicePath);
    }

    function forget(n) {
        if (n.connectionPath)
            handler.removeConnection(n.connectionPath);
    }
}
