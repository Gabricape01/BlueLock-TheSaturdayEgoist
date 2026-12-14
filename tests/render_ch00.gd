extends SceneTree
var seen:Dictionary={}
func _initialize():
	call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-ch00"))
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ci_ch00_"
	a.score.enabled=false
	root.add_child(a)
	a.slow=true
	a.fresh()
	for scene_id in 3:
		a.state.ch=0
		a.state.part=scene_id
		a.state.stage="talk"
		var c:Dictionary=a.current_scene()
		for line in c.lines.size()+1:
			a.state.line=line
			a.dialogue()
			var index:int=c.choice_panel if line==c.lines.size() else c.panels[line]
			await shot(index)
		for pick in c.choices.size():
			a.state.stage="reply"
			a.state.pick=pick
			a.dialogue()
			await shot(int(c.reply_panels[pick]))
	# Release audio and all deferred scene nodes before ending the rendering harness.
	a.score.silence()
	a.queue_free()
	a=null
	await create_timer(0.35).timeout
	for i in 8: await process_frame
	if seen.size()==15: print("PASS captured all 15 chapter 00 screenshots")
	call_deferred("finish")

func finish():
	quit(0 if seen.size()==15 else 1)
func shot(index:int):
	if seen.has(index): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	if pic==null or pic.is_empty() or pic.save_png("res://ci-ch00/panel_%02d.png"%index)!=OK:
		push_error("Missing chapter 00 frame")
		quit(1)
		return
	seen[index]=true
