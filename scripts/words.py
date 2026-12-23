#!/usr/bin/env python3
"""Dictionary and reading aloud, all on this computer. `define` prints one line of JSON.
  words.py define WORD | say [SPEED] (text on stdin) | build-dict WORDNET_DIR"""
import json, os, re, sqlite3, sys
D = os.path.expanduser('~/.local/share/macos-rice')
DB = D + '/dict.db'
POS = dict(n='noun', v='verb', a='adjective', s='adjective', r='adverb')
RULES = [('n', 's', ''), ('n', 'ses', 's'), ('n', 'xes', 'x'), ('n', 'zes', 'z'), ('n', 'ches', 'ch'), ('n', 'shes', 'sh'), ('n', 'men', 'man'), ('n', 'ies', 'y'), ('v', 's', ''), ('v', 'ies', 'y'), ('v', 'es', 'e'),
         ('v', 'es', ''), ('v', 'ed', 'e'), ('v', 'ed', ''), ('v', 'ing', 'e'), ('v', 'ing', ''), ('a', 'er', ''), ('a', 'est', ''), ('a', 'er', 'e'), ('a', 'est', 'e')]

def out(x): print(json.dumps(x, ensure_ascii=False)); sys.exit(0)

def define(word):
    w = word.strip().strip('.,;:!?"“”\'()[]').lower()
    if not os.path.exists(DB): out({'word': w, 'error': 'no dictionary'})
    c = sqlite3.connect('file:%s?mode=ro' % DB, uri=True)
    def senses(q, only=None):
        r = c.execute('SELECT pos, gloss, words FROM sense WHERE word = ? ORDER BY pos_rank, rank', (q,)).fetchall()
        return [x for x in r if not only or x[0] == only or (only == 'a' and x[0] == 's')]
    found, seen = [], set()
    def add(base, only=None):
        for p, g, ws in senses(base, only):
            if (p, g) in seen: continue
            seen.add((p, g)); found.append((base, p, g, ws))
    add(w)
    for (base, p) in c.execute('SELECT base, pos FROM irregular WHERE form = ?', (w,)).fetchall(): add(base, p)
    if not found or w.endswith(('s', 'ed', 'ing', 'er', 'est')):
        for p, end, to in RULES:
            if w.endswith(end) and len(w) > len(end) + 1:
                b = w[:-len(end)] + to; add(b, p)
                if end in ('ed', 'ing') and len(b) > 3 and b[-1] == b[-2]: add(b[:-1], p)
    groups = {}
    for base, p, g, ws in found:
        parts = re.split(r';\s*(?=")', g)
        groups.setdefault((base, POS[p]), []).append({'text': parts[0].strip().rstrip(';'), 'examples': [x.strip().strip('"') for x in parts[1:]][:1], 'same': [x for x in ws.split('|') if x.lower() != base][:5]})
    near = []
    if not found and len(w) > 2:                       # a typo: words that begin alike and look most alike
        import difflib
        pool = {r[0] for r in c.execute('SELECT DISTINCT word FROM sense WHERE word >= ? AND word < ?', (w[0], w[0] + '\uffff')) if abs(len(r[0]) - len(w)) < 3}
        near = difflib.get_close_matches(w, pool, 5, 0.75)
    out({'word': found[0][0] if found else w, 'asked': w, 'groups': [{'word': b, 'pos': p, 'senses': s[:4]} for (b, p), s in list(groups.items())[:4]], 'near': near})

def build(src):
    tmp = DB + '.new'
    if os.path.exists(tmp): os.remove(tmp)
    c = sqlite3.connect(tmp)
    c.executescript('CREATE TABLE sense(word TEXT, pos TEXT, pos_rank INT, rank INT, gloss TEXT, words TEXT); CREATE TABLE irregular(form TEXT, base TEXT, pos TEXT);')
    files, uses = dict(n='noun', v='verb', a='adj', r='adv'), {}
    for line in open(src + '/index.sense', encoding='utf8'):              # how often each meaning is used
        k, off, n, cnt = line.split(); uses[(k.split('%')[0], {'1': 'n', '2': 'v', '3': 'a', '4': 'r', '5': 'a'}[k.split('%')[1][0]])] = uses.get((k.split('%')[0], {'1': 'n', '2': 'v', '3': 'a', '4': 'r', '5': 'a'}[k.split('%')[1][0]]), 0) + int(cnt)
    for p, name in files.items():
        syn = {}
        for line in open(f'{src}/data.{name}', encoding='utf8'):
            if line.startswith('  '): continue
            head, gloss = line.split('|', 1); f = head.split(); n = int(f[3], 16)
            syn[f[0]] = (f[2], gloss.strip(), '|'.join(re.sub(r'\(.*?\)$', '', f[4 + 2 * i]).replace('_', ' ') for i in range(n)))
        for line in open(f'{src}/index.{name}', encoding='utf8'):
            if line.startswith('  '): continue
            f = line.split(); offs = f[-int(f[2]):]
            for i, o in enumerate(offs): c.execute('INSERT INTO sense VALUES(?,?,?,?,?,?)', (f[0].replace('_', ' '), syn[o][0], -uses.get((f[0], p), 0), i, syn[o][1], syn[o][2]))
        for line in open(f'{src}/{name}.exc', encoding='utf8'):
            f = line.split()
            for b in f[1:]: c.execute('INSERT INTO irregular VALUES(?,?,?)', (f[0].replace('_', ' '), b.replace('_', ' '), p))
    c.executescript('CREATE INDEX i1 ON sense(word); CREATE INDEX i2 ON irregular(form); PRAGMA user_version = 1;'); c.commit(); c.close(); os.replace(tmp, DB)

def say(speed):
    """natural voice (piper) if it is set up, espeak otherwise; the audio goes to pw-play while the rest is still being made"""
    import signal, subprocess
    text = sys.stdin.read()[:20000].strip()
    voice = D + '/models/voice-en.onnx'
    try:
        if not os.path.exists(voice): raise ImportError
        from piper import PiperVoice, SynthesisConfig
        v = PiperVoice.load(voice)
    except ImportError:
        os.execvp('espeak-ng', ['espeak-ng', '-s', str(int(165 * speed)), '--', text])
    p = subprocess.Popen(['pw-play', '--raw', '--format=s16', '--channels=1', '--rate=%d' % v.config.sample_rate, '-'] if not os.environ.get('MACOS_TEST') else ['cat'], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL if os.environ.get('MACOS_TEST') else None)
    signal.signal(signal.SIGTERM, lambda *_: (p.kill(), os._exit(0)))
    for c in v.synthesize(text, syn_config=SynthesisConfig(length_scale=1 / speed)): p.stdin.write(c.audio_int16_bytes)
    p.stdin.close(); p.wait()

a = sys.argv[1:]
if a[:1] == ['define']: define(a[1])
elif a[:1] == ['say']: say(float(a[1]) if len(a) > 1 else 1.0)
elif a[:1] == ['build-dict']: build(a[1])
else: sys.exit(__doc__)
