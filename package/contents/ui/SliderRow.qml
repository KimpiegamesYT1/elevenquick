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
    property string more: ""

    signal userMoved(real v)
    signal iconClicked()

    readonly property var cfg: Plasmoid.configuration
    spacing: Kirigami.Units.smallSpacing

    IconButton {
        iconName: row.icon
        tip: row.tip
        onClicked: row.iconClicked()
    }

    T.Slider {
        id: sl
        Layout.fillWidth: true
        from: 0
        to: 1
        live: true
        hoverEnabled: true
        wheelEnabled: true
        stepSize: 0.01
        padding: 6
        implicitWidth: 200
        implicitHeight: 28

        Binding on value { when: !sl.pressed; value: row.value }
        onMoved: row.userMoved(Math.max(row.minimum, sl.value))

        background: Item {
            x: sl.leftPadding
            y: sl.topPadding
            width: sl.availableWidth
            height: sl.availableHeight
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: row.cfg.sliderThickness
                radius: height / 2
                color: row.qs.tileBgStrong
                Rectangle {
                    width: sl.handle.x - sl.leftPadding + sl.handle.width / 2
                    height: parent.height
                    radius: parent.radius
                    color: row.qs.accent
                }
            }
        }

        handle: Rectangle {
            x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
            y: sl.topPadding + (sl.availableHeight - height) / 2
            width: 18
            height: 18
            radius: 9
            // Modern: accent dot with a ring.  Breeze: button-coloured knob with a frame.
            readonly property bool breezeKnob: row.cfg.sliderStyle === 1
            color: breezeKnob ? row.qs.buttonBg : row.qs.accent
            border.width: breezeKnob ? 1 : 3
            border.color: breezeKnob ? ((sl.hovered || sl.pressed) ? row.qs.accent : row.qs.tileBorder)
                                     : Kirigami.Theme.backgroundColor
            scale: breezeKnob ? 1 : sl.pressed ? 1.2 : sl.hovered ? 1.1 : 1
            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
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
        tip: i18n("More settings")
        onClicked: row.qs.openSettings(row.more)
    }
}
