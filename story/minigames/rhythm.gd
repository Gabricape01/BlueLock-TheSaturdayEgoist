extends Control
# Two-thumb rhythm minigame (landscape). Left half of the screen = left foot,
# right half = right foot. Judgement depends only on chart time and input time,
# so headless tests can drive it with advance()/press()/release()/swipe().
# Note types: tap, hold (keep pressed), drib (dribbling: keep pressed and
# slide the thumb left/right to follow the snaking trail, "path" = offsets
# -1..1 per beat), charge (charged shot: keep pressed, release exactly on the
# end beat), fake (do not touch, legacy), double (both
# thumbs together), swipe (flick up), shot (final double strike). Marked notes ("late") appear only in
# the last part of the lane; "inverts" beat ranges swap the thumbs. Levels: 0 Facile,
# 1 Normale, 2 Egoist (narrower windows, faster scroll, extra notes), 3 World
# Class (narrowest windows, fastest scroll, densest notes, 3 errors allowed).
# More rules: "chain" notes must all be hit (one miss breaks the whole chain),
# "foul" notes must not be touched (+2 Pressione), "jump" notes start in the
# other lane and switch at the last moment (a defender blocks it), "tempo"
# changes the BPM mid-song, "boss" beat ranges let the rival steal the combo on
# a mistake (hit RECOVER notes in a row to take it back), "challenge" gates the
# third star. Personal top 5 per track and level is saved in board_path.
# Music is swappable: "music" (file), "bpm", "offset" (seconds to beat 0),
# "lead_in" (seconds of audio before the clock reaches 0) and "tempo".
signal finished(ok: bool, stars: int, stats: Dictionary)
signal exit_requested
## Story mode only: the end panel offers "Continua" instead of the menu.
signal continue_requested
var story_mode := false
var ego: Array = []
var meta_left := 0.0
var meta_used := false
var foul_free := false
# Stars needed to go on in the story (the next chapter opens only with these).
var pass_stars := 1

const Art = preload("res://story/art.gd")
const Sprites = preload("res://story/sprites.gd")
const PERFECT := 0.05
const GOOD := 0.11
const LATE := 0.16
const HOLD_GRACE := 0.12
const SWIPE_DISTANCE := 60.0
const LANE_X: Array[float] = [215.0, 1065.0]
const LANE_TOP := 96.0
const HIT_Y := 612.0
const SPAWN_Y := 120.0
const RADIUS := 50.0
const HIT_RADIUS := 74.0
const CYAN := Color("60ecff")
const PINK := Color("ff6fb0")
const GOLD := Color("ffd66b")
const RED := Color("ff6b6b")
const GREEN := Color("69ffb7")
const VIOLET := Color("8f6bff")
const PALE := Color("afc8dc")
const INK := Color("061325")
const RATE := 22050
const PRESSABLE := ["tap", "hold", "drib", "charge", "fake", "double", "shot", "foul"]
const LONG := ["hold", "drib", "charge"]
# Dribbling: lateral shift of the trail at the hit line (px), how far the
# thumb may stray per level, and for how long before the ball is lost.
const DRIB_SHIFT := 110.0
const DRIB_TOL := [90.0, 72.0, 64.0, 56.0]
const DRIB_GRACE := 0.25
const LEVEL_NAMES := ["Facile", "Normale", "Egoist", "World Class"]
const PERFECT_W := [0.075, 0.05, 0.04, 0.032]
const GOOD_W := [0.165, 0.11, 0.09, 0.075]
const LATE_W := [0.24, 0.16, 0.13, 0.11]
const SCROLL_K := [1.25, 1.0, 0.92, 0.85]
# Slowest a lane may get: hardness comes from patterns, not from speed.
const MIN_SCROLL := 1.3
const PRESSURE_LIMIT := [8, 5, 5, 3]
const LATE_SHOW := 0.25
const JUMP_AT := 0.3
const RECOVER := 8
const FOUL_PRESSURE := 2
# Ego abilities, bought with campaign XP and equipped from the briefing.
const EGO := [
	{"id": "vita", "name": "Seconda vita", "text": "Un errore in più prima di essere pressato.", "xp": 40},
	{"id": "bomber", "name": "Istinto da bomber", "text": "Il Flow si carica il 50% più in fretta.", "xp": 80},
	{"id": "meta", "name": "Metavisione", "text": "Una volta per brano: 3 secondi al rallentatore (tasto META).", "xp": 140},
	{"id": "corpo", "name": "Corpo a corpo", "text": "Il primo fallo non ti costa Pressione.", "xp": 200},
]
const META_TIME := 3.0
const META_SPEED := 0.75
const BOARD_SIZE := 5

var chart: Dictionary = {}
var notes: Array = []
var phases: Array = []
var phase_index := -1
var spb := 0.5
var t := -2.0
var lead_in := 2.0
var latency := 0.0
var assist := false
var level := 1
var pressure := 0
var knocked := false
var pressure_on := true  # tests can switch the knock-out off
var hints: Array = []
var inverts: Array = []  # [start, end] seconds with SX/DX swapped
var was_inverted := false
var tempo: Array = []  # [beat, bpm, start seconds]
var calls: Array = []  # call-and-response: the rival's phrase, shown but not judged
var tempo_index := 0
var bosses: Array = []  # [start, end] seconds
var stolen := 0
var recover_left := 0
var boss_on := false
var board_path := ""
var board: Array = []
var board_rank := -1
var challenge_label: Label
var boss_tag: Label
var running := false
var paused := false
var done := false
var held: Array[bool] = [false, false]
# Thumb x on screen per half (NAN = keyboard / autoplay: no steering check).
var finger_x: Array[float] = [NAN, NAN]
var touches := {}
var stats := {}
var canvas: Control
var flash: Array[float] = [0.0, 0.0]
var duel := 0.5
var flow := 0.0
var flow_time := 0.0
var points := 0
var player: AudioStreamPlayer
var use_audio := false
var score_label: Label
var combo_label: Label
var grade_label: Label
var plus_label: Label
var banner: Label
var banner_sub: Label
var banner_bg: ColorRect
var under: Control
var duel_caption: Label
var pills: Array = []
var grise: TextureRect
var rival: TextureRect
var aura: ColorRect
var pause_panel: Control
var end_panel: Control

