extends SceneTree
const Rig = preload("res://engine/camera_rig.gd")
var failures := 0

func require(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var cam := Rig.new()
	root.add_child(cam)
	cam.set_process(false)
	cam.reset_view(Vector3.ZERO)
	require(cam.mode == 0 and is_equal_approx(cam.pitch, Rig.HERO_PITCH) and cam.position.y > 12.0 and cam.position.z > 0.0, "elevated Hero starts behind attack")
	var start_position := cam.position
	cam.frame_decision(Vector3(4, 0, -6))
	require(cam.position.is_equal_approx(start_position), "decision reframe starts smoothly")
	cam._process(0.1)
	require(not cam.position.is_equal_approx(start_position) and cam.position.distance_to(start_position) < Vector3(4, 0, -6 - Rig.HERO_LOOK_AHEAD).length(), "decision camera interpolates")
	cam.set_aim_locked(true)
	var locked_position := cam.position
	var locked_fov := cam.fov
	var locked_yaw := cam.yaw
	cam.follow_action(Vector3(9, 0.11, -12), Vector3(0, 0, -10))
	cam._process(1.0)
	cam.orbit(Vector2(90, 90))
	cam.zoom(0.1)
	require(cam.position.is_equal_approx(locked_position) and is_equal_approx(cam.fov, locked_fov) and is_equal_approx(cam.yaw, locked_yaw), "aim locks projection and manual movement")
	cam.set_aim_locked(false)
	cam._process(1.0)
	require(not cam.position.is_equal_approx(locked_position), "camera resumes after aiming")
	cam.orbit(Vector2(2000, 1000))
	require(cam.mode == 1 and cam.yaw >= -PI and cam.yaw <= PI and cam.pitch <= 1.48, "free orbit wraps and clamps")
	var manual_focus := cam.focus
	cam.follow_action(Vector3(-8, 0.11, 12), Vector3(0, 0, 10))
	require(cam.focus.is_equal_approx(manual_focus), "manual camera ignores automatic tracking")
	cam.zoom(0.001)
	require(is_equal_approx(cam.distance, 3.0), "minimum zoom")
	cam.zoom(100.0)
	require(is_equal_approx(cam.distance, 45.0), "maximum zoom")
	cam.next_view()
	require(cam.mode == 2 and cam.pitch > 1.2 and cam.distance > 30.0, "tactical preset")
	cam.next_view()
	require(cam.mode == 3 and cam.distance < 6.0, "close-up preset")
	cam.next_view()
	require(cam.mode == 0 and is_equal_approx(cam.distance, Rig.HERO_DISTANCE), "return to Hero")
	cam.focus_player(Vector3(3, 0, -4))
	require(cam.mode == 3 and cam.focus.is_equal_approx(Vector3(3, 0.3, -4)), "double-tap player focus")
	cam.reset_view(Vector3.ZERO)
	cam.direct_action(Vector3(0,0.11,-2),Vector3(10,0,-12),"pass",0.0)
	require(cam.framing=="pass" and cam.pitch<Rig.HERO_PITCH and cam.distance<=Rig.HERO_DISTANCE,"cinematic pass follows action")
	cam.direct_action(Vector3(2,1,-12),Vector3(0,1,-20),"shot",0.0)
	require(cam.framing=="shot" and cam.pitch<0.6 and cam.distance<16.0,"shot camera closes in")
	cam.direct_action(Vector3(2,1,-12),Vector3(0,1,-20),"shot",20.0)
	require(cam.framing=="curve" and cam.yaw>0.4,"curved shot lateral composition")
	cam.set_aim_locked(true)
	var old_focus := cam.focus
	cam.direct_goal(Vector3(0,1,-22),Vector3(0,0,-12))
	cam.direct_action(Vector3(0,0,-3),Vector3(0,0,-12),"pass",0.0)
	require(cam.focus==old_focus and cam.framing=="curve","automatic cinematics respect aim lock")
	cam.set_aim_locked(false)
	cam.direct_goal(Vector3(0,1,-22),Vector3(0,0,-12))
	require(cam.framing=="goal" and cam.distance<10.0,"goal cinematic")
	cam.frame_decision(Vector3(0,0,-8))
	require(cam.framing=="decision" and cam.distance==Rig.HERO_DISTANCE and cam.yaw==0.0,"decision restores Hero composition")
	cam.set_cinematic(false)
	cam.direct_action(Vector3(0,1,-12),Vector3(0,0,-20),"shot",20.0)
	require(cam.framing=="decision" and cam.distance==Rig.HERO_DISTANCE,"optional classic Hero mode")
	cam.set_cinematic(true)
	cam.orbit(Vector2(50,0))
	old_focus=cam.focus
	cam.direct_goal(Vector3(0,1,-22),Vector3(0,0,-12))
	require(cam.mode==1 and cam.focus==old_focus and cam.framing=="manual","manual orbit overrides goal camera")
	cam.queue_free()
	quit(failures)
