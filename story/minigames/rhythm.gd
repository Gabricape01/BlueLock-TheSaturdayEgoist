extends Control
# Four-column rhythm minigame in Piano Tiles style, played in PORTRAIT. Entering
# the tree turns the screen to portrait (720 x 1280 design, taller phones get
# longer lanes); leaving it turns the rest of the game back to landscape. Tall
# tiles fall to the hit line in four columns; each column is a whole quarter
# of the screen, so any touch in the band hits that column. A touch in a
# column with no tile coming is an error ("A VUOTO").
# SERIES: notes with no pause longer than one beat form a series ("series" id
# in the chart). One mistake inside a series cancels the hits already made in
# it (the rest of the series still counts); a full series pays a bonus. The
# first note of each series has a slightly wider window. Before the song a
# 3-second preview shows the first series; resuming from pause counts 3-2-1.
# Judgement depends only on chart time and input time, so headless tests can
# drive it with advance()/press()/release()/slide_to().
# Note types: tap, hold (keep pressed), slide (long note that crosses into the
# next column: keep pressed and slide the thumb there when the trail turns),
# charge (charged shot, outer columns only: keep pressed, release exactly on
# the end beat), double
# (two columns together), shot (final double strike), foul (do not touch).
# More rules: "chain" notes must all be hit (one miss breaks the whole chain),
# "late" notes belong to a column covered by the rival (they show up only in
# the last part of the lane; the cover hides everything above it), "jump"
# notes travel in another column ("from") and switch at the wall, "boss" beat
# ranges let the rival steal the combo on a mistake (hit RECOVER notes in a
# row to take it back), "challenge" gates the third star. Levels: 0 Facile,
# 1 Normale, 2 Egoist, 3 World Class (narrower windows, denser notes). Personal
# top 5 per track and level is saved in board_path. Music is swappable:
# "music" (file), "bpm", "offset" (seconds to beat 0), "lead_in" (seconds of
# audio before the clock reaches 0). One BPM per song: no tempo changes.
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
const LANES := 4
const LANE_NAMES := ["SX", "CENTRO SX", "CENTRO DX", "DX"]
# Old three-column charts: L, C, R (C goes to the second column).
const SIDE_KEYS := {"L": 0, "C": 1, "R": 3}
# Portrait design size; the height grows on tall phones (see relayout).
const W := 720.0
const BASE_H := 1280.0
const MAX_H := 1800.0
const LANE_X: Array[float] = [90.0, 270.0, 450.0, 630.0]
const LANE_HALF := 90.0
const LANE_TOP := 330.0
const TOUCH_TOP := 110.0
const HIT_FROM_BOTTOM := 250.0
const BLUE := Color("2f7bff")
# First note of a series: windows this much wider.
const FIRST_BONUS := 1.3
const SERIES_BONUS := 60
# A touch with no tile closer than this (seconds) in its column is an error.
const EMPTY_GUARD := 0.3
const PREVIEW_TIME := 3.0
const RESUME_TIME := 3.0
const HOLD_GRACE := 0.15
# A slide may be moved a bit before the trail turns and must be moved soon after.
const SLIDE_EARLY := 0.45
const SLIDE_GRACE := 0.35
# A thumb counts as moved into the slide's column this far (px) past its own
# column centre, towards the target (the column border is at LANE_HALF).
const SLIDE_PULL := 50.0
const CYAN := Color("60ecff")
const PINK := Color("ff6fb0")
const ORANGE := Color("ff9f43")
const GOLD := Color("ffd66b")
const RED := Color("ff6b6b")
const GREEN := Color("69ffb7")
const VIOLET := Color("8f6bff")
const PALE := Color("afc8dc")
const INK := Color("061325")
const RATE := 22050
const PRESSABLE := ["tap", "hold", "slide", "charge", "double", "shot", "foul"]
const LONG := ["hold", "slide", "charge"]
const LEVEL_NAMES := ["Facile", "Normale", "Egoist", "World Class"]
# Timing (since V9.14): PERFETTO when the BOTTOM edge of the tile meets the hit
# line (the beat), within PERFECT_W either side. BUONO a little before (up to
# GOOD_W early, never more than half a tile) or late until the hit line reaches
# the middle of the tile. Later than that the tile is MANCATO. GOOD_W is also
# the window of the charged shot release.
const PERFECT_W := [0.085, 0.065, 0.05, 0.04]
const GOOD_W := [0.16, 0.13, 0.11, 0.09]
const LATE_W := [0.26, 0.21, 0.17, 0.14]
# Seconds a tile takes from the top of the lane to the hit line, times the
# chart's "scroll" (start of the song) and "scroll_end" (end of the song): the
# board speeds up smoothly while the song goes on, like Piano Tiles.
const SCROLL_K := [1.2, 1.0, 0.93, 0.87]
# Fastest a lane may get: still readable by a human thumb.
const MIN_SCROLL := 0.62
const PRESSURE_LIMIT := [10, 8, 6, 4]
const LATE_SHOW := 0.25
const JUMP_AT := 0.3
const RECOVER := 8
const FOUL_PRESSURE := 2
# Ego abilities, unlocked with campaign XP and equipped from the briefing.
const EGO := [
	{"id": "vita", "name": "Seconda vita", "text": "Un errore in più prima di essere pressato.", "xp": 40},
	{"id": "bomber", "name": "Istinto da bomber", "text": "Il Flow si carica il 50% più in fretta.", "xp": 80},
	{"id": "meta", "name": "Metavisione", "text": "Una volta per brano: rallenta tutto per 3 secondi (tasto RALLENTA).", "xp": 140},
	{"id": "corpo", "name": "Corpo a corpo", "text": "Il primo fallo non ti costa Pressione.", "xp": 200},
]
const META_TIME := 3.0
const META_SPEED := 0.6
const BOARD_SIZE := 5

# Portrait switch shared by every rhythm node in the tree.
static var portrait_users := 0
static var saved_scale := Vector2i(1280, 720)
static var saved_orientation := -1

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
var held: Array[bool] = [false, false, false, false]
var touches := {}
var stats := {}
var preview_left := 0.0  # seconds of the first-series preview still to show
var resume_left := 0.0   # 3-2-1 countdown after a pause
var tint := BLUE
var ramp_end := 60.0  # time of the last note: the board reaches its top speed there
var last_started: Dictionary = {}  # long note started by the latest press
var H := BASE_H
var hit_y := BASE_H - HIT_FROM_BOTTOM
var stage: Control  # the 720-wide portrait board every widget lives in
var backdrop: ColorRect
var canvas: Control
var cover: Control
var flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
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
var phase_label: Label
var series_label: Label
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
	notes.clear()
	held = [false, false, false, false]
	touches.clear()
	for raw in chart.get("notes", []):
		if int(raw.get("min", 0)) > level: continue
		var b := float(raw.get("b", 0.0))
		var kind := str(raw.get("type", "tap"))
		if not kind in PRESSABLE: continue  # legacy types (fake, call, drib, swipe) are gone
		var side := lane_of_side(raw.get("side", "L"))
		var length := float(raw.get("len", 0.0)) * spb
		var to := lane_of_side(raw.get("to", raw.get("side", "L")))
		var from := lane_of_side(raw.get("from", "C" if side != 1 else "L"))
		notes.append({
			"t": beat_time(b),
			"side": side,
			"type": kind,
			"len": length,
			"state": "wait",
			"grade": "",
			"late": bool(raw.get("late", false)),
			"chain": int(raw.get("chain", -1)),
			"jump": bool(raw.get("jump", false)),
			"from": from,
			"to": to,
			"ts": beat_time(b + float(raw.get("shift", float(raw.get("len", 0.0)) * 0.5))),
			"cur": side,
			"moved": false,
			"series": int(raw.get("series", -1)),
			"first": false,
			"row": float(raw.get("r", chart.get("row", 1.0))) * spb,
			"pending": false,
		})
	# Long notes start on the beat with their bottom edge like every other tile
	# and end (release, turn) when their top edge / the turn reaches the line.
	notes.sort_custom(func(a, b): return a.t < b.t)
	ramp_end = maxf(1.0, notes[-1].t) if not notes.is_empty() else 60.0
	pair_rows()
	var seen := {}
	for n in notes:
		if n.series >= 0 and not seen.has(n.series):
			seen[n.series] = true
			n.first = true
	tint = Color(str(chart.get("tint", "2f7bff")))
	phases.clear()
	for raw in chart.get("phases", [{"b": 0.0, "name": "Ritmo", "intro": "", "scroll": chart.get("scroll", 1.6)}]):
		phases.append({"t": beat_time(float(raw.get("b", 0.0))), "name": str(raw.get("name", "")), "intro": str(raw.get("intro", "")), "scroll": float(raw.get("scroll", 1.6))})
	meta_left = 0.0
	meta_used = false
	foul_free = ego.has("corpo")
	stats = {"perfect": 0, "good": 0, "miss": 0, "dodged": 0, "combo": 0, "max_combo": 0, "phrases": 0, "flows": 0, "notes": notes.size(), "score": 0, "level": LEVEL_NAMES[level], "knocked": false,
		"fouls": 0, "goals": 0, "shots_out": 0, "slides": 0, "slides_lost": 0, "doubles": 0, "chains": 0, "chains_broken": 0, "steals": 0, "recovered": 0, "challenge": false,
		"series_done": 0, "series_lost": 0, "best_series": 0, "empty": 0}
	bosses.clear()
	for raw in chart.get("boss", []):
		bosses.append([beat_time(float(raw[0])), beat_time(float(raw[1]))])
	stolen = 0
	recover_left = 0
	boss_on = false
	board_rank = -1
	pressure = 0
	knocked = false
	t = -lead_in
	phase_index = -1
	duel = 0.5
	flow = 0.0
	flow_time = 0.0
	points = 0
	done = false
	running = true
	paused = false
	resume_left = 0.0
	fit_tiles()

