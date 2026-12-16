extends RefCounted
const Builtins = preload("res://gameplay/scenarios.gd")
const PATH := "user://custom_scenarios_v1.json"
const Football = preload("res://engine/football.gd")
const NAMES := ["Grise","Isagi","Bachira","Rin","Barou","Nagi","Blue Lock Man","Alleato 4","Rivale 4"]
static func from_builtin(index: int) -> Dictionary:
	var d: Array = Builtins.DATA[clampi(index,0,Builtins.DATA.size()-1)]
	return {"version":1,"name":d[0],"description":d[1],"positions":d[2].duplicate(true),"passes":d[3],"goal":d[4],"receiver":d[5],"holder":0,"level":1}

static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	for k in ["version","name","description","positions","passes","goal","receiver","holder","level"]:
		if not d.has(k): return false
	if d.version!=1 or not d.name is String or d.name.strip_edges().is_empty() or d.name.length()>60 or not d.description is String or d.description.length()>180: return false
	if not d.goal is bool: return false
	for k in ["passes","receiver","holder","level"]:
		if not (d[k] is int or d[k] is float) or not is_finite(float(d[k])) or float(d[k])!=floorf(float(d[k])): return false
	if d.passes<0 or d.passes>10 or d.level<0 or d.level>3: return false
	if not d.goal and d.passes<1: return false
	if not d.positions is Array or d.positions.size() not in [7,9]: return false
	if d.holder>=d.positions.size() or not Football.allied(int(d.holder)): return false
	if d.receiver!=-1 and (d.receiver>=d.positions.size() or not Football.allied(int(d.receiver))): return false
	for p in d.positions:
		if not p is Array or p.size()!=2: return false
		for v in p:
			if not (v is int or v is float) or not is_finite(float(v)): return false
		if absf(p[0])>13.5 or absf(p[1])>21.5: return false
	for i in range(d.positions.size()):
		for j in range(i):
			if Vector2(d.positions[i][0],d.positions[i][1]).distance_to(Vector2(d.positions[j][0],d.positions[j][1]))<0.7: return false
	return true

static func load_all(path: String=PATH) -> Array:
	if not FileAccess.file_exists(path): return []
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null: return []
	var data: Variant = JSON.parse_string(f.get_as_text())
	var result: Array = []
	if data is Array:
		for d in data:
			if valid(d) and result.size()<100: result.append(d)
	return result

static func save_all(data: Array, path: String=PATH) -> bool:
	if data.size()>100: return false
	for d in data:
		if not valid(d): return false
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null: return false
	f.store_string(JSON.stringify(data,"  "))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK
