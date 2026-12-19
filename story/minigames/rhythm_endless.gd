extends "res://story/minigames/rhythm.gd"
# Endless Rhythm mode (V9.17, Minigiochi only). Same board, same timing windows
# (Normale) and same scoring as the tracks, but the tiles never end: rows are
# generated a few seconds ahead from a seeded random generator. Only tap and
# double tiles, never more than two tiles in a row (two thumbs at most).
# The board speeds up all the time (lane time from START_SCROLL towards
# MIN_SCROLL, never reaching it) and every STAGE_BEATS beats a new stage packs
# denser rows, more doubles and harder patterns. The FIRST mistake ends the
# run: a missed tile or a touch on an empty column. The score is the number of
# tiles hit; the top RUNS_KEPT runs with a player name are saved in board_path
# (section "endless"). The music is one seamless loop (tools/minigames/gen_endless.py).

const ENDLESS_ID := "xinf_infinito"
const ENDLESS_BPM := 140.0
const LOOP_BEATS := 128.0
const START_BEAT := 8.0
const STAGE_BEATS := 32.0
const PHRASE_BEATS := 8.0
const AHEAD := 6.0
# Lane time (seconds from the top of the lane to the hit line):
# MIN_SCROLL + (START_SCROLL - MIN_SCROLL) * exp(-time / SPEED_T).
const START_SCROLL := 1.35
const SPEED_T := 150.0
const RUNS_KEPT := 10
const NAME_MAX := 14
const PAIRS := [[0, 2], [1, 3], [0, 3], [1, 2], [0, 1], [2, 3]]

var rng := RandomNumberGenerator.new()
var seed_value := -1
var gen_beat := START_BEAT
var gen_prev: Array = []
var tiles := 0
var loops := 0
var last_pos := 0.0
var shown_stage := 0
var end_reason := ""
var player_name := ""
var name_box: LineEdit

static func endless_chart() -> Dictionary:
	return {
		"id": ENDLESS_ID, "title": "Infinito", "place": "stadio", "tint": "60ecff", "rival": "",
		"bpm": ENDLESS_BPM, "music": "res://story/minigames/music/%s.ogg" % ENDLESS_ID,
		"lead_in": 0.0, "offset": 0.0, "row": 0.5, "duel_label": "Distanza",
		"phases": [{"b": 0.0, "name": "Infinito", "intro": "Un errore e la corsa finisce.", "scroll": START_SCROLL}],
		"notes": [],
	}

func setup_endless(latency_ms: float = 0.0, run_seed: int = -1) -> void:
	seed_value = run_seed
	setup(endless_chart(), false, latency_ms, 1)

# Always the endless chart at Normale: every run is judged the same way, so the
# records can be compared.
func setup(_data: Dictionary, _assisted: bool = false, latency_ms: float = 0.0, _lvl: int = -1) -> void:
	super.setup(endless_chart(), false, latency_ms, 1)
	pressure_on = true
	if seed_value >= 0: rng.seed = seed_value
	else: rng.randomize()
	gen_beat = START_BEAT
	gen_prev = []
	tiles = 0
	loops = 0
	last_pos = 0.0
	shown_stage = 0
	end_reason = ""
	stats["tiles"] = 0
	stats["time"] = 0.0
	stats["stage"] = 1
	stats["speed"] = 1.0
	generate_until(AHEAD)

func _ready() -> void:
	super._ready()
	if player != null and player.stream is AudioStreamOggVorbis:
		(player.stream as AudioStreamOggVorbis).loop = true

# ---------------- speed ----------------
func scroll_at(time: float) -> float:
	return MIN_SCROLL + (START_SCROLL - MIN_SCROLL) * exp(-maxf(0.0, time) / SPEED_T)

# Integral of 1 / scroll_at: the board position in lanes.
func lane_pos(time: float) -> float:
	var a := MIN_SCROLL
	var b := START_SCROLL - MIN_SCROLL
	if time <= 0.0: return time / START_SCROLL
	return time / a + SPEED_T / a * log((a + b * exp(-time / SPEED_T)) / (a + b))

func speed_factor(time: float) -> float:
	return START_SCROLL / scroll_at(time)

func song_length() -> float:
	return 1.0e9

func loop_length() -> float:
	return LOOP_BEATS * spb

# Stage 1, 2, 3... of a moment of the run (one every STAGE_BEATS beats).
func stage_at_beat(b: float) -> int:
	return 1 + maxi(0, floori((b - START_BEAT) / STAGE_BEATS))

func stage_at(time: float) -> int:
	return stage_at_beat(time / spb)

