extends SceneTree
const MatchEngine = preload("res://gameplay/match_engine.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var model := MatchEngine.new()
	model.save_path="user://test_match_v594.json"
	model.start(2)
	require(model.score()==Vector2i.ZERO and model.scenario_index()==2,"initial turn and score")
	require(model.stage(true,2,3,"goal") and not model.stage(false,0,1,"lost"),"stage is idempotent")
	require(model.score()==Vector2i.ZERO,"provisional result does not count")
	model.discard()
	require(not model.confirm() and model.results.is_empty(),"rewind discards provisional point")
	for i in range(6):
		model.stage(i%2==0,i,2,"test")
		model.confirm()
	require(model.finished() and model.verdict()=="PAREGGIO" and model.score()==Vector2i(3,3),"draw")
	require(not model.confirm() and not model.stage(true,0,1,"extra"),"final score cannot change")
	require(model.stats().passes==15 and model.stats().kicks==12,"statistics")
	require(model.save_progress(),"checkpoint saved")
	var other := MatchEngine.new()
	other.save_path=model.save_path
	require(other.load_progress() and other.serialize()==model.serialize(),"checkpoint restored")
	var before := other.serialize()
	require(not other.restore({"version":1,"difficulty":2,"results":[{"won":true}]}) and other.serialize()==before,"invalid checkpoint is non destructive")
	for wins in [0,6]:
		model.start(0)
		for i in range(6):
			model.stage(i<wins,0,1,"test")
			model.confirm()
		require(model.verdict()==("VITTORIA" if wins==6 else "SCONFITTA"),"verdict "+str(wins))
	root.size=Vector2i(1280,720)
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	await process_frame
	game.match_model.save_path=model.save_path
	game.new_match(false)
	require(game.match_mode and game.heading.text.contains("0 – 0"),"match mode starts from menu")
	game.sim.finish("goal","test")
	game.check_objective()
	game.check_objective()
	require(game.match_model.pending.won and game.match_model.score()==Vector2i.ZERO and game.outcome_next.visible,"goal stages once")
	game.reset_scenario()
	require(game.match_model.pending.is_empty() and game.match_model.score()==Vector2i.ZERO,"retry clears staged turn")
	game.sim.finish("goal","test")
	game.check_objective()
	game.next_scenario()
	game.next_scenario()
	require(game.match_model.score()==Vector2i(1,0) and game.scenario==3,"confirmation advances only once")
	game.sim.finish("lost","test")
	game.check_objective()
	game.next_scenario()
	require(game.match_model.score()==Vector2i(1,1),"failure records rival point")
	game.exit_match()
	require(not game.match_mode and game.scenario==0,"training mode preserved")
	game.resume_match()
	require(game.match_mode and game.match_model.score()==Vector2i(1,1) and game.scenario==4,"resume confirmed checkpoint")
	# New 3v3 schedule: neutral turns, genuine goals and checkpoint integrity.
	model.start(1,true)
	require(model.integrated and model.turn_count()==6 and not model.defensive_turn(),"3v3 starts in attack")
	require(not model.stage(false,0,1,"legacy"),"legacy simulated score rejected")
	require(not model.stage_score(1,1,0,0,"invalid"),"two goals in one turn rejected")
	require(model.stage_score(0,0,1,2,"miss") and model.confirm() and model.score()==Vector2i.ZERO,"miss is scoreless")
	require(model.defensive_turn() and model.defensive_index()==0,"second turn is interception")
	require(model.stage_score(0,1,0,0,"goal against") and model.score()==Vector2i.ZERO,"conceded goal provisional")
	model.discard()
	require(model.score()==Vector2i.ZERO and not model.confirm(),"discard preserves score")
	model.stage_score(0,1,0,0,"goal against")
	model.confirm()
	require(model.score()==Vector2i(0,1),"actual conceded goal confirmed")
	require(model.save_progress() and other.load_progress() and other.serialize()==model.serialize(),"3v3 checkpoint roundtrip")
	var invalid := model.serialize()
	invalid.results[0]["away"]=2
	require(not other.restore(invalid),"invalid goal count rejected")
	game.new_match()
	require(game.match_model.integrated and game.match_mode and not game.defense_mode,"3v3 menu starts full schedule")
	game.sim.finish("goal","test")
	game.check_objective()
	require(game.match_model.pending.home==1 and game.match_model.score()==Vector2i.ZERO,"home goal provisional")
	game.next_scenario()
	require(game.defense_mode and game.sim.owner==3 and game.match_model.score()==Vector2i(1,0),"confirmed goal advances to defense")
	var p: Vector3=game.sim.players[game.defense.rival].pos
	var q: Vector3=game.defense.target
	var at := p.lerp(q,(3.0-p.z)/(q.z-p.z))
	at.y=0.0
	require(game.defense.submit(game.sim,PackedVector3Array([at])),"defensive gesture accepted within match")
	for i in range(360):
		game._physics_process(1.0/60.0)
		if not game.defense.active: break
	require(game.defense.recovered and game.sim.owner==0 and game.match_model.pending.is_empty(),"live counterattack not a goal")
	game.sim.finish("goal","test")
	game.check_objective()
	require(game.match_model.pending.home==1,"counterattack goal staged")
	game.rewind()
	require(game.sim.phase=="defense_decision" and game.match_model.pending.is_empty() and game.match_model.score()==Vector2i(1,0),"defense retry resets only current turn")
	game.sim.finish("defended","test")
	game.check_objective()
	game.next_scenario()
	require(not game.defense_mode and game.match_model.score()==Vector2i(1,0),"block confirms a neutral turn")
	game.sim.owner=3
	var before_pos: Vector3=game.sim.players[0].pos
	game.sim.finish("lost","intercept")
	game.check_objective()
	require(game.defense_mode and game.sim.phase=="defense_decision" and game.sim.players[0].pos==before_pos and game.match_model.pending.is_empty(),"rival interception opens defense in place")
	game.exit_match()
	game.resume_match()
	require(game.match_model.integrated and not game.defense_mode and game.match_model.results.size()==2,"resume integrated checkpoint")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(model.save_path))
	quit(failures)
