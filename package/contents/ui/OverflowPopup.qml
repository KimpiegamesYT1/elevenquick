// Box of hidden tray icons, opened by the arrow.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

PlasmaCore.Dialog {
    id: dlg

    property var tray
    property var qs

    location: Plasmoid.location
    type: PlasmaCore.Dialog.PopupMenu
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: true

    mainItem: Item {
        implicitWidth: col.implicitWidth + Kirigami.Units.smallSpacing * 2
        implicitHeight: col.implicitHeight + Kirigami.Units.smallSpacing * 2
        width: implicitWidth
        height: implicitHeight

        // Drop a pinned panel icon in here to unpin it.
        DropArea {
            id: boxDrop
            anchors.fill: parent
            keys: [dlg.tray.dragMime]
            onDropped: drop => {
                dlg.tray.unpin(drop.getDataAsString(dlg.tray.dragMime));
                drop.accept(Qt.MoveAction);
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Kirigami.Theme.highlightColor
            opacity: boxDrop.containsDrag ? 0.15 : 0
        }

        // Close the box when an app menu opens from it (the menu anchors to the arrow).
        Connections {
            target: dlg.tray
            function onCloseOverflow() { dlg.visible = false; }
        }

        ColumnLayout {
            id: col
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            GridLayout {
                columns: Math.max(1, Math.min(Plasmoid.configuration.trayPopupColumns, dlg.tray.hidden.length))
                rowSpacing: 2
                columnSpacing: 2
                Repeater {
                    model: dlg.tray.hidden
                    delegate: TrayIcon {
                        tray: dlg.tray
                        source: modelData
                        inPopup: true
                        showPin: true
                        iconSize: Kirigami.Units.iconSizes.smallMedium
                        onUsed: dlg.visible = false
                        onPinClicked: dlg.tray.setMode(dlg.tray.idOf(modelData), "shown")
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Kirigami.Theme.textColor; opacity: 0.1 }

            PC3.Label {
                Layout.alignment: Qt.AlignHCenter
                text: i18n("Customise…")
                font: Kirigami.Theme.smallFont
                color: custMa.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                opacity: custMa.containsMouse ? 1 : 0.7
                MouseArea {
                    id: custMa
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { dlg.visible = false; dlg.qs.configure(); }
                }
            }
        }
    }
}
