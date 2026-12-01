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
    default property alias extra: extraArea.data

    signal clicked()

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
    Accessible.role: Accessible.Button
    Accessible.name: title
    Accessible.description: subtitle

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.smallSpacing }
        spacing: Kirigami.Units.smallSpacing

        Item {
            Layout.fillWidth: true
            implicitHeight: topRow.implicitHeight
            RowLayout {
                id: topRow
                anchors { left: parent.left; right: parent.right; leftMargin: Kirigami.Units.smallSpacing }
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
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }
                }
                PC3.BusyIndicator {
                    visible: row.busy
                    running: visible
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.clicked()
            }
        }

        RowLayout {
            id: extraArea
            visible: row.open
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
