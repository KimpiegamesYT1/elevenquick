// Do Not Disturb via Plasma's notification settings. Loaded through a Loader.
import QtQuick
import org.kde.notificationmanager as NotificationManager

Item {
    id: nb
    property int tick: 0

    NotificationManager.Settings {
        id: settings
        Component.onCompleted: if ("live" in settings) settings.live = true
    }

    readonly property bool active: {
        nb.tick;
        const d = settings.notificationsInhibitedUntil;
        const timed = !!d && !isNaN(d) && d > new Date();
        return timed || !!settings.notificationsInhibitedByApplication;
    }

    function toggle() {
        if (active) {
            settings.notificationsInhibitedUntil = undefined;
            try { settings.revokeApplicationInhibitions(); } catch (e) {}
        } else {
            const d = new Date();
            d.setFullYear(d.getFullYear() + 1);
            settings.notificationsInhibitedUntil = d;
        }
        settings.save();
        nb.tick++;
    }

    Timer { interval: 4000; running: true; repeat: true; onTriggered: nb.tick++ }
}
