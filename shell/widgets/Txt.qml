import QtQuick
import qs.services

// Text in the system face. Native rendering keeps small UI text crisp on a 1x display.
Text {
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.textMd
    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    textFormat: Text.PlainText
}
