// Runs a shell command without blocking the UI. Every call gets its own
// source name, so two identical commands never collapse into one.
// The callback receives (stdout, exitCode).
//
// A DataSource keeps an entry for every source name it has ever seen, and each
// one makes later commands slower. So it's replaced every 100 commands, and the
// old one goes once its last command has finished. Destroying an Exec also
// drops its pending callbacks.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

QtObject {
    id: exec

    property int serial: 0
    property var current: null

    readonly property Component sourceMaker: Component {
        P5Support.DataSource {
            id: source

            property var callbacks: ({})
            property int used: 0
            property int inflight: 0
            property bool retired: false

            engine: "executable"
            connectedSources: []

            onNewData: (name, data) => {
                if (!(name in callbacks))
                    return;
                const cb = callbacks[name];
                delete callbacks[name];
                disconnectSource(name);
                inflight -= 1;
                if (retired && inflight === 0)
                    destroy();      // happens later, so cb can still run
                if (cb)
                    cb(data["stdout"] || "", data["exit code"]);
            }
        }
    }

    function run(cmd, cb) {
        if (!current || current.used >= 100) {
            if (current) {
                current.retired = true;
                if (current.inflight === 0)
                    current.destroy();
            }
            current = sourceMaker.createObject(exec);
        }
        serial += 1;
        const name = cmd + " #" + serial;
        current.callbacks[name] = cb || null;
        current.used += 1;
        current.inflight += 1;
        current.connectSource(name);
    }
}
