extends Control
## Ego Striker HUD: objectives with stars, swipe power, first-time prompt,
## pre-level card, result and retry panels. Presentation only.
const EgoTheme = preload("res://interface/ego_theme.gd")
const GOLD := Color("ffd24a")
const DIM := Color("4c6178")
const RED := Color("ff6b6b")

signal play_pressed
signal retry_pressed
signal rewind_pressed
signal next_pressed
signal map_pressed
signal pause_pressed

var objectives_box: PanelContainer
var level_label: Label
var objective_rows: Array[Label] = []
var hint: Label
var power_box: Control
var power := -1.0
var power_tier := ""
var prompt: Label
var prompt_left := 0.0
var banner: Label
var banner_tween: Tween
var rewind_button: Button
var pause_button: Button
var card: PanelContainer
var card_title: Label
var card_context: Label
var card_intro: Label
var card_goals: Label
var card_button: Button
var result: PanelContainer
var result_title: Label
var result_stars: Label
var result_detail: Label
var result_next: Button
var result_retry: Button
var result_rewind: Button
# Screen-space feedback while drawing.
var danger: Array[Vector2] = []
var landing := Vector2(-1, -1)
var landing_ok := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = EgoTheme.make_theme()
	objectives_box = panel(Vector2(16, 12), Vector2(430, 0))
	var col := VBoxContainer.new()
	objectives_box.add_child(col)
	level_label = label(col, "", 17, EgoTheme.CYAN)
	for i in 3: objective_rows.append(label(col, "", 18, Color.WHITE))
	var top := HBoxContainer.new()
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top.offset_left = -300; top.offset_top = 12; top.offset_right = -16; top.offset_bottom = 76
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 10)
	rewind_button = button(top, "↶ 2", func(): rewind_pressed.emit())
	rewind_button.name = "HeroRewind"
	pause_button = button(top, "Ⅱ", func(): pause_pressed.emit())
	pause_button.name = "HeroPause"
	hint = label(self, "", 17, EgoTheme.MUTED)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -48; hint.offset_bottom = -14
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	prompt = label(self, "DI PRIMA!", 44, GOLD)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	prompt.offset_left = -300; prompt.offset_right = 300; prompt.offset_top = 96; prompt.offset_bottom = 156
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_outline_color", Color("05101c"))
	prompt.add_theme_constant_override("outline_size", 10)
	prompt.hide()
	banner = label(self, "", 96, GOLD)
	banner.name = "HeroBanner"
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.offset_left = -420; banner.offset_right = 420; banner.offset_top = -150; banner.offset_bottom = -40
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.pivot_offset = Vector2(420, 55)
	banner.add_theme_color_override("font_outline_color", Color("05101c"))
	banner.add_theme_constant_override("outline_size", 16)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.hide()
	build_card()
	build_result()

