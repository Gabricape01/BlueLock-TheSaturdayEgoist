extends SceneTree
# Headless checks for the four-column (Piano Tiles) portrait rhythm game, the QTE and the Minigiochi menu.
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

# Plays a chart perfectly: taps on time, holds until the end, slides into the
# next column when the trail turns, leaves fouls alone.
func perfect(r) -> void:
	for e in r.perfect_events():
		step_to(r, e[0] + r.latency)
		r.play_event(e)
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

func next_tap(r, after: float) -> Dictionary:
	for m in r.notes:
		if m.type == "tap" and m.t > after + 0.6 and m.chain < 0 and not m.jump and not m.first: return m
	return {}

const STORY_IDS := ["ch00_replay", "ch02_terzo_uomo", "ch04_punto_cieco", "ch06_munchen", "ch06_manshine", "ch06_barcha", "ch06_ubers", "ch06_paris", "ch06_kaiser", "ch07_settimo"]

const EXTRA_IDS := ["x1_contropiede", "x2_tiki_taka", "x3_raffica", "x4_ego_assoluto"]

func normale_rate(data: Dictionary) -> float:
	var last: float = 0.0
	for raw in data.notes: last = maxf(last, float(raw.b) + float(raw.get("len", 0.0)))
	var probe = make(data, 1)
	var rate: float = probe.notes.size() / (last * 60.0 / float(data.bpm))
	probe.free()
	return rate

# V9.15 extra tracks: outside the story, harder and faster than every story
# track, only quick tap combinations, never more than two tiles at once.
func extra_tests() -> void:
	var story_max := 0.0
	for id in CHARTS + STORY_IDS: story_max = maxf(story_max, normale_rate(chart(id)))
	var prev_rate := 0.0
	for id in EXTRA_IDS:
		var data := chart(id)
		check(data.get("extra", false) and ResourceLoader.exists(str(data.get("music", ""))) and data.get("stars_lv", []).size() == 4, id + ": extra track with its own music and stars per level")
		var plain := true
		var rows := {}
		for raw in data.notes:
			if not str(raw.type) in ["tap", "double", "shot"] or raw.get("late", false) or raw.get("jump", false) or raw.has("len"): plain = false
			var key := "%.3f" % float(raw.b)
			rows[key] = int(rows.get(key, 0)) + 1
		check(plain, id + ": only taps and doubles (no slides, long notes, jumps, fouls or covered columns)")
		check(rows.values().all(func(c): return c <= 2), id + ": never more than two tiles at once")
		check(data.music != chart("ch07_settimo").music and float(data.bpm) > float(chart("ch07_settimo").bpm), id + ": own song, faster than chapter 07")
		var rate := normale_rate(data)
		check(rate > story_max and rate > prev_rate and rate <= 5.5, id + " Normale %.2f notes/s: faster than the story (%.2f), still human" % [rate, story_max])
		prev_rate = rate
		for lvl in 4:
			var r = RHYTHM.new()
			r.setup(data, false, 0.0, lvl)
			check(float(data.scroll_end) * RHYTHM.SCROLL_K[lvl] >= RHYTHM.MIN_SCROLL and float(data.scroll_end) < float(chart("ch07_settimo").scroll_end), id + " board faster than chapter 07, never past the readable limit at level %d" % lvl)
			perfect(r)
			check(r.done and r.star_count() == 3 and not r.knocked, id + " perfect run at level %d" % lvl)
			r.free()

func charge_tests() -> void:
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
	step_to(r, c.t + c.len - 0.35)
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

