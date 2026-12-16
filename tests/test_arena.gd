extends SceneTree
const Arena = preload("res://engine/arena.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("check_arena")

func check_arena() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	require(arena.roof!=null and not arena.roof.visible,"roof defaults to unobstructed view")
	arena.adjust_walls(Vector3(0,5,0))
	require(arena.roof.visible,"interior camera reveals roof")
	arena.adjust_walls(Vector3(0,15,0))
	require(not arena.roof.visible,"Hero overhead camera sees field")
	for side in ["left","right","front","back"]:
		var camera_pos: Vector3 = {"left":Vector3(-20,5,0),"right":Vector3(20,5,0),"front":Vector3(0,5,-30),"back":Vector3(0,5,30)}[side]
		arena.adjust_walls(camera_pos)
		require(not arena.walls[side][0].visible and not arena.roof.visible,side+" wall never blocks outside view")
		var other_count := 0
		for other in arena.walls:
			if other!=side and arena.walls[other][0].visible: other_count+=1
		require(other_count==3,side+" other walls visible")
	arena.adjust_walls(Vector3(0,2,0))
	var all_visible := true
	for side in arena.walls: all_visible=all_visible and arena.walls[side][0].visible
	require(all_visible,"all walls restore on internal camera")
	var nodes := arena.find_children("*","MeshInstance3D",true,false)
	require(nodes.size()<25,"mesh instances budget; repeated architecture batched")
	var batches := arena.find_children("*","MultiMeshInstance3D",true,false)
	require(batches.size()>=24 and batches.size()<45,"batched architecture and nets")
	require(arena.net_materials.size()==2 and arena.board_labels.size()==8,"two independent nets and eight dynamic labels")
	arena.update_display("flight",2)
	require(arena.displayed_status.contains("02"),"display tracks actual passes")
	arena.update_display("goal",2)
	require(arena.displayed_status.begins_with("GOAL") and float(arena.board_material.get_shader_parameter("pulse"))==1.0,"goal display reacts")
	arena.goal_impact(Vector3(1,1,-22))
	require(arena.active_net==-1.0 and arena.net_age==0.0,"correct net selected")
	arena.tick_visuals(0.1)
	require(is_equal_approx(float(arena.net_materials[-1.0].get_shader_parameter("age")),0.1) and float(arena.net_materials[1.0].get_shader_parameter("age"))==10.0,"only impacted net animates")
	arena.clear_effects()
	require(arena.active_net==0.0 and float(arena.net_materials[-1.0].get_shader_parameter("age"))==10.0 and float(arena.board_material.get_shader_parameter("pulse"))==0.0,"rewind resets visual effects")
	arena.free()
	quit(failures)
