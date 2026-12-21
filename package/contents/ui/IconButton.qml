import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Item {
    id: btn

    property string iconName
    property string tip
    property int size: 32
    property int iconSize: Kirigami.Units.iconSizes.small
    signal clicked()

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Kirigami.Theme.textColor
        opacity: ma.pressed ? 0.18 : ma.containsMouse ? 0.1 : 0
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }

    // Keyboard focus
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        visible: btn.activeFocus
        color: "transparent"
        border.width: 2
        border.color: Kirigami.Theme.focusColor
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        width: btn.iconSize
        height: width
        source: btn.iconName
        color: Kirigami.Theme.textColor
        isMask: true
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }

    QQC2.ToolTip.text: btn.tip
    QQC2.ToolTip.visible: ma.containsMouse && btn.tip !== ""
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
}