# Two tiles in one row are a double (Egoist and World Class add a second tile
# to some rows); a double left alone at this level is a plain tile.
func pair_rows() -> void:
	var rows := {}
	for n in notes:
		if not n.type in ["tap", "double"]: continue
		var key := snappedf(n.t, 0.001)
		if not rows.has(key): rows[key] = []
		rows[key].append(n)
	for group in rows.values():
		var two: bool = group.size() == 2 and group[0].side != group[1].side
		for n in group: n.type = "double" if two else "tap"

static func lane_of_side(value) -> int:
	if value is String: return int(SIDE_KEYS.get(value, 0))
	return clampi(int(value), 0, LANES - 1)

func beat_time(b: float) -> float:
	return float(chart.get("offset", 0.0)) + b * spb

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
		"no_miss": return stats.miss == 0 and stats.fouls == 0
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

# Half of the tile (of its first row for long tiles), in seconds of song.
func half_tile(n: Dictionary) -> float:
	var row: float = n.get("row", row_time())
	return 0.5 * minf(row, float(n.get("dur", row)))

# How early a touch still counts (BUONO): a little, never past half a tile.
# The first note of a series is a little more forgiving.
func note_window(n: Dictionary) -> float:
	var w := minf(window(), half_tile(n))
	return w * (FIRST_BONUS if n.get("first", false) else 1.0)

# How late a touch still counts (BUONO): until the hit line reaches the middle
# of the tile.
func note_late(n: Dictionary) -> float:
	return maxf(half_tile(n), perfect_window())

func perfect_for(n: Dictionary) -> float:
	return perfect_window() * (FIRST_BONUS if n.get("first", false) else 1.0)

# Signed timing check: off < 0 early, off > 0 late.
func in_window(n: Dictionary, off: float) -> bool:
	return off >= -note_window(n) and off <= note_late(n)

# One column per thumb band: kept for callers written for the old two-thumb game.
func lane_for(side: int, _time: float) -> int:
	return side

func thumb_for(lane: int, _time: float) -> int:
	return lane

func song_length() -> float:
	var last := 0.0
	for n in notes: last = maxf(last, n.t + n.len)
	return last + 1.5

func phase_at(time: float) -> int:
	var i := 0
	for k in phases.size():
		if time >= phases[k].t: i = k
	return i

# Lane time at a moment of the song: from "scroll" at the start to
# "scroll_end" at the last note (old charts: the phase scroll, no ramp).
func scroll_at(time: float) -> float:
	var first := float(chart.get("scroll", phases[0].scroll if not phases.is_empty() else 1.6))
	var last := float(chart.get("scroll_end", first))
	var k := clampf(time / maxf(1.0, ramp_end), 0.0, 1.0)
	return maxf(MIN_SCROLL, lerpf(first, last, k) * SCROLL_K[level])

# Distance travelled by the board up to `time`, in lanes (1.0 = from the top
# of the lane to the hit line). Every tile rides the same board, so tiles stay
# attached while the speed grows.
func lane_pos(time: float) -> float:
	var s0 := scroll_at(0.0)
	var s1 := scroll_at(ramp_end)
	if time <= 0.0: return time / s0
	var span := maxf(1.0, ramp_end)
	var x := minf(time, span)
	var pos := x / s0 if absf(s1 - s0) < 0.0001 else span / (s1 - s0) * log((s0 + (s1 - s0) * x / span) / s0)
	if time > span: pos += (time - span) / s1
	return pos

func multiplier() -> int:
	return mini(4, 1 + int(stats.get("combo", 0) / 10)) * (2 if flow_time > 0.0 else 1)

# ---------------- portrait ----------------
func _enter_tree() -> void:
	enter_portrait()

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(relayout): vp.size_changed.disconnect(relayout)
	leave_portrait()

func enter_portrait() -> void:
	top_level = true
	if portrait_users == 0:
		var win := get_tree().root
		saved_scale = win.content_scale_size
		win.content_scale_size = Vector2i(int(W), int(BASE_H))
		if OS.has_feature("mobile"):
			saved_orientation = DisplayServer.screen_get_orientation()
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT)
	portrait_users += 1

func leave_portrait() -> void:
	portrait_users = maxi(0, portrait_users - 1)
	if portrait_users > 0: return
	var tree := get_tree()
	if tree != null and tree.root != null: tree.root.content_scale_size = saved_scale
	if OS.has_feature("mobile") and saved_orientation >= 0:
		DisplayServer.screen_set_orientation(saved_orientation as DisplayServer.ScreenOrientation)

# Size the board to the visible area: centered, as tall as the phone allows.
func relayout() -> void:
	var vis := get_viewport().get_visible_rect().size
	var new_h := clampf(vis.y, BASE_H, MAX_H)
	position = Vector2.ZERO
	size = vis
	if is_instance_valid(backdrop): backdrop.size = vis
	var spot := Vector2(maxf(0.0, (vis.x - W) * 0.5), maxf(0.0, (vis.y - new_h) * 0.5))
	if is_instance_valid(stage) and absf(new_h - H) < 0.5:
		stage.position = spot
		return
	H = new_h
	hit_y = H - HIT_FROM_BOTTOM
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	stage = Control.new()
	stage.name = "Board"
	stage.position = spot
	stage.size = Vector2(W, H)
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	pills.clear()
	build()
	if phase_index >= 0: style_pills()
	if done: show_end(stats.get("stars", 0))
	elif paused:
		paused = false
		toggle_pause()

# ---------------- scene ----------------
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop = ColorRect.new()
	backdrop.color = Color("040b16")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	relayout()
	get_viewport().size_changed.connect(relayout)
	use_audio = DisplayServer.get_name() != "headless" and chart.get("music", true) != null
	if use_audio:
		player = AudioStreamPlayer.new()
		var music_path := str(chart.get("music", ""))
		var music: AudioStream = load(music_path) if music_path != "" and ResourceLoader.exists(music_path) else null
		player.stream = music if music != null else build_track()
		add_child(player)
		start_preview()

# 3 seconds before the song: the first series is shown, the music waits.
func start_preview() -> void:
	if not use_audio:
		if player != null: player.play()
		return
	preview_left = PREVIEW_TIME
	if player != null: player.stop()

func end_preview() -> void:
	preview_left = 0.0
	if player != null:
		player.stream_paused = false
		player.play()

# The first series of the song, as [time, lane] pairs (for the preview).
func first_series() -> Array:
	var id := -1
	var out: Array = []
	for n in notes:
		if n.type == "foul": continue
		if id < 0: id = n.series
		if n.series != id or id < 0:
			if out.is_empty(): out.append([n.t, n.side])
			break
		out.append([n.t, n.side])
	return out

