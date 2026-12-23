#!/usr/bin/env python3
"""Shortcuts: chains of actions. The Shortcuts app edits them, this runs them.

  shortcuts.py catalog                 JSON: every action there is
  shortcuts.py list                    JSON: the shortcuts, with what is running
  shortcuts.py save                    replaces them with the JSON on stdin
  shortcuts.py run ID|NAME [INPUT]...  runs one; INPUT: text or files. Prints the last result
  shortcuts.py stop ID
  shortcuts.py trigger TYPE [VALUE]    runs what waits for this (automations)
  shortcuts.py apps                    JSON: installed apps
"""
import ast, datetime, fcntl, json, math, operator, os, random, re, shlex, shutil, signal, subprocess, sys, time, urllib.parse, urllib.request

HOME = os.path.expanduser("~"); DATA = os.environ.get("RICE_SHORTCUTS") or HOME + "/.local/share/rice/shortcuts.json"
STATE = os.environ.get("MACOS_STATE") or HOME + "/.local/state/macos"; RUNS = STATE + "/shortcuts"; HERE = os.path.dirname(os.path.realpath(__file__)); TEST = bool(os.environ.get("MACOS_TEST"))
SUITE = os.environ.get("RICE_SUITE") or HOME + "/.local/bin/rice-suite"

