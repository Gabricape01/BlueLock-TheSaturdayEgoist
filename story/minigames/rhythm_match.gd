extends "res://story/minigames/rhythm.gd"
# Rhythm match (experimental, Minigiochi menu only). Same two-thumb engine as
# rhythm.gd, but the song is split into actions of 8-16 notes that alternate
# our attack and their attack. Attack: accuracy >= 85% = GOL. Defence: below
# 70% = goal conceded. The last two actions need 5% more. A near-perfect
# defence turns the next action into a counter-attack (80% is enough). An
# attack played in Flow with no mistakes always scores. A draw at the end goes
# to penalties: single notes, only PERFETTO scores; the rival kicker is a
# seeded random draw, so a run is reproducible. Win the match to pass; stars
# still come from accuracy, as in the rhythm game. No Pressione: misses in a
# row never end a match, only goals decide.
# Per-match options in matches.json (chapters 02 and 05 use them):
#   "pressing": defence actions get late (marked) notes and extra fakes;
#   "comeback": each goal of lead makes defence 5% harder;
#   "second_half": song speed from the 45th minute (1.08 = +8%);
#   "scroll": lane scroll factor (below 1 = notes travel faster).

const ATTACK_NEED := 0.85
const DEFEND_NEED := 0.70
const FINAL_BONUS := 0.05
const COUNTER_NEED := 0.80
const PERFECT_DEFENCE := 0.95
const MIN_ACTION := 8
const TARGET_ACTION := 12
const MAX_ACTION := 16
const PEN_KICKS := 5
const PEN_GAP := 2.2
const PEN_FIRST := 3.0
const PEN_REPLY := 1.0
const PEN_SUDDEN_CAP := 10  # after this many kicks the rival stops scoring
const PEN_GIVE_UP := 15     # still level after this many kicks = match lost
const RIVAL_PEN := [0.5, 0.6, 0.7, 0.8]
const FULL_TIME := 90
const COMEBACK_STEP := 0.05
const DEFEND_CAP := 0.9
const PRESS_LATE_EVERY := [5, 3, 3, 2]   # every Nth defence note is marked
const PRESS_FAKE_EVERY := [0, 5, 4, 3]   # one fake per N defence notes (0 = none)

var match_info: Dictionary = {}
var actions: Array = []
var action_index := 0
var goals: Array[int] = [0, 0]
var penalties := false
var pens: Array = []
var pen_score: Array[int] = [0, 0]
var pen_rng := RandomNumberGenerator.new()
var won := false
var second_half := false
var fakes_added := 0
var match_log: Array = []  # [result, minute] per judged action or kick
var scoreboard: Label
var action_tag: Label
var big: Label
var ball: Control
var strip: Control

func setup_match(info: Dictionary, data: Dictionary, latency_ms: float = 0.0, lvl: int = 1) -> void:
	match_info = info
	var copy := data.duplicate(true)
	copy.title = "Partita a ritmo"
	copy.duel_label = "Pressing"
	setup(copy, false, latency_ms, lvl)

func setup(data: Dictionary, assisted: bool = false, latency_ms: float = 0.0, lvl: int = -1) -> void:
	super(data, assisted, latency_ms, lvl)
	pressure_on = false  # in a match only goals decide: no Pressione knock-out
	second_half = false
	goals = [0, 0]
	penalties = false
	pens.clear()
	pen_score = [0, 0]
	won = false
	match_log.clear()
	build_actions()
	if bool(match_info.get("pressing", false)): apply_pressing()

func speed() -> float:
	return float(match_info.get("second_half", 1.0))

func scroll_at(time: float) -> float:
	return super(time) * float(match_info.get("scroll", 1.0))

