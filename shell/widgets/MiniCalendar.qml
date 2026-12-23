import QtQuick
import qs.services

// Month grid: today in a red circle (macOS Calendar), weekdays as initials, other months hidden.
Item {
    property color ink: Theme.text            // clear desktop widgets pass their own inks
    property color ink2: Theme.text2
    property color ink3: Theme.text3
    property color inkFill: Theme.fill
    id: root
    property date today: new Date()
    property int month: today.getMonth()
    property int year: today.getFullYear()
    property real cell: 20
    property var marks: ({})                 // day → colour of its first event
    readonly property real k: Math.max(1, cell / 20 * 0.92)
    implicitWidth: 7 * cell
    implicitHeight: head.height + 6 + 7 * cell
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.today = new Date() }

    readonly property int firstDow: (new Date(year, month, 1).getDay() - Prefs.weekStart + 7) % 7
    readonly property int days: new Date(year, month + 1, 0).getDate()

    Txt {
        id: head
        text: Qt.locale().monthName(root.month, 1).toUpperCase()
        font.pixelSize: 11
        font.weight: Font.Bold
        color: Theme.red
    }
    Grid {
        y: head.height + 6
        columns: 7
        Repeater {
            model: [0, 1, 2, 3, 4, 5, 6].map(i => "SMTWTFS"[(i + Prefs.weekStart) % 7])
            Txt {
                required property string modelData
                width: root.cell; height: root.cell
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: Math.round(10 * root.k)
                font.weight: Font.Bold
                color: root.ink2
            }
        }
        Repeater {
            model: 42
            Item {
                required property int index
                readonly property int day: index - root.firstDow + 1
                readonly property bool valid: day >= 1 && day <= root.days
                readonly property bool isToday: valid && day === root.today.getDate() && root.month === root.today.getMonth() && root.year === root.today.getFullYear()
                width: root.cell; height: root.cell
                visible: index < Math.ceil((root.firstDow + root.days) / 7) * 7
                Rectangle {
                    anchors.centerIn: parent
                    width: root.cell - 2; height: width; radius: width / 2
                    color: Theme.red
                    visible: parent.isToday
                }
                Txt {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    visible: parent.valid
                    text: parent.day
                    font.pixelSize: Math.round(11 * root.k)
                    font.weight: parent.isToday ? Font.Bold : Font.Medium
                    font.features: { "tnum": 1 }
                    color: parent.isToday ? "white" : root.ink
                }
                Rectangle { visible: parent.valid && !!root.marks[parent.day] && !parent.isToday; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 6; width: 4; height: 4; radius: 2; color: root.marks[parent.day] ?? "transparent" }
            }
        }
    }
}
