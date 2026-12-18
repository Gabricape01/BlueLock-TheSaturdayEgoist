extends SceneTree
var errors:=0
var a
func _initialize():
	call_deferred("run")
func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		errors+=1
func inspect_beat(beat:Dictionary):
	var stage:Control=a.layer.get_node("SpriteStage")
	check(stage.get_node("StageBackground").texture.resource_path==beat.background,"background")
	check(a.layer.get_node("DialogueOverlay").color.a<1.0,"transparent caption")
	for actor in beat.actors:
		var node_path:String=("MonitorFrame/" if actor.get("monitor",false) else "")+"Sprite_"+actor.character
		var node:TextureRect=stage.get_node(node_path)
		check(node.texture.region==a.Sprites.texture(actor.character,actor.pose).region,"correct pose "+actor.character)
func run():
	root.size=Vector2i(1280,720)
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ch04_test_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	a.fresh()
	a.state.ch=4
	a.state.line=0
	a.state.part=0
	a.state.stage="talk"
	a.route()
	var count:=0
	for scene_id in 3:
		var c:Dictionary=a.current_scene()
		check(c.vn.size()==c.lines.size(),"each line has visual data")
		for n in c.lines.size():
			check(a.line_label.text==c.lines[n][1],"dialogue text")
			if c.vn[n]!=null:
				inspect_beat(c.vn[n])
				count+=1
			else:
				check(a.layer.get_node("DialoguePicture").texture.resource_path==a.Art.CH04_PANELS[int(c.panels[n])-1],"narrative panel")
			a.next_line()
		if not c.choices.is_empty():
			var snapshot:Dictionary=a.state.duplicate(true)
			for pick in c.choices.size():
				a.state=snapshot.duplicate(true)
				a.choose(pick)
				check(a.line_label.text==c.reply[pick],"reply")
				a.resume("auto")
				check(a.line_label.text==c.reply[pick],"saved choice")
			a.next_line()
	check(count==20 and a.page=="brief","20 layered beats and trial briefing")
	var snapshot:Dictionary=a.state.duplicate(true)
	a.rhythm_level=0
	check(a.story_level()==1,"from chapter 04 no Facile")
	a.begin()
	check(a.page=="rhythm" and a.minigame.chart.id=="ch04_punto_cieco" and a.minigame.level==1,"blind side Rhythm at Normale or above")
	a.remove_minigame()
	a.state=snapshot.duplicate(true)
	a.briefing()
	a.cycle_story_rhythm_level()
	a.cycle_story_rhythm_level()
	a.cycle_story_rhythm_level()
	check(a.story_level()==1,"briefing level cycle skips Facile")
	a.state=snapshot.duplicate(true)
	check(a.chapter().task=="Leggi il punto cieco: note che arrivano tardi","unchanged training objective")
	for outcome in ["win","loss"]:
		a.finish(outcome=="win","COMBINAZIONE RIUSCITA" if outcome=="win" else "PALLA PERSA")
		var before:Dictionary=a.state.duplicate(true)
		var beats:Array=a.chapter().post_vn[outcome]
		for i in beats.size():
			a.chapter1_result(i)
			inspect_beat(beats[i])
			check(a.line_label.text==beats[i].text,"actual outcome dialogue")
		check(a.state==before,"no duplicate rewards")
	var before:Dictionary=a.read_slot("auto")
	a.read_chapter(4)
	for i in 3:
		a.skip_lines()
		if not a.current_scene().choices.is_empty(): a.choose(0)
		a.next_line()
	check(a.read_slot("auto")==before,"archive does not overwrite active save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await create_timer(0.25).timeout
	if errors==0: print("PASS chapter 04: 20 layered beats, two outcome branches, archive and pair-drill handoff")
	quit(1 if errors else 0)
