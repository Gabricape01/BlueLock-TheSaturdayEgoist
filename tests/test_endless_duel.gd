extends SceneTree
# Headless checks for the V9.17 Rhythm extras: endless mode and two-player duel.
const ENDLESS = preload("res://story/minigames/rhythm_endless.gd")
const DUEL = preload("res://story/minigames/rhythm_duel.gd")
const RHYTHM = preload("res://story/minigames/rhythm.gd")
const EXTRA_IDS := ["x1_contropiede", "x2_tiki_taka", "x3_raffica", "x4_ego_assoluto"]
var errors := 0

func check(ok: bool, desc: String) -> void:
	print(("PASS " if ok else "FAIL ") + desc)
	if not ok: errors += 1

func _initialize() -> void:
	call_deferred("run")

func chart(id: String) -> Dictionary:
	return load("res://story/minigames/charts/%s.json" % id).data

func make(run_seed: int = 7, path: String = ""):
	var r = ENDLESS.new()
	r.board_path = path
	r.setup_endless(0.0, run_seed)
	return r

func step_to(r, time: float) -> void:
	if time > r.t: r.advance(time - r.t)

# Perfect thumbs until `until` seconds: every row pressed on its beat.
func play_perfect(r, until: float) -> void:
	while not r.done and r.t < until:
		var next: Dictionary = {}
		for n in r.notes:
			if n.state == "wait" and (next.is_empty() or n.t < next.t): next = n
		if next.is_empty():
			step_to(r, r.t + 0.5)
			continue
		step_to(r, next.t)
		var lanes: Array = []
		for n in r.notes:
			if n.state == "wait" and absf(n.t - next.t) < 0.001: lanes.append(n.side)
		for lane in lanes: r.press(lane)
		step_to(r, r.t + 0.02)
		for lane in lanes: r.release(lane)

# All the rows generated up to `until` seconds (without playing them).
func rows_until(r, until: float) -> Dictionary:
	r.generate_until(until)
	var rows := {}
	for n in r.notes:
		var key := snappedf(n.beat, 0.001)
		if not rows.has(key): rows[key] = []
		rows[key].append(n)
	return rows

