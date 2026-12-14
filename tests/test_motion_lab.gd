extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ")+what)
	if not ok: failures += 1

func run() -> void:
	root.size = Vector2i(1280,720)
	var game = load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.toggle_pause()
	var ball: Vector3 = game.sim.ball
	game.open_motion_lab()
	var lab = game.get_node("CharacterLab")
	lab.seek_pose(0.0)
	await process_frame
	await process_frame
	print("Layout ",lab.overlay.size," ",lab.view.size," ",lab.scrub.global_position)
	check(lab.overlay.size.x>600 and lab.overlay.size.y>400 and lab.scrub.global_position.y<675,"viewport and timeline fit")
	lab.step(1)
	check(is_equal_approx(lab.elapsed,1.0/30),"frame forward")
	lab.step(-1)
	check(lab.elapsed==0,"frame backward")
	lab.release_pose(0.1)
	check(is_equal_approx(lab.elapsed,0.175),"first touch marker")
	var first: float = lab.probe.gap(lab.actors[0].rig,Vector3(0,0.11,0.42))
	lab.release_pose(0.29)
	var normal: float = lab.probe.gap(lab.actors[0].rig,Vector3(0,0.11,0.42))
	print("Grise: first=",first," standard=",normal)
	check(is_finite(first) and is_finite(normal) and absf(first-normal)>0.01,"sampled boot changes with pose")
	check(is_equal_approx(lab.elapsed,0.5075),"standard marker")
	lab.bones.button_pressed = true
	for i in lab.ROSTER.size():
		lab.model.select(i)
		lab.compare.button_pressed = true
		lab.rebuild(true)
		check(lab.actors.size()==(1 if i==6 else 2),lab.model.text+" comparison")
		var rig: Skeleton3D = lab.actors[0].rig
		check(lab.probe.sole.size()>100,"right boot vertices")
		check(rig.get_bone_count()==21 and rig.find_bone("Foot.R")>=0,lab.model.text+" bones")
		for c in lab.CLIPS.size():
			lab.clip.select(c)
			lab.start_clip()
			lab.seek_pose(lab.duration*0.4)
			for a in lab.actors:
				check(a.anim.assigned_animation==lab.clip.text and absf(a.anim.current_animation_position/a.anim.current_animation_length-0.4)<0.001,lab.model.text+" "+lab.clip.text)
		lab.expression.select(2)
		lab.sample_pose()
		check(lab.actors[0].face.mesh.get_blend_shape_value(lab.actors[0].face.indices[1])>0.8,"focus")
		await process_frame
	lab.heat.button_pressed = true
	lab.rebuild(false)
	for actor in lab.actors:
		var mi = actor.root.find_children("*","MeshInstance3D",true,false)[0]
		var colored := false
		for s in mi.mesh.get_surface_count():
			var colors = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			if colors!=null:
				for color in colors:
					if color.r>0.8: colored = true
		check(colored,"weighted leg highlighted")
	lab.heat.button_pressed = false
	lab.toon.button_pressed = false
	lab.rebuild(false)
	lab.close_lab()
	await process_frame
	check(game.paused and not game.has_node("CharacterLab") and game.sim.ball==ball,"match preserved")
	for track in game.sound.music: track.stop()
	await create_timer(0.12).timeout
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
