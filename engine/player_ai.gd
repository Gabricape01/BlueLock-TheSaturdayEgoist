extends RefCounted
## Individual tactical utility. No access to gestures, future user input or ball outcomes.
## Weights: open lane, free space, attacking depth, width, movement cost.
const WEIGHTS := [
	[1.0, 0.8, 1.5, 0.3, 0.65], # Grise: finishing support
	[1.8, 1.3, 1.2, 0.2, 0.65], # Isagi: passing lanes
	[0.8, 1.5, 0.5, 1.6, 0.55], # Bachira: space and width
	[1.8, 1.0, 1.0, 0.4, 0.7], # Rin: efficient combinations
	[0.6, 0.8, 2.0, 0.1, 0.65], # Barou: goal threat
	[1.2, 0.9, 0.9, 0.2, 1.15], # Nagi: economical movement
	[1.0, 1.0, 1.0, 0.5, 0.8],
	[1.0, 1.0, 0.5, 1.0, 0.8],
	[1.0, 1.0, 0.5, 1.0, 0.8]
]

static func challenge_bonus(i: int, distance: float, height: float) -> float:
	match i:
		1: return 0.05
		3: return 0.08
		4: return 0.12 if distance<5.0 else 0.0
		5: return 0.10 if height>0.6 else 0.0
	return 0.0

static func lane_clearance(players: Array[Dictionary], opponents: Array, origin: Vector3, destination: Vector3) -> float:
	var a:=Vector2(origin.x,origin.z)
	var b:=Vector2(destination.x,destination.z)
	var gap:=6.0
	for r in opponents:
		var q: Vector3=players[r].pos
		var point:=Vector2(q.x,q.z)
		var closest:=Geometry2D.get_closest_point_to_segment(point,a,b) if a.distance_squared_to(b)>0.0001 else a
		gap=minf(gap,point.distance_to(closest))
	return gap

static func support_score(i: int, players: Array[Dictionary], teammates: Array, opponents: Array, ball: Vector3, candidate: Vector3, direction: float) -> float:
	var w: Array=WEIGHTS[i]
	var current: Vector3=players[i].pos
	var space:=6.0
	for r in opponents:
		space=minf(space,candidate.distance_to(players[r].pos))
	var spacing:=4.0
	for a in teammates:
		if a!=i: spacing=minf(spacing,candidate.distance_to(players[a].pos))
	var lane:=lane_clearance(players,opponents,ball,candidate)
	var depth:=clampf(direction*(candidate.z-ball.z),-10.0,10.0)/10.0
	var width:=absf(candidate.x)/14.0
	return float(w[0])*lane/6.0+float(w[1])*space/6.0+float(w[2])*depth+float(w[3])*width-float(w[4])*current.distance_to(candidate)/10.0+0.55*spacing/4.0

# Refine the existing tactical lane locally rather than abandoning team structure.
static func support_destination(i: int, players: Array[Dictionary], teammates: Array, opponents: Array, ball: Vector3, base: Vector3, direction: float, half_width: float, half_length: float) -> Vector3:
	var best:=base
	var best_score:=-INF
	for offset in [Vector3.ZERO,Vector3(-1.6,0,0),Vector3(1.6,0,0),Vector3(0,0,-1.6),Vector3(0,0,1.6)]:
		var p: Vector3=base+offset
		p=Vector3(clampf(p.x,-half_width+0.25,half_width-0.25),0,clampf(p.z,-half_length+0.25,half_length-0.25))
		var score:=support_score(i,players,teammates,opponents,ball,p,direction)
		if score>best_score:
			best_score=score
			best=p
	return base.lerp(best,0.35)

static func passing_score(i: int, players: Array[Dictionary], opponents: Array, origin: Vector3, destination: Vector3) -> float:
	var w: Array=WEIGHTS[i]
	return destination.z*0.8+lane_clearance(players,opponents,origin,destination)*0.45*float(w[0])/1.8-origin.distance_to(destination)*0.10

# Rank legal shots using visible defenders and the shooter's preferences.
static func shot_score(i: int, players: Array[Dictionary], opponents: Array, origin: Vector3, destination: Vector3) -> float:
	var w: Array=WEIGHTS[i]
	var lane:=lane_clearance(players,opponents,origin,destination)
	return lane*float(w[0])-origin.distance_to(destination)*0.05-absf(destination.x)*float(w[4])*0.12

static func shot_target(i: int, players: Array[Dictionary], opponents: Array, origin: Vector3, half_length: float, radius: float) -> Vector3:
	var best:=Vector3(0,radius,half_length)
	var best_score:=-INF
	for x in [-2.4,-1.1,0.0,1.1,2.4]:
		var p:=Vector3(x,radius,half_length)
		var score:=shot_score(i,players,opponents,origin,p)
		if score>best_score:
			best_score=score
			best=p
	return best