func setup(data: Dictionary, assisted: bool = false, latency_ms: float = 0.0, lvl: int = -1) -> void:
	chart = data
	level = clampi(lvl, 0, LEVEL_NAMES.size() - 1) if lvl >= 0 else (0 if assisted else 1)
	assist = level == 0
	latency = latency_ms / 1000.0
	lead_in = float(chart.get("lead_in", 2.0))
	spb = 60.0 / float(chart.get("bpm", 100))
	tempo.clear()
	var segs: Array = chart.get("tempo", [])
	if segs.is_empty() or float(segs[0].b) > 0.0: segs = [{"b": 0.0, "bpm": chart.get("bpm", 100)}] + segs
	var start := 0.0
	for k in segs.size():
		if k > 0: start += (float(segs[k].b) - float(segs[k - 1].b)) * 60.0 / float(segs[k - 1].bpm)
		tempo.append([float(segs[k].b), float(segs[k].bpm), start])
	tempo_index = 0
	notes.clear()
	calls.clear()
	held = [false, false]
	finger_x = [NAN, NAN]
	touches.clear()
	for raw in chart.get("notes", []):
		if int(raw.get("min", 0)) > level: continue
		var b := float(raw.get("b", 0.0))
		if str(raw.get("type", "")) == "call":
			calls.append({"t": beat_time(b), "side": 0 if str(raw.get("side", "L")) == "L" else 1, "touched": false})
			continue
		notes.append({
			"t": beat_time(b),
			"side": 0 if str(raw.get("side", "L")) == "L" else 1,
			"type": str(raw.get("type", "tap")),
			"len": beat_time(b + float(raw.get("len", 0.0))) - beat_time(b),
			"state": "wait",
			"grade": "",
			"late": bool(raw.get("late", false)),
			"chain": int(raw.get("chain", -1)),
			"jump": bool(raw.get("jump", false)),
			"path": raw.get("path", []),
			"off": 0.0,
		})
	notes.sort_custom(func(a, b): return a.t < b.t)
	phases.clear()
	for raw in chart.get("phases", [{"b": 0.0, "name": "Ritmo", "intro": "", "scroll": chart.get("scroll", 1.6)}]):
		phases.append({"t": beat_time(float(raw.get("b", 0.0))), "name": str(raw.get("name", "")), "intro": str(raw.get("intro", "")), "scroll": float(raw.get("scroll", 1.6)), "invert": bool(raw.get("invert", false))})
	meta_left = 0.0
	meta_used = false
	foul_free = ego.has("corpo")
	stats = {"calls_hit": 0, "perfect": 0, "good": 0, "miss": 0, "fake_hit": 0, "dodged": 0, "combo": 0, "max_combo": 0, "phrases": 0, "flows": 0, "notes": notes.size(), "score": 0, "level": LEVEL_NAMES[level], "knocked": false,
		"fouls": 0, "goals": 0, "shots_out": 0, "dribbles": 0, "balls_lost": 0, "chains": 0, "chains_broken": 0, "steals": 0, "recovered": 0, "challenge": false}
	bosses.clear()
	for raw in chart.get("boss", []):
		bosses.append([beat_time(float(raw[0])), beat_time(float(raw[1]))])
	stolen = 0
	recover_left = 0
	boss_on = false
	board_rank = -1
	pressure = 0
	knocked = false
	was_inverted = false
	inverts.clear()
	for raw in chart.get("inverts", []):
		inverts.append([beat_time(float(raw[0])), beat_time(float(raw[1]))])
	for raw in chart.get("phases", []):
		# legacy: a whole phase flagged as inverted
		if bool(raw.get("invert", false)):
			var k: int = chart.phases.find(raw)
			var end_b: float = float(chart.phases[k + 1].b) if k + 1 < chart.phases.size() else 99999.0
			inverts.append([beat_time(float(raw.b)), beat_time(end_b)])
	t = -lead_in
	phase_index = -1
	duel = 0.5
	flow = 0.0
	flow_time = 0.0
	points = 0
	done = false
	running = true
	paused = false

func beat_time(b: float) -> float:
	var seg: Array = [0.0, 60.0 / spb, 0.0]
	for s in tempo:
		if b >= s[0]: seg = s
	return float(chart.get("offset", 0.0)) + seg[2] + (b - seg[0]) * 60.0 / seg[1]

func bpm_at(time: float) -> float:
	var bpm := 60.0 / spb
	for s in tempo:
		if time >= beat_time(s[0]): bpm = s[1]
	return bpm

func boss_at(time: float) -> bool:
	for r in bosses:
		if time >= r[0] and time < r[1]: return true
	return false

# Third star needs the track's challenge: zero errors, a combo, or PERFETTO share.
func challenge() -> Dictionary:
	return chart.get("challenge", {})

func challenge_text() -> String:
	var c := challenge()
	match str(c.get("type", "")):
		"no_miss": return "Zero errori"
		"combo": return "Combo %d" % int(c.get("value", 50))
		"perfect": return "PERFETTO almeno %d%%" % int(round(float(c.get("value", 0.9)) * 100.0))
	return ""

func challenge_met() -> bool:
	var c := challenge()
	match str(c.get("type", "")):
		"no_miss": return stats.miss == 0 and stats.fake_hit == 0 and stats.fouls == 0 and stats.calls_hit == 0
		"combo": return stats.max_combo >= int(c.get("value", 50))
		"perfect":
			var hits: int = stats.perfect + stats.good
			return hits > 0 and float(stats.perfect) / hits >= float(c.get("value", 0.9))
	return true

func window() -> float:
	return GOOD_W[level]

func perfect_window() -> float:
	return PERFECT_W[level]

func late_window() -> float:
	return LATE_W[level]

func inverted_at(time: float) -> bool:
	for r in inverts:
		if time >= r[0] and time < r[1]: return true
	return false

# Lane hit by a thumb (input side): swapped during an inversion phase.
func lane_for(side: int, time: float) -> int:
	return 1 - side if inverted_at(time) else side

# Thumb that must hit a lane at a given time (used by tests and demos).
func thumb_for(lane: int, time: float) -> int:
	return lane_for(lane, time)

func song_length() -> float:
	var last := 0.0
	for n in notes: last = maxf(last, n.t + n.len)
	return last + 1.5

func phase_at(time: float) -> int:
	var i := 0
	for k in phases.size():
		if time >= phases[k].t: i = k
	return i

func scroll_at(time: float) -> float:
	if phases.is_empty(): return 1.6
	return maxf(MIN_SCROLL, float(phases[phase_at(time)].scroll)) * SCROLL_K[level]

func multiplier() -> int:
	return mini(4, 1 + int(stats.get("combo", 0) / 10)) * (2 if flow_time > 0.0 else 1)

# ---------------- scene ----------------
func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	build()
	use_audio = DisplayServer.get_name() != "headless" and chart.get("music", true) != null
	if use_audio:
		player = AudioStreamPlayer.new()
		var music_path := str(chart.get("music", ""))
		var music: AudioStream = load(music_path) if music_path != "" and ResourceLoader.exists(music_path) else null
		player.stream = music if music != null else build_track()
		add_child(player)
		player.play()

func build() -> void:
	var back := Art.art(self, Art.place(str(chart.get("place", "campo"))), 0, 0, 1280, 720)
	back.modulate = Color(0.36, 0.4, 0.5)
	rect(Vector2.ZERO, Vector2(1280, 720), Color("04101f8c"))
	var stage := Control.new()
	stage.position = Vector2(372, 210)
	stage.size = Vector2(536, 430)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	aura = rect(Vector2(0, 40), Vector2(300, 390), Color(CYAN, 0.0), stage)
	grise = actor(stage, "grise", "focused", 0.32, 410)
	var rival_name := str(chart.get("rival", ""))
	if rival_name != "": rival = actor(stage, rival_name, str(chart.get("rival_pose", "focused")), 0.76, 360)
	under = Control.new()
	under.size = Vector2(1280, 720)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.draw.connect(paint_lanes)
	add_child(under)
	move_child(under, 2)
	for side in 2:
		var hint := label(["SX", "DX"][side], LANE_X[side] - 60, HIT_Y - 30, 120, 40, 32, Color.WHITE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		outline(hint, 6)
		var thumb := label(["pollice sinistro", "pollice destro"][side], LANE_X[side] - 90, HIT_Y + 8, 180, 26, 13, Color("d9ecff"))
		thumb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		outline(thumb, 4)
		hints.append([hint, thumb])
	canvas = Control.new()
	canvas.size = Vector2(1280, 720)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(paint)
	add_child(canvas)
	rect(Vector2.ZERO, Vector2(1280, 96), Color("04101fd8"))
	var title := label(str(chart.get("title", "Ritmo")).to_upper(), 36, 8, 760, 40, 26, CYAN)
	Art.headline(title)
	var row := HBoxContainer.new()
	row.position = Vector2(36, 52)
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for k in phases.size():
		var pill := Label.new()
		pill.text = "%d · %s" % [k + 1, phases[k].name] if k < phases.size() - 1 else str(phases[k].name).to_upper()
		pill.add_theme_font_size_override("font_size", 14)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pill)
		pills.append(pill)
	style_pills()
	score_label = label("0", 820, 4, 260, 48, 34, Color.WHITE)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	outline(score_label, 6)
	if ego.has("meta"):
		var meta := button("META", 1130, 96, 110, use_meta)
		meta.name = "Meta"
	var pause_button := button("II", 1150, 18, 90, toggle_pause)
	pause_button.name = "Pause"
	pause_button.add_theme_font_size_override("font_size", 26)
	label("FLOW", 400, 106, 70, 24, 15, CYAN)
	label("PRESSIONE", 918, 104, 130, 24, 14, RED).name = "PressureTag"
	var tag := label("LIVELLO " + LEVEL_NAMES[level].to_upper(), 880, 52, 200, 24, 14, [PALE, PALE, GOLD, RED][level])
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.name = "LevelTag"
	challenge_label = label(("★3 · " + challenge_text()) if challenge_text() != "" else "", 760, 72, 320, 22, 13, GOLD)
	challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	challenge_label.name = "Challenge"
	boss_tag = label("BOSS", 922, 146, 70, 26, 18, RED)
	boss_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	outline(boss_tag, 5)
	boss_tag.visible = false
	label("GRISE", 380, 140, 90, 30, 17, CYAN)
	var rival_tag := label(str(chart.get("rival", "")).to_upper(), 810, 140, 100, 30, 17, RED)
	rival_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	duel_caption = label(str(chart.get("duel_label", "Spazio guadagnato")) + ": porta la barra a destra", 380, 166, 520, 24, 13, PALE)
	duel_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_label = label("", 372, 196, 536, 70, 54, CYAN)
	grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(grade_label, 10)
	plus_label = label("", 372, 262, 536, 34, 22, GOLD)
	plus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(plus_label, 6)
	combo_label = label("", 372, 626, 536, 60, 40, Color.WHITE)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(combo_label, 10)
	banner_bg = rect(Vector2(330, 296), Vector2(620, 128), Color("04101fd0"))
	banner_bg.modulate.a = 0.0
	banner = label("", 340, 300, 600, 56, 34, GOLD)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(banner, 10)
	banner_sub = label("", 340, 356, 600, 64, 20, Color.WHITE)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(banner_sub, 6)

