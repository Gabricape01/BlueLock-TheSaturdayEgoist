#!/usr/bin/env python3
"""Generates the rhythm charts in story/minigames/charts/ and their original
backing tracks in story/minigames/music/ (deterministic).
Each chart is a list of phases; every phase introduces one mechanic and the
speed rises phase after phase. Notes are in beats; the game converts to seconds.
Note fields: b, side (L/R), type, len (beats, holds), min (lowest level that
plays the note: 0 Facile, 1 Normale, 2 Egoist, 3 World Class), late (marked lane: the note
appears late). Phase fields: b, name, intro, scroll. Chart "inverts": beat
ranges with SX/DX swapped. Every phase adds one mechanic; the final phase mixes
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
        if x["type"] != "tap" or x["b"] % 1 or x["b"] < phases[1]["b"]: continue
        b = x["b"] + 0.5; side = other(x["side"])
        near = any(abs(y["b"] - b) < 0.49 or (y["type"] == "hold" and y["b"] <= b <= y["b"] + y.get("len", 0) + 0.5) for y in notes if y["side"] == side or y["type"] in ("double", "shot"))
        if near or rng.random() > prob: continue
        extra.append(n(b, side, low=low))
    return notes + extra

def clean(notes):
    notes.sort(key=lambda x: (x["b"], x["side"]))
    out, busy = [], {"L": -1.0, "R": -1.0}
    for x in notes:
        if x["b"] < busy[x["side"]] + 0.32: continue
        out.append(x)
        busy[x["side"]] = x["b"] + x.get("len", 0)
    return out

def build(spec):
    rng = random.Random(spec["seed"])
    notes, phases, inverts = [], [], []
    b = 0.0
    for ph in spec["phases"]:
        entry = {"b": b, "name": ph["name"], "intro": ph["intro"], "scroll": ph["scroll"]}
        phases.append(entry)
        start = b + GAP
        chunk = []
        if getattr(ph["make"], "takes_inverts", False): ph["make"](rng, start, ph["beats"], chunk, inverts)
        else: ph["make"](rng, start, ph["beats"], chunk)
        if ph.get("invert"): inverts.append([start - 2, start + ph["beats"]])
        if ph.get("mark"):
            # the rival marks one lane at a time, switching every 8 beats
            for x in chunk:
                lane = "L" if int((x["b"] - start) // 8) % 2 == 0 else "R"
                if x["side"] == lane and x["type"] in ("tap", "fake"): x["late"] = True
        notes += chunk
        b = start + ph["beats"]
    notes = clean(notes)
    notes = clean(egoist_extras(rng, notes, phases))
    notes = clean(egoist_extras(rng, notes, phases, low=3, prob=0.75))
    # no Egoist extra right at the edge of an inversion
    notes = [x for x in notes if not (x.get("min", 0) >= 2 and any(abs(x["b"] - r[0]) < 1 or abs(x["b"] - r[1]) < 1 for r in inverts))]
    return notes, phases, b, inverts

CHARTS = [
 {"id": "ch01_varchi", "seed": 101, "chapter": 1, "title": "Cap. 01 · Tre varchi", "place": "gabbia",
  "rival": "rin", "rival_pose": "cold", "bpm": 104, "duel_label": "Varco superato",
  "subtitle": "Rin legge le tue abitudini. Supera i varchi a tempo.",
  "win_text": "Tre varchi superati", "lose_text": "Rin ti ha letto. Riprova",
  "music": {"style": "dark", "root": 45, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.7, "beats": 20, "make": p_taps(1.0, 0.6)},
   {"name": "Finte", "intro": "Dopo due tocchi uguali Rin piazza una FINTA: non toccarla.", "scroll": 1.5, "beats": 24, "make": p_fakes},
   {"name": "Marcatura", "intro": "Rin copre una corsia: le note lì compaiono all'ultimo.", "scroll": 1.42, "beats": 24, "make": p_fakes, "mark": True},
   {"name": "Doppio passo", "intro": "Note con l'anello bianco: due pollici insieme.", "scroll": 1.34, "beats": 24, "make": p_double},
   {"name": "Tiro", "intro": "Tutto insieme: finte, marcatura, doppio passo. Chiudi con il tiro.", "scroll": 1.22, "beats": 32, "make": p_finale([p_fakes, p_double, p_all01, p_burst, p_triplet, p_all01]), "mark": True}]},
 {"id": "ch03_cambi", "seed": 303, "chapter": 3, "title": "Cap. 03 · Quattro cambi di lato", "place": "campo",
  "rival": "barou", "rival_pose": "arrogant", "bpm": 116, "duel_label": "Difensore saltato",
  "subtitle": "Spingi indietro il difensore a tempo. Ogni fase aggiunge una mossa.",
  "win_text": "Difensore superato", "lose_text": "Il difensore ha recuperato",
  "music": {"style": "rock", "root": 40, "prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
  "phases": [
   {"name": "Tocco", "intro": "Tocca SX o DX quando la nota arriva nel cerchio.", "scroll": 1.6, "beats": 20, "make": p_taps(1.0, 0.5)},
   {"name": "Sinistro", "intro": "Nota lunga = sinistro: tieni premuto fino alla fine.", "scroll": 1.5, "beats": 24, "make": p_holds},
   {"name": "Finte", "intro": "FINTA dorata: non toccarla.", "scroll": 1.36, "beats": 24, "make": p_fakes},
   {"name": "Doppio passo", "intro": "Anello bianco: tocca con due pollici insieme.", "scroll": 1.28, "beats": 24, "make": p_double},
   {"name": "Scivolata", "intro": "Rombo viola: swipe verso l'alto per saltare l'entrata.", "scroll": 1.2, "beats": 24, "make": p_swipe},
   {"name": "Tiro", "intro": "Tutto insieme: lunghe, finte, doppio passo, scivolata. Chiudi con il tiro.", "scroll": 1.12, "beats": 40, "make": p_finale([p_holds, p_fakes, p_double, p_swipe, p_all03, p_burst, p_triplet, p_all03, p_all03])}]},
 {"id": "ch05_tunnel", "seed": 505, "chapter": 5, "title": "Cap. 05 · Il tunnel", "place": "tunnel",
  "rival": "isagi", "rival_pose": "focused", "bpm": 88, "duel_label": "Battito sotto controllo",
  "subtitle": "Il pubblico rumoreggia. Segui il battito e respira.",
  "win_text": "Il pubblico sparisce", "lose_text": "Il battito è ancora alto",
  "music": {"style": "epic", "root": 38, "prog": [[0, "m"], [10, "M"], [5, "m"], [7, "M"]]},
  "phases": [
   {"name": "Battito", "intro": "Segui il battito: SX poi DX.", "scroll": 1.8, "beats": 20, "make": p_heart},
   {"name": "Respiro", "intro": "Note lunghe: inspira tenendo premuto, lascia alla fine.", "scroll": 1.7, "beats": 24, "make": p_breath},
   {"name": "Pressione", "intro": "I flash del pubblico sono FINTE: non toccarle.", "scroll": 1.55, "beats": 24, "make": p_fakes},
   {"name": "Inversione", "intro": "Il rumore ti confonde: SX e DX si scambiano. Corsia sinistra = pollice destro.", "scroll": 1.5, "beats": 24, "make": p_taps(1.0, 0.55), "invert": True},
   {"name": "In campo", "intro": "Tutto insieme: battito, respiro, flash, inversione. Poi swipe ed entra in campo.", "scroll": 1.35, "beats": 40, "make": p_finale([p_heart, p_breath, p_fakes, p_taps(1.0, 0.55), p_double, p_all05, p_burst, p_all05, p_swipe], inverted=(3, 7))}]},
]

if __name__ == "__main__":
    music = "--no-music" not in sys.argv
    if music:
        import gen_music
        os.makedirs(MUSIC, exist_ok=True)
    for spec in CHARTS:
        notes, phases, end, inverts = build(spec)
        data = {k: v for k, v in spec.items() if k not in ("phases", "seed")}
        data["music"] = "res://story/minigames/music/%s.ogg" % spec["id"]
        data.update({"lead_in": 2.0, "offset": 0.0, "stars": [0.6, 0.8, 0.92], "phases": phases, "inverts": inverts, "notes": notes})
        with open(os.path.join(OUT, spec["id"] + ".json"), "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1)
        secs = (end + 2) * 60 / spec["bpm"]
        per = [sum(1 for x in notes if x.get("min", 0) <= lv) for lv in range(4)]
        kinds = {}
        for x in notes: kinds[x["type"]] = kinds.get(x["type"], 0) + 1
        print(spec["id"], "notes F/N/E/W", per, round(secs), "s", kinds, "late", sum(1 for x in notes if x.get("late")), "inverts", inverts)
        if music:
            length = gen_music.render(os.path.join(MUSIC, spec["id"] + ".ogg"), spec, phases, end)
            print("  music", round(length, 1), "s")
