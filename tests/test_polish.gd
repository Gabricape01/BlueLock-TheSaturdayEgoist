extends SceneTree
var failed:=false
func check(ok:bool,label:String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed=true

func _initialize():
	call_deferred("run")

func run():
	var a=load("res://story/Adventure.tscn").instantiate()
	var prefix="user://polish_%d_"%Time.get_ticks_usec()
	a.prefix=prefix
	root.add_child(a)
	a.slow=true
	check(a.score.music.stream.loop and abs(a.score.music.stream.get_length()-40)<0.1,"theme loop")
	a.fresh()
	a.next_line()
	check(a.layer.has_node("SpriteStage") and a.layer.get_node("SpriteStage").has_node("Sprite_grise"),"speaker sprite")
	var faces:={}
	for i in 8:
		a.state.ch=i
		for sc in a.chapter().scenes:
			for f in sc.faces:
				if f>=0: faces[f]=true
		a.state.part=1
		a.state.stage="talk"
		var sc=a.current_scene()
		a.state.line=sc.lines.size()-4
		a.state.erase("script_revision")
		a.state.erase("story_revision")
		if i==0: a.state.erase("chapter0_revision")
		if i==1: a.state.erase("chapter1_revision")
		if i==2: a.state.erase("chapter2_revision")
		if i==3: a.state.erase("chapter3_revision")
		if i==4: a.state.erase("chapter4_revision")
		if i==5: a.state.erase("chapter5_revision")
		if i==6: a.state.erase("chapter6_revision")
		var file=FileAccess.open(prefix+"auto.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(a.state))
		file.close()
		a.resume("auto")
		check(a.state.line==0 and a.state.stage=="talk","legacy save migration %d"%i)
		for pick in 2:
			a.state.flags["decision_%d_0"%i]=pick
			if not sc.has("recall"): continue
			a.state.part=1
			a.state.line=0
			a.state.stage="talk"
			a.dialogue()
			check(a.layer.get_node("Recall").text.ends_with(sc.recall[pick]),"memory opens the scene %d %d"%[i,pick])
			if not sc.choices.is_empty():
				a.choose(0)
				check(a.layer.get_node("Recall").text.ends_with(sc.recall[pick]),"memory %d %d"%[i,pick])
	check(faces.size()==9,"all portraits used")
	a.state.ch=5
	a.state.wins=3
	for attempt in 3:
		a.state.tries=attempt
		check(a.campaign_level()==2-attempt,"adaptive retry %d"%attempt)
	a.state.tries=0
	a.assist=true
	check(a.campaign_level()==0,"assist priority")
	a.toggle_theme()
	check(a.score.current==-100.0,"mute")
	a.free()
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix=prefix
	root.add_child(a)
	check(not a.score.enabled,"mute persisted")
	a.toggle_theme()
	check(a.score.current>-100,"resume music")
	a.free()
	for suffix in ["auto.json","prefs.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix+suffix))
	await process_frame
	quit(1 if failed else 0)
