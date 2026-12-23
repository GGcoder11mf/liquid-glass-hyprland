import QtQuick
import Kit
AppWindow {
    id: w
    visible: true; width: 760; height: 460; title: "Kit"
    Rectangle { x: 200; width: parent.width - 200; height: parent.height; color: Theme.fill }
    Bar { win: w; width: parent.width; height: 48 }
    Lights { win: w; x: 16; y: 18 }
    Column {
        x: 230; y: 80; spacing: 14
        Row { spacing: 8; Btn { text: "Cancel" } Btn { text: "Move"; primary: true } Btn { text: "Delete"; danger: true } Toggle { checked: true; onToggled: v => checked = v; anchors.verticalCenter: parent.verticalCenter } }
        Field { width: 260; icon: "search"; placeholder: "Search"; clearable: true }
        Segmented { options: [{ value: 1, icon: "grid_view" }, { value: 2, icon: "view_list" }, { value: 3, label: "Text" }]; value: 2; onPicked: v => value = v }
        Slide { width: 200; value: 0.4; onMoved: v => value = v }
        Row { IconBtn { icon: "chevron_left" } IconBtn { icon: "chevron_right" } IconBtn { id: more; icon: "more_horiz"; tip: "More"; onClicked: menu.popupAt(more, [{ text: "Open", shortcut: "⌘O", icon: "folder_open" }, { text: "Sort By", icon: "sort", sub: [{ text: "Name", checked: true }, { text: "Size" }] }, { sep: true }, { text: "Move to Trash", icon: "delete", danger: true }]) } }
        Row { spacing: 16; Check { text: "Checked"; checked: true; onToggled: v => checked = v } Check { text: "Off"; onToggled: v => checked = v } Check { text: "Disabled"; checked: true; enabled: false } }
        Btn { text: "Sheet"; onClicked: sh.open = true }
    }
    Menu { id: menu }
    Sheet { id: sh; title: "Rename 3 items"; Txt { text: "Example sheet" } Btn { text: "Done"; primary: true; onClicked: sh.close() } }
}
