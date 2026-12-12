extends SceneTree
var failures := 0
func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1
func _initialize() -> void:
	call_deferred("run_tests")
func run_tests() -> void:
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var sound=game.sound
	require(sound.clips.size()==24,"all original sounds imported")
	require(sound.music.size()==2 and sound.music[0].stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"two looping music tracks")
	require(sound.voices.size()==8,"bounded spatial voice pool")
	sound.set_level("master",0.0)
	require(sound.db("effects")==-80.0 and sound.db("music")==-80.0,"master mute")
	sound.set_level("master",0.8)
	sound.set_level("music",0.35)
	sound.set_level("effects",0.8)
	sound.set_level("ui",0.6)
	var settings := "user://test_audio_v593.cfg"
	require(sound.save_settings(settings),"volume configuration saved")
	sound.set_level("music",0.0)
	sound.load_settings(settings)
	require(is_equal_approx(float(sound.levels.music),0.35),"volume configuration round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings))
	sound.update_mix(1.0,true,false)
	require(sound.blend==1.0 and sound.music[1].volume_db>sound.music[0].volume_db,"dynamic tension music")
	sound.update_mix(1.0,false,false)
	require(sound.blend==0.0 and sound.music[0].volume_db>sound.music[1].volume_db,"ambient music restored")
	game.toggle_pause()
	game.open_audio_menu()
	require(game.audio_menu.visible and game.audio_sliders.size()==4,"four accessible audio settings")
	game.audio_menu.visible=false
	game.toggle_pause()
	game.toggle_flow()
	require(sound.last_event=="flow_0","Flow activation cue")
	game.toggle_flow()
	sound.clear()
	require(game.sim.kick(Vector3(-5,0.11,7),"auto",0.0),"integration pass accepted")
	game.tape.begin(game.visual_frame())
	for i in range(620):
		game._physics_process(1.0/60.0)
		if not game.tape.recording: break
	var names: Array[String] = []
	for frame in game.tape.frames:
		for event in frame.get("audio_events",[]): names.append(event.name)
	require("pass" in names,"pass impact recorded at launch")
	require("receive" in names and "success" in names,"receive and completion cues recorded")
	var snapshot: Dictionary=game.sim.snapshot().duplicate(true)
	game.start_replay()
	var count: int=sound.event_count
	game.tape.cursor=game.tape.duration()
	game.play_replay_audio()
	require(sound.event_count>count and game.sim.snapshot()==snapshot,"replay emits recorded cues without simulation changes")
	count=sound.event_count
	game.play_replay_audio()
	require(sound.event_count==count,"replay frame does not repeat sounds")
	game.stop_replay()
	game.rewind()
	require(game.tape.frames.is_empty() and sound.last_event=="rewind","rewind clears tape and plays cue")
	game.free()
	quit(failures)
