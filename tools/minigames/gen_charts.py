#!/usr/bin/env python3
"""Generates the rhythm charts in story/minigames/charts/ and their original
backing tracks in story/minigames/music/ (deterministic).
Each chart is a list of phases; every phase introduces one mechanic and the
speed rises phase after phase. Notes are in beats; the game converts to seconds.
Note fields: b, side (L/R), type, len (beats, holds), min (lowest level that
plays the note: 0 Facile, 1 Normale, 2 Egoist, 3 World Class), late (marked lane: the note
appears late), chain (id: all notes of the chain must be hit), jump (the note
starts in the other lane and moves to its side at the last moment). Types also
include foul (do not touch), drib (dribbling: hold and slide the thumb along
"path", lateral offsets -1..1 spread over len) and charge (charged shot: hold,
release exactly at b + len). Phase fields: b, name, intro, scroll. Chart
"inverts" and "boss": beat ranges; "tempo": BPM changes [{b, bpm}];
"challenge": the third-star condition. Every phase adds one mechanic; the final phase mixes
all of them, block by block and then together.
Run: python3 tools/minigames/gen_charts.py [--no-music]"""
import json, os, random, sys
sys.path.insert(0, os.path.dirname(__file__))

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "story", "minigames", "charts")
MUSIC = os.path.join(ROOT, "story", "minigames", "music")
GAP = 4  # silent beats at the start of each phase, for the banner

def n(b, side, kind="tap", length=None, low=0):
    d = {"b": round(b, 3), "side": side, "type": kind}
    if length: d["len"] = length
    if low: d["min"] = low
    return d

def other(s): return "R" if s == "L" else "L"

def taps(rng, start, beats, step, notes, swap=0.5):
    side = "L"
    b = start
    while b < start + beats - 0.01:
        notes.append(n(b, side))
        if rng.random() < swap: side = other(side)
        b += step

# ---------- pattern makers (each fills [s, s+beats) ) ----------
def p_taps(step, swap):
    return lambda rng, s, beats, out: taps(rng, s, beats, step, out, swap)

def p_holds(rng, s, beats, out):
    b = s
    while b < s + beats - 3.9:
        out.append(n(b, "R")); out.append(n(b + 1, "R"))
        out.append(n(b + 2, "L", "hold", rng.choice([1.5, 2.0])))
        out.append(n(b + 2.5, "R", low=1)); out.append(n(b + 3.5, "R"))
        b += 4

def p_fakes(rng, s, beats, out, step=1.0):
    b, side, run = s, "L", 0
    while b < s + beats - 0.01:
        if run >= 2:
            out.append(n(b, side, "fake")); run = 0; side = other(side)
        else:
            out.append(n(b, side)); run += 1
            if rng.random() < 0.3: side = other(side); run = 0
        b += step

