import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.kquickcontrols as KQControls

KCM.SimpleKCM {
    id: page

    property alias cfg_themePreset: themePreset.currentIndex
    property alias cfg_tileColorMode: tileColorMode.currentIndex
    property alias cfg_sliderStyle: sliderStyle.currentIndex
    property alias cfg_tileStyle: tileStyle.currentIndex
    property alias cfg_columns: columns.value
    property alias cfg_tileHeight: tileHeight.value
    property alias cfg_iconSize: iconSize.value
    property alias cfg_cornerRadius: cornerRadius.value
    property alias cfg_spacing: spacing.value
    property alias cfg_popupWidth: popupWidth.value
    property alias cfg_tileOpacity: tileOpacity.value
    property alias cfg_showBorders: showBorders.checked
    property alias cfg_showSubtitles: showSubtitles.checked
    property alias cfg_showLabels: showLabels.checked
    property alias cfg_useCustomAccent: useCustomAccent.checked
    property alias cfg_accentColor: accentColor.color
    property alias cfg_showBrightness: showBrightness.checked
    property alias cfg_showVolume: showVolume.checked
    property alias cfg_showPercent: showPercent.checked
    property alias cfg_sliderThickness: sliderThickness.value
    property alias cfg_showFooter: showFooter.checked
    property alias cfg_showBattery: showBattery.checked
    property alias cfg_compactShowNetwork: compactShowNetwork.checked
    property alias cfg_compactShowVolume: compactShowVolume.checked
    property alias cfg_compactShowBattery: compactShowBattery.checked
    property alias cfg_compactIcon: compactIcon.text
    property alias cfg_closeOnLaunch: closeOnLaunch.checked

    // Each preset sets the controls below; tweak anything afterwards.
    readonly property var presets: [
        { name: i18n("Modern"),     tileStyle: 0, colors: 0, slider: 0, columns: 2, height: 58, icon: 20, radius: 14, spacing: 8,  tint: 8,  borders: true,  thick: 6 },
        { name: i18n("Breeze"),     tileStyle: 0, colors: 1, slider: 1, columns: 2, height: 50, icon: 22, radius: 5,  spacing: 6,  tint: 8,  borders: true,  thick: 6 },
        { name: i18n("Windows 11"), tileStyle: 1, colors: 0, slider: 0, columns: 3, height: 50, icon: 18, radius: 6,  spacing: 10, tint: 10, borders: true,  thick: 4 },
        { name: i18n("Minimal"),    tileStyle: 0, colors: 0, slider: 0, columns: 2, height: 52, icon: 20, radius: 26, spacing: 8,  tint: 6,  borders: false, thick: 4 }
    ]
    function applyPreset(i) {
        const p = presets[i];
        if (!p) return;
        tileStyle.currentIndex = p.tileStyle;
        tileColorMode.currentIndex = p.colors;
        sliderStyle.currentIndex = p.slider;
        columns.value = p.columns;
        tileHeight.value = p.height;
        iconSize.value = p.icon;
        cornerRadius.value = p.radius;
        spacing.value = p.spacing;
        tileOpacity.value = p.tint;
        showBorders.checked = p.borders;
        sliderThickness.value = p.thick;
        if (p.colors === 1) useCustomAccent.checked = false;   // Breeze follows the system accent
    }

    Kirigami.FormLayout {
        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Theme") }

        QQC2.ComboBox {
            id: themePreset
            Kirigami.FormData.label: i18n("Preset:")
            model: page.presets.map(p => p.name)
            onActivated: index => page.applyPreset(index)
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            text: i18n("Picking a preset fills in the settings below. Breeze matches Plasma's default look: button-coloured tiles, a highlight border on hover and Breeze-style sliders. You can still change anything afterwards.")
        }
        QQC2.ComboBox {
            id: tileColorMode
            Kirigami.FormData.label: i18n("Tile colours:")
            model: [i18n("Tinted, solid accent when on"), i18n("Breeze buttons, highlight when on")]
        }
        QQC2.ComboBox {
            id: sliderStyle
            Kirigami.FormData.label: i18n("Slider knob:")
            model: [i18n("Accent dot"), i18n("Breeze")]
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Tiles") }

        QQC2.ComboBox {
            id: tileStyle
            Kirigami.FormData.label: i18n("Style:")
            model: [i18n("Pill: icon, name and status"), i18n("Windows 11: icon button, label below")]
        }
        QQC2.SpinBox { id: columns; Kirigami.FormData.label: i18n("Columns:"); from: 1; to: 6 }
        QQC2.SpinBox { id: tileHeight; Kirigami.FormData.label: i18n("Tile height (px):"); from: 36; to: 120 }
        QQC2.SpinBox { id: iconSize; Kirigami.FormData.label: i18n("Icon size (px):"); from: 12; to: 48 }
        RowLayout {
            Kirigami.FormData.label: i18n("Corner roundness:")
            QQC2.Slider { id: cornerRadius; from: 0; to: 30; stepSize: 1; Layout.preferredWidth: Kirigami.Units.gridUnit * 10 }
            QQC2.Label { text: cornerRadius.value + " px" }
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Tile background:")
            enabled: tileColorMode.currentIndex === 0
            QQC2.Slider { id: tileOpacity; from: 0; to: 30; stepSize: 1; Layout.preferredWidth: Kirigami.Units.gridUnit * 10 }
            QQC2.Label { text: tileOpacity.value + " %" }
        }
        QQC2.SpinBox { id: spacing; Kirigami.FormData.label: i18n("Spacing (px):"); from: 0; to: 24 }
        QQC2.CheckBox { id: showBorders; text: i18n("Subtle borders") }
        QQC2.CheckBox { id: showSubtitles; text: i18n("Show status line (pill style)") }
        QQC2.CheckBox { id: showLabels; text: i18n("Show labels (Windows 11 style)") }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Colour") }

        QQC2.CheckBox { id: useCustomAccent; Kirigami.FormData.label: i18n("Accent:"); text: i18n("Use a custom accent colour") }
        KQControls.ColorButton {
            id: accentColor
            Kirigami.FormData.label: i18n("Accent colour:")
            enabled: useCustomAccent.checked
            showAlphaChannel: false
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Popup") }

        QQC2.SpinBox { id: popupWidth; Kirigami.FormData.label: i18n("Width (px):"); from: 260; to: 700; stepSize: 10 }
        QQC2.CheckBox { id: showBrightness; Kirigami.FormData.label: i18n("Sliders:"); text: i18n("Brightness (when the screen supports it)") }
        QQC2.CheckBox { id: showVolume; text: i18n("Volume") }
        QQC2.CheckBox { id: showPercent; text: i18n("Show percentage") }
        QQC2.SpinBox { id: sliderThickness; Kirigami.FormData.label: i18n("Slider thickness (px):"); from: 2; to: 16 }
        QQC2.CheckBox { id: showFooter; Kirigami.FormData.label: i18n("Footer:"); text: i18n("Show footer with power and settings buttons") }
        QQC2.CheckBox { id: showBattery; text: i18n("Show battery in footer (laptops)") }
        QQC2.CheckBox { id: closeOnLaunch; text: i18n("Close popup after launching something") }

        Kirigami.Separator { Kirigami.FormData.isSection: true; Kirigami.FormData.label: i18n("Panel button") }

        QQC2.CheckBox { id: compactShowNetwork; Kirigami.FormData.label: i18n("Show icons:"); text: i18n("Network") }
        QQC2.CheckBox { id: compactShowVolume; text: i18n("Volume (scroll to change, middle-click to mute)") }
        QQC2.CheckBox { id: compactShowBattery; text: i18n("Battery") }
        QQC2.TextField {
            id: compactIcon
            Kirigami.FormData.label: i18n("Fallback icon:")
            placeholderText: "preferences-system"
        }
    }
}