# ── the catalogue ── say: the sentence, {x} are its parameters. kinds: text, long, num, pick, app, file, folder, shortcut, focus, var
B, G, O, P, R, T, Y, I, N = "#0a84ff", "#30d158", "#ff9f0a", "#bf5af2", "#ff453a", "#32ade6", "#ffcc00", "#5e5ce6", "#8e8e93"
def a(t, cat, icon, color, name, say, *p, **k): return dict(t=t, cat=cat, icon=icon, color=color, name=name, say=say, p=[dict(zip(("k", "type", "def", "opt"), x)) for x in p], **k)
ONOFF = [["on", "On"], ["off", "Off"], ["toggle", "Toggle"]]
CATALOG = [
    a("app.open", "Apps", "open_in_new", B, "Open App", "Open {app}", ("app", "app", "")),
    a("app.quit", "Apps", "cancel_presentation", R, "Quit App", "Quit {app}", ("app", "app", "")),
    a("open", "Apps", "file_open", B, "Open File or Folder", "Open {file}", ("file", "file", "{Result}")),
    a("url", "Web", "link", B, "Open Website", "Open {url}", ("url", "text", "https://")),
    a("search", "Web", "travel_explore", B, "Search the Web", "Search the web for {q}", ("q", "text", "{Result}")),
    a("fetch", "Web", "cloud_download", T, "Get Web Page", "Get the contents of {url}", ("url", "text", "https://"), out="the text of the page"),
    a("download", "Web", "download", T, "Download File", "Download {url} to {to}", ("url", "text", "https://"), ("to", "folder", "~/Downloads"), out="the file"),
    a("ask", "Asking", "chat_bubble", O, "Ask for Text", "Ask {q} with {d}", ("q", "text", "What should it be?"), ("d", "text", ""), out="the answer"),
    a("choose", "Asking", "checklist", O, "Choose from List", "Choose from the list, asking {q}", ("q", "text", "Which one?"), ("list", "long", "First\nSecond"), out="the chosen line"),
    a("askfile", "Asking", "folder_open", O, "Ask for a File", "Ask for a file: {q}", ("q", "text", "Choose a file"), out="the file"),
    a("alert", "Asking", "announcement", O, "Show Alert", "Show {text}", ("text", "text", "Continue?"), note="Stops here when you choose Cancel"),
    a("show", "Asking", "visibility", O, "Show Result", "Show {text}", ("text", "text", "{Result}")),
    a("notify", "Asking", "notifications", R, "Show Notification", "Show notification {text}", ("text", "text", "{Result}")),
    a("speak", "Asking", "record_voice_over", P, "Speak Text", "Speak {text}", ("text", "text", "{Result}")),
    a("text", "Text", "notes", Y, "Text", "Text", ("text", "long", ""), out="this text"),
    a("replace", "Text", "find_replace", Y, "Replace Text", "Replace {a} with {b}, {re}", ("a", "text", ""), ("b", "text", ""), ("re", "pick", "", [["", "as written"], ["1", "as pattern"]]), out="the new text", takes=1),
    a("case", "Text", "match_case", Y, "Change Case", "Change to {to}", ("to", "pick", "upper", [["upper", "UPPERCASE"], ["lower", "lowercase"], ["title", "Title Case"], ["sentence", "Sentence case"]]), out="the new text", takes=1),
    a("split", "Text", "format_list_bulleted", Y, "Split Text", "Split at {by}", ("by", "pick", "\n", [["\n", "new lines"], [" ", "spaces"], [",", "commas"], ["", "every character"]]), out="a list", takes=1),
    a("join", "Text", "merge", Y, "Combine Text", "Combine with {by}", ("by", "pick", "\n", [["\n", "new lines"], [" ", "spaces"], [", ", "commas"], ["", "nothing"]]), out="one text", takes=1),
    a("match", "Text", "manage_search", Y, "Find in Text", "Find the pattern {re}", ("re", "text", "[0-9]+"), out="what was found", takes=1),
    a("count", "Text", "tag", Y, "Count", "Count {what}", ("what", "pick", "items", [["items", "items"], ["words", "words"], ["chars", "characters"]]), out="the number", takes=1),
    a("clip.get", "Text", "content_paste", N, "Get Clipboard", "Get the clipboard", out="its text"),
    a("clip.set", "Text", "content_copy", N, "Copy to Clipboard", "Copy {text}", ("text", "text", "{Result}")),
    a("ocr", "Text", "document_scanner", N, "Get Text from Picture", "Get the text in {file}", ("file", "file", "{Result}"), out="the text"),
    a("calc", "Numbers", "calculate", O, "Calculate", "Calculate {e}", ("e", "text", "{Result} * 2"), out="the number"),
    a("random", "Numbers", "casino", O, "Random Number", "Random number from {a} to {b}", ("a", "num", 1), ("b", "num", 6), out="the number"),
    a("date", "Numbers", "calendar_today", R, "Format Date", "Date as {f}, {d} days from today", ("f", "pick", "%A %-d %B %Y", [["%A %-d %B %Y", "Friday 1 May 2026"], ["%Y-%m-%d", "2026-05-01"], ["%d/%m/%Y", "01/05/2026"], ["%H:%M", "18:30"], ["%Y-%m-%d %H.%M.%S", "for file names"]]), ("d", "num", 0), out="the date"),
    a("ls", "Files", "folder", B, "Get Files in Folder", "Get {what} in {dir}", ("what", "pick", "all", [["all", "everything"], ["image", "pictures"], ["video", "videos"], ["audio", "music"], ["pdf", "PDFs"], ["new", "the newest file"]]), ("dir", "folder", "~/Downloads"), out="a list of files"),
    a("read", "Files", "description", B, "Read File", "Read {file}", ("file", "file", "{Result}"), out="its text"),
    a("write", "Files", "save", B, "Save to File", "Save {text} to {file}, {how}", ("text", "text", "{Result}"), ("file", "text", "~/Documents/Note.txt"), ("how", "pick", "new", [["new", "never replacing"], ["add", "adding at the end"]]), out="the file"),
    a("mkdir", "Files", "create_new_folder", B, "Make Folder", "Make folder {dir}", ("dir", "text", "~/Documents/New Folder"), out="the folder"),
    a("move", "Files", "drive_file_move", B, "Move Files", "Move {file} to {to}", ("file", "file", "{Result}"), ("to", "folder", "~/Documents"), out="the files"),
    a("copy", "Files", "file_copy", B, "Copy Files", "Copy {file} to {to}", ("file", "file", "{Result}"), ("to", "folder", "~/Documents"), out="the copies"),
    a("rename", "Files", "drive_file_rename_outline", B, "Rename File", "Rename {file} to {name}", ("file", "file", "{Result}"), ("name", "text", "{Date} {Name}"), out="the file"),
    a("trash", "Files", "delete", R, "Move to Trash", "Move {file} to the Trash", ("file", "file", "{Result}")),
    a("zip", "Files", "folder_zip", B, "Make Archive", "Compress {file}", ("file", "file", "{Result}"), out="the archive"),
    a("quick", "Files", "photo_filter", G, "Convert Files", "{how} {file}", ("how", "pick", "jpeg", [["jpeg", "Convert to JPEG"], ["png", "Convert to PNG"], ["webp", "Convert to WebP"], ["half", "Half the size of"], ["left", "Rotate left"], ["right", "Rotate right"], ["clean", "Remove location and camera data from"], ["cutout", "Remove the background of"], ["pdf", "Make a PDF of"], ["merge", "Merge the PDFs"], ["mp3", "Convert to MP3"], ["gif", "Make a GIF of"], ["smaller", "Make a smaller video of"]]), ("file", "file", "{Result}"), out="the new files"),
    a("dark", "Desktop", "contrast", N, "Set Appearance", "Set the appearance to {v}", ("v", "pick", "toggle", [["on", "dark"], ["off", "light"], ["toggle", "the other one"]])),
    a("night", "Desktop", "wb_twilight", O, "Set Night Shift", "Turn Night Shift {v}", ("v", "pick", "on", ONOFF)),
    a("focus", "Desktop", "dark_mode", I, "Set Focus", "Turn on {v}", ("v", "focus", "dnd")),
    a("wall", "Desktop", "wallpaper", T, "Set Wallpaper", "Set the wallpaper to {file}", ("file", "file", "{Result}")),
    a("wall.next", "Desktop", "wallpaper_slideshow", T, "Next Wallpaper", "Show the next wallpaper"),
    a("awake", "Desktop", "coffee", O, "Keep Awake", "Turn Keep Awake {v}", ("v", "pick", "on", ONOFF)),
    a("widget", "Desktop", "toggle_on", N, "Desktop Control", "Use {v}", ("v", "pick", "desktop", [["desktop", "Show Desktop"], ["mission", "Mission Control"], ["apps", "Launchpad"], ["stage", "Stage Manager"], ["tiling", "Tiling"], ["left", "Tile Left"], ["right", "Tile Right"], ["fill", "Fill Screen"], ["shelf", "Shelf"], ["keyboard", "On-Screen Keyboard"], ["note", "Quick Note"]])),
    a("space", "Desktop", "select_window", I, "Go to Desktop", "Go to desktop {n}", ("n", "num", 1)),
    a("shot", "Desktop", "screenshot_monitor", G, "Take Screenshot", "Take a picture of {what}", ("what", "pick", "screen", [["screen", "the screen"], ["area", "an area I choose"]]), out="the picture"),
    a("lock", "Desktop", "lock", N, "Lock Screen", "Lock the screen"),
    a("sleep", "Desktop", "bedtime", I, "Sleep", "Put the computer to sleep"),
    a("saver", "Desktop", "slideshow", I, "Start Screen Saver", "Start the screen saver"),
    a("vol", "Sound & Devices", "volume_up", R, "Set Volume", "Set the volume to {n} %", ("n", "num", 40)),
    a("mute", "Sound & Devices", "volume_off", R, "Set Mute", "Turn mute {v}", ("v", "pick", "toggle", ONOFF)),
    a("media", "Sound & Devices", "play_pause", R, "Control Music", "{v}", ("v", "pick", "play-pause", [["play-pause", "Play or pause"], ["play", "Play"], ["pause", "Pause"], ["next", "Next song"], ["previous", "Previous song"]])),
    a("song", "Sound & Devices", "music_note", R, "Get Current Song", "Get what is playing", out="title and artist"),
    a("ambience", "Sound & Devices", "spa", G, "Background Sounds", "Turn background sounds {v}", ("v", "pick", "on", ONOFF)),
    a("wifi", "Sound & Devices", "wifi", B, "Set Wi-Fi", "Turn Wi-Fi {v}", ("v", "pick", "on", ONOFF[:2])),
    a("bt", "Sound & Devices", "bluetooth", B, "Set Bluetooth", "Turn Bluetooth {v}", ("v", "pick", "on", ONOFF[:2])),
    a("remind", "Time", "task_alt", O, "Add Reminder", "Remind me: {text}", ("text", "text", "Call Sam tomorrow at 9")),
    a("timer", "Time", "timer", O, "Start Timer", "Start a timer for {n} minutes, {name}", ("n", "num", 5), ("name", "text", "Timer")),
    a("wait", "Time", "hourglass_empty", N, "Wait", "Wait {n} seconds", ("n", "num", 1)),
    a("weather", "Time", "partly_cloudy_day", T, "Get Weather", "Get the weather now", out="a sentence"),
    a("if", "Steps", "call_split", N, "If", "If {a} {op} {b}", ("a", "text", "{Result}"), ("op", "pick", "has", [["has", "contains"], ["no", "does not contain"], ["is", "is"], ["not", "is not"], ["empty", "is empty"], ["any", "is not empty"], ["gt", "is more than"], ["lt", "is less than"], ["starts", "starts with"], ["ends", "ends with"]]), ("b", "text", ""), block="if"),
    a("repeat", "Steps", "repeat", N, "Repeat", "Repeat {n} times", ("n", "num", 3), block="repeat", note="{Number} counts the rounds"),
    a("each", "Steps", "low_priority", N, "Repeat with Each", "Repeat with each item", block="each", takes=1, note="{Item} is the current one"),
    a("else", "Steps", "alt_route", N, "Otherwise", "Otherwise", hidden=1), a("end", "Steps", "keyboard_return", N, "End", "End", hidden=1),
    a("var", "Steps", "data_object", N, "Set Variable", "Remember the result as {name}", ("name", "text", "Text"), note="Use it later as {Text}", takes=1),
    a("get", "Steps", "playlist_play", N, "Get Item from List", "Get the {n} item", ("n", "pick", "first", [["first", "first"], ["last", "last"], ["random", "random"]]), out="the item", takes=1),
    a("sc", "Steps", "layers", P, "Run Shortcut", "Run {id}", ("id", "shortcut", ""), out="its result"),
    a("sh", "Steps", "terminal", N, "Run Shell Script", "Run Shell Script", ("text", "long", ""), out="what it prints", note="$1, $2 … and the standard input are the result so far"),
    a("note", "Steps", "sticky_note_2", Y, "Comment", "Comment", ("text", "long", "")),
    a("stop", "Steps", "stop_circle", R, "Stop", "Stop here"),
]
KIND = {x["t"]: x for x in CATALOG}
EXT = {"image": "jpg jpeg png webp gif avif heic bmp tiff svg", "video": "mp4 mkv webm mov avi m4v", "audio": "mp3 flac wav m4a ogg opus aac", "pdf": "pdf"}