func rect(pos: Vector2, dim: Vector2, color: Color, parent: Control = self) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = dim
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func outline(l: Label, width: int) -> void:
	l.add_theme_constant_override("outline_size", width)
	l.add_theme_color_override("font_outline_color", INK)

func style_pills() -> void:
	for k in pills.size():
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(12)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		var color := Color("7f9bb5")
		box.bg_color = Color("12263d")
		if k < phase_index:
			box.bg_color = Color("0f3b4a")
			color = CYAN
		elif k == phase_index:
			box.bg_color = GOLD
			color = INK
		pills[k].add_theme_stylebox_override("normal", box)
		pills[k].add_theme_color_override("font_color", color)

func actor(stage: Control, who: String, pose_name: String, x: float, height: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Sprites.texture(who, pose_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(height * 0.83, height)
	r.position = Vector2(stage.size.x * x - r.size.x * 0.5, stage.size.y - height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_meta("who", who)
	r.set_meta("home", r.position)
	stage.add_child(r)
	return r

func pose(r: TextureRect, name: String) -> void:
	if r == null: return
	var tex := Sprites.texture(str(r.get_meta("who")), name)
	if tex != null: r.texture = tex

func label(words: String, x: float, y: float, w: float, h: float, px: int, color: Color, parent: Control = self) -> Label:
	var l := Label.new()
	l.text = words
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(words: String, x: float, y: float, w: float, action: Callable, parent: Control = self, lit: bool = false) -> Button:
	var b := Button.new()
	b.text = words
	b.position = Vector2(x, y)
	b.size = Vector2(w, 60)
	Art.button(b, lit)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

# Original percussion generated at runtime, locked to the chart BPM.
func build_track() -> AudioStreamWAV:
	var total := int((lead_in + song_length()) * RATE)
	var data := PackedByteArray()
	data.resize(total * 2)
	var kick := PackedFloat32Array()
	for i in int(0.16 * RATE):
		var s := float(i) / RATE
		kick.append(sin(TAU * (50.0 + 90.0 * exp(-s * 28.0)) * s) * exp(-s * 18.0) * 0.8)
	var hat := PackedFloat32Array()
	var noise := 12345
	for i in int(0.035 * RATE):
		noise = (noise * 1103515245 + 12345) & 0x7fffffff
		hat.append((float(noise) / 0x7fffffff * 2.0 - 1.0) * exp(-float(i) / RATE * 90.0) * 0.22)
	var snare := PackedFloat32Array()
	for i in int(0.09 * RATE):
		noise = (noise * 1103515245 + 12345) & 0x7fffffff
		var s := float(i) / RATE
		snare.append(((float(noise) / 0x7fffffff * 2.0 - 1.0) * 0.5 + sin(TAU * 190.0 * s) * 0.5) * exp(-s * 30.0) * 0.45)
	var beats := int(ceil(song_length() / spb)) + 4
	for k in beats:
		var at := lead_in + beat_time(float(k))
		var level := phase_at(beat_time(float(k)))
		write(data, int(at * RATE), snare if k % 2 == 1 and level >= 1 else kick, 1.0 if k % 4 == 0 else 0.75)
		write(data, int((at + spb * 0.5) * RATE), hat, 1.0)
		if level >= 3: write(data, int((at + spb * 0.25) * RATE), hat, 0.6)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav

func write(data: PackedByteArray, start: int, samples: PackedFloat32Array, amp: float) -> void:
	if start < 0: return
	for i in samples.size():
		var at := (start + i) * 2
		if at + 1 >= data.size(): return
		data.encode_s16(at, int(clampf(samples[i] * amp, -1.0, 1.0) * 32000.0))

# ---------------- clock and judgement ----------------
func _process(dt: float) -> void:
	if not running or paused or done: return
	advance(dt)

func advance(dt: float) -> void:
	if done or paused: return
	if meta_left > 0.0:
		var slowed := minf(dt, meta_left)
		meta_left -= slowed
		dt = slowed * META_SPEED + (dt - slowed)
		if meta_left <= 0.0:
			meta_left = 0.0
			end_meta()
	t += dt
	if use_audio and player != null and player.playing:
		var heard := player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - lead_in
		if absf(heard - t) > 0.03: t = heard
	var now := t - latency
	for side in 2: flash[side] = maxf(0.0, flash[side] - dt * 4.0)
	if flow_time > 0.0:
		flow_time = maxf(0.0, flow_time - dt)
		flow = flow_time / 8.0
		if flow_time == 0.0: set_flow_visual(false)
	if inverted_at(now) != was_inverted:
		set_hints(not was_inverted)
		if was_inverted: show_grade("⇄ INVERSIONE", GOLD)
	var p := phase_at(now)
	if p != phase_index and now >= -0.5:
		phase_index = p
		announce(p)
	var ti := 0
	for k in tempo.size():
		if now >= beat_time(tempo[k][0]): ti = k
	if ti != tempo_index:
		var faster: bool = tempo[ti][1] > tempo[tempo_index][1]
		tempo_index = ti
		show_grade(("ACCELERA!  %d BPM" if faster else "RALLENTA  %d BPM") % int(tempo[ti][1]), GOLD)
	var boss_now := boss_at(now)
	if boss_now != boss_on:
		boss_on = boss_now
		set_boss_visual(boss_on)
		if boss_on: show_grade("%s TI SFIDA!" % str(chart.get("rival", "rivale")).to_upper(), RED)
		elif stolen > 0:
			show_grade("COMBO PERSA", RED)
			stolen = 0
			recover_left = 0
	for n in notes:
		if done: break
		if n.state == "wait" and now > n.t + late_window():
			if n.type == "fake" or n.type == "foul":
				n.state = "dodged"
				stats.dodged += 1
				success("PULITO" if n.type == "foul" else "EVITATA", GREEN, 100)
			else:
				n.state = "miss"
				if n.chain >= 0: break_chain(n.chain)
				else: fail("MANCATO")
		elif n.state == "holding" and n.type == "drib" and not steer_ok(n, now, dt): continue
		elif n.state == "holding" and now >= n.t + n.len:
			n.state = "hit"
			if n.type == "drib":
				stats.dribbles += 1
				success("DRIBBLING!", VIOLET, 400)
			else: success(n.grade.to_upper(), CYAN, 200)
		elif n.state == "charging" and now > n.t + n.len + late_window():
			n.state = "miss"
			stats.shots_out += 1
			fail("FUORI! TROPPO TARDI")
	if canvas != null: canvas.queue_redraw()
	if under != null: under.queue_redraw()
	if not done and t >= song_length(): complete()

func announce(p: int) -> void:
	style_pills()
	if not is_instance_valid(banner) or p >= phases.size(): return
	banner.text = ("FASE %d · %s" % [p + 1, str(phases[p].name).to_upper()]) if p < phases.size() - 1 else "FINALE · " + str(phases[p].name).to_upper()
	banner_sub.text = str(phases[p].intro)
	set_hints(inverted_at(t - latency))
	for item in [banner, banner_sub, banner_bg]: item.modulate.a = 1.0
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_interval(2.2)
		tw.tween_property(banner, "modulate:a", 0.0, 0.4)
		tw.parallel().tween_property(banner_sub, "modulate:a", 0.0, 0.4)
		tw.parallel().tween_property(banner_bg, "modulate:a", 0.0, 0.4)

func set_hints(inv: bool) -> void:
	was_inverted = inv
	for side in hints.size():
		hints[side][0].text = (["DX", "SX"] if inv else ["SX", "DX"])[side]
		hints[side][0].add_theme_color_override("font_color", GOLD if inv else Color.WHITE)
		hints[side][1].text = (["pollice destro", "pollice sinistro"] if inv else ["pollice sinistro", "pollice destro"])[side]

func press(side: int) -> void:
	if done or paused or not running: return
	var now := t - latency
	var lane := lane_for(side, now)
	held[side] = true
	flash[lane] = 1.0
	var best: Dictionary = {}
	for n in notes:
		if n.side != lane or n.state != "wait" or not n.type in PRESSABLE: continue
		if absf(n.t - now) <= window():
			best = n
			break
	if best.is_empty():
		touch_call(lane, now)
		return
	if best.type == "fake":
		best.state = "fake_hit"
		stats.fake_hit += 1
		fail("FINTA!")
		return
	if best.type == "foul":
		best.state = "foul_hit"
		stats.fouls += 1
		if foul_free:
			foul_free = false
			stats.combo = 0
			show_grade("CORPO A CORPO!", GOLD)
			return
		pressure += FOUL_PRESSURE - 1
		fail("FALLO!")
		return
	var off := absf(best.t - now)
	best.grade = "perfetto" if off <= perfect_window() else "buono"
	feint(lane)
	if best.type == "hold" or best.type == "drib":
		best.state = "holding"
		best.off = 0.0
		count_grade(best.grade)
		show_grade("DRIBBLA!" if best.type == "drib" else "TIENI!", VIOLET if best.type == "drib" else GOLD)
		return
	if best.type == "charge":
		# graded at release: the press only starts the charge
		best.state = "charging"
		show_grade("CARICA...", GOLD)
		return
	best.state = "hit"
	count_grade(best.grade)
	var base := 300 if best.grade == "perfetto" else 150
	var title: String = best.grade.to_upper() + "!"
	if best.chain >= 0 and chain_left(best.chain) == 0:
		stats.chains += 1
		title = "CATENA!"
		base += 150 * chain_size(best.chain)
	if best.type == "double" or best.type == "shot":
		var mate := partner(best)
		if not mate.is_empty() and mate.state == "hit":
			title = "GOL!" if best.type == "shot" else "DOPPIO PASSO!"
			base += 600 if best.type == "shot" else 200
			if best.type == "shot": push_duel(1.0)
	success(title, CYAN if best.grade == "perfetto" else Color.WHITE, base)

func chain_left(id: int) -> int:
	var left := 0
	for n in notes:
		if n.chain == id and n.state == "wait": left += 1
	return left

func chain_size(id: int) -> int:
	var size := 0
	for n in notes:
		if n.chain == id: size += 1
	return size

# One note of a chain missed: the whole chain is lost, hits included.
func break_chain(id: int) -> void:
	for n in notes:
		if n.chain != id: continue
		if n.state == "hit":
			if n.grade == "perfetto": stats.perfect -= 1
			else: stats.good -= 1
		n.state = "broken"
	stats.chains_broken += 1
	fail("CATENA SPEZZATA")

func set_boss_visual(on: bool) -> void:
	if is_instance_valid(boss_tag): boss_tag.visible = on
	if is_instance_valid(rival): rival.modulate = Color(1.4, 0.8, 0.8) if on else Color.WHITE

func partner(n: Dictionary) -> Dictionary:
	for m in notes:
		if m != n and m.type == n.type and m.side != n.side and absf(m.t - n.t) < 0.01: return m
	return {}

func count_grade(grade: String) -> void:
	if grade == "perfetto": stats.perfect += 1
	else: stats.good += 1

func swipe(side: int) -> void:
	if done or paused or not running: return
	var now := t - latency
	var lane := lane_for(side, now)
	for n in notes:
		if n.side != lane or n.state != "wait" or n.type != "swipe": continue
		if absf(n.t - now) <= window() * 1.3:
			n.state = "hit"
			n.grade = "perfetto" if absf(n.t - now) <= perfect_window() * 1.6 else "buono"
			count_grade(n.grade)
			flash[lane] = 1.0
			success("SALTATA!", VIOLET, 350)
			return

func release(side: int) -> void:
	held[side] = false
	if done or not running: return
	var now := t - latency
	var lane := lane_for(side, now)
	for n in notes:
		if n.side == lane and n.state == "charging":
			release_shot(n, now)
		elif n.side == lane and n.state == "holding":
			if now >= n.t + n.len - HOLD_GRACE:
				n.state = "hit"
				if n.type == "drib":
					stats.dribbles += 1
					success("DRIBBLING!", VIOLET, 400)
				else: success(n.grade.to_upper() + "!", CYAN, 300)
			else: lose_hold(n, "PALLA PERSA" if n.type == "drib" else "RILASCIATO")

func lose_hold(n: Dictionary, text: String) -> void:
	n.state = "miss"
	if n.grade == "perfetto": stats.perfect -= 1
	else: stats.good -= 1
	if n.type == "drib": stats.balls_lost += 1
	fail(text)

# Charged shot: the release is the judged moment (end of the note).
func release_shot(n: Dictionary, now: float) -> void:
	var off: float = now - (n.t + n.len)
	if absf(off) > window():
		n.state = "miss"
		stats.shots_out += 1
		fail("TIRO DEBOLE" if off < 0.0 else "FUORI!")
		return
	n.state = "hit"
	n.grade = "perfetto" if absf(off) <= perfect_window() else "buono"
	count_grade(n.grade)
	stats.goals += 1
	flash[n.side] = 1.0
	push_duel(0.25 if n.grade == "perfetto" else 0.12)
	success("GOL!" if n.grade == "perfetto" else "GOL SPORCO", GOLD if n.grade == "perfetto" else Color.WHITE, 700 if n.grade == "perfetto" else 350)

# Trail offset (-1..1) of a dribbling note at a given time: still on each beat,
# then a quick slide to the next offset.
func drib_offset(n: Dictionary, time: float) -> float:
	var path: Array = n.get("path", [])
	if path.is_empty() or n.len <= 0.0: return 0.0
	if path.size() == 1: return float(path[0])
	var u := clampf((time - n.t) / n.len, 0.0, 1.0) * float(path.size() - 1)
	var i := mini(int(u), path.size() - 2)
	return lerpf(float(path[i]), float(path[i + 1]), smoothstep(0.35, 0.85, u - float(i)))

func drib_tolerance() -> float:
	return DRIB_TOL[level]

# Steering check while dribbling: false when the ball was just lost.
func steer_ok(n: Dictionary, now: float, dt: float) -> bool:
	var thumb := thumb_for(n.side, now)
	var fx: float = finger_x[thumb]
	if is_nan(fx): return true
	var want: float = LANE_X[thumb] + drib_offset(n, now) * DRIB_SHIFT
	if absf(fx - want) <= drib_tolerance():
		n.off = 0.0
		return true
	n.off += dt
	if n.off < DRIB_GRACE: return true
	lose_hold(n, "PALLA PERSA")
	return false

# Tests and keyboard: put a thumb at a horizontal position (NAN = no check).
func steer(side: int, x: float) -> void:
	finger_x[side] = x

func push_duel(amount: float) -> void:
	duel = clampf(duel + amount, 0.0, 1.0)
	if duel >= 1.0:
		stats.phrases += 1
		points += 1000 * multiplier()
		duel = 0.45
		show_plus("%s!  +%d" % [str(chart.get("duel_label", "Superato")).to_upper(), 1000 * multiplier()])
		pose(rival, "surprised")

func success(text: String, color: Color, base: int) -> void:
	pressure = 0
	stats.combo += 1
	if stolen > 0:
		recover_left -= 1
		if recover_left <= 0:
			stats.combo += stolen
			stats.max_combo = maxi(stats.max_combo, stats.combo)
			stats.recovered += 1
			text = "COMBO RIPRESA!  +%d" % stolen
			color = GOLD
			stolen = 0
	stats.max_combo = maxi(stats.max_combo, stats.combo)
	var gained := base * multiplier()
	points += gained
	stats.score = points
	if flow_time <= 0.0:
		flow = minf(1.0, flow + (0.0525 if ego.has("bomber") else 0.035))
		if flow >= 1.0:
			flow_time = 8.0
			stats.flows += 1
			set_flow_visual(true)
			text = "FLOW!"
			color = CYAN
	show_grade(text, color)
	show_plus("+%d%s" % [gained, ("  ×%d" % multiplier()) if multiplier() > 1 else ""])
	push_duel(0.06 if base >= 300 else 0.04)
	pose(grise, "determined" if stats.combo >= 8 else "focused")

func fail(text: String) -> void:
	if boss_on and stats.combo >= 5 and stolen == 0:
		stolen = stats.combo
		recover_left = RECOVER
		stats.steals += 1
		text = "%s RUBA LA COMBO ×%d" % [str(chart.get("rival", "rivale")).to_upper(), stolen]
	elif stolen > 0:
		recover_left = RECOVER
	stats.combo = 0
	if text != "FINTA!": stats.miss += 1
	if flow_time <= 0.0: flow = maxf(0.0, flow - 0.15)
	duel = clampf(duel - 0.08, 0.0, 1.0)
	pressure += 1
	show_grade(text, RED)
	show_plus("")
	pose(grise, "surprised")
	pose(rival, str(chart.get("rival_pose", "focused")))
	if pressure_on and pressure >= pressure_limit() and not done:
		knocked = true
		stats.knocked = true
		complete()

func set_flow_visual(on: bool) -> void:
	if is_instance_valid(aura): aura.color = Color(CYAN, 0.18 if on else 0.0)
	if is_instance_valid(grise): grise.modulate = Color(1.15, 1.3, 1.4) if on else Color.WHITE

func show_grade(text: String, color: Color) -> void:
	if is_instance_valid(score_label): score_label.text = format_points(points)
	if not is_instance_valid(grade_label): return
	grade_label.text = text
	grade_label.add_theme_color_override("font_color", color)
	combo_label.text = ("%d COMBO" % stats.combo) if stats.combo >= 3 else ""
	if stolen > 0: combo_label.text = "RIPRENDI LA COMBO: %d" % recover_left
	if is_inside_tree():
		grade_label.pivot_offset = grade_label.size * 0.5
		grade_label.scale = Vector2(1.25, 1.25)
		create_tween().tween_property(grade_label, "scale", Vector2.ONE, 0.12)

func show_plus(text: String) -> void:
	if is_instance_valid(plus_label): plus_label.text = text

static func format_points(value: int) -> String:
	var s := str(value)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func feint(side: int) -> void:
	if grise == null or not is_inside_tree(): return
	var home: Vector2 = grise.get_meta("home")
	var tw := grise.create_tween()
	tw.tween_property(grise, "position", home + Vector2(-34.0 if side == 0 else 34.0, 0), 0.06)
	tw.tween_property(grise, "position", home, 0.12)

func accuracy() -> float:
	if notes.is_empty(): return 0.0
	var total := 0.0
	for n in notes:
		match n.state:
			"hit": total += 1.0 if n.grade == "perfetto" else 0.65
			"dodged": total += 1.0
	# Each rival call tapped cancels a perfect note: spamming is never free.
	total -= stats.get("calls_hit", 0)
	return maxf(0.0, total) / notes.size()

# Accuracy over the notes already judged, for the pause menu.
func accuracy_so_far() -> float:
	var total := 0.0
	var seen := 0
	for n in notes:
		if n.state in ["wait", "holding", "charging"]: continue
		seen += 1
		if n.state == "hit": total += 1.0 if n.grade == "perfetto" else 0.65
		elif n.state == "dodged": total += 1.0
	if seen == 0: return 1.0
	return maxf(0.0, total - stats.get("calls_hit", 0)) / seen

# Tapping the rival's phrase (gold rings) instead of waiting to answer it.
func touch_call(lane: int, now: float) -> void:
	for c in calls:
		if c.side != lane or c.touched: continue
		if absf(c.t - now) <= window():
			c.touched = true
			stats.calls_hit += 1
			fail("ASPETTA %s!" % str(chart.get("rival", "")).to_upper())
			return

func star_count() -> int:
	var acc := accuracy()
	var count := 0
	for threshold in chart.get("stars", [0.6, 0.8, 0.92]):
		if acc >= float(threshold): count += 1
	if count == 3 and not challenge_met(): count = 2
	return count

# Deterministic perfect run used by tests and QA: taps on time, holds to the
# end, swipes, skips fakes and fouls. Ends with finished emitted.
func autoplay() -> void:
	use_audio = false
	if player != null: player.stop()
	var events: Array = []
	for n in notes:
		if n.type == "fake" or n.type == "foul": continue
		var thumb := thumb_for(n.side, n.t)
		if n.type == "swipe":
			events.append([n.t, 2, thumb])
			continue
		events.append([n.t, 0, thumb])
		events.append([n.t + (n.len if n.type in LONG else 0.03), 1, thumb])
	events.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] == 1 and b[1] != 1))
	for e in events:
		var at: float = e[0] + latency
		if at > t: advance(at - t)
		if e[1] == 0: press(e[2])
		elif e[1] == 2: swipe(e[2])
		else: release(e[2])
	if song_length() + 0.1 > t: advance(song_length() + 0.1 - t)
	complete()

