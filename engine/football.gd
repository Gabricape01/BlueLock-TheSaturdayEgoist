extends RefCounted
## Headless simulation: metres, seconds, X lateral, -Z attacking.
const TeamAI = preload("res://engine/team_ai.gd")
const PlayerAI = preload("res://engine/player_ai.gd")
const TacticalMemory = preload("res://engine/tactical_memory.gd")
const HALF_WIDTH := 14.0
const HALF_LENGTH := 22.0
const GOAL_HALF := 3.66
const GOAL_HEIGHT := 2.44
const RADIUS := 0.11
const STEP := 1.0 / 60.0
const GESTURE_RANGE := 38.0
const GESTURE_HALF_ANGLE := 110.0
const PROFILES := [
	["Grise", 7.3, 10.0, 0.19, 0.90], ["Isagi", 7.1, 10.0, 0.13, 0.91],
	["Bachira", 7.8, 11.0, 0.18, 0.97], ["Rin", 7.6, 10.5, 0.14, 0.94],
	["Barou", 7.1, 9.0, 0.24, 0.86], ["Nagi", 6.8, 8.5, 0.21, 0.99],
	["BLMan", 5.5, 12.0, 0.18, 0.95], ["Alleato 4", 7.0, 9.5, 0.20, 0.90], ["Rivale 4", 7.0, 9.5, 0.20, 0.90]]
const LEVELS := [[0.78, 0.21, 1.20], [1.0, 0.0, 1.0], [1.08,-0.04,0.93], [1.16,-0.07,0.86]]
var players: Array[Dictionary] = []
var ball := Vector3.ZERO
var velocity := Vector3.ZERO
var spin := 0.0
var owner := 0
var kicker := -1
var phase := "decision"
var reason := ""
var elapsed := 0.0
var passes := 0
var interceptions := 0
var difficulty := 1
var kick_type := "pass"
var history: Array[Dictionary] = []
var trail: Array[Vector3] = []
var target := Vector3.ZERO
var launch_velocity := Vector3.ZERO
var launch_spin := 0.0
var windup := 0.0
var last_receiver := -1
var stopped_time := 0.0
var contact_cooldown := {}
var ball_deflected := false
var support_anchor: Array[Vector3] = []
var active_ally := -1
var active_rival := -1
var next_role_update := 0.0
var marks: Dictionary = {}
var last_contact := ""
var contact_serial := 0
var keeper_action := ""
var keeper_side := 0.0
var first_touch_point := Vector3.ZERO
var first_touch_available := false
var first_time_kick := false
var memory_enabled := false
var prior_lanes: Array=[]
var observed_lanes: Array=[]
var memory_cover := -1
var observation_pending := false
var observation_origin := Vector3.ZERO

# Optional training Flow: one full gauge at kickoff, +25 per completed pass.
# Enemy Flow charges through completed passes only on the two highest levels.
const FLOW_NAMES := ["Ego Shot","Meta Vision / Direct Shot","Monster Run","Destroyer Flow","Predator Press","Perfect Trap",""]
var flow_enabled := false
var flow_charge := 100
var flow_armed := false
var flow_actor := -1
var rival_charge := 0
var rival_flow := -1
var rival_uses := 0

# Preserve the original IDs (especially keeper 6), append the fourth outfield players.
static func allied(i: int) -> bool:
	return i>=0 and (i<3 or i==7)

static func rival_outfield(i: int) -> bool:
	return i in [3,4,5,8]

# Retain fixed actor IDs and keeper 6 in the campaign's two-a-side drill.
var pair_drill := false
# Hero mode (Score!-Hero-style draw): a per-step lateral acceleration schedule
# solved before the kick with the same integrator. Replayed verbatim in flight;
# cleared by any contact, so defenders and keeper still contest the ball.
const PATH_MAX_SPIN := 45.0
const SHOT_RANGE := 25.0
const SHOT_ANGLE := 70.0
const LONG_BALL := 22.0
const PATH_MAX_STEPS := 420
var spin_schedule := PackedFloat32Array()
var schedule_step := 0
var path_height := 0.0
# Hero AI (Ego Striker only): keeper narrows the angle and dives on shots,
# teammates attack box slots after a pass. Off in every other mode.
var hero_ai := false
const HERO_SLOTS := [Vector3(-2.8,0,-18.6),Vector3(2.8,0,-18.6),Vector3(0,0,-15.6),Vector3(-7.0,0,-14.5),Vector3(7.0,0,-14.5)]
const DIVE_REACH := 1.3
# Pressure on the ball carrier after a reception (real time, fixed steps).
const PRESS_RANGE := 7.0
const PRESS_DELAY := 0.6
const PRESS_PACE := 0.45
const TACKLE_RANGE := 0.95
var pressing := false
var press_time := 0.0
var one_two := -1
var tackler := -1
# Set pieces: "free_kick" (wall jumps on the kick) or "corner" (first ball lofted).
var set_piece := ""
var wall: Array = []
func benched(i: int) -> bool:
	return pair_drill and i in [2,5]

func team_ids(team: int) -> Array[int]:
	var ids: Array[int]=[]
	for i in range(players.size()):
		if benched(i): continue
		if (allied(i) if team==0 else rival_outfield(i)): ids.append(i)
	return ids

static func expand_layout(positions: Array) -> Array:
	var result := positions.duplicate(true)
	if result.size()!=7: return result
	# Pick wide free spots deterministically, avoiding overlaps with the existing layout.
	for side in [-1,1]:
		var best := Vector2.ZERO
		var best_score := -INF
		for x in [-12.0,-8.0,8.0,12.0]:
			for z in [-12.0,-6.0,0.0,6.0,12.0]:
				var p := Vector2(x,z)
				var gap := 100.0
				for q in result: gap=minf(gap,p.distance_to(Vector2(q[0],q[1])))
				var score := gap+0.12*absf(x)-0.07*absf(z-float(side)*6.0)
				if score>best_score:
					best_score=score
					best=p
		result.append([best.x,best.y])
	return result

func arm_flow() -> bool:
	if not flow_enabled or phase!="decision" or owner<0 or owner>=3 or flow_charge<100: return false
	flow_armed=not flow_armed
	return true

func flow_for(i: int) -> bool:
	return flow_enabled and i>=0 and (i==flow_actor or i==rival_flow or (flow_armed and i==owner))

func shot_bonus(direct: bool, is_shot: bool) -> float:
	if not is_shot or not flow_for(owner): return 1.0
	if owner==0: return 1.18
	if owner==1 and direct: return 1.15
	return 1.0

# Meta Vision ranks actual passing lanes using distance to the closest defender.
# This is a geometric hint, not a guarantee of success or an automated pass.
func lane_clearance(receiver: int) -> float:
	if owner<0 or receiver<0 or receiver>=players.size() or not allied(receiver) or receiver==owner: return 0.0
	var a := Vector2(ball.x,ball.z)
	var p: Vector3 = players[receiver].pos
	var b := Vector2(p.x,p.z)
	var gap := 99.0
	for i in team_ids(1):
		var q: Vector3 = players[i].pos
		gap=minf(gap,Vector2(q.x,q.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(q.x,q.z),a,b)))
	return gap


