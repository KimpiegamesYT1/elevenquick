import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Item {
    id: sc

    property var qs
    property var entry: ({})

    readonly property var cfg: Plasmoid.configuration
    readonly property bool pill: cfg.tileStyle === 0

    function activate() { qs.launch(entry.command || ""); }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: entry.name || ""
    Accessible.onPressAction: activate()
    Keys.onReturnPressed: activate()
    Keys.onEnterPressed: activate()
    Keys.onSpacePressed: activate()

    Layout.fillWidth: true
    Layout.preferredWidth: 10
    implicitHeight: face.height

    Rectangle {
        id: face
        width: parent.width
        height: sc.pill ? sc.cfg.tileHeight : Math.round(sc.cfg.tileHeight * 1.4)
        radius: Math.min(sc.cfg.cornerRadius, height / 2)
        color: sc.qs.tileBg
        border.width: sc.cfg.showBorders ? 1 : 0
        border.color: area.containsMouse ? sc.qs.hoverBorder : sc.qs.tileBorder
        scale: area.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Kirigami.Theme.textColor
            opacity: area.containsMouse && !sc.qs.breeze ? 0.07 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }

        // Keyboard focus
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: sc.activeFocus
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.focusColor
        }

        // Pill: icon + name in a row
        RowLayout {
            visible: sc.pill
            anchors.fill: parent
            anchors.leftMargin: Math.max(10, face.radius * 0.7)
            anchors.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 2
            Kirigami.Icon {
                source: sc.entry.icon || "application-x-executable"
                Layout.preferredWidth: sc.cfg.iconSize + 4
                Layout.preferredHeight: sc.cfg.iconSize + 4
            }
            PC3.Label {
                Layout.fillWidth: true
                text: sc.entry.name || ""
                elide: Text.ElideRight
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }

        // Stacked: icon above name
        ColumnLayout {
            visible: !sc.pill
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.smallSpacing * 2
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                Layout.alignment: Qt.AlignHCenter
                source: sc.entry.icon || "application-x-executable"
                Layout.preferredWidth: sc.cfg.iconSize + 6
                Layout.preferredHeight: sc.cfg.iconSize + 6
            }
            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: sc.entry.name || ""
                elide: Text.ElideRight
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sc.activate()
        }
    }
}