func build() -> void:
	var back := Art.art(stage, Art.place(str(chart.get("place", "campo"))), 0, 0, W, H)
	back.modulate = Color(0.32, 0.36, 0.46)
	rect(Vector2.ZERO, Vector2(W, H), Color("04101f99"))
	# the duel: Grise on the left, the rival on the right, bars in between
	var duel_box := Control.new()
	duel_box.position = Vector2(0, 140)
	duel_box.size = Vector2(W, 190)
	duel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(duel_box)
	aura = rect(Vector2(0, 0), Vector2(190, 190), Color(CYAN, 0.0), duel_box)
	grise = actor(duel_box, "grise", "focused", 95.0, 190.0)
	var rival_name := str(chart.get("rival", ""))
	if rival_name != "": rival = actor(duel_box, rival_name, str(chart.get("rival_pose", "focused")), W - 95.0, 180.0)
	under = Control.new()
	under.size = Vector2(W, H)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.draw.connect(paint_lanes)
	stage.add_child(under)
	for lane in LANES:
		var hint := label(LANE_NAMES[lane], LANE_X[lane] - LANE_HALF, hit_y + 150.0, LANE_HALF * 2.0, 40, 22, Color(1, 1, 1, 0.6))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		outline(hint, 6)
	canvas = Control.new()
	canvas.size = Vector2(W, H)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(paint)
	stage.add_child(canvas)
	# drawn above the notes: a covered column hides everything under the rival
	cover = Control.new()
	cover.name = "Cover"
	cover.size = Vector2(W, H)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.draw.connect(paint_cover)
	stage.add_child(cover)
	rect(Vector2.ZERO, Vector2(W, 140), Color("04101fe6"))
	var title := label(str(chart.get("title", "Ritmo")).to_upper(), 24, 8, 430 if ego.has("meta") else 580, 40, 22, CYAN)
	Art.headline(title)
	score_label = label("0", 24, 46, 230, 50, 36, Color.WHITE)
	outline(score_label, 6)
	# level and third-star challenge end left of the pause (and RALLENTA) buttons
	var right_edge := 458.0 if ego.has("meta") else 608.0
	var tag := label("LIVELLO " + LEVEL_NAMES[level].to_upper(), 250, 50, right_edge - 250.0, 24, 15, [PALE, PALE, GOLD, RED][level])
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.name = "LevelTag"
	challenge_label = label(("★3 · " + challenge_text()) if challenge_text() != "" else "", 250, 74, right_edge - 250.0, 22, 14, GOLD)
	challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	challenge_label.name = "Challenge"
	var row := HBoxContainer.new()
	row.position = Vector2(24, 104)
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(row)
	for k in phases.size():
		var pill := Label.new()
		pill.add_theme_font_size_override("font_size", 14)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pill)
		pills.append(pill)
	style_pills()
	if ego.has("meta"):
		var meta := button("RALLENTA", 470, 14, 140, use_meta)
		meta.name = "Meta"
		meta.add_theme_font_size_override("font_size", 18)
		meta.disabled = meta_used
	var pause_button := button("II", 622, 14, 80, toggle_pause)
	pause_button.name = "Pause"
	pause_button.add_theme_font_size_override("font_size", 26)
	label("GRISE", 196, 146, 120, 26, 16, CYAN)
	var rival_tag := label(rival_name.to_upper(), 404, 146, 120, 26, 16, RED)
	rival_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("FLOW", 196, 176, 70, 22, 14, CYAN)
	label("PRESSIONE", 196, 206, 130, 22, 13, RED).name = "PressureTag"
	duel_caption = label(str(chart.get("duel_label", "Spazio guadagnato")) + ": porta la barra a destra", 190, 274, 340, 40, 13, PALE)
	duel_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_tag = label("BOSS", 560, 300, 150, 28, 20, RED)
	boss_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	outline(boss_tag, 5)
	boss_tag.visible = boss_on
	grade_label = label("", 0, LANE_TOP + 150, W, 70, 50, CYAN)
	grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(grade_label, 10)
	plus_label = label("", 0, LANE_TOP + 216, W, 34, 22, GOLD)
	plus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(plus_label, 6)
	series_label = label("", 0, LANE_TOP + 52, W, 40, 24, GOLD)
	series_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	series_label.name = "SeriesTag"
	outline(series_label, 7)
	combo_label = label("", 0, LANE_TOP + 92, W, 60, 38, Color.WHITE)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(combo_label, 10)
	# phase banner under the hit line, where it never hides the tiles coming
	banner_bg = rect(Vector2(16, hit_y + 22), Vector2(W - 32, 196), Color("04101fe0"))
	banner_bg.modulate.a = 0.0
	banner = label("", 30, hit_y + 30, W - 60, 56, 32, GOLD)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(banner, 10)
	banner_sub = label("", 40, hit_y + 86, W - 80, 124, 20, Color.WHITE)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outline(banner_sub, 6)
	for item in [banner, banner_sub, banner_bg]: item.modulate.a = 0.0
	set_boss_visual(boss_on)
	set_flow_visual(flow_time > 0.0)
	refresh_board()

# Series in progress ("SERIE 3/7") over the lanes.
func refresh_board() -> void:
	if not is_instance_valid(series_label): return
	var id := open_series(t - latency)
	if id >= 0:
		var group := series_notes(id)
		var hit := group.filter(func(m): return m.state == "hit").size()
		series_label.text = "SERIE %d/%d" % [hit, group.size()]
	else:
		series_label.text = ""

func rect(pos: Vector2, dim: Vector2, color: Color, parent: Control = null) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = dim
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else stage).add_child(r)
	return r

func outline(l: Label, width: int) -> void:
	l.add_theme_constant_override("outline_size", width)
	l.add_theme_color_override("font_outline_color", INK)

func style_pills() -> void:
	for k in pills.size():
		if not is_instance_valid(pills[k]): continue
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(12)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		var color := Color("7f9bb5")
		box.bg_color = Color("12263d")
		var words := str(k + 1) if k < phases.size() - 1 else "FINALE"
		if k < phase_index:
			box.bg_color = Color("0f3b4a")
			color = CYAN
		elif k == phase_index:
			box.bg_color = GOLD
			color = INK
			words = ("%d · %s" % [k + 1, phases[k].name]) if k < phases.size() - 1 else "FINALE · " + str(phases[k].name).to_upper()
		pills[k].text = words
		pills[k].add_theme_stylebox_override("normal", box)
		pills[k].add_theme_color_override("font_color", color)

