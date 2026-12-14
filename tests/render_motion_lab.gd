extends SceneTree
## Controlled demonstrations rendered by Godot, outside the match.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ci-lab"))
	var lab = load("res://lab/Lab.tscn").instantiate()
	root.add_child(lab)
	lab.release_pose(0.29)
	await capture("01_Grise_standard")
	lab.frame_view(PI/2,0.97,3.55)
	lab.bones.button_pressed = true
	lab.release_pose(0.1)
	await capture("02_Grise_first_touch")
	lab.compare.button_pressed = true
	lab.frame_view(0.12,0.97,3.6)
	lab.rebuild(false)
	await capture("03_Grise_comparison")
	lab.heat.button_pressed = true
	lab.bones.button_pressed = false
	lab.rebuild(false)
	await capture("04_Grise_weights")
	quit()

func capture(title: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png("res://ci-lab/"+title+".png") != OK:
		push_error("Missing lab frame "+title)
		quit(1)
