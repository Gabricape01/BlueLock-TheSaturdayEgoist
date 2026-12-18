#!/usr/bin/env python3
"""Original backing tracks for the rhythm minigame (deterministic; numpy + scipy).
Every track follows its chart grid: beat 0 starts after LEAD_IN seconds and each
phase of the chart opens a new layer (level 0..4, the finale is level 4). The
silent beats before a phase carry a build-up (snare roll, riser, impact) and the
phase starts on a crash. Three styles, one per chapter:
  dark - cap. 01, dark electro: sidechained supersaw stabs, 16th arp, hook lead
  rock - cap. 03, electro rock: palm-muted power chords, backbeat, twin lead
  epic - cap. 05, cinematic: heartbeat, piano, strings, toms, anthem lead
All melodies, chords and sounds are written here. Output: Ogg Vorbis via ffmpeg."""
import math, os, subprocess, tempfile, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
LEAD_IN = 2.0
MINOR = [0, 2, 3, 5, 7, 8, 10]
NOISE = np.random.default_rng(23).standard_normal(SR * 4)

def hz(m): return 440.0 * 2 ** ((m - 69) / 12.0)

def deg(root, d):
    """Scale degree (natural minor, any integer) to midi note."""
    return root + 12 * (d // 7) + MINOR[d % 7]

def lp(x, cut, order=2):
    return sosfilt(butter(order, min(cut, SR * 0.45), "low", fs=SR, output="sos"), x)

def hp(x, cut, order=2):
    return sosfilt(butter(order, cut, "high", fs=SR, output="sos"), x)

def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)

def tt(n): return np.arange(n) / SR

def env(n, a=0.002, d=0.2, s=0.0, r=0.02):
    """Attack, exponential decay to sustain s, release over the last r seconds."""
    t = tt(n)
    e = s + (1 - s) * np.exp(-t / max(d, 1e-4))
    if a > 0: e *= np.minimum(1, t / a)
    rn = int(r * SR)
    if 0 < rn < n: e[-rn:] *= np.linspace(1, 0, rn)
    return e

def saw(freq, n, detune=0.0, phase=0.0):
    return 2 * ((phase + freq * (1 + detune) * tt(n)) % 1.0) - 1

def square(freq, n, width=0.5):
    return np.where((freq * tt(n)) % 1.0 < width, 1.0, -1.0)

# ---------------- drums ----------------
def kick(deep=False):
    n = int(0.45 * SR); t = tt(n)
    f = (38 if deep else 48) + (95 if deep else 130) * np.exp(-t * (18 if deep else 30))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (5 if deep else 9))
    click = hp(NOISE[:n], 3000) * np.exp(-t * 400) * 0.3
    return np.tanh((body + click) * 1.6) * 0.9

def snare(tight=False):
    n = int(0.3 * SR); t = tt(n)
    tone = (np.sin(2 * np.pi * 190 * t) + 0.5 * np.sin(2 * np.pi * 330 * t)) * np.exp(-t * 35)
    noise = bp(NOISE[SR:SR + n], 1200, 9000) * np.exp(-t * (28 if tight else 16))
    return (tone * 0.5 + noise * 1.6) * 0.8

def clap():
    n = int(0.35 * SR); t = tt(n)
    burst = sum(np.exp(-np.maximum(t - k * 0.011, 0) * 160) * (t >= k * 0.011) for k in range(3))
    tail = np.exp(-np.maximum(t - 0.033, 0) * 14) * (t >= 0.033)
    return bp(NOISE[2 * SR:2 * SR + n], 900, 6000) * (burst * 0.6 + tail) * 1.3

def hat(open_=False):
    n = int((0.35 if open_ else 0.06) * SR)
    return hp(NOISE[3 * SR:3 * SR + n], 7000, 4) * env(n, 0.0005, 0.11 if open_ else 0.016) * 1.4

def rim():
    n = int(0.08 * SR); t = tt(n)
    return (np.sin(2 * np.pi * 1700 * t) * 0.6 + bp(NOISE[:n], 2000, 7000)) * np.exp(-t * 70) * 0.6

