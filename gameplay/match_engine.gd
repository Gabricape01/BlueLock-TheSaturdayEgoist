extends RefCounted
# Match orchestration, independent of the football simulation and replay.
# Six offensive situations: a failed objective awards a simulated rival point.
# Only confirmed turns are saved; rewind discards the provisional result.
const TURNS := [2,3,4,6,8,9]
const VERSION := 1
var difficulty := 1
var results: Array[Dictionary] = []
var pending: Dictionary = {}
var save_path := "user://match_v594.json"

func start(level: int) -> void:
	difficulty=clampi(level,0,3)
	results.clear()
	pending.clear()

func finished() -> bool:
	return results.size()>=TURNS.size()

func scenario_index() -> int:
	return TURNS[mini(results.size(),TURNS.size()-1)]

func stage(success: bool, passes: int, kicks: int, reason: String) -> bool:
	if finished() or not pending.is_empty(): return false
	pending={"won":success,"passes":maxi(passes,0),"kicks":maxi(kicks,0),"reason":reason}
	return true

func discard() -> void:
	pending.clear()

func confirm() -> bool:
	if finished() or pending.is_empty(): return false
	results.append(pending.duplicate(true))
	pending.clear()
	return true

func score() -> Vector2i:
	var s := Vector2i.ZERO
	for item in results:
		if item.won: s.x+=1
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
	return {"version":VERSION,"difficulty":difficulty,"results":results.duplicate(true)}

func restore(data: Variant) -> bool:
	if not data is Dictionary: return false
	if data.get("version")!=VERSION: return false
	var d: Variant=data.get("difficulty")
	var rows: Variant=data.get("results")
	if not valid_int(d,0,3) or not rows is Array: return false
	if rows.size()>TURNS.size(): return false
	var checked: Array[Dictionary]=[]
	for row in rows:
		if not row is Dictionary: return false
		if not row.get("won") is bool: return false
		if not valid_int(row.get("passes"),0,100000) or not valid_int(row.get("kicks"),0,100000): return false
		if not row.get("reason") is String: return false
		checked.append({"won":row.won,"passes":int(row.passes),"kicks":int(row.kicks),"reason":row.reason})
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
