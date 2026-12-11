extends SceneTree
const NAMES := ["Grise","Isagi","Bachira","Rin","Barou","Nagi","BLMan"]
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
		model.free()
	quit(failures)