def tom(pitch):
    n = int(0.6 * SR); t = tt(n)
    f = pitch * (1 + 0.6 * np.exp(-t * 20))
    return np.tanh(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 6) * 1.8) * 0.8

def crash():
    n = int(2.4 * SR)
    return hp(NOISE[:n], 5000, 2) * env(n, 0.001, 0.55) * 0.4

def riser(seconds):
    n = int(seconds * SR); t = tt(n)
    x = t / seconds
    sweep = np.sin(2 * np.pi * np.cumsum(150 + 2200 * x ** 2) / SR)
    noise = hp(NOISE[:n], 1500) * x ** 2
    return (sweep * 0.3 + noise * 0.35) * x ** 1.5 * 0.5

def impact():
    n = int(1.5 * SR); t = tt(n)
    return np.sin(2 * np.pi * np.cumsum(30 + 60 * np.exp(-t * 8)) / SR) * np.exp(-t * 2.5) * 0.9

# ---------------- tonal ----------------
def sub_bass(m, seconds, drive=1.0, bright=900):
    n = int(seconds * SR)
    f = hz(m)
    s = np.sin(2 * np.pi * f * tt(n)) * 0.9 + lp(saw(f, n), bright) * 0.5
    return np.tanh(s * drive) * env(n, 0.003, seconds * 0.8, 0.6, 0.02) * 0.55

def supersaw(ms, seconds, cut=3500, voices=5, attack=0.005, decay=0.25, sustain=0.3):
    n = int(seconds * SR)
    left = np.zeros(n); right = np.zeros(n)
    for m in ms:
        for v in range(voices):
            x = saw(hz(m), n, (v - (voices - 1) / 2) * 0.006, phase=(v * 0.37) % 1)
            if v % 2: left += x
            else: right += x
    e = env(n, attack, decay, sustain, 0.03)
    k = 0.35 / (voices * len(ms)) ** 0.5
    return lp(left, cut) * e * k, lp(right, cut) * e * k

def pluck(m, seconds, bright=6000):
    n = int(seconds * SR); t = tt(n)
    x = saw(hz(m), n) + 0.5 * square(hz(m) * 2.0, n, 0.3)
    return (lp(x, bright) * np.exp(-t * 25) + lp(x, 900) * np.exp(-t * 7)) * 0.22

def piano(m, seconds, vel=1.0):
    n = int(seconds * SR); t = tt(n)
    f = hz(m); s = np.zeros(n)
    for h in range(1, 11):
        fh = f * h * math.sqrt(1 + 0.0004 * h * h)
        if fh > SR / 2.3: break
        s += np.sin(2 * np.pi * fh * t) * np.exp(-t * (0.9 + 0.7 * h)) / h ** 1.1
    hammer = bp(NOISE[:n], 1500, 5000) * np.exp(-t * 120) * 0.05
    rel = np.minimum(1, (n - np.arange(n)) / (0.08 * SR))
    return (s + hammer) * rel * 0.32 * vel

def strings(ms, seconds, cut=2200):
    n = int(seconds * SR); t = tt(n)
    left = np.zeros(n); right = np.zeros(n)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
    for m in ms:
        for v in range(3):
            ph = np.cumsum(hz(m) * (1 + (v - 1) * 0.005) * vib) / SR
            x = 2 * ((ph + v * 0.3) % 1) - 1
            if v == 1: left += x * 0.5; right += x * 0.5
            elif v == 0: left += x
            else: right += x
    e = np.minimum(1, t / 0.45) * np.minimum(1, (n - np.arange(n)) / (0.4 * SR))
    k = 0.11 / len(ms) ** 0.5
    return lp(left, cut) * e * k, lp(right, cut) * e * k