# Pressing: in their attacks some notes appear late and fakes come in the gaps.
func apply_pressing() -> void:
	fakes_added = 0
	var late_every: int = PRESS_LATE_EVERY[level]
	var fake_every: int = PRESS_FAKE_EVERY[level]
	for a in actions:
		if a.role != "defend": continue
		var list: Array = a.notes
		var extra: Array = []
		for i in list.size():
			var n: Dictionary = list[i]
			if n.type == "tap" and i % late_every == late_every - 1: n.late = true
			if fake_every == 0 or i % fake_every != fake_every - 1 or i + 1 >= list.size(): continue
			var at: float = (float(n.t) + float(list[i + 1].t)) * 0.5
			if float(list[i + 1].t) - float(n.t) < spb * 0.9: continue
			var side: int = 1 - int(n.side)
			if lane_busy(side, at): continue
			var fake: Dictionary = n.duplicate()
			fake.merge({"t": at, "side": side, "type": "fake", "len": 0.0, "state": "wait", "grade": "", "late": false, "chain": -1, "jump": false, "added": true}, true)
			extra.append(fake)
		for fake in extra:
			list.append(fake)
			notes.append(fake)
			fakes_added += 1
		list.sort_custom(func(x, y): return x.t < y.t)
	notes.sort_custom(func(x, y): return x.t < y.t)
	stats.notes = notes.size()

func lane_busy(side: int, at: float) -> bool:
	for m in notes:
		if int(m.side) != side: continue
		if absf(float(m.t) - at) < 0.3 or (float(m.t) <= at and at <= float(m.t) + float(m.len) + 0.2): return true
	return false

# ---------------- actions ----------------
func build_actions() -> void:
	actions.clear()
	action_index = 0
	var group: Array = []
	var k := 0
	while k < notes.size():
		var at: float = notes[k].t
		while k < notes.size() and absf(notes[k].t - at) < 0.01:
			group.append(notes[k])
			k += 1
		if k >= notes.size(): break
		var gap: float = notes[k].t - action_end(group)
		# never cut while a held note is still running into the next one
		if gap > 0.0 and (group.size() >= MAX_ACTION - 1 or (group.size() >= MIN_ACTION and (group.size() >= TARGET_ACTION or gap >= spb * 1.5))):
			add_action(group)
			group = []
	if not group.is_empty():
		if group.size() < MIN_ACTION / 2 and not actions.is_empty():
			actions[-1].notes.append_array(group)
			actions[-1].end = action_end(actions[-1].notes)
		else:
			add_action(group)
	for i in actions.size():
		actions[i].role = "attack" if i % 2 == 0 else "defend"
		actions[i].final = i >= actions.size() - 2

func add_action(group: Array) -> void:
	actions.append({"notes": group.duplicate(), "start": float(group[0].t), "end": action_end(group), "role": "attack", "counter": false, "final": false, "flow": false, "result": "", "acc": 0.0})

func action_end(group: Array) -> float:
	var last := 0.0
	for n in group: last = maxf(last, float(n.t) + float(n.len))
	return last

func need(a: Dictionary) -> float:
	if a.role == "attack":
		return COUNTER_NEED if a.counter else ATTACK_NEED + (FINAL_BONUS if a.final else 0.0)
	var lead := maxi(0, goals[0] - goals[1]) if bool(match_info.get("comeback", false)) else 0
	return minf(DEFEND_CAP, DEFEND_NEED + (FINAL_BONUS if a.final else 0.0) + COMEBACK_STEP * lead)

static func resolved(n: Dictionary) -> bool:
	return not str(n.state) in ["wait", "holding"]

static func note_value(n: Dictionary) -> float:
	match n.state:
		"hit": return 1.0 if n.grade == "perfetto" else 0.65
		"dodged": return 1.0
		"holding": return 1.0 if n.grade == "perfetto" else 0.65
	return 0.0

# Accuracy of an action; live=true averages only the notes already played.
func action_accuracy(a: Dictionary, live: bool = false) -> float:
	var total := 0.0
	var count := 0
	for n in a.notes:
		if live and n.state == "wait": continue
		total += note_value(n)
		count += 1
	if count == 0: return 1.0 if live else 0.0
	return total / count

