// Card that appears while a USB drive is plugged in: what's connected, a
// button to remove it safely, and then the progress and result of that.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Rectangle {
    id: card

    property var qs
    property int radiusMax: 12

    readonly property bool done: qs.usbMsg !== ""
    readonly property bool failed: done && qs.usbMsgBad
    readonly property bool ejected: done && !qs.usbMsgBad
    readonly property bool busy: qs.usbBusy
    readonly property int count: qs.usbDrives.length
    readonly property color tone: failed ? Kirigami.Theme.negativeTextColor
                                : ejected ? Kirigami.Theme.positiveTextColor : qs.accent
    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    implicitHeight: line.implicitHeight + Kirigami.Units.smallSpacing * 4
    radius: Math.min(radiusMax, height / 2)
    color: done ? tint(tone, 0.14) : qs.tileBg
    border.width: 1
    border.color: done ? tint(tone, 0.35) : qs.tileBorder
    Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.longDuration } }

    // Fade in when a drive shows up.
    // Not onVisibleChanged: that also fires when coming back from a sub-page.
    readonly property bool present: count > 0 || busy || done
    onPresentChanged: if (present) appear.restart()
    NumberAnimation { id: appear; target: card; property: "opacity"; from: 0; to: 1
                      duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }

    RowLayout {
        id: line
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                  leftMargin: Kirigami.Units.smallSpacing * 2; rightMargin: Kirigami.Units.smallSpacing * 2 }
        spacing: Kirigami.Units.largeSpacing

        // Round badge: drive, then spinner, then check or warning.
        Rectangle {
            implicitWidth: 34
            implicitHeight: 34
            radius: width / 2
            color: card.tint(card.tone, 0.2)
            Kirigami.Icon {
                anchors.centerIn: parent
                visible: !card.busy
                width: Kirigami.Units.iconSizes.small
                height: width
                source: card.failed ? "dialog-warning" : card.ejected ? "dialog-ok-apply" : "drive-removable-media-usb"
                color: card.done ? card.tone : Kirigami.Theme.textColor
                isMask: true
            }
            PC3.BusyIndicator {
                anchors.fill: parent
                anchors.margins: 5
                visible: card.busy
                running: visible
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            PC3.Label {
                Layout.fillWidth: true
                // A result needs the room for its whole sentence.
                text: card.done ? card.qs.usbMsg
                    : card.count === 1 ? card.qs.usbDrives[0]
                    : i18np("%1 USB drive", "%1 USB drives", card.count)
                textFormat: Text.PlainText
                font.weight: Font.DemiBold
                elide: card.done ? Text.ElideNone : Text.ElideRight
                wrapMode: card.done ? Text.Wrap : Text.NoWrap
            }
            PC3.Label {
                Layout.fillWidth: true
                visible: !card.done
                text: card.busy ? i18n("Ejecting…")
                    : card.count === 1 ? i18n("USB drive connected") : card.qs.usbDrives.join(", ")
                textFormat: Text.PlainText
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                elide: Text.ElideRight
            }
        }

        // The button: soft accent pill, normal text colour, so it reads well
        // with any accent. Gone while ejecting and while showing the result,
        // unless that failed and you can try again.
        Rectangle {
            id: btn
            visible: !card.busy && !card.ejected && card.count > 0
            implicitWidth: btnRow.implicitWidth + Kirigami.Units.largeSpacing * 3
            implicitHeight: 32
            radius: height / 2
            color: card.tint(card.qs.accent, ma.pressed ? 0.55 : ma.containsMouse || activeFocus ? 0.42 : 0.26)
            border.width: 1
            border.color: card.tint(card.qs.accent, 0.7)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

            activeFocusOnTab: true
            Keys.onReturnPressed: card.qs.ejectUsb()
            Keys.onEnterPressed: card.qs.ejectUsb()
            Keys.onSpacePressed: card.qs.ejectUsb()
            Accessible.role: Accessible.Button
            Accessible.name: label.text

            Row {
                id: btnRow
                anchors.centerIn: parent
                spacing: Kirigami.Units.smallSpacing * 1.5
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: "media-eject"
                    color: Kirigami.Theme.textColor
                    isMask: true
                }
                PC3.Label {
                    id: label
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.failed ? i18n("Try again") : card.count > 1 ? i18n("Eject all") : i18n("Eject")
                    color: Kirigami.Theme.textColor
                    font.weight: Font.DemiBold
                }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.qs.ejectUsb()
            }
        }
    }
}
