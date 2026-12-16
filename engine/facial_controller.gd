extends RefCounted
## Visual-only facial controller. No changes to the deterministic football engine.
const SHAPES := ["Blink","Focus","Joy","Effort","Surprise"]
var mesh: MeshInstance3D
var clock := 0.0
var state := "Neutral"
var seed_offset := 0.0
var indices: Array[int] = []

func bind(model: Node, offset: float = 0.0) -> void:
	mesh=find_mesh(model)
	seed_offset=offset
	indices.clear()
	for shape in SHAPES:
		indices.append(mesh.find_blend_shape_by_name(shape) if mesh!=null else -1)

static func find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.get_blend_shape_count()>0: return node
	for child in node.get_children():
		var found := find_mesh(child)
		if found!=null: return found
	return null

func reset() -> void:
	clock=0.0
	state="Neutral"
	if mesh!=null:
		for i in indices:
			if i>=0: mesh.set_blend_shape_value(i,0.0)

func step(dt: float, expression: String) -> void:
	if not is_instance_valid(mesh): return
	clock+=dt
	state=expression
	var cycle := fposmod(clock+seed_offset,3.8)
	var blink := maxf(0.0,1.0-absf(cycle-3.65)/0.12)
	var wanted: Array[float] = [blink,0.0,0.0,0.0,0.0]
	match expression:
		"Focus": wanted[1]=0.85
		"Joy": wanted[2]=0.95
		"Effort": wanted[3]=0.90
		"Surprise": wanted[4]=0.85
		"Blink": wanted[0]=1.0
	for k in range(indices.size()):
		var i := indices[k]
		if i<0: continue
		var amount := 1.0 if dt<=0.0 else 1.0-exp(-dt*(45.0 if k==0 else 12.0))
		mesh.set_blend_shape_value(i,lerpf(mesh.get_blend_shape_value(i),wanted[k],amount))