func action_misses(a: Dictionary) -> int:
	var count := 0
	for n in a.notes:
		if n.state in ["miss", "fake_hit", "foul_hit", "broken"]: count += 1
	return count

func match_end() -> float:
	return actions[-1].end if not actions.is_empty() else song_length()

func minute(now: float) -> int:
	return clampi(int(ceil(clampf(now / maxf(match_end(), 0.1), 0.0, 1.0) * FULL_TIME)), 1, FULL_TIME)

func current_action() -> Dictionary:
	return actions[action_index] if action_index < actions.size() else {}

# ---------------- clock ----------------
func advance(dt: float) -> void:
	if done or paused: return
	if second_half and not penalties and meta_left <= 0.0: dt *= speed()
	super(dt)
	if done: return
	var now := t - latency
	if not second_half and not penalties and speed() > 1.0 and now >= match_end() * 0.5:
		second_half = true
		if player != null: player.pitch_scale = speed()
		shout("SECONDO TEMPO", GOLD, "Il ritmo accelera: +%d%%" % roundi((speed() - 1.0) * 100.0))
	if penalties:
		update_penalties(now)
	else:
		judge_ready(now)
	refresh_hud(now)

func judge_ready(now: float) -> void:
	while action_index < actions.size():
		var a: Dictionary = actions[action_index]
		if flow_time > 0.0 and now >= a.start - 0.2: a.flow = true
		for n in a.notes:
			if not resolved(n): return
		judge(a, now)
		action_index += 1

func judge(a: Dictionary, now: float) -> void:
	a.acc = action_accuracy(a)
	var clean := action_misses(a) == 0
	if a.role == "attack":
		if a.acc >= need(a) or (a.flow and clean):
			a.result = "goal"
			goals[0] += 1
			var title := "GOL!"
			if a.counter: title = "GOL IN CONTROPIEDE!"
			elif a.flow and clean and a.acc < need(a): title = "GOL IN FLOW!"
			celebrate(true, title)
		else:
			a.result = "wide"
			shout("AZIONE SFUMATA", PALE, "Serviva il %d%%, hai fatto %d%%" % [roundi(need(a) * 100.0), roundi(a.acc * 100.0)])
	else:
		if a.acc < need(a) and not (a.flow and clean):
			a.result = "conceded"
			goals[1] += 1
			celebrate(false, "GOL SUBITO")
		else:
			a.result = "saved"
			if a.acc >= PERFECT_DEFENCE and action_index + 1 < actions.size():
				var next: Dictionary = actions[action_index + 1]
				next.role = "attack"
				next.counter = true
				shout("CONTROPIEDE!", GOLD, "Difesa perfetta: attacca subito, basta l'%d%%" % roundi(COUNTER_NEED * 100.0))
			else:
				shout("INTERCETTATA!", GREEN, "")
	match_log.append([a.result, minute(now)])

func complete() -> void:
	if done: return
	if knocked:
		finish()
		return
	if penalties: return  # the shoot-out ends through finish()
	for n in notes:
		if n.state == "wait": n.state = "dodged" if n.type in ["fake", "foul"] else "miss"
		elif n.state == "holding": n.state = "hit"
	judge_ready(t - latency)
	if goals[0] == goals[1]:
		start_penalties()
	else:
		finish()

func finish() -> void:
	if done: return
	done = true
	running = false
	for n in notes:
		if n.state == "wait": n.state = "dodged" if n.type in ["fake", "foul"] else "miss"
		elif n.state == "holding": n.state = "hit"
	if player != null: player.stop()
	won = not knocked and (goals[0] > goals[1] or (penalties and pen_score[0] > pen_score[1]))
	stats.accuracy = accuracy()
	stats.score = points
	stats.goals_for = goals[0]
	stats.goals_against = goals[1]
	stats.penalties = [pen_score[0], pen_score[1]] if penalties else []
	stats.counters = actions.filter(func(a): return a.counter).size()
	stats.won = won
	var stars := star_count() if won else 0
	for l in [grade_label, combo_label, plus_label, banner, banner_sub]:
		if is_instance_valid(l): l.text = ""
	if is_instance_valid(banner_bg): banner_bg.modulate.a = 0.0
	if is_instance_valid(big): big.visible = false
	refresh_hud(t - latency)
	show_end(stars)
	finished.emit(won, stars, stats)

