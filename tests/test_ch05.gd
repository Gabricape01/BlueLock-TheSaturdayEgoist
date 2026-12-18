extends SceneTree
var errors:=0
var a
const PANELS=["01_tunnel.webp","02_controllo.webp","03_stadio.webp","04_partita.webp"]
const BACKGROUNDS=["tunnel.webp","controllo.webp","stadio.webp","spogliatoi.webp"]
func _initialize():
	call_deferred("run")
func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		errors+=1
func inspect_beat(beat:Dictionary):
	var stage:Control=a.layer.get_node("SpriteStage")
	check(stage.get_node("StageBackground").texture.resource_path==beat.background,"dedicated U-20 background")
	check(a.layer.get_node("DialogueOverlay").color.a<1.0,"transparent caption")
	for actor in beat.actors:
		var node_path:String=("MonitorFrame/" if actor.get("monitor",false) else "")+"Sprite_"+actor.character
		var node:TextureRect=stage.get_node(node_path)
		check(node.texture.region==a.Sprites.texture(actor.character,actor.pose).region,"correct pose "+actor.character)
func run():
	root.size=Vector2i(1280,720)
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ch05_test_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	for name in PANELS:
		check(ResourceLoader.exists("res://art/ch05/"+name,"Texture2D"),"panel "+name)
	for name in BACKGROUNDS:
		check(ResourceLoader.exists("res://art/backgrounds/ch05/"+name,"Texture2D"),"background "+name)
	a.start_test_chapter(5,false)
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
				check(a.layer.get_node("DialoguePicture").texture.resource_path=="res://art/ch05/"+PANELS[int(c.panels[n])-1],"narrative panel")
			a.next_line()
		if not c.choices.is_empty():
			a.choose(0)
			check(a.line_label.text==c.reply[0],"choice reply")
			a.next_line()
	check(count==18 and a.page=="brief","18 layered beats and briefing")
	a.begin()
	check(a.page=="u20_intro","cinematic entry")
	a.u20_shot(3)
	check(a.layer.get_node("SpriteStage").get_node("StageBackground").texture.resource_path=="res://art/ch05/04_partita.webp","action illustration in cinematic")
	a.u20_skip()
	check(a.page=="rhythm","tunnel Rhythm after the cinematic")
	a.minigame.autoplay()
	a.rhythm_continue()
	await process_frame
	check(a.page=="result" and a.state.won and a.state.match.is_empty(),"tunnel Rhythm decides the match")
	for outcome in ["win","draw","loss"]:
		a.finish(outcome=="win","VITTORIA 3 – 2" if outcome=="win" else ("PAREGGIO 2 – 2" if outcome=="draw" else "SCONFITTA 1 – 2"))
		var before:Dictionary=a.state.duplicate(true)
		var beats:Array=a.chapter().post_vn[outcome]
		for i in beats.size():
			a.chapter1_result(i)
			inspect_beat(beats[i])
			check(a.line_label.text==beats[i].text,"actual outcome dialogue "+outcome)
		check(a.state==before,"no duplicate rewards")
	a.advance()
	check(a.page=="test_chapters","test completion returns to menu")
	check(not FileAccess.file_exists(a.prefix+"auto.json"),"QA has no autosave side effect")
	a.queue_free()
	await create_timer(0.25).timeout
	if errors==0: print("PASS chapter 05: dedicated assets, 18 layered beats, three outcomes and isolated 4v4")
	quit(1 if errors else 0)
