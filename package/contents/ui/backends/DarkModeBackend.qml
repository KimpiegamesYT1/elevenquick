// Is the current colour scheme dark? Plasma's own dark-mode module knows,
// whatever scheme is in use, and updates live. Loaded through a Loader.
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin as BC

QtObject {
    // Plasma 6.7+; before that the module loads fine but doesn't have it.
    readonly property bool supported: !!BC.DarkModeControl
    readonly property bool dark: supported && BC.DarkModeControl.darkMode
}
