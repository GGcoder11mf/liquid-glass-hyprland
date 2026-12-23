#!/usr/bin/env python3
"""System updates for System Settings › Software Update.
  update.py check   look for updates (changes nothing), result in updates.json
  update.py run     do them; progress in update.json, everything said in update.log
  update.py stop    stop, as long as nothing has been installed yet
Runs apart from the shell, so that closing or restarting the shell never interrupts an update."""
import fcntl, glob, json, os, pty, re, select, signal, struct, subprocess, sys, termios, time

HOME = os.path.expanduser("~")
STATE = os.environ.get("MACOS_STATE") or HOME + "/.local/state/macos"
TEST = os.environ.get("MACOS_TEST") == "1"
HERE = os.path.dirname(os.path.realpath(__file__))
LIST, PROG, LOG = STATE + "/updates.json", STATE + "/update.json", STATE + "/update.log"
RESTART = re.compile(r"^(linux(-zen|-lts|-hardened|-cachyos)?|linux-firmware.*|.*-ucode|nvidia.*|mesa|vulkan-.*|hyprland|aquamarine|systemd|glibc|dbus.*|qt6-(base|declarative|wayland)|sddm|pipewire|wireplumber|quickshell.*)$")

def save(path, data):
    with open(path + ".new", "w") as f: json.dump(data, f)
    os.replace(path + ".new", path)

def out(*cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, env={**os.environ, "LC_ALL": "C"}, **kw).stdout

def check():
    db = f"/tmp/checkup-db-{os.getuid()}"
    try:
        r = subprocess.run(["checkupdates", "--nocolor"], capture_output=True, text=True, timeout=240, env={**os.environ, "LC_ALL": "C", "CHECKUPDATES_DB": db})
    except (OSError, subprocess.TimeoutExpired): r = None
    if r is None or r.returncode not in (0, 2):
        old = {}
        try: old = json.load(open(LIST))
        except (OSError, ValueError): pass
        save(LIST, {**old, "error": "The update servers could not be reached."}); return 1
    size, repo = {}, {}
    for l in out("pacman", "-Sup", "--dbpath", db, "--print-format", "%n|%s|%r").splitlines():
        f = l.split("|")
        if len(f) == 3 and f[1].isdigit(): size[f[0]], repo[f[0]] = int(f[1]), f[2]
    about = dict(l.split("\t", 1) for l in out("expac", "-Q", "%n\t%d").splitlines() if "\t" in l)
    app = {}
    desk = glob.glob("/usr/share/applications/*.desktop")
    for l in out("pacman", "-Qo", *desk).splitlines() if desk else []:
        m = re.match(r"(\S+) is owned by (\S+) ", l)
        if not m: continue
        try: text = open(m[1], errors="replace").read()
        except OSError: continue
        if re.search(r"^(NoDisplay|Hidden)=true", text, re.M): continue
        i = os.path.basename(m[1])[:-8]
        if m[2] not in app or i == m[2]: app[m[2]] = i
    items = []
    for l in r.stdout.splitlines():
        m = re.match(r"(\S+) (\S+) -> (\S+)", l)
        if m: items.append({"name": m[1], "old": m[2], "new": m[3], "size": size.get(m[1], 0), "repo": repo.get(m[1], ""), "about": about.get(m[1], ""), "app": app.get(m[1], ""), "core": bool(RESTART.match(m[1]))})
    items.sort(key=lambda x: (not x["app"], not x["core"], x["name"]))
    save(LIST, {"time": int(time.time()), "items": items, "size": sum(size.values()), "error": ""}); return 0

# share of the bar for each part
PARTS = {"start": (0, .04), "get": (.04, .45), "put": (.45, .78), "hooks": (.78, .88), "glass": (.88, .90), "apps": (.90, .95), "shell": (.95, 1), "done": (1, 1)}
WORDS = {"start": "Preparing…", "get": "Downloading", "put": "Installing", "hooks": "Setting things up", "glass": "Rebuilding the glass", "apps": "Rebuilding your apps", "shell": "Rebuilding the shell", "done": "Finished"}
UNIT = {"B": 1, "KiB": 1024, "MiB": 1024 ** 2, "GiB": 1024 ** 3}