# ---------------- generator ----------------
func generate_until(time: float) -> void:
	while beat_time(gen_beat) < time: gen_phrase()

func double_chance(lv: int) -> float:
	return 0.0 if lv < 3 else minf(0.3, 0.05 * (lv - 2) + 0.05)

# One phrase of PHRASE_BEATS beats: a step (1 or 1/2 beat) and a pattern.
func gen_phrase() -> void:
	var lv := stage_at_beat(gen_beat)
	var step := 1.0
	if lv == 2: step = 0.5 if rng.randf() < 0.5 else 1.0
	elif lv >= 3: step = 0.5 if lv >= 4 or rng.randf() < 0.8 else 1.0
	var kinds := ["walk"]
	if lv >= 2: kinds.append("stairs")
	if lv >= 4: kinds.append_array(["jumps", "stairs"])
	if lv >= 5: kinds.append("trill")
	if lv >= 6: kinds.append("doubles")
	if lv >= 8: kinds.append_array(["doubles", "jumps"])
	var kind: String = kinds[rng.randi() % kinds.size()]
	var rows := int(PHRASE_BEATS / step)
	var start := rng.randi() % LANES
	var dir := 1 if rng.randf() < 0.5 else -1
	var pair: Array = PAIRS[rng.randi() % 3]
	var pd := double_chance(lv)
	var group: int = rng.randi() % 3
	for k in rows:
		var lanes: Array = []
		match kind:
			"stairs":
				var cyc := (start + dir * k) % 6
				if cyc < 0: cyc += 6
				lanes = [cyc if cyc < 4 else 6 - cyc]
			"jumps":
				if k % 4 == 0 and k > 0: pair = PAIRS[rng.randi() % 3]
				lanes = [pair[k % 2]]
			"trill":
				var low := clampi(start, 0, 2)
				lanes = [low + (k % 2)]
			"doubles":
				lanes = (PAIRS[group * 2 + (k >> 1) % 2] as Array).duplicate() if k % 2 == 0 else [pick_lane()]
			_:
				lanes = [pick_lane()]
		if lanes.size() == 1 and kind != "doubles" and gen_prev.size() < 2 and rng.randf() < pd:
			var other := rng.randi() % (LANES - 1)
			if other >= lanes[0]: other += 1
			lanes.append(other)
		add_row(gen_beat + k * step, lanes, step)
	gen_beat += PHRASE_BEATS

func pick_lane() -> int:
	var prev: int = gen_prev[0] if gen_prev.size() == 1 else -1
	var lane := rng.randi() % (LANES - 1)
	if prev >= 0 and lane >= prev: lane += 1
	elif prev < 0: lane = rng.randi() % LANES
	return lane

func add_row(beat: float, lanes: Array, step: float) -> void:
	var kind := "double" if lanes.size() == 2 else "tap"
	for lane in lanes:
		var at := beat_time(beat)
		notes.append({
			"t": at, "side": lane, "type": kind, "len": 0.0, "state": "wait", "grade": "",
			"late": false, "chain": -1, "jump": false, "from": lane, "to": lane, "ts": at,
			"cur": lane, "moved": false, "series": -1, "first": false, "row": step * spb,
			"pending": false, "dur": step * spb, "lead": 0.0, "beat": beat,
		})
	gen_prev = lanes.duplicate()

# Judged tiles well past the hit line leave the list (it never grows).
func prune(now: float) -> void:
	notes = notes.filter(func(n): return n.state in ["wait", "holding", "charging"] or n.t + float(n.dur) > now - 2.5)

# ---------------- clock ----------------
func advance(dt: float) -> void:
	if done or paused: return
	var now := t - latency
	prune(now)
	generate_until(now + dt + AHEAD)
	super.advance(dt)
	if done: return
	now = t - latency
	var lv := stage_at(now)
	if lv > shown_stage and now >= beat_time(START_BEAT):
		if lv > 1: show_banner("LIVELLO %d" % lv, "Più veloce: ×%s. Righe più fitte." % speed_text(speed_factor(now)))
		shown_stage = lv
		style_pills()

# The music loops: count the laps so the clock keeps running.
func heard_time() -> float:
	if not use_audio or player == null or not player.playing: return NAN
	var pos := player.get_playback_position()
	if pos < last_pos - loop_length() * 0.5: loops += 1
	last_pos = pos
	return loops * loop_length() + pos + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()

func start_preview() -> void:
	loops = 0
	last_pos = 0.0
	super.start_preview()

static func speed_text(f: float) -> String:
	return ("%.1f" % f).replace(".", ",")

static func time_text(seconds: float) -> String:
	var s := maxi(0, int(seconds))
	return "%d:%02d" % [s / 60, s % 60]