func complete() -> void:
	if done: return
	done = true
	running = false
	for n in notes:
		if n.state == "wait": n.state = "dodged" if n.type == "fake" else "miss"
		elif n.state == "holding": n.state = "hit"
		elif n.state == "charging": n.state = "miss"
	if player != null: player.stop()
	stats.accuracy = accuracy()
	stats.score = points
	var stars := 0 if knocked else star_count()
	stats.challenge = challenge_met() and not knocked
	stats.stars = stars
	save_board(stars)
	for l in [grade_label, combo_label, plus_label, banner, banner_sub]:
		if is_instance_valid(l): l.text = ""
	if is_instance_valid(banner_bg): banner_bg.modulate.a = 0.0
	show_end(stars)
	finished.emit(stars >= 1, stars, stats)

# Personal leaderboard: top BOARD_SIZE runs per track and level.
func board_key() -> String:
	return "%s_%d" % [str(chart.get("id", "track")), level]

func load_board() -> Array:
	if board_path == "": return []
	var cfg := ConfigFile.new()
	if cfg.load(board_path) != OK: return []
	return cfg.get_value("scores", board_key(), [])

func save_board(stars: int) -> void:
	board = load_board()
	board_rank = -1
	if board_path == "": return
	var run_id := Time.get_ticks_usec()
	board.append({"score": points, "acc": snappedf(accuracy(), 0.001), "stars": stars, "combo": stats.max_combo, "date": Time.get_date_string_from_system(), "run": run_id})
	board.sort_custom(func(a, b): return int(a.score) > int(b.score))
	board = board.slice(0, BOARD_SIZE)
	for k in board.size():
		if int(board[k].get("run", 0)) == run_id: board_rank = k
	var cfg := ConfigFile.new()
	cfg.load(board_path)
	cfg.set_value("scores", board_key(), board)
	cfg.save(board_path)

