extends SceneTree
var failures := 0
func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1
func _initialize() -> void:
	call_deferred("run_tests")
func run_tests() -> void:
	root.size=Vector2i(1280,720)
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	await process_frame
	require(not game.pause_menu.visible and not game.outcome_panel.visible,"clean initial HUD")
	require(game.portrait.texture!=null and game.identity_label.text.contains("GRISE"),"holder portrait and identity")
	require(game.live_top.get_global_rect().end.y<110 and game.live_bottom.get_global_rect().position.y>560,"HUD preserves central field")
	require(game.flow_button.size.y>=48 and game.pause_button.size.y>=48,"primary touch targets")
	var snapshot: Dictionary=game.sim.snapshot().duplicate(true)
	game.toggle_pause()
	require(game.paused and game.pause_menu.visible,"pause opens modal")
	require(game.scenario_select.is_visible_in_tree() and game.editor_button.is_visible_in_tree(),"advanced controls in menu")
	game.toggle_pause()
	require(not game.paused and not game.pause_menu.visible and game.sim.snapshot()==snapshot,"resume preserves play")
	game.sim.owner=1
	game.update_hud()
	require(game.identity_label.text.contains("ISAGI") and game.portrait.texture==game.PORTRAITS[1],"identity follows possession")
	game.sim.finish("lost","Intercetto")
	game.update_hud()
	require(game.outcome_panel.visible and not game.outcome_next.visible,"failure offers retry")
	game.completed=true
	game.update_hud()
	require(game.outcome_panel.visible and game.outcome_next.visible,"success offers continuation")
	game.reset_scenario()
	require(not game.outcome_panel.visible and not game.pause_menu.visible,"reset clears overlays")
	game.open_editor()
	require(game.editor_active and not game.ui.visible,"editor replaces HUD")
	game.close_editor()
	require(not game.editor_active and game.ui.visible and not game.paused,"editor restores HUD")
	game.free()
	quit(failures)
