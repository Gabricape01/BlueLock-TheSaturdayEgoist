#!/usr/bin/env python3
"""Generates the FOUR-column rhythm charts in story/minigames/charts/ and their
original backing tracks in story/minigames/music/ (deterministic).
Piano Tiles style, portrait: four columns 0..3 (left to right), each a whole
quarter of the screen. Difficulty comes from the LENGTH OF THE SERIES, not from
speed or new mechanics: a series is a run of notes with no rest longer than one
beat; one mistake inside a series costs the whole series (the hits already made
in it are cancelled). Series grow chapter after chapter towards chapter 07
(Rin), which is the reference and keeps its V9.9.9 rhythm (converted from
three to four columns, see legacy3.py).
Note fields: b (beat), side (0..3), type, len (beats), min (lowest level that
plays the note: 0 Facile, 1 Normale, 2 Egoist, 3 World Class), late (covered
column), jump + from, series (id), to/shift (slide). Types: tap, hold, slide,
charge (only in the two outer columns 0 and 3), double (any two columns), shot
(final double), foul (do not touch). "stars_lv": star thresholds per level,
calibrated with a simulated player (see calibrate()).
Run: python3 tools/minigames/gen_charts.py [--no-music] [id ...]"""
import json, os, random, sys
sys.path.insert(0, os.path.dirname(__file__))
import legacy3

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "story", "minigames", "charts")
MUSIC = os.path.join(ROOT, "story", "minigames", "music")
GAP = 4  # silent beats at the start of each phase, for the banner
COLS = 4
OUTER = (0, 3)
REST = 1.5  # minimum rest (beats) between two series
SERIES_GAP = 1.01  # a pause longer than this starts a new series

def n(b, side, kind="tap", length=None, low=0):
    d = {"b": round(b, 3), "side": side, "type": kind}
    if length: d["len"] = length
    if low: d["min"] = low
    return d

def off_beat(b):
    return abs(b - round(b)) > 0.01

# ---------- contours over four columns ----------
def next_side(rng, mode, prev, k, avoid):
    free = [c for c in range(COLS) if c not in avoid]
    if not free: free = list(range(COLS))
    if mode == "walk":  # 0 1 2 3 2 1 ...
        seq = [0, 1, 2, 3, 2, 1]
        want = seq[k % 6]
    elif mode == "trill":  # two columns back and forth
        want = prev ^ 1 if prev is not None else rng.randrange(COLS)
    elif mode == "zig":  # outer, inner, outer, inner
        want = rng.choice((0, 3) if k % 2 == 0 else (1, 2))
    elif mode == "step":
        want = max(0, min(3, (prev if prev is not None else 1) + rng.choice((-1, 1))))
    elif mode == "stair":  # 0 1 2 3 3 2 1 0
        seq = [0, 1, 2, 3, 3, 2, 1, 0]
        want = seq[k % 8]
    else:
        want = rng.choice([c for c in range(COLS) if c != prev] or [0])
    if want in avoid or (want == prev and mode not in ("stair",)):
        options = [c for c in free if c != prev] or free
        want = min(options, key=lambda c: abs(c - want) + rng.random() * 0.5)
    return want

