// Pings one address while running (every second at first, then every three), and turns the answer into
// the text and level of a latency pill.
import QtQuick
import "backends"

Item {
    id: p

    property var qs
    property string host: ""
    property string altHost: ""   // tried in turn while the first gives no answer
    property bool useAlt: false
    property bool running: false

    property real ms: -1          // -1 = no answer yet
    property bool lost: false
    property bool busy: false

    readonly property bool live: running && host !== ""
    readonly property string text: !running ? "" : lost ? i18n("timeout")
                                 : ms < 0 ? "…" : ms < 10 ? i18n("%1 ms", ms.toFixed(1))
                                 : i18n("%1 ms", Math.round(ms))
    // A level, not a colour: this item is hidden, and Kirigami doesn't give
    // hidden items the theme's colours. The row picks the colour.
    readonly property string level: lost ? "bad" : ms < 0 ? "none"
                                  : ms < 60 ? "good" : ms < 150 ? "fair" : "bad"

    // Quality over the last few pings, so one slow or dropped packet doesn't
    // make it jump around.
    property var recent: []       // newest last, -1 = no answer
    readonly property string quality: {
        if (!recent.length)
            return "";
        const ok = recent.filter(v => v >= 0);
        if (!ok.length)
            return "none";
        const avg = ok.reduce((a, b) => a + b, 0) / ok.length;
        const drops = recent.length - ok.length;
        return drops > 1 || avg >= 150 ? "bad" : drops > 0 || avg >= 60 ? "fair" : "good";
    }

    function reset() { useAlt = false; ms = -1; lost = false; recent = []; }
    onHostChanged: reset()
    onRunningChanged: reset()

    // Its own runner: an answer still under way when this goes away is dropped.
    Exec { id: exec }

    Timer {
        interval: p.recent.length < 5 ? 1000 : 3000
        repeat: true
        triggeredOnStart: true
        running: p.live
        onTriggered: {
            if (p.busy)
                return;
            p.busy = true;
            const host = p.host, target = p.useAlt ? p.altHost : host;
            // LC_ALL: "time=" is translated in many languages.
            exec.run("LC_ALL=C ping -c1 -W1 -n " + p.qs.q(target) + " 2>/dev/null", out => {
                p.busy = false;
                if (!p.live || host !== p.host)
                    return;     // stopped or retargeted while it ran
                const m = /time[=<]([\d.,]+)/.exec(out || "");
                p.lost = !m;
                if (!m && p.altHost) p.useAlt = !p.useAlt;
                const t = m ? parseFloat(m[1].replace(",", ".")) : -1;
                if (m) p.ms = t;
                p.recent = p.recent.concat(t).slice(-5);
            });
        }
    }
}
