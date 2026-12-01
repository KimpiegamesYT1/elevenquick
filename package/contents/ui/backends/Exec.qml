// Runs a shell command without blocking the UI. Every call gets its own
// source name, so two identical commands never collapse into one.
// The callback receives (stdout, exitCode).
import QtQuick
import org.kde.plasma.plasma5support as P5Support

P5Support.DataSource {
    id: exec

    property var callbacks: ({})
    property int serial: 0

    engine: "executable"
    connectedSources: []

    onNewData: (source, data) => {
        const cb = callbacks[source];
        delete callbacks[source];
        disconnectSource(source);
        if (cb)
            cb(data["stdout"] || "", data["exit code"]);
    }

    function run(cmd, cb) {
        serial += 1;
        const src = cmd + " #" + serial;
        if (cb)
            callbacks[src] = cb;
        connectSource(src);
    }
}