func show_end(stars: int) -> void:
	if not is_inside_tree(): return
	end_panel = panel(Vector2(1040, 470))
	var ok := stars >= 1
	var lost_text := "Pressato! %d errori di fila" % PRESSURE_LIMIT[level] if knocked else str(chart.get("lose_text", "Riprova"))
	var title := label(str(chart.get("win_text", "Prova superata")) if ok else lost_text, 40, 26, 960, 60, 40, CYAN if ok else RED, end_panel)
	Art.headline(title)
	label("★".repeat(stars) + "☆".repeat(3 - stars), 40, 90, 300, 60, 52, GOLD, end_panel).name = "Stars"
	var total := label(format_points(points), 300, 92, 300, 60, 44, Color.WHITE, end_panel)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("Precisione %d%%     Combo max %d     Flow ×%d" % [roundi(stats.accuracy * 100.0), stats.max_combo, stats.flows], 40, 164, 600, 30, 18, Color.WHITE, end_panel)
	label("Perfetti %d   Buoni %d   Mancati %d   Gol %d   Dribbling %d   Falli %d" % [stats.perfect, stats.good, stats.miss, stats.goals, stats.dribbles, stats.fouls], 40, 196, 600, 30, 18, PALE, end_panel)
	label("Catene %d (spezzate %d)   %s ×%d   Livello %s" % [stats.chains, stats.chains_broken, str(chart.get("duel_label", "Duelli")), stats.phrases, LEVEL_NAMES[level]], 40, 228, 600, 30, 18, PALE, end_panel)
	if challenge_text() != "":
		var met: bool = stats.challenge
		label("Sfida ★3: %s   %s" % [challenge_text(), "✓" if met else "✗"], 40, 262, 600, 30, 18, GREEN if met else RED, end_panel).name = "ChallengeResult"
	if board_path != "":
		label("CLASSIFICA PERSONALE · " + LEVEL_NAMES[level].to_upper(), 660, 100, 360, 28, 16, CYAN, end_panel)
		for k in board.size():
			var e: Dictionary = board[k]
			var row := label("%d.  %s   %d%%   %s" % [k + 1, format_points(int(e.score)), roundi(float(e.acc) * 100.0), "★".repeat(int(e.stars))], 660, 132 + k * 32, 360, 30, 18, GOLD if k == board_rank else Color.WHITE, end_panel)
			row.name = "Board%d" % k
		if board_rank == 0 and board.size() > 1: label("NUOVO RECORD!", 660, 300, 360, 30, 20, GOLD, end_panel)
	button("Riprova", 40, 370, 220, restart, end_panel, true).name = "Retry"
	if story_mode:
		if stars >= pass_stars:
			button("Continua  →", 280, 370, 300, func(): continue_requested.emit(), end_panel, true).name = "Continue"
		else:
			button("Esci", 280, 370, 300, func(): exit_requested.emit(), end_panel).name = "Exit"
			label("Servono %s per andare avanti" % "★".repeat(pass_stars), 600, 380, 420, 40, 20, GOLD, end_panel).name = "Gate"
	else:
		button("Menu minigiochi", 280, 370, 300, func(): exit_requested.emit(), end_panel).name = "Exit"