def guitar(ms, seconds, mute=True):
    n = int(seconds * SR); t = tt(n)
    x = sum(saw(hz(m), n, d) for m in ms for d in (-0.003, 0.003))
    x = np.tanh(lp(x, 2600 if mute else 4200) * 5)
    x = lp(x, 3200 if mute else 5200)
    e = np.exp(-t * 14) if mute else env(n, 0.002, 1.2, 0.5, 0.05)
    return bp(x, 90, 6000) * e * (0.22 if mute else 0.2)

def lead(m, seconds, kind="saw"):
    n = int(seconds * SR); t = tt(n)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.6 * t) * np.minimum(1, t / 0.25)
    ph = np.cumsum(hz(m) * vib) / SR
    if kind == "square": x = np.where(ph % 1 < 0.5, 1.0, -1.0) * 0.6 + (2 * (ph % 1) - 1) * 0.4
    elif kind == "soft": x = np.sin(2 * np.pi * ph) + 0.3 * np.sin(4 * np.pi * ph) + 0.15 * (2 * ((ph * 3) % 1) - 1)
    else: x = 2 * (ph % 1) - 1 + 0.5 * (2 * ((ph * 1.005) % 1) - 1)
    x = lp(x, 3000 if kind == "soft" else 4200)
    return x * env(n, 0.012, max(seconds, 0.3) * 1.5, 0.75, 0.04) * 0.2


# ---------------- orchestral kit ----------------
def choir(ms, seconds, vowel="a"):
    n = int(seconds * SR); t = tt(n)
    vib = 1 + 0.005 * np.sin(2 * np.pi * 5.0 * t + 1.3)
    x = np.zeros(n)
    for m in ms:
        for v in range(4):
            ph = np.cumsum(hz(m) * (1 + (v - 1.5) * 0.004) * vib) / SR
            x += 2 * ((ph + v * 0.21) % 1) - 1
    f1, f2 = {"a": (750, 1150), "o": (500, 850)}[vowel]
    y = bp(x, f1 * 0.8, f1 * 1.2) + bp(x, f2 * 0.85, f2 * 1.15) * 0.6 + lp(x, 400) * 0.3
    e = np.minimum(1, t / 0.35) * np.minimum(1, (n - np.arange(n)) / (0.3 * SR))
    return y * e * 0.09 / len(ms) ** 0.5

def taiko(pitch=55, gain=1.0):
    n = int(0.9 * SR); t = tt(n)
    f = pitch * (1 + 0.8 * np.exp(-t * 25))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 4.5)
    skin = lp(NOISE[:n], 900) * np.exp(-t * 30) * 0.6
    return np.tanh((body + skin) * 2.2) * 0.9 * gain

def stacc(ms, seconds):
    n = int(seconds * SR); t = tt(n)
    x = sum(saw(hz(m), n, d) for m in ms for d in (-0.004, 0.004))
    return lp(x, 2400) * np.exp(-t * 18) * np.minimum(1, t / 0.004) * 0.12 / len(ms) ** 0.5

def swell(seconds):
    n = int(seconds * SR); t = tt(n)
    return hp(NOISE[:n], 4000) * (t / seconds) ** 2.5 * 0.35

def brass(ms, seconds, cut=1800):
    l, r = supersaw(ms, seconds, cut=cut, voices=3, attack=0.03, decay=seconds * 0.6, sustain=0.5)
    return np.tanh(l * 3) * 0.5, np.tanh(r * 3) * 0.5

