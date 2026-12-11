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
	cam.queue_free()
	quit(failures)
