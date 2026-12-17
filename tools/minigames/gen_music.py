#!/usr/bin/env python3
"""Original backing tracks for the rhythm minigame (deterministic, numpy only).
Each track follows the chart grid: beat 0 starts after LEAD_IN seconds and every
phase of the chart adds a layer (kick+bass, snare+pad, hats+arpeggio, lead,
finale with 16th hats). Riser on the silent beats before a phase, crash on its
first beat. Written as Ogg Vorbis through ffmpeg."""
import math, os, random, subprocess, tempfile, wave
import numpy as np

SR = 44100
LEAD_IN = 2.0

def midi_hz(m): return 440.0 * 2 ** ((m - 69) / 12.0)

def env_ad(n, attack, decay):
    t = np.arange(n) / SR
    e = np.exp(-t / max(decay, 1e-4))
    a = int(attack * SR)
    if a > 0: e[:a] *= np.linspace(0, 1, a)
    return e

def additive(freq, n, harmonics, rolloff=1.0, odd=False, detune=0.0, phase=0.0):
    t = np.arange(n) / SR
    out = np.zeros(n)
    for h in range(1, harmonics + 1):
        if odd and h % 2 == 0: continue
        f = freq * h * (1 + detune)
        if f > SR / 2.2: break
        out += np.sin(2 * np.pi * f * t + phase * h) / (h ** rolloff)
    return out

class Mix:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.dry = np.zeros((self.n, 2))
        self.wet = np.zeros((self.n, 2))
    def add(self, at, sig, gain=1.0, pan=0.0, send=0.0):
        s = int(at * SR)
        if s >= self.n or s + len(sig) <= 0: return
        sig = sig[: self.n - s] * gain
        l, r = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
        self.dry[s:s + len(sig), 0] += sig * l
        self.dry[s:s + len(sig), 1] += sig * r
        if send:
            self.wet[s:s + len(sig), 0] += sig * l * send
            self.wet[s:s + len(sig), 1] += sig * r * send

def reverb(wet, seconds=1.6, seed=7):
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    out = np.zeros_like(wet)
    for ch in range(2):
        ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 4.5)
        ir[: int(0.012 * SR)] = 0
        size = 1 << int(math.ceil(math.log2(len(wet) + n)))
        out[:, ch] = np.fft.irfft(np.fft.rfft(wet[:, ch], size) * np.fft.rfft(ir, size), size)[: len(wet)]
    return out * 0.02

# ---------- instruments ----------
_noise = np.random.default_rng(11).standard_normal(SR * 3)

def kick():
    n = int(0.32 * SR); t = np.arange(n) / SR
    f = 46 + 110 * np.exp(-t * 32)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(n, 0.001, 0.12) * 1.1

def snare():
    n = int(0.22 * SR); t = np.arange(n) / SR
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 30)
    hiss = np.diff(_noise[: n + 1]) * 0.5 * np.exp(-t * 16)
    return (body * 0.6 + hiss * 0.7)

def hat(open_=False):
    n = int((0.16 if open_ else 0.045) * SR)
    s = np.diff(_noise[SR: SR + n + 1], 2, append=[0, 0])[:n] * 0.25
    return s * env_ad(n, 0.0005, 0.05 if open_ else 0.012)

def clap():
    n = int(0.25 * SR); t = np.arange(n) / SR
    s = np.diff(_noise[2000: 2000 + n + 1]) * 0.5
    e = np.exp(-t * 22) + 0.6 * np.exp(-np.maximum(t - 0.012, 0) * 40) * (t > 0.012)
    return s * e * 0.8

def crash():
    n = int(1.8 * SR)
    s = np.diff(_noise[: n + 2], 2)[:n] * 0.18
    return s * env_ad(n, 0.002, 0.6)

def riser(seconds):
    n = int(seconds * SR); t = np.arange(n) / SR
    sweep = np.sin(2 * np.pi * np.cumsum(200 + 1800 * (t / seconds) ** 2) / SR)
    noise = np.diff(_noise[: n + 1]) * 0.3
    return (sweep * 0.15 + noise) * (t / seconds) ** 2 * 0.5

def bass(m, seconds):
    n = int(seconds * SR)
    s = additive(midi_hz(m), n, 9, rolloff=1.3) + 0.6 * np.sin(2 * np.pi * midi_hz(m - 12) * np.arange(n) / SR)
    return s * env_ad(n, 0.004, seconds * 0.7) * 0.45

def pad(ms, seconds):
    n = int(seconds * SR)
    s = np.zeros(n)
    for m in ms:
        for d in (-0.004, 0.004):
            s += additive(midi_hz(m), n, 7, rolloff=1.4, detune=d)
    e = np.minimum(1, np.arange(n) / (0.35 * SR)) * np.minimum(1, (n - np.arange(n)) / (0.3 * SR))
    return s * e * 0.07

def pluck(m, seconds):
    n = int(seconds * SR)
    return additive(midi_hz(m), n, 7, rolloff=1.1, odd=True) * env_ad(n, 0.002, 0.09) * 0.22

