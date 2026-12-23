import QtQuick
import Kit
// opened by the ringer: rice-suite ring ID TITLE TEXT CAN_SNOOZE
Frame {
    id: w
    width: 340; height: 300; minimumWidth: 340; minimumHeight: 300; maximumWidth: 340; maximumHeight: 300
    plain: true; lights: false
    title: Sys.args[1] ?? "Alarm"
    property bool done: false
    ClockStore { id: st }
    function answer(x) { done = true; st.answer(Sys.args[0], x); w.close(); }
    // on top of everything, on every desktop
    Timer { interval: 120; running: true; onTriggered: { Sys.raise("rice.ring"); Sys.hypr("hl.dsp.window.pin()"); } }
    onClosing: if (!done) st.answer(Sys.args[0], "stop")
    Timer { interval: 600000; running: true; onTriggered: w.answer("stop") }
    Shortcut { sequences: ["Return", "Enter", "Escape"]; onActivated: w.answer("stop") }
    Shortcut { sequence: "Space"; enabled: Sys.args[3] === "1"; onActivated: w.answer("snooze") }
    Sym {
        id: b
        anchors.horizontalCenter: parent.horizontalCenter; y: 34; text: "alarm"; size: 72; fill: 1; color: "#ff9f0a"
        SequentialAnimation on rotation { running: !Theme.still; loops: Animation.Infinite; NumberAnimation { to: 12; duration: 60 } NumberAnimation { to: -12; duration: 110 } NumberAnimation { to: 9; duration: 110 } NumberAnimation { to: -9; duration: 110 } NumberAnimation { to: 0; duration: 70 } PauseAnimation { duration: 700 } }
    }
    Txt { y: 122; width: parent.width - 40; x: 20; horizontalAlignment: Text.AlignHCenter; text: Sys.args[1] ?? "Alarm"; font.pixelSize: 24; font.weight: Font.Bold; font.family: Theme.display }
    Txt { y: 156; width: parent.width - 40; x: 20; horizontalAlignment: Text.AlignHCenter; text: Sys.args[2] ?? ""; color: Theme.text2; font.pixelSize: 15 }
    Column {
        x: 24; width: parent.width - 48; anchors.bottom: parent.bottom; anchors.bottomMargin: 22; spacing: 8
        Btn { visible: Sys.args[3] === "1"; width: parent.width; height: 36; text: "Snooze for 9 minutes"; onClicked: w.answer("snooze") }
        Btn { width: parent.width; height: 36; text: "Stop"; primary: true; onClicked: w.answer("stop") }
    }
}
