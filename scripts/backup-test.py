#!/usr/bin/env python3
"""backup-test.py [FOLDER ON THE FILE SYSTEM TO TEST]: backup.py against a made-up home folder"""
import importlib.util, json, os, random, shutil, subprocess, sys, tempfile, time
here = os.path.dirname(os.path.abspath(__file__)); T = tempfile.mkdtemp(); D = tempfile.mkdtemp(dir=sys.argv[1] if len(sys.argv) > 1 else None); H = T + "/home"; bad = 0
env = dict(os.environ, BACKUP_HOME=H, BACKUP_DIR=D + "/b", MACOS_STATE=T + "/state")
def bk(*a, ok=True, **k):
    r = subprocess.run([sys.executable, here + "/backup.py", *a], env={**env, **k}, capture_output=True, text=True)
    if ok and r.returncode: print("   ", a, r.returncode, r.stderr[-600:])
    return r
def t(b, what):
    global bad; print("ok  " if b else "FAIL", what); bad += not b
def w(p, s, m=0o644):
    p = H + "/" + p; os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "wb").write(s if isinstance(s, bytes) else s.encode()); os.chmod(p, m)
def snaps(): return json.loads(bk("list", D).stdout)
def ls(s, p=""): r = bk("ls", D, s, p, ok=False); return {e[0]: e for e in json.loads(r.stdout)} if r.returncode == 0 else None
state = lambda: json.load(open(T + "/state/backup.json"))
def going(q):
    """until this very run copies (a busy computer takes longer to get there)"""
    for _ in range(400):
        try:
            j = state()
            if j.get("pid") == q.pid and j["stage"] == "run" and j["done"] > 60 << 20: return
        except (OSError, ValueError): pass
        if q.poll() is not None: return
        time.sleep(0.02)
