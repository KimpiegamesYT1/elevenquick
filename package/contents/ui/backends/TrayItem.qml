// One app tray icon (StatusNotifierItem). Reads its properties over D-Bus
// in-process and listens for the item's own change signals, so nothing polls.
// Icon pixmaps (rare) are turned into PNG files by code/tray.py.
// Apps that publish no D-Bus introspection (Electron) cannot be called
// in-process; such an item switches to the busctl helper for everything.
import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "../lib/util.js" as U

Item {
    id: it

    required property string entry       // "service/path" from the watcher
    property var host                     // TrayModel

    readonly property string sni: "org.kde.StatusNotifierItem"
    readonly property string service: { const i = entry.indexOf("/"); return i > 0 ? entry.slice(0, i) : entry; }
    readonly property string path: { const i = entry.indexOf("/"); return i > 0 ? entry.slice(i) : "/StatusNotifierItem"; }
    readonly property string key: entry

    property string itemId: ""
    property string title: ""
    property string status: "Active"
    property string category: ""
    property string menu: ""
    property bool isMenu: false
    property bool loaded: false

    property string iconName: ""
    property string attentionName: ""
    property string themePath: ""
    property string icon: ""              // what to show: icon name or file:// URL
    property string attention: ""

    property bool viaHelper: false

    property string tip: ""
    property string sub: ""
    property bool tipStale: true

    // cb(outArgs, ok). `sig`/`plain` describe the same arguments for busctl.
    function invoke(objPath, iface, member, args, sig, plain, cb) {
        if (viaHelper) {
            const extra = sig ? " " + U.q(sig) + " " + plain.map(a => U.q(String(a))).join(" ") : "";
            host.helper("call " + [service, objPath, iface, member].map(U.q).join(" ") + extra, out => {
                const r = U.parseJson(out, {});
                if (cb) cb(r.ok ? (r.data || []) : undefined, r.ok === true);
            });
            return;
        }
        const r = DBus.SessionBus.asyncCall({ service: service, path: objPath, iface: iface, member: member, arguments: args });
        if (cb)
            r.finished.connect(() => cb(r.isError ? undefined : r.values, !r.isError));
    }
    function call(member, args, sig, plain, cb) { invoke(path, sni, member, args, sig, plain, cb); }
    function get(prop, cb) {
        if (viaHelper) {
            host.helper("prop " + U.q(service) + " " + U.q(path) + " " + U.q(prop), out => cb(U.parseJson(out, {}).v));
            return;
        }
        invoke(path, "org.freedesktop.DBus.Properties", "Get", [new DBus.string(sni), new DBus.string(prop)], "", [],
               vals => cb(vals ? vals[0] : undefined));
    }

    // Fetch the cheap properties one by one: GetAll would also drag in the
    // icon pixmaps, which can be megabytes for some apps.
    function loadAll() {
        // The first call tells whether this app can be talked to in-process.
        const r = DBus.SessionBus.asyncCall({ service: service, path: path, iface: "org.freedesktop.DBus.Properties", member: "Get",
                                              arguments: [new DBus.string(sni), new DBus.string("Id")] });
        r.finished.connect(() => {
            if (r.isError) {
                // An app may register a moment before it exports its object:
                // try once more before switching to the (slower) helper for good.
                if (loadTries++ < 1) { retryLoad.start(); return; }
                viaHelper = true; loadViaHelper(); return;
            }
            itemId = U.str(r.value);
            loadRest();
        });
    }
    property int loadTries: 0
    Timer { id: retryLoad; interval: 1500; onTriggered: it.loadAll() }
    function loadViaHelper() {
        host.helper("meta " + U.q(service) + " " + U.q(path), out => {
            const m = U.parseJson(out, {});
            itemId = U.str(m.Id);
            title = U.str(m.Title);
            status = U.str(m.Status) || "Active";
            category = U.str(m.Category);
            isMenu = m.ItemIsMenu === true;
            const mp = U.str(m.Menu);
            menu = (mp === "/" ? "" : mp);
            loaded = true;
            host.itemChanged();
            runHelper();
            if (status === "NeedsAttention") resolveAttention();
        });
    }
    function loadRest() {
        let left = 5;
        const done = () => { if (--left === 0) { it.loaded = true; it.host.itemChanged(); } };
        get("Title", v => { title = U.str(v); done(); });
        get("Status", v => { status = U.str(v) || "Active"; done(); });
        get("Category", v => { category = U.str(v); done(); });
        get("ItemIsMenu", v => { isMenu = U.unwrap(v) === true; done(); });
        get("Menu", v => { const m = U.str(v); menu = (m === "/" ? "" : m); done(); });
        loadIcon();
    }

    // Apps without an Id are known by their first title, so a title that keeps
    // changing (media player, unread count) doesn't lose the saved mode.
    property string firstTitle: ""
    onTitleChanged: if (!firstTitle && title) firstTitle = title

    property bool iconBusy: false
    property int sameIcon: 0              // helper runs in a row that changed nothing
    property bool iconAgain: false
    function loadIcon() {
        if (viaHelper) {
            runHelper();
            if (status === "NeedsAttention" && !attention) resolveAttention();
            return;
        }
        let left = 3;
        const done = () => { if (--left === 0) resolveIcon(); };
        get("IconName", v => { const n = U.str(v); if (n !== iconName) sameIcon = 0; iconName = n; done(); });
        get("AttentionIconName", v => { attentionName = U.str(v); done(); });
        get("IconThemePath", v => { themePath = U.str(v); done(); });
    }

    // A plain icon name the theme knows needs no helper process at all.
    function resolveIcon() {
        if (iconName && !themePath && host.goodName(iconName)) {
            icon = iconName;
            usedHelper = false;
        } else {
            if (!icon)
                icon = iconName || "application-x-executable";
            runHelper();
        }
        if (status === "NeedsAttention" && !attention)
            resolveAttention();
    }

    function runHelper() {
        if (iconBusy) { iconAgain = true; return; }
        iconBusy = true;
        host.helper("icon " + U.q(service) + " " + U.q(path), out => {
            iconBusy = false;
            const r = U.parseJson(out, {});
            // Nothing found counts as unchanged too, so it backs off as well.
            sameIcon = (!r.icon || r.icon === icon) ? sameIcon + 1 : 0;
            if (r.icon) {
                icon = r.icon;
                if (iconName && r.icon === iconName)
                    host.markGood(iconName);
            }
            usedHelper = true;
            // A change that arrived meanwhile: fetch again, with the same backoff.
            if (iconAgain) { iconAgain = false; iconSoon(); }
        });
    }
    property bool usedHelper: false      // icon comes from a pixmap/theme path, not a plain name

    // Many apps have no attention icon at all: ask the helper once, not again on
    // every icon refresh.
    property bool attentionAsked: false
    function resolveAttention() {
        if (attentionName && !themePath && host.goodName(attentionName)) {
            attention = attentionName;
            return;
        }
        if (attentionAsked)
            return;
        attentionAsked = true;
        host.helper("attention " + U.q(service) + " " + U.q(path), out => {
            attention = U.parseJson(out, {}).icon || "";
        });
    }

    // Tooltips can carry pixmaps too, so they are only read on hover.
    function loadTip() {
        if (!tipStale)
            return;
        tipStale = false;
        get("ToolTip", v => {
            const t = U.isList(v) ? v : [];
            tip = U.str(t[2]);
            sub = U.str(t[3]).replace(/<[^>]+>/g, "");
        });
    }

    onStatusChanged: {
        if (status !== "NeedsAttention")
            attentionAsked = false;
        else if (!attention)
            resolveAttention();
        if (loaded)
            host.itemChanged();
    }

    DBus.SignalWatcher {
        id: watcher
        busType: DBus.BusType.Session
        service: it.service
        path: it.path
        iface: it.sni

        function dbusNewIcon() { it.iconSoon(); }
        function dbusNewAttentionIcon() { it.attention = ""; it.attentionAsked = false; it.iconSoon(); }
        function dbusNewOverlayIcon() {}
        function dbusNewIconThemePath() { it.iconSoon(); }
        function dbusNewStatus(s) { it.status = U.str(s) || "Active"; }
        function dbusNewTitle() { it.get("Title", v => { it.title = U.str(v); }); it.tipStale = true; }
        function dbusNewToolTip() { it.tipStale = true; }
        function dbusNewMenu() { it.get("Menu", v => { const m = U.str(v); it.menu = (m === "/" ? "" : m); }); }
    }
    // Some apps send several NewIcon signals in a row; fetch once. Apps that
    // keep announcing the same icon (every few seconds) are checked less and
    // less often, up to every 15 s; a real change makes it quick again.
    function iconSoon() { if (!iconTimer.running) iconTimer.start(); }
    Timer {
        id: iconTimer
        // Every refresh of a pixmap icon spawns a helper: wait longer for those.
        interval: Math.min((it.usedHelper ? 1000 : 150) * Math.pow(2, it.sameIcon), 15000)
        onTriggered: it.loadIcon()
    }

    Component.onCompleted: {
        watcher.enabled = true;
        loadAll();
    }

    // ------------------------------------------------------------ actions
    function activate(x, y, cb) {
        call("Activate", [new DBus.int32(x), new DBus.int32(y)], "ii", [x, y], (v, ok) => cb(ok));
    }
    function secondaryActivate(x, y) {
        call("SecondaryActivate", [new DBus.int32(x), new DBus.int32(y)], "ii", [x, y]);
    }
    function contextMenu(x, y) {
        call("ContextMenu", [new DBus.int32(x), new DBus.int32(y)], "ii", [x, y]);
    }
    function scroll(delta, orientation) {
        call("Scroll", [new DBus.int32(delta), new DBus.string(orientation)], "is", [delta, orientation]);
    }

    // ------------------------------------------------------------- menus
    function menuCall(member, args, sig, plain, cb) {
        invoke(menu, "com.canonical.dbusmenu", member, args, sig, plain, cb);
    }

    function cleanLabel(s) {
        // "_" marks the shortcut letter here, "&" does in the menu it ends up in.
        return String(s).replace(/__/g, "\0").replace(/_/g, "").replace(/\0/g, "_").replace(/&/g, "&&");
    }

    function convert(node) {
        if (!U.isList(node) || node.length < 3)
            return null;
        const p = node[1] || {};
        if (p.visible === false)
            return null;
        return {
            id: Number(U.unwrap(node[0])),
            type: U.str(p.type) || "standard",
            label: cleanLabel(U.str(p.label)),
            enabled: p.enabled !== false,
            icon: U.str(p["icon-name"]),
            toggle: U.str(p["toggle-type"]),
            checked: Number(U.unwrap(p["toggle-state"])) === 1,
            children: convertChildren(node[2])
        };
    }
    function convertChildren(kids) {
        const out = [];
        for (let i = 0; i < (kids || []).length; i++) {
            const n = convert(U.unwrap(kids[i]));
            if (n)
                out.push(n);
        }
        return out;
    }
    function submenuIds(nodes, acc) {
        nodes.forEach(n => { if (n.children.length) { acc.push(n.id); submenuIds(n.children, acc); } });
        return acc;
    }
    function layout(cb) {
        menuCall("GetLayout", [new DBus.int32(0), new DBus.int32(-1), []], "iias", [0, -1, 0], vals => {
            cb(vals && vals.length > 1 ? convertChildren((vals[1] || [])[2]) : []);
        });
    }

    // cb(tree) with the full menu, submenus included.
    function loadMenu(cb) {
        if (!menu) { cb([]); return; }
        menuCall("AboutToShow", [new DBus.int32(0)], "i", [0], () => {
            layout(tree => {
                const subs = submenuIds(tree, []);
                if (!subs.length) { cb(tree); return; }
                let left = subs.length;
                subs.forEach(id => menuCall("AboutToShow", [new DBus.int32(id)], "i", [id], () => {
                    if (--left === 0)
                        layout(t2 => cb(t2.length ? t2 : tree));
                }));
            });
        });
    }

    function menuEvent(id) {
        menuCall("Event", [new DBus.int32(id), new DBus.string("clicked"), new DBus.variant(0), new DBus.uint32(0)],
                 "isvu", [id, "clicked", "i", 0, 0]);
    }
}
