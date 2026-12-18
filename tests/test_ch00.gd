extends SceneTree
var errors:=0
var seen:Dictionary={}
var spoken_count:=0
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
			if c.vn[line]==null:
				panel(int(c.panels[line]))
			else:
				var stage:Control=a.layer.get_node("SpriteStage")
				check(stage.get_node("StageBackground").texture.resource_path==c.vn[line].background,"VN background")
				for actor in c.vn[line].actors:
					var node_path:String=("MonitorFrame/" if actor.get("monitor",false) else "")+"Sprite_"+actor.character
					var node:TextureRect=stage.get_node(node_path)
					check(node.texture.region==a.Sprites.texture(actor.character,actor.pose).region,"correct pose "+actor.character)
				spoken_count+=1
			check(a.line_label.text==c.lines[line][1],"dialogue text")
			a.next_line()
		if not c.choices.is_empty():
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
	check(spoken_count==31,"all dialogue beats use sprites")
	for path in a.Art.CH00_PANELS:
		check(ResourceLoader.exists(path),"retained panel "+path)
	check(a.page=="rhythm" and a.minigame.chart.id=="ch00_replay","chapter 00 replay Rhythm")
	a.minigame.autoplay()
	a.rhythm_continue()
	check(a.state.ch==1 and a.state.part==0 and a.page=="talk","handoff to original chapter 01")
	var before:Dictionary=a.read_slot("auto")
	a.read_chapter(0)
	for scene_id in 3:
		a.skip_lines()
		if not a.current_scene().choices.is_empty(): a.choose(0)
		a.next_line()
	check(a.read_slot("auto")==before,"archive does not modify campaign")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await create_timer(0.2).timeout
	if errors==0: print("PASS chapter 00: hybrid scenes, all 15 panels available, branches, archive, and handoff")
	quit(1 if errors else 0)
