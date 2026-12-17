extends SceneTree
# Controlled captures of the minigames inside the campaign: briefing, Rhythm
# warm-up, its end panel, the Ego Striker finisher and the result with stars.
# The rhythm clock is stepped by the script; the finisher result is forced.
var count := 0

func _initialize():
	call_deferred("run")

func run():
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-story-minigames"))
	var a = load("res://story/Adventure.tscn").instantiate()
	a.prefix = "user://ci_story_minigames_%d_" % Time.get_ticks_usec()
	root.add_child(a)
	a.score.enabled = false
	a.slow = true
	a.state = a.initial_state()
	a.state.ch = 1
	a.state.part = 2
	a.state.line = a.chapter().scenes[2].lines.size()
	a.state.stage = "brief"
	a.route()
	await shot("01_briefing_ch01")
	a.begin()
	var r = a.minigame
	r.set_process(false)
	r.use_audio = false
	if r.player != null: r.player.stop()
	play_until(r, r.phases[1].t + 2.0)
	await shot("02_story_rhythm_ch01")
	play_until(r, r.notes.back().t + 1.0)
	r.complete()
	await shot("03_story_rhythm_continue")
	a.rhythm_continue()
	await shot("04_story_striker_card")
	var g = a.field
	g.hero_hud.show_result(true, "PROVA SUPERATA", [true, true, false], "2 stelle su 3", 2, true)
	g.hero_hud.result_next.text = "Continua →"
	await shot("05_story_striker_result")
	g.hero_state = "result"
	g.story_hero_stars = 2
	g.hero_next()
	for i in 3: await process_frame
	a.chapter1_result(a.chapter().post_vn.win.size() - 1)
	await shot("06_result_stars_xp")
	a.state.ch = 5
	a.state.stage = "brief"
	a.route()
	await shot("07_briefing_ch05")
	print("PASS story minigame captures: %d" % count)
	a.queue_free()
	await create_timer(0.2).timeout
	quit()

func play_until(r, time: float) -> void:
	var events: Array = []
	var k := 0
	for n in r.notes:
		k += 1
		if n.state != "wait" or n.type == "fake" or k % 9 == 0: continue
		if n.t > time: break
		var thumb: int = r.thumb_for(n.side, n.t)
		if n.type == "swipe": events.append([n.t, 2, thumb])
		else:
			events.append([n.t, 0, thumb])
			var up: float = n.t + (n.len if n.type == "hold" else 0.03)
			if up <= time: events.append([up, 1, thumb])
	events.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] == 1 and y[1] != 1))
	for e in events:
		if e[0] > r.t: r.advance(e[0] - r.t)
		if e[1] == 0: r.press(e[2])
		elif e[1] == 2: r.swipe(e[2])
		else: r.release(e[2])
	if time > r.t: r.advance(time - r.t)

func shot(title: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.save_png("res://ci-story-minigames/" + title + ".png") != OK:
		push_error("Missing story minigame frame")
		quit(1)
	count += 1
