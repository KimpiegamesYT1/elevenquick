import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property string cfg_tileOrder
    property alias cfg_hideUnavailable: hideUnavailable.checked
    property alias cfg_darkScheme: darkScheme.text
    property alias cfg_lightScheme: lightScheme.text

    property bool dirty: false

    readonly property var allTiles: [
        { key: "network",    name: i18n("Network (connection name, opens settings)"), icon: "network-wired-activated" },
        { key: "wifi",       name: i18n("Wi-Fi"),            icon: "network-wireless" },
        { key: "bluetooth",  name: i18n("Bluetooth"),        icon: "network-bluetooth" },
        { key: "airplane",   name: i18n("Airplane mode"),    icon: "network-flightmode-on" },
        { key: "saver",      name: i18n("Power saver"),      icon: "battery-profile-powersave" },
        { key: "nightlight", name: i18n("Night light"),      icon: "redshift-status-on" },
        { key: "darkmode",   name: i18n("Dark mode"),        icon: "weather-clear-night" },
        { key: "dnd",        name: i18n("Do not disturb"),   icon: "notifications-disabled" },
        { key: "mic",        name: i18n("Microphone"),       icon: "audio-input-microphone" },
        { key: "screenshot", name: i18n("Screenshot"),       icon: "spectacle" },
        { key: "settings",   name: i18n("System Settings"),  icon: "systemsettings" },
        { key: "lock",       name: i18n("Lock screen"),      icon: "system-lock-screen" }
    ]

    ListModel { id: tiles }

    function find(k) { return allTiles.find(t => t.key === k); }
    function load() {
        tiles.clear();
        const en = String(cfg_tileOrder).split(",").map(s => s.trim()).filter(s => s.length > 0);
        en.forEach(k => { const t = find(k); if (t) tiles.append({ key: k, name: t.name, iconName: t.icon, shown: true }); });
        allTiles.forEach(t => { if (en.indexOf(t.key) < 0) tiles.append({ key: t.key, name: t.name, iconName: t.icon, shown: false }); });
    }
    function save() {
        dirty = true;
        const a = [];
        for (let i = 0; i < tiles.count; i++) if (tiles.get(i).shown) a.push(tiles.get(i).key);
        cfg_tileOrder = a.join(",");
    }
    Component.onCompleted: load()
    onCfg_tileOrderChanged: if (!dirty) load()

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Tick the tiles you want and use the arrows to reorder them. Custom tiles (Shortcuts & Custom page) appear after these. Right-click a tile, or click its arrow, to open its settings page.")
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Repeater {
                model: tiles
                delegate: QQC2.ItemDelegate {
                    id: d
                    required property int index
                    required property string key
                    required property string name
                    required property string iconName
                    required property bool shown
                    Layout.fillWidth: true
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        QQC2.CheckBox {
                            checked: d.shown
                            onToggled: { tiles.setProperty(d.index, "shown", checked); page.save(); }
                        }
                        Kirigami.Icon { source: d.iconName; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Layout.preferredWidth }
                        QQC2.Label { text: d.name; Layout.fillWidth: true; elide: Text.ElideRight; opacity: d.shown ? 1 : 0.6 }
                        QQC2.ToolButton {
                            icon.name: "arrow-up"
                            enabled: d.index > 0
                            onClicked: { tiles.move(d.index, d.index - 1, 1); page.save(); }
                        }
                        QQC2.ToolButton {
                            icon.name: "arrow-down"
                            enabled: d.index < tiles.count - 1
                            onClicked: { tiles.move(d.index, d.index + 1, 1); page.save(); }
                        }
                    }
                }
            }
        }

        Kirigami.FormLayout {
            Layout.fillWidth: true
            QQC2.CheckBox {
                id: hideUnavailable
                Kirigami.FormData.label: i18n("Unavailable tiles:")
                text: i18n("Hide (e.g. Wi-Fi on a desktop with no wireless card)")
            }
            QQC2.TextField {
                id: darkScheme
                Kirigami.FormData.label: i18n("Dark colour scheme:")
                placeholderText: "BreezeDark"
            }
            QQC2.TextField {
                id: lightScheme
                Kirigami.FormData.label: i18n("Light colour scheme:")
                placeholderText: "BreezeLight"
            }
            QQC2.Label {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 22
                wrapMode: Text.WordWrap
                opacity: 0.7
                font: Kirigami.Theme.smallFont
                text: i18n("Run 'plasma-apply-colorscheme --list-schemes' in a terminal to see the names you can use.")
            }
        }
    }
}