def lead(m, seconds):
    n = int(seconds * SR); t = np.arange(n) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(1, t / 0.2)
    ph = 2 * np.pi * np.cumsum(midi_hz(m) * vib) / SR
    s = np.zeros(n)
    for h in range(1, 10):
        s += np.sin(ph * h) / h * (1 if h % 2 else 0.35)
    e = np.minimum(1, t / 0.01) * np.exp(-t / max(seconds, 0.2)) * np.minimum(1, (n - np.arange(n)) / (0.03 * SR))
    return s * e * 0.2

# ---------- arrangement ----------
QUAL = {"m": [0, 3, 7], "M": [0, 4, 7]}

def render(path, spec, phases, end_beat):
    """phases: list of {"b": beat}, end_beat: last beat of the chart."""
    rng = random.Random(spec["seed"] * 7)
    bpm = spec["bpm"]; spb = 60.0 / bpm
    root = spec["music"]["root"]
    prog = spec["music"]["prog"]
    scale = [0, 2, 3, 5, 7, 8, 10] if prog[0][1] == "m" else [0, 2, 4, 5, 7, 9, 11]
    total_beats = int(end_beat) + 4
    mix = Mix(LEAD_IN + total_beats * spb + 2.5)
    starts = [p["b"] for p in phases]
    last_phase = len(phases) - 1
    def level(b):
        k = 0
        for i, s in enumerate(starts):
            if b >= s: k = i
        return 4 if k == last_phase and k >= 3 else min(k, 3)
    def gap(b):
        return any(s <= b < s + 4 for s in starts)
    # an original 2-bar motif for the lead, built from chord tones and scale steps
    motif = []
    pos = 0.0
    degree = 4
    while pos < 8:
        dur = rng.choice([0.5, 0.5, 1.0, 1.0, 1.5])
        degree = max(0, min(9, degree + rng.choice([-2, -1, 1, 1, 2, 0])))
        if rng.random() > 0.15: motif.append((pos, degree, min(dur, 8 - pos)))
        pos += dur
    K, S, H, HO, C = kick(), snare(), hat(), hat(True), clap()
    for b in range(0, total_beats):
        at = LEAD_IN + b * spb
        if at < 0: continue
        lvl = level(b) if b >= 0 else 0
        bar = (b // 4) % len(prog)
        chord_root = root + prog[bar][0]
        chord = [chord_root + 12 + x for x in QUAL[prog[bar][1]]]
        if b < starts[0] + 4 and b < 4:
            # count-in before the first notes: sticks only
            mix.add(at, H * 3, 0.5)
            continue
        if gap(b) and b >= 4:
            # silent beats before a phase: half-time groove and a riser
            k = b - max(s for s in starts if s <= b)
            mix.add(at, K, 0.8 if k % 2 == 0 else 0.0)
            mix.add(at + spb * 0.5, H, 0.4)
            if k == 0: mix.add(at, riser(4 * spb), 0.8)
            if b % 4 == 0: mix.add(at, pad(chord, 4 * spb), 0.8, send=0.6)
            mix.add(at, bass(chord_root - 12, spb * 0.9), 0.7)
            continue
        if any(s + 4 == b for s in starts) and b > 4: mix.add(at, crash(), 0.6, pan=0.3, send=0.3)
        mix.add(at, K, 0.95)
        # bass: 8ths, octave jumps
        for h in range(2):
            m = chord_root - 12 + (12 if (h == 1 and lvl >= 2) else 0)
            mix.add(at + h * spb * 0.5, bass(m, spb * 0.45), 0.9 if h == 0 else 0.7)
        if lvl == 0: mix.add(at + spb * 0.5, H, 0.3, pan=0.3)
        if lvl >= 1:
            if b % 2 == 1: mix.add(at, S, 0.45, send=0.2); mix.add(at, C, 0.25, send=0.2)
            if b % 4 == 0: mix.add(at, pad(chord, 4 * spb), 1.0, send=0.7)
        if lvl >= 2:
            mix.add(at + spb * 0.5, H, 0.5, pan=0.4)
            arp = chord + [chord[0] + 12]
            for q in range(4):
                mix.add(at + q * spb * 0.25, pluck(arp[(b * 4 + q) % 4] + 12, spb * 0.3), 0.8, pan=-0.5 if q % 2 else 0.5, send=0.4)
        if lvl >= 3 and b % 8 == 0:
            for (p, d, dur) in motif:
                m = root + 12 + 12 * (d // 7) + scale[d % 7] + (12 if lvl >= 4 else 0)
                mix.add(at + p * spb, lead(m, dur * spb * 0.95), 0.9, pan=0.1, send=0.5)
        if lvl >= 4:
            for q in (1, 3): mix.add(at + q * spb * 0.25, H, 0.35, pan=-0.4)
            if b % 4 == 3: mix.add(at + spb * 0.5, HO, 0.4, pan=0.4)
    out = mix.dry + reverb(mix.wet)
    out = np.tanh(out * 1.2)
    out /= max(1e-6, np.abs(out).max()) / 0.92
    pcm = (out * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, "t.wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    return len(out) / SR
