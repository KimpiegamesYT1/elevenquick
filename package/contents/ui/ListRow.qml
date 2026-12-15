// One row on the Wi-Fi / Bluetooth pages: icon, name, status line, and an
// expandable area (default children) that shows while the row is open.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Rectangle {
    id: row

    property var qs
    property string icon
    property string title
    property string subtitle
    property bool highlighted: false   // connected
    property bool open: false
    property bool busy: false
    property bool cancellable: false   // shows a stop button (while connecting)
    // Small pill on the right (e.g. "12 ms"), with a coloured dot.
    property string badge: ""
    property string badgeLevel: "none"   // "good", "fair", "bad" or "none"
    property bool badgeDot: true         // false: a plain label, not a status
    // Small icon-only pill before the badge (e.g. WPA3). Tips show under a pill on hover.
    property string pillIcon: ""
    property string pillTip: ""
    // Clickable icon-only pill on the right of the badge (e.g. speed test).
    property string actionIcon: ""
    property string actionTip: ""
    // A neutral text pill before the icon pill (e.g. "Wi-Fi 6").
    property string tag: ""
    property string tagTip: ""
    property string badgeTip: ""
    readonly property color badgeColor: badgeLevel === "good" ? Kirigami.Theme.positiveTextColor
                                      : badgeLevel === "fair" ? Kirigami.Theme.neutralTextColor
                                      : badgeLevel === "bad" ? Kirigami.Theme.negativeTextColor
                                      : Kirigami.Theme.disabledTextColor
    default property alias extra: extraArea.data
    // Optional block under the status line, shown whether or not the row is open.
    property Component details: null

    // Every pill on a row has the same height: small text plus a little padding.
    FontMetrics { id: pillFont; font: Kirigami.Theme.smallFont }
    readonly property int pillHeight: Math.ceil(pillFont.height) + 8

    // A short explanation under a pill while the mouse is on it.
    component PillTip: PC3.ToolTip {
        y: parent ? parent.height + Kirigami.Units.smallSpacing : 0
        x: parent ? Math.round((parent.width - width) / 2) : 0
        delay: Kirigami.Units.toolTipDelay
    }

    signal clicked()
    signal cancel()
    signal actionClicked()
    // Right-click (or the Menu key); x/y in the row's coordinates.
    signal contextMenu(real x, real y)

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + Kirigami.Units.smallSpacing * 2
    radius: Math.min(Plasmoid.configuration.cornerRadius, 12)
    color: highlighted ? Qt.rgba(qs.accent.r, qs.accent.g, qs.accent.b, 0.16)
         : (open || ma.containsMouse || row.activeFocus) ? qs.tileBg : "transparent"
    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

    activeFocusOnTab: true
    Keys.onReturnPressed: row.clicked()
    Keys.onEnterPressed: row.clicked()
    Keys.onSpacePressed: row.clicked()
    Keys.onMenuPressed: row.contextMenu(Kirigami.Units.gridUnit, row.height / 2)
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: subtitle

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.smallSpacing }
        spacing: Kirigami.Units.smallSpacing

        Item {
            Layout.fillWidth: true
            implicitHeight: Math.max(topRow.implicitHeight, Kirigami.Units.gridUnit * 2)
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        const p = ma.mapToItem(row, mouse.x, mouse.y);
                        row.contextMenu(p.x, p.y);
                    } else {
                        row.clicked();
                    }
                }
            }
            RowLayout {
                id: topRow
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                          leftMargin: Kirigami.Units.smallSpacing; rightMargin: Kirigami.Units.smallSpacing }
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    source: row.icon
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PC3.Label {
                        Layout.fillWidth: true
                        text: row.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.weight: row.highlighted ? Font.DemiBold : Font.Normal
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: row.subtitle
                        visible: text !== ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }
                }
                // Pills, badge and spinner are only built when a row needs them.
                Loader {
                    active: row.tag !== ""
                    visible: active
                    sourceComponent: Rectangle {
                        implicitWidth: tagLabel.implicitWidth + 20
                        implicitHeight: row.pillHeight
                        radius: height / 2
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)
                        PC3.Label {
                            id: tagLabel
                            anchors.centerIn: parent
                            text: row.tag
                            font: Kirigami.Theme.smallFont
                        }
                        HoverHandler { id: tagHover }
                        PillTip { text: row.tagTip; visible: tagHover.hovered && text !== "" }
                    }
                }
                Loader {
                    active: row.pillIcon !== ""
                    visible: active
                    sourceComponent: Rectangle {
                        readonly property color tint: Kirigami.Theme.positiveTextColor
                        implicitWidth: implicitHeight
                        implicitHeight: row.pillHeight
                        radius: height / 2
                        color: Qt.rgba(tint.r, tint.g, tint.b, 0.15)
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            // Same margin on every side (an even difference), and no
                            // snapping to a standard icon size, which drew it off-centre.
                            width: row.pillHeight - 2 * Math.round(row.pillHeight * 0.19)
                            height: width
                            roundToIconSize: false
                            source: row.pillIcon
                            isMask: true
                            color: parent.tint
                        }
                        HoverHandler { id: pillHover }
                        PillTip { text: row.pillTip; visible: pillHover.hovered && text !== "" }
                    }
                }
                Loader {
                    active: row.badge !== ""
                    visible: active
                    sourceComponent: Rectangle {
                        // Width from the widest likely text, so it doesn't wobble; content centred.
                        implicitWidth: Math.max(7 + 5 + badgeMetrics.advanceWidth, badgeRow.implicitWidth) + 20
                        implicitHeight: row.pillHeight
                        radius: height / 2
                        color: Qt.rgba(row.badgeColor.r, row.badgeColor.g, row.badgeColor.b, 0.15)
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
                        RowLayout {
                            id: badgeRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                visible: row.badgeDot
                                implicitWidth: 7; implicitHeight: 7; radius: 3.5
                                color: row.badgeColor
                                Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
                            }
                            PC3.Label {
                                text: row.badge
                                font: Kirigami.Theme.smallFont
                                TextMetrics { id: badgeMetrics; font: Kirigami.Theme.smallFont; text: "888 ms" }
                            }
                        }
                        HoverHandler { id: badgeHover }
                        PillTip { text: row.badgeTip; visible: badgeHover.hovered && text !== "" }
                    }
                }
                Loader {
                    active: row.actionIcon !== ""
                    visible: active
                    sourceComponent: Rectangle {
                        readonly property color tint: row.qs.accent
                        implicitWidth: implicitHeight
                        implicitHeight: row.pillHeight
                        radius: height / 2
                        color: actionMa.pressed ? Qt.rgba(tint.r, tint.g, tint.b, 0.35)
                             : actionMa.containsMouse ? Qt.rgba(tint.r, tint.g, tint.b, 0.25)
                             : Qt.rgba(tint.r, tint.g, tint.b, 0.15)
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                        scale: actionMa.pressed ? 0.92 : actionMa.containsMouse ? 1.08 : 1
                        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: row.pillHeight - 2 * Math.round(row.pillHeight * 0.19)
                            height: width
                            roundToIconSize: false
                            source: row.actionIcon
                            isMask: true
                            color: parent.tint
                        }
                        MouseArea {
                            id: actionMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.actionClicked()
                        }
                        HoverHandler { id: actionHover }
                        PillTip { text: row.actionTip; visible: actionHover.hovered && text !== "" }
                    }
                }
                Loader {
                    active: row.busy
                    visible: active
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    sourceComponent: PC3.BusyIndicator { running: visible }
                }
                Loader {
                    active: row.cancellable
                    visible: active
                    sourceComponent: PC3.ToolButton {
                        icon.name: "dialog-cancel"
                        display: PC3.AbstractButton.IconOnly
                        text: i18n("Cancel")
                        implicitHeight: Kirigami.Units.gridUnit * 1.6
                        implicitWidth: implicitHeight
                        PC3.ToolTip.text: text
                        PC3.ToolTip.visible: hovered
                        onClicked: row.cancel()
                        // Or Return would go on to the row and fold it.
                        Keys.onReturnPressed: row.cancel()
                        Keys.onEnterPressed: row.cancel()
                    }
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            active: row.details !== null
            visible: active
            sourceComponent: row.details
        }

        RowLayout {
            id: extraArea
            visible: row.open
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
