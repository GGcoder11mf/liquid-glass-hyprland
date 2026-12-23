import QtQuick
import qs.services
import qs.widgets

// Row with a switch bound to Prefs[key] (or to `checked` + onToggled when key is empty).
SRow {
    id: t
    property string key: ""
    property bool checked: key ? Prefs[key] : false
    signal toggled(bool value)
    Toggle {
        checked: t.checked
        onToggled: v => { if (t.key) Prefs[t.key] = v; t.toggled(v); }
    }
}
