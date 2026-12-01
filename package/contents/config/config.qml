import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Appearance")
        icon: "preferences-desktop-color"
        source: "configAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Tiles")
        icon: "view-grid"
        source: "configTiles.qml"
    }
    ConfigCategory {
        name: i18n("System Tray")
        icon: "preferences-desktop-notification"
        source: "configTray.qml"
    }
    ConfigCategory {
        name: i18n("Notifications")
        icon: "notifications"
        source: "configNotifications.qml"
    }
    ConfigCategory {
        name: i18n("Shortcuts & Custom")
        icon: "bookmarks"
        source: "configCustom.qml"
    }
    ConfigCategory {
        name: i18n("Updates")
        icon: "update-none"
        source: "configUpdates.qml"
    }
}
