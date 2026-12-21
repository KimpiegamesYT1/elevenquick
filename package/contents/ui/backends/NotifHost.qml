// Notification server and popups, for setups without Plasma's own
// Notifications applet (which normally lives in the standard System Tray).
//
// Creating a NotificationManager.Notifications model is what makes plasmashell
// take the org.freedesktop.Notifications name: without it `notify-send` hangs
// until D-Bus activation gives up. The popups follow Plasma's notification
// notifSettings (position, timeout, low priority, blocked apps, Do not disturb).
//
// To avoid double popups ElevenQuick stays quiet whenever Plasma's applet is
// around (setting "Notification popups": automatic / ElevenQuick / Plasma).
// Loaded through a Loader: without the module only this feature is missing.
import QtQuick
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import "../lib/util.js" as U
import "../shared"
import ".."

Item {
    id: nh

    property var qs
    readonly property Item visualParent: qs ? qs.compactRepresentationItem : null

    // ------------------------------------------------ who shows popups?
    // 0 = automatic, 1 = always ElevenQuick, 2 = leave it to Plasma
    readonly property int mode: Plasmoid.configuration.notifPopups
    // From the panel layout: is Plasma's Notifications applet in a panel (or a
    // standard System Tray) on a screen that is connected? -1 = not known yet.
    // (Plasma's applet can't be asked directly: its QML singleton lives in a
    // separate instance that ElevenQuick can't see.)
    property int plasmaInConfig: -1
    readonly property bool plasmaHandles: mode === 2 || (mode === 0 && plasmaInConfig !== 0)
    // One instance is enough when the widget sits on several panels.
    readonly property bool showPopups: !plasmaHandles && PopupOwner.owner === nh
    function claim() {
        if (!plasmaHandles && !PopupOwner.owner)
            PopupOwner.owner = nh;
        else if (plasmaHandles && PopupOwner.owner === nh)
            PopupOwner.owner = null;
    }
    onPlasmaHandlesChanged: claim()
    Component.onCompleted: claim()
    Component.onDestruction: if (PopupOwner.owner === nh) PopupOwner.owner = null
    Connections {
        target: PopupOwner
        function onOwnerChanged() { if (!PopupOwner.owner) Qt.callLater(nh.claim); }
    }

    property bool checking: false
    function checkConfig() {
        if (checking || !qs)
            return;
        checking = true;
        const helper = U.localPath(Qt.resolvedUrl("../../code/plasmanotif.py"));
        qs.run("python3 -I -B " + U.q(helper) + " " + Qt.application.screens.length, out => {
            nh.checking = false;
            // No answer (no python3, unreadable layout): assume Plasma does it,
            // rather than showing everything twice.
            const m = /plasma=([01])/.exec(out || "");
            nh.plasmaInConfig = m ? Number(m[1]) : -1;
        });
    }
    onModeChanged: checkConfig()
    onQsChanged: checkConfig()
    // Screens coming and going show or hide panels; the layout itself is
    // re-read now and then, in case a System Tray was added or removed.
    Connections {
        target: Qt.application
        function onScreensChanged() { screenTimer.restart(); }
    }
    Timer { id: screenTimer; interval: 3000; onTriggered: nh.checkConfig() }
    Timer { interval: 120000; repeat: true; running: nh.mode === 0; onTriggered: nh.checkConfig() }

    // ------------------------------------------------------- notifSettings
    NotificationManager.Settings {
        id: notifSettings
        Component.onCompleted: if ("live" in notifSettings) notifSettings.live = true
    }
    readonly property alias settings: notifSettings

    // When popups close: 0 = System Settings, 1 = fixed seconds, 2 = dynamic.
    readonly property int timeoutMode: Plasmoid.configuration.notifTimeoutMode
    readonly property int timeoutSecs: Math.max(1, Plasmoid.configuration.notifTimeoutSecs)
    readonly property bool previews: Plasmoid.configuration.notifPreviews
    readonly property bool codes: Plasmoid.configuration.notifCodes
    // Dynamic: about 3.5 s for a few words, plus reading time (~240 words/min),
    // a bit extra when there are buttons to reach; never more than 16 s.
    // With codes on, a one-time code stays at least 10 s, to type it over.
    function dynamicTimeout(summary, body, hasActions) {
        // Only the message itself counts for reading time, not the title.
        // Entities don't split words ("don&apos;t"), links aren't read word by word.
        const media = previews ? U.mediaLink(body) : null;
        const text = String(body || "").replace(/<[^>]*>/g, " ").replace(/&[a-z#0-9]+;/gi, "'")
                                       .replace(/https?:\/\/\S+/gi, " link ").trim();
        const words = text ? text.split(/\s+/).length : 0;
        const ms = 2500 + words * 250 + (hasActions ? 1500 : 0);
        // A picture needs a moment to look at.
        const least = codes && U.findCode((summary || "") + "\n" + (body || "")) ? 10000 : media ? 5500 : 3500;
        return Math.round(Math.min(16000, Math.max(least, ms)));
    }

    // Popups on screen together are read one after another, so a new one gets
    // half the time of those already showing on top (at most 8 s extra).
    function queueTime(popup) {
        let ms = 0;
        for (let i = 0; i < popups.count; i++) {
            const p = popups.objectAt(i);
            if (p && p !== popup && p.visible && !p.leaving && p.effectiveTimeout > 0)
                ms += (p.effectiveTimeout - p.queueBonus) / 2;
        }
        return Math.round(Math.min(8000, ms));
    }

    property int tick: 0
    readonly property bool inhibited: {
        nh.tick;
        if (!NotificationManager.Server.valid)
            return false;
        const d = notifSettings.notificationsInhibitedUntil;
        return (!!d && !isNaN(d) && d > new Date()) || !!notifSettings.notificationsInhibitedByApplication
               || (!!notifSettings.inhibitNotificationsWhenFullscreen && nh.fullscreen)
               || (!!notifSettings.inhibitNotificationsWhenScreensMirrored && nh.mirrored);
    }
    // Plasma's applet works these two out itself, so without it we have to.
    Loader {
        id: fullscreenL
        active: nh.showPopups && !!notifSettings.inhibitNotificationsWhenFullscreen
        source: "FullscreenWatch.qml"
    }
    readonly property bool fullscreen: !!fullscreenL.item && fullscreenL.item.fullscreen
    readonly property bool mirrored: {
        const s = Qt.application.screens;
        for (let i = 1; i < s.length; i++) {
            for (let j = 0; j < i; j++) {
                if (s[i].virtualX === s[j].virtualX && s[i].virtualY === s[j].virtualY)
                    return true;
            }
        }
        return false;
    }
    Timer { interval: 15000; repeat: true; running: true; onTriggered: nh.tick++ }
    Connections {
        target: notifSettings
        function onNotificationsInhibitedUntilChanged() { nh.tick++; }
    }
    // Plasma's applet does this itself when it is the one showing popups.
    onInhibitedChanged: {
        if (!showPopups)
            return;
        NotificationManager.Server.inhibited = inhibited;
        if (!inhibited) {
            popupModel.showInhibitionSummary(notifSettings.lowPriorityHistory ? NotificationManager.Notifications.LowUrgency
                                                                         : NotificationManager.Notifications.NormalUrgency,
                                             notifSettings.historyBlacklistedApplications, notifSettings.historyBlacklistedServices);
        }
    }
    Connections {
        target: nh
        function onShowPopupsChanged() { if (nh.showPopups) NotificationManager.Server.inhibited = nh.inhibited; }
    }

    // --------------------------------------------------------- models
    readonly property alias popupModel: popupModel
    readonly property alias historyModel: historyModel
    readonly property int unreadCount: historyModel.unreadNotificationsCount

    NotificationManager.Notifications {
        id: popupModel
        limit: Math.max(1, Math.ceil(nh.screenRect.height / (Kirigami.Units.gridUnit * 4)))
        showExpired: false
        showDismissed: false
        showAddedDuringInhibition: false
        blacklistedDesktopEntries: notifSettings.popupBlacklistedApplications
        blacklistedNotifyRcNames: notifSettings.popupBlacklistedServices
        whitelistedDesktopEntries: nh.inhibited ? notifSettings.doNotDisturbPopupWhitelistedApplications : []
        whitelistedNotifyRcNames: nh.inhibited ? notifSettings.doNotDisturbPopupWhitelistedServices : []
        showJobs: notifSettings.jobsInNotifications
        sortMode: NotificationManager.Notifications.SortByTypeAndUrgency
        sortOrder: Qt.AscendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        window: nh.visualParent ? nh.visualParent.Window.window : null
        urgencies: {
            let u = 0;
            if (!nh.inhibited || notifSettings.criticalPopupsInDoNotDisturbMode)
                u |= NotificationManager.Notifications.CriticalUrgency;
            if (!nh.inhibited)
                u |= NotificationManager.Notifications.NormalUrgency;
            if (!nh.inhibited && notifSettings.lowPriorityPopups)
                u |= NotificationManager.Notifications.LowUrgency;
            return u;
        }
    }

    NotificationManager.Notifications {
        id: historyModel
        showExpired: true
        showDismissed: true
        showJobs: notifSettings.jobsInNotifications
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
        ignoreBlacklistDuringInhibition: true
        blacklistedDesktopEntries: notifSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: notifSettings.historyBlacklistedServices
        urgencies: NotificationManager.Notifications.CriticalUrgency | NotificationManager.Notifications.NormalUrgency
                   | (notifSettings.lowPriorityHistory ? NotificationManager.Notifications.LowUrgency : 0)
    }

    function popupIdx(i) { return popupModel.index(i, 0); }
    function behavior(resident) {
        return resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close;
    }
    function markAllRead() { historyModel.lastRead = undefined; }   // undefined = now
    function clearHistory() { historyModel.clear(NotificationManager.Notifications.ClearExpired); }

    // ---------------------------------------------------------- popups
    Instantiator {
        id: popups
        model: nh.showPopups ? popupModel : null
        delegate: NotifPopup {
            host: nh
            // The window only gets its real size once it is shown: place it again then.
            onHeightChanged: nh.positionSoon()
            onWidthChanged: nh.positionSoon()
            onPadTopChanged: nh.positionSoon()
        }
        onObjectAdded: (index, object) => {
            nh.positionPopups();
            // Shown by positionPopups() once it has its real size: on Wayland a
            // window that is mapped too early can stay where it first appeared.
            nh.positionLater();
            if (!notifSettings.notificationSoundsInhibited)
                popupModel.playSoundHint(popupModel.index(index, 0));
        }
        onObjectRemoved: (index, object) => {
            // The popup may go for a filter change: the model takes over the timeout again.
            popupModel.startTimeout(object.notificationId);
            nh.positionSoon();
        }
    }

    // ------------------------------------------------------- placement
    // Same rules as Plasma's applet (with a smaller corner gap), measured from ElevenQuick's own button.
    // Tucked into the corner, close to the panel (like Windows 11 / Plasma 6).
    readonly property int popupWidth: (popupLocation & Qt.AlignHCenter) ? Kirigami.Units.gridUnit * 22 : Kirigami.Units.gridUnit * 20
    readonly property int edgeDistance: Kirigami.Units.largeSpacing * 1.5
    readonly property int popupSpacing: Kirigami.Units.largeSpacing
    readonly property real maxScreenFill: 0.8

    readonly property int popupLocation: {
        switch (notifSettings.popupPosition) {
        case NotificationManager.Settings.TopLeft: return Qt.AlignTop | Qt.AlignLeft;
        case NotificationManager.Settings.TopCenter: return Qt.AlignTop | Qt.AlignHCenter;
        case NotificationManager.Settings.TopRight: return Qt.AlignTop | Qt.AlignRight;
        case NotificationManager.Settings.BottomLeft: return Qt.AlignBottom | Qt.AlignLeft;
        case NotificationManager.Settings.BottomCenter: return Qt.AlignBottom | Qt.AlignHCenter;
        case NotificationManager.Settings.BottomRight: return Qt.AlignBottom | Qt.AlignRight;
        }
        // Close to the widget: the panel edge decides, the rest is worked out below.
        let a = 0;
        if (Plasmoid.location === PlasmaCore.Types.LeftEdge) a |= Qt.AlignLeft;
        else if (Plasmoid.location === PlasmaCore.Types.RightEdge) a |= Qt.AlignRight;
        if (Plasmoid.location === PlasmaCore.Types.TopEdge) a |= Qt.AlignTop;
        else if (Plasmoid.location === PlasmaCore.Types.BottomEdge) a |= Qt.AlignBottom;
        return a;
    }
    onPopupLocationChanged: positionSoon()

    // The whole free screen area (minus panels). Plasma narrows this to the
    // panel's width for "close to the widget", which leaves popups floating
    // away from the corner with a centred or shorter panel; ElevenQuick
    // always uses the real screen corner.
    readonly property rect screenRect: {
        const c = Plasmoid.containment;
        if (!c)
            return Qt.rect(0, 0, -1, -1);
        return Qt.rect(c.screenGeometry.x + c.availableScreenRect.x, c.screenGeometry.y + c.availableScreenRect.y,
                       c.availableScreenRect.width, c.availableScreenRect.height);
    }
    onScreenRectChanged: positionSoon()

    // Right after the current changes, so a popup that grows or closes doesn't
    // sit in the wrong place first; positionLater() is for ones not ready yet.
    function positionSoon() { Qt.callLater(nh.positionPopups); }
    function positionLater() { repositionTimer.start(); }
    Timer { id: repositionTimer; interval: 100; onTriggered: nh.positionPopups() }
    Connections {
        target: nh.visualParent ? nh.visualParent.Window.window : null
        function onXChanged() { nh.positionSoon(); }
        function onYChanged() { nh.positionSoon(); }
        function onWidthChanged() { nh.positionSoon(); }
        function onHeightChanged() { nh.positionSoon(); }
    }

    function positionPopups() {
        const sr = screenRect;
        // Never guess: without a real screen the popups would end up in a corner.
        if (sr.width <= 0 || sr.height <= 0 || !visualParent)
            return;
        let loc = popupLocation;
        const win = visualParent.Window.window;
        if (win && !(loc & (Qt.AlignLeft | Qt.AlignHCenter | Qt.AlignRight))) {
            const cx = visualParent.mapToItem(null, 0, 0).x + visualParent.width / 2;
            loc |= (cx < win.width / 2) ? Qt.AlignLeft : Qt.AlignRight;
        }
        if (!(loc & (Qt.AlignTop | Qt.AlignBottom))) {
            const cy = visualParent.mapToGlobal(0, visualParent.height / 2).y;
            loc |= (cy < sr.y + sr.height / 2) ? Qt.AlignTop : Qt.AlignBottom;
        }

        // A floating panel reserves more room than it shows: measure from the
        // panel itself when the popups sit on its side of the screen.
        let top = sr.y, bottom = sr.y + sr.height;
        const pg = visualParent.mapToGlobal(0, 0);
        if (Plasmoid.location === PlasmaCore.Types.BottomEdge && (loc & Qt.AlignBottom) && pg.y > sr.y + sr.height / 2)
            bottom = Math.max(bottom, pg.y);
        else if (Plasmoid.location === PlasmaCore.Types.TopEdge && (loc & Qt.AlignTop) && pg.y < sr.y + sr.height / 2)
            top = Math.min(top, pg.y + visualParent.height);

        let y = (loc & Qt.AlignBottom) ? bottom - edgeDistance : top + edgeDistance;
        for (let i = 0; i < popups.count; i++) {
            const p = popups.objectAt(i);
            if (!p)
                continue;
            // The window has room for the shadow around the visible popup;
            // lay out the visible part. (A hidden Dialog reports size 0, so
            // the size comes from its content.)
            const pw = p.mainItem.width - p.padLeft - p.padRight;
            const ph = p.mainItem.height - p.padTop - p.padBottom;
            if (pw <= 0 || ph <= 0) {   // not laid out yet: try again shortly
                positionLater();
                continue;
            }
            let vx;
            if (sr.width < pw || (loc & Qt.AlignHCenter))
                vx = sr.x + (sr.width - pw) / 2;
            else if (loc & Qt.AlignLeft)
                vx = sr.x + edgeDistance;
            else
                vx = sr.x + sr.width - edgeDistance - pw;
            p.x = vx - p.padLeft;

            let vy;
            if (loc & Qt.AlignTop) {
                vy = y;
                y += ph + popupSpacing;
            } else {
                y -= ph;
                vy = y;
                y -= popupSpacing;
            }
            p.y = vy - p.padTop;
            // At most 80% of the screen, but always at least one popup.
            p.visible = i === 0 || ((loc & Qt.AlignTop) ? (vy + ph < sr.y + sr.height * maxScreenFill)
                                                       : (vy > sr.y + sr.height * (1 - maxScreenFill)));
        }
    }

    // ------------------------------------------------------- helpers
    function timeText(d) {
        if (!d || isNaN(d))
            return "";
        const mins = Math.floor((Date.now() - d.getTime()) / 60000);
        if (mins < 1) return i18n("Just now");
        if (mins < 60) return i18np("%1 min ago", "%1 min ago", mins);
        const today = new Date(); today.setHours(0, 0, 0, 0);
        return d >= today ? Qt.formatTime(d, Qt.locale().timeFormat(Locale.ShortFormat))
                          : Qt.formatDate(d, Qt.locale().dateFormat(Locale.ShortFormat));
    }
}
