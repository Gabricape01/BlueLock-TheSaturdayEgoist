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
	a.profile()
	inspect()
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
