// Is the current colour scheme dark? Plasma's own dark-mode module knows,
// whatever scheme is in use, and updates live. Loaded through a Loader.
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin as BC

QtObject {
    readonly property bool dark: BC.DarkModeControl.darkMode
}