# ---------------- rules ----------------
func build() -> void:
	super.build()
	var tag := find_child("LevelTag", true, false)
	if tag is Label: tag.text = "MODALITÀ INFINITA"
	if is_instance_valid(duel_caption): duel_caption.text = "Un errore e la corsa finisce"

func style_pills() -> void:
	super.style_pills()
	if not pills.is_empty() and is_instance_valid(pills[0]): pills[0].text = "LIVELLO %d" % maxi(1, shown_stage)

func announce(_p: int) -> void:
	style_pills()
	show_banner("MODALITÀ INFINITA", "Solo tessere da toccare. Sempre più veloce. Al primo errore la corsa finisce.")

func show_banner(title: String, sub: String) -> void:
	if not is_instance_valid(banner): return
	banner.text = title
	banner_sub.text = sub
	for item in [banner, banner_sub, banner_bg]: item.modulate.a = 1.0
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_interval(1.8)
		tw.tween_property(banner, "modulate:a", 0.0, 0.4)
		tw.parallel().tween_property(banner_sub, "modulate:a", 0.0, 0.4)
		tw.parallel().tween_property(banner_bg, "modulate:a", 0.0, 0.4)

func success(text: String, color: Color, base: int) -> void:
	tiles += 1
	stats.tiles = tiles
	super.success(text, color, base)

func show_grade(text: String, color: Color) -> void:
	super.show_grade(text, color)
	if is_instance_valid(score_label): score_label.text = str(tiles)

# No second chance: the first mistake ends the run.
func fail(text: String) -> void:
	if done: return
	stats.miss += 1
	stats.combo = 0
	end_reason = text
	show_grade(text, RED)
	show_plus("")
	pose(grise, "surprised")
	knocked = true
	stats.knocked = true
	complete()

func pressure_limit() -> int:
	return 1

func objectives_text() -> String:
	var now := t - latency
	var best := best_tiles(board_path)
	return "MODALITÀ INFINITA\nTessere %d   ·   Livello %d   ·   Velocità ×%s\nRecord %s\nUn errore e la corsa finisce." % [tiles, stage_at(now), speed_text(speed_factor(now)), str(best) if best > 0 else "—"]

func complete() -> void:
	if done: return
	done = true
	running = false
	if player != null: player.stop()
	var now := t - latency
	stats.tiles = tiles
	stats.score = points
	stats.time = maxf(0.0, now - beat_time(START_BEAT))
	stats.stage = stage_at(now)
	stats.speed = snappedf(speed_factor(now), 0.01)
	stats.reason = end_reason
	stats.stars = 0
	save_board(0)
	for l in [grade_label, combo_label, plus_label, banner, banner_sub]:
		if is_instance_valid(l): l.text = ""
	if is_instance_valid(banner_bg): banner_bg.modulate.a = 0.0
	show_end(0)
	finished.emit(false, 0, stats)

# ---------------- records ----------------
static func load_runs(path: String) -> Array:
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK: return []
	var runs = cfg.get_value("endless", "runs", [])
	return runs if runs is Array else []

static func best_tiles(path: String) -> int:
	var runs := load_runs(path)
	return int(runs[0].get("tiles", 0)) if not runs.is_empty() and runs[0] is Dictionary else 0

static func last_name(path: String) -> String:
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK: return ""
	return str(cfg.get_value("endless", "name", ""))

static func better(a: Dictionary, b: Dictionary) -> bool:
	if int(a.get("tiles", 0)) != int(b.get("tiles", 0)): return int(a.get("tiles", 0)) > int(b.get("tiles", 0))
	return int(a.get("points", 0)) > int(b.get("points", 0))

func save_board(_stars: int) -> void:
	board = load_runs(board_path)
	board_rank = -1
	if board_path == "": return
	if player_name == "": player_name = last_name(board_path)
	var run_id := Time.get_ticks_usec()
	board.append({"tiles": tiles, "points": points, "time": snappedf(stats.time, 0.1), "stage": stats.stage, "speed": stats.speed,
		"name": player_name, "date": Time.get_date_string_from_system(), "run": run_id})
	board.sort_custom(better)
	board = board.slice(0, RUNS_KEPT)
	for k in board.size():
		if int(board[k].get("run", 0)) == run_id: board_rank = k
	write_board()

func write_board() -> void:
	var cfg := ConfigFile.new()
	cfg.load(board_path)
	cfg.set_value("endless", "runs", board)
	cfg.set_value("endless", "name", player_name)
	cfg.save(board_path)

