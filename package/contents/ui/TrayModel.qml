// System tray host. Keeps the list of app tray icons (StatusNotifierItems)
// up to date from the watcher's D-Bus signals, splits them into "shown"
// (in the panel) and "hidden" (inside the arrow box), and forwards clicks,
// menus and scrolling to the apps. Runs in-process: no polling helpers.
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.dbus as DBus
import "lib/util.js" as U
import "backends"

Item {
    id: tray

    property var qs
    readonly property var cfg: Plasmoid.configuration
    readonly property bool active: cfg.trayEnabled
    readonly property string helperPath: U.localPath(Qt.resolvedUrl("../code/tray.py"))

    readonly property string watcherSvc: "org.kde.StatusNotifierWatcher"

    property var byKey: ({})          // key -> TrayItem
    property var shown: []
    property var hidden: []
    property Item menuAnchor: null
    property var currentMenu: null
    // True while an app menu opened from the arrow box is up: the box then
    // stays open instead of hiding when the menu takes focus.
    property bool menuOpen: false
    property bool menuUsed: false

    signal closeOverflow()
    signal refocusOverflow()

    readonly property var modes: U.parseMap(cfg.trayModes)
    readonly property int defMode: cfg.trayDefault
    readonly property bool showPassive: cfg.trayShowPassive
    onModesChanged: recalcLater()
    onDefModeChanged: recalcLater()
    onShowPassiveChanged: recalcLater()

    readonly property int placement: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge: return PlasmaExtras.Menu.RightPosedTopAlignedPopup;
        case PlasmaCore.Types.TopEdge: return PlasmaExtras.Menu.BottomPosedLeftAlignedPopup;
        case PlasmaCore.Types.RightEdge: return PlasmaExtras.Menu.LeftPosedTopAlignedPopup;
        default: return PlasmaExtras.Menu.TopPosedLeftAlignedPopup;
        }
    }

    // -------------------------------------------------------- icon helper
    property var goodNames: ({})
    function goodName(n) { return goodNames[n] === true; }
    function markGood(n) { goodNames[n] = true; }
    function helper(args, cb) { qs.run("python3 -B " + U.q(helperPath) + " " + args, cb); }

    // ------------------------------------------------------- item list
    ListModel { id: entries }

    Instantiator {
        model: tray.active ? entries : null
        delegate: TrayItem { host: tray }
        onObjectAdded: (index, object) => {
            const m = Object.assign({}, tray.byKey);
            m[object.key] = object;
            tray.byKey = m;
        }
        onObjectRemoved: (index, object) => {
            const m = Object.assign({}, tray.byKey);
            delete m[object.key];
            tray.byKey = m;
            if (tray.dragging === object.key) tray.dragging = "";
            tray.recalcLater();
        }
    }

    function sync() {
        if (!active)
            return;
        const r = DBus.SessionBus.asyncCall({
            service: watcherSvc, path: "/StatusNotifierWatcher", iface: "org.freedesktop.DBus.Properties", member: "Get",
            arguments: [new DBus.string(watcherSvc), new DBus.string("RegisteredStatusNotifierItems")]
        });
        r.finished.connect(() => {
            if (r.isError)
                return;
            const want = (r.value || []).map(String).filter(s => s.length > 0);
            for (let i = entries.count - 1; i >= 0; i--) {
                if (want.indexOf(entries.get(i).entry) < 0)
                    entries.remove(i);
            }
            const have = [];
            for (let i = 0; i < entries.count; i++)
                have.push(entries.get(i).entry);
            want.forEach(e => { if (have.indexOf(e) < 0) { have.push(e); entries.append({ entry: e }); } });
        });
    }

    // Plasma's own tray is what normally registers a tray host. If it has been
    // removed, register one so apps keep showing their icons.
    function ensureHost() {
        const r = DBus.SessionBus.asyncCall({
            service: watcherSvc, path: "/StatusNotifierWatcher", iface: "org.freedesktop.DBus.Properties", member: "Get",
            arguments: [new DBus.string(watcherSvc), new DBus.string("IsStatusNotifierHostRegistered")]
        });
        r.finished.connect(() => {
            if (!r.isError && U.unwrap(r.value) === true)
                return;
            DBus.SessionBus.asyncCall({
                service: watcherSvc, path: "/StatusNotifierWatcher", iface: watcherSvc, member: "RegisterStatusNotifierHost",
                arguments: [new DBus.string("org.kde.plasmashell")]
            });
        });
    }

    DBus.SignalWatcher {
        id: watcherSignals
        busType: DBus.BusType.Session
        service: tray.watcherSvc
        path: "/StatusNotifierWatcher"
        iface: tray.watcherSvc
        function dbusStatusNotifierItemRegistered() { syncTimer.restart(); }
        // Gone at once, so an app that restarts quickly gets a fresh icon
        // instead of the one from its previous run.
        function dbusStatusNotifierItemUnregistered(s) {
            const gone = U.str(s);
            for (let i = entries.count - 1; i >= 0; i--) {
                if (entries.get(i).entry === gone)
                    entries.remove(i);
            }
            syncTimer.restart();
        }
    }
    DBus.DBusServiceWatcher {
        busType: DBus.BusType.Session
        watchedService: tray.watcherSvc
        onRegisteredChanged: if (registered && tray.active) { tray.ensureHost(); syncTimer.restart(); }
    }
    Timer { id: syncTimer; interval: 100; onTriggered: tray.sync() }
    // Safety net in case a signal was missed; a single in-process call.
    Timer { interval: 30000; repeat: true; running: tray.active; onTriggered: tray.sync() }

    onActiveChanged: if (active) { ensureHost(); sync(); } else entries.clear()
    Component.onCompleted: {
        watcherSignals.enabled = true;
        if (active) { ensureHost(); sync(); }
    }

    // --------------------------------------------------------- shown/hidden
    function itemChanged() { recalcLater(); }
    function recalcLater() { recalcTimer.restart(); }
    Timer { id: recalcTimer; interval: 30; onTriggered: tray.recalc() }

    function dataOf(k) { return byKey[k] || null; }
    function idOf(k) { const d = dataOf(k); return d ? (d.itemId || d.firstTitle || k) : k; }
    function modeOf(id) { return modes[id] || ["auto", "shown", "hidden"][defMode] || "auto"; }

    function recalc() {
        // Rebuilding mid-drag would destroy the dragged icon, and its "drag
        // finished" would never arrive.
        if (dragging !== "")
            return;
        const sh = [], hi = [];
        const known = U.parseMap(cfg.trayKnown);
        let knownChanged = false;

        const keys = Object.keys(byKey).filter(k => byKey[k].loaded);
        keys.sort((a, b) => idOf(a).localeCompare(idOf(b)));
        keys.forEach(k => {
            const d = byKey[k];
            const id = idOf(k);
            // Ids that are only the bus address change every session: don't store them.
            if (id !== k && (known[id] === undefined || (d.title && known[id] !== d.title && known[id] === id))) {
                known[id] = d.title || id;
                knownChanged = true;
            }
            const m = modeOf(id);
            const passive = d.status === "Passive";
            const visible = m === "shown" || (m === "auto" && d.status === "NeedsAttention");
            if (visible)
                sh.push(k);
            else if (!passive || showPassive || m === "hidden")
                hi.push(k);
        });

        if (JSON.stringify(sh) !== JSON.stringify(shown))
            shown = sh;
        if (JSON.stringify(hi) !== JSON.stringify(hidden))
            hidden = hi;
        if (knownChanged)
            cfg.trayKnown = JSON.stringify(known);
    }

    // Drag and drop between the panel and the arrow box.
    readonly property string dragMime: "application/x-elevenquick-tray"
    property string dragging: ""      // key of the icon being dragged, or ""
    onDraggingChanged: if (dragging === "") recalcLater()
    function pin(k) {
        if (!k)
            return;
        dragging = "";
        setMode(idOf(k), "shown");
        cfg.trayDragTipSeen = true;
    }
    // Back to the default, unless the default is "always show": then hide it.
    function unpin(k) { dragging = ""; if (k) setMode(idOf(k), defMode === 1 ? "hidden" : "default"); }

    function setMode(id, mode) {
        const m = Object.assign({}, modes);
        if (!mode || mode === "default")
            delete m[id];
        else
            m[id] = mode;
        cfg.trayModes = JSON.stringify(m);
    }

    // ------------------------------------------------------------- actions
    function xy(item) {
        const p = item.mapToGlobal(item.width / 2, item.height / 2);
        return [Math.round(p.x), Math.round(p.y)];
    }
    function anchorFor(item) { return (item.inPopup && menuAnchor) ? menuAnchor : item; }

    function activate(k, item) {
        const d = dataOf(k);
        if (!d)
            return;
        if (d.isMenu && d.menu) {
            contextMenu(k, item);
            return;
        }
        const anchor = anchorFor(item);
        const p = xy(item);
        d.activate(p[0], p[1], ok => { if (!ok) contextMenu(k, anchor); });
    }

    function secondaryActivate(k, item) {
        const d = dataOf(k);
        if (d) { const p = xy(item); d.secondaryActivate(p[0], p[1]); }
    }

    function scroll(k, delta, horizontal) {
        const d = dataOf(k);
        if (d)
            d.scroll(Math.round(delta), horizontal ? "horizontal" : "vertical");
    }

    // keepBox: a right-click in the arrow box. With a D-Bus menu we draw it
    // ourselves next to the icon and leave the box open; apps that show their
    // own menu window still close it (that window would hide it anyway).
    function contextMenu(k, item, keepBox) {
        const d = dataOf(k);
        if (!d)
            return;
        const keep = !!keepBox && item.inPopup && !!d.menu;
        const anchor = keep ? item : anchorFor(item);
        if (item.inPopup && !keep)
            closeOverflow();
        if (d.menu) {
            d.loadMenu(tree => {
                // The app (or the box) may be gone by now.
                if (tree.length && dataOf(k) === d && anchor && anchor.visible)
                    showMenu(tree, d, anchor, keep);
            });
        } else {
            const p = xy(anchor);
            d.contextMenu(p[0], p[1]);
        }
    }

    Component { id: menuComp; PlasmaExtras.Menu { placement: tray.placement } }
    Component { id: itemComp; PlasmaExtras.MenuItem {} }

    function showMenu(tree, d, anchor, inBox) {
        if (currentMenu) {
            currentMenu.destroy();
            currentMenu = null;
        }
        menuDone.stop();
        menuOpen = false;
        const m = menuComp.createObject(tray, { visualParent: anchor });
        build(m, tree, d);
        currentMenu = m;
        if (inBox) {
            menuUsed = false;
            menuOpen = true;
            m.statusChanged.connect(() => {
                if (m.status === PlasmaExtras.Menu.Closed && currentMenu === m)
                    menuDone.restart();
            });
        }
        m.openRelative();
    }
    // Once the menu is gone: an entry was picked or the click went elsewhere
    // -> close the box too; dismissed with the mouse over the box -> give the
    // box focus back so clicking outside later still hides it.
    Timer {
        id: menuDone
        interval: 120
        onTriggered: {
            tray.menuOpen = false;
            if (tray.menuUsed) tray.closeOverflow();
            else tray.refocusOverflow();
        }
    }

    function build(menu, nodes, d) {
        nodes.forEach(n => {
            if (n.type === "separator") {
                menu.addMenuItem(itemComp.createObject(menu, { separator: true }));
                return;
            }
            const mi = itemComp.createObject(menu, {
                text: n.label,
                icon: n.icon || "",
                enabled: n.enabled,
                checkable: n.toggle === "checkmark" || n.toggle === "radio",
                checked: n.checked
            });
            menu.addMenuItem(mi);
            if (n.children.length) {
                const sub = menuComp.createObject(menu, { visualParent: mi.action });
                build(sub, n.children, d);
            } else {
                const id = n.id;
                mi.clicked.connect(() => { tray.menuUsed = true; d.menuEvent(id); });
            }
        });
    }
}
