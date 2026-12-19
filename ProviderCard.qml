import QtQuick
import QtQuick.Controls as Controls

// One agent's limits, after the Omalauncher Workspace meters: an 88px ring for
// the short window (what is LEFT, so a full ring is full headroom) and a bar
// for the long one. Warning colour at 10% or less, urgent when exhausted.
Rectangle {
    id: card
    property string name
    property string glyph
    property string plan
    property bool signedIn: true
    property string note: ""             // why there is no reading
    property var primary: null           // {label, percent, reset, status, stale}
    property var secondary: null
    property string tip: ""
    Glass { id: g }

    function tone(w) {
        if (!w || w.percent === null || w.percent === undefined) return g.alpha(g.fg, 0.35)
        if (w.status === "exhausted" || w.percent <= 0) return g.urgent
        if (w.percent <= 10) return g.warning
        return g.accent
    }
    function pct(w) { return w && w.percent !== null && w.percent !== undefined ? Math.round(Number(w.percent)) + "%" : "—" }
    readonly property real fraction: primary && primary.percent !== null && primary.percent !== undefined ? Math.max(0, Math.min(1, Number(primary.percent) / 100)) : 0

    implicitHeight: 218
    radius: 22
    color: hover.hovered ? g.panelHover : g.panel
    border.width: 1
    border.color: g.panelBorder
    opacity: signedIn ? 1 : 0.6

    HoverHandler { id: hover }
    Controls.ToolTip.visible: hover.hovered && tip !== ""
    Controls.ToolTip.text: tip
    Controls.ToolTip.delay: 600

    Row {
        x: 14; y: 13
        width: parent.width - 28
        spacing: 7
        Txt { text: card.glyph; font.pixelSize: g.body; color: g.accent; anchors.verticalCenter: parent.verticalCenter }
        Txt { id: nameText; text: card.name; font.pixelSize: g.body; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
        Txt {
            width: parent.width - x
            text: card.plan.toUpperCase()
            font.pixelSize: g.caption - 1
            font.letterSpacing: 0.8
            color: g.quiet
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Item {
        id: ring
        width: 88; height: 88
        anchors.horizontalCenter: parent.horizontalCenter
        y: 42
        Canvas {
            id: arc
            anchors.fill: parent
            onPaint: {
                let c = getContext("2d")
                c.reset()
                c.lineWidth = 7
                c.lineCap = "round"
                c.strokeStyle = g.track
                c.beginPath(); c.arc(44, 44, 39, 0, 2 * Math.PI); c.stroke()
                if (card.fraction > 0) {
                    c.strokeStyle = card.tone(card.primary)
                    c.beginPath(); c.arc(44, 44, 39, -Math.PI / 2, -Math.PI / 2 + card.fraction * 2 * Math.PI); c.stroke()
                }
            }
            Connections {
                target: card
                function onFractionChanged() { arc.requestPaint() }
                function onPrimaryChanged() { arc.requestPaint() }
            }
            Connections {
                target: g
                function onAccentChanged() { arc.requestPaint() }
                function onFgChanged() { arc.requestPaint() }
            }
            Component.onCompleted: requestPaint()
        }
        Column {
            anchors.centerIn: parent
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: card.signedIn ? card.pct(card.primary) : "—"
                font.pixelSize: 22
                font.weight: Font.Bold
                color: card.primary && card.primary.status === "exhausted" ? g.urgent : g.fg
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: card.primary ? card.primary.label : ""
                font.pixelSize: g.caption
                color: g.quiet
            }
        }
    }

    Txt {
        id: resetText
        anchors.horizontalCenter: parent.horizontalCenter
        y: ring.y + ring.height + 4
        width: parent.width - 24
        horizontalAlignment: Text.AlignHCenter
        text: !card.signedIn ? card.note : card.primary && card.primary.reset ? card.primary.reset + (card.primary.stale ? " · last known" : "") : ""
        wrapMode: Text.Wrap
        maximumLineCount: 3
        font.pixelSize: g.caption
        color: g.quiet
    }

    // Long window: label and what is left, a 5px track, then its reset.
    Item {
        x: 14
        width: parent.width - 28
        height: 44
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        visible: card.secondary !== null
        Txt {
            text: card.secondary ? card.secondary.label : ""
            font.pixelSize: g.small
            font.weight: Font.DemiBold
            color: g.accent
        }
        Txt {
            anchors.right: parent.right
            text: card.pct(card.secondary) + " left"
            font.pixelSize: g.small
            font.weight: Font.DemiBold
            color: card.secondary && card.secondary.percent !== null && card.secondary.percent !== undefined && Number(card.secondary.percent) <= 10 ? card.tone(card.secondary) : g.fg
        }
        Rectangle {
            y: 20
            width: parent.width
            height: 5
            radius: 2.5
            color: g.track
            Rectangle {
                height: parent.height
                radius: 2.5
                width: card.secondary && card.secondary.percent ? Math.max(5, parent.width * Math.min(1, Number(card.secondary.percent) / 100)) : 0
                color: card.tone(card.secondary)
            }
        }
        Txt {
            anchors.bottom: parent.bottom
            width: parent.width
            text: card.secondary && card.secondary.reset ? "resets in " + card.secondary.reset + (card.secondary.stale ? " · last known" : "") : ""
            font.pixelSize: g.caption
            color: g.quiet
        }
    }
}
