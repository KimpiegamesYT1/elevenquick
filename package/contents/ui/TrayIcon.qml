import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

Item {
    id: ti

    property var tray
    property string source
    property int iconSize: Kirigami.Units.iconSizes.smallMedium
    property bool inPopup: false
    property bool showPin: false

    signal used()        // left/middle click: lets the overflow box close
    signal pinClicked()

    readonly property var d: tray.dataOf(source)
    readonly property bool attention: !!d && d.status === "NeedsAttention"
    readonly property string normalIcon: (d && d.icon) || "application-x-executable"
    readonly property string attentionIcon: (d && d.attention) || normalIcon

    implicitWidth: iconSize + Kirigami.Units.smallSpacing * (inPopup ? 3 : 2)
    implicitHeight: implicitWidth

    // Drag the icon between the panel and the arrow box to pin or unpin it.
    // A real (system) drag, so it can cross from the popup window to the panel.
    Drag.dragType: Drag.Automatic
    Drag.active: ma.drag.active
    Drag.supportedActions: Qt.MoveAction
    Drag.keys: [tray.dragMime]
    Drag.mimeData: ({ [tray.dragMime]: ti.source })
    Drag.hotSpot.x: width / 2
    Drag.hotSpot.y: height / 2
    Drag.onDragStarted: tray.dragging = ti.source
    Drag.onDragFinished: tray.dragging = ""
    Item { id: dragProxy }
    opacity: tray.dragging === source ? 0.4 : 1

    Rectangle {
        anchors.fill: parent
        anchors.margins: ti.inPopup ? 0 : 1
        radius: 6
        color: Kirigami.Theme.textColor
        opacity: ma.pressed ? 0.16 : ma.containsMouse ? 0.09 : 0
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }

    Kirigami.Icon {
        id: icon
        anchors.centerIn: parent
        width: ti.iconSize
        height: ti.iconSize
        source: ti.attention ? ti.attentionIcon : ti.normalIcon
        active: ma.containsMouse

        SequentialAnimation on opacity {
            running: ti.attention
            loops: Animation.Infinite
            onRunningChanged: if (!running) icon.opacity = 1
            NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
        }
    }

    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        mainText: ti.d ? (ti.d.tip || ti.d.title || "") : ""
        subText: ti.d ? ti.d.sub : ""
        textFormat: Text.PlainText

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            drag.target: dragProxy
            onPressed: mouse => {
                if (mouse.button === Qt.LeftButton)
                    icon.grabToImage(r => ti.Drag.imageSource = r.url);
            }
            onReleased: { dragProxy.x = 0; dragProxy.y = 0; }
            onContainsMouseChanged: if (containsMouse && ti.d) ti.d.loadTip()
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    ti.tray.contextMenu(ti.source, ti);
                } else if (mouse.button === Qt.MiddleButton) {
                    ti.tray.secondaryActivate(ti.source, ti);
                    ti.used();
                } else {
                    ti.tray.activate(ti.source, ti);
                    ti.used();
                }
            }
            onWheel: wheel => {
                const horiz = wheel.angleDelta.x !== 0 && wheel.angleDelta.y === 0;
                ti.tray.scroll(ti.source, horiz ? wheel.angleDelta.x : wheel.angleDelta.y, horiz);
            }
        }
    }

    // Small "pin to panel" button (overflow box only)
    Rectangle {
        visible: ti.showPin && (ma.containsMouse || pinArea.containsMouse)
        anchors { top: parent.top; right: parent.right; margins: -2 }
        width: 16; height: 16; radius: 8
        color: Kirigami.Theme.highlightColor
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 10; height: 10
            source: "window-pin"
            color: Kirigami.Theme.highlightedTextColor
            isMask: true
        }
        MouseArea {
            id: pinArea
            anchors.fill: parent
            anchors.margins: -2
            hoverEnabled: true
            onClicked: ti.pinClicked()
        }
    }
}
