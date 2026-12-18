extends SceneTree
# Headless checks for the rhythm and QTE minigames and the Minigiochi menu.
const RHYTHM = preload("res://story/minigames/rhythm.gd")
const QTE = preload("res://story/minigames/qte.gd")
const CHARTS = ["ch01_varchi", "ch03_cambi", "ch05_tunnel"]
const PACKS = ["ch00_replay", "ch02_terzo_uomo", "ch04_punto_cieco", "ch05_decisivo", "ch06_kaiser"]
var errors := 0

func check(ok: bool, desc: String) -> void:
	print(("PASS " if ok else "FAIL ") + desc)
	if not ok: errors += 1

func _initialize() -> void:
	call_deferred("run")

func chart(id: String) -> Dictionary:
	return load("res://story/minigames/charts/%s.json" % id).data

func pack(id: String) -> Dictionary:
	return load("res://story/minigames/qte/%s.json" % id).data

func step_to(r, time: float) -> void:
	if time > r.t: r.advance(time - r.t)

# Plays a chart perfectly: taps on time, holds until the end, uses the
# swapped thumb in an inversion, ignores fakes.
func perfect(r) -> void:
	var events: Array = []
	for n in r.notes:
		if n.type == "fake" or n.type == "foul": continue
		var thumb: int = r.thumb_for(n.side, n.t)
		if n.type == "swipe":
			events.append([n.t, 2, thumb])
			continue
		events.append([n.t, 0, thumb])
		events.append([n.t + (n.len if n.type in RHYTHM.LONG else 0.03), 1, thumb])
	events.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] == 1 and b[1] != 1))
	for e in events:
		step_to(r, e[0] + r.latency)
		if e[1] == 0: r.press(e[2])
		elif e[1] == 2: r.swipe(e[2])
		else: r.release(e[2])
	step_to(r, r.song_length() + 0.1)

func make(data: Dictionary, lvl: int = 1):
	var r = RHYTHM.new()
	r.setup(data, false, 0.0, lvl)
	r.pressure_on = false
	return r

func first(r, type: String) -> Dictionary:
	for n in r.notes:
		if n.type == type: return n
	return {}

const STORY_IDS := ["ch00_replay", "ch02_terzo_uomo", "ch04_punto_cieco", "ch06_munchen", "ch06_kaiser", "ch07_settimo"]

