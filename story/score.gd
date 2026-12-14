extends Node
const Mix=preload("res://engine/audio_director.gd")
const THEME=preload("res://story/theme.ogg")
var music:=AudioStreamPlayer.new()
var effect:=AudioStreamPlayer.new()
var enabled:=true
var mix:=Mix.new()
var fade:Tween
var audible:=DisplayServer.get_name()!="headless"
var current:=-100.0

func _ready():
	add_child(music)
	add_child(effect)
	music.stream=THEME
	mix.load_settings()

func arrange(page:String):
	if page=="concede": return
	if not enabled:
		silence()
		return
	var gain:=0.42 if page in ["conversation","talk"] else 0.75
	if page in ["trial","precision"]: gain=0.28
	var target:=mix.db("music",gain)
	if current==-100.0:
		music.volume_db=-50
		if audible: music.play()
	elif current==target: return
	current=target
	if fade and fade.is_valid(): fade.kill()
	fade=create_tween()
	fade.tween_property(music,"volume_db",target,0.38)

func cue(id:="click"):
	var path:="res://assets/audio/"+id+".wav"
	if not ResourceLoader.exists(path): return
	effect.stream=load(path)
	effect.volume_db=mix.db("ui",0.55)
	if audible: effect.play()

func silence():
	current=-100.0
	if fade and fade.is_valid(): fade.kill()
	music.stop()
	effect.stop()

func _exit_tree():
	silence()
	mix.free()
