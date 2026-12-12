extends Node3D
# Lightweight additive rings and orbiting sparks, no physics or random state.
const COLORS := [Color("46e7ff"),Color("65bcff"),Color("ffe04a"),Color("5af4be"),Color("ff425e"),Color("c4e6ff")]
var rings: Array[MeshInstance3D] = []
var sparks: Array[MeshInstance3D] = []
var clock := 0.0
var actor := -1
func _ready() -> void:
	for i in range(3):
		var node := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius=0.56+i*0.17
		mesh.outer_radius=0.60+i*0.17
		mesh.rings=32
		mesh.ring_segments=8
		node.mesh=mesh
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		rings.append(node)
	for i in range(10):
		var node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size=Vector3(0.06,0.22,0.06)
		node.mesh=mesh
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		sparks.append(node)
	visible=false

func show_actor(index: int, point: Vector3, time: float) -> void:
	visible=index>=0 and index<COLORS.size()
	if not visible: return
	position=point
	clock=time
	if actor!=index:
		actor=index
		var m := StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color=COLORS[index]
		for node in rings: node.material_override=m
		for node in sparks: node.material_override=m
	for i in range(rings.size()):
		var pulse := fposmod(time*0.75+i/3.0,1.0)
		rings[i].position.y=0.025+pulse*0.21
		rings[i].scale=Vector3.ONE*(0.8+pulse*0.35)
	for i in range(sparks.size()):
		var a := TAU*i/10.0+time*2.7
		var h := fposmod(time*0.85+i/10.0,1.0)
		sparks[i].position=Vector3(cos(a)*(0.65+0.2*h),0.15+1.85*h,sin(a)*(0.65+0.2*h))
		sparks[i].rotation.y=a
