extends SceneTree
# Controlled captures of Ego Striker (map, card, drawing, flight, first touch, result).
# The simulation is stepped by the script; drawn lines are synthetic pointer input.
const HeroMode = preload("res://gameplay/hero_mode.gd")
var count := 0
var a

func _initialize():
	call_deferred("run")

func run():
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-hero"))
	var f := FileAccess.open(HeroMode.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"h01": 3, "h02": 2, "h03": 1, "h04": 2, "h05": 1, "h06": 2, "h07": 1, "h08": 1, "h09": 1, "h10": 2, "h11": 1, "h12": 1, "h13": 1}))
	f.close()
	a = load("res://story/Adventure.tscn").instantiate()
	root.add_child(a)
	a.score.enabled = false
	a.hero_map()
	await shot("01_map")
	a.play_hero(5)
	var g = a.field
	g.set_physics_process(false)
	await shot("02_card")
	g.hero_play()
	# Cross from the wing over Barou: the ball lifts automatically onto Isagi.
	var start: Vector2 = g.camera.unproject_position(g.ball_model.position)
	var mate: Vector2 = g.camera.unproject_position(g.sim.players[1].pos)
	draw(g, start, mate, 60.0, 0.006, 10)
	await shot("03_drawing_cross")
	g.end_drag(g.drag_points[-1])
	step(g, 28)
	await shot("04_flight")
	step_until(g, func(): return g.sim.phase != "flight" and g.sim.phase != "windup", 400)
	step(g, 14)
	await shot("05_first_touch_prompt")
	# Header into the far corner during the first-touch window.
	start = g.camera.unproject_position(g.ball_model.position)
	var corner: Vector2 = g.camera.unproject_position(Vector3(-3.2, 0.5, -22.0))
	draw(g, start, corner, -30.0, 0.008, 8)
	g.end_drag(g.drag_points[-1])
	step_until(g, func(): return g.hero_state != "play", 600)
	step(g, 30)
	await shot("06_after_finish")
	g.tape.playing = false
	g.tape.recording = false
	g.auto_replay_age = -1.0
	step(g, 140)
	await shot("07_result")
	# Free kick: the wall stands between the ball and goal.
	a.hero_map()
	await process_frame
	a.play_hero(10)
	g = a.field
	g.set_physics_process(false)
	g.hero_play()
	step(g, 2)
	await shot("08_free_kick_wall")
	start = g.camera.unproject_position(g.ball_model.position)
	corner = g.camera.unproject_position(Vector3(-2.9, 1.6, -22.0))
	draw(g, start, corner, 90.0, 0.008, 10)
	g.end_drag(g.drag_points[-1])
	step(g, 34)
	await shot("09_free_kick_flight")
	# Corner from the flag.
	a.hero_map()
	await process_frame
	a.play_hero(11)
	g = a.field
	g.set_physics_process(false)
	g.hero_play()
	step(g, 2)
	await shot("10_corner")
	# Story 3v3 levels: chapter 02 third man, chapter 04 blind spot.
	for pair in [[12, "11_ch02_terzo_uomo"], [13, "12_ch04_punto_cieco"]]:
		a.hero_map()
		await process_frame
		a.play_hero(pair[0])
		g = a.field
		g.set_physics_process(false)
		g.hero_play()
		step(g, 2)
		await shot(pair[1])
	print("PASS captured %d Ego Striker screenshots (state %s, %s)" % [count, g.hero_state, g.sim.reason])
	Engine.time_scale = 1.0
	quit(0)

func draw(g, from: Vector2, to: Vector2, bulge: float, dt: float, n: int) -> void:
	g.start_drag(from)
	var side := (to - from).orthogonal().normalized()
	for i in range(1, n + 1):
		var t := float(i) / n
		g.drag(from.lerp(to, t) + side * bulge * sin(PI * t), Vector2.ZERO)
	g.hero_feedback(true)

func step(g, frames: int) -> void:
	for i in frames: g._physics_process(1.0 / 60.0)

func step_until(g, done: Callable, limit: int) -> void:
	for i in limit:
		if done.call(): return
		g._physics_process(1.0 / 60.0)

func shot(title: String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	if pic == null or pic.is_empty() or pic.save_png("res://ci-hero/" + title + ".png") != OK:
		push_error("Missing Ego Striker frame")
		quit(1)
	count += 1