func endless_tests() -> void:
	var r = make(11)
	var rows := rows_until(r, 900.0)
	var kinds_ok := true
	var two_max := true
	var grid_ok := true
	for key in rows:
		var group: Array = rows[key]
		if group.size() > 2 or (group.size() == 2 and group[0].side == group[1].side): two_max = false
		for n in group:
			if not n.type in ["tap", "double"] or n.len != 0.0: kinds_ok = false
			if (n.type == "double") != (group.size() == 2): kinds_ok = false
			if absf(n.beat * 2.0 - roundf(n.beat * 2.0)) > 0.001: grid_ok = false
	check(kinds_ok, "endless: only tap and double tiles, no holds or slides")
	check(two_max, "endless: never more than two tiles in a row (two thumbs)")
	check(grid_ok, "endless: every row sits on the half-beat grid of the looping music")
	# density grows with the stages
	var per_stage := {}
	var doubles := {}
	for key in rows:
		var st: int = r.stage_at_beat(float(key))
		per_stage[st] = int(per_stage.get(st, 0)) + 1
		if rows[key].size() == 2: doubles[st] = int(doubles.get(st, 0)) + 1
	check(int(per_stage.get(1, 0)) < int(per_stage.get(3, 0)) and int(per_stage.get(3, 0)) <= int(per_stage.get(6, 0)), "endless: rows get denser stage after stage (%d / %d / %d)" % [per_stage.get(1, 0), per_stage.get(3, 0), per_stage.get(6, 0)])
	check(int(doubles.get(1, 0)) == 0 and int(doubles.get(2, 0)) == 0 and int(doubles.get(8, 0)) > int(doubles.get(3, 0)), "endless: doubles start at stage 3 and grow (%d -> %d)" % [doubles.get(3, 0), doubles.get(8, 0)])
	var max_rate := 0.0
	for st in per_stage:
		var tiles_in := 0
		for key in rows:
			if r.stage_at_beat(float(key)) == st: tiles_in += rows[key].size()
		max_rate = maxf(max_rate, tiles_in / (ENDLESS.STAGE_BEATS * r.spb))
	check(max_rate <= 7.5, "endless: still humanly playable, at most %.1f tiles/s" % max_rate)
	# speed: always faster, never past the readable limit
	var faster := true
	var prev := 99.0
	for k in 200:
		var s: float = r.scroll_at(k * 6.0)
		if s >= prev or s < RHYTHM.MIN_SCROLL: faster = false
		prev = s
	check(faster, "endless: the board gets faster all the time and never under MIN_SCROLL")
	check(r.speed_factor(0.0) == 1.0 and r.speed_factor(300.0) > 1.6 and r.speed_factor(1200.0) < 2.2, "endless: speed x1 at the start, x%.2f at 5 min, x%.2f at 20 min" % [r.speed_factor(300.0), r.speed_factor(1200.0)])
	var integral := 0.0
	var dt := 0.01
	for k in 40000:
		integral += dt / r.scroll_at(k * dt + dt * 0.5)
	check(absf(integral - r.lane_pos(400.0)) < 0.01, "endless: board position is the integral of the speed (tiles stay attached)")
	r.free()
	# same seed, same tiles; another seed, another run
	var a = make(5)
	var b = make(5)
	var c = make(6)
	a.generate_until(120.0)
	b.generate_until(120.0)
	c.generate_until(120.0)
	var same: bool = a.notes.size() == b.notes.size()
	for k in mini(a.notes.size(), b.notes.size()):
		if a.notes[k].side != b.notes[k].side or a.notes[k].t != b.notes[k].t: same = false
	var differ := false
	for k in mini(a.notes.size(), c.notes.size()):
		if a.notes[k].side != c.notes[k].side: differ = true
	check(same and differ, "endless: runs are seeded (deterministic for tests, random in the game)")
	a.free(); b.free(); c.free()
	# a perfect player lasts forever: 12 minutes without a mistake
	var p = make(3)
	var got := [false]
	p.finished.connect(func(_ok, _stars, _st): got[0] = true)
	play_perfect(p, 720.0)
	check(not p.done and not p.knocked and p.stats.miss == 0, "endless: perfect play goes on for 12 minutes, the tiles never end")
	check(p.tiles > 2500 and p.tiles == p.stats.perfect + p.stats.good, "endless: score counts every tile hit (%d)" % p.tiles)
	check(p.notes.size() < 200, "endless: judged tiles are dropped, the list stays small (%d)" % p.notes.size())
	check(p.stage_at(p.t) >= 20, "endless: stage %d after 12 minutes" % p.stage_at(p.t))
	# first mistake: a missed tile ends the run at once
	var next: Dictionary = {}
	for n in p.notes:
		if n.state == "wait" and (next.is_empty() or n.t < next.t): next = n
	step_to(p, next.t + 0.5)
	check(p.done and p.knocked and got[0] and p.stats.reason == "MANCATO" and p.stats.miss == 1, "endless: the first missed tile ends the run")
	p.free()
	# first mistake: a touch on an empty column
	var q = make(4)
	play_perfect(q, 40.0)
	var free_lane := -1
	for lane in 4:
		var busy := false
		for n in q.notes:
			if n.side == lane and n.state == "wait" and absf(n.t - q.t) < 0.6: busy = true
		if not busy: free_lane = lane
	if free_lane >= 0:
		q.press(free_lane)
		check(q.done and q.stats.reason == "A VUOTO", "endless: a touch on an empty column ends the run")
	else:
		check(false, "endless: found an empty column to test")
	q.free()
	# early taps that are still in the window are fine: one wrong tap ends it
	var early = make(9)
	early.generate_until(10.0)
	var first: Dictionary = early.notes[0]
	step_to(early, first.t - 0.05)
	early.press(first.side)
	check(not early.done and first.state == "hit", "endless: a slightly early tap (timing unchanged) still counts")
	early.free()
	var loop_stream = load("res://story/minigames/music/xinf_infinito.ogg")
	check(loop_stream != null and absf(loop_stream.get_length() - ENDLESS.LOOP_BEATS * 60.0 / ENDLESS.ENDLESS_BPM) < 0.05, "endless: music is one loop of exactly 128 beats")

func board_tests() -> void:
	var path := "user://endless_%d.cfg" % Time.get_ticks_usec()
	var scores := [30, 80, 10, 55, 120, 5, 70, 90, 40, 60, 100, 20]
	var last = null
	for k in scores.size():
		var r = make(k, path)
		play_perfect(r, 6.0)
		r.tiles = scores[k]
		r.player_name = "P%d" % k
		r.complete()
		if k == 4: r.rename_run("Gabri")
		if last != null: last.free()
		last = r
	last.free()
	var runs: Array = ENDLESS.load_runs(path)
	var sorted := true
	for k in range(1, runs.size()):
		if int(runs[k].tiles) > int(runs[k - 1].tiles): sorted = false
	check(runs.size() == ENDLESS.RUNS_KEPT and sorted and int(runs[0].tiles) == 120, "records: the 10 best runs are kept, best first")
	check(str(runs[0].name) == "Gabri" and ENDLESS.best_tiles(path) == 120, "records: the name typed after the run goes on the leaderboard")
	check(ENDLESS.last_name(path) == "P11", "records: the last name is remembered for the next run")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func perfect_duel(d, who: Array) -> void:
	for e in d.players[0].perfect_events():
		if e[0] > d.t: d.advance(e[0] - d.t)
		for k in who:
			if int(e[1]) == 0: d.press(k, e[2])
			elif int(e[1]) == 1: d.release(k, e[2])
	d.advance(d.song_length() + 0.5 - d.t)

