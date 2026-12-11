extends SceneTree
const EngineSim = preload("res://engine/football.gd")
const Scenarios = preload("res://gameplay/scenarios.gd")
var failures := 0
func require(test: bool, label: String) -> void:
	print(("PASS " if test else "FAIL ")+label)
	if not test: failures+=1
func run_action(sim, target: Vector3, kind: String="pass", bend: float=0.0) -> String:
	if not sim.kick(target,kind,bend): return "invalid"
	for i in range(600):
		sim.tick()
		if sim.phase not in ["windup","flight"]: break
	return sim.phase
func _initialize() -> void:
	var sim=EngineSim.new()
	var empty_field := [[0,12],[-4,5],[12,16],[13,-16],[-13,-16],[13,-19],[0,-21]]
	sim.reset(empty_field,0,1)
	var before: Vector3=sim.ball
	var first := run_action(sim,Vector3(-4,0,5))
	var first_owner: int = sim.owner
	var first_ball: Vector3 = sim.ball
	var first_players: Array = sim.players.duplicate(true)
	var first_passes: int = sim.passes
	print("TRACE first pass: phase=", first, " owner=", first_owner, " ball=", first_ball, " reason=", sim.reason, " elapsed=", sim.elapsed)
	require(first=="decision" and first_owner==1,"short pass controlled by Isagi")
	require(sim.rewind() and sim.owner==0 and sim.ball.is_equal_approx(before),"rewind restores exact snapshot")
	var replay := run_action(sim,Vector3(-4,0,5))
	print("TRACE replay: phase=", replay, " owner=", sim.owner, " ball=", sim.ball, " reason=", sim.reason, " elapsed=", sim.elapsed)
	var same_players: bool = sim.players.size() == first_players.size()
	for i in range(sim.players.size()):
		var current: Dictionary = sim.players[i]
		var expected: Dictionary = first_players[i]
		if not (current.pos.is_equal_approx(expected.pos) and current.vel.is_equal_approx(expected.vel) and current.face.is_equal_approx(expected.face)):
			print("TRACE player mismatch ", i, ": ", current.pos, " vs ", expected.pos, " face=", current.face, " vs ", expected.face)
			same_players = false
	require(replay==first and sim.owner==first_owner and sim.ball.is_equal_approx(first_ball) and same_players and sim.passes==first_passes,"deterministic replay")
	sim.reset([[0,12],[-12,12],[12,12],[0,9],[-12,-15],[12,-15],[0,-21]],0,1)
	require(run_action(sim,Vector3(0,0,-8))=="lost","defender intercepts pass through his position")
	sim.reset(empty_field,0,1)
	var a: Dictionary = sim.advance_ball(Vector3(0,.11,0),Vector3(0,0,-12),0.0,0.1)
	var b: Dictionary = sim.advance_ball(Vector3(0,.11,0),Vector3(0,0,-12),4.0,0.1)
	require(absf(a.pos.x)<0.001 and absf(b.pos.x)>0.001,"spin changes physical direction")
	var c: Dictionary = sim.advance_ball(Vector3(0,0.12,0),Vector3(0,3,-8),0.0,0.1)
	require(c.pos.y>.12 and c.vel.y<3.0,"gravity and loft")
	var rolling_pos := Vector3(0, EngineSim.RADIUS, 0)
	var rolling_vel := Vector3(0, 0, -10.0)
	for step in range(60):
		var rolling: Dictionary = sim.advance_ball(rolling_pos, rolling_vel, 0.0, EngineSim.STEP)
		rolling_pos = rolling.pos
		rolling_vel = rolling.vel
	require(absf(rolling_vel.length()-7.1)<0.02 and absf(rolling_pos.z+8.53)<0.04 and is_equal_approx(rolling_pos.y, EngineSim.RADIUS),"ground rolling uses friction without repeated impact damping")
	for d in range(4):
		for i in range(Scenarios.DATA.size()):
			sim.reset(Scenarios.DATA[i][2],0,d)
			require(sim.players.size()==7 and sim.phase=="decision","scenario %d difficulty %d resets"%[i+1,d])
	quit(failures)
