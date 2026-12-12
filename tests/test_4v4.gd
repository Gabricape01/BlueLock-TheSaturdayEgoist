extends SceneTree
const Football = preload("res://engine/football.gd")
const TeamAI = preload("res://engine/team_ai.gd")
const Match = preload("res://gameplay/match_engine.gd")
const Defense = preload("res://engine/defense.gd")
const Library = preload("res://gameplay/scenario_library.gd")
var failures := 0

func require(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1

func _initialize() -> void:
	call_deferred("run_tests")

func test_shared_ai() -> void:
	var sample: Array[Dictionary]=[{"pos":Vector3(0,0,0)},{"pos":Vector3(2,0,0)},{"pos":Vector3(1,0,0)},{"pos":Vector3(-2,0,0)}]
	var assignment:=TeamAI.assign(sample,[0,1],[2,3])
	require(assignment=={0:3,1:2},"global assignment avoids greedy marking trap")
	require(TeamAI.assign(sample,[1,0],[3,2])==assignment,"assignment independent of roster ordering")
	var tied: Array[Dictionary]=[{"pos":Vector3.ZERO},{"pos":Vector3.ZERO},{"pos":Vector3.ZERO},{"pos":Vector3.ZERO}]
	require(TeamAI.assign(tied,[0,1],[2,3],{0:3,1:2})=={0:3,1:2},"hysteresis retains existing equal-cost marks")
	for four in [false,true]:
		var sim:=Football.new()
		var defense:=Defense.new()
		defense.setup(sim,0,1,four)
		var n:=4 if four else 3
		var marks:=sim.assign_marks(0,3)
		require(marks.size()==n-1,"flight unique marks "+str(n))
		var values:=marks.values()
		for value in values:
			require(values.count(value)==1 and value!=0,"flight no duplicate or primary mark "+str(n))
		var original: Vector3=sim.players[1].pos
		defense.age=0.4
		defense.move_support(sim,Football.STEP)
		require(defense.cover_assignments.size()==n-1,"defensive marks in both formats "+str(n))
		var roles:=defense.tactical_roles(sim,0)
		require(roles.size()==n and roles[0]=="challenge" and roles.values().count("challenge")==1,"single human primary defender "+str(n))
		require(sim.players[1].pos.distance_to(original)>0.0,"off-ball defender moves "+str(n))
		require(sim.players[1].vel.length()<=sim.speed_limit(1),"physical support speed limit "+str(n))
		require(not defense.cover_assignments.has(0) and not defense.cover_assignments.values().has(defense.rival),"human and carrier excluded from marks "+str(n))

func run_tests() -> void:
	test_shared_ai()
	var layout: Array=Library.from_builtin(0).positions
	var wide:=Football.expand_layout(layout)
	require(wide.size()==9 and layout.size()==7,"expand layout without mutating original")
	require(Football.expand_layout(layout)==wide,"layout deterministic")
	var sim:=Football.new()
	sim.reset(wide,7,1)
	require(sim.team_ids(0)==[0,1,2,7] and sim.team_ids(1)==[3,4,5,8],"four field players per side")
	require(sim.owner==7 and sim.players[7].team==0 and sim.players[8].team==1,"fourth player ownership and teams")
	var samples: Array[Dictionary]=[{"pos":sim.players[7].pos,"time":0.0}]
	require(sim.choose_chaser(0,3,samples)==7,"fourth ally can be primary challenger")
	samples=[{"pos":sim.players[8].pos,"time":0.0}]
	require(sim.choose_chaser(3,6,samples)==8,"fourth rival can be primary challenger")
	var marks:=sim.assign_marks(0,3)
	require(marks.size()==3 and marks.has(8) and marks.values().has(7),"three unique coverage assignments")
	require(sim.control_limit(7,0.0)>sim.control_limit(8,0.0),"team reception rules")
	var before:=sim.snapshot()
	require(sim.kick(Vector3(0,Football.RADIUS,-10),"pass"),"fourth ally can kick")
	for i in range(120):
		sim.tick(Football.STEP)
	require(sim.rewind() and sim.snapshot()==before,"4v4 rewind restores complete roster")
	var defense:=Defense.new()
	defense.setup(sim,2,1,true)
	require(sim.players.size()==9 and sim.owner==5,"defensive scenario uses same roster")
	require(defense.submit(sim,PackedVector3Array([Vector3(-0.55,0,15.8)])),"4v4 block gesture")
	for i in range(360):
		if not defense.active: break
		defense.tick(sim,Football.STEP)
	require(defense.blocked and defense.cover_assignments.size()==3,"block and collective coverage")
	sim.owner=8
	require(defense.prepare_followup_shot(sim) and defense.rival==8,"fourth rival can shoot after interception")
	var model:=Match.new()
	model.start(2,true,4)
	model.stage_score(1,0,1,2,"goal")
	model.confirm()
	var other:=Match.new()
	require(other.restore(model.serialize()) and other.team_size==4 and other.score()==Vector2i(1,0),"4v4 checkpoint")
	var custom:=Library.from_builtin(0)
	custom.positions=wide
	custom.holder=7
	custom.receiver=7
	require(Library.valid(custom),"custom 4v4 accepts fourth player")
	custom.positions=layout
	require(not Library.valid(custom),"3v3 rejects absent fourth player")
	root.size=Vector2i(1280,720)
	var game=load("res://gameplay/Training.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	await process_frame
	game.match_model.save_path="user://test_match_v597.json"
	game.new_match(true,4)
	require(game.match_mode and game.sim.players.size()==9 and game.actors[8].visible and game.heading.text.contains("4v4"),"4v4 scene and HUD")
	var frame: Dictionary=game.visual_frame()
	require(frame.actors.size()==9 and frame.faces.size()==9,"replay captures entire roster")
	game.apply_visual_frame(frame,true)
	game.sim.finish("goal","test")
	game.check_objective()
	game.next_scenario()
	require(game.defense_mode and game.sim.players.size()==9 and game.match_model.score()==Vector2i(1,0),"4v4 attack to defense")
	game.exit_match()
	require(game.sim.players.size()==7 and not game.actors[8].visible,"return to legacy training hides extras")
	game.resume_match()
	require(game.sim.players.size()==9 and game.match_model.team_size==4 and game.defense_mode,"resume 4v4 defensive turn")
	game.open_editor()
	game.editor.change_roster(1)
	require(game.editor.pitch.positions.size()==9 and game.editor.holder.item_count==4,"editor supports four allies")
	game.editor.holder.select(3)
	var data: Dictionary=game.editor.get_data()
	require(data.holder==7 and Library.valid(data),"editor maps fourth player ID")
	game.play_custom(data)
	require(game.sim.players.size()==9 and game.sim.owner==7 and not game.match_mode,"play 4v4 custom")
	game.select_builtin(0)
	require(game.sim.players.size()==7 and not game.actors[7].visible,"built-in regression")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_match_v597.json"))
	quit(failures)
