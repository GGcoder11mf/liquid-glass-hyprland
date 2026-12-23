pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
    id: root
    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool on: adapter?.enabled ?? false
    // every adapter's devices: with a second Bluetooth dongle the buds may be paired with the other one
    readonly property var all: Bluetooth.devices?.values ?? []
    readonly property var devices: all.filter(d => d.paired || d.connected)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var connected: devices.filter(d => d.connected)
    readonly property bool testing: Quickshell.env("MACOS_TEST") === "1"
    // BlueZ refuses a paired device that connects by itself (buds taken out of their case) unless it is trusted.
    readonly property var untrusted: devices.filter(d => d.paired && !d.trusted && !d.blocked)
    onUntrustedChanged: if (!testing) for (const d of untrusted) d.trusted = true
    // answers pairing questions, and only while the Bluetooth settings are open: nothing can pair behind your back
    property bool pairing: false
    Process { running: root.pairing && root.on && !root.testing; command: ["bt-agent", "-c", "NoInputNoOutput"] }
    function toggle(): void { if (adapter) adapter.enabled = !adapter.enabled; }
    // "" when settled. A click while it is still connecting must not hang up again.
    function busy(d: var): string { return d?.state === BluetoothDeviceState.Connecting ? "Connecting…" : d?.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…" : ""; }
    function press(d: var): void { if (busy(d)) return; if (d.connected) d.disconnect(); else d.connect(); }
    function icon(d: var): string {
        const i = d?.icon ?? "";
        if (i.includes("headset") || i.includes("headphone")) return "headphones";
        if (i.includes("audio")) return "speaker";
        if (i.includes("mouse")) return "mouse";
        if (i.includes("keyboard")) return "keyboard";
        if (i.includes("phone")) return "smartphone";
        if (i.includes("gaming") || i.includes("joystick")) return "sports_esports";
        return "bluetooth";
    }
}
