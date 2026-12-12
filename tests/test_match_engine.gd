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
	game.new_match()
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
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(model.save_path))
	quit(failures)
