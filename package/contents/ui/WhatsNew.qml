// "What's new" card in the middle of the screen, shown once after an update.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import "lib/util.js" as U

PlasmaCore.Dialog {
    id: win

    property string version
    property string notes
    property rect screenRect
    property color accent: Kirigami.Theme.highlightColor
    signal dismissed()

    readonly property var sections: U.parseNotes(notes)

    // Like the notification popups: the card draws its own background and
    // shadow, so all of it can fade and scale.
    backgroundHints: PlasmaCore.Dialog.NoBackground
    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.Notification
    flags: Qt.WindowStaysOnTopHint
    hideOnWindowDeactivate: false

    x: screenRect.x + Math.round((screenRect.width - width) / 2)
    y: screenRect.y + Math.round((screenRect.height - height) / 2)

    // Wait for the real size before animating in.
    onVisibleChanged: if (visible) Qt.callLater(() => inAnim.start())

    function close() {
        if (!outAnim.running)
            outAnim.start();
    }
    function sectionIcon(title) {
        return title === "New" ? "list-add" : title === "Fixed" ? "dialog-ok-apply" : "view-refresh";
    }
    function sectionColor(title) {
        return title === "New" ? Kirigami.Theme.positiveTextColor
             : title === "Fixed" ? Kirigami.Theme.neutralTextColor : win.accent;
    }

    mainItem: Item {
        id: root

        readonly property int pad: Kirigami.Units.gridUnit
        width: Kirigami.Units.gridUnit * 24 + shadow.margins.left + shadow.margins.right
        implicitWidth: width
        implicitHeight: content.implicitHeight + pad * 2 + shadow.margins.top + shadow.margins.bottom
        height: implicitHeight

        Item {
            id: card
            anchors.fill: parent
            opacity: 0
            scale: 0.92
            transform: Translate { id: rise; y: Kirigami.Units.gridUnit }

            KSvg.FrameSvgItem {
                id: shadow
                anchors.fill: parent
                imagePath: "dialogs/background"
                prefix: "shadow"
            }
            KSvg.FrameSvgItem {
                anchors {
                    fill: parent
                    leftMargin: shadow.margins.left; rightMargin: shadow.margins.right
                    topMargin: shadow.margins.top; bottomMargin: shadow.margins.bottom
                }
                imagePath: "solid/dialogs/background"

                ColumnLayout {
                    id: content
                    anchors {
                        left: parent.left; right: parent.right; top: parent.top
                        margins: root.pad
                    }
                    spacing: Kirigami.Units.largeSpacing

                    // ---- Header ------------------------------------------
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.gridUnit
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: width / 2
                        color: Qt.rgba(win.accent.r, win.accent.g, win.accent.b, 0.18)
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Kirigami.Units.iconSizes.medium
                            height: width
                            source: "update-none"
                            color: win.accent
                            isMask: true
                        }
                    }
                    Kirigami.Heading {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        level: 1
                        text: i18n("What's new")
                        font.weight: Font.DemiBold
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        Layout.topMargin: -Kirigami.Units.largeSpacing
                        horizontalAlignment: Text.AlignHCenter
                        text: i18n("Updated to version %1", win.version)
                        opacity: 0.6
                    }

                    // ---- Notes -------------------------------------------
                    QQC2.ScrollView {
                        id: scroll
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(list.implicitHeight, Kirigami.Units.gridUnit * 18)
                        contentWidth: availableWidth

                        ColumnLayout {
                            id: list
                            width: scroll.availableWidth
                            spacing: Kirigami.Units.largeSpacing

                            Repeater {
                                model: win.sections
                                delegate: Rectangle {
                                    id: section
                                    required property var modelData
                                    readonly property color tint: win.sectionColor(modelData.title)
                                    Layout.fillWidth: true
                                    implicitHeight: rows.implicitHeight + Kirigami.Units.largeSpacing * 2
                                    radius: 10
                                    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                                   Kirigami.Theme.textColor.b, 0.05)

                                    ColumnLayout {
                                        id: rows
                                        anchors {
                                            left: parent.left; right: parent.right; top: parent.top
                                            margins: Kirigami.Units.largeSpacing
                                        }
                                        spacing: Kirigami.Units.smallSpacing * 1.5

                                        RowLayout {
                                            spacing: Kirigami.Units.smallSpacing
                                            Kirigami.Icon {
                                                source: win.sectionIcon(section.modelData.title)
                                                color: section.tint
                                                isMask: true
                                                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                                Layout.preferredHeight: Layout.preferredWidth
                                            }
                                            QQC2.Label {
                                                text: section.modelData.title
                                                color: section.tint
                                                font.weight: Font.Bold
                                            }
                                        }
                                        Repeater {
                                            model: section.modelData.items
                                            delegate: RowLayout {
                                                id: row
                                                required property string modelData
                                                Layout.fillWidth: true
                                                spacing: Kirigami.Units.largeSpacing
                                                Rectangle {
                                                    Layout.alignment: Qt.AlignTop
                                                    Layout.leftMargin: Kirigami.Units.smallSpacing * 1.5
                                                    Layout.topMargin: Math.round(Kirigami.Units.gridUnit / 2) - 2
                                                    implicitWidth: 5
                                                    implicitHeight: 5
                                                    radius: 3
                                                    color: section.tint
                                                }
                                                QQC2.Label {
                                                    Layout.fillWidth: true
                                                    text: row.modelData
                                                    textFormat: Text.PlainText
                                                    wrapMode: Text.Wrap
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---- Button ------------------------------------------
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Kirigami.Units.gridUnit * 2.2
                        radius: height / 2
                        color: ma.pressed ? Qt.darker(win.accent, 1.15) : ma.containsMouse ? Qt.lighter(win.accent, 1.1) : win.accent
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                        Accessible.role: Accessible.Button
                        Accessible.name: ok.text
                        Accessible.onPressAction: win.close()
                        QQC2.Label {
                            id: ok
                            anchors.centerIn: parent
                            text: i18n("Got it")
                            font.weight: Font.DemiBold
                            color: (0.299 * win.accent.r + 0.587 * win.accent.g + 0.114 * win.accent.b) > 0.62 ? "#1a1a1a" : "#ffffff"
                        }
                        MouseArea {
                            id: ma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.close()
                        }
                    }
                }
            }
        }

        ParallelAnimation {
            id: inAnim
            NumberAnimation { target: card; property: "opacity"; to: 1; duration: Kirigami.Units.longDuration * 1.5; easing.type: Easing.OutCubic }
            NumberAnimation { target: card; property: "scale"; to: 1; duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
            NumberAnimation { target: rise; property: "y"; to: 0; duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            id: outAnim
            ParallelAnimation {
                NumberAnimation { target: card; property: "opacity"; to: 0; duration: Kirigami.Units.longDuration; easing.type: Easing.InCubic }
                NumberAnimation { target: card; property: "scale"; to: 0.95; duration: Kirigami.Units.longDuration; easing.type: Easing.InCubic }
            }
            ScriptAction { script: win.dismissed() }
        }
    }
}
