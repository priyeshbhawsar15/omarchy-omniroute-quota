import QtQuick
import qs.Commons as Commons

// Plain text in the widget font: collector output never renders as markup.
Text {
    textFormat: Text.PlainText
    color: Commons.Color.foreground
    font.family: Commons.Style.font.family
    font.pixelSize: Math.round(Commons.Style.font.baseSize * 1.2)
    elide: Text.ElideRight
}
