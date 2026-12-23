import QtQuick
import Kit
Item {
    id: c
    property bool active: false
    property var menu
    property int cat: Os.setting("cat", 0)
    property var rates: ({})
    property string rateDate: ""
    // factor to the base unit, or [factor, offset]
    readonly property var cats: [
        { n: "Length", i: "straighten", u: { "Millimetres": 0.001, "Centimetres": 0.01, "Metres": 1, "Kilometres": 1000, "Inches": 0.0254, "Feet": 0.3048, "Yards": 0.9144, "Miles": 1609.344, "Nautical miles": 1852, "Light-years": 9460730472580800, "Micrometres": 1e-6, "Nanometres": 1e-9 }, d: ["Feet", "Metres"] },
        { n: "Weight", i: "weight", u: { "Milligrams": 1e-6, "Grams": 0.001, "Kilograms": 1, "Tonnes": 1000, "Ounces": 0.028349523125, "Pounds": 0.45359237, "Stone": 6.35029318, "US tons": 907.18474, "Carats": 0.0002, "Tolas": 0.0116638038 }, d: ["Pounds", "Kilograms"] },
        { n: "Temperature", i: "device_thermostat", u: { "Celsius": [1, 273.15], "Fahrenheit": [5 / 9, 459.67 * 5 / 9], "Kelvin": [1, 0] }, d: ["Fahrenheit", "Celsius"] },
        { n: "Area", i: "crop_square", u: { "Square centimetres": 1e-4, "Square metres": 1, "Hectares": 1e4, "Square kilometres": 1e6, "Square inches": 0.00064516, "Square feet": 0.09290304, "Square yards": 0.83612736, "Acres": 4046.8564224, "Square miles": 2589988.110336 }, d: ["Square feet", "Square metres"] },
        { n: "Volume", i: "water_drop", u: { "Millilitres": 0.001, "Litres": 1, "Cubic metres": 1000, "Teaspoons (US)": 0.00492892159375, "Tablespoons (US)": 0.01478676478125, "Cups (US)": 0.2365882365, "Fluid ounces (US)": 0.0295735295625, "Pints (US)": 0.473176473, "Gallons (US)": 3.785411784, "Pints (UK)": 0.56826125, "Gallons (UK)": 4.54609 }, d: ["Cups (US)", "Millilitres"] },
        { n: "Speed", i: "speed", u: { "Metres per second": 1, "Kilometres per hour": 1 / 3.6, "Miles per hour": 0.44704, "Knots": 1852 / 3600, "Feet per second": 0.3048, "Mach (sea level)": 340.29 }, d: ["Miles per hour", "Kilometres per hour"] },
        { n: "Time", i: "schedule", u: { "Milliseconds": 0.001, "Seconds": 1, "Minutes": 60, "Hours": 3600, "Days": 86400, "Weeks": 604800, "Months (average)": 2629746, "Years (average)": 31556952 }, d: ["Hours", "Minutes"] },
        { n: "Data", i: "database", u: { "Bits": 0.125, "Bytes": 1, "Kilobytes": 1e3, "Megabytes": 1e6, "Gigabytes": 1e9, "Terabytes": 1e12, "Kibibytes": 1024, "Mebibytes": 1048576, "Gibibytes": 1073741824, "Tebibytes": 1099511627776 }, d: ["Gigabytes", "Gibibytes"] },
        { n: "Energy", i: "bolt", u: { "Joules": 1, "Kilojoules": 1000, "Calories": 4.184, "Kilocalories": 4184, "Watt-hours": 3600, "Kilowatt-hours": 3.6e6, "Electronvolts": 1.602176634e-19, "BTU": 1055.05585262 }, d: ["Kilocalories", "Kilojoules"] },
        { n: "Power", i: "power", u: { "Watts": 1, "Kilowatts": 1000, "Horsepower (metric)": 735.49875, "Horsepower (US)": 745.6998715822702, "BTU per hour": 0.2930710701722222 }, d: ["Horsepower (metric)", "Kilowatts"] },
        { n: "Pressure", i: "compress", u: { "Pascals": 1, "Kilopascals": 1000, "Bar": 1e5, "Atmospheres": 101325, "PSI": 6894.757293168, "mmHg": 133.322387415 }, d: ["PSI", "Bar"] },
        { n: "Angle", i: "square_foot", u: { "Degrees": 1, "Radians": 180 / Math.PI, "Gradians": 0.9, "Arcminutes": 1 / 60, "Turns": 360 }, d: ["Degrees", "Radians"] },
        { n: "Fuel", i: "local_gas_station", u: { "Kilometres per litre": 1, "Litres per 100 km": "inv", "Miles per gallon (US)": 0.425143707430272, "Miles per gallon (UK)": 0.354006189934647 }, d: ["Miles per gallon (US)", "Litres per 100 km"] },
        { n: "Currency", i: "payments", u: rates, d: ["USD", "EUR"], cur: true }]
    readonly property var g: cats[cat]
    readonly property var units: Object.keys(g.u).sort(g.cur ? undefined : () => 0)
    property string a: ""
    property string b: ""
    property bool upper: true                // which side was typed in
    function base(v, u) { const f = g.u[u]; if (g.cur) return v / f; if (f === "inv") return 100 / v; return Array.isArray(f) ? v * f[0] + f[1] : v * f; }
    function from(v, u) { const f = g.u[u]; if (g.cur) return v * f; if (f === "inv") return 100 / v; return Array.isArray(f) ? (v - f[1]) / f[0] : v / f; }
    function run() { if (!a || !b || g.u[a] === undefined || g.u[b] === undefined) return; const src = upper ? fa : fb, dst = upper ? fb : fa; if (src.text.trim() === "") { dst.text = ""; return; } const r = Sys.calc(src.text, true, 0, "0", {}); dst.text = r.ok ? Sys.num(from(base(r.value, upper ? a : b), upper ? b : a), g.cur ? 8 : 10) : "—"; }
    onCatChanged: { Os.setSetting("cat", cat); init(); }
    function take() { fa.input.forceActiveFocus(); fa.input.selectAll(); }
    onActiveChanged: if (active) { init(); Qt.callLater(take); }
    onRatesChanged: Qt.callLater(() => { if (g && g.cur) init(); })
    function init() { if (g.cur && !rateDate) Sys.rates(); const s = Os.setting("units" + cat, g.d); a = g.u[s[0]] !== undefined ? s[0] : units[0] ?? ""; b = g.u[s[1]] !== undefined ? s[1] : units[1] ?? ""; if (fa.text === "") fa.text = "1"; upper = true; run(); }
    function choose(btn, first) { menu.popupAt(btn, units.map(u => ({ text: label(u), checked: (first ? a : b) === u, action: () => { if (first) { if (u === b) b = a; a = u; } else { if (u === a) a = b; b = u; } Os.setSetting("units" + cat, [a, b]); run(); } }))); }
    readonly property var curNames: ({ USD: "US dollar", EUR: "Euro", GBP: "British pound", JPY: "Japanese yen", INR: "Indian rupee", CNY: "Chinese yuan", AUD: "Australian dollar", CAD: "Canadian dollar", CHF: "Swiss franc", SEK: "Swedish krona", NOK: "Norwegian krone", DKK: "Danish krone", NZD: "New Zealand dollar", SGD: "Singapore dollar", HKD: "Hong Kong dollar", KRW: "South Korean won", BRL: "Brazilian real", MXN: "Mexican peso", ZAR: "South African rand", TRY: "Turkish lira", PLN: "Polish złoty", THB: "Thai baht", IDR: "Indonesian rupiah", ILS: "Israeli shekel", PHP: "Philippine peso", MYR: "Malaysian ringgit", CZK: "Czech koruna", HUF: "Hungarian forint", RON: "Romanian leu", ISK: "Icelandic króna", BGN: "Bulgarian lev" })
    function label(u) { return g.cur && u ? `${u} — ${curNames[u] ?? u}` : u; }
    Connections { target: Sys; function onRatesReady(r, d) { c.rates = r; c.rateDate = d; } }
    Column {
        x: 12; y: 6; width: 142; spacing: 1
        Repeater { model: c.cats; SideRow { required property var modelData; required property int index; height: 26; icon: modelData.i; text: modelData.n; tint: "#ff9f0a"; activeColor: "#ff9f0a"; active: c.cat === index; onClicked: { c.cat = index; fa.input.forceActiveFocus(); } } }
    }
    Column {
        x: 170; y: 22; width: parent.width - x - 18; spacing: 10; visible: c.units.length > 1
        component U: Hover { id: u; property string t; width: parent.width; height: 30; color: hovered ? Theme.fillHover : Theme.fill; Txt { x: 10; width: parent.width - 34; anchors.verticalCenter: parent.verticalCenter; text: u.t } Sym { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } text: "unfold_more"; size: 16; color: Theme.text2 } }
        component N: Field { width: parent.width; height: 46; input.font.pixelSize: 24; input.horizontalAlignment: TextInput.AlignRight }
        U { id: ua; t: c.label(c.a); onClicked: c.choose(ua, true) }
        N { id: fa; onTextChanged: if (input.activeFocus) { c.upper = true; c.run(); } }
        Item { width: parent.width; height: 30; IconBtn { anchors.centerIn: parent; icon: "swap_vert"; tip: "Swap"; onClicked: { const t = c.a; c.a = c.b; c.b = t; Os.setSetting("units" + c.cat, [c.a, c.b]); c.run(); } } }
        U { id: ub; t: c.label(c.b); onClicked: c.choose(ub, false) }
        N { id: fb; onTextChanged: if (input.activeFocus) { c.upper = false; c.run(); } }
        Txt { width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 11; color: Theme.text3; text: c.g.cur ? `European Central Bank reference rates, ${c.rateDate}` : "You can type a calculation, like 12*3" }
    }
    Txt { x: 170; y: 40; visible: c.units.length < 2; text: "Getting exchange rates…"; color: Theme.text2 }
}