func actor(parent: Control, who: String, pose_name: String, cx: float, height: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Sprites.texture(who, pose_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(height * 0.83, height)
	r.position = Vector2(cx - r.size.x * 0.5, parent.size.y - height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_meta("who", who)
	r.set_meta("home", r.position)
	parent.add_child(r)
	return r

func pose(r: TextureRect, name: String) -> void:
	if not is_instance_valid(r): return
	var tex := Sprites.texture(str(r.get_meta("who")), name)
	if tex != null: r.texture = tex

func label(words: String, x: float, y: float, w: float, h: float, px: int, color: Color, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = words
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else stage).add_child(l)
	return l

func button(words: String, x: float, y: float, w: float, action: Callable, parent: Control = null, lit: bool = false) -> Button:
	var b := Button.new()
	b.text = words
	b.position = Vector2(x, y)
	b.size = Vector2(w, 60)
	Art.button(b, lit)
	b.pressed.connect(action)
	(parent if parent != null else stage).add_child(b)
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
		var p := phase_at(beat_time(float(k)))
		write(data, int(at * RATE), snare if k % 2 == 1 and p >= 1 else kick, 1.0 if k % 4 == 0 else 0.75)
		write(data, int((at + spb * 0.5) * RATE), hat, 1.0)
		if p >= 3: write(data, int((at + spb * 0.25) * RATE), hat, 0.6)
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
	if done or not running: return
	if preview_left > 0.0:
		preview_left = maxf(0.0, preview_left - dt)
		if preview_left == 0.0: end_preview()
		if is_instance_valid(cover): cover.queue_redraw()
		return
	if resume_left > 0.0:
		resume_left = maxf(0.0, resume_left - dt)
		if resume_left == 0.0: resume_now()
		if is_instance_valid(cover): cover.queue_redraw()
		return
	if paused: return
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
	var heard := heard_time()
	if not is_nan(heard) and absf(heard - t) > 0.03: t = heard
	var now := t - latency
	for lane in LANES: flash[lane] = maxf(0.0, flash[lane] - dt * 4.0)
	if flow_time > 0.0:
		flow_time = maxf(0.0, flow_time - dt)
		flow = flow_time / 8.0
		if flow_time == 0.0: set_flow_visual(false)
	var p := phase_at(now)
	if p != phase_index and now >= -0.5:
		phase_index = p
		announce(p)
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
		if n.state == "wait" and now > n.t + note_late(n):
			if n.type == "foul":
				n.state = "dodged"
				stats.dodged += 1
				success("PULITO", GREEN, 100)
			else:
				n.state = "miss"
				note_failed(n, "MANCATO")
		elif n.state == "holding" and n.type == "slide" and not n.moved and n.pending and now >= n.ts - SLIDE_EARLY:
			move_slide(n)
		elif n.state == "holding" and n.type == "slide" and not n.moved and now > n.ts + SLIDE_GRACE:
			lose_hold(n, "SCATTO MANCATO")
		elif n.state == "holding" and now >= n.t + n.len:
			finish_hold(n)
		elif n.state == "charging" and now > n.t + n.len + late_window():
			n.state = "miss"
			stats.shots_out += 1
			note_failed(n, "FUORI! TROPPO TARDI")
	refresh_board()
	if is_instance_valid(canvas): canvas.queue_redraw()
	if is_instance_valid(under): under.queue_redraw()
	if is_instance_valid(cover): cover.queue_redraw()
	if not done and t >= song_length(): complete()

# Song time the player is hearing now (NAN without audio). The endless mode
# overrides it to count the loops of its music.
func heard_time() -> float:
	if not use_audio or player == null or not player.playing: return NAN
	return player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - lead_in

func announce(p: int) -> void:
	style_pills()
	if not is_instance_valid(banner) or p >= phases.size(): return
	banner.text = ("FASE %d · %s" % [p + 1, str(phases[p].name).to_upper()]) if p < phases.size() - 1 else "FINALE · " + str(phases[p].name).to_upper()
	banner_sub.text = str(phases[p].intro)
	for item in [banner, banner_sub, banner_bg]: item.modulate.a = 1.0
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_interval(2.0)
		tw.tween_property(banner, "modulate:a", 0.0, 0.4)
		tw.parallel().tween_property(banner_sub, "modulate:a", 0.0, 0.4)
		tw.parallel().tween_property(banner_bg, "modulate:a", 0.0, 0.4)

func press(lane: int) -> void:
	if done or paused or not running or preview_left > 0.0: return
	lane = clampi(lane, 0, LANES - 1)
	var now := t - latency
	held[lane] = true
	flash[lane] = 1.0
	last_started = {}
	# a second thumb (or key) on the slide's target column also completes the move
	if slide_to(-1, lane): return
	var best: Dictionary = {}
	for n in notes:
		if n.side != lane or n.state != "wait" or not n.type in PRESSABLE: continue
		if in_window(n, now - n.t):
			best = n
			break
	if best.is_empty():
		empty_tap(lane, now)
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
	best.grade = "perfetto" if off <= perfect_for(best) else "buono"
	feint(lane)
	if best.type == "hold" or best.type == "slide":
		best.state = "holding"
		best.cur = lane
		last_started = best
		count_grade(best.grade)
		show_grade("SCIVOLA →" if best.type == "slide" and best.to > lane else ("← SCIVOLA" if best.type == "slide" else "TIENI!"), VIOLET if best.type == "slide" else GOLD)
		return
	if best.type == "charge":
		# graded at release: the press only starts the charge
		best.state = "charging"
		last_started = best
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
			title = "GOL!" if best.type == "shot" else "DOPPIO!"
			base += 600 if best.type == "shot" else 200
			if best.type == "shot": push_duel(1.0)
			else: stats.doubles += 1
	var done_series := series_complete(best)
	if done_series > 0:
		title = "SERIE ×%d!" % done_series
		base += SERIES_BONUS * done_series
	success(title, CYAN if best.grade == "perfetto" else Color.WHITE, base)

# A touch where no tile is coming: an error, like a wrong key in Piano Tiles.
func empty_tap(lane: int, now: float) -> void:
	for n in notes:
		if n.side == lane and n.state in ["wait", "holding", "charging"] and absf(n.t - now) <= maxf(EMPTY_GUARD, note_late(n) + 0.02): return
		if n.state in ["holding", "charging"] and (n.cur == lane or n.side == lane): return
		if n.type == "slide" and n.state == "holding" and n.to == lane: return
	if now < -0.2: return  # before the song starts nothing counts
	stats.empty += 1
	var open := open_series(now)
	if open >= 0:
		break_series(open, "A VUOTO · SERIE PERSA")
	else:
		fail("A VUOTO")

# The series being played: the one of the next note still to come, if it has
# already started (some of its notes were judged).
func open_series(now: float) -> int:
	for n in notes:
		if n.state != "wait" or n.series < 0: continue
		if n.t < now - late_window(): continue
		for m in notes:
			if m.series == n.series and m.state != "wait": return n.series
		return -1
	return -1

func series_notes(id: int) -> Array:
	return notes.filter(func(m): return m.series == id)

# Returns the size of the series if this hit completed it, else 0.
func series_complete(n: Dictionary) -> int:
	if n.series < 0: return 0
	var group := series_notes(n.series)
	for m in group:
		if m.state != "hit": return 0
	stats.series_done += 1
	stats.best_series = maxi(stats.best_series, group.size())
	return group.size()

# A note of a series is lost: the hits already made in the series are
# cancelled; the notes still to come play on their own.
func break_series(id: int, text: String) -> void:
	var lost := 0
	for m in notes:
		if m.series != id: continue
		if m.state == "hit":
			if m.grade == "perfetto": stats.perfect -= 1
			else: stats.good -= 1
			m.state = "annulled"
			lost += 1
		m.series = -1
	stats.series_lost += 1
	fail(text if lost == 0 else "%s  −%d" % [text, lost])

func note_failed(n: Dictionary, text: String) -> void:
	if n.chain >= 0: break_chain(n.chain)
	elif n.series >= 0: break_series(n.series, text + " · SERIE PERSA")
	else: fail(text)

# Moves a held slide note into its target column. from = -1: any column.
func slide_to(from: int, to: int) -> bool:
	var now := t - latency
	for n in notes:
		if n.type != "slide" or n.state != "holding" or n.moved or n.to != to: continue
		if from >= 0 and n.cur != from: continue
		if now < n.ts - SLIDE_EARLY:
			n.pending = true  # thumb already there: the move counts when the turn comes
			continue
		move_slide(n)
		return true
	return false

func move_slide(n: Dictionary) -> void:
	n.moved = true
	n.pending = false
	held[n.cur] = false
	n.cur = n.to
	held[n.to] = true
	flash[n.to] = 1.0
	show_grade("SCATTO!", VIOLET)

func finish_hold(n: Dictionary) -> void:
	n.state = "hit"
	var bonus := series_complete(n)
	if n.type == "slide":
		stats.slides += 1
		success("SCATTO RIUSCITO!" if bonus == 0 else "SERIE ×%d!" % bonus, VIOLET, 400 + SERIES_BONUS * bonus)
	else:
		success((n.grade.to_upper() + "!") if bonus == 0 else "SERIE ×%d!" % bonus, CYAN, 300 + SERIES_BONUS * bonus)

func chain_left(id: int) -> int:
	var left := 0
	for n in notes:
		if n.chain == id and n.state == "wait": left += 1
	return left

func chain_size(id: int) -> int:
	var count := 0
	for n in notes:
		if n.chain == id: count += 1
	return count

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

func release(lane: int) -> void:
	lane = clampi(lane, 0, LANES - 1)
	held[lane] = false
	if done or not running: return
	var now := t - latency
	for n in notes:
		if n.side == lane and n.state == "charging":
			release_shot(n, now)
		elif n.cur == lane and n.state == "holding":
			if now >= n.t + n.len - HOLD_GRACE: finish_hold(n)
			else: lose_hold(n, "SCATTO MANCATO" if n.type == "slide" and not n.moved else "RILASCIATO")

func lose_hold(n: Dictionary, text: String) -> void:
	n.state = "miss"
	if n.grade == "perfetto": stats.perfect -= 1
	else: stats.good -= 1
	if n.type == "slide": stats.slides_lost += 1
	note_failed(n, text)

# Charged shot: the release is the judged moment (end of the note).
func release_shot(n: Dictionary, now: float) -> void:
	var off: float = now - (n.t + n.len)
	if absf(off) > window():
		n.state = "miss"
		stats.shots_out += 1
		note_failed(n, "TIRO DEBOLE" if off < 0.0 else "FUORI!")
		return
	n.state = "hit"
	n.grade = "perfetto" if absf(off) <= perfect_window() else "buono"
	count_grade(n.grade)
	stats.goals += 1
	flash[n.side] = 1.0
	push_duel(0.25 if n.grade == "perfetto" else 0.12)
	var bonus := series_complete(n)
	success("GOL!" if n.grade == "perfetto" else "GOL SPORCO", GOLD if n.grade == "perfetto" else Color.WHITE, (700 if n.grade == "perfetto" else 350) + SERIES_BONUS * bonus)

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
	stats.miss += 1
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

func feint(lane: int) -> void:
	if not is_instance_valid(grise) or not is_inside_tree(): return
	var home: Vector2 = grise.get_meta("home")
	var tw := grise.create_tween()
	tw.tween_property(grise, "position", home + Vector2((lane - 1) * 24.0, -10.0), 0.06)
	tw.tween_property(grise, "position", home, 0.12)

func accuracy() -> float:
	if notes.is_empty(): return 0.0
	var total := 0.0
	for n in notes:
		match n.state:
			"hit": total += 1.0 if n.grade == "perfetto" else 0.65
			"dodged": total += 1.0
	return total / notes.size()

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
	return total / seen

# Stars come from the SCORE: each threshold is a share of the score of a
# perfect run at this level ("stars_lv", calibrated by the chart generator
# with a simulated player). Rhythm matches keep their accuracy rule.
func star_thresholds() -> Array:
	var per: Array = chart.get("stars_lv", [])
	if per.size() > level: return per[level]
	return chart.get("stars", [0.6, 0.8, 0.92])

func score_stars() -> bool:
	return true

static var _perfect_cache := {}
# Score of a perfect run of this chart at this level (played once, off screen).
func perfect_score() -> int:
	var key := "%s|%d|%d" % [str(chart.get("id", chart.get("title", ""))), level, notes.size()]
	if _perfect_cache.has(key): return _perfect_cache[key]
	_perfect_cache[key] = 1 << 40  # the dry run itself needs no stars
	var dry = load("res://story/minigames/rhythm.gd").new()
	dry.setup(chart, false, 0.0, level)
	dry.autoplay()
	var best: int = maxi(1, dry.points)
	dry.free()
	_perfect_cache[key] = best
	return best

# Points needed for 1, 2 and 3 stars.
func star_points() -> Array:
	var best := perfect_score()
	return star_thresholds().map(func(f): return int(round(float(f) * best / 100.0)) * 100)

func star_count() -> int:
	var count := 0
	if score_stars():
		for need in star_points():
			if points >= int(need): count += 1
	else:
		var acc := accuracy()
		for threshold in star_thresholds():
			if acc >= float(threshold): count += 1
	if count == 3 and not challenge_met(): count = 2
	return count

# Events of a perfect run: [time, kind, lane, lane2]; kind 0 press,
# 1 release, 3 slide to lane2. Fouls are left alone.
func perfect_events() -> Array:
	var events: Array = []
	for n in notes:
		if n.type == "foul": continue
		events.append([n.t, 0, n.side, -1])
		if n.type == "slide":
			events.append([n.ts, 3, n.side, n.to])
			events.append([n.t + n.len, 1, n.to, -1])
		else:
			events.append([n.t + (n.len if n.type in LONG else 0.03), 1, n.side, -1])
	events.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] == 1 and b[1] != 1))
	return events