class Fail(Exception): pass
class Halt(Exception): pass


def load():
    try:
        with open(DATA) as f: d = json.load(f)
    except FileNotFoundError: d = {}
    except ValueError: raise Fail("The shortcuts file cannot be read.")
    d.setdefault("list", []); d.setdefault("auto", []); return d


def write(p, s):
    os.makedirs(os.path.dirname(p), exist_ok=True); t = f"{p}.{os.getpid()}"
    with open(t, "w") as f: f.write(s)
    os.replace(t, p)


def save(text):
    d = json.loads(text)
    if not isinstance(d.get("list"), list) or not isinstance(d.get("auto", []), list) or not all(isinstance(s.get("steps"), list) and s.get("id") for s in d["list"]): raise Fail("That is not a list of shortcuts.")
    if os.path.exists(DATA): shutil.copy2(DATA, DATA + ".bak")
    write(DATA, json.dumps(d, ensure_ascii=False, indent=1))


def state(i):
    try:
        with open(f"{RUNS}/{re.sub('[^A-Za-z0-9_-]', '', i)}.json") as f: j = json.load(f)
        if j.get("on") and "shortcuts.py" not in open(f"/proc/{j['pid']}/cmdline").read(): j["on"] = False
        return j
    except (OSError, ValueError, KeyError):
        return {}


# ── helpers ──
def flat(v): return "\n".join(v) if isinstance(v, list) else str(v)
def items(v): return [x for x in (v if isinstance(v, list) else str(v).split("\n")) if x != ""]
def full(p): return os.path.abspath(os.path.expanduser(p.removeprefix("file://") if not p.startswith("file://") else urllib.parse.unquote(p[7:])))
def paths(v):
    l = [full(x.strip()) for x in items(v)]
    if not l: raise Fail("There is no file to work with.")
    for p in l:
        if not os.path.lexists(p): raise Fail(f"“{os.path.basename(p) or p}” is not there.")
    return l
