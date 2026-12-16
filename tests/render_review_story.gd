extends SceneTree
var a
var count:=0
func _initialize():
	call_deferred("run")
func shot(label:String):
	await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_jpg("user://reviewstory/"+label+".jpg")!=OK:
		push_error(label)
		quit(1)
	count+=1

func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reviewstory"))
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://nel_reviewstory_"
	root.add_child(a)
	a.slow=true
	a.test_mode=true
	a.state=a.initial_state()
	for ch in [0,1,2,3,4,5,7]:
		a.state.ch=ch
		for part in 3:
			a.state.part=part
			a.state.stage="talk"
			for n in a.current_scene().lines.size():
				a.state.line=n
				a.dialogue()
				await shot("ch%d_%d_%02d"%[ch,part,n])
	print("PASS rendered ",count)
	a.score.silence()
	a.queue_free()
	a=null
	await create_timer(0.4).timeout
	for i in 8: await process_frame
	quit()
