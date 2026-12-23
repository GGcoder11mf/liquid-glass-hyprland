#!/usr/bin/env python3
"""Backups of your own files (System Settings > Time Machine). No other program is needed to make or read them.

  backup.py disks                        JSON: where a backup could go
  backup.py run DISK [--skip PATH]...    make one backup now (DISK: a mount point)
  backup.py list DISK                    JSON: the backups there
  backup.py ls DISK WHEN PATH            JSON: a folder as it was
  backup.py where                        JSON: the chosen disk, if it is connected
  backup.py history DISK PATH            JSON: { snaps: [{ id, time, h }], now: [the folder today] }; h: its content then, null when it was not there
  backup.py tree DISK H                  JSON: that content
  backup.py restore DISK WHEN PATH... [--to FOLDER] [--replace]      bring files back; what is there now is kept, or goes to the Trash
  backup.py check DISK [--all]           read files back and compare their fingerprints
  backup.py stop

On the disk, in "Liquid Glass Backups/COMPUTER-USER" (on the disk the home folder is on: in ~/.local/share there):
  objects/ab/<sha256>    one file each, exactly as it was (so it can be read without this program); the same content is kept once
  a folder is an object too: a JSON list of [name, kind, size, mtime_ns, mode, sha256 or link target], sorted by name
  snapshots/<time>.json  { time, root: <sha256 of the home folder>, files, size, added, addedSize, skipped }
A backup only counts once its snapshot file is there, and that is written last. Nothing it points to is ever changed afterwards.
"""
import errno, fcntl, hashlib, json, os, shutil, signal, stat, subprocess, sys, time, zlib

HOME = os.path.realpath(os.environ.get("BACKUP_HOME") or os.path.expanduser("~"))
STATE = os.environ.get("MACOS_STATE") or os.path.expanduser("~/.local/state/macos")
FOLDER = "Liquid Glass Backups"
# made again by themselves, or downloaded again
SKIP = [".cache", ".local/share/Trash", ".npm", ".local/share/claude/versions", ".local/share/baloo", ".local/share/lutris/runtime",
        *(".local/share/Steam/" + x for x in ("steamapps/common", "steamapps/downloading", "steamapps/shadercache", "steamapps/temp", "compatibilitytools.d", "ubuntu12_32", "ubuntu12_64", "steamrt64", "package", "appcache", "logs"))]
NAMES = {"__pycache__", "node_modules", "Cache", "Code Cache", "GPUCache", "DawnCache", "GrShaderCache", "ShaderCache", "cache2", "CacheStorage", ".ccache"}
KEEP_FREE = 5 << 30


class Stop(Exception): pass
class Full(Exception): pass


def own(disk): return HOME == disk or HOME.startswith(disk.rstrip("/") + "/")          # the disk the files themselves are on


def clone(a, b):
    """b gets a's content without a copy being made: on one btrfs or xfs disk the two share it until one of them changes"""
    try: fcntl.ioctl(b, 0x40049409, a); return True                                       # FICLONE
    except OSError: return False


def human(n): return f"{n / 1e9:.1f} GB" if n >= 1e9 else f"{n / 1e6:.0f} MB" if n >= 1e6 else f"{max(1, round(n / 1e3))} kB" if n else "nothing"


class Report:
    """what the desktop shows: STATE/backup.json"""
    def __init__(self): self.d = {}; self.last = 0
    def __call__(self, force=False, **k):
        self.d.update(k); now = time.time()
        if not force and now - self.last < 0.5: return
        self.last = now; os.makedirs(STATE, exist_ok=True); p = STATE + "/backup.json"
        with open(p + ".new", "w") as f: json.dump(self.d, f)
        os.replace(p + ".new", p)


