import QtQuick
import qs.services
import qs.widgets

SRow {
    id: t
    property string value: ""
    Txt { text: t.value; color: Theme.text2; width: Math.min(implicitWidth, 300); horizontalAlignment: Text.AlignRight }
}
