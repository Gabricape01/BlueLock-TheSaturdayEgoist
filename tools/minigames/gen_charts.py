#!/usr/bin/env python3
"""Generates the rhythm charts in story/minigames/charts/ and their original
backing tracks in story/minigames/music/ (deterministic).
Each chart is a list of phases; every phase introduces one mechanic and the
speed rises phase after phase. Notes are in beats; the game converts to seconds.
Note fields: b, side (L/R), type, len (beats, holds), min (lowest level that
plays the note: 0 Facile, 1 Normale, 2 Egoist, 3 World Class), late (marked lane: the note
appears late), chain (id: all notes of the chain must be hit), jump (the note
starts in the other lane and moves to its side at the last moment). Types also
include foul (do not touch). Phase fields: b, name, intro, scroll. Chart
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
        elif k == 1 and rng.random() < 0.5: out.append(n(b, rng.choice("LR"), "fake"))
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
    out.append(n(s + beats - 4, "L", "hold", 2.0))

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
    out.append(n(s, "L", "hold", 2.0)); out.append(n(s + 1, "R", "fake"))
    out.append(n(s + 1.5, "R")); out.append(n(s + 2.5, "R", "swipe"))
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

# ---------- post passes ----------
def egoist_extras(rng, notes, phases, low=2, prob=0.4):
    """Extra notes (Egoist, then World Class) on the free thumb, half a beat after a tap."""
    extra = []
    at = {(x["b"], x["side"]) for x in notes}
    for x in notes:
        if x["type"] != "tap" or x["b"] % 1 or len(phases) < 2 or x["b"] < phases[1]["b"]: continue
        b = x["b"] + 0.5; side = other(x["side"])
        near = any(y["type"] != "call" and abs(y["b"] - b) < 0.49 or (y["type"] == "hold" and y["b"] <= b <= y["b"] + y.get("len", 0) + 0.5) for y in notes if y["side"] == side or y["type"] in ("double", "shot"))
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
    notes = clean(egoist_extras(rng, notes, phases))
    notes = clean(egoist_extras(rng, notes, phases, low=3, prob=0.75))
    # no Egoist extra right at the edge of an inversion
    notes = [x for x in notes if not (x.get("min", 0) >= 2 and any(abs(x["b"] - r[0]) < 1 or abs(x["b"] - r[1]) < 1 for r in inverts))]
    # merge adjacent boss ranges
    merged = []
    for r in bosses:
        if merged and abs(merged[-1][1] - r[0]) <= GAP: merged[-1][1] = r[1]
        else: merged.append(r)
    return notes, phases, b, inverts, merged, tempo

CHARTS = [
 {"id": "ch01_varchi", "seed": 101, "chapter": 1, "title": "Cap. 01 · Tre varchi", "place": "gabbia",
  "rival": "rin", "rival_pose": "cold", "bpm": 104, "duel_label": "Varco superato",
  "subtitle": "Rin legge le tue abitudini. Supera i varchi a tempo.",
  "win_text": "Tre varchi superati", "lose_text": "Rin ti ha letto. Riprova",
  "challenge": {"type": "no_miss"},
  "music": {"style": "dark", "root": 45, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.7, "beats": 20, "make": p_taps(1.0, 0.6)},
   {"name": "Finte", "intro": "Dopo due tocchi uguali Rin piazza una FINTA: non toccarla.", "scroll": 1.5, "beats": 24, "make": p_fakes},
   {"name": "Marcatura", "intro": "Rin copre una corsia: le note lì compaiono all'ultimo.", "scroll": 1.42, "beats": 24, "make": p_fakes, "mark": True},
   {"name": "Catene", "intro": "Note legate in oro: prendile tutte, se ne manchi una salta la catena. Rin ruba la combo a ogni errore.", "scroll": 1.38, "beats": 24, "make": p_chain, "boss": True},
   {"name": "Doppio passo", "intro": "Anello bianco: due pollici insieme. Rin è ancora addosso.", "scroll": 1.32, "beats": 24, "make": p_double, "boss": True},
   {"name": "Tiro", "intro": "Tutto insieme, più veloce: finte, marcatura, catene, doppio passo. Chiudi con il tiro.", "scroll": 1.22, "beats": 36, "bpm": 112, "make": p_finale([p_fakes, p_chain, p_double, p_all01, p_burst, p_chain, p_triplet, p_all01]), "mark": True}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 116, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore a tempo. Ogni fase aggiunge una mossa.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "challenge": {"type": "combo", "value": 100},
  "music": {"style": "rock", "root": 40, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.6, "beats": 20, "make": p_taps(1.0, 0.5)},
   {"name": "Sinistro", "intro": "Nota lunga = sinistro: tieni premuto fino alla fine.", "scroll": 1.5, "beats": 24, "make": p_holds},
   {"name": "Finte", "intro": "FINTA dorata: non toccarla.", "scroll": 1.36, "beats": 24, "make": p_fakes},
   {"name": "Falli", "intro": "Barou entra duro: non toccare i FALLI rossi (+2 Pressione).", "scroll": 1.32, "beats": 24, "make": p_fouls},
   {"name": "Doppio passo", "intro": "Anello bianco: tocca con due pollici insieme.", "scroll": 1.28, "beats": 24, "make": p_double},
   {"name": "Scivolata", "intro": "Rombo viola: swipe verso l'alto per saltare l'entrata.", "scroll": 1.2, "beats": 24, "make": p_swipe},
   {"name": "Muro", "intro": "Il difensore chiude una corsia: la nota salta dall'altra parte all'ultimo.", "scroll": 1.18, "beats": 24, "make": p_wall},
   {"name": "Tiro", "intro": "Tutto insieme e più veloce. Chiudi con il tiro.", "scroll": 1.12, "beats": 44, "bpm": 124, "make": p_finale([p_holds, p_fakes, p_fouls, p_double, p_swipe, p_wall, p_all03, p_burst, p_triplet, p_all03])}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel",
  "rival": "isagi", "rival_pose": "focused", "bpm": 88, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito e respira.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "challenge": {"type": "perfect", "value": 0.9},
  "music": {"style": "epic", "root": 38, "prog": [[0, "m"], [10, "M"], [5, "m"], [7, "M"]]},
  "phases": [
   {"name": "Battito", "intro": "Segui il battito: SX poi DX.", "scroll": 1.8, "beats": 20, "make": p_heart},
   {"name": "Respiro", "intro": "Il battito rallenta. Note lunghe: inspira tenendo premuto, lascia alla fine.", "scroll": 1.7, "beats": 24, "bpm": 78, "make": p_breath},
   {"name": "Pressione", "intro": "Il cuore riparte. I flash del pubblico sono FINTE: non toccarle.", "scroll": 1.55, "beats": 24, "bpm": 88, "make": p_fakes},
   {"name": "Inversione", "intro": "Il rumore ti confonde: SX e DX si scambiano. Corsia sinistra = pollice destro.", "scroll": 1.5, "beats": 24, "make": p_taps(1.0, 0.55), "invert": True},
   {"name": "In campo", "intro": "Il battito accelera. Tutto insieme: battito, respiro, flash, inversione.", "scroll": 1.35, "beats": 40, "bpm": 98, "make": p_finale([p_heart, p_breath, p_fakes, p_taps(1.0, 0.55), p_double, p_all05, p_burst, p_all05, p_swipe], inverted=(3, 7))}]},
]

# ---- story tracks (placeholder music; the charts follow the song grid) ----
STORY = [
 {"id": "ch00_replay", "seed": 1, "chapter": 0, "title": "Cap. 00 · Il replay", "place": "campetto",
  "rival": "isagi", "rival_pose": "focused", "bpm": 92, "duel_label": "Azione rivista",
  "subtitle": "Rivedi l'ultimo gol del sabato, a tempo.", "win_text": "Il gol è tuo", "lose_text": "Riguarda il replay",
  "challenge": {"type": "combo", "value": 30},
  "music": {"style": "epic", "root": 43, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca la metà sinistra o destra quando la nota arriva nel cerchio.", "scroll": 2.0, "beats": 16, "make": p_tutorial},
   {"name": "Ritmo", "intro": "Ora a ogni battito. Combo e Flow salgono se non sbagli.", "scroll": 1.8, "beats": 20, "make": p_taps(1.0, 0.5)},
   {"name": "Sinistro", "intro": "Il gol del sabato: chiudi tenendo premuto il sinistro.", "scroll": 1.7, "beats": 24, "make": p_left_finish}]},
 {"id": "ch02_terzo_uomo", "seed": 202, "chapter": 2, "title": "Cap. 02 · Il terzo uomo", "place": "campo",
  "rival": "bachira", "rival_pose": "playful", "bpm": 110, "duel_label": "Uno-due riuscito",
  "subtitle": "Bachira chiama, tu rispondi. Il terzo uomo arriva a tempo.", "win_text": "Il terzo uomo c'è", "lose_text": "Bachira ti aspetta ancora",
  "challenge": {"type": "combo", "value": 60},
  "music": {"style": "rock", "root": 42, "prog": [[0, "m"], [5, "m"], [8, "M"], [7, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.6, "beats": 16, "make": p_taps(1.0, 0.5)},
   {"name": "Botta e risposta", "intro": "Bachira suona una frase (cerchi gialli): non toccarla, ripetila subito dopo.", "scroll": 1.5, "beats": 32, "make": p_call},
   {"name": "Catene", "intro": "Passaggi di prima: prendi tutta la catena dorata.", "scroll": 1.42, "beats": 24, "make": p_chain},
   {"name": "Doppio passo", "intro": "Anello bianco: due pollici insieme.", "scroll": 1.36, "beats": 20, "make": p_double},
   {"name": "Terzo uomo", "intro": "Tutto insieme: risposte, catene, doppio passo. Chiudi con il tiro.", "scroll": 1.28, "beats": 36, "bpm": 116, "make": p_finale([p_call, p_chain, p_double, p_call, p_burst, p_chain, p_call])}]},
 {"id": "ch04_punto_cieco", "seed": 404, "chapter": 4, "title": "Cap. 04 · Punto cieco", "place": "campo",
  "rival": "isagi", "rival_pose": "thinking", "bpm": 112, "duel_label": "Smarcato",
  "subtitle": "Sparisci dal campo visivo del difensore. Le note compaiono quando si gira.", "win_text": "Sei nel punto cieco", "lose_text": "Ti hanno visto",
  "challenge": {"type": "perfect", "value": 0.85},
  "music": {"style": "dark", "root": 44, "prog": [[0, "m"], [3, "M"], [10, "M"], [8, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.55, "beats": 16, "make": p_taps(1.0, 0.55)},
   {"name": "Punto cieco", "intro": "Il difensore guarda il pallone: le note compaiono solo a metà corsia, su tutte e due.", "scroll": 1.5, "beats": 24, "make": p_taps(1.0, 0.6), "mark": "both"},
   {"name": "Finte", "intro": "FINTA dorata: non toccarla. Anche nel punto cieco.", "scroll": 1.42, "beats": 24, "make": p_fakes, "mark": True},
   {"name": "Muro", "intro": "Il difensore chiude: la nota cambia corsia all'ultimo.", "scroll": 1.36, "beats": 24, "make": p_wall},
   {"name": "Smarcamento", "intro": "Tutto insieme, più veloce: punto cieco, finte, muro. Chiudi con il tiro.", "scroll": 1.26, "beats": 36, "bpm": 120, "make": p_finale([p_taps(0.5, 0.6), p_fakes, p_wall, p_burst, p_wall, p_triplet, p_fakes]), "mark": "both"}]},
 {"id": "ch06_munchen", "seed": 611, "chapter": 6, "title": "Cap. 06 · Provino Bastard München", "place": "stadio",
  "rival": "noa", "rival_pose": "neutral", "bpm": 120, "duel_label": "Finalizzazione razionale",
  "subtitle": "Noa vuole precisione: ogni colpo al momento giusto.", "win_text": "Provino superato", "lose_text": "Noa scuote la testa",
  "challenge": {"type": "perfect", "value": 0.9},
  "music": {"style": "dark", "root": 41, "prog": [[0, "m"], [8, "M"], [5, "m"], [7, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Precisione prima di tutto.", "scroll": 1.5, "beats": 16, "make": p_taps(1.0, 0.5)},
   {"name": "Finte", "intro": "Leggi le finte, colpisci solo quello che serve.", "scroll": 1.42, "beats": 24, "make": p_fakes},
   {"name": "Catene", "intro": "Combinazioni razionali: prendi tutta la catena.", "scroll": 1.36, "beats": 24, "make": p_chain},
   {"name": "Finalizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.26, "beats": 32, "make": p_finale([p_fakes, p_chain, p_double, p_burst, p_chain, p_triplet])}]},
 {"id": "ch06_manshine", "seed": 612, "chapter": 6, "title": "Cap. 06 · Provino Manshine City", "place": "palestra",
  "rival": "prince", "rival_pose": "neutral", "bpm": 128, "duel_label": "Resistenza",
  "subtitle": "Chris Prince misura il fiato: raffiche e note lunghe.", "win_text": "Provino superato", "lose_text": "Ti manca il fiato",
  "challenge": {"type": "combo", "value": 120},
  "music": {"style": "rock", "root": 45, "prog": [[0, "m"], [10, "M"], [8, "M"], [7, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Riscaldamento.", "scroll": 1.45, "beats": 16, "make": p_taps(1.0, 0.5)},
   {"name": "Raffiche", "intro": "Ottavi alternati: SX DX SX DX.", "scroll": 1.38, "beats": 24, "make": p_burst},
   {"name": "Lunghe", "intro": "Tieni premuto e intanto colpisci con l'altro pollice.", "scroll": 1.32, "beats": 24, "make": p_holds},
   {"name": "Sprint", "intro": "Tutto insieme e più veloce.", "scroll": 1.22, "beats": 32, "bpm": 136, "make": p_finale([p_burst, p_holds, p_triplet, p_burst, p_double, p_holds])}]},
 {"id": "ch06_barcha", "seed": 613, "chapter": 6, "title": "Cap. 06 · Provino FC Barcha", "place": "campo",
  "rival": "lavinho", "rival_pose": "neutral", "bpm": 112, "duel_label": "Creatività",
  "subtitle": "Lavinho vuole fantasia: doppi passi, scivolate e muri.", "win_text": "Provino superato", "lose_text": "Lavinho si annoia",
  "challenge": {"type": "no_miss"},
  "music": {"style": "epic", "root": 40, "prog": [[0, "m"], [5, "m"], [10, "M"], [3, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Gioca leggero.", "scroll": 1.5, "beats": 16, "make": p_taps(1.0, 0.6)},
   {"name": "Doppio passo", "intro": "Anello bianco: due pollici insieme.", "scroll": 1.42, "beats": 20, "make": p_double},
   {"name": "Scivolata", "intro": "Rombo viola: swipe verso l'alto.", "scroll": 1.36, "beats": 20, "make": p_swipe},
   {"name": "Muro", "intro": "La nota cambia corsia all'ultimo.", "scroll": 1.32, "beats": 20, "make": p_wall},
   {"name": "Fantasia", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.24, "beats": 32, "make": p_finale([p_double, p_swipe, p_wall, p_burst, p_swipe, p_wall])}]},
 {"id": "ch06_ubers", "seed": 614, "chapter": 6, "title": "Cap. 06 · Provino Ubers", "place": "sala_video",
  "rival": "snuffy", "rival_pose": "neutral", "bpm": 104, "duel_label": "Tattica",
  "subtitle": "Snuffy cambia il sistema: marcature e lati invertiti.", "win_text": "Provino superato", "lose_text": "Il sistema ti ha chiuso",
  "challenge": {"type": "perfect", "value": 0.85},
  "music": {"style": "dark", "root": 38, "prog": [[0, "m"], [3, "M"], [8, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Segui il sistema.", "scroll": 1.55, "beats": 16, "make": p_taps(1.0, 0.5)},
   {"name": "Marcatura", "intro": "Una corsia è coperta: le note compaiono tardi.", "scroll": 1.45, "beats": 24, "make": p_fakes, "mark": True},
   {"name": "Inversione", "intro": "Il sistema cambia: SX e DX si scambiano.", "scroll": 1.42, "beats": 20, "make": p_taps(1.0, 0.55), "invert": True},
   {"name": "Organizzazione", "intro": "Tutto insieme. Chiudi con il tiro.", "scroll": 1.3, "beats": 36, "make": p_finale([p_fakes, p_taps(1.0, 0.55), p_double, p_fakes, p_taps(1.0, 0.55), p_burst, p_fakes, p_double], inverted=(1, 4)), "mark": True}]},
 {"id": "ch06_paris", "seed": 615, "chapter": 6, "title": "Cap. 06 · Provino Paris X Gen", "place": "arena",
  "rival": "loki", "rival_pose": "neutral", "bpm": 118, "duel_label": "Talento",
  "subtitle": "Loki è il più veloce: falli, catene e la sua sfida.", "win_text": "Provino superato", "lose_text": "Loki è già lontano",
  "challenge": {"type": "combo", "value": 100},
  "music": {"style": "rock", "root": 43, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Talento puro.", "scroll": 1.5, "beats": 16, "make": p_taps(1.0, 0.5)},
   {"name": "Falli", "intro": "Non toccare i FALLI rossi.", "scroll": 1.42, "beats": 20, "make": p_fouls},
   {"name": "Catene", "intro": "Loki ti sfida: se sbagli ti ruba la combo.", "scroll": 1.36, "beats": 24, "make": p_chain, "boss": True},
   {"name": "Competizione", "intro": "Tutto insieme e più veloce. Chiudi con il tiro.", "scroll": 1.24, "beats": 32, "bpm": 126, "make": p_finale([p_fouls, p_chain, p_burst, p_double, p_chain, p_fouls])}]},
 {"id": "ch06_kaiser", "seed": 616, "chapter": 6, "title": "Cap. 06 · Kaiser", "place": "stadio",
  "rival": "kaiser", "rival_pose": "neutral", "bpm": 120, "duel_label": "Kaiser Impact",
  "subtitle": "Kaiser accelera fase dopo fase e ti ruba la combo a ogni errore.", "win_text": "Hai retto il Kaiser Impact", "lose_text": "Kaiser ride",
  "challenge": {"type": "no_miss"},
  "music": {"style": "dark", "root": 40, "prog": [[0, "m"], [8, "M"], [10, "M"], [7, "M"]]},
  "phases": [
   {"name": "Impatto", "intro": "Kaiser parte forte. Ogni errore e ti ruba la combo.", "scroll": 1.4, "beats": 20, "make": p_fakes, "boss": True},
   {"name": "Pressione", "intro": "Più veloce: catene e falli.", "scroll": 1.32, "beats": 24, "bpm": 128, "make": p_finale([p_chain, p_fouls, p_chain, p_fouls, p_chain, p_fouls, p_chain]), "boss": True},
   {"name": "Metamorfosi", "intro": "Ancora più veloce: muro e doppio passo.", "scroll": 1.24, "beats": 24, "bpm": 136, "make": p_finale([p_wall, p_double, p_wall, p_double, p_wall, p_double, p_wall]), "boss": True},
   {"name": "Kaiser Impact", "intro": "Velocità massima. Tutto insieme.", "scroll": 1.16, "beats": 36, "bpm": 144, "make": p_finale([p_fakes, p_chain, p_fouls, p_wall, p_double, p_burst, p_chain, p_triplet]), "boss": True}]},
 {"id": "ch07_settimo", "seed": 707, "chapter": 7, "title": "Cap. 07 · Il settimo", "place": "stadio",
  "rival": "rin", "rival_pose": "cold", "bpm": 124, "duel_label": "Ego",
  "subtitle": "Il finale. Solo World Class: tutte le meccaniche insieme.", "win_text": "Sei l'egoista numero 7", "lose_text": "Non ancora",
  "challenge": {"type": "no_miss"},
  "music": {"style": "epic", "root": 45, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Il campo è tuo.", "scroll": 1.4, "beats": 16, "make": p_taps(1.0, 0.5)},
   {"name": "Finte e falli", "intro": "Leggi tutto: finte dorate e falli rossi.", "scroll": 1.34, "beats": 20, "make": p_finale([p_fakes, p_fouls, p_fakes, p_fouls, p_fakes, p_fouls])},
   {"name": "Catene", "intro": "Rin ti ruba la combo se sbagli.", "scroll": 1.3, "beats": 20, "make": p_chain, "boss": True},
   {"name": "Punto cieco", "intro": "Le note compaiono tardi, cambiano corsia, si invertono.", "scroll": 1.26, "beats": 24, "make": p_finale([p_wall, p_taps(1.0, 0.55), p_wall, p_taps(1.0, 0.55), p_wall], inverted=(1, 3)), "mark": True},
   {"name": "Il settimo", "intro": "Tutto insieme, più veloce. Chiudi con il sinistro.", "scroll": 1.18, "beats": 44, "bpm": 132, "make": p_finale([p_fakes, p_chain, p_fouls, p_holds, p_wall, p_swipe, p_double, p_burst, p_triplet, p_all03], inverted=(4,)), "mark": True}]},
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

