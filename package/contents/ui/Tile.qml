import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Item {
    id: tile

    property var qs
    property string key

    readonly property var cfg: Plasmoid.configuration
    readonly property var info: qs.tileInfo(key)
    readonly property bool pill: cfg.tileStyle === 0
    readonly property bool on: !!info.active
    readonly property bool hasMore: !!info.settings || !!info.page
    readonly property color fg: on ? qs.activeFg : Kirigami.Theme.textColor

    readonly property int span: Math.max(1, Math.min(info.span || 1, cfg.columns))

    // Tiles with a page show it; switching on/off happens there.
    function activate() {
        if (!info.available)
            return;
        if (info.page) qs.page = info.page;
        else qs.toggleTile(key);
    }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: info.label
    Accessible.onPressAction: activate()
    Keys.onReturnPressed: activate()
    Keys.onEnterPressed: activate()
    Keys.onSpacePressed: activate()
    Accessible.description: info.sub || ""
    Keys.onMenuPressed: if (hasMore) qs.openMore(info)

    visible: !info.hidden && (!!info.available || !cfg.hideUnavailable)
    Layout.fillWidth: true
    Layout.columnSpan: span
    Layout.preferredWidth: 10 * span
    // Not label.visible: that also turns false while the main page is hidden,
    // which shrank the popup whenever a sub-page opened.
    implicitHeight: face.height + (!pill && cfg.showLabels ? label.implicitHeight + Kirigami.Units.smallSpacing : 0)

    Rectangle {
        id: face
        width: parent.width
        height: tile.cfg.tileHeight
        radius: Math.min(tile.cfg.cornerRadius, height / 2)
        color: tile.on ? tile.qs.activeBg : tile.qs.tileBg
        border.width: tile.cfg.showBorders ? 1 : 0
        border.color: tile.on ? tile.qs.activeBorder
                    : (mainArea.containsMouse || moreArea.containsMouse) ? tile.qs.hoverBorder : tile.qs.tileBorder
        Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        opacity: tile.info.available ? 1 : 0.4
        scale: mainArea.pressed ? 0.97 : 1

        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }

        // Keyboard focus
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: tile.activeFocus
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.focusColor
        }

        // hover sheen
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: tile.fg
            opacity: mainArea.containsMouse && !tile.qs.breeze ? 0.07 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }

        // "More" chevron zone (opens the matching settings page)
        Item {
            id: moreZone
            visible: tile.hasMore
            anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
            width: visible ? (tile.pill ? 36 : face.width * 0.42) : 0

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: parent.height * 0.45
                color: tile.fg
                opacity: 0.2
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Math.max(0, face.radius - 4)
                color: tile.fg
                opacity: moreArea.containsMouse ? 0.12 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }
            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.small
                height: width
                source: "arrow-right"
                color: tile.fg
                isMask: true
            }
            MouseArea {
                id: moreArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.qs.openMore(tile.info)
            }
        }

        Item {
            id: mainZone
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left; right: moreZone.left }

            // Pill style: icon + label + subtitle
            RowLayout {
                visible: tile.pill
                anchors.fill: parent
                anchors.leftMargin: Math.max(12, face.radius * 0.85)
                anchors.rightMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing * 2.5

                Kirigami.Icon {
                    source: tile.info.icon
                    fallback: tile.info.fallback || "unknown"
                    Layout.preferredWidth: tile.cfg.iconSize
                    Layout.preferredHeight: tile.cfg.iconSize
                    color: tile.fg
                    isMask: true
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PC3.Label {
                        Layout.fillWidth: true
                        text: tile.info.label
                        textFormat: Text.PlainText
                        color: tile.fg
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        visible: tile.cfg.showSubtitles && text.length > 0
                        text: tile.info.sub || ""
                        textFormat: Text.PlainText
                        color: tile.fg
                        opacity: 0.75
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        elide: Text.ElideRight
                    }
                }
            }

            // Windows 11 style: centred icon, label underneath the button
            Kirigami.Icon {
                visible: !tile.pill
                anchors.centerIn: parent
                width: tile.cfg.iconSize
                height: tile.cfg.iconSize
                source: tile.info.icon
                fallback: tile.info.fallback || "unknown"
                color: tile.fg
                isMask: true
            }

            MouseArea {
                id: mainArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: !!tile.info.available
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (tile.hasMore) tile.qs.openSettings(tile.info.settings);
                    } else {
                        tile.activate();
                    }
                }
            }
        }
    }

    PC3.Label {
        id: label
        visible: !tile.pill && tile.cfg.showLabels
        anchors { top: face.bottom; topMargin: Kirigami.Units.smallSpacing; horizontalCenter: face.horizontalCenter }
        width: face.width
        horizontalAlignment: Text.AlignHCenter
        text: tile.info.label
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pointSize: Kirigami.Theme.smallFont.pointSize
    }
}
