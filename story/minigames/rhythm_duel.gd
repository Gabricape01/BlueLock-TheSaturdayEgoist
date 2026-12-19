extends Control
# Two-player Rhythm duel (V9.17.1, Minigiochi only) on one phone in PORTRAIT,
# split in two HORIZONTAL halves: player 1 sits at the bottom (tiles fall down
# to a hit line near the bottom edge), player 2 sits across the table at the
# top (the same board turned 180°: tiles "fall up" to a hit line near the top
# edge). Four whole columns each. Both play the same track and the same tiles
# at Normale; the judgement is the regular Rhythm engine (rhythm.gd), one
# instance per player, driven by one shared clock and one music player.
# Nobody is knocked out: whoever has more points when the song ends wins.
# Only tap/double tracks are offered (the extra tracks): two thumbs each.
signal exit_requested
signal finished(winner: int, stats: Array)

const RHYTHM = preload("res://story/minigames/rhythm.gd")
const Art = preload("res://story/art.gd")
const W := 720.0
const BASE_H := 1280.0
const MAX_H := 1800.0
const COL := 180.0
# Each half, in its own player's view: the HUD strip next to the middle line,
# then the lanes, the hit line HIT_FROM_EDGE px from the player's edge.
const HUD := 86.0
const HIT_FROM_EDGE := 96.0
const COUNTDOWN := 3.0
const NAMES := ["GIOCATORE 1", "GIOCATORE 2"]
const SIDE_COLORS := [Color("60ecff"), Color("ff6fb0")]
const LANE_COLORS := [Color("60ecff"), Color("8f6bff"), Color("ff6fb0"), Color("ff9f43")]
const INK := Color("061325")
const GOLD := Color("ffd66b")
const RED := Color("ff6b6b")
const PALE := Color("afc8dc")

static var saved_scale := Vector2i(1280, 720)
static var saved_orientation := -1

var chart: Dictionary = {}
var latency := 0.0
var players: Array = []  # two rhythm engines (never added to the tree)
var t := -2.0
var lead_in := 2.0
var countdown := 0.0
var paused := false
var done := false
var use_audio := false
var player: AudioStreamPlayer
var touches := {}  # touch id -> [player, lane]
var feedback: Array = [["", Color.WHITE, 0.0], ["", Color.WHITE, 0.0]]
var H := BASE_H
var stage: Control
var canvas: Control
var pause_panel: Control
var end_panel: Control
var winner := -1

func setup(data: Dictionary, latency_ms: float = 0.0) -> void:
	chart = data
	latency = latency_ms / 1000.0
	lead_in = float(chart.get("lead_in", 2.0))
	for e in players:
		if is_instance_valid(e): e.free()
	players.clear()
	for k in 2:
		var e = RHYTHM.new()
		e.setup(chart, false, latency_ms, 1)
		e.pressure_on = false
		players.append(e)
	t = -lead_in
	done = false
	paused = false
	winner = -1
	touches.clear()
	feedback = [["", Color.WHITE, 0.0], ["", Color.WHITE, 0.0]]

# The two engines are never in the tree: free them with the duel.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for e in players:
			if is_instance_valid(e): e.free()
		players.clear()

# ---------------- portrait ----------------
func _enter_tree() -> void:
	top_level = true
	var win := get_tree().root
	saved_scale = win.content_scale_size
	win.content_scale_size = Vector2i(int(W), int(BASE_H))
	if OS.has_feature("mobile"):
		saved_orientation = DisplayServer.screen_get_orientation()
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT)

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(relayout): vp.size_changed.disconnect(relayout)
	var tree := get_tree()
	if tree != null and tree.root != null: tree.root.content_scale_size = saved_scale
	if OS.has_feature("mobile") and saved_orientation >= 0:
		DisplayServer.screen_set_orientation(saved_orientation as DisplayServer.ScreenOrientation)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	relayout()
	get_viewport().size_changed.connect(relayout)
	use_audio = DisplayServer.get_name() != "headless"
	if use_audio:
		player = AudioStreamPlayer.new()
		var path := str(chart.get("music", ""))
		player.stream = load(path) if path != "" and ResourceLoader.exists(path) else null
		add_child(player)
		countdown = COUNTDOWN

# The 720-wide board, centered, as tall as the phone allows.
func relayout() -> void:
	var vis := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = vis
	H = clampf(vis.y, BASE_H, MAX_H)
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	stage = Control.new()
	stage.name = "Board"
	stage.position = Vector2(maxf(0.0, (vis.x - W) * 0.5), maxf(0.0, (vis.y - H) * 0.5))
	stage.size = Vector2(W, H)
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	build()
	if done: show_end()
	elif paused:
		paused = false
		toggle_pause()

