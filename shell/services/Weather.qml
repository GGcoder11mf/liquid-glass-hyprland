pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// wttr.in (IP-based location), refreshed every 30 min.
Singleton {
    id: root

    property bool ok: false
    readonly property string unit: Prefs.fahrenheit ? "F" : "C"
    onUnitChanged: if (ok) proc.running = true
    property string temp: "--"
    property string feels: "--"
    property string desc: "Loading weather…"
    property string location: ""
    property string high: "--"
    property string low: "--"
    property string humidity: "--"
    property string wind: "--"
    property int code: 113
    property var sun: ["", ""]
    property string uv: ""
    property var hourly: []     // [{ time, temp, code }]
    property var days: []       // [{ date, high, low, code, rain }], today first

    function icon(c: int, night: bool): string {
        if (c === 113) return night ? "clear_night" : "sunny";
        if (c === 116) return night ? "partly_cloudy_night" : "partly_cloudy_day";
        if ([119, 122].includes(c)) return "cloud";
        if ([143, 248, 260].includes(c)) return "foggy";
        if ([200, 386, 389, 392, 395].includes(c)) return "thunderstorm";
        if ([179, 182, 185, 227, 230, 317, 320, 323, 326, 329, 332, 335, 338, 350, 362, 365, 368, 371, 374, 377].includes(c)) return "weather_snowy";
        if ([176, 263, 266, 281, 284, 293, 296, 299, 302, 305, 308, 311, 314, 353, 356, 359].includes(c)) return "rainy";
        return "cloud";
    }
    readonly property bool night: { const h = new Date().getHours(); return h < 6 || h >= 20; }
    readonly property string currentIcon: icon(code, night)

    Timer {
        interval: 30 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: proc.running = true
    }

    Process {
        id: proc
        command: ["curl", "-sf", "--max-time", "15", "https://wttr.in/?format=j1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    const cur = j.current_condition[0], day = j.weather[0];
                    root.temp = cur["temp_" + root.unit];
                    root.feels = cur["FeelsLike" + root.unit];
                    root.desc = cur.weatherDesc[0].value;
                    root.code = Number(cur.weatherCode);
                    root.humidity = cur.humidity;
                    root.wind = cur.windspeedKmph;
                    root.high = day["maxtemp" + root.unit];
                    root.low = day["mintemp" + root.unit];
                    root.location = j.nearest_area?.[0]?.areaName?.[0]?.value ?? "";
                    root.hourly = day.hourly.map(h => ({ time: String(Math.floor(Number(h.time) / 100)).padStart(2, "0") + ":00", temp: h["temp" + root.unit], code: Number(h.weatherCode) }));
                    root.days = j.weather.map(d => ({ date: d.date, high: Number(d["maxtemp" + root.unit]), low: Number(d["mintemp" + root.unit]), code: Number(d.hourly[4]?.weatherCode ?? 113), rain: Math.max(...d.hourly.map(h => Number(h.chanceofrain))) }));
                    root.sun = [day.astronomy?.[0]?.sunrise ?? "", day.astronomy?.[0]?.sunset ?? ""];
                    root.uv = cur.uvIndex ?? "";
                    root.ok = true;
                } catch (e) {
                    root.desc = "Weather unavailable";
                }
            }
        }
    }
}
