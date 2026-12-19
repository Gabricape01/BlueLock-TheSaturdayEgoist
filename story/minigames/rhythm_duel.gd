extends Control
# Two-player Rhythm duel (V9.17, Minigiochi only) on one phone held in
# LANDSCAPE: the left half is player 1, the right half player 2, four columns
# each. Both play the same track and the same tiles at Normale; the judgement
# is the regular Rhythm engine (rhythm.gd), one instance per player, driven by
# one shared clock and one music player. Nobody is knocked out: whoever has
# more points when the song ends wins. Only tap/double tracks are offered
# (the extra tracks), so each player needs two thumbs at most.
signal exit_requested
signal finished(winner: int, stats: Array)

const RHYTHM = preload("res://story/minigames/rhythm.gd")
const Art = preload("res://story/art.gd")
const W := 1280.0
const H := 720.0
const HALF := 640.0
const COL := 160.0
const TOP := 104.0
const HIT := 610.0
const COUNTDOWN := 3.0
const NAMES := ["GIOCATORE 1", "GIOCATORE 2"]
const SIDE_COLORS := [Color("60ecff"), Color("ff6fb0")]
const LANE_COLORS := [Color("60ecff"), Color("8f6bff"), Color("ff6fb0"), Color("ff9f43")]
const INK := Color("061325")
const GOLD := Color("ffd66b")
const RED := Color("ff6b6b")
const PALE := Color("afc8dc")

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
var canvas: Control
var score_labels: Array = []
var grade_labels: Array = []
var combo_labels: Array = []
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

func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	build()
	use_audio = DisplayServer.get_name() != "headless"
	if use_audio:
		player = AudioStreamPlayer.new()
		var path := str(chart.get("music", ""))
		player.stream = load(path) if path != "" and ResourceLoader.exists(path) else null
		add_child(player)
		countdown = COUNTDOWN