# ---------------- mixer ----------------
class Mix:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.bus = {b: np.zeros((self.n, 2)) for b in ("drums", "bass", "music", "lead")}
        self.verb = np.zeros((self.n, 2))
        self.delay = np.zeros((self.n, 2))
        self.kicks = []

    def add(self, bus, at, sig, gain=1.0, pan=0.0, verb=0.0, delay=0.0):
        if isinstance(sig, tuple): left, right = sig
        else:
            l, r = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
            left, right = sig * l * 1.41, sig * r * 1.41
        s = int(at * SR)
        if s >= self.n or s < 0: return
        m = min(len(left), self.n - s)
        block = np.stack([left[:m], right[:m]], 1) * gain
        self.bus[bus][s:s + m] += block
        if verb: self.verb[s:s + m] += block * verb
        if delay: self.delay[s:s + m] += block * delay

    def kick(self, at, sig, gain=1.0):
        self.kicks.append(at)
        self.add("drums", at, sig, gain)

    def render(self, spb, pump=0.55):
        # sidechain: bass and music duck under every kick
        duck = np.ones(self.n)
        t = tt(int(0.3 * SR))
        shape = 1 - pump * np.exp(-t / 0.09) * np.minimum(1, t / 0.004 + 0.6)
        for at in self.kicks:
            s = int(at * SR); m = min(len(shape), self.n - s)
            if m > 0: duck[s:s + m] = np.minimum(duck[s:s + m], shape[:m])
        out = self.bus["drums"] + self.bus["bass"] * duck[:, None] ** 0.6
        out += self.bus["music"] * duck[:, None] + self.bus["lead"]
        # dotted-eighth ping-pong delay
        d = int(spb * 0.75 * SR)
        echo = np.zeros_like(self.delay)
        for k in range(1, 5):
            src = self.delay[: self.n - d * k] * (0.45 ** k)
            if k % 2: echo[d * k:, 0] += src[:, 1]; echo[d * k:, 1] += src[:, 0]
            else: echo[d * k:] += src
        out += lp(echo.T, 3500).T * 0.8
        out += reverb(self.verb + echo * 0.3)
        return out

def reverb(wet, seconds=2.2, seed=7):
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    out = np.zeros_like(wet)
    size = 1 << int(math.ceil(math.log2(len(wet) + n)))
    for ch in range(2):
        ir = rng.standard_normal(n) * np.exp(-tt(n) * 3.2)
        ir[: int(0.02 * SR)] = 0
        ir = lp(hp(ir, 200), 6000)
        out[:, ch] = np.fft.irfft(np.fft.rfft(wet[:, ch], size) * np.fft.rfft(ir, size), size)[: len(wet)]
    return out * 0.012

# ---------------- songs ----------------
def beat_seconds(b, bpm, tempo=()):
    """Seconds from beat 0 to beat b with optional BPM changes [{b, bpm}]."""
    segs = [{"b": 0.0, "bpm": bpm}] + [x for x in tempo if x["b"] > 0]
    secs = 0.0
    for k, seg in enumerate(segs):
        end = segs[k + 1]["b"] if k + 1 < len(segs) else float("inf")
        if b <= seg["b"]: break
        secs += (min(b, end) - seg["b"]) * 60.0 / seg["bpm"]
    return secs

