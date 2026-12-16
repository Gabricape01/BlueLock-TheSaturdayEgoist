extends SceneTree
const Football = preload("res://engine/football.gd")
const Scenarios = preload("res://gameplay/scenarios.gd")
var failures := 0
func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1
func _initialize() -> void:
	call_deferred("run_tests")
func run_tests() -> void:
	var sim := Football.new()
	var layout: Array = Scenarios.DATA[2][2]
	sim.reset(layout,0,1)
	var target := Vector3(2.0,1.0,-22.0)
	var base: Dictionary = sim.launch_plan(target,"auto",0.0,1.0)
	require(not sim.arm_flow(),"baseline engine does not activate optional Flow")
	sim.flow_enabled=true
	require(sim.arm_flow() and sim.flow_armed,"full charge arms Flow")
	require(sim.arm_flow() and not sim.flow_armed and sim.flow_charge==100,"cancel activation keeps charge")
	sim.arm_flow()
	var boosted: Dictionary = sim.launch_plan(target,"auto",0.0,1.0)
	require(boosted.velocity.length()>base.velocity.length()*1.1,"Grise increased shot power")
	require(sim.kick(target,"auto",0.0) and sim.flow_actor==0 and sim.flow_charge==0,"consume charge on accepted kick")
	require(sim.launch_velocity.is_equal_approx(boosted.velocity),"preview and boosted kick agree")
	require(not sim.arm_flow(),"cannot activate mid action")
	require(sim.rewind() and sim.flow_armed and sim.flow_charge==100 and sim.flow_actor==-1,"rewind restores pre-kick charge")
	sim.flow_charge=50
	sim.flow_armed=false
	require(not sim.arm_flow(),"insufficient charge")
	sim.reset(layout,1,1)
	require(sim.lane_clearance(0)>=0.0 and sim.lane_clearance(2)>=0.0 and sim.lane_clearance(1)==0.0,"Meta Vision valid lane measurements")
	sim.first_touch_available=true
	sim.first_touch_point=sim.ball
	var direct: Dictionary=sim.launch_plan(target,"auto",0.0,1.0,true)
	sim.arm_flow()
	var direct_boosted: Dictionary=sim.launch_plan(target,"auto",0.0,1.0,true)
	require(direct_boosted.velocity.length()>direct.velocity.length()*1.08,"Isagi direct shot boost")
	require(sim.shot_bonus(false,true)==1.0,"Isagi ordinary shot unaffected")
	sim.reset(layout,2,1)
	var speed := sim.speed_limit(2)
	sim.arm_flow()
	require(is_equal_approx(sim.speed_limit(2),speed*1.25),"Bachira support speed")
	sim.reset(layout,0,3)
	var reaction := sim.reaction(3)
	var press := sim.speed_limit(4)
	var trap := sim.control_limit(5,1.0)
	for i in range(3):
		sim.rival_charge=100
		require(sim.kick(target,"auto") and sim.rival_flow==3+i,"rival activation "+str(i))
		match i:
			0: require(sim.reaction(3)<reaction,"Rin faster reaction")
			1: require(sim.speed_limit(4)>press,"Barou faster pressing")
			2: require(sim.control_limit(5,1.0)>trap,"Nagi improved control")
		sim.finish("out","test")
		require(sim.rival_flow==-1,"rival effect ends "+str(i))
		sim.phase="decision"
		sim.owner=0
		sim.attach_ball()
	sim.reset(Scenarios.DATA[0][2],0,1)
	sim.flow_charge=0
	sim.phase="flight"
	sim.owner=-1
	sim.kicker=0
	sim.ball=Vector3(-5,Football.RADIUS,7.3)
	sim.velocity=Vector3(0,0,-1)
	sim.tick()
	require(sim.phase=="decision" and sim.flow_charge==25 and sim.passes==1,"completed pass earns Flow charge")
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	require(game.sim.flow_enabled and game.flow_meter.value==100,"training initializes Flow HUD")
	game.toggle_flow()
	require(game.sim.flow_armed and game.ally_aura.visible and game.ally_aura.actor==0,"activation updates aura")
	game.toggle_flow()
	require(not game.ally_aura.visible,"cancellation hides aura")
	game.reset_scenario()
	require(game.flow_meter.value==100 and not game.sim.flow_armed,"reset restores gauge")
	game.free()
	quit(failures)
