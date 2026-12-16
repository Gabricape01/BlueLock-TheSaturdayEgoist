extends RefCounted
## Rebuild only the inspection copy. Preserve the skin indices and vertex weights.
static func paint(mi: MeshInstance3D, bone: String) -> void:
	var src := mi.mesh
	var rig := mi.get_node(mi.skeleton) as Skeleton3D
	var skin := mi.skin
	if rig == null or skin == null: return
	var target := rig.find_bone(bone)
	var binds := {}
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == bone or (target >= 0 and skin.get_bind_bone(i) == target):
			binds[i] = true
	var painted := ArrayMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var colors := PackedColorArray()
		for v in a[Mesh.ARRAY_VERTEX].size():
			var w := 0.0
			for k in range(v*4, v*4+4):
				if binds.has(joints[k]): w += weights[k]
			colors.append(Color("142541").lerp(Color("20dcc7"), minf(1,2*w)).lerp(Color("ffb747"),maxf(0,2*w-1)))
		a[Mesh.ARRAY_COLOR] = colors
		painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mi.mesh = painted
	mi.material_override = mat