func reset(positions: Array, holder: int, level: int) -> void:
	configure_memory(false,[])
	move_used=false
	flow_charge=100
	flow_armed=false
	flow_actor=-1
	rival_charge=0
	rival_flow=-1
	rival_uses=0
	players.clear()
	for i in range(positions.size()):
		var p: Array = PROFILES[i]
		players.append({"name":p[0], "pos": Vector3(positions[i][0],0,positions[i][1]), "vel":Vector3.ZERO, "speed":p[1], "accel":p[2], "react":p[3], "control":p[4], "team":0 if allied(i) else 1, "face":Vector3.FORWARD if allied(i) else Vector3.BACK})
	support_anchor.clear()
	for p in players: support_anchor.append(p.pos)
	owner = holder
	kicker = -1
	difficulty = clampi(level,0,3)
	phase = "decision"
	reason = ""
	passes = 0
	interceptions = 0
	elapsed = 0.0
	last_receiver = -1
	stopped_time = 0.0
	windup = 0.0
	launch_velocity = Vector3.ZERO
	launch_spin = 0.0
	target = Vector3.ZERO
	kick_type = "pass"
	velocity = Vector3.ZERO
	spin = 0.0
	contact_cooldown.clear()
	ball_deflected = false
	active_ally = -1
	active_rival = -1
	next_role_update = 0.0
	marks.clear()
	last_contact=""
	contact_serial=0
	keeper_action=""
	keeper_side=0.0
	first_touch_point=Vector3.ZERO
	first_touch_available=false
	first_time_kick=false
	history.clear()
	trail.clear()
	spin_schedule=PackedFloat32Array()
	schedule_step=0
	pressing=false
	press_time=0.0
	tackler=-1
	one_two=-1
	set_piece=""
	wall=[]
	attach_ball()

# Called only by integrated match orchestration after a scenario reset.
func configure_memory(enabled: bool, confirmed: Array) -> void:
	memory_enabled=enabled
	prior_lanes=TacticalMemory.recent([],confirmed) if enabled and TacticalMemory.valid(confirmed) else []
	observed_lanes.clear()
	memory_cover=-1
	observation_pending=false
	observation_origin=Vector3.ZERO

func preferred_lane() -> int:
	return TacticalMemory.tendency(prior_lanes) if memory_enabled else -1

# Hero moments open with the holder turned towards goal (crosses from the wing).
func face_goal(i: int) -> void:
	var p: Vector3 = players[i].pos
	var d := Vector3(-p.x,0,-HALF_LENGTH-p.z)
	if d.length() > 0.5: players[i].face = d.normalized()
	if i == owner: attach_ball()

func attach_ball() -> void:
	if owner >= 0:
		var p: Dictionary = players[owner]
		ball = p.pos + p.face * 0.42 + Vector3.UP * RADIUS

func snapshot() -> Dictionary:
	return {"move_used":move_used,"players":players.duplicate(true),"ball":ball,"owner":owner,"passes":passes,"interceptions":interceptions,"last_receiver":last_receiver,"first_touch_point":first_touch_point,"first_touch_available":first_touch_available,"flow_charge":flow_charge,"flow_armed":flow_armed,"rival_charge":rival_charge,"rival_uses":rival_uses,"observed_lanes":observed_lanes.duplicate(),"pressing":pressing}

func rewind() -> bool:
	if history.is_empty():
		return false
	var state: Dictionary = history.pop_back()
	observed_lanes.assign(state.get("observed_lanes",[]))
	observation_pending=false
	observation_origin=Vector3.ZERO
	memory_cover=-1
	flow_charge=int(state.get("flow_charge",100))
	flow_armed=bool(state.get("flow_armed",false))
	flow_actor=-1
	rival_charge=int(state.get("rival_charge",0))
	rival_uses=int(state.get("rival_uses",0))
	rival_flow=-1
	move_used=state.get("move_used",false)
	players.assign(state.players)
	ball = state.ball
	owner = state.owner
	passes = state.passes
	interceptions = state.interceptions
	last_receiver = state.last_receiver
	velocity = Vector3.ZERO
	spin = 0.0
	elapsed = 0.0
	stopped_time = 0.0
	windup = 0.0
	kicker = -1
	launch_velocity = Vector3.ZERO
	launch_spin = 0.0
	target = Vector3.ZERO
	kick_type = "pass"
	phase = "decision"
	reason = "Rewind: prova un'altra traiettoria."
	trail.clear()
	spin_schedule=PackedFloat32Array()
	schedule_step=0
	contact_cooldown.clear()
	ball_deflected = false
	active_ally = -1
	active_rival = -1
	next_role_update = 0.0
	marks.clear()
	last_contact=""
	contact_serial=0
	keeper_action=""
	keeper_side=0.0
	first_touch_point=Vector3.ZERO
	first_touch_available=false
	first_time_kick=false
	first_touch_point=state.get("first_touch_point",Vector3.ZERO)
	first_touch_available=state.get("first_touch_available",false)
	pressing=bool(state.get("pressing",false))
	press_time=0.0
	tackler=-1
	one_two=-1
	return true

# A wide directional sector centred on the holder's facing, in world metres.
func gesture_allowed(destination: Vector3) -> bool:
	if owner<0 or not destination.is_finite(): return false
	var delta := Vector3(destination.x-ball.x,0,destination.z-ball.z)
	var facing: Vector3 = players[owner].face
	return delta.length()>=0.7 and delta.length()<=GESTURE_RANGE and facing.dot(delta.normalized())>=cos(deg_to_rad(GESTURE_HALF_ANGLE))

func automatic_goal(destination: Vector3) -> bool:
	return absf(destination.z+HALF_LENGTH)<0.05

func kick(destination: Vector3, kind: String, bend: float = 0.0, power: float = 1.0, first_time: bool = false) -> bool:
	if phase != "decision" or owner < 0 or kind not in ["pass", "lob", "shot", "auto"] or not destination.is_finite() or not is_finite(bend) or not is_finite(power):
		return false
	var delta := destination - ball
	var flat := Vector3(delta.x,0,delta.z)
	if flat.length() < 0.7 or (kind=="auto" and not gesture_allowed(destination)):
		return false
	history.append(snapshot())
	pressing=false
	one_two=-1
	move_used=false
	flow_actor=owner if flow_enabled and flow_armed and flow_charge>=100 else -1
	if flow_actor>=0: flow_charge=0
	flow_armed=false
	rival_flow=-1
	if flow_enabled and difficulty>=2 and rival_charge>=100:
		rival_flow=3+rival_uses%3
		rival_uses+=1
		rival_charge=0
	target = destination
	kick_type = ("shot" if automatic_goal(destination) else "pass") if kind=="auto" else kind
	kicker = owner
	support_anchor.clear()
	for p in players: support_anchor.append(p.pos)
	last_receiver = -1
	var direct := first_time and first_touch_available
	var plan := launch_plan(destination,kind,bend,power,direct)
	players[kicker].face = plan.face
	ball = plan.origin
	launch_velocity = plan.velocity
	launch_spin = plan.spin
	windup = 0.10 if direct else 0.29
	elapsed = 0.0
	stopped_time = 0.0
	contact_cooldown.clear()
	ball_deflected = false
	active_ally = -1
	active_rival = -1
	next_role_update = 0.0
	marks.clear()
	last_contact=""
	contact_serial=0
	keeper_action=""
	keeper_side=0.0
	first_touch_point=Vector3.ZERO
	first_touch_available=false
	first_time_kick=false
	first_time_kick=direct
	trail.clear()
	spin_schedule=PackedFloat32Array()
	schedule_step=0
	path_height=0.0
	phase = "windup"
	reason = ""
	return true

# Hero kick: the drawn line on the pitch (ground points, last one may be a goal
# point with height) guides the ball. power 0.7-1.35 from swipe speed, loft 0-1.
func path_kick(points: PackedVector3Array, power: float, loft: float, first_time: bool = false) -> bool:
	if phase != "decision" or owner < 0 or points.size() < 2: return false
	var plan := path_plan(points,power,loft,first_time)
	if plan.is_empty(): return false
	var destination: Vector3 = points[-1]
	if not kick(destination,"auto",0.0,power,first_time): return false
	kick_type = "shot" if bool(plan.goal) else ("lob" if loft>0.5 else "pass")
	players[kicker].face = plan.face
	ball = plan.origin
	launch_velocity = plan.velocity
	launch_spin = 0.0
	spin_schedule = plan.schedule
	schedule_step = 0
	path_height = float(plan.apex)
	return true