func panel(dim: Vector2) -> Control:
	var p := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("061325f2")
	box.set_corner_radius_all(18)
	box.border_color = CYAN
	box.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", box)
	p.size = dim
	p.position = (Vector2(1280, 720) - dim) * 0.5
	add_child(p)
	return p

func restart() -> void:
	if is_instance_valid(end_panel): end_panel.queue_free()
	if is_instance_valid(pause_panel): pause_panel.queue_free()
	setup(chart, assist, latency * 1000.0, level)
	end_meta()
	var meta := find_child("Meta", true, false)
	if meta is Button: meta.disabled = false
	announce_hints_reset()
	set_boss_visual(false)
	set_flow_visual(false)
	pose(grise, "focused")
	style_pills()
	for l in [grade_label, combo_label, plus_label, banner, banner_sub]:
		if is_instance_valid(l): l.text = ""
	if is_instance_valid(score_label): score_label.text = "0"
	if player != null:
		player.stream_paused = false
		player.play()

func announce_hints_reset() -> void:
	for side in hints.size():
		hints[side][0].text = ["SX", "DX"][side]
		hints[side][0].add_theme_color_override("font_color", Color.WHITE)
		hints[side][1].text = ["pollice sinistro", "pollice destro"][side]

func pressure_limit() -> int:
	return PRESSURE_LIMIT[level] + (1 if ego.has("vita") else 0)

# Metavisione: once per song, three seconds at three quarters speed. The
# music slows with the notes, so the audio clock stays in sync.
func use_meta() -> bool:
	if not ego.has("meta") or meta_used or done or not running or paused: return false
	meta_used = true
	meta_left = META_TIME
	stats["meta"] = true
	if player != null: player.pitch_scale = META_SPEED
	show_grade("METAVISIONE", CYAN)
	var b := find_child("Meta", true, false)
	if b is Button: b.disabled = true
	return true

func end_meta() -> void:
	if player != null: player.pitch_scale = 1.0

# Star goals, shown again in the pause menu.
func objectives_text() -> String:
	var th: Array = chart.get("stars", [0.6, 0.8, 0.92])
	var lines := ["OBIETTIVI   ·   precisione finora %d%%" % roundi(accuracy_so_far() * 100.0)]
	for k in th.size():
		lines.append("%s   precisione %d%%" % ["★".repeat(k + 1), roundi(float(th[k]) * 100.0)])
	if challenge_text() != "": lines[lines.size() - 1] += "   +   sfida: " + challenge_text()
	if story_mode and pass_stars > 0: lines.append("Per andare avanti nella storia servono %s" % "★".repeat(pass_stars))
	return "\n".join(lines)

func toggle_pause() -> void:
	if done: return
	paused = not paused
	if player != null: player.stream_paused = paused
	if paused:
		pause_panel = panel(Vector2(800, 400))
		label("Pausa", 40, 22, 500, 60, 40, Color.WHITE, pause_panel)
		var goals := label(objectives_text(), 40, 92, 720, 150, 20, Color.WHITE, pause_panel)
		goals.name = "Objectives"
		goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button("Riprendi", 40, 290, 220, toggle_pause, pause_panel, true)
		button("Ricomincia", 280, 290, 220, restart, pause_panel)
		button("Esci", 520, 290, 220, func(): exit_requested.emit(), pause_panel)
	elif is_instance_valid(pause_panel):
		pause_panel.queue_free()

# ---------------- input ----------------
func side_of(x: float) -> int:
	return 0 if x < 640.0 else 1

func begin_touch(id: int, pos: Vector2) -> void:
	if pos.y < 96.0: return
	var side := side_of(pos.x)
	touches[id] = {"side": side, "y": pos.y, "swiped": false}
	finger_x[side] = pos.x
	press(side)

func move_touch(id: int, pos: Vector2) -> void:
	if not touches.has(id): return
	finger_x[touches[id].side] = pos.x
	if touches[id].swiped: return
	if touches[id].y - pos.y >= SWIPE_DISTANCE:
		touches[id].swiped = true
		swipe(touches[id].side)

func end_touch(id: int) -> void:
	if not touches.has(id): return
	release(touches[id].side)
	finger_x[touches[id].side] = NAN
	touches.erase(id)

