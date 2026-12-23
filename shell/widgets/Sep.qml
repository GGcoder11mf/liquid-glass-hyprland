import QtQuick
import qs.services
Item {
    width: parent?.width ?? 200
    height: 11
    Rectangle { x: 10; width: parent.width - 20; height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.separator }
}
