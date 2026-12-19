extends SceneTree
# Headless checks for the experimental rhythm match (story/minigames/rhythm_match.gd).
const MATCH = preload("res://story/minigames/rhythm_match.gd")
const CHARTS = ["ch02_terzo_uomo", "ch05_tunnel", "ch06_kaiser", "ch07_settimo"]
var errors := 0

func check(ok: bool, desc: String) -> void:
	print(("PASS " if ok else "FAIL ") + desc)
	if not ok: errors += 1

func _initialize() -> void:
	call_deferred("run")

func chart(id: String) -> Dictionary:
	return load("res://story/minigames/charts/%s.json" % id).data

func make(data: Dictionary, lvl: int = 1, extra: Dictionary = {}):
	var m = MATCH.new()
	var info := {"id": "test", "title": "Partita test", "away": "Rin"}
	info.merge(extra, true)
	m.setup_match(info, data, 0.0, lvl)
	m.pressure_on = false
	return m

# Steps the song clock to a chart time; in the faster second half one real
# second moves the chart by speed() seconds.
func step_to(m, time: float) -> void:
	if time <= m.t: return
	var k: float = m.speed() if m.second_half and not m.penalties else 1.0
	m.advance((time - m.t) / k)

# Plays the given notes: offset 0 = perfect, larger = "buono". Slides move
# into their second column when the trail turns.
func play(m, list: Array, offset: float = 0.0) -> void:
	var events: Array = []
	for n in list:
		if n.type == "foul": continue
		events.append([n.t + offset, 0, n.side, -1])
		if n.type == "slide":
			events.append([n.ts + offset, 3, n.side, n.to])
			events.append([n.t + offset + n.len, 1, n.to, -1])
		else:
			events.append([n.t + offset + (n.len if n.type in m.LONG else 0.03), 1, n.side, -1])
	events.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] == 1 and b[1] != 1))
	for e in events:
		if m.done: return
		step_to(m, e[0])
		m.play_event(e)

func count_role(m, role: String) -> int:
	return m.actions.filter(func(a): return a.role == role).size()

func structure_tests() -> void:
	for id in CHARTS:
		for lvl in 4:
			var m = make(chart(id), lvl)
			var covered := 0
			var sizes_ok := true
			var ordered := true
			for i in m.actions.size():
				var a: Dictionary = m.actions[i]
				covered += a.notes.size()
				if a.notes.size() < MATCH.MIN_ACTION / 2 or a.notes.size() > MATCH.MAX_ACTION + 8: sizes_ok = false  # a held note may carry fast rows past the cut
				if i > 0 and a.start < m.actions[i - 1].end - 0.001: ordered = false
			check(covered == m.notes.size() and sizes_ok and ordered and m.actions.size() >= 6, "%s L%d: %d actions cover all %d notes in order (sizes %s ordered %s)" % [id, lvl, m.actions.size(), m.notes.size(), str(m.actions.map(func(a): return a.notes.size())), ordered])
			check(m.actions[0].role == "attack" and m.actions[1].role == "defend" and m.actions[-1].final and m.need(m.actions[-1]) > m.need(m.actions[-3]) + 0.01, "%s L%d: alternates attack/defence, finale harder" % [id, lvl])
			m.free()