func _input(raw: InputEvent) -> void:
	if not is_visible_in_tree() or done or paused: return
	if not (raw is InputEventScreenTouch or raw is InputEventScreenDrag or raw is InputEventMouseButton or raw is InputEventMouseMotion): return
	if (raw is InputEventMouseButton or raw is InputEventMouseMotion) and raw.device == InputEvent.DEVICE_ID_EMULATION: return
	var event := make_input_local(raw)
	if event is InputEventScreenTouch:
		if event.pressed: begin_touch(event.index, event.position)
		else: end_touch(event.index)
	elif event is InputEventScreenDrag:
		move_touch(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: begin_touch(-1, event.position)
		else: end_touch(-1)
	elif event is InputEventMouseMotion:
		move_touch(-1, event.position)
		return
	else:
		return
	if event.position.y >= 96.0: get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo: return
	var side := -1
	if event.keycode in [KEY_A, KEY_LEFT]: side = 0
	elif event.keycode in [KEY_D, KEY_RIGHT]: side = 1
	elif event.pressed and event.keycode == KEY_W: swipe(0)
	elif event.pressed and event.keycode == KEY_UP: swipe(1)
	elif event.keycode in [KEY_ESCAPE, KEY_P] and event.pressed: toggle_pause()
	elif event.keycode == KEY_S and event.pressed: use_meta()
	if side < 0: return
	if event.pressed: press(side)
	else: release(side)

# ---------------- drawing ----------------
func progress_of(time: float) -> float:
	return 1.0 - (time - (t - latency)) / scroll_at(time)

func y_at(progress: float) -> float:
	return lerpf(SPAWN_Y, HIT_Y, progress)

func half_width(y: float) -> float:
	return lerpf(42.0, 132.0, clampf((y - LANE_TOP) / (720.0 - LANE_TOP), 0.0, 1.0))

func lane_color(side: int) -> Color:
	return CYAN if side == 0 else PINK

func paint_lanes() -> void:
	under.draw_rect(Rect2(470, 112, 300, 12), Color("12263d"))
	under.draw_rect(Rect2(470, 112, 300 * flow, 12), CYAN if flow_time > 0.0 else Color("3b7cff"))
	var limit: int = pressure_limit()
	for k in limit:
		var pip := Vector2(796.0 + k * 110.0 / limit, 118.0)
		var pr := minf(8.0, 50.0 / limit)
		under.draw_circle(pip, pr, INK)
		under.draw_circle(pip, pr - 2.0, RED if k < pressure else Color("2a3f57"))
	var bar := Rect2(470, 148, 340, 16)
	under.draw_rect(bar, Color(RED, 0.9))
	under.draw_rect(Rect2(bar.position, Vector2(bar.size.x * duel, bar.size.y)), CYAN)
	var knob := Vector2(bar.position.x + bar.size.x * duel, bar.get_center().y)
	under.draw_circle(knob, 15, INK)
	under.draw_circle(knob, 11, Color.WHITE)
	for side in 2:
		var x: float = LANE_X[side]
		var c := lane_color(side)
		var lane := PackedVector2Array([Vector2(x - half_width(LANE_TOP), LANE_TOP), Vector2(x + half_width(LANE_TOP), LANE_TOP), Vector2(x + half_width(720), 720), Vector2(x - half_width(720), 720)])
		under.draw_colored_polygon(lane, Color(c.darkened(0.55), 0.62 + (0.15 if flow_time > 0.0 else 0.0)))
		under.draw_polyline(PackedVector2Array([lane[0], lane[3]]), Color(c, 0.5), 2.0)
		under.draw_polyline(PackedVector2Array([lane[1], lane[2]]), Color(c, 0.5), 2.0)
		for k in 8:
			var gy := LANE_TOP + fmod(k * 80.0 + (t * 220.0 if running else 0.0), 624.0)
			under.draw_line(Vector2(x - half_width(gy), gy), Vector2(x + half_width(gy), gy), Color(1, 1, 1, 0.05), 3.0)
		if marked(side):
			var bottom := y_at(LATE_SHOW + 0.04)
			var shade := PackedVector2Array([Vector2(x - half_width(LANE_TOP), LANE_TOP), Vector2(x + half_width(LANE_TOP), LANE_TOP), Vector2(x + half_width(bottom), bottom), Vector2(x - half_width(bottom), bottom)])
			under.draw_colored_polygon(shade, Color("1a0710e6"))
			for k in 6:
				var sy := LANE_TOP + 20.0 + k * (bottom - LANE_TOP - 30.0) / 5.0
				under.draw_line(Vector2(x - half_width(sy), sy + 14.0), Vector2(x + half_width(sy), sy - 14.0), Color(RED, 0.35), 3.0)
			under.draw_string(ThemeDB.fallback_font, Vector2(x - 100, (LANE_TOP + bottom) * 0.5 + 8.0), "MARCATO", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(RED, 0.9))
		var glow := flash[side]
		under.draw_circle(Vector2(x, HIT_Y), HIT_RADIUS + 14.0 + glow * 10.0, Color(c, 0.12 + glow * 0.25))
		under.draw_circle(Vector2(x, HIT_Y), HIT_RADIUS, Color(c.darkened(0.7), 0.85))
		under.draw_arc(Vector2(x, HIT_Y), HIT_RADIUS, 0, TAU, 64, c.lerp(Color.WHITE, glow), 7.0)

# The rival covers a lane while a marked note is on its way there.
func marked(side: int) -> bool:
	for n in notes:
		if n.late and n.side == side and n.state == "wait":
			var p := progress_of(n.t)
			if p > -0.6 and p < 1.0: return true
	return false

func paint() -> void:
	var font := ThemeDB.fallback_font
	var now := t - latency
	if inverted_at(now) and running:
		var mid := Vector2(640, HIT_Y - 6)
		canvas.draw_string(font, mid + Vector2(-200, -40), "⇄  INVERSIONE  ⇄", HORIZONTAL_ALIGNMENT_CENTER, 400, 30, GOLD)
		canvas.draw_string(font, mid + Vector2(-200, -6), "corsia SX = pollice destro", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color.WHITE)
	paint_chains()
	for c in calls:
		var cp := progress_of(c.t)
		if cp < -0.02 or cp > 1.08: continue
		var cy := y_at(cp)
		var cx: float = LANE_X[c.side]
		var cr := RADIUS * lerpf(0.55, 1.0, clampf(cp, 0.0, 1.0))
		var ring: Color = RED if c.touched else GOLD
		canvas.draw_arc(Vector2(cx, cy), cr, 0, TAU, 40, Color(ring, 0.85), 4.0)
		canvas.draw_arc(Vector2(cx, cy), cr * 0.55, 0, TAU, 32, Color(ring, 0.5), 3.0)
		if cp > 0.92: canvas.draw_string(font, Vector2(cx - 120, HIT_Y - HIT_RADIUS - 14), str(chart.get("rival", "")).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 240, 20, GOLD)
	for n in notes:
		if n.state in ["hit", "miss", "dodged", "fake_hit", "foul_hit", "broken"]: continue
		var p := progress_of(n.t)
		if p < -0.02: continue
		if n.late and p < LATE_SHOW: continue
		var y := y_at(p)
		if y > HIT_Y + 110.0 and not n.state in ["holding", "charging"]: continue
		var x: float = note_x(n, p)
		var scale := lerpf(0.55, 1.0, clampf(p, 0.0, 1.0))
		var r := RADIUS * scale
		var c := lane_color(n.side)
		if n.jump:
			if p < JUMP_AT + 0.08: c = lane_color(1 - n.side)
			if p < JUMP_AT + 0.1:
				var wy := y_at(JUMP_AT)
				var wx: float = LANE_X[1 - n.side]
				canvas.draw_rect(Rect2(wx - half_width(wy), wy - 9.0, half_width(wy) * 2.0, 18.0), Color(RED, 0.85))
				canvas.draw_string(font, Vector2(wx - 80, wy - 14), "MURO", HORIZONTAL_ALIGNMENT_CENTER, 160, 22, RED)
		if n.chain >= 0: canvas.draw_arc(Vector2(x, y), r + 9.0 * scale, 0, TAU, 40, GOLD, 5.0)
		var fade := clampf((p - LATE_SHOW) / 0.08, 0.0, 1.0) if n.late else 1.0
		if n.late: canvas.draw_circle(Vector2(x, y), r + 16.0 * scale, Color(RED, 0.35 * fade))
		if n.type == "drib":
			paint_drib(n, p, r, c)
			continue
		if n.type == "charge":
			paint_charge(n, p, r)
			continue
		if n.type == "hold":
			var tail := y_at(progress_of(n.t + n.len))
			var head := HIT_Y if n.state == "holding" else y
			if head > tail:
				var w := r * 0.62
				canvas.draw_rect(Rect2(x - w, tail, w * 2.0, head - tail), Color(c, 0.55 if n.state == "holding" else 0.4))
				canvas.draw_circle(Vector2(x, tail), w, Color(c, 0.55))
				canvas.draw_rect(Rect2(x - w, tail, w * 2.0, head - tail), Color.WHITE, false, 3.0)
			if n.state == "holding": continue
		match n.type:
			"foul":
				canvas.draw_circle(Vector2(x, y), r, Color("b3202c"))
				canvas.draw_arc(Vector2(x, y), r, 0, TAU, 40, Color.WHITE, 3.0)
				var k := r * 0.45
				canvas.draw_line(Vector2(x - k, y - k), Vector2(x + k, y + k), Color.WHITE, 6.0 * scale)
				canvas.draw_line(Vector2(x - k, y + k), Vector2(x + k, y - k), Color.WHITE, 6.0 * scale)
				canvas.draw_string(font, Vector2(x - r, y + r + 18 * scale), "FALLO", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(18 * scale), RED)
			"fake":
				canvas.draw_circle(Vector2(x, y), r, Color("e0a93a"))
				canvas.draw_circle(Vector2(x, y), r * 0.78, GOLD)
				canvas.draw_arc(Vector2(x, y), r, 0, TAU, 40, Color.WHITE, 3.0)
				canvas.draw_string(font, Vector2(x - r, y + 7 * scale), "FINTA", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(20 * scale), INK)
			"swipe":
				var d := r * 1.05
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y - d), Vector2(x + d, y), Vector2(x, y + d), Vector2(x - d, y)]), VIOLET)
				canvas.draw_polyline(PackedVector2Array([Vector2(x, y - d), Vector2(x + d, y), Vector2(x, y + d), Vector2(x - d, y), Vector2(x, y - d)]), Color.WHITE, 3.0)
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y - d * 0.55), Vector2(x + d * 0.38, y), Vector2(x - d * 0.38, y)]), Color.WHITE)
				canvas.draw_rect(Rect2(x - d * 0.12, y, d * 0.24, d * 0.45), Color.WHITE)
			_:
				var fill := GOLD if n.type == "shot" else c
				canvas.draw_circle(Vector2(x, y), r + 6.0 * scale, Color(fill, 0.3))
				canvas.draw_circle(Vector2(x, y), r, fill)
				canvas.draw_circle(Vector2(x - r * 0.25, y - r * 0.28), r * 0.35, Color(1, 1, 1, 0.35))
				canvas.draw_arc(Vector2(x, y), r, 0, TAU, 40, Color.WHITE, 4.0)
				if n.type in ["double", "shot"]:
					canvas.draw_arc(Vector2(x, y), r + 10.0 * scale, 0, TAU, 40, Color.WHITE, 4.0)
				if n.type == "shot":
					canvas.draw_string(font, Vector2(x - r, y + 9 * scale), "TIRO", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(24 * scale), INK)
				else:
					var dir := -1.0 if thumb_for(n.side, n.t) == 0 else 1.0
					var a := r * 0.42
					canvas.draw_colored_polygon(PackedVector2Array([Vector2(x + dir * a, y), Vector2(x - dir * a * 0.7, y - a), Vector2(x - dir * a * 0.7, y + a)]), INK)

