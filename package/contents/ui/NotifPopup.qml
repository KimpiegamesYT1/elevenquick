// One notification popup. Created by NotifHost's Instantiator for each row of
// the popup model; NotifHost places it on screen.
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.notificationmanager as NotificationManager

PlasmaCore.Dialog {
    id: pop

    required property var model
    required property int index
    property var host

    readonly property int notificationId: model.notificationId
    readonly property bool resident: !!model.resident
    readonly property bool isTransient: !!model.transient
    readonly property bool isJob: model.type === NotificationManager.Notifications.JobType
    readonly property bool hasSomeActions: !!model.hasDefaultAction || (model.actionLabels || []).length > 0
                                           || !!model.hasReplyAction || !!model.configureActionLabel

    // Same timeouts as Plasma: -1 = the configured default (+5 s with files),
    // 0 = stays until closed; running jobs hide after the default unless
    // "keep job popups open" is on. ElevenQuick's own "Close popups" setting
    // replaces the default and app-chosen timeouts, but never makes a popup
    // that should stay (timeout 0, critical) go away.
    readonly property bool isCritical: model.urgency === NotificationManager.Notifications.CriticalUrgency
    readonly property int fileBonus: (model.urls || []).length > 0 ? 5000 : 0
    readonly property int ownTimeout: isCritical ? 0 : host.timeoutMode === 1 ? host.timeoutSecs * 1000
                                    : host.timeoutMode === 2 ? host.dynamicTimeout(model.summary, model.body, (model.actionLabels || []).length > 0)
                                    : 0
    // Dynamic only: extra time for the popups it appeared next to. Set once.
    property int queueBonus: 0
    property bool queued: false
    readonly property int defaultTimeout: (ownTimeout > 0 ? ownTimeout + queueBonus : host.settings.popupTimeout) + fileBonus
    readonly property int dismissTimeout: !host.settings.permanentJobPopups && isJob
                                          && model.jobState !== NotificationManager.Notifications.JobStateStopped ? defaultTimeout : 0
    readonly property int effectiveTimeout: isCritical && model.timeout === -1 ? 0
                                          : model.timeout === -1 ? defaultTimeout
                                          : dismissTimeout ? dismissTimeout
                                          : (model.timeout > 0 && ownTimeout > 0) ? defaultTimeout
                                          : model.timeout

    // The popup draws Plasma's dialog background and shadow itself (instead of
    // the Dialog doing it) so the whole thing can fade out when it closes;
    // KWin's "sliding notifications" effect still slides it in.
    backgroundHints: PlasmaCore.Dialog.NoBackground
    type: model.urgency === NotificationManager.Notifications.CriticalUrgency
          ? PlasmaCore.Dialog.CriticalNotification : PlasmaCore.Dialog.Notification
    flags: Qt.WindowDoesNotAcceptFocus | Qt.WindowStaysOnTopHint
    location: PlasmaCore.Types.Floating
    hideOnWindowDeactivate: false
    visible: false

    // Changes when the app sends an update (jobs update constantly, so not those).
    readonly property string stamp: isJob ? "" : String(model.updated || "")
    onStampChanged: refresh()
    // An app replacing its notification starts the countdown over, and brings
    // back a popup that was already fading out.
    // A running Timer restarts by itself on a new interval, the time bar doesn't.
    onEffectiveTimeoutChanged: Qt.callLater(refresh)
    function refresh() {
        if (leaving) {
            outAnim.stop();
            afterLeave = null;
            fader.opacity = 1;
            fader.scale = 1;
            leaving = false;    // the timer starts again by itself
        } else if (timer.running) {
            timer.restart();
            if (drain.running)
                drain.restart();
        }
    }

    function idx() { return host.popupModel.index(index, 0); }

    // Room around the visible popup for its shadow; NotifHost places the
    // visible part, not the window.
    readonly property int padLeft: shadowSvg.margins.left
    readonly property int padRight: shadowSvg.margins.right
    readonly property int padTop: shadowSvg.margins.top
    readonly property int padBottom: shadowSvg.margins.bottom

    // Fade out first, then let the model drop the popup.
    property bool leaving: false
    property var afterLeave: null
    function leave(fn) {
        if (leaving) return;
        leaving = true;
        afterLeave = fn;
        outAnim.start();
    }

    function expire() {
        // Keep it in the history (usable) when it has actions, unless the app said it's transient.
        if (resident || (hasSomeActions && !isTransient))
            model.expired = true;
        else
            host.popupModel.expire(idx());
    }
    function activate() {
        if (model.hasDefaultAction)
            host.popupModel.invokeDefaultAction(idx(), host.behavior(resident));
    }

    mainItem: Item {
        id: root
        width: pop.host.popupWidth + pop.padLeft + pop.padRight
        implicitWidth: width
        implicitHeight: card.implicitHeight + bg.margins.top + bg.margins.bottom + Kirigami.Units.smallSpacing * 2
                        + pop.padTop + pop.padBottom
        height: implicitHeight

        Item {
            id: fader
            anchors.fill: parent
            opacity: 0
            transformOrigin: Item.Center

            KSvg.FrameSvgItem {
                id: shadowSvg
                anchors.fill: parent
                imagePath: "dialogs/background"
                prefix: "shadow"
            }
            KSvg.FrameSvgItem {
                id: bg
                anchors {
                    fill: parent
                    leftMargin: pop.padLeft; rightMargin: pop.padRight
                    topMargin: pop.padTop; bottomMargin: pop.padBottom
                }
                // Solid: the normal one is see-through and counts on KWin's blur.
                imagePath: "solid/dialogs/background"

                HoverHandler {
                    id: hover
                    onHoveredChanged: if (hovered) pop.model.read = true
                }
                // Behind the card: clicks on its buttons go to the buttons.
                MouseArea {
                    anchors.fill: parent
                    cursorShape: pop.model.hasDefaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: pop.activate()
                }

                NotifCard {
                    id: card
                    anchors {
                        left: parent.left; right: parent.right; top: parent.top
                        leftMargin: bg.margins.left + Kirigami.Units.smallSpacing
                        rightMargin: bg.margins.right + Kirigami.Units.smallSpacing
                        topMargin: bg.margins.top + Kirigami.Units.smallSpacing
                    }
                    host: pop.host
                    m: pop.model
                    inPopup: true
                    // Loading took part of the time: start over once it's there.
                    onPreviewLoaded: pop.refresh()
                    onCloseClicked: {
                        const job = jobRunning;
                        pop.leave(() => {
                            if (job) pop.model.dismissed = true;    // a running job only hides
                            else pop.host.popupModel.close(pop.idx());
                        });
                    }
                    onActionClicked: name => {
                        const m = pop.host.popupModel, i = pop.idx();
                        if (name === "__suspend") m.suspendJob(i);
                        else if (name === "__resume") m.resumeJob(i);
                        else if (name === "__kill") m.killJob(i);
                        else m.invokeAction(i, name, pop.host.behavior(pop.resident));
                    }
                }
            }
        }

        NumberAnimation {
            id: inAnim
            target: fader; property: "opacity"; to: 1
            duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic
        }
        SequentialAnimation {
            id: outAnim
            ParallelAnimation {
                NumberAnimation { target: fader; property: "opacity"; to: 0; duration: Kirigami.Units.longDuration * 1.5; easing.type: Easing.InOutQuad }
                NumberAnimation { target: fader; property: "scale"; to: 0.96; duration: Kirigami.Units.longDuration * 1.5; easing.type: Easing.InOutQuad }
            }
            ScriptAction { script: { const f = pop.afterLeave; pop.afterLeave = null; if (f) f(); } }
        }

        Timer {
            id: timer
            interval: pop.effectiveTimeout
            running: pop.visible && !hover.hovered && interval > 0 && !pop.leaving
            onTriggered: pop.leave(() => {
                if (pop.dismissTimeout) pop.model.dismissed = true;
                else pop.expire();
            })
        }
        // Time bar: runs down with the timer, refills while the mouse is over it.
        NumberAnimation {
            id: drain
            target: card
            property: "remaining"
            from: 1
            to: 0
            duration: timer.interval
            running: timer.running && card.showTimeBar
        }
        NumberAnimation {
            target: card
            property: "remaining"
            to: 1
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
            running: hover.hovered && card.showTimeBar
        }
        Binding { target: card; property: "showTimeBar"; value: pop.effectiveTimeout > 0 && pop.host.settings.showPopupTimeout }
    }

    onVisibleChanged: {
        if (!visible)
            return;
        if (!queued) {
            queued = true;
            if (host.timeoutMode === 2)
                queueBonus = host.queueTime(pop);
        }
        if (fader.opacity === 0 && !leaving)
            inAnim.start();
    }

    Component.onCompleted: {
        if (host.inhibited)
            model.wasAddedDuringInhibition = false;   // already seen, don't count it in the summary
        // Let apps that showed a popup show up in the notification settings.
        if (model.type === NotificationManager.Notifications.NotificationType && model.desktopEntry && !model.notifyRcName) {
            host.settings.registerKnownApplication(model.desktopEntry);
            host.settings.save();
        }
        // The popup handles the timeout from now on.
        host.popupModel.stopTimeout(idx());
    }
}
