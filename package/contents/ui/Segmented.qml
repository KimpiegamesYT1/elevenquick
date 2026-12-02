// Segmented switch: a coloured highlight slides to the chosen option, with a
// little pop of its icon. Used for the power mode and the microphone on/off.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Item {
    id: seg

    property var qs
    property string optsKey            // "a,b,c": a string only changes when its text does
    property string current
    property var colorOf               // key -> colour
    property var iconOf                // key -> icon name
    property var nameOf                // key -> label

    signal chosen(string key)

    function textOn(c) {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.62 ? "#1a1a1a" : "#ffffff";
    }

    readonly property var opts: optsKey ? optsKey.split(",") : []
    readonly property int idx: opts.indexOf(current)
    readonly property real gap: Kirigami.Units.smallSpacing
    readonly property real cellW: opts.length > 0 ? (width - gap * (opts.length - 1)) / opts.length : 0
    readonly property real r: Math.min(Plasmoid.configuration.cornerRadius, 12)
    readonly property color hiColor: opts.length > 0 ? colorOf(current) : "transparent"
    implicitHeight: Kirigami.Units.gridUnit * 3.6
    // Set after the first layout, so the highlight doesn't sweep in on open.
    property bool settled: false
    onWidthChanged: if (width > 0 && !settled) Qt.callLater(() => seg.settled = true)

    // Layer 1: the resting tiles
    Repeater {
        model: seg.opts
        delegate: Rectangle {
            required property int index
            x: index * (seg.cellW + seg.gap)
            width: seg.cellW
            height: seg.height
            radius: seg.r
            color: seg.qs.tileBg
            border.width: Plasmoid.configuration.showBorders ? 1 : 0
            border.color: seg.qs.tileBorder
        }
    }

    // Layer 2: the sliding, colour-changing highlight
    Item {
        id: hl
        visible: seg.idx >= 0
        x: Math.max(0, seg.idx) * (seg.cellW + seg.gap)
        width: seg.cellW
        height: seg.height
        // Animators run on the render thread, in step with the display's
        // refresh rate, and keep going even while the widget is busy.
        Behavior on x { enabled: seg.settled; XAnimator { duration: 380; easing.type: Easing.OutQuint } }

        // One layer per mode colour; cross-fading opacity (also on the
        // render thread) instead of animating the colour itself.
        Repeater {
            model: seg.opts
            delegate: Item {
                required property int index
                required property string modelData
                readonly property color c: seg.colorOf(modelData)
                anchors.fill: parent
                opacity: seg.idx === index ? 1 : 0
                Behavior on opacity { OpacityAnimator { duration: 380; easing.type: Easing.OutCubic } }

                // Soft glow in the mode's colour
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: seg.r + 3
                    color: "transparent"
                    border.width: 3
                    border.color: Qt.rgba(parent.c.r, parent.c.g, parent.c.b, 0.25)
                }
                Rectangle {
                    anchors.fill: parent
                    radius: seg.r
                    color: parent.c
                }
            }
        }
    }

    // Layer 3: icons and labels, plus the click areas
    Repeater {
        model: seg.opts
        delegate: Item {
            id: opt
            required property int index
            required property string modelData
            readonly property bool on: seg.idx === index
            readonly property color fg: on ? seg.textOn(seg.hiColor) : Kirigami.Theme.textColor
            x: index * (seg.cellW + seg.gap)
            width: seg.cellW
            height: seg.height

            // Hover tint on the resting tiles
            Rectangle {
                anchors.fill: parent
                radius: seg.r
                color: Kirigami.Theme.textColor
                opacity: opt.activeFocus ? 0.12 : !opt.on && optMa.containsMouse ? 0.06 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Kirigami.Units.smallSpacing
                scale: optMa.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }

                Kirigami.Icon {
                    id: optIcon
                    Layout.alignment: Qt.AlignHCenter
                    source: seg.iconOf(opt.modelData)
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    // Resting icons wear their mode's colour; the chosen one sits on it.
                    color: opt.on ? opt.fg : seg.colorOf(opt.modelData)
                    isMask: true
                    Behavior on color { ColorAnimation { duration: 380; easing.type: Easing.OutCubic } }

                    // Little pop when this mode gets picked
                    SequentialAnimation {
                        id: pop
                        ScaleAnimator { target: optIcon; to: 1.18; duration: 160; easing.type: Easing.OutCubic }
                        ScaleAnimator { target: optIcon; to: 1; duration: 260; easing.type: Easing.InOutCubic }
                    }
                }
                PC3.Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: seg.nameOf(opt.modelData)
                    color: opt.fg
                    font.weight: opt.on ? Font.DemiBold : Font.Normal
                    Behavior on color { ColorAnimation { duration: 380; easing.type: Easing.OutCubic } }
                }
            }
            onOnChanged: if (on) pop.restart()

            activeFocusOnTab: true
            Keys.onReturnPressed: if (!on) seg.chosen(modelData)
            Keys.onEnterPressed: if (!on) seg.chosen(modelData)
            Keys.onSpacePressed: if (!on) seg.chosen(modelData)
            Accessible.role: Accessible.RadioButton
            Accessible.name: seg.nameOf(modelData)
            Accessible.checked: on

            MouseArea {
                id: optMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (!opt.on) seg.chosen(opt.modelData)
            }
        }
    }
}
