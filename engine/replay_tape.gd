extends RefCounted
## A bounded presentation tape, independent of simulation and saves.
const STEP := 1.0/60.0
const MAX_FRAMES := 720
var frames: Array[Dictionary] = []
var recording := false
var playing := false
var cursor := 0.0
var rate := 0.5
var angle := 0

func clear() -> void:
	frames.clear()
	recording=false
	playing=false
	cursor=0.0

func begin(frame: Dictionary) -> void:
	clear()
	recording=true
	append_frame(frame)

func append_frame(frame: Dictionary) -> void:
	if not recording: return
	if frames.size()>=MAX_FRAMES:
		recording=false
		return
	frames.append(frame.duplicate(true))

func duration() -> float:
	return maxf(0.0,(frames.size()-1)*STEP)

func start() -> bool:
	if recording or frames.size()<2: return false
	cursor=0.0
	playing=true
	return true

func advance(dt: float) -> bool:
	cursor=minf(duration(),cursor+maxf(0.0,dt)*rate)
	return cursor>=duration()

func sample() -> Dictionary:
	if frames.is_empty(): return {}
	var index := clampf(cursor/STEP,0.0,float(frames.size()-1))
	var a: Dictionary = frames[int(floor(index))]
	var b: Dictionary = frames[mini(int(floor(index))+1,frames.size()-1)]
	var t: float = index-floorf(index)
	var result := a.duplicate(true)
	result.ball=a.ball.interpolate_with(b.ball,t)
	for i in range(a.actors.size()):
		result.actors[i]=a.actors[i].interpolate_with(b.actors[i],t)
		if a.animations[i].clip==b.animations[i].clip:
			var start: float = a.animations[i].time
			var finish: float = b.animations[i].time
			if finish>=start: result.animations[i].time=lerpf(start,finish,t)
		for j in range(a.faces[i].size()):
			result.faces[i][j]=lerpf(a.faces[i][j],b.faces[i][j],t)
	return result
