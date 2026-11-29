// System tray host: polls app tray icons through code/tray.py, splits them
// into "shown" (next to the arrow) and "hidden" (inside the arrow box),
// and forwards clicks / menus / scrolling to the apps.
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras

Item {
    id: tray

    property var qs
    readonly property var cfg: Plasmoid.configuration
    readonly property string helper: decodeURIComponent(
        Qt.resolvedUrl("../code/tray.py").toString().replace(/^file:\/\//, ""))

    property var items: ({})
    property var shown: []
    property var hidden: []
    property Item menuAnchor: null
    property var currentMenu: null
    property bool busy: false

    signal closeOverflow()

    readonly property var modes: { try { return JSON.parse(cfg.trayModes || "{}"); } catch (e) { return {}; } }
    readonly property int defMode: cfg.trayDefault
    readonly property bool showPassive: cfg.trayShowPassive
    onModesChanged: recalc()
    onDefModeChanged: recalc()
    onShowPassiveChanged: recalc()

    readonly property int placement: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge: return PlasmaExtras.Menu.RightPosedTopAlignedPopup;
        case PlasmaCore.Types.TopEdge: return PlasmaExtras.Menu.BottomPosedLeftAlignedPopup;
        case PlasmaCore.Types.RightEdge: return PlasmaExtras.Menu.LeftPosedTopAlignedPopup;
        default: return PlasmaExtras.Menu.TopPosedLeftAlignedPopup;
        }
    }

    function py(args, cb) { qs.run("python3 " + qs.q(helper) + " " + args, cb); }

    function poll() {
        if (busy) return;
        busy = true;
        py("list", out => {
            busy = false;
            let a;
            try { a = JSON.parse(out); } catch (e) { return; }
            if (!Array.isArray(a)) return;
            const m = {};
            a.forEach(it => m[it.key] = it);
            items = m;
            recalc();
        });
    }

    Timer {
        interval: 2000
        repeat: true
        running: tray.cfg.trayEnabled && tray.qs !== null
        triggeredOnStart: true
        onTriggered: tray.poll()
    }
    Component.onCompleted: if (qs) py("host")

    function dataOf(k) { return items[k] || {}; }
    function idOf(k) { const d = dataOf(k); return d.id || d.title || k; }
    function modeOf(id) { return modes[id] || ["auto", "shown", "hidden"][defMode] || "auto"; }

    function recalc() {
        const sh = [], hi = [];
        let known = {};
        try { known = JSON.parse(cfg.trayKnown || "{}"); } catch (e) { known = {}; }
        let knownChanged = false;

        const keys = Object.keys(items);
        keys.sort((a, b) => idOf(a).localeCompare(idOf(b)));
        keys.forEach(k => {
            const d = dataOf(k);
            const id = idOf(k);
            if (known[id] === undefined) { known[id] = d.title || id; knownChanged = true; }
            const m = modeOf(id);
            const passive = d.status === "Passive";
            const visible = m === "shown" || (m === "auto" && d.status === "NeedsAttention");
            if (visible) sh.push(k);
            else if (!passive || showPassive || m === "hidden") hi.push(k);
        });

        if (JSON.stringify(sh) !== JSON.stringify(shown)) shown = sh;
        if (JSON.stringify(hi) !== JSON.stringify(hidden)) hidden = hi;
        if (knownChanged) cfg.trayKnown = JSON.stringify(known);
    }

    function setMode(id, mode) {
        const m = Object.assign({}, modes);
        if (!mode || mode === "default") delete m[id]; else m[id] = mode;
        cfg.trayModes = JSON.stringify(m);
    }

    // ------------------------------------------------------------- actions
    function centre(item) { return item.mapToGlobal(item.width / 2, item.height / 2); }
    function target(k) { const d = dataOf(k); return qs.q(d.service) + " " + qs.q(d.path); }
    function xy(item) { const p = centre(item); return Math.round(p.x) + " " + Math.round(p.y); }
    function anchorFor(item) { return (item.inPopup && menuAnchor) ? menuAnchor : item; }

    function activate(k, item) {
        const d = dataOf(k);
        if (d.isMenu && d.menu) { contextMenu(k, item); return; }
        const anchor = anchorFor(item);
        py("activate " + target(k) + " " + xy(item), out => {
            if (out.trim() !== "ok") contextMenu(k, anchor);
        });
    }

    function secondaryActivate(k, item) { py("secondary " + target(k) + " " + xy(item)); }

    function scroll(k, delta, horizontal) {
        py("scroll " + target(k) + " " + Math.round(delta) + " " + (horizontal ? "horizontal" : "vertical"));
    }

    function contextMenu(k, item) {
        const d = dataOf(k);
        const anchor = anchorFor(item);
        if (item.inPopup) closeOverflow();
        if (d.menu) {
            py("menu " + qs.q(d.service) + " " + qs.q(d.menu), out => {
                let t = [];
                try { t = JSON.parse(out); } catch (e) {}
                if (Array.isArray(t) && t.length) showMenu(t, k, anchor);
            });
        } else {
            py("context " + target(k) + " " + xy(anchor));
        }
    }

    Component { id: menuComp; PlasmaExtras.Menu { placement: tray.placement } }
    Component { id: itemComp; PlasmaExtras.MenuItem {} }

    function showMenu(tree, k, anchor) {
        if (currentMenu) { currentMenu.destroy(); currentMenu = null; }
        const m = menuComp.createObject(tray, { visualParent: anchor });
        build(m, tree, k);
        currentMenu = m;
        m.openRelative();
    }

    function build(menu, nodes, k) {
        const d = dataOf(k);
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
            if (n.children && n.children.length) {
                const sub = menuComp.createObject(menu, { visualParent: mi.action });
                build(sub, n.children, k);
            } else {
                const id = n.id, svc = d.service, mp = d.menu;
                mi.clicked.connect(() => tray.py("event " + qs.q(svc) + " " + qs.q(mp) + " " + id));
            }
        });
    }
}