func play_event(e: Array) -> void:
	match int(e[1]):
		0: press(e[2])
		1: release(e[2])
		3: slide_to(e[2], e[3])

# Deterministic perfect run used by tests and QA. Ends with finished emitted.
func autoplay() -> void:
	use_audio = false
	preview_left = 0.0
	resume_left = 0.0
	if player != null: player.stop()
	for e in perfect_events():
		var at: float = e[0] + latency
		if at > t: advance(at - t)
		play_event(e)
	if song_length() + 0.1 > t: advance(song_length() + 0.1 - t)
	complete()

func complete() -> void:
	if done: return
	done = true
	running = false
	for n in notes:
		if n.state == "wait": n.state = "dodged" if n.type == "foul" else "miss"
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
	if not is_inside_tree() or not is_instance_valid(stage): return
	if is_instance_valid(end_panel): end_panel.queue_free()
	end_panel = panel(Vector2(660, 900))
	var ok := stars >= 1
	var lost_text := "Pressato! %d errori di fila" % pressure_limit() if knocked else str(chart.get("lose_text", "Riprova"))
	var title := label(str(chart.get("win_text", "Prova superata")) if ok else lost_text, 30, 24, 600, 90, 36, CYAN if ok else RED, end_panel)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.headline(title)
	var star_row := label("★".repeat(stars) + "☆".repeat(3 - stars), 30, 118, 600, 70, 60, GOLD, end_panel)
	star_row.name = "Stars"
	star_row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var total := label(format_points(points), 30, 190, 600, 56, 42, Color.WHITE, end_panel)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Precisione %d%%   ·   Combo max %d   ·   Flow ×%d" % [roundi(stats.accuracy * 100.0), stats.max_combo, stats.flows], 30, 254, 600, 30, 18, Color.WHITE, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Perfetti %d   Buoni %d   Mancati %d   Gol %d   Falli %d" % [stats.perfect, stats.good, stats.miss, stats.goals, stats.fouls], 30, 286, 600, 30, 17, PALE, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Doppi %d   Scatti %d   Catene %d (spezzate %d)   %s ×%d" % [stats.doubles, stats.slides, stats.chains, stats.chains_broken, str(chart.get("duel_label", "Duelli")), stats.phrases], 30, 318, 600, 30, 17, PALE, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if challenge_text() != "":
		var met: bool = stats.challenge
		var line := label("Sfida ★3: %s   %s" % [challenge_text(), "✓" if met else "✗"], 30, 354, 600, 30, 18, GREEN if met else RED, end_panel)
		line.name = "ChallengeResult"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if board_path != "":
		label("CLASSIFICA PERSONALE · " + LEVEL_NAMES[level].to_upper(), 60, 398, 540, 28, 16, CYAN, end_panel)
		for k in board.size():
			var e: Dictionary = board[k]
			var row := label("%d.  %s   %d%%   %s" % [k + 1, format_points(int(e.score)), roundi(float(e.acc) * 100.0), "★".repeat(int(e.stars))], 60, 430 + k * 34, 540, 32, 19, GOLD if k == board_rank else Color.WHITE, end_panel)
			row.name = "Board%d" % k
		if board_rank == 0 and board.size() > 1: label("NUOVO RECORD!", 60, 604, 540, 30, 20, GOLD, end_panel)
	button("Riprova", 60, 650, 540, restart, end_panel, true).name = "Retry"
	if story_mode:
		if stars >= pass_stars:
			button("Continua  →", 60, 730, 540, func(): continue_requested.emit(), end_panel, true).name = "Continue"
		else:
			button("Esci", 60, 730, 540, func(): exit_requested.emit(), end_panel).name = "Exit"
			var gate := label("Servono %s per andare avanti" % "★".repeat(pass_stars), 60, 806, 540, 40, 20, GOLD, end_panel)
			gate.name = "Gate"
			gate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		button("Menu minigiochi", 60, 730, 540, func(): exit_requested.emit(), end_panel).name = "Exit"

func panel(dim: Vector2) -> Control:
	var p := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("061325f2")
	box.set_corner_radius_all(18)
	box.border_color = CYAN
	box.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", box)
	p.size = dim
	p.position = (Vector2(W, H) - dim) * 0.5
	stage.add_child(p)
	return p

func restart() -> void:
	if is_instance_valid(end_panel): end_panel.queue_free()
	if is_instance_valid(pause_panel): pause_panel.queue_free()
	setup(chart, assist, latency * 1000.0, level)
	end_meta()
	var meta := find_child("Meta", true, false)
	if meta is Button: meta.disabled = false
	set_boss_visual(false)
	set_flow_visual(false)
	pose(grise, "focused")
	style_pills()
	for l in [grade_label, combo_label, plus_label, banner, banner_sub]:
		if is_instance_valid(l): l.text = ""
	if is_instance_valid(score_label): score_label.text = "0"
	resume_left = 0.0
	if player != null:
		player.stream_paused = false
		start_preview()

func pressure_limit() -> int:
	return PRESSURE_LIMIT[level] + (1 if ego.has("vita") else 0)

# Metavisione: once per song, three seconds in slow motion. The music slows
# with the notes, so the audio clock stays in sync.
func use_meta() -> bool:
	if not ego.has("meta") or meta_used or done or not running or paused: return false
	meta_used = true
	meta_left = META_TIME
	stats["meta"] = true
	if player != null: player.pitch_scale = META_SPEED
	show_grade("RALLENTA", CYAN)
	var b := find_child("Meta", true, false)
	if b is Button: b.disabled = true
	return true