func full_match_tests() -> void:
	var data := chart("ch02_terzo_uomo")
	var m = make(data)
	var result := []
	m.finished.connect(func(ok, stars, stats): result.append([ok, stars, stats]))
	play(m, m.notes)
	step_to(m, m.song_length() + 0.2)
	check(m.done and result.size() == 1, "perfect match ends once")
	check(m.goals[1] == 0 and m.goals[0] == count_role(m, "attack"), "perfect play: every attack scores, nothing conceded (%d-%d)" % [m.goals[0], m.goals[1]])
	check(m.actions.any(func(a): return a.counter), "perfect defence gives a counter-attack")
	check(result[0][0] == true and result[0][1] == 3 and result[0][2].won, "won match passes with 3 stars")
	m.free()

	m = make(data)
	result = []
	m.finished.connect(func(ok, stars, stats): result.append([ok, stars, stats]))
	step_to(m, m.song_length() + 0.2)
	check(m.done and m.goals[0] == 0 and m.goals[1] == count_role(m, "defend"), "no input: concede every defence (%d-%d)" % [m.goals[0], m.goals[1]])
	check(result.size() == 1 and result[0][0] == false and result[0][1] == 0, "lost match does not pass")
	m.free()

	# a "buono" attack fails the 85% threshold unless Flow is active
	for flow in [false, true]:
		m = make(data)
		var a: Dictionary = m.actions[0]
		if flow:
			step_to(m, a.start - 0.5)
			m.flow_time = 30.0
		play(m, a.notes, 0.08)
		step_to(m, a.end + 0.5)
		var acc: float = m.action_accuracy(a)
		if flow: check(a.result == "goal" and m.goals[0] == 1 and acc < MATCH.ATTACK_NEED, "Flow + no mistakes = guaranteed goal (%d%%)" % roundi(acc * 100))
		else: check(a.result == "wide" and m.goals[0] == 0, "clean but imprecise attack does not score (%d%%)" % roundi(acc * 100))
		m.free()

	# every match has its own arrangement, different from the story track and from the other matches
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://story/minigames/matches.json")).matches
	var tracks := {}
	var own := true
	for info in list:
		var mm = MATCH.new()
		mm.setup_match(info, chart(str(info.chart)), 0.0, 1)
		var path := str(mm.chart.music)
		own = own and path != str(chart(str(info.chart)).music) and ResourceLoader.exists(path)
		tracks[path] = true
		mm.free()
	check(own and tracks.size() == list.size(), "each match plays its own music, not the story track (%d tracks)" % tracks.size())

	# no Pressione in a match: missing everything never knocks out early
	m = make(data)
	m.pressure_on = true
	m.setup_match({"id": "test", "title": "Partita test", "away": "Rin"}, data, 0.0, 1)
	var halfway: float = m.song_length() * 0.5
	step_to(m, halfway)
	check(not m.done and not m.knocked and not m.pressure_on and m.pressure_limit() == 0, "no Pressione knock-out in a match")
	m.free()

const HARD := {"pressing": true, "comeback": true, "second_half": 1.08}

func hard_tests() -> void:
	var data := chart("ch05_tunnel")
	var plain = make(data)
	var m = make(data, 1, HARD)
	var late_attack := 0
	var late_defence := 0
	for i in m.actions.size():
		for k in m.actions[i].notes.size():
			if m.actions[i].notes[k].late != plain.actions[i].notes[k].late:
				if m.actions[i].role == "defend": late_defence += 1
				else: late_attack += 1
	check(m.late_added > 0 and late_defence == m.late_added and late_attack == 0 and m.notes.size() == plain.notes.size(), "pressing: %d extra marked notes, only in defence, no notes added" % m.late_added)
	var covered := 0
	for a in m.actions: covered += a.notes.size()
	check(covered == m.notes.size(), "pressing notes belong to their action")
	check(is_equal_approx(m.scroll_at(1.0), plain.scroll_at(1.0)), "no extra lane speed: difficulty from patterns")
	check(m.notes.filter(func(n): return n.type == "fake").is_empty(), "no fakes in a match")
	var d: Dictionary = m.actions[1]
	var base: float = m.need(d)
	m.goals[0] = 2
	check(absf(m.need(d) - base - 0.10) < 0.001, "comeback: 2 goals ahead = defence +10%")
	m.goals[0] = 0
	check(absf(plain.need(d) - base) < 0.001 and not plain.match_info.get("comeback", false), "matches without options keep the old rules")
	# second half: from the 45th minute the clock runs 8% faster
	step_to(m, m.match_end() * 0.5 + 0.05)
	check(m.second_half, "second half starts at 45'")
	var before: float = m.t
	m.advance(1.0)
	check(absf(m.t - before - 1.08) < 0.001, "second half runs 8%% faster (%.3f)" % (m.t - before))
	check(not plain.second_half, "no speed-up without the option")
	m.free()
	plain.free()
	# a perfect run still wins with all the options on
	m = make(data, 1, HARD)
	var result := []
	m.finished.connect(func(ok, stars, stats): result.append(ok))
	play(m, m.notes)
	step_to(m, m.song_length() + 0.2)
	check(m.done and m.won and m.goals[1] == 0 and result == [true], "hard match: perfect play wins %d-%d" % [m.goals[0], m.goals[1]])
	m.free()

func menu_options_tests() -> void:
	var all: Array = load("res://story/minigames/matches.json").data.matches
	var hard := all.filter(func(x): return x.get("pressing", false)).map(func(x): return x.id)
	check(hard == ["match_ch02", "match_ch05"], "pressing, comeback and second half only on chapters 02 and 05 %s" % str(hard))