func charge_and_dribble_tests() -> void:
	# Charged shot: press starts the charge, the release is what is judged.
	var r = make(chart("ch05_tunnel"))
	var c: Dictionary = first(r, "charge")
	check(not c.is_empty(), "ch05 has charged shots")
	step_to(r, c.t)
	r.press(c.side)
	check(c.state == "charging" and r.stats.perfect + r.stats.good == 0, "charge starts on press, not graded yet")
	step_to(r, c.t + c.len)
	r.release(c.side)
	check(c.state == "hit" and c.grade == "perfetto" and r.stats.goals == 1, "release on the beat: GOL")
	r.free()
	r = make(chart("ch05_tunnel"))
	c = first(r, "charge")
	step_to(r, c.t)
	r.press(c.side)
	step_to(r, c.t + c.len - 0.3)
	r.release(c.side)
	check(c.state == "miss" and r.stats.shots_out == 1 and r.stats.combo == 0, "early release: weak shot")
	r.free()
	r = make(chart("ch05_tunnel"))
	c = first(r, "charge")
	step_to(r, c.t)
	r.press(c.side)
	step_to(r, c.t + c.len + 0.4)
	check(c.state == "miss" and r.stats.shots_out == 1, "never released: out")
	r.free()
	r = make(chart("ch05_tunnel"))
	c = first(r, "charge")
	step_to(r, c.t)
	r.press(c.side)
	step_to(r, c.t + c.len + r.window() * 0.8)
	r.release(c.side)
	check(c.state == "hit" and c.grade == "buono", "slightly late release: scrappy goal")
	r.free()
	# Dribbling: keep pressed and follow the trail with the thumb.
	r = make(chart("ch01_varchi"))
	var d: Dictionary = first(r, "drib")
	check(not d.is_empty() and d.path.size() >= 3 and d.path.max() != d.path.min(), "dribbling trail changes lane")
	var thumb: int = r.thumb_for(d.side, d.t)
	step_to(r, d.t)
	r.steer(thumb, RHYTHM.LANE_X[thumb] + r.drib_offset(d, d.t) * RHYTHM.DRIB_SHIFT)
	r.press(thumb)
	check(d.state == "holding", "dribbling starts on press")
	var time: float = d.t
	while time < d.t + d.len - 0.02:
		time += 1.0 / 60.0
		r.steer(thumb, RHYTHM.LANE_X[thumb] + r.drib_offset(d, time) * RHYTHM.DRIB_SHIFT)
		step_to(r, time)
	step_to(r, d.t + d.len + 0.02)
	check(d.state == "hit" and r.stats.dribbles == 1, "following the trail completes the dribbling")
	r.release(thumb)
	r.free()
	r = make(chart("ch01_varchi"))
	d = first(r, "drib")
	thumb = r.thumb_for(d.side, d.t)
	step_to(r, d.t)
	r.steer(thumb, RHYTHM.LANE_X[thumb] + r.drib_offset(d, d.t) * RHYTHM.DRIB_SHIFT)
	r.press(thumb)
	var away: float = -1.0 if d.path.max() > 0 else 1.0
	r.steer(thumb, RHYTHM.LANE_X[thumb] + away * RHYTHM.DRIB_SHIFT * 1.6)
	step_to(r, d.t + RHYTHM.DRIB_GRACE * 0.5)
	check(d.state == "holding", "a brief slip is forgiven")
	step_to(r, d.t + RHYTHM.DRIB_GRACE + 0.1)
	check(d.state == "miss" and r.stats.balls_lost == 1, "off the trail: ball lost")
	r.free()
	r = make(chart("ch01_varchi"))
	d = first(r, "drib")
	thumb = r.thumb_for(d.side, d.t)
	step_to(r, d.t)
	r.press(thumb)
	step_to(r, d.t + d.len * 0.4)
	r.release(thumb)
	check(d.state == "miss" and r.stats.balls_lost == 1, "lifting the thumb loses the ball")
	r.free()

