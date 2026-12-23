#!/usr/bin/env python3
"""Background sounds (System Settings › Accessibility): made here from noise, no recordings.
  ambience.py play NAME VOLUME     plays until its stdin closes; lines on stdin: "v 0.4" volume, "s rain" another sound, "q" fade out and end
  ambience.py make NAME FILE       writes one loop as a WAV file
Every sound is built on a circle (circular filters, events wrap around), so the loop has no seam."""
import os, select, subprocess, sys, time
import numpy as np
SR, SEC = 44100, 48
N = SR * SEC
F = np.fft.rfftfreq(N, 1 / SR)

def noise(r, slope, lo=20, hi=16000, soft=1.0):
    """noise whose level falls by `slope` dB per octave between two soft edges"""
    f = np.maximum(F, 1.0)
    a = f ** (slope / 6.02)
    a *= 1 / (1 + (lo / f) ** (4 * soft)) / (1 + (f / hi) ** (4 * soft))
    x = np.fft.irfft(a * np.exp(2j * np.pi * r.random(F.size)), N)
    return x / x.std()
def slow(r, period, sharp=1.0):
    """a slow, irregular rise and fall 0 … 1 that also closes on itself"""
    k = max(1, round(SEC / period)); t = np.arange(N) / N * 2 * np.pi
    p = k * t + 1.1 * np.sin(t + r.random() * 6) + 0.6 * np.sin(2 * t + r.random() * 6)
    return (0.5 + 0.5 * np.sin(p + r.random() * 6)) ** sharp
def add(x, at, s):
    i = (at + np.arange(s.size)) % N; np.add.at(x, i, s)
def drops(r, count, lo, hi, ms, rise=0.0, level=(0.2, 1)):
    x = np.zeros(N)
    for _ in range(count):
        n = int(SR * ms / 1000 * r.uniform(0.5, 1.6)); t = np.arange(n) / SR; f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        add(x, r.integers(N), np.sin(2 * np.pi * (f * t + rise * f * t * t / (2 * n / SR))) * np.exp(-5 * t * SR / n) * np.minimum(1, t * SR / 60) * r.uniform(*level) ** 2)
    return x

def balanced(r): return noise(r, -3)
def bright(r): return noise(r, 0, 80, 14000)
def dark(r): return noise(r, -6, 60, 900)
def rain(r):
    x = 0.55 * noise(r, -1.5, 500, 9000) + 0.25 * noise(r, -5, 60, 500)
    x *= 0.85 + 0.15 * slow(r, 9)
    return x + 1.5 * drops(r, 5200, 1500, 7000, 9, 0, (0.1, 0.8)) + 1.6 * drops(r, 420, 500, 1700, 28, 0.5, (0.1, 0.8))