func end_meta() -> void:
	if player != null: player.pitch_scale = 1.0

# Star goals, shown again in the pause menu.
func objectives_text() -> String:
	var th: Array = star_thresholds()
	var lines: Array = []
	if score_stars():
		th = star_points()
		lines.append("OBIETTIVI   ·   punti finora %s" % format_points(points))
		for k in th.size():
			lines.append("%s   %s punti" % ["★".repeat(k + 1), format_points(int(th[k]))])
	else:
		lines.append("OBIETTIVI   ·   precisione finora %d%%" % roundi(accuracy_so_far() * 100.0))
		for k in th.size():
			lines.append("%s   precisione %d%%" % ["★".repeat(k + 1), roundi(float(th[k]) * 100.0)])
	if challenge_text() != "": lines[lines.size() - 1] += "   +   sfida: " + challenge_text()
	if story_mode and pass_stars > 0: lines.append("Per andare avanti nella storia servono %s" % "★".repeat(pass_stars))
	return "\n".join(lines)

func toggle_pause() -> void:
	if done or resume_left > 0.0: return
	if paused:
		# back to the game after a 3-2-1 countdown (at once in headless tests)
		if is_instance_valid(pause_panel): pause_panel.queue_free()
		if is_inside_tree() and use_audio: resume_left = RESUME_TIME
		else: resume_now()
		return
	paused = true
	if player != null: player.stream_paused = true
	if paused:
		if not is_instance_valid(stage): return
		pause_panel = panel(Vector2(640, 620))
		label("Pausa", 30, 22, 580, 60, 40, Color.WHITE, pause_panel)
		var goals := label(objectives_text(), 30, 92, 580, 220, 20, Color.WHITE, pause_panel)
		goals.name = "Objectives"
		goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button("Riprendi", 50, 340, 540, toggle_pause, pause_panel, true)
		button("Ricomincia", 50, 420, 540, restart, pause_panel)
		button("Esci", 50, 500, 540, func(): exit_requested.emit(), pause_panel)

func resume_now() -> void:
	resume_left = 0.0
	paused = false
	if player != null and preview_left <= 0.0: player.stream_paused = false

# ---------------- input ----------------
# Whole vertical bands of the screen: left third, middle third, right third.
func lane_of(x: float) -> int:
	return clampi(int(x / (W / LANES)), 0, LANES - 1)

func to_board(pos: Vector2) -> Vector2:
	return pos - (stage.position if is_instance_valid(stage) else Vector2.ZERO)

func begin_touch(id: int, pos: Vector2) -> void:
	if pos.y < TOUCH_TOP: return
	var lane := lane_of(pos.x)
	touches[id] = {"lane": lane}
	press(lane)
	if not last_started.is_empty(): touches[id]["note"] = last_started

func move_touch(id: int, pos: Vector2) -> void:
	if not touches.has(id): return
	# the thumb holding a slide: it only has to lean towards the target column,
	# early is fine (the move counts when the turn comes), coming back undoes it
	var own: Dictionary = touches[id].get("note", {})
	if not own.is_empty() and own.type == "slide" and own.state == "holding":
		if own.moved:
			touches[id].lane = own.to
			return
		var dir := 1.0 if own.to > own.side else -1.0
		if (pos.x - LANE_X[own.side]) * dir >= SLIDE_PULL:
			touches[id].lane = own.side
			if (t - latency) >= own.ts - SLIDE_EARLY:
				move_slide(own)
				touches[id].lane = own.to
			else:
				own.pending = true
		else:
			own.pending = false
		return
	var lane := lane_of(pos.x)
	var was: int = touches[id].lane
	if lane == was: return
	# a thumb holding a charged shot or a hold stays in its column when it drifts
	for n in notes:
		if n.state == "charging" and n.side == was: return
		if n.state == "holding" and n.type == "hold" and n.cur == was: return
	touches[id].lane = lane
	held[was] = false
	held[lane] = true
	slide_to(was, lane)

func end_touch(id: int) -> void:
	if not touches.has(id): return
	var own: Dictionary = touches[id].get("note", {})
	if not own.is_empty() and own.state in ["holding", "charging"]:
		touches[id].lane = own.cur if own.state == "holding" else own.side
	release(touches[id].lane)
	touches.erase(id)

func _input(raw: InputEvent) -> void:
	if not is_visible_in_tree() or done or paused: return
	if not (raw is InputEventScreenTouch or raw is InputEventScreenDrag or raw is InputEventMouseButton or raw is InputEventMouseMotion): return
	if (raw is InputEventMouseButton or raw is InputEventMouseMotion) and raw.device == InputEvent.DEVICE_ID_EMULATION: return
	var event := make_input_local(raw)
	var pos := to_board(event.position)
	if event is InputEventScreenTouch:
		if event.pressed: begin_touch(event.index, pos)
		else: end_touch(event.index)
	elif event is InputEventScreenDrag:
		move_touch(event.index, pos)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: begin_touch(-1, pos)
		else: end_touch(-1)
	elif event is InputEventMouseMotion:
		move_touch(-1, pos)
		return
	else:
		return
	if pos.y >= TOUCH_TOP: get_viewport().set_input_as_handled()

# Keyboard: A S D F or J K L ; or the arrows (left, down, up, right).
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo: return
	var lane := -1
	if event.keycode in [KEY_A, KEY_J, KEY_LEFT]: lane = 0
	elif event.keycode in [KEY_S, KEY_K, KEY_DOWN]: lane = 1
	elif event.keycode in [KEY_D, KEY_L, KEY_UP]: lane = 2
	elif event.keycode in [KEY_F, KEY_SEMICOLON, KEY_RIGHT]: lane = 3
	elif event.keycode in [KEY_ESCAPE, KEY_P] and event.pressed: toggle_pause()
	elif event.keycode in [KEY_SPACE, KEY_E] and event.pressed: use_meta()
	if lane < 0: return
	if event.pressed: press(lane)
	else: release(lane)

# ---------------- drawing ----------------
func progress_of(time: float) -> float:
	return 1.0 - (lane_pos(time) - lane_pos(t - latency))

# Screen y of a moment of the song (the hit line is now).
func y_time(time: float) -> float:
	return y_at(progress_of(time))

func spawn_y() -> float:
	return LANE_TOP + 16.0

func y_at(progress: float) -> float:
	return lerpf(spawn_y(), hit_y, progress)

func lane_color(lane: int) -> Color:
	return [CYAN, VIOLET, PINK, ORANGE][clampi(lane, 0, LANES - 1)]

func paint_lanes() -> void:
	# HUD bars: Flow, Pressione pips, duel
	under.draw_rect(Rect2(270, 182, 250, 12), Color("12263d"))
	under.draw_rect(Rect2(270, 182, 250 * flow, 12), CYAN if flow_time > 0.0 else Color("3b7cff"))
	var limit: int = pressure_limit()
	for k in limit:
		var pip := Vector2(338.0 + k * 182.0 / maxf(1.0, limit), 218.0)
		var pr := minf(8.0, 80.0 / maxf(1.0, limit))
		under.draw_circle(pip, pr, INK)
		under.draw_circle(pip, pr - 2.0, RED if k < pressure else Color("2a3f57"))
	var bar := Rect2(196, 248, 328, 16)
	under.draw_rect(bar, Color(RED, 0.9))
	under.draw_rect(Rect2(bar.position, Vector2(bar.size.x * duel, bar.size.y)), CYAN)
	var knob := Vector2(bar.position.x + bar.size.x * duel, bar.get_center().y)
	under.draw_circle(knob, 15, INK)
	under.draw_circle(knob, 11, Color.WHITE)
	# Piano Tiles board: four flat columns side by side, thin white seams,
	# one hit line. Tiles fill their whole column.
	for lane in LANES:
		var x0: float = LANE_X[lane] - LANE_HALF
		var c := lane_color(lane)
		under.draw_rect(Rect2(x0, LANE_TOP, LANE_HALF * 2.0, H - LANE_TOP), Color(c.darkened(0.86), 0.82 + (0.1 if flow_time > 0.0 else 0.0)))
		under.draw_rect(Rect2(x0, LANE_TOP, LANE_HALF * 2.0, (H - LANE_TOP) * 0.35), Color(1, 1, 1, 0.025))
		if held[lane]: under.draw_rect(Rect2(x0, LANE_TOP, LANE_HALF * 2.0, H - LANE_TOP), Color(c, 0.07))
		var glow := flash[lane]
		if glow > 0.0: under.draw_rect(Rect2(x0, hit_y, LANE_HALF * 2.0, H - hit_y), Color(c, 0.3 * glow))
	under.draw_rect(Rect2(0, hit_y, W, H - hit_y), Color(0, 0, 0, 0.28))
	for k in LANES + 1:
		var sx := clampf(k * LANE_HALF * 2.0, 1.0, W - 1.0)
		under.draw_line(Vector2(sx, LANE_TOP), Vector2(sx, H), Color(1, 1, 1, 0.32), 2.0)
	under.draw_rect(Rect2(0, hit_y - 2.0, W, 4.0), Color(tint.lerp(Color.WHITE, 0.5), 0.8))