func slide_tests() -> void:
	# Slide: a long note that turns into the next column.
	var r = make(chart("ch03_cambi"))
	var s: Dictionary = first(r, "slide")
	check(not s.is_empty() and absi(s.to - s.side) == 1 and s.ts > s.t and s.ts < s.t + s.len, "slide crosses into the next column halfway")
	step_to(r, s.t)
	r.press(s.side)
	check(s.state == "holding", "slide starts on press")
	step_to(r, s.ts)
	check(r.slide_to(s.side, s.to) and s.moved and s.cur == s.to, "sliding the thumb into the next column")
	step_to(r, s.t + s.len + 0.02)
	check(s.state in ["hit", "annulled"] and r.stats.slides == 1, "slide completed")
	r.free()
	r = make(chart("ch03_cambi"))
	s = first(r, "slide")
	step_to(r, s.t)
	r.press(s.side)
	step_to(r, s.ts + RHYTHM.SLIDE_GRACE + 0.05)
	check(s.state == "miss" and r.stats.slides_lost == 1, "staying in the first column loses the slide")
	r.free()
	r = make(chart("ch03_cambi"))
	s = first(r, "slide")
	step_to(r, s.t)
	r.press(s.side)
	step_to(r, s.t + s.len * 0.25)
	r.release(s.side)
	check(s.state == "miss", "lifting the thumb early loses the slide")
	r.free()
	# the same with a real touch dragged across the bands
	r = make(chart("ch03_cambi"))
	s = first(r, "slide")
	step_to(r, s.t)
	r.begin_touch(7, Vector2(RHYTHM.LANE_X[s.side], 1000))
	step_to(r, s.ts - 0.05)
	r.move_touch(7, Vector2(RHYTHM.LANE_X[s.to], 1000))
	check(s.moved, "dragging the touch into the next band moves the slide")
	step_to(r, s.t + s.len)
	r.end_touch(7)
	check(s.state in ["hit", "annulled"] and r.stats.slides == 1, "lifting the touch at the end completes it")
	r.free()

	# early lean: the thumb reaches the next column before the turn, the move counts on the turn
	r = make(chart("ch03_cambi"))
	s = first(r, "slide")
	s.ts = s.t + 0.8  # a late turn, to lean well before it
	step_to(r, s.t)
	r.begin_touch(8, Vector2(RHYTHM.LANE_X[s.side], 1000))
	step_to(r, s.t + 0.05)
	r.move_touch(8, Vector2(RHYTHM.LANE_X[s.side] + (RHYTHM.SLIDE_PULL + 10.0) * signf(s.to - s.side), 1000))
	check(not s.moved and s.pending and s.state == "holding", "leaning early keeps the slide held")
	step_to(r, s.ts)
	check(s.moved and s.cur == s.to, "the early lean moves the slide when the trail turns")
	step_to(r, s.t + s.len)
	r.end_touch(8)
	check(s.state in ["hit", "annulled"] and r.stats.slides == 1, "early lean: slide completed")
	r.free()

# The hit line crosses the middle of a tile on the beat, the board speeds up
# during the song and tiles stay attached.
func timing_tests() -> void:
	var data := chart("ch03_cambi")
	var r = make(data)
	var n: Dictionary = {}
	for m in r.notes:
		if m.type == "tap" and m.t > 5.0:
			n = m
			break
	step_to(r, n.t)
	var bottom: float = r.y_time(r.tile_start(n))
	var h: float = r.tile_height(n)
	check(absf(bottom - r.hit_y) < 1.0 and h > 20.0, "on the beat the bottom edge of the tile is on the hit line")
	check(r.scroll_at(r.ramp_end) < r.scroll_at(0.0) * 0.85, "the board gets faster during the song (%.2f s -> %.2f s)" % [r.scroll_at(0.0), r.scroll_at(r.ramp_end)])
	var a: Dictionary = {}
	var b: Dictionary = {}
	for k in range(r.notes.size() - 1):
		var x: Dictionary = r.notes[k]
		var y: Dictionary = r.notes[k + 1]
		if x.type == "tap" and y.type == "tap" and x.side != y.side and x.t > r.ramp_end * 0.7 and absf(y.t - x.t - x.row) < 0.001:
			a = x
			b = y
			break
	step_to(r, a.t - 0.5)
	var top_a: float = r.y_time(r.tile_start(a)) - r.tile_height(a)
	var bottom_b: float = r.y_time(r.tile_start(b))
	check(not a.is_empty() and absf(top_a - bottom_b) < 1.0, "fast rows stay attached late in the song")
	r.free()
	var fast := 0.0
	for id in ["ch00_replay", "ch07_settimo"]:
		var q = make(chart(id))
		if id == "ch00_replay": fast = q.scroll_at(q.ramp_end)
		else: check(q.scroll_at(0.0) < fast and q.scroll_at(q.ramp_end) >= RHYTHM.MIN_SCROLL, "later chapters are faster, never below the minimum lane time")
		q.free()

