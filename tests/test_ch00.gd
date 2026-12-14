extends SceneTree
var errors:=0
var seen:Dictionary={}
var a
func _initialize():
	call_deferred("run")

func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		errors+=1

func panel(expected:int):
	var p:TextureRect=a.layer.get_node("DialoguePicture")
	var path:String=a.Art.CH00_PANELS[expected-1]
	check(p.texture!=null and p.texture.resource_path==path,"exact panel "+str(expected))
	check(ResourceLoader.exists(path),"panel packed "+str(expected))
	check(p.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_CENTERED,"uncropped")
	seen[expected]=true

func run():
	root.size=Vector2i(1280,720)
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ch00_test_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	a.fresh()
	for scene_id in 3:
		check(a.state.ch==0 and a.state.part==scene_id,"scene progression")
		var c:Dictionary=a.current_scene()
		check(c.panels.size()==c.lines.size(),"every line linked")
		for line in c.lines.size():
			panel(int(c.panels[line]))
			check(a.line_label.text==c.lines[line][1],"dialogue text")
			a.next_line()
		panel(int(c.choice_panel))
		var snapshot:Dictionary=a.state.duplicate(true)
		for pick in c.choices.size():
			a.state=snapshot.duplicate(true)
			a.choose(pick)
			panel(int(c.reply_panels[pick]))
			check(a.line_label.text==c.reply[pick],"choice reply")
			a.resume("auto")
			panel(int(c.reply_panels[pick]))
		a.next_line()
	check(seen.size()==15,"all 15 unique panels")
	check(a.state.ch==1 and a.state.part==0 and a.page=="talk","handoff to original chapter 01")
	var before:Dictionary=a.read_slot("auto")
	a.read_chapter(0)
	for scene_id in 3:
		a.skip_lines()
		a.choose(0)
		a.next_line()
	check(a.read_slot("auto")==before,"archive does not modify campaign")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await create_timer(0.2).timeout
	if errors==0: print("PASS chapter 00: all 15 panels, branches, archive, and handoff")
	quit(1 if errors else 0)