# A drawn line becomes ONE plausible bend: a quadratic arc from ball to end,
# bulging to the side the stroke mostly leans to. Loops and zigzags collapse.
static func single_arc(points: PackedVector3Array) -> PackedVector3Array:
	var a := points[0]
	var b := points[-1]
	var chord := Vector2(b.x-a.x,b.z-a.z)
	var length := chord.length()
	if length < 0.5: return points
	var normal := Vector2(-chord.y,chord.x)/length
	var lean := 0.0
	for q in points: lean += Vector2(q.x-a.x,q.z-a.z).dot(normal)
	var side := signf(lean)
	var bulge := 0.0
	for q in points:
		var d := Vector2(q.x-a.x,q.z-a.z).dot(normal)*side
		bulge = maxf(bulge,d)
	bulge = minf(bulge,length*0.3)*side
	var control := Vector2(a.x,a.z)+chord*0.5+normal*bulge*2.0
	var out := PackedVector3Array()
	for i in range(25):
		var t := i/24.0
		var p2 := Vector2(a.x,a.z).lerp(control,t).lerp(control.lerp(Vector2(b.x,b.z),t),t)
		out.append(Vector3(p2.x,RADIUS,p2.y))
	out[-1] = b
	return out

func shot_allowed(destination: Vector3) -> bool:
	if owner < 0: return false
	var p: Vector3 = players[owner].pos
	var to_goal := Vector2(-p.x,-HALF_LENGTH-p.z)
	if to_goal.length() > SHOT_RANGE: return false
	return rad_to_deg(absf(atan2(to_goal.x,-to_goal.y))) <= SHOT_ANGLE and automatic_goal(destination)

func stroke_length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1,points.size()): total += Vector2(points[i].x-points[i-1].x,points[i].z-points[i-1].z).length()
	return total

# A ground ball that would cross a defender, or a long ball, is lifted.
func auto_loft(points: PackedVector3Array) -> float:
	if set_piece == "corner" and passes == 0: return 1.0
	var arc := single_arc(points)
	if stroke_length(arc) > LONG_BALL: return 1.0
	var end := arc[-1]
	for i in team_ids(1):
		var q: Vector3 = players[i].pos
		if Vector2(end.x-q.x,end.z-q.z).length() < 1.6: continue
		for k in range(2,arc.size()-1):
			if Vector2(arc[k].x-q.x,arc[k].z-q.z).length() < 1.3: return 1.0
	return 0.0

