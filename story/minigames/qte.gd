extends Control
# Slow-motion decision minigame (landscape). "read" moments show a frozen
# top-down pitch: the best option is computed from the positions (free lane,
# forward progress, shot bonus), not flagged by hand. "save" moments are a
# reaction test against Kaiser's feint. Deterministic: tests drive advance()/choose().
signal finished(ok: bool, stars: int, stats: Dictionary)
signal exit_requested

const Art = preload("res://story/art.gd")
const Sprites = preload("res://story/sprites.gd")
const PITCH := Rect2(300, 150, 644, 483)
const VIEW := Rect2(12, 2, 28, 21)
const CAP := 2.5
const BLOCKED := 0.8
const TOLERANCE := 0.25
const CYAN := Color("60ecff")
const GOLD := Color("ffd66b")
const RED := Color("ff6b6b")
const GREEN := Color("69ffb7")
const PALE := Color("afc8dc")
const ZONES := ["Alto sinistra", "Alto destra", "Basso sinistra", "Basso destra"]

var pack: Dictionary = {}
var moments: Array = []
var index := 0
var t := 0.0
var limit := 3.0
var assist := false
var phase := "idle"
var picked := -1
var values: Array = []
var stats := {}
var canvas: Control
var points := 0.0
var paused := false
var root: Control
var prompt_label: Label
var timer_label: Label
var feedback: Label
var arrow_label: Label
var end_panel: Control
var pause_panel: Control

func setup(data: Dictionary, assisted: bool = false) -> void:
	pack = data
	moments = data.get("moments", [])
	assist = assisted
	index = 0
	points = 0.0
	stats = {"correct": 0, "wrong": 0, "timeout": 0, "moments": moments.size(), "reaction": []}
	paused = false

func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := Art.art(self, Art.place(str(pack.get("place", "campo"))), 0, 0, 1280, 720)
	back.modulate = Color(0.3, 0.3, 0.32)
	canvas = Control.new()
	canvas.size = Vector2(1280, 720)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(paint)
	add_child(canvas)
	label(str(pack.get("title", "QTE")).to_upper(), 40, 16, 760, 44, 26, CYAN, self)
	label(str(pack.get("subtitle", "")), 40, 56, 1040, 34, 16, PALE, self)
	button("Pausa", 1100, 18, 140, toggle_pause, self).name = "Pause"
	begin()

func begin() -> void:
	if is_instance_valid(root): root.queue_free()
	root = Control.new()
	root.size = size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var m: Dictionary = moments[index]
	t = 0.0
	picked = -1
	phase = "choose"
	limit = float(m.get("time", pack.get("time", 3.0))) * (2.0 if assist else 1.0)
	prompt_label = label("%d/%d   %s" % [index + 1, moments.size(), str(m.get("prompt", ""))], 40, 100, 900, 40, 24, Color.WHITE, root)
	timer_label = label("", 1080, 540, 100, 40, 22, GOLD, root)
	feedback = label("", 300, 640, 720, 60, 20, Color.WHITE, root)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if m.get("type", "read") == "save": build_save(m)
	else: build_read(m)
	if canvas != null: canvas.queue_redraw()

# ---------- read moments: decisions on a frozen pitch ----------
func positions(m: Dictionary) -> Dictionary:
	var pos := {"grise": vec(m.grise)}
	for k in m.get("mates", {}): pos[k] = vec(m.mates[k])
	return pos

