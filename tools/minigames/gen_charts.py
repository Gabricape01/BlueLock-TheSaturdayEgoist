#!/usr/bin/env python3
"""Generates the three-column rhythm charts in story/minigames/charts/ and their
original backing tracks in story/minigames/music/ (deterministic).
The rhythm game is played in portrait with three columns: L (SX), C (CENTRO),
R (DX). Each chart is a list of phases; every phase introduces one mechanic and
the scroll gets a little quicker phase after phase. ONE BPM PER SONG: no tempo
changes. Notes are in beats; the game converts to seconds.
Note fields: b, side (L/C/R), type, len (beats, long notes), min (lowest level
that plays the note: 0 Facile, 1 Normale, 2 Egoist, 3 World Class), late
(covered column: the note appears late), chain (id: all notes of the chain
must be hit), jump + from (the note starts in column "from" and moves to its
side at the wall). Types: tap, hold (keep pressed), slide (long note that
crosses into the next column "to" at beat b + shift), charge (charged shot:
hold, release exactly at b + len), double (two columns together), shot (final
double), foul (do not touch). Phase fields: b, name, intro, scroll. Chart
"boss": beat ranges; "challenge": the third-star condition.
Difficulty: Facile plays only the notes on the beat, Normale adds the
half beats, Egoist and World Class add extra notes in a free column.
Run: python3 tools/minigames/gen_charts.py [--no-music] [id ...]"""
import json, os, random, sys
sys.path.insert(0, os.path.dirname(__file__))

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "story", "minigames", "charts")
MUSIC = os.path.join(ROOT, "story", "minigames", "music")
GAP = 4  # silent beats at the start of each phase, for the banner
COLS = "LCR"

def n(b, side, kind="tap", length=None, low=0):
    d = {"b": round(b, 3), "side": side, "type": kind}
    if length: d["len"] = length
    if low: d["min"] = low
    return d

def near(s):
    """Columns next to s."""
    return {"L": ["C"], "C": ["L", "R"], "R": ["C"]}[s]

def others(s): return [c for c in COLS if c != s]

def off_beat(b, s=0.0):
    return abs((b - s) - round(b - s)) > 0.01

def mark_low(x, s=0.0):
    """Facile keeps only the notes on the beat."""
    if x["type"] == "tap" and "chain" not in x and off_beat(x["b"], s) and not x.get("min"):
        x["min"] = 1
    return x

# ---------- rhythm cells over two beats ----------
CELLS = {
 "q": [0, 1], "h": [0], "e": [0, 0.5, 1, 1.5], "push": [0, 1, 1.5], "pick": [0.5, 1, 1.5],
 "dot": [0, 1.5], "off": [0.5, 1.5], "snap": [0, 0.5], "late": [1, 1.5], "rest": [],
}

def contour_sides(rng, mode, count, start):
    side, out, run = start, [], 0
    walk = ["L", "C", "R", "C"]
    k = walk.index(side) if side in walk else 0
    for j in range(count):
        if mode == "walk":
            k = (k + 1) % 4; side = walk[k]
        elif mode == "zig":
            side = "R" if side == "L" else "L" if side == "R" else rng.choice("LR")
            if rng.random() < 0.25: side = "C"
        elif mode == "step":
            side = rng.choice(near(side))
        elif mode == "jack":
            run += 1
            if run >= 2: side = rng.choice(others(side)); run = 0
        else:
            side = rng.choice(others(side))
        out.append(side)
    return out

