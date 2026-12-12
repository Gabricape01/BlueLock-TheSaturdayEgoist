extends Node3D
## Presentation-only audio: never affects simulation, random seeds or history.
const NAMES := ["pass","shot","receive","catch","parry","intercept","challenge","deflect","step","curve","net","click","rewind","out","flow_0","flow_1","flow_2","flow_3","flow_4","flow_5","goal","success","ambient","tension"]
const SETTINGS := "user://audio_v593.cfg"
var clips: Dictionary = {}
var levels: Dictionary = {"master":0.8,"music":0.35,"effects":0.8,"ui":0.6}
var voices: Array[AudioStreamPlayer3D] = []
var ui_voice: AudioStreamPlayer
var music: Array[AudioStreamPlayer] = []
var queue: Array[Dictionary] = []
var next_voice := 0
var blend := 0.0
var last_event := ""
var event_count := 0
var step_age := 0.0
var suspended := false

func _ready() -> void:
	for name in NAMES:
		var file: String = "res://assets/audio/"+name+".wav"
		if ResourceLoader.exists(file):
			clips[name]=load(file) as AudioStreamWAV
		else:
			push_warning("Audio asset missing: "+file+"; run tools/generate_audio.py")
	load_settings()
	for i in range(8):
		var player := AudioStreamPlayer3D.new()
		player.unit_size=8.0
		player.max_distance=80.0
		player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player)
		voices.append(player)
	ui_voice=AudioStreamPlayer.new()
	add_child(ui_voice)
	for name in ["ambient","tension"]:
		var p := AudioStreamPlayer.new()
		if clips.has(name):
			var stream: AudioStreamWAV=clips[name].duplicate()
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin=0
			stream.loop_end=int(round(stream.get_length()*stream.mix_rate))
			p.stream=stream
		p.volume_db=-80.0
		add_child(p)
		music.append(p)
		if p.stream!=null: p.play()
	update_mix(0.0,false,false)

func load_settings(path: String=SETTINGS) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK: return
	for key in levels:
		var v: Variant=cfg.get_value("audio",key,levels[key])
		if (v is float or v is int) and is_finite(float(v)): levels[key]=clampf(float(v),0.0,1.0)

func save_settings(path: String=SETTINGS) -> bool:
	var cfg := ConfigFile.new()
	for key in levels: cfg.set_value("audio",key,levels[key])
	return cfg.save(path)==OK

func set_level(key: String,value: float) -> void:
	if not levels.has(key) or not is_finite(value): return
	levels[key]=clampf(value,0.0,1.0)
	for p in voices: p.volume_db=db("effects")
	if ui_voice!=null: ui_voice.volume_db=db("ui")
	update_mix(0.0,false,suspended)

func db(key: String, gain: float=1.0) -> float:
	var volume: float = float(levels.master)*float(levels.get(key,1.0))*gain
	return -80.0 if volume<=0.0001 else linear_to_db(volume)

func cue(name: String,point: Vector3,record: bool=true,pitch: float=1.0) -> void:
	if not clips.has(name): return
	var p := voices[next_voice]
	next_voice=(next_voice+1)%voices.size()
	p.stop()
	p.position=point
	p.stream=clips[name]
	p.pitch_scale=clampf(pitch,0.35,1.5)
	p.volume_db=db("effects")
	p.play()
	last_event=name
	event_count+=1
	if record: queue.append({"name":name,"position":point})
	if queue.size()>16: queue.pop_front()

func click() -> void:
	if not clips.has("click"): return
	ui_voice.stream=clips.click
	ui_voice.volume_db=db("ui")
	ui_voice.play()

func drain() -> Array:
	var events := queue.duplicate(true)
	queue.clear()
	return events

func clear() -> void:
	queue.clear()
	step_age=0.0
	for p in voices: p.stop()

func update_mix(dt: float,intense: bool,quiet: bool) -> void:
	suspended=quiet
	blend=move_toward(blend,1.0 if intense else 0.0,dt*1.6)
	if music.size()!=2: return
	var gain := 0.24 if quiet else 1.0
	music[0].volume_db=db("music",(1.0-blend)*gain)
	music[1].volume_db=db("music",blend*gain)

func update_steps(dt: float,players: Array,ball: Vector3) -> void:
	step_age+=dt
	if step_age<0.24: return
	var best := -1
	var nearest := INF
	for i in range(players.size()):
		var p: Dictionary=players[i]
		var d: float=p.pos.distance_to(ball)
		if p.vel.length()>2.0 and d<nearest:
			best=i
			nearest=d
	if best>=0:
		step_age=0.0
		cue("step",players[best].pos)