func vec(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func target(m: Dictionary, o: Dictionary) -> Vector2:
	return positions(m)[o.to] if o.to is String else vec(o.to)

func source(m: Dictionary, o: Dictionary) -> Vector2:
	var pos := positions(m)
	return pos.grise if o.kind == "cut" else pos[str(m.get("ball", "grise"))]

static func segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var d := b - a
	var u := 0.0 if d.length_squared() == 0.0 else clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
	return p.distance_to(a + d * u)

func clearance(m: Dictionary, o: Dictionary) -> float:
	var obstacles: Array = m.get("rivals", []).duplicate()
	if o.kind == "shot" and m.has("keeper"): obstacles.append(m.keeper)
	var best := 99.0
	for r in obstacles: best = minf(best, segment_distance(vec(r), source(m, o), target(m, o)))
	return best

func utility(m: Dictionary, o: Dictionary) -> float:
	var c := clearance(m, o)
	var u := minf(c, CAP) + 0.1 * (target(m, o).x - source(m, o).x)
	if o.kind == "shot": u += 0.6
	if c < BLOCKED: u -= 2.0
	return u

func evaluate(m: Dictionary) -> Array:
	var out: Array = []
	for o in m.options: out.append(utility(m, o))
	return out

func best_options(m: Dictionary) -> Array:
	var u := evaluate(m)
	var top: float = u.max()
	var out: Array = []
	for i in u.size():
		if u[i] >= top - TOLERANCE: out.append(i)
	return out

func to_screen(p: Vector2) -> Vector2:
	return PITCH.position + (p - VIEW.position) / VIEW.size * PITCH.size

func build_read(m: Dictionary) -> void:
	values = evaluate(m)
	var i := 0
	for o in m.options:
		var b := button("%d   %s" % [i + 1, str(o.label)], 966, 190 + i * 92, 290, choose.bind(i), root, true)
		b.name = "Option%d" % i
		b.size.y = 76
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		i += 1

func paint() -> void:
	if moments.is_empty() or index >= moments.size(): return
	var m: Dictionary = moments[index]
	var font := ThemeDB.fallback_font
	if m.get("type", "read") == "save":
		paint_save(m, font)
		return
	var grass := Color("1f4a37") if phase == "result" else Color("3a4146")
	canvas.draw_rect(PITCH, grass)
	canvas.draw_rect(PITCH, Color(1, 1, 1, 0.5), false, 3.0)
	canvas.draw_rect(Rect2(to_screen(Vector2(38.2, 10.5)), to_screen(Vector2(40, 14.5)) - to_screen(Vector2(38.2, 10.5))), Color(1, 1, 1, 0.25), false, 2.0)
	var goal_top := to_screen(Vector2(40, 9.3))
	var goal_bottom := to_screen(Vector2(40, 15.7))
	canvas.draw_line(goal_top, goal_bottom, Color.WHITE, 8.0)
	canvas.draw_rect(Rect2(to_screen(Vector2(34, 5)), to_screen(Vector2(40, 20)) - to_screen(Vector2(34, 5))), Color(1, 1, 1, 0.35), false, 2.0)
	var i := 0
	for o in m.options:
		var a := to_screen(source(m, o))
		var b := to_screen(target(m, o))
		var color := Color(1, 1, 1, 0.55)
		if phase == "result":
			color = GREEN if i in best_options(m) else (RED if clearance(m, o) < BLOCKED else GOLD)
		dashed(a, b, color, 4.0 if i == picked else 2.5)
		canvas.draw_circle(b, 15, Color("061325"))
		canvas.draw_arc(b, 15, 0, TAU, 32, color, 2.5)
		canvas.draw_string(font, b + Vector2(-6, 7), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		i += 1
	for r in m.get("rivals", []):
		canvas.draw_circle(to_screen(vec(r)), 2.0 / VIEW.size.x * PITCH.size.x, Color(1, 0.3, 0.3, 0.16))
		canvas.draw_circle(to_screen(vec(r)), 13, RED)
	if m.has("keeper"): canvas.draw_circle(to_screen(vec(m.keeper)), 14, Color("ff9b42"))
	var pos := positions(m)
	for k in pos:
		var c := CYAN if k == "grise" else Color("8fb8ff")
		canvas.draw_circle(to_screen(pos[k]), 15, c)
		var tag := "09" if k == "grise" else str(k).substr(0, 1).to_upper()
		canvas.draw_string(font, to_screen(pos[k]) + Vector2(-11, 7), tag, HORIZONTAL_ALIGNMENT_CENTER, 22, 16, Color("061325"))
	canvas.draw_circle(to_screen(pos[str(m.get("ball", "grise"))]) + Vector2(14, 12), 7, Color.WHITE)
	timer_ring()

func dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var length := a.distance_to(b)
	var step := 16.0
	var k := 0.0
	while k < length:
		canvas.draw_line(a.lerp(b, k / length), a.lerp(b, minf(k + step * 0.6, length) / length), color, width)
		k += step

func timer_ring() -> void:
	if phase != "choose": return
	var left := clampf(1.0 - t / limit, 0.0, 1.0)
	canvas.draw_arc(Vector2(1220, 560), 30, -PI * 0.5, -PI * 0.5 + TAU * left, 48, GOLD if left > 0.3 else RED, 7.0)

# ---------- save moments: Kaiser Impact ----------
func zone_rect(z: int) -> Rect2:
	var goal := Rect2(560, 170, 600, 330)
	return Rect2(goal.position + Vector2((z % 2) * goal.size.x * 0.5, int(z / 2) * goal.size.y * 0.5), goal.size * 0.5).grow(-6)

func build_save(_m: Dictionary) -> void:
	var kaiser := Sprites.texture("kaiser", "neutral")
	if kaiser != null: Art.art(root, kaiser, 120, 200, 360, 420).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow_label = label("", 560, 510, 600, 50, 30, GOLD, root)
	arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for z in 4:
		var r := zone_rect(z)
		var b := button(ZONES[z], r.position.x + 30, r.get_center().y - 28, r.size.x - 60, choose.bind(z), root)
		b.name = "Option%d" % z
		b.modulate.a = 0.75

func save_window() -> float:
	return float(moments[index].window) * (1.6 if assist else 1.0)

func shown_zone(m: Dictionary) -> int:
	if t >= float(m.real_at): return int(m.real)
	if t >= float(m.fake_at): return int(m.fake)
	return -1

func paint_save(m: Dictionary, _font: Font) -> void:
	canvas.draw_rect(Rect2(550, 160, 620, 350), Color("0d1a2b"))
	canvas.draw_rect(Rect2(550, 160, 620, 350), Color.WHITE, false, 8.0)
	var z := shown_zone(m)
	if z >= 0 and phase == "choose":
		var real := t >= float(m.real_at)
		canvas.draw_rect(zone_rect(z), Color(RED if real else GOLD, 0.35))
	if phase == "result":
		canvas.draw_rect(zone_rect(int(m.real)), Color(GREEN, 0.35))
	timer_ring()

# ---------- flow ----------
func _process(dt: float) -> void:
	if paused: return
	advance(dt)

func advance(dt: float) -> void:
	if phase != "choose" or paused: return
	t += dt
	var m: Dictionary = moments[index]
	if is_instance_valid(timer_label): timer_label.text = "%.1f s" % maxf(0.0, limit - t)
	if m.get("type", "read") == "save":
		var z := shown_zone(m)
		if is_instance_valid(arrow_label): arrow_label.text = "" if z < 0 else (("TIRO!  " if t >= float(m.real_at) else "?  ") + ZONES[z])
		if t > float(m.real_at) + save_window(): resolve(-1)
	elif t >= limit:
		resolve(-1)
	if canvas != null: canvas.queue_redraw()

func choose(i: int) -> void:
	if phase != "choose" or paused: return
	resolve(i)

func resolve(i: int) -> void:
	var m: Dictionary = moments[index]
	picked = i
	phase = "result"
	var ok := false
	var text := ""
	if m.get("type", "read") == "save":
		var real := int(m.real)
		if i < 0:
			text = "Troppo tardi. Kaiser segna."
		elif t < float(m.real_at):
			text = "Finta! Sei partito prima del tiro."
		elif i != real:
			text = "Angolo sbagliato."
		else:
			ok = true
			var speed := 1.0 - clampf((t - float(m.real_at)) / save_window(), 0.0, 1.0)
			points += 1.0 + 0.5 * speed
			stats.reaction.append(t - float(m.real_at))
			text = "Parata!  %.2f s" % (t - float(m.real_at))
	else:
		if i < 0:
			text = "Tempo scaduto. Il difensore chiude."
		else:
			ok = i in best_options(m)
			var c := clearance(m, m.options[i])
			if ok:
				points += 1.0 + 0.5 * clampf(1.0 - t / limit, 0.0, 1.0)
				stats.reaction.append(t)
				text = "Giusto. Linea libera di %.1f m." % c
			elif c < BLOCKED:
				text = "Linea chiusa da un avversario (%.1f m). Meglio: %s." % [c, m.options[best_options(m)[0]].label]
			else:
				text = "Possibile, ma c'era di meglio: %s." % m.options[best_options(m)[0]].label
	if i < 0: stats.timeout += 1
	elif ok: stats.correct += 1
	else: stats.wrong += 1
	if is_instance_valid(feedback):
		feedback.text = text
		feedback.add_theme_color_override("font_color", GREEN if ok else RED)
	if is_instance_valid(root):
		for child in root.get_children():
			if child is Button: child.disabled = true
		var next := button("Avanti" if index + 1 < moments.size() else "Risultato", 1040, 650, 200, next_moment, root, true)
		next.name = "Next"
	if canvas != null: canvas.queue_redraw()

func next_moment() -> void:
	if phase != "result": return
	index += 1
	if index >= moments.size():
		complete()
		return
	begin()

func star_count() -> int:
	if moments.is_empty(): return 0
	var ratio := points / (1.5 * moments.size())
	var count := 0
	for threshold in pack.get("stars", [0.45, 0.65, 0.85]):
		if ratio >= float(threshold): count += 1
	return count

func complete() -> void:
	phase = "done"
	var stars := star_count()
	var ok: bool = stars >= 1 and stats.correct * 2 >= moments.size()
	if not ok: stars = 0
	stats.stars = stars
	if is_inside_tree(): show_end(ok, stars)
	finished.emit(ok, stars, stats)

func show_end(ok: bool, stars: int) -> void:
	if is_instance_valid(root): root.queue_free()
	end_panel = ColorRect.new()
	end_panel.color = Color("061325f0")
	end_panel.position = Vector2(240, 180)
	end_panel.size = Vector2(800, 360)
	add_child(end_panel)
	label("Lettura perfetta" if stars == 3 else ("Prova superata" if ok else "Riprova"), 40, 30, 700, 60, 40, CYAN if ok else RED, end_panel)
	label("★".repeat(stars) + "☆".repeat(3 - stars), 40, 96, 700, 60, 48, GOLD, end_panel).name = "Stars"
	label("Giuste %d/%d    Sbagliate %d    Tempo scaduto %d" % [stats.correct, moments.size(), stats.wrong, stats.timeout], 40, 170, 720, 60, 20, Color.WHITE, end_panel)
	button("Riprova", 40, 270, 220, restart, end_panel, true).name = "Retry"
	button("Menu minigiochi", 280, 270, 300, func(): exit_requested.emit(), end_panel).name = "Exit"

func restart() -> void:
	if is_instance_valid(end_panel): end_panel.queue_free()
	if is_instance_valid(pause_panel): pause_panel.queue_free()
	setup(pack, assist)
	begin()

func toggle_pause() -> void:
	if phase == "done": return
	paused = not paused
	if paused:
		pause_panel = ColorRect.new()
		pause_panel.color = Color("061325f0")
		pause_panel.position = Vector2(240, 180)
		pause_panel.size = Vector2(800, 300)
		add_child(pause_panel)
		label("Pausa", 40, 30, 500, 60, 40, Color.WHITE, pause_panel)
		button("Riprendi", 40, 140, 220, toggle_pause, pause_panel, true)
		button("Ricomincia", 280, 140, 220, restart, pause_panel)
		button("Esci", 520, 140, 200, func(): exit_requested.emit(), pause_panel)
	elif is_instance_valid(pause_panel):
		pause_panel.queue_free()

func label(words: String, x: float, y: float, w: float, h: float, px: int, color: Color, parent: Control) -> Label:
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

func button(words: String, x: float, y: float, w: float, action: Callable, parent: Control, lit: bool = false) -> Button:
	var b := Button.new()
	b.text = words
	b.position = Vector2(x, y)
	b.size = Vector2(w, 56)
	Art.button(b, lit)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