def ocean(r):
    a, b = slow(r, 11, 2.2), slow(r, 16, 2.6)
    return 0.16 * noise(r, -5, 70, 400) + 0.95 * a * noise(r, -3, 160, 1600) + 0.40 * np.roll(a, SR // 2) ** 1.6 * noise(r, -1.5, 900, 7000) + 0.5 * b * noise(r, -3.5, 130, 900)
def stream(r):
    x = 0.30 * noise(r, -3, 250, 3500) + 0.12 * noise(r, -1, 1500, 8000)
    return x + 1.0 * drops(r, 5200, 350, 1500, 45, 0.9, (0.1, 0.75)) + 0.7 * drops(r, 700, 180, 420, 90, 0.7, (0.1, 0.8))
def night(r):
    t = np.arange(N) / SR; x = 0.03 * noise(r, -2, 300, 3000)
    for f, rate, n, g in ((4300, 1.75, 3, 0.45), (4720, 1.25, 4, 0.30), (3900, 2.25, 2, 0.20)):
        cyc = round(rate * SEC) / SEC; ph = (t * cyc + r.random()) % 1; k = ph * cyc ** -1 * 28
        x += g * np.sin(2 * np.pi * round(f * SEC) / SEC * t) * np.where(k < n, np.sin(np.pi * (k % 1)) ** 2, 0) * (0.5 + 0.5 * slow(r, 13))
    return x
def fire(r):
    x = 0.22 * noise(r, -4, 90, 600) * (0.7 + 0.3 * slow(r, 5)) + 0.09 * noise(r, -2, 700, 7000)
    for _ in range(170):                                            # crackles come in little bursts
        at = r.integers(N)
        for _ in range(r.integers(1, 9)):
            n = r.integers(60, 500); add(x, at + r.integers(0, SR // 6), r.standard_normal(n) * np.exp(-6 * np.arange(n) / n) * r.uniform(0.15, 1.1))
    return x
SOUNDS = dict(balanced=balanced, bright=bright, dark=dark, rain=rain, ocean=ocean, stream=stream, night=night, fire=fire)
LEVEL = dict(bright=0.55, dark=1.3, night=0.6, fire=0.8)

def loop(name):
    c = os.path.join(os.environ.get('XDG_CACHE_HOME') or os.path.expanduser('~/.cache'), 'macos-rice', 'sounds'); os.makedirs(c, exist_ok=True)
    p = f'{c}/{name}-2.npy'
    if os.path.exists(p): return np.load(p, mmap_mode='r')
    out = []
    for ch in (0, 1):
        x = SOUNDS[name](np.random.default_rng(100 + ch if name != 'night' else 7))           # two different sides: it is all around you
        out.append(np.roll(x, 17 * ch) if name == "night" else x)
    x = np.stack(out, 1)
    x *= 0.11 * LEVEL.get(name, 1) / np.sqrt((x ** 2).mean())
    x = np.tanh(x * 1.2) / 1.2
    np.save(p + '.part.npy', x.astype(np.float32)); os.replace(p + '.part.npy', p)
    return np.load(p, mmap_mode='r')

def play(name, vol):
    test = bool(os.environ.get('MACOS_TEST'))
    out = None if test else subprocess.Popen(['pw-play', '--raw', '--format=f32', '--channels=2', '--rate=%d' % SR, '--latency=100ms', '-P', '{ media.name = "Background Sounds", application.name = "Background Sounds" }', '-'], stdin=subprocess.PIPE)
    x, at, g, end = loop(name), 0, 0.0, False
    old, mix, B = None, 1.0, SR // 20
    os.set_blocking(0, False); buf = b''
    while True:
        if select.select([0], [], [], 0)[0]:
            d = os.read(0, 4096)
            if not d: end = True
            buf += d
            *ls, buf = buf.split(b'\n')
            for l in ls:
                a = l.decode().split()
                if a[:1] == ['v']: vol = float(a[1])
                elif a[:1] == ['q']: end = True
                elif a[:1] == ['s'] and a[1] in SOUNDS and a[1] != name: old, mix, name = x, 0.0, a[1]; x = loop(name)
        i = np.arange(at, at + B) % N; s = np.array(x[i])
        if old is not None:                                        # one sound melts into the next
            m = np.linspace(mix, min(1, mix + 0.05), B)[:, None]; s = s * np.sqrt(m) + old[i] * np.sqrt(1 - m); mix += 0.05
            if mix >= 1: old = None
        to = 0.0 if end else vol; step = 0.05 / (0.7 if end else 1.6)
        g2 = g + max(-step, min(step, to - g))
        s = (s * np.linspace(g, g2, B)[:, None]).astype(np.float32); g = g2; at = (at + B) % N
        if test: time.sleep(0.05)
        else:
            try: out.stdin.write(s.tobytes()); out.stdin.flush()
            except BrokenPipeError: return
        if end and g <= 0: break
    if out: out.stdin.close(); out.wait()

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[:1] == ['play'] and a[1] in SOUNDS: play(a[1], float(a[2]))
    elif a[:1] == ['make'] and a[1] in SOUNDS:
        import wave
        w = wave.open(a[2], 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(loop(a[1]), -1, 1) * 32767).astype('<i2').tobytes()); w.close()
    else: sys.exit(__doc__)
