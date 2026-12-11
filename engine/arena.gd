extends Node3D
const TURF = preload("res://engine/turf.gdshader")
const PANEL_SHADER = preload("res://engine/arena_panel.gdshader")
const SCREEN_SHADER = preload("res://engine/arena_screen.gdshader")
const NET_SHADER = preload("res://engine/arena_net.gdshader")
var roof: Node3D
var net_materials: Dictionary = {}
var board_labels: Array[Label3D] = []
var board_material: ShaderMaterial
var net_age := 10.0
var active_net := 0.0
var displayed_status := ""

func clear_effects() -> void:
	net_age=10.0
	active_net=0.0
	for m in net_materials.values(): m.set_shader_parameter("age",10.0)
	update_display("decision",0)

func goal_impact(point: Vector3) -> void:
	active_net=-1.0 if point.z<0.0 else 1.0
	net_age=0.0
	if net_materials.has(active_net):
		net_materials[active_net].set_shader_parameter("impact",point)
		net_materials[active_net].set_shader_parameter("age",0.0)

func tick_visuals(dt: float) -> void:
	if active_net!=0.0 and net_age<2.0:
		net_age+=dt
		net_materials[active_net].set_shader_parameter("age",net_age)

func update_display(phase: String, passes: int) -> void:
	var state := "TRAINING  /  PASSAGGI %02d"%passes
	match phase:
		"goal": state="GOAL  /  EGO AWAKENED"
		"flight": state="AZIONE IN CORSO  /  %02d"%passes
		"lost": state="POSSESSO PERSO"
		"out": state="PALLONE FUORI"
	if state==displayed_status: return
	displayed_status=state
	for label in board_labels: label.text=state
	if board_material!=null: board_material.set_shader_parameter("pulse",1.0 if phase=="goal" else 0.0)

