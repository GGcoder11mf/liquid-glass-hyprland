import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Component.onCompleted: Net.scan()
    Group {
        title: "Network"
        SRow {
            visible: Net.wired
            label: "Ethernet"; sub: Net.wiredName ? "Connected · " + Net.wiredName : "Connected"
            icon: "lan"; iconColor: "#0a84ff"
            Rectangle { width: 8; height: 8; radius: 4; color: Theme.green }
        }
        SToggle {
            visible: Net.hasWifi
            label: "Wi-Fi"; sub: Net.wifiLabel
            icon: "wifi"; iconColor: "#0a84ff"
            checked: Net.wifiOn
            onToggled: v => Net.setWifi(v)
        }
    }
    Group {
        visible: Net.hasWifi && Net.wifiOn
        title: Net.scanning ? "Known & nearby networks · scanning…" : "Known & nearby networks"
        Repeater {
            model: Net.networks
            SRow {
                id: nr
                required property var modelData
                label: modelData.ssid
                sub: modelData.active ? "Connected" : (modelData.secure ? "Secured" : "Open")
                icon: modelData.signal > 66 ? "wifi" : modelData.signal > 33 ? "wifi_2_bar" : "wifi_1_bar"
                iconColor: modelData.active ? "#0a84ff" : "#8e8e93"
                Row {
                    spacing: 8
                    Sym { visible: nr.modelData.secure; text: "lock"; size: 15; color: Theme.text2; anchors.verticalCenter: parent.verticalCenter }
                    SButton {
                        text: nr.modelData.active ? "Disconnect" : "Connect"
                        onClicked: nr.modelData.active ? Net.disconnect() : Net.connect(nr.modelData.ssid)
                    }
                }
            }
        }
        SRow { label: "Scan again"; SButton { text: "Scan"; onClicked: Net.scan() } }
    }
    Group {
        SRow { label: "Advanced network settings"; sub: "VPN, IP addresses, DNS, proxies"; SButton { text: "Open…"; onClicked: Shell.run("command -v nm-connection-editor >/dev/null && nm-connection-editor || foot -e nmtui") } }
    }
}
