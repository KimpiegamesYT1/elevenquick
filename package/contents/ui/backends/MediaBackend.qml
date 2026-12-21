// What's playing, through Plasma's own MPRIS module: every player that shows
// up in the Media Player applet works here too. Live, except the position,
// which players only tell when asked. Loaded through a Loader.
import QtQuick
import org.kde.plasma.private.mpris as Mpris

Item {
    id: mb

    // Row 0 of the model is "whichever is active"; the others are the players.
    // Read from the rows: the model's own currentPlayer can stay on the first
    // player that appeared while row 0 has already moved on.
    property var active: null
    property var players: []
    property var picked: null       // chosen with nextPlayer(), null = automatic

    readonly property var player: picked || active
    readonly property bool several: players.length > 1
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool available: !!player && player.canControl
                                      && (playing || player.playbackStatus === Mpris.PlaybackStatus.Paused)

    Instantiator {
        id: rows
        model: Mpris.Mpris2Model {}
        delegate: QtObject {
            readonly property var container: model.container
            onContainerChanged: mb.sync()
        }
        onObjectAdded: mb.sync()
        // At once: the card must not hold on to a player that is going away.
        onObjectRemoved: mb.sync()
    }
    function sync() {
        const all = [];
        for (let i = 0; i < rows.count; i++) {
            const r = rows.objectAt(i);
            if (r && r.container)
                all.push(r.container);
        }
        active = all.length > 0 ? all[0] : null;
        players = all.slice(1);
        if (picked && players.indexOf(picked) < 0)
            picked = null;
    }

    function nextPlayer() {
        if (several)
            picked = players[(players.indexOf(player) + 1) % players.length];
    }
}
