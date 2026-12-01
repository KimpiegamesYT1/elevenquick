import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "backends"

KCM.SimpleKCM {
    id: page

    property string cfg_tileOrder
    property alias cfg_hideUnavailable: hideUnavailable.checked
    property string cfg_darkScheme
    property string cfg_lightScheme

    property var schemes: []
    readonly property bool darkTileOn: String(cfg_tileOrder).split(",").indexOf("darkmode") >= 0
    // The saved name stays listed even if that scheme isn't (or isn't yet) found.
    function schemeModel(current) {
        return schemes.indexOf(current) < 0 ? [current].concat(schemes) : schemes;
    }
    Exec { id: exec }

    property bool dirty: false

    readonly property var allTiles: [
        { key: "network",    name: i18n("Network (connection name, opens settings)"), icon: "network-wired-activated" },
        { key: "wifi",       name: i18n("Wi-Fi"),            icon: "network-wireless" },
        { key: "bluetooth",  name: i18n("Bluetooth"),        icon: "network-bluetooth" },
        { key: "airplane",   name: i18n("Airplane mode"),    icon: "network-flightmode-on" },
        { key: "saver",      name: i18n("Power & battery"),  icon: "battery-profile-balanced" },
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
    Component.onCompleted: {
        load();
        exec.run("plasma-apply-colorscheme --list-schemes",
                 out => schemes = (out.match(/^\s*\*\s+\S+/gm) || []).map(l => l.replace(/^\s*\*\s+/, "")));
    }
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
            QQC2.ComboBox {
                visible: page.darkTileOn
                Kirigami.FormData.label: i18n("Dark colour scheme:")
                model: page.schemeModel(page.cfg_darkScheme)
                currentIndex: model.indexOf(page.cfg_darkScheme)
                onActivated: page.cfg_darkScheme = currentText
            }
            QQC2.ComboBox {
                visible: page.darkTileOn
                Kirigami.FormData.label: i18n("Light colour scheme:")
                model: page.schemeModel(page.cfg_lightScheme)
                currentIndex: model.indexOf(page.cfg_lightScheme)
                onActivated: page.cfg_lightScheme = currentText
            }
        }
    }
}
