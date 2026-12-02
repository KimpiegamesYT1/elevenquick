import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "shared"

KCM.SimpleKCM {
    id: page

    property alias cfg_autoCheckUpdates: autoCheck.checked

    readonly property var upd: Updater

    Component.onCompleted: upd.check()

    Kirigami.FormLayout {
        QQC2.Label {
            Kirigami.FormData.label: i18n("Installed version:")
            text: upd.current || "…"
            font.bold: true
        }
        QQC2.Label {
            Kirigami.FormData.label: i18n("Latest version:")
            text: upd.phase === "checking" ? i18n("Checking…") : (upd.latest || "–")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            visible: text.length > 0
            type: upd.phase === "error" ? Kirigami.MessageType.Error
                : upd.phase === "installed" ? Kirigami.MessageType.Positive
                : upd.available ? Kirigami.MessageType.Information
                : Kirigami.MessageType.Positive
            text: upd.phase === "error" ? upd.error
                : upd.phase === "installing" ? i18n("Downloading and installing %1…", upd.latest)
                : upd.phase === "installed" ? i18n("Version %1 is installed, restarting Plasma…", upd.latest)
                : upd.phase === "checking" ? ""
                : upd.available ? i18n("Version %1 is available.", upd.latest)
                : upd.latest ? i18n("You're up to date.") : ""
        }

        RowLayout {
            QQC2.Button {
                icon.name: "view-refresh"
                text: i18n("Check now")
                enabled: upd.phase !== "checking" && upd.phase !== "installing" && upd.phase !== "installed"
                onClicked: upd.check()
            }
            QQC2.Button {
                visible: upd.available && upd.phase !== "installed"
                enabled: upd.phase !== "installing"
                icon.name: "update-none"
                text: i18n("Update to %1 and restart", upd.latest)
                highlighted: true
                onClicked: upd.install()
            }
            QQC2.Button {
                visible: upd.phase === "installed"
                icon.name: "system-reboot"
                text: i18n("Restart Plasma")
                highlighted: true
                onClicked: upd.restartPlasma()
            }
            QQC2.BusyIndicator {
                visible: upd.phase === "checking" || upd.phase === "installing"
                running: visible
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                Layout.preferredWidth: Layout.preferredHeight
            }
        }

        QQC2.Button {
            flat: true
            icon.name: "internet-services"
            text: i18n("Release notes on GitHub")
            onClicked: Qt.openUrlExternally(upd.page)
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: autoCheck
            Kirigami.FormData.label: i18n("Automatic:")
            text: i18n("Check for updates in the background and show them in the popup")
        }
    }
}
