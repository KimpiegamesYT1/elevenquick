import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

Item {
    id: compact

    property var qs
    readonly property var tray: qs.tray
    readonly property var cfg: Plasmoid.configuration
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int thickness: vertical ? width : height
    readonly property int iconSize: Math.min(Kirigami.Units.iconSizes.smallMedium, Math.max(16, thickness - 8))
    readonly property bool trayOn: cfg.trayEnabled

    // Not without NetworkManager: it would say "disconnected" all the time.
    readonly property bool netShown: cfg.compactShowNetwork && qs.netHw
    readonly property var qsIcons: {
        const a = [];
        if (netShown) a.push(qs.netIcon);
        if (cfg.compactShowVolume && qs.hasVolume) a.push(qs.volumeIcon);
        // The theme's battery icon also shows power saver / performance mode.
        const mode = qs.profile === "power-saver" ? "-profile-powersave"
                   : qs.profile === "performance" ? "-profile-performance" : "";
        if (cfg.compactShowBattery && qs.hasBattery) a.push(qs.batteryIcon + mode);
        if (a.length === 0) a.push(cfg.compactIcon || "preferences-system");
        return a;
    }

    // Arrow points away from the panel edge, and flips while the box is open.
    readonly property string arrowIcon: {
        const open = overflow.visible && !overflow.warming;
        switch (Plasmoid.location) {
        case PlasmaCore.Types.TopEdge: return open ? "arrow-up" : "arrow-down";
        case PlasmaCore.Types.LeftEdge: return open ? "arrow-left" : "arrow-right";
        case PlasmaCore.Types.RightEdge: return open ? "arrow-right" : "arrow-left";
        default: return open ? "arrow-down" : "arrow-up";
        }
    }

    // Breathing room before the first and after the last icon.
    readonly property int edgePad: Kirigami.Units.smallSpacing * 2

    Layout.minimumWidth: vertical ? 0 : layout.implicitWidth + edgePad * 2
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: vertical ? layout.implicitHeight + edgePad * 2 : 0
    Layout.preferredHeight: Layout.minimumHeight

    // Drop an icon from the arrow box anywhere on the widget to pin it.
    DropArea {
        id: panelDrop
        anchors.fill: parent
        enabled: compact.trayOn
        keys: [compact.tray.dragMime]
        onDropped: drop => {
            compact.tray.pin(drop.getDataAsString(compact.tray.dragMime));
            drop.accept(Qt.MoveAction);
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 6
        color: Kirigami.Theme.highlightColor
        opacity: panelDrop.containsDrag ? 0.18 : 0
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }

    GridLayout {
        id: layout
        anchors.centerIn: parent
        flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rowSpacing: Kirigami.Units.smallSpacing
        columnSpacing: Kirigami.Units.smallSpacing

        // ---- Overflow arrow ----------------------------------------------
        Item {
            id: arrowBtn
            // Also shown during a drag, so there is always somewhere to drop to unpin.
            visible: compact.trayOn && (compact.tray.hidden.length > 0 || compact.tray.dragging !== "")
            readonly property int span: compact.iconSize + Kirigami.Units.smallSpacing * 2
            implicitWidth: compact.vertical ? compact.thickness : span
            implicitHeight: compact.vertical ? span : compact.thickness
            property bool wasOpen: false
            Component.onCompleted: compact.tray.menuAnchor = arrowBtn

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 5
                color: arrowDrop.containsDrag ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                opacity: arrowDrop.containsDrag ? 0.3 : overflow.visible && !overflow.warming ? 0.14 : arrowMa.containsMouse ? 0.08 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }
            // Drop a pinned icon on the arrow to put it back in the box; dragging
            // over it opens the box, so the icon can also be dropped in there.
            DropArea {
                id: arrowDrop
                anchors.fill: parent
                keys: [compact.tray.dragMime]
                onEntered: {
                    overflow.warmed = true;
                    overflow.endWarmup();
                    overflow.visible = true;
                }
                onDropped: drop => {
                    compact.tray.unpin(drop.getDataAsString(compact.tray.dragMime));
                    drop.accept(Qt.MoveAction);
                }
            }
            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.small
                height: width
                source: compact.arrowIcon
            }
            MouseArea {
                id: arrowMa
                anchors.fill: parent
                hoverEnabled: true
                onPressed: {
                    overflow.warmed = true;
                    overflow.endWarmup();
                    arrowBtn.wasOpen = overflow.visible;
                }
                onClicked: overflow.visible = !arrowBtn.wasOpen
            }
        }

        // ---- Pinned app tray icons ----------------------------------------
        Repeater {
            model: compact.trayOn ? compact.tray.shown : []
            delegate: TrayIcon {
                tray: compact.tray
                source: modelData
                iconSize: compact.iconSize
                Layout.preferredWidth: compact.vertical ? compact.thickness : implicitWidth
                Layout.preferredHeight: compact.vertical ? implicitHeight : compact.thickness
            }
        }

        // ---- Quick settings button ----------------------------------------
        MouseArea {
            id: qsBtn
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            implicitWidth: compact.vertical ? compact.thickness : qsGrid.implicitWidth + Kirigami.Units.smallSpacing * 3
            implicitHeight: compact.vertical ? qsGrid.implicitHeight + Kirigami.Units.smallSpacing * 3 : compact.thickness
            property bool wasExpanded: false

            onPressed: wasExpanded = compact.qs.expanded
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton) compact.qs.toggleMute();
                else compact.qs.expanded = !wasExpanded;
            }
            onWheel: wheel => {
                const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : -wheel.angleDelta.x;
                compact.qs.setVolume(compact.qs.volume + d / 120 * 0.05);
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 6
                color: Kirigami.Theme.textColor
                opacity: compact.qs.expanded ? 0.14 : qsBtn.containsMouse ? 0.08 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }

            GridLayout {
                id: qsGrid
                anchors.centerIn: parent
                flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                rowSpacing: Kirigami.Units.smallSpacing
                columnSpacing: Kirigami.Units.smallSpacing * 1.5
                Repeater {
                    // By count: an array model would rebuild every icon each
                    // time one changes, such as while scrolling the volume.
                    model: compact.qsIcons.length
                    delegate: Kirigami.Icon {
                        id: qsIcon
                        required property int index
                        source: compact.qsIcons[index] || ""
                        Layout.preferredWidth: compact.iconSize
                        Layout.preferredHeight: compact.iconSize

                        // Small lock on the network icon while a VPN is connected.
                        Rectangle {
                            visible: compact.qs.vpnOn && compact.netShown && index === 0
                            width: Math.round(parent.width * 0.55)
                            height: width
                            radius: width / 2
                            anchors { right: parent.right; bottom: parent.bottom; margins: -2 }
                            color: compact.qs.accent
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Math.round(parent.width * 0.7)
                                height: width
                                source: "object-locked"
                                color: compact.qs.onAccent
                                isMask: true
                            }
                        }

                        // Paints the battery icon's own mode symbol in colour:
                        // green leaf (power saver), red rocket (performance).
                        Kirigami.Icon {
                            readonly property string mode: /-profile-(powersave|performance)$/.test(qsIcon.source)
                                ? String(qsIcon.source).split("-profile-")[1] : ""
                            visible: mode !== ""
                            anchors.fill: parent
                            source: mode ? Qt.resolvedUrl("../icons/mode-" + mode + ".svg") : ""
                            color: mode === "powersave" ? Kirigami.Theme.positiveTextColor
                                                        : Kirigami.Theme.negativeTextColor
                            isMask: true
                        }
                    }
                }
            }
        }
    }

    OverflowPopup {
        id: overflow
        visualParent: arrowBtn
        tray: compact.tray
        qs: compact.qs
    }
}
