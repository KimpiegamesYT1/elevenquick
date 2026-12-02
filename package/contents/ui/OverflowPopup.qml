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
    flags: warming ? Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
                   : Qt.WindowStaysOnTopHint
    backgroundHints: warming ? PlasmaCore.Dialog.NoBackground : PlasmaCore.Dialog.StandardBackground
    hideOnWindowDeactivate: !dlg.tray.menuOpen

    // The first time a window is shown it takes a few hundred ms to build.
    // Do that once, fully transparent, shortly after the icons have loaded.
    property bool warmed: false
    property bool warming: false
    function endWarmup() {
        if (!warming)
            return;
        visible = false;
        warming = false;
    }
    onFrameSwapped: if (warming) Qt.callLater(endWarmup)
    property Timer warmTimer: Timer {
        interval: 2000
        running: !dlg.warmed && !!dlg.tray && dlg.tray.hidden.length > 0
        onTriggered: {
            dlg.warmed = true;
            if (dlg.visible)
                return;
            dlg.warming = true;
            dlg.visible = true;
            warmLimit.start();
        }
    }
    // Take keyboard focus on open, so Escape closes the box.
    onVisibleChanged: if (visible && !warming) {
        requestActivate();
        mainItem.forceActiveFocus();
    }
    // In case no frame is ever reported.
    property Timer warmLimit: Timer { id: warmLimit; interval: 1000; onTriggered: dlg.endWarmup() }

    mainItem: Item {
        opacity: dlg.warming ? 0 : 1
        focus: true
        Keys.onEscapePressed: dlg.visible = false
        implicitWidth: col.implicitWidth + Kirigami.Units.smallSpacing * 2
        implicitHeight: col.implicitHeight + Kirigami.Units.smallSpacing * 2
        width: implicitWidth
        height: implicitHeight

        HoverHandler { id: boxHover }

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
            function onRefocusOverflow() {
                if (!dlg.visible) return;
                if (boxHover.hovered) dlg.requestActivate();
                else dlg.visible = false;
            }
            // Last icon pinned: nothing left to show, and the arrow hides.
            function onHiddenChanged() { if (dlg.tray.hidden.length === 0 && dlg.tray.dragging === "") dlg.visible = false; }
        }

        ColumnLayout {
            id: col
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            // One-time hint, until the first icon is dragged to the panel (or it's closed).
            RowLayout {
                visible: !Plasmoid.configuration.trayDragTipSeen
                Layout.fillWidth: true
                Layout.maximumWidth: Math.max(grid.implicitWidth, Kirigami.Units.gridUnit * 10)
                spacing: Kirigami.Units.smallSpacing
                PC3.Label {
                    Layout.fillWidth: true
                    text: i18n("Tip: drag an icon to the panel to pin it")
                    font: Kirigami.Theme.smallFont
                    wrapMode: Text.WordWrap
                    opacity: 0.75
                }
                Kirigami.Icon {
                    source: "window-close"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: implicitWidth
                    opacity: tipClose.containsMouse ? 1 : 0.6
                    MouseArea {
                        id: tipClose
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.configuration.trayDragTipSeen = true
                    }
                }
            }

            GridLayout {
                id: grid
                columns: Math.max(1, Math.min(Plasmoid.configuration.trayPopupColumns, dlg.tray.hidden.length))
                rowSpacing: 2
                columnSpacing: 2
                Repeater {
                    model: dlg.tray.hidden
                    delegate: TrayIcon {
                        tray: dlg.tray
                        source: modelData
                        inPopup: true
                        iconSize: Kirigami.Units.iconSizes.smallMedium
                        onUsed: dlg.visible = false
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