func rhythm_tests() -> void:
	for id in CHARTS:
		var data := chart(id)
		check(ResourceLoader.exists(str(data.get("music", ""))), id + " has its own backing track")
		# one new mechanic per phase, then the finale uses all of them together
		var finale_b: float = float(data.phases[-1].b)
		var before := {}
		var last_mix := {}
		for raw in data.notes:
			var tags: Array = [str(raw.type)]
			if raw.get("late", false): tags.append("late")
			if raw.has("chain"): tags.append("chain")
			if raw.get("jump", false): tags.append("jump")
			for tag in tags:
				if tag == "shot": continue
				if float(raw.b) < finale_b: before[tag] = true
				else: last_mix[tag] = true
		for rng in data.get("inverts", []):
			if float(rng[0]) < finale_b: before["invert"] = true
			else: last_mix["invert"] = true
		var missing: Array = before.keys().filter(func(k): return not last_mix.has(k))
		check(missing.is_empty(), id + " finale mixes every mechanic %s (missing %s)" % [str(before.keys()), str(missing)])
		var slides := 0
		for raw in data.notes: if raw.type == "slide": slides += 1
		check(slides == 0, id + " has no change-of-side notes")
		var counts: Array = []
		for lvl in 4:
			var probe = make(data, lvl)
			counts.append(probe.notes.size())
			probe.free()
		check(counts[0] < counts[1] and counts[1] < counts[2] and counts[2] < counts[3], id + " Facile < Normale < Egoist < World Class notes %s" % str(counts))
		for lvl in [0, 2, 3]:
			var rl = RHYTHM.new()
			rl.setup(data, false, 0.0, lvl)
			perfect(rl)
			check(rl.done and rl.star_count() == 3 and not rl.knocked, id + " perfect run at level %d" % lvl)
			rl.free()
		check(data.notes.size() >= 80 and data.has("bpm") and data.stars.size() == 3 and data.phases.size() >= 4, id + " chart loads with phases")
		var last: float = 0.0
		for raw in data.notes: last = maxf(last, float(raw.b) + float(raw.get("len", 0.0)))
		check(last * 60.0 / float(data.bpm) >= 75.0, id + " lasts at least 75 s")
		var speeds: Array = data.phases.map(func(ph): return float(ph.scroll))
		var faster := true
		for k in range(1, speeds.size()): faster = faster and speeds[k] < speeds[k - 1]
		check(faster, id + " speeds up phase after phase")
		var r = RHYTHM.new()
		r.setup(data)
		perfect(r)
		check(r.done and r.accuracy() == 1.0 and r.star_count() == 3 and r.stats.miss == 0, id + " perfect run gives 3 stars")
		r.free()
		r = RHYTHM.new()
		r.setup(data)
		step_to(r, r.song_length() + 0.1)
		check(r.done and r.star_count() == 0 and r.stats.miss > 0 and r.knocked, id + " idle run is knocked out by pressure")
		r.free()
	var data := chart("ch03_cambi")
	var r = make(data)
	var n: Dictionary = first(r, "tap")
	step_to(r, n.t + 0.049)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "perfetto", "inside 50 ms is perfect")
	r.release(n.side)
	var t0: float = n.t
	for m in r.notes:
		if m.type == "tap" and m.t > t0 + 0.4:
			n = m
			break
	step_to(r, n.t + 0.10)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "buono", "inside 110 ms is good")
	r.release(n.side)
	t0 = n.t
	for m in r.notes:
		if m.type == "tap" and m.t > t0 + 0.4:
			n = m
			break
	step_to(r, n.t + 0.13)
	r.press(n.side)
	check(n.state != "hit", "past 110 ms does not count")
	r.release(n.side)
	r.free()
	r = make(data)
	var fouls := 0
	for id in CHARTS + STORY_IDS:
		for raw in chart(id).notes:
			if raw.type in ["fake", "call"]: check(false, "%s has no feints or calls" % id)
			if raw.type == "foul": fouls += 1
	check(fouls > 0, "fouls stay as the do-not-touch note")
	r.free()
	charge_and_dribble_tests()
	r = make(data)
	var hold: Dictionary = first(r, "hold")
	step_to(r, hold.t)
	r.press(hold.side)
	check(hold.state == "holding", "hold starts on press")
	step_to(r, hold.t + hold.len * 0.3)
	r.release(hold.side)
	check(hold.state == "miss", "hold released early is missed")
	r.free()
	r = make(data)
	var sw: Dictionary = first(r, "swipe")
	step_to(r, sw.t)
	r.press(sw.side)
	check(sw.state == "wait", "a plain tap does not clear a swipe note")
	r.swipe(sw.side)
	check(sw.state == "hit", "swipe up clears the sliding tackle")
	r.release(sw.side)
	r.free()
	r = make(data)
	var dbl: Dictionary = first(r, "double")
	var mate: Dictionary = r.partner(dbl)
	step_to(r, dbl.t)
	var before_points: int = r.points
	r.press(0)
	r.press(1)
	check(dbl.state == "hit" and mate.state == "hit" and r.points - before_points >= 300 + 500, "double step pays a bonus with both thumbs")
	r.free()
	r = make(data)
	step_to(r, r.phases[2].t + 0.01)
	check(r.phase_index == 2, "phase advances with the song")
	r.free()
	r = make(data)
	perfect(r)
	check(r.stats.flows >= 1 and r.stats.phrases >= 1 and r.points > 0, "perfect run triggers Flow and beats the defender")
	r.free()
	r = make(data, 0)
	n = first(r, "tap")
	step_to(r, n.t + 0.15)
	r.press(n.side)
	check(n.state == "hit", "assisted mode widens the window")
	r.free()
	r = RHYTHM.new()
	r.setup(data, false, 100.0)
	r.pressure_on = false
	n = first(r, "tap")
	step_to(r, n.t + 0.1)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "perfetto", "audio latency offset shifts judgement")
	r.free()
	r = make(data)
	r.paused = true
	r.advance(1.0)
	check(r.t == -r.lead_in, "pause stops the clock")
	r.free()
	# Egoist: narrower windows
	r = make(data, 2)
	n = first(r, "tap")
	step_to(r, n.t + 0.10)
	r.press(n.side)
	check(n.state != "hit", "Egoist refuses a 100 ms hit")
	r.free()
	r = make(data, 3)
	n = first(r, "tap")
	step_to(r, n.t + 0.08)
	r.press(n.side)
	check(n.state != "hit", "World Class refuses an 80 ms hit")
	r.free()
	r = RHYTHM.new()
	r.setup(data, false, 0.0, 3)
	for k in 3: r.fail("MANCATO")
	check(r.done and r.knocked, "World Class: three errors in a row knock you out")
	r.free()
	# pressure: five misses in a row end the duel
	r = RHYTHM.new()
	r.setup(data)
	for k in 5: r.fail("MANCATO")
	check(r.done and r.knocked and r.star_count() >= 0 and r.stats.knocked, "five errors in a row knock you out")
	r.free()
	r = RHYTHM.new()
	r.setup(data)
	for k in 4: r.fail("MANCATO")
	r.success("BUONO", Color.WHITE, 150)
	for k in 4: r.fail("MANCATO")
	check(not r.done and r.pressure == 4, "a hit resets the pressure")
	r.free()
	# chains: all or nothing
	var d1c := chart("ch01_varchi")
	r = make(d1c)
	var cid := -1
	for x in r.notes:
		if x.chain >= 0: cid = x.chain; break
	check(cid >= 0, "ch01 has chains")
	var links: Array = r.notes.filter(func(x): return x.chain == cid)
	for x in links:
		step_to(r, x.t)
		r.press(r.thumb_for(x.side, x.t))
		r.release(r.thumb_for(x.side, x.t))
	check(r.stats.chains == 1 and links.all(func(x): return x.state == "hit"), "a full chain pays the chain bonus")
	r.free()
	r = make(d1c)
	links = r.notes.filter(func(x): return x.chain == cid)
	for k in links.size() - 1:
		step_to(r, links[k].t)
		r.press(r.thumb_for(links[k].side, links[k].t))
		r.release(r.thumb_for(links[k].side, links[k].t))
	step_to(r, links[-1].t + 0.5)
	check(r.stats.chains_broken == 1 and links.all(func(x): return x.state == "broken") and r.stats.perfect == 0, "missing the last link breaks the whole chain")
	r.free()
	# fouls: +2 pressure, passing them is clean
	r = make(data)
	var foul: Dictionary = first(r, "foul")
	check(not foul.is_empty(), "ch03 has foul notes")
	step_to(r, foul.t)
	var p0: int = r.pressure
	r.press(foul.side)
	check(foul.state == "foul_hit" and r.pressure == p0 + 2 and r.stats.fouls == 1, "touching a foul costs 2 Pressione")
	r.free()
	r = make(data)
	foul = first(r, "foul")
	step_to(r, foul.t + 0.5)
	check(foul.state == "dodged", "letting a foul pass is clean")
	r.free()
	# blocked lane: the note travels in the other lane, then jumps
	r = make(data)
	var jump: Dictionary = {}
	for x in r.notes:
		if x.jump: jump = x; break
	check(not jump.is_empty(), "ch03 has blocked-lane notes")
	check(r.note_x(jump, 0.3) == r.LANE_X[1 - jump.side] and r.note_x(jump, 0.95) == r.LANE_X[jump.side], "jump note moves to its real lane at the wall")
	step_to(r, jump.t)
	r.press(1 - jump.side)
	check(jump.state == "wait", "the starting lane does not count for a jump note")
	r.press(jump.side)
	check(jump.state == "hit", "the real lane hits the jump note")
	r.free()
	# tempo: the finale is faster
	var d3: Dictionary = chart("ch03_cambi")
	r = make(d3)
	var tb: float = float(d3.tempo[0].b)
	var before_change: float = r.beat_time(tb) - r.beat_time(tb - 1.0)
	var after_change: float = r.beat_time(tb + 1.0) - r.beat_time(tb)
	check(absf(before_change - 60.0 / float(d3.bpm)) < 0.001 and absf(after_change - 60.0 / float(d3.tempo[0].bpm)) < 0.001 and d3.tempo.size() >= 4, "BPM changes move the beat grid (change of pace)")
	r.free()
	# boss: Rin steals the combo, 8 hits in a row take it back
	r = make(d1c)
	r.boss_on = true
	r.stats.combo = 20
	r.fail("MANCATO")
	check(r.stolen == 20 and r.stats.steals == 1 and r.stats.combo == 0, "boss steals the combo on a mistake")
	for k in r.RECOVER: r.success("BUONO", Color.WHITE, 150)
	check(r.stolen == 0 and r.stats.combo == 28 and r.stats.recovered == 1, "eight hits in a row take the combo back")
	r.free()
	# challenge gates the third star
	r = make(d1c)
	perfect(r)
	check(r.challenge_met() and r.star_count() == 3, "perfect run meets the zero-error challenge")
	r.stats.miss = 1
	check(not r.challenge_met() and r.star_count() == 2, "one error keeps the third star locked")
	r.free()
	# personal leaderboard
	var board_file := "user://board_%d.cfg" % Time.get_ticks_usec()
	for k in 7:
		r = make(d1c, 2)
		r.board_path = board_file
		r.points = 1000 * (k + 1)
		r.complete()
		r.free()
	r = make(d1c, 2)
	r.board_path = board_file
	var top: Array = r.load_board()
	check(top.size() == 5 and int(top[0].score) == 7000 and int(top[4].score) == 3000, "leaderboard keeps the personal top 5 per track and level")
	r.level = 1
	check(r.load_board().is_empty(), "each level has its own leaderboard")
	r.free()
	# marking: the note shows up only in the last part of the lane
	var d1 := chart("ch01_varchi")
	r = make(d1)
	var late: Dictionary = {}
	for x in r.notes:
		if x.late: late = x; break
	check(not late.is_empty(), "ch01 has marked notes")
	step_to(r, late.t - r.scroll_at(late.t) * 0.8)
	check(r.progress_of(late.t) < r.LATE_SHOW and r.marked(late.side), "marked lane is covered while the note travels")
	step_to(r, late.t)
	r.press(late.side)
	check(late.state in ["hit", "fake_hit"], "marked note is still judged on time")
	r.free()
	# inversion: left thumb hits the right lane
	var d5 := chart("ch05_tunnel")
	r = make(d5)
	check(r.inverts.size() >= 2, "ch05 has an inversion phase and inverted blocks in the finale")
	var target: Dictionary = {}
	for x in r.notes:
		if x.t > r.inverts[0][0] + 0.5 and x.type == "tap": target = x; break
	step_to(r, target.t)
	r.press(target.side)
	check(target.state == "wait", "own-side thumb does not count in the inversion")
	r.press(1 - target.side)
	check(target.state == "hit", "opposite thumb hits the lane in the inversion")
	r.free()

