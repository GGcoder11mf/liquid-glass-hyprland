import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

Column {
    id: pane
    spacing: 22
    readonly property var now: Updates.now
    readonly property string st: Updates.running ? "run" : Updates.stage === "done" ? "done" : Updates.stage === "failed" ? "failed" : Updates.checking ? "look" : Updates.count ? "new" : "ok"
    Component.onCompleted: if (Date.now() / 1000 - (Updates.list.time ?? 0) > 900) Updates.check()
    SystemClock { id: clk; precision: SystemClock.Minutes }
    readonly property string checked: {
        const t = Updates.list.time ?? 0, m = Math.max(0, Math.round((clk.date.getTime() / 1000 - t) / 60));
        return !t ? "Not checked yet" : m < 1 ? "Checked just now" : m < 60 ? `Checked ${m} minute${m > 1 ? "s" : ""} ago` : m < 1440 ? `Checked ${Math.round(m / 60)} hour${m >= 90 ? "s" : ""} ago` : "Checked on " + Qt.formatDate(new Date(t * 1000), "d MMMM");
    }

    Group {
        Item {
            width: parent.width
            implicitHeight: hero.implicitHeight + 32
            Column {
                id: hero
                x: 16; y: 16; width: parent.width - 32; spacing: 14
                Item {
                    width: parent.width; height: Math.max(56, words.implicitHeight)
                    Rectangle {
                        id: badge
                        width: 56; height: 56; radius: 14; anchors.verticalCenter: parent.verticalCenter
                        gradient: Gradient {
                            GradientStop { position: 0; color: pane.st === "ok" || pane.st === "done" ? "#5ee27a" : pane.st === "failed" ? "#ffb340" : "#8e8e93" }
                            GradientStop { position: 1; color: pane.st === "ok" || pane.st === "done" ? "#28b84a" : pane.st === "failed" ? "#f08a00" : "#5a5a5f" }
                        }
                        Sym {
                            id: gear
                            anchors.centerIn: parent; size: 36; fill: 1; color: "white"
                            text: pane.st === "ok" || pane.st === "done" ? "check" : pane.st === "failed" ? "priority_high" : "settings"
                            RotationAnimator on rotation { from: 0; to: 360; duration: 5200; loops: Animation.Infinite; running: (pane.st === "run" || pane.st === "look") && !Prefs.reduceMotion; onRunningChanged: if (!running) Qt.callLater(() => gear.rotation = 0) }
                        }
                    }
                    Column {
                        id: words
                        x: 70; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 70 - side.width - 12; spacing: 2
                        Txt {
                            width: parent.width; font.pixelSize: 16; font.weight: Font.DemiBold; wrapMode: Text.Wrap
                            text: pane.st === "run" || pane.st === "failed" ? pane.now.text ?? "" : pane.st === "done" ? "The update is finished" : pane.st === "look" ? "Looking for updates…"
                                : pane.st === "new" ? Updates.count + (Updates.count === 1 ? " update is available" : " updates are available") : "This computer is up to date"
                        }
                        Txt {
                            width: parent.width; color: Theme.text2; wrapMode: Text.Wrap; maximumLineCount: 4; font.pixelSize: Theme.textSm
                            text: pane.st === "run" ? pane.now.item || " " : pane.st === "failed" ? pane.now.error ?? ""
                                : pane.st === "done" ? (pane.now.restart ? "Restart to start using it." : "Everything is up to date.") + (pane.now.warn?.length ? "\n" + pane.now.warn.join("\n") : "")
                                : pane.st === "new" ? Updates.size(Updates.list.size) + " to download" + (Updates.restarts ? ", with new system parts: a restart is needed afterwards" : "") + ". " + (Updates.list.error || pane.checked) + "."
                                : Sys.distro + ". " + (Updates.list.error || pane.checked) + "."
                        }
                    }
                    Row {
                        id: side
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        SButton { visible: pane.st === "ok"; text: "Check Now"; onClicked: Updates.check() }
                        SButton { visible: pane.st === "new"; text: "Update Now…"; primary: true; onClicked: Updates.start() }
                        SButton { visible: pane.st === "run" && Updates.stoppable; text: "Stop"; onClicked: Updates.stop() }
                        SButton { visible: pane.st === "done" && !pane.now.restart; text: "OK"; onClicked: Updates.dismiss() }
                        SButton { visible: pane.st === "done" && !!pane.now.restart; text: "Restart…"; primary: true; onClicked: Shell.confirm("restart") }
                        SButton { visible: pane.st === "failed"; text: "Try Again…"; primary: true; onClicked: Updates.start() }
                    }
                }
                // the bar: fills with a slow shine; the shine is what moves while one part takes long
                Column {
                    visible: pane.st === "run"
                    width: parent.width; spacing: 7
                    Rectangle {
                        width: parent.width; height: 8; radius: 4
                        color: Theme.fill
                        ClippingRectangle {
                            height: parent.height; radius: 4
                            width: Math.max(8, parent.width * (pane.now.frac ?? 0))
                            Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                            color: Theme.accent
                            Rectangle {
                                id: shine
                                width: 90; height: parent.height
                                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.45) } GradientStop { position: 1; color: "transparent" } }
                                XAnimator on x { from: -90; to: 640; duration: 2200; loops: Animation.Infinite; running: pane.st === "run" && !Prefs.reduceMotion }
                            }
                        }
                    }
                    Item {
                        width: parent.width; height: 16
                        Txt { color: Theme.text2; font.pixelSize: Theme.textSm; font.features: { "tnum": 1 }; text: Math.floor((pane.now.frac ?? 0) * 100) + " %" }
                        Txt { anchors.right: parent.right; color: Theme.text2; font.pixelSize: Theme.textSm; font.features: { "tnum": 1 }; text: pane.now.speed > 0 ? Updates.size(pane.now.speed) + "/s" + (/\d/.test(pane.now.left ?? "") ? "  ·  " + pane.now.left + " left" : "") : "" }
                    }
                }
                Row {
                    visible: pane.st === "failed" || pane.st === "done" && (pane.now.warn?.length ?? 0) > 0
                    x: 70; spacing: 8
                    SButton { text: "Show Details"; onClicked: Updates.details() }
                    SButton { visible: pane.st === "failed"; text: "Update in Terminal"; onClicked: { Updates.dismiss(); Updates.terminal(); } }
                    SButton { visible: pane.st === "failed"; text: "Not Now"; onClicked: Updates.dismiss() }
                }
            }
        }
    }
    Txt {
        visible: pane.st === "run" || pane.st === "new"
        width: parent.width; leftPadding: 10; topPadding: -12; wrapMode: Text.Wrap; color: Theme.text2; font.pixelSize: Theme.textSm
        text: pane.st === "run" ? "You can go on working and close this window. Don’t turn the computer off." : "A snapshot is made before anything changes, so you can go back from the start menu of the computer if something breaks. The glass, your apps and this shell are rebuilt to fit."
    }

    component Listing: Group {
        id: li
        property var items: []
        property string what: ""
        property bool open: false
        visible: items.length > 0 && (pane.st === "new" || pane.st === "look")
        SRow {
            label: li.what; sub: li.items.slice(0, 4).map(i => i.app ? Apps.name(i.app) : i.name).join(", ") + (li.items.length > 4 ? " and " + (li.items.length - 4) + " more" : "")
            SButton { text: li.open ? "Hide" : "Show"; onClicked: li.open = !li.open }
        }
        Item {
            width: parent.width; clip: true
            implicitHeight: li.open ? Math.min(lv.contentHeight, 320) + 6 : 0
            Behavior on implicitHeight { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
            ListView {
                id: lv
                x: 10; width: parent.width - 20; height: Math.min(contentHeight, 320)
                model: li.open || parent.height > 1 ? li.items : []
                boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    id: it
                    required property var modelData
                    width: lv.width; height: 40
                    Rectangle { width: parent.width; height: 1; color: Theme.separator }
                    IconImage { visible: !!it.modelData.app; anchors.verticalCenter: parent.verticalCenter; implicitSize: 26; source: it.modelData.app ? Apps.icon(it.modelData.app) : "" }
                    Column {
                        x: it.modelData.app ? 36 : 0; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - ver.width - 14
                        Txt { width: parent.width; text: it.modelData.app ? Apps.name(it.modelData.app) : it.modelData.name }
                        Txt { width: parent.width; text: it.modelData.about; color: Theme.text2; font.pixelSize: 11 }
                    }
                    Column {
                        id: ver
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        Txt { anchors.right: parent.right; text: it.modelData.new.replace(/^\d+:/, "").replace(/-[\d.]+$/, ""); font.pixelSize: 12 }
                        Txt { anchors.right: parent.right; text: it.modelData.size ? Updates.size(it.modelData.size) : "downloaded"; color: Theme.text2; font.pixelSize: 11 }
                    }
                }
            }
        }
    }
    Listing { items: Updates.apps; what: items.length + (items.length === 1 ? " app" : " apps") }
    Listing { items: Updates.parts; what: items.length + (items.length === 1 ? " part of the system" : " parts of the system") }

    Group {
        visible: pane.st !== "run"
        SToggle { label: "Look for updates every day"; sub: "Only looks. Nothing is installed until you say so."; key: "updateCheck" }
        SRow { visible: pane.st === "new"; label: "Look again"; sub: pane.checked; SButton { text: "Check Now"; onClicked: Updates.check() } }
    }
}