def p_series(lens, halves=1, mech=None, rest=REST, contours=("walk", "trill", "zig", "step", "stair", "free")):
    """Series of N notes (N from lens), steps of 1 beat or half a beat (at most
    `halves` half steps in a row), then a rest. mech: probabilities of
    double, hold, charge, jump, foul, slide for each note of the series."""
    mech = mech or {}
    def make(rng, s, beats, out):
        b = float(s)
        end = s + beats
        while True:
            count = rng.randint(*lens)
            mode = rng.choice(contours)
            times, t, run = [], b, 0
            for k in range(count):
                times.append(t)
                half = halves > 0 and run < halves and rng.random() < 0.45
                run = run + 1 if half else 0
                t += 0.5 if half else 1.0
            if times[-1] > end - rest - 0.01: break  # the rest stays inside the block
            busy = {}  # column -> beat until which a long note holds it
            prev = None
            last_end = times[-1]
            k = 0
            for j, t in enumerate(times):
                avoid = {c for c, u in busy.items() if u > t - 0.01}
                side = next_side(rng, mode, prev, k, avoid)
                k += 1
                nxt = times[j + 1] if j + 1 < len(times) else t + rest
                x = n(t, side)
                r = rng.random()
                acc = 0.0
                kind = "tap"
                for name in ("double", "hold", "charge", "jump", "slide"):
                    acc += mech.get(name, 0.0)
                    if r < acc:
                        kind = name
                        break
                if kind == "double" and not off_beat(t):
                    mate = rng.choice([c for c in range(COLS) if c != side and c not in avoid] or [c for c in range(COLS) if c != side])
                    out.append(n(t, side, "double")); out.append(n(t, mate, "double"))
                    prev = side
                    continue
                if kind == "charge" and j + 1 < len(times):
                    length = rng.choice((2.0, 3.0))
                    lane = rng.choice([c for c in OUTER if c not in avoid] or [OUTER[0]])
                    if lane in avoid: kind = "tap"
                    else:
                        x = n(t, lane, "charge", length)
                        busy[lane] = t + length
                        last_end = max(last_end, t + length)
                        out.append(x)
                        prev = lane
                        continue
                if kind == "hold" and nxt - t >= 1.0:
                    length = min(2.0, max(1.0, nxt - t + 1.0))
                    x["type"] = "hold"; x["len"] = length
                    busy[side] = t + length
                    last_end = max(last_end, t + length)
                elif kind == "slide" and nxt - t >= 1.0:
                    to = side + (1 if side < 3 else -1) if side in (0, 3) else side + rng.choice((-1, 1))
                    if to not in avoid:
                        x["type"] = "slide"; x["len"] = 2.0; x["to"] = to; x["shift"] = 1.0
                        busy[side] = t + 1.25; busy[to] = t + 2.0
                        last_end = max(last_end, t + 2.0)
                elif kind == "jump":
                    x["jump"] = True
                    x["from"] = side + (1 if side < 3 else -1) if side in (0, 3) else side + rng.choice((-1, 1))
                if off_beat(t) and x["type"] == "tap" and not x.get("jump"): x["min"] = 1
                out.append(x)
                prev = side
            # a foul (do not touch) sits in the rest after the series
            if mech.get("foul", 0.0) and rng.random() < mech["foul"]:
                fb = last_end + 0.5
                if fb < end - 0.5: out.append(n(fb, rng.choice([c for c in range(COLS) if c != prev]), "foul"))
            b = float(int(last_end + rest + 0.999))
            if b >= end - 0.99: break
    return make

def p_finale(makers, block=12):
    """Phase made of blocks taken in turn from makers, then the final double shot."""
    def make(rng, s, beats, out):
        b = s
        i = 0
        while b + block <= s + beats - 3:
            makers[i % len(makers)](rng, b, block, out)
            b += block; i += 1
        out.append(n(s + beats - 2, 0, "shot")); out.append(n(s + beats - 2, 3, "shot"))
    return make

def p_left_finish(lens):
    """Chapter 00: short series, then the left-foot shot as the very last note."""
    inner = p_series(lens, halves=0, contours=("walk", "step"))
    def make(rng, s, beats, out):
        inner(rng, s, beats - 6, out)
        out.append(n(s + beats - 4, 0, "charge", 2.0))
    return make

# ---------- post passes ----------
LONGS = ("hold", "slide", "charge")

def extras(rng, notes, phases, low, prob):
    """Extra notes (Egoist, then World Class) half a beat after an on-beat tap,
    in another column: they lengthen the series instead of filling the rests."""
    if len(phases) < 2: return notes
    extra = []
    times = sorted({round(x["b"], 3) for x in notes})
    for x in notes:
        if x["type"] != "tap" or off_beat(x["b"]) or x["b"] < phases[1]["b"]: continue
        if rng.random() > prob: continue
        b = x["b"] + 0.5
        if any(abs(t - b) < 0.3 for t in times): continue
        nxt = [t for t in times if t > x["b"] + 0.01]
        if not nxt or nxt[0] - x["b"] > 1.01: continue  # never extend a series into its rest
        side = rng.choice([c for c in range(COLS) if c != x["side"]])
        extra.append(n(b, side, low=low))
    return notes + extra

def clean(notes):
    """At most two notes at once, a free gap in each column, nothing inside a
    long note's column; charges only in the outer columns."""
    notes = sorted(notes, key=lambda x: (x["b"], x["side"]))
    out, busy = [], {c: -1.0 for c in range(COLS)}
    count = {}
    for x in notes:
        if x["type"] == "charge" and x["side"] not in OUTER: x = dict(x, type="tap"); x.pop("len", None)
        if x["b"] < busy[x["side"]] + 0.45: continue
        if x.get("jump") and x["b"] < busy.get(x.get("from", 0), -1) + 0.45: continue
        k = round(x["b"], 3)
        if count.get(k, 0) >= 2: continue
        if x["type"] == "slide" and x["b"] < busy[x["to"]] + 0.45: continue
        count[k] = count.get(k, 0) + 1
        out.append(x)
        busy[x["side"]] = x["b"] + x.get("len", 0)
        if x["type"] == "slide":
            busy[x["to"]] = x["b"] + x["len"]
            busy[x["side"]] = x["b"] + x["shift"] + 0.25
    times = {}
    for x in out:
        if x["type"] in ("double", "shot"): times.setdefault((x["b"], x["type"]), []).append(x)
    for group in times.values():
        if len(group) == 1: group[0]["type"] = "tap"
    return out

