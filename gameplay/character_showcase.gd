extends Node3D
## Separate inspection scene: no gameplay or campaign state is modified.
const MODELS := ["Grise","Isagi","Bachira","Rin","Barou","Nagi","BLMan"]
const CLIPS := ["Idle","Run","Sprint","Pass","Shot","Receive"]
const TOON = preload("res://engine/toon.gdshader")
const OUTLINE = preload("res://engine/character_outline.gdshader")
const Face = preload("res://engine/facial_controller.gd")
const EXPRESSIONS := ["Neutral","Focus","Joy","Effort","Surprise","Blink"]
var face := Face.new()
var expression_index := 0
var model: Node3D
var animation: AnimationPlayer
var camera: Camera3D
var title: Label
var index := 0
var clip_index := 0
var yaw := 0.35
var distance := 3.2
var portrait := false
var frozen := false

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("142332")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color("d4e5ff")
	world.environment.ambient_light_energy=0.55
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-35,0)
	sun.light_energy=1.35
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-20,140,0)
	fill.light_color=Color("9fcaff")
	fill.light_energy=0.5
	add_child(fill)
	var stage := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius=1.35
	disc.bottom_radius=1.35
	disc.height=0.10
	stage.mesh=disc
	stage.position.y=-0.05
	var stage_mat := StandardMaterial3D.new()
	stage_mat.albedo_color=Color("31475f")
	stage.material_override=stage_mat
	add_child(stage)
	camera=Camera3D.new()
	camera.fov=38.0
	add_child(camera)
	camera.current=true
	var layer := CanvasLayer.new()
	add_child(layer)
	title=Label.new()
	title.position=Vector2(24,22)
	title.add_theme_font_size_override("font_size",25)
	layer.add_child(title)
	var hint := Label.new()
	hint.text="← / → personaggio     ↑ / ↓ animazione     Q / E ruota     Z / X zoom     F volto/corpo     P pausa     V espressione"
	hint.position=Vector2(24,60)
	layer.add_child(hint)
	select_model()

func select_model() -> void:
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	var scene := load("res://assets/"+MODELS[index]+".glb") as PackedScene
	model=scene.instantiate() as Node3D
	add_child(model)
	paint(model)
	face.bind(model)
	face.reset()
	animation=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	select_clip()

func select_clip() -> void:
	if animation!=null and animation.has_animation(CLIPS[clip_index]):
		var item := animation.get_animation(CLIPS[clip_index])
		item.loop_mode=Animation.LOOP_LINEAR
		animation.play(CLIPS[clip_index])
		if frozen: animation.pause()
	title.text="EGO ENGINE / CHARACTER LAB   ·   "+MODELS[index]+"   /   "+CLIPS[clip_index]+"   /   "+EXPRESSIONS[expression_index]

func paint(node: Node) -> void:
	if node is MeshInstance3D and node.mesh!=null:
		for i in range(node.mesh.get_surface_count()):
			var original = node.mesh.surface_get_material(i)
			if original is StandardMaterial3D:
				var material := ShaderMaterial.new()
				material.shader=TOON
				material.set_shader_parameter("base_color",original.albedo_color)
				if original.resource_name.to_lower() in ["hair","hairlight","blue","bluelight","black"]:
					var outline := ShaderMaterial.new()
					outline.shader=OUTLINE
					material.next_pass=outline
				node.set_surface_override_material(i,material)
	for child in node.get_children(): paint(child)

func _process(dt: float) -> void:
	if not frozen: face.step(dt,EXPRESSIONS[expression_index])
	if Input.is_physical_key_pressed(KEY_Q): yaw+=dt
	if Input.is_physical_key_pressed(KEY_E): yaw-=dt
	if Input.is_physical_key_pressed(KEY_Z): distance=maxf(1.0,distance-dt)
	if Input.is_physical_key_pressed(KEY_X): distance=minf(5.5,distance+dt)
	var height := (1.59*model.scale.y if is_instance_valid(model) else 1.59) if portrait else 1.02
	var radius := distance*0.25 if portrait else distance
	camera.position=Vector3(sin(yaw)*radius,height+0.12,cos(yaw)*radius)
	camera.look_at(Vector3(0,height,0))

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT: index=posmod(index-1,MODELS.size()); select_model()
			KEY_RIGHT: index=posmod(index+1,MODELS.size()); select_model()
			KEY_UP: clip_index=posmod(clip_index+1,CLIPS.size()); select_clip()
			KEY_DOWN: clip_index=posmod(clip_index-1,CLIPS.size()); select_clip()
			KEY_V:
				expression_index=posmod(expression_index+1,EXPRESSIONS.size())
				face.step(0.0,EXPRESSIONS[expression_index])
				title.text="EGO ENGINE / CHARACTER LAB   ·   "+MODELS[index]+"   /   "+CLIPS[clip_index]+"   /   "+EXPRESSIONS[expression_index]
			KEY_F: portrait=not portrait; distance=3.2
			KEY_P:
				frozen=not frozen
				if animation!=null:
					if frozen: animation.pause()
					else: animation.play()
