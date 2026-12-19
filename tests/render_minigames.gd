extends SceneTree
# Controlled captures of the Minigiochi menu and rhythm (clock stepped by the script).
var count := 0

func _initialize():
	call_deferred("run")

func run():
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-minigames"))
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://ci_minigames_"
	root.add_child(a)
	a.score.enabled = false
	a.slow = true
	a.minigames()
	await shot("01_menu")
	a.start_minigame("rhythm", "ch03_cambi")
	var r = a.minigame
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	r.preview_left = 2.4
	r.cover.queue_redraw()
	await shot("16_rhythm_preview_first_series")
	r.preview_left = 0.0
	play_until(r, r.phases[1].t + 0.3)
	await shot("02_rhythm_phase_banner")
	r.paused = true
	r.resume_left = 2.5
	r.cover.queue_redraw()
	await shot("17_rhythm_resume_countdown")
	r.resume_now()
	var sl: Dictionary = {}
	for n in r.notes:
		if n.type == "slide" and n.t > r.t: sl = n; break
	play_until(r, sl.ts - 0.08)
	await shot("03_rhythm_slide")
	play_until(r, r.phases[2].t + 5.2)
	await shot("12_rhythm_fouls")
	play_until(r, r.phases[3].t + 4.2)
	await shot("15_rhythm_doubles")
	play_until(r, r.phases[4].t + 4.6)
	await shot("13_rhythm_wall")
	play_until(r, r.phases[5].t + 3.3)
	await shot("08_rhythm_finale_flow")
	a.rhythm_level = 3
	a.start_minigame("rhythm", "ch01_varchi")
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	var late: Dictionary = {}
	for n in r.notes:
		if n.late: late = n; break
	play_until(r, late.t - r.scroll_at(late.t) * 0.3)
	await shot("09_rhythm_ch01_marking_world_class")
	play_until(r, r.phases[3].t + 5.0)
	await shot("14_rhythm_chains_boss")
	play_until(r, r.phases[5].t + 9.0)
	await shot("10_rhythm_ch01_finale_all")
	a.rhythm_level = 1
	a.start_minigame("rhythm", "ch05_tunnel")
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	var covered: Dictionary = {}
	for n in r.notes:
		if n.late: covered = n; break
	play_until(r, covered.t - r.scroll_at(covered.t) * 0.5)
	await shot("11_rhythm_covered_column")
	# V9.15 extra tracks: menu, leaderboard and the hardest one at World Class
	a.rhythm_pick = a.RHYTHM_CHARTS.find("x4_ego_assoluto")
	a.minigames()
	await shot("18_extra_menu")
	a.rhythm_board(a.rhythm_pick, 1)
	await shot("19_extra_board")
	a.rhythm_level = 3
	a.start_minigame("rhythm", "x4_ego_assoluto")
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	play_until(r, r.phases[3].t + 6.0)
	await shot("20_extra_ego_assoluto_world_class")
	# V9.17 endless mode and two-player duel
	a.rhythm_level = 1
	a.minigames()
	await shot("21_menu_endless_duel")
	a.start_endless()
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
	if r.player != null: r.player.stop()
	r.preview_left = 2.4
	r.cover.queue_redraw()
	await shot("22_endless_rules")
	r.preview_left = 0.0
	play_endless(r, 200.0)
	await shot("23_endless_stage_speed")
	var next_tile: Dictionary = {}
	for n in r.notes:
		if n.state == "wait" and (next_tile.is_empty() or n.t < next_tile.t): next_tile = n
	r.advance(next_tile.t + 0.4 - r.t)
	r.rename_run("Gabri")
	r.find_child("PlayerName", true, false).text = "Gabri"
	await shot("24_endless_game_over")
	a.endless_board()
	await shot("25_endless_board")
	a.duel_menu()
	await shot("26_duel_menu")
	a.start_versus(1)
	var d = a.minigame
	d.set_process(false)
	d.use_audio = false
	d.countdown = 0.0
	if d.player != null: d.player.stop()
	duel_until(d, 40.0)
	await shot("27_duel_split_screen")
	duel_until(d, d.song_length() + 0.5)
	await shot("28_duel_result")
	a.start_minigame("rhythm", "ch05_tunnel")
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	play_until(r, r.song_length() + 0.2)
	await shot("07_rhythm_result")
	print("PASS captured %d minigame screenshots" % count)
	quit(0)

# Plays perfectly (skipping one note in nine, for a realistic run) up to a time.
func play_until(r, time: float, skip: int = 9) -> void:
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
		if e[0] > r.t: r.advance(e[0] - r.t)
		r.play_event(e)
	if time > r.t and not r.done: r.advance(time - r.t)

# Endless: perfect thumbs up to a time (tiles are generated on the way).
func play_endless(r, until: float) -> void:
	while not r.done and r.t < until:
		var next: Dictionary = {}
		for n in r.notes:
			if n.state == "wait" and (next.is_empty() or n.t < next.t): next = n
		if next.is_empty() or next.t > until:
			r.advance(until - r.t)
			return
		if next.t > r.t: r.advance(next.t - r.t)
		var lanes: Array = []
		for n in r.notes:
			if n.state == "wait" and absf(n.t - next.t) < 0.001: lanes.append(n.side)
		for lane in lanes: r.press(lane)
		r.advance(0.02)
		for lane in lanes: r.release(lane)

# Duel: player 1 plays every tile, player 2 skips one in seven.
func duel_until(d, until: float) -> void:
	var k := 0
	for e in d.players[0].perfect_events():
		if e[0] > until: break
		if e[0] < d.t: continue
		if e[0] > d.t: d.advance(e[0] - d.t)
		if d.done: return
		k += 1
		if int(e[1]) == 0:
			d.press(0, e[2])
			if k % 7 != 0: d.press(1, e[2])
		elif int(e[1]) == 1:
			d.release(0, e[2])
			d.release(1, e[2])
	if until > d.t and not d.done: d.advance(until - d.t)

func shot(title: String):
	# the rhythm turns the window to portrait, the rest of the game is landscape
	var want := Vector2i(720, 1280) if root.content_scale_size.x == 720 else Vector2i(1280, 720)
	if root.size != want:
		root.size = want
		for i in 3: await process_frame
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.save_png("res://ci-minigames/" + title + ".png") != OK:
		push_error("Missing minigame frame")
		quit(1)
	count += 1