func series_of(r, min_size: int) -> Array:
	var seen := {}
	for x in r.notes:
		if x.series < 0 or seen.has(x.series): continue
		seen[x.series] = true
		var group: Array = r.series_notes(x.series)
		if group.size() >= min_size and group.all(func(m): return m.type == "tap"): return group
	return []

func hit(r, x: Dictionary) -> void:
	step_to(r, x.t)
	r.press(x.side)
	r.release(x.side)

# Series: notes with no rest; one mistake cancels the hits made in the series.
func series_tests() -> void:
	var data := chart("ch03_cambi")
	var r = make(data)
	var group := series_of(r, 4)
	check(group.size() >= 4 and group[0].first and not group[1].first, "series found, its first note is marked")
	for x in group: hit(r, x)
	check(r.stats.series_done == 1 and r.stats.best_series == group.size() and group.all(func(x): return x.state == "hit"), "a full series pays the series bonus")
	r.free()
	r = make(data)
	group = series_of(r, 4)
	step_to(r, group[0].t - 0.5)
	var lost_before: int = r.stats.series_lost
	var perfect_before: int = r.stats.perfect
	for k in group.size() - 1: hit(r, group[k])
	step_to(r, group[-1].t + 0.5)
	check(r.stats.series_lost == lost_before + 1 and group.slice(0, group.size() - 1).all(func(x): return x.state == "annulled") and r.stats.perfect == perfect_before, "missing the last note cancels the whole series")
	check(r.stats.perfect == 0 and r.stats.good == 0, "cancelled hits are worth nothing")
	r.free()
	r = make(data)
	group = series_of(r, 4)
	hit(r, group[0])
	step_to(r, group[1].t + 0.4)
	for k in range(2, group.size()): hit(r, group[k])
	check(group[0].state == "annulled" and group[1].state == "miss" and group.slice(2).all(func(x): return x.state == "hit" and x.series == -1), "after a miss the rest of the series still counts on its own")
	r.free()
	# the first note of a series has a wider window
	r = make(data)
	group = series_of(r, 4)
	var off: float = -r.note_window(group[1]) * 1.15
	step_to(r, group[0].t + off)
	r.press(group[0].side)
	check(group[0].state == "hit", "first note of a series: wider early window")
	r.release(group[0].side)
	step_to(r, group[1].t + off)
	r.press(group[1].side)
	check(group[1].state == "wait", "the other notes keep the normal window")
	r.free()
	# a touch with no tile coming is an error
	r = make(data)
	group = series_of(r, 4)
	step_to(r, group[0].t - 0.5)
	var empty_before: int = r.stats.empty
	var lost_before2: int = r.stats.series_lost
	hit(r, group[0])
	hit(r, group[1])
	var empty_lane := -1
	for lane in 4:
		var near := false
		for x in r.notes:
			if x.side == lane and absf(x.t - r.t) < 0.4: near = true
		if not near:
			empty_lane = lane
			break
	r.press(empty_lane)
	check(r.stats.empty == empty_before + 1 and r.stats.series_lost == lost_before2 + 1 and group[0].state == "annulled", "an empty touch is an error and costs the series")
	r.free()
	# the 3-2-1 countdown after a pause
	r = make(data)
	r.running = true
	r.paused = true
	r.resume_left = 3.0
	r._process(1.0)
	check(r.paused and r.resume_left > 1.9, "resume waits for the countdown")
	r._process(2.1)
	check(not r.paused and r.resume_left == 0.0, "the game goes on after 3-2-1")
	r.free()
	r = make(data)
	var seq: Array = r.first_series()
	check(seq.size() >= 3 and seq[0][1] == r.notes[0].side, "the preview shows the first series")
	check(r.star_thresholds() == data.stars_lv[1], "stars use the Normale thresholds of the chart")
	# stars come from the score: shares of a perfect run's score
	var targets: Array = r.star_points()
	check(targets.size() == 3 and int(targets[0]) < int(targets[1]) and int(targets[1]) < int(targets[2]) and int(targets[2]) < r.perfect_score(), "star targets in points, below the perfect score %s" % str(targets))
	r.points = int(targets[0]) - 100
	check(r.star_count() == 0, "one point short of the first target: no star")
	r.points = int(targets[1])
	check(r.star_count() == 2, "second target reached: two stars, whatever the accuracy")
	r.free()
	r = make(data, 3)
	check(r.star_thresholds() == data.stars_lv[3], "World Class has its own star thresholds")
	r.free()
	# charged shot in an outer column: the other columns stay playable
	var d5 := chart("ch05_tunnel")
	r = make(d5)
	var c: Dictionary = first(r, "charge")
	check(c.side in [0, 3], "charged shot in an outer column")
	step_to(r, c.t)
	r.begin_touch(1, Vector2(RHYTHM.LANE_X[c.side], 1100))
	var other: Dictionary = {}
	for x in r.notes:
		if x.t > c.t + 0.1 and x.t < c.t + c.len - 0.1 and x.side != c.side and x.type == "tap": other = x; break
	check(not other.is_empty(), "notes in other columns during the charge")
	step_to(r, other.t)
	r.begin_touch(2, Vector2(RHYTHM.LANE_X[other.side], 1100))
	r.end_touch(2)
	check(other.state == "hit" and c.state == "charging", "a second thumb hits other columns while charging")
	var drift: float = RHYTHM.LANE_X[c.side] + (RHYTHM.LANE_HALF + 20.0) * (1.0 if c.side == 0 else -1.0)
	r.move_touch(1, Vector2(drift, 1100))
	check(r.touches[1].lane == c.side, "a charging thumb drifting over the line keeps its column")
	step_to(r, c.t + c.len)
	r.end_touch(1)
	check(c.state == "hit" and r.stats.goals == 1, "releasing the drifted thumb still shoots")
	r.free()