def p_double(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        if int(b - s) % 4 == 0:
            out.append(n(b, "L", "double")); out.append(n(b, "R", "double"))
        else:
            side = rng.choice("LR")
            out.append(n(b, side))
            if rng.random() < 0.5: out.append(n(b + 0.5, other(side), low=1))
        b += 1

def p_swipe(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        k = int(b - s) % 4
        if k == 3: out.append(n(b, rng.choice("LR"), "swipe"))
        elif k == 1 and rng.random() < 0.5: out.append(n(b, rng.choice("LR"), "foul"))
        else:
            out.append(n(b, rng.choice("LR")))
            out.append(n(b + 0.5, rng.choice("LR"), low=1))
        b += 1

def p_burst(rng, s, beats, out):
    # alternating 8ths: L R L R ... then a breath
    b = s
    while b < s + beats - 3.9:
        side = rng.choice("LR")
        for k in range(6):
            out.append(n(b + k * 0.5, side, low=0 if k % 2 == 0 else 1)); side = other(side)
        out.append(n(b + 3.5, side, "fake" if rng.random() < 0.5 else "tap"))
        b += 4

def p_triplet(rng, s, beats, out):
    b = s
    while b < s + beats - 3.9:
        side = rng.choice("LR")
        out.append(n(b, side))
        for k, off in enumerate((1.0, 1.333, 1.667)):
            out.append(n(b + off, side if k % 2 == 0 else other(side), low=1))
        out.append(n(b + 2.5, other(side))); out.append(n(b + 3, side, "fake"))
        b += 4

_chain_ids = [0]

def p_chain(rng, s, beats, out):
    """A chain of 4-6 alternating notes every 4 beats: all or nothing."""
    b = s
    while b < s + beats - 3.9:
        cid = _chain_ids[0]; _chain_ids[0] += 1
        side = rng.choice("LR")
        for k in range(rng.choice([4, 5, 6])):
            x = n(b + k * 0.5, side); x["chain"] = cid
            out.append(x); side = other(side)
        b += 4

def p_fouls(rng, s, beats, out):
    """Hard tackles: red FOUL notes among taps, never on the beat after a foul."""
    b, side = s, "L"
    while b < s + beats - 0.01:
        k = int(b - s) % 4
        if k == 2: out.append(n(b, rng.choice("LR"), "foul"))
        else:
            out.append(n(b, side))
            if k == 3: out.append(n(b + 0.5, other(side), low=1))
            if rng.random() < 0.5: side = other(side)
        b += 1

def p_wall(rng, s, beats, out):
    """Blocked lane: every second note starts in the wrong lane and jumps."""
    b, side = s, "L"
    while b < s + beats - 0.01:
        x = n(b, side)
        if int(b - s) % 2 == 1: x["jump"] = True
        out.append(x)
        side = rng.choice("LR")
        b += 1

def drib_path(rng, length, per, moves):
    """Lateral offsets for a dribbling note: `per` points per beat, at least
    one change, never a jump from one edge to the other."""
    count = int(round(length * per)) + 1
    path, cur = [0], 0
    for k in range(1, count):
        if rng.random() < moves:
            cur = rng.choice([v for v in (-1, 0, 1) if v != cur and abs(v - cur) == 1] or [0])
        path.append(cur)
    if len(set(path)) == 1: path[-1] = rng.choice([-1, 1])
    return path

def p_dribble(length=3.0, per=1, moves=0.7, busy=1):
    """Dribbling: one thumb follows a snaking trail while the other keeps the
    beat. busy 0 = quarters, 1 = adds offbeats (Normale), 2 = denser (Egoist)."""
    def make(rng, s, beats, out):
        b = s
        while b < s + beats - 3.9:
            side = rng.choice("LR")
            x = n(b, side, "drib", length); x["path"] = drib_path(rng, length, per, moves)
            out.append(x)
            o = other(side)
            for k in range(1, int(length) + 1):
                out.append(n(b + k, o, low=0 if k % 2 == 0 or busy >= 1 else 1))
            if busy >= 1:
                for k in range(1, int(length)): out.append(n(b + k + 0.5, o, low=1 if busy == 1 else 0))
            if busy >= 2: out.append(n(b + 0.5, o, low=2))
            if b + length + 0.5 < b + 4: out.append(n(b + 3.5, side, low=1))
            b += 4
    return make

def p_charge(lens=(2.0, 3.0), offbeat=False, busy=1):
    """Charged shot: hold, let go on the marked beat. The other thumb plays
    through the charge. offbeat: some releases fall on the half beat."""
    def make(rng, s, beats, out):
        b = s
        while b < s + beats - 3.9:
            side = rng.choice("LR")
            length = rng.choice(lens)
            if offbeat and rng.random() < 0.5: length -= 0.5
            out.append(n(b, side, "charge", length))
            o = other(side)
            k = 1.0
            while k < length + 0.01:
                out.append(n(b + k, o, low=0 if busy >= 1 or k == 1 else 1))
                if busy >= 2 and k + 0.5 < length: out.append(n(b + k + 0.5, o, low=1))
                k += 1.0
            if length <= 2.5: out.append(n(b + 3.5, side, low=1))
            b += 4
    return make

def p_mix(makers):
    """One 4-beat block per maker, without the closing shot."""
    def make(rng, s, beats, out):
        b = s
        for i in range(int(beats // 4)):
            makers[i % len(makers)](rng, b, 4, out)
            b += 4
    return make

def p_call(rng, s, beats, out):
    """Call and response: the rival plays a phrase (ghost "call" notes, not
    judged), you answer the same phrase two beats later."""
    b = s
    while b < s + beats - 3.9:
        phrase = rng.choice([[0, 0.5, 1], [0, 1, 1.5], [0, 0.5, 1.5], [0, 0.5, 1, 1.5]])
        side = rng.choice("LR"); sides = []
        for k in phrase:
            sides.append(side)
            if rng.random() < 0.6: side = other(side)
        for k, off in enumerate(phrase):
            out.append(n(b + off, sides[k], "call"))
            out.append(n(b + 2 + off, sides[k]))
        b += 4

def p_tutorial(rng, s, beats, out):
    b, side = s, "L"
    while b < s + beats - 0.01:
        out.append(n(b, side)); side = other(side)
        b += 2

def p_left_finish(rng, s, beats, out):
    """Chapter 00: build-up and the left-foot shot as the very last note."""
    b = s
    while b < s + beats - 4.01:
        out.append(n(b, "R")); out.append(n(b + 1, "L")); out.append(n(b + 2, "R")); out.append(n(b + 2.5, "R", low=1))
        b += 4
    out.append(n(s + beats - 4, "L", "charge", 2.0))

def p_finale(makers, inverted=()):
    """One 4-beat block per maker; blocks listed in `inverted` swap SX/DX."""
    def make(rng, s, beats, out, inverts=None):
        b = s
        for i in range(int((beats - 4) // 4)):
            makers[i % len(makers)](rng, b, 4, out)
            if i % len(makers) in inverted and inverts is not None: inverts.append([b - 0.25, b + 3.75])
            b += 4
        out.append(n(s + beats - 2, "L", "shot")); out.append(n(s + beats - 2, "R", "shot"))
    make.takes_inverts = True
    return make

# "all together" blocks: several mechanics inside the same four beats
def p_all01(rng, s, beats, out):
    side = rng.choice("LR")
    out.append(n(s, "L", "double")); out.append(n(s, "R", "double"))
    out.append(n(s + 1, side)); out.append(n(s + 1.5, other(side), low=1))
    out.append(n(s + 2, side, "fake")); out.append(n(s + 2.5, other(side)))
    out.append(n(s + 3, side)); out.append(n(s + 3.5, other(side), low=1))

def p_all03(rng, s, beats, out):
    out.append(n(s, "L", "hold", 2.0))
    out.append(n(s + 0.5, "R")); out.append(n(s + 1.5, "R", "fake"))
    out.append(n(s + 2.5, "R", "swipe"))
    out.append(n(s + 3.5, "L", "double")); out.append(n(s + 3.5, "R", "double"))

def p_all05(rng, s, beats, out):
    out.append(n(s, "L", "charge", 2.0)); out.append(n(s + 1, "R"))
    out.append(n(s + 1.5, "R", low=1)); out.append(n(s + 2.5, "R", "swipe"))
    out.append(n(s + 3.5, "L", "double")); out.append(n(s + 3.5, "R", "double"))

def p_breath(rng, s, beats, out):
    b = s
    while b < s + beats - 3.9:
        out.append(n(b, "L", "hold", 2.0)); out.append(n(b + 2.5, "R", "hold", 1.0))
        out.append(n(b + 1, "R", low=1))
        b += 4

def p_heart(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        out.append(n(b, "L")); out.append(n(b + 0.5, "R"))
        b += 2

# ---------- groove: phrase-based patterns, never the same bar twice ----------
# Rhythm cells over half a bar (2 beats). Each chapter has its own vocabulary.
CELLS = {
 "q": [0, 1], "e": [0, 0.5, 1, 1.5], "syn": [0, 0.75, 1.5], "off": [0.5, 1.5],
 "dot": [0, 0.75], "push": [0, 1, 1.5], "pick": [0.5, 1, 1.5], "one": [0],
 "gal": [0, 0.25, 0.5, 1], "trip": [0, 0.333, 0.667, 1], "rest": [], "snap": [0, 0.5],
 "late": [1, 1.75], "roll": [0, 0.25, 0.5, 0.75, 1],
}

def p_groove(vocab, fake=0.0, foul=0.0, jump=0.0, hold=0.0, double=0.0, swipe=0.0, chain=0.0, contour="mix", call=0.0):
    """8-beat phrases: motif A, answer B, varied A', cadence C. Sides follow a
    contour (alternate, runs, jacks) and specials decorate single notes."""
    cells, weights = zip(*vocab)
    def make(rng, s, beats, out):
        b = s
        side = rng.choice("LR")
        while b < s + beats - 3.9:
            A = rng.choices(cells, weights)[0]; B = rng.choices(cells, weights)[0]
            C = rng.choices(cells, weights)[0]
            vary = rng.random() < 0.5
            plan = [A, B, A, C] if b < s + beats - 7.9 else [A, C]
            mode = contour if contour != "mix" else rng.choice(["alt", "alt", "run", "jack", "mirror"])
            phrase = []
            for k, cell in enumerate(plan):
                offs = CELLS[cell]
                if k == 2 and vary and len(offs) > 1: offs = offs[:-1]  # A' drops its last note
                for j, o in enumerate(offs):
                    phrase.append(b + 2 * k + o)
            sides = []
            run = 0
            for j, t in enumerate(phrase):
                if mode == "alt": side = other(side)
                elif mode == "run":
                    run += 1
                    if run >= rng.choice([2, 3]): side = other(side); run = 0
                elif mode == "jack":
                    if j % 4 == 0: side = other(side)
                elif mode == "mirror":
                    side = "L" if (t - b) < len(plan) else "R"
                    if j % 2: side = other(side)
                sides.append(side)
            special = False
            chain_id = None
            if chain and rng.random() < chain and len(phrase) >= 4:
                chain_id = _chain_ids[0]; _chain_ids[0] += 1
                k0 = rng.randrange(0, max(1, len(phrase) - 4))
                chain_span = set(range(k0, k0 + rng.choice([4, 5, 6])))
            else: chain_span = set()
            cell_start = {b + 2 * k + CELLS[c][0] for k, c in enumerate(plan) if CELLS[c]}
            cell_end = {b + 2 * k + CELLS[c][-1] for k, c in enumerate(plan) if CELLS[c]}
            for j, t in enumerate(phrase):
                sd = sides[j]
                nxt = phrase[j + 1] if j + 1 < len(phrase) else b + 2 * len(plan)
                x = n(t, sd)
                if j in chain_span:
                    x["chain"] = chain_id
                elif double and t in cell_start and rng.random() < (double if j == 0 else double * 0.35):
                    out.append(n(t, "L", "double")); out.append(n(t, "R", "double")); continue
                elif swipe and t in cell_end and nxt - t >= 0.75 and rng.random() < (swipe if j == len(phrase) - 1 else swipe * 0.3):
                    x["type"] = "swipe"
                elif not special and j > 0 and rng.random() < fake:
                    x["type"] = "fake"; special = True
                elif not special and j > 0 and rng.random() < foul:
                    x["type"] = "foul"; special = True
                elif hold and nxt - t >= 1.0 and rng.random() < hold:
                    x["type"] = "hold"; x["len"] = min(2.0, nxt - t - 0.5)
                elif jump and rng.random() < jump:
                    x["jump"] = True
                else: special = False
                # Facile skips the off-grid notes (16ths and syncopations)
                if x["type"] == "tap" and "chain" not in x and abs((t - b) * 2 - round((t - b) * 2)) > 0.01:
                    x["min"] = 1
                out.append(x)
            b += 2 * len(plan)
    return make

def p_mirror_call(rng, s, beats, out):
    """Bachira's trick: the answer comes back mirrored (SX <-> DX)."""
    b = s
    while b < s + beats - 3.9:
        phrase = rng.choice([[0, 0.5, 1], [0, 0.75, 1.5], [0, 0.5, 1, 1.5], [0, 1, 1.5]])
        side = rng.choice("LR")
        for k, off in enumerate(phrase):
            out.append(n(b + off, side, "call"))
            out.append(n(b + 2 + off, other(side)))
            if rng.random() < 0.6: side = other(side)
        b += 4

def p_long_call(rng, s, beats, out):
    """A whole bar of call (4 beats), then the answer: memory, not reflex."""
    b = s
    while b < s + beats - 7.9:
        offs = sorted(rng.sample([0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5], rng.choice([4, 5])))
        side = rng.choice("LR"); sides = []
        for o in offs:
            sides.append(side)
            if rng.random() < 0.55: side = other(side)
        for k, o in enumerate(offs):
            out.append(n(b + o, sides[k], "call"))
            out.append(n(b + 4 + o, sides[k]))
        b += 8

# ---------- post passes ----------
def egoist_extras(rng, notes, phases, low=2, prob=0.4):
    """Extra notes (Egoist, then World Class) on the free thumb, half a beat after a tap."""
    extra = []
    at = {(x["b"], x["side"]) for x in notes}
    for x in notes:
        if x["type"] != "tap" or x["b"] % 1 or len(phases) < 2 or x["b"] < phases[1]["b"]: continue
        b = x["b"] + 0.5; side = other(x["side"])
        near = any(y["type"] != "call" and abs(y["b"] - b) < 0.49 or (y["type"] in ("hold", "drib", "charge") and y["b"] <= b <= y["b"] + y.get("len", 0) + 0.5) for y in notes if y["side"] == side or y["type"] in ("double", "shot"))
        if near or rng.random() > prob: continue
        extra.append(n(b, side, low=low))
    return notes + extra

def clean(notes):
    calls = [x for x in notes if x["type"] == "call"]
    notes = [x for x in notes if x["type"] != "call"]
    notes.sort(key=lambda x: (x["b"], x["side"]))
    out, busy = list(calls), {"L": -1.0, "R": -1.0}
    for x in notes:
        if x["b"] < busy[x["side"]] + 0.32: continue
        out.append(x)
        busy[x["side"]] = x["b"] + x.get("len", 0)
    return out

def build(spec):
    rng = random.Random(spec["seed"])
    notes, phases, inverts, bosses, tempo = [], [], [], [], []
    b = 0.0
    for ph in spec["phases"]:
        entry = {"b": b, "name": ph["name"], "intro": ph["intro"], "scroll": ph["scroll"]}
        phases.append(entry)
        if ph.get("bpm"): tempo.append({"b": b, "bpm": ph["bpm"]})
        if ph.get("ramp"):
            lo, hi, step = ph["ramp"]
            k, count = 0, int(ph["beats"] // step)
            for k in range(count):
                tempo.append({"b": b + GAP + k * step, "bpm": round(lo + (hi - lo) * k / max(1, count - 1))})
        for off, bpm in ph.get("tempo_steps", []):
            tempo.append({"b": b + GAP + off, "bpm": bpm})
        start = b + GAP
        if ph.get("boss"): bosses.append([start, start + ph["beats"]])
        chunk = []
        if getattr(ph["make"], "takes_inverts", False): ph["make"](rng, start, ph["beats"], chunk, inverts)
        else: ph["make"](rng, start, ph["beats"], chunk)
        if ph.get("invert"): inverts.append([start - 2, start + ph["beats"]])
        if ph.get("mark"):
            # the rival marks one lane at a time, switching every 8 beats
            for x in chunk:
                lane = "L" if int((x["b"] - start) // 8) % 2 == 0 else "R"
                if (x["side"] == lane or ph["mark"] == "both") and x["type"] in ("tap", "fake"): x["late"] = True
        notes += chunk
        b = start + ph["beats"]
    notes = clean(notes)
    notes = clean(egoist_extras(rng, notes, phases, prob=0.5))
    notes = clean(egoist_extras(rng, notes, phases, low=3, prob=0.85))
    # no Egoist extra right at the edge of an inversion
    notes = [x for x in notes if not (x.get("min", 0) >= 2 and any(abs(x["b"] - r[0]) < 1 or abs(x["b"] - r[1]) < 1 for r in inverts))]
    # merge adjacent boss ranges
    merged = []
    for r in bosses:
        if merged and abs(merged[-1][1] - r[0]) <= GAP: merged[-1][1] = r[1]
        else: merged.append(r)
    return notes, phases, b, inverts, merged, tempo

G = p_groove
V_BASIC = [("q", 3), ("dot", 2), ("push", 2), ("one", 1), ("e", 1)]
V_DRIVE = [("e", 3), ("syn", 2), ("push", 2), ("gal", 1), ("rest", 1)]
V_SYNC = [("syn", 3), ("off", 2), ("dot", 2), ("late", 2), ("pick", 2), ("rest", 1)]
V_FAST = [("e", 3), ("gal", 2), ("roll", 1), ("trip", 1), ("syn", 1)]
V_TRIP = [("trip", 3), ("e", 2), ("dot", 1), ("gal", 1)]

def orch(danger, root, prog):
    return {"style": "orchestral", "danger": danger, "root": root, "prog": prog}

CHARTS = [
 {"id": "ch01_varchi", "seed": 101, "chapter": 1, "title": "Cap. 01 · Tre varchi", "place": "gabbia",
  "rival": "rin", "rival_pose": "cold", "bpm": 104, "duel_label": "Varco superato",
  "subtitle": "Rin legge le tue abitudini. Supera i varchi a tempo.",
  "win_text": "Tre varchi superati", "lose_text": "Rin ti ha letto. Riprova",
  "challenge": {"type": "no_miss"},
  "music": orch(0.6, 45, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Gabbia", "intro": "Rin ti studia. Tocca SX o DX a tempo: ogni frase ha un ritmo diverso.", "scroll": 1.6, "beats": 24, "make": G(V_BASIC, contour="alt")},
   {"name": "Dribbling", "intro": "Scia viola: tieni premuto e segui la serpentina col pollice. L'altro pollice tiene il ritmo.", "scroll": 1.45, "beats": 28, "make": p_dribble(busy=0, moves=0.6)},
   {"name": "Marcatura", "intro": "Rin copre una corsia: le note lì compaiono all'ultimo.", "scroll": 1.38, "beats": 28, "make": G(V_DRIVE), "mark": True},
   {"name": "Catene", "intro": "Note legate in oro: prendile tutte. Rin ti ruba la combo a ogni errore.", "scroll": 1.32, "beats": 28, "make": G(V_FAST, chain=0.9), "boss": True},
   {"name": "Doppio passo", "intro": "Anello bianco: due pollici insieme. Rin è ancora addosso.", "scroll": 1.26, "beats": 24, "make": G(V_DRIVE, double=0.7), "boss": True},
   {"name": "Tiro", "intro": "Tutto insieme, più veloce. Chiudi con il tiro.", "scroll": 1.16, "beats": 44, "bpm": 114, "make": p_finale([p_dribble(), G(V_FAST, chain=1.0), G(V_DRIVE, double=0.8), p_dribble(per=2, moves=0.5), G(V_FAST, chain=1.0, double=0.5)]), "mark": True}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 116, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore e cambia ritmo. Ogni fase aggiunge una mossa.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "challenge": {"type": "combo", "value": 100},
  "music": orch(0.9, 40, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Conduzione", "intro": "Porti palla: note lunghe = tieni premuto fino alla fine.", "scroll": 1.5, "beats": 24, "make": G(V_BASIC, hold=0.45, contour="run")},
   {"name": "Dribbling", "intro": "Cambio di lato: segui la scia viola col pollice, l'altro batte il ritmo.", "scroll": 1.38, "beats": 24, "make": p_dribble(per=2, moves=0.5)},
   {"name": "Falli", "intro": "Barou entra duro: non toccare i FALLI rossi (+2 Pressione).", "scroll": 1.32, "beats": 28, "make": G(V_DRIVE, foul=0.22, contour="run")},
   {"name": "Doppio passo", "intro": "Anello bianco: due pollici insieme.", "scroll": 1.28, "beats": 24, "make": G(V_DRIVE, double=0.6)},
   {"name": "Scivolata", "intro": "Rombo viola: swipe verso l'alto per saltare l'entrata.", "scroll": 1.22, "beats": 24, "make": G(V_DRIVE, swipe=0.75)},
   {"name": "Muro", "intro": "Il difensore chiude una corsia: la nota salta dall'altra parte all'ultimo.", "scroll": 1.18, "beats": 24, "make": G(V_BASIC, jump=0.45)},
   {"name": "Cambi di ritmo", "intro": "Rallenta, poi strappa: il tempo cambia ogni 8 battute.", "scroll": 1.16, "beats": 32, "tempo_steps": [[0, 104], [8, 122], [16, 108], [24, 124]], "make": G(V_DRIVE, hold=0.2, swipe=0.3)},
   {"name": "Tiro", "intro": "Tutto insieme e più veloce. Chiudi con il tiro.", "scroll": 1.08, "beats": 44, "bpm": 128, "make": p_finale([G(V_BASIC, hold=0.5), p_dribble(per=2, moves=0.6, busy=2), G(V_DRIVE, foul=0.3), G(V_DRIVE, double=0.8), p_swipe, G(V_BASIC, jump=0.6), G(V_FAST, foul=0.15)])}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel",
  "rival": "isagi", "rival_pose": "focused", "bpm": 88, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito e respira.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "challenge": {"type": "perfect", "value": 0.9},
  "music": orch(1.3, 38, [[0, "m"], [10, "M"], [5, "m"], [7, "M"]]),
  "phases": [
   {"name": "Battito", "intro": "Segui il battito: SX poi DX.", "scroll": 1.75, "beats": 20, "make": p_heart},
   {"name": "Respiro", "intro": "Il battito rallenta. Note lunghe: inspira tenendo premuto, lascia alla fine.", "scroll": 1.65, "beats": 24, "bpm": 78, "make": p_breath},
   {"name": "Sangue freddo", "intro": "Il cuore riparte. Tiro caricato: tieni premuto e lascia esattamente sul cerchio d'oro.", "scroll": 1.5, "beats": 24, "bpm": 88, "make": p_charge(busy=0)},
   {"name": "Inversione", "intro": "Il rumore ti confonde: SX e DX si scambiano. Corsia sinistra = pollice destro.", "scroll": 1.45, "beats": 28, "make": G(V_BASIC, contour="alt"), "invert": True},
   {"name": "Cuore a mille", "intro": "Il battito sale a ogni frase: tieni il tempo mentre accelera.", "scroll": 1.36, "beats": 40, "ramp": [92, 114, 8], "make": G(V_DRIVE, hold=0.15, double=0.3)},
   {"name": "In campo", "intro": "Tutto insieme: battito, respiro, tiro caricato, inversione.", "scroll": 1.26, "beats": 40, "bpm": 116, "make": p_finale([p_heart, p_breath, p_charge(), G(V_DRIVE), G(V_DRIVE, double=0.8), p_all05, G(V_FAST), p_all05, G(V_DRIVE, swipe=0.8)], inverted=(3, 7))}]},
]

# ---- story tracks ----
STORY = [
 {"id": "ch00_replay", "seed": 1, "chapter": 0, "title": "Cap. 00 · Il replay", "place": "campetto",
  "rival": "isagi", "rival_pose": "focused", "bpm": 92, "duel_label": "Azione rivista",
  "subtitle": "Rivedi l'ultimo gol del sabato, a tempo.", "win_text": "Il gol è tuo", "lose_text": "Riguarda il replay",
  "challenge": {"type": "combo", "value": 30},
  "music": orch(0.0, 43, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Tocco", "intro": "Tocca la metà sinistra o destra quando la nota arriva nel cerchio.", "scroll": 2.0, "beats": 16, "make": p_tutorial},
   {"name": "Ritmo", "intro": "Ora segui il ritmo della frase. Combo e Flow salgono se non sbagli.", "scroll": 1.8, "beats": 24, "make": G([("q", 3), ("dot", 1), ("one", 1)], contour="alt")},
   {"name": "Sinistro", "intro": "Il gol del sabato: carica il sinistro tenendo premuto e lascia sul cerchio d'oro.", "scroll": 1.7, "beats": 24, "make": p_left_finish}]},
 {"id": "ch02_terzo_uomo", "seed": 202, "chapter": 2, "title": "Cap. 02 · Il terzo uomo", "place": "campo",
  "rival": "bachira", "rival_pose": "playful", "bpm": 110, "duel_label": "Uno-due riuscito",
  "subtitle": "Bachira dribbla, tu lo segui. Il terzo uomo arriva a tempo.", "win_text": "Il terzo uomo c'è", "lose_text": "Bachira ti aspetta ancora",
  "challenge": {"type": "combo", "value": 60},
  "music": orch(0.8, 42, [[0, "m"], [5, "m"], [8, "M"], [7, "M"]]),
  "phases": [
   {"name": "Uno-due", "intro": "Passaggi corti con Bachira: SX DX, ogni frase un ritmo diverso.", "scroll": 1.55, "beats": 28, "make": G(V_TRIP, contour="alt")},
   {"name": "Dribbling", "intro": "Il mostro di Bachira: tieni premuto e segui la serpentina viola. L'altro pollice batte il tempo.", "scroll": 1.5, "beats": 32, "make": p_dribble(moves=0.6)},
   {"name": "Tiro caricato", "intro": "Bachira ti serve: tieni premuto per caricare, lascia sul cerchio d'oro.", "scroll": 1.45, "beats": 28, "make": p_charge(lens=(2.0, 2.5, 3.0))},
   {"name": "Catene", "intro": "Passaggi di prima: prendi tutta la catena dorata.", "scroll": 1.38, "beats": 24, "make": G(V_TRIP, chain=0.9)},
   {"name": "Terzo uomo", "intro": "Tutto insieme: dribbling, tiri caricati, catene. Chiudi con il tiro.", "scroll": 1.26, "beats": 40, "bpm": 118, "make": p_finale([p_dribble(per=2, moves=0.6), G(V_TRIP, chain=1.0), p_charge(offbeat=True), G(V_DRIVE, double=0.8), p_dribble(busy=2), p_charge(busy=2), G(V_FAST, chain=1.0)])}]},
 {"id": "ch04_punto_cieco", "seed": 404, "chapter": 4, "title": "Cap. 04 · Punto cieco", "place": "campo",
  "rival": "isagi", "rival_pose": "thinking", "bpm": 112, "duel_label": "Smarcato",
  "subtitle": "Sparisci dal campo visivo del difensore. Le note compaiono quando si gira.", "win_text": "Sei nel punto cieco", "lose_text": "Ti hanno visto",
  "challenge": {"type": "perfect", "value": 0.85},
  "music": orch(1.1, 44, [[0, "m"], [3, "M"], [10, "M"], [8, "M"]]),
  "phases": [
   {"name": "Lettura", "intro": "Il difensore guarda la palla: tu muoviti in controtempo, sulle note fuori battuta.", "scroll": 1.5, "beats": 24, "make": G(V_SYNC)},
   {"name": "Punto cieco", "intro": "Le note compaiono solo a metà corsia, su tutte e due.", "scroll": 1.45, "beats": 28, "make": G(V_SYNC), "mark": "both"},
   {"name": "Tiro nascosto", "intro": "Nel punto cieco carichi il tiro: tieni premuto, lascia sul cerchio d'oro. Le altre note arrivano tardi.", "scroll": 1.4, "beats": 28, "make": p_charge(lens=(2.0, 2.5, 3.0), offbeat=True), "mark": True},
   {"name": "Muro", "intro": "Il difensore chiude: la nota cambia corsia all'ultimo.", "scroll": 1.32, "beats": 24, "make": G(V_SYNC, jump=0.5)},
   {"name": "Smarcamento", "intro": "Tutto insieme, più veloce: punto cieco, tiro caricato, muro. Chiudi con il tiro.", "scroll": 1.22, "beats": 40, "bpm": 122, "make": p_finale([G(V_SYNC), p_charge(offbeat=True, busy=2), G(V_SYNC, jump=0.6), G(V_FAST), G(V_SYNC, jump=0.5)]), "mark": "both"}]},
 {"id": "ch06_munchen", "seed": 611, "chapter": 6, "title": "Cap. 06 · Provino Bastard München", "place": "stadio",
  "rival": "noa", "rival_pose": "neutral", "bpm": 120, "duel_label": "Finalizzazione razionale",
  "subtitle": "Noa vuole precisione: controtempi e ogni colpo al momento giusto.", "win_text": "Provino superato", "lose_text": "Noa scuote la testa",
  "challenge": {"type": "perfect", "value": 0.9},
  "music": orch(1.4, 41, [[0, "m"], [8, "M"], [5, "m"], [7, "M"]]),
  "phases": [
   {"name": "Precisione", "intro": "Poche note, tutte in controtempo: conta, non indovinare.", "scroll": 1.42, "beats": 24, "make": G(V_SYNC)},
   {"name": "Tiro caricato", "intro": "Noa vuole il colpo perfetto: carica e lascia sul cerchio d'oro, anche a metà battuta.", "scroll": 1.36, "beats": 28, "make": p_charge(lens=(2.0, 2.5, 3.0), offbeat=True)},
   {"name": "Catene", "intro": "Combinazioni razionali: prendi tutta la catena.", "scroll": 1.3, "beats": 28, "make": G(V_DRIVE, chain=0.9)},
   {"name": "Finalizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.2, "beats": 40, "make": p_finale([p_charge(offbeat=True, busy=2), G(V_DRIVE, chain=1.0), G(V_SYNC, double=0.6), G(V_FAST, chain=1.0)])}]},
 {"id": "ch06_manshine", "seed": 612, "chapter": 6, "title": "Cap. 06 · Provino Manshine City", "place": "palestra",
  "rival": "prince", "rival_pose": "neutral", "bpm": 128, "duel_label": "Resistenza",
  "subtitle": "Chris Prince misura il fiato: raffiche, note lunghe e uno sprint che accelera.", "win_text": "Provino superato", "lose_text": "Ti manca il fiato",
  "challenge": {"type": "combo", "value": 120},
  "music": orch(1.4, 45, [[0, "m"], [10, "M"], [8, "M"], [7, "M"]]),
  "phases": [
   {"name": "Raffiche", "intro": "Ottavi e sedicesimi alternati: SX DX SX DX.", "scroll": 1.36, "beats": 28, "make": G(V_FAST, contour="alt")},
   {"name": "Lunghe", "intro": "Tieni premuto e intanto colpisci con l'altro pollice.", "scroll": 1.3, "beats": 28, "make": p_holds},
   {"name": "Sprint", "intro": "Lo sprint accelera a ogni frase: non mollare.", "scroll": 1.24, "beats": 32, "ramp": [124, 136, 8], "make": G(V_FAST, double=0.3)},
   {"name": "Ultimo respiro", "intro": "Tutto insieme al massimo. Chiudi con il tiro.", "scroll": 1.16, "beats": 36, "bpm": 136, "make": p_finale([G(V_FAST, contour="alt"), p_holds, G(V_TRIP), G(V_FAST, double=0.6), p_holds])}]},
 {"id": "ch06_barcha", "seed": 613, "chapter": 6, "title": "Cap. 06 · Provino FC Barcha", "place": "campo",
  "rival": "lavinho", "rival_pose": "neutral", "bpm": 112, "duel_label": "Creatività",
  "subtitle": "Lavinho vuole fantasia: terzine, doppi passi, scivolate e muri.", "win_text": "Provino superato", "lose_text": "Lavinho si annoia",
  "challenge": {"type": "no_miss"},
  "music": orch(1.4, 40, [[0, "m"], [5, "m"], [10, "M"], [3, "M"]]),
  "phases": [
   {"name": "Doppio passo", "intro": "Anello bianco: due pollici insieme, su ritmo di terzine.", "scroll": 1.42, "beats": 24, "make": G(V_TRIP, double=0.6)},
   {"name": "Scivolata", "intro": "Rombo viola: swipe verso l'alto.", "scroll": 1.36, "beats": 24, "make": G(V_TRIP, swipe=0.8)},
   {"name": "Muro", "intro": "La nota cambia corsia all'ultimo.", "scroll": 1.3, "beats": 24, "make": G(V_TRIP, jump=0.5)},
   {"name": "Fantasia", "intro": "Tutto insieme, a fantasia. Chiudi con il tiro.", "scroll": 1.2, "beats": 40, "make": G(V_TRIP + [("gal", 2)], double=0.4, swipe=0.6, jump=0.3)}]},
 {"id": "ch06_ubers", "seed": 614, "chapter": 6, "title": "Cap. 06 · Provino Ubers", "place": "sala_video",
  "rival": "snuffy", "rival_pose": "neutral", "bpm": 104, "duel_label": "Tattica",
  "subtitle": "Snuffy cambia il sistema: marcature e lati che si scambiano di continuo.", "win_text": "Provino superato", "lose_text": "Il sistema ti ha chiuso",
  "challenge": {"type": "perfect", "value": 0.85},
  "music": orch(1.4, 38, [[0, "m"], [3, "M"], [8, "M"], [10, "M"]]),
  "phases": [
   {"name": "Sistema", "intro": "Una corsia è coperta: le note compaiono tardi.", "scroll": 1.45, "beats": 24, "make": G(V_BASIC), "mark": True},
   {"name": "Inversione", "intro": "Il sistema cambia: SX e DX si scambiano.", "scroll": 1.4, "beats": 24, "make": G(V_BASIC), "invert": True},
   {"name": "Cambio sistema", "intro": "Ogni 4 battute il sistema si inverte o torna normale.", "scroll": 1.34, "beats": 36, "make": p_finale([G(V_BASIC), G(V_DRIVE), G(V_BASIC, foul=0.15), G(V_DRIVE)], inverted=(1, 3))},
   {"name": "Organizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.26, "beats": 40, "make": p_finale([p_charge(busy=2), G(V_BASIC), G(V_DRIVE, double=0.6), G(V_SYNC)], inverted=(1, 3)), "mark": True}]},
 {"id": "ch06_paris", "seed": 615, "chapter": 6, "title": "Cap. 06 · Provino Paris X Gen", "place": "arena",
  "rival": "loki", "rival_pose": "neutral", "bpm": 118, "duel_label": "Talento",
  "subtitle": "Loki è il più veloce: falli, catene e la sua sfida.", "win_text": "Provino superato", "lose_text": "Loki è già lontano",
  "challenge": {"type": "combo", "value": 100},
  "music": orch(1.5, 43, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Falli", "intro": "Non toccare i FALLI rossi.", "scroll": 1.38, "beats": 28, "make": G(V_DRIVE, foul=0.25, contour="run")},
   {"name": "Catene", "intro": "Loki ti sfida: se sbagli ti ruba la combo.", "scroll": 1.32, "beats": 28, "make": G(V_FAST, chain=0.9), "boss": True},
   {"name": "Competizione", "intro": "Tutto insieme e più veloce. Chiudi con il tiro.", "scroll": 1.2, "beats": 44, "bpm": 128, "make": p_finale([G(V_DRIVE, foul=0.3), G(V_FAST, chain=1.0), G(V_FAST, double=0.5), G(V_DRIVE, foul=0.2, chain=0.8)]), "boss": True}]},
 {"id": "ch06_kaiser", "seed": 616, "chapter": 6, "title": "Cap. 06 · Kaiser", "place": "stadio",
  "rival": "kaiser", "rival_pose": "neutral", "bpm": 120, "duel_label": "Kaiser Impact",
  "subtitle": "Kaiser accelera fase dopo fase e ti ruba la combo a ogni errore.", "win_text": "Hai retto il Kaiser Impact", "lose_text": "Kaiser ride",
  "challenge": {"type": "no_miss"},
  "music": orch(1.8, 40, [[0, "m"], [1, "M"], [0, "m"], [8, "M"]]),
  "phases": [
   {"name": "Impatto", "intro": "Kaiser carica il tiro: anche tu. Lascia sul cerchio d'oro. A ogni errore ti ruba la combo.", "scroll": 1.36, "beats": 24, "make": p_charge(lens=(2.0, 2.5, 3.0), offbeat=True), "boss": True},
   {"name": "Pressione", "intro": "Più veloce: catene e falli.", "scroll": 1.28, "beats": 28, "bpm": 128, "make": G(V_FAST, chain=0.7, foul=0.15), "boss": True},
   {"name": "Metamorfosi", "intro": "Ancora più veloce: muro e doppio passo.", "scroll": 1.2, "beats": 28, "bpm": 136, "make": G(V_DRIVE, jump=0.4, double=0.5), "boss": True},
   {"name": "Kaiser Impact", "intro": "Il tempo sale fino all'impatto. Tutto insieme.", "scroll": 1.12, "beats": 40, "ramp": [136, 146, 8], "make": p_finale([p_charge(offbeat=True, busy=2), G(V_FAST, chain=1.0), G(V_DRIVE, foul=0.3), G(V_SYNC, jump=0.6), p_dribble(per=2, busy=2), G(V_FAST)]), "boss": True}]},
 {"id": "ch07_settimo", "seed": 707, "chapter": 7, "title": "Cap. 07 · Il settimo", "place": "stadio",
  "rival": "rin", "rival_pose": "cold", "bpm": 124, "duel_label": "Ego",
  "subtitle": "Il finale. Solo World Class: ogni capitolo torna, tutto insieme.", "win_text": "Sei l'egoista numero 7", "lose_text": "Non ancora",
  "challenge": {"type": "no_miss"},
  "music": orch(2.0, 45, [[0, "m"], [1, "M"], [6, "d"], [0, "m"], [8, "M"], [1, "M"]]),
  "phases": [
   {"name": "Il campo", "intro": "Il campo è tuo. Ogni frase è diversa.", "scroll": 1.36, "beats": 20, "make": G(V_DRIVE)},
   {"name": "Tiri e falli", "intro": "Tiri caricati tra i falli rossi: lascia sul cerchio d'oro, non toccare i falli.", "scroll": 1.3, "beats": 24, "make": p_mix([p_charge(offbeat=True, busy=2), G(V_DRIVE, foul=0.3)])},
   {"name": "Bachira", "intro": "Bachira torna: dribbling a serpentina, sempre più stretti.", "scroll": 1.28, "beats": 24, "make": p_mix([p_dribble(busy=2), p_dribble(per=2, moves=0.7, busy=2)])},
   {"name": "Catene", "intro": "Rin ti ruba la combo se sbagli.", "scroll": 1.26, "beats": 24, "make": G(V_FAST, chain=0.9), "boss": True},
   {"name": "Punto cieco", "intro": "Le note compaiono tardi, cambiano corsia, si invertono.", "scroll": 1.22, "beats": 28, "make": p_finale([G(V_SYNC, jump=0.5), G(V_BASIC), G(V_SYNC, jump=0.5), G(V_DRIVE)], inverted=(1, 3)), "mark": True},
   {"name": "Il settimo", "intro": "Il tempo sale fino al gol. Tutto insieme. Chiudi con il sinistro.", "scroll": 1.12, "beats": 48, "ramp": [128, 140, 8], "make": p_finale([p_dribble(per=2, busy=2), G(V_FAST, chain=1.0), G(V_DRIVE, foul=0.3), p_charge(offbeat=True, busy=2), G(V_SYNC, jump=0.6), p_swipe, G(V_DRIVE, double=0.8), p_dribble(per=2, moves=0.8, busy=2), G(V_FAST)], inverted=(4,)), "mark": True}]},
]

def write_chart(spec, music):
    _chain_ids[0] = 0
    notes, phases, end, inverts, bosses, tempo = build(spec)
    data = {k: v for k, v in spec.items() if k not in ("phases", "seed")}
    data["music"] = "res://story/minigames/music/%s.ogg" % spec["id"]
    data.update({"lead_in": 2.0, "offset": 0.0, "stars": [0.6, 0.8, 0.92], "phases": phases, "inverts": inverts, "boss": bosses, "tempo": tempo, "notes": notes})
    with open(os.path.join(OUT, spec["id"] + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    import gen_music
    secs = gen_music.beat_seconds(end + 2, spec["bpm"], tempo)
    per = [sum(1 for x in notes if x.get("min", 0) <= lv and x["type"] != "call") for lv in range(4)]
    kinds = {}
    for x in notes: kinds[x["type"]] = kinds.get(x["type"], 0) + 1
    print(spec["id"], "notes F/N/E/W", per, round(secs), "s", kinds, "late", sum(1 for x in notes if x.get("late")), "chains", len({x["chain"] for x in notes if "chain" in x}), "jumps", sum(1 for x in notes if x.get("jump")), "boss", bosses, "tempo", tempo)
    if music:
        length = gen_music.render(os.path.join(MUSIC, spec["id"] + ".ogg"), spec, phases, end, tempo)
        print("  music", round(length, 1), "s")

if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    music = "--no-music" not in sys.argv
    os.makedirs(MUSIC, exist_ok=True)
    for spec in CHARTS + STORY:
        if only and spec["id"] not in only: continue
        write_chart(spec, music)

