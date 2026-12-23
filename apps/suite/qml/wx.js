.pragma library
// Weather codes (WMO), units and the wording of everything the Weather app says.
const NAMES = { 0: "Clear", 1: "Mostly Clear", 2: "Partly Cloudy", 3: "Cloudy", 45: "Fog", 48: "Freezing Fog", 51: "Light Drizzle", 53: "Drizzle", 55: "Heavy Drizzle", 56: "Freezing Drizzle", 57: "Freezing Drizzle",
    61: "Light Rain", 63: "Rain", 65: "Heavy Rain", 66: "Freezing Rain", 67: "Freezing Rain", 71: "Light Snow", 73: "Snow", 75: "Heavy Snow", 77: "Snow Grains", 80: "Showers", 81: "Showers", 82: "Heavy Showers", 85: "Snow Showers", 86: "Heavy Snow Showers", 95: "Thunderstorm", 96: "Thunderstorm with Hail", 99: "Thunderstorm with Hail" };
function name(c, day) { return c === 0 && day ? "Sunny" : c === 1 && day ? "Mostly Sunny" : NAMES[c] ?? "–"; }
function icon(c, day) {
    if (c <= 1) return day ? "sunny" : "clear_night";
    if (c === 2) return day ? "partly_cloudy_day" : "partly_cloudy_night";
    if (c === 3) return "cloud";
    if (c < 50) return "foggy";
    if (c >= 95) return "thunderstorm";
    if (c >= 71 && c <= 77 || c === 85 || c === 86) return "weather_snowy";
    return "rainy";
}
function tint(c, day, dark) { const i = icon(c, day); return i === "sunny" || i === "partly_cloudy_day" ? "#ffcc33" : i === "rainy" || i === "weather_snowy" ? (dark ? "#7cc4ff" : "#2f8fe8") : i === "thunderstorm" ? "#c79bff" : i === "clear_night" || i === "partly_cloudy_night" ? (dark ? "#dfe6ff" : "#5b6cb8") : dark ? "#d3dae4" : "#6b7785"; }
// what falls, for the moving sky
function falls(c) { return icon(c, true) === "rainy" || c >= 95 ? { rain: [55, 65, 82, 95, 96, 99].includes(c) ? 1 : [51, 61, 80].includes(c) ? 0.3 : 0.6, snow: 0 } : icon(c, true) === "weather_snowy" ? { rain: 0, snow: [75, 86].includes(c) ? 1 : 0.55 } : { rain: 0, snow: 0 }; }
// top and bottom colour of the sky
function sky(c, day) {
    const k = icon(c, day);
    if (!day) return k === "clear_night" || k === "partly_cloudy_night" ? ["#0b1640", "#33407a"] : ["#1a2132", "#3a4458"];
    return k === "sunny" ? ["#2f7fe0", "#8cc7f5"] : k === "partly_cloudy_day" ? ["#4a86c8", "#a9c8e2"] : k === "rainy" || k === "thunderstorm" ? ["#3c4f68", "#76899f"] : k === "weather_snowy" ? ["#7f98b5", "#cfdcea"] : ["#6d8199", "#a8b6c5"];
}
const COMPASS = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"];
function compass(d) { return COMPASS[Math.round(d / 22.5) % 16]; }
function temp(c, f) { return Math.round(f ? c * 9 / 5 + 32 : c); }
function speed(k, f) { return Math.round(f ? k * 0.6214 : k); }
function speedUnit(f) { return f ? "mph" : "km/h"; }
function rain(mm, f) { return f ? (mm / 25.4).toFixed(mm < 2.5 ? 2 : 1) + "″" : (mm < 10 ? +mm.toFixed(1) : Math.round(mm)) + " mm"; }
function uv(v) { return v < 3 ? "Low" : v < 6 ? "Moderate" : v < 8 ? "High" : v < 11 ? "Very High" : "Extreme"; }
function air(v) { return v <= 50 ? "Good" : v <= 100 ? "Moderate" : v <= 150 ? "Unhealthy for Sensitive Groups" : v <= 200 ? "Unhealthy" : v <= 300 ? "Very Unhealthy" : "Hazardous"; }
function airNote(v) { return v <= 50 ? "The air is clean." : v <= 100 ? "Fine for most people." : v <= 150 ? "If you have asthma, take it easier outdoors." : v <= 200 ? "Shorten hard exercise outdoors." : v <= 300 ? "Better to stay indoors." : "Stay indoors and keep the windows shut."; }
function clock(s, h24, short) { const h = +s.slice(11, 13), m = s.slice(14, 16); return h24 ? String(h).padStart(2, "0") + ":" + m : (h % 12 || 12) + (short ? "" : ":" + m) + (h < 12 ? " AM" : " PM"); }
function weekday(d, long) { return new Date(d + "T12:00").toLocaleDateString(Qt.locale("en_US"), long ? "dddd" : "ddd"); }
// one place's answer → what the views need
function digest(j) {
    const c = j.current, H = j.hourly, D = j.daily, hour = c.time.slice(0, 13), today = c.time.slice(0, 10), at = Math.max(0, H.time.findIndex(t => t.slice(0, 13) === hour)), d0 = Math.max(0, D.time.indexOf(today));
    const hours = H.time.map((t, i) => ({ t: t, temp: H.temperature_2m[i], feels: H.apparent_temperature[i], dew: H.dew_point_2m[i], hum: H.relative_humidity_2m[i], pop: H.precipitation_probability[i] ?? 0, rain: H.precipitation[i] ?? 0,
        code: H.weather_code[i], vis: H.visibility[i], uv: H.uv_index[i] ?? 0, day: H.is_day[i] === 1, wind: H.wind_speed_10m[i], dir: H.wind_direction_10m[i], gust: H.wind_gusts_10m[i], press: H.pressure_msl[i] })).filter(h => h.temp !== null);
    const days = D.time.map((t, i) => ({ d: t, code: D.weather_code[i], hi: D.temperature_2m_max[i], lo: D.temperature_2m_min[i], rise: D.sunrise[i], set: D.sunset[i], uv: D.uv_index_max[i] ?? 0, rain: D.precipitation_sum[i] ?? 0, pop: D.precipitation_probability_max[i] ?? 0, wind: D.wind_speed_10m_max[i], gust: D.wind_gusts_10m_max[i] })).filter(d => d.hi !== null);
    const m = j.minutely_15?.precipitation ?? [];
    return { now: { t: c.time, temp: c.temperature_2m, feels: c.apparent_temperature, hum: c.relative_humidity_2m, code: c.weather_code, day: c.is_day === 1, rain: c.precipitation, cloud: c.cloud_cover, press: c.pressure_msl, wind: c.wind_speed_10m, dir: c.wind_direction_10m, gust: c.wind_gusts_10m },
        off: j.utc_offset_seconds, at: at, hours: hours, days: days.slice(d0), before: days[d0 - 1] ?? null, soon: m };
}
// the sentence on top of the hours
function outlook(w, f, h24) {
    const wet = i => w.soon[i] >= 0.1, n = w.soon.length;
    if (n >= 8) {
        if (wet(0)) { let i = 0; while (i < n && wet(i)) i++; if (i < n) return `Rain stops in about ${i * 15} minutes.`; }
        else { let i = 0; while (i < n && !wet(i)) i++; if (i < n && i > 0) return `Rain starts in about ${i * 15} minutes.`; }
    }
    const next = w.hours.slice(w.at + 1, w.at + 25), now = icon(w.now.code, true), wetNow = ["rainy", "thunderstorm", "weather_snowy"].includes(now);
    const ch = next.find(h => { const k = icon(h.code, true); return ["rainy", "thunderstorm", "weather_snowy"].includes(k) !== wetNow; });
    const gust = Math.max(...next.slice(0, 12).map(h => h.gust ?? 0)), g = gust >= 30 ? ` Gusts up to ${speed(gust, f)} ${speedUnit(f)}.` : "";
    if (ch) return (wetNow ? `Dry from about ${clock(ch.t, h24, true)}.` : `${name(ch.code, ch.day)} expected around ${clock(ch.t, h24, true)}.`) + g;
    return (wetNow ? "Wet for the rest of the day." : `${name(w.now.code, w.now.day)} conditions continue.`) + g;
}