# The rival covers a column while a marked note is on its way there.
func marked(lane: int) -> bool:
	for n in notes:
		if n.late and n.side == lane and n.state == "wait":
			var p := progress_of(n.t)
			if p > -0.6 and p < 1.0: return true
	return false

func cover_bottom() -> float:
	return y_at(LATE_SHOW + 0.04)

# Drawn ABOVE the notes and fully opaque: nothing under the rival shows through.
func paint_cover() -> void:
	var font := ThemeDB.fallback_font
	for lane in LANES:
		if not marked(lane): continue
		var x: float = LANE_X[lane]
		var bottom := cover_bottom()
		var box := Rect2(x - LANE_HALF - 2.0, LANE_TOP, LANE_HALF * 2.0 + 4.0, bottom - LANE_TOP)
		cover.draw_rect(box, Color("1a0710"))
		for k in 7:
			var sy := LANE_TOP + 20.0 + k * (bottom - LANE_TOP - 30.0) / 6.0
			cover.draw_line(Vector2(x - LANE_HALF, sy + 16.0), Vector2(x + LANE_HALF, sy - 16.0), Color(RED, 0.35), 3.0)
		cover.draw_rect(Rect2(box.position.x, bottom - 8.0, box.size.x, 8.0), RED)
		cover.draw_string(font, Vector2(x - LANE_HALF, (LANE_TOP + bottom) * 0.5 + 9.0), "MARCATO", HORIZONTAL_ALIGNMENT_CENTER, LANE_HALF * 2.0, 26, Color(RED, 0.95))
	if preview_left > 0.0: paint_preview()
	if resume_left > 0.0:
		cover.draw_rect(Rect2(0, LANE_TOP, W, H - LANE_TOP), Color(0, 0, 0, 0.45))
		var num := str(int(ceil(resume_left)))
		cover.draw_string(font, Vector2(0, H * 0.5 + 60), num, HORIZONTAL_ALIGNMENT_CENTER, W, 220, Color.WHITE)
		cover.draw_string(font, Vector2(0, H * 0.5 + 130), "PRONTO?", HORIZONTAL_ALIGNMENT_CENTER, W, 34, GOLD)

# Before the song: the first series drawn as a small map of the four columns
# (bottom = first tile), with the seconds left.
func paint_preview() -> void:
	var font := ThemeDB.fallback_font
	var seq := first_series()
	cover.draw_rect(Rect2(0, LANE_TOP, W, H - LANE_TOP), Color(0.01, 0.03, 0.07, 0.82))
	cover.draw_string(font, Vector2(0, LANE_TOP + 90), "PRIMA SERIE", HORIZONTAL_ALIGNMENT_CENTER, W, 40, GOLD)
	cover.draw_string(font, Vector2(0, LANE_TOP + 130), "%d tessere in fila: un errore e la serie è persa" % seq.size(), HORIZONTAL_ALIGNMENT_CENTER, W, 22, Color.WHITE)
	var top := LANE_TOP + 170.0
	var bottom := hit_y - 40.0
	# the series as Piano Tiles rows: one tile per row, rows touching
	var rows := {}
	for item in seq: rows[snappedf(item[0], 0.001)] = true
	var order: Array = rows.keys()
	order.sort()
	var step := minf(90.0, (bottom - top) / maxf(1.0, order.size()))
	for k in seq.size():
		var lane: int = seq[k][1]
		var row := order.find(snappedf(seq[k][0], 0.001))
		var y := bottom - step * (row + 1)
		var r := Rect2(LANE_X[lane] - LANE_HALF + 1.0, y, LANE_HALF * 2.0 - 2.0, step)
		cover.draw_rect(r, lane_color(lane))
		cover.draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), INK)
		if step >= 30.0: cover.draw_string(font, Vector2(r.position.x, r.get_center().y + 10), str(row + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, INK)
	for k2 in range(1, LANES):
		cover.draw_line(Vector2(LANE_X[k2] - LANE_HALF, top), Vector2(LANE_X[k2] - LANE_HALF, bottom), Color(1, 1, 1, 0.35), 2.0)
	cover.draw_string(font, Vector2(0, H - 60), "Si parte tra %d" % int(ceil(preview_left)), HORIZONTAL_ALIGNMENT_CENTER, W, 30, CYAN)

func visible_state(n: Dictionary) -> bool:
	return not n.state in ["dodged"]

# Seconds of song a tile covers: one row, or the whole long note. A tile is
# cut only if the next tile of its column comes sooner (hand-made charts).
# PERFETTO on the bottom edge: the bottom of a tile reaches the hit line
# exactly on the beat ("lead", the part already below the line, is 0).
func fit_tiles() -> void:
	var next := {}
	for k in range(notes.size() - 1, -1, -1):
		var n: Dictionary = notes[k]
		var lane: int = n.side
		var row: float = n.get("row", row_time())
		var d := row
		n["lead"] = 0.0
		if n.type in LONG:
			d = maxf(n.len, row)
		else:
			if next.has(lane): d = minf(d, next[lane] - n.t)
			d = maxf(d, row * 0.25)
		n["dur"] = d
		next[lane] = n.t - float(n.get("lead", 0.0))

func row_time() -> float:
	return float(chart.get("row", 1.0)) * spb

func travel() -> float:
	return hit_y - spawn_y()

# Height on screen of `seconds` of song starting at `time`: tiles of one row are
# all the same height and the next row starts exactly where a tile ends.
func span_px(seconds: float, time: float) -> float:
	return (lane_pos(time + seconds) - lane_pos(time)) * travel()

func tile_height(n: Dictionary) -> float:
	return span_px(float(n.get("dur", row_time())), tile_start(n))

# Moment the bottom edge of the tile reaches the hit line.
func tile_start(n: Dictionary) -> float:
	return n.t - float(n.get("lead", 0.0))

# A tile fills its column; its bottom edge reaches the hit line on the beat.
func tile_box(x: float, bottom: float, h: float) -> Rect2:
	return Rect2(x - LANE_HALF + 1.0, bottom - h, LANE_HALF * 2.0 - 2.0, h)

# The part of a tile below the scoreboard.
func clip_box(r: Rect2) -> Rect2:
	var top := maxf(r.position.y, LANE_TOP)
	return Rect2(r.position.x, top, r.size.x, maxf(0.0, r.end.y - top))

var _boxes := {}
func rounded(fill: Color, radius: int, border: Color = Color(0, 0, 0, 0), width: int = 0) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d" % [fill.to_html(), radius, border.to_html(), width]
	if _boxes.has(key): return _boxes[key]
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	if width > 0:
		box.border_color = border
		box.set_border_width_all(width)
		box.draw_center = fill.a > 0.0
	box.anti_aliasing = true
	_boxes[key] = box
	return box

# Flat Piano Tiles key: solid color, a darker foot, a dark seam on top so two
# tiles stacked in one column still read as two.
func draw_tile(r: Rect2, fill: Color, lit: bool = true) -> void:
	var c := clip_box(r)
	if c.size.y <= 0.5: return
	canvas.draw_rect(c, fill)
	if lit:
		canvas.draw_rect(clip_box(Rect2(r.position.x, r.end.y - minf(16.0, r.size.y * 0.12), r.size.x, minf(16.0, r.size.y * 0.12))), fill.darkened(0.3))
		canvas.draw_rect(clip_box(Rect2(r.position.x + 10.0, r.position.y + 10.0, 6.0, maxf(0.0, r.size.y - 36.0))), Color(1, 1, 1, 0.22))
	if r.position.y >= LANE_TOP: canvas.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 3.0), Color(INK, 0.85))

