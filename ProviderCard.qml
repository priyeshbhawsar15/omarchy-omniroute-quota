import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls

// One provider as a full-width row: its name and plan, then one line per
// limit window that says plainly how much is left, a bar that shrinks as the
// window is used, and when it resets.
Rectangle {
  id: card

  property string name: ""
  property string glyph: ""
  property string plan: ""
  property bool signedIn: false
  property string note: ""             // why there is no reading
  property var primary: null           // {label, percent (left), reset, status, stale}
  property var secondary: null
  property string tip: ""

  Glass { id: g }

  readonly property var windows: [primary, secondary].filter(w => w !== null && w !== undefined)

  function known(w) { return w && w.percent !== null && w.percent !== undefined && !isNaN(Number(w.percent)) }
  function tone(w) {
    if (!known(w)) return g.alpha(g.fg, 0.35)
    if (w.status === "exhausted" || Number(w.percent) <= 0) return g.urgent
    if (Number(w.percent) <= 10) return g.warning
    return g.accent
  }
  function valueTone(w) { return known(w) && Number(w.percent) <= 10 ? tone(w) : g.fg }
  function leftText(w) { return known(w) ? Math.round(Number(w.percent)) + "% left" : "—" }
  function resetText(w) {
    if (!w || !w.reset) return ""
    let r = String(w.reset)
    return r.charAt(0).toUpperCase() + r.slice(1) + (w.stale ? " · last known" : "")
  }

  implicitHeight: col.implicitHeight + 28
  radius: g.panelRadius
  color: g.panel
  border.width: 1
  border.color: g.panelBorder

  ColumnLayout {
    id: col
    x: 14; y: 14
    width: parent.width - 28
    spacing: 12

    RowLayout {
      Layout.fillWidth: true
      spacing: 8
      Txt { text: card.glyph; font.pixelSize: g.body; color: card.signedIn ? g.accent : g.quiet }
      Txt { text: card.name; font.pixelSize: g.body; font.weight: Font.Bold; color: card.signedIn ? g.fg : g.quiet }
      Txt { visible: card.plan !== ""; text: card.plan.toUpperCase(); font.pixelSize: g.caption; font.letterSpacing: 0.8; color: g.quiet }
      Item { Layout.fillWidth: true }
    }

    Txt {
      Layout.fillWidth: true
      visible: !card.signedIn
      text: card.note
      wrapMode: Text.Wrap
      maximumLineCount: 2
      font.pixelSize: g.small
      color: g.quiet
    }

    Repeater {
      model: card.signedIn ? card.windows : []
      ColumnLayout {
        required property var modelData
        Layout.fillWidth: true
        spacing: 6

        RowLayout {
          Layout.fillWidth: true
          spacing: 8
          Txt { text: modelData.label; font.pixelSize: g.small; font.weight: Font.DemiBold; elide: Text.ElideNone }
          Txt { Layout.fillWidth: true; text: card.resetText(modelData); font.pixelSize: g.caption; color: g.quiet }
          Txt { text: card.leftText(modelData); font.pixelSize: g.small; font.weight: Font.Bold; color: card.valueTone(modelData); elide: Text.ElideNone }
        }

        // Full bar = all of the window left; it shrinks as the window is used.
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: 8
          radius: 4
          color: g.track
          Rectangle {
            height: parent.height
            radius: 4
            width: card.known(modelData) ? Math.max(Number(modelData.percent) > 0 ? 8 : 0, parent.width * Math.min(1, Number(modelData.percent) / 100)) : 0
            color: card.tone(modelData)
          }
        }
      }
    }
  }

  HoverHandler { id: hover }
  Controls.ToolTip.visible: hover.hovered && card.tip !== ""
  Controls.ToolTip.text: card.tip
  Controls.ToolTip.delay: 600
}