func qte_tests() -> void:
	for id in PACKS:
		var data := pack(id)
		check(data.moments.size() >= 3, id + " pack loads")
		var q = QTE.new()
		q.setup(data)
		for m in data.moments:
			if m.get("type", "read") == "read":
				var u: Array = q.evaluate(m)
				var best: Array = q.best_options(m)
				var sorted := u.duplicate()
				sorted.sort()
				check(best.size() == 1 and sorted[-1] - sorted[-2] >= 0.4, "%s: one clear best option in '%s'" % [id, m.prompt])
		# perfect and fast
		q.index = 0
		q.points = 0.0
		for i in data.moments.size():
			q.begin()
			var m: Dictionary = data.moments[i]
			if m.get("type", "read") == "save":
				q.advance(float(m.real_at) + 0.05)
				q.choose(int(m.real))
			else:
				q.advance(0.2)
				q.choose(q.best_options(m)[0])
			q.next_moment()
		check(q.phase == "done" and q.stats.correct == data.moments.size() and q.star_count() == 3, id + " fast correct answers give 3 stars")
		q.free()
		q = QTE.new()
		q.setup(data)
		for i in data.moments.size():
			q.begin()
			q.advance(20.0)
			check(q.phase == "result", "%s moment %d times out" % [id, i])
			q.next_moment()
		check(q.stats.timeout == data.moments.size() and q.stats.stars == 0, id + " timeouts fail")
		q.free()
	var kaiser := pack("ch06_kaiser")
	var q = QTE.new()
	q.setup(kaiser)
	q.begin()
	var m: Dictionary = kaiser.moments[0]
	q.advance(float(m.fake_at) + 0.05)
	q.choose(int(m.fake))
	check(q.stats.wrong == 1 and q.stats.correct == 0, "Kaiser feint punishes an early dive")
	q.free()
	q = QTE.new()
	q.setup(pack("ch05_decisivo"))
	q.begin()
	q.paused = true
	q.advance(10.0)
	check(q.phase == "choose" and q.t == 0.0, "QTE pause freezes the timer")
	q.free()

