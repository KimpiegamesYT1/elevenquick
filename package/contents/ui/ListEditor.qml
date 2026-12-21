// Small editor for a JSON list of {name, icon, ...fields} entries.
// With appPicker: true, entries are added/changed by choosing an installed app,
// and the raw command stays tucked away behind an "Edit command" toggle.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes

ColumnLayout {
    id: ed

    property string json: "[]"
    property var fields: []          // [{ key, label }]
    property string addText: i18n("Add")
    property bool appPicker: false
    property var items: []
    property int iconTarget: -1
    property int pickTarget: -1      // -1 = add a new entry

    signal edited(string json)

    spacing: Kirigami.Units.smallSpacing

    function load() {
        let a = [];
        try { a = JSON.parse(json || "[]"); } catch (e) { a = []; }
        items = Array.isArray(a) ? a : [];
    }
    function commit() { edited(JSON.stringify(items)); }
    function setField(i, k, v) { items[i][k] = v; commit(); }
    function add() {
        const o = { name: "", icon: "" };
        fields.forEach(f => o[f.key] = "");
        items = items.concat([o]);
        commit();
    }
    function remove(i) { const a = items.slice(); a.splice(i, 1); items = a; commit(); }
    function move(i, d) {
        const j = i + d;
        if (j < 0 || j >= items.length) return;
        const a = items.slice();
        const t = a[i]; a[i] = a[j]; a[j] = t;
        items = a;
        commit();
    }
    function pickApp(target) { pickTarget = target; picker.open(); }

    Component.onCompleted: load()
    // Not for our own edits: reloading would take the cursor out of the field.
    onJsonChanged: if (json !== JSON.stringify(items)) load()

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: {
            if (ed.iconTarget < 0 || !iconName) return;
            const a = ed.items.slice();
            a[ed.iconTarget] = Object.assign({}, a[ed.iconTarget], { icon: iconName });
            ed.items = a;
            ed.commit();
        }
    }

    AppPicker {
        id: picker
        onPicked: app => {
            const e = { name: app.name, icon: app.icon, command: app.exec };
            const a = ed.items.slice();
            if (ed.pickTarget < 0 || ed.pickTarget >= a.length) a.push(e);
            else a[ed.pickTarget] = Object.assign({}, a[ed.pickTarget], e);
            ed.items = a;
            ed.commit();
        }
    }

    Repeater {
        model: ed.items
        delegate: QQC2.Frame {
            id: card
            required property var modelData
            required property int index
            property string iconName: modelData.icon || ""
            property bool showAdvanced: !ed.appPicker || !modelData.command
            Layout.fillWidth: true

            ColumnLayout {
                anchors.fill: parent
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    Layout.fillWidth: true

                    QQC2.Button {
                        icon.name: card.iconName || "unknown"
                        icon.width: Kirigami.Units.iconSizes.smallMedium
                        icon.height: Kirigami.Units.iconSizes.smallMedium
                        display: QQC2.AbstractButton.IconOnly
                        QQC2.ToolTip.text: i18n("Choose icon")
                        QQC2.ToolTip.visible: hovered
                        onClicked: { ed.iconTarget = card.index; iconDialog.open(); }
                    }
                    QQC2.TextField {
                        Layout.fillWidth: true
                        placeholderText: i18n("Name")
                        text: card.modelData.name || ""
                        onTextEdited: ed.setField(card.index, "name", text)
                    }
                    QQC2.TextField {
                        visible: card.showAdvanced
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                        placeholderText: i18n("Icon name")
                        text: card.iconName
                        onTextEdited: { card.iconName = text; ed.setField(card.index, "icon", text); }
                    }
                    QQC2.Button {
                        visible: ed.appPicker
                        icon.name: "view-list-icons"
                        text: i18n("Change app…")
                        onClicked: ed.pickApp(card.index)
                    }
                    QQC2.ToolButton {
                        visible: ed.appPicker
                        icon.name: "document-edit"
                        checkable: true
                        checked: card.showAdvanced
                        onToggled: card.showAdvanced = checked
                        QQC2.ToolTip.text: i18n("Edit command and icon name")
                        QQC2.ToolTip.visible: hovered
                    }
                    QQC2.ToolButton { icon.name: "arrow-up"; enabled: card.index > 0; onClicked: ed.move(card.index, -1) }
                    QQC2.ToolButton { icon.name: "arrow-down"; enabled: card.index < ed.items.length - 1; onClicked: ed.move(card.index, 1) }
                    QQC2.ToolButton { icon.name: "edit-delete"; onClicked: ed.remove(card.index) }
                }

                Repeater {
                    model: card.showAdvanced ? ed.fields : []
                    delegate: QQC2.TextField {
                        required property var modelData
                        Layout.fillWidth: true
                        placeholderText: modelData.label
                        // Not card.modelData: that is a copy from before any typing.
                        text: (ed.items[card.index] || {})[modelData.key] || ""
                        font.family: "monospace"
                        onTextEdited: ed.setField(card.index, modelData.key, text)
                    }
                }
            }
        }
    }

    RowLayout {
        QQC2.Button {
            visible: ed.appPicker
            icon.name: "list-add"
            text: i18n("Add app…")
            highlighted: true
            onClicked: ed.pickApp(-1)
        }
        QQC2.Button {
            icon.name: ed.appPicker ? "utilities-terminal" : "list-add"
            text: ed.appPicker ? i18n("Add custom command") : ed.addText
            onClicked: ed.add()
        }
    }
}
