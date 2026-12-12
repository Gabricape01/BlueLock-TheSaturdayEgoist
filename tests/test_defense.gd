extends SceneTree
const Football = preload("res://engine/football.gd")
const Defense = preload("res://engine/defense.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("run_tests")

func run_route(sim: Football, defense: Defense, point: Vector3) -> void:
	defense.submit(sim,PackedVector3Array([point]))
	for step in range(360):
		if not defense.active: break
		defense.tick(sim,Football.STEP)

func good_target(sim: Football, defense: Defense) -> Vector3:
	if defense.action=="carry": return Vector3(0,0,3.8)
	if defense.action=="shot": return Vector3(-0.55,0,15.8)
	var p: Vector3=sim.players[defense.rival].pos
	var q: Vector3=defense.target
	var t: float=(3.0-p.z)/(q.z-p.z)
	var at := p.lerp(q,t)
	at.y=0.0
	return at

func run_tests() -> void:
	var sim := Football.new()
	var defense := Defense.new()
	for level in range(4):
		for index in range(3):
			defense.setup(sim,index,level)
			require(sim.phase=="defense_decision" and sim.owner==index+3,"rival starts "+str([level,index]))
			require(not defense.submit(sim,PackedVector3Array([Vector3(40,0,0)])),"invalid route rejected "+str([level,index]))
			var initial: Vector3=sim.players[0].pos
			var goal := good_target(sim,defense)
			run_route(sim,defense,goal)
			var won: bool=defense.recovered if index!=2 else defense.blocked
			require(won and not defense.active,"defensive success "+str([level,index])+" "+sim.reason)
			require(sim.players[0].pos.distance_to(initial)>0.25,"movement is simulated "+str([level,index]))
			if index!=2:
				require(sim.owner==0 and sim.phase=="decision" and sim.players[0].pos.distance_to(initial)>0.25,"live counterattack "+str([level,index]))
				require(sim.kick(Vector3(0,Football.RADIUS,-Football.HALF_LENGTH),"shot"),"offensive engine accepts recovered possession "+str([level,index]))
			else:
				require(sim.phase=="defended" and sim.owner==-1,"block is not catch "+str(level))
			defense.setup(sim,index,level)
			run_route(sim,defense,Vector3(12,0,float(sim.players[0].pos.z)))
			require(defense.outcome=="failed" and sim.phase=="lost","wrong route fails "+str([level,index]))
			defense.setup(sim,index,level)
			run_route(sim,defense,goal)
			require((defense.recovered if index!=2 else defense.blocked)==won,"repeatable outcome "+str([level,index]))
	root.size=Vector2i(1280,720)
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	await process_frame
	game.start_defense()
	require(game.defense_mode and not game.match_mode and game.heading.text.contains("DIFESA"),"defense menu opens separate mode")
	require(game.sim.owner==3 and game.sim.phase=="defense_decision","opponent possession in scene")
	var start: Vector2=game.camera.unproject_position(game.sim.players[0].pos+Vector3.UP*0.5)
	var dest: Vector2=game.camera.unproject_position(good_target(game.sim,game.defense))
	game.start_drag(start)
	require(game.drag_kind=="defend","gesture starts at Grise")
	game.drag(dest,dest-start)
	game.end_drag(dest)
	require(game.sim.phase=="defense_run" and game.tape.recording,"gesture launches recorded defense")
	game.toggle_pause()
	var age: float=game.defense.age
	game._physics_process(Football.STEP)
	require(game.defense.age==age,"pause freezes defense")
	game.toggle_pause()
	for i in range(360):
		game._physics_process(Football.STEP)
		if not game.defense.active: break
	require(game.defense.recovered and game.sim.owner==0,"scene transitions to counterattack")
	require(not game.tape.recording and game.tape.frames.size()>1,"defense replay recorded")
	var snapshot: Dictionary=game.sim.snapshot().duplicate(true)
	game.start_replay()
	game.stop_replay()
	require(game.sim.snapshot()==snapshot,"defense replay isolated")
	game.rewind()
	require(game.sim.phase=="defense_decision" and game.sim.owner==3,"rewind resets defense")
	game.exit_match()
	require(not game.defense_mode and game.sim.owner==0,"training preserved")
	game.free()
	quit(failures)
