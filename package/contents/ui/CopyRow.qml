// "label   value  [copy]" line, used for the addresses of the connected network.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

RowLayout {
    id: cr

    property string label
    property string value             // "" = not known (yet)
    property string placeholder: "…"
    property bool copied: false

    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    PC3.Label {
        text: cr.label
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        Layout.preferredWidth: Kirigami.Units.gridUnit * 3
    }
    PC3.Label {
        Layout.fillWidth: true
        text: cr.value || cr.placeholder
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font: Kirigami.Theme.smallFont
    }
    PC3.ToolButton {
        enabled: cr.value !== ""
        icon.name: cr.copied ? "dialog-ok-apply" : "edit-copy"
        icon.width: Kirigami.Units.iconSizes.small
        icon.height: Kirigami.Units.iconSizes.small
        implicitHeight: Kirigami.Units.gridUnit * 1.4
        implicitWidth: implicitHeight
        display: PC3.AbstractButton.IconOnly
        text: i18n("Copy %1", cr.label)
        PC3.ToolTip.text: cr.copied ? i18n("Copied") : text
        PC3.ToolTip.visible: hovered
        onClicked: {
            clip.text = cr.value;
            clip.selectAll();
            clip.copy();
            cr.copied = true;
            copiedTimer.restart();
        }
    }
    // QML has no clipboard object; a hidden TextEdit can copy for us.
    TextEdit { id: clip; visible: false }
    Timer { id: copiedTimer; interval: 1500; onTriggered: cr.copied = false }
}
