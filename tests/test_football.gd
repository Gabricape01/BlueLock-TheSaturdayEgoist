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
	# V5.3: parameterized physical and replay regressions (350 cases).
	for speed_index in range(10):
		for direction_index in range(10):
			var angle := TAU * direction_index / 10.0
			var initial := Vector3(cos(angle),0,sin(angle)) * (speed_index+1.0)
			var result: Dictionary = sim.advance_ball(Vector3(0,EngineSim.RADIUS,0),initial,0.0,EngineSim.STEP)
			require(result.vel.is_finite() and absf(result.vel.length()-maxf(0.0,initial.length()-2.9*EngineSim.STEP))<0.001 and absf(result.pos.y-EngineSim.RADIUS)<0.001,"rolling %d/%d"%[speed_index,direction_index])
	for speed_index in range(10):
		for bend_index in range(10):
			var curve := (bend_index+1)*0.4
			var v := Vector3(0,0,-(speed_index+2.0))
			var left: Dictionary = sim.advance_ball(Vector3(0,EngineSim.RADIUS,0),v,-curve,EngineSim.STEP)
			var right: Dictionary = sim.advance_ball(Vector3(0,EngineSim.RADIUS,0),v,curve,EngineSim.STEP)
			require(left.pos.x<0 and right.pos.x>0 and absf(left.pos.x+right.pos.x)<0.00001 and absf(left.vel.z-right.vel.z)<0.00001,"mirrored spin %d/%d"%[speed_index,bend_index])
	for level in range(4):
		for scenario in range(12):
			for kind in ["pass","lob","shot"]:
				sim.reset(Scenarios.DATA[scenario][2],0,level)
				var initial_ball: Vector3 = sim.ball
				var destination := Vector3(2,0.8,-19)
				var accepted: bool = sim.kick(destination,kind)
				var launch: Vector3 = sim.launch_velocity
				var restored: bool = sim.rewind()
				var again: bool = sim.kick(destination,kind)
				require(accepted and restored and again and sim.ball.is_finite() and sim.launch_velocity.is_equal_approx(launch) and initial_ball.is_finite(),"launch rewind %d/%d/%s"%[level,scenario,kind])
	for invalid_kind in ["","invalid","PASS"]:
		sim.reset(empty_field,0,1)
		require(not sim.kick(Vector3(0,0,-5),invalid_kind) and sim.history.is_empty(),"reject kind "+invalid_kind)
	for invalid_value in [INF,NAN,-INF]:
		sim.reset(empty_field,0,1)
		require(not sim.kick(Vector3(invalid_value,0,-5),"pass") and not sim.kick(Vector3(0,0,-5),"pass",invalid_value) and not sim.kick(Vector3(0,0,-5),"pass",0.0,invalid_value) and sim.history.is_empty(),"reject nonfinite "+str(invalid_value))
	# Exercise the real action loop for every scenario, difficulty and kick type.
	for level in range(4):
		for scenario in range(Scenarios.DATA.size()):
			for mode in ["pass","lob","shot"]:
				sim.reset(Scenarios.DATA[scenario][2],0,level)
				var aim := Vector3(2,0.8,-19)
				var before_preview: Dictionary = sim.snapshot()
				var preview: PackedVector3Array = sim.preview_path(aim,mode,0.3,1.1)
				var unchanged: bool = sim.snapshot()==before_preview and sim.history.is_empty()
				var accepted: bool = sim.kick(aim,mode,0.3,1.1)
				var plan_ok: bool = preview.size()>1 and preview[0].is_equal_approx(sim.ball)
				var p: Vector3 = sim.ball
				var v: Vector3 = sim.launch_velocity
				var curve: float = sim.launch_spin
				for step in range(4):
					var sample: Dictionary = sim.advance_ball(p,v,curve,EngineSim.STEP)
					p=sample.pos
					v=sample.vel
					curve=sample.spin
				plan_ok=plan_ok and preview.size()>1 and preview[1].is_equal_approx(p)
				for tick_index in range(600):
					sim.tick()
					if sim.phase not in ["windup","flight"]: break
				require(unchanged and accepted and plan_ok and sim.phase in ["decision","goal","lost","out"] and sim.ball.is_finite(),"preview and action lifecycle %d/%d/%s"%[level,scenario,mode])
	# Tactical roles must remain deterministic, bounded and independent of the drawn endpoint.
	for d in range(4):
		for scenario_index in range(Scenarios.DATA.size()):
			sim.reset(Scenarios.DATA[scenario_index][2],0,d)
			sim.kick(Vector3(0,0,-12),"pass")
			for frame in range(25): sim.tick()
			var samples: Array[Dictionary] = sim.predict()
			var a_id: int = sim.choose_chaser(0,3,samples)
			var r_id: int = sim.choose_chaser(3,6,samples)
			require(a_id>=0 and a_id<3 and r_id>=3 and r_id<6,"AI team role assignment %d/%d"%[d,scenario_index])
			var targets: Array[Vector3] = []
			var bounded := true
			for i in range(7):
				var dest: Vector3 = sim.tactical_destination(i,a_id,r_id,samples)
				targets.append(dest)
				bounded=bounded and dest.is_finite() and absf(dest.x)<=EngineSim.HALF_WIDTH and absf(dest.z)<=EngineSim.HALF_LENGTH
			require(bounded and targets[6].z<=-17.5 and absf(targets[6].x)<=EngineSim.GOAL_HALF+0.65,"AI bounded roles and keeper %d/%d"%[d,scenario_index])
			var original: Vector3 = sim.target
			sim.target=Vector3(13,0,20)
			var same := true
			for i in range(7):
				same=same and targets[i].is_equal_approx(sim.tactical_destination(i,a_id,r_id,samples))
			sim.target=original
			require(same,"AI does not read drawn endpoint %d/%d"%[d,scenario_index])
	# Verify unique marking and separation as independent invariants.
	for d in range(4):
		for scenario_index in range(Scenarios.DATA.size()):
			sim.reset(Scenarios.DATA[scenario_index][2],0,d)
			var assignment: Dictionary = sim.assign_marks(1,3)
			require(assignment.size()==2 and assignment.has(4) and assignment.has(5) and assignment[4]!=assignment[5] and assignment[4]!=1 and assignment[5]!=1,"unique cover %d/%d"%[d,scenario_index])
			var crowded: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3(10,0,10),Vector3(-10,0,10),Vector3(10,0,-10),Vector3(-10,0,-10),Vector3(0,0,-21)]
			var v0: Vector3 = sim.separated_velocity(0,Vector3.ZERO,crowded)
			var v1: Vector3 = sim.separated_velocity(1,Vector3.ZERO,crowded)
			require(v0.x>0.0 and v1.x<0.0 and v0.is_equal_approx(-v1) and v0.length()<=sim.speed_limit(0) and v1.length()<=sim.speed_limit(1),"bounded symmetric separation %d/%d"%[d,scenario_index])
			var destination := Vector3(3,0,-16)
			var first_result := run_action(sim,destination)
			var first_state: Dictionary = sim.snapshot()
			var first_roles := [sim.active_ally,sim.active_rival,sim.marks.duplicate()]
			var restored: bool = sim.rewind()
			var second_result := run_action(sim,destination)
			require(restored and first_result==second_result and sim.snapshot()==first_state and first_roles==[sim.active_ally,sim.active_rival,sim.marks],"tactical deterministic replay %d/%d"%[d,scenario_index])
	# A curved gesture bows toward the drawn side but finishes at the chosen target.
	for distance in [8.0,14.0,20.0]:
		for strength in [0.8,1.0,1.2]:
			for bend_value in [-1.0,-0.6,0.0,0.6,1.0]:
				sim.reset([[0,-22.0+distance],[-10,10],[10,10],[-12,8],[12,8],[-12,15],[0,-21]],0,1)
				var aim := Vector3(0,1.0,-22.0)
				var plan: Dictionary = sim.launch_plan(aim,"shot",bend_value,strength)
				var cross: Dictionary = sim.aim_crossing(plan.origin,plan.velocity,plan.spin,aim,Vector3.FORWARD)
				require(cross.reached and cross.pos.distance_to(aim)<0.15,"shot target convergence %s/%s/%s"%[distance,strength,bend_value])
				var path: PackedVector3Array = sim.preview_path(aim,"shot",bend_value,strength)
				var side := 0.0
				var opposite := 0.0
				for point in path:
					if point.z<aim.z: continue
					side=maxf(side,point.x*signf(bend_value))
					opposite=maxf(opposite,-point.x*signf(bend_value))
				var valid_arc := side>0.015 and opposite<0.15 if absf(bend_value)>0.01 else absf(plan.velocity.x)<0.001
				require(valid_arc,"single arc bows to drawn side %s/%s/%s"%[distance,strength,bend_value])
	# Continuous contact: entry time, moving defenders, high balls, and separation.
	for radius in [0.35,0.48,0.65]:
		for speed in [2.0,4.0,8.0,16.0]:
			var start := Vector3(-speed*0.5,0.5,0)
			var finish_point := Vector3(speed*0.5,0.5,0)
			var t: float = sim.contact_fraction(start,finish_point,Vector3.ZERO,Vector3.ZERO,radius,1.28)
			require(absf(t-(0.5-radius/speed))<0.0001,"swept entry %s/%s"%[radius,speed])
			var moving: float = sim.contact_fraction(start,finish_point,Vector3(-speed*0.25,0,0),Vector3(speed*0.25,0,0),radius,1.28)
			require(absf(moving-maxf(0.0,0.5-radius/(speed*0.5)))<0.0001,"relative moving contact %s/%s"%[radius,speed])
			var miss: float = sim.contact_fraction(start+Vector3.UP*2,finish_point+Vector3.UP*2,Vector3.ZERO,Vector3.ZERO,radius,1.28)
			require(miss<0.0,"high ball stays out of reach %s/%s"%[radius,speed])
			var wide: float = sim.contact_fraction(start+Vector3(0,0,radius+0.1),finish_point+Vector3(0,0,radius+0.1),Vector3.ZERO,Vector3.ZERO,radius,1.28)
			require(wide<0.0,"wide ball misses player %s/%s"%[radius,speed])
	for height in [0.8,1.28,2.0]:
		var descending: float = sim.contact_fraction(Vector3(0,height+1.0,0),Vector3(0,height-0.5,0),Vector3.ZERO,Vector3.ZERO,0.48,height)
		require(absf(descending-2.0/3.0)<0.0001,"descending ball enters reach %s"%height)
	# The unified gesture is distance-driven and has a directional reach limit.
	sim.reset(empty_field,0,1)
	var previous_speed := 0.0
	for distance in [3.0,6.0,10.0,15.0,20.0,25.0,30.0]:
		var aim: Vector3 = sim.ball+Vector3.FORWARD*distance
		var plan: Dictionary = sim.launch_plan(aim,"auto",0.0,1.0)
		var horizontal := Vector2(plan.velocity.x,plan.velocity.z).length()
		require(sim.gesture_allowed(aim) and horizontal>previous_speed and plan.velocity.is_finite(),"auto distance strength %s"%distance)
		require(absf(plan.velocity.y)<0.001 if distance<=6.0 else plan.velocity.y>=0.0,"auto distance elevation %s"%distance)
		previous_speed=horizontal
	require(not sim.gesture_allowed(sim.ball+Vector3.FORWARD*40.0) and not sim.gesture_allowed(sim.ball+Vector3.BACK*5.0),"auto funnel rejects distant and backward endpoints")
	for bend in [-0.8,0.0,0.8]:
		sim.reset(empty_field,0,1)
		var aim := Vector3(0,1.2,-22)
		var plan: Dictionary = sim.launch_plan(aim,"auto",bend,1.0)
		var crossing: Dictionary = sim.aim_crossing(plan.origin,plan.velocity,plan.spin,aim,Vector3.FORWARD)
		require(crossing.reached and crossing.pos.distance_to(aim)<0.25,"auto goal convergence %s"%bend)
		require(sim.kick(aim,"auto",bend) and sim.launch_velocity.is_equal_approx(plan.velocity),"auto release uses fitted launch %s"%bend)
	# Keeper response is monotonic with impact speed, height and reach.
	for height in [0.2,0.8,1.4,2.2]:
		for reach in [0.1,0.35,0.6]:
			require(sim.keeper_response(12.0,height,reach)=="catch" and sim.keeper_response(35.0,height,reach)=="parry","keeper catch versus parry %s/%s"%[height,reach])
			for side in [-1.0,1.0]:
				var incoming := Vector3(side*3.0,1.0,-30.0)
				var result: Vector3 = sim.parry_velocity(incoming,Vector3(side*reach,height,-21),Vector3(0,0,-21))
				require(result.is_finite() and result.z>0 and result.x*side>0 and result.length()<=incoming.length()*0.72+0.001,"keeper parry dissipation %s/%s/%s"%[height,reach,side])
	# First-time kicks originate at the contact point rather than the resting foot.
	for height in [EngineSim.RADIUS,0.6,1.15]:
		for bend_value in [-0.5,0.0,0.5]:
			sim.reset(empty_field,0,1)
			sim.first_touch_point=sim.ball+Vector3(0.1,height-EngineSim.RADIUS,0.0)
			sim.first_touch_available=true
			var contact: Vector3 = sim.first_touch_point
			var aim := Vector3(0,1.0,-22.0)
			var plan: Dictionary = sim.launch_plan(aim,"auto",bend_value,1.0,true)
			var preview: PackedVector3Array = sim.preview_path(aim,"auto",bend_value,1.0,true)
			require(plan.origin.is_equal_approx(contact) and preview.size()>1 and preview[0].is_equal_approx(contact),"direct contact origin %s/%s"%[height,bend_value])
			require(sim.kick(aim,"auto",bend_value,1.0,true) and sim.first_time_kick and sim.windup<0.15 and sim.ball.is_equal_approx(contact),"direct faster release %s/%s"%[height,bend_value])
			require(sim.rewind() and sim.first_touch_available and sim.first_touch_point.is_equal_approx(contact),"direct rewind %s/%s"%[height,bend_value])
	# Fast friendly deliveries must be controlled if they actually touch the player.
	for speed in [20.0,30.0,40.0]:
		for receiver in [1,2]:
			var layout := [[-10,10],[-10,0],[10,0],[-12,-15],[12,-15],[10,-12],[0,-21]]
			layout[receiver]=[0,0]
			sim.reset(layout,0,1)
			sim.phase="flight"
			sim.owner=-1
			sim.kicker=0
			sim.ball=Vector3(-0.65,EngineSim.RADIUS,0)
			sim.velocity=Vector3(speed,0,0)
			sim.tick()
			require(sim.phase=="decision" and sim.owner==receiver and sim.passes==1,"fast friendly control %s/%s"%[speed,receiver])
		sim.reset([[-10,10],[-10,0],[10,0],[0,0],[12,-15],[10,-12],[0,-21]],0,1)
		sim.phase="flight"
		sim.owner=-1
		sim.kicker=0
		sim.ball=Vector3(-0.65,EngineSim.RADIUS,0)
		sim.velocity=Vector3(speed,0,0)
		sim.tick()
		require(sim.phase=="flight" and sim.ball_deflected,"fast rival deflection %s"%speed)
	# Maximum automatic spin must produce a substantial visible arc on both sides.
	for goal in [false,true]:
		for distance in [8.0,14.0,20.0]:
			for side in [-1.0,1.0]:
				var z_start: float = -22.0+distance if goal else 12.0
				sim.reset([[0,z_start],[-10,10],[10,10],[-12,8],[12,8],[-12,15],[0,-21]],0,1)
				var aim := Vector3(0,1.0 if goal else EngineSim.RADIUS,z_start-distance)
				var plan: Dictionary = sim.launch_plan(aim,"auto",side,1.0)
				var crossing: Dictionary = sim.aim_crossing(plan.origin,plan.velocity,plan.spin,aim,Vector3.FORWARD)
				require(crossing.reached and absf(crossing.pos.x)<0.16 and (not goal or absf(crossing.pos.y-aim.y)<0.16),"strong spin reaches target %s/%s/%s"%[goal,distance,side])
				var path: PackedVector3Array = sim.preview_path(aim,"auto",side,1.0)
				var sag := 0.0
				for point in path:
					if point.z<aim.z: break
					sag=maxf(sag,point.x*side)
				require(sag>=distance*0.075,"strong spin visible arc %s/%s/%s"%[goal,distance,side])
	quit(failures)
