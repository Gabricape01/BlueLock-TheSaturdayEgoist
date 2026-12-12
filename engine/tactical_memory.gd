extends RefCounted
## Short, deterministic memory of observed pass lanes, committed per match turn.
## Pitch-relative X: 0 negative flank, 1 center, 2 positive flank.
const WINDOW := 8
const MIN_OBSERVATIONS := 3
const MAX_SHIFT := 1.2
const LANE_X := [-8.0,0.0,8.0]

static func lane(x: float) -> int:
	if x < -4.0: return 0
	if x > 4.0: return 2
	return 1

static func valid(values: Variant) -> bool:
	if not values is Array or values.size()>WINDOW: return false
	for v in values:
		if not (v is int or v is float): return false
		if not is_finite(float(v)) or float(v)!=floor(float(v)) or v<0 or v>2: return false
	return true

static func recent(prior: Array, observations: Array) -> Array:
	var result: Array=[]
	for v in prior+observations:
		result.append(int(v))
		if result.size()>WINDOW: result.pop_front()
	return result

static func tendency(values: Array) -> int:
	if values.size()<MIN_OBSERVATIONS or not valid(values): return -1
	var counts := [0,0,0]
	for v in values: counts[int(v)]+=1
	var best:=0
	for i in range(1,3):
		if counts[i]>counts[best]: best=i
	var runner:=0
	for i in range(3):
		if i!=best: runner=maxi(runner,counts[i])
	if counts[best]*5 < values.size()*3 or counts[best]-runner<2: return -1
	return best

# Shift only one off-ball marked defender. Primary challenger and keeper unchanged.
static func cover_player(players: Array[Dictionary], marks: Dictionary, primary: int, preferred: int) -> int:
	if preferred<0 or preferred>2: return -1
	var best:=-1
	var distance:=INF
	var ids:=marks.keys()
	ids.sort()
	for id in ids:
		if id==primary or id==6: continue
		var gap:=absf(float(players[id].pos.x)-float(LANE_X[preferred]))
		if gap<distance:
			distance=gap
			best=int(id)
	return best

static func bias(dest: Vector3, preferred: int) -> Vector3:
	if preferred<0 or preferred>2: return dest
	dest.x=move_toward(dest.x,float(LANE_X[preferred]),MAX_SHIFT)
	return dest
