extends SceneTree
var errors:=0
var a
func _initialize():
	call_deferred("run")

func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		errors+=1

func inspect():
	var controls: Array=[]
	for node in a.layer.get_children():
		if node is Button:
			check(Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(node.get_rect()),a.page+" overflow "+node.text)
			for other in controls:
				check(not other.get_rect().intersects(node.get_rect()),a.page+" overlap "+node.text)
			controls.append(node)
		if node is TextureRect:
			check(node.texture!=null,"missing illustration")
			if node.texture is AtlasTexture:
				check(Rect2(Vector2.ZERO,node.texture.atlas.get_size()).encloses(node.texture.region),"atlas bounds")

func run():
	root.size=Vector2i(1280,720)
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://visual_check_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	await process_frame
	inspect()
	a.fresh()
	for i in 8:
		a.state.ch=i
		for j in 3:
			a.state.part=j
			a.state.stage="talk"
			var c:Dictionary=a.current_scene()
			check(c.bg in a.Art.PLACES,c.bg)
			for n in c.lines.size():
				a.state.line=n
				a.dialogue()
				check(a.line_label.get_minimum_size().y<=186,c.lines[n][1])
			a.skip_lines()
			inspect()
	a.state.ch=5
	a.hub()
	inspect()
	for i in 8:
		a.visit(i)
		inspect()
	for i in [2,3,4,5,6]:
		a.state.ch=i
		a.state.pick=0
		a.launch(false)
		var g=a.field
		g.set_physics_process(false)
		await process_frame
		await process_frame
		var point:Vector2=g.camera.unproject_position(g.sim.ball)
		print("BALL ",i," ",point)
		check(Rect2(28,110,1224,447).has_point(point),"ball behind HUD")
		check(g.story_score!=null and g.story_score.text.contains("GRISE"),"score")
		a.remove_field()
	a.state.ch=2
	for win in [true,false]:
		a.state.won=win
		a.state.result="VITTORIA  3 – 2" if win else "SCONFITTA  0 – 2"
		a.result_screen()
		inspect()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await create_timer(0.2).timeout
	if errors==0: print("PASS art coverage and interactive layout")
	quit(1 if errors else 0)
