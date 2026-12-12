extends SceneTree
# Capture the actual playable scene, with HUD and the current character assets.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size=Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-arena"))
	var game = load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var camera = game.camera
	var original_focus: Vector3=camera.focus
	# Hero camera: the real default perspective from the first scenario.
	await save_frame("01_Gameplay")
	# Low camera view demonstrates indoor ceiling and lighting.
	camera.mode=1
	camera.focus=Vector3(0,0,-12)
	camera.yaw=0.25
	camera.pitch=0.25
	camera.distance=17.5
	camera.target_fov=65.0
	camera.update_view(true)
	game.arena.adjust_walls(camera.position)
	await save_frame("02_InsideArena")
	# Tactical camera: overview of the playing area and side wall modules.
	camera.focus=Vector3.ZERO
	camera.yaw=0.20
	camera.pitch=1.19
	camera.distance=42.0
	camera.target_fov=55.0
	camera.update_view(true)
	game.arena.adjust_walls(camera.position)
	await save_frame("03_Tactical")
	# Controlled visual demonstration of the goal effect (not a played goal).
	camera.focus=Vector3(0,0.9,-22)
	camera.yaw=0.15
	camera.pitch=0.12
	camera.distance=9.0
	camera.target_fov=65.0
	camera.update_view(true)
	game.arena.adjust_walls(camera.position)
	game.arena.update_display("goal",2)
	game.arena.goal_impact(Vector3(0.6,1.1,-22))
	game.arena.tick_visuals(0.13)
	await save_frame("04_GoalEffect")
	# Real simulation steps: capture actual moving-ball states, not concept art.
	if not await capture_kick(game,0,Vector3(-5,0.11,7),"pass",0.0,"05_CinematicPass"):
		quit(1)
		return
	if not await capture_kick(game,4,Vector3(2.6,1.2,-22),"curve",0.85,"06_CinematicCurve"):
		quit(1)
		return
	camera.reset_view(Vector3.ZERO)
	camera.direct_goal(Vector3(0.6,1.1,-22),Vector3(0,0,-12))
	camera.update_view(true)
	game.arena.update_display("goal",2)
	game.arena.goal_impact(Vector3(0.6,1.1,-22))
	game.arena.tick_visuals(0.13)
	game.arena.adjust_walls(camera.position)
	await save_frame("07_GoalCamera_Demo")
	if not await capture_replay(game):
		quit(1)
		return
	game.open_editor()
	await process_frame
	await save_frame("11_ScenarioEditor")
	var data: Dictionary=game.editor.get_data()
	data.name="Triangolazione custom"
	data.description="Costruisci l'azione: due passaggi e gol."
	data.positions=[[-4,9],[6,1],[-7,-9],[0,-8],[11,-12],[-12,-15],[0,-21]]
	data.passes=2
	data.goal=true
	data.receiver=-1
	data.holder=1
	game.editor.set_data(data)
	await process_frame
	await save_frame("12_CustomLayout")
	game.play_custom(data)
	game.camera.update_view(true)
	game.update_offscreen()
	await save_frame("13_CustomPlaytest")
	if not await capture_flow(game):
		quit(1)
		return
	game.select_builtin(0)
	game.camera.make_current()
	game.center_camera()
	game.camera.update_view(true)
	game.arena.adjust_walls(game.camera.position)
	game.update_offscreen()
	await process_frame
	await RenderingServer.frame_post_draw
	game.toggle_pause()
	await save_frame("17_PauseMenu")
	game.open_audio_menu()
	await save_frame("20_AudioSettings")
	game.audio_menu.visible=false
	game.toggle_pause()
	game.center_camera()
	game.arena.adjust_walls(game.camera.position)
	await process_frame
	# Controlled result-state preview, not a played goal.
	game.completed=true
	game.update_hud()
	if game.outcome_tween!=null: game.outcome_tween.custom_step(0.3)
	await save_frame("18_SuccessHUD_Demo")
	game.completed=false
	game.sim.finish("lost","Intercetto di Rin.")
	game.update_hud()
	if game.outcome_tween!=null: game.outcome_tween.custom_step(0.3)
	await save_frame("19_FailureHUD_Demo")
	camera.focus=original_focus
	quit(0)

