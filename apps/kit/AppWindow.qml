import QtQuick
import QtQuick.Window
// Frameless translucent window; Hyprland gives it the rounded lens, shadow and resize borders.
Window {
    id: w
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    minimumWidth: 560; minimumHeight: 360
}
