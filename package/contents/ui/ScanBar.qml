// Thin indeterminate bar shown under a page header while something is
// scanning. Always keeps its height, so the list below never jumps.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: bar

    property bool running: false
    property color color: Kirigami.Theme.highlightColor

    implicitHeight: 3
    clip: true
    opacity: running ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(bar.color.r, bar.color.g, bar.color.b, 0.18)
    }

    Rectangle {
        id: seg
        width: bar.width * 0.35
        height: parent.height
        radius: height / 2
        color: bar.color

        // Only animate while visible, so it costs nothing when idle.
        NumberAnimation on x {
            running: bar.opacity > 0 && bar.width > 0
            loops: Animation.Infinite
            from: -seg.width
            to: bar.width
            duration: 1300
            easing.type: Easing.InOutQuad
        }
    }
}
