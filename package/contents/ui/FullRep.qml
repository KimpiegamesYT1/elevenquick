import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Item {
    id: full

    property var qs
    readonly property var cfg: Plasmoid.configuration
    readonly property var upd: qs.updater
    readonly property int pad: Kirigami.Units.smallSpacing * 2
    // The power page doesn't scroll, so the popup grows to fit it.
    // Lots of tiles on a small screen: the main page scrolls instead of running off it.
    readonly property int maxH: {
        const c = Plasmoid.containment;
        const avail = c && c.availableScreenRect ? c.availableScreenRect.height : 0;
        return avail > 0 ? Math.max(Kirigami.Units.gridUnit * 18, avail - Kirigami.Units.gridUnit * 3) : 100000;
    }
    readonly property int h: Math.min(maxH, (qs.page !== "" ? Math.max(content.implicitHeight, Kirigami.Units.gridUnit * 18,
                                   qs.page === "power" && pageLoader.item ? pageLoader.item.implicitHeight : 0)
                                             : content.implicitHeight) + pad * 2)

    Layout.minimumWidth: cfg.popupWidth
    Layout.preferredWidth: cfg.popupWidth
    Layout.maximumWidth: cfg.popupWidth
    Layout.minimumHeight: h
    Layout.preferredHeight: h
    Layout.maximumHeight: h

    // Escape on a sub-page goes back to the main page first.
    Keys.onEscapePressed: event => {
        if (full.qs.page !== "") {
            full.qs.page = "";
            event.accepted = true;
        } else {
            event.accepted = false;
        }
    }

    Component {
        id: shortcutGrid
        GridLayout {
            columns: Math.max(1, full.cfg.shortcutColumns)
            columnSpacing: full.cfg.spacing
            rowSpacing: full.cfg.spacing
            Repeater {
                model: full.qs.shortcuts
                delegate: ShortcutTile { qs: full.qs; entry: modelData }
            }
        }
    }

    // Sub-page (Wi-Fi / Bluetooth) slides over the main page, same popup size.
    Loader {
        id: pageLoader
        anchors { fill: parent; margins: full.pad }
        active: full.qs.page !== ""
        visible: active
        sourceComponent: full.qs.page === "wifi" ? wifiPage : full.qs.page === "bluetooth" ? btPage
                       : full.qs.page === "power" ? powerPage
                       : full.qs.page === "notifications" ? notifPage
                       : full.qs.page === "sound" ? soundPage : full.qs.page === "mic" ? micPage
                       : full.qs.page === "speedtest" ? speedPage : null
        opacity: 0
        onLoaded: { opacity = 0; slideIn.restart(); }
        // Slid with a transform: animating the margins would lay the whole
        // page out again on every frame.
        transform: Translate { id: slideShift }
        ParallelAnimation {
            id: slideIn
            NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
            NumberAnimation { target: slideShift; property: "x"; from: 30; to: 0; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }
    }
    Component { id: wifiPage; WifiPage { qs: full.qs } }
    Component { id: btPage; BluetoothPage { qs: full.qs } }
    Component { id: powerPage; PowerPage { qs: full.qs } }
    Component { id: notifPage; NotifPage { qs: full.qs } }
    // By URL: SoundPage needs the audio module, which may be missing.
    Component { id: soundPage; Loader { Component.onCompleted: setSource("SoundPage.qml", { qs: full.qs, input: false }) } }
    Component { id: micPage; Loader { Component.onCompleted: setSource("SoundPage.qml", { qs: full.qs, input: true }) } }
    Component { id: speedPage; SpeedTestPage { qs: full.qs } }

    Flickable {
        id: flick
        anchors.fill: parent
        visible: full.qs.page === ""
        contentHeight: content.implicitHeight + full.pad * 2
        // Only when it doesn't fit; the volume bubble may stick out otherwise.
        readonly property bool overflows: contentHeight > height + 1
        interactive: overflows
        clip: overflows
        boundsBehavior: Flickable.StopAtBounds
        PC3.ScrollBar.vertical: PC3.ScrollBar { policy: flick.overflows ? PC3.ScrollBar.AsNeeded : PC3.ScrollBar.AlwaysOff }

    ColumnLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: full.pad }
        spacing: full.cfg.spacing * 1.5

        // Update banner: at the very top; one click installs and restarts Plasma.
        // Coloured with the theme's green.
        Rectangle {
            Layout.fillWidth: true
            visible: full.upd.available || full.upd.phase === "installing" || full.upd.phase === "installed"
                     || (full.upd.phase === "error" && full.upd.available)
            implicitHeight: updRow.implicitHeight + Kirigami.Units.smallSpacing * 3
            radius: Math.min(full.cfg.cornerRadius, height / 2)
            color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.2)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.6)

            RowLayout {
                id: updRow
                anchors { fill: parent; leftMargin: Kirigami.Units.largeSpacing; rightMargin: Kirigami.Units.smallSpacing * 1.5 }
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: full.upd.phase === "installed" ? "dialog-ok-apply"
                          : full.upd.phase === "error" ? "dialog-error" : "update-none"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    color: full.upd.phase === "error" ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.positiveTextColor
                    isMask: true
                }
                PC3.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: full.upd.phase === "installing" ? i18n("Updating to %1…", full.upd.latest)
                        : full.upd.phase === "installed" ? i18n("Updated, restarting Plasma…")
                        : full.upd.phase === "error" ? full.upd.error
                        : i18n("Version %1 is available", full.upd.latest)
                }
                PC3.BusyIndicator {
                    visible: full.upd.phase === "installing"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    running: visible
                }
                // Filled green pill; the theme's flat button looked lost here.
                Rectangle {
                    id: updBtn
                    visible: full.upd.phase !== "installing"
                    implicitWidth: updText.implicitWidth + Kirigami.Units.gridUnit * 1.6
                    implicitHeight: updText.implicitHeight + Kirigami.Units.smallSpacing * 2.5
                    radius: height / 2
                    color: updMa.pressed ? Qt.darker(Kirigami.Theme.positiveTextColor, 1.2)
                         : updMa.containsMouse || activeFocus ? Qt.lighter(Kirigami.Theme.positiveTextColor, 1.15)
                         : Kirigami.Theme.positiveTextColor
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

                    function activate() {
                        full.upd.phase === "installed" ? full.upd.restartPlasma() : full.upd.install();
                    }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: updText.text
                    Accessible.onPressAction: activate()
                    Keys.onReturnPressed: activate()
                    Keys.onSpacePressed: activate()

                    PC3.Label {
                        id: updText
                        anchors.centerIn: parent
                        text: full.upd.phase === "installed" ? i18n("Restart")
                            : full.upd.phase === "error" ? i18n("Try again") : i18n("Update")
                        readonly property color bg: Kirigami.Theme.positiveTextColor
                        color: (0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b) > 0.45 ? "#1a1a1a" : "#ffffff"
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: updMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: updBtn.activate()
                    }
                }
            }
        }

        // Shortcuts (top)
        Loader {
            Layout.fillWidth: true
            active: full.cfg.showShortcuts && full.cfg.shortcutsOnTop && full.qs.shortcuts.length > 0
            visible: active
            sourceComponent: shortcutGrid
        }

        // Toggle tiles
        GridLayout {
            Layout.fillWidth: true
            columns: Math.max(1, full.cfg.columns)
            columnSpacing: full.cfg.spacing
            rowSpacing: full.cfg.spacing
            Repeater {
                model: full.qs.tileKeys
                delegate: Tile { qs: full.qs; key: modelData }
            }
        }

        MediaCard {
            Layout.fillWidth: true
            visible: full.qs.media !== null && full.qs.media.available
            qs: full.qs
            radiusMax: full.cfg.cornerRadius
        }

        // Sliders
        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            // Not "brightRow.visible || volRow.visible": a child of a hidden item
            // reads as hidden too, so once both were briefly unavailable at
            // start-up (audio and brightness need a moment) the sliders never came back.
            readonly property bool showBright: full.cfg.showBrightness && full.qs.brightHw
            readonly property bool showVol: full.cfg.showVolume && full.qs.hasVolume
            visible: showBright || showVol

            SliderRow {
                id: brightRow
                Layout.fillWidth: true
                visible: parent.showBright
                qs: full.qs
                icon: "brightness-high"
                tip: i18n("Brightness")
                value: full.qs.brightness
                minimum: 0.01
                more: "kcm_powerdevilprofilesconfig"
                onUserMoved: v => full.qs.setBrightness(v)
            }
            SliderRow {
                id: volRow
                Layout.fillWidth: true
                visible: parent.showVol
                qs: full.qs
                icon: full.qs.volumeIcon
                maximum: full.qs.maxVolume
                tip: full.qs.muted ? i18n("Unmute") : i18n("Mute")
                value: full.qs.muted ? 0 : full.qs.volume
                more: "kcm_pulseaudio"
                morePage: full.qs.pa ? "sound" : ""
                moreTip: full.qs.pa ? i18n("Choose output") : i18n("More settings")
                onUserMoved: v => full.qs.setVolume(v)
                onIconClicked: full.qs.toggleMute()
            }
        }

        // Shortcuts (bottom)
        Loader {
            Layout.fillWidth: true
            active: full.cfg.showShortcuts && !full.cfg.shortcutsOnTop && full.qs.shortcuts.length > 0
            visible: active
            sourceComponent: shortcutGrid
        }

        // Only there while a USB drive is plugged in, or just after ejecting.
        UsbCard {
            Layout.fillWidth: true
            visible: full.qs.usbDrives.length > 0 || full.qs.usbBusy || full.qs.usbMsg !== ""
            qs: full.qs
            radiusMax: full.cfg.cornerRadius
        }

        // Footer
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            visible: full.cfg.showFooter
            color: Kirigami.Theme.textColor
            opacity: 0.1
        }
        RowLayout {
            Layout.fillWidth: true
            visible: full.cfg.showFooter
            spacing: Kirigami.Units.smallSpacing

            readonly property bool showBat: full.cfg.showBattery && full.qs.hasBattery

            Kirigami.Icon {
                visible: parent.showBat || full.qs.netHw
                source: parent.showBat ? full.qs.batteryIcon : full.qs.netIcon
                Layout.preferredWidth: Kirigami.Units.gridUnit
                Layout.preferredHeight: Kirigami.Units.gridUnit
                Layout.leftMargin: Kirigami.Units.smallSpacing
                // Opens the battery page; deliberately no hover effect.
                TapHandler { enabled: parent.parent.showBat; onTapped: full.qs.page = "power" }
            }
            PC3.Label {
                Layout.fillWidth: true
                // Opens the battery page; deliberately no hover effect.
                TapHandler { enabled: parent.parent.showBat; onTapped: full.qs.page = "power" }
                elide: Text.ElideRight
                opacity: 0.8
                textFormat: Text.PlainText
                text: parent.showBat
                      ? full.qs.batteryPercent + "%" + (full.qs.charging ? "  ·  " + i18n("Charging") : "")
                        + (full.qs.wattsText ? "  ·  " + full.qs.wattsText : "")
                      : (full.qs.netName || (full.qs.netHw ? i18n("Not connected") : ""))
            }
            // Notification history; a dot while there are unread ones.
            IconButton {
                iconSize: Kirigami.Units.gridUnit
                visible: full.qs.notifHost !== null
                iconName: "notifications"
                tip: full.qs.notifHost && full.qs.notifHost.unreadCount > 0
                     ? i18np("Notifications (1 new)", "Notifications (%1 new)", full.qs.notifHost.unreadCount)
                     : i18n("Notifications")
                onClicked: full.qs.page = "notifications"
                Rectangle {
                    visible: full.qs.notifHost !== null && full.qs.notifHost.unreadCount > 0
                    width: 7; height: 7; radius: 3.5
                    anchors { top: parent.top; right: parent.right; margins: 6 }
                    color: full.qs.accent
                }
            }
            IconButton {
                iconSize: Kirigami.Units.gridUnit
                iconName: "document-edit"
                tip: i18n("Customise quick settings")
                onClicked: full.qs.configure()
            }
            IconButton {
                iconSize: Kirigami.Units.gridUnit
                iconName: "configure"
                tip: i18n("System Settings")
                onClicked: full.qs.launch("systemsettings")
            }
            IconButton {
                iconSize: Kirigami.Units.gridUnit
                iconName: "system-shutdown"
                tip: i18n("Power")
                onClicked: full.qs.powerMenu()
            }
        }
    }
    }
}
