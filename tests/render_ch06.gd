extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-ch06"))
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ci_ch06_"
	a.score.enabled=false
	root.add_child(a)
	a.slow=true
	a.start_test_chapter(6,true)
	await shot("00_club_selection")
	for i in 5:
		a.start_test_chapter(6,true)
		a.choose(i)
		a.next_line()
		await shot("%02d_master"%(i+1))
		a.choose_master(i%2)
		await shot("%02d_reply"%(i+1))
	a.queue_free()
	await create_timer(0.35).timeout
	print("PASS captured 11 chapter 06 screenshots")
	quit()

func shot(title:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("res://ci-ch06/"+title+".png")!=OK:
		push_error("Missing chapter 06 frame")
		quit(1)
