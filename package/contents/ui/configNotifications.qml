import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_notifPopups: notifPopups.currentIndex
    property alias cfg_notifTimeoutMode: notifTimeoutMode.currentIndex
    property alias cfg_notifTimeoutSecs: notifTimeoutSecs.value
    property alias cfg_notifPreviews: notifPreviews.checked
    property alias cfg_notifCodes: notifCodes.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: notifPopups
            Kirigami.FormData.label: i18n("Popups:")
            model: [i18n("Automatic"), i18n("Always show them from ElevenQuick"), i18n("Leave them to Plasma")]
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Automatic: ElevenQuick shows notifications unless Plasma's own Notifications widget (or the standard System Tray) is in a panel, so you never get them twice. Position and Do not disturb follow System Settings › Notifications.")
        }
        QQC2.CheckBox {
            id: notifPreviews
            enabled: notifPopups.currentIndex !== 2
            Kirigami.FormData.label: i18n("Links:")
            text: i18n("Show GIFs and pictures from links")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Works for links to Discord, Tenor, Giphy, Imgur and direct Klipy files. Loading a preview contacts that site.")
        }
        // Also used by the history page, so not tied to who shows the popups.
        QQC2.CheckBox {
            id: notifCodes
            Kirigami.FormData.label: i18n("Two-step codes:")
            text: i18n("Show verification codes large, with a copy button")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Recognises Dutch and English messages with a login or verification code. With dynamic closing, such a popup stays at least 10 seconds.")
        }
        QQC2.ComboBox {
            id: notifTimeoutMode
            enabled: notifPopups.currentIndex !== 2
            Kirigami.FormData.label: i18n("Close popups:")
            model: [i18n("As set in System Settings"), i18n("After a fixed time"), i18n("Dynamic (by amount of text)")]
        }
        QQC2.SpinBox {
            id: notifTimeoutSecs
            visible: notifTimeoutMode.currentIndex === 1
            enabled: notifTimeoutMode.enabled
            Kirigami.FormData.label: i18n("Close after:")
            from: 1; to: 120
            textFromValue: (v, locale) => i18np("%1 second", "%1 seconds", v)
            valueFromText: (t, locale) => parseInt(t) || 5
        }
        QQC2.Label {
            visible: notifTimeoutMode.currentIndex === 2
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Short messages go after about 3.5 seconds, longer ones stay up as long as it takes to read them, with extra time for several popups at once. Popups stay while the mouse is over them; critical ones stay until closed.")
        }
    }
}
