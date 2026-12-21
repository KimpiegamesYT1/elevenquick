// With the widget on two panels, only one instance shows notification popups
// (and plays their sound). First come, first served; see NotifHost.qml.
pragma Singleton
import QtQuick

QtObject {
    property var owner: null
}
