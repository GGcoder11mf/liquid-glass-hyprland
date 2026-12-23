import QtQuick
Item {
    enum Precision { Hours, Minutes, Seconds }
    property int precision: SystemClock.Minutes
    property date date: new Date()
    Timer { interval: 250; running: true; repeat: true; onTriggered: { const d = new Date(); if (d.getMinutes() !== parent.date.getMinutes() || parent.precision === SystemClock.Seconds && d.getSeconds() !== parent.date.getSeconds()) parent.date = d; } }
}
