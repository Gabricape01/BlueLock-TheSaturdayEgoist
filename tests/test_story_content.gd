extends SceneTree
var errors := 0

func verify(ok:bool, what:String):
	if not ok:
		errors+=1
		print("FAIL ",what)

func _initialize():
	call_deferred("run")

func run():
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://storycheck_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	var choices:=0
	var lines:=0
	for i in 8:
		a.fresh()
		a.state.ch=i
		var c:Dictionary=a.chapter()
		verify(c.scenes.size()==3,"scenes")
		for j in 3:
			var sc:Dictionary=c.scenes[j]
			verify(sc.lines.size()==sc.portrait.size() and sc.choices.size()==sc.reply.size(),"paired content")
			if i==5:
				verify(sc.vn.size()==sc.lines.size() and sc.panels.size()==sc.lines.size(),"U-20 VN aligned")
				for beat in sc.vn:
					if beat==null: continue
					for actor in beat.actors: verify(a.Sprites.has_pose(actor.character,actor.pose),"U-20 valid sprite pose")
			if i>0 or j>=2:
				var raw:=JSON.stringify(sc).to_lower()
				var cast:=RegEx.create_from_string("\\b(sami|nico)\\b")
				verify(cast.search(raw)==null,"outside cast")
				for l in sc.lines: verify(l[0] in ["GRISE","GRISE  /  PENSIERO","FUORI CAMPO","ISAGI","RIN","EGO","ANRI"] or (i==6 and l[0] in ["KAISER","NOEL NOA"]) or (i in [2,5] and l[0] in ["BACHIRA","BAROU","NAGI"]),"speaker")
			a.state.part=j
			a.state.stage="talk"
			a.state.pick=0
			for n in sc.lines.size():
				a.state.line=n
				a.dialogue()
				verify(a.line_label.text==sc.lines[n][1],"dialogue")
				lines+=1
			a.skip_lines()
			var snapshot:Dictionary=a.state.duplicate(true)
			for k in sc.choices.size():
				a.state=snapshot.duplicate(true)
				a.choose(k)
				a.resume("auto")
				verify(a.state.part==j and a.line_label.text==sc.reply[k],"saved reply")
				choices+=1
		if i in [1,2,3,4,5,6]:
			a.state.stage="hub"
			a.visit(int(c.quest[0]))
			a.resolve_quest()
			a.resume("auto")
			verify(a.quest_step()==1,"pending quest")
			a.visit(int(c.quest[1]))
			a.resolve_quest()
			a.resolve_quest()
			verify(a.state.xp==20 and a.quest_step()==2,"quest once")
	a.fresh()
	a.state.erase("part")
	a.state.ch=4
	a.state.stage="hub"
	a.state.pick=1
	a.write_slot()
	a.resume("auto")
	verify(a.page=="hub" and a.state.part==2 and a.state.pick==1,"V7.0 save")
	var before:Dictionary=a.read_slot("auto")
	a.read_chapter(0)
	for j in 3:
		a.skip_lines()
		if not a.current_scene().choices.is_empty(): a.choose(0)
		a.next_line()
	verify(a.read_slot("auto")==before,"archive does not overwrite")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	if not errors: print("PASS story content ",lines," lines, ",choices," branches")
	a.queue_free()
	await process_frame
	quit(1 if errors else 0)
