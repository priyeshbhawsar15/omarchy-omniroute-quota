import QtQuick
import QtQuick.Controls as Controls

// Round 30px header control (refresh, Auto-Hide, Pin).
Item {
    id: b
    property string icon
    property bool checked: false
    property string tip
    signal clicked()
    Glass { id: g }
    implicitWidth: 30
    implicitHeight: 30
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Keys.onSpacePressed: b.clicked()
    Keys.onReturnPressed: b.clicked()
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: b.checked ? g.accentSoft : mouse.containsMouse ? g.panelHover : g.panel
        border.width: b.activeFocus ? 2 : 1
        border.color: b.checked || b.activeFocus ? g.accentLine : g.panelBorder
    }
    Txt {
        anchors.centerIn: parent
        text: b.icon
        color: b.checked ? g.accent : g.fg
        font.pixelSize: 14
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    Controls.ToolTip.visible: mouse.containsMouse && tip !== ""
    Controls.ToolTip.text: tip
    Controls.ToolTip.delay: 500
}
