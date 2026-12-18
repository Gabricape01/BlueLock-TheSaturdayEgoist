extends SceneTree
# Controlled captures of the story played as Rhythm: briefing, tracks of
# several chapters, the two-star gate, the result with stars and the Ego
# abilities. The rhythm clock is stepped by the script.
var count := 0

func _initialize():
	call_deferred("run")

func story_at(a, ch: int, stage: String) -> void:
	a.remove_minigame()
	a.state = a.initial_state()
	a.state.ch = ch
	a.state.part = 2
	a.state.line = a.chapter().scenes[2].lines.size()
	a.state.stage = stage
	a.state.xp = 150 if ch >= 5 else 60
	a.state.flags["u20_intro_seen"] = true
	a.state.flags["ego"] = ["meta", "vita"] if ch >= 5 else ["vita"]

func next_of(r, type: String) -> Dictionary:
	for n in r.notes:
		if n.type == type and n.t > r.t: return n
	return {}

func open_track(a, phase: int):
	a.play_task()
	var r = a.minigame
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	play_until(r, r.phases[mini(phase, r.phases.size() - 1)].t + 2.0)
	return r

func run():
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-story-minigames"))
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://ci_story_minigames_%d_" % Time.get_ticks_usec()
	root.add_child(a)
	a.score.enabled = false
	a.slow = true
	story_at(a, 1, "brief")
	a.route()
	await shot("01_briefing_ch01")
	a.state.stage = "play"
	var r = open_track(a, 1)
	await shot("02_story_rhythm_ch01")
	r.complete()
	await shot("03_gate_two_stars")
	r.restart()
	r.set_process(false)
	r.use_audio = false
	r.preview_left = 0.0
	if r.player != null: r.player.stop()
	r.autoplay()
	await shot("04_story_rhythm_continue")
	a.rhythm_continue()
	for i in 3: await process_frame
	a.chapter1_result(a.chapter().post_vn.win.size() - 1)
	await shot("05_result_stars_xp")
	story_at(a, 5, "brief")
	a.ego_screen()
	await shot("06_ego_abilities")
	a.briefing()
	await shot("07_briefing_ch05")
	story_at(a, 2, "play")
	var dr = open_track(a, 1)
	var d: Dictionary = next_of(dr, "slide")
	play_until(dr, d.ts - 0.1)
	await shot("08_ch02_slide")
	a.minigame.toggle_pause()
	await shot("12_pause_objectives")
	a.minigame.toggle_pause()
	var c: Dictionary = next_of(dr, "charge")
	play_until(dr, c.t + c.len - 0.05)
	await shot("13_ch02_charged_shot")
	story_at(a, 4, "play")
	open_track(a, 1)
	await shot("09_ch04_blind_side")
	story_at(a, 6, "play")
	a.state.flags["nel_duel"] = true
	open_track(a, 2)
	await shot("10_ch06_kaiser_boss")
	story_at(a, 7, "final")
	a.state.flags["ego"] = []
	open_track(a, 3)
	await shot("11_ch07_world_class")
	print("PASS story minigame captures: %d" % count)
	a.queue_free()
	await create_timer(0.2).timeout
	quit()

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

func shot(title: String):
	# the rhythm turns the window to portrait, the rest of the game is landscape
	var want := Vector2i(720, 1280) if root.content_scale_size.x == 720 else Vector2i(1280, 720)
	if root.size != want:
		root.size = want
		for i in 3: await process_frame
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.save_png("res://ci-story-minigames/" + title + ".png") != OK:
		push_error("Missing story minigame frame")
		quit(1)
	count += 1
