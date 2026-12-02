// Loaded through a Loader so a missing plasma-pa module can't break the widget.
import QtQuick
import org.kde.plasma.private.volume

Item {
    readonly property var sink: PreferredDevice.sink
    readonly property var source: PreferredDevice.source
    readonly property bool hasSink: !!sink
    readonly property bool hasSource: !!source
    readonly property real volume: sink ? sink.volume / PulseAudio.NormalVolume : 0
    readonly property bool muted: sink ? sink.muted : false
    readonly property bool micMuted: source ? source.muted : false

    function setVolume(f) {
        if (!sink) return;
        sink.volume = Math.round(Math.max(0, Math.min(1, f)) * PulseAudio.NormalVolume);
        if (sink.muted && f > 0) sink.muted = false;
    }
    function toggleMute() { if (sink) sink.muted = !sink.muted; }
    function toggleMic() { if (source) source.muted = !source.muted; }
    function setMicMuted(m) { if (source) source.muted = m; }
}
