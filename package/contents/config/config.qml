import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Appearance")
        icon: Qt.resolvedUrl("../icons/config-appearance.svg")
        source: "configAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Tiles")
        icon: Qt.resolvedUrl("../icons/config-tiles.svg")
        source: "configTiles.qml"
    }
    ConfigCategory {
        name: i18n("System Tray")
        icon: Qt.resolvedUrl("../icons/config-tray.svg")
        source: "configTray.qml"
    }
    ConfigCategory {
        name: i18n("Notifications")
        icon: Qt.resolvedUrl("../icons/config-notifications.svg")
        source: "configNotifications.qml"
    }
    ConfigCategory {
        name: i18n("Power")
        icon: Qt.resolvedUrl("../icons/config-power.svg")
        source: "configPower.qml"
    }
    ConfigCategory {
        name: i18n("Shortcuts & Custom")
        icon: Qt.resolvedUrl("../icons/config-shortcuts.svg")
        source: "configCustom.qml"
    }
    ConfigCategory {
        name: i18n("Updates")
        icon: Qt.resolvedUrl("../icons/config-updates.svg")
        source: "configUpdates.qml"
    }
}
