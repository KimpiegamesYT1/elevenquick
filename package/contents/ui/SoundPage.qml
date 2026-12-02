// Pick the sound output (volume arrow) or the microphone (mic tile, which also
// has the on/off buttons). Uses Plasma's audio module, so FullRep only loads
// this by URL: without the module the rest of the popup keeps working.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.private.volume
import "backends"

ColumnLayout {
    id: pg

    property var qs
    property bool input: false     // false: outputs, true: microphone

    spacing: Kirigami.Units.smallSpacing

    SinkModel { id: sinks }
    SourceModel { id: sources }
    PulseObjectFilterModel {
        id: devices
        sourceModel: pg.input ? sources : sinks
        filterOutInactiveDevices: true
    }

    PageHeader {
        Layout.fillWidth: true
        title: pg.input ? i18n("Microphone") : i18n("Sound output")
        showSwitch: false
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        onBack: pg.qs.page = ""
    }

    // ---- Microphone on / off -------------------------------------------
    Segmented {
        visible: pg.input
        Layout.fillWidth: true
        Layout.bottomMargin: Kirigami.Units.largeSpacing
        qs: pg.qs
        optsKey: "on,off"
        current: pg.qs.micMuted ? "off" : "on"
        colorOf: k => k === "on" ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor
        iconOf: k => k === "on" ? "audio-input-microphone" : "microphone-sensitivity-muted"
        nameOf: k => k === "on" ? i18n("On") : i18n("Off")
        onChosen: key => pg.qs.setMicMuted(key === "off")
    }

    PC3.Label {
        visible: pg.input
        text: i18n("Input device")
        font.weight: Font.DemiBold
    }

    // ---- Devices --------------------------------------------------------
    PC3.ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        PC3.ScrollBar.horizontal.policy: PC3.ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: 2

            Repeater {
                model: devices
                delegate: ColumnLayout {
                    id: entry
                    readonly property var dev: model.PulseObject
                    // Speakers and headphones on one sound card are "ports" of one
                    // device: give each plugged-in one its own row.
                    readonly property var ports: {
                        const list = [];
                        for (let i = 0; i < dev.ports.length; i++)
                            if (dev.ports[i].availability !== Port.Unavailable)
                                list.push(i);
                        return list.length > 1 ? list : [-1];
                    }
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        model: entry.ports
                        delegate: ListRow {
                            required property int modelData     // port index, -1 = the device
                            readonly property var port: modelData >= 0 ? entry.dev.ports[modelData] : null
                            readonly property bool used: entry.dev.default
                                && (modelData < 0 || entry.dev.activePortIndex === modelData)

                            qs: pg.qs
                            icon: pg.input ? "audio-input-microphone"
                                : /headphone|headset/i.test(port ? port.name : entry.dev.name) ? "audio-headphones"
                                : "audio-speakers"
                            title: port ? port.description : entry.dev.description
                            subtitle: (used ? i18n("In use") : "")
                                      + (used && port ? "  ·  " : "") + (port ? entry.dev.description : "")
                            highlighted: used
                            // Someone's Mac, TV or speaker on the network.
                            badge: /^raop/.test(entry.dev.name) ? "AirPlay" : ""
                            badgeDot: false
                            onClicked: {
                                if (modelData >= 0)
                                    entry.dev.activePortIndex = modelData;
                                entry.dev.default = true;
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Speaker test: left, then right, on the output in use ----------
    property string testing: ""        // "", "left" or "right"
    property string testError: ""
    Exec { id: exec }
    function testSide(side) {
        testing = side;
        exec.run("timeout 8 speaker-test -D default -c 2 -t wav -s " + (side === "left" ? 1 : 2) + " >/dev/null 2>&1",
                 (out, code) => {
            if (code !== 0) {
                pg.testing = "";
                pg.testError = code === 127 ? i18n("Install alsa-utils to test the speakers")
                                            : i18n("The speaker test failed");
            } else if (side === "left") {
                pg.testSide("right");
            } else {
                pg.testing = "";
            }
        });
    }

    PC3.Label {
        Layout.fillWidth: true
        visible: pg.testError !== ""
        text: pg.testError
        color: Kirigami.Theme.negativeTextColor
        font: Kirigami.Theme.smallFont
        wrapMode: Text.Wrap
    }

    RowLayout {
        Layout.fillWidth: true
        PC3.ToolButton {
            visible: !pg.input
            enabled: pg.testing === ""
            icon.name: "media-playback-start"
            text: pg.testing === "left" ? i18n("Testing left…")
                : pg.testing === "right" ? i18n("Testing right…") : i18n("Test audio")
            onClicked: { pg.testError = ""; pg.testSide("left"); }
        }
        Item { Layout.fillWidth: true }
        PC3.ToolButton {
            icon.name: "configure"
            text: i18n("More sound settings")
            onClicked: pg.qs.openSettings("kcm_pulseaudio")
        }
    }
}