func build() -> void:
	var back := Art.art(self, Art.place(str(chart.get("place", "stadio"))), 0, 0, W, H)
	back.modulate = Color(0.3, 0.33, 0.42)
	canvas = Control.new()
	canvas.size = Vector2(W, H)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(paint)
	add_child(canvas)
	score_labels.clear()
	grade_labels.clear()
	combo_labels.clear()
	for k in 2:
		var x0 := k * HALF
		# player 1 on the left edge, player 2 on the right edge, the middle stays free
		var hx := 24.0 if k == 0 else W - 324.0
		var who := label(NAMES[k], hx, 8, 300, 32, 20, SIDE_COLORS[k])
		who.name = "Name%d" % k
		var sc := label("0", hx, 40, 300, 56, 40, Color.WHITE)
		sc.name = "Score%d" % k
		if k == 1:
			who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_labels.append(sc)
		var gr := label("", x0, TOP + 150, HALF, 60, 40, Color.WHITE)
		gr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grade_labels.append(gr)
		var co := label("", x0, TOP + 210, HALF, 40, 26, Color.WHITE)
		co.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		combo_labels.append(co)
	var title := label(str(chart.get("title", "Duello")).to_upper(), 400, 6, 480, 30, 16, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pause := Button.new()
	pause.name = "Pause"
	pause.text = "II"
	pause.position = Vector2(W * 0.5 - 40, 40)
	pause.size = Vector2(80, 56)
	Art.button(pause, false)
	pause.pressed.connect(toggle_pause)
	add_child(pause)

func label(words: String, x: float, y: float, w: float, h: float, px: int, color: Color, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = words
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else self).add_child(l)
	return l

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
	for k in mini(2, score_labels.size()):
		var e = players[k]
		score_labels[k].text = RHYTHM.format_points(e.points)
		var lead: bool = e.points > players[1 - k].points
		score_labels[k].add_theme_color_override("font_color", GOLD if lead else Color.WHITE)
		grade_labels[k].text = feedback[k][0] if feedback[k][2] > 0.0 else ""
		grade_labels[k].add_theme_color_override("font_color", feedback[k][1])
		combo_labels[k].text = ("%d COMBO" % e.stats.combo) if e.stats.combo >= 3 else ""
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

func show_end() -> void:
	if not is_inside_tree(): return
	if is_instance_valid(end_panel): end_panel.queue_free()
	end_panel = make_panel(Vector2(820, 560))
	var head := label("PAREGGIO!" if winner < 0 else "VINCE %s!" % NAMES[winner], 20, 20, 780, 70, 44, GOLD if winner < 0 else SIDE_COLORS[winner], end_panel)
	head.name = "Winner"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.headline(head)
	for k in 2:
		var e = players[k]
		var x := 40.0 + k * 380.0
		label(NAMES[k] + ("  ★" if k == winner else ""), x, 110, 360, 36, 22, SIDE_COLORS[k], end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label(RHYTHM.format_points(e.points), x, 150, 360, 70, 52, Color.WHITE, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lines := "Precisione %d%%\nCombo max %d\nPerfetti %d   Buoni %d\nMancati %d" % [roundi(float(e.stats.get("accuracy", e.accuracy())) * 100.0), e.stats.max_combo, e.stats.perfect, e.stats.good, e.stats.miss]
		var info := label(lines, x, 226, 360, 140, 19, PALE, end_panel)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button("Rivincita", 40, 400, 360, restart, end_panel, true).name = "Rematch"
	button("Menu minigiochi", 420, 400, 360, func(): exit_requested.emit(), end_panel).name = "Exit"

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
	add_child(p)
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
	pause_panel = make_panel(Vector2(560, 380))
	label("Pausa", 20, 20, 520, 60, 40, Color.WHITE, pause_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button("Riprendi", 40, 110, 480, toggle_pause, pause_panel, true)
	button("Ricomincia", 40, 190, 480, restart, pause_panel)
	button("Esci", 40, 270, 480, func(): exit_requested.emit(), pause_panel)

# ---------------- input ----------------
# Left half: player 1, right half: player 2; four whole columns each.
static func slot_of(x: float) -> Array:
	var who := 0 if x < HALF else 1
	var lane := clampi(int((x - who * HALF) / COL), 0, 3)
	return [who, lane]

func begin_touch(id: int, pos: Vector2) -> void:
	if pos.y < TOP: return
	var slot := slot_of(pos.x)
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
		if event.pressed: begin_touch(id, event.position)
		else: end_touch(id)
		if event.position.y >= TOP: get_viewport().set_input_as_handled()

# Keyboard: player 1 A S D F, player 2 J K L ; (or the arrows).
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
# Screen y of a moment of the song for one player's board (the hit line is now).
func y_of(e, time: float) -> float:
	var p: float = 1.0 - (e.lane_pos(time) - e.lane_pos(e.t - e.latency))
	return lerpf(TOP, HIT, p)

func paint() -> void:
	var font := ThemeDB.fallback_font
	for k in 2:
		var e = players[k]
		var x0 := k * HALF
		for lane in 4:
			var lx := x0 + lane * COL
			var c: Color = LANE_COLORS[lane]
			canvas.draw_rect(Rect2(lx, TOP, COL, H - TOP), Color(c.darkened(0.86), 0.85))
			if e.held[lane]: canvas.draw_rect(Rect2(lx, TOP, COL, H - TOP), Color(c, 0.07))
			if e.flash[lane] > 0.0: canvas.draw_rect(Rect2(lx, HIT, COL, H - HIT), Color(c, 0.3 * e.flash[lane]))
		for n in e.notes:
			if n.state == "dodged": continue
			var start: float = n.t - float(n.get("lead", 0.0))
			var bottom := y_of(e, start)
			var top := y_of(e, start + float(n.get("dur", e.row_time())))
			if bottom <= TOP or top >= H: continue
			var c: Color = LANE_COLORS[n.side]
			var live: bool = n.state == "wait"
			var fill := c
			if n.state in ["miss", "broken"]: fill = Color(RED, 0.75)
			elif n.state == "annulled": fill = Color(RED.darkened(0.5), 0.45)
			elif not live: fill = Color(c.lerp(Color.WHITE, 0.5), 0.16)
			var r := Rect2(x0 + n.side * COL + 1.0, maxf(top, TOP), COL - 2.0, minf(bottom, H) - maxf(top, TOP))
			if r.size.y <= 0.5: continue
			canvas.draw_rect(r, fill)
			if live: canvas.draw_rect(Rect2(r.position.x, r.end.y - minf(12.0, r.size.y * 0.12), r.size.x, minf(12.0, r.size.y * 0.12)), fill.darkened(0.3))
			if top >= TOP: canvas.draw_rect(Rect2(r.position.x, top, r.size.x, 3.0), Color(INK, 0.85))
		canvas.draw_rect(Rect2(x0, HIT, HALF, H - HIT), Color(0, 0, 0, 0.28))
		for s in 5:
			canvas.draw_line(Vector2(x0 + s * COL, TOP), Vector2(x0 + s * COL, H), Color(1, 1, 1, 0.3), 2.0)
		canvas.draw_rect(Rect2(x0, HIT - 2.0, HALF, 4.0), Color(SIDE_COLORS[k], 0.9))
	canvas.draw_rect(Rect2(0, 0, W, TOP), Color("04101fe6"))
	canvas.draw_rect(Rect2(HALF - 4.0, 0, 8.0, H), GOLD)
	var progress := clampf(t / maxf(1.0, song_length()), 0.0, 1.0)
	canvas.draw_rect(Rect2(0, TOP - 6.0, W * progress, 6.0), GOLD)
	if countdown > 0.0:
		canvas.draw_rect(Rect2(0, TOP, W, H - TOP), Color(0, 0, 0, 0.55))
		for k in 2:
			canvas.draw_string(font, Vector2(k * HALF, 300), NAMES[k], HORIZONTAL_ALIGNMENT_CENTER, HALF, 34, SIDE_COLORS[k])
			canvas.draw_string(font, Vector2(k * HALF, 350), "metà %s dello schermo" % ["sinistra", "destra"][k], HORIZONTAL_ALIGNMENT_CENTER, HALF, 22, Color.WHITE)
			canvas.draw_string(font, Vector2(k * HALF, 520), str(int(ceil(countdown))), HORIZONTAL_ALIGNMENT_CENTER, HALF, 140, Color.WHITE)
		canvas.draw_string(font, Vector2(0, 640), "Stesse tessere per tutti e due: chi fa più punti vince.", HORIZONTAL_ALIGNMENT_CENTER, W, 22, GOLD)