class Song:
    def __init__(self, spec, phases, end_beat, tempo=()):
        self.bpm = spec["bpm"]
        self.tempo = list(tempo)
        self.spb = 60.0 / spec["bpm"]
        self.root = spec["music"]["root"]
        self.prog = spec["music"]["prog"]
        self.danger = float(spec["music"].get("danger", 1.0))
        self.starts = [p["b"] for p in phases]
        self.end = int(math.ceil(end_beat))
        self.mix = Mix(LEAD_IN + beat_seconds(self.end + 4, self.bpm, self.tempo) + 3.5)

    def at(self, b): return LEAD_IN + beat_seconds(b, self.bpm, self.tempo)

    def level(self, b):
        k = max(i for i, s in enumerate(self.starts) if b >= s)
        return 4 if k == len(self.starts) - 1 else min(k, 3)

    def in_gap(self, b): return any(s <= b < s + 4 for s in self.starts)

    def phase_start(self, b): return any(s + 4 == b for s in self.starts)

    def chord(self, b):
        r, q = self.prog[(int(b) // 4) % len(self.prog)]
        base = self.root + r
        if q == "d": return base, [base, base + 3, base + 6]
        return base, [base, base + (3 if q == "m" else 4), base + 7]

    def buildup(self, b, deep=False):
        """Four silent beats before a phase: snare roll, riser, impact."""
        k = int(b - max(s for s in self.starts if s <= b))
        mx, sp = self.mix, self.spb
        if k == 0 and b > 0:
            mx.add("music", self.at(b), riser(4 * sp), 0.9, verb=0.3)
            mx.kick(self.at(b), kick(deep), 0.9)
        steps = (1, 2, 4, 8)[k]
        for q in range(steps):
            mx.add("drums", self.at(b + q / steps), snare(True), 0.18 + 0.12 * k + 0.04 * q, pan=0.15, verb=0.15)
        if k == 3: mx.add("drums", self.at(b + 1), impact(), 0.8)

    def outro(self, chord_fn):
        b = self.end + 1
        self.mix.kick(self.at(b), kick(True), 1.0)
        self.mix.add("drums", self.at(b), crash(), 0.9, verb=0.4)
        chord_fn(b)

    def melody(self, b, hook, kind, octave, gain=1.0, harmony=False, pan=0.0):
        if int(b) % 8: return
        answer = (int(b) // 8) % 2
        for (p, d, dur) in hook:
            if answer and p >= 6: d += 2  # second phrase: the tail climbs
            m = deg(self.root, d) + 12 * octave
            self.mix.add("lead", self.at(b + p), lead(m, dur * self.spb * 0.98, kind), gain, pan=pan, verb=0.35, delay=0.25)
            if harmony:
                self.mix.add("lead", self.at(b + p), lead(deg(self.root, d - 2) + 12 * octave, dur * self.spb * 0.98, kind), gain * 0.5, pan=-pan - 0.3, verb=0.35)

def song_dark(sg):
    """cap. 01: dark electro."""
    hook = [(0, 7, 0.75), (0.75, 9, 0.75), (1.5, 11, 0.5), (2, 10, 1), (3, 9, 0.5), (3.5, 8, 0.5),
            (4, 7, 0.75), (4.75, 6, 0.75), (5.5, 7, 0.5), (6, 11, 1.5), (7.5, 10, 0.5)]
    mx, sp = sg.mix, sg.spb
    K, C, H, HO, R = kick(), clap(), hat(), hat(True), rim()
    for b in range(sg.end + 1):
        lv = sg.level(b); root, ch = sg.chord(b)
        if b % 4 == 0:
            mx.add("music", sg.at(b), supersaw([m + 12 for m in ch], 4 * sp, cut=900 + 500 * lv, attack=0.6, decay=4, sustain=0.8), 0.7, verb=0.5)
        if sg.in_gap(b):
            sg.buildup(b)
            continue
        if sg.phase_start(b): mx.add("drums", sg.at(b), crash(), 0.7, verb=0.3)
        if lv >= 4: mx.kick(sg.at(b), K, 1.0)
        elif b % 2 == 0:
            mx.kick(sg.at(b), K, 1.0)
            if lv >= 1 and b % 4 == 2: mx.kick(sg.at(b + 0.5), K, 0.7)
        elif b % 4 == 3 and lv >= 2: mx.kick(sg.at(b + 0.5), K, 0.6)
        if lv >= 1 and b % 2 == 1: mx.add("drums", sg.at(b), C, 0.8, verb=0.2)
        for (o, oc, du) in ([(0, 0, 0.7), (0.75, 0, 0.25), (1.5, 1, 0.25)] if b % 2 == 0 else [(0.5, 0, 0.4)]):
            mx.add("bass", sg.at(b + o), sub_bass(root - 24 + 12 * oc, du * sp, 1.4, 500 + 300 * lv), 1.0)
        div = 4 if lv >= 2 else 2
        for q in range(div):
            mx.add("drums", sg.at(b + q / div), H, 0.55 if q / div == 0.5 else 0.3, pan=0.35)
        if lv >= 4: mx.add("drums", sg.at(b + 0.5), HO, 0.45, pan=-0.3)
        if lv >= 3 and b % 2 == 1: mx.add("drums", sg.at(b + 0.75), R, 0.5, pan=-0.4)
        if lv >= 1:
            mx.add("music", sg.at(b + 0.5), supersaw([m + 12 for m in ch], 0.4 * sp, cut=2200 + 600 * lv, decay=0.12, sustain=0.0), 1.0, verb=0.25)
        if lv >= 2:
            arp = [ch[0] + 24, ch[1] + 24, ch[2] + 24, ch[1] + 36]
            for q in range(4):
                mx.add("music", sg.at(b + q / 4), pluck(arp[(b * 4 + q) % 4], 0.3 * sp, 3000 + 800 * lv), 0.8, pan=(-0.5, 0.5)[q % 2], delay=0.15)
        if lv >= 3: sg.melody(b, hook, "square", 0, 1.0, harmony=lv >= 4, pan=0.1)
    sg.outro(lambda b: mx.add("music", sg.at(b), supersaw([m + 12 for m in sg.chord(0)[1]], 3.0, cut=2500, attack=0.01, decay=1.5), 1.0, verb=0.7))

def song_rock(sg):
    """cap. 03: electro rock."""
    hook = [(0, 7, 0.5), (0.5, 7, 0.5), (1, 9, 1), (2, 10, 0.5), (2.5, 9, 0.5), (3, 7, 1),
            (4, 5, 0.5), (4.5, 7, 0.5), (5, 6, 0.5), (5.5, 5, 0.5), (6, 4, 1.5), (7.5, 6, 0.5)]
    mx, sp = sg.mix, sg.spb
    K, S, H, HO = kick(), snare(), hat(), hat(True)
    for b in range(sg.end + 1):
        lv = sg.level(b); root, ch = sg.chord(b)
        power = [root - 12, root - 5, root]
        if sg.in_gap(b):
            sg.buildup(b)
            if b % 4 == 0: mx.add("music", sg.at(b), guitar(power, 4 * sp, mute=False), 0.6, pan=-0.4, verb=0.3)
            continue
        if sg.phase_start(b) or (lv >= 4 and b % 8 == 0): mx.add("drums", sg.at(b), crash(), 0.65, pan=0.3, verb=0.3)
        if b % 2 == 0: mx.kick(sg.at(b), K, 1.0)
        if b % 4 == 2 and lv >= 1: mx.kick(sg.at(b + 0.5), K, 0.75)
        if lv >= 4: mx.kick(sg.at(b + 0.5), K, 0.55)
        if b % 2 == 1 and lv >= 1: mx.add("drums", sg.at(b), S, 1.0, verb=0.25)
        for q in (0, 0.5):
            mx.add("drums", sg.at(b + q), HO if (lv >= 2 and q == 0.5 and b % 2 == 1) else H, 0.45 if q == 0 else 0.3, pan=0.3)
        for q in (0, 0.5):
            oc = 12 if (q == 0.5 and b % 4 == 3 and lv >= 2) else 0
            mx.add("bass", sg.at(b + q), sub_bass(root - 24 + oc, 0.45 * sp, 2.2, 1200), 0.95)
        if lv != 2 and not (lv == 4 and b % 4 == 0):
            for q in (0, 0.5):
                mx.add("music", sg.at(b + q), guitar(power, 0.45 * sp, mute=True), 0.9, pan=-0.45)
                if lv >= 1: mx.add("music", sg.at(b + q), guitar([m + 0.07 for m in power], 0.45 * sp, mute=True), 0.8, pan=0.45)
        if lv >= 2 and b % 4 == 0:
            mx.add("music", sg.at(b), guitar(power + [root + 12], 4 * sp * 0.97, mute=False), 0.75, verb=0.3)
            mx.add("music", sg.at(b), strings([m + 12 for m in ch], 4 * sp, cut=1800), 0.6, verb=0.4)
        if lv >= 3: sg.melody(b, hook, "saw", 1, 1.0, harmony=lv >= 4, pan=0.15)
    sg.outro(lambda b: mx.add("music", sg.at(b), guitar([sg.root - 12, sg.root - 5, sg.root, sg.root + 12], 3.0, mute=False), 1.0, verb=0.6))

def song_epic(sg):
    """cap. 05: cinematic, heartbeat to anthem."""
    hook = [(0, 7, 1), (1, 9, 1), (2, 11, 1.5), (3.5, 12, 0.5), (4, 11, 2), (6, 9, 1), (7, 8, 1)]
    mx, sp = sg.mix, sg.spb
    KD, S, H, C = kick(True), snare(), hat(), clap()
    for b in range(sg.end + 1):
        lv = sg.level(b); root, ch = sg.chord(b)
        if b % 4 == 0:
            for i, m in enumerate([root - 12] + [x + 12 for x in ch]):
                mx.add("music", sg.at(b + i * 0.02), piano(m, 4 * sp, 0.9 if i == 0 else 0.7), 0.9, pan=-0.2 + 0.15 * i, verb=0.5)
            if lv >= 1: mx.add("music", sg.at(b), strings([m + 12 for m in ch] + [ch[0] + 24], 4 * sp, cut=1500 + 300 * lv), 1.0, verb=0.6)
            if lv >= 4: mx.add("music", sg.at(b), strings([ch[0] + 24, ch[2] + 24, ch[1] + 36], 4 * sp, cut=3500), 0.7, verb=0.7)
        if sg.in_gap(b):
            sg.buildup(b, deep=True)
            if b % 2 == 0: mx.add("drums", sg.at(b), tom(70 + 10 * (b % 4)), 0.6, verb=0.3)
            continue
        if sg.phase_start(b): mx.add("drums", sg.at(b), crash(), 0.6, verb=0.5)
        mx.kick(sg.at(b), KD, 1.0)  # heartbeat: lub
        if lv <= 1 or b % 2 == 0: mx.kick(sg.at(b + 0.28), KD, 0.55)  # dub
        mx.add("bass", sg.at(b), sub_bass(root - 24, sp * (0.9 if lv >= 3 else 0.45), 1.2, 400), 0.9)
        if lv >= 2 and b % 2 == 1:
            mx.add("drums", sg.at(b), S, 0.9, verb=0.45)
            mx.add("drums", sg.at(b), C, 0.4, verb=0.3)
        if lv >= 2:
            arp = [ch[0] + 12, ch[2] + 12, ch[1] + 24, ch[2] + 12]
            for i, q in enumerate((0, 0.5)):
                mx.add("drums", sg.at(b + q), H, 0.25 if q == 0 else 0.4, pan=0.3)
                mx.add("music", sg.at(b + q), piano(arp[(2 * b + i) % 4], sp * 0.6, 0.55), 0.8, pan=0.35, verb=0.4)
        if lv >= 4:
            for q in (0.5, 0.75): mx.add("drums", sg.at(b + q), tom(90 if q == 0.5 else 75), 0.5, pan=-0.3, verb=0.2)
        if lv >= 3: sg.melody(b, hook, "soft", 0 if lv < 4 else 1, 1.1, harmony=lv >= 4)
    def end_chord(b):
        mx.add("music", sg.at(b), strings([m + 12 for m in sg.chord(0)[1]], 3.2, cut=2500), 1.2, verb=0.8)
        mx.add("music", sg.at(b), piano(sg.root - 12, 3.2), 1.0, verb=0.6)
    sg.outro(end_chord)


def song_orchestral(sg):
    """Epic orchestral, danger 0..2: strings, choir, war drums, brass. The
    danger of the chapter adds 16th ostinati, low brass, tritone stabs."""
    danger = sg.danger
    hook = [(0, 7, 1.5), (1.5, 8, 0.5), (2, 7, 2), (4, 10, 2), (6, 9, 1), (7, 8, 1)]
    mx, sp = sg.mix, sg.spb
    for b in range(sg.end + 1):
        lv = sg.level(b); root, tri = sg.chord(b)
        if b % 4 == 0:
            mx.add("music", sg.at(b), strings([m + 12 for m in tri] + [tri[0] + 24], 4 * sp, cut=1400 + 350 * lv), 1.0, verb=0.6)
            mx.add("bass", sg.at(b), strings([tri[0] - 12, tri[0] - 24], 4 * sp, cut=500), 1.3)
            if lv >= 1 + (danger < 0.5): mx.add("music", sg.at(b), choir([m + 12 for m in tri], 4 * sp, "a" if lv >= 3 else "o"), 1.1 + 0.2 * danger, verb=0.7)
        if sg.in_gap(b):
            sg.buildup(b, deep=True)
            if b % 2 == 0: mx.add("drums", sg.at(b), taiko(50, 0.8), 1.0, verb=0.4)
            if int(b) == max(x for x in sg.starts if x <= b): mx.add("drums", sg.at(b), swell(4 * sp), 0.8)
            continue
        if sg.phase_start(b): mx.add("drums", sg.at(b), crash(), 0.6, verb=0.5)
        div = 4 if (lv >= 3 or (danger >= 1.5 and lv >= 2)) else 2
        for k in range(div):
            m = [tri[0], tri[0], tri[1], tri[0]][k % 4] + 12 + (12 if k == div - 1 and danger >= 1 else 0)
            mx.add("music", sg.at(b + k / div), stacc([m], 0.4 * sp), 0.85, pan=(-0.35, 0.35)[k % 2], verb=0.25)
        if b % 2 == 0: mx.kick(sg.at(b), taiko(46), 1.0)
        if lv >= 2 and b % 2 == 1: mx.add("drums", sg.at(b), taiko(70, 0.8), 1.0, pan=0.2, verb=0.3)
        if lv >= 3 and b % 4 == 3:
            for k in range(3): mx.add("drums", sg.at(b + 0.25 + k * 0.25), taiko(80 + 8 * k, 0.6), 1.0, pan=-0.2)
        if lv >= 1 and b % 2 == 1: mx.add("drums", sg.at(b), snare(), 0.5, verb=0.5)
        if lv >= 4 and danger >= 1: mx.add("drums", sg.at(b + 0.5), taiko(60, 0.5), 1.0)
        if lv >= 2 and b % 4 == 0:
            low = 12 if danger >= 1 else 0
            mx.add("lead", sg.at(b), brass([tri[0] - low, tri[2] - low], 0.8 * sp, cut=1500), 0.85, verb=0.4)
            if danger >= 1.5: mx.add("lead", sg.at(b + 1.5), brass([tri[0] + 6 - 12], 0.4 * sp, cut=1500), 0.6, verb=0.4)
        if lv >= 3 and b % 8 == 0:
            answer = (b // 8) % 2
            for (p, d, du) in hook:
                if answer and p >= 4: d += 2
                m = deg(sg.root, d) + 12
                mx.add("lead", sg.at(b + p), brass([m, m - 12] if lv >= 4 else [m], du * sp * 0.95, cut=2400 + 300 * danger), 1.0, verb=0.5)
                if lv >= 4: mx.add("music", sg.at(b + p), choir([m], du * sp, "a"), 0.9, verb=0.6)
    def end_chord(b):
        r, tri = sg.chord(0)
        mx.kick(sg.at(b), taiko(40), 1.2)
        mx.add("music", sg.at(b), strings([m + 12 for m in tri] + [tri[0] + 24], 3.2, cut=2200), 1.2, verb=0.8)
        mx.add("music", sg.at(b), choir([m + 12 for m in tri], 3.2, "a"), 1.2, verb=0.8)
    sg.outro(end_chord)

STYLES = {"dark": song_dark, "rock": song_rock, "epic": song_epic, "orchestral": song_orchestral}

def render(path, spec, phases, end_beat, tempo=()):
    sg = Song(spec, phases, end_beat, tempo)
    STYLES[spec["music"].get("style", "dark")](sg)
    out = np.tanh(sg.mix.render(sg.spb) * 0.9)
    out /= max(1e-6, np.abs(out).max()) / 0.95
    pcm = (out * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, "t.wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    return len(out) / SR
