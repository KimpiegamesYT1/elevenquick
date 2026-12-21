// What's playing: cover, title and artist, the playback buttons and a bar to
// seek with. Only there while a player is playing or paused.
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Rectangle {
    id: card

    property var qs
    property int radiusMax: 12
    readonly property var media: qs.media
    readonly property var player: media ? media.player : null
    readonly property bool playing: !!media && media.playing
    // Microseconds; live streams and some browsers don't have a length.
    readonly property real length: player ? player.length : 0

    implicitHeight: col.implicitHeight + Kirigami.Units.smallSpacing * 4
    radius: Math.min(radiusMax, height / 2)
    color: qs.tileBg
    border.width: 1
    border.color: qs.tileBorder

    // Players don't announce their position: ask while someone is looking.
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: card.qs.onMainPage && card.visible && card.playing
        onTriggered: card.player.updatePosition()
    }

    function time(us) {
        const s = Math.max(0, Math.floor(us / 1000000));
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s % 60).padStart(2, "0");
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                  leftMargin: Kirigami.Units.smallSpacing * 2; rightMargin: Kirigami.Units.smallSpacing * 2 }
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 2

            // Cover, or the player's icon without one
            Item {
                implicitWidth: 48
                implicitHeight: 48
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: card.qs.tileBgStrong
                    visible: cover.status !== Image.Ready
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.medium
                        height: width
                        source: (card.player && card.player.iconName) || "emblem-music-symbolic"
                        fallback: "emblem-music-symbolic"
                    }
                }
                Kirigami.ShadowedImage {
                    id: cover
                    anchors.fill: parent
                    radius: 8
                    color: "transparent"
                    source: card.player ? card.player.artUrl : ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    // Covers can be huge; this is all it needs.
                    sourceSize: Qt.size(128, 128)
                    visible: status === Image.Ready && !plain.visible
                }
                // Without a GPU (some virtual machines) the rounded one stays empty.
                Image {
                    id: plain
                    anchors.fill: parent
                    source: visible ? cover.source : ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: cover.sourceSize
                    visible: GraphicsInfo.api === GraphicsInfo.Software && cover.status === Image.Ready
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PC3.Label {
                    Layout.fillWidth: true
                    text: card.player ? card.player.track || card.player.identity : ""
                    textFormat: Text.PlainText
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PC3.Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: !card.player ? "" : card.player.artist || (card.player.track ? card.player.identity : "")
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    opacity: 0.75
                    elide: Text.ElideRight
                }
                // Brings the player to the front.
                TapHandler {
                    enabled: !!card.player && card.player.canRaise
                    onTapped: { card.player.Raise(); card.qs.expanded = false; }
                }
            }

            IconButton {
                visible: !!card.media && card.media.several
                iconName: "exchange-positions-symbolic"
                tip: i18n("Next player (now %1)", card.player ? card.player.identity : "")
                onClicked: card.media.nextPlayer()
            }
            IconButton {
                iconName: "media-skip-backward"
                tip: i18n("Previous track")
                enabled: !!card.player && card.player.canGoPrevious
                opacity: enabled ? 1 : 0.35
                onClicked: card.player.Previous()
            }
            IconButton {
                iconName: card.playing ? "media-playback-pause" : "media-playback-start"
                iconSize: Kirigami.Units.iconSizes.smallMedium
                size: 36
                tip: card.playing ? i18n("Pause") : i18n("Play")
                enabled: !!card.player && (card.playing ? card.player.canPause : card.player.canPlay)
                opacity: enabled ? 1 : 0.35
                onClicked: card.player.PlayPause()
            }
            IconButton {
                iconName: "media-skip-forward"
                tip: i18n("Next track")
                enabled: !!card.player && card.player.canGoNext
                opacity: enabled ? 1 : 0.35
                onClicked: card.player.Next()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: card.length > 0
            spacing: Kirigami.Units.smallSpacing

            PC3.Label {
                text: card.time(seek.value)
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
            T.Slider {
                id: seek
                Layout.fillWidth: true
                implicitHeight: 16
                from: 0
                to: Math.max(1, card.length)
                stepSize: 5000000        // arrow keys: 5 seconds
                snapMode: T.Slider.NoSnap
                enabled: !!card.player && card.player.canSeek
                Accessible.name: i18n("Position")

                // Own value while dragging, and just after, until the player
                // has caught up; the seek itself is sent once, on release.
                Timer { id: settle; interval: 1200; onTriggered: if (card.player) card.player.updatePosition() }
                Binding on value {
                    when: !seek.pressed && !settle.running
                    value: card.player ? card.player.position : 0
                    restoreMode: Binding.RestoreNone
                }
                function send() { settle.restart(); if (card.player) card.player.position = Math.round(value); }
                onPressedChanged: if (!pressed) send()
                onMoved: if (!pressed) send()       // keyboard

                background: Rectangle {
                    y: (seek.height - height) / 2
                    width: seek.width
                    height: seek.hovered || seek.pressed || seek.activeFocus ? 6 : 4
                    radius: height / 2
                    color: card.qs.tileBgStrong
                    Behavior on height { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    Rectangle {
                        width: Math.max(parent.height, seek.visualPosition * parent.width)
                        height: parent.height
                        radius: parent.radius
                        color: card.qs.accent
                    }
                }
                handle: Rectangle {
                    x: seek.visualPosition * (seek.width - width)
                    y: (seek.height - height) / 2
                    width: 12
                    height: 12
                    radius: 6
                    color: card.qs.accent
                    visible: seek.enabled && (seek.hovered || seek.pressed || seek.activeFocus)
                }
            }
            PC3.Label {
                text: card.time(card.length)
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
    }
}
