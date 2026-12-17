extends SceneTree
# Controlled captures of the Minigiochi menu, rhythm and QTE (clock stepped by the script).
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
	if r.player != null: r.player.stop()
	play_until(r, r.phases[1].t + 0.3)
	await shot("02_rhythm_phase_banner")
	play_until(r, r.phases[2].t + 5.2)
	await shot("12_rhythm_fouls")
	play_until(r, r.phases[4].t + 4.6)
	await shot("03_rhythm_swipe_phase")
	play_until(r, r.phases[5].t + 4.4)
	await shot("13_rhythm_wall")
	play_until(r, r.phases[7].t + 3.3)
	await shot("08_rhythm_finale_flow")
	a.rhythm_level = 3
	a.start_minigame("rhythm", "ch01_varchi")
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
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
	if r.player != null: r.player.stop()
	for k in r.phases.size():
		if r.phases[k].invert:
			play_until(r, r.phases[k].t + 4.0)
			break
	await shot("11_rhythm_inversion")
	a.start_minigame("qte", "ch05_decisivo")
	var q = a.minigame
	q.set_process(false)
	q.advance(1.1)
	await shot("04_qte_read")
	q.choose(q.best_options(q.moments[0])[0])
	await shot("05_qte_feedback")
	a.start_minigame("qte", "ch06_kaiser")
	q = a.minigame
	q.set_process(false)
	q.advance(float(q.moments[0].real_at) + 0.1)
	await shot("06_qte_kaiser")
	a.start_minigame("rhythm", "ch05_tunnel")
	r = a.minigame
	r.set_process(false)
	r.use_audio = false
	if r.player != null: r.player.stop()
	play_until(r, r.song_length() + 0.2)
	await shot("07_rhythm_result")
	print("PASS captured %d minigame screenshots" % count)
	quit(0)

# Plays perfectly (skipping one note in nine, for a realistic run) up to a time.
func play_until(r, time: float) -> void:
	var events: Array = []
	var k := 0
	for n in r.notes:
		k += 1
		if n.state != "wait" or n.type == "fake" or n.type == "foul" or k % 9 == 0: continue
		if n.t > time: break
		var thumb: int = r.thumb_for(n.side, n.t)
		if n.type == "swipe": events.append([n.t, 2, thumb])
		else:
			events.append([n.t, 0, thumb])
			var up: float = n.t + (n.len if n.type in ["hold", "drib", "charge"] else 0.03)
			if up <= time: events.append([up, 1, thumb])
	events.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] == 1 and b[1] != 1))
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
	if pic == null or pic.is_empty() or pic.save_png("res://ci-minigames/" + title + ".png") != OK:
		push_error("Missing minigame frame")
		quit(1)
	count += 1