func half_h() -> float:
	return H * 0.5

func hit_y() -> float:
	return half_h() - HIT_FROM_EDGE

func build() -> void:
	var dark := ColorRect.new()
	dark.color = Color("040b16")
	dark.size = Vector2(W, H)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(dark)
	var back := Art.art(stage, Art.place(str(chart.get("place", "stadio"))), 0, 0, W, H)
	back.modulate = Color(0.3, 0.33, 0.42)
	canvas = Control.new()
	canvas.size = Vector2(W, H)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(paint)
	stage.add_child(canvas)
	# pause on the middle line, between the two HUD strips
	var pause := Button.new()
	pause.name = "Pause"
	pause.text = "II"
	pause.position = Vector2(W * 0.5 - 40, half_h() - 30)
	pause.size = Vector2(80, 60)
	Art.button(pause, false)
	pause.pressed.connect(toggle_pause)
	stage.add_child(pause)

func button(words: String, x: float, y: float, w: float, action: Callable, parent: Control, lit: bool = false) -> Button:
	var b := Button.new()
	b.text = words
	b.position = Vector2(x, y)
	b.size = Vector2(w, 60)
	Art.button(b, lit)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

# ---------------- clock ----------------
func _process(dt: float) -> void:
	if done or paused: return
	if countdown > 0.0:
		countdown = maxf(0.0, countdown - dt)
		if countdown == 0.0 and player != null: player.play()
		canvas.queue_redraw()
		return
	advance(dt)

func song_length() -> float:
	return players[0].song_length() if not players.is_empty() else 0.0

func advance(dt: float) -> void:
	if done or paused: return
	t += dt
	if use_audio and player != null and player.playing:
		var heard := player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - lead_in
		if absf(heard - t) > 0.03: t = heard
	for k in 2:
		var e = players[k]
		var missed: int = e.stats.miss
		if t > e.t: e.advance(t - e.t)
		if e.stats.miss > missed: say(k, "MANCATO", RED)
		feedback[k][2] = maxf(0.0, feedback[k][2] - dt)
	refresh()
	if players[0].done and players[1].done: finish()
	elif t >= song_length() + 0.2:
		for e in players: e.complete()
		finish()

func press(who: int, lane: int) -> void:
	if done or paused or countdown > 0.0: return
	var e = players[who]
	var before: Array = [e.stats.perfect, e.stats.good, e.stats.miss]
	e.press(lane)
	if e.stats.miss > before[2]: say(who, "ERRORE", RED)
	elif e.stats.perfect > before[0]: say(who, "PERFETTO", LANE_COLORS[0])
	elif e.stats.good > before[1]: say(who, "BUONO", Color.WHITE)
	refresh()

func release(who: int, lane: int) -> void:
	if players.is_empty(): return
	players[who].release(lane)

func say(who: int, text: String, color: Color) -> void:
	feedback[who] = [text, color, 0.6]

func refresh() -> void:
	if is_instance_valid(canvas): canvas.queue_redraw()

# ---------------- end ----------------
func finish() -> void:
	if done: return
	done = true
	if player != null: player.stop()
	var p0: int = players[0].points
	var p1: int = players[1].points
	winner = 0 if p0 > p1 else (1 if p1 > p0 else -1)
	show_end()
	finished.emit(winner, [players[0].stats, players[1].stats])

# The result is painted in each half, facing its player (see paint); the
# buttons sit on the middle line.
func show_end() -> void:
	if not is_inside_tree() or not is_instance_valid(stage): return
	if is_instance_valid(end_panel): end_panel.queue_free()
	end_panel = make_panel(Vector2(660, 180))
	var head := Label.new()
	head.name = "Winner"
	head.text = "PAREGGIO!" if winner < 0 else "VINCE %s!" % NAMES[winner]
	head.position = Vector2(20, 8)
	head.size = Vector2(620, 50)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 30)
	head.add_theme_color_override("font_color", GOLD if winner < 0 else SIDE_COLORS[winner])
	end_panel.add_child(head)
	button("Rivincita", 20, 90, 300, restart, end_panel, true).name = "Rematch"
	button("Menu minigiochi", 340, 90, 300, func(): exit_requested.emit(), end_panel).name = "Exit"
	if is_instance_valid(canvas): canvas.queue_redraw()

func make_panel(dim: Vector2) -> Control:
	var p := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("061325f2")
	box.set_corner_radius_all(18)
	box.border_color = GOLD
	box.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", box)
	p.size = dim
	p.position = (Vector2(W, H) - dim) * 0.5
	stage.add_child(p)
	return p

