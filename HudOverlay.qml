import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.Commons as Commons

PanelWindow {
  id: hudWindow

  property var pluginService: null
  property string targetScreenName: "DP-4"

  readonly property color themeAccent: (Commons.Color.bar && Commons.Color.bar.active)
    ? Commons.Color.bar.active : Commons.Color.accent

  readonly property bool isPinned: pluginService ? pluginService.isPinned : false
  readonly property bool autohideEnabled: pluginService ? pluginService.autohideEnabled : false
  property bool isHovered: false
  readonly property bool isRevealed: !autohideEnabled || isHovered

  readonly property int cardWidth: 390
  readonly property int edgeRevealSize: 14
  readonly property int horizontalInset: Commons.Style.space(16)

  screen: {
    const list = Quickshell.screens || []
    for (let i = 0; i < list.length; i++) {
      if (list[i] && list[i].name === targetScreenName) return list[i]
    }
    return list.length > 1 ? list[1] : (list.length > 0 ? list[0] : null)
  }

  anchors {
    top: true
    right: true
  }

  margins {
    top: Commons.Style.space(48)
    right: 0
  }

  implicitWidth: cardWidth + horizontalInset
  implicitHeight: hudFrame.implicitHeight
  color: "transparent"

  WlrLayershell.namespace: "omniroute-quota-hud"
  WlrLayershell.layer: isPinned ? WlrLayer.Overlay : WlrLayer.Bottom
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore

  mask: Region {
    x: hudWindow.isRevealed ? 0 : (hudWindow.width - hudWindow.edgeRevealSize)
    y: 0
    width: hudWindow.isRevealed ? hudWindow.width : hudWindow.edgeRevealSize
    height: hudWindow.height
  }

  Timer {
    id: autoHideTimer
    interval: 700
    onTriggered: {
      if (hudWindow.autohideEnabled && !cardHoverArea.containsMouse && !edgeHoverArea.containsMouse) {
        hudWindow.isHovered = false
      }
    }
  }

  function requestShow() {
    autoHideTimer.stop()
    hudWindow.isHovered = true
  }

  function requestHide() {
    if (hudWindow.autohideEnabled) {
      autoHideTimer.restart()
    }
  }

  // ---- Collector records -> one shape per card -------------------------
  function win(w, label) {
    if (!w) return null
    let live = w.status !== "unavailable" && w.status !== "disabled"
    let text = String(w.text || "")
    let parts = text.split(" · ")
    return {
      label: label,
      percent: live ? Number(w.percent) : null,
      status: w.status,
      reset: live ? String(w.resetIn || "").replace(/^Resets /, "resets ") : "",
      short: live && parts.length > 1 ? parts[1].replace(" (last known)", "") : "",
      stale: text.indexOf("last known") >= 0
    }
  }
  function shortWindow(w) { return w ? Object.assign({}, w, {reset: w.short}) : null }
  readonly property var svc: pluginService
  readonly property var providers: {
    let s = svc || {}
    let out = []
    let cp = s.copilotData || {}
    let cpLive = cp.status && cp.status !== "disabled" && cp.status !== "unavailable"
    out.push({
      name: "Copilot", glyph: "󰊤", plan: String(cp.plan || "").replace(/^Copilot /, ""),
      signedIn: !!cpLive, note: String(cp.detail || "Not signed in"),
      primary: cpLive ? {label: "month", percent: Number(cp.percent), status: cp.status,
                         reset: String(cp.detail || "").split(" · ").slice(1).join(" · "), stale: String(cp.detail || "").indexOf("last known") >= 0} : null,
      secondary: null, tip: String(cp.detail || "")
    })
    let cx = s.codexData || {}
    let cxPrimary = win(cx.fiveHour, "5 hours")
    out.push({
      name: "Codex", glyph: "󰚩", plan: String(cx.plan || "").replace(/^ChatGPT /, ""),
      signedIn: !!(cxPrimary && cxPrimary.percent !== null), note: cx.fiveHour ? String(cx.fiveHour.resetIn || "Not signed in") : "Not signed in",
      primary: cxPrimary, secondary: shortWindow(win(cx.weekly, "Weekly")), tip: ""
    })
    let cl = s.claudeData || {}
    let clPrimary = win(cl.session, "5 hours")
    out.push({
      name: "Claude", glyph: "󰧑", plan: String(cl.plan || "").replace(/^Claude /, ""),
      signedIn: !!(clPrimary && clPrimary.percent !== null), note: cl.session ? String(cl.session.resetIn || "Not signed in") : "Not signed in",
      primary: clPrimary, secondary: shortWindow(win(cl.weekly, "Weekly")), tip: ""
    })
    let ag = s.antigravityProData || {}
    let models = ag.models || []
    let session = models.find(m => !/week/i.test(m.name || ""))
    let weekly = models.find(m => /week/i.test(m.name || ""))
    function agWin(m, label) {
      if (!m) return null
      let reset = String(m.detail || "").replace(/^Resets /, "resets ")
      return {label: label, percent: Number(m.percent), status: m.status, reset: reset, short: reset.replace(/^resets in /, ""), stale: false}
    }
    out.push({
      name: "Gemini", glyph: "󰊭", plan: String(ag.tier || "") === "Gemini" ? "" : String(ag.tier || ""),
      signedIn: !!session, note: String(ag.detail || "Not signed in"),
      primary: agWin(session, "5 hours"), secondary: shortWindow(agWin(weekly, "Weekly")),
      tip: ag.account ? "Antigravity · " + ag.account : ""
    })
    return out
  }

  // Edge Trigger Sensor
  MouseArea {
    id: edgeHoverArea
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.right: parent.right
    width: hudWindow.edgeRevealSize
    hoverEnabled: true
    acceptedButtons: Qt.NoButton
    z: 100
    onEntered: hudWindow.requestShow()
    onExited: hudWindow.requestHide()
  }

  Glass { id: g }

  Rectangle {
    id: hudFrame
    width: hudWindow.cardWidth
    implicitHeight: mainCol.implicitHeight + 2 * g.pad
    anchors.top: parent.top
    x: hudWindow.isRevealed ? 0 : (parent.width - hudWindow.edgeRevealSize)
    radius: g.radius
    color: g.card
    border.width: 1
    border.color: g.cardBorder
    clip: true

    Behavior on x {
      NumberAnimation { duration: g.duration(320); easing.type: Easing.OutCubic }
    }

    MouseArea {
      id: cardHoverArea
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
      onEntered: hudWindow.requestShow()
      onExited: hudWindow.requestHide()
    }

    ColumnLayout {
      id: mainCol
      x: g.pad; y: g.pad
      width: parent.width - 2 * g.pad
      spacing: 12

      RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
          Layout.preferredWidth: 34; Layout.preferredHeight: 34
          radius: 17
          color: g.accentSoft
          Txt { anchors.centerIn: parent; text: "󱙺"; font.pixelSize: 17; color: g.accent }
        }
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 0
          Txt { Layout.fillWidth: true; text: "Agent limits"; font.pixelSize: g.title; font.weight: Font.Bold }
          Txt {
            Layout.fillWidth: true
            text: (hudWindow.svc ? hudWindow.svc.totalActive + " signed in" : "Reading…")
              + (hudWindow.svc && hudWindow.svc.lastUpdatedText ? " · " + hudWindow.svc.lastUpdatedText.slice(0, 5) : "")
            font.pixelSize: g.caption
            color: g.quiet
          }
        }
        IconButton {
          icon: "󰑐"
          tip: "Check every agent now"
          onClicked: if (hudWindow.svc && typeof hudWindow.svc.refresh === "function") hudWindow.svc.refresh(true)
        }
        IconButton {
          icon: hudWindow.autohideEnabled ? "󰘖" : "󱊒"
          checked: hudWindow.autohideEnabled
          tip: "Auto-hide at the right edge"
          onClicked: if (hudWindow.svc) hudWindow.svc.toggleAutohide()
        }
        IconButton {
          icon: hudWindow.isPinned ? "󰐃" : "󰤱"
          checked: hudWindow.isPinned
          tip: "Pin above applications"
          onClicked: if (hudWindow.svc) hudWindow.svc.togglePin()
        }
      }

      GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 12
        Repeater {
          model: hudWindow.providers
          ProviderCard {
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            name: modelData.name
            glyph: modelData.glyph
            plan: modelData.plan
            signedIn: modelData.signedIn
            note: modelData.note
            primary: modelData.primary
            secondary: modelData.secondary
            tip: modelData.tip
          }
        }
      }

      Txt {
        Layout.fillWidth: true
        text: "Ring: 5-hour window left · bar: week left"
        font.pixelSize: g.caption
        color: g.alpha(g.fg, 0.45)
        horizontalAlignment: Text.AlignHCenter
      }
    }
  }

  // Edge Grab Handle Pill (when collapsed in auto-hide mode)
  Rectangle {
    anchors.left: hudFrame.left
    anchors.verticalCenter: hudFrame.verticalCenter
    width: 6
    height: 80
    radius: 3
    color: hudWindow.themeAccent
    opacity: hudWindow.isRevealed ? 0 : 0.85
    z: 90

    Behavior on opacity {
      NumberAnimation { duration: g.duration(200) }
    }
  }
}
