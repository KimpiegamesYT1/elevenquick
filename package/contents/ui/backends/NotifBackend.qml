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

    readonly property bool timed: {
        nb.tick;
        const d = settings.notificationsInhibitedUntil;
        return !!d && !isNaN(d) && d > new Date();
    }
    readonly property bool active: timed || !!settings.notificationsInhibitedByApplication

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

    // A timed "Do not disturb" ends on its own; re-check only while one is set.
    Timer { interval: 30000; repeat: true; running: nb.timed; onTriggered: nb.tick++ }
}
