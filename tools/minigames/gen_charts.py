#!/usr/bin/env python3
"""Generates the FOUR-column rhythm charts in story/minigames/charts/ and their
original backing tracks in story/minigames/music/ (deterministic).
Piano Tiles style, portrait: four columns 0..3 (left to right), each a whole
quarter of the screen. Tiles sit on a grid of ROWS (one row = one beat): inside
a series there is exactly one row (one tile, or two for a double) per beat, so
on screen the tiles of a series are all the same height and touch each other,
like the black tiles of Piano Tiles. A long note covers two or three rows of
its column. Between two series there is a single empty row.
Difficulty comes from the LENGTH OF THE SERIES, the patterns and, since V9.13,
a board that speeds up smoothly during the song ("scroll" -> "scroll_end",
faster chapter after chapter) plus fast phases with two rows per beat ("step"
0.5, "r" on the note); one mistake inside a series costs the whole
series (the hits already made in it are cancelled). Series grow chapter after
chapter (V9.14: one and a half times the V9.13 lengths): 15-23 tiles in the
first chapters, 30-38 in the middle ones, 45-53 in chapters 06-07; chapter 07
(Rin) is the reference and the hardest.
Two fingers at most: long notes (hold, charge, slide start) only in the two
outer columns, never two long notes at once, no double while a long note is
held (see two_fingers()).
Note fields: b (beat), side (0..3), type, len (beats), min (lowest level that
plays the note: 0 Facile, 1 Normale, 2 Egoist, 3 World Class), late (covered
column), jump + from, series (id), to/shift (slide). Types: tap, hold, slide,
charge, double (any two columns), shot (final double), foul (do not touch).
Facile plays the first 60% of each series; Egoist and World Class turn some
single tiles into doubles. "stars_lv": star thresholds per level as shares of the
perfect SCORE, calibrated with a simulated player (see calibrate()).
Run: python3 tools/minigames/gen_charts.py [--no-music] [id ...]"""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(__file__))

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "story", "minigames", "charts")
MUSIC = os.path.join(ROOT, "story", "minigames", "music")
ROW = 1.0  # beats per row
GAP = 3  # empty rows at the start of each phase, for the banner
COLS = 4
OUTER = (0, 3)
REST = 2  # from the last row of a series to the first of the next: one empty row
SERIES_GAP = 1.01  # a pause longer than this starts a new series
EASY_SHARE = 0.6  # Facile plays this share of each series
LONGS = ("hold", "slide", "charge")
PHASE_STEP = [1.0]  # beats per row of the phase being built (phase "step")

def n(b, side, kind="tap", length=None, low=0):
    d = {"b": round(b, 3), "side": side, "type": kind}
    if length: d["len"] = length
    if low: d["min"] = low
    return d

