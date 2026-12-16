extends RefCounted
# Match orchestration, independent of the football simulation and replay.
# Six offensive situations: a failed objective awards a simulated rival point.
# Only confirmed turns are saved; rewind discards the provisional result.
const TacticalMemory = preload("res://engine/tactical_memory.gd")
const TURNS := [2,3,4,6,8,9]
const FULL_TURNS := [2,-1,6,-2,9,-3]
const VERSION := 1
var integrated := false
var team_size := 3
var difficulty := 1
var results: Array[Dictionary] = []
var pending: Dictionary = {}
var save_path := "user://match_v594.json"

func start(level: int, full: bool=false, size: int=3) -> void:
	integrated=full
	team_size=4 if full and size==4 else 3
	difficulty=clampi(level,0,3)
	results.clear()
	pending.clear()

func turn_count() -> int:
	return FULL_TURNS.size() if integrated else TURNS.size()

func turn_id() -> int:
	var schedule: Array=FULL_TURNS if integrated else TURNS
	return int(schedule[mini(results.size(),schedule.size()-1)])

func defensive_turn() -> bool:
	return integrated and turn_id()<0

func defensive_index() -> int:
	return -turn_id()-1 if defensive_turn() else 0

func finished() -> bool:
	return results.size()>=turn_count()

func scenario_index() -> int:
	return maxi(0,turn_id())

func stage(success: bool, passes: int, kicks: int, reason: String) -> bool:
	if integrated or finished() or not pending.is_empty(): return false
	pending={"won":success,"passes":maxi(passes,0),"kicks":maxi(kicks,0),"reason":reason}
	return true

# An unsuccessful attack or successful defense is scoreless unless the ball crosses a goal line.
func stage_score(home: int, away: int, passes: int, kicks: int, reason: String, lanes: Array=[]) -> bool:
	if not integrated or finished() or not pending.is_empty(): return false
	if home<0 or away<0 or home+away>1 or not TacticalMemory.valid(lanes): return false
	pending={"won":home==1,"home":home,"away":away,"passes":maxi(passes,0),"kicks":maxi(kicks,0),"reason":reason}
	if not lanes.is_empty(): pending["lanes"]=TacticalMemory.recent([],lanes)
	return true

func discard() -> void:
	pending.clear()

func confirm() -> bool:
	if finished() or pending.is_empty(): return false
	results.append(pending.duplicate(true))
	pending.clear()
	return true

# Only confirmed actions enter the opponent's persistent match memory.
func memory_lanes() -> Array:
	var recent: Array=[]
	if integrated:
		for item in results: recent=TacticalMemory.recent(recent,item.get("lanes",[]))
	return recent

func score() -> Vector2i:
	var s := Vector2i.ZERO
	for item in results:
		if integrated:
			s.x+=int(item.home)
			s.y+=int(item.away)
		elif item.won: s.x+=1
		else: s.y+=1
	return s

func stats() -> Dictionary:
	var s := score()
	var total_passes := 0
	var total_kicks := 0
	for item in results:
		total_passes+=int(item.passes)
		total_kicks+=int(item.kicks)
	return {"turns":results.size(),"won":s.x,"lost":s.y,"passes":total_passes,"kicks":total_kicks}

func verdict() -> String:
	if not finished(): return ""
	var s := score()
	if s.x>s.y: return "VITTORIA"
	if s.x<s.y: return "SCONFITTA"
	return "PAREGGIO"

func serialize() -> Dictionary:
	var data := {"version":VERSION,"difficulty":difficulty,"results":results.duplicate(true)}
	if integrated: data["integrated"]=true
	if team_size==4: data["team_size"]=4
	return data

func restore(data: Variant) -> bool:
	if not data is Dictionary: return false
	if data.get("version")!=VERSION: return false
	var d: Variant=data.get("difficulty")
	var rows: Variant=data.get("results")
	if not valid_int(d,0,3) or not rows is Array: return false
	var full: Variant=data.get("integrated",false)
	if not full is bool: return false
	var size: Variant=data.get("team_size",3)
	if not valid_int(size,3,4) or (size==4 and not full): return false
	if rows.size()>(FULL_TURNS.size() if full else TURNS.size()): return false
	var checked: Array[Dictionary]=[]
	for row in rows:
		if not row is Dictionary: return false
		if not row.get("won") is bool: return false
		if not valid_int(row.get("passes"),0,100000) or not valid_int(row.get("kicks"),0,100000): return false
		if not row.get("reason") is String: return false
		var clean := {"won":row.won,"passes":int(row.passes),"kicks":int(row.kicks),"reason":row.reason}
		if full:
			if not valid_int(row.get("home"),0,1) or not valid_int(row.get("away"),0,1): return false
			if int(row.home)+int(row.away)>1 or row.won!=(int(row.home)==1): return false
			clean["home"]=int(row.home)
			clean["away"]=int(row.away)
			if row.has("lanes"):
				if not TacticalMemory.valid(row.lanes): return false
				if not row.lanes.is_empty(): clean["lanes"]=TacticalMemory.recent([],row.lanes)
		elif row.has("lanes"): return false
		checked.append(clean)
	integrated=full
	team_size=int(size)
	difficulty=int(d)
	results=checked
	pending.clear()
	return true

func valid_int(value: Variant, lo: int, hi: int) -> bool:
	if not (value is int or value is float): return false
	return is_finite(float(value)) and float(value)==floor(float(value)) and float(value)>=lo and float(value)<=hi

func save_progress() -> bool:
	var file := FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(serialize()))
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	if not ok: return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),ProjectSettings.globalize_path(save_path))==OK

func load_progress() -> bool:
	var file := FileAccess.open(save_path,FileAccess.READ)
	if file==null: return false
	return restore(JSON.parse_string(file.get_as_text()))