func duel_tests() -> void:
	for id in EXTRA_IDS:
		var rows := {}
		var ok := true
		var r = RHYTHM.new()
		r.setup(chart(id), false, 0.0, 1)
		for n in r.notes:
			if not n.type in ["tap", "double", "shot"]: ok = false
			var key := snappedf(n.t, 0.001)
			rows[key] = int(rows.get(key, 0)) + 1
		for v in rows.values():
			if v > 2: ok = false
		r.free()
		check(ok, "duel: %s is tap/double only (final shot = double), two thumbs per player" % id)
	check(DUEL.slot_of(Vector2(10, 1270)) == [0, 0] and DUEL.slot_of(Vector2(710, 1000)) == [0, 3], "duel: bottom half is player 1, four columns left to right")
	check(DUEL.slot_of(Vector2(710, 10)) == [1, 0] and DUEL.slot_of(Vector2(10, 300)) == [1, 3], "duel: top half is player 2, board turned 180° (columns mirrored)")
	check(DUEL.slot_of(Vector2(360, 640)).is_empty() and DUEL.slot_of(Vector2(360, 600)).is_empty(), "duel: the score strips around the middle line are not columns")
	var d = DUEL.new()
	d.setup(chart("x1_contropiede"), 0.0)
	var won := [-2]
	d.finished.connect(func(w, _st): won[0] = w)
	perfect_duel(d, [0])
	check(d.done and d.winner == 0 and won[0] == 0 and d.players[0].points > 0 and d.players[1].points == 0, "duel: more points at the end wins (player 1)")
	check(d.players[1].stats.miss > 0 and not d.players[1].knocked, "duel: nobody is knocked out, the song plays to the end")
	d.restart()
	check(not d.done and d.players[0].points == 0 and d.players[0].notes[0].state == "wait", "duel: rematch starts the same track again")
	perfect_duel(d, [0, 1])
	check(d.winner == -1 and d.players[0].points == d.players[1].points, "duel: same score is a draw")
	d.restart()
	d.advance(d.players[0].notes[0].t - d.t)
	d.press(1, d.players[1].notes[0].side)
	check(d.players[1].notes[0].state == "hit" and d.players[0].notes[0].state == "wait", "duel: each player has their own tiles")
	d.free()

func menu_tests() -> void:
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://endless_menu_%d_" % Time.get_ticks_usec()
	root.add_child(a)
	a.slow = true
	a.minigames()
	check(a.layer.find_child("Endless", true, false) != null and a.layer.find_child("EndlessBoard", true, false) != null and a.layer.find_child("Duel", true, false) != null and a.layer.find_child("RhythmPlay", true, false) != null, "menu: Minigiochi lists endless, its leaderboard and the duel next to the tracks")
	a.start_endless()
	await process_frame
	var r = a.minigame
	check(r != null and r.get_script() == ENDLESS and r.level == 1 and r.notes.size() > 0, "menu: endless starts at Normale timing")
	r.use_audio = false
	r.preview_left = 0.0
	play_perfect(r, 20.0)
	step_to(r, r.t + 3.0)
	check(r.done and r.end_panel != null and r.find_child("PlayerName", true, false) is LineEdit and r.find_child("NewRecord", true, false) != null, "menu: end of the run shows the record and asks the name")
	r.find_child("PlayerName", true, false).text = "Ale"
	r.rename_run("Ale")
	r.exit_requested.emit()
	await process_frame
	await process_frame
	check(a.page == "minigames" and a.layer.find_child("Endless", true, false).text.contains(str(r.tiles if is_instance_valid(r) else 0)) or a.layer.find_child("Endless", true, false).text.contains("record"), "menu: back to Minigiochi with the record")
	a.endless_board()
	check(a.page == "endless_board" and a.layer.find_child("EndlessRank0", true, false) != null and a.layer.find_child("EndlessName0", true, false).text == "Ale", "menu: endless leaderboard shows the run with the name")
	a.duel_menu()
	check(a.page == "duel_menu" and a.layer.find_child("Duel3", true, false) != null, "menu: duel offers the four extra tracks")
	a.start_versus(0)
	await process_frame
	check(a.minigame != null and a.minigame.get_script() == DUEL and a.minigame.players.size() == 2, "menu: duel starts with two players")
	a.minigame.exit_requested.emit()
	await process_frame
	await process_frame
	check(a.page == "duel_menu", "menu: duel exit goes back to the duel menu")
	check(a.read_slot("auto").is_empty(), "menu: campaign save untouched")
	a.queue_free()

func run() -> void:
	endless_tests()
	board_tests()
	duel_tests()
	await menu_tests()
	print("endless/duel errors: %d" % errors)
	if errors == 0: print("PASS rhythm extras: endless and duel")
	quit(1 if errors else 0)
