// Network, Wi-Fi and airplane mode through Plasma's own NetworkManager module.
// Everything here is live: NetworkManager tells us about changes, nothing polls.
// Loaded through a Loader, so a missing module only disables these tiles.
import QtQuick
import org.kde.plasma.networkmanagement as PlasmaNM
import "../lib/util.js" as U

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

    // Every VPN/WireGuard profile, one row per UUID, sorted by name. Read from
    // the unfiltered model: Plasma's proxy hides VPNs while NetworkManager is
    // not "connected", and never brings WireGuard ones back on its own.
    readonly property alias vpns: vpnList
    property int vpnLive: 0            // connected or switching

    // Why the last connection attempt failed; cleared after a minute.
    property string lastError: ""
    onLastErrorChanged: if (lastError) errorTimer.restart()

    // Not reactive, just bookkeeping for connection attempts.
    property var cancelled: ({})       // uuid: stopped on purpose
    property var fresh: ({})           // ssid: when we asked for a new profile

    ListModel { id: vpnList }
    Timer { id: errorTimer; interval: 60000; onTriggered: nb.lastError = "" }
    Exec { id: exec }

    PlasmaNM.NetworkModel { id: netModel }
    PlasmaNM.AppletProxyModel { id: proxy; sourceModel: netModel }
    PlasmaNM.EnabledConnections { id: conns }
    PlasmaNM.AvailableDevices { id: devices }
    PlasmaNM.Handler {
        id: handler
        // Only sent for a wrong password; Plasma removes the profile itself.
        onConnectionActivationFailed: (path, message) => nb.lastError = message || i18n("Could not connect")
    }

    // ------------------------------------------------ active connection
    Instantiator {
        id: rows
        model: netModel
        delegate: QtObject {
            id: entry
            property bool tried: false     // seen connecting, not yet settled
            property bool isNew: false     // profile made by this very attempt
            readonly property string uuid: model.Uuid || ""
            readonly property string ssid: model.Ssid || ""
            readonly property string path: model.ConnectionPath || ""
            readonly property string devicePath: model.DevicePath || ""
            readonly property string specificPath: model.SpecificPath || ""
            readonly property int type: model.Type
            readonly property int state: model.ConnectionState
            readonly property string name: model.Name || ""
            readonly property string icon: model.ConnectionIcon || ""
            onStateChanged: { nb.track(entry); recompute.restart(); }
            Component.onCompleted: nb.track(entry)
            onUuidChanged: recompute.restart()
            onPathChanged: recompute.restart()
            onDevicePathChanged: recompute.restart()
            onSpecificPathChanged: recompute.restart()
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
            const vpnByUuid = {};
            for (let i = 0; i < rows.count; i++) {
                const r = rows.objectAt(i);
                if (r && r.uuid && r.path && nb.isVpn(r.type, r.icon)) {
                    // A profile can be listed once per device: keep the busiest.
                    const old = vpnByUuid[r.uuid];
                    if (!old || nb.weight(r.state, r.devicePath) > nb.weight(old.connState, old.devicePath))
                        vpnByUuid[r.uuid] = { uuid: r.uuid, name: r.name, path: r.path, devicePath: r.devicePath,
                                              specificPath: r.specificPath, connState: r.state };
                }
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
            nb.syncVpns(vpnByUuid);
        }
    }

    function weight(state, devicePath) {
        return (state === PlasmaNM.Enums.Activated ? 6 : state === PlasmaNM.Enums.Deactivating ? 4
                : state === PlasmaNM.Enums.Activating ? 2 : 0) + (devicePath ? 1 : 0);
    }

    // Updated in place, so the rows (and their pings) survive every change.
    function syncVpns(byUuid) {
        for (let i = vpnList.count - 1; i >= 0; i--)
            if (!byUuid[vpnList.get(i).uuid])
                vpnList.remove(i);
        const want = Object.values(byUuid).sort((a, b) => a.name.localeCompare(b.name) || a.uuid.localeCompare(b.uuid));
        want.forEach((v, i) => {
            let j = i;
            while (j < vpnList.count && vpnList.get(j).uuid !== v.uuid)
                j++;
            if (j === vpnList.count) {
                vpnList.insert(i, v);
            } else {
                if (j !== i)
                    vpnList.move(j, i, 1);
                vpnList.set(i, v);
            }
        });
        nb.vpnLive = want.filter(v => v.connState === PlasmaNM.Enums.Activated
                                      || v.connState === PlasmaNM.Enums.Activating
                                      || v.connState === PlasmaNM.Enums.Deactivating).length;
    }

    // Follows one connection from "connecting" to how it ends.
    function track(r) {
        if (r.state === PlasmaNM.Enums.Activating) {
            r.tried = true;
            // Only right after asking: an old mark must never get some
            // later profile with the same name removed.
            if (r.ssid && fresh[r.ssid]) {
                r.isNew = Date.now() - fresh[r.ssid] < 15000;
                delete fresh[r.ssid];
            }
        } else if (r.state === PlasmaNM.Enums.Activated) {
            r.tried = false;
            r.isNew = false;
            delete cancelled[r.uuid];
        } else if (r.state === PlasmaNM.Enums.Deactivated && r.tried) {
            r.tried = false;
            const onPurpose = cancelled[r.uuid] === true
                              || (r.type === PlasmaNM.Enums.Wireless && !conns.wirelessEnabled);
            delete cancelled[r.uuid];
            // A profile that never worked would only keep a wrong password
            // around, so the next click asks for it again.
            if (r.isNew && r.path) {
                r.isNew = false;
                handler.removeConnection(r.path);
            }
            if (!onPurpose && !lastError)
                lastError = i18n("Could not connect to %1", r.name);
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

    // known: a saved profile. Plasma reports a saved profile without any
    // security settings (an open network) as UnknownSecurity.
    function isOpen(securityType, known) {
        return securityType === PlasmaNM.Enums.NoneSecurity || securityType === PlasmaNM.Enums.OWE
               || (!!known && securityType === PlasmaNM.Enums.UnknownSecurity);
    }

    // Outdated, crackable security: "WEP", "WPA", "TKIP" or "" if fine (open counts
    // as fine). scanned: what the last scan says about this SSID ("WPA"/"TKIP"/"").
    // A saved profile reports what it was set up with, which for WPA/WPA2 often
    // doesn't say which version, so for those only the scan counts.
    function weakness(securityType, known, scanned) {
        if ([PlasmaNM.Enums.StaticWep, PlasmaNM.Enums.DynamicWep, PlasmaNM.Enums.Leap].indexOf(securityType) >= 0)
            return "WEP";
        if (isOpen(securityType, known) || isWpa3(securityType))
            return "";
        if (scanned)
            return scanned;
        if (!known && (securityType === PlasmaNM.Enums.WpaPsk || securityType === PlasmaNM.Enums.WpaEap))
            return "WPA";
        return "";
    }
    function isWpa3(securityType) {
        return securityType === PlasmaNM.Enums.SAE || securityType === PlasmaNM.Enums.Wpa3SuiteB192;
    }
    function isOwe(securityType) { return securityType === PlasmaNM.Enums.OWE; }

    // WPA/WPA2 refuses passwords under 8 characters without saying so.
    function minPassword(securityType) {
        return securityType === PlasmaNM.Enums.WpaPsk || securityType === PlasmaNM.Enums.Wpa2Psk ? 8 : 1;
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

    // n: {itemType, connectionPath, devicePath, specificPath, uuid, ssid}
    function connectTo(n, password) {
        starting(n);
        delete fresh[n.ssid];
        if (n.itemType === savedItem && n.connectionPath) {
            handler.activateConnection(n.connectionPath, n.devicePath, n.specificPath);
            return;
        }
        fresh[n.ssid] = Date.now();
        if (password)
            handler.addAndActivateConnection(n.devicePath, n.specificPath, password);
        else
            handler.addAndActivateConnection(n.devicePath, n.specificPath);
    }

    // A new attempt: forget the old error, and don't report whatever this one
    // pushes off the same device as a failure.
    function starting(n) {
        lastError = "";
        delete cancelled[n.uuid];
        for (let i = 0; i < rows.count; i++) {
            const r = rows.objectAt(i);
            if (r && n.devicePath && r.devicePath === n.devicePath && r.uuid !== n.uuid
                    && r.state === PlasmaNM.Enums.Activating)
                cancelled[r.uuid] = true;
        }
    }

    // VPN and WireGuard profiles. The QML enum has no WireGuard entry, but
    // Plasma gives both the "network-vpn" icon.
    function isVpn(type, icon) {
        return type === PlasmaNM.Enums.Vpn || icon === "network-vpn";
    }

    function connectVpn(n) {
        if (!n.connectionPath)
            return;
        lastError = "";
        delete cancelled[n.uuid];
        handler.activateConnection(n.connectionPath, n.devicePath || "", n.specificPath || "");
    }

    // Takes a connection down whatever it is doing, also halfway through
    // connecting. Plasma's own deactivate needs the matching device, which a
    // WireGuard or half-made connection may not have, so ask nmcli by UUID.
    function stop(n) {
        cancelled[n.uuid] = true;
        if (!n.uuid) {
            handler.deactivateConnection(n.connectionPath, n.devicePath);
            return;
        }
        exec.run("LC_ALL=C nmcli -w 15 connection down uuid " + U.q(n.uuid) + " 2>&1", (out, code) => {
            if (code === 0 || code === 10)      // 10: it was no longer active
                return;
            if (code === 127)                   // no nmcli
                handler.deactivateConnection(n.connectionPath, n.devicePath);
            else
                nb.lastError = out.trim() || i18n("Could not disconnect");
        });
    }

    // A connected network: this also keeps the device from rejoining at once.
    function disconnectFrom(n) {
        handler.deactivateConnection(n.connectionPath, n.devicePath);
    }

    function forget(n) {
        if (n.connectionPath)
            handler.removeConnection(n.connectionPath);
    }
}
