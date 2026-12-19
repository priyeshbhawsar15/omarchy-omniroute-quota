import QtQuick
import Quickshell.Hyprland

// While a video wallpaper plays, Omarchy maps a transparent, full-screen
// click catcher ("omarchy-background") on the Bottom layer, where desktop
// widgets live. Hyprland stacks a layer's surfaces in the order they map, so
// a catcher mapped after a widget covers it and takes every click. When one
// maps, the widget hops to the Background layer and straight back, which
// Hyprland re-adds on top of the Bottom layer. The hop stays below windows.
// The same file ships in every desktop widget.
Item {
    id: stay
    property bool hopping: false

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "openlayer" && String(event.data).trim() === "omarchy-background") settle.restart()
        }
    }
    // Let the catcher finish mapping, then hop.
    Timer { id: settle; interval: 150; onTriggered: { stay.hopping = true; back.restart() } }
    Timer { id: back; interval: 80; onTriggered: stay.hopping = false }
}