func shader_mat(shader: Shader, color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("base_color",color)
	return mat

var walls := {"left":[],"right":[],"front":[],"back":[]}
func wall_node(node: Node3D, side: String) -> void:
	walls[side].append(node)
func adjust_walls(cam: Vector3) -> void:
	for side in walls:
		var hidden: bool = (side=="left" and cam.x<-15.8) or (side=="right" and cam.x>15.8) or (side=="front" and cam.z<-24.0) or (side=="back" and cam.z>24.0)
		for node in walls[side]: node.visible=not hidden
	if roof!=null: roof.visible=cam.y<8.2 and absf(cam.x)<16.0 and absf(cam.z)<24.0
func material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=0.87
	return m
func box_at(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size=size
	instance.mesh=mesh
	instance.material_override=mat
	add_child(instance)
	instance.position=pos
	return instance
func line(a: Vector3, b: Vector3, thickness: float, mat: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.0001: return
	var node := box_at((a+b)*0.5,Vector3(thickness,thickness,length),mat)
	if absf((b-a).normalized().dot(Vector3.UP))>0.99:
		node.rotation.x=PI/2
	else: node.look_at(b,Vector3.UP)
# Batch architectural details and net strands into shared meshes.
func batch_boxes(items: Array[Transform3D], mat: Material, parent: Node3D) -> MultiMeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size=Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=items.size()
	for i in range(items.size()): mm.set_instance_transform(i,items[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh=mm
	instance.material_override=mat
	parent.add_child(instance)
	return instance

func cuboid(pos: Vector3,size: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size),pos)

func strand(a: Vector3,b: Vector3,width: float) -> Transform3D:
	var d := b-a
	var up := Vector3.RIGHT if absf(d.normalized().dot(Vector3.UP))>0.98 else Vector3.UP
	return Transform3D(Basis.looking_at(d,up).scaled_local(Vector3(width,width,d.length())),(a+b)*0.5)

func luminous(color: Color) -> StandardMaterial3D:
	var m := material(color)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled=true
	m.emission=color
	m.emission_energy_multiplier=0.35
	return m

func text_sign(parent: Node3D, words: String, pos: Vector3, yaw: float, size: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text=words
	label.font_size=96
	label.pixel_size=size/96.0
	label.outline_size=0
	label.modulate=color
	label.no_depth_test=false
	label.position=pos
	label.rotation.y=yaw
	parent.add_child(label)
	return label

func disk(pos: Vector3,radius: float,mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=0.012
	mesh.radial_segments=24
	var node := MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=mat
	add_child(node)
	node.position=pos

func goal(z: float, white: Material, steel: Material) -> void:
	var sign_z := signf(z)
	var rear := z+sign_z*1.65
	var frame: Array[Transform3D] = []
	for x in [-3.66,3.66]:
		frame.append(strand(Vector3(x,0,z),Vector3(x,2.44,z),0.12))
		frame.append(strand(Vector3(x,2.44,z),Vector3(x,2.44,z+sign_z*0.9),0.075))
	frame.append(strand(Vector3(-3.66,2.44,z),Vector3(3.66,2.44,z),0.12))
	batch_boxes(frame,white,self)
	var support: Array[Transform3D] = []
	for x in [-3.66,3.66]:
		support.append(strand(Vector3(x,0,rear),Vector3(x,2.44,z+sign_z*0.9),0.055))
		support.append(strand(Vector3(x,0,z),Vector3(x,0,rear),0.065))
	support.append(strand(Vector3(-3.66,0,rear),Vector3(3.66,0,rear),0.06))
	support.append(strand(Vector3(-3.66,2.44,z+sign_z*0.9),Vector3(3.66,2.44,z+sign_z*0.9),0.055))
	batch_boxes(support,steel,self)
	# Sloping rear mesh, tight square weave and side/roof panels; no collision change.
	var threads: Array[Transform3D] = []
	for j in range(32):
		var x := lerpf(-3.66,3.66,j/31.0)
		threads.append(strand(Vector3(x,0,rear),Vector3(x,2.44,z+sign_z*0.9),0.014))
		threads.append(strand(Vector3(x,2.44,z),Vector3(x,2.44,z+sign_z*0.9),0.014))
	for j in range(12):
		var y := 2.44*j/11.0
		var depth := lerpf(1.65,0.9,y/2.44)
		threads.append(strand(Vector3(-3.66,y,z+sign_z*depth),Vector3(3.66,y,z+sign_z*depth),0.014))
		for x in [-3.66,3.66]:
			threads.append(strand(Vector3(x,y,z),Vector3(x,y,z+sign_z*depth),0.014))
	for j in range(1,5):
		for x in [-3.66,3.66]:
			threads.append(strand(Vector3(x,0,z+sign_z*1.65*j/5.0),Vector3(x,2.44,z+sign_z*0.9*j/5.0),0.014))
		threads.append(strand(Vector3(-3.66,2.44,z+sign_z*0.9*j/5.0),Vector3(3.66,2.44,z+sign_z*0.9*j/5.0),0.014))
	var net := ShaderMaterial.new()
	net.shader=NET_SHADER
	net.set_shader_parameter("side",sign_z)
	net.set_shader_parameter("age",10.0)
	net.set_shader_parameter("impact",Vector3.ZERO)
	net_materials[sign_z]=net
	var n := batch_boxes(threads,net,self)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ready() -> void:
	var white := material(Color("e5f1eb"))
	var steel := material(Color("859ca9"))
	var concrete := material(Color("172532"))
	var panel := shader_mat(PANEL_SHADER,Color("344a60"))
	var panel_light := material(Color("324b60"))
	var rail := material(Color("101d2c"))
	var trim := material(Color("245e8f"))
	var cyan := luminous(Color("54c9ff"))
	var lamps := luminous(Color("d3f0ff"))
	board_material=shader_mat(SCREEN_SHADER,Color("102239"))
	board_material.set_shader_parameter("pulse",0.0)
	var screen := board_material
	# Playing dimensions stay identical to the simulation.
	box_at(Vector3(0,-0.19,0),Vector3(35,0.26,52),concrete)
	var grass := ShaderMaterial.new()
	grass.shader=TURF
	box_at(Vector3(0,-0.035,0),Vector3(28.8,0.07,44.8),grass)
	var paint: Array[Transform3D] = []
	for x in [-14.0,14.0]: paint.append(strand(Vector3(x,0.009,-22),Vector3(x,0.009,22),0.075))
	for z in [-22.0,0.0,22.0]: paint.append(strand(Vector3(-14,0.009,z),Vector3(14,0.009,z),0.075))
	for i in range(80):
		var a := TAU*i/80.0
		var b := TAU*(i+1)/80.0
		paint.append(strand(Vector3(cos(a)*4,0.010,sin(a)*4),Vector3(cos(b)*4,0.010,sin(b)*4),0.063))
	disk(Vector3(0,0.012,0),0.09,white)
	for sign_z in [-1,1]:
		var z: float = 22.0*sign_z
		for x in [-9.0,9.0]: paint.append(strand(Vector3(x,0.009,z),Vector3(x,0.009,z-sign_z*7),0.075))
		paint.append(strand(Vector3(-9,0.009,z-sign_z*7),Vector3(9,0.009,z-sign_z*7),0.075))
		for x in [-4.6,4.6]: paint.append(strand(Vector3(x,0.009,z),Vector3(x,0.009,z-sign_z*2.7),0.075))
		paint.append(strand(Vector3(-4.6,0.009,z-sign_z*2.7),Vector3(4.6,0.009,z-sign_z*2.7),0.075))
		disk(Vector3(0,0.012,z-sign_z*5.2),0.09,white)
		goal(z,white,steel)
	var marking := batch_boxes(paint,white,self)
	marking.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Technical perimeter with subtle blue edge markings.
	var perimeter: Array[Transform3D] = []
	for x in [-15.0,15.0]:
		perimeter.append(cuboid(Vector3(x,-0.048,0),Vector3(0.10,0.02,49)))
	for z in [-24.5,24.5]:
		perimeter.append(cuboid(Vector3(0,-0.048,z),Vector3(30,0.02,0.10)))
	batch_boxes(perimeter,trim,self)
	# Four individually hideable wall modules preserve all orbit camera controls.
	for side in ["left","right","front","back"]:
		var group := Node3D.new()
		group.name="Wall_"+side
		add_child(group)
		wall_node(group,side)
		var long_side: bool = side in ["left","right"]
		var sign_axis: float = -1.0 if side in ["left","front"] else 1.0
		group.position=Vector3(sign_axis*17.2,0,0) if long_side else Vector3(0,0,sign_axis*25.5)
		group.rotation.y=(-sign_axis*PI/2.0) if long_side else (PI if sign_axis>0 else 0.0)
		var span := 52.0 if long_side else 34.0
		var shell: Array[Transform3D] = [cuboid(Vector3(0,4.5,-0.22),Vector3(span,9.0,0.4))]
		var panels: Array[Transform3D] = []
		var beams: Array[Transform3D] = []
		var accents: Array[Transform3D] = []
		var lighting: Array[Transform3D] = []
		var braces: Array[Transform3D] = []
		var bays := 13 if long_side else 8
		var width := span/bays
		for i in range(bays):
			var x := -span/2.0+(i+0.5)*width
			panels.append(cuboid(Vector3(x,0.66,0.15),Vector3(width-0.09,1.25,0.34)))
			panels.append(cuboid(Vector3(x,3.25,0.015),Vector3(width-0.16,3.7,0.17)))
			panels.append(cuboid(Vector3(x,7.10,-0.01),Vector3(width-0.18,2.5,0.14)))
			beams.append(cuboid(Vector3(x-width/2.0+0.10,4.6,0.31),Vector3(0.19,8.85,0.46)))
			beams.append(cuboid(Vector3(x,1.36,0.35),Vector3(width-0.1,0.10,0.12)))
			accents.append(cuboid(Vector3(x,1.14,0.34),Vector3(width-0.27,0.08,0.03)))
			lighting.append(cuboid(Vector3(x,5.45,0.24),Vector3(width*0.68,0.14,0.12)))
			accents.append(cuboid(Vector3(x,5.18,0.26),Vector3(width*0.86,0.065,0.05)))
			if i%2==0:
				braces.append(strand(Vector3(x-width*0.45,6.0,0.24),Vector3(x+width*0.45,8.25,0.24),0.14))
				braces.append(strand(Vector3(x+width*0.45,6.0,0.24),Vector3(x-width*0.45,8.25,0.24),0.14))
		beams.append(cuboid(Vector3(0,5.65,0.16),Vector3(span,0.22,0.55)))
		beams.append(cuboid(Vector3(0,8.7,0.20),Vector3(span,0.40,0.60)))
		batch_boxes(shell,concrete,group)
		batch_boxes(panels,panel,group)
		beams.append_array(braces)
		batch_boxes(beams,rail,group)
		batch_boxes(accents,cyan,group)
		batch_boxes(lighting,lamps,group)
		var boards: Array[Transform3D] = []
		if long_side:
			for x in [-span*0.31,0.0,span*0.31]:
				boards.append(cuboid(Vector3(x,3.32,0.21),Vector3(8.8,2.20,0.22)))
				text_sign(group,"BLUE LOCK",Vector3(x,3.62,0.34),0,0.63,Color("d4ecff"))
				board_labels.append(text_sign(group,"TRAINING  /  PASSAGGI 00",Vector3(x,2.91,0.34),0,0.25,Color("7bc8ff")))
		else:
			boards.append(cuboid(Vector3(0,4.0,0.26),Vector3(13.5,2.8,0.29)))
			text_sign(group,"BLUE LOCK",Vector3(0,4.45,0.43),0,1.0,Color("deefff"))
			text_sign(group,"THE SATURDAY EGOIST",Vector3(0,3.69,0.43),0,0.31,Color("55c5ff"))
			board_labels.append(text_sign(group,"TRAINING  /  PASSAGGI 00",Vector3(0,3.03,0.43),0,0.28,Color("c4e6ff")))
			for x in [-12.1,12.1]:
				boards.append(cuboid(Vector3(x,1.6,0.33),Vector3(3.5,3.0,0.38)))
				text_sign(group,"ACCESS",Vector3(x,2.9,0.56),0,0.34,Color("7bc8ff"))
				text_sign(group,"01" if x<0 else "02",Vector3(x,1.64,0.56),0,0.72,Color("c2d4e4"))
		batch_boxes(boards,screen,group)
	# Overhead truss structure shown only for low, internal camera positions.
	roof=Node3D.new()
	roof.name="RetractableRoof"
	add_child(roof)
	var truss: Array[Transform3D] = []
	var fixtures: Array[Transform3D] = []
	for z in [-21.0,-14.0,-7.0,0.0,7.0,14.0,21.0]:
		truss.append(cuboid(Vector3(0,9.15,z),Vector3(34,0.36,0.48)))
		for x in [-11.0,-5.5,0.0,5.5,11.0]:
			fixtures.append(cuboid(Vector3(x,8.89,z),Vector3(3.2,0.12,0.65)))
	for x in [-16.6,-8.3,0.0,8.3,16.6]:
		truss.append(cuboid(Vector3(x,9.35,0),Vector3(0.38,0.36,51)))
	batch_boxes(truss,rail,roof)
	batch_boxes(fixtures,lamps,roof)
	var ceiling := batch_boxes([cuboid(Vector3(0,9.8,0),Vector3(35,0.25,52))],panel_light,roof)
	ceiling.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Trusses and panels are decorative; avoid casting giant artificial shadows.
	for child in roof.get_children(): child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.visible=false
