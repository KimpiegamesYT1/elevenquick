import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: page

    property alias cfg_autoCheckUpdates: autoCheck.checked

    readonly property string script: decodeURIComponent(
        Qt.resolvedUrl("../code/update.sh").toString().replace(/^file:\/\//, ""))
    property string current: ""
    property string latest: ""
    property string releasePage: "https://github.com/flesheatingbug/elevenquick/releases"
    property string ustate: "idle"     // idle, checking, installing, installed, error
    property string message: ""
    readonly property bool newer: latest !== "" && current !== "" && versionGreater(latest, current)

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    function versionGreater(a, b) {
        const x = String(a).split(".").map(n => parseInt(n) || 0);
        const y = String(b).split(".").map(n => parseInt(n) || 0);
        for (let i = 0; i < Math.max(x.length, y.length); i++) {
            if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) > (y[i] || 0);
        }
        return false;
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var cbs: ({})
        property int n: 0
        onNewData: (source, data) => {
            const cb = cbs[source];
            delete cbs[source];
            disconnectSource(source);
            if (cb) cb(data["stdout"] || "");
        }
        function run(cmd, cb) { n += 1; const s = cmd + " #u" + n; cbs[s] = cb; connectSource(s); }
    }

    function check() {
        ustate = "checking";
        exec.run("sh " + q(script) + " check", out => {
            const o = {};
            out.split("\n").forEach(l => { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim(); });
            current = o.current || current;
            latest = o.latest || "";
            if (o.page) releasePage = o.page;
            if (o.error) { ustate = "error"; message = o.error; }
            else if (!latest) { ustate = "error"; message = i18n("No releases published yet."); }
            else { ustate = "idle"; message = ""; }
        });
    }
    function install() {
        ustate = "installing";
        exec.run("t=$(mktemp) && cp " + q(script) + " \"$t\" && sh \"$t\" install; rm -f \"$t\"", out => {
            const last = out.trim().split("\n").pop() || "";
            if (last === "ok") ustate = "installed";
            else { ustate = "error"; message = last.replace(/^error=/, "") || i18n("Update failed"); }
        });
    }
    function restart() {
        exec.run("setsid -f sh -c 'sleep 1; systemctl --user restart plasma-plasmashell' >/dev/null 2>&1 </dev/null", () => {});
    }

    Component.onCompleted: check()

    Kirigami.FormLayout {
        QQC2.Label {
            Kirigami.FormData.label: i18n("Installed version:")
            text: page.current || "…"
            font.bold: true
        }
        QQC2.Label {
            Kirigami.FormData.label: i18n("Latest version:")
            text: page.ustate === "checking" ? i18n("Checking…") : (page.latest || "–")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            visible: text.length > 0
            type: page.ustate === "error" ? Kirigami.MessageType.Error
                : page.ustate === "installed" ? Kirigami.MessageType.Positive
                : page.newer ? Kirigami.MessageType.Information
                : Kirigami.MessageType.Positive
            text: page.ustate === "error" ? page.message
                : page.ustate === "installing" ? i18n("Downloading and installing %1…", page.latest)
                : page.ustate === "installed" ? i18n("Version %1 is installed. Restart Plasma to start using it.", page.latest)
                : page.ustate === "checking" ? ""
                : page.newer ? i18n("Version %1 is available.", page.latest)
                : page.latest ? i18n("You're up to date.") : ""
        }

        RowLayout {
            QQC2.Button {
                icon.name: "view-refresh"
                text: i18n("Check now")
                enabled: page.ustate !== "checking" && page.ustate !== "installing"
                onClicked: page.check()
            }
            QQC2.Button {
                visible: page.newer && page.ustate !== "installed"
                enabled: page.ustate !== "installing"
                icon.name: "update-none"
                text: i18n("Update to %1", page.latest)
                highlighted: true
                onClicked: page.install()
            }
            QQC2.Button {
                visible: page.ustate === "installed"
                icon.name: "system-reboot"
                text: i18n("Restart Plasma")
                highlighted: true
                onClicked: page.restart()
            }
            QQC2.BusyIndicator {
                visible: page.ustate === "checking" || page.ustate === "installing"
                running: visible
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                Layout.preferredWidth: Layout.preferredHeight
            }
        }

        QQC2.Button {
            flat: true
            icon.name: "internet-services"
            text: i18n("Release notes on GitHub")
            onClicked: Qt.openUrlExternally(page.releasePage)
        }

        Kirigami.Separator { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: autoCheck
            Kirigami.FormData.label: i18n("Automatic:")
            text: i18n("Check for updates in the background and show them in the popup")
        }
    }
}