def objs(): return sum(len(f) for _, _, f in os.walk(D + "/b/objects"))
def same(a, b): return subprocess.run(["diff", "-r", "--no-dereference", a, b], capture_output=True, text=True).stdout == ""
random.seed(1)
w("Documents/a.txt", "one"); w("Documents/copy of a.txt", "one"); w("Documents/ü 'x' \"y\"\n:z?.txt", "odd name"); w("Documents/empty", ""); w("bin/run", "#!/bin/sh", 0o755); w("big", random.randbytes(9 << 20)); w("secret", "s", 0o600)
w(".cache/x", "no"); w("p/node_modules/m.js", "no"); w("tagged/CACHEDIR.TAG", ""); w("tagged/x", "no"); w("mine/skip/x", "no"); os.symlink("a.txt", H + "/Documents/link"); os.symlink("/nowhere", H + "/broken"); os.mkfifo(H + "/pipe"); os.makedirs(H + "/void")
w("locked", "x"); os.chmod(H + "/locked", 0); os.utime(H + "/Documents/a.txt", ns=(10**18, 10**18 + 123456700))
t(bk("run", D, "--skip", "mine/skip").returncode == 0, "first backup"); s1 = snaps()[0]["id"]; r = ls(s1)
t(set(r) == {"Documents", "bin", "big", "secret", "p", "mine", "broken", "void"}, "right things in it, caches, pipes and skipped ones not"); t(state()["stage"] == "done" and [m[0] for m in state()["missed"]] == ["locked"], "says what could not be read")
t(len({ls(s1, "Documents")[n][5] for n in ("a.txt", "copy of a.txt")}) == 1, "same content kept once"); n = objs()
time.sleep(1.1); bk("run", D, "--skip", "mine/skip"); t(len(snaps()) == 2 and objs() == n and state()["added"] == 0, "nothing changed: nothing added")
time.sleep(1.1); w("Documents/a.txt", "two!"); os.unlink(H + "/big"); shutil.rmtree(H + "/bin"); w("new/deep/er/f", "f"); bk("run", D, "--skip", "mine/skip"); s3 = snaps()[2]["id"]
t(ls(s3, "Documents")["a.txt"][2] == 4 and "big" not in ls(s3) and "big" in ls(s1), "each backup is of its own time"); t(ls(s1, "new") is None and ls(s3, "new/deep/er")["f"][2] == 1, "folders that came later")
# back
O = T + "/out"; j = json.loads(bk("restore", D, s1, "Documents", "big", "bin", "--to", O).stdout); bk("restore", D, s1, "Documents", "--to", O + "2")
t(open(O + "/Documents/a.txt").read() == "one" and os.stat(O + "/Documents/a.txt").st_mtime_ns == 10**18 + 123456700 and os.access(O + "/bin/run", os.X_OK) and os.readlink(O + "/Documents/link") == "a.txt" and os.path.getsize(O + "/big") == 9 << 20, "restored as it was: content, time, rights, links")
t(same(O + "/Documents", O + "2/Documents"), "twice the same"); bk("restore", D, s1, H + "/Documents/a.txt"); t(open(H + "/Documents/a.txt").read() == "two!" and open(H + "/Documents/a (from backup).txt").read() == "one", "the present one is kept beside it")
fake = T + "/fake"; os.makedirs(fake); open(fake + "/gio", "w").write(f"#!/bin/sh\nmkdir -p {T}/trash; mv \"$3\" {T}/trash/\n"); os.chmod(fake + "/gio", 0o755)
bk("restore", D, s1, "Documents/a.txt", "--replace", PATH=fake + ":" + os.environ["PATH"]); t(open(H + "/Documents/a.txt").read() == "one" and open(T + "/trash/a.txt").read() == "two!", "or goes to the Trash")
open(fake + "/gio", "w").write("#!/bin/sh\nexit 1\n"); w("Documents/a.txt", "three"); r = bk("restore", D, s1, "Documents/a.txt", "--replace", ok=False, PATH=fake + ":" + os.environ["PATH"]); t(r.returncode == 1 and open(H + "/Documents/a.txt").read() == "three", "no Trash: nothing is lost")
t(bk("restore", D, s1, "nope", ok=False).returncode == 1, "what is not there cannot come back")
# damage
t(json.loads(bk("check", D, "--all").stdout)["bad"] == [], "check: all good"); h = ls(s1)["secret"][5]; p = f"{D}/b/objects/{h[:2]}/{h}"; os.chmod(p, 0o644); open(p, "w").write("x")
r = bk("check", D, "--all", ok=False); t(r.returncode == 1 and json.loads(r.stdout)["bad"] == [["/secret", "damaged"]], "check finds the damaged one"); r = bk("restore", D, s1, "secret", "--to", O + "3", ok=False); t(r.returncode == 1 and os.listdir(O + "3") == [], "and it is not handed out as good"); os.unlink(p)
time.sleep(1.1); bk("run", D, "--skip", "mine/skip"); t(open(p).read() == "s", "lost content is stored again")
# stopped in the middle, then again
w("huge", random.randbytes(1) * (600 << 20)); q = subprocess.Popen([sys.executable, here + "/backup.py", "run", D], env=env); going(q); k = len(snaps()); bk("stop"); q.wait(); t(state()["stage"] == "stopped" and len(snaps()) == k, f"stopped: does not count ({state()['stage']})")
q = subprocess.Popen([sys.executable, here + "/backup.py", "run", D], env=env); going(q); t(bk("run", D, ok=False).returncode == 3, "never two at once"); q.kill(); q.wait(); os.unlink(H + "/huge"); time.sleep(1.1)
bk("run", D, "--skip", "mine/skip"); t(len(snaps()) == k + 1 and not [f for f in os.listdir(D + "/b/objects") if len(f) != 2], "after a crash: goes on"); t(json.loads(bk("check", D, "--all").stdout)["bad"] == [], "and everything is whole")
# thinning
spec = importlib.util.spec_from_file_location("b", here + "/backup.py"); b = importlib.util.module_from_spec(spec); spec.loader.exec_module(b)
now = time.time(); many = [{"time": now - i * 3600, "id": i} for i in range(24 * 120)]; gone = {s["id"] for s in b.thin(many, now)}; left = [s for s in many if s["id"] not in gone]
t(24 + 28 + 10 <= len(left) <= 24 + 33 + 16 and left[0]["id"] == 0 and all(i not in gone for i in range(24)), f"120 days of hours become {len(left)} backups"); t(not b.thin(left, now), "and thinning again takes no more"); a = [s["time"] for s in left]; t(max(x - y for x, y in zip(a, a[1:])) < 9 * 86400, "without big gaps")
st = b.Store(D); st.dir = D + "/b"; st.obj = st.dir + "/objects"; st.snaps = st.dir + "/snapshots"; l = st.list(); b.drop(st, l[:-1]); t(len(snaps()) == 1 and json.loads(bk("check", D, "--all").stdout)["bad"] == [] and objs() < n + 6, "dropping old ones leaves the last one whole")
open(D + "/b/snapshots/2020-01-01T00-00-00.json", "w").write("{"); c = objs(); b.sweep(st); t(objs() == c, "an unreadable backup: nothing is swept")
print("all passed" if not bad else f"{bad} FAILED"); shutil.rmtree(T); shutil.rmtree(D); sys.exit(bool(bad))
