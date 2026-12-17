extends RefCounted
## Ego Striker: level list, objectives, stars and offline progress for the
## Score!-Hero-style draw mode. Pure data and rules; no nodes, no rendering.
const LEVELS_PATH := "res://gameplay/hero_levels.json"
const SAVE_PATH := "user://hero_progress_v1.json"
const REWINDS := 2
const BOX_DEPTH := 7.0
const BOX_HALF := 9.0
const CURL_SPIN := 12.0

var data: Dictionary = {}
var progress: Dictionary = {}
var save_path := SAVE_PATH

# Current run state.
var level_index := -1
var moment := 0
var rewinds_left := REWINDS
var rewinds_used := 0
var goals: Array[Dictionary] = []
var kicks: Array[Dictionary] = []
var total_passes := 0

func _init(path: String = SAVE_PATH) -> void:
	save_path = path
	var f := FileAccess.open(LEVELS_PATH, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary: data = parsed
	load_progress()

func levels() -> Array:
	return data.get("levels", [])

func level() -> Dictionary:
	var all := levels()
	return all[level_index] if level_index >= 0 and level_index < all.size() else {}

func moment_data() -> Dictionary:
	var m: Array = level().get("moments", [])
	return m[moment] if moment < m.size() else {}

func moment_count() -> int:
	return level().get("moments", []).size()

func stars(id: String) -> int:
	return int(progress.get(id, 0))

func unlocked(index: int) -> bool:
	if index <= 0: return true
	var all := levels()
	return index < all.size() and stars(str(all[index - 1].id)) > 0

func total_stars() -> int:
	var n := 0
	for l in levels(): n += stars(str(l.id))
	return n

func start(index: int, force: bool = false) -> bool:
	if index < 0 or index >= levels().size() or not (force or unlocked(index)): return false
	level_index = index
	moment = 0
	rewinds_left = REWINDS
	rewinds_used = 0
	goals.clear()
	kicks.clear()
	total_passes = 0
	return true

# Retry the whole level (Score! Hero restarts multi-moment levels from the top).
func retry() -> void:
	start(level_index)

func use_rewind() -> bool:
	if rewinds_left <= 0: return false
	rewinds_left -= 1
	rewinds_used += 1
	if not kicks.is_empty(): kicks.pop_back()
	return true

# One record per kick: who, what, from where, how.
func record_kick(info: Dictionary) -> void:
	kicks.append(info.duplicate())

static func outside_box(origin: Vector3) -> bool:
	return origin.z > -22.0 + BOX_DEPTH or absf(origin.x) > BOX_HALF

# Called when a moment ends in a goal. Returns true when the level is complete.
func record_goal(passes: int) -> bool:
	var shot: Dictionary = kicks[-1] if not kicks.is_empty() else {}
	var assist := -1
	var lob_pass := false
	for i in range(kicks.size() - 2, -1, -1):
		if int(kicks[i].get("moment", -1)) != moment: break
		if assist < 0: assist = int(kicks[i].kicker)
		if bool(kicks[i].get("lob", false)): lob_pass = true
	var contact: float = float(shot.get("contact", 0.0))
	var first_time: bool = bool(shot.get("first_time", false))
	goals.append({
		"moment": moment,
		"scorer": int(shot.get("kicker", -1)),
		"assist": assist,
		"first_time": first_time,
		"header": first_time and contact > 1.0,
		"volley": first_time and contact > 0.35 and contact <= 1.0,
		"outside_box": outside_box(shot.get("origin", Vector3.ZERO)),
		"curl": float(shot.get("curl", 0.0)) >= CURL_SPIN,
		"lob_pass": lob_pass,
	})
	total_passes += passes
	moment += 1
	return moment >= moment_count()

func objective_met(o: Dictionary) -> bool:
	var t := str(o.get("type", ""))
	var v := int(o.get("value", -1))
	match t:
		"no_rewind": return rewinds_used == 0 and goals.size() >= moment_count()
		"passes": return total_passes >= v
	for g in goals:
		if t == "goal_by" and int(g.scorer) == v: return true
		if t == "assist_by" and int(g.assist) == v: return true
		if t in ["first_time", "header", "volley", "outside_box", "curl", "lob_pass"] and bool(g.get(t, false)): return true
	return false

# Star 1 = level complete; stars 2 and 3 = the two level objectives.
func evaluate() -> Array[bool]:
	var done := goals.size() >= moment_count() and moment_count() > 0
	var result: Array[bool] = [done]
	for o in level().get("objectives", []):
		result.append(done and objective_met(o))
	return result

func finish() -> int:
	var n := 0
	for ok in evaluate():
		if ok: n += 1
	var id := str(level().get("id", ""))
	if id != "" and n > stars(id):
		progress[id] = n
		save_progress()
	return n

func load_progress() -> void:
	progress = {}
	if not FileAccess.file_exists(save_path): return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null: return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for k in parsed:
			var n: Variant = parsed[k]
			if (n is int or n is float) and n >= 0 and n <= 3: progress[str(k)] = int(n)

func save_progress() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(progress))
