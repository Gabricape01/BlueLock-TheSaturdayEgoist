extends RefCounted
## Deterministic action selection from the current visible world state only.
const PlayerAI = preload("res://engine/player_ai.gd")
# [pass, carry, shoot] preference bonuses, not hard constraints.
const BIAS := {3:[0.65,0.10,0.15],4:[-0.15,0.85,0.65],5:[0.05,-0.25,0.80],8:[0.10,0.10,0.10]}
const FRICTION := 2.9

static func free_space(players: Array[Dictionary], opponents: Array, point: Vector3) -> float:
	var gap:=6.0
	for d in opponents:
		gap=minf(gap,point.distance_to(players[d].pos))
	return gap

static func candidates(i: int, players: Array[Dictionary], teammates: Array, opponents: Array, half_width: float, half_length: float, radius: float, speed_scale: float) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var origin: Vector3=players[i].pos
	var b: Array=BIAS.get(i,[0.0,0.0,0.0])
	var pressure:=1.0-clampf(free_space(players,opponents,origin)/4.0,0.0,1.0)
	var pass_range:=pow(14.0*speed_scale,2)/(2.0*FRICTION)-0.6
	var shot_range:=pow(18.0*speed_scale,2)/(2.0*FRICTION)-0.6
	for a in teammates:
		if a==i: continue
		var p: Vector3=players[a].pos
		var distance:=origin.distance_to(p)
		if distance<1.0 or distance>pass_range: continue
		var lane:=clampf(PlayerAI.lane_clearance(players,opponents,origin,p)/3.0,0.0,1.0)
		var space:=clampf(free_space(players,opponents,p)/4.0,0.0,1.0)
		var progress:=clampf((p.z-origin.z)/10.0,-1.0,1.0)
		var score:=0.55+2.4*lane+0.8*space+0.9*progress-0.8*distance/24.0+0.35*pressure+float(b[0])
		result.append({"kind":"pass","receiver":a,"target":p+Vector3.UP*radius,"score":score})
	# Legal straight carry lanes with lateral options. No scripted teleport or fake dodge.
	for offset in [Vector3(0,0,5),Vector3(-3.0,0,4),Vector3(3.0,0,4),Vector3(-4.0,0,0),Vector3(4.0,0,0),Vector3(0,0,-3)]:
		var p: Vector3=origin+offset
		p=Vector3(clampf(p.x,-half_width+0.5,half_width-0.5),0,clampf(p.z,-half_length+0.5,half_length-0.8))
		var distance:=origin.distance_to(p)
		if distance<1.0: continue
		var lane:=clampf(PlayerAI.lane_clearance(players,opponents,origin,p)/3.0,0.0,1.0)
		var space:=clampf(free_space(players,opponents,p)/4.0,0.0,1.0)
		var score:=0.35+1.8*lane+0.6*space+0.8*(p.z-origin.z)/5.0-0.9*pressure+float(b[1])
		result.append({"kind":"carry","receiver":-1,"target":p,"score":score})
	for x in [-2.4,-1.1,0.0,1.1,2.4]:
		var p:=Vector3(x,radius,half_length)
		var distance:=origin.distance_to(p)
		if distance>minf(shot_range,28.0) or distance<0.7: continue
		var lane:=clampf(PlayerAI.lane_clearance(players,opponents,origin,p)/2.0,0.0,1.0)
		var proximity:=1.0-clampf(distance/28.0,0.0,1.0)
		var score: float=0.1+2.1*lane+3.0*proximity-0.15*absf(x)/2.4+float(b[2])
		result.append({"kind":"shot","receiver":-1,"target":p,"score":score})
	return result

static func choose(i: int, players: Array[Dictionary], teammates: Array, opponents: Array, half_width: float, half_length: float, radius: float, speed_scale: float) -> Dictionary:
	var best: Dictionary={}
	for option in candidates(i,players,teammates,opponents,half_width,half_length,radius,speed_scale):
		if best.is_empty() or float(option.score)>float(best.score)+0.000001: best=option
	return best
