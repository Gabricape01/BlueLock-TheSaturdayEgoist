extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-story"))
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ci_demo_"
	root.add_child(a)
	a.slow=true
	await shot("01_menu")
	a.fresh()
	await shot("02_invitation")
	for scene_id in 3:
		a.skip_lines()
		a.choose(0)
		a.next_line()
	for scene_id in 3:
		a.skip_lines()
		a.choose(1)
		a.next_line()
	await shot("03_block")
	a.begin()
	await shot("04_trial")
	quit()

func shot(title:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("res://ci-story/"+title+".png")!=OK:
		push_error("Missing adventure frame")
		quit(1)
