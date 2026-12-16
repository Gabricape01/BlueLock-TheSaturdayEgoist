extends SceneTree
const Library = preload("res://gameplay/scenario_library.gd")
var failures := 0
func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1
func _initialize() -> void:
	call_deferred("run_tests")
func run_tests() -> void:
	for i in range(Library.Builtins.DATA.size()):
		require(Library.valid(Library.from_builtin(i)),"template %d"%i)
	var d := Library.from_builtin(0)
	d.name="Editor test"
	d.holder=2
	d.level=3
	var path := "user://editor_test_v59.json"
	require(Library.save_all([d],path),"save valid action")
	var loaded := Library.load_all(path)
	require(loaded.size()==1 and loaded[0].name==d.name and loaded[0].holder==2,"load round trip")
	var invalid := d.duplicate(true)
	invalid.positions[0]=[99,0]
	require(not Library.valid(invalid),"reject out of bounds")
	invalid=d.duplicate(true)
	invalid.positions[0]=invalid.positions[1].duplicate()
	require(not Library.valid(invalid),"reject overlap")
	invalid=d.duplicate(true)
	invalid.holder=6
	require(not Library.valid(invalid),"reject opposing holder")
	invalid=d.duplicate(true)
	invalid.passes=0
	require(not Library.valid(invalid),"reject empty objective")
	require(not Library.save_all([invalid],path) and Library.load_all(path).size()==1,"invalid save preserves library")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var game = load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var before: Dictionary = game.sim.snapshot().duplicate(true)
	game.open_editor()
	require(game.editor_active and not game.ui.visible,"editor replaces game UI")
	await process_frame
	var pitch = game.editor.pitch
	pitch.begin_drag(pitch.screen_point(pitch.positions[0]))
	pitch.move_drag(pitch.screen_point([2,10]))
	pitch.dragging=false
	require(pitch.positions[0]==[2.0,10.0],"drag uses field coordinates")
	game.close_editor()
	require(not game.editor_active and game.sim.snapshot()==before,"close editor preserves simulation")
	var records: Dictionary = game.record.duplicate(true)
	game.play_custom(d)
	require(game.sim.owner==2 and game.level==3 and game.scenario_data()[0]=="Editor test","play custom holder and difficulty")
	game.sim.passes=1
	game.sim.last_receiver=1
	game.check_objective()
	require(game.completed and game.record==records,"custom success cannot overwrite built-in records")
	game.select_builtin(0)
	require(game.custom_action.is_empty() and game.sim.owner==0 and game.scenario_data()[0]==Library.Builtins.DATA[0][0],"return to built-in")
	game.free()
	quit(failures)
