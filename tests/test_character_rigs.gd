extends SceneTree
const NAMES := ["Grise","Isagi","Bachira","Rin","Barou","Nagi","BLMan"]
const Face = preload("res://engine/facial_controller.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("check_models")

func check_models() -> void:
	for character in NAMES:
		var scene := load("res://assets/"+character+".glb") as PackedScene
		if scene==null:
			require(false,character+" scene import")
			continue
		var model := scene.instantiate()
		root.add_child(model)
		var rig := model.find_child("Skeleton3D",true,false) as Skeleton3D
		var player := model.find_child("AnimationPlayer",true,false) as AnimationPlayer
		require(rig!=null and rig.get_bone_count()>=15,character+" skeleton")
		require(rig!=null and rig.find_bone("Spine")>=0 and rig.find_bone("Head")>=0,character+" named bones")
		require(player!=null and player.get_animation_list().size()>=6,character+" animation library")
		if player!=null:
			for clip in ["Idle","Run","Sprint","Pass","Shot","Receive"]:
				require(player.has_animation(clip),character+" clip "+clip)
				if player.has_animation(clip):
					player.play(clip)
					player.advance(0.23)
					require(rig!=null and rig.get_bone_global_pose(0).origin.is_finite(),character+" pose "+clip)
		var face := Face.new()
		face.bind(model)
		require(face.mesh!=null and face.mesh.get_blend_shape_count()==5,character+" five facial morphs")
		for k in range(Face.SHAPES.size()):
			face.reset()
			face.step(0.0,Face.SHAPES[k])
			var idx: int = face.indices[k]
			require(idx>=0 and face.mesh.get_blend_shape_value(idx)>0.8,character+" expression "+Face.SHAPES[k])
		face.reset()
		face.step(3.65,"Neutral")
		require(face.indices[0]>=0 and face.mesh.get_blend_shape_value(face.indices[0])>0.9,character+" automatic blink")
		model.free()
	quit(failures)