class Run:
    def __init__(s):
        s.st = {"pid": os.getpid(), "stage": "ask", "text": "Waiting for your password…", "item": "", "frac": 0.0, "speed": 0, "left": "", "error": "", "warn": [], "restart": False, "since": int(time.time()),
                "boot": open("/proc/sys/kernel/random/boot_id").read().strip()}
        s.last = 0; s.errors = []; s.main = False; s.stopped = False; s.total = 0
    def show(s, force=False):
        if force or time.time() - s.last > 0.2: s.last = time.time(); save(PROG, s.st)
    def part(s, name, f=0.0, item=None):
        a, b = PARTS[name]
        new = s.st["stage"] != name
        s.st["stage"] = name; s.st["text"] = WORDS[name]
        s.st["frac"] = round(max(s.st["frac"], a + (b - a) * max(0, min(1, f))), 4)      # never backwards
        if new: s.st["speed"] = 0; s.st["left"] = ""; s.st["item"] = ""
        if item is not None: s.st["item"] = item
        s.show(new)
    def line(s, l):
        l = l.strip()
        if not l: return
        m = re.match(r"@@(stage|warn) (.*)", l)
        if m and m[1] == "warn": s.st["warn"].append(m[2]); return s.show(True)
        if m:
            if m[2] == "system": return s.part("start")
            s.main = False
            return s.part(m[2]) if m[2] in PARTS else None
        if s.st["stage"] in ("glass", "apps", "shell"):
            m = re.match(r"\[\s*(\d+)/(\d+)\]", l)
            if m: s.part(s.st["stage"], int(m[1]) / max(1, int(m[2])))
            return
        if re.search(r"^error: ", l): s.errors.append(l[7:])
        if "Starting full system upgrade" in l: s.main = True; s.errors = []
        if not s.main:      # mirrors, package lists, keys: small transactions of their own
            if "mirrorlist" in l: s.part("start", .1, "Finding the fastest servers")
            elif "Synchronizing package" in l: s.part("start", .5, "Reading what is new")
            elif "keyring" in l: s.part("start", .8, "Checking signing keys")
            return
        m = re.match(r"Total \(\s*(\d+)/(\d+)\)\s+([\d.]+) (\w+)(?:\s+([\d.]+) (\w+)/s)?(?:\s+([\d:]+|--:--))?.*?(\d+)%", l)
        if m:
            s.st["speed"] = int(float(m[5]) * UNIT.get(m[6], 1)) if m[5] else 0
            s.st["left"] = m[7] or ""
            return s.part("get", int(m[8]) / 100, f"{m[1]} of {m[2]}")
        if "Running pre-transaction hooks" in l: return s.part("put", 0, "Making a snapshot to go back to")
        if "Processing package changes" in l: return s.part("put", .02, "")
        if "Running post-transaction hooks" in l: return s.part("hooks")
        m = re.match(r"\(\s*(\d+)/(\d+)\) (.*)", l)
        if m:
            f = int(m[1]) / max(1, int(m[2]))
            v = re.match(r"(upgrading|installing|removing|reinstalling|downgrading) (\S+?)(?:\.\.\.)?(?:\s|$)", m[3])
            if v: s.total = int(m[2]); return s.part("put", .02 + .98 * f, f"{m[1]} of {m[2]} · {v[2]}")
            if s.st["stage"] == "hooks": return s.part("hooks", f, re.sub(r"\s*(\.\.\.|\[).*$", "", m[3]))
            if s.st["stage"] == "get": return s.part("get", 1, re.sub(r"\s*\[.*$", "", m[3]).capitalize())
        if "initramfs" in l and s.st["stage"] == "hooks": s.part("hooks", 0, "Preparing the next start")

def run():
    try:
        p = json.load(open(PROG))
        if p.get("stage") not in ("done", "failed", "stopped", "idle") and os.path.exists(f"/proc/{p['pid']}") and p["pid"] != os.getpid() and b"update.py" in open(f"/proc/{p['pid']}/cmdline", "rb").read(): return 1
    except (OSError, ValueError, KeyError): pass
    signal.signal(signal.SIGHUP, signal.SIG_IGN); signal.signal(signal.SIGTERM, signal.SIG_IGN); signal.signal(signal.SIGINT, signal.SIG_IGN)
    r = Run(); r.show(True)
    try: r.st["restart"] = any(i["core"] for i in json.load(open(LIST))["items"])
    except (OSError, ValueError, KeyError): pass
    cmd = ["pkexec", "bash", HERE + "/update-root.sh"]
    if TEST: cmd = ["bash", os.environ.get("MACOS_FAKE_UPDATE", STATE + "/fake-update.sh")]        # never the real one in the test session
    pid, fd = pty.fork()
    if pid == 0:
        for x in (signal.SIGHUP, signal.SIGTERM, signal.SIGINT): signal.signal(x, signal.SIG_DFL)
        os.environ["LC_ALL"] = "C"; os.execvp(cmd[0], cmd)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 160, 0, 0))
    def stop(*_):
        if r.st["stage"] in ("ask", "start", "get"): r.stopped = True; os.write(fd, b"\x03")
    signal.signal(signal.SIGUSR1, stop)
    buf = b""
    with open(LOG, "w") as log:
        while True:
            try: b = os.read(fd, 65536)
            except InterruptedError: continue
            except OSError: break
            if not b: break
            buf += b
            *lines, buf = re.split(rb"[\r\n]", buf)
            for x in lines:
                t = re.sub(r"\x1b(\[[0-9;?]*[a-zA-Z]|\([A-Z])", "", x.decode(errors="replace"))
                if t.strip() and not re.search(r"\[[-#co ·•]+\]\s+\d+%", t): log.write(t + "\n"); log.flush()
                r.line(t)
    code = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
    if code == 0:
        r.part("done"); r.st["frac"] = 1.0; r.st["item"] = ""
        try: l = json.load(open(LIST)); l["items"] = []; l["size"] = 0; l["time"] = int(time.time()); save(LIST, l)
        except (OSError, ValueError): pass
    elif code in (126, 127) and r.st["stage"] == "ask": r.st["stage"] = "idle"
    elif r.stopped: r.st["stage"] = "stopped"; r.st["text"] = "Stopped"
    else:
        r.st["at"] = r.st["stage"]; r.st["stage"] = "failed"; r.st["text"] = "The update could not be finished"
        r.st["error"] = (r.errors or ["The updater stopped without giving a reason."])[-1]
    r.show(True)
    return 0

def stop():
    try: os.kill(json.load(open(PROG))["pid"], signal.SIGUSR1)
    except (OSError, ValueError, KeyError): pass

os.makedirs(STATE, exist_ok=True)
sys.exit({"check": check, "run": run, "stop": stop}[sys.argv[1] if len(sys.argv) > 1 else "check"]() or 0)
