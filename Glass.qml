// Shared look for the transparent desktop widgets (the same file ships in the
// Home Assistant, Obsidian Tasks and AI quota widgets): a see-through card that
// Hyprland blurs behind, quiet inner panels, theme-driven active states and
// larger type than the bar. Every colour comes from the live Aether palette.
import QtQuick
import qs.Commons as Commons

QtObject {
    readonly property color fg: Commons.Color.foreground
    readonly property color bg: Commons.Color.background
    readonly property color muted: Commons.Color.muted
    readonly property color urgent: Commons.Color.urgent
    readonly property color warning: Commons.Color.warning
    readonly property color accent: Commons.Color.bar && Commons.Color.bar.active ? Commons.Color.bar.active : Commons.Color.accent

    readonly property color card: Qt.rgba(bg.r, bg.g, bg.b, 0.58)
    readonly property color cardBorder: Qt.rgba(fg.r, fg.g, fg.b, 0.12)
    readonly property color panel: Qt.rgba(fg.r, fg.g, fg.b, 0.06)
    readonly property color panelHover: Qt.rgba(fg.r, fg.g, fg.b, 0.11)
    readonly property color panelBorder: Qt.rgba(fg.r, fg.g, fg.b, 0.08)
    readonly property color track: Qt.rgba(fg.r, fg.g, fg.b, 0.12)
    readonly property color quiet: Qt.rgba(fg.r, fg.g, fg.b, 0.72)
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.20)
    readonly property color accentLine: Qt.rgba(accent.r, accent.g, accent.b, 0.55)

    readonly property string family: Commons.Style.font.family
    readonly property int base: Commons.Style.font.baseSize
    readonly property int caption: Math.round(base * 0.95)
    readonly property int small: Math.round(base * 1.05)
    readonly property int body: Math.round(base * 1.2)
    readonly property int title: Math.round(base * 1.45)
    readonly property int big: Math.round(base * 2.6)

    readonly property int radius: 24
    readonly property int panelRadius: 16
    readonly property int pad: 16
    readonly property int gap: 8

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    // Readable text on a filled colour (device colours included).
    function onColor(c) { return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.6 ? Qt.rgba(0.07, 0.07, 0.09, 1) : Qt.rgba(1, 1, 1, 0.96) }
    function duration(ms) { return Commons.Style.duration(ms) }
}
