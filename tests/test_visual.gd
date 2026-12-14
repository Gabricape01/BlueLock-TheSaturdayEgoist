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

func touch_press(index:int,point:Vector2,pressed:bool,canceled:bool=false):
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=point
	e.pressed=pressed
	e.canceled=canceled
	root.push_input(e,true)

func touch_move(index:int,from:Vector2,to:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=to
	e.relative=to-from
	root.push_input(e,true)

func verify_touch(g):
	var point:=Vector2(180,240)
	var yaw:float=g.camera.yaw
	touch_press(0,point,true)
	check(g.drag_kind=="orbit","touch begins orbit")
	touch_move(0,point,point+Vector2(100,20))
	check(absf(g.camera.yaw-yaw)>0.001,"touch orbits camera")
	touch_press(0,point+Vector2(100,20),false)
	check(g.touch.is_empty() and g.drag_kind=="","orbit release")
	g.center_camera()
	g.camera.update_view(true)
	var ball:Vector2=g.camera.unproject_position(g.ball_model.position)
	check(not g.touch_hits_hud(ball),"ball not blocked by HUD")
	touch_press(1,ball,true)
	check(g.drag_kind=="aim","touch begins drawing")
	touch_move(1,ball,ball+Vector2(45,-25))
	check(g.drag_points.size()>=2,"touch updates drawn path")
	touch_press(1,ball+Vector2(45,-25),false,true)
	check(g.touch.is_empty() and g.drag_kind=="" and g.sim.phase=="decision","canceled touch does not kick")
	touch_press(2,point,true)
	touch_press(3,point+Vector2(140,0),true)
	check(g.pinch_active and g.drag_kind=="","two fingers cancel single-finger gesture")
	touch_move(3,point+Vector2(140,0),point+Vector2(180,0))
	touch_press(3,point+Vector2(180,0),false)
	touch_press(2,point,false)
	check(g.touch.is_empty() and not g.pinch_active,"pinch release")
	var hud:Vector2=g.live_top.get_global_rect().position+Vector2(10,10)
	touch_press(4,hud,true)
	check(g.touch.is_empty(),"HUD press not captured by pitch")
	touch_press(4,hud,false)
	g.center_camera()
	g.camera.update_view(true)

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
				var picture:TextureRect=a.layer.get_node("DialoguePicture")
				check(picture.texture!=null and picture.size.y>=500,"large dialogue art")
				if i==0 and j==0 and n==0:
					a.show_vignette(picture.texture)
					check(a.layer.has_node("VignetteZoom"),"full-screen art")
					a.layer.get_node("VignetteZoom").free()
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
		if i==3: verify_touch(g)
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
