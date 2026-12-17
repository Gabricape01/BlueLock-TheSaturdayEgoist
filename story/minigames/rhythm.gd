extends Control
# Two-thumb rhythm minigame (landscape). Left half of the screen = left foot,
# right half = right foot. Judgement depends only on chart time and input time,
# so headless tests can drive it with advance()/press()/release().
signal finished(ok: bool, stars: int, stats: Dictionary)
signal exit_requested

const Art = preload("res://story/art.gd")
const Sprites = preload("res://story/sprites.gd")
const PERFECT := 0.05
const GOOD := 0.11
const LATE := 0.16
const HOLD_GRACE := 0.12
const LANE_X: Array[float] = [230.0, 1050.0]
const HIT_Y := 600.0
const SPAWN_Y := 104.0
const RADIUS := 46.0
const CYAN := Color("60ecff")
const GOLD := Color("ffd66b")
const RED := Color("ff6b6b")
const GREEN := Color("69ffb7")
const PALE := Color("afc8dc")
const RATE := 22050

var chart: Dictionary = {}
var notes: Array = []
var spb := 0.5
var scroll := 1.6
var t := -2.0
var lead_in := 2.0
var latency := 0.0
var assist := false
var running := false
var paused := false
var done := false
var held: Array[bool] = [false, false]
var touches := {}
var stats := {}
var canvas: Control
var flash: Array[float] = [0.0, 0.0]
var phrase := 4
var streak := 0
var player: AudioStreamPlayer
var use_audio := false
var hud: Label
var combo_label: Label
var grade_label: Label
var phrase_label: Label
var progress: ColorRect
var grise: TextureRect
var rival: TextureRect
var pause_panel: Control
var end_panel: Control

func setup(data: Dictionary, assisted: bool = false, latency_ms: float = 0.0) -> void:
	chart = data
	assist = assisted
	latency = latency_ms / 1000.0
	spb = 60.0 / float(chart.get("bpm", 100))
	scroll = float(chart.get("scroll", 1.6)) * (1.25 if assist else 1.0)
	phrase = int(chart.get("phrase", 4))
	notes.clear()
	held = [false, false]
	touches.clear()
	for raw in chart.get("notes", []):
		var n: Dictionary = {
			"t": beat_time(float(raw.get("b", 0.0))),
			"side": 0 if str(raw.get("side", "L")) == "L" else 1,
			"type": str(raw.get("type", "tap")),
			"len": float(raw.get("len", 0.0)) * spb,
			"state": "wait",
			"grade": "",
		}
		notes.append(n)
	notes.sort_custom(func(a, b): return a.t < b.t)
	stats = {"perfect": 0, "good": 0, "miss": 0, "fake_hit": 0, "dodged": 0, "combo": 0, "max_combo": 0, "phrases": 0, "notes": notes.size()}
	t = -lead_in
	streak = 0
	done = false
	running = true
	paused = false

func beat_time(b: float) -> float:
	return float(chart.get("offset", 0.0)) + b * spb

func window() -> float:
	return GOOD * (1.5 if assist else 1.0)

func song_length() -> float:
	var last := 0.0
	for n in notes: last = maxf(last, n.t + n.len)
	return last + 1.5

func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	build()
	use_audio = DisplayServer.get_name() != "headless" and chart.get("music", true)
	if use_audio:
		player = AudioStreamPlayer.new()
		player.stream = build_track()
		add_child(player)
		player.play()

# A short original percussion loop generated at runtime, locked to the chart BPM.
func build_track() -> AudioStreamWAV:
	var total := int((lead_in + song_length()) * RATE)
	var data := PackedByteArray()
	data.resize(total * 2)
	var kick := PackedFloat32Array()
	for i in int(0.16 * RATE):
		var s := float(i) / RATE
		var freq := 50.0 + 90.0 * exp(-s * 28.0)
		kick.append(sin(TAU * freq * s) * exp(-s * 18.0) * 0.8)
	var hat := PackedFloat32Array()
	var noise := 12345
	for i in int(0.035 * RATE):
		noise = (noise * 1103515245 + 12345) & 0x7fffffff
		hat.append((float(noise) / 0x7fffffff * 2.0 - 1.0) * exp(-float(i) / RATE * 90.0) * 0.22)
	var beats := int(ceil(song_length() / spb)) + 4
	for k in beats:
		var at := lead_in + beat_time(float(k))
		var amp := 1.0 if k % 4 == 0 else 0.7
		write(data, int(at * RATE), kick, amp)
		write(data, int((at + spb * 0.5) * RATE), hat, 1.0)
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

