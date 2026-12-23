import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Bluetooth"
        SToggle {
            label: "Bluetooth"; sub: Bt.available ? (Bt.on ? "On · discoverable while this pane is open" : "Off") : "No Bluetooth adapter"
            icon: "bluetooth"; iconColor: "#0a84ff"
            enabled: Bt.available
            checked: Bt.on
            onToggled: Bt.toggle()
        }
    }
    Binding { target: Bt; property: "pairing"; value: true }
    Binding { target: Bt.adapter; property: "discovering"; value: Bt.on; when: Bt.on }
    Group {
        visible: Bt.on
        title: "My Devices"
        Repeater {
            model: Bt.devices
            SRow {
                id: dev
                required property var modelData
                label: modelData.name || modelData.address
                sub: modelData.connected ? ("Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "")) : "Not Connected"
                icon: Bt.icon(modelData); iconColor: modelData.connected ? "#0a84ff" : "#8e8e93"
                Row {
                    spacing: 6
                    SButton { text: Bt.busy(dev.modelData) || (dev.modelData.connected ? "Disconnect" : "Connect"); onClicked: Bt.press(dev.modelData) }
                    SButton { text: "Forget"; onClicked: dev.modelData.forget() }
                }
            }
        }
    }
    Group {
        visible: Bt.on
        title: "Nearby Devices"
        Repeater {
            model: Bt.all.filter(d => !d.paired && !d.connected && d.name)
            SRow {
                id: nd
                required property var modelData
                label: modelData.name
                icon: Bt.icon(modelData); iconColor: "#8e8e93"
                SButton { text: nd.modelData.pairing ? "Pairing…" : "Connect"; onClicked: nd.modelData.pair() }
            }
        }
    }
}
