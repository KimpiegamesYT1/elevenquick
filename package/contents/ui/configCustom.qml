import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property string cfg_shortcuts
    property string cfg_customTiles
    property alias cfg_showShortcuts: showShortcuts.checked
    property alias cfg_shortcutColumns: shortcutColumns.value
    property alias cfg_shortcutsOnTop: shortcutsOnTop.checked
    property alias cfg_closeOnLaunch: closeOnLaunch.checked

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Heading { level: 3; text: i18n("App shortcuts") }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Launcher buttons shown in their own grid. Use 'Add app…' to pick from your installed apps, or 'Add custom command' for anything else (e.g. 'dolphin ~/Documents').")
        }
        QQC2.CheckBox { id: showShortcuts; text: i18n("Show app shortcuts in the popup") }
        RowLayout {
            enabled: showShortcuts.checked
            QQC2.Label { text: i18n("Columns:") }
            QQC2.SpinBox { id: shortcutColumns; from: 1; to: 6 }
            QQC2.CheckBox { id: shortcutsOnTop; text: i18n("Show above the toggles") }
        }
        ListEditor {
            Layout.fillWidth: true
            json: page.cfg_shortcuts
            addText: i18n("Add shortcut")
            appPicker: true
            fields: [{ key: "command", label: i18n("Command to run") }]
            onEdited: j => page.cfg_shortcuts = j
        }
        QQC2.CheckBox { id: closeOnLaunch; text: i18n("Close the popup after launching something") }

        Kirigami.Separator { Layout.fillWidth: true }

        Kirigami.Heading { level: 3; text: i18n("Custom toggle tiles") }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Make your own tiles. Fill in only 'on' to get a one-shot action button. Add 'off' to make it a toggle. Add a state check (exit code 0 means on) so the tile shows the real state, e.g. 'systemctl --user is-active syncthing'.")
        }
        ListEditor {
            Layout.fillWidth: true
            json: page.cfg_customTiles
            addText: i18n("Add custom tile")
            fields: [
                { key: "onCmd", label: i18n("Command when turned on / clicked") },
                { key: "offCmd", label: i18n("Command when turned off (optional)") },
                { key: "stateCmd", label: i18n("State check: exit 0 = on (optional)") }
            ]
            onEdited: j => page.cfg_customTiles = j
        }
    }
}