# Stars only measure the song itself: penalty notes are left out.
func accuracy() -> float:
	var total := 0.0
	var count := 0
	for n in notes:
		if n.get("pen", false): continue
		count += 1
		match n.state:
			"hit": total += 1.0 if n.grade == "perfetto" else 0.65
			"dodged": total += 1.0
	return total / count if count > 0 else 0.0

# ---------------- penalties ----------------
func start_penalties() -> void:
	penalties = true
	if player != null: player.pitch_scale = 1.0
	pen_rng.seed = hash(str(chart.get("id", "match"))) + level * 977
	pens.clear()
	pen_score = [0, 0]
	add_kick(t - latency + PEN_FIRST)
	shout("RIGORI", GOLD, "%d–%d a fine partita. Solo il PERFETTO segna." % [goals[0], goals[1]])

func add_kick(at: float) -> void:
	# start from a real note so every key the engine reads is present
	var note: Dictionary = notes[0].duplicate() if not notes.is_empty() else {}
	note.merge({"t": at, "side": pen_rng.randi_range(0, 1), "type": "tap", "len": 0.0, "state": "wait", "grade": "", "late": false, "chain": -1, "jump": false, "pen": true}, true)
	notes.append(note)
	pens.append({"note": note, "ours": null, "theirs": null, "reply_at": 0.0})

func update_penalties(now: float) -> void:
	if pens.is_empty(): return
	var kick: Dictionary = pens[-1]
	if kick.ours == null:
		if not resolved(kick.note): return
		kick.ours = kick.note.state == "hit" and kick.note.grade == "perfetto"
		if kick.ours:
			pen_score[0] += 1
			celebrate(true, "GOL!")
		else:
			shout("PARATO", RED, "Serviva un PERFETTO")
		match_log.append(["pen_goal" if kick.ours else "pen_miss", pens.size()])
		kick.reply_at = now + PEN_REPLY
		# the rival's kick cannot change a shoot-out already decided
		var left := PEN_KICKS - pens.size()
		if left >= 0 and pen_score[0] > pen_score[1] + left + 1:
			finish()
	elif kick.theirs == null and now >= kick.reply_at:
		var chance: float = RIVAL_PEN[level] if pens.size() <= PEN_SUDDEN_CAP else 0.0
		kick.theirs = pen_rng.randf() < chance
		if kick.theirs:
			pen_score[1] += 1
			celebrate(false, "SEGNA %s" % rival_name())
		else:
			shout("PARATA!", GREEN, "%s sbaglia" % rival_name())
		match_log.append(["pen_conceded" if kick.theirs else "pen_saved", pens.size()])
		if shootout_over(): finish()
		else: add_kick(now + PEN_GAP)

func shootout_over() -> bool:
	var n := pens.size()
	if n < PEN_KICKS:
		var left := PEN_KICKS - n
		return pen_score[0] + left < pen_score[1] or pen_score[1] + left < pen_score[0]
	return pen_score[0] != pen_score[1] or n >= PEN_GIVE_UP

func rival_name() -> String:
	return str(match_info.get("away", chart.get("rival", "rivale"))).to_upper()

func end_meta() -> void:
	super()
	if second_half and not penalties and player != null: player.pitch_scale = speed()

# No Pressione pips in a match.
func pressure_limit() -> int:
	return 0

