extends SceneTree
# Controlled captures of the experimental rhythm match (clock stepped by the script).
const OUT := "res://ci-rhythm-match/"
var count := 0

func _initialize():
	call_deferred("run")

func run():
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://ci_match_"
	root.add_child(a)
	a.score.enabled = false
	a.slow = true
	a.minigames()
	await shot("01_minigames_entry")
	a.match_menu()
	await shot("02_match_menu")
	a.start_match(0)
	var m = quiet(a.minigame)
	play_until(m, m.actions[0].start + (m.actions[0].end - m.actions[0].start) * 0.6, 0)
	await shot("03_attack_live")
	play_until(m, m.actions[0].end + 0.25, 0)
	await shot("04_goal")
	play_until(m, m.actions[1].end + 0.25, 3)  # sloppy defence
	await shot("05_defence_result")
	play_until(m, m.actions[3].start + 1.0, 0)
	await shot("06_next_actions")
	m.pressure_on = false
	play_until(m, m.song_length() + 0.2, 0)
	await shot("07_result")
	# Controlled demo of a draw: before the last action the score is set so
	# that the skipped final defence levels it, then the real shoot-out runs.
	a.start_match(1)
	m = quiet(a.minigame)
	m.pressure_on = false
	play_until(m, m.actions[-2].start - 0.6, 0)
	while m.action_index < m.actions.size() - 2: m.advance(0.05)
	var conceded := 0
	for i in range(m.action_index, m.actions.size()):
		if m.actions[i].role == "defend": conceded += 1
	m.goals[0] = 2 + conceded
	m.goals[1] = 2
	m.advance(m.song_length() + 0.2 - m.t)
	if not m.penalties:
		push_error("controlled draw did not reach penalties")
		quit(1)
		return
	var kick: Dictionary = m.pens[-1]
	m.advance(kick.note.t - 0.5 - m.t)
	await shot("08_penalty_ready")
	m.advance(0.5)
	m.press(m.thumb_for(kick.note.side, kick.note.t))
	m.release(m.thumb_for(kick.note.side, kick.note.t))
	m.advance(0.1)
	await shot("09_penalty_goal")
	print("PASS captured %d rhythm match screenshots" % count)
	quit(0)

func quiet(m):
	m.set_process(false)
	m.use_audio = false
	m.preview_left = 0.0
	if m.player != null: m.player.stop()
	return m

# Plays perfectly up to a time, skipping one note in `skip` (0 = none).
func play_until(r, time: float, skip: int = 0) -> void:
	var events: Array = []
	var k := 0
	for n in r.notes:
		k += 1
		if n.state != "wait" or n.type == "foul" or (skip > 0 and k % skip == 0): continue
		if n.t > time: break
		events.append([n.t, 0, n.side, -1])
		if n.type == "slide":
			if n.ts <= time: events.append([n.ts, 3, n.side, n.to])
			if n.t + n.len <= time: events.append([n.t + n.len, 1, n.to, -1])
		else:
			var up: float = n.t + (n.len if n.type in r.LONG else 0.03)
			if up <= time: events.append([up, 1, n.side, -1])
	events.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] == 1 and y[1] != 1))
	for e in events:
		if r.done: return
		if e[0] > r.t: step(r, e[0])
		r.play_event(e)
	if time > r.t and not r.done: step(r, time)

func step(r, time: float) -> void:
	var k: float = r.speed() if r.second_half and not r.penalties else 1.0
	r.advance((time - r.t) / k)

func shot(title: String):
	# the rhythm turns the window to portrait, the rest of the game is landscape
	var want := Vector2i(720, 1280) if root.content_scale_size.x == 720 else Vector2i(1280, 720)
	if root.size != want:
		root.size = want
		for i in 3: await process_frame
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.save_png(OUT + title + ".png") != OK:
		push_error("Missing rhythm match frame")
		quit(1)
	count += 1
