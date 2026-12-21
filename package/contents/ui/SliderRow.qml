import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

RowLayout {
    id: row

    property var qs
    property string icon
    property string tip
    property real value: 0
    property real minimum: 0
    property real maximum: 1
    property string more: ""        // settings module the arrow opens ...
    property string morePage: ""    // ... or a page in the popup instead
    property string moreTip: i18n("More settings")

    signal userMoved(real v)
    signal iconClicked()

    readonly property var cfg: Plasmoid.configuration
    spacing: Kirigami.Units.smallSpacing

    IconButton {
        iconName: row.icon
        iconSize: Kirigami.Units.iconSizes.smallMedium
        tip: row.tip
        onClicked: row.iconClicked()
    }

    T.Slider {
        id: sl
        Layout.fillWidth: true
        from: 0
        to: row.maximum
        live: true
        hoverEnabled: true
        wheelEnabled: true
        stepSize: 0.01
        padding: 6
        implicitWidth: 200
        implicitHeight: 28

        // Follow the system value, except while the user holds the knob and for a moment
        // after letting go, so a backend that hasn't caught up yet can't pull it back.
        // RestoreNone: grabbing must not reset the knob to the value from before the binding.
        readonly property bool holding: sl.pressed || settle.running
        onPressedChanged: if (!pressed) settle.restart()
        Timer { id: settle; interval: 700 }
        Binding on value { when: !sl.holding; value: row.value; restoreMode: Binding.RestoreNone }
        // Glide to values set from elsewhere (media keys, other apps); follow the finger 1:1.
        Behavior on value { enabled: !sl.holding; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        onMoved: row.userMoved(Math.max(row.minimum, sl.value))

        readonly property bool breezeKnob: row.qs.breeze
        readonly property bool active: sl.hovered || sl.pressed
        // Modern: the track gets a little thicker under the mouse.
        readonly property real track: row.cfg.sliderThickness + (!breezeKnob && active ? 2 : 0)
        background: Item {
            x: sl.leftPadding
            y: sl.topPadding
            width: sl.availableWidth
            height: sl.availableHeight
            Rectangle {
                id: groove
                anchors.centerIn: parent
                // The track runs from the knob's centre at 0% to its centre at
                // 100% (plus the round caps), so no end ever sticks out past it.
                width: parent.width - sl.handle.width + height
                height: sl.track
                radius: height / 2
                color: row.qs.tileBgStrong
                Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                // Filled part: a soft accent gradient, brighter towards the knob.
                Rectangle {
                    width: groove.height + sl.visualPosition * (groove.width - groove.height)
                    height: parent.height
                    radius: parent.radius
                    visible: sl.visualPosition > 0.001
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.darker(row.qs.accent, sl.breezeKnob ? 1 : 1.18) }
                        GradientStop { position: 1; color: sl.breezeKnob ? row.qs.accent : Qt.lighter(row.qs.accent, 1.12) }
                    }
                }
            }
        }

        handle: Item {
            x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
            y: sl.topPadding + (sl.availableHeight - height) / 2
            width: 20
            height: 20

            // Soft shadow under the knob (modern style)
            Rectangle {
                visible: !sl.breezeKnob
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 1
                width: parent.width + 2; height: width; radius: width / 2
                color: "black"
                opacity: 0.22
            }
            // Accent halo while dragging
            Rectangle {
                visible: !sl.breezeKnob
                anchors.centerIn: parent
                width: parent.width; height: width; radius: width / 2
                color: row.qs.accent
                opacity: sl.pressed ? 0.25 : 0
                scale: sl.pressed ? 1.7 : 1
                Behavior on opacity { OpacityAnimator { duration: 160 } }
                Behavior on scale { ScaleAnimator { duration: 200; easing.type: Easing.OutCubic } }
            }
            // The knob: a light disc ...
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: sl.breezeKnob ? row.qs.buttonBg : Kirigami.Theme.backgroundColor
                border.width: 1
                border.color: sl.breezeKnob ? (sl.active ? row.qs.accent : row.qs.tileBorder) : row.qs.tileBorder
            }
            // ... with an accent dot that grows on hover and dips when pressed (modern).
            Rectangle {
                visible: !sl.breezeKnob
                anchors.centerIn: parent
                width: parent.width - 8; height: width; radius: width / 2
                color: row.qs.accent
                scale: sl.pressed ? 0.8 : sl.hovered ? 1.15 : 1
                Behavior on scale { ScaleAnimator { duration: 140; easing.type: Easing.OutCubic } }
            }

            // Value bubble above the knob while dragging
            Rectangle {
                visible: opacity > 0
                opacity: sl.pressed ? 1 : 0
                Behavior on opacity { OpacityAnimator { duration: 120 } }
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.top
                anchors.bottomMargin: 6
                width: Math.max(bubbleText.implicitWidth + 12, 30)
                height: bubbleText.implicitHeight + 4
                radius: height / 2
                color: row.qs.accent
                PC3.Label {
                    id: bubbleText
                    anchors.centerIn: parent
                    text: Math.round(sl.value * 100)
                    color: row.qs.onAccent
                    font: Kirigami.Theme.smallFont
                }
            }
        }
    }

    PC3.Label {
        id: pct
        visible: row.cfg.showPercent
        Layout.preferredWidth: metrics.advanceWidth
        horizontalAlignment: Text.AlignRight
        text: Math.round((sl.pressed ? sl.value : row.value) * 100)
        opacity: 0.8
        TextMetrics { id: metrics; font: pct.font; text: "100" }
    }

    IconButton {
        visible: row.more !== ""
        iconName: "arrow-right"
        size: 28
        tip: row.moreTip
        onClicked: row.morePage ? row.qs.page = row.morePage : row.qs.openSettings(row.more)
    }
}
