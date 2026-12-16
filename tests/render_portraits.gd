extends SceneTree
# Render the real imported character geometry via the Character Lab, with a
# hardware-independent OpenGL software renderer in CI (not headless dummy).
const Lab = preload("res://gameplay/character_showcase.gd")
const EXPRESSIONS := ["Neutral","Focus","Joy","Effort","Surprise","Blink"]
var lab: Node3D

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var folder := "res://ci-portraits"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	lab=Lab.new()
	root.add_child(lab)
	root.size=Vector2i(960,720)
	lab.portrait=true
	lab.frozen=true
	lab.distance=3.0
	for i in range(Lab.MODELS.size()):
		lab.index=i
		lab.select_model()
		for j in [0,2,5]:
			lab.expression_index=j
			lab.face.reset()
			lab.face.step(0.0,EXPRESSIONS[j])
			lab.select_clip()
			lab.yaw=0.05
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			if im==null or im.is_empty():
				push_error("Missing visual render")
				quit(1)
				return
			var result := im.save_png(folder+"/"+Lab.MODELS[i]+"_"+EXPRESSIONS[j]+".png")
			if result!=OK:
				push_error("Cannot save portrait")
				quit(1)
				return
			print("RENDER ",Lab.MODELS[i]," ",EXPRESSIONS[j])
	quit(0)
