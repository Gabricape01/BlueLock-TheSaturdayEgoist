extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-ch03"))
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ci_ch03_"
	a.score.enabled=false
	root.add_child(a)
	a.slow=true
	a.fresh()
	a.state.ch=3
	for scene_id in 3:
		a.state.part=scene_id
		a.state.stage="talk"
		for n in a.current_scene().lines.size():
			a.state.line=n
			a.dialogue()
			await shot("scene_%d_beat_%02d"%[scene_id+1,n+1])
	for outcome in ["win","loss"]:
		a.finish(outcome=="win","GOL" if outcome=="win" else "PARATA")
		var beats:Array=a.chapter().post_vn[outcome]
		for i in beats.size():
			a.chapter1_result(i)
			await shot(outcome+"_%d"%(i+1))
	a.score.silence()
	a.queue_free()
	a=null
	await create_timer(0.35).timeout
	for i in 8: await process_frame
	print("PASS captured 30 chapter 03 screenshots")
	call_deferred("quit")
func shot(title:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("res://ci-ch03/"+title+".png")!=OK:
		push_error("Missing chapter 03 frame")
		quit(1)
