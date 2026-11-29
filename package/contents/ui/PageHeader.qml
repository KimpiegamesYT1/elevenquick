import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

RowLayout {
    id: hdr

    property string title
    property bool busy: false
    property bool showSwitch: true
    property bool checked: false

    signal back()
    signal toggled()

    spacing: Kirigami.Units.smallSpacing

    IconButton {
        iconName: "go-previous"
        tip: i18n("Back")
        onClicked: hdr.back()
    }
    PC3.Label {
        text: hdr.title
        font.weight: Font.DemiBold
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
    }
    PC3.BusyIndicator {
        visible: hdr.busy
        running: visible
        Layout.preferredWidth: Kirigami.Units.iconSizes.small
        Layout.preferredHeight: Kirigami.Units.iconSizes.small
    }
    Item { Layout.fillWidth: true }
    PC3.Switch {
        id: sw
        visible: hdr.showSwitch
        checked: hdr.checked
        onToggled: { hdr.toggled(); sw.checked = Qt.binding(() => hdr.checked); }
    }
}
