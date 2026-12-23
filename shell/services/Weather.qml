pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The weather where you are (scripts/weather.py: Open-Meteo, shared with the Weather app), every 15 minutes.
Singleton {
    id: root

    property bool ok: false
    property var raw: null
    readonly property string unit: Prefs.fahrenheit ? "F" : "C"
    function deg(c: real): string { return String(Math.round(Prefs.fahrenheit ? c * 1.8 + 32 : c)); }
    readonly property var now: raw?.current ?? null
    readonly property int today: raw ? Math.max(0, raw.daily.time.indexOf(now.time.slice(0, 10))) : 0
    readonly property string temp: raw ? deg(now.temperature_2m) : "--"
    readonly property string feels: raw ? deg(now.apparent_temperature) : "--"
    property string trouble: "Loading weather…"
    readonly property string desc: raw ? name(code, !night) : trouble
    readonly property string location: raw?.place ?? ""
    readonly property string high: raw ? deg(raw.daily.temperature_2m_max[today]) : "--"
    readonly property string low: raw ? deg(raw.daily.temperature_2m_min[today]) : "--"
    readonly property string humidity: raw ? String(now.relative_humidity_2m) : "--"
    readonly property string wind: raw ? Math.round(Prefs.fahrenheit ? now.wind_speed_10m * 0.6214 : now.wind_speed_10m) + (Prefs.fahrenheit ? " mph" : " km/h") : "--"
    readonly property int code: now?.weather_code ?? 0                   // WMO
    readonly property bool night: raw ? now.is_day === 0 : new Date().getHours() < 6 || new Date().getHours() >= 20
    readonly property var sun: raw ? [clock(raw.daily.sunrise[today]), clock(raw.daily.sunset[today])] : ["", ""]
    // every third hour of today: [{ time, temp, code }]
    readonly property var hourly: { if (!raw) return []; const o = [], i = raw.hourly.time.findIndex(t => t.slice(0, 10) === now.time.slice(0, 10)); for (let k = i; k < i + 24; k += 3) if (raw.hourly.temperature_2m[k] !== null) o.push({ time: raw.hourly.time[k].slice(11), temp: deg(raw.hourly.temperature_2m[k]), code: raw.hourly.weather_code[k] }); return o; }
    // today and the next two: [{ date, high, low, code, rain }]
    readonly property var days: raw ? raw.daily.time.slice(today, today + 3).map((t, i) => ({ date: t, high: Number(deg(raw.daily.temperature_2m_max[today + i])), low: Number(deg(raw.daily.temperature_2m_min[today + i])), code: raw.daily.weather_code[today + i], rain: raw.daily.precipitation_probability_max[today + i] ?? 0 })) : []

    function clock(s: string): string { const h = Number(s.slice(11, 13)), m = s.slice(14, 16); return Prefs.clock24h ? s.slice(11, 16) : (h % 12 || 12) + ":" + m + (h < 12 ? " AM" : " PM"); }
    function name(c: int, day: bool): string {
        return c === 0 ? (day ? "Sunny" : "Clear") : c === 1 ? (day ? "Mostly Sunny" : "Mostly Clear") : c === 2 ? "Partly Cloudy" : c === 3 ? "Cloudy" : c < 50 ? "Fog" : c < 60 ? "Drizzle" : c < 70 ? (c === 61 ? "Light Rain" : c === 65 ? "Heavy Rain" : c >= 66 ? "Freezing Rain" : "Rain")
            : c < 80 ? (c === 71 ? "Light Snow" : c === 75 ? "Heavy Snow" : "Snow") : c < 85 ? "Showers" : c < 90 ? "Snow Showers" : "Thunderstorm";
    }
    function icon(c: int, night: bool): string {
        return c <= 1 ? (night ? "clear_night" : "sunny") : c === 2 ? (night ? "partly_cloudy_night" : "partly_cloudy_day") : c === 3 ? "cloud" : c < 50 ? "foggy" : c >= 95 ? "thunderstorm" : c >= 71 && c <= 77 || c === 85 || c === 86 ? "weather_snowy" : "rainy";
    }
    readonly property string currentIcon: icon(code, night)
    function open(): void { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-suite", "weather", "here"]); }

    Timer { id: tick; interval: root.raw ? 15 * 60000 : 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: proc.running = true }
    Process {
        id: proc
        command: ["python3", Quickshell.shellPath("../scripts/weather.py")]
        stdout: StdioCollector { onStreamFinished: { try { if (text) { root.raw = JSON.parse(text); root.ok = true; } } catch (e) { console.warn("weather: " + e); } } }
        onExited: c => { if (c !== 0 && !root.raw) root.trouble = "Weather unavailable"; }
    }
}