# ---------- contours over four columns ----------
def next_side(rng, mode, prev, k, avoid):
    free = [c for c in range(COLS) if c not in avoid] or list(range(COLS))
    if prev is None: prev = rng.randrange(COLS)
    if mode == "walk":  # 0 1 2 3 2 1 ...
        want = [0, 1, 2, 3, 2, 1][k % 6]
    elif mode == "trill":  # two columns back and forth
        want = prev ^ 1
    elif mode == "zig":  # outer, inner, outer, inner
        want = rng.choice((0, 3) if k % 2 == 0 else (1, 2))
    elif mode == "step":
        want = max(0, min(3, prev + rng.choice((-1, 1))))
    elif mode == "stair":  # 0 1 2 3 3 2 1 0
        want = [0, 1, 2, 3, 3, 2, 1, 0][k % 8]
    elif mode == "wide":  # far jumps: 0-2, 1-3, 0-3
        want = rng.choice([c for c in range(COLS) if abs(c - prev) >= 2])
    elif mode == "jack":  # same column twice, then away
        want = prev if k % 3 == 1 else rng.choice([c for c in range(COLS) if c != prev])
    elif mode == "roll":  # 0 1 2 3 0 1 2 3 (or backwards): a fast sweep
        want = [0, 1, 2, 3][k % 4] if (k // 8) % 2 == 0 else [3, 2, 1, 0][k % 4]
    elif mode == "alt":  # left half, right half in turn: the two thumbs alternate
        want = rng.choice((0, 1) if k % 2 == 0 else (2, 3))
    else:
        want = rng.choice([c for c in range(COLS) if c != prev])
    same_ok = mode in ("stair", "jack")
    if want in avoid or (want == prev and not same_ok):
        options = [c for c in free if c != prev] or free
        want = min(options, key=lambda c: abs(c - want) + rng.random() * 0.5)
    return want

def p_series(lens, mech=None, contours=("walk", "trill", "zig", "step", "stair", "free"), step=None):
    """Series of N tiles (N from lens), one per row, then one empty row.
    mech: probabilities of double, hold, charge, jump, slide for each row, and
    of a foul in the empty row after the series. step: beats per row (0.5 =
    two tiles per beat, the fast rows of the later phases). Returns a maker
    make(rng, start, count, out) -> next free beat, writing `count` series."""
    mech = mech or {}
    fixed = step
    def make(rng, s, count, out):
        step = fixed or PHASE_STEP[0]
        b = float(s)
        for _ in range(count):
            size = rng.randint(*lens)
            mode = rng.choice(contours)
            busy = {}  # column -> beat when its long note ends
            prev = None
            last_end = b
            # every mechanic of the maker shows up at least once per series
            kinds = [k for k in ("double", "hold", "charge", "jump", "slide") if mech.get(k, 0.0) > 0.0]
            spots = rng.sample(range(1, max(2, size - 3)), min(len(kinds), max(1, size - 4)))
            forced = dict(zip(spots, kinds))
            carry = []  # forced mechanics that did not fit their row: they move on to the next rows
            switch = rng.randint(4, 7)
            for j in range(size):
                if j == switch:  # a new figure every 4-7 rows: long series never loop
                    mode = rng.choice([c for c in contours if c != mode] or contours)
                    switch += rng.randint(4, 7)
                t = b + j * step
                avoid = {c for c, u in busy.items() if u > t - 0.01}
                long_on = any(u > t + 0.01 for u in busy.values())
                side = next_side(rng, mode, prev, j, avoid)
                r = rng.random()
                acc = 0.0
                kind = "tap"
                for name in ("double", "hold", "charge", "jump", "slide"):
                    acc += mech.get(name, 0.0)
                    if r < acc:
                        kind = name
                        break
                want = forced.pop(j, None) or (carry.pop(0) if carry else None)
                if want: kind = want
                room = size - 1 - j  # rows left in the series after this one
                if kind in LONGS and (long_on or room * step < 2.0 or room < 3 or j == 0): kind = "tap"
                if kind == "double" and long_on: kind = "tap"
                x = n(t, side)
                if step != ROW: x["r"] = step
                if kind in LONGS:
                    lane = rng.choice([c for c in OUTER if c not in avoid] or [-1])
                    if lane < 0: kind = "tap"
                    else: side = lane
                if kind == "double":
                    mates = [c for c in range(COLS) if c != side and c not in avoid]
                    if mates:
                        for c in (side, rng.choice(mates)):
                            d = n(t, c, "double")
                            if step != ROW: d["r"] = step
                            out.append(d)
                        prev = side
                        last_end = t
                        continue
                if want and want != kind:
                    carry.insert(0, want)
                    want = None
                if kind == "hold":
                    length = float(min(rng.choice((2, 3)), int(room * step))) * ROW
                    x = n(t, side, "hold", length)
                    busy[side] = t + length
                elif kind == "charge":
                    length = float(min(rng.choice((2, 3)), int(room * step))) * ROW
                    x = n(t, side, "charge", length)
                    busy[side] = t + length
                elif kind == "slide":
                    to = 1 if side == 0 else 2
                    if to in avoid: x = n(t, side)
                    else:
                        x = n(t, side, "slide", 2.0 * ROW)
                        if step != ROW: x["r"] = step
                        x["to"] = to; x["shift"] = 1.0 * ROW
                        busy[side] = t + 2.0 * ROW; busy[to] = t + 2.0 * ROW
                elif kind == "jump":
                    froms = [c for c in (side - 1, side + 1) if 0 <= c < COLS and c not in avoid]
                    if froms:
                        x["jump"] = True
                        x["from"] = rng.choice(froms)
                if want and (x["type"] if want != "jump" else ("jump" if x.get("jump") else "tap")) != want:
                    carry.insert(0, want)
                if step != ROW: x["r"] = step
                out.append(x)
                prev = side
                last_end = max(last_end, t + x.get("len", 0.0))
            # a foul (do not touch) sits in the empty row after the series
            if mech.get("foul", 0.0) and rng.random() < mech["foul"]:
                fb = last_end + ROW
                out.append(n(fb, rng.choice([c for c in range(COLS) if c != prev]), "foul"))
            b = last_end + REST * ROW
        return b
    return make

def p_finale(makers, count):
    """Finale: `count` series taken in turn from makers, then the final double
    shot in the two outer columns, attached to the last series."""
    def make(rng, s, _count, out):
        b = s
        for i in range(count):
            b = makers[i % len(makers)](rng, b, 1, out)
        shot = b - REST * ROW + ROW
        out.append(n(shot, 0, "shot")); out.append(n(shot, 3, "shot"))
        return shot + REST * ROW
    return make

def p_left_finish(lens):
    """Chapter 00: series, then the left-foot shot (a charge) closes the last one."""
    inner = p_series(lens, contours=("walk", "step"))
    def make(rng, s, count, out):
        b = inner(rng, s, count, out)
        at = b - REST * ROW + ROW
        out.append(n(at, 0, "charge", 2.0 * ROW))
        return at + 2.0 * ROW + REST * ROW
    return make

# ---------- post passes ----------
def doubles(rng, notes, low, prob):
    """Egoist and World Class: some single tiles become doubles (a second tile
    in the same row), never while a long note is held."""
    rows = {}
    for x in notes: rows.setdefault(round(x["b"], 3), []).append(x)
    extra = []
    for b, group in sorted(rows.items()):
        if len(group) != 1: continue
        x = group[0]
        if x["type"] != "tap" or x.get("jump") or x.get("late") or "series" not in x: continue
        if rng.random() > prob: continue
        held = [y for y in notes if y["type"] in LONGS and y["b"] < b - 0.01 and y["b"] + y["len"] > b - 0.01]
        if held: continue
        near = {y["side"] for y in notes if abs(y["b"] - b) < 0.99}
        mates = [c for c in range(COLS) if c != x["side"] and c not in near]
        if not mates: continue
        # a plain second tile: the game turns two tiles of one row into a double
        extra.append(dict(n(b, rng.choice(mates), low=low), series=x["series"]))
    return notes + extra

def two_fingers(notes):
    """True when no moment needs more than two fingers: notes starting together
    plus long notes still held at that moment."""
    longs = [x for x in notes if x["type"] in LONGS]
    for b in sorted({round(x["b"], 3) for x in notes if x["type"] != "foul"}):
        starting = [x for x in notes if abs(x["b"] - b) < 0.01 and x["type"] != "foul"]
        held = [y for y in longs if y["b"] < b - 0.01 and y["b"] + y["len"] > b + 0.01]
        if len(starting) + len(held) > 2: return False
        if any(y["type"] in LONGS for y in starting) and held: return False
    return True

def easy_cut(notes):
    """Facile plays the first EASY_SHARE of each series (by rows)."""
    rows = {}
    for x in notes:
        if "series" in x: rows.setdefault(x["series"], set()).add(round(x["b"], 3))
    for x in notes:
        if "series" not in x: continue
        beats = sorted(rows[x["series"]])
        keep = max(3, math.ceil(len(beats) * EASY_SHARE))
        if beats.index(round(x["b"], 3)) >= keep: x["min"] = max(1, x.get("min", 0))

def mark_series(notes):
    """Series = notes with no pause longer than SERIES_GAP beats (long notes keep
    the series open until they end). Fouls are never part of a series."""
    sid, active = -1, -99.0
    for x in sorted(notes, key=lambda x: x["b"]):
        x.pop("series", None)
        if x["type"] == "foul": continue
        if x["b"] - active > SERIES_GAP: sid += 1
        x["series"] = sid
        active = max(active, x["b"] + (x.get("len", 0.0) if x["type"] in LONGS else 0.0))
    return notes

def build(spec):
    rng = random.Random(spec["seed"])
    notes, phases, bosses = [], [], []
    b = 0.0
    for ph in spec["phases"]:
        phases.append({"b": b, "name": ph["name"], "intro": ph["intro"], "scroll": spec["scroll"]})
        start = b + GAP * ROW
        chunk = []
        PHASE_STEP[0] = ph.get("step", 1.0)
        end = ph["make"](rng, start, ph.get("series", 1), chunk)
        if ph.get("boss"): bosses.append([start, end])
        if ph.get("mark"):
            lanes = int(ph["mark"]) if not isinstance(ph["mark"], bool) else 1
            for x in chunk:
                k = int((x["b"] - start) // 8)
                covered = [(k + j) % COLS for j in range(lanes)]
                if x["side"] in covered and x["type"] not in ("shot",) + LONGS: x["late"] = True
        notes += chunk
        b = end - REST * ROW + ROW  # the next phase's empty rows follow the last series
        b = math.ceil(b / 4.0 - 0.001) * 4.0  # phases start on a bar: the music changes section with them
    notes = sorted(notes, key=lambda x: (x["b"], x["side"]))
    mark_series(notes)
    notes = doubles(rng, notes, 2, spec.get("egoist", 0.12))
    notes = doubles(rng, notes, 3, spec.get("world", 0.12))
    notes = sorted(notes, key=lambda x: (x["b"], x["side"]))
    mark_series(notes)
    easy_cut(notes)
    assert two_fingers(notes), spec["id"] + ": a moment needs three fingers"
    merged = []
    for r in bosses:
        if merged and abs(merged[-1][1] - r[0]) <= GAP + REST: merged[-1][1] = r[1]
        else: merged.append(r)
    return notes, phases, b, merged

# ---------- stars: a simulated player per level ----------
PLAYERS = [(0.045, 0.55), (0.018, 0.72), (0.005, 0.86)]  # (miss rate, share of PERFETTO) for 1, 2, 3 stars

def simulate(notes, miss, perfect, rng, spb):
    """Score of one run, with the scoring of rhythm.gd: base points times the
    combo multiplier (x2 in Flow), double/shot/charge/series bonuses and the
    duel bar. miss = 0 gives the perfect score."""
    st = {"pts": 0, "combo": 0, "flow": 0.0, "flow_end": -1.0, "duel": 0.5}
    def mult(now):
        return min(4, 1 + st["combo"] // 10) * (2 if now < st["flow_end"] else 1)
    def duel(now, amount):
        st["duel"] = min(1.0, max(0.0, st["duel"] + amount))
        if st["duel"] >= 1.0:
            st["pts"] += 1000 * mult(now); st["duel"] = 0.45
    def success(now, base):
        st["combo"] += 1
        st["pts"] += base * mult(now)
        if now >= st["flow_end"]:
            st["flow"] = min(1.0, st["flow"] + 0.035)
            if st["flow"] >= 1.0: st["flow_end"] = now + 8.0; st["flow"] = 0.0
        duel(now, 0.06 if base >= 300 else 0.04)
    def fail(now):
        st["combo"] = 0
        if now >= st["flow_end"]: st["flow"] = max(0.0, st["flow"] - 0.15)
        duel(now, -0.08)
    rows, left, broken = {}, {}, set()
    for x in notes:
        rows[round(x["b"], 3)] = rows.get(round(x["b"], 3), 0) + 1
        if "series" in x: left[x["series"]] = left.get(x["series"], 0) + 1
    hit_rows = {}
    for x in sorted(notes, key=lambda x: (x["b"], x["side"])):
        now = x["b"] * spb
        if x["type"] == "foul":
            success(now, 100)
            continue
        sid = x.get("series", -1)
        if rng.random() < miss:
            broken.add(sid)
            fail(now)
            continue
        good = rng.random() >= perfect
        base = 150 if good else 300
        if x["type"] == "charge": base = 350 if good else 700
        key = round(x["b"], 3)
        hit_rows[key] = hit_rows.get(key, 0) + 1
        if rows[key] == 2 and hit_rows[key] == 2: base += 600 if x["type"] == "shot" else 200
        left[sid] = left.get(sid, 1) - 1
        if left[sid] == 0 and sid not in broken: base += 60 * sum(1 for y in notes if y.get("series") == sid)
        success(now, base)
    return st["pts"]

def calibrate(notes, spec):
    """Star thresholds per level as shares of the perfect score: 75% of the
    simulated players of each kind reach their star."""
    rng = random.Random(spec["seed"] * 7 + 1)
    spb = 60.0 / spec["bpm"]
    table = []
    for lv in range(4):
        sub = [x for x in notes if x.get("min", 0) <= lv]
        best = simulate(sub, 0.0, 1.0, rng, spb)
        row = []
        for miss, perfect in PLAYERS:
            runs = sorted(simulate(sub, miss, perfect, rng, spb) / best for _ in range(200))
            row.append(int(runs[len(runs) // 4] * 100) / 100.0)  # 75% of such runs make it
        row = [max(0.15, row[0]), max(row[0] + 0.05, row[1]), max(row[1] + 0.05, row[2])]
        table.append([round(min(v, 0.95), 2) for v in row])
    return table

# ---------- tracks ----------
S = p_series

def M(**kw): return kw

EASY = ("walk", "trill", "step", "stair")
MID = ("walk", "trill", "zig", "step", "stair", "free")
HARD = ("zig", "step", "stair", "free", "wide", "jack", "trill")
RIN = ("wide", "jack", "zig", "free", "wide", "stair")

CHARTS = [
 {"id": "ch01_varchi", "seed": 101, "chapter": 1, "title": "Cap. 01 · Tre varchi", "place": "gabbia", "tint": "2f7bff",
  "rival": "rin", "rival_pose": "cold", "bpm": 104, "scroll": 1.45, "scroll_end": 1.1, "duel_label": "Varco superato",
  "subtitle": "Rin legge le tue abitudini. Supera i varchi a tempo.",
  "win_text": "Tre varchi superati", "lose_text": "Rin ti ha letto. Riprova",
  "challenge": {"type": "no_miss"},
  "phases": [
   {"name": "Gabbia", "intro": "Tocca le tessere in ordine, una per riga. Serie da 18: un errore e la serie è persa.", "series": 2, "make": S((18, 18), contours=EASY)},
   {"name": "Scatto", "intro": "Tessera lunga che gira: tieni premuto e scivola nella colonna accanto.", "series": 2, "make": S((18, 20), M(slide=0.06), EASY)},
   {"name": "Marcatura", "intro": "Rin copre una colonna: le tessere lì compaiono all'ultimo.", "series": 2, "make": S((18, 21), contours=MID), "mark": True},
   {"name": "Serie", "intro": "Serie da 21. Rin ti ruba la combo.", "series": 2, "make": S((20, 21), contours=MID), "boss": True},
   {"step": 0.5, "name": "Doppio", "intro": "Due tessere nella stessa riga: tocca le due colonne.", "series": 2, "make": S((20, 23), M(double=0.1), MID), "boss": True},
   {"step": 0.5, "name": "Tiro", "intro": "Tutto insieme. Chiudi con il tiro: colonne esterne insieme.", "series": 3, "make": p_finale([S((21, 23), M(slide=0.06), MID), S((21, 23), M(double=0.12), MID), S((23, 23), M(double=0.08), MID)], 3), "mark": True}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo", "tint": "ff8a2f",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 112, "scroll": 1.35, "scroll_end": 1.0, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore e cambia lato. Serie da 30-38.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "challenge": {"type": "combo", "value": 60},
  "phases": [
   {"name": "Conduzione", "intro": "Porti palla: tessera lunga nelle colonne esterne = tieni premuto fino alla fine.", "series": 1, "make": S((30, 32), M(hold=0.07), MID)},
   {"name": "Cambio di lato", "intro": "La tessera lunga gira: scivola col pollice nella colonna accanto.", "series": 1, "make": S((30, 33), M(slide=0.06), MID)},
   {"step": 0.5, "name": "Falli", "intro": "Barou entra duro: non toccare i FALLI rossi.", "series": 2, "make": S((30, 33), M(foul=0.9), MID)},
   {"step": 0.5, "name": "Doppio", "intro": "Due colonne nella stessa riga, anche lontane.", "series": 1, "make": S((32, 35), M(double=0.1), MID)},
   {"step": 0.5, "name": "Muro", "intro": "Il difensore chiude: la tessera cambia colonna all'ultimo.", "series": 1, "make": S((33, 36), M(jump=0.1), MID)},
   {"step": 0.5, "name": "Tiro", "intro": "Serie da 38, tutto insieme. Chiudi con il tiro.", "series": 3, "make": p_finale([S((35, 38), M(hold=0.06, double=0.06), MID), S((35, 38), M(slide=0.05, foul=0.9), MID), S((36, 38), M(double=0.08, jump=0.08), HARD)], 3)}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel", "tint": "c43bff",
  "rival": "isagi", "rival_pose": "focused", "bpm": 96, "scroll": 1.3, "scroll_end": 0.95, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito: serie da 33-38.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "challenge": {"type": "perfect", "value": 0.75},
  "phases": [
   {"name": "Battito", "intro": "Serie lunghe a passo regolare: conta e non fermarti.", "series": 1, "make": S((33, 33), contours=("walk", "stair", "trill"))},
   {"step": 0.5, "name": "Respiro", "intro": "Tessere lunghe ai lati: tieni premuto e intanto tocca le altre.", "series": 1, "make": S((33, 35), M(hold=0.08), MID)},
   {"step": 0.5, "name": "Sangue freddo", "intro": "Tiro caricato nelle colonne esterne: tieni premuto e lascia sul cerchio d'oro.", "series": 1, "make": S((33, 36), M(charge=0.07), MID)},
   {"step": 0.5, "name": "Rumore", "intro": "Il pubblico copre una colonna: le tessere lì arrivano all'ultimo.", "series": 1, "make": S((35, 36), contours=MID), "mark": True},
   {"step": 0.5, "name": "Cuore a mille", "intro": "Serie da 38 con doppie e scatti.", "series": 1, "make": S((36, 38), M(double=0.08, slide=0.05), HARD)},
   {"step": 0.5, "name": "In campo", "intro": "Tutto insieme: battito, respiro, tiro caricato.", "series": 3, "make": p_finale([S((36, 38), M(hold=0.08, slide=0.05), MID), S((36, 38), M(charge=0.07), HARD), S((38, 38), M(double=0.1), HARD)], 3), "mark": True}]},
]

STORY = [
 {"id": "ch00_replay", "seed": 1, "chapter": 0, "title": "Cap. 00 · Il replay", "place": "campetto", "tint": "33d17a",
  "rival": "isagi", "rival_pose": "focused", "bpm": 92, "scroll": 1.6, "scroll_end": 1.3, "duel_label": "Azione rivista",
  "subtitle": "Rivedi l'ultimo gol del sabato, a tempo.", "win_text": "Il gol è tuo", "lose_text": "Riguarda il replay",
  "challenge": {"type": "combo", "value": 30},
  "phases": [
   {"name": "Tocco", "intro": "Quattro colonne. Tocca le tessere in ordine, una per riga. Non toccare a vuoto.", "series": 2, "make": S((15, 15), contours=("walk", "step"))},
   {"name": "Ritmo", "intro": "Serie da 15-18 tessere. Combo e Flow salgono se non sbagli.", "series": 3, "make": S((15, 18), contours=EASY)},
   {"name": "Sinistro", "intro": "Il gol del sabato: carica il sinistro tenendo premuto e lascia sul cerchio d'oro.", "series": 2, "make": p_left_finish((17, 18))}]},
 {"id": "ch02_terzo_uomo", "seed": 202, "chapter": 2, "title": "Cap. 02 · Il terzo uomo", "place": "campo", "tint": "ffd23f",
  "rival": "bachira", "rival_pose": "playful", "bpm": 108, "scroll": 1.4, "scroll_end": 1.05, "duel_label": "Uno-due riuscito",
  "subtitle": "Bachira dribbla, tu lo segui. Il terzo uomo arriva a tempo.", "win_text": "Il terzo uomo c'è", "lose_text": "Bachira ti aspetta ancora",
  "challenge": {"type": "combo", "value": 40},
  "phases": [
   {"name": "Uno-due", "intro": "Passaggi corti con Bachira: serie da 20.", "series": 2, "make": S((20, 20), contours=("trill", "walk"))},
   {"name": "Scatto", "intro": "Il mostro di Bachira: tieni premuto e scivola nella colonna accanto.", "series": 2, "make": S((20, 21), M(slide=0.06), EASY)},
   {"name": "Tiro caricato", "intro": "Bachira ti serve: carica nelle colonne esterne e lascia sul cerchio d'oro.", "series": 2, "make": S((20, 21), M(charge=0.06), MID)},
   {"step": 0.5, "name": "Serie", "intro": "Passaggi di prima: serie da 23, un errore e la serie è persa.", "series": 2, "make": S((21, 23), contours=MID)},
   {"step": 0.5, "name": "Terzo uomo", "intro": "Tutto insieme. Chiudi con il tiro.", "series": 3, "make": p_finale([S((23, 23), M(slide=0.05), MID), S((23, 23), M(charge=0.06), MID), S((23, 23), M(double=0.1), MID)], 3)}]},
 {"id": "ch04_punto_cieco", "seed": 404, "chapter": 4, "title": "Cap. 04 · Punto cieco", "place": "campo", "tint": "3fe0d0",
  "rival": "isagi", "rival_pose": "thinking", "bpm": 108, "scroll": 1.3, "scroll_end": 0.98, "duel_label": "Smarcato",
  "subtitle": "Sparisci dal campo visivo del difensore. Serie da 30-38.", "win_text": "Sei nel punto cieco", "lose_text": "Ti hanno visto",
  "challenge": {"type": "perfect", "value": 0.7},
  "phases": [
   {"name": "Lettura", "intro": "Il difensore guarda la palla: tu leggi le colonne.", "series": 1, "make": S((30, 33), contours=MID)},
   {"name": "Punto cieco", "intro": "Due colonne coperte: le tessere lì compaiono all'ultimo.", "series": 1, "make": S((32, 33), contours=MID), "mark": 2},
   {"step": 0.5, "name": "Tiro nascosto", "intro": "Carica il tiro nelle colonne esterne. Le altre tessere arrivano tardi.", "series": 1, "make": S((32, 35), M(charge=0.07), MID), "mark": True},
   {"step": 0.5, "name": "Muro", "intro": "Il difensore chiude: la tessera cambia colonna all'ultimo.", "series": 1, "make": S((33, 36), M(jump=0.1), MID)},
   {"step": 0.5, "name": "Smarcamento", "intro": "Serie da 38, tutto insieme. Chiudi con il tiro.", "series": 3, "make": p_finale([S((35, 38), contours=HARD), S((35, 38), M(charge=0.07), MID), S((36, 38), M(jump=0.08, double=0.07), HARD)], 3), "mark": True}]},
 {"id": "ch06_munchen", "seed": 611, "chapter": 6, "title": "Cap. 06 · Provino Bastard München", "place": "stadio", "tint": "e8304a",
  "rival": "noa", "rival_pose": "neutral", "bpm": 116, "scroll": 1.2, "scroll_end": 0.9, "duel_label": "Finalizzazione razionale",
  "subtitle": "Noa vuole precisione: serie da 45 e ogni colpo al momento giusto.", "win_text": "Provino superato", "lose_text": "Noa scuote la testa",
  "challenge": {"type": "perfect", "value": 0.75},
  "phases": [
   {"name": "Precisione", "intro": "Serie da 45: conta, non indovinare.", "series": 1, "make": S((45, 47), contours=HARD)},
   {"step": 0.5, "name": "Tiro caricato", "intro": "Noa vuole il colpo perfetto: carica e lascia sul cerchio d'oro.", "series": 1, "make": S((45, 48), M(charge=0.06), HARD)},
   {"step": 0.5, "name": "Serie", "intro": "Combinazioni razionali: serie da 48.", "series": 1, "make": S((47, 48), M(double=0.08), HARD)},
   {"step": 0.5, "name": "Finalizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "series": 2, "make": p_finale([S((48, 50), M(charge=0.06), HARD), S((48, 50), M(double=0.1), HARD)], 2)}]},
 {"id": "ch06_manshine", "seed": 612, "chapter": 6, "title": "Cap. 06 · Provino Manshine City", "place": "palestra", "tint": "5fd0ff",
  "rival": "prince", "rival_pose": "neutral", "bpm": 120, "scroll": 1.2, "scroll_end": 0.9, "duel_label": "Resistenza",
  "subtitle": "Chris Prince misura il fiato: serie da 45 e uno sprint finale.", "win_text": "Provino superato", "lose_text": "Ti manca il fiato",
  "challenge": {"type": "combo", "value": 70},
  "phases": [
   {"name": "Raffiche", "intro": "Le quattro colonne in fila: serie da 45.", "series": 1, "make": S((45, 45), contours=("walk", "stair", "zig"))},
   {"step": 0.5, "name": "Lunghe", "intro": "Tessere lunghe ai lati: tieni premuto e intanto colpisci con l'altro pollice.", "series": 1, "make": S((45, 47), M(hold=0.08), MID)},
   {"step": 0.5, "name": "Sprint", "intro": "Doppie e scatti: non mollare.", "series": 1, "make": S((47, 48), M(double=0.08, slide=0.05), HARD)},
   {"step": 0.5, "name": "Ultimo respiro", "intro": "Tutto insieme. Chiudi con il tiro.", "series": 2, "make": p_finale([S((48, 50), M(hold=0.07, double=0.06), HARD), S((48, 50), contours=("walk", "stair", "wide"))], 2)}]},
 {"id": "ch06_barcha", "seed": 613, "chapter": 6, "title": "Cap. 06 · Provino FC Barcha", "place": "campo", "tint": "b23bff",
  "rival": "lavinho", "rival_pose": "neutral", "bpm": 112, "scroll": 1.2, "scroll_end": 0.9, "duel_label": "Creatività",
  "subtitle": "Lavinho vuole fantasia: doppie, scatti e muri.", "win_text": "Provino superato", "lose_text": "Lavinho si annoia",
  "challenge": {"type": "combo", "value": 60},
  "phases": [
   {"name": "Doppio", "intro": "Due colonne nella stessa riga, in qualsiasi coppia.", "series": 1, "make": S((45, 47), M(double=0.12), MID)},
   {"step": 0.5, "name": "Scatto", "intro": "La tessera lunga gira: scivola nella colonna accanto.", "series": 1, "make": S((45, 47), M(slide=0.06), HARD)},
   {"step": 0.5, "name": "Muro", "intro": "La tessera cambia colonna all'ultimo.", "series": 1, "make": S((47, 48), M(jump=0.1), HARD)},
   {"step": 0.5, "name": "Fantasia", "intro": "Tutto insieme, a fantasia. Chiudi con il tiro.", "series": 2, "make": p_finale([S((48, 50), M(double=0.1, slide=0.05), HARD), S((48, 50), M(jump=0.1), HARD)], 2)}]},
 {"id": "ch06_ubers", "seed": 614, "chapter": 6, "title": "Cap. 06 · Provino Ubers", "place": "sala_video", "tint": "9aa7b8",
  "rival": "snuffy", "rival_pose": "neutral", "bpm": 104, "scroll": 1.2, "scroll_end": 0.9, "duel_label": "Tattica",
  "subtitle": "Snuffy cambia il sistema: colonne coperte e falli tattici.", "win_text": "Provino superato", "lose_text": "Il sistema ti ha chiuso",
  "challenge": {"type": "perfect", "value": 0.7},
  "phases": [
   {"name": "Sistema", "intro": "Una colonna è coperta: le tessere lì compaiono tardi.", "series": 1, "make": S((45, 47), contours=MID), "mark": True},
   {"step": 0.5, "name": "Pressing", "intro": "Due colonne coperte e qualche fallo: non toccare i rossi.", "series": 2, "make": S((45, 47), M(foul=0.9), MID), "mark": 2},
   {"step": 0.5, "name": "Organizzazione", "intro": "Serie da 50, tutto insieme. Chiudi con il tiro.", "series": 2, "make": p_finale([S((48, 50), M(charge=0.06, foul=0.9), HARD), S((48, 50), M(double=0.08), HARD)], 2), "mark": True}]},
 {"id": "ch06_paris", "seed": 615, "chapter": 6, "title": "Cap. 06 · Provino Paris X Gen", "place": "arena", "tint": "ff4fa0",
  "rival": "loki", "rival_pose": "neutral", "bpm": 118, "scroll": 1.2, "scroll_end": 0.9, "duel_label": "Talento",
  "subtitle": "Loki è il più veloce: falli e serie lunghe.", "win_text": "Provino superato", "lose_text": "Loki è già lontano",
  "challenge": {"type": "combo", "value": 60},
  "phases": [
   {"name": "Falli", "intro": "Non toccare i FALLI rossi.", "series": 2, "make": S((45, 47), M(foul=0.9), HARD)},
   {"step": 0.5, "name": "Serie", "intro": "Loki ti sfida: se sbagli ti ruba la combo.", "series": 1, "make": S((47, 48), contours=HARD), "boss": True},
   {"step": 0.5, "name": "Competizione", "intro": "Tutto insieme. Chiudi con il tiro.", "series": 2, "make": p_finale([S((48, 50), M(foul=0.9, double=0.06), HARD), S((48, 50), M(slide=0.05), HARD)], 2), "boss": True}]},
 {"id": "ch06_kaiser", "seed": 616, "chapter": 6, "title": "Cap. 06 · Kaiser", "place": "stadio", "tint": "4a6bff",
  "rival": "kaiser", "rival_pose": "neutral", "bpm": 124, "scroll": 1.15, "scroll_end": 0.85, "duel_label": "Kaiser Impact",
  "subtitle": "Kaiser ti ruba la combo a ogni errore. Serie da 48-53.", "win_text": "Hai retto il Kaiser Impact", "lose_text": "Kaiser ride",
  "challenge": {"type": "no_miss"},
  "phases": [
   {"name": "Impatto", "intro": "Kaiser carica il tiro: anche tu, nelle colonne esterne. A ogni errore ti ruba la combo.", "series": 1, "make": S((48, 50), M(charge=0.07), HARD), "boss": True},
   {"step": 0.5, "name": "Pressione", "intro": "Serie da 50 e falli.", "series": 1, "make": S((48, 51), M(foul=0.9), HARD), "boss": True},
   {"step": 0.5, "name": "Metamorfosi", "intro": "Muro, doppie e scatti.", "series": 1, "make": S((50, 51), M(jump=0.07, double=0.07, slide=0.04), HARD), "boss": True},
   {"step": 0.5, "name": "Kaiser Impact", "intro": "Serie da 53. Chiudi con il tiro.", "series": 3, "make": p_finale([S((50, 53), M(charge=0.06), HARD), S((51, 53), M(double=0.08, foul=0.9), HARD), S((51, 53), M(jump=0.08), HARD)], 3), "boss": True}]},
 {"id": "ch07_settimo", "seed": 707, "chapter": 7, "title": "Cap. 07 · Il settimo", "place": "stadio", "tint": "ffffff",
  "rival": "rin", "rival_pose": "cold", "bpm": 124, "scroll": 1.1, "scroll_end": 0.8, "duel_label": "Ego",
  "subtitle": "Il finale. Solo World Class: ogni capitolo torna, tutto insieme.", "win_text": "Sei l'egoista numero 7", "lose_text": "Non ancora",
  "challenge": {"type": "no_miss"}, "egoist": 0.15, "world": 0.15,
  "phases": [
   {"name": "Il campo", "intro": "Il campo è tuo. Serie da 50: ogni riga è diversa.", "series": 1, "make": S((50, 51), contours=RIN)},
   {"step": 0.5, "name": "Tiri e falli", "intro": "Tiri caricati tra i falli rossi.", "series": 1, "make": S((50, 51), M(charge=0.07, foul=0.9), RIN)},
   {"step": 0.5, "name": "Bachira", "intro": "Bachira torna: scatti da una colonna all'altra.", "series": 1, "make": S((51, 53), M(slide=0.07), RIN)},
   {"step": 0.5, "name": "Rin", "intro": "Rin ti ruba la combo se sbagli. Serie da 53.", "series": 1, "make": S((53, 53), M(double=0.08), RIN), "boss": True},
   {"step": 0.5, "name": "Punto cieco", "intro": "Le tessere compaiono tardi e cambiano colonna.", "series": 1, "make": S((51, 53), M(jump=0.1), RIN), "mark": True},
   {"step": 0.5, "name": "Il settimo", "intro": "Tutto insieme. Chiudi con il tiro.", "series": 3, "make": p_finale([S((53, 53), M(slide=0.05, double=0.06), RIN), S((53, 53), M(charge=0.06, foul=0.9), RIN), S((53, 53), M(jump=0.08, double=0.06), RIN)], 3), "mark": True}]},
]

# Extra tracks (V9.15): outside the story, in Minigiochi > Ritmo and in the
# leaderboard. Harder than the story: two rows per beat from the first phase,
# faster songs and boards, longer series. Only quick tap combinations: single
# tiles and doubles (never more than two at once), no long notes, slides,
# jumps, covered columns or fouls.
FAST = ("roll", "alt", "trill", "zig", "wide", "jack", "free", "stair")
EXTRA = [
 {"id": "x1_contropiede", "seed": 901, "chapter": 8, "extra": True, "title": "Extra 1 · Contropiede", "place": "campo", "tint": "2fd6ff",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 132, "scroll": 1.0, "scroll_end": 0.78, "duel_label": "Ripartenza",
  "subtitle": "Livello extra. Ripartenza a tutta: due tessere per battito dall'inizio.", "win_text": "Contropiede chiuso", "lose_text": "Ti hanno ripreso",
  "challenge": {"type": "combo", "value": 80}, "egoist": 0.14, "world": 0.14,
  "phases": [
   {"step": 0.5, "name": "Ripartenza", "intro": "Due tessere per battito da subito. Serie da 40.", "series": 2, "make": S((40, 42), contours=("roll", "alt", "trill", "zig"))},
   {"step": 0.5, "name": "Doppio", "intro": "Doppie veloci: due colonne insieme, mai più di due.", "series": 2, "make": S((42, 44), M(double=0.12), FAST)},
   {"step": 0.5, "name": "Spazio", "intro": "Salti larghi tra le colonne.", "series": 2, "make": S((42, 45), M(double=0.08), ("wide", "zig", "alt", "free"))},
   {"step": 0.5, "name": "Porta", "intro": "Serie da 45. Chiudi con il tiro.", "series": 2, "make": p_finale([S((44, 45), M(double=0.1), FAST), S((45, 45), M(double=0.12), FAST)], 2)}]},
 {"id": "x2_tiki_taka", "seed": 902, "chapter": 8, "extra": True, "title": "Extra 2 · Tiki-taka", "place": "palestra", "tint": "7dff5f",
  "rival": "bachira", "rival_pose": "playful", "bpm": 138, "scroll": 0.98, "scroll_end": 0.76, "duel_label": "Uno-due",
  "subtitle": "Livello extra. Passaggi di prima: trilli, ripetute e doppie.", "win_text": "Palla mai persa", "lose_text": "Bachira ti ha rubato palla",
  "challenge": {"type": "perfect", "value": 0.7}, "egoist": 0.15, "world": 0.15,
  "phases": [
   {"step": 0.5, "name": "Di prima", "intro": "Trilli tra due colonne: alterna i pollici.", "series": 2, "make": S((42, 44), contours=("trill", "alt", "roll"))},
   {"step": 0.5, "name": "Ripetute", "intro": "La stessa colonna due volte di fila, poi via.", "series": 2, "make": S((44, 46), M(double=0.08), ("jack", "trill", "alt", "zig"))},
   {"step": 0.5, "name": "Triangoli", "intro": "Doppie e trilli insieme.", "series": 2, "make": S((45, 47), M(double=0.14), FAST)},
   {"step": 0.5, "name": "Tiki-taka", "intro": "Serie da 48. Chiudi con il tiro.", "series": 2, "make": p_finale([S((46, 48), M(double=0.12), FAST), S((48, 48), M(double=0.12), ("jack", "trill", "wide", "roll"))], 2)}]},
 {"id": "x3_raffica", "seed": 903, "chapter": 8, "extra": True, "title": "Extra 3 · Raffica", "place": "arena", "tint": "ff5f3a",
  "rival": "kaiser", "rival_pose": "neutral", "bpm": 144, "scroll": 0.95, "scroll_end": 0.74, "duel_label": "Raffica",
  "subtitle": "Livello extra. Kaiser tira a raffica: serie da 48-52.", "win_text": "Raffica respinta", "lose_text": "Kaiser ride",
  "challenge": {"type": "combo", "value": 100}, "egoist": 0.16, "world": 0.16,
  "phases": [
   {"step": 0.5, "name": "Impact", "intro": "Spazzate da una parte all'altra.", "series": 2, "make": S((46, 48), contours=("roll", "stair", "zig", "alt"))},
   {"step": 0.5, "name": "Doppio", "intro": "Doppie fitte, anche lontane.", "series": 2, "make": S((48, 50), M(double=0.15), FAST)},
   {"step": 0.5, "name": "Kaiser", "intro": "Kaiser ti ruba la combo se sbagli.", "series": 2, "make": S((48, 50), M(double=0.1), FAST), "boss": True},
   {"step": 0.5, "name": "Raffica", "intro": "Serie da 52. Chiudi con il tiro.", "series": 2, "make": p_finale([S((50, 52), M(double=0.14), FAST), S((52, 52), M(double=0.12), FAST)], 2), "boss": True}]},
 {"id": "x4_ego_assoluto", "seed": 904, "chapter": 8, "extra": True, "title": "Extra 4 · Ego assoluto", "place": "stadio", "tint": "ffd23f",
  "rival": "rin", "rival_pose": "cold", "bpm": 150, "scroll": 0.92, "scroll_end": 0.72, "duel_label": "Ego",
  "subtitle": "Livello extra, il più difficile. Tutto veloce, serie da 52-56.", "win_text": "Ego assoluto", "lose_text": "Non ancora",
  "challenge": {"type": "no_miss"}, "egoist": 0.17, "world": 0.17,
  "phases": [
   {"step": 0.5, "name": "Visione", "intro": "Serie da 52: ogni riga è diversa.", "series": 2, "make": S((52, 53), M(double=0.08), FAST)},
   {"step": 0.5, "name": "Doppio", "intro": "Doppie a raffica: due pollici, mai di più.", "series": 2, "make": S((52, 54), M(double=0.16), FAST)},
   {"step": 0.5, "name": "Rin", "intro": "Rin ti ruba la combo se sbagli.", "series": 2, "make": S((53, 55), M(double=0.12), ("wide", "jack", "zig", "free", "roll")), "boss": True},
   {"step": 0.5, "name": "Ego", "intro": "Serie da 56. Chiudi con il tiro.", "series": 3, "make": p_finale([S((54, 56), M(double=0.14), FAST), S((54, 56), M(double=0.12), FAST), S((56, 56), M(double=0.16), FAST)], 3), "boss": True}]},
]

def series_stats(notes, lv):
    sub = [x for x in notes if x.get("min", 0) <= lv and "series" in x]
    sizes = {}
    for x in sub: sizes[x["series"]] = sizes.get(x["series"], 0) + 1
    v = sorted(sizes.values())
    return (round(sum(v) / max(1, len(v)), 1), v[len(v) // 2] if v else 0, v[-1] if v else 0)

def write_chart(spec, music):
    notes, phases, end, bosses = build(spec)
    data = {k: v for k, v in spec.items() if k not in ("phases", "seed", "music", "egoist", "world", "boss")}
    data["music"] = "res://story/minigames/music/%s.ogg" % spec["id"]
    stars_lv = calibrate(notes, spec)
    data.update({"lead_in": 2.0, "offset": 0.0, "row": ROW, "stars_by": "score", "stars": stars_lv[1], "stars_lv": stars_lv, "columns": COLS, "phases": phases, "boss": bosses, "notes": notes})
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
    for spec in CHARTS + STORY + EXTRA:
        if only and spec["id"] not in only: continue
        write_chart(spec, music)
