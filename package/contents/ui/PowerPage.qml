// Power & battery inside the popup: battery level, charge state and time
// left, plus the power profile (power saver / balanced / performance).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: pg

    property var qs
    readonly property var bat: qs.bat

    spacing: Kirigami.Units.largeSpacing

    function duration(ms) {
        const min = Math.round(ms / 60000);
        if (min <= 0)
            return "";
        const h = Math.floor(min / 60), m = min % 60;
        return h > 0 ? i18n("%1 h %2 min", h, m) : i18n("%1 min", m);
    }

    readonly property string stateText: {
        if (!qs.hasBattery)
            return "";
        const t = bat ? duration(bat.remainingMsec) : "";
        if (bat && bat.full)
            return i18n("Fully charged");
        if (qs.charging)
            return t ? i18n("Charging · full in %1", t) : i18n("Charging");
        if (bat && bat.pluggedIn)
            return i18n("Plugged in, not charging");
        return t ? i18n("On battery · %1 left", t) : i18n("On battery");
    }

    PageHeader {
        Layout.fillWidth: true
        title: i18n("Power & battery")
        showSwitch: false
        onBack: pg.qs.page = ""
    }

    // ---- Battery ------------------------------------------------------
    Rectangle {
        visible: pg.qs.hasBattery
        Layout.fillWidth: true
        implicitHeight: batCol.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Math.min(Plasmoid.configuration.cornerRadius, 12)
        color: pg.qs.tileBg

        ColumnLayout {
            id: batCol
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                      margins: Kirigami.Units.largeSpacing }
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    source: pg.qs.batteryIcon
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                }
                ColumnLayout {
                    spacing: 0
                    PC3.Label {
                        text: i18n("%1%", pg.qs.batteryPercent)
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                        font.weight: Font.DemiBold
                    }
                    PC3.Label {
                        text: pg.stateText
                        opacity: 0.75
                        font: Kirigami.Theme.smallFont
                    }
                }
                Item { Layout.fillWidth: true }
                // Power draw, on the right
                ColumnLayout {
                    visible: pg.qs.wattsText !== ""
                    spacing: 0
                    PC3.Label {
                        Layout.alignment: Qt.AlignRight
                        text: pg.qs.wattsText
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                        font.weight: Font.DemiBold
                    }
                    PC3.Label {
                        Layout.alignment: Qt.AlignRight
                        text: pg.qs.charging ? i18n("charging") : i18n("usage")
                        opacity: 0.75
                        font: Kirigami.Theme.smallFont
                    }
                }
            }

            // Level bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, pg.qs.batteryPercent / 100))
                    height: parent.height
                    radius: 3
                    color: pg.qs.batteryPercent <= 15 && !pg.qs.charging ? Kirigami.Theme.negativeTextColor
                         : pg.qs.charging ? Kirigami.Theme.positiveTextColor : pg.qs.accent
                    Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration } }
                }
            }
        }
    }

    // ---- Power profile ------------------------------------------------
    // Segmented switch: a coloured highlight slides to the chosen mode
    // (green = saver, accent = balanced, orange = performance).
    function profileColor(p) {
        return p === "power-saver" ? Kirigami.Theme.positiveTextColor
             : p === "performance" ? Kirigami.Theme.neutralTextColor : pg.qs.accent;
    }
    function textOn(c) {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.62 ? "#1a1a1a" : "#ffffff";
    }
    function profileHint(p) {
        return p === "power-saver" ? i18n("Longer battery life, a bit slower")
             : p === "performance" ? i18n("Full speed, uses more power")
             : i18n("Speed and battery life in balance");
    }

    PC3.Label {
        visible: seg.opts.length > 0
        text: i18n("Power mode")
        font.weight: Font.DemiBold
    }

    Item {
        id: seg
        visible: opts.length > 0
        Layout.fillWidth: true

        // Always in the same order: saver, balanced, performance
        // Kept as a string first: D-Bus hands over a fresh list on every
        // property change, and a new array would rebuild the buttons
        // mid-animation. A string only "changes" when its text does.
        readonly property string optsKey: ["power-saver", "balanced", "performance"]
            .filter(p => pg.qs.profiles.indexOf(p) >= 0).join(",")
        readonly property var opts: optsKey ? optsKey.split(",") : []
        readonly property int idx: opts.indexOf(pg.qs.profile)
        readonly property real gap: Kirigami.Units.smallSpacing
        readonly property real cellW: opts.length > 0 ? (width - gap * (opts.length - 1)) / opts.length : 0
        readonly property real r: Math.min(Plasmoid.configuration.cornerRadius, 12)
        readonly property color hiColor: pg.profileColor(pg.qs.profile)
        implicitHeight: Kirigami.Units.gridUnit * 3.6

        // Layer 1: the resting tiles
        Repeater {
            model: seg.opts
            delegate: Rectangle {
                required property int index
                x: index * (seg.cellW + seg.gap)
                width: seg.cellW
                height: seg.height
                radius: seg.r
                color: pg.qs.tileBg
                border.width: Plasmoid.configuration.showBorders ? 1 : 0
                border.color: pg.qs.tileBorder
            }
        }

        // Layer 2: the sliding, colour-changing highlight
        Item {
            id: hl
            visible: seg.idx >= 0
            x: Math.max(0, seg.idx) * (seg.cellW + seg.gap)
            width: seg.cellW
            height: seg.height
            // Animators run on the render thread, in step with the display's
            // refresh rate, and keep going even while the widget is busy.
            Behavior on x { XAnimator { duration: 380; easing.type: Easing.OutQuint } }

            // One layer per mode colour; cross-fading opacity (also on the
            // render thread) instead of animating the colour itself.
            Repeater {
                model: seg.opts
                delegate: Item {
                    required property int index
                    required property string modelData
                    readonly property color c: pg.profileColor(modelData)
                    anchors.fill: parent
                    opacity: seg.idx === index ? 1 : 0
                    Behavior on opacity { OpacityAnimator { duration: 380; easing.type: Easing.OutCubic } }

                    // Soft glow in the mode's colour
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: seg.r + 3
                        color: "transparent"
                        border.width: 3
                        border.color: Qt.rgba(parent.c.r, parent.c.g, parent.c.b, 0.25)
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: seg.r
                        color: parent.c
                    }
                }
            }
        }

        // Layer 3: icons and labels, plus the click areas
        Repeater {
            model: seg.opts
            delegate: Item {
                id: opt
                required property int index
                required property string modelData
                readonly property bool on: seg.idx === index
                readonly property color fg: on ? pg.textOn(seg.hiColor) : Kirigami.Theme.textColor
                x: index * (seg.cellW + seg.gap)
                width: seg.cellW
                height: seg.height

                // Hover tint on the resting tiles
                Rectangle {
                    anchors.fill: parent
                    radius: seg.r
                    color: Kirigami.Theme.textColor
                    opacity: !opt.on && optMa.containsMouse ? 0.06 : 0
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.smallSpacing
                    scale: optMa.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }

                    Kirigami.Icon {
                        id: optIcon
                        Layout.alignment: Qt.AlignHCenter
                        source: pg.qs.profileIcon(opt.modelData)
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        // Resting icons wear their mode's colour; the chosen one sits on it.
                        color: opt.on ? opt.fg : pg.profileColor(opt.modelData)
                        isMask: true
                        Behavior on color { ColorAnimation { duration: 380; easing.type: Easing.OutCubic } }

                        // Little pop when this mode gets picked
                        SequentialAnimation {
                            id: pop
                            ScaleAnimator { target: optIcon; to: 1.18; duration: 160; easing.type: Easing.OutCubic }
                            ScaleAnimator { target: optIcon; to: 1; duration: 260; easing.type: Easing.InOutCubic }
                        }
                    }
                    PC3.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: pg.qs.profileName(opt.modelData)
                        color: opt.fg
                        font.weight: opt.on ? Font.DemiBold : Font.Normal
                        Behavior on color { ColorAnimation { duration: 380; easing.type: Easing.OutCubic } }
                    }
                }
                onOnChanged: if (on) pop.restart()

                MouseArea {
                    id: optMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!opt.on) pg.qs.setProfile(opt.modelData)
                }
            }
        }
    }

    // One line about the chosen mode, cross-fading on change
    PC3.Label {
        id: hint
        visible: seg.visible
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        font: Kirigami.Theme.smallFont
        opacity: 0.7
        property string shownProfile: pg.qs.profile
        text: pg.profileHint(shownProfile)
        Connections {
            target: pg.qs
            function onProfileChanged() { hintSwap.restart(); }
        }
        SequentialAnimation {
            id: hintSwap
            NumberAnimation { target: hint; property: "opacity"; to: 0; duration: 120 }
            ScriptAction { script: hint.shownProfile = pg.qs.profile }
            NumberAnimation { target: hint; property: "opacity"; to: 0.7; duration: 200 }
        }
    }

    Item { Layout.fillHeight: true }

    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PC3.ToolButton {
            icon.name: "configure"
            text: i18n("Power settings")
            onClicked: pg.qs.openSettings("kcm_powerdevilprofilesconfig")
        }
    }
}