# A short two-action chart: score the attack, skip the defence -> 1-1 -> penalties.
func draw_chart() -> Dictionary:
	var list: Array = []
	for k in 24: list.append({"b": 2.0 + k, "side": "L" if k % 2 == 0 else "R", "type": "tap"})
	return {"id": "draw_test", "title": "Draw", "rival": "rin", "bpm": 100, "music": null, "lead_in": 1.0, "notes": list, "phases": [{"b": 0, "name": "Test", "scroll": 1.6}]}

func to_penalties(m) -> void:
	play(m, m.actions[0].notes)
	step_to(m, m.song_length() + 0.1)

func penalty_tests() -> void:
	var m = make(draw_chart())
	check(m.actions.size() == 2, "draw chart splits into 2 actions")
	to_penalties(m)
	check(m.goals[0] == 1 and m.goals[1] == 1 and m.penalties and not m.done, "1-1 at full time goes to penalties")
	var guard := 0
	while not m.done and guard < 2000:
		guard += 1
		var kick: Dictionary = m.pens[-1]
		if kick.ours == null:
			step_to(m, kick.note.t)
			m.press(m.thumb_for(kick.note.side, kick.note.t))
			m.release(m.thumb_for(kick.note.side, kick.note.t))
		m.advance(0.1)
	check(m.done and m.won and m.pen_score[0] > m.pen_score[1], "perfect penalties win the shoot-out (%d-%d) %s" % [m.pen_score[0], m.pen_score[1], str(m.match_log)])
	check(m.accuracy() < 0.6, "penalty notes do not count for stars")
	m.free()

	m = make(draw_chart())
	to_penalties(m)
	var kicks := 0
	guard = 0
	while not m.done and guard < 2000:
		guard += 1
		var kick: Dictionary = m.pens[-1]
		if kick.ours == null:
			step_to(m, kick.note.t + 0.08)  # "buono" is not enough
			m.press(m.thumb_for(kick.note.side, kick.note.t))
			m.release(m.thumb_for(kick.note.side, kick.note.t))
		m.advance(0.1)
	check(m.done and not m.won and m.pen_score[0] == 0, "only PERFETTO scores a penalty; buono loses (%d-%d)" % [m.pen_score[0], m.pen_score[1]])
	m.free()

	# same seed, same shoot-out
	var outcomes := []
	for run in 2:
		m = make(draw_chart())
		to_penalties(m)
		guard = 0
		while not m.done and guard < 2000:
			guard += 1
			m.advance(0.1)
		outcomes.append(str(m.match_log))
		m.free()
	check(outcomes[0] == outcomes[1], "shoot-out is reproducible")

func menu_tests() -> void:
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://match_%d_" % Time.get_ticks_usec()
	root.add_child(a)
	a.slow = true
	a.minigames()
	check(a.layer.find_child("RhythmMatch", true, false) != null, "Minigiochi menu has the rhythm match entry")
	a.match_menu()
	check(a.page == "match_menu" and a.layer.find_child("Match3", true, false) != null and a.layer.find_child("MatchLevel", true, false) != null, "match menu lists 4 matches and the level")
	for i in 4:
		a.start_match(i)
		check(a.page == "minigame" and is_instance_valid(a.minigame) and a.minigame.is_inside_tree() and a.minigame.find_child("Score", true, false) != null, "match %d opens with the scoreboard" % i)
	var m = a.minigame
	m.pressure_on = false
	play(m, m.notes)
	step_to(m, m.song_length() + 0.2)
	check(m.done and m.won and is_instance_valid(m.end_panel) and a.minigame_best("match_ch07") == 3, "won match shows result and saves stars")
	m.exit_requested.emit()
	await process_frame
	check(a.page == "match_menu" and a.layer.find_child("Match3", true, false).text.contains("★★★"), "exit returns to the match menu")
	check(a.read_slot("auto").is_empty(), "campaign save untouched")
	a.queue_free()

func run() -> void:
	structure_tests()
	full_match_tests()
	hard_tests()
	menu_options_tests()
	penalty_tests()
	await menu_tests()
	print("rhythm match errors: %d" % errors)
	if errors == 0: print("PASS rhythm match: actions, goals, counters, Flow, penalties, menu")
	quit(1 if errors else 0)