class Store:
    def __init__(self, disk, make=False):
        self.disk = disk; self.dir = os.environ.get("BACKUP_DIR") or os.path.join(HOME + "/.local/share" if own(disk) else disk, FOLDER, f"{os.uname().nodename}-{os.environ.get('USER') or os.getuid()}")
        self.obj = self.dir + "/objects"; self.snaps = self.dir + "/snapshots"; self.known = None; self.near = {}; self.new = {}; self.cache = STATE + "/backup-folders"
        if make:
            os.makedirs(self.obj, exist_ok=True); os.makedirs(self.snaps, exist_ok=True)
            if own(disk): os.chmod(self.dir, 0o700)
            with open(self.dir + "/READ ME.txt", "w") as f: f.write(__doc__.split("On the disk", 1)[1].split("\n", 1)[1])
    def warm(self, root):
        """What is stored, listed once, and the folders of the last backup from a copy on this computer: asking a slow disk for each of them takes minutes"""
        self.known = set()
        for d in os.listdir(self.obj):
            if len(d) == 2: self.known.update(os.listdir(f"{self.obj}/{d}"))
        try:
            with open(self.cache, "rb") as f: j = json.loads(zlib.decompress(f.read()))
            if j["root"] == root and j["dir"] == self.dir: self.near = {k: v for k, v in j["trees"].items() if k in self.known}
        except (OSError, ValueError, KeyError, zlib.error): pass
    def chill(self, root):
        try:
            with open(self.cache + ".new", "wb") as f: f.write(zlib.compress(json.dumps({"root": root, "dir": self.dir, "trees": self.new}, ensure_ascii=False).encode(), 1))
            os.replace(self.cache + ".new", self.cache)
        except OSError: pass
        self.near, self.new = self.new, {}
    def path(self, h): return f"{self.obj}/{h[:2]}/{h}"
    def has(self, h, size=None):
        if self.known is not None: return h in self.known
        try: s = os.stat(self.path(h))
        except OSError: return False
        return size is None or s.st_size == size
    def room(self): s = os.statvfs(self.dir); return s.f_bavail * s.f_frsize
    def temp(self): return f"{self.obj}/new-{os.getpid()}"
    def keep(self, tmp, h):
        os.makedirs(f"{self.obj}/{h[:2]}", exist_ok=True); os.replace(tmp, self.path(h))
        if self.known is not None: self.known.add(h)
    def put(self, data):
        h = hashlib.sha256(data).hexdigest(); self.new[h] = data.decode()
        if self.has(h, len(data)): return h
        try:
            with open(self.temp(), "wb") as f: f.write(data)
        except OSError as e: raise Full if e.errno in (errno.ENOSPC, errno.EDQUOT) else e
        self.keep(self.temp(), h); return h
    def tree(self, h):
        if h in self.near and hashlib.sha256(self.near[h].encode()).hexdigest() == h: return json.loads(self.near[h])
        with open(self.path(h), "rb") as f: data = f.read()
        if hashlib.sha256(data).hexdigest() != h: raise ValueError(f"a folder in the backup is damaged ({h[:12]})")
        return json.loads(data)
    def list(self):
        r = []
        for n in sorted(os.listdir(self.snaps)) if os.path.isdir(self.snaps) else []:
            if not n.endswith(".json"): continue
            try:
                with open(f"{self.snaps}/{n}") as f: j = json.load(f)
                j["id"] = n[:-5]; j["time"] + 0; j["root"][:2]; r.append(j)
            except (OSError, ValueError, KeyError, TypeError): print("unreadable:", n, file=sys.stderr)
        return r
    def find(self, when, path):
        """(kind, entry) of a path in a backup; entry like a folder's lines"""
        s = next((s for s in self.list() if s["id"] == when), None)
        if not s: raise FileNotFoundError("there is no such backup")
        e = ["", "d", 0, 0, 0o755, s["root"]]
        for part in [p for p in path.split("/") if p and p != "."]:
            e = next((x for x in self.tree(e[5]) if x[0] == part), None) if e[1] == "d" else None
            if e is None: raise FileNotFoundError(path)
        return e


