// Update check and install. A singleton, so the popup banner and the Updates
// page show the same state: a check or install in one is seen in the other.
// No i18n() here: a singleton doesn't get the widget's translation context.
pragma Singleton
import QtQuick
import "../lib/util.js" as U
import "../backends"

Item {
    id: upd

    property bool autoCheck: false
    readonly property string script: U.localPath(Qt.resolvedUrl("../../code/update.sh"))

    property string current: ""
    property string latest: ""
    property string page: "https://github.com/KimpiegamesYT1/elevenquick/commits/main"
    property string phase: ""       // "", checking, installing, installed, error
    property string error: ""
    readonly property bool available: latest !== "" && current !== "" && U.versionGreater(latest, current)

    Exec { id: exec }

    function check() {
        if (phase === "checking" || phase === "installing" || phase === "installed")
            return;
        phase = "checking";
        exec.run("sh " + U.q(script) + " check", out => {
            if (phase !== "checking")
                return;     // "Update" was clicked meanwhile
            const o = U.parseKv(out);
            current = o.current || current;
            latest = o.latest || "";
            if (o.page)
                page = o.page;
            error = o.error || "";
            phase = o.error ? "error" : "";
        });
    }

    function install() {
        if (phase === "installing")
            return;
        phase = "installing";
        // Run a copy, so the script isn't replaced while it is running.
        exec.run("t=$(mktemp) && cp " + U.q(script) + " \"$t\" && sh \"$t\" install; rm -f \"$t\"", out => {
            const last = out.trim().split("\n").pop() || "";
            if (last === "ok") {
                phase = "installed";
                restartPlasma();     // load the new version straight away
            } else {
                phase = "error";
                error = last.replace(/^error=/, "") || "Update failed";
            }
        });
    }

    function restartPlasma() {
        exec.run("setsid -f sh -c 'sleep 1; systemctl --user restart plasma-plasmashell' >/dev/null 2>&1 </dev/null");
    }

    // First check a little after login, then every 6 hours.
    Timer { interval: 90 * 1000; running: upd.autoCheck; onTriggered: upd.check() }
    Timer { interval: 6 * 3600 * 1000; repeat: true; running: upd.autoCheck; onTriggered: upd.check() }
}
