// Searchable list of installed apps; emits picked({id, name, icon, exec}).
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

QQC2.Dialog {
    id: picker

    signal picked(var app)

    property var apps: []
    property bool loading: false
    property bool noPython: false
    readonly property string script: decodeURIComponent(
        Qt.resolvedUrl("../code/apps.py").toString().replace(/^file:\/\//, ""))
    readonly property var filtered: {
        const q = search.text.trim().toLowerCase();
        if (!q) return apps;
        return apps.filter(a => a.name.toLowerCase().indexOf(q) >= 0
                             || a.comment.toLowerCase().indexOf(q) >= 0
                             || a.id.toLowerCase().indexOf(q) >= 0);
    }

    parent: QQC2.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    title: i18n("Choose an app")
    width: Math.min(parent ? parent.width - Kirigami.Units.gridUnit * 2 : 480, Kirigami.Units.gridUnit * 26)
    height: Math.min(parent ? parent.height - Kirigami.Units.gridUnit * 2 : 560, Kirigami.Units.gridUnit * 30)
    standardButtons: QQC2.Dialog.Cancel

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            picker.loading = false;
            picker.noPython = data["exit code"] === 127;
            try { picker.apps = JSON.parse(data["stdout"] || "[]"); } catch (e) { picker.apps = []; }
        }
    }

    onOpened: {
        search.text = "";
        search.forceActiveFocus();
        if (apps.length === 0 && !loading) {
            loading = true;
            exec.connectSource("python3 -B '" + script.replace(/'/g, "'\\''") + "'");
        }
    }

    function choose(app) {
        picked(app);
        close();
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.SearchField {
            id: search
            Layout.fillWidth: true
            Keys.onDownPressed: list.forceActiveFocus()
            onAccepted: if (picker.filtered.length > 0) picker.choose(picker.filtered[0])
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: list
                clip: true
                model: picker.filtered
                keyNavigationEnabled: true
                delegate: QQC2.ItemDelegate {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    highlighted: ListView.isCurrentItem
                    onClicked: picker.choose(modelData)
                    Keys.onReturnPressed: picker.choose(modelData)
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        Kirigami.Icon {
                            source: modelData.icon
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            QQC2.Label { Layout.fillWidth: true; text: modelData.name; elide: Text.ElideRight }
                            QQC2.Label {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: modelData.comment
                                elide: Text.ElideRight
                                opacity: 0.65
                                font: Kirigami.Theme.smallFont
                            }
                        }
                    }
                }

                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: list.count === 0
                    text: picker.loading ? i18n("Loading apps…") : picker.noPython ? i18n("python3 is needed to list your apps") : i18n("No matching apps")
                }
            }
        }
    }
}