# Color of a tile after it was judged: played tiles go dark like in Piano
# Tiles, missed ones turn red.
func spent_color(n: Dictionary, c: Color) -> Color:
	match n.state:
		"miss", "foul_hit", "broken": return Color(RED, 0.75)
		"annulled": return Color(RED.darkened(0.5), 0.45)
	return Color(c.lerp(Color.WHITE, 0.5), 0.16)

func paint() -> void:
	var font := ThemeDB.fallback_font
	paint_chains()
	for n in notes:
		if not visible_state(n): continue
		var p := progress_of(n.t)
		var bottom := y_time(tile_start(n))
		var h := tile_height(n)
		if bottom <= LANE_TOP or bottom - h >= H: continue
		if n.late and p < LATE_SHOW and n.state == "wait": continue
		var x: float = note_x(n, p)
		var c := lane_color(n.side)
		var live: bool = n.state in ["wait", "holding", "charging"]
		if n.jump and n.state == "wait":
			if p < JUMP_AT + 0.08: c = lane_color(n.from)
			if p < JUMP_AT + 0.1:
				var wy := y_at(JUMP_AT)
				var wx: float = LANE_X[n.from]
				canvas.draw_rect(Rect2(wx - LANE_HALF + 8.0, wy - 10.0, LANE_HALF * 2.0 - 16.0, 20.0), Color(RED, 0.9))
				canvas.draw_string(font, Vector2(wx - LANE_HALF, wy - 16), "MURO", HORIZONTAL_ALIGNMENT_CENTER, LANE_HALF * 2.0, 22, RED)
		var box := tile_box(x, bottom, h)
		if n.type == "slide":
			paint_slide(n, bottom, live)
			continue
		if n.type == "charge":
			paint_charge(n, box, live)
			continue
		if n.type == "foul":
			draw_tile(box, Color("b3202c") if n.state == "wait" else Color(RED, 0.4), n.state == "wait")
			var cb := clip_box(box)
			if cb.size.y > 40.0:
				var k := minf(cb.size.x, cb.size.y) * 0.2
				var m := cb.get_center()
				canvas.draw_line(m + Vector2(-k, -k), m + Vector2(k, k), Color.WHITE, 6.0)
				canvas.draw_line(m + Vector2(-k, k), m + Vector2(k, -k), Color.WHITE, 6.0)
				canvas.draw_string(font, Vector2(cb.position.x, m.y + k + 30.0), "FALLO", HORIZONTAL_ALIGNMENT_CENTER, cb.size.x, 18, Color.WHITE)
			continue
		var fill := GOLD if n.type == "shot" else c
		if not live: fill = spent_color(n, fill)
		draw_tile(box, fill, live)
		if n.late and live: canvas.draw_rect(clip_box(box), Color(RED, 0.9), false, 4.0)
		if n.type == "hold" and live: paint_held_fill(n, box, c)
		if n.type == "shot" and live:
			canvas.draw_string(font, Vector2(box.position.x, minf(box.end.y, H) - box.size.y * 0.5 + 10.0), "TIRO", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 28, INK)

# Long tile: the part already past the hit line lights up while the thumb
# holds it, a white core shows it must be held.
func paint_held_fill(n: Dictionary, box: Rect2, c: Color) -> void:
	var core := Rect2(box.get_center().x - 7.0, box.position.y + 14.0, 14.0, maxf(0.0, box.size.y - 28.0))
	canvas.draw_rect(clip_box(core), Color(1, 1, 1, 0.55))
	if n.state in ["holding", "charging"]:
		var lit := Rect2(box.position.x, maxf(box.position.y, hit_y), box.size.x, 0.0)
		lit.size.y = maxf(0.0, box.end.y - lit.position.y)
		canvas.draw_rect(lit, Color(c.lerp(Color.WHITE, 0.55), 0.9))

# Slide: a long tile that starts in its column and continues, after the turn,
# in the column next to it. The thumb slides across at the arrow.
func slide_x(n: Dictionary, time: float) -> float:
	return lerpf(LANE_X[n.side], LANE_X[n.to], smoothstep(n.ts - 0.1, n.ts + 0.1, time))

func paint_slide(n: Dictionary, bottom: float, live: bool) -> void:
	var font := ThemeDB.fallback_font
	var low_h := span_px(n.ts - tile_start(n), tile_start(n))
	var high_h := span_px(n.t + n.len - n.ts, n.ts)
	var c0 := lane_color(n.side)
	var c1 := lane_color(n.to)
	var low := tile_box(LANE_X[n.side], bottom, low_h)
	var high := tile_box(LANE_X[n.to], bottom - low_h, high_h)
	# One tile of one colour that leans into the next column at the turn
	# (Gabri's choice "Diagonale"): the shape itself shows where the thumb goes.
	var col := c0 if live else spent_color(n, c0)
	var turn := low.position.y
	var lean := minf(low.size.y, high.size.y) * 0.55
	var x0: float = LANE_X[n.side]
	var x1: float = LANE_X[n.to]
	var low_part := Rect2(low.position.x, turn + lean * 0.5, low.size.x, low.size.y - lean * 0.5)
	var high_part := Rect2(high.position.x, high.position.y, high.size.x, high.size.y - lean * 0.5)
	draw_tile(low_part, col, live)
	draw_tile(high_part, col, live)
	var band := PackedVector2Array([Vector2(low.position.x, turn + lean * 0.5), Vector2(low.end.x, turn + lean * 0.5), Vector2(high.end.x, turn - lean * 0.5), Vector2(high.position.x, turn - lean * 0.5)])
	for poly in Geometry2D.intersect_polygons(band, PackedVector2Array([Vector2(0, LANE_TOP), Vector2(W, LANE_TOP), Vector2(W, H), Vector2(0, H)])):
		canvas.draw_colored_polygon(poly, col)
	if not live: return
	paint_held_fill(n, low_part, c0)
	if n.moved: paint_held_fill(n, high_part, c0)
	var trail := PackedVector2Array()
	for pt in [Vector2(x0, low.end.y - 20.0), Vector2(x0, turn + lean * 0.5), Vector2(x1, turn - lean * 0.5), Vector2(x1, high.position.y + 20.0)]:
		trail.append(Vector2(pt.x, clampf(pt.y, LANE_TOP, H)))
	canvas.draw_polyline(trail, Color(1, 1, 1, 0.5), 6.0)
	if n.state == "holding" and not n.moved:
		var ready: bool = (t - latency) >= n.ts - SLIDE_EARLY
		canvas.draw_string(font, Vector2(LANE_X[n.to] - LANE_HALF, hit_y - 24), "SCIVOLA QUI" if ready else "TIENI", HORIZONTAL_ALIGNMENT_CENTER, LANE_HALF * 2.0, 22, GREEN if ready else GOLD)
	elif n.state == "wait" and bottom > LANE_TOP + 30.0:
		canvas.draw_string(font, Vector2(low.position.x, minf(bottom, H) - 22.0), "SCATTO", HORIZONTAL_ALIGNMENT_CENTER, low.size.x, 20, INK)

# Charged shot (outer columns only): a long gold tile; let go when its top edge
# (the gold bar) reaches the hit line.
func paint_charge(n: Dictionary, box: Rect2, live: bool) -> void:
	var font := ThemeDB.fallback_font
	var now := t - latency
	draw_tile(box, GOLD if live else spent_color(n, GOLD), live)
	if not live: return
	var ready: bool = n.state == "charging" and absf(now - (n.t + n.len)) <= window()
	if box.position.y > LANE_TOP:
		canvas.draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 12.0), GREEN if ready else Color.WHITE)
		canvas.draw_string(font, Vector2(box.position.x, box.position.y + 40.0), "LASCIA!", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 22, INK)
	paint_held_fill(n, box, GREEN if ready else GOLD)
	if n.state == "charging":
		canvas.draw_string(font, Vector2(LANE_X[n.side] - 110, hit_y - 26), "TIRA!" if ready else "CARICA", HORIZONTAL_ALIGNMENT_CENTER, 220, 26, GREEN if ready else GOLD)
	elif box.end.y > LANE_TOP + 40.0:
		canvas.draw_string(font, Vector2(box.position.x, minf(box.end.y, H) - 24.0), "TIENI", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 22, INK)

# Column x of a note; a "jump" note slides to its real column at the wall.
func note_x(n: Dictionary, p: float) -> float:
	if not n.jump: return LANE_X[n.side]
	var k := smoothstep(JUMP_AT, JUMP_AT + 0.08, p)
	return lerpf(LANE_X[n.from], LANE_X[n.side], k)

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
