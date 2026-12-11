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
	require(first=="decision" and sim.owner==1,"short pass controlled by Isagi")
	require(sim.rewind() and sim.owner==0 and sim.ball.is_equal_approx(before),"rewind restores exact snapshot")
	require(run_action(sim,Vector3(-4,0,5))==first and sim.owner==1,"deterministic replay")
	sim.reset([[0,12],[-12,12],[12,12],[0,9],[-12,-15],[12,-15],[0,-21]],0,1)
	require(run_action(sim,Vector3(0,0,-8))=="lost","defender intercepts pass through his position")
	sim.reset(empty_field,0,1)
	var a: Dictionary = sim.advance_ball(Vector3(0,.11,0),Vector3(0,0,-12),0.0,0.1)
	var b: Dictionary = sim.advance_ball(Vector3(0,.11,0),Vector3(0,0,-12),4.0,0.1)
	require(absf(a.pos.x)<0.001 and absf(b.pos.x)>0.001,"spin changes physical direction")
	var c: Dictionary = sim.advance_ball(Vector3(0,0.12,0),Vector3(0,3,-8),0.0,0.1)
	require(c.pos.y>.12 and c.vel.y<3.0,"gravity and loft")
	for d in range(4):
		for i in range(Scenarios.DATA.size()):
			sim.reset(Scenarios.DATA[i][2],0,d)
			require(sim.players.size()==7 and sim.phase=="decision","scenario %d difficulty %d resets"%[i+1,d])
	quit(failures)