func build() -> void:
	var back := Art.art(self, Art.place(str(chart.get("place", "campo"))), 0, 0, 1280, 720)
	back.modulate = Color(0.32, 0.38, 0.48)
	var shade := ColorRect.new()
	shade.color = Color("031226a0")
	shade.size = Vector2(1280, 720)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	for side in 2:
		var lane := ColorRect.new()
		lane.color = Color("0b2036c8")
		lane.position = Vector2(LANE_X[side] - 78, 90)
		lane.size = Vector2(156, 630)
		lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lane)
	var stage := Control.new()
	stage.position = Vector2(370, 150)
	stage.size = Vector2(540, 400)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	grise = actor(stage, "grise", "focused", 0.36)
	var rival_name := str(chart.get("rival", ""))
	if rival_name != "": rival = actor(stage, rival_name, str(chart.get("rival_pose", "focused")), 0.7)
	canvas = Control.new()
	canvas.size = Vector2(1280, 720)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(paint)
	add_child(canvas)
	hud = label(str(chart.get("title", "Ritmo")).to_upper(), 40, 16, 760, 44, 26, CYAN)
	label(str(chart.get("subtitle", "")), 40, 56, 1040, 28, 16, PALE)
	combo_label = label("", 370, 560, 540, 40, 26, Color.WHITE)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_label = label("", 370, 110, 540, 50, 34, CYAN)
	grade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phrase_label = label("", 370, 610, 540, 34, 19, GOLD)
	phrase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for side in 2:
		var name_label := label(["SINISTRO", "DESTRO"][side], LANE_X[side] - 78, 660, 156, 34, 18, PALE)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := ColorRect.new()
	bar.color = Color("1d3550")
	bar.position = Vector2(40, 88)
	bar.size = Vector2(1200, 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	progress = ColorRect.new()
	progress.color = CYAN
	progress.position = bar.position
	progress.size = Vector2(0, 4)
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(progress)
	var pause_button := button("Pausa", 1100, 18, 140, toggle_pause)
	pause_button.name = "Pause"

func actor(stage: Control, who: String, pose: String, x: float) -> TextureRect:
	var tex := Sprites.texture(who, pose)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size = Vector2(300, 400)
	rect.position = Vector2(stage.size.x * x - 150, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_meta("who", who)
	rect.set_meta("home", rect.position)
	stage.add_child(rect)
	return rect

func pose(rect: TextureRect, name: String) -> void:
	if rect == null: return
	var tex := Sprites.texture(str(rect.get_meta("who")), name)
	if tex != null: rect.texture = tex

func label(words: String, x: float, y: float, w: float, h: float, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = words
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func button(words: String, x: float, y: float, w: float, action: Callable, parent: Control = self, lit: bool = false) -> Button:
	var b := Button.new()
	b.text = words
	b.position = Vector2(x, y)
	b.size = Vector2(w, 56)
	Art.button(b, lit)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _process(dt: float) -> void:
	if not running or paused or done: return
	advance(dt)

func advance(dt: float) -> void:
	if done or paused: return
	t += dt
	if use_audio and player != null and player.playing:
		var heard := player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - lead_in
		if absf(heard - t) > 0.03: t = heard
	var now := t - latency
	for side in 2: flash[side] = maxf(0.0, flash[side] - dt * 4.0)
	for n in notes:
		if n.state == "wait" and now > n.t + LATE * (1.5 if assist else 1.0):
			if n.type == "fake":
				n.state = "dodged"
				success("EVITATA", GREEN)
			else:
				n.state = "miss"
				fail("MANCATO")
		elif n.state == "holding" and now >= n.t + n.len:
			n.state = "hit"
			success(n.grade.to_upper(), CYAN)
	if is_instance_valid(progress):
		progress.size.x = 1200.0 * clampf((t + lead_in) / (song_length() + lead_in), 0.0, 1.0)
	if canvas != null: canvas.queue_redraw()
	if t >= song_length(): complete()

func press(side: int) -> void:
	if done or paused or not running: return
	held[side] = true
	flash[side] = 1.0
	var now := t - latency
	var best: Dictionary = {}
	for n in notes:
		if n.side != side or n.state != "wait": continue
		if absf(n.t - now) <= window():
			best = n
			break
	if best.is_empty(): return
	var off := absf(best.t - now)
	if best.type == "fake":
		best.state = "fake_hit"
		stats.fake_hit += 1
		fail("LETTO!")
		return
	best.grade = "perfetto" if off <= PERFECT * (1.5 if assist else 1.0) else "buono"
	stats.perfect += 1 if best.grade == "perfetto" else 0
	stats.good += 1 if best.grade == "buono" else 0
	feint(side)
	if best.type == "hold":
		best.state = "holding"
		show_grade("TIENI", GOLD)
	else:
		best.state = "hit"
		success(best.grade.to_upper(), CYAN if best.grade == "perfetto" else Color.WHITE)

func release(side: int) -> void:
	held[side] = false
	if done or not running: return
	var now := t - latency
	for n in notes:
		if n.side == side and n.state == "holding":
			if now >= n.t + n.len - HOLD_GRACE:
				n.state = "hit"
				success(n.grade.to_upper(), CYAN)
			else:
				n.state = "miss"
				if n.grade == "perfetto": stats.perfect -= 1
				else: stats.good -= 1
				fail("RILASCIATO")

func success(text: String, color: Color) -> void:
	stats.combo += 1
	stats.max_combo = maxi(stats.max_combo, stats.combo)
	streak += 1
	if streak >= phrase:
		streak = 0
		stats.phrases += 1
		if is_instance_valid(phrase_label): phrase_label.text = "%s  ×%d" % [str(chart.get("phrase_label", "Combinazione")), stats.phrases]
		pose(rival, "surprised")
	show_grade(text, color)
	pose(grise, "determined" if stats.combo >= 8 else "focused")

func fail(text: String) -> void:
	stats.combo = 0
	streak = 0
	if text != "LETTO!": stats.miss += 1
	show_grade(text, RED)
	pose(grise, "surprised")
	pose(rival, str(chart.get("rival_pose", "focused")))

func show_grade(text: String, color: Color) -> void:
	if not is_instance_valid(grade_label): return
	grade_label.text = text
	grade_label.add_theme_color_override("font_color", color)
	combo_label.text = ("COMBO  %d" % stats.combo) if stats.combo >= 2 else ""

func feint(side: int) -> void:
	if grise == null or not is_inside_tree(): return
	var home: Vector2 = grise.get_meta("home")
	var tw := grise.create_tween()
	tw.tween_property(grise, "position", home + Vector2(-38.0 if side == 0 else 38.0, 0), 0.06)
	tw.tween_property(grise, "position", home, 0.12)

func accuracy() -> float:
	if notes.is_empty(): return 0.0
	var total := 0.0
	for n in notes:
		match n.state:
			"hit": total += 1.0 if n.grade == "perfetto" else 0.65
			"dodged": total += 1.0
	return total / notes.size()

func star_count() -> int:
	var acc := accuracy()
	var count := 0
	for threshold in chart.get("stars", [0.6, 0.8, 0.92]):
		if acc >= float(threshold): count += 1
	return count

func complete() -> void:
	if done: return
	done = true
	running = false
	for n in notes:
		if n.state == "wait": n.state = "dodged" if n.type == "fake" else "miss"
		elif n.state == "holding": n.state = "hit"
	if player != null: player.stop()
	stats.accuracy = accuracy()
	if is_instance_valid(grade_label): grade_label.text = ""
	if is_instance_valid(combo_label): combo_label.text = ""
	var stars := star_count()
	show_end(stars)
	finished.emit(stars >= 1, stars, stats)

func show_end(stars: int) -> void:
	if not is_inside_tree(): return
	end_panel = panel()
	var ok := stars >= 1
	var title := Label.new()
	end_panel.add_child(title)
	title.text = str(chart.get("win_text", "Prova superata")) if ok else str(chart.get("lose_text", "Riprova"))
	title.position = Vector2(40, 30)
	title.size = Vector2(700, 60)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", CYAN if ok else RED)
	var star_label := Label.new()
	end_panel.add_child(star_label)
	star_label.name = "Stars"
	star_label.text = "★".repeat(stars) + "☆".repeat(3 - stars)
	star_label.position = Vector2(40, 96)
	star_label.size = Vector2(700, 60)
	star_label.add_theme_font_size_override("font_size", 48)
	star_label.add_theme_color_override("font_color", GOLD)
	var info := Label.new()
	end_panel.add_child(info)
	info.text = "Precisione %d%%    Perfetti %d    Buoni %d    Mancati %d    Finte prese %d    Combo max %d" % [roundi(stats.accuracy * 100.0), stats.perfect, stats.good, stats.miss, stats.fake_hit, stats.max_combo]
	info.position = Vector2(40, 170)
	info.size = Vector2(720, 70)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 20)
	button("Riprova", 40, 270, 220, restart, end_panel, true).name = "Retry"
	button("Menu minigiochi", 280, 270, 300, func(): exit_requested.emit(), end_panel).name = "Exit"

func panel() -> Control:
	var p := ColorRect.new()
	p.color = Color("061325f0")
	p.position = Vector2(240, 180)
	p.size = Vector2(800, 360)
	add_child(p)
	return p

func restart() -> void:
	if is_instance_valid(end_panel): end_panel.queue_free()
	if is_instance_valid(pause_panel): pause_panel.queue_free()
	setup(chart, assist, latency * 1000.0)
	pose(grise, "focused")
	if is_instance_valid(phrase_label): phrase_label.text = ""
	if is_instance_valid(grade_label): grade_label.text = ""
	if is_instance_valid(combo_label): combo_label.text = ""
	if player != null:
		player.stream_paused = false
		player.play()

func toggle_pause() -> void:
	if done: return
	paused = not paused
	if player != null: player.stream_paused = paused
	if paused:
		pause_panel = panel()
		var title := Label.new()
		pause_panel.add_child(title)
		title.text = "Pausa"
		title.position = Vector2(40, 30)
		title.size = Vector2(500, 60)
		title.add_theme_font_size_override("font_size", 40)
		button("Riprendi", 40, 140, 220, toggle_pause, pause_panel, true)
		button("Ricomincia", 280, 140, 220, restart, pause_panel)
		button("Esci", 520, 140, 200, func(): exit_requested.emit(), pause_panel)
	elif is_instance_valid(pause_panel):
		pause_panel.queue_free()

func side_of(x: float) -> int:
	return 0 if x < 640.0 else 1

func _input(raw: InputEvent) -> void:
	if not is_visible_in_tree() or done or paused: return
	if not (raw is InputEventScreenTouch or raw is InputEventMouseButton): return
	var event := make_input_local(raw)
	if event is InputEventScreenTouch:
		var local: Vector2 = event.position
		if event.pressed:
			if local.y < 90.0: return
			touches[event.index] = side_of(local.x)
			press(touches[event.index])
		elif touches.has(event.index):
			release(touches[event.index])
			touches.erase(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			if event.position.y < 90.0: return
			touches[-1] = side_of(event.position.x)
			press(touches[-1])
		elif touches.has(-1):
			release(touches[-1])
			touches.erase(-1)
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo: return
	var side := -1
	if event.keycode in [KEY_A, KEY_LEFT]: side = 0
	elif event.keycode in [KEY_D, KEY_RIGHT]: side = 1
	elif event.keycode in [KEY_ESCAPE, KEY_P] and event.pressed: toggle_pause()
	if side < 0: return
	if event.pressed: press(side)
	else: release(side)

func note_y(time: float) -> float:
	return HIT_Y - (time - (t - latency)) / scroll * (HIT_Y - SPAWN_Y)

func paint() -> void:
	var font := ThemeDB.fallback_font
	for side in 2:
		var x: float = LANE_X[side]
		var ring := CYAN.lerp(Color.WHITE, flash[side])
		canvas.draw_circle(Vector2(x, HIT_Y), RADIUS + 10.0 + flash[side] * 8.0, Color(ring, 0.18 + flash[side] * 0.3))
		canvas.draw_arc(Vector2(x, HIT_Y), RADIUS + 6.0, 0, TAU, 48, ring, 4.0)
		canvas.draw_string(font, Vector2(x - 14, HIT_Y + 12), "◀" if side == 0 else "▶", HORIZONTAL_ALIGNMENT_CENTER, 30, 30, Color(ring, 0.8))
	for n in notes:
		if n.state in ["hit", "miss", "dodged", "fake_hit"]: continue
		var y := note_y(n.t)
		if y < SPAWN_Y - 60.0: continue
		var x: float = LANE_X[n.side]
		var color := GOLD if n.type == "fake" else CYAN
		if n.type == "hold":
			var tail := note_y(n.t + n.len)
			var top := maxf(tail, SPAWN_Y - 60.0)
			var bottom := HIT_Y if n.state == "holding" else y
			if bottom > top: canvas.draw_rect(Rect2(x - 20, top, 40, bottom - top), Color(CYAN, 0.45))
			if n.state == "holding": continue
		if y > HIT_Y + 90.0: continue
		canvas.draw_circle(Vector2(x, y), RADIUS, color.darkened(0.15))
		canvas.draw_arc(Vector2(x, y), RADIUS, 0, TAU, 40, Color.WHITE, 3.0)
		var glyph := "F" if n.type == "fake" else ("◀" if n.side == 0 else "▶")
		canvas.draw_string(font, Vector2(x - 15, y + 11), glyph, HORIZONTAL_ALIGNMENT_CENTER, 30, 30, Color("061325"))
