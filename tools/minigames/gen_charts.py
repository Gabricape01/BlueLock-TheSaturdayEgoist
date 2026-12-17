#!/usr/bin/env python3
"""Generates the rhythm charts in story/minigames/charts/ (deterministic).
Each chart is a list of phases; every phase introduces one mechanic and the
speed rises phase after phase. Notes are in beats; the game converts to seconds."""
import json, os, random

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "story", "minigames", "charts")
GAP = 4  # silent beats at the start of each phase, for the banner

def n(b, side, kind="tap", length=None):
    d = {"b": round(b, 3), "side": side, "type": kind}
    if length: d["len"] = length
    return d

def other(s): return "R" if s == "L" else "L"

def taps(rng, start, beats, step, notes, swap=0.5):
    side = "L"
    b = start
    while b < start + beats - 0.01:
        notes.append(n(b, side))
        if rng.random() < swap: side = other(side)
        b += step

def build(spec):
    rng = random.Random(spec["seed"])
    notes, phases = [], []
    b = 0.0
    for ph in spec["phases"]:
        phases.append({"b": b, "name": ph["name"], "intro": ph["intro"], "scroll": ph["scroll"]})
        start = b + GAP
        ph["make"](rng, start, ph["beats"], notes)
        b = start + ph["beats"]
    notes.sort(key=lambda x: (x["b"], x["side"]))
    # drop overlaps on the same side (a hold must end before the next note)
    clean, busy = [], {"L": -1.0, "R": -1.0}
    for x in notes:
        if x["b"] < busy[x["side"]] + 0.49: continue
        clean.append(x)
        busy[x["side"]] = x["b"] + x.get("len", 0)
    return clean, phases, b

# ---------- pattern makers ----------
def p_taps(step, swap):
    return lambda rng, s, beats, out: taps(rng, s, beats, step, out, swap)

def p_holds(rng, s, beats, out):
    b = s
    while b < s + beats - 3:
        out.append(n(b, "R")); out.append(n(b + 1, "R"))
        out.append(n(b + 2, "L", "hold", rng.choice([1.5, 2.0])))
        out.append(n(b + 2.5, "R")); out.append(n(b + 3.5, "R"))
        b += 4.5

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
            if rng.random() < 0.4: out.append(n(b + 0.5, other(side)))
        b += 1

def p_swipe(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        k = int(b - s) % 4
        if k == 3: out.append(n(b, rng.choice("LR"), "swipe"))
        elif k == 1 and rng.random() < 0.5: out.append(n(b, rng.choice("LR"), "fake"))
        else:
            out.append(n(b, rng.choice("LR")))
            out.append(n(b + 0.5, rng.choice("LR")))
        b += 1

def p_finale(makers):
    def make(rng, s, beats, out):
        b = s
        for i in range(int((beats - 4) // 4)):
            makers[i % len(makers)](rng, b, 4, out)
            b += 4
        out.append(n(s + beats - 2, "L", "shot")); out.append(n(s + beats - 2, "R", "shot"))
    return make

def p_breath(rng, s, beats, out):
    b = s
    while b < s + beats - 3:
        out.append(n(b, "L", "hold", 2.0)); out.append(n(b + 2.5, "R", "hold", 1.0))
        b += 4

def p_heart(rng, s, beats, out):
    b = s
    while b < s + beats - 0.01:
        out.append(n(b, "L")); out.append(n(b + 0.5, "R"))
        b += 2

CHARTS = [
 {"id": "ch01_varchi", "seed": 101, "chapter": 1, "title": "Cap. 01 · Tre varchi", "place": "gabbia",
  "rival": "rin", "rival_pose": "cold", "bpm": 104, "duel_label": "Varco superato",
  "subtitle": "Rin legge le tue abitudini. Supera i varchi a tempo.",
  "win_text": "Tre varchi superati", "lose_text": "Rin ti ha letto. Riprova",
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.7, "beats": 20, "make": p_taps(1.0, 0.6)},
   {"name": "Finte", "intro": "Dopo due tocchi uguali Rin piazza una FINTA: non toccarla.", "scroll": 1.5, "beats": 28, "make": p_fakes},
   {"name": "Doppio passo", "intro": "Note con l'anello bianco: due pollici insieme.", "scroll": 1.4, "beats": 24, "make": p_double},
   {"name": "Tiro", "intro": "Ultimo varco. Chiudi con il tiro doppio.", "scroll": 1.3, "beats": 24, "make": p_finale([p_double, p_fakes])}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 116, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore a tempo. Ogni fase aggiunge una mossa.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.6, "beats": 24, "make": p_taps(1.0, 0.5)},
   {"name": "Sinistro", "intro": "Nota lunga = sinistro: tieni premuto fino alla fine.", "scroll": 1.5, "beats": 24, "make": p_holds},
   {"name": "Finte", "intro": "FINTA dorata: non toccarla.", "scroll": 1.4, "beats": 28, "make": p_fakes},
   {"name": "Doppio passo", "intro": "Anello bianco: tocca con due pollici insieme.", "scroll": 1.3, "beats": 28, "make": p_double},
   {"name": "Scivolata", "intro": "Rombo viola: swipe verso l'alto per saltare l'entrata.", "scroll": 1.25, "beats": 28, "make": p_swipe},
   {"name": "Tiro", "intro": "Tutto insieme. Chiudi con il tiro doppio.", "scroll": 1.15, "beats": 28, "make": p_finale([p_double, p_swipe, p_fakes, p_holds])}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel",
  "rival": "isagi", "rival_pose": "focused", "bpm": 88, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito e respira.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "phases": [
   {"name": "Battito", "intro": "Segui il battito: SX poi DX.", "scroll": 1.8, "beats": 24, "make": p_heart},
   {"name": "Respiro", "intro": "Note lunghe: inspira tenendo premuto, lascia alla fine.", "scroll": 1.7, "beats": 24, "make": p_breath},
   {"name": "Pressione", "intro": "I flash del pubblico sono FINTE: non toccarle.", "scroll": 1.5, "beats": 24, "make": p_fakes},
   {"name": "In campo", "intro": "Due pollici insieme e swipe per entrare in campo.", "scroll": 1.4, "beats": 24, "make": p_finale([p_double, p_swipe])}]},
]

for spec in CHARTS:
    notes, phases, end = build(spec)
    data = {k: v for k, v in spec.items() if k not in ("phases", "seed")}
    data.update({"offset": 0.0, "stars": [0.6, 0.8, 0.92], "phases": phases, "notes": notes})
    with open(os.path.join(OUT, spec["id"] + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    secs = (end + 2) * 60 / spec["bpm"]
    kinds = {}
    for x in notes: kinds[x["type"]] = kinds.get(x["type"], 0) + 1
    print(spec["id"], len(notes), "notes", round(secs), "s", kinds)