func menu_tests() -> void:
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://minigames_%d_" % Time.get_ticks_usec()
	root.add_child(a)
	a.slow = true
	a.home()
	check(a.layer.find_child("Minigames", true, false) != null, "home has the Minigiochi entry")
	a.minigames()
	check(a.page == "minigames" and a.layer.find_child("Shot", true, false) != null and a.layer.find_child("RhythmPlay", true, false) != null and a.layer.find_child("Qte4", true, false) != null, "menu lists shot, rhythm tracks and 5 QTE")
	a.shift_rhythm_pick(-1)
	check(a.layer.find_child("RhythmTrack", true, false).text.contains("replay"), "track selector reaches chapter 00")
	a.shift_rhythm_pick(-1)
	check(a.layer.find_child("RhythmTrack", true, false).text.contains("settimo"), "track selector wraps to chapter 07")
	a.shift_rhythm_pick(2)
	for id in CHARTS:
		a.start_minigame("rhythm", id)
		check(a.page == "minigame" and is_instance_valid(a.minigame) and a.minigame.is_inside_tree(), "rhythm %s opens" % id)
	a.cycle_rhythm_level()
	check(a.rhythm_level == 2 and a.layer.find_child("RhythmLevel", true, false).text.contains("Egoist"), "menu switches the rhythm level")
	a.start_minigame("rhythm", "ch01_varchi")
	check(a.minigame.level == 2, "rhythm starts at the chosen level")
	a.cycle_rhythm_level()
	check(a.rhythm_level == 3 and a.layer.find_child("RhythmLevel", true, false).text.contains("World Class"), "menu reaches the World Class level")
	a.start_minigame("rhythm", "ch05_tunnel")
	check(a.minigame.level == 3 and a.minigame.window() < 0.08 and a.minigame.PRESSURE_LIMIT[3] == 3, "World Class: narrowest window, 3 errors allowed")
	a.cycle_rhythm_level()
	check(a.rhythm_level == 0, "level selector wraps back to Facile")
	a.cycle_rhythm_level()
	a.start_minigame("rhythm", "ch03_cambi")
	var r = a.minigame
	perfect(r)
	check(r.done and is_instance_valid(r.end_panel), "rhythm shows the result panel")
	check(a.minigame_best("ch03_cambi") == 3, "best stars saved outside the campaign")
	r.exit_requested.emit()
	await process_frame
	a.rhythm_pick = 3
	a.minigames()
	check(a.page == "minigames" and a.layer.find_child("RhythmPlay", true, false).text.contains("★★★"), "exit returns to the menu with stars")
	for id in PACKS:
		a.start_minigame("qte", id)
		check(is_instance_valid(a.minigame) and a.minigame.is_inside_tree() and a.minigame.find_child("Option0", true, false) != null, "QTE %s opens with options" % id)
	var before: int = a.latency_ms
	a.shift_latency(10)
	check(a.latency_ms == before + 10 and a.page == "minigames", "audio latency can be calibrated")
	a.play_shot()
	check(is_instance_valid(a.field) and a.field.standalone, "shot section opens free training")
	a.abort_task()
	check(a.page == "minigames" and not is_instance_valid(a.field), "leaving training returns to the minigames menu")
	check(a.read_slot("auto").is_empty(), "campaign save untouched")
	a.home()
	check(a.page == "home", "back to home")
	a.queue_free()

func run() -> void:
	rhythm_tests()
	qte_tests()
	await menu_tests()
	print("minigames errors: %d" % errors)
	if errors == 0: print("PASS minigames: rhythm, QTE and menu")
	quit(1 if errors else 0)
