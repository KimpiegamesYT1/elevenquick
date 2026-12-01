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
    readonly property int h: (qs.page !== "" ? Math.max(content.implicitHeight, Kirigami.Units.gridUnit * 18)
                                             : content.implicitHeight) + pad * 2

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
                       : full.qs.page === "power" ? powerPage : null
        opacity: 0
        onLoaded: { opacity = 0; slideIn.restart(); }
        ParallelAnimation {
            id: slideIn
            NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
            NumberAnimation { target: pageLoader; property: "anchors.leftMargin"; from: full.pad + 30; to: full.pad; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }
    }
    Component { id: wifiPage; WifiPage { qs: full.qs } }
    Component { id: btPage; BluetoothPage { qs: full.qs } }
    Component { id: powerPage; PowerPage { qs: full.qs } }

    ColumnLayout {
        id: content
        visible: full.qs.page === ""
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: full.pad }
        spacing: full.cfg.spacing * 1.5

        // Shortcuts (top)
        Loader {
            Layout.fillWidth: true
            active: full.cfg.shortcutsOnTop && full.qs.shortcuts.length > 0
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
                tip: full.qs.muted ? i18n("Unmute") : i18n("Mute")
                value: full.qs.muted ? 0 : full.qs.volume
                more: "kcm_pulseaudio"
                onUserMoved: v => full.qs.setVolume(v)
                onIconClicked: full.qs.toggleMute()
            }
        }

        // Shortcuts (bottom)
        Loader {
            Layout.fillWidth: true
            active: !full.cfg.shortcutsOnTop && full.qs.shortcuts.length > 0
            visible: active
            sourceComponent: shortcutGrid
        }

        // Update banner
        Rectangle {
            Layout.fillWidth: true
            visible: full.upd.available || full.upd.phase === "installing" || full.upd.phase === "installed"
                     || (full.upd.phase === "error" && full.upd.available)
            implicitHeight: updRow.implicitHeight + Kirigami.Units.smallSpacing * 2
            radius: Math.min(full.cfg.cornerRadius, height / 2)
            color: Qt.rgba(full.qs.accent.r, full.qs.accent.g, full.qs.accent.b, 0.18)
            border.width: 1
            border.color: Qt.rgba(full.qs.accent.r, full.qs.accent.g, full.qs.accent.b, 0.35)

            RowLayout {
                id: updRow
                anchors { fill: parent; leftMargin: Kirigami.Units.largeSpacing; rightMargin: Kirigami.Units.smallSpacing }
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: full.upd.phase === "installed" ? "dialog-ok-apply"
                          : full.upd.phase === "error" ? "dialog-error" : "update-none"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                PC3.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: full.upd.phase === "installing" ? i18n("Updating to %1…", full.upd.latest)
                        : full.upd.phase === "installed" ? i18n("Updated. Restart Plasma to finish.")
                        : full.upd.phase === "error" ? full.upd.error
                        : i18n("Version %1 is available", full.upd.latest)
                }
                PC3.BusyIndicator {
                    visible: full.upd.phase === "installing"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    running: visible
                }
                PC3.Button {
                    visible: full.upd.phase !== "installing"
                    text: full.upd.phase === "installed" ? i18n("Restart")
                        : full.upd.phase === "error" ? i18n("Try again") : i18n("Update")
                    onClicked: full.upd.phase === "installed" ? full.upd.restartPlasma() : full.upd.install()
                }
            }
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
                source: parent.showBat ? full.qs.batteryIcon : full.qs.netIcon
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.leftMargin: Kirigami.Units.smallSpacing
            }
            PC3.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                // A USB eject result takes the line for a few seconds.
                opacity: full.qs.usbMsg ? 1 : 0.8
                color: full.qs.usbMsg ? (full.qs.usbMsgBad ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.positiveTextColor)
                                      : Kirigami.Theme.textColor
                text: full.qs.usbMsg ? full.qs.usbMsg
                    : full.qs.usbBusy ? i18n("Ejecting USB drives…")
                    : parent.showBat
                      ? full.qs.batteryPercent + "%" + (full.qs.charging ? "  ·  " + i18n("Charging") : "")
                        + (full.qs.wattsText ? "  ·  " + full.qs.wattsText : "")
                      : (full.qs.netName || i18n("Not connected"))
            }
            // Only there while a USB drive is plugged in.
            IconButton {
                visible: full.qs.usbDrives.length > 0
                enabled: !full.qs.usbBusy
                opacity: enabled ? 1 : 0.5
                iconName: "media-eject"
                tip: full.qs.usbDrives.length === 1
                     ? i18n("Safely remove %1", full.qs.usbDrives[0])
                     : i18n("Safely remove all %1 USB drives", full.qs.usbDrives.length)
                onClicked: full.qs.ejectUsb()
            }
            IconButton {
                iconName: "document-edit"
                tip: i18n("Customise quick settings")
                onClicked: full.qs.configure()
            }
            IconButton {
                iconName: "configure"
                tip: i18n("System Settings")
                onClicked: full.qs.launch("systemsettings")
            }
            IconButton {
                iconName: "system-shutdown"
                tip: i18n("Power")
                onClicked: full.qs.powerMenu()
            }
        }
    }
}
