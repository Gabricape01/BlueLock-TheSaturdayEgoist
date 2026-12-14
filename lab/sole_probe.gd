extends RefCounted
## Cache the right boot in bind space. V2 boot vertices use Foot.R and Toe.R only.
var sole := PackedVector3Array()
var toe_weight := PackedFloat32Array()
var foot := -1
var toe := -1
var foot_bind: Transform3D
var toe_bind: Transform3D

func bind(body: Node, rig: Skeleton3D) -> void:
	foot = rig.find_bone("Foot.R")
	toe = rig.find_bone("Toe.R")
	var mi := body.find_child("Body",true,false) as MeshInstance3D
	if not mi or not mi.skin or foot<0 or toe<0: return
	var skin := mi.skin
	var f := -1
	var t := -1
	for i in skin.get_bind_count():
		if skin.get_bind_name(i)=="Foot.R" or skin.get_bind_bone(i)==foot: f=i
		if skin.get_bind_name(i)=="Toe.R" or skin.get_bind_bone(i)==toe: t=i
	if f<0 or t<0: return
	foot_bind = skin.get_bind_pose(f)
	toe_bind = skin.get_bind_pose(t)
	for s in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(s)
		if not mat or mat.resource_name not in ["BL_Boot","BL_Sole","BL_Stud"]: continue
		var arrays := mi.mesh.surface_get_arrays(s)
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in vertices.size():
			var wf := 0.0
			var wt := 0.0
			for k in range(v*4,v*4+4):
				if joints[k]==f: wf+=weights[k]
				if joints[k]==t: wt+=weights[k]
			if wf+wt>0.99:
				sole.append(vertices[v])
				toe_weight.append(wt/(wf+wt))

func gap(rig: Skeleton3D, ball: Vector3) -> float:
	if sole.is_empty(): return INF
	var a := rig.global_transform*rig.get_bone_global_pose(foot)*foot_bind
	var b := rig.global_transform*rig.get_bone_global_pose(toe)*toe_bind
	var best := INF
	for i in sole.size():
		var p := (a*sole[i]).lerp(b*sole[i],toe_weight[i])
		best = minf(best,p.distance_squared_to(ball))
	return sqrt(best)-0.11
