extends SceneTree
const Football = preload("res://engine/football.gd")
const Match = preload("res://gameplay/match_engine.gd")
const Memory = preload("res://engine/tactical_memory.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	require(Memory.lane(-5.0)==0 and Memory.lane(0.0)==1 and Memory.lane(5.0)==2,"three pitch-relative lanes")
	require(Memory.tendency([2,2])==-1,"insufficient evidence")
	require(Memory.tendency([2,2,2,0])==2,"repeated flank recognized")
	require(Memory.tendency([0,2,0,2,1])==-1,"balanced play not countered")
	require(Memory.tendency([1,1,1])==1,"central tendency recognized")
	require(Memory.recent([2,2,2,2],[0,0,0,0,0,0,0,0])==[0,0,0,0,0,0,0,0],"old tendency forgotten")
	require(Memory.tendency(Memory.recent([2,2,2,2],[0,0,0,0,0,0,0,0]))==0,"new tactic replaces old")
	require(not Memory.valid([0,3]) and not Memory.valid([1.5]) and not Memory.valid(["2"]) and not Memory.valid([0,0,0,0,0,0,0,0,0]),"invalid observations rejected")
	var match_model:=Match.new()
	match_model.start(1,true,3)
	require(match_model.stage_score(0,0,0,1,"test",[2,2,2]) and match_model.memory_lanes().is_empty(),"provisional observations excluded")
	match_model.discard()
	require(match_model.memory_lanes().is_empty(),"discard does not train opponents")
	match_model.stage_score(0,0,0,1,"test",[2,2,2])
	match_model.confirm()
	require(match_model.memory_lanes()==[2,2,2],"confirmation commits observed lanes")
	var restored:=Match.new()
	require(restored.restore(JSON.parse_string(JSON.stringify(match_model.serialize()))) and restored.memory_lanes()==[2,2,2],"JSON checkpoint round trip")
	var invalid:=match_model.serialize()
	invalid.results[0]["lanes"]=[3]
	require(not restored.restore(invalid) and restored.memory_lanes()==[2,2,2],"invalid checkpoint leaves previous memory intact")
	match_model.start(1,true,4)
	require(match_model.memory_lanes().is_empty(),"new match resets memory")
	require(restored.restore(match_model.serialize()) and restored.memory_lanes().is_empty(),"old checkpoint without lanes supported")
	for four in [false,true]:
		var n:=4 if four else 3
		var sim:=Football.new()
		var layout: Array=[[9,10],[-10,12],[-10,-10],[-9,-9],[0,-12],[9,-12],[0,-21]]
		if four: layout.append_array([[-12,0],[12,-5]])
		sim.reset(layout,0,1)
		sim.configure_memory(true,[2,2,2])
		var marks:=sim.assign_marks(0,3)
		var primary:=Memory.cover_player(sim.players,marks,3,sim.preferred_lane())
		require(primary>=0 and primary!=3 and primary!=6 and marks.has(primary),"single off-ball defender selected "+str(n))
		sim.marks=marks
		var samples: Array[Dictionary]=[]
		sim.memory_cover=-1
		var normal:=sim.tactical_destination(primary,0,3,samples)
		var chase:=sim.tactical_destination(3,0,3,samples)
		sim.memory_cover=primary
		var adapted:=sim.tactical_destination(primary,0,3,samples)
		require(adapted.distance_to(normal)<=1.201 and adapted.x>normal.x and adapted.z==normal.z,"bounded lateral countermeasure "+str(n))
		require(sim.tactical_destination(3,0,3,samples)==chase,"primary challenger unchanged "+str(n))
		var before:=sim.snapshot()
		require(sim.kick(Vector3(9,Football.RADIUS,0),"pass") and sim.observed_lanes.is_empty(),"gesture not recorded at submission "+str(n))
		for i in range(90):
			sim.tick(Football.STEP)
			if not sim.observed_lanes.is_empty(): break
		require(sim.observed_lanes==[2] and sim.prior_lanes==[2,2,2],"observed physical pass segment recorded once "+str(n))
		require(sim.rewind() and sim.snapshot()==before and sim.prior_lanes==[2,2,2],"rewind restores only attempt memory "+str(n))
		sim.reset(layout,0,1)
		require(not sim.memory_enabled and sim.prior_lanes.is_empty() and sim.observed_lanes.is_empty(),"training reset has no memory "+str(n))
	root.size=Vector2i(1280,720)
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	await process_frame
	game.match_model.save_path="user://test_tactical_memory.json"
	for size in [3,4]:
		game.new_match(true,size)
		require(game.sim.memory_enabled and game.sim.prior_lanes.is_empty(),"match starts with empty memory "+str(size))
		game.sim.observed_lanes.assign([2,2,2])
		game.sim.finish("goal","test")
		game.check_objective()
		require(game.match_model.pending.lanes==[2,2,2] and game.match_model.memory_lanes().is_empty(),"scene stages observations only "+str(size))
		game.rewind()
		require(game.sim.observed_lanes.is_empty() and game.match_model.pending.is_empty(),"scene retry discards observations "+str(size))
		game.sim.observed_lanes.assign([2,2,2])
		game.sim.finish("goal","test")
		game.check_objective()
		game.next_scenario()
		require(game.sim.prior_lanes==[2,2,2] and game.sim.preferred_lane()==2,"confirmed memory reaches next turn "+str(size))
		game.exit_match()
		require(not game.sim.memory_enabled,"training isolated "+str(size))
		game.resume_match()
		require(game.sim.prior_lanes==[2,2,2],"resume restores confirmed tactical memory "+str(size))
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tactical_memory.json"))
	quit(failures)
