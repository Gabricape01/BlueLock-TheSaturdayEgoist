extends SceneTree
const Football = preload("res://engine/football.gd")
const Defense = preload("res://engine/defense.gd")
const PlayerAI = preload("res://engine/player_ai.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	var sim:=Football.new()
	var layout: Array=[[0,8],[0,0],[0,0],[1,16],[-10,-10],[10,-10],[0,-21]]
	sim.reset(layout,0,1)
	var deep:=Vector3(0,0,-8)
	var wide:=Vector3(8,0,0)
	require(PlayerAI.support_score(1,sim.players,[],[],Vector3.ZERO,deep,-1.0)>PlayerAI.support_score(1,sim.players,[],[],Vector3.ZERO,wide,-1.0),"Isagi values depth over width in controlled case")
	require(PlayerAI.support_score(2,sim.players,[],[],Vector3.ZERO,wide,-1.0)>PlayerAI.support_score(2,sim.players,[],[],Vector3.ZERO,deep,-1.0),"Bachira values width over depth in controlled case")
	require(PlayerAI.challenge_bonus(4,2.0,0.0)>PlayerAI.challenge_bonus(4,8.0,0.0),"Barou challenges nearby balls")
	require(PlayerAI.challenge_bonus(5,2.0,1.0)>PlayerAI.challenge_bonus(5,2.0,0.0),"Nagi favors aerial reception")
	var origin:=Vector3(0,0,10)
	var shot:=PlayerAI.shot_target(3,sim.players,[3],origin,Football.HALF_LENGTH,Football.RADIUS)
	sim.players[3].pos.x=-1.0
	var mirror:=PlayerAI.shot_target(3,sim.players,[3],origin,Football.HALF_LENGTH,Football.RADIUS)
	require(shot.x<0.0 and mirror.x>0.0 and is_equal_approx(shot.x,-mirror.x),"shot utility responds to mirrored visible blocker")
	for four in [false,true]:
		var defense:=Defense.new()
		defense.setup(sim,0,1,four)
		var n:=4 if four else 3
		var ground:=Vector3(sim.ball.x,0,sim.ball.z)
		var dest:=PlayerAI.support_destination(1,sim.players,sim.team_ids(0),sim.team_ids(1),ground,Vector3(4,0,2),-1.0,Football.HALF_WIDTH,Football.HALF_LENGTH)
		require(dest.is_finite() and dest.distance_to(Vector3(4,0,2))<=0.561,"bounded individual refinement "+str(n))
		var same:=PlayerAI.support_destination(1,sim.players,sim.team_ids(0),sim.team_ids(1),ground,Vector3(4,0,2),-1.0,Football.HALF_WIDTH,Football.HALF_LENGTH)
		require(dest==same,"deterministic utility "+str(n))
		var before:=sim.snapshot()
		var samples: Array[Dictionary]=[]
		var tactical:=sim.tactical_destination(1,0,3,samples)
		sim.target=Vector3(13,0,19)
		require(tactical==sim.tactical_destination(1,0,3,samples) and sim.snapshot()==before,"no hidden gesture or state mutation "+str(n))
		var expected:=PlayerAI.shot_target(defense.rival,sim.players,sim.team_ids(0),sim.players[defense.rival].pos,Football.HALF_LENGTH,Football.RADIUS)
		require(defense.prepare_followup_shot(sim) and defense.target==expected,"live rival follow-up uses utility "+str(n))
		require(absf(defense.target.x)<Football.GOAL_HALF-Football.RADIUS,"shot target in legal goal mouth "+str(n))
	quit(failures)