func restart() -> void:
	if is_instance_valid(end_panel): end_panel.queue_free()
	if is_instance_valid(pause_panel): pause_panel.queue_free()
	setup(chart, latency * 1000.0)
	refresh()
	if player != null:
		player.stop()
		player.stream_paused = false
		countdown = COUNTDOWN

func toggle_pause() -> void:
	if done: return
	if paused:
		paused = false
		if is_instance_valid(pause_panel): pause_panel.queue_free()
		if player != null:
			player.stream_paused = false
			if countdown <= 0.0 and not player.playing: player.play(maxf(0.0, t + lead_in))
		return
	paused = true
	if player != null: player.stream_paused = true
	if not is_inside_tree(): return
	if not is_instance_valid(stage): return
	pause_panel = make_panel(Vector2(560, 300))
	button("Riprendi", 40, 30, 480, toggle_pause, pause_panel, true)
	button("Ricomincia", 40, 120, 480, restart, pause_panel)
	button("Esci", 40, 210, 480, func(): exit_requested.emit(), pause_panel)

# ---------------- input ----------------
# Bottom half: player 1; top half: player 2, whose columns are mirrored (they
# read the board upside down). The HUD strips around the middle line are not
# part of the columns. Returns [player, lane], or [] outside the columns.
static func slot_of(pos: Vector2, height: float = BASE_H) -> Array:
	var half := height * 0.5
	var who := 0 if pos.y >= half else 1
	var from_middle := absf(pos.y - half)
	if from_middle < HUD: return []
	var x := pos.x if who == 0 else W - pos.x
	return [who, clampi(int(x / COL), 0, 3)]

func to_board(pos: Vector2) -> Vector2:
	return pos - (stage.position if is_instance_valid(stage) else Vector2.ZERO)

func begin_touch(id: int, pos: Vector2) -> void:
	var slot := slot_of(pos, H)
	if slot.is_empty(): return
	touches[id] = slot
	press(slot[0], slot[1])

func end_touch(id: int) -> void:
	if not touches.has(id): return
	var slot: Array = touches[id]
	touches.erase(id)
	release(slot[0], slot[1])

func _input(raw: InputEvent) -> void:
	if not is_visible_in_tree() or done or paused: return
	if raw is InputEventScreenTouch or raw is InputEventMouseButton:
		if raw is InputEventMouseButton and (raw.device == InputEvent.DEVICE_ID_EMULATION or raw.button_index != MOUSE_BUTTON_LEFT): return
		var event := make_input_local(raw)
		var id: int = event.index if event is InputEventScreenTouch else -1
		var pos := to_board(event.position)
		if event.pressed: begin_touch(id, pos)
		else: end_touch(id)
		if not slot_of(pos, H).is_empty(): get_viewport().set_input_as_handled()

# Keyboard: player 1 (bottom) A S D F, player 2 (top) J K L ; or the arrows.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo: return
	var keys := {KEY_A: [0, 0], KEY_S: [0, 1], KEY_D: [0, 2], KEY_F: [0, 3], KEY_J: [1, 0], KEY_K: [1, 1], KEY_L: [1, 2], KEY_SEMICOLON: [1, 3],
		KEY_LEFT: [1, 0], KEY_DOWN: [1, 1], KEY_UP: [1, 2], KEY_RIGHT: [1, 3]}
	if event.keycode in [KEY_ESCAPE, KEY_P] and event.pressed:
		toggle_pause()
		return
	if not keys.has(event.keycode): return
	var slot: Array = keys[event.keycode]
	if event.pressed: press(slot[0], slot[1])
	else: release(slot[0], slot[1])

# ---------------- drawing ----------------
# Each half is drawn in its player's own view (720 x H/2, their edge at the
# bottom); player 2's view is turned 180° around the middle of the screen.
func y_of(e, time: float) -> float:
	var p: float = 1.0 - (e.lane_pos(time) - e.lane_pos(e.t - e.latency))
	return lerpf(HUD, hit_y(), p)

func view(k: int) -> void:
	if k == 0: canvas.draw_set_transform(Vector2(0, half_h()), 0.0, Vector2.ONE)
	else: canvas.draw_set_transform(Vector2(W, half_h()), PI, Vector2.ONE)

