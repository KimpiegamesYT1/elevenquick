// Screen brightness through Plasma's brightness module (the one the
// Brightness applet uses). Live, no polling. Loaded through a Loader.
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin as BC

Item {
    id: br

    readonly property bool available: control.isBrightnessAvailable && primary !== null
    readonly property real value: primary && primary.max > 0 ? primary.brightness / primary.max : 0

    property int rev: 0
    // Built-in screen first, otherwise the first display.
    readonly property var primary: {
        br.rev;
        let first = null;
        for (let i = 0; i < displays.count; i++) {
            const d = displays.objectAt(i);
            if (!d || d.max <= 0)
                continue;
            if (d.internal)
                return d;
            if (!first)
                first = d;
        }
        return first;
    }

    BC.ScreenBrightnessControl {
        id: control
        isSilent: true   // no on-screen display while dragging the slider
    }

    Instantiator {
        id: displays
        model: control.displays
        delegate: QtObject {
            readonly property string name: model.displayName || ""
            readonly property int brightness: model.brightness || 0
            readonly property int max: model.maxBrightness || 0
            readonly property bool internal: !!model.isInternal
        }
        onObjectAdded: br.rev++
        onObjectRemoved: br.rev++
    }

    // Same level on every display, like the panel's brightness keys.
    function set(f) {
        f = Math.max(0.01, Math.min(1, f));
        for (let i = 0; i < displays.count; i++) {
            const d = displays.objectAt(i);
            if (d && d.max > 0)
                control.setBrightness(d.name, Math.max(1, Math.round(f * d.max)));
        }
    }
}