# The name typed on the end panel goes on this run (and is kept for the next).
func rename_run(text: String) -> void:
	player_name = text.strip_edges().left(NAME_MAX)
	if board_rank >= 0 and board_rank < board.size():
		board[board_rank]["name"] = player_name
		var row := find_child("Run%d" % board_rank, true, false)
		if row is Label: row.text = run_line(board_rank, board[board_rank])
	if board_path != "": write_board()

static func run_line(k: int, e: Dictionary) -> String:
	var who := str(e.get("name", ""))
	return "%d.  %s   %d tessere   %s   ×%s" % [k + 1, who if who != "" else "—", int(e.get("tiles", 0)), time_text(float(e.get("time", 0.0))), speed_text(float(e.get("speed", 1.0)))]

func show_end(_stars: int) -> void:
	if not is_inside_tree() or not is_instance_valid(stage): return
	if is_instance_valid(end_panel): end_panel.queue_free()
	end_panel = panel(Vector2(660, 1000))
	var title := label("FINE CORSA", 30, 20, 600, 64, 40, RED, end_panel)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Art.headline(title)
	var why := label(str(stats.get("reason", "")), 30, 82, 600, 34, 20, PALE, end_panel)
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var big := label("%d" % tiles, 30, 116, 600, 90, 76, Color.WHITE, end_panel)
	big.name = "Tiles"
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("TESSERE", 30, 202, 600, 30, 20, CYAN, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Tempo %s   ·   Livello %d   ·   Velocità ×%s   ·   Punti %s" % [time_text(stats.time), int(stats.stage), speed_text(float(stats.speed)), format_points(points)], 30, 238, 600, 30, 17, Color.WHITE, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var y := 284.0
	if board_rank == 0:
		var rec := label("NUOVO RECORD!", 30, y, 600, 40, 30, GOLD, end_panel)
		rec.name = "NewRecord"
		rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Art.headline(rec)
	elif board_rank > 0:
		label("%d° in classifica" % (board_rank + 1), 30, y, 600, 40, 24, GOLD, end_panel).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	y += 50.0
	if board_rank >= 0 and board_path != "":
		label("Nome", 60, y, 100, 50, 20, PALE, end_panel)
		name_box = LineEdit.new()
		name_box.name = "PlayerName"
		name_box.position = Vector2(160, y)
		name_box.size = Vector2(440, 50)
		name_box.max_length = NAME_MAX
		name_box.placeholder_text = "Scrivi il tuo nome"
		name_box.text = player_name
		name_box.add_theme_font_size_override("font_size", 22)
		name_box.text_changed.connect(rename_run)
		end_panel.add_child(name_box)
	y += 64.0
	if board_path != "":
		label("CLASSIFICA INFINITO", 60, y, 540, 28, 16, CYAN, end_panel)
		for k in board.size():
			var row := label(run_line(k, board[k]), 60, y + 32 + k * 34, 560, 32, 18, GOLD if k == board_rank else Color.WHITE, end_panel)
			row.name = "Run%d" % k
	button("Riprova", 60, 820, 540, restart, end_panel, true).name = "Retry"
	button("Menu minigiochi", 60, 900, 540, func(): exit_requested.emit(), end_panel).name = "Exit"

# Before the run: the rules instead of the first series.
func paint_preview() -> void:
	var font := ThemeDB.fallback_font
	cover.draw_rect(Rect2(0, LANE_TOP, W, H - LANE_TOP), Color(0.01, 0.03, 0.07, 0.86))
	cover.draw_string(font, Vector2(0, LANE_TOP + 110), "MODALITÀ INFINITA", HORIZONTAL_ALIGNMENT_CENTER, W, 46, GOLD)
	var lines := ["Solo tessere da toccare, al massimo due insieme.", "Le tessere non finiscono mai.", "Si va sempre più veloci, righe sempre più fitte.", "UN ERRORE E LA CORSA FINISCE:", "tessera mancata o tocco a vuoto."]
	for k in lines.size():
		cover.draw_string(font, Vector2(0, LANE_TOP + 200 + k * 48), lines[k], HORIZONTAL_ALIGNMENT_CENTER, W, 26, RED if k >= 3 else Color.WHITE)
	var best := best_tiles(board_path)
	cover.draw_string(font, Vector2(0, LANE_TOP + 480), "Record: %s tessere" % (str(best) if best > 0 else "—"), HORIZONTAL_ALIGNMENT_CENTER, W, 30, CYAN)
	cover.draw_string(font, Vector2(0, H - 60), "Si parte tra %d" % int(ceil(preview_left)), HORIZONTAL_ALIGNMENT_CENTER, W, 30, CYAN)