def p_groove(vocab, foul=0.0, jump=0.0, hold=0.0, double=0.0, chain=0.0, contour="mix"):
    """8-beat phrases: motif A, answer B, A again, cadence C."""
    cells, weights = zip(*vocab)
    def make(rng, s, beats, out):
        b = s
        side = rng.choice(COLS)
        while b < s + beats - 3.9:
            A, B, C = (rng.choices(cells, weights)[0] for _ in range(3))
            plan = [A, B, A, C] if b < s + beats - 7.9 else [A, C]
            mode = contour if contour != "mix" else rng.choice(["walk", "zig", "step", "jack", "free"])
            times = [b + 2 * k + o for k, cell in enumerate(plan) for o in CELLS[cell]]
            sides = contour_sides(rng, mode, len(times), side)
            if sides: side = sides[-1]
            chain_span = set()
            chain_id = None
            if chain and rng.random() < chain and len(times) >= 4:
                chain_id = _chain_ids[0]; _chain_ids[0] += 1
                k0 = rng.randrange(0, max(1, len(times) - 3))
                chain_span = set(range(k0, k0 + rng.choice([3, 4])))
            special = False
            for j, t in enumerate(times):
                sd = sides[j]
                nxt = times[j + 1] if j + 1 < len(times) else b + 2 * len(plan)
                x = n(t, sd)
                if j in chain_span:
                    x["chain"] = chain_id
                elif double and not off_beat(t) and rng.random() < double:
                    a, c = rng.choice([("L", "C"), ("C", "R"), ("L", "R")])
                    out.append(n(t, a, "double")); out.append(n(t, c, "double")); continue
                elif not special and j > 0 and rng.random() < foul:
                    x["type"] = "foul"; special = True
                elif hold and nxt - t >= 1.0 and rng.random() < hold:
                    x["type"] = "hold"; x["len"] = min(2.0, nxt - t - 0.5)
                elif jump and rng.random() < jump:
                    x["jump"] = True; x["from"] = rng.choice(near(sd))
                else: special = False
                out.append(mark_low(x, 0.0))
            b += 2 * len(plan)
    return make

G = p_groove
V_BASIC = [("q", 4), ("h", 2), ("push", 2), ("dot", 1)]
V_DRIVE = [("q", 3), ("push", 3), ("e", 1), ("dot", 2), ("rest", 1)]
V_SYNC = [("dot", 3), ("off", 2), ("late", 2), ("pick", 1), ("q", 2), ("rest", 1)]
V_FAST = [("e", 2), ("push", 3), ("q", 2), ("snap", 1)]
V_WALK = [("q", 4), ("push", 2), ("h", 1)]

_chain_ids = [0]

def p_tutorial(rng, s, beats, out):
    b, k = s, 0
    walk = ["L", "C", "R", "C"]
    while b < s + beats - 0.01:
        out.append(n(b, walk[k % 4])); k += 1
        b += 2