# Dribbling: a snaking violet trail; the ball rides its head, and a guide ring
# on the hit line shows where the thumb must be.
func paint_drib(n: Dictionary, p: float, r: float, c: Color) -> void:
	var now := t - latency
	var from: float = maxf(n.t, now) if n.state == "holding" else n.t
	var pts := PackedVector2Array()
	for k in 25:
		var time := lerpf(from, n.t + n.len, float(k) / 24.0)
		var q := progress_of(time)
		if q < -0.02: break
		var y := y_at(minf(q, 1.0)) if n.state == "holding" else y_at(q)
		pts.append(Vector2(LANE_X[n.side] + drib_offset(n, time) * DRIB_SHIFT * half_width(y) / half_width(HIT_Y), y))
	if pts.size() >= 2:
		canvas.draw_polyline(pts, Color(INK, 0.7), r * 1.3 + 8.0)
		canvas.draw_polyline(pts, Color(VIOLET, 0.75), r * 1.3)
		canvas.draw_polyline(pts, Color(1, 1, 1, 0.8), 3.0)
	var hx: float = LANE_X[n.side] + drib_offset(n, from) * DRIB_SHIFT
	var hy: float = HIT_Y if n.state == "holding" else y_at(p)
	if n.state != "holding": hx = LANE_X[n.side] + drib_offset(n, n.t) * DRIB_SHIFT * half_width(hy) / half_width(HIT_Y)
	var lost: bool = n.state == "holding" and n.off > 0.0
	canvas.draw_circle(Vector2(hx, hy), r * 0.8, Color.WHITE)
	canvas.draw_arc(Vector2(hx, hy), r * 0.8, 0, TAU, 32, INK, 3.0)
	canvas.draw_arc(Vector2(hx, hy), r * 0.36, 0, TAU, 5, INK, 3.0)
	if n.state == "holding":
		canvas.draw_arc(Vector2(hx, HIT_Y), drib_tolerance(), 0, TAU, 48, RED if lost else GREEN, 5.0)
		var thumb := thumb_for(n.side, now)
		if not is_nan(finger_x[thumb]):
			var fx: float = LANE_X[n.side] + finger_x[thumb] - LANE_X[thumb]
			canvas.draw_circle(Vector2(fx, HIT_Y + 64.0), 10.0, RED if lost else c)
	else:
		canvas.draw_string(ThemeDB.fallback_font, Vector2(hx - 90, hy + r + 22), "DRIBBLING", HORIZONTAL_ALIGNMENT_CENTER, 180, int(18 * clampf(p, 0.55, 1.0)), VIOLET)

# Charged shot: a gold bar ending in a target; while charging, a ring fills up
# around the hit circle and turns green when it is time to let go.
func paint_charge(n: Dictionary, p: float, r: float) -> void:
	var font := ThemeDB.fallback_font
	var now := t - latency
	var x: float = LANE_X[n.side]
	var tail := y_at(progress_of(n.t + n.len))
	var head := HIT_Y if n.state == "charging" else y_at(p)
	var w := r * 0.5
	if head > tail:
		canvas.draw_rect(Rect2(x - w, tail, w * 2.0, head - tail), Color(GOLD, 0.45 if n.state == "charging" else 0.3))
		canvas.draw_rect(Rect2(x - w, tail, w * 2.0, head - tail), Color.WHITE, false, 2.0)
	if progress_of(n.t + n.len) > -0.02 and n.state != "charging":
		canvas.draw_arc(Vector2(x, tail), r * 0.9, 0, TAU, 40, GOLD, 6.0)
		canvas.draw_arc(Vector2(x, tail), r * 0.45, 0, TAU, 32, GOLD, 4.0)
		canvas.draw_string(font, Vector2(x - 80, tail - r - 6), "LASCIA!", HORIZONTAL_ALIGNMENT_CENTER, 160, 20, GOLD)
	if n.state == "charging":
		var k := clampf((now - n.t) / maxf(0.01, n.len), 0.0, 1.0)
		var ready := absf(now - (n.t + n.len)) <= window()
		canvas.draw_arc(Vector2(x, HIT_Y), HIT_RADIUS + 8.0, -PI / 2.0, -PI / 2.0 + TAU * k, 48, GREEN if ready else GOLD, 10.0)
		canvas.draw_string(font, Vector2(x - 100, HIT_Y - HIT_RADIUS - 22), "TIRA!" if ready else "CARICA", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, GREEN if ready else GOLD)
		return
	canvas.draw_circle(Vector2(x, head), r, GOLD)
	canvas.draw_arc(Vector2(x, head), r, 0, TAU, 40, Color.WHITE, 4.0)
	canvas.draw_string(font, Vector2(x - r, head + 8), "TIENI", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(20 * clampf(p, 0.55, 1.0)), INK)

# Lane x of a note; a "jump" note slides to its real lane when the wall appears.
func note_x(n: Dictionary, p: float) -> float:
	if not n.jump: return LANE_X[n.side]
	var k := smoothstep(JUMP_AT, JUMP_AT + 0.08, p)
	return lerpf(LANE_X[1 - n.side], LANE_X[n.side], k)

func paint_chains() -> void:
	var links := {}
	for n in notes:
		if n.chain < 0 or n.state != "wait": continue
		var p := progress_of(n.t)
		if p < -0.02 or p > 1.15 or (n.late and p < LATE_SHOW): continue
		if not links.has(n.chain): links[n.chain] = PackedVector2Array()
		links[n.chain].append(Vector2(note_x(n, p), y_at(p)))
	for id in links:
		var pts: PackedVector2Array = links[id]
		if pts.size() >= 2:
			canvas.draw_polyline(pts, Color(INK, 0.8), 14.0)
			canvas.draw_polyline(pts, GOLD, 7.0)