static func resample(points: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array([points[0]])
	var carry := 0.0
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var seg := Vector2(b.x-a.x,b.z-a.z).length()
		if seg < 0.0001: continue
		var d := step-carry
		while d <= seg:
			out.append(a.lerp(b,d/seg))
			d += step
		carry = seg-(d-step)
	if out[-1].distance_to(points[-1]) > 0.05: out.append(points[-1])
	return out

# Pure-pursuit steering solved before the kick, recorded as a spin schedule.
func steer(origin: Vector3, v0: Vector3, path: PackedVector3Array, goal: bool) -> Dictionary:
	var chord := Vector2(path[-1].x-path[0].x,path[-1].z-path[0].z)
	var lean := 0.0
	for q in path: lean += Vector2(q.x-path[0].x,q.z-path[0].z).dot(Vector2(-chord.y,chord.x))
	var bend := signf(lean)
	var p := origin
	var v := v0
	var schedule := PackedFloat32Array()
	var index := 0
	var apex := p.y
	var end := path[-1]
	var crossing := {}
	var miss := INF
	for step in range(PATH_MAX_STEPS):
		miss = minf(miss,Vector2(end.x-p.x,end.z-p.z).length())
		var flat := Vector3(v.x,0,v.z)
		var speed := flat.length()
		if speed < 0.4: break
		while index < path.size()-1 and Vector2(path[index+1].x-p.x,path[index+1].z-p.z).length() <= Vector2(path[index].x-p.x,path[index].z-p.z).length():
			index += 1
		var look_ahead := clampf(speed*0.22,1.1,3.2)
		var look := end
		for j in range(index,path.size()):
			if Vector2(path[j].x-p.x,path[j].z-p.z).length() >= look_ahead:
				look = path[j]
				break
		var curve := 0.0
		var remaining := Vector2(end.x-p.x,end.z-p.z)
		var heading := flat/speed
		if remaining.length() > 0.6 and Vector2(heading.x,heading.z).dot(remaining.normalized()) > 0.0:
			var d := Vector3(look.x-p.x,0,look.z-p.z)
			var dist := maxf(d.length(),0.3)
			var lateral := Vector3(-heading.z,0,heading.x)
			curve = clampf(2.0*speed*speed*d.normalized().dot(lateral)/dist,-PATH_MAX_SPIN,PATH_MAX_SPIN)
			# One bend only: lateral force never flips to the other side.
			if bend != 0.0 and signf(curve) == signf(lateral.dot(Vector3(-chord.y,0,chord.x))*bend): curve = 0.0
		elif goal:
			curve = 0.0
		else:
			schedule.append(0.0)
			break
		schedule.append(curve)
		var next := advance_ball(p,v,curve,STEP)
		var q: Vector3 = next.pos
		if goal and p.z > -HALF_LENGTH and q.z <= -HALF_LENGTH:
			var f := (-HALF_LENGTH-p.z)/(q.z-p.z)
			crossing = {"pos":p.lerp(q,f),"time":(step+f)*STEP}
			break
		p = q
		v = next.vel
		apex = maxf(apex,p.y)
		if absf(p.x) > HALF_WIDTH or absf(p.z) > HALF_LENGTH: break
	if not crossing.is_empty(): miss = absf(float(crossing.pos.x)-end.x)
	return {"schedule":schedule,"crossing":crossing,"apex":apex,"end":p,"miss":miss}

func path_plan(points: PackedVector3Array, power: float, loft: float, first_time: bool = false) -> Dictionary:
	if owner < 0 or points.size() < 2: return {}
	for q in points:
		if not q.is_finite(): return {}
	var destination: Vector3 = points[-1]
	if not gesture_allowed(destination): return {}
	var goal := automatic_goal(destination)
	if goal and not shot_allowed(destination): return {}
	var path := resample(single_arc(points),0.5)
	if path.size() < 2: return {}
	var length := 0.0
	for i in range(1,path.size()): length += Vector2(path[i].x-path[i-1].x,path[i].z-path[i-1].z).length()
	if length < 0.7: return {}
	var direct := first_time and first_touch_available
	var first := Vector3(path[1].x-path[0].x,0,path[1].z-path[0].z).normalized()
	var origin: Vector3 = first_touch_point if direct else players[owner].pos + first*0.42 + Vector3.UP*RADIUS
	var p := clampf(power,0.7,1.35)
	var speed := sqrt(2.0*2.9*length+5.5*5.5)
	if loft > 0.0 or goal: speed = lerpf(speed,clampf(length*0.85+10.0,12.0,32.0),smoothstep(6.0,26.0,length))
	if goal: speed = maxf(speed,clampf(length*1.1+10.0,12.0,32.0))
	speed *= p*shot_bonus(direct,goal)
	if loft > 0.0 and not goal: speed *= lerpf(1.0,0.82,loft)
	var time := length/speed
	var up := 0.0
	if goal: up = (destination.y-origin.y)/maxf(time,0.1)+0.5*9.81*time
	elif loft > 0.0: up = loft*maxf(0.5*9.81*time,sqrt(2.0*9.81*2.5))
	# A tight line drawn too fast cannot be followed: ease the pace until the
	# ball can actually bend along it (all before the kick, no correction in flight).
	var result := {}
	var base_up := up
	for pace in [1.0,0.9,0.8,0.7,0.62]:
		var v: float = speed*float(pace)
		up = base_up*(1.0/float(pace) if loft > 0.0 and not goal else 1.0)
		if goal:
			var t: float = length/v
			up = (destination.y-origin.y)/maxf(t,0.1)+0.5*9.81*t
		for attempt in range(5):
			result = steer(origin,first*v+Vector3.UP*up,path,goal)
			if not goal or result.crossing.is_empty(): break
			var error: float = destination.y-float(result.crossing.pos.y)
			if absf(error) < 0.05: break
			up = clampf(up+clampf(error/maxf(float(result.crossing.time),0.05),-4.0,4.0),-8.0,18.0)
		if float(result.miss) < (0.5 if goal else 1.0):
			speed = v
			break
		speed = v
	return {"origin":origin,"face":first,"velocity":first*speed+Vector3.UP*up,"schedule":result.schedule,"goal":goal,"apex":result.apex,"end":result.end,"crossing":result.crossing}

# Side-effect-free flight preview of a path plan (same integrator and schedule).
func path_preview(plan: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	if plan.is_empty(): return out
	var p: Vector3 = plan.origin
	var v: Vector3 = plan.velocity
	var schedule: PackedFloat32Array = plan.schedule
	out.append(p)
	for i in range(240):
		var c := schedule[i] if i < schedule.size() else 0.0
		var next := advance_ball(p,v,c,STEP)
		p = next.pos
		v = next.vel
		if i%3==2: out.append(p)
		if absf(p.x)>HALF_WIDTH or absf(p.z)>HALF_LENGTH or v.length()<0.2: break
	return out

# Shared, side-effect-free launch calculation for the gesture preview and actual kick.
func launch_plan(destination: Vector3, kind: String, bend: float, power: float, first_time: bool = false) -> Dictionary:
	var flat := Vector3(destination.x-ball.x,0,destination.z-ball.z)
	var face := flat.normalized()
	var direct := first_time and first_touch_available
	var origin: Vector3 = first_touch_point if direct else players[owner].pos + face * 0.42 + Vector3.UP * RADIUS
	flat = Vector3(destination.x-origin.x,0,destination.z-origin.z)
	var distance := flat.length()
	var speed := sqrt(2.0 * 2.9 * distance + 5.5 * 5.5)
	if kind == "shot": speed = clampf(distance * 1.45 + 9.0, 15.0, 31.0)
	if kind == "lob": speed = clampf(distance * 0.8 + 4.0, 7.0, 17.0)
	var auto_goal := kind=="auto" and automatic_goal(destination)
	if kind=="auto":
		# Smooth transition from short ground balls to powerful long deliveries.
		var strength := smoothstep(7.0,28.0,distance)
		speed=lerpf(speed,clampf(distance*0.85+10.0,12.0,32.0),strength)
		if auto_goal: speed=maxf(speed,clampf(distance*1.1+10.0,12.0,32.0))
	speed *= clampf(power,0.7,1.3)*shot_bonus(direct,kind=="shot" or auto_goal)
	var time := distance / speed
	var up := 0.0
	if kind == "lob": up = 0.5 * 9.81 * time + 0.12
	if kind == "shot": up = (destination.y - origin.y) / maxf(time,0.1) + 0.5 * 9.81 * time
	if kind=="auto":
		if auto_goal: up=(destination.y-origin.y)/maxf(time,0.1)+0.5*9.81*time
		else: up=smoothstep(9.0,27.0,distance)*0.5*9.81*time
	# Bend denotes the side of the drawn arc, not the side of acceleration.
	# Launch outwards, then curve back towards the chosen endpoint.
	var initial_spin := -clampf(bend,-1.0,1.0) * (lerpf(5.0,12.0,smoothstep(6.0,24.0,distance)) if kind=="auto" else (12.0 if kind=="shot" else 5.0))
	var initial_velocity := flat.normalized() * speed + Vector3.UP * up
	if kind=="auto" and absf(bend)>0.001:
		# Scale spin with speed and distance: a long powerful shot needs much
		# more lateral acceleration than a short pass to show the same arc.
		var strength := clampf(2.2*speed*speed/maxf(distance,2.0),12.0,52.0)
		if owner==2 and flow_for(owner) and not auto_goal: strength*=1.28
		initial_spin=-clampf(bend,-1.0,1.0)*strength
		return solve_auto_arc(destination,flat.normalized(),speed,up,initial_spin,direct,auto_goal,power)
	if kind=="shot" or auto_goal or absf(bend)>0.001:
		var normal := Vector3.FORWARD if (kind=="shot" or auto_goal) and destination.z<origin.z else flat.normalized()
		var lateral := Vector3(-normal.z,0,normal.x)
		var heading := flat.normalized()
		# Solve the launch parameters using the actual integrator, not a scripted path.
		# No correction takes place once the ball is in flight.
		for iteration in range(6):
			origin = first_touch_point if direct else players[owner].pos + heading*0.42 + Vector3.UP*RADIUS
			initial_velocity=heading*speed+Vector3.UP*up
			var crossing := aim_crossing(origin,initial_velocity,initial_spin,destination,normal)
			if not crossing.reached: break
			var error: Vector3 = destination-crossing.pos
			var side_error := error.dot(lateral)
			if absf(side_error)<0.035 and (not (kind=="shot" or auto_goal) or absf(error.y)<0.035): break
			heading=(heading+lateral*clampf(side_error/maxf(distance,0.7),-0.18,0.18)).normalized()
			if kind=="shot" or auto_goal:
				up=clampf(up+clampf(error.y/maxf(float(crossing.time),0.05),-4.0,4.0),-8.0,18.0)
		origin = first_touch_point if direct else players[owner].pos + heading*0.42 + Vector3.UP*RADIUS
		initial_velocity=heading*speed+Vector3.UP*up
		face=heading
	return {"origin":origin,"face":face,"velocity":initial_velocity,"spin":initial_spin}

# Fit a stronger but physically reachable single arc. All corrections happen
# before the kick. If a tight bend cannot reach the target, reduce spin.
func solve_auto_arc(destination: Vector3, direction: Vector3, speed: float, base_up: float, curve: float, direct: bool, goal: bool, power: float) -> Dictionary:
	var normal := Vector3.FORWARD if goal else direction
	var lateral := Vector3(-normal.z,0,normal.x)
	var distance := maxf(0.7,Vector3(destination.x-ball.x,0,destination.z-ball.z).length())
	var fallback := {}
	var best_error := INF
	for attempt in range(7):
		var heading := direction
		var up := base_up
		var trial_spin := curve*pow(0.72,attempt)
		# Start with an outward heading; the spin bends the ball back in.
		heading=(direction-lateral*clampf(trial_spin*distance/(2.5*speed*speed),-0.8,0.8)).normalized()
		for iteration in range(16):
			var origin: Vector3 = first_touch_point if direct else players[owner].pos+heading*0.42+Vector3.UP*RADIUS
			var v := heading*speed+Vector3.UP*up
			var hit := aim_crossing(origin,v,trial_spin,destination,normal)
			if not hit.reached: break
			var error: Vector3 = destination-hit.pos
			var side_error := error.dot(lateral)
			var score := absf(side_error)+(absf(error.y) if goal else 0.0)
			if score<best_error:
				best_error=score
				fallback={"origin":origin,"face":heading,"velocity":v,"spin":trial_spin}
			if absf(side_error)<0.06 and (not goal or absf(error.y)<0.06):
				return {"origin":origin,"face":heading,"velocity":v,"spin":trial_spin}
			heading=(heading+lateral*clampf(side_error/distance,-0.28,0.28)).normalized()
			if heading.dot(normal)<0.35: break
			if goal: up=clampf(up+clampf(error.y/maxf(float(hit.time),0.05),-4.0,4.0),-8.0,18.0)
	# Straight physical solution is preferable to a ball that never reaches.
	if best_error<0.15: return fallback
	return launch_plan(destination,"auto",0.0,power,direct)

# Interpolated crossing of the target plane, using the same fixed-step physics as play.
func aim_crossing(origin: Vector3, initial_velocity: Vector3, initial_spin: float, destination: Vector3, normal: Vector3) -> Dictionary:
	var p := origin
	var v := initial_velocity
	var curve := initial_spin
	for i in range(240):
		var next := advance_ball(p,v,curve,STEP)
		var q: Vector3 = next.pos
		var before := (p-destination).dot(normal)
		var after := (q-destination).dot(normal)
		if before<0.0 and after>=0.0:
			var fraction := -before/(after-before)
			return {"reached":true,"pos":p.lerp(q,fraction),"time":(i+fraction)*STEP}
		p=q
		v=next.vel
		curve=next.spin
		if v.length()<0.2: break
	return {"reached":false,"pos":p,"time":0.0}

func preview_path(destination: Vector3, kind: String, bend: float, power: float, first_time: bool = false) -> PackedVector3Array:
	var points := PackedVector3Array()
	if phase != "decision" or owner < 0 or kind not in ["pass","lob","shot","auto"] or not destination.is_finite() or not is_finite(bend) or not is_finite(power) or Vector2(destination.x-ball.x,destination.z-ball.z).length() < 0.7:
		return points
	var plan := launch_plan(destination,kind,bend,power,first_time)
	var p: Vector3 = plan.origin
	var v: Vector3 = plan.velocity
	var curve: float = plan.spin
	points.append(p)
	for i in range(240):
		var next := advance_ball(p,v,curve,STEP)
		p = next.pos
		v = next.vel
		curve = next.spin
		if i % 4 == 3 or absf(p.x)>HALF_WIDTH or absf(p.z)>HALF_LENGTH:
			points.append(p)
		if absf(p.x)>HALF_WIDTH or absf(p.z)>HALF_LENGTH or v.length()<0.2:
			break
	return points

# Same integrator is used for real ball and prediction; no target snapping.
func advance_ball(pos: Vector3, vel: Vector3, curve: float, dt: float) -> Dictionary:
	var flat := Vector3(vel.x,0,vel.z)
	var on_ground := pos.y <= RADIUS + 0.001 and vel.y <= 0.0
	if flat.length() > 0.01:
		var lateral := Vector3(-flat.z,0,flat.x).normalized()
		flat += lateral * curve * dt
		flat = flat.move_toward(Vector3.ZERO, (2.9 if on_ground else 0.27) * dt)
	vel.x = flat.x
	vel.z = flat.z
	vel.y = 0.0 if on_ground else vel.y - 9.81 * dt
	pos += vel * dt
	# A resting ball is already on the ground. Vector3 float rounding can
	# make its y slightly smaller than RADIUS; do not apply impact damping
	# every tick or a ground pass loses speed far too quickly.
	if on_ground:
		pos.y = RADIUS
	elif pos.y < RADIUS:
		pos.y = RADIUS
		vel.y = -vel.y * 0.42 if vel.y < -1.15 else 0.0
		vel.x *= 0.92
		vel.z *= 0.92
	return {"pos":pos,"vel":vel,"spin":curve * exp(-0.65 * dt)}

func predict() -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	var p := ball
	var v := velocity
	var s := spin
	# Eight 60 Hz simulation steps per future sample, 2.4 s horizon.
	for i in range(18):
		for j in range(8):
			var next := advance_ball(p,v,s,STEP)
			p = next.pos
			v = next.vel
			s = next.spin
		if absf(p.x) > HALF_WIDTH or absf(p.z) > HALF_LENGTH:
			break
		samples.append({"pos":p,"time":(i+1)*8*STEP})
	return samples

# Keeper off his line on the ball-goal axis: further out when the ball is close.
func keeper_angle(ground: Vector3) -> Vector3:
	var g := Vector3(0,0,-HALF_LENGTH)
	var d := ground-g
	if d.length() < 0.5: return Vector3(0,0,-21.2)
	var off := clampf(d.length()*0.13,0.9,3.2)
	var t := g+d.normalized()*off
	return Vector3(clampf(t.x,-GOAL_HALF+0.3,GOAL_HALF-0.3),0,clampf(t.z,-21.5,-17.5))

func place_keeper() -> void:
	if players.size() > 6: players[6].pos = keeper_angle(Vector3(ball.x,0,ball.z))

# Greedy, stable box slots from positions at the kick: near post, far post,
# penalty spot, edges of the box.
func hero_slot(i: int, chaser: int) -> Vector3:
	var taken: Array = []
	for j in team_ids(0):
		if j == chaser: continue
		var best := -1
		var best_d := INF
		for k in range(HERO_SLOTS.size()):
			if k in taken: continue
			var d := Vector3(support_anchor[j]).distance_to(HERO_SLOTS[k])
			if d < best_d:
				best_d = d
				best = k
		if best < 0: return Vector3(INF,0,INF)
		taken.append(best)
		if j == i: return HERO_SLOTS[best]
	return Vector3(INF,0,INF)

# Off-ball runs (Ego Striker): the passer goes for the one-two, wide players
# overlap down the wing, central players cut to the far post.
func hero_run(i: int, chaser: int) -> Vector3:
	var a: Vector3 = support_anchor[i] if i < support_anchor.size() else players[i].pos
	var side := signf(a.x) if absf(a.x) > 0.3 else (1.0 if i%2==0 else -1.0)
	var dest := Vector3.ZERO
	if (i == kicker or i == one_two) and i != chaser:
		dest = Vector3(clampf(target.x-side*4.0,-9.0,9.0),0,maxf(target.z-6.0,-17.5))
	elif absf(a.x) > 6.0:
		dest = Vector3(side*10.5,0,clampf(ball.z-7.0,-18.0,10.0))
	else:
		dest = Vector3(-side*2.8,0,-17.2)
	return Vector3(clampf(dest.x,-HALF_WIDTH+0.5,HALF_WIDTH-0.5),0,clampf(dest.z,-HALF_LENGTH+1.0,HALF_LENGTH-0.5))

func start_pressure() -> void:
	pressing = hero_ai
	press_time = 0.0
	tackler = -1
	support_anchor.clear()
	for p in players: support_anchor.append(p.pos)
	# The passer keeps running for the return ball (give-and-go).
	one_two = kicker if allied(kicker) and kicker != owner else -1
	kicker = -1
	target = ball

# While the carrier decides, nearby defenders close him down and slide in;
# the keeper comes out low when he is in the box; teammates keep moving.
func press_tick(dt: float) -> void:
	if not pressing or phase != "decision" or owner < 0 or not allied(owner): return
	press_time += dt
	var carrier: Vector3 = players[owner].pos
	var in_box := carrier.z < -15.0 and absf(carrier.x) < 9.0
	for i in range(players.size()):
		if benched(i) or i == owner: continue
		var p: Dictionary = players[i]
		var dest: Vector3 = p.pos
		var pace := PRESS_PACE
		if i == 6:
			dest = carrier if in_box else keeper_angle(Vector3(carrier.x,0,carrier.z))
			pace = 0.6 if in_box else 0.5
		elif not allied(i):
			if carrier.distance_to(p.pos) > PRESS_RANGE: continue
			dest = carrier
		else:
			dest = hero_run(i,-1)
			pace = 0.5
		if press_time < PRESS_DELAY + reaction(i): continue
		var delta: Vector3 = dest-p.pos
		delta.y = 0.0
		var desired := delta.normalized()*minf(speed_limit(i)*pace,delta.length()*4.0)
		p.vel = p.vel.move_toward(desired,p.accel*dt)
		p.pos += p.vel*dt
		if p.vel.length() > 0.2: p.face = p.vel.normalized()
		if not allied(i) and p.pos.distance_to(carrier) < (1.1 if i == 6 else TACKLE_RANGE):
			tackler = i
			contact_serial += 1
			last_contact = "tackle"
			interceptions += 1
			owner = i
			pressing = false
			finish("lost","Uscita bassa di "+str(p.name)+"!" if i == 6 else "Scivolata di "+str(p.name)+"!")
			attach_ball()
			return

func reaction(i: int) -> float:
	return maxf(0.035, (players[i].react + (LEVELS[difficulty][1] if not allied(i) else 0.0))*(0.50 if i==3 and flow_for(i) else 1.0))

func speed_limit(i: int) -> float:
	return players[i].speed * (LEVELS[difficulty][0] if not allied(i) else 1.0)*(1.25 if i in [2,4] and flow_for(i) else 1.0)

func reach_distance(i: int, time: float, direction: Vector3) -> float:
	var p := players[i]
	var t := maxf(0.0,time - maxf(0.0,reaction(i)-elapsed))
	var start := clampf(p.vel.dot(direction),0.0,speed_limit(i))
	var cap := speed_limit(i)
	var ramp := minf(t,(cap-start)/p.accel)
	return start*ramp + 0.5*p.accel*ramp*ramp + cap*(t-ramp)

func intercept_point(i: int, samples: Array[Dictionary]) -> Vector3:
	var p := players[i]
	var best := Vector3(ball.x,0,ball.z)
	var best_gap := INF
	for sample in samples:
		var point: Vector3 = sample.pos
		if point.y > (2.45 if i == 6 else (1.72 if i==5 and flow_for(i) else 1.35)): continue
		if i == 6 and point.z > -17.3: continue
		var flat := Vector3(point.x,0,point.z)
		var delta: Vector3 = flat-p.pos
		var gap := delta.length()-reach_distance(i,sample.time,delta.normalized())
		if gap < best_gap:
			best_gap = gap
			best = flat
		if gap <= 0.48: return flat
	return best

# Roles are recomputed from reachable ball samples, not the user's drawn endpoint.
# Only one primary challenger per outfield team; nearby players may still make contact.
func choose_chaser(first: int, last: int, samples: Array[Dictionary], incumbent: int = -1) -> int:
	var ids: Array=range(first,last)
	if first==0 and last==3: ids=team_ids(0)
	elif first==3 and last==6: ids=team_ids(1)
	var best := -1
	var best_score := INF
	for i in ids:
		if i == kicker and (elapsed < 0.48 or (not ball_deflected and velocity.length()>0.8)): continue
		var p: Dictionary = players[i]
		var score: float = 100.0 + p.pos.distance_to(Vector3(ball.x,0,ball.z))
		for sample in samples:
			var point: Vector3 = sample.pos
			if point.y > (1.72 if i==5 and flow_for(i) else 1.35): continue
			var delta: Vector3 = Vector3(point.x,0,point.z)-p.pos
			var gap := delta.length()-reach_distance(i,sample.time,delta.normalized())
			var cost: float = sample.time + maxf(0.0,gap)/speed_limit(i)*2.0
			if cost < score: score=cost
		score-=PlayerAI.challenge_bonus(i,p.pos.distance_to(ball),ball.y)
		if i==incumbent: score-=0.18 # avoid swapping on marginal improvements
		if score<best_score:
			best_score=score
			best=i
	return best

# Shared coordinator: one challenger per side, unique off-ball marks.
func assign_marks(ally_chaser: int, rival_chaser: int) -> Dictionary:
	var attackers := team_ids(0)
	var defenders := team_ids(1)
	attackers.erase(ally_chaser)
	defenders.erase(rival_chaser)
	return TeamAI.assign(players,defenders,attackers,marks)

func tactical_roles(team: int) -> Dictionary:
	return TeamAI.roles(team_ids(team),active_ally if team==0 else active_rival,{} if team==0 else marks,team==0)

# Repulsion is a steering preference, not teleportation or collision-driven ball movement.
func separated_velocity(i: int, desired: Vector3, positions: Array[Vector3]) -> Vector3:
	var repel := Vector3.ZERO
	for j in range(positions.size()):
		if j==i: continue
		var delta := positions[i]-positions[j]
		var distance := delta.length()
		if distance>=0.95: continue
		var normal := delta/distance if distance>0.001 else (Vector3.RIGHT if i<j else Vector3.LEFT)
		repel+=normal*(0.95-distance)*5.0
	return (desired+repel.limit_length(2.2)).limit_length(speed_limit(i))

func tactical_destination(i: int, ally_chaser: int, rival_chaser: int, samples: Array[Dictionary]) -> Vector3:
	var p: Dictionary = players[i]
	var ground := Vector3(ball.x,0,ball.z)
	if i==6:
		if hero_ai and kick_type!="shot":
			# Claims a ball played into his area, otherwise narrows the angle.
			if target.z < -16.5 and absf(target.x) < 6.0:
				var claim := intercept_point(i,samples)
				return Vector3(clampf(claim.x,-6.0,6.0),0,clampf(claim.z,-21.5,-15.0))
			return keeper_angle(ground)
		var keeper_target := intercept_point(i,samples)
		return Vector3(clampf(keeper_target.x,-GOAL_HALF-0.65,GOAL_HALF+0.65),0,clampf(keeper_target.z,-21.5,-17.5))
	if i==ally_chaser or i==rival_chaser:
		return intercept_point(i,samples)
	if hero_ai and allied(i) and ground.z<0.0:
		return hero_run(i,ally_chaser)
	var anchor: Vector3 = support_anchor[i]
	var dest := anchor
	if allied(i):
		var side := -1.0 if anchor.x<0.0 else 1.0
		if i==1:
			# Isagi checks into a diagonal passing lane.
			dest=Vector3(ground.x+side*4.5,0,ground.z-3.0)
		elif i==2:
			# Bachira holds width before a deterministic curved run.
			dest=Vector3(ground.x+side*(6.0+sin(elapsed*2.0)),0,ground.z-2.0-elapsed)
		elif i==7:
			dest=Vector3(ground.x+side*8.0,0,ground.z+3.0)
		else:
			# Grise advances toward a finishing lane rather than chasing his own pass.
			dest=Vector3(ground.x+side*3.0,0,ground.z-5.0)
		dest=anchor.lerp(dest,0.65)
		dest=PlayerAI.support_destination(i,players,team_ids(0),team_ids(1),ground,dest,-1.0,HALF_WIDTH,HALF_LENGTH)
	else:
		# Assign distinct cover targets; preserve goal-side positioning.
		var marked: int = marks.get(i,-1)
		var mark: Vector3 = players[marked].pos if marked>=0 else ground
		dest=TeamAI.goal_side(mark,Vector3(0,0,-HALF_LENGTH))
		if i==4: dest=dest.lerp(ground,0.25)
		if i==5: dest=dest.lerp(anchor,0.35)
		dest=anchor.lerp(dest,0.65)
		if i==memory_cover: dest=TacticalMemory.bias(dest,preferred_lane())
	return Vector3(clampf(dest.x,-HALF_WIDTH+0.25,HALF_WIDTH-0.25),0,clampf(dest.z,-HALF_LENGTH+0.25,HALF_LENGTH-0.25))

# Earliest swept contact between moving player and moving ball, including reachable height.
# Returns -1 if their contact volumes never overlap during this simulation step.
func contact_fraction(old_ball: Vector3, new_ball: Vector3, old_player: Vector3, new_player: Vector3, radius: float, max_height: float) -> float:
	var a := Vector2(old_ball.x-old_player.x,old_ball.z-old_player.z)
	var b := Vector2(new_ball.x-new_player.x,new_ball.z-new_player.z)-a
	var lo := 0.0
	var hi := 1.0
	var c := a.length_squared()-radius*radius
	var speed_sq := b.length_squared()
	if speed_sq<0.00000001:
		if c>0.0: return -1.0
	else:
		var dot := a.dot(b)
		var disc := dot*dot-speed_sq*c
		if disc<0.0: return -1.0
		lo=maxf(lo,(-dot-sqrt(disc))/speed_sq)
		hi=minf(hi,(-dot+sqrt(disc))/speed_sq)
	var dy := new_ball.y-old_ball.y
	if absf(dy)<0.000001:
		if old_ball.y>max_height: return -1.0
	elif dy>0.0:
		hi=minf(hi,(max_height-old_ball.y)/dy)
	else:
		lo=maxf(lo,(max_height-old_ball.y)/dy)
	if lo>hi: return -1.0
	return lo

# Separate a catch from a parry using actual impact speed and reach.
# Friendly first touch absorbs fast deliveries inside the actual contact volume.
# Opponents retain the original interception difficulty; contested balls remain loose.
func control_limit(i: int, height: float) -> float:
	var p: Dictionary = players[i]
	if i==6: return 32.0
	if allied(i): return 42.0+6.0*float(p.control)
	var limit: float = 10.0+9.0*float(p.control)
	if i==5 and height>0.45: limit+=2.0
	if i==5 and flow_for(i): limit+=10.0
	return limit

func keeper_response(relative_speed: float, height: float, distance: float) -> String:
	if hero_ai: return "catch" if relative_speed <= 15.0 and distance < 0.45 else "parry"
	var limit := lerpf(28.0,22.0,smoothstep(0.55,2.4,height))
	limit-=4.0*smoothstep(0.2,0.65,distance)
	return "catch" if relative_speed<=limit else "parry"

func parry_velocity(incoming: Vector3, impact: Vector3, keeper_pos: Vector3) -> Vector3:
	var side := signf(impact.x-keeper_pos.x)
	if is_zero_approx(side): side=1.0 if incoming.x>=0.0 else -1.0
	# Redirect away from the goal, dissipate kinetic energy, never teleport.
	var result := Vector3(side*maxf(2.0,absf(incoming.x)*0.45),maxf(0.5,absf(incoming.y)*0.28),maxf(2.0,absf(incoming.z)*0.36))
	return result.limit_length(incoming.length()*0.72)

func finish(result: String, text: String) -> void:
	phase = result
	flow_actor=-1
	rival_flow=-1
	reason = text
	velocity = Vector3.ZERO
	for p in players: p.vel = Vector3.ZERO

func tick(dt: float = STEP) -> void:
	if phase=="burst":
		tick_move(dt)
		return
	if phase == "windup":
		windup -= dt
		if windup <= 0.0:
			velocity = launch_velocity
			spin = launch_spin
			owner = -1
			phase = "flight"
			observation_pending=memory_enabled and allied(kicker) and kick_type in ["pass","lob"]
			observation_origin=ball
		return
	if phase != "flight": return
	elapsed += dt
	var old := ball
	if not spin_schedule.is_empty():
		spin = spin_schedule[schedule_step] if schedule_step < spin_schedule.size() else 0.0
		schedule_step += 1
	var next := advance_ball(ball,velocity,spin,dt)
	ball = next.pos
	velocity = next.vel
	spin = next.spin
	if trail.is_empty() or ball.distance_to(trail[-1]) > 0.32:
		trail.append(ball)
		if trail.size() > 35: trail.pop_front()
	# Player motion and goalkeeper movement are independent of the drawn endpoint.
	# The kicker supports the play rather than chasing their own active pass.
	# A deflection or a nearly stopped loose ball permits recovery.
	var future := predict()
	if elapsed >= next_role_update or active_ally<0 or active_rival<0:
		active_ally=choose_chaser(0,3,future,active_ally)
		active_rival=choose_chaser(3,6,future,active_rival)
		marks=assign_marks(active_ally,active_rival)
		memory_cover=TacticalMemory.cover_player(players,marks,active_rival,preferred_lane())
		next_role_update=elapsed+TeamAI.ROLE_INTERVAL
	var positions: Array[Vector3] = []
	for player in players: positions.append(player.pos)
	var ally_chaser := active_ally
	var rival_chaser := active_rival
	for i in range(players.size()):
		if benched(i): continue
		var p := players[i]
		var dest := tactical_destination(i,ally_chaser,rival_chaser,future)
		if i == 6:
			dest.x = clampf(dest.x,-GOAL_HALF-0.65,GOAL_HALF+0.65)
			dest.z = clampf(dest.z,-21.5,-17.5)
		if i == kicker and elapsed < 0.48: dest = p.pos
		if elapsed < reaction(i): dest = p.pos
		var delta: Vector3 = dest-p.pos
		var desired := delta.normalized()*minf(speed_limit(i),delta.length()*7.0)
		if elapsed>=reaction(i) and not (i==kicker and elapsed<0.48):
			desired=separated_velocity(i,desired,positions)
		var previous: Vector3 = p.pos
		p.vel = p.vel.move_toward(desired,p.accel*dt)
		p.pos += p.vel*dt
		p.pos.x = clampf(p.pos.x,-HALF_WIDTH+0.25,HALF_WIDTH-0.25)
		p.pos.z = clampf(p.pos.z,-HALF_LENGTH+0.25,HALF_LENGTH-0.25)
		if previous.distance_to(p.pos) > 0.003: p.face = (p.pos-previous).normalized()
	# Compute crossing fraction, but allow a preceding interception within the same tick.
	var crossing := 2.0
	var outcome := ""
	var message := ""
	if old.z > -HALF_LENGTH and ball.z <= -HALF_LENGTH:
		crossing = (-HALF_LENGTH-old.z)/(ball.z-old.z)
		var cross := old.lerp(ball,crossing)
		if absf(cross.x) < GOAL_HALF-RADIUS and cross.y < GOAL_HEIGHT-RADIUS:
			outcome="goal"
			message="GOL! Traiettoria valida."
		else:
			outcome="out"
			message="Fuori: il pallone non entra nello specchio."
	if absf(ball.x)>HALF_WIDTH and absf(old.x)<=HALF_WIDTH:
		var edge := signf(ball.x)*HALF_WIDTH
		var f := (edge-old.x)/(ball.x-old.x)
		if f<crossing:
			crossing=f
			outcome="out"
			message="Pallone fuori dal campo."
	if ball.z>HALF_LENGTH and old.z<=HALF_LENGTH:
		var f := (HALF_LENGTH-old.z)/(ball.z-old.z)
		if f<crossing:
			crossing=f
			outcome="out"
			message="Pallone fuori dal campo."
	# Swept contact against every contender; earliest contact wins.
	var hits: Array[Dictionary] = []
	for i in range(players.size()):
		if benched(i): continue
		if (i == kicker and (elapsed < 0.48 or (not ball_deflected and velocity.length() > 0.8))) or elapsed < float(contact_cooldown.get(i,0.0)): continue
		var p := players[i]
		var radius := 0.65 if i == 6 else 0.48
		# A diving keeper covers more, but only after reacting and not in the top corners.
		if i == 6 and hero_ai and kick_type == "shot" and elapsed > reaction(6)+0.08 and ball.y < 1.9: radius = DIVE_REACH
		var max_height := 2.42 if i == 6 else (1.65 if i==5 and flow_for(i) else 1.28)
		if i in wall and elapsed < 0.7: max_height = 1.95
		var t := contact_fraction(old,ball,positions[i],p.pos,radius,max_height)
		if t<0.0 or t>crossing: continue
		var point := old.lerp(ball,t)
		var player_at_contact := positions[i].lerp(p.pos,t)
		var gap := Vector2(point.x-player_at_contact.x,point.z-player_at_contact.z).length()
		# Relative ball speed limits clean control. Keeper can stop stronger shots.
		var relative: Vector3 = velocity-p.vel
		var limit := control_limit(i,point.y)
		hits.append({"i":i,"t":t,"dist":gap,"clean":relative.length() <= limit,"speed":relative.length()})
	if not hits.is_empty():
		observation_pending=false
		spin_schedule=PackedFloat32Array()
		hits.sort_custom(func(a,b): return a.i<b.i if absf(a.t-b.t)<0.000001 else a.t<b.t)
		var hit: Dictionary = hits[0]
		var i: int = hit.i
		contact_serial+=1
		if hits.size()>1 and players[hits[1].i].team != players[i].team and absf(hits[1].t-hit.t)<0.20 and absf(hits[1].dist-hit.dist)<0.12:
			# Simultaneous challenge: loose ball, not an arbitrary winner.
			last_contact="challenge"
			ball_deflected = true
			contact_cooldown[i]=elapsed+0.20
			contact_cooldown[hits[1].i]=elapsed+0.20
			velocity = velocity*0.36+Vector3(0,0.8,0)
			ball = old.lerp(ball,hit.t)
			return
		if i==6:
			var impact := old.lerp(ball,hit.t)
			var keeper_pos: Vector3 = positions[6].lerp(players[6].pos,hit.t)
			keeper_side=signf(impact.x-keeper_pos.x)
			keeper_action=keeper_response(hit.speed,impact.y,hit.dist)
			last_contact=keeper_action
			if keeper_action=="parry":
				ball_deflected=true
				contact_cooldown[6]=elapsed+0.32
				velocity=parry_velocity(velocity,impact,keeper_pos)
				spin*=0.30
				ball=impact
				reason="Respinta di Blue Lock Man: pallone ancora in gioco!"
				return
		elif not hit.clean:
			last_contact="deflection"
			ball_deflected = true
			contact_cooldown[i]=elapsed+0.20
			velocity = velocity*0.44 + players[i].face*1.1 + Vector3.UP*0.55
			ball = old.lerp(ball,hit.t)
			return
		owner = i
		if i!=6: last_contact="receive" if allied(i) else "interception"
		last_receiver = i
		if allied(i):
			first_touch_point=old.lerp(ball,hit.t)
			first_touch_available=true
			if i != kicker:
				passes += 1
				if flow_enabled:
					flow_charge=mini(100,flow_charge+25)
					if difficulty>=2: rival_charge=mini(100,rival_charge+50)
			finish("decision",str(players[i].name)+" controlla il pallone.")
			attach_ball()
		else:
			interceptions += 1
			finish("lost","Parata di Blue Lock Man." if i==6 else "Intercetto di "+str(players[i].name)+".")
			attach_ball()
		return
	if outcome!="":
		observation_pending=false
		ball=old.lerp(ball,crossing)
		finish(outcome,message)
		return
	# Learn only a physically travelled, uncontested pass segment; never the drawn endpoint.
	if observation_pending and Vector2(ball.x-observation_origin.x,ball.z-observation_origin.z).length()>=2.0:
		observed_lanes=TacticalMemory.recent(observed_lanes,[TacticalMemory.lane(ball.x)])
		observation_pending=false
	if velocity.length() < 0.2: stopped_time += dt
	else: stopped_time = 0.0
	if elapsed > 9.0 or stopped_time > 2.0: finish("out","Pallone non raggiunto.")

# One acceleration per possession. A cut leaves possession with the teammate.
var move_used := false
var move_side := 0
var move_marker := -1
const MOVE_TIME := 0.86

func grise_move(side:int) -> bool:
	if phase!="decision" or move_used or not allied(owner) or side not in [-1,1]: return false
	var start:Vector3=players[0].pos
	if absf(start.x+side*2.7)>HALF_WIDTH-0.8 or start.z < -HALF_LENGTH+4.4: return false
	history.append(snapshot())
	move_used=true
	move_side=side
	move_marker=-1
	var best:=INF
	for id in team_ids(1):
		var gap:=start.distance_squared_to(players[id].pos)
		if gap<best:
			move_marker=id
			best=gap
	elapsed=0.0
	first_touch_available=false
	first_time_kick=false
	phase="burst"
	reason="Cambio di passo" if owner==0 else "Taglio senza palla"
	trail.clear()
	kicker=-1
	last_contact=""
	contact_serial=0
	return true

func tick_move(dt:float) -> void:
	elapsed+=dt
	var old_ball:=ball
	var runner:Dictionary=players[0]
	var carrying:=owner==0
	var lane:=Vector3(move_side,0,0)
	var direction:Vector3
	if carrying and elapsed<0.15:
		direction=(-lane*0.85+Vector3.FORWARD).normalized()
	else:
		direction=(lane*(0.95 if elapsed<0.58 else 0.32)+Vector3.FORWARD).normalized()
	var positions:Array[Vector3]=[]
	for p in players: positions.append(p.pos)
	var pace:=speed_limit(0)*(0.86 if carrying else 1.0)
	runner.vel=runner.vel.move_toward(direction*pace,runner.accel*dt*1.45)
	runner.face=runner.face.slerp(direction,minf(1,dt*10)).normalized()
	runner.pos+=separated_velocity(0,runner.vel,positions)*dt
	runner.pos.x=clampf(runner.pos.x,-HALF_WIDTH+0.6,HALF_WIDTH-0.6)
	runner.pos.z=maxf(-HALF_LENGTH+0.7,runner.pos.z)
	if carrying:
		attach_ball()
		velocity=(ball-old_ball)/dt
		trail.append(ball)
	var opponents:=team_ids(1)
	opponents.append(6)
	for i in opponents:
		var rival:Dictionary=players[i]
		var mark:Vector3=runner.pos if i==move_marker else ball
		if carrying and i==move_marker and difficulty>=2 and elapsed>=0.3:
			# Skilled markers read the exit after the feint.
			mark+=runner.vel*(0.12 if difficulty==2 else 0.17)
		if i!=6 and elapsed>=reaction(i):
			var pursuit:Vector3=(mark-rival.pos).normalized()*speed_limit(i)
			rival.vel=rival.vel.move_toward(pursuit,rival.accel*dt)
			rival.pos+=separated_velocity(i,rival.vel,positions)*dt
			if rival.vel.length()>0.01: rival.face=rival.vel.normalized()
		var reach:=0.86 if i==6 else 0.66
		if contact_fraction(old_ball,ball,positions[i],rival.pos,reach,1.3)>=0:
			owner=i
			interceptions+=1
			contact_serial+=1
			last_contact="interception"
			finish("lost","Contrasto di "+str(rival.name)+". Prova l’altra corsia.")
			return
	if elapsed>=MOVE_TIME:
		finish("decision","Scegli il tiro o il passaggio." if carrying else "Grise si è smarcato. Cerca il passaggio.")
