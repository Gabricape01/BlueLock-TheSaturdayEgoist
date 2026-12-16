extends SceneTree
const Tape = preload("res://engine/replay_tape.gd")
var failures := 0
func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("run_tests")

func frame_at(x: float) -> Dictionary:
	return {"ball":Transform3D(Basis.IDENTITY,Vector3(x,0,0)),"actors":[Transform3D(Basis.IDENTITY,Vector3(x,0,0))],"animations":[{"clip":"Run","time":x,"speed":1.0,"playing":true}],"faces":[[x]],"phase":"flight"}

func run_tests() -> void:
	var tape := Tape.new()
	require(not tape.start(),"empty tape cannot play")
	var source := frame_at(0.0)
	tape.begin(source)
	source.faces[0][0]=42.0
	require(tape.frames[0].faces[0][0]==0.0,"record owns independent snapshot")
	tape.append_frame(frame_at(1.0))
	require(not tape.start(),"active recording cannot play")
	tape.recording=false
	require(tape.start(),"finished tape starts")
	tape.cursor=Tape.STEP*0.5
	var mid := tape.sample()
	require(is_equal_approx(mid.ball.origin.x,0.5) and is_equal_approx(mid.actors[0].origin.x,0.5),"interpolate ball and player")
	require(is_equal_approx(mid.animations[0].time,0.5) and is_equal_approx(mid.faces[0][0],0.5),"interpolate clip and expression")
	tape.cursor=0.0
	tape.rate=0.25
	require(not tape.advance(Tape.STEP) and is_equal_approx(tape.cursor,Tape.STEP*0.25),"quarter speed without global time scale")
	require(tape.advance(1.0) and is_equal_approx(tape.cursor,tape.duration()),"clamp to replay end")
	tape.begin(frame_at(0.0))
	for i in range(800): tape.append_frame(frame_at(float(i)))
	require(tape.frames.size()==Tape.MAX_FRAMES and not tape.recording,"bounded recording")
	tape.clear()
	require(tape.frames.is_empty() and not tape.playing,"clear removes tape")
	var game = load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	require(game.sim.kick(Vector3(-5,0.11,7),"auto",0.0),"integration pass accepted")
	game.tape.begin(game.visual_frame())
	for i in range(620):
		game._physics_process(Tape.STEP)
		if not game.tape.recording: break
	require(game.tape.frames.size()>10 and not game.tape.recording,"real kick recorded")
	var snapshot: Dictionary = game.sim.snapshot().duplicate(true)
	var phase: String = game.sim.phase
	var history: int = game.sim.history.size()
	var ball_transform: Transform3D = game.ball_model.transform
	var camera_transform: Transform3D = game.camera.transform
	game.start_replay()
	require(game.tape.playing and game.replay_ui.visible and not game.ui.visible,"replay controls replace live controls")
	game.cycle_replay_angle()
	game.cycle_replay_rate()
	game.step_replay(0.1)
	require(game.sim.snapshot()==snapshot and game.sim.phase==phase and game.sim.history.size()==history,"replay leaves simulator and history unchanged")
	game.restart_replay()
	require(game.tape.cursor==0.0,"restart returns to first frame")
	game.stop_replay()
	require(not game.tape.playing and game.ui.visible and game.ball_model.transform.is_equal_approx(ball_transform),"exit restores live ball and controls")
	require(game.camera.transform.is_equal_approx(camera_transform),"exit restores camera")
	game.rewind()
	require(game.tape.frames.is_empty() and game.sim.phase=="decision","rewind clears recording")
	game.free()
	quit(failures)
