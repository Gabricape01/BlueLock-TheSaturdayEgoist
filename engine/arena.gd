extends Node3D
var walls := {"left":[],"right":[],"front":[],"back":[]}
func wall_node(node: Node3D, side: String) -> void:
	walls[side].append(node)
func adjust_walls(cam: Vector3) -> void:
	for side in walls:
		var hidden: bool = (side=="left" and cam.x<-15.8) or (side=="right" and cam.x>15.8) or (side=="front" and cam.z<-24.0) or (side=="back" and cam.z>24.0)
		for node in walls[side]: node.visible=not hidden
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
func _ready() -> void:
	var white := material(Color("e5efe9"))
	var blue := material(Color("244c70"))
	var dark := material(Color("162739"))
	var turf := [material(Color("276c53")),material(Color("2e7658"))]
	box_at(Vector3(0,-0.17,0),Vector3(35,0.26,52),dark)
	for i in range(10): box_at(Vector3(0,-0.025,-19.8+i*4.4),Vector3(28,0.05,4.4),turf[i%2])
	for x in [-14.0,14.0]: line(Vector3(x,0.018,-22),Vector3(x,0.018,22),0.065,white)
	for z in [-22.0,0.0,22.0]: line(Vector3(-14,0.018,z),Vector3(14,0.018,z),0.065,white)
	for i in range(64):
		var a := TAU*i/64.0
		var b := TAU*(i+1)/64.0
		line(Vector3(cos(a)*4,0.019,sin(a)*4),Vector3(cos(b)*4,0.019,sin(b)*4),0.055,white)
	for sign_z in [-1,1]:
		var z: float = 22.0*sign_z
		for x in [-9.0,9.0]: line(Vector3(x,0.018,z),Vector3(x,0.018,z-sign_z*7),0.065,white)
		line(Vector3(-9,0.018,z-sign_z*7),Vector3(9,0.018,z-sign_z*7),0.065,white)
		for x in [-4.6,4.6]: line(Vector3(x,0.018,z),Vector3(x,0.018,z-sign_z*2.7),0.065,white)
		line(Vector3(-4.6,0.018,z-sign_z*2.7),Vector3(4.6,0.018,z-sign_z*2.7),0.065,white)
		box_at(Vector3(0,0.016,z-sign_z*5.2),Vector3(.16,.02,.16),white)
		for x in [-3.66,3.66]:
			line(Vector3(x,0,z),Vector3(x,2.44,z),0.12,white)
			line(Vector3(x,2.44,z),Vector3(x,2.44,z+sign_z*1.6),0.07,white)
			line(Vector3(x,0,z+sign_z*1.6),Vector3(x,2.44,z+sign_z*1.6),0.07,white)
		line(Vector3(-3.66,2.44,z),Vector3(3.66,2.44,z),0.12,white)
		line(Vector3(-3.66,2.44,z+sign_z*1.6),Vector3(3.66,2.44,z+sign_z*1.6),0.07,white)
		var net := material(Color("96b8bf"))
		for j in range(17):
			var x := -3.66+j*7.32/16.0
			line(Vector3(x,0,z+sign_z*1.6),Vector3(x,2.44,z+sign_z*1.6),0.022,net)
			line(Vector3(x,2.44,z),Vector3(x,2.44,z+sign_z*1.6),0.022,net)
		for j in range(7):
			var y := j*2.44/6.0
			line(Vector3(-3.66,y,z+sign_z*1.6),Vector3(3.66,y,z+sign_z*1.6),0.022,net)
			for x in [-3.66,3.66]: line(Vector3(x,y,z),Vector3(x,y,z+sign_z*1.6),0.022,net)
	for x in [-17.2,17.2]:
		var side := "left" if x<0 else "right"
		wall_node(box_at(Vector3(x,3.2,0),Vector3(.35,6.4,52),dark),side)
		wall_node(box_at(Vector3(x,0.65,0),Vector3(.42,1.3,52),blue),side)
		for j in range(13): wall_node(box_at(Vector3(x,3.3,-24+j*4),Vector3(.52,6.6,.18),blue),side)
	for z in [-25.5,25.5]:
		var side := "front" if z<0 else "back"
		wall_node(box_at(Vector3(0,3.2,z),Vector3(34,6.4,.35),dark),side)
		wall_node(box_at(Vector3(0,0.65,z),Vector3(34,1.3,.42),blue),side)
		var signboard := Label3D.new()
		signboard.text="B L U E  L O C K   /   TRAINING FACILITY"
		signboard.font_size=96
		signboard.pixel_size=0.014
		signboard.modulate=Color("80cfff")
		signboard.position=Vector3(0,4.4,z*0.99)
		if z>0: signboard.rotation.y=PI
		add_child(signboard)
		wall_node(signboard,side)
	# No roof: orbiting camera remains unobstructed. Wall tops suggest the indoor arena.
	var glow := material(Color("a7dafa"))
	glow.emission_enabled=true
	glow.emission=Color("a7dafa")
	glow.emission_energy_multiplier=1.2
	for x in [-16.9,16.9]: box_at(Vector3(x,5.8,0),Vector3(.2,.13,48),glow)
