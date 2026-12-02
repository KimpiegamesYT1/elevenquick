// The content of one notification: app line, summary, body, image, job
// progress and action buttons. Used by the popups and the history page.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.kquickcontrolsaddons as KQuickAddons
import org.kde.notificationmanager as NotificationManager
import "lib/util.js" as U

ColumnLayout {
    id: card

    property var host
    property var m                 // the model row (delegate "model" object)
    property bool inPopup: false
    property real remaining: 1     // 1 → 0 while the popup timeout runs
    property bool showTimeBar: false

    signal closeClicked()
    signal actionClicked(string name)
    signal previewLoaded()

    readonly property var media: host && host.previews ? U.mediaLink(m.body) : null
    // Nothing but the link: the picture says it all.
    readonly property bool onlyLink: !!media && String(m.body || "").replace(/<[^>]*>/g, "").replace(/&amp;/g, "&").trim() === media.link

    spacing: Kirigami.Units.smallSpacing * 1.5

    readonly property bool isJob: m.type === NotificationManager.Notifications.JobType
    readonly property bool jobRunning: isJob && m.jobState !== NotificationManager.Notifications.JobStateStopped
    readonly property var stamp: (m.updated && !isNaN(m.updated)) ? m.updated : m.created
    readonly property color accent: host && host.qs ? host.qs.accent : Kirigami.Theme.highlightColor

    // App name, time, close button
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Icon {
            source: card.m.applicationIconName || "preferences-desktop-notification-bell"
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
        }
        PC3.Label {
            Layout.fillWidth: true
            text: (card.m.applicationName || "") + (card.m.originName ? "  ·  " + card.m.originName : "")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font: Kirigami.Theme.smallFont
            opacity: 0.7
        }
        PC3.Label {
            text: { card.host.tick; return card.host.timeText(card.stamp); }
            font: Kirigami.Theme.smallFont
            opacity: 0.55
        }
        IconButton {
            size: 22
            visible: card.m.closable || card.isJob
            iconName: "window-close"
            tip: card.jobRunning ? i18n("Hide") : i18n("Close")
            onClicked: card.closeClicked()
        }
    }

    // Image or icon on the left, summary and body next to it
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing * 1.5
        Rectangle {
            readonly property bool hasImage: !!card.m.image
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: Kirigami.Units.iconSizes.large
            Layout.preferredHeight: Kirigami.Units.iconSizes.large
            visible: hasImage || !!card.m.iconName
            radius: Kirigami.Units.cornerRadius !== undefined ? Kirigami.Units.cornerRadius * 1.5 : 8
            color: hasImage ? "transparent" : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.06)
            Loader {
                anchors.fill: parent
                anchors.margins: parent.hasImage ? 0 : Kirigami.Units.smallSpacing
                active: parent.visible
                sourceComponent: parent.hasImage ? imageComp : iconComp
            }
        }
        Component {
            id: imageComp
            KQuickAddons.QImageItem {
                image: card.m.image
                fillMode: KQuickAddons.QImageItem.PreserveAspectFit
            }
        }
        Component {
            id: iconComp
            Kirigami.Icon { source: card.m.iconName }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 3
            PC3.Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: card.m.summary || ""
                textFormat: Text.PlainText
                font.weight: Font.DemiBold
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.06
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }
            PC3.Label {
                Layout.fillWidth: true
                visible: text !== "" && !(card.onlyLink && preview.ready)
                text: card.m.body || ""
                // The server already reduces the body to a small, safe HTML subset.
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                maximumLineCount: card.inPopup ? 6 : 3
                elide: Text.ElideRight
                opacity: 0.8
                lineHeight: 1.1
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
            // This and the two blocks further down are only built when needed: most
            // notifications have none, and they made the history slow to open.
            Loader {
                id: preview
                readonly property bool ready: !!item && item.ready
                Layout.fillWidth: true
                Layout.preferredHeight: item ? item.implicitHeight : 0
                active: !!card.media
                visible: active
                sourceComponent: LinkPreview {
                    media: card.media
                    maxHeight: Kirigami.Units.gridUnit * (card.inPopup ? 11 : 8)
                    onReadyChanged: if (ready) card.previewLoaded()
                    onClicked: Qt.openUrlExternally(card.media.link)
                }
            }
        }
    }

    // File transfers and other jobs
    Loader {
        Layout.fillWidth: true
        active: card.jobRunning
        visible: active
        sourceComponent: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            PC3.ProgressBar {
                Layout.fillWidth: true
                from: 0
                to: 100
                value: card.m.percentage || 0
                indeterminate: !(card.m.percentage > 0)
            }
            PC3.Label {
                visible: card.m.percentage > 0
                text: i18n("%1%", card.m.percentage)
                font: Kirigami.Theme.smallFont
            }
            IconButton {
                size: 24
                visible: !!card.m.suspendable
                iconName: card.m.jobState === NotificationManager.Notifications.JobStateSuspended ? "media-playback-start" : "media-playback-pause"
                tip: card.m.jobState === NotificationManager.Notifications.JobStateSuspended ? i18n("Resume") : i18n("Pause")
                onClicked: card.actionClicked(card.m.jobState === NotificationManager.Notifications.JobStateSuspended ? "__resume" : "__suspend")
            }
            IconButton {
                size: 24
                visible: !!card.m.killable
                iconName: "media-playback-stop"
                tip: i18n("Cancel")
                onClicked: card.actionClicked("__kill")
            }
        }
    }

    // Action buttons: side by side, sharing the width
    Loader {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing / 2
        active: (card.m.actionLabels || []).length > 0
        visible: active
        sourceComponent: GridLayout {
            columns: Math.max(1, Math.min(3, (card.m.actionLabels || []).length))
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            Repeater {
                model: card.m.actionLabels || []
                delegate: PC3.Button {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1    // equal columns
                    text: modelData
                    onClicked: card.actionClicked(card.m.actionNames[index])
                }
            }
        }
    }

    // Time left before the popup goes
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing / 2
        visible: card.inPopup && card.showTimeBar   // keeps its space: no size jumps on hover
        implicitHeight: 3
        radius: 1.5
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.1)
        Rectangle {
            width: parent.width * card.remaining
            height: parent.height
            radius: parent.radius
            color: card.accent
        }
    }
}
