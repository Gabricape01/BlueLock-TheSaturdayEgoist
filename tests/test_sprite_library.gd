extends SceneTree
const Sprites=preload("res://story/sprites.gd")
var errors:=0
func _initialize():
	call_deferred("run")
func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		errors+=1
func run():
	var total:=0
	for character in Sprites.roster():
		var poses:=Sprites.poses(character)
		check(poses.size()==10,character+" ten poses")
		for pose in poses:
			var texture:=Sprites.texture(character,pose)
			check(texture!=null,character+" "+pose)
			if texture==null: continue
			check(texture.region.size==Vector2(400,480),"common canvas")
			check(Rect2(Vector2.ZERO,texture.atlas.get_size()).encloses(texture.region),"atlas region")
			var image:=texture.atlas.get_image()
			if image.is_compressed(): image.decompress()
			var rect:=Rect2i(texture.region)
			var cut:=image.get_region(rect)
			var opaque:=false
			var transparent:=false
			for y in range(0,480,24):
				for x in range(0,400,20):
					var alpha:=cut.get_pixel(x,y).a
					opaque=opaque or alpha>0.9
					transparent=transparent or alpha<0.05
			check(opaque and transparent,character+" "+pose+" alpha")
			total+=1
	check(total==100,"100 valid sprites")
	var regions:Dictionary={}
	for id in ["kaiser","noa","prince","lavinho","snuffy","loki"]:
		var portrait:=Sprites.texture(id,"neutral")
		check(portrait!=null,"missing "+id)
		if portrait==null: continue
		var key:String=portrait.atlas.resource_path+str(portrait.region)
		check(not regions.has(key),"unique portrait "+id)
		regions[key]=true
		var pixels:=portrait.atlas.get_image()
		if pixels.is_compressed(): pixels.decompress()
		var crop:=pixels.get_region(Rect2i(portrait.region))
		check(crop.get_pixel(0,0).a<0.1 and crop.get_pixel(200,330).a>0.9,"cutout "+id)
	check(Sprites.texture("unknown","neutral")==null,"no substitutes")
	root.size=Vector2i(1280,720)
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://sprites_test_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	var before:Dictionary=a.state.duplicate(true)
	var grise_index:int=Sprites.roster().find("grise")
	a.sprite_gallery(grise_index,0,true,0)
	var stage:Control=a.layer.get_node("SpriteStage")
	check(stage.get_child_count()==4,"three sprites and a background")
	var bg:Texture2D=stage.get_node("StageBackground").texture
	a.sprite_gallery(grise_index,Sprites.poses("grise").find("speaking"),true,0)
	stage=a.layer.get_node("SpriteStage")
	check(stage.get_node("Sprite_grise").texture.region==Sprites.texture("grise","speaking").region,"pose switches")
	check(stage.get_node("StageBackground").texture.resource_path==bg.resource_path,"same background resource")
	check(a.state==before,"no campaign changes")
	a.queue_free()
	await create_timer(0.25).timeout
	if errors==0: print("PASS 100 transparent sprite poses and layered stage")
	quit(1 if errors else 0)
