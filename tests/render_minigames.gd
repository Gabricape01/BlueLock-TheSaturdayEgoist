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
	for i in 6:
		var n: Dictionary = r.notes[i]
		if n.type == "fake": continue
		r.advance(n.t - r.t)
		r.press(n.side)
		r.advance(0.03)
		r.release(n.side)
	r.advance(r.notes[7].t - 0.7 - r.t)
	await shot("02_rhythm_ch03")
	a.start_minigame("rhythm", "ch01_varchi")
	r = a.minigame
	r.set_process(false)
	if r.player != null: r.player.stop()
	r.advance(r.notes[3].t - 0.5 - r.t)
	await shot("03_rhythm_ch01")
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
	if r.player != null: r.player.stop()
	r.advance(r.song_length() + 0.2 - r.t)
	await shot("07_rhythm_result")
	print("PASS captured %d minigame screenshots" % count)
	quit(0)

func shot(title: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.save_png("res://ci-minigames/" + title + ".png") != OK:
		push_error("Missing minigame frame")
		quit(1)
	count += 1
