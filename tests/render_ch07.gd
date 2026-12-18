extends SceneTree
# Chapter 06-07 captures: NEL panels in the dialogue and chapter 07 on panels + sprites.

func _initialize():
	call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-ch07"))
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ci_ch07_"
	a.score.enabled=false
	root.add_child(a)
	a.slow=true
	a.start_test_chapter(6,false)
	for beat in [[1,0,"06_kaiser_panel"],[1,2,"06_kaiser_sprite"],[1,9,"06_fermo_immagine"],[2,5,"06_noa_sprite"],[2,6,"06_noa_grise"]]:
		a.state.part=beat[0]
		a.state.line=beat[1]
		a.dialogue()
		await shot(beat[2])
	a.fresh()
	a.state.ch=7
	a.state.flags["nel_club_id"]="munchen"
	for beat in [[0,0,"07_ufficio_panel"],[0,6,"07_video_sette"],[0,1,"07_ego"],[0,4,"07_grise"],[1,0,"07_armadietto"],[1,2,"07_isagi"],[2,3,"07_sette_matita"],[2,6,"07_firma"]]:
		a.state.part=beat[0]
		a.state.line=beat[1]
		a.state.stage="talk"
		a.dialogue()
		await shot(beat[2])
	a.state.club="Bastard München"
	a.state.stage="final"
	a.state.flags["signed"]=true
	a.reveal_gift()
	await shot("07_regalo_pacchetto")
	a.slow=false
	a.open_gift()
	await create_timer(0.62).timeout
	await shot("07_regalo_apertura")
	await create_timer(2.6).timeout
	await shot("07_regalo_maglia")
	a.queue_free()
	await create_timer(0.35).timeout
	print("PASS captured 16 chapter 06-07 screenshots")
	quit()

func shot(title:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("res://ci-ch07/"+title+".png")!=OK:
		push_error("Missing chapter 07 frame")
		quit(1)
