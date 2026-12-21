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

    // The same "volume changed" click the Plasma volume applet plays,
    // honouring the global "Audio feedback" setting.
    VolumeFeedback { id: feedback }
    GlobalConfig { id: paConfig }
    function playFeedback() {
        if (sink && feedback.valid && paConfig.audioFeedback && !sink.muted)
            feedback.play(sink.index);
    }

    // 1.5 with "Raise maximum volume" on in the audio settings.
    readonly property real maxVolume: paConfig.raiseMaximumVolume === true ? 1.5 : 1

    // Already louder than the maximum: never let turning it up lower it.
    function setVolume(f) {
        if (!sink) return;
        sink.volume = Math.round(Math.max(0, Math.min(Math.max(maxVolume, volume), f)) * PulseAudio.NormalVolume);
        if (sink.muted && f > 0) sink.muted = false;
    }
    function toggleMute() { if (sink) sink.muted = !sink.muted; }
    function toggleMic() { if (source) source.muted = !source.muted; }
    function setMicMuted(m) { if (source) source.muted = m; }
}
