import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Zoom"
        footer: "⌥⌘= zooms in, ⌥⌘− out, ⌥⌘0 switches between the two. Or hold ⌃⌘ and scroll."
        SToggle { label: "Zoom the screen with shortcuts and the wheel"; icon: "zoom_in"; key: "zoomKeys" }
    }
    Group {
        title: "Display"
        SToggle { label: "Increase contrast"; sub: "Stronger text, lines and edges, less see-through glass"; icon: "contrast"; key: "contrast" }
        SToggle { label: "Reduce transparency"; sub: "Make glass opaque"; icon: "opacity"; key: "reduceTransparency" }
        SToggle { label: "Reduce motion"; sub: "Fade instead of moving"; icon: "motion_photos_off"; key: "reduceMotion" }
        SSlider { label: "Pointer size"; icon: "arrow_selector_tool"; key: "pointerSize"; from: 24; to: 96; step: 8; fmt: v => v <= 24 ? "Normal" : (v / 24).toFixed(1) + "×" }
    }
    Group {
        title: "Colour Filters"
        footer: "The filters for colour blindness move the colours that look alike apart."
        SToggle { label: "Invert colours"; icon: "invert_colors"; key: "invertColors" }
        SChoice { label: "Colour filter"; icon: "palette"; key: "colorFilter"; options: [{ value: "", label: "Off" }, { value: "gray", label: "Greyscale" }, { value: "protan", label: "Red/Green (Protanopia)" }, { value: "deutan", label: "Green/Red (Deuteranopia)" }, { value: "tritan", label: "Blue/Yellow (Tritanopia)" }] }
        SSlider { label: "Intensity"; enabled: Prefs.colorFilter !== ""; key: "colorFilterAmount"; from: 0.1; to: 1; step: 0.05; fmt: v => Math.round(v * 100) + " %" }
        Item {
            width: parent.width; height: 34
            Row {
                anchors.centerIn: parent; spacing: 6
                Repeater { model: ["#ff3b30", "#ff9500", "#ffcc00", "#28cd41", "#32ade6", "#007aff", "#5856d6", "#af52de", "#a2845e", "#8e8e93"]; Rectangle { required property string modelData; width: 30; height: 16; radius: 5; color: modelData } }
            }
        }
    }
    Group {
        title: "Speech"
        footer: "⌥⎋ reads the selected text, and stops again. The voice runs on this computer."
        SSlider { label: "Speaking rate"; icon: "text_to_speech"; key: "voiceRate"; from: 0.6; to: 2; step: 0.1; fmt: v => v.toFixed(1) + "×" }
        SRow { label: "Try the voice"; SButton { text: Words.speaking ? "Stop" : "Play"; onClicked: Words.say("This is how selected text sounds. You can change the speed above.") } }
    }
    Group {
        title: "Background Sounds"
        footer: "Masks what is going on around you. Also in Control Centre (Edit Controls)."
        SToggle { label: "Background sounds"; icon: "spa"; key: "ambience" }
        SChoice { label: "Sound"; key: "ambienceSound"; options: Ambience.sounds.map(s => ({ value: s.id, label: s.name })) }
        SSlider { label: "Volume"; key: "ambienceVolume"; from: 0.05; to: 1; step: 0.05; fmt: v => Math.round(v * 100) + " %" }
        SToggle { label: "Pause while music or a video plays"; key: "ambiencePause" }
    }
    Group {
        title: "Keyboard"
        footer: "Press ⇧ ⌃ ⌥ or ⌘ and let go: it stays down for the next key. Press it twice to keep it down, Esc lets go. The on-screen keyboard types with your own layout; drag it by its top, resize it at the corner. Alt + Win + F5 shows and hides it."
        SToggle { label: "Sticky Keys"; sub: "Press the keys of a shortcut one after the other"; icon: "keyboard_command_key"; key: "stickyKeys" }
        SToggle { label: "On-screen keyboard"; sub: "Type and use shortcuts with the mouse"; icon: "keyboard"; key: "keyPanel" }
    }
}
