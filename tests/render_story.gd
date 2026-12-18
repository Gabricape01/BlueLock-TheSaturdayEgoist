extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-story"))
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ci_demo_"
	root.add_child(a)
	a.score.enabled=false
	a.slow=true
	await shot("01_menu")
	a.fresh()
	await shot("02_invitation")
	a.next_line()
	await shot("14_portrait")
	for scene_id in 3:
		a.skip_lines()
		if scene_id==2: await shot("05_ego")
		a.choose(0)
		if scene_id==1: await shot("06_insert")
		a.next_line()
	a.minigame.autoplay()
	a.rhythm_continue()
	for scene_id in 3:
		a.skip_lines()
		if not a.current_scene().choices.is_empty(): a.choose(1)
		a.next_line()
	await shot("03_block")
	a.visit(1)
	await shot("07_gym")
	a.room_drill()
	await shot("10_power")
	a.begin()
	await shot("04_trial")
	a.remove_minigame()
	a.finish(true,"Tre varchi superati")
	await shot("08_result")
	a.state.ch=2
	a.launch(false)
	await shot("09_pitch")
	a.field.show_manga(4,"FLOW")
	await create_timer(0.18).timeout
	await shot("11_flow")
	a.remove_field()
	a.state.ch=7
	a.state.club="München"
	a.state.stage="final"
	a.sign_deal()
	await shot("12_contract")
	await a.save_print("Contratto",Rect2(45,106,1190,450))
	if not a.layer.has_node("Receipt") or not a.layer.get_node("Receipt").text.begins_with("Salvato"): push_error("Contract export failed")
	a.player_card()
	await shot("13_card")
	await a.save_print("Carta",Rect2(50,102,1180,458))
	if not a.layer.has_node("Receipt") or not a.layer.get_node("Receipt").text.begins_with("Salvato"): push_error("Card export failed")
	a.score.silence()
	a.queue_free()
	a=null
	await create_timer(0.35).timeout
	for i in 8: await process_frame
	print("PASS captured 14 campaign screenshots")
	call_deferred("quit")

func shot(title:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("res://ci-story/"+title+".png")!=OK:
		push_error("Missing adventure frame")
		quit(1)