func rhythm_tests() -> void:
	for id in CHARTS + STORY_IDS:
		var data := chart(id)
		var legacy := 0
		var cols := {}
		for raw in data.notes:
			if str(raw.type) in ["fake", "call", "drib", "swipe"]: legacy += 1
			cols[str(int(raw.side))] = true
		check(legacy == 0 and not data.has("tempo") and not data.has("inverts"), id + ": no dribbling, ghost notes or BPM changes")
		check(cols.has("0") and cols.has("1") and cols.has("2") and cols.has("3") and cols.size() == 4, id + " uses the four columns")
		var charges_in := true
		var in_series := 0
		var pressable := 0
		for raw in data.notes:
			if str(raw.type) == "charge" and not int(raw.side) in [0, 3]: charges_in = false
			if str(raw.type) != "foul":
				pressable += 1
				if raw.has("series"): in_series += 1
		check(charges_in, id + ": charged shots only in the outer columns")
		check(in_series == pressable and data.get("stars_lv", []).size() == 4, id + ": every note belongs to a series, stars per level")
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
		var missing: Array = before.keys().filter(func(k): return not last_mix.has(k))
		check(missing.is_empty(), id + " finale mixes every mechanic %s (missing %s)" % [str(before.keys()), str(missing)])
		var counts: Array = []
		for lvl in 4:
			var probe = make(data, lvl)
			counts.append(probe.notes.size())
			probe.free()
		check(counts[0] < counts[1] and counts[1] < counts[2] and counts[2] < counts[3], id + " Facile < Normale < Egoist < World Class notes %s" % str(counts))
		var last: float = 0.0
		for raw in data.notes: last = maxf(last, float(raw.b) + float(raw.get("len", 0.0)))
		var seconds: float = last * 60.0 / float(data.bpm)
		# harder since V9.13 (fast rows of two tiles per beat), still human: under 3 tiles a second on average
		check(counts[1] / seconds <= 3.0, id + " Normale stays playable: %.2f notes/s" % (counts[1] / seconds))
		for lvl in [0, 2, 3]:
			var rl = RHYTHM.new()
			rl.setup(data, false, 0.0, lvl)
			perfect(rl)
			check(rl.done and rl.star_count() == 3 and not rl.knocked, id + " perfect run at level %d" % lvl)
			rl.free()
		check(data.notes.size() >= 80 and data.has("bpm") and data.stars.size() == 3 and data.phases.size() >= 4, id + " chart loads with phases")
		check(seconds >= 75.0, id + " lasts at least 75 s")
		# Piano Tiles: one speed per song, so every tile of one row is the same height
		var speeds: Array = data.phases.map(func(ph): return float(ph.scroll))
		check(speeds.all(func(v): return is_equal_approx(v, speeds[0])), id + " one speed per song: tiles all the same height")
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
	check(absf(r.beat_time(100.0) - r.beat_time(99.0) - 60.0 / float(data.bpm)) < 0.0001, "one BPM for the whole song")
	var n: Dictionary = next_tap(r, -10.0)
	step_to(r, n.t + 0.06)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "perfetto", "inside 65 ms is perfect")
	r.release(n.side)
	n = next_tap(r, n.t)
	step_to(r, n.t + 0.14)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "buono", "inside 150 ms is good")
	r.release(n.side)
	# V9.14 timing: PERFETTO on the bottom edge, BUONO a little early or late
	# until the line reaches the middle of the tile, MANCATO after that.
	n = next_tap(r, n.t)
	check(absf(r.tile_start(n) - n.t) < 0.0001, "the bottom edge of a tile reaches the line on the beat")
	step_to(r, n.t - r.note_window(n) * 0.8)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "buono", "a little early is good")
	r.release(n.side)
	n = next_tap(r, n.t)
	step_to(r, n.t - r.note_window(n) - 0.03)
	r.press(n.side)
	check(n.state == "wait", "too early does not take the tile")
	r.release(n.side)
	step_to(r, n.t + r.half_tile(n) * 0.9)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "buono" and r.half_tile(n) > 0.2, "late until the middle of the tile is good")
	r.release(n.side)
	n = next_tap(r, n.t)
	step_to(r, n.t + r.half_tile(n) + 0.03)
	check(n.state == "miss", "past the middle of the tile it is missed")
	n = next_tap(r, n.t)
	step_to(r, n.t - 0.17)
	r.press(n.side)
	check(n.state != "hit", "more than 150 ms early does not count")
	r.release(n.side)
	r.free()
	# four columns, whole bands of the screen
	r = make(data)
	check(r.lane_of(10.0) == 0 and r.lane_of(179.0) == 0 and r.lane_of(180.0) == 1 and r.lane_of(359.0) == 1 and r.lane_of(360.0) == 2 and r.lane_of(539.0) == 2 and r.lane_of(540.0) == 3 and r.lane_of(719.0) == 3, "four touch bands: each a quarter of the screen")
	n = next_tap(r, -10.0)
	step_to(r, n.t)
	r.begin_touch(3, Vector2(RHYTHM.LANE_X[n.side] + 80.0 * (1 if n.side < 2 else -1), 1180.0))
	check(n.state == "hit", "a touch anywhere in the band hits the column")
	r.end_touch(3)
	r.begin_touch(4, Vector2(RHYTHM.LANE_X[1], 60.0))
	check(not r.touches.has(4), "the top bar is not a touch band")
	r.free()
	r = make(data)
	var fouls := 0
	for id in CHARTS + STORY_IDS:
		for raw in chart(id).notes:
			if raw.type == "foul": fouls += 1
	check(fouls > 0, "fouls stay as the do-not-touch note")
	r.free()
	extra_tests()
	charge_tests()
	slide_tests()
	timing_tests()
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
	var dbl: Dictionary = first(r, "double")
	var mate: Dictionary = r.partner(dbl)
	check(not mate.is_empty() and mate.side != dbl.side, "double notes come in pairs of columns")
	step_to(r, dbl.t)
	var before_points: int = r.points
	r.press(dbl.side)
	r.press(mate.side)
	check(dbl.state == "hit" and mate.state == "hit" and r.points - before_points >= 300 + 500 and r.stats.doubles == 1, "double pays a bonus with both columns")
	r.free()
	var pairs := {}
	for id in CHARTS:
		var rr = make(chart(id))
		for x in rr.notes:
			if x.type == "double":
				var m: Dictionary = rr.partner(x)
				pairs["%d%d" % [mini(x.side, m.side), maxi(x.side, m.side)]] = true
		rr.free()
	check(pairs.size() == 6, "doubles use every pair of the four columns %s" % str(pairs.keys()))
	r = make(data)
	step_to(r, r.phases[2].t + 0.01)
	check(r.phase_index == 2, "phase advances with the song")
	r.free()
	r = make(data)
	perfect(r)
	check(r.stats.flows >= 1 and r.stats.phrases >= 1 and r.points > 0, "perfect run triggers Flow and beats the defender")
	r.free()
	r = make(data, 0)
	n = next_tap(r, -10.0)
	step_to(r, n.t + 0.18)
	r.press(n.side)
	check(n.state == "hit", "Facile widens the window")
	r.free()
	r = RHYTHM.new()
	r.setup(data, false, 100.0)
	r.pressure_on = false
	n = next_tap(r, -10.0)
	step_to(r, n.t + 0.1)
	r.press(n.side)
	check(n.state == "hit" and n.grade == "perfetto", "audio latency offset shifts judgement")
	r.free()
	r = make(data)
	r.paused = true
	r.advance(1.0)
	check(r.t == -r.lead_in, "pause stops the clock")
	r.free()
	r = make(data, 2)
	n = next_tap(r, -10.0)
	step_to(r, n.t - 0.13)
	r.press(n.side)
	check(n.state != "hit", "Egoist refuses a hit 130 ms early")
	r.free()
	r = make(data, 3)
	n = next_tap(r, -10.0)
	step_to(r, n.t - 0.10)
	r.press(n.side)
	check(n.state != "hit", "World Class refuses a hit 100 ms early")
	r.free()
	r = RHYTHM.new()
	r.setup(data, false, 0.0, 3)
	for k in 4: r.fail("MANCATO")
	check(r.done and r.knocked, "World Class: four errors in a row knock you out")
	r.free()
	r = RHYTHM.new()
	r.setup(data)
	for k in 7: r.fail("MANCATO")
	check(not r.done, "Normale forgives seven errors in a row")
	for k in 1: r.fail("MANCATO")
	check(r.done and r.knocked and r.stats.knocked, "eight errors in a row knock you out")
	r.free()
	r = RHYTHM.new()
	r.setup(data)
	for k in 6: r.fail("MANCATO")
	r.success("BUONO", Color.WHITE, 150)
	for k in 6: r.fail("MANCATO")
	check(not r.done and r.pressure == 6, "a hit resets the pressure")
	r.free()
	series_tests()
	var d1c := chart("ch01_varchi")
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
	# wall: the note travels in another column, then jumps
	r = make(data)
	var jump: Dictionary = {}
	for x in r.notes:
		if x.jump: jump = x; break
	check(not jump.is_empty() and jump.from != jump.side, "ch03 has wall notes")
	check(r.note_x(jump, 0.3) == r.LANE_X[jump.from] and r.note_x(jump, 0.95) == r.LANE_X[jump.side], "wall note moves to its real column at the wall")
	step_to(r, jump.t)
	r.press(jump.from)
	check(jump.state == "wait", "the starting column does not count for a wall note")
	r.press(jump.side)
	check(jump.state == "hit", "the real column hits the wall note")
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
	# marking: the column is covered, the note shows up only in the last part
	r = make(d1c)
	var late: Dictionary = {}
	for x in r.notes:
		if x.late: late = x; break
	check(not late.is_empty(), "ch01 has marked notes")
	step_to(r, late.t - r.scroll_at(late.t) * 0.8)
	check(r.progress_of(late.t) < r.LATE_SHOW and r.marked(late.side), "marked column is covered while the note travels")
	check(r.y_at(r.LATE_SHOW) < r.cover_bottom(), "a marked note comes out from under the cover, not above it")
	step_to(r, late.t)
	r.press(late.side)
	check(late.state == "hit", "marked note is still judged on time")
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
	check(a.layer.find_child("RhythmTrack", true, false).text.contains("Ego assoluto"), "track selector wraps to the last extra track")
	a.shift_rhythm_pick(-4)
	check(a.layer.find_child("RhythmTrack", true, false).text.contains("settimo"), "chapter 07 comes before the extra tracks")
	a.shift_rhythm_pick(6)
	for id in CHARTS:
		a.start_minigame("rhythm", id)
		check(a.page == "minigame" and is_instance_valid(a.minigame) and a.minigame.is_inside_tree(), "rhythm %s opens" % id)
	check(root.content_scale_size == Vector2i(720, 1280) and a.minigame.top_level, "rhythm turns the screen to portrait")
	var rm = a.minigame
	check(rm.stage.get_node("Cover").get_index() > rm.canvas.get_index(), "the rival's cover is drawn above the notes")
	check(rm.stage.size.x == 720.0 and rm.hit_y > 900.0, "portrait board: 720 wide, hit line low on the screen")
	a.cycle_rhythm_level()
	check(a.rhythm_level == 2 and a.layer.find_child("RhythmLevel", true, false).text.contains("Egoist"), "menu switches the rhythm level")
	a.start_minigame("rhythm", "ch01_varchi")
	check(a.minigame.level == 2, "rhythm starts at the chosen level")
	a.cycle_rhythm_level()
	check(a.rhythm_level == 3 and a.layer.find_child("RhythmLevel", true, false).text.contains("World Class"), "menu reaches the World Class level")
	a.start_minigame("rhythm", "ch05_tunnel")
	check(a.minigame.level == 3 and a.minigame.window() < 0.1 and a.minigame.PRESSURE_LIMIT[3] == 4, "World Class: narrowest window, 4 errors allowed")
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
	check(root.content_scale_size == Vector2i(1280, 720), "leaving the rhythm turns the game back to landscape")
	a.rhythm_board(3, 1)
	check(a.page == "rhythm_board" and a.layer.find_child("BoardRank0", true, false) != null and a.layer.find_child("BoardTrack16", true, false) != null, "leaderboard lists 13 story tracks + 4 extra and the run just played")
	var last_row: Control = a.layer.find_child("BoardTrack16", true, false)
	check(last_row.position.y + last_row.size.y <= 700.0, "the 17 tracks fit the leaderboard")
	check(a.board_best("ch03_cambi", 1) > 0 and a.layer.find_child("BoardLevel3", true, false) != null, "leaderboard reads the saved scores per level")
	a.rhythm_board(3, 2)
	check(a.layer.find_child("BoardRank0", true, false) == null, "empty level shows no runs")
	a.play_from_board(3, 0)
	check(a.page == "minigame" and a.minigame.level == 0 and a.minigame.chart.id == "ch03_cambi", "board starts the selected track and level")
	a.minigame.exit_requested.emit()
	await process_frame
	check(a.page == "rhythm_board", "exit returns to the leaderboard")
	a.settings()
	var lat: int = a.latency_ms
	a.set_latency(10)
	check(a.page == "settings" and a.latency_ms == lat + 10 and a.layer.find_child("OptLatency", true, false).text == "%+d ms" % (lat + 10), "settings calibrate audio latency")
	a.set_latency(-10)
	var lvl: int = a.rhythm_level
	a.set_rhythm_level()
	check(a.rhythm_level == (lvl + 1) % 4 and a.layer.find_child("OptLevel", true, false) != null, "settings cycle the rhythm level")
	a.rhythm_level = lvl
	a.save_prefs()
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