# ---------------- presentation ----------------
func build() -> void:
	super()
	var tag := find_child("PressureTag", false, false)
	if tag != null: tag.visible = false
	var title_text := str(chart.get("title", "Ritmo")).to_upper()
	for child in get_children():
		if child is Label and child.text == title_text: child.size.x = 400
	var plate := rect(Vector2(440, 6), Vector2(400, 42), Color("0b1f36"))
	plate.name = "Scoreboard"
	scoreboard = label("", 440, 6, 400, 42, 26, Color.WHITE)
	scoreboard.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scoreboard.name = "Score"
	outline(scoreboard, 6)
	strip = Control.new()
	strip.size = Vector2(1280, 720)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.draw.connect(paint_strip)
	add_child(strip)
	# the duel caption under the bar becomes the live action line
	action_tag = duel_caption
	action_tag.position = Vector2(340, 166)
	action_tag.size = Vector2(600, 28)
	action_tag.add_theme_font_size_override("font_size", 18)
	outline(action_tag, 5)
	ball = Control.new()
	ball.size = Vector2(28, 28)
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ball.draw.connect(paint_ball)
	ball.visible = false
	add_child(ball)
	big = label("", 0, 330, 1280, 120, 96, GOLD)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.name = "BigGoal"
	outline(big, 16)
	big.modulate.a = 0.0
	refresh_hud(t - latency)

func refresh_hud(now: float) -> void:
	if not is_instance_valid(scoreboard): return
	if penalties:
		scoreboard.text = "RIGORI %d–%d   ·   GRISE %d–%d %s" % [pen_score[0], pen_score[1], goals[0], goals[1], rival_name()]
		scoreboard.add_theme_font_size_override("font_size", 20)
	else:
		scoreboard.text = "%d'   GRISE  %d – %d  %s" % [minute(maxf(now, 0.0)), goals[0], goals[1], rival_name()]
		scoreboard.add_theme_font_size_override("font_size", 26)
	var a := current_action()
	if penalties:
		action_tag.text = "RIGORE %d · solo il PERFETTO segna" % pens.size()
		action_tag.add_theme_color_override("font_color", GOLD)
	elif not a.is_empty() and not done:
		var live := action_accuracy(a, true)
		var words := ("CONTROPIEDE" if a.counter else "ATTACCO") if a.role == "attack" else "DIFESA"
		var goal := "segna con" if a.role == "attack" else "subisci sotto"
		action_tag.text = "%s %d/%d · %d%%  (%s %d%%)%s" % [words, action_index + 1, actions.size(), roundi(live * 100.0), goal, roundi(need(a) * 100.0), "  · FLOW: niente errori = GOL" if a.role == "attack" and flow_time > 0.0 else ""]
		action_tag.add_theme_color_override("font_color", GOLD if a.counter else (CYAN if a.role == "attack" else RED))
	else:
		action_tag.text = ""
	if is_instance_valid(strip): strip.queue_redraw()

func paint_strip() -> void:
	if actions.is_empty(): return
	var x0 := 36.0
	var w := 760.0
	var total := match_end()
	var now := t - latency
	for i in actions.size():
		var a: Dictionary = actions[i]
		var left: float = x0 + w * clampf(a.start / total, 0.0, 1.0)
		var right: float = x0 + w * clampf(a.end / total, 0.0, 1.0)
		var r := Rect2(left + 1.0, 82.0, maxf(2.0, right - left - 2.0), 10.0)
		var c: Color = GOLD if a.counter else (CYAN if a.role == "attack" else RED)
		match a.result:
			"goal": c = GOLD
			"conceded": c = RED
			"saved": c = GREEN
			"wide": c = Color("4c6178")
			_: c = Color(c, 0.45)
		strip.draw_rect(r, c)
		if i == action_index and not penalties: strip.draw_rect(r.grow(2.0), Color.WHITE, false, 2.0)
	var head := x0 + w * clampf(now / total, 0.0, 1.0)
	strip.draw_line(Vector2(head, 78), Vector2(head, 96), Color.WHITE, 2.0)

