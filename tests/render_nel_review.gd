extends SceneTree
var a
var count:=0
func _initialize():
	call_deferred("run")
func shot(label:String):
	await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("user://review/"+label+".png")!=OK:
		push_error(label)
		quit(1)
	count+=1

func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://review"))
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://nel_review_"
	root.add_child(a)
	a.slow=true
	a.start_test_chapter(6,false)
	for part in 3:
		a.state.part=part
		a.state.stage="talk"
		for n in a.current_scene().lines.size():
			a.state.line=n
			a.dialogue()
			await shot("scene%d_%02d"%[part,n])
		for j in a.current_scene().choices.size():
			a.state.stage="talk"
			a.skip_lines()
			if j==0: await shot("choice%d"%part)
			a.choose(j)
			await shot("reply%d_%d"%[part,j])
	for i in 5:
		for j in 2:
			a.start_test_chapter(6,true)
			a.choose(i)
			a.next_line()
			if j==0:
				await shot("master%d"%i)
				a.layer.get_node("MasterZoom").pressed.emit()
				await shot("zoom%d"%i)
				a.master_dialogue()
			a.choose_master(j)
			await shot("answer%d_%d"%[i,j])
			a.complete_master()
			a.finish(j==0,"Provino superato" if j==0 else "Ritiro dalla prova")
			await shot("result%d_%d"%[i,j])
	print("PASS rendered ",count)
	a.score.silence()
	a.queue_free()
	a=null
	await create_timer(0.4).timeout
	for i in 8: await process_frame
	quit()