def free(p):
    b, x = os.path.splitext(p); b, x = (p, "") if os.path.isdir(p) else (b, x); q, n = p, 2
    while os.path.lexists(q): q = f"{b} {n}{x}"; n += 1
    return q
def number(s):
    s = str(s).strip().replace(",", "")
    try: v = float(s)
    except ValueError: raise Fail(f"“{s[:40]}” is not a number.")
    if not math.isfinite(v): raise Fail("That number is too large.")
    return v
def neat(v): return str(int(v)) if float(v).is_integer() and abs(v) < 1e15 else f"{v:.10g}"
OPS = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv, ast.FloorDiv: operator.floordiv, ast.Mod: operator.mod, ast.USub: operator.neg, ast.UAdd: operator.pos}
FUN = {"sqrt": math.sqrt, "round": round, "abs": abs, "min": min, "max": max, "floor": math.floor, "ceil": math.ceil, "sin": math.sin, "cos": math.cos, "log": math.log10, "ln": math.log}
def calc(s):
    def go(n):
        if isinstance(n, ast.Expression): return go(n.body)
        if isinstance(n, ast.Constant) and type(n.value) in (int, float): return n.value
        if isinstance(n, ast.UnaryOp) and type(n.op) in OPS: return OPS[type(n.op)](go(n.operand))
        if isinstance(n, ast.BinOp) and isinstance(n.op, ast.Pow):
            x, y = go(n.left), go(n.right)
            if abs(y) > 1000: raise Fail("That number is too large.")
            return float(x) ** y
        if isinstance(n, ast.BinOp) and type(n.op) in OPS: return OPS[type(n.op)](go(n.left), go(n.right))
        if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in FUN and not n.keywords: return FUN[n.func.id](*map(go, n.args))
        if isinstance(n, ast.Name) and n.id == "pi": return math.pi
        raise Fail(f"“{s[:60]}” cannot be calculated.")
    try: return neat(go(ast.parse(re.sub(r"(?<=\d),(?=\d{3})", "", s).replace("×", "*").replace("÷", "/").replace("−", "-").replace("^", "**").strip(), mode="eval")))
    except ZeroDivisionError: raise Fail("Nothing can be divided by zero.")
    except (SyntaxError, ValueError, OverflowError, TypeError, RecursionError): raise Fail(f"“{s[:60]}” cannot be calculated.")


