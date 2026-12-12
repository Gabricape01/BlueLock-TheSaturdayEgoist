extends SceneTree
const Football = preload("res://engine/football.gd")
const Defense = preload("res://engine/defense.gd")
const OpponentAI = preload("res://engine/opponent_ai.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("run_tests")

func choose(sim: Football, holder: int) -> Dictionary:
	return OpponentAI.choose(holder,sim.players,sim.team_ids(1),sim.team_ids(0),Football.HALF_WIDTH,Football.HALF_LENGTH,Football.RADIUS,float(Football.LEVELS[sim.difficulty][0]))

func positions(sim: Football) -> Array[Vector3]:
	var result: Array[Vector3]=[]
	for p in sim.players: result.append(p.pos)
	return result

func run_tests() -> void:
	for four in [false,true]:
		var n:=4 if four else 3
		var sim:=Football.new()
		var defense:=Defense.new()
		var layout: Array=[[-12,-14],[12,-14],[-12,-18],[0,19],[0,-5],[6,-10],[0,-21]]
		if four: layout.append_array([[12,-19],[-6,-15]])
		sim.reset(layout,3,1)
		require(choose(sim,3).kind=="shot","Rin shoots when close and open "+str(n))
		layout=[[0,-11.5],[-3,-6],[0,-6],[-10,-18],[0,-10],[10,0],[0,-21]]
		if four: layout.append_array([[-12,-20],[12,-18]])
		sim.reset(layout,4,1)
		require(choose(sim,4).kind=="pass","Barou can pass under pressure "+str(n))
		layout=[[-12,15],[12,15],[0,18],[-10,-19],[0,-10],[10,-19],[0,-21]]
		if four: layout.append_array([[12,20],[12,-20]])
		sim.reset(layout,4,1)
		require(choose(sim,4).kind=="carry","Barou advances through open space "+str(n))
		var before:=sim.snapshot()
		var plan:=choose(sim,4)
		sim.target=Vector3(13,0,20)
		require(choose(sim,4)==plan and sim.snapshot()==before,"decision deterministic and independent of hidden gesture "+str(n))
		require(defense.prepare_autonomous(sim) and defense.action==plan.kind and defense.opponent_actions==1,"autonomous plan applied "+str(n))
		var committed:=defense.target
		require(defense.submit(sim,PackedVector3Array([Vector3(-10,0,13)])) and defense.target==committed,"gesture does not alter committed target "+str(n))
		# Direct contact regression: receiver must actually intersect the ball.
		defense.action="pass"
		defense.receiver=3
		defense.released=true
		defense.age=1.0
		sim.owner=-1
		sim.players[3].pos=Vector3(0,0,0)
		sim.ball=Vector3(0,Football.RADIUS,0)
		sim.velocity=Vector3(0,0,8)
		var prev:=positions(sim)
		defense.resolve_autonomous(sim,Vector3(0,Football.RADIUS,-1),prev)
		require(sim.owner==3 and defense.can_continue and sim.phase=="lost","real rival reception "+str(n))
		var after:=positions(sim)
		require(defense.prepare_autonomous(sim) and defense.rival==3 and positions(sim)==after and defense.opponent_actions==2,"replan after receipt without reposition "+str(n))
		# A teammate, not Grise, intercepts by physical contact.
		defense.action="pass"
		defense.receiver=5
		defense.released=true
		defense.age=1.0
		sim.owner=-1
		sim.players[1].pos=Vector3(0,0,0)
		sim.ball=Vector3(0,Football.RADIUS,0)
		sim.velocity=Vector3(0,0,8)
		defense.resolve_autonomous(sim,Vector3(0,Football.RADIUS,-1),positions(sim))
		require(defense.recovered and sim.owner==1 and sim.phase=="decision","ally physical interception creates counterattack "+str(n))
		require(sim.kick(Vector3(0,0,-12),"pass"),"allied recovery playable "+str(n))
		# A real crossing counts and a block before crossing does not.
		defense.setup(sim,2,1,four,true)
		defense.action="shot"
		defense.released=true
		defense.age=1.0
		sim.owner=-1
		sim.ball=Vector3(0,Football.RADIUS,22.2)
		defense.resolve_autonomous(sim,Vector3(0,Football.RADIUS,21.8),positions(sim))
		require(defense.goal_conceded and sim.phase=="lost","actual goal crossing "+str(n))
		defense.setup(sim,2,1,four,true)
		defense.action="shot"
		defense.released=true
		defense.age=1.0
		sim.owner=-1
		sim.players[1].pos=Vector3(0,0,21.6)
		sim.ball=Vector3(0,Football.RADIUS,22.2)
		defense.resolve_autonomous(sim,Vector3(0,Football.RADIUS,21.4),positions(sim))
		require(defense.blocked and not defense.goal_conceded and sim.phase=="defended","early teammate block prevents goal "+str(n))
		defense.opponent_actions=Defense.MAX_POSSESSION_ACTIONS
		sim.owner=3
		require(not defense.prepare_autonomous(sim),"finite action budget "+str(n))
		defense.setup(sim,0,1,four)
		require(not defense.autonomous and defense.action=="pass" and defense.opponent_actions==0,"guided drill unchanged "+str(n))
	# UI/match path: actual mode activation and retry reset.
	root.size=Vector2i(1280,720)
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	await process_frame
	game.match_model.save_path="user://test_autonomous_match.json"
	for size in [3,4]:
		game.new_match(true,size)
		game.sim.owner=3
		game.sim.finish("lost","interception")
		game.check_objective()
		require(game.defense.autonomous and game.defense_mode and game.sim.phase=="defense_decision" and game.match_model.pending.is_empty(),"match turnover opens decision "+str(size))
		game.sim.owner=5
		game.defense.can_continue=true
		game.sim.finish("lost","received")
		game.check_objective()
		require(game.defense.rival==5 and game.defense.opponent_actions==2 and game.match_model.pending.is_empty(),"match chains rival decisions "+str(size))
		game.defense.opponent_actions=Defense.MAX_POSSESSION_ACTIONS
		game.defense.can_continue=true
		game.sim.finish("lost","received")
		game.check_objective()
		require(game.match_model.pending.home==0 and game.match_model.pending.away==0,"exhausted budget does not award artificial goal "+str(size))
		game.rewind()
		require(game.defense.opponent_actions==0 and game.match_model.pending.is_empty() and not game.defense_mode,"retry resets action budget "+str(size))
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_autonomous_match.json"))
	quit(failures)
