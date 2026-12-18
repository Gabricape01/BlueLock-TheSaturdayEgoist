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

func mouse_press(point:Vector2,pressed:bool):
	var e:=InputEventMouseButton.new()
	e.device=InputEvent.DEVICE_ID_EMULATION
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	e.position=point
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(e,true)

func mouse_move(origin:Vector2,point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.device=InputEvent.DEVICE_ID_EMULATION
	e.position=point
	e.relative=point-origin
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func verify_mobile_mouse(g):
	g.mobile_input=false
	var point:=Vector2(180,240)
	var yaw:float=g.camera.yaw
	mouse_press(point,true)
	check(g.mouse_gesture and g.drag_kind=="orbit","emulated mouse starts orbit without platform flag")
	mouse_move(point,point+Vector2(100,20))
	check(absf(g.camera.yaw-yaw)>0.001,"emulated mouse rotates camera")
	mouse_press(point+Vector2(100,20),false)
	check(not g.mouse_gesture and g.drag_kind=="","emulated mouse release")
	g.center_camera()
	g.camera.update_view(true)
	var ball:Vector2=g.camera.unproject_position(g.ball_model.position)
	mouse_press(ball,true)
	check(g.drag_kind=="aim","emulated mouse starts trajectory")
	mouse_move(ball,ball+Vector2(45,-25))
	check(g.drag_points.size()>=2,"emulated mouse draws")
	g.reset_pointer_state()
	mouse_press(point,true)
	touch_press(8,point,true)
	check(not g.mouse_gesture and g.touch.has(8),"native touch takes over emulation")
	touch_move(8,point,point+Vector2(50,0))
	var after:float=g.camera.yaw
	mouse_move(point,point+Vector2(50,0))
	check(absf(g.camera.yaw-after)<0.0001,"duplicate mouse motion does not rotate twice")
	touch_press(8,point+Vector2(50,0),false)
	mouse_press(point+Vector2(50,0),false)
	check(g.touch.is_empty() and not g.mouse_gesture and g.drag_kind=="","mixed pointer release")
	touch_move(9,point,point+Vector2(25,0))
	check(g.drag_kind=="orbit","native drag recovers missing initial press")
	touch_press(9,point+Vector2(25,0),false)
	g.mobile_input=false
	g.center_camera()
	g.camera.update_view(true)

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
	var hud:Vector2=g.pause_button.get_global_transform_with_canvas()*(g.pause_button.size*0.5)
	touch_press(4,hud,true)
	check(g.touch.is_empty(),"HUD press not captured by pitch")
	touch_press(4,hud,false)
	# The HUD tap can open the pause menu. Restore play before testing the next pointer.
	if g.paused: g.toggle_pause()
	check(not g.paused,"pitch active after HUD test")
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
	a.touch_probe()
	touch_press(11,Vector2(200,300),true)
	touch_move(11,Vector2(200,300),Vector2(300,350))
	check(a.probe_native>=2 and a.probe_trace.get_point_count()>=2,"home diagnostic receives and draws raw touch")
	touch_press(11,Vector2(300,350),false)
	a.home()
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
				var picture:TextureRect=a.layer.get_node_or_null("DialoguePicture")
				if i==6 and not a.nel_panel_line(c,n):
					check(a.layer.has_node("SpriteStage/StageBackground"),"NEL background")
					check(a.layer.has_node("SpriteStage/Sprite_grise"),"NEL independent Grise")
					check(a.layer.get_node("DialogueOverlay").color.a<1.0,"NEL caption")
				elif i!=6 and c.vn[n]!=null:
					var stage:Control=a.layer.get_node("SpriteStage")
					var background:Texture2D=stage.get_node("StageBackground").texture
					if i==5 and not ResourceLoader.exists(c.vn[n].background,"Texture2D"):
						check(background is AtlasTexture and background.atlas==a.Art.BLOCK,"U-20 local background fallback")
					elif i==7:
						var expected:Texture2D=a.staged_texture(c.vn[n].background,c.vn[n].fallback)
						check(background.resource_path==expected.resource_path if expected.resource_path!="" else (background is AtlasTexture and background.atlas==a.Art.BLOCK),"chapter 07 background or placeholder")
						check(stage.find_child("Sprite_grise",true,false)!=null,"chapter 07 independent Grise")
						check(stage.get_node("StageBackground").material!=null,"chapter 07 black and white")
					else:
						check(background.resource_path==c.vn[n].background,"fixed VN background")
					if i==5:
						for actor in c.vn[n].actors:
							var sprite:TextureRect=stage.find_child("Sprite_"+str(actor.character),true,false)
							check(sprite!=null and sprite.texture!=null,"U-20 independent sprite")
					check(a.layer.get_node("DialogueOverlay").color.a<1.0,"transparent caption")
				else:
					check(picture!=null and picture.texture!=null and picture.size.x>=1100 and picture.size.y>=430,"large dialogue art")
					if i<=4: check(picture.texture.resource_path==a.hybrid_panel_paths()[int(c.panels[n])-1],"prologue beat art")
					if i==5:
						var names:Array=["01_tunnel.webp","02_controllo.webp","03_stadio.webp"]
						check(picture.texture.resource_path=="res://art/ch05/"+names[int(c.panels[n])-1],"U-20 dedicated narrative illustration")
					if i==7:
						check(picture.texture==a.chapter7_panel(int(c.panels[n])) and picture.material!=null,"chapter 07 panel in black and white")
				if i!=6:
					check(a.line_label.get_minimum_size().y<=68,"prologue dialogue fits caption: "+str(a.line_label.get_minimum_size().y)+" "+c.lines[n][1])
					inspect()
				if i==0 and j==0 and n==0:
					a.show_vignette(picture.texture)
					check(a.layer.has_node("VignetteZoom"),"full-screen art")
					a.layer.get_node("VignetteZoom").free()
			a.skip_lines()
			inspect()
	for i in range(1,7):
		a.state.ch=i
		a.briefing()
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
		check(is_instance_valid(g.touch_debug) and g.touch_debug.text.contains("INPUT"),"diagnostic visible independently of platform")
		if i==3:
			verify_touch(g)
			verify_mobile_mouse(g)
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
