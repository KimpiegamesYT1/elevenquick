// Power profiles over D-Bus (power-profiles-daemon or tuned-ppd), so it
// works without the powerprofilesctl command. Live. Loaded through a Loader.
import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "../lib/util.js" as U

Item {
    id: pp

    readonly property string service: "net.hadess.PowerProfiles"
    property int rev: 0
    readonly property string active: { pp.rev; return U.str(props.properties.ActiveProfile); }
    readonly property var profiles: {
        pp.rev;
        const a = props.properties.Profiles || [];
        const out = [];
        for (let i = 0; i < a.length; i++)
            out.push(U.str(a[i].Profile));
        return out;
    }
    readonly property bool available: profiles.indexOf("power-saver") >= 0
    readonly property bool saver: active === "power-saver"

    DBus.Properties {
        id: props
        busType: DBus.BusType.System
        service: pp.service
        path: "/net/hadess/PowerProfiles"
        iface: pp.service
        onPropertiesChanged: pp.rev++
        onRefreshed: pp.rev++
    }

    function setProfile(name, cb) {
        const r = DBus.SystemBus.asyncCall({
            service: service, path: "/net/hadess/PowerProfiles",
            iface: "org.freedesktop.DBus.Properties", member: "Set",
            arguments: [new DBus.string(service), new DBus.string("ActiveProfile"), new DBus.variant(name)]
        });
        r.finished.connect(() => {
            props.update("ActiveProfile");
            if (cb)
                cb(r.isError ? r.error.message : "");
        });
    }
}