func panel(pos: Vector2, min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", EgoTheme.style(Color(0.02, 0.07, 0.12, 0.86), Color(0.3, 0.8, 1.0, 0.6), 2, 14))
	p.position = pos
	p.custom_minimum_size = min_size
	add_child(p)
	return p

func label(parent: Node, words: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(parent: Node, words: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(88, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func centered(p: PanelContainer, w: float, h: float) -> void:
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -w / 2; p.offset_right = w / 2; p.offset_top = -h / 2; p.offset_bottom = h / 2

func build_card() -> void:
	card = panel(Vector2.ZERO, Vector2(640, 400))
	card.name = "HeroCard"
	centered(card, 640, 400)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	card_context = label(col, "", 18, EgoTheme.CYAN)
	card_title = label(col, "", 38, Color.WHITE)
	card_intro = label(col, "", 19, EgoTheme.MUTED)
	card_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_intro.custom_minimum_size.x = 600
	card_goals = label(col, "", 20, Color.WHITE)
	card_button = button(col, "GIOCA", func(): play_pressed.emit())
	card_button.name = "HeroPlay"
	EgoTheme.accent(card_button)
	card.hide()

func build_result() -> void:
	result = panel(Vector2.ZERO, Vector2(620, 380))
	result.name = "HeroResult"
	centered(result, 620, 380)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	result.add_child(col)
	result_title = label(col, "", 40, Color.WHITE)
	result_stars = label(col, "", 64, GOLD)
	result_detail = label(col, "", 19, EgoTheme.MUTED)
	result_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_detail.custom_minimum_size.x = 580
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	result_rewind = button(row, "↶ Riavvolgi", func(): rewind_pressed.emit())
	result_rewind.name = "HeroResultRewind"
	result_retry = button(row, "Riprova", func(): retry_pressed.emit())
	result_retry.name = "HeroRetry"
	result_next = button(row, "Avanti →", func(): next_pressed.emit())
	result_next.name = "HeroNext"
	EgoTheme.accent(result_next)
	var map := button(row, "Mappa", func(): map_pressed.emit())
	map.name = "HeroMap"
	result.hide()

static func star_line(flags: Array) -> String:
	var s := ""
	for ok in flags: s += "★" if ok else "☆"
	return s

func show_objectives(title: String, rows: Array, flags: Array) -> void:
	level_label.text = title
	for i in objective_rows.size():
		var r := objective_rows[i]
		r.visible = i < rows.size()
		if r.visible:
			var ok: bool = i < flags.size() and flags[i]
			r.text = ("★  " if ok else "☆  ") + str(rows[i])
			r.add_theme_color_override("font_color", GOLD if ok else Color.WHITE)

func show_card(context: String, title: String, intro: String, rows: Array, button_text: String) -> void:
	result.hide()
	card_context.text = context
	card_title.text = title
	card_intro.text = intro
	var goals := ""
	for r in rows: goals += "☆  " + str(r) + "\n"
	card_goals.text = goals.strip_edges()
	card_button.text = button_text
	card.show()

func show_result(won: bool, title: String, flags: Array, detail: String, rewinds: int, has_next: bool) -> void:
	card.hide()
	result_title.text = title
	result_title.add_theme_color_override("font_color", Color("72f5ba") if won else Color("ff9f91"))
	result_stars.visible = won
	result_stars.text = star_line(flags)
	result_detail.text = detail
	result_next.visible = won and has_next
	result_rewind.visible = not won
	result_rewind.disabled = rewinds <= 0
	result_rewind.text = "↶ Riavvolgi (%d)" % rewinds
	result.show()

func hide_panels() -> void:
	card.hide()
	result.hide()

func blocking() -> bool:
	return card.visible or result.visible

func set_rewinds(n: int, usable: bool) -> void:
	rewind_button.text = "↶ %d" % n
	rewind_button.disabled = n <= 0 or not usable

func set_feedback(new_power: float, tier: String, new_danger: Array[Vector2], new_landing: Vector2, ok: bool) -> void:
	power = new_power
	power_tier = tier
	danger = new_danger
	landing = new_landing
	landing_ok = ok
	queue_redraw()

## Big punchy banner (GOL!, PARATA!, SCIVOLATA!): pops in, holds, fades.
func flash(text: String, color: Color = GOLD) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", color)
	banner.show()
	banner.modulate.a = 1.0
	banner.scale = Vector2(1.6, 1.6)
	if banner_tween != null: banner_tween.kill()
	banner_tween = create_tween()
	banner_tween.tween_property(banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	banner_tween.tween_interval(0.7)
	banner_tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	banner_tween.tween_callback(banner.hide)

func clear_feedback() -> void:
	set_feedback(-1.0, "", [] as Array[Vector2], Vector2(-1, -1), false)

func show_prompt(left: float, text: String = "DI PRIMA!") -> void:
	prompt_left = left
	prompt.text = text
	prompt.visible = left > 0.0
	queue_redraw()

func _draw() -> void:
	for d in danger:
		draw_arc(d, 46, 0, TAU, 40, Color(RED, 0.9), 4.0, true)
	if landing.x >= 0.0:
		var c := Color("8ff4ff") if landing_ok else Color(1, 1, 1, 0.7)
		draw_arc(landing, 34, 0, TAU, 40, c, 4.0, true)
		draw_arc(landing, 20, 0, TAU, 32, Color(c, 0.5), 3.0, true)
	if power >= 0.0:
		var vp := get_viewport_rect().size
		var bar := Rect2(vp.x - 70, vp.y * 0.28, 30, vp.y * 0.42)
		draw_rect(bar, Color(0.02, 0.07, 0.12, 0.85))
		var h := bar.size.y * clampf(power, 0.0, 1.0)
		var col := RED if power_tier.begins_with("FUORI") else (EgoTheme.CYAN if power < 0.7 else GOLD)
		draw_rect(Rect2(bar.position.x + 4, bar.end.y - h, bar.size.x - 8, h), col)
		draw_rect(bar, Color(0.3, 0.8, 1.0, 0.7), false, 2.0)
		var font := get_theme_default_font()
		draw_string(font, Vector2(bar.position.x - 150, bar.position.y - 12), power_tier, HORIZONTAL_ALIGNMENT_RIGHT, 220, 20, col)
	if prompt.visible:
		var center := prompt.get_global_rect().get_center() + Vector2(-190, 0)
		draw_arc(center, 22, -PI / 2, -PI / 2 + TAU * clampf(prompt_left, 0.0, 1.0), 40, GOLD, 6.0, true)
