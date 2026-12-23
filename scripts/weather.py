#!/usr/bin/env python3
"""The weather where you are, for the menu bar and the widgets: Open-Meteo's answer as JSON, with "place" added.
Shares its cache with the Weather app (apps/suite/qml/Weather.qml), so both always show the same."""
import json, os, sys, time, urllib.request
D = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "macos-rice/weather"); os.makedirs(D, exist_ok=True)
def get(u):
    with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"}), timeout=15) as r: return json.load(r)
def cached(name, age):
    f = os.path.join(D, name + ".json")
    try:
        if time.time() - os.path.getmtime(f) < age: return json.load(open(f))
    except (OSError, ValueError): pass
def keep(name, j):
    f = os.path.join(D, name + ".json"); json.dump(j, open(f + ".new", "w")); os.replace(f + ".new", f)
here = cached("here", 6 * 3600)
if not here:
    try:
        a = get("https://wttr.in/?format=j1")["nearest_area"][0]; here = {"name": a["areaName"][0]["value"], "lat": float(a["latitude"]), "lon": float(a["longitude"])}; keep("here", here)
    except Exception:
        here = cached("here", 1e12)
        if not here: sys.exit("where are we?")
key = f"at-{here['lat']:.2f}_{here['lon']:.2f}"; j = cached(key, 600)
if not j:
    P = f"latitude={here['lat']}&longitude={here['lon']}&timezone=auto"
    try:
        j = get("https://api.open-meteo.com/v1/forecast?" + P + "&forecast_days=10&past_days=1&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m"
            "&hourly=temperature_2m,apparent_temperature,dew_point_2m,relative_humidity_2m,precipitation_probability,precipitation,weather_code,visibility,uv_index,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,pressure_msl"
            "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,wind_gusts_10m_max&minutely_15=precipitation&forecast_minutely_15=12")
        try: j["air"] = get("https://air-quality-api.open-meteo.com/v1/air-quality?" + P + "&current=us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide")["current"]
        except Exception: j["air"] = None
        keep(key, j)
    except Exception:
        j = cached(key, 6 * 3600)                 # a few hours old is better than nothing
        if not j: sys.exit("no connection")
j["place"] = here["name"]; print(json.dumps(j))