def mark_series(notes, cap=99):
    """Series = notes with no pause longer than SERIES_GAP beats (long notes keep
    the series open until they end). Fouls are never part of a series. A run
    longer than `cap` distinct beats is cut into series of at most `cap`."""
    sid, active, beats_in = -1, -99.0, 0
    last_t = None
    for x in sorted(notes, key=lambda x: x["b"]):
        x.pop("series", None)
        if x["type"] == "foul": continue
        new_beat = last_t is None or abs(x["b"] - last_t) > 0.01
        if x["b"] - active > SERIES_GAP or (new_beat and beats_in >= cap):
            sid += 1; beats_in = 0
        if new_beat: beats_in += 1
        last_t = x["b"]
        x["series"] = sid
        active = max(active, x["b"], x["b"] + x.get("len", 0.0) if x["type"] in LONGS else x["b"])
    return notes

def build(spec):
    rng = random.Random(spec["seed"])
    notes, phases, bosses = [], [], []
    b = 0.0
    for ph in spec["phases"]:
        phases.append({"b": b, "name": ph["name"], "intro": ph["intro"], "scroll": ph["scroll"]})
        start = b + GAP
        if ph.get("boss"): bosses.append([start, start + ph["beats"]])
        chunk = []
        ph["make"](rng, start, ph["beats"], chunk)
        if ph.get("mark"):
            lanes = int(ph["mark"]) if not isinstance(ph["mark"], bool) else 1
            for x in chunk:
                k = int((x["b"] - start) // 8)
                covered = [(k + j) % COLS for j in range(lanes)]
                if x["side"] in covered and x["type"] != "shot": x["late"] = True
        notes += chunk
        b = start + ph["beats"]
    notes = clean(notes)
    notes = clean(extras(rng, notes, phases, low=2, prob=0.3))
    notes = clean(extras(rng, notes, phases, low=3, prob=0.5))
    merged = []
    for r in bosses:
        if merged and abs(merged[-1][1] - r[0]) <= GAP: merged[-1][1] = r[1]
        else: merged.append(r)
    return mark_series(notes), phases, b, merged

# ---------- chapter 07: the V9.9.9 chart, converted to four columns ----------
def to_four(notes):
    """L -> 0, R -> 3, C -> the inner column that keeps the hand moving.
    Charged shots in the middle move to a free outer column."""
    out = []
    prev = 1
    for x in sorted(notes, key=lambda x: (x["b"], "LCR".index(x["side"]))):
        y = dict(x)
        y.pop("chain", None)
        s = x["side"]
        if s == "L": side = 0
        elif s == "R": side = 3
        elif x["type"] == "slide": side = 1 if x["to"] == "L" else 2
        else: side = 2 if prev <= 1 else 1
        y["side"] = side
        if x["type"] == "slide":
            y["to"] = {"L": 0, "R": 3}.get(x["to"], 1 if side == 0 else 2)
        if x.get("jump"):
            f = x["from"]
            y["from"] = {"L": 0, "R": 3}.get(f, 1 if side <= 1 else 2)
            if y["from"] == side: y["from"] = side + (1 if side < 3 else -1)
        out.append(y)
        prev = side
    # doubles: the two halves must stay in two different columns
    by_t = {}
    for y in out:
        if y["type"] in ("double", "shot"): by_t.setdefault((y["b"], y["type"]), []).append(y)
    for group in by_t.values():
        if len(group) == 2 and group[0]["side"] == group[1]["side"]:
            group[1]["side"] = 3 - group[0]["side"] if group[0]["side"] in (1, 2) else (1 if group[0]["side"] == 0 else 2)
    # charges: outer column, the notes that were there move inwards
    for c in [y for y in out if y["type"] == "charge" and y["side"] not in OUTER]:
        span = (c["b"] - 0.01, c["b"] + c["len"] + 0.45)
        load = {o: sum(1 for y in out if y is not c and y["side"] == o and span[0] <= y["b"] <= span[1]) for o in OUTER}
        lane = min(OUTER, key=lambda o: load[o])
        c["side"] = lane
        inner = 1 if lane == 0 else 2
        for y in out:
            if y is not c and y["side"] == lane and span[0] <= y["b"] <= span[1]:
                y["side"] = inner
    return out

def build_legacy(spec):
    legacy3._chain_ids[0] = 0
    notes, phases, end, bosses = legacy3.build(spec)
    notes = clean(to_four(notes))
    return mark_series(notes, cap=10), phases, end, bosses

# ---------- stars: a simulated player per level ----------
PLAYERS = [(0.07, 0.5), (0.035, 0.65), (0.012, 0.8)]  # (miss rate, share of PERFETTO) for 1, 2, 3 stars

def simulate(notes, miss, perfect, rng):
    by_series = {}
    total = 0.0
    for x in sorted(notes, key=lambda x: x["b"]):
        if x["type"] == "foul":
            total += 1.0
            continue
        sid = x.get("series", -1)
        if rng.random() < miss:
            # a miss cancels the hits already made in the series
            if by_series.get(sid, 0.0) > 0: total -= by_series[sid]
            by_series[sid] = -1.0  # the rest of the series counts on its own
            continue
        v = 1.0 if rng.random() < perfect else 0.65
        total += v
        if by_series.get(sid, 0.0) >= 0: by_series[sid] = by_series.get(sid, 0.0) + v
    return total / max(1, len(notes))

def calibrate(notes, spec):
    rng = random.Random(spec["seed"] * 7 + 1)
    table = []
    for lv in range(4):
        sub = [x for x in notes if x.get("min", 0) <= lv]
        row = []
        for miss, perfect in PLAYERS:
            runs = sorted(simulate(sub, miss, perfect, rng) for _ in range(300))
            row.append(int(runs[len(runs) // 4] * 100) / 100.0)  # 75% of such runs make it
        row = [max(0.35, row[0]), max(row[0] + 0.05, row[1]), max(row[1] + 0.04, row[2])]
        table.append([round(min(v, 0.97), 2) for v in row])
    return table

# ---------- tracks ----------
S = p_series

def M(**kw): return kw

CHARTS = [
 {"id": "ch01_varchi", "seed": 101, "chapter": 1, "title": "Cap. 01 · Tre varchi", "place": "gabbia", "tint": "2f7bff",
  "rival": "rin", "rival_pose": "cold", "bpm": 104, "duel_label": "Varco superato",
  "subtitle": "Rin legge le tue abitudini. Supera i varchi a tempo.",
  "win_text": "Tre varchi superati", "lose_text": "Rin ti ha letto. Riprova",
  "challenge": {"type": "no_miss"},
  "phases": [
   {"name": "Gabbia", "intro": "Quattro colonne. Tocca la tessera quando arriva sulla linea. Le serie sono da 4.", "scroll": 1.75, "beats": 24, "make": S((4, 4), halves=0)},
   {"name": "Scatto", "intro": "Nota lunga che gira: tieni premuto e scivola nella colonna accanto.", "scroll": 1.7, "beats": 24, "make": S((4, 5), halves=1, mech=M(slide=0.15))},
   {"name": "Marcatura", "intro": "Rin copre una colonna: le tessere lì compaiono all'ultimo.", "scroll": 1.65, "beats": 24, "make": S((4, 5), halves=1), "mark": True},
   {"name": "Serie", "intro": "Serie da 5: un errore e la serie è persa. Rin ti ruba la combo.", "scroll": 1.6, "beats": 24, "make": S((5, 5), halves=1), "boss": True},
   {"name": "Doppio", "intro": "Due tessere insieme: tocca le due colonne.", "scroll": 1.55, "beats": 24, "make": S((4, 5), halves=1, mech=M(double=0.2)), "boss": True},
   {"name": "Tiro", "intro": "Tutto insieme. Chiudi con il tiro: colonne esterne insieme.", "scroll": 1.5, "beats": 40, "make": p_finale([S((5, 5), 1, M(slide=0.15)), S((5, 5), 1, M(double=0.3)), S((5, 5), 1, M(double=0.2))]), "mark": True}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo", "tint": "ff8a2f",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 112, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore e cambia lato. Le serie si allungano.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "challenge": {"type": "combo", "value": 60},
  "phases": [
   {"name": "Conduzione", "intro": "Porti palla: tessere lunghe = tieni premuto fino alla fine.", "scroll": 1.75, "beats": 24, "make": S((5, 5), halves=1, mech=M(hold=0.15))},
   {"name": "Cambio di lato", "intro": "La nota lunga gira: scivola col pollice nella colonna accanto.", "scroll": 1.7, "beats": 28, "make": S((5, 6), halves=1, mech=M(slide=0.15))},
   {"name": "Falli", "intro": "Barou entra duro: non toccare i FALLI rossi.", "scroll": 1.65, "beats": 24, "make": S((5, 6), halves=1, mech=M(foul=0.6))},
   {"name": "Doppio", "intro": "Due colonne insieme, anche lontane.", "scroll": 1.6, "beats": 24, "make": S((5, 6), halves=1, mech=M(double=0.25))},
   {"name": "Muro", "intro": "Il difensore chiude: la tessera cambia colonna all'ultimo.", "scroll": 1.55, "beats": 24, "make": S((6, 6), halves=1, mech=M(jump=0.25))},
   {"name": "Tiro", "intro": "Serie da 6, tutto insieme. Chiudi con il tiro.", "scroll": 1.5, "beats": 44, "make": p_finale([S((6, 6), 2, M(hold=0.15)), S((6, 6), 2, M(slide=0.1, foul=0.5)), S((6, 6), 2, M(double=0.2, jump=0.15)), S((6, 6), 2, M(jump=0.3))])}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel", "tint": "c43bff",
  "rival": "isagi", "rival_pose": "focused", "bpm": 96, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito: serie da 7-8.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "challenge": {"type": "perfect", "value": 0.75},
  "phases": [
   {"name": "Battito", "intro": "Serie lunghe a passo regolare: conta e non fermarti.", "scroll": 1.8, "beats": 24, "make": S((7, 7), halves=0, contours=("walk", "stair", "trill"))},
   {"name": "Respiro", "intro": "Tessere lunghe: tieni premuto e intanto tocca le altre.", "scroll": 1.75, "beats": 24, "make": S((7, 7), halves=1, mech=M(hold=0.2))},
   {"name": "Sangue freddo", "intro": "Tiro caricato nelle colonne esterne: tieni premuto e lascia sul cerchio d'oro.", "scroll": 1.7, "beats": 24, "make": S((7, 8), halves=1, mech=M(charge=0.12))},
   {"name": "Rumore", "intro": "Il pubblico copre una colonna: le tessere lì arrivano all'ultimo.", "scroll": 1.65, "beats": 24, "make": S((7, 8), halves=1), "mark": True},
   {"name": "Cuore a mille", "intro": "Serie da 8 con doppie e scatti.", "scroll": 1.6, "beats": 32, "make": S((8, 8), halves=2, mech=M(double=0.15, slide=0.08))},
   {"name": "In campo", "intro": "Tutto insieme: battito, respiro, tiro caricato.", "scroll": 1.55, "beats": 40, "make": p_finale([S((8, 8), 2, M(hold=0.25)), S((8, 8), 2, M(charge=0.15)), S((8, 8), 2, M(double=0.2))]), "mark": True}]},
]

STORY = [
 {"id": "ch00_replay", "seed": 1, "chapter": 0, "title": "Cap. 00 · Il replay", "place": "campetto", "tint": "33d17a",
  "rival": "isagi", "rival_pose": "focused", "bpm": 92, "duel_label": "Azione rivista",
  "subtitle": "Rivedi l'ultimo gol del sabato, a tempo.", "win_text": "Il gol è tuo", "lose_text": "Riguarda il replay",
  "challenge": {"type": "combo", "value": 20},
  "phases": [
   {"name": "Tocco", "intro": "Quattro colonne. Tocca la tessera quando arriva sulla linea. Non toccare a vuoto.", "scroll": 2.0, "beats": 16, "make": S((3, 3), halves=0, contours=("walk", "step"))},
   {"name": "Ritmo", "intro": "Serie da 3-4 tessere. Combo e Flow salgono se non sbagli.", "scroll": 1.9, "beats": 24, "make": S((3, 4), halves=0, contours=("walk", "step", "trill"))},
   {"name": "Sinistro", "intro": "Il gol del sabato: carica il sinistro tenendo premuto e lascia sul cerchio d'oro.", "scroll": 1.8, "beats": 24, "make": p_left_finish((3, 4))}]},
 {"id": "ch02_terzo_uomo", "seed": 202, "chapter": 2, "title": "Cap. 02 · Il terzo uomo", "place": "campo", "tint": "ffd23f",
  "rival": "bachira", "rival_pose": "playful", "bpm": 108, "duel_label": "Uno-due riuscito",
  "subtitle": "Bachira dribbla, tu lo segui. Il terzo uomo arriva a tempo.", "win_text": "Il terzo uomo c'è", "lose_text": "Bachira ti aspetta ancora",
  "challenge": {"type": "combo", "value": 40},
  "phases": [
   {"name": "Uno-due", "intro": "Passaggi corti con Bachira: serie da 4.", "scroll": 1.75, "beats": 24, "make": S((4, 4), halves=1, contours=("trill", "walk"))},
   {"name": "Scatto", "intro": "Il mostro di Bachira: tieni premuto e scivola nella colonna accanto.", "scroll": 1.7, "beats": 28, "make": S((4, 5), halves=1, mech=M(slide=0.15))},
   {"name": "Tiro caricato", "intro": "Bachira ti serve: carica nelle colonne esterne e lascia sul cerchio d'oro.", "scroll": 1.65, "beats": 24, "make": S((5, 5), halves=1, mech=M(charge=0.12))},
   {"name": "Serie", "intro": "Passaggi di prima: serie da 5-6, un errore e la serie è persa.", "scroll": 1.6, "beats": 24, "make": S((5, 6), halves=1)},
   {"name": "Terzo uomo", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([S((6, 6), 1, M(slide=0.1)), S((6, 6), 1, M(charge=0.12)), S((6, 6), 1, M(double=0.2))])}]},
 {"id": "ch04_punto_cieco", "seed": 404, "chapter": 4, "title": "Cap. 04 · Punto cieco", "place": "campo", "tint": "3fe0d0",
  "rival": "isagi", "rival_pose": "thinking", "bpm": 108, "duel_label": "Smarcato",
  "subtitle": "Sparisci dal campo visivo del difensore. Serie da 6-7.", "win_text": "Sei nel punto cieco", "lose_text": "Ti hanno visto",
  "challenge": {"type": "perfect", "value": 0.7},
  "phases": [
   {"name": "Lettura", "intro": "Il difensore guarda la palla: tu muoviti in controtempo.", "scroll": 1.75, "beats": 24, "make": S((6, 6), halves=2)},
   {"name": "Punto cieco", "intro": "Due colonne coperte: le tessere lì compaiono all'ultimo.", "scroll": 1.7, "beats": 24, "make": S((6, 6), halves=1), "mark": 2},
   {"name": "Tiro nascosto", "intro": "Carica il tiro nelle colonne esterne. Le altre tessere arrivano tardi.", "scroll": 1.65, "beats": 24, "make": S((6, 7), halves=1, mech=M(charge=0.12)), "mark": True},
   {"name": "Muro", "intro": "Il difensore chiude: la tessera cambia colonna all'ultimo.", "scroll": 1.6, "beats": 24, "make": S((6, 7), halves=1, mech=M(jump=0.25))},
   {"name": "Smarcamento", "intro": "Serie da 7, tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([S((7, 7), 2), S((7, 7), 2, M(charge=0.12)), S((7, 7), 2, M(jump=0.2, double=0.15))]), "mark": True}]},
 {"id": "ch06_munchen", "seed": 611, "chapter": 6, "title": "Cap. 06 · Provino Bastard München", "place": "stadio", "tint": "e8304a",
  "rival": "noa", "rival_pose": "neutral", "bpm": 116, "duel_label": "Finalizzazione razionale",
  "subtitle": "Noa vuole precisione: serie da 8 e ogni colpo al momento giusto.", "win_text": "Provino superato", "lose_text": "Noa scuote la testa",
  "challenge": {"type": "perfect", "value": 0.75},
  "phases": [
   {"name": "Precisione", "intro": "Serie da 8 in controtempo: conta, non indovinare.", "scroll": 1.7, "beats": 24, "make": S((8, 8), halves=2)},
   {"name": "Tiro caricato", "intro": "Noa vuole il colpo perfetto: carica e lascia sul cerchio d'oro.", "scroll": 1.65, "beats": 24, "make": S((8, 8), halves=2, mech=M(charge=0.1))},
   {"name": "Serie", "intro": "Combinazioni razionali: serie da 8-9.", "scroll": 1.6, "beats": 24, "make": S((8, 9), halves=2, mech=M(double=0.12))},
   {"name": "Finalizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([S((9, 9), 2, M(charge=0.1)), S((9, 9), 2, M(double=0.15)), S((9, 9), 3)])}]},
 {"id": "ch06_manshine", "seed": 612, "chapter": 6, "title": "Cap. 06 · Provino Manshine City", "place": "palestra", "tint": "5fd0ff",
  "rival": "prince", "rival_pose": "neutral", "bpm": 120, "duel_label": "Resistenza",
  "subtitle": "Chris Prince misura il fiato: serie lunghe e uno sprint finale.", "win_text": "Provino superato", "lose_text": "Ti manca il fiato",
  "challenge": {"type": "combo", "value": 70},
  "phases": [
   {"name": "Raffiche", "intro": "Le quattro colonne in fila: serie da 8.", "scroll": 1.7, "beats": 24, "make": S((8, 8), halves=2, contours=("walk", "stair"))},
   {"name": "Lunghe", "intro": "Tieni premuto e intanto colpisci con l'altro pollice.", "scroll": 1.65, "beats": 24, "make": S((8, 8), halves=1, mech=M(hold=0.2))},
   {"name": "Sprint", "intro": "Doppie e scatti: non mollare.", "scroll": 1.6, "beats": 28, "make": S((8, 9), halves=2, mech=M(double=0.15, slide=0.08))},
   {"name": "Ultimo respiro", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 36, "make": p_finale([S((9, 9), 2, M(hold=0.15)), S((9, 9), 2, M(double=0.15)), S((9, 9), 3, contours=("walk", "stair"))])}]},
 {"id": "ch06_barcha", "seed": 613, "chapter": 6, "title": "Cap. 06 · Provino FC Barcha", "place": "campo", "tint": "b23bff",
  "rival": "lavinho", "rival_pose": "neutral", "bpm": 112, "duel_label": "Creatività",
  "subtitle": "Lavinho vuole fantasia: doppie, scatti e muri.", "win_text": "Provino superato", "lose_text": "Lavinho si annoia",
  "challenge": {"type": "combo", "value": 60},
  "phases": [
   {"name": "Doppio", "intro": "Due colonne insieme, in qualsiasi coppia.", "scroll": 1.7, "beats": 24, "make": S((8, 8), halves=1, mech=M(double=0.25))},
   {"name": "Scatto", "intro": "La nota lunga gira: scivola nella colonna accanto.", "scroll": 1.65, "beats": 24, "make": S((8, 8), halves=1, mech=M(slide=0.12))},
   {"name": "Muro", "intro": "La tessera cambia colonna all'ultimo.", "scroll": 1.6, "beats": 24, "make": S((8, 9), halves=2, mech=M(jump=0.25))},
   {"name": "Fantasia", "intro": "Tutto insieme, a fantasia. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([S((9, 9), 2, M(double=0.2)), S((9, 9), 2, M(slide=0.1)), S((9, 9), 2, M(jump=0.2))])}]},
 {"id": "ch06_ubers", "seed": 614, "chapter": 6, "title": "Cap. 06 · Provino Ubers", "place": "sala_video", "tint": "9aa7b8",
  "rival": "snuffy", "rival_pose": "neutral", "bpm": 104, "duel_label": "Tattica",
  "subtitle": "Snuffy cambia il sistema: colonne coperte e falli tattici.", "win_text": "Provino superato", "lose_text": "Il sistema ti ha chiuso",
  "challenge": {"type": "perfect", "value": 0.7},
  "phases": [
   {"name": "Sistema", "intro": "Una colonna è coperta: le tessere lì compaiono tardi.", "scroll": 1.7, "beats": 24, "make": S((8, 8), halves=1), "mark": True},
   {"name": "Pressing", "intro": "Due colonne coperte e qualche fallo: non toccare i rossi.", "scroll": 1.65, "beats": 24, "make": S((8, 8), halves=1, mech=M(foul=0.6)), "mark": 2},
   {"name": "Organizzazione", "intro": "Serie da 9, tutto insieme. Chiudi con il tiro.", "scroll": 1.6, "beats": 40, "make": p_finale([S((9, 9), 2, M(charge=0.1)), S((9, 9), 2, M(foul=0.5)), S((9, 9), 2, M(double=0.15))]), "mark": True}]},
 {"id": "ch06_paris", "seed": 615, "chapter": 6, "title": "Cap. 06 · Provino Paris X Gen", "place": "arena", "tint": "ff4fa0",
  "rival": "loki", "rival_pose": "neutral", "bpm": 118, "duel_label": "Talento",
  "subtitle": "Loki è il più veloce: falli e serie lunghe.", "win_text": "Provino superato", "lose_text": "Loki è già lontano",
  "challenge": {"type": "combo", "value": 60},
  "phases": [
   {"name": "Falli", "intro": "Non toccare i FALLI rossi.", "scroll": 1.7, "beats": 24, "make": S((8, 8), halves=2, mech=M(foul=0.6))},
   {"name": "Serie", "intro": "Loki ti sfida: se sbagli ti ruba la combo.", "scroll": 1.65, "beats": 24, "make": S((8, 9), halves=2), "boss": True},
   {"name": "Competizione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.6, "beats": 40, "make": p_finale([S((9, 9), 2, M(foul=0.5)), S((9, 9), 3), S((9, 9), 2, M(double=0.15, slide=0.08))]), "boss": True}]},
 {"id": "ch06_kaiser", "seed": 616, "chapter": 6, "title": "Cap. 06 · Kaiser", "place": "stadio", "tint": "4a6bff",
  "rival": "kaiser", "rival_pose": "neutral", "bpm": 124, "duel_label": "Kaiser Impact",
  "subtitle": "Kaiser ti ruba la combo a ogni errore. Serie da 9-10.", "win_text": "Hai retto il Kaiser Impact", "lose_text": "Kaiser ride",
  "challenge": {"type": "no_miss"},
  "phases": [
   {"name": "Impatto", "intro": "Kaiser carica il tiro: anche tu, nelle colonne esterne. A ogni errore ti ruba la combo.", "scroll": 1.65, "beats": 24, "make": S((9, 9), halves=2, mech=M(charge=0.12)), "boss": True},
   {"name": "Pressione", "intro": "Serie da 9 e falli.", "scroll": 1.6, "beats": 24, "make": S((9, 9), halves=2, mech=M(foul=0.6)), "boss": True},
   {"name": "Metamorfosi", "intro": "Muro, doppie e scatti.", "scroll": 1.55, "beats": 28, "make": S((9, 10), halves=2, mech=M(jump=0.15, double=0.12, slide=0.06)), "boss": True},
   {"name": "Kaiser Impact", "intro": "Serie da 10. Chiudi con il tiro.", "scroll": 1.5, "beats": 40, "make": p_finale([S((10, 10), 3, M(charge=0.1)), S((10, 10), 3, M(double=0.15, foul=0.5)), S((10, 10), 3, M(jump=0.15))]), "boss": True}]},
]

# Chapter 07 keeps the V9.9.9 chart (legacy3), converted to four columns.
CH07 = dict(next(s for s in legacy3.STORY if s["id"] == "ch07_settimo"), tint="ffffff", legacy=True)
CH07["subtitle"] = "Il finale. Solo World Class: ogni capitolo torna, tutto insieme."
STORY.append(CH07)

def series_stats(notes, lv):
    sub = [x for x in notes if x.get("min", 0) <= lv and "series" in x]
    sizes = {}
    for x in sub: sizes[x["series"]] = sizes.get(x["series"], 0) + 1
    v = sorted(sizes.values())
    return (round(sum(v) / max(1, len(v)), 1), v[len(v) // 2] if v else 0, v[-1] if v else 0)

def write_chart(spec, music):
    notes, phases, end, bosses = (build_legacy if spec.get("legacy") else build)(spec)
    data = {k: v for k, v in spec.items() if k not in ("phases", "seed", "legacy", "music")}
    data["music"] = "res://story/minigames/music/%s.ogg" % spec["id"]
    stars_lv = calibrate(notes, spec)
    data.update({"lead_in": 2.0, "offset": 0.0, "stars": stars_lv[1], "stars_lv": stars_lv, "columns": COLS, "phases": phases, "boss": bosses, "notes": notes})
    with open(os.path.join(OUT, spec["id"] + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    secs = (end + 2) * 60.0 / spec["bpm"]
    per = [sum(1 for x in notes if x.get("min", 0) <= lv) for lv in range(4)]
    kinds = {}
    for x in notes: kinds[x["type"]] = kinds.get(x["type"], 0) + 1
    print(spec["id"], "notes F/N/E/W", per, "per s", [round(c / secs, 2) for c in per], round(secs), "s", kinds,
          "series N (mean, median, max)", series_stats(notes, 1), "WC", series_stats(notes, 3), "stars", stars_lv)
    if music:
        import gen_music
        gen_music.render_track(spec["id"], spec["bpm"], phases, end)
        for match, chart_id in MATCH_MUSIC.items():
            if chart_id == spec["id"]: gen_music.render_track(match, spec["bpm"], phases, end)

# Rhythm matches (matches.json) play the chart of their chapter with their own arrangement.
MATCH_MUSIC = {"match_ch02": "ch02_terzo_uomo", "match_ch05": "ch05_tunnel", "match_ch06": "ch06_kaiser", "match_ch07": "ch07_settimo"}

if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    music = "--no-music" not in sys.argv
    os.makedirs(MUSIC, exist_ok=True)
    for spec in CHARTS + STORY:
        if only and spec["id"] not in only: continue
        write_chart(spec, music)