func text(words: String, y: float, px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	canvas.draw_string_outline(font, Vector2(0, y), words, HORIZONTAL_ALIGNMENT_CENTER, W, px, 8, INK)
	canvas.draw_string(font, Vector2(0, y), words, HORIZONTAL_ALIGNMENT_CENTER, W, px, color)

func paint() -> void:
	if players.size() < 2: return
	var font := ThemeDB.fallback_font
	var hh := half_h()
	var hy := hit_y()
	for k in 2:
		var e = players[k]
		view(k)
		for lane in 4:
			var lx := lane * COL
			var c: Color = LANE_COLORS[lane]
			canvas.draw_rect(Rect2(lx, HUD, COL, hh - HUD), Color(c.darkened(0.86), 0.85))
			if e.held[lane]: canvas.draw_rect(Rect2(lx, HUD, COL, hh - HUD), Color(c, 0.07))
			if e.flash[lane] > 0.0: canvas.draw_rect(Rect2(lx, hy, COL, hh - hy), Color(c, 0.3 * e.flash[lane]))
		for n in e.notes:
			if n.state == "dodged": continue
			var start: float = n.t - float(n.get("lead", 0.0))
			var bottom := y_of(e, start)
			var top := y_of(e, start + float(n.get("dur", e.row_time())))
			if bottom <= HUD or top >= hh: continue
			var c: Color = LANE_COLORS[n.side]
			var live: bool = n.state == "wait"
			var fill := c
			if n.state in ["miss", "broken"]: fill = Color(RED, 0.75)
			elif n.state == "annulled": fill = Color(RED.darkened(0.5), 0.45)
			elif not live: fill = Color(c.lerp(Color.WHITE, 0.5), 0.16)
			var r := Rect2(n.side * COL + 1.0, maxf(top, HUD), COL - 2.0, minf(bottom, hh) - maxf(top, HUD))
			if r.size.y <= 0.5: continue
			canvas.draw_rect(r, fill)
			if live: canvas.draw_rect(Rect2(r.position.x, r.end.y - minf(12.0, r.size.y * 0.12), r.size.x, minf(12.0, r.size.y * 0.12)), fill.darkened(0.3))
			if top >= HUD: canvas.draw_rect(Rect2(r.position.x, top, r.size.x, 3.0), Color(INK, 0.85))
		canvas.draw_rect(Rect2(0, hy, W, hh - hy), Color(0, 0, 0, 0.28))
		for s in 5:
			canvas.draw_line(Vector2(clampf(s * COL, 1.0, W - 1.0), HUD), Vector2(clampf(s * COL, 1.0, W - 1.0), hh), Color(1, 1, 1, 0.3), 2.0)
		canvas.draw_rect(Rect2(0, hy - 2.0, W, 4.0), Color(SIDE_COLORS[k], 0.9))
		# HUD strip next to the middle line: name left, score right, track progress
		canvas.draw_rect(Rect2(0, 0, W, HUD), Color("04101fe6"))
		var lead: bool = e.points > players[1 - k].points
		canvas.draw_string(font, Vector2(20, 34), NAMES[k], HORIZONTAL_ALIGNMENT_LEFT, 260, 22, SIDE_COLORS[k])
		canvas.draw_string(font, Vector2(20, 66), str(chart.get("title", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 260, 14, PALE)
		canvas.draw_string(font, Vector2(420, 62), RHYTHM.format_points(e.points), HORIZONTAL_ALIGNMENT_RIGHT, 280, 40, GOLD if lead else Color.WHITE)
		var progress := clampf(t / maxf(1.0, song_length()), 0.0, 1.0)
		canvas.draw_rect(Rect2(0, HUD - 5.0, W * progress, 5.0), GOLD)
		if feedback[k][2] > 0.0 and not done: text(feedback[k][0], HUD + 170, 44, feedback[k][1])
		if e.stats.combo >= 3 and not done: text("%d COMBO" % e.stats.combo, HUD + 220, 26, Color.WHITE)
		if countdown > 0.0:
			canvas.draw_rect(Rect2(0, HUD, W, hh - HUD), Color(0, 0, 0, 0.55))
			text(NAMES[k], HUD + 110, 36, SIDE_COLORS[k])
			text("Le tue tessere scendono verso di te.", HUD + 160, 22, Color.WHITE)
			text(str(int(ceil(countdown))), hh - 170, 140, Color.WHITE)
			text("Chi fa più punti vince.", hh - 40, 22, GOLD)
		if done:
			canvas.draw_rect(Rect2(0, HUD, W, hh - HUD), Color(0, 0, 0, 0.6))
			var verdict := "PAREGGIO" if winner < 0 else ("HAI VINTO!" if winner == k else "HAI PERSO")
			text(verdict, HUD + 230, 64, GOLD if winner < 0 else (SIDE_COLORS[k] if winner == k else RED))
			text(RHYTHM.format_points(e.points), HUD + 300, 48, Color.WHITE)
			var acc := roundi(float(e.stats.get("accuracy", e.accuracy())) * 100.0)
			text("Precisione %d%%   ·   Combo max %d   ·   Mancati %d" % [acc, e.stats.max_combo, e.stats.miss], HUD + 346, 20, PALE)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	canvas.draw_rect(Rect2(0, hh - 3.0, W, 6.0), GOLD)