class Run:
    def __init__(self, sc, given, depth=0, top=None):
        self.sc = sc; self.v = {"Input": given, "Result": given}; self.depth = depth; self.top = top or self; self.t0 = time.time(); self.shown = False; self.child = None; self.stopped = False
    # outside world; in the test desktop only written down
    def ipc(self, *x):
        if TEST:
            with open(STATE + "/shortcuts.log", "a") as f: f.write(json.dumps(["ipc", *x]) + "\n")
            return ""
        r = subprocess.run(["qs", "-p", HERE + "/../shell", "ipc", "call", *x], capture_output=True, text=True, timeout=8)
        if r.returncode: raise Fail("The desktop did not answer.")
        return r.stdout.strip()
    def sys(self, *x):
        if TEST:
            with open(STATE + "/shortcuts.log", "a") as f: f.write(json.dumps(["sys", *x]) + "\n")
            return
        if subprocess.run(x, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20).returncode: raise Fail("That did not work here.")
    def start(self, *x):
        if TEST: return self.sys(*x)
        subprocess.Popen(x, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    def tool(self, *x, text=None, ok=(0,), shell=False):
        """a program whose output matters; Stop ends it too"""
        self.top.child = p = subprocess.Popen(x, stdin=subprocess.PIPE if text is not None else subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace", start_new_session=True)
        out, err = p.communicate(text); self.top.child = None
        if self.top.stopped: raise Halt
        if p.returncode not in ok: raise Fail((err.strip().split("\n")[-1] or "That did not work.")[:300])
        return out.rstrip("\n")
    def window(self, **o):
        p = self.top.child = subprocess.Popen([SUITE, "ask", json.dumps(dict(o, name=self.sc.get("name", ""), icon=self.sc.get("icon", "bolt"), color=self.sc.get("color", B)))], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, start_new_session=True)
        out = p.communicate()[0]; self.top.child = None
        if p.returncode or self.top.stopped: raise Halt
        return json.loads(out)["v"] if out.strip() else ""
    def fill(self, s, whole=False):
        """{Name} becomes what it stands for. whole: a list may stay one"""
        s = str(s if s is not None else ""); now = datetime.datetime.now()
        def get(k):
            if k in self.v: return self.v[k]
            if k == "Clipboard": return self.clip()
            if k == "Date": return now.strftime("%Y-%m-%d")
            if k == "Time": return now.strftime("%H:%M")
            if k == "Name": f = items(self.v["Result"]); return os.path.basename(f[0]) if f else ""
            if k == "Home": return HOME
        m = re.fullmatch(r"\{([^{}\n]+)\}", s.strip())
        if whole and m and (v := get(m[1])) is not None: return v
        return re.sub(r"\{([^{}\n]+)\}", lambda m: m[0] if (v := get(m[1])) is None else flat(v), s)
    def clip(self): return self.tool("wl-paste", "-n", "-t", "text", ok=(0, 1))
    def note(self, i, on=True, **k):
        write(f"{RUNS}/{self.sc['id']}.json", json.dumps(dict(on=on, pid=os.getpid(), step=i, t=self.t0, **k)))
    def tell(self, i, n):
        """a long one is seen in the island"""
        if self.depth: return
        self.note(i)
        if time.time() - self.t0 > 1.2 or self.shown:
            self.shown = True
            try: self.ipc("shell", "progress", "sc-" + self.sc["id"], self.sc.get("icon", "bolt"), self.sc.get("name", "Shortcut"), str(min(0.99, i / max(1, n))), KIND.get(self.sc["steps"][i]["t"], {}).get("name", ""))
            except (Fail, subprocess.TimeoutExpired): pass
    # ── control ──
    def go(self):
        s = self.sc["steps"]; end = {}; other = {}; stack = []
        for i, x in enumerate(s):
            if KIND.get(x["t"], {}).get("block"): stack.append(i)
            elif x["t"] == "else":
                if not stack or s[stack[-1]]["t"] != "if" or stack[-1] in other: raise Fail("An “Otherwise” has no “If” above it.")
                other[stack[-1]] = i
            elif x["t"] == "end":
                if not stack: raise Fail("There is an “End” too many.")
                end[stack.pop()] = i
        if stack: raise Fail(f"“{KIND[s[stack[-1]]['t']]['name']}” has no “End”.")
        self.block(0, len(s), end, other); return self.v["Result"]
    def block(self, i, to, end, other):
        s = self.sc["steps"]
        while i < to:
            if self.top.stopped: raise Halt
            x = s[i]; t = x["t"]; self.tell(i, len(s)); self.at = i
            if t == "if":
                yes = self.test(x); mid = other.get(i, end[i])
                if yes: self.block(i + 1, mid, end, other)
                elif mid != end[i]: self.block(mid + 1, end[i], end, other)
                i = end[i] + 1; continue
            if t in ("repeat", "each"):
                l = items(self.v["Result"]) if t == "each" else None; n = len(l) if l is not None else int(number(self.fill(x.get("n", 1)))); keep = {k: self.v.get(k) for k in ("Item", "Number")}; got = []
                if n > 10000: raise Fail("That is too many rounds.")
                for k in range(n):
                    self.v["Number"] = str(k + 1)
                    if l is not None: self.v["Item"] = self.v["Result"] = l[k]
                    self.block(i + 1, end[i], end, other); got += items(self.v["Result"])
                if l is not None: self.v["Result"] = got
                for k, v in keep.items():
                    if v is None: self.v.pop(k, None)
                    else: self.v[k] = v
                i = end[i] + 1; continue
            if t not in KIND: raise Fail(f"This computer does not know the action “{t}”.")
            f = getattr(self, "do_" + t.replace(".", "_"), None); p = {q["k"]: x.get(q["k"], q.get("def", "")) for q in KIND[t]["p"]}
            try: r = f(p)
            except subprocess.TimeoutExpired: raise Fail("That took too long.")
            except FileNotFoundError as e: raise Fail(f"“{os.path.basename(e.filename or '?')}” is not there.")
            except PermissionError as e: raise Fail(f"“{os.path.basename(e.filename or '?')}” may not be changed.")
            except OSError as e: raise Fail(e.strerror or str(e))
            if r is not None: self.v["Result"] = r
            i += 1
    def test(self, x):
        a, b, op = self.fill(x.get("a", "{Result}")).strip(), self.fill(x.get("b", "")).strip(), x.get("op", "has"); A, B_ = a.casefold(), b.casefold()
        if op in ("gt", "lt"): return number(a) > number(b) if op == "gt" else number(a) < number(b)
        if op in ("is", "not"):
            try: same = float(a.replace(",", "")) == float(b.replace(",", ""))
            except ValueError: same = A == B_
            return same == (op == "is")
        return {"has": B_ in A, "no": B_ not in A, "empty": not a, "any": bool(a), "starts": A.startswith(B_), "ends": A.endswith(B_)}[op]
    # ── the actions ──
    def do_app_open(self, p):
        if not p["app"]: raise Fail("No app is chosen.")
        self.start("gtk-launch", p["app"])
    def do_app_quit(self, p):
        i = p["app"].removesuffix(".desktop").casefold(); names = {i, i.split(".")[-1], next((x["wm"] for x in apps() if x["id"].casefold() == i), "").casefold()} - {""}
        for w in json.loads(self.tool("hyprctl", "clients", "-j") or "[]"):
            if names & {w["class"].casefold(), w["initialClass"].casefold()}: self.sys("hyprctl", "dispatch", f'hl.dsp.window.close({{ window = "address:{w["address"]}" }})')
    def do_open(self, p):
        for f in paths(self.fill(p["file"], True)): self.start("xdg-open", f)
    def web(self, u):
        u = self.fill(u).strip(); u = u if "://" in u else "https://" + u
        if not re.match(r"https?://[^/\s]", u): raise Fail(f"“{u[:60]}” is not a web address.")
        return u
    def do_url(self, p): self.start("xdg-open", self.web(p["url"]))
    def do_search(self, p): self.start("xdg-open", "https://duckduckgo.com/?q=" + urllib.parse.quote(self.fill(p["q"])))
    def grab(self, u, most):
        try:
            with urllib.request.urlopen(urllib.request.Request(urllib.parse.quote(u, safe=":/?#[]@!$&'()*+,;=%~"), headers={"User-Agent": "Mozilla/5.0"}), timeout=30) as r:
                b = r.read(most + 1)
                if len(b) > most: raise Fail("That is too large.")
                return b, r
        except urllib.error.HTTPError as e: raise Fail(f"The website answered with {e.code}.")
        except (urllib.error.URLError, ValueError, TimeoutError): raise Fail("The website cannot be reached.")
    def do_fetch(self, p):
        b, r = self.grab(self.web(p["url"]), 5 << 20); s = b.decode(r.headers.get_content_charset() or "utf8", "replace")
        if "html" in (r.headers.get_content_type() or ""):
            import html
            s = re.sub(r"(?is)<(script|style|head|noscript|svg)\b.*?</\1>", " ", s); s = html.unescape(re.sub(r"(?s)<[^>]+>", "", re.sub(r"(?i)<(br|/p|/div|/li|/h\d|/tr)\b[^>]*>", "\n", s))); s = re.sub(r"\n\s*\n+", "\n", re.sub(r"[ \t\xa0]+", " ", s))
        return s.strip()
    def do_download(self, p):
        u = self.web(p["url"]); b, r = self.grab(u, 1 << 30); d = full(self.fill(p["to"])); os.makedirs(d, exist_ok=True)
        n = r.headers.get_filename() or urllib.parse.unquote(urllib.parse.urlparse(r.url).path.rsplit("/", 1)[-1]) or "download"; f = free(os.path.join(d, os.path.basename(n.replace("\\", "/")).lstrip(".") or "download"))
        with open(f, "xb") as o: o.write(b)
        return f
    def do_ask(self, p): return self.window(kind="text", title=self.fill(p["q"]), value=self.fill(p["d"]))
    def do_choose(self, p):
        l = items(self.fill(p["list"], True))
        if not l: raise Fail("The list to choose from is empty.")
        return self.window(kind="list", title=self.fill(p["q"]), list=l[:500])
    def do_askfile(self, p):
        r = self.tool("python3", HERE + "/pick.py", self.fill(p["q"]))
        if not r: raise Halt
        return r
    def do_alert(self, p): self.window(kind="alert", title=self.fill(p["text"])[:2000])
    def do_show(self, p): self.window(kind="show", title=self.fill(p["text"])[:20000])
    def do_notify(self, p): subprocess.run(["notify-send", "-a", "Shortcuts", "-i", "rice.shortcuts", "--", self.sc.get("name") or "Shortcut", self.fill(p["text"])[:600]])
    def do_speak(self, p): self.tool("espeak-ng", "-s", "165", "--stdin", text=self.fill(p["text"])) if not TEST else self.sys("espeak-ng", self.fill(p["text"]))
    def do_text(self, p): return self.fill(p["text"])
    def each(self, f): v = self.v["Result"]; return [f(x) for x in v] if isinstance(v, list) else f(str(v))
    def do_replace(self, p):
        a, b = self.fill(p["a"]), self.fill(p["b"])
        if not a: return None
        if not p["re"]: return self.each(lambda s: s.replace(a, b))
        try: return self.each(lambda s: re.sub(a, b, s))
        except (re.error, IndexError): raise Fail(f"“{a[:40]}” is not a valid pattern.")
    def do_case(self, p): return self.each({"upper": str.upper, "lower": str.lower, "title": lambda s: re.sub(r"\S+", lambda m: m[0][:1].upper() + m[0][1:].lower(), s), "sentence": lambda s: re.sub(r"(^|[.!?]\s+)(\w)", lambda m: m[1] + m[2].upper(), s.lower())}[p["to"]])
    def do_split(self, p): s = flat(self.v["Result"]); return [x.strip() if p["by"] == "," else x for x in (s.split(p["by"]) if p["by"] else list(s)) if x.strip()]
    def do_join(self, p): return p["by"].join(items(self.v["Result"]))
    def do_match(self, p):
        try: return [m[0] for m in re.finditer(self.fill(p["re"]), flat(self.v["Result"]))][:5000]
        except re.error: raise Fail("That is not a valid pattern.")
    def do_count(self, p): v = self.v["Result"]; return str(len(items(v)) if p["what"] == "items" else len(flat(v).split()) if p["what"] == "words" else len(flat(v)))
    def do_clip_get(self, p): return self.clip()
    def do_clip_set(self, p): subprocess.run(["wl-copy"], input=self.fill(p["text"]), text=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    def do_ocr(self, p): return self.tool("sh", HERE + "/quick.sh", "text", *paths(self.fill(p["file"], True))).strip()
    def do_calc(self, p): return calc(self.fill(p["e"]))
    def do_random(self, p): a, b = sorted((int(number(self.fill(p["a"]))), int(number(self.fill(p["b"]))))); return str(random.randint(a, b))
    def do_date(self, p): return (datetime.datetime.now() + datetime.timedelta(days=number(self.fill(p["d"])))).strftime(p["f"])
    def do_ls(self, p):
        d = full(self.fill(p["dir"])); l = [os.path.join(d, n) for n in sorted(os.listdir(d), key=str.casefold) if not n.startswith(".")]
        if p["what"] in EXT: x = set(EXT[p["what"]].split()); l = [f for f in l if f.rsplit(".", 1)[-1].lower() in x and os.path.isfile(f)]
        elif p["what"] == "new": l = sorted((f for f in l if os.path.isfile(f)), key=os.path.getmtime)[-1:]
        return l
    def do_read(self, p):
        r = []
        for f in paths(self.fill(p["file"], True)):
            if os.path.getsize(f) > 5 << 20: raise Fail(f"“{os.path.basename(f)}” is too large.")
            with open(f, "rb") as h: b = h.read()
            if b"\0" in b[:4096]: raise Fail(f"“{os.path.basename(f)}” is not text.")
            r.append(b.decode("utf8", "replace").rstrip("\n"))
        return "\n".join(r)
    def do_write(self, p):
        f = full(self.fill(p["file"]).strip()); s = self.fill(p["text"]); os.makedirs(os.path.dirname(f), exist_ok=True)
        if p["how"] == "add":
            with open(f, "a+b") as o:
                if o.tell(): o.seek(-1, 2); s = ("" if o.read(1) == b"\n" else "\n") + s
                o.write((s + "\n").encode())
        else:
            f = free(f)
            with open(f, "x") as o: o.write(s + "\n")
        return f
    def do_mkdir(self, p): d = full(self.fill(p["dir"]).strip()); os.makedirs(d, exist_ok=True); return d
    def put(self, p, f):
        d = full(self.fill(p["to"]).strip()); r = []; l = paths(self.fill(p["file"], True))
        if any(os.path.isdir(x) and (d + "/").startswith(x + "/") for x in l): raise Fail("A folder cannot go into itself.")
        os.makedirs(d, exist_ok=True)
        for x in l:
            if os.path.dirname(x) == d and f is shutil.move: r.append(x); continue
            t = free(os.path.join(d, os.path.basename(x))); f(x, t); r.append(t)
        return r
    def do_move(self, p): return self.put(p, shutil.move)
    def do_copy(self, p): return self.put(p, lambda a, b: shutil.copytree(a, b, symlinks=True) if os.path.isdir(a) else shutil.copy2(a, b))
    def do_rename(self, p):
        r = []; l = paths(self.fill(p["file"], True)); keep = self.v["Result"]
        for k, f in enumerate(l):
            self.v["Result"] = f; self.v["Number"] = str(k + 1); n = self.fill(p["name"]).strip().replace("/", "-"); self.v["Result"] = keep
            if not n or n in (".", ".."): raise Fail("The new name is empty.")
            x = os.path.splitext(f)[1]; n = n if os.path.isdir(f) or not x or n.lower().endswith(x.lower()) else n + x; t = os.path.join(os.path.dirname(f), n)
            if t != f: t = free(t); os.rename(f, t)
            r.append(t)
        return r
    def do_trash(self, p): self.tool("gio", "trash", "--", *paths(self.fill(p["file"], True)))
    def do_zip(self, p):
        l = paths(self.fill(p["file"], True)); d = os.path.dirname(l[0]); f = free(os.path.join(d, (os.path.splitext(os.path.basename(l[0]))[0] if len(l) == 1 else "Archive") + ".zip")); import zipfile
        with zipfile.ZipFile(f, "x", zipfile.ZIP_DEFLATED) as z:
            for x in l:
                z.write(x, os.path.basename(x))
                for r, ds, fs in os.walk(x) if os.path.isdir(x) and not os.path.islink(x) else []:
                    for n in ds + fs: z.write(os.path.join(r, n), os.path.join(os.path.basename(x), os.path.relpath(os.path.join(r, n), x)))
        return f
    def do_quick(self, p): return items(self.tool("sh", HERE + "/quick.sh", p["how"], *paths(self.fill(p["file"], True))))
    def pref(self, k, v): self.ipc("shell", "set", k, {"on": "true", "off": "false"}.get(v) or ("false" if self.ipc("shell", "read", k) == "true" else "true"))
    def do_dark(self, p): self.pref("dark", p["v"])
    def do_night(self, p): self.pref("nightShift", p["v"])
    def do_awake(self, p): self.pref("caffeine", p["v"])
    def do_ambience(self, p): self.pref("ambience", p["v"])
    def do_focus(self, p): self.ipc("focus", "set", p["v"] or "off")
    def do_wall(self, p): self.ipc("wall", "set", paths(self.fill(p["file"], True))[0])
    def do_wall_next(self, p): self.ipc("wall", "next")
    def do_widget(self, p): self.ipc("shortcuts", "control", p["v"])
    def do_space(self, p): self.sys("hyprctl", "dispatch", f"hl.dsp.focus({{ workspace = {max(1, min(10, int(number(self.fill(p['n'])))))} }})")
    def do_shot(self, p):
        d = HOME + "/Pictures/Screenshots" if not TEST else STATE; os.makedirs(d, exist_ok=True); f = free(f"{d}/Screenshot {time.strftime('%Y-%m-%d at %H.%M.%S')}.png"); g = []
        if p["what"] == "area":
            g = ["-g", self.tool("slurp", ok=(0, 1))]
            if not g[1]: raise Halt
        else: time.sleep(0.25)
        self.tool("grim", *g, f); return f
    def do_lock(self, p): self.ipc("lock", "lock")
    def do_sleep(self, p): self.sys("systemctl", "suspend")
    def do_saver(self, p): self.ipc("saver", "start")
    def do_vol(self, p): self.sys("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{max(0, min(100, number(self.fill(p['n'])))) / 100:.2f}")
    def do_mute(self, p): self.sys("wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", {"on": "1", "off": "0"}.get(p["v"], "toggle"))
    def do_media(self, p): self.sys("playerctl", p["v"])
    def do_song(self, p): return self.tool("playerctl", "metadata", "--format", "{{title}} – {{artist}}", ok=(0, 1)).removesuffix(" – ") or ""
    def do_wifi(self, p): self.sys("nmcli", "radio", "wifi", p["v"])
    def do_bt(self, p): self.sys("bluetoothctl", "power", p["v"])
    def do_remind(self, p): self.ipc("reminders", "add", self.fill(p["text"]))
    def do_timer(self, p): self.ipc("shell", "timer", str(max(1, number(self.fill(p["n"])) * 60)), self.fill(p["name"]) or "Timer")
    def do_wait(self, p):
        e = time.time() + min(86400, number(self.fill(p["n"])))
        while time.time() < e and not self.top.stopped: time.sleep(min(0.2, max(0, e - time.time())))
    def do_weather(self, p): r = self.ipc("shortcuts", "weather"); return r or ("Weather" if TEST else self.lost("The weather is not known yet."))
    def lost(self, s): raise Fail(s)
    def do_var(self, p):
        n = p["name"].strip().strip("{}")
        if not n: raise Fail("The variable has no name.")
        self.v[n] = self.v["Result"]
    def do_get(self, p): l = items(self.v["Result"]); return "" if not l else l[0] if p["n"] == "first" else l[-1] if p["n"] == "last" else random.choice(l)
    def do_sc(self, p):
        if self.depth > 8: raise Fail("Shortcuts are running each other in circles.")
        s = next((s for s in load()["list"] if s["id"] == p["id"]), None)
        if not s: raise Fail("That shortcut is not there any more.")
        try: return Run(s, self.v["Result"], self.depth + 1, self.top).go()
        except Fail as e: raise Fail(f"{s['name']}: {e}")
    def do_sh(self, p): v = self.v["Result"]; return self.tool("sh", "-c", p["text"], "shortcut", *items(v), text=flat(v) + ("\n" if flat(v) else ""))
    def do_note(self, p): pass
    def do_stop(self, p): raise StopIteration
    def halt(self, *_):
        self.stopped = True
        if self.child:
            try: os.killpg(self.child.pid, signal.SIGTERM)
            except OSError: pass


def run(which, given):
    d = load(); s = next((s for s in d["list"] if s["id"] == which), None) or next((s for s in d["list"] if s["name"].casefold() == which.casefold()), None)
    if not s: raise Fail(f"There is no shortcut “{which}”.")
    os.makedirs(RUNS, exist_ok=True); lock = open(f"{RUNS}/{s['id']}.lock", "w")
    try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError: raise Fail(f"“{s['name']}” is already running.")
    r = Run(s, given if len(given) != 1 else given[0] if given else ""); r.at = 0; code = 0
    if not given: r.v["Input"] = r.v["Result"] = ""
    signal.signal(signal.SIGTERM, r.halt); signal.signal(signal.SIGINT, r.halt)
    try: out = r.go(); r.note(-1, False, ok=True); print(flat(out))
    except StopIteration: r.note(-1, False, ok=True); print(flat(r.v["Result"]))
    except Halt: r.note(r.at, False, ok=True, stopped=True); code = 3
    except Fail as e:
        r.note(r.at, False, ok=False, error=str(e)); code = 1; print(e, file=sys.stderr)
        if not os.environ.get("RICE_QUIET"): subprocess.run(["notify-send", "-a", "Shortcuts", "-i", "dialog-warning", "--", f"“{s['name']}” stopped at step {r.at + 1}", str(e)], stderr=subprocess.DEVNULL)
    if r.shown:
        try: r.ipc("shell", *(["progress", "sc-" + s["id"], s.get("icon", "bolt"), s["name"], "1", ""] if code == 0 else ["endprogress", "sc-" + s["id"]]))
        except (Fail, subprocess.TimeoutExpired): pass
    return code


def trigger(kind, value):
    if kind == "file" and os.path.isfile(value) and not os.path.getsize(value): print(0); return       # a place kept by a download that has just begun
    now = datetime.datetime.now(); n = 0; names = {s["id"] for s in load()["list"]}
    for x in load()["auto"]:
        if not x.get("on", True) or x.get("type") != kind or x.get("sc") not in names: continue
        if kind == "time":
            if x.get("at") != value or now.isoweekday() not in x.get("days", [1, 2, 3, 4, 5, 6, 7]): continue
        elif x.get("value") and x["value"].casefold() != (os.path.dirname(value) if kind == "file" else value).casefold(): continue
        subprocess.Popen([sys.executable, os.path.realpath(__file__), "run", x["sc"], *([value] if value else [])], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); n += 1
    print(n)


def apps():
    from gi.repository import Gio
    r = {}
    for x in Gio.AppInfo.get_all():
        if x.should_show(): ic = x.get_icon(); r.setdefault(x.get_id(), {"id": x.get_id().removesuffix(".desktop"), "name": x.get_display_name(), "icon": ic.to_string() if ic else "", "wm": x.get_startup_wm_class() or ""})
    return sorted(r.values(), key=lambda x: x["name"].casefold())


def main(a):
    c = a[0] if a else ""
    try:
        if c == "catalog": print(json.dumps(CATALOG))
        elif c == "list": d = load(); [s.update(run=state(s["id"])) for s in d["list"]]; print(json.dumps(d))
        elif c == "save": save(sys.stdin.read())
        elif c == "run" and len(a) > 1: return run(a[1], a[2:])
        elif c == "stop" and len(a) > 1:
            j = state(a[1])
            if j.get("on"): os.kill(j["pid"], signal.SIGTERM)
        elif c == "trigger" and len(a) > 1: trigger(a[1], a[2] if len(a) > 2 else "")
        elif c == "apps": print(json.dumps(apps()))
        else: print(__doc__); return 2
    except (Fail, OSError, ValueError) as e: print(e, file=sys.stderr); return 1
    return 0


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