class Run:
    def __init__(self, store, skip, report):
        self.s = store; self.skip = {os.path.join(HOME, x.strip("/")) for x in SKIP} | {os.path.normpath(os.path.join(HOME, x)) for x in skip}; self.rep = report
        self.skip.add(os.path.realpath(store.dir)); self.skip.add(os.path.join(STATE, "backup.json"))
        self.files = self.size = self.added = self.addedSize = 0; self.missed = []; self.dev = os.stat(HOME).st_dev; self.total = 0; self.buf = bytearray(4 << 20)
    def copy(self, p, st):
        """content into the store while its fingerprint is taken: the two always belong together"""
        fd = os.open(p, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            with os.fdopen(fd, "rb", buffering=0) as f:
                st = os.fstat(f.fileno())
                if not stat.S_ISREG(st.st_mode): return None
                h = hashlib.sha256(); n = 0; v = memoryview(self.buf); tmp = self.s.temp()
                room = self.s.room()
                if room < KEEP_FREE // 5: raise Full
                with open(tmp, "w+b", buffering=0) as o:
                    shared = clone(f.fileno(), o.fileno()); src = o if shared else f      # shared: the fingerprint is taken of what is in the store
                    if not shared and room < KEEP_FREE // 5 + st.st_size: raise Full
                    while k := src.readinto(v):
                        if stopped: raise Stop
                        h.update(v[:k]); w = k if shared else 0
                        while w < k: w += o.write(v[w:k])
                        n += k
                        if k == len(v): self.rep(done=self.size + n)
        except OSError as e:
            try: os.unlink(self.s.temp())
            except OSError: pass
            if e.errno in (errno.ENOSPC, errno.EDQUOT): raise Full
            raise
        h = h.hexdigest()
        if self.s.has(h, n): os.unlink(tmp)
        else: self.s.keep(tmp, h); self.added += 1; self.addedSize += n
        return h, n, st
    def folder(self, d, old):
        if stopped: raise Stop
        was = {}
        if old:
            try: was = {e[0]: e for e in self.s.tree(old)}
            except (OSError, ValueError): pass                                            # damaged or gone: read everything again
        out = []
        try: names = sorted(os.scandir(d), key=lambda e: e.name)
        except OSError as e: self.missed.append([os.path.relpath(d, HOME), e.strerror]); return old
        if any(e.name == "CACHEDIR.TAG" for e in names): return None
        for e in names:
            p = e.path
            if p in self.skip or e.name in NAMES and e.is_dir(follow_symlinks=False): continue
            try: e.name.encode()
            except UnicodeEncodeError: self.missed.append([os.path.relpath(p, HOME).encode(errors="replace").decode(), "its name is not valid text"]); continue
            try:
                st = e.stat(follow_symlinks=False); o = was.get(e.name)
                if stat.S_ISLNK(st.st_mode): out.append([e.name, "l", 0, st.st_mtime_ns, 0, os.readlink(p)])
                elif stat.S_ISDIR(st.st_mode):
                    if st.st_dev != self.dev: continue                                    # another disk
                    h = self.folder(p, o[5] if o and o[1] == "d" else None)
                    if h: out.append([e.name, "d", 0, st.st_mtime_ns, stat.S_IMODE(st.st_mode), h])
                elif stat.S_ISREG(st.st_mode):
                    h = None
                    if o and o[1] == "f" and o[2] == st.st_size and o[3] == st.st_mtime_ns and self.s.has(o[5], o[2]): h, n = o[5], o[2]
                    else:
                        r = self.copy(p, st)
                        if not r: continue
                        h, n, st = r
                    self.files += 1; self.size += n; out.append([e.name, "f", n, st.st_mtime_ns, stat.S_IMODE(st.st_mode), h])
                    self.rep(done=self.size, files=self.files, item=os.path.relpath(p, HOME), added=self.addedSize)
            except FileNotFoundError: continue                                              # deleted meanwhile
            except PermissionError as x: self.missed.append([os.path.relpath(p, HOME), x.strerror])
            except OSError as x:
                if x.errno in (errno.EIO, errno.ENODEV, errno.EROFS) and not os.path.isdir(self.s.obj): raise
                self.missed.append([os.path.relpath(p, HOME), x.strerror])
                if o: out.append(o)                                                         # better the last good one than none
        return self.s.put(json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode())


stopped = False
def on_stop(*_):
    global stopped; stopped = True


def thin(snaps, now):
    """like Time Machine: everything of the last day, one a day for a month, one a week before that. Returns what may go."""
    seen = set(); drop = []
    for s in sorted(snaps, key=lambda s: -s["time"]):
        age = now - s["time"]; t = time.localtime(s["time"])
        if age < 86400: continue
        k = ("d", t.tm_year, t.tm_yday) if age < 31 * 86400 else ("w", int((s["time"] + 4 * 86400) // (7 * 86400)))
        if k in seen: drop.append(s)
        seen.add(k)
    return drop


def sweep(store):
    """removes the content no backup points to any more"""
    used = set(); todo = [s["root"] for s in store.list()]
    if len(todo) != len([n for n in os.listdir(store.snaps) if n.endswith(".json")]): return 0       # one cannot be read: touch nothing
    while todo:
        h = todo.pop()
        if h in used: continue
        used.add(h)
        for e in store.tree(h):
            if e[1] == "d": todo.append(e[5])
            elif e[1] == "f": used.add(e[5])
        if stopped: raise Stop
    n = 0
    for d in os.listdir(store.obj):
        p = f"{store.obj}/{d}"
        if d.startswith("new-"): os.unlink(p); continue
        if len(d) == 2:
            for f in os.listdir(p):
                if f not in used: n += os.stat(f"{p}/{f}").st_size; os.unlink(f"{p}/{f}")
    return n


def drop(store, snaps):
    for s in snaps: os.unlink(f"{store.snaps}/{s['id']}.json")
    return sweep(store) if snaps else 0


def run(disk, skip):
    if os.environ.get("MACOS_TEST") and not os.environ.get("BACKUP_DIR"): print("not in a test session"); return 4
    os.makedirs(STATE, exist_ok=True); lock = open(STATE + "/backup.lock", "w")
    try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError: print("a backup is already running"); return 3
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP): signal.signal(s, on_stop)
    os.nice(19 - os.nice(0)); subprocess.run(["ionice", "-c3", "-p", str(os.getpid())], stderr=subprocess.DEVNULL)
    rep = Report(); rep(True, stage="run", pid=os.getpid(), disk=disk, start=time.time(), done=0, total=0, files=0, added=0, item="", error="")
    def end(stage, **k): rep.d.pop("item", None); rep(True, stage=stage, end=time.time(), **k); return 0 if stage == "done" else 1
    if not os.environ.get("BACKUP_DIR") and not os.path.ismount(disk): return end("failed", error="The backup disk is not connected.")
    try:
        store = Store(disk, True)
        for f in os.listdir(store.obj):                                                 # left by one that was cut off
            if f.startswith("new-"): os.unlink(f"{store.obj}/{f}")
        old = store.list(); last = old[-1] if old else None; rep(True, total=last["size"] if last else 0, first=not last)
        if not last:                                                                   # the first time takes a while: count first, so that there is a bar
            r = Run(store, skip, lambda *a, **k: None); total = 0; todo = [HOME]
            while todo:
                d = todo.pop()
                try:
                    es = list(os.scandir(d))
                    if any(e.name == "CACHEDIR.TAG" for e in es): continue
                    for e in es:
                        if e.path in r.skip or e.name in NAMES: continue
                        if e.is_dir(follow_symlinks=False): todo.append(e.path) if e.stat(follow_symlinks=False).st_dev == r.dev else None
                        elif e.is_file(follow_symlinks=False): total += e.stat().st_size
                except OSError: pass
                if stopped: raise Stop
            rep(True, total=total)
        store.warm(last["root"] if last else "")
        while True:
            store.new = {}
            try: r = Run(store, skip, rep); root = r.folder(HOME, last["root"] if last else None); break
            except Full:
                try: os.unlink(store.temp())
                except OSError: pass
                if len(old) < 2: raise
                drop(store, [old.pop(0)]); store.warm(last["root"])                                               # the oldest makes room, as in Time Machine; the last one stays
        if not root: raise OSError("the home folder could not be read")
        os.sync()                                                                       # everything is really on the disk before it counts
        if stopped: raise Stop
        now = time.time(); name = time.strftime("%Y-%m-%dT%H-%M-%S", time.localtime(now))
        s = {"time": now, "root": root, "files": r.files, "size": r.size, "added": r.added, "addedSize": r.addedSize, "missed": r.missed[:200]}
        with open(f"{store.snaps}/{name}.new", "w") as f: json.dump(s, f); f.flush(); os.fsync(f.fileno())
        os.replace(f"{store.snaps}/{name}.new", f"{store.snaps}/{name}.json"); store.chill(root); rep(True, item="Tidying up…")
        drop(store, thin(store.list(), now)); os.sync()
        l = store.list(); return end("done", files=r.files, done=r.size, added=r.addedSize, missed=r.missed[:20], count=len(l), oldest=l[0]["time"], latest=now, free=store.room())
    except Stop: return end("stopped")
    except Full: return end("failed", error="The backup disk is full.")
    except (OSError, ValueError) as e: return end("failed", error="The backup disk was removed." if not os.path.isdir(os.path.dirname(Store(disk).dir)) else f"{e.strerror if isinstance(e, OSError) and e.strerror else e}.".replace("..", "."))


def free_name(p):
    if not os.path.lexists(p): return p
    b, x = os.path.splitext(p); b, x = (p, "") if os.path.isdir(p) else (b, x); n = 1
    while os.path.lexists(q := f"{b} (from backup{'' if n == 1 else ' ' + str(n)}){x}"): n += 1
    return q


def bring(store, e, dst):
    """one entry to a path that does not exist yet"""
    name, kind, size, mt, mode, h = e
    if kind == "l": os.symlink(h, dst); return 1
    if kind == "d":
        os.mkdir(dst, 0o700); n = sum(bring(store, x, f"{dst}/{x[0]}") for x in store.tree(h))
        os.chmod(dst, mode)
        if mt: os.utime(dst, ns=(mt, mt))
        return n
    tmp = dst + ".restoring"; s = hashlib.sha256()
    try:
        with open(store.path(h), "rb") as f, open(os.open(tmp, os.O_RDWR | os.O_CREAT | os.O_EXCL, 0o600), "w+b") as o:
            shared = clone(f.fileno(), o.fileno()); src = o if shared else f
            while b := src.read(4 << 20):
                s.update(b)
                if not shared: o.write(b)
        if s.hexdigest() != h: raise ValueError(f"“{name}” is damaged in this backup. Try an earlier one.")
        os.chmod(tmp, mode); os.utime(tmp, ns=(mt, mt)); os.rename(tmp, dst); return 1
    except BaseException:
        if os.path.exists(tmp): os.unlink(tmp)
        raise


def restore(disk, when, paths, to, replace):
    store = Store(disk); out = []; n = 0
    for p in paths:
        p = os.path.relpath(p, HOME) if p.startswith("/") else p; e = store.find(when, p); base = to or os.path.dirname(os.path.join(HOME, p)); os.makedirs(base, exist_ok=True)
        dst = os.path.join(base, e[0] or "Home"); new = free_name(dst); n += bring(store, e, new)           # complete beside it first, only then the old one goes
        if replace and new != dst:
            if subprocess.run(["gio", "trash", "--", dst]).returncode: raise OSError(f"“{e[0]}” could not be moved to the Trash. The old version is beside it.")
            os.rename(new, dst); new = dst
        out.append(new)
    print(json.dumps({"paths": out, "files": n}))


def check(disk, everything):
    store = Store(disk); bad = []; seen = set(); n = 0; l = store.list(); todo = [(s["root"], "") for s in (l if everything else l[-1:])]
    while todo:
        h, at = todo.pop()
        if h in seen: continue
        seen.add(h)
        try: t = store.tree(h)
        except (OSError, ValueError) as e: bad.append([at or "/", str(e)]); continue
        for e in t:
            if e[1] == "d": todo.append((e[5], f"{at}/{e[0]}"))
            elif e[1] == "f" and e[5] not in seen:
                seen.add(e[5]); n += 1
                try:
                    with open(store.path(e[5]), "rb") as f:
                        if hashlib.file_digest(f, "sha256").hexdigest() != e[5]: bad.append([f"{at}/{e[0]}", "damaged"])
                except OSError as x: bad.append([f"{at}/{e[0]}", x.strerror])
    print(json.dumps({"files": n, "bad": bad})); return bool(bad)


def disks():
    j = json.loads(subprocess.run(["lsblk", "-J", "-b", "-o", "NAME,LABEL,UUID,FSTYPE,SIZE,MOUNTPOINTS,RM,HOTPLUG,PKNAME,MODEL,TYPE"], capture_output=True, text=True).stdout or "{}"); r = []; home = os.stat(HOME).st_dev; me = ""; all_ = []
    def walk(l, top):
        for d in l:
            t = top or d
            for m in d.get("mountpoints") or []:
                if m: all_.append((d, t, m))
            walk(d.get("children") or [], t)
    walk(j.get("blockdevices", []), None)
    for d, t, m in all_:
        try:
            if HOME == m or HOME.startswith(m.rstrip("/") + "/"): me = t["name"] if os.stat(m).st_dev == home else me
        except OSError: pass
    for d, t, m in all_:
        if not m.startswith(("/run/media/", "/media/", "/mnt/")) or not os.access(m, os.W_OK): continue
        s = os.statvfs(m); r.append({"mount": m, "uuid": d["uuid"], "name": d["label"] or os.path.basename(m), "fs": d["fstype"], "size": s.f_blocks * s.f_frsize, "free": s.f_bavail * s.f_frsize, "same": t["name"] == me, "removable": bool(d["rm"] or d["hotplug"]), "has": len(Store(m).list()) if os.path.isdir(f"{m}/{FOLDER}") else 0})
    # and the one the files are on: brings back what was deleted or changed, but is no help when the disk breaks
    l = [(d, t, m) for d, t, m in all_ if own(m) and os.stat(m).st_dev == home and not m.startswith("/run/media/")]
    if l:
        d, t, m = max(l, key=lambda x: len(x[2])); s = os.statvfs(m)
        r.append({"mount": m, "uuid": d["uuid"], "name": "Home", "fs": d["fstype"], "size": s.f_blocks * s.f_frsize, "free": s.f_bavail * s.f_frsize, "same": True, "home": True, "removable": False, "has": len(Store(m).list())})
    print(json.dumps(r))


def where():
    """the disk chosen in System Settings"""
    if os.environ.get("BACKUP_DIR"): print(json.dumps({"mount": "/", "name": "Test", "objects": os.environ["BACKUP_DIR"] + "/objects"})); return
    try:
        with open(STATE + "/prefs.json") as f: p = json.load(f)
    except (OSError, ValueError): p = {}
    u = p.get("tmDisk"); m = subprocess.run(["findmnt", "-rno", "TARGET", "-S", "UUID=" + u], capture_output=True, text=True).stdout.split("\n") if u else [""]
    m = [x.encode("latin1", "replace").decode("unicode_escape") for x in m if x] or [""]; mine = [x for x in m if own(x) and os.stat(x).st_dev == os.stat(HOME).st_dev]; m = max(mine, key=len) if mine else m[0]
    print(json.dumps({"mount": m, "name": p.get("tmName", ""), "set": bool(u), "objects": Store(m).obj if m else ""}))


def history(disk, path):
    store = Store(disk); path = os.path.relpath(path, HOME) if path.startswith("/") else path; out = []; known = {}
    parts = [p for p in path.split("/") if p and p != "."]
    if ".." in parts: raise FileNotFoundError("only your home folder is in the backups")
    for s in reversed(store.list()):
        h = s["root"]
        for part in parts:
            if h not in known:
                try: known[h] = {e[0]: e[5] for e in store.tree(h) if e[1] == "d"}
                except (OSError, ValueError): known[h] = {}
            h = known[h].get(part)
            if h is None: break
        out.append({"id": s["id"], "time": s["time"], "h": h})
    now = []
    try:
        for e in os.scandir(os.path.join(HOME, *parts)):
            st = e.stat(follow_symlinks=False); now.append([e.name.encode(errors="replace").decode(), "l" if e.is_symlink() else "d" if e.is_dir() else "f", 0 if e.is_dir() else st.st_size, st.st_mtime_ns, 0, ""])
    except OSError: now = None
    print(json.dumps({"snaps": out, "now": now}))


def main(a):
    if not a: print(__doc__); return 2
    c, a = a[0], a[1:]; skip = []; to = None; flags = set(); rest = []
    while a:
        x = a.pop(0)
        if x == "--skip": skip.append(a.pop(0))
        elif x == "--to": to = a.pop(0)
        elif x == "--": rest += a; break
        elif x.startswith("--"): flags.add(x)
        else: rest.append(x)
    try:
        if c == "disks": disks()
        elif c == "run": return run(rest[0], skip)
        elif c == "list": print(json.dumps(Store(rest[0]).list()))
        elif c == "ls": s = Store(rest[0]); print(json.dumps(s.tree(s.find(rest[1], rest[2] if len(rest) > 2 else "")[5])))
        elif c == "where": where()
        elif c == "history": history(rest[0], rest[1] if len(rest) > 1 else "")
        elif c == "tree": print(json.dumps(Store(rest[0]).tree(rest[1])))
        elif c == "restore": restore(rest[0], rest[1], rest[2:], to, "--replace" in flags)
        elif c == "check": return check(rest[0], "--all" in flags)
        elif c == "stop":
            with open(STATE + "/backup.json") as f: d = json.load(f)
            if d.get("stage") == "run" and "backup.py" in open(f"/proc/{d['pid']}/cmdline").read(): os.kill(d["pid"], signal.SIGTERM)
        else: print(__doc__); return 2
    except (OSError, ValueError) as e: print(e.strerror if isinstance(e, OSError) and e.strerror and not isinstance(e, FileNotFoundError) else str(e), file=sys.stderr); return 1
    return 0


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
