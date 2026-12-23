#!/usr/bin/env python3
"""Share prices for the Stocks widget (Yahoo Finance's public charts).
  stocks.py quote SYMBOL…     one JSON list, in the order asked; a symbol that can't be had is left out
  stocks.py search WORDS      what matches, best first"""
import concurrent.futures as cf, json, os, sys, time, urllib.parse, urllib.request
D = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "macos-rice/stocks"); os.makedirs(D, exist_ok=True)
def get(path):
    for host in ("query1", "query2"):
        try:
            with urllib.request.urlopen(urllib.request.Request(f"https://{host}.finance.yahoo.com{path}", headers={"User-Agent": "Mozilla/5.0"}), timeout=10) as r: return json.load(r)
        except Exception as e: err = e
    raise err
def quote(s):
    f = os.path.join(D, "".join(c if c.isalnum() or c in "-." else "_" for c in s) + ".json")
    try: old = json.load(open(f))
    except (OSError, ValueError): old = None
    if old and time.time() - old["at"] < (55 if old["open"] else 600): return old
    try:
        r = get(f"/v8/finance/chart/{urllib.parse.quote(s)}?range=1d&interval=5m")["chart"]["result"][0]; m = r["meta"]; t = m["currentTradingPeriod"]["regular"]
        c = [round(x, 4) for x in (r["indicators"]["quote"][0].get("close") or []) if x is not None]
        prev = m.get("chartPreviousClose") or m.get("previousClose") or m["regularMarketPrice"]
        if m.get("regularMarketChangePercent") is not None and m.get("instrumentType") != "CRYPTOCURRENCY": prev = m["regularMarketPrice"] / (1 + m["regularMarketChangePercent"] / 100)
        name = m.get("shortName") or m.get("longName") or s
        name = name.removeprefix("S&P BSE ") if name.startswith("S&P BSE") else name
        if name.isupper() and len(name) > 6: name = " ".join(w if len(w) < 4 and w not in ("LTD", "INC") else w.capitalize() for w in name.split())
        # how much of the day has gone: the line stops there
        n = max(1, (t["end"] - t["start"]) // 300)
        q = {"sym": s, "name": name, "price": m["regularMarketPrice"], "prev": prev, "cur": m.get("currency") or "", "line": c, "part": min(1, len(c) / n) if n < 400 else 1,
             "open": t["start"] <= time.time() < t["end"], "when": m["regularMarketTime"], "at": time.time()}
        json.dump(q, open(f + ".new", "w")); os.replace(f + ".new", f); return q
    except Exception: return old
if __name__ == "__main__":
    if sys.argv[1] == "search":
        l = get("/v1/finance/search?newsCount=0&quotesCount=8&q=" + urllib.parse.quote(" ".join(sys.argv[2:])))["quotes"]
        print(json.dumps([{"sym": q["symbol"], "name": q.get("shortname") or q.get("longname") or q["symbol"], "where": q.get("exchDisp", ""), "kind": q.get("typeDisp") or q.get("quoteType", "")} for q in l if q.get("symbol")]))
    else:
        with cf.ThreadPoolExecutor(4) as p: print(json.dumps([q for q in p.map(quote, sys.argv[2:]) if q]))
