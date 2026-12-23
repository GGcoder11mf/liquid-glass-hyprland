import QtQuick
import QtQuick.Controls.Basic as C
// small delayed tooltip
Item {
    id: t
    property string text: ""
    property bool on: false
    property bool hush: false            // after a click, or once read
    onOnChanged: if (!on) hush = false
    anchors.fill: parent
    Timer { id: d; interval: 650; running: t.on && !t.hush && t.text !== "" }
    Timer { interval: 4000; running: t.on; onTriggered: t.hush = true }
    Loader {
        active: t.on && !t.hush && t.text !== "" && !d.running
        sourceComponent: C.Popup {
            visible: true; popupType: C.Popup.Item; closePolicy: C.Popup.NoAutoClose; padding: 0
            y: t.height + 6; x: Math.round((t.width - width) / 2); margins: 6
            background: Rectangle { radius: 6; color: Theme.dark ? "#3a3a3d" : "#ffffff"; border.width: 1; border.color: Theme.separator }
            contentItem: Txt { text: t.text; font.pixelSize: 11; leftPadding: 8; rightPadding: 8; topPadding: 4; bottomPadding: 4 }
            enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 90 } }
        }
    }
}