func paint_ball() -> void:
	var c := Vector2(14, 14)
	ball.draw_circle(c, 13, INK)
	ball.draw_circle(c, 11, Color.WHITE)
	for k in 5:
		var p := c + Vector2.from_angle(TAU * k / 5.0 - PI / 2.0) * 6.0
		ball.draw_circle(p, 2.6, INK)
	ball.draw_circle(c, 3.2, INK)

func shout(text: String, color: Color, sub: String) -> void:
	show_grade(text, color)
	if sub != "": show_plus(sub)

func celebrate(ours: bool, text: String) -> void:
	var color: Color = GOLD if ours else RED
	show_grade("", color)
	if not is_inside_tree() or not is_instance_valid(big): return
	for item in [banner, banner_sub, banner_bg]:
		if is_instance_valid(item): item.modulate.a = 0.0
	big.text = text
	big.add_theme_font_size_override("font_size", 96 if text.length() <= 10 else 60)
	big.add_theme_color_override("font_color", color)
	big.pivot_offset = Vector2(640, 60)
	big.scale = Vector2(0.4, 0.4)
	big.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(big, "scale", Vector2(1.15, 1.15), 0.18).set_trans(Tween.TRANS_BACK)
	tw.tween_property(big, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.9)
	tw.tween_property(big, "modulate:a", 0.0, 0.3)
	# the ball flies from the shooter into the far top corner
	var from := Vector2(520, 560) if ours else Vector2(760, 560)
	var to := Vector2(820, 250) if ours else Vector2(440, 250)
	ball.position = from
	ball.visible = true
	ball.scale = Vector2(1.6, 1.6)
	var fly := create_tween()
	fly.tween_property(ball, "position", to, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fly.parallel().tween_property(ball, "scale", Vector2(0.8, 0.8), 0.35)
	fly.parallel().tween_property(ball, "rotation", TAU * 1.5, 0.35)
	fly.tween_interval(0.5)
	fly.tween_callback(func(): ball.visible = false)
	pose(grise, "determined" if ours else "surprised")
	pose(rival, "surprised" if ours else "determined")

func show_end(stars: int) -> void:
	if not is_inside_tree(): return
	end_panel = panel(Vector2(800, 420))
	var head := ""
	if won: head = "VITTORIA" + (" AI RIGORI" if penalties else "")
	else: head = "SCONFITTA" + (" AI RIGORI" if penalties else "")
	var title := label(head, 40, 22, 720, 56, 40, CYAN if won else RED, end_panel)
	title.name = "Result"
	Art.headline(title)
	var line := "GRISE  %d – %d  %s" % [goals[0], goals[1], rival_name()]
	if penalties: line += "     rigori %d–%d" % [pen_score[0], pen_score[1]]
	label(line, 40, 80, 720, 44, 30, Color.WHITE, end_panel).name = "FinalScore"
	label("★".repeat(stars) + "☆".repeat(3 - stars), 40, 128, 400, 56, 48, GOLD, end_panel).name = "Stars"
	var total := label(format_points(points), 420, 128, 340, 56, 40, Color.WHITE, end_panel)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var attacks := actions.filter(func(a): return a.role == "attack").size()
	label("Precisione %d%%     Attacchi %d     Contropiedi %d     Flow ×%d" % [roundi(stats.accuracy * 100.0), attacks, stats.counters, stats.flows], 40, 196, 720, 32, 19, Color.WHITE, end_panel)
	label("Le stelle contano la precisione. Per passare devi vincere la partita." if not won else "Perfetti %d     Buoni %d     Mancati %d     Livello %s" % [stats.perfect, stats.good, stats.miss, LEVEL_NAMES[level]], 40, 232, 720, 32, 17, PALE, end_panel)
	button("Rigioca", 40, 320, 220, restart, end_panel, true).name = "Retry"
	button("Partite", 280, 320, 300, func(): exit_requested.emit(), end_panel).name = "Exit"

func restart() -> void:
	super()
	if is_instance_valid(big):
		big.modulate.a = 0.0
		big.visible = true
	if is_instance_valid(ball): ball.visible = false
	refresh_hud(t - latency)