def p_heart(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        out.append(n(b, "C")); out.append(n(b + 1, rng.choice("LR")))
        b += 2

def p_breath(rng, s, beats, out):
    b = s
    while b < s + beats - 3.9:
        side = rng.choice(COLS)
        out.append(n(b, side, "hold", 2.0))
        o = [c for c in COLS if c != side]
        out.append(n(b + 1, rng.choice(o), low=1))
        out.append(n(b + 3, rng.choice(o)))
        b += 4

def p_holds(rng, s, beats, out):
    """Hold in one column while the other two keep the beat."""
    b = s
    while b < s + beats - 3.9:
        side = rng.choice(COLS)
        o = others(side)
        out.append(n(b, side, "hold", rng.choice([2.0, 3.0])))
        out.append(n(b + 1, o[0])); out.append(n(b + 2, o[1]))
        out.append(n(b + 2.5, o[0], low=1))
        b += 4

def p_slides(length=2.0, busy=1):
    """Slide: a long note that crosses into the next column halfway."""
    def make(rng, s, beats, out):
        b = s
        while b < s + beats - 3.9:
            side = rng.choice(COLS)
            to = rng.choice(near(side))
            x = n(b, side, "slide", length); x["to"] = to; x["shift"] = length / 2
            out.append(x)
            free = [c for c in COLS if c not in (side, to)][0]
            out.append(n(b + 1, free, low=0 if busy >= 1 else 1))
            if busy >= 2: out.append(n(b + 1.5, free, low=1))
            out.append(n(b + 3, rng.choice(COLS)))
            b += 4
    return make

def p_doubles(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        if int(b - s) % 2 == 0:
            a, c = rng.choice([("L", "C"), ("C", "R"), ("L", "R")])
            out.append(n(b, a, "double")); out.append(n(b, c, "double"))
        else:
            out.append(n(b, rng.choice(COLS)))
            out.append(n(b + 0.5, rng.choice(COLS), low=1))
        b += 1

def p_charge(lens=(2.0, 3.0), offbeat=False, busy=1):
    """Charged shot: hold, let go on the marked beat. Another column keeps the beat."""
    def make(rng, s, beats, out):
        b = s
        while b < s + beats - 3.9:
            side = rng.choice(COLS)
            length = rng.choice(lens)
            if offbeat and rng.random() < 0.5: length -= 0.5
            out.append(n(b, side, "charge", length))
            o = others(side)
            k = 1.0
            while k < length + 0.01:
                out.append(n(b + k, o[int(k) % 2], low=0 if busy >= 1 or k == 1 else 1))
                if busy >= 2 and k + 0.5 < length: out.append(n(b + k + 0.5, o[(int(k) + 1) % 2], low=1))
                k += 1.0
            b += 4
    return make

def p_chain(rng, s, beats, out):
    b = s
    while b < s + beats - 3.9:
        cid = _chain_ids[0]; _chain_ids[0] += 1
        sides = contour_sides(rng, "walk", 4, rng.choice(COLS))
        for k, sd in enumerate(sides):
            x = n(b + k * 0.5, sd); x["chain"] = cid; out.append(x)
        out.append(n(b + 3, rng.choice(COLS)))
        b += 4

def p_left_finish(rng, s, beats, out):
    """Chapter 00: build-up and the left-foot shot as the very last note."""
    b = s
    while b < s + beats - 4.01:
        out.append(n(b, "C")); out.append(n(b + 1, "R")); out.append(n(b + 2, "C")); out.append(n(b + 3, "L", low=1))
        b += 4
    out.append(n(s + beats - 4, "L", "charge", 2.0))

def p_finale(makers):
    """One 4-beat block per maker, then the final double shot."""
    def make(rng, s, beats, out):
        b = s
        for i in range(int((beats - 4) // 4)):
            makers[i % len(makers)](rng, b, 4, out)
            b += 4
        out.append(n(s + beats - 2, "L", "shot")); out.append(n(s + beats - 2, "R", "shot"))
    return make

def p_mix(makers):
    def make(rng, s, beats, out):
        b = s
        for i in range(int(beats // 4)):
            makers[i % len(makers)](rng, b, 4, out)
            b += 4
    return make

# ---------- post passes ----------
LONGS = ("hold", "slide", "charge")

def extras(rng, notes, phases, low, prob):
    """Extra notes (Egoist, then World Class) in a free column, half a beat after a tap."""
    if len(phases) < 2: return notes
    extra = []
    for x in notes:
        if x["type"] != "tap" or off_beat(x["b"]) or x["b"] < phases[1]["b"]: continue
        if rng.random() > prob: continue
        b = x["b"] + 0.5
        side = rng.choice(others(x["side"]))
        extra.append(n(b, side, low=low))
    return notes + extra

def clean(notes):
    """At most two notes at once, a free gap in each column, nothing inside a
    long note's column (or a slide's target column after the turn)."""
    notes = sorted(notes, key=lambda x: (x["b"], COLS.index(x["side"])))
    out, busy = [], {c: -1.0 for c in COLS}
    count = {}
    for x in notes:
        if x["b"] < busy[x["side"]] + 0.45: continue
        if x.get("jump") and x["b"] < busy.get(x.get("from", "C"), -1) + 0.45: continue
        k = round(x["b"], 3)
        if count.get(k, 0) >= 2: continue
        if x["type"] == "slide" and x["b"] < busy[x["to"]] + 0.45: continue
        count[k] = count.get(k, 0) + 1
        out.append(x)
        busy[x["side"]] = x["b"] + x.get("len", 0)
        if x["type"] == "slide":
            busy[x["to"]] = x["b"] + x["len"]
            busy[x["side"]] = x["b"] + x["shift"] + 0.25
    # doubles and shots need their partner
    times = {}
    for x in out:
        if x["type"] in ("double", "shot"): times.setdefault((x["b"], x["type"]), []).append(x)
    for group in times.values():
        if len(group) == 1: group[0]["type"] = "tap"
    return out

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
            # the rival covers columns, moving every 8 beats; every note there is late
            lanes = int(ph["mark"]) if not isinstance(ph["mark"], bool) else 1
            for x in chunk:
                k = int((x["b"] - start) // 8)
                covered = [COLS[(k + j) % 3] for j in range(lanes)]
                if x["side"] in covered and x["type"] != "shot": x["late"] = True
        notes += chunk
        b = start + ph["beats"]
    notes = clean(notes)
    notes = clean(extras(rng, notes, phases, low=2, prob=0.35))
    notes = clean(extras(rng, notes, phases, low=3, prob=0.6))
    merged = []
    for r in bosses:
        if merged and abs(merged[-1][1] - r[0]) <= GAP: merged[-1][1] = r[1]
        else: merged.append(r)
    return notes, phases, b, merged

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
   {"name": "Gabbia", "intro": "Tre colonne: SX, CENTRO, DX. Tocca la colonna quando la nota arriva nel cerchio.", "scroll": 1.75, "beats": 24, "make": G(V_WALK, contour="walk")},
   {"name": "Scatto", "intro": "Nota lunga che gira: tieni premuto e fai scivolare il pollice nella colonna accanto.", "scroll": 1.7, "beats": 24, "make": p_slides(busy=0)},
   {"name": "Marcatura", "intro": "Rin copre una colonna: le note lì compaiono all'ultimo.", "scroll": 1.65, "beats": 24, "make": G(V_BASIC), "mark": True},
   {"name": "Catene", "intro": "Note legate in oro: prendile tutte. Rin ti ruba la combo a ogni errore.", "scroll": 1.6, "beats": 24, "make": G(V_DRIVE, chain=0.8), "boss": True},
   {"name": "Doppio", "intro": "Due note unite da una barra: tocca le due colonne insieme.", "scroll": 1.55, "beats": 24, "make": G(V_BASIC, double=0.3), "boss": True},
   {"name": "Tiro", "intro": "Tutto insieme. Chiudi con il tiro: SX e DX insieme.", "scroll": 1.5, "beats": 40, "make": p_finale([p_slides(), G(V_DRIVE, chain=1.0), G(V_BASIC, double=0.4), p_chain]), "mark": True}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 112, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore e cambia lato. Ogni fase aggiunge una mossa.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "challenge": {"type": "combo", "value": 80},
  "music": orch(0.9, 40, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Conduzione", "intro": "Porti palla: note lunghe = tieni premuto fino alla fine.", "scroll": 1.75, "beats": 24, "make": G(V_BASIC, hold=0.4, contour="step")},
   {"name": "Cambio di lato", "intro": "La nota lunga gira: scivola col pollice nella colonna accanto.", "scroll": 1.7, "beats": 28, "make": p_slides()},
   {"name": "Falli", "intro": "Barou entra duro: non toccare i FALLI rossi (+2 Pressione).", "scroll": 1.65, "beats": 24, "make": G(V_DRIVE, foul=0.2)},
   {"name": "Doppio", "intro": "Due colonne insieme: tocca le note unite dalla barra.", "scroll": 1.6, "beats": 24, "make": p_doubles},
   {"name": "Muro", "intro": "Il difensore chiude una colonna: la nota salta nella colonna giusta all'ultimo.", "scroll": 1.55, "beats": 24, "make": G(V_BASIC, jump=0.4)},
   {"name": "Tiro", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.5, "beats": 44, "make": p_finale([G(V_BASIC, hold=0.5), p_slides(busy=2), G(V_DRIVE, foul=0.25), p_doubles, G(V_BASIC, jump=0.5)])}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel",
  "rival": "isagi", "rival_pose": "focused", "bpm": 96, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito e respira.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "challenge": {"type": "perfect", "value": 0.85},
  "music": orch(1.3, 38, [[0, "m"], [10, "M"], [5, "m"], [7, "M"]]),
  "phases": [
   {"name": "Battito", "intro": "Segui il battito: CENTRO, poi un lato.", "scroll": 1.8, "beats": 24, "make": p_heart},
   {"name": "Respiro", "intro": "Note lunghe: inspira tenendo premuto, lascia alla fine.", "scroll": 1.75, "beats": 24, "make": p_breath},
   {"name": "Sangue freddo", "intro": "Tiro caricato: tieni premuto e lascia esattamente sul cerchio d'oro.", "scroll": 1.7, "beats": 24, "make": p_charge(busy=0)},
   {"name": "Rumore", "intro": "Il pubblico copre una colonna: le note lì arrivano all'ultimo.", "scroll": 1.65, "beats": 24, "make": G(V_BASIC), "mark": True},
   {"name": "Cuore a mille", "intro": "Doppie e note che girano: tieni il tempo.", "scroll": 1.6, "beats": 32, "make": p_mix([p_doubles, p_slides(), G(V_DRIVE, hold=0.2)])},
   {"name": "In campo", "intro": "Tutto insieme: battito, respiro, tiro caricato.", "scroll": 1.55, "beats": 40, "make": p_finale([p_heart, p_breath, p_charge(), p_doubles, p_slides(), G(V_DRIVE)]), "mark": True}]},
]

STORY = [
 {"id": "ch00_replay", "seed": 1, "chapter": 0, "title": "Cap. 00 · Il replay", "place": "campetto",
  "rival": "isagi", "rival_pose": "focused", "bpm": 92, "duel_label": "Azione rivista",
  "subtitle": "Rivedi l'ultimo gol del sabato, a tempo.", "win_text": "Il gol è tuo", "lose_text": "Riguarda il replay",
  "challenge": {"type": "combo", "value": 25},
  "music": orch(0.0, 43, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Tocco", "intro": "Tre colonne: SX, CENTRO, DX. Tocca la colonna quando la nota arriva nel cerchio.", "scroll": 2.0, "beats": 16, "make": p_tutorial},
   {"name": "Ritmo", "intro": "Ora segui il ritmo della frase. Combo e Flow salgono se non sbagli.", "scroll": 1.9, "beats": 24, "make": G([("q", 3), ("h", 2)], contour="walk")},
   {"name": "Sinistro", "intro": "Il gol del sabato: carica il sinistro tenendo premuto e lascia sul cerchio d'oro.", "scroll": 1.8, "beats": 24, "make": p_left_finish}]},
 {"id": "ch02_terzo_uomo", "seed": 202, "chapter": 2, "title": "Cap. 02 · Il terzo uomo", "place": "campo",
  "rival": "bachira", "rival_pose": "playful", "bpm": 108, "duel_label": "Uno-due riuscito",
  "subtitle": "Bachira dribbla, tu lo segui. Il terzo uomo arriva a tempo.", "win_text": "Il terzo uomo c'è", "lose_text": "Bachira ti aspetta ancora",
  "challenge": {"type": "combo", "value": 50},
  "music": orch(0.8, 42, [[0, "m"], [5, "m"], [8, "M"], [7, "M"]]),
  "phases": [
   {"name": "Uno-due", "intro": "Passaggi corti con Bachira: le tre colonne una dopo l'altra.", "scroll": 1.75, "beats": 24, "make": G(V_WALK, contour="walk")},
   {"name": "Scatto", "intro": "Il mostro di Bachira: tieni premuto e scivola nella colonna accanto quando la scia gira.", "scroll": 1.7, "beats": 28, "make": p_slides()},
   {"name": "Tiro caricato", "intro": "Bachira ti serve: tieni premuto per caricare, lascia sul cerchio d'oro.", "scroll": 1.65, "beats": 24, "make": p_charge(lens=(2.0, 3.0))},
   {"name": "Catene", "intro": "Passaggi di prima: prendi tutta la catena dorata.", "scroll": 1.6, "beats": 24, "make": G(V_DRIVE, chain=0.8)},
   {"name": "Terzo uomo", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([p_slides(), G(V_DRIVE, chain=1.0), p_charge(), p_doubles])}]},
 {"id": "ch04_punto_cieco", "seed": 404, "chapter": 4, "title": "Cap. 04 · Punto cieco", "place": "campo",
  "rival": "isagi", "rival_pose": "thinking", "bpm": 108, "duel_label": "Smarcato",
  "subtitle": "Sparisci dal campo visivo del difensore. Le note compaiono quando si gira.", "win_text": "Sei nel punto cieco", "lose_text": "Ti hanno visto",
  "challenge": {"type": "perfect", "value": 0.8},
  "music": orch(1.1, 44, [[0, "m"], [3, "M"], [10, "M"], [8, "M"]]),
  "phases": [
   {"name": "Lettura", "intro": "Il difensore guarda la palla: tu muoviti in controtempo.", "scroll": 1.75, "beats": 24, "make": G(V_SYNC)},
   {"name": "Punto cieco", "intro": "Due colonne coperte: le note lì compaiono all'ultimo.", "scroll": 1.7, "beats": 24, "make": G(V_BASIC), "mark": 2},
   {"name": "Tiro nascosto", "intro": "Carica il tiro: tieni premuto, lascia sul cerchio d'oro. Le altre note arrivano tardi.", "scroll": 1.65, "beats": 24, "make": p_charge(lens=(2.0, 3.0)), "mark": True},
   {"name": "Muro", "intro": "Il difensore chiude: la nota cambia colonna all'ultimo.", "scroll": 1.6, "beats": 24, "make": G(V_BASIC, jump=0.4)},
   {"name": "Smarcamento", "intro": "Tutto insieme: punto cieco, tiro caricato, muro. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([G(V_SYNC), p_charge(), G(V_BASIC, jump=0.5), p_doubles]), "mark": True}]},
 {"id": "ch06_munchen", "seed": 611, "chapter": 6, "title": "Cap. 06 · Provino Bastard München", "place": "stadio",
  "rival": "noa", "rival_pose": "neutral", "bpm": 116, "duel_label": "Finalizzazione razionale",
  "subtitle": "Noa vuole precisione: controtempi e ogni colpo al momento giusto.", "win_text": "Provino superato", "lose_text": "Noa scuote la testa",
  "challenge": {"type": "perfect", "value": 0.85},
  "music": orch(1.4, 41, [[0, "m"], [8, "M"], [5, "m"], [7, "M"]]),
  "phases": [
   {"name": "Precisione", "intro": "Poche note, in controtempo: conta, non indovinare.", "scroll": 1.7, "beats": 24, "make": G(V_SYNC)},
   {"name": "Tiro caricato", "intro": "Noa vuole il colpo perfetto: carica e lascia sul cerchio d'oro.", "scroll": 1.65, "beats": 24, "make": p_charge(lens=(2.0, 3.0), offbeat=True)},
   {"name": "Catene", "intro": "Combinazioni razionali: prendi tutta la catena.", "scroll": 1.6, "beats": 24, "make": G(V_DRIVE, chain=0.8)},
   {"name": "Finalizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([p_charge(busy=2), G(V_DRIVE, chain=1.0), p_doubles, G(V_SYNC)])}]},
 {"id": "ch06_manshine", "seed": 612, "chapter": 6, "title": "Cap. 06 · Provino Manshine City", "place": "palestra",
  "rival": "prince", "rival_pose": "neutral", "bpm": 120, "duel_label": "Resistenza",
  "subtitle": "Chris Prince misura il fiato: raffiche, note lunghe e uno sprint finale.", "win_text": "Provino superato", "lose_text": "Ti manca il fiato",
  "challenge": {"type": "combo", "value": 90},
  "music": orch(1.4, 45, [[0, "m"], [10, "M"], [8, "M"], [7, "M"]]),
  "phases": [
   {"name": "Raffiche", "intro": "Le tre colonne in fila: SX CENTRO DX CENTRO.", "scroll": 1.7, "beats": 24, "make": G(V_FAST, contour="walk")},
   {"name": "Lunghe", "intro": "Tieni premuto e intanto colpisci con l'altro pollice.", "scroll": 1.65, "beats": 24, "make": p_holds},
   {"name": "Sprint", "intro": "Doppie e scatti: non mollare.", "scroll": 1.6, "beats": 28, "make": p_mix([p_doubles, p_slides()])},
   {"name": "Ultimo respiro", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.55, "beats": 36, "make": p_finale([G(V_FAST, contour="walk"), p_holds, p_doubles, p_slides(busy=2)])}]},
 {"id": "ch06_barcha", "seed": 613, "chapter": 6, "title": "Cap. 06 · Provino FC Barcha", "place": "campo",
  "rival": "lavinho", "rival_pose": "neutral", "bpm": 112, "duel_label": "Creatività",
  "subtitle": "Lavinho vuole fantasia: doppie, scatti e muri.", "win_text": "Provino superato", "lose_text": "Lavinho si annoia",
  "challenge": {"type": "no_miss"},
  "music": orch(1.4, 40, [[0, "m"], [5, "m"], [10, "M"], [3, "M"]]),
  "phases": [
   {"name": "Doppio", "intro": "Due colonne insieme: tocca le note unite dalla barra.", "scroll": 1.7, "beats": 24, "make": p_doubles},
   {"name": "Scatto", "intro": "La nota lunga gira: scivola nella colonna accanto.", "scroll": 1.65, "beats": 24, "make": p_slides()},
   {"name": "Muro", "intro": "La nota cambia colonna all'ultimo.", "scroll": 1.6, "beats": 24, "make": G(V_BASIC, jump=0.4)},
   {"name": "Fantasia", "intro": "Tutto insieme, a fantasia. Chiudi con il tiro.", "scroll": 1.55, "beats": 40, "make": p_finale([p_doubles, p_slides(), G(V_BASIC, jump=0.5), G(V_DRIVE, double=0.3)])}]},
 {"id": "ch06_ubers", "seed": 614, "chapter": 6, "title": "Cap. 06 · Provino Ubers", "place": "sala_video",
  "rival": "snuffy", "rival_pose": "neutral", "bpm": 104, "duel_label": "Tattica",
  "subtitle": "Snuffy cambia il sistema: colonne coperte e falli tattici.", "win_text": "Provino superato", "lose_text": "Il sistema ti ha chiuso",
  "challenge": {"type": "perfect", "value": 0.8},
  "music": orch(1.4, 38, [[0, "m"], [3, "M"], [8, "M"], [10, "M"]]),
  "phases": [
   {"name": "Sistema", "intro": "Una colonna è coperta: le note lì compaiono tardi.", "scroll": 1.7, "beats": 24, "make": G(V_BASIC), "mark": True},
   {"name": "Pressing", "intro": "Due colonne coperte e qualche fallo: non toccare i rossi.", "scroll": 1.65, "beats": 24, "make": G(V_BASIC, foul=0.15), "mark": 2},
   {"name": "Organizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.6, "beats": 40, "make": p_finale([p_charge(), G(V_BASIC, foul=0.2), p_doubles, G(V_SYNC)]), "mark": True}]},
 {"id": "ch06_paris", "seed": 615, "chapter": 6, "title": "Cap. 06 · Provino Paris X Gen", "place": "arena",
  "rival": "loki", "rival_pose": "neutral", "bpm": 118, "duel_label": "Talento",
  "subtitle": "Loki è il più veloce: falli, catene e la sua sfida.", "win_text": "Provino superato", "lose_text": "Loki è già lontano",
  "challenge": {"type": "combo", "value": 80},
  "music": orch(1.5, 43, [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]),
  "phases": [
   {"name": "Falli", "intro": "Non toccare i FALLI rossi.", "scroll": 1.7, "beats": 24, "make": G(V_DRIVE, foul=0.22)},
   {"name": "Catene", "intro": "Loki ti sfida: se sbagli ti ruba la combo.", "scroll": 1.65, "beats": 24, "make": G(V_DRIVE, chain=0.8), "boss": True},
   {"name": "Competizione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.6, "beats": 40, "make": p_finale([G(V_DRIVE, foul=0.25), G(V_FAST, chain=1.0), p_doubles, p_slides()]), "boss": True}]},
 {"id": "ch06_kaiser", "seed": 616, "chapter": 6, "title": "Cap. 06 · Kaiser", "place": "stadio",
  "rival": "kaiser", "rival_pose": "neutral", "bpm": 124, "duel_label": "Kaiser Impact",
  "subtitle": "Kaiser ti ruba la combo a ogni errore.", "win_text": "Hai retto il Kaiser Impact", "lose_text": "Kaiser ride",
  "challenge": {"type": "no_miss"},
  "music": orch(1.8, 40, [[0, "m"], [1, "M"], [0, "m"], [8, "M"]]),
  "phases": [
   {"name": "Impatto", "intro": "Kaiser carica il tiro: anche tu. Lascia sul cerchio d'oro. A ogni errore ti ruba la combo.", "scroll": 1.65, "beats": 24, "make": p_charge(lens=(2.0, 3.0), offbeat=True), "boss": True},
   {"name": "Pressione", "intro": "Catene e falli.", "scroll": 1.6, "beats": 24, "make": G(V_DRIVE, chain=0.6, foul=0.15), "boss": True},
   {"name": "Metamorfosi", "intro": "Muro, doppie e scatti.", "scroll": 1.55, "beats": 28, "make": p_mix([G(V_BASIC, jump=0.4), p_doubles, p_slides()]), "boss": True},
   {"name": "Kaiser Impact", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.5, "beats": 40, "make": p_finale([p_charge(busy=2), G(V_FAST, chain=1.0), G(V_DRIVE, foul=0.25), G(V_SYNC, jump=0.5), p_slides(busy=2), p_doubles]), "boss": True}]},
 {"id": "ch07_settimo", "seed": 707, "chapter": 7, "title": "Cap. 07 · Il settimo", "place": "stadio",
  "rival": "rin", "rival_pose": "cold", "bpm": 124, "duel_label": "Ego",
  "subtitle": "Il finale. Solo World Class: ogni capitolo torna, tutto insieme.", "win_text": "Sei l'egoista numero 7", "lose_text": "Non ancora",
  "challenge": {"type": "no_miss"},
  "music": orch(2.0, 45, [[0, "m"], [1, "M"], [6, "d"], [0, "m"], [8, "M"], [1, "M"]]),
  "phases": [
   {"name": "Il campo", "intro": "Il campo è tuo. Ogni frase è diversa.", "scroll": 1.65, "beats": 20, "make": G(V_DRIVE)},
   {"name": "Tiri e falli", "intro": "Tiri caricati tra i falli rossi.", "scroll": 1.6, "beats": 24, "make": p_mix([p_charge(offbeat=True, busy=2), G(V_DRIVE, foul=0.25)])},
   {"name": "Bachira", "intro": "Bachira torna: scatti da una colonna all'altra.", "scroll": 1.58, "beats": 24, "make": p_slides(busy=2)},
   {"name": "Catene", "intro": "Rin ti ruba la combo se sbagli.", "scroll": 1.55, "beats": 24, "make": G(V_FAST, chain=0.8), "boss": True},
   {"name": "Punto cieco", "intro": "Le note compaiono tardi e cambiano colonna.", "scroll": 1.52, "beats": 28, "make": G(V_SYNC, jump=0.4), "mark": True},
   {"name": "Il settimo", "intro": "Tutto insieme. Chiudi con il sinistro.", "scroll": 1.5, "beats": 48, "make": p_finale([p_slides(busy=2), G(V_FAST, chain=1.0), G(V_DRIVE, foul=0.25), p_charge(offbeat=True, busy=2), G(V_SYNC, jump=0.5), p_doubles]), "mark": True}]},
]

def write_chart(spec, music):
    _chain_ids[0] = 0
    notes, phases, end, bosses = build(spec)
    data = {k: v for k, v in spec.items() if k not in ("phases", "seed")}
    data["music"] = "res://story/minigames/music/%s.ogg" % spec["id"]
    data.update({"lead_in": 2.0, "offset": 0.0, "stars": [0.6, 0.8, 0.92], "columns": 3, "phases": phases, "boss": bosses, "notes": notes})
    with open(os.path.join(OUT, spec["id"] + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    secs = (end + 2) * 60.0 / spec["bpm"]
    per = [sum(1 for x in notes if x.get("min", 0) <= lv) for lv in range(4)]
    kinds = {}
    for x in notes: kinds[x["type"]] = kinds.get(x["type"], 0) + 1
    print(spec["id"], "notes F/N/E/W", per, "per s", [round(c / secs, 2) for c in per], round(secs), "s", kinds,
          "late", sum(1 for x in notes if x.get("late")), "chains", len({x["chain"] for x in notes if "chain" in x}),
          "jumps", sum(1 for x in notes if x.get("jump")), "boss", bosses)
    if music:
        import gen_music
        length = gen_music.render(os.path.join(MUSIC, spec["id"] + ".ogg"), spec, phases, end)
        print("  music", round(length, 1), "s")

if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    music = "--no-music" not in sys.argv
    os.makedirs(MUSIC, exist_ok=True)
    for spec in CHARTS + STORY:
        if only and spec["id"] not in only: continue
        write_chart(spec, music)
