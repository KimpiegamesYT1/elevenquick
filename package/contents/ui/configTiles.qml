import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "backends"
import "lib/util.js" as U

KCM.SimpleKCM {
    id: page

    property string cfg_tileOrder
    property alias cfg_hideUnavailable: hideUnavailable.checked
    property string cfg_darkScheme
    property string cfg_lightScheme
    // Not edited here: only used to draw the tiles the way the popup does.
    property int cfg_columns
    property int cfg_tileStyle
    property int cfg_tileHeight
    property int cfg_iconSize
    property int cfg_cornerRadius
    property int cfg_spacing
    property int cfg_popupWidth
    property bool cfg_showLabels
    property string cfg_customTiles

    readonly property bool pill: cfg_tileStyle === 0
    readonly property int popupColumns: Math.max(1, cfg_columns)
    readonly property int cellHeight: cfg_tileHeight + (!pill && cfg_showLabels ? Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing : 0)
    property bool wiredOrNoWifi: true
    // As in main.qml: with only Wi-Fi the Network tile is left out and Wi-Fi is wider.
    function merged(keys) { return !wiredOrNoWifi && keys.indexOf("network") >= 0 && keys.indexOf("wifi") >= 0; }

    property var schemes: []
    readonly property bool darkTileOn: String(cfg_tileOrder).split(",").indexOf("darkmode") >= 0
    // The saved name stays listed even if that scheme isn't (or isn't yet) found.
    function schemeModel(current) {
        return schemes.indexOf(current) < 0 ? [current].concat(schemes) : schemes;
    }
    Exec { id: exec }

    readonly property var allTiles: [
        { key: "network",    name: i18n("Network"),          icon: "network-wired-activated", hint: i18n("Shows the connection name and opens network settings") },
        { key: "wifi",       name: i18n("Wi-Fi"),            icon: "network-wireless" },
        { key: "bluetooth",  name: i18n("Bluetooth"),        icon: "network-bluetooth" },
        { key: "airplane",   name: i18n("Airplane mode"),    icon: "network-flightmode-on" },
        { key: "saver",      name: i18n("Power & battery"),  icon: "battery-profile-balanced" },
        { key: "nightlight", name: i18n("Night light"),      icon: "redshift-status-on" },
        { key: "darkmode",   name: i18n("Dark mode"),        icon: "weather-clear-night" },
        { key: "dnd",        name: i18n("Do not disturb"),   icon: "notifications-disabled" },
        { key: "mic",        name: i18n("Microphone"),       icon: "audio-input-microphone" },
        { key: "screenshot", name: i18n("Screenshot"),       icon: "spectacle" },
        { key: "settings",   name: i18n("System Settings"),  icon: "systemsettings" },
        { key: "lock",       name: i18n("Lock screen"),      icon: "system-lock-screen" }
    ]

    // The shown tiles, in popup order; the rest are listed in hiddenTiles.
    ListModel { id: tiles }
    property var hiddenTiles: []

    function find(k) { return allTiles.find(t => t.key === k); }
    function keys() {
        const a = [];
        for (let i = 0; i < tiles.count; i++) a.push(tiles.get(i).key);
        return a;
    }
    // Cell of every shown tile, filled left to right like the popup's GridLayout.
    property var cells: []
    property int rows: 0
    readonly property var customNames: U.parseList(cfg_customTiles)
    function updateLayout() {
        const on = keys(), merge = merged(on), out = [];
        let col = 0, row = 0;
        const place = span => {
            if (col + span > popupColumns) { col = 0; row++; }
            const c = { col: col, row: row, span: span, hidden: false };
            col += span;
            return c;
        };
        on.forEach(k => out.push(merge && k === "network" ? { col: 0, row: 0, span: 1, hidden: true }
                                 : place(merge && k === "wifi" ? Math.min(2, popupColumns) : 1)));
        customNames.forEach(() => out.push(place(1)));
        cells = out;
        rows = out.length ? row + (col > 0 ? 1 : 0) : 0;
        hiddenTiles = allTiles.filter(t => on.indexOf(t.key) < 0);
    }
    onPopupColumnsChanged: updateLayout()
    onWiredOrNoWifiChanged: updateLayout()
    onCustomNamesChanged: updateLayout()
    function load() {
        tiles.clear();
        String(cfg_tileOrder).split(",").map(s => s.trim()).forEach(k => { if (find(k)) tiles.append({ key: k }); });
        updateLayout();
    }
    function save() {
        cfg_tileOrder = keys().join(",");
        updateLayout();
    }
    function move(from, to) {
        if (to < 0 || to >= tiles.count || to === from) return;
        tiles.move(from, to, 1);
        save();
    }
    function add(k) { tiles.append({ key: k }); save(); }
    function remove(i) { tiles.remove(i); save(); }

    Component.onCompleted: {
        load();
        exec.run("nmcli -t -f TYPE,STATE device",
                 out => wiredOrNoWifi = !/^wifi:/m.test(out) || /^ethernet:connected/m.test(out));
        exec.run("plasma-apply-colorscheme --list-schemes",
                 out => schemes = (out.match(/^\s*\*\s+\S+/gm) || []).map(l => l.replace(/^\s*\*\s+/, "")));
    }
    // Reload when the value changes from outside, such as the Defaults button.
    onCfg_tileOrderChanged: if (cfg_tileOrder !== keys().join(",")) load()

    // One tile, drawn like the popup's (see Tile.qml).
    component TileCard: Item {
        id: card
        property string iconName
        property string label
        property bool added: true
        property bool hot: false
        default property alias extra: face.data
        activeFocusOnTab: true
        Accessible.name: label
        opacity: added ? 1 : 0.55

        Rectangle {
            id: face
            width: parent.width
            height: page.cfg_tileHeight
            radius: Math.min(page.cfg_cornerRadius, height / 2)
            color: Qt.alpha(card.hot ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor, card.hot ? 0.2 : 0.08)
            border.width: 1
            border.color: card.activeFocus ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.15)

            RowLayout {
                visible: page.pill
                anchors.fill: parent
                anchors.leftMargin: Math.max(12, face.radius * 0.85)
                anchors.rightMargin: Kirigami.Units.gridUnit * 2
                spacing: Kirigami.Units.smallSpacing * 2.5
                Kirigami.Icon {
                    source: card.iconName
                    Layout.preferredWidth: page.cfg_iconSize
                    Layout.preferredHeight: page.cfg_iconSize
                    isMask: true
                    color: Kirigami.Theme.textColor
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: card.label
                    textFormat: Text.PlainText
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }
            Kirigami.Icon {
                visible: !page.pill
                anchors.centerIn: parent
                width: page.cfg_iconSize
                height: width
                source: card.iconName
                isMask: true
                color: Kirigami.Theme.textColor
            }
        }
        QQC2.Label {
            visible: !page.pill && page.cfg_showLabels
            anchors { top: face.bottom; topMargin: Kirigami.Units.smallSpacing }
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: card.label
            textFormat: Text.PlainText
            font: Kirigami.Theme.smallFont
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: i18n("This is the order and layout of the popup. Drag tiles to move them. Right-click a tile in the popup, or click its arrow, to open its settings page.")
        }

        // As wide as the popup, if the window allows. Positioned by hand, so
        // cards keep their identity while being dragged around.
        Item {
            id: grid
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: page.cfg_popupWidth - Kirigami.Units.smallSpacing * 4
            readonly property int gap: page.cfg_spacing
            readonly property real cellWidth: (width - gap * (page.popupColumns - 1)) / page.popupColumns
            implicitHeight: Math.max(1, page.rows) * (page.cellHeight + gap) - gap

            function cellX(c) { return c ? c.col * (cellWidth + gap) : 0; }
            function cellY(c) { return c ? c.row * (page.cellHeight + gap) : 0; }
            function cellW(c) { return c ? c.span * cellWidth + (c.span - 1) * gap : cellWidth; }
            // Index of the shown tile under a point, or -1.
            function indexAt(x, y) {
                for (let i = 0; i < tiles.count; i++) {
                    const c = page.cells[i];
                    if (c && !c.hidden && x >= cellX(c) && x < cellX(c) + cellW(c)
                            && y >= cellY(c) && y < cellY(c) + page.cellHeight)
                        return i;
                }
                return -1;
            }

            QQC2.Label {
                anchors.centerIn: parent
                visible: page.rows === 0
                opacity: 0.6
                text: i18n("No tiles. Click one below to add it.")
            }

            Repeater {
                model: tiles
                delegate: TileCard {
                    id: shownCard
                    required property int index
                    required property string key
                    readonly property var tile: page.find(key)
                    readonly property var cell: page.cells[index]
                    // The tile last swapped with: ignored until the pointer leaves it.
                    property string passed
                    iconName: tile.icon
                    label: tile.name
                    hot: drag.containsMouse || drag.pressed
                    visible: !!cell && !cell.hidden
                    x: grid.cellX(cell)
                    y: grid.cellY(cell)
                    width: grid.cellW(cell)
                    height: page.cellHeight
                    Behavior on x { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    Behavior on y { NumberAnimation { duration: Kirigami.Units.shortDuration } }

                    Keys.onLeftPressed: page.move(index, index - 1)
                    Keys.onRightPressed: page.move(index, index + 1)
                    Keys.onUpPressed: page.move(index, Math.max(0, index - page.popupColumns))
                    Keys.onDownPressed: page.move(index, Math.min(tiles.count - 1, index + page.popupColumns))
                    Keys.onDeletePressed: page.remove(index)

                    MouseArea {
                        id: drag
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: { shownCard.passed = ""; shownCard.forceActiveFocus(); }
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const p = mapToItem(grid, mouse.x, mouse.y);
                            const to = grid.indexAt(p.x, p.y);
                            const other = to < 0 || to === shownCard.index ? "" : tiles.get(to).key;
                            if (other !== "" && other !== shownCard.passed)
                                page.move(shownCard.index, to);
                            if (other !== "" || to < 0) shownCard.passed = other;
                        }
                    }
                    QQC2.ToolButton {
                        anchors { right: parent.right; rightMargin: page.pill ? Kirigami.Units.smallSpacing : 0; top: parent.top }
                        anchors.topMargin: page.pill ? (page.cfg_tileHeight - height) / 2 : 0
                        visible: drag.containsMouse || hovered || shownCard.activeFocus
                        icon.name: "list-remove"
                        display: QQC2.AbstractButton.IconOnly
                        text: i18n("Remove %1", shownCard.label)
                        onClicked: page.remove(shownCard.index)
                    }
                    QQC2.ToolTip.visible: drag.containsMouse && !drag.pressed && !!tile.hint
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    QQC2.ToolTip.text: tile.hint || ""
                }
            }

            // Custom tiles always come last; they are edited on their own page.
            Repeater {
                model: page.customNames
                delegate: TileCard {
                    required property var modelData
                    required property int index
                    readonly property var cell: page.cells[tiles.count + index]
                    iconName: modelData.icon || "run-build"
                    label: modelData.name || i18n("Custom")
                    activeFocusOnTab: false
                    x: grid.cellX(cell)
                    y: grid.cellY(cell)
                    width: grid.cellW(cell)
                    height: page.cellHeight
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: page.merged(page.cfg_tileOrder.split(","))
            wrapMode: Text.WordWrap
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            text: i18n("The Network tile only appears on a wired connection; until then Wi-Fi takes its place.")
        }

        Kirigami.Heading { level: 4; text: i18n("Available"); visible: page.hiddenTiles.length > 0 }

        Flow {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: grid.Layout.maximumWidth
            spacing: grid.gap
            visible: page.hiddenTiles.length > 0
            Repeater {
                model: page.hiddenTiles
                delegate: TileCard {
                    id: hiddenCard
                    required property var modelData
                    iconName: modelData.icon
                    label: modelData.name
                    added: false
                    hot: addMa.containsMouse
                    width: grid.cellWidth
                    height: page.cellHeight
                    Keys.onReturnPressed: page.add(modelData.key)
                    Keys.onSpacePressed: page.add(modelData.key)

                    MouseArea {
                        id: addMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.add(hiddenCard.modelData.key)
                    }
                    QQC2.ToolTip.visible: addMa.containsMouse
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    QQC2.ToolTip.text: modelData.hint || i18n("Click to add")
                }
            }
        }

        Kirigami.FormLayout {
            Layout.fillWidth: true
            QQC2.CheckBox {
                id: hideUnavailable
                Kirigami.FormData.label: i18n("Unavailable tiles:")
                text: i18n("Hide (e.g. Wi-Fi on a desktop with no wireless card)")
            }
            QQC2.ComboBox {
                visible: page.darkTileOn
                Kirigami.FormData.label: i18n("Dark colour scheme:")
                model: page.schemeModel(page.cfg_darkScheme)
                currentIndex: model.indexOf(page.cfg_darkScheme)
                onActivated: page.cfg_darkScheme = currentText
            }
            QQC2.ComboBox {
                visible: page.darkTileOn
                Kirigami.FormData.label: i18n("Light colour scheme:")
                model: page.schemeModel(page.cfg_lightScheme)
                currentIndex: model.indexOf(page.cfg_lightScheme)
                onActivated: page.cfg_lightScheme = currentText
            }
        }
    }
}
