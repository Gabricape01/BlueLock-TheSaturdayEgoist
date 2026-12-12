extends RefCounted
## Shared deterministic team coordination. No gesture target or future input.
## Assignment is global (small rosters), with a cost for changing an existing mark.
const SWITCH_BONUS := 1.5
const ROLE_INTERVAL := 0.20

static func assign(players: Array[Dictionary], defenders: Array, attackers: Array, previous: Dictionary = {}) -> Dictionary:
	var ds := defenders.duplicate()
	var ats := attackers.duplicate()
	ds.sort()
	ats.sort()
	var best := {"cost": INF, "marks": {}}
	_search(players, ds, ats, previous, 0, {}, 0.0, best)
	return best.marks

static func _search(players: Array[Dictionary], ds: Array, ats: Array, previous: Dictionary, index: int, current: Dictionary, cost: float, best: Dictionary) -> void:
	if index >= ds.size() or ats.is_empty():
		if cost < float(best.cost):
			best.cost = cost
			best.marks = current.duplicate()
		return
	var d: int = ds[index]
	# When outnumbered, choose which defender remains free as well as the marks.
	if ds.size()-index > ats.size():
		_search(players,ds,ats,previous,index+1,current,cost,best)
	for a in ats:
		var distance: float = players[d].pos.distance_to(players[a].pos)
		var next := ats.duplicate()
		next.erase(a)
		current[d] = a
		var penalty := SWITCH_BONUS if previous.has(d) and previous[d]!=a else 0.0
		_search(players,ds,next,previous,index+1,current,cost+distance+penalty,best)
		current.erase(d)

static func goal_side(mark: Vector3, goal: Vector3, fraction: float = 0.18) -> Vector3:
	return mark.lerp(goal,clampf(fraction,0.0,1.0))

static func support_lane(anchor: Vector3, ball: Vector3, direction: float, half_width: float, half_length: float) -> Vector3:
	var dest := anchor.lerp(Vector3(anchor.x,0,ball.z+direction*4.0),0.5)
	return Vector3(clampf(dest.x,-half_width+0.25,half_width-0.25),0,clampf(dest.z,-half_length+0.25,half_length-0.25))

static func roles(ids: Array, primary: int, marks: Dictionary, attacking: bool) -> Dictionary:
	var result := {}
	for i in ids:
		if i==primary:
			result[i]="challenge"
		elif attacking:
			result[i]="support"
		elif marks.has(i):
			result[i]="mark"
		else:
			result[i]="cover"
	return result
