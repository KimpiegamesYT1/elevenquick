import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_trayEnabled: trayEnabled.checked
    property alias cfg_trayDefault: trayDefault.currentIndex
    property alias cfg_trayShowPassive: trayShowPassive.checked
    property alias cfg_trayPopupColumns: trayPopupColumns.value
    property string cfg_trayModes
    property string cfg_trayKnown

    readonly property var modeKeys: ["default", "shown", "auto", "hidden"]
    readonly property var modes: { try { return JSON.parse(cfg_trayModes || "{}"); } catch (e) { return {}; } }
    readonly property var known: { try { return JSON.parse(cfg_trayKnown || "{}"); } catch (e) { return {}; } }
    readonly property var knownIds: Object.keys(known).sort((a, b) => String(known[a]).localeCompare(String(known[b])))

    function setMode(id, mode) {
        const m = Object.assign({}, modes);
        if (mode === "default") delete m[id]; else m[id] = mode;
        cfg_trayModes = JSON.stringify(m);
    }
    function forget(id) {
        const k = Object.assign({}, known); delete k[id];
        cfg_trayKnown = JSON.stringify(k);
        setMode(id, "default");
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.FormLayout {
            Layout.fillWidth: true
            QQC2.CheckBox {
                id: trayEnabled
                Kirigami.FormData.label: i18n("System tray:")
                text: i18n("Show app tray icons next to the quick settings button")
            }
            QQC2.ComboBox {
                id: trayDefault
                enabled: trayEnabled.checked
                Kirigami.FormData.label: i18n("New icons:")
                model: [i18n("Hide, show only when it needs attention"),
                        i18n("Always show"),
                        i18n("Always hide behind the arrow")]
            }
            QQC2.CheckBox {
                id: trayShowPassive
                enabled: trayEnabled.checked
                text: i18n("List idle (passive) apps in the arrow box too")
            }
            QQC2.SpinBox {
                id: trayPopupColumns
                enabled: trayEnabled.checked
                Kirigami.FormData.label: i18n("Arrow box columns:")
                from: 1; to: 10
            }
        }

        Kirigami.Heading { level: 3; text: i18n("Icons") }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: knownIds.length > 0
                  ? i18n("Choose where each app's icon goes. You can also drag icons between the panel and the arrow box, or pin one with its little pin button.")
                  : i18n("No tray apps seen yet. Apps appear here once they have shown a tray icon.")
        }

        ColumnLayout {
            Layout.fillWidth: true
            enabled: trayEnabled.checked
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: page.knownIds
                delegate: RowLayout {
                    required property string modelData
                    Layout.fillWidth: true
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: page.known[modelData] + (page.known[modelData] !== modelData ? "  (" + modelData + ")" : "")
                        elide: Text.ElideRight
                    }
                    QQC2.ComboBox {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                        model: [i18n("Default"), i18n("Show icon"), i18n("Only show when it needs attention"), i18n("Hide behind the arrow")]
                        currentIndex: Math.max(0, page.modeKeys.indexOf(page.modes[modelData] || "default"))
                        onActivated: index => page.setMode(modelData, page.modeKeys[index])
                    }
                    QQC2.ToolButton {
                        icon.name: "edit-clear-history"
                        QQC2.ToolTip.text: i18n("Forget this app")
                        QQC2.ToolTip.visible: hovered
                        onClicked: page.forget(modelData)
                    }
                }
            }
        }
    }
}