func capture_kick(game: Node, scenario: int, target: Vector3, expected: String, bend: float, label: String) -> bool:
	game.scenario=scenario
	game.scenario_select.select(scenario)
	game.reset_scenario()
	game.set_physics_process(false)
	if not game.sim.kick(target,"auto",bend):
		push_error("Capture kick rejected: "+label)
		return false
	for i in range(90):
		game.sim.tick()
		game.kick_age+=1.0/60.0
		if game.sim.phase=="flight" and game.sim.elapsed>=0.15: break
	if game.sim.phase!="flight":
		push_error("Capture flight ended too early: "+label)
		return false
	game.camera.direct_action(game.sim.ball,game.sim.velocity,game.sim.kick_type,float(game.sim.spin))
	if game.camera.framing!=expected:
		push_error("Unexpected camera framing: "+game.camera.framing)
		return false
	game.camera.update_view(true)
	game.update_scene(1.0/60.0)
	game.update_hud()
	game.update_offscreen()
	game.arena.update_display(game.sim.phase,game.sim.passes)
	game.arena.adjust_walls(game.camera.position)
	await save_frame(label)
	return true

func capture_replay(game: Node) -> bool:
	game.scenario=4
	game.scenario_select.select(4)
	game.reset_scenario()
	game.set_physics_process(false)
	if not game.sim.kick(Vector3(2.6,1.2,-22),"auto",0.85):
		push_error("Replay capture kick rejected")
		return false
	game.tape.begin(game.visual_frame())
	for i in range(620):
		game._physics_process(1.0/60.0)
		if not game.tape.recording: break
	game.start_replay()
	if not game.tape.playing:
		push_error("Replay capture not available")
		return false
	game.tape.cursor=game.tape.duration()*0.55
	for angle in range(3):
		game.tape.angle=angle
		game.replay_angle_button.text=game.REPLAY_ANGLES[angle]
		game.show_replay_frame()
		await save_frame("08_ReplayHero" if angle==0 else ("09_ReplaySide" if angle==1 else "10_ReplayGoal"))
	game.stop_replay()
	return true

func capture_flow(game: Node) -> bool:
	game.select_builtin(2)
	game.set_physics_process(false)
	game.toggle_flow()
	if not game.sim.flow_armed:
		push_error("Flow activation failed")
		return false
	game.update_flow_visuals(0.35)
	game.camera.focus_player(game.actors[0].position)
	game.camera.update_view(true)
	game.arena.adjust_walls(game.camera.position)
	await save_frame("14_GriseFlow")
	var data: Dictionary=game.Library.from_builtin(0)
	data.holder=1
	game.play_custom(data)
	game.toggle_flow()
	if not game.lane_mesh.visible:
		push_error("Meta Vision lanes absent")
		return false
	game.camera.update_view(true)
	game.update_flow_visuals(0.4)
	game.arena.adjust_walls(game.camera.position)
	await save_frame("15_IsagiMetaVision")
	data.holder=2
	game.play_custom(data)
	game.toggle_flow()
	game.update_flow_visuals(0.45)
	game.camera.focus_player(game.actors[2].position)
	game.camera.update_view(true)
	game.arena.adjust_walls(game.camera.position)
	await save_frame("16_BachiraFlow")
	return true

func save_frame(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if im==null or im.is_empty():
		push_error("Missing arena rendering")
		quit(1)
		return
	if im.save_png("res://ci-arena/"+label+".png")!=OK:
		push_error("Cannot save arena rendering")
		quit(1)
		return
	print("RENDER ARENA ",label)
