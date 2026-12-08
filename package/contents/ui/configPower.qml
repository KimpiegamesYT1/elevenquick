import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_autoProfileMode: mode.currentIndex
    property string cfg_autoProfileAc
    property string cfg_autoProfileBattery
    property alias cfg_autoProfileBelow: below.value
    property alias cfg_smartGames: smartGames.checked
    property alias cfg_smartGamesOnBattery: smartGamesOnBattery.checked
    property alias cfg_smartGameNames: smartGameNames.text
    property alias cfg_smartLoad: smartLoad.checked
    property alias cfg_smartLowBattery: lowBattery.value

    readonly property bool on: mode.currentIndex > 0
    readonly property bool ai: mode.currentIndex === 2

    readonly property var modes: [
        { key: "power-saver", text: i18n("Power saver") },
        { key: "balanced", text: i18n("Balanced") },
        { key: "performance", text: i18n("Performance") }
    ]
    function indexOf(key) {
        const i = modes.findIndex(m => m.key === key);
        return i >= 0 ? i : 1;
    }

    component Hint: QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.WordWrap
        font: Kirigami.Theme.smallFont
        opacity: 0.7
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: mode
            Kirigami.FormData.label: i18n("Switch power mode:")
            model: [i18n("Off"), i18n("Auto (with the charger)"), i18n("AI (charger, games and load)")]
        }
        Hint {
            text: i18n("The mode changes when you plug in or unplug, and when the battery drops below the level set here. AI also switches to Performance for games and heavy work. A mode you pick yourself stays until the next change. Also available on the Power & battery page in the popup.")
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Charger and battery") }
        QQC2.ComboBox {
            enabled: page.on
            Kirigami.FormData.label: i18n("Plugged in:")
            model: page.modes
            textRole: "text"
            currentIndex: page.indexOf(page.cfg_autoProfileAc)
            onActivated: page.cfg_autoProfileAc = page.modes[currentIndex].key
        }
        QQC2.ComboBox {
            enabled: page.on
            Kirigami.FormData.label: i18n("On battery:")
            model: page.modes
            textRole: "text"
            currentIndex: page.indexOf(page.cfg_autoProfileBattery)
            onActivated: page.cfg_autoProfileBattery = page.modes[currentIndex].key
        }
        QQC2.SpinBox {
            id: below
            enabled: page.on
            Kirigami.FormData.label: i18n("Switch on battery:")
            from: 5; to: 100; stepSize: 5
            textFromValue: (v, locale) => v >= 100 ? i18n("Right away") : i18n("Below %1%", v)
            valueFromText: (t, locale) => parseInt(t.replace(/\D/g, "")) || 100
        }
        Hint {
            text: i18n("Above this level the plugged-in mode stays on after unplugging. Performance needs a system that offers it. If System Settings › Power Management also switches profiles, turn one of the two off.")
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("AI") }
        QQC2.CheckBox {
            id: smartGames
            enabled: page.ai
            Kirigami.FormData.label: i18n("Games:")
            text: i18n("Performance while a game runs")
        }
        QQC2.CheckBox {
            id: smartGamesOnBattery
            enabled: page.ai && smartGames.checked
            text: i18n("Also on battery")
        }
        QQC2.TextField {
            id: smartGameNames
            enabled: page.ai && smartGames.checked
            Kirigami.FormData.label: i18n("Also count as game:")
            placeholderText: i18n("e.g. minecraft, factorio")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
        }
        Hint {
            text: i18n("Steam, Lutris, gamescope, Feral GameMode and Windows games through Wine or Proton (Heroic, Bottles) are recognised by themselves. Add other games by (part of) their process name, separated by commas.")
        }
        QQC2.CheckBox {
            id: smartLoad
            enabled: page.ai
            Kirigami.FormData.label: i18n("Heavy work:")
            text: i18n("Performance while the processor is busy (plugged in)")
        }
        Hint {
            text: i18n("For example while compiling, rendering or exporting video; back to normal once it calms down.")
        }
        QQC2.SpinBox {
            id: lowBattery
            enabled: page.ai
            Kirigami.FormData.label: i18n("Low battery:")
            from: 0; to: 50; stepSize: 5
            textFromValue: (v, locale) => v <= 0 ? i18n("Never") : i18n("Power saver at %1%", v)
            valueFromText: (t, locale) => parseInt(t.replace(/\D/g, "")) || 0
        }
        Hint {
            text: i18n("Always wins, also over a game, to make the battery last.")
        }
    }
}
