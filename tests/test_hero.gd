extends SceneTree
# Headless checks for Hero mode: drawn-path kicks, levels, objectives, stars.
const Football = preload("res://engine/football.gd")
var errors := 0

func check(ok: bool, desc: String) -> void:
	print(("PASS " if ok else "FAIL ") + desc)
	if not ok: errors += 1

func _initialize() -> void:
	call_deferred("run")

func arc(a: Vector3, b: Vector3, bulge: float, n: int = 24) -> PackedVector3Array:
	var out := PackedVector3Array()
	var d := Vector3(b.x-a.x,0,b.z-a.z)
	var side := Vector3(-d.z,0,d.x).normalized()
	for i in range(n+1):
		var t := float(i)/n
		var q := a.lerp(b,t)+side*bulge*sin(PI*t)
		q.y = Football.RADIUS if i < n else b.y
		out.append(q)
	return out

func fly(sim) -> void:
	for i in range(900):
		if sim.phase not in ["windup","flight"]: break
		sim.tick(Football.STEP)

func path_error(sim, drawn: PackedVector3Array) -> float:
	var worst := 0.0
	var plan: Dictionary = sim.path_plan(drawn,1.0,0.0)
	var flight: PackedVector3Array = sim.path_preview(plan)
	for q in Football.single_arc(drawn):
		var best := INF
		for f in flight: best = minf(best,Vector2(q.x-f.x,q.z-f.z).length())
		worst = maxf(worst,best)
	return worst

func run() -> void:
	var sim = Football.new()
	# Empty pitch except keeper: free flight tests.
	var empty := [[0,0],[-13,15],[13,15],[-13,21],[13,21],[0,21],[0,-21]]
	for bulge in [-3.0,0.0,3.0]:
		sim.reset(empty,0,1)
		var drawn := arc(sim.ball,Vector3(-6,Football.RADIUS,-14),bulge)
		var err := path_error(sim,drawn)
		check(err < 1.0,"ball follows the drawn bend (bulge %.0f m): worst gap %.2f m" % [bulge,err])
	sim.reset(empty,0,1)
	var curl := arc(sim.ball,Vector3(2.4,1.6,-Football.HALF_LENGTH),3.0)
	var plan: Dictionary = sim.path_plan(curl,1.2,0.0)
	check(plan.goal and not plan.crossing.is_empty(),"curled shot reaches the goal plane")
	if not plan.crossing.is_empty():
		var c: Vector3 = plan.crossing.pos
		check(absf(c.x-2.4)<0.9 and absf(c.y-1.6)<0.25,"curled shot lands near the drawn corner (%.2f, %.2f)" % [c.x,c.y])
	# Determinism: same input twice -> same flight.
	var ends := []
	for k in 2:
		sim.reset(empty,0,1)
		check(sim.path_kick(arc(sim.ball,Vector3(-5,Football.RADIUS,0),-3.0),1.0,0.0),"path kick accepted")
		var positions := []
		for i in 60:
			sim.tick(Football.STEP)
			positions.append(sim.ball)
		ends.append(positions)
	check(ends[0]==ends[1],"path kick is deterministic")
	# Power from stroke length: a longer line is a stronger pass.
	sim.reset(empty,0,1)
	var short: Dictionary = sim.path_plan(arc(sim.ball,Vector3(0,Football.RADIUS,-4),0.0),1.0,0.0)
	var long: Dictionary = sim.path_plan(arc(sim.ball,Vector3(0,Football.RADIUS,-16),0.0),1.0,0.0)
	check(long.velocity.length() > short.velocity.length()*1.3,"longer stroke = stronger pass")
	# Physics stays plausible: loops and zigzags collapse to one bend.
	var zig := PackedVector3Array([sim.ball])
	for i in range(1,21):
		zig.append(Vector3(sim.ball.x+(3.0 if i%4<2 else -3.0)+2.0*sin(i),Football.RADIUS,sim.ball.z-i*0.7))
	var zplan: Dictionary = sim.path_plan(zig,1.0,0.0)
	var pos := 0
	var neg := 0
	for c in zplan.schedule:
		if c > 0.5: pos += 1
		if c < -0.5: neg += 1
	check(not zplan.is_empty() and (pos == 0 or neg == 0),"zigzag line becomes a single bend (%d/%d)" % [pos,neg])
	var max_spin := 0.0
	for c in zplan.schedule: max_spin = maxf(max_spin,absf(c))
	check(max_spin <= Football.PATH_MAX_SPIN,"spin capped at %.0f" % Football.PATH_MAX_SPIN)
	# Shots only in range and with the goal in front.
	sim.reset([[0,10],[-13,15],[13,15],[-13,21],[13,21],[0,21],[0,-21]],0,1)
	check(not sim.path_kick(arc(sim.ball,Vector3(1,1,-Football.HALF_LENGTH),0.0),1.15,0.0),"no shot from 32 m")
	sim.reset([[13,-21],[-13,15],[13,15],[-13,21],[0,21],[5,21],[0,-21]],0,1)
	check(not sim.shot_allowed(Vector3(2,1,-Football.HALF_LENGTH)),"no shot from the byline")
	sim.reset(empty,0,1)
	check(sim.shot_allowed(Vector3(2,1,-Football.HALF_LENGTH)),"shot allowed 22 m out, facing goal")
	# Loft lifts the ball over a defender standing on the line.
	var blocked := [[0,10],[-13,15],[13,15],[0,3],[13,21],[-13,21],[0,-21]]
	sim.reset(blocked,0,1)
	var low_line := arc(sim.ball,Vector3(0,Football.RADIUS,-6),0.0)
	check(sim.auto_loft(low_line) > 0.5,"line over a defender lifts the ball automatically")
	sim.reset(empty,0,1)
	check(sim.auto_loft(arc(sim.ball,Vector3(-4,Football.RADIUS,-6),0.0)) == 0.0,"short free line stays on the ground")
	sim.reset(blocked,0,1)
	sim.path_kick(low_line,1.0,0.0)
	fly(sim)
	check(sim.phase=="lost" or sim.owner==3,"ground pass through a defender is intercepted")
	sim.reset(blocked,0,1)
	sim.path_kick(low_line,1.0,1.0)
	var lob_ok := false
	for i in 400:
		sim.tick(Football.STEP)
		if sim.ball.z < 3.0 and sim.phase=="flight": lob_ok = true
		if sim.phase not in ["windup","flight"]: break
	check(lob_ok and sim.path_height > 1.8,"lofted pass clears the defender (apex %.1f m)" % sim.path_height)
	# Rewind restores the decision state and clears the schedule.
	check(sim.rewind() and sim.phase=="decision" and sim.spin_schedule.is_empty(),"rewind clears the path schedule")
	await extra_checks()
	if errors == 0: print("PASS hero: drawn path, levels, stars and menu")
	print("hero tests: %d errors" % errors)
	quit(1 if errors > 0 else 0)

const HeroMode = preload("res://gameplay/hero_mode.gd")
const TEST_SAVE := "user://hero_progress_test.json"

const TARGETS := [Vector3(2.9,0.5,-22),Vector3(-2.9,0.5,-22),Vector3(2.8,1.8,-22),Vector3(-2.8,1.8,-22)]

func settle(sim) -> void:
	for k in 700:
		if sim.phase not in ["windup","flight"]: return
		sim.tick(Football.STEP)

func try_shots(sim) -> bool:
	var snap: Dictionary = sim.snapshot()
	for target in TARGETS:
		for bulge in [0.0,-2.0,2.0]:
			for power in [1.15]:
				if sim.path_kick(arc(sim.ball,target,bulge,20),1.15,0.0,sim.first_touch_available):
					settle(sim)
					if sim.phase == "goal": return true
					sim.rewind()
	return false

func winnable(positions: Array, holder: int, level: int, mo: Dictionary = {}) -> bool:
	var sim = Football.new()
	sim.reset(positions,holder,level)
	sim.hero_ai = true
	sim.set_piece = str(mo.get("set_piece",""))
	sim.wall = mo.get("wall",[]).duplicate()
	sim.place_keeper()
	sim.face_goal(holder)
	if try_shots(sim): return true
	for mate in sim.team_ids(0):
		if mate == holder: continue
		for bulge in [0.0,-2.5,2.5]:
			var at: Vector3 = sim.players[mate].pos
			var line := arc(sim.ball,Vector3(at.x,Football.RADIUS,at.z),bulge,20)
			if sim.path_kick(line,1.0,sim.auto_loft(line)):
				settle(sim)
				if sim.phase == "decision" and Football.allied(sim.owner) and sim.owner != holder:
					sim.face_goal(sim.owner)
					if try_shots(sim): return true
				sim.rewind()
	return false

func extra_checks() -> void:
	var h := HeroMode.new(TEST_SAVE)
	for l in h.levels():
		for m in l.moments.size():
			var mo: Dictionary = l.moments[m]
			check(winnable(mo.positions,int(mo.holder),int(l.get("difficulty",1)),mo),"%s moment %d winnable by a drawn line" % [l.id,m+1])
	var best := 0.0
	for power in [0.8,1.0,1.2,1.35]:
		for bulge in [0.0,-2.0,2.0]:
			var sim = Football.new()
			var mo: Dictionary = h.levels()[5].moments[0]
			sim.reset(mo.positions,int(mo.holder),1)
			sim.face_goal(int(mo.holder))
			var at: Vector3 = sim.players[1].pos
			var line := arc(sim.ball,Vector3(at.x,Football.RADIUS,at.z),bulge,20)
			if sim.auto_loft(line) > 0.5 and sim.path_kick(line,power,1.0):
				settle(sim)
				if sim.phase == "decision" and sim.owner == 1: best = maxf(best,sim.first_touch_point.y)
	check(best > 1.0,"h06 cross reaches Isagi at heading height (%.2f m)" % best)
	ai_checks()
	press_checks()
	logic_checks()
	await scene_checks()
	await menu_checks()

func ai_checks() -> void:
	var lay := [[-4,-8],[6,-6],[-10,0],[2,-12],[-6,-14],[9,-12],[0,-21]]
	var sim = Football.new()
	sim.reset(lay,0,1)
	sim.hero_ai = true
	sim.place_keeper()
	var k: Vector3 = sim.players[6].pos
	check(k.z > -21.0 and k.x < -0.3,"keeper comes off the line towards the ball side (%.1f, %.1f)" % [k.x,k.z])
	# After a pass, the others attack box slots instead of standing still.
	sim.face_goal(0)
	var at: Vector3 = sim.players[1].pos
	sim.path_kick(arc(sim.ball,Vector3(at.x,Football.RADIUS,at.z),0.0,20),1.0,0.0)
	var start: Vector3 = sim.players[2].pos
	for i in 100: sim.tick(Football.STEP)
	check(sim.players[2].pos.z < start.z-1.5,"Bachira runs into the box during the pass (%s -> %s, %s, chaser %d)" % [start,sim.players[2].pos,sim.phase,sim.active_ally])
	# Diving keeper: central shots saved, corners beat him.
	var outcome := []
	for target in [Vector3(0.2,0.8,-22),Vector3(3.1,0.5,-22)]:
		sim.reset([[0,-8],[-13,10],[13,10],[-13,15],[13,15],[12,18],[0,-21]],0,1)
		sim.hero_ai = true
		sim.place_keeper()
		sim.face_goal(0)
		sim.path_kick(arc(sim.ball,target,0.0,20),1.15,0.0)
		settle(sim)
		outcome.append(sim.phase)
	check(outcome[0] != "goal" and outcome[1] == "goal","keeper saves central shot, corner beats him (%s)" % str(outcome))

func press_checks() -> void:
	# Defenders press the receiver and slide in if he waits.
	var sim = Football.new()
	sim.reset([[0,-6],[-10,4],[10,4],[0,-10],[-12,8],[12,8],[0,-21]],0,1)
	sim.hero_ai = true
	sim.place_keeper()
	sim.start_pressure()
	var gap0: float = sim.players[3].pos.distance_to(sim.players[0].pos)
	for i in 30: sim.press_tick(Football.STEP)
	check(sim.players[3].pos.distance_to(sim.players[0].pos) > gap0-0.3,"pressing waits for the reaction delay")
	for i in 400:
		sim.press_tick(Football.STEP)
		if sim.phase != "decision": break
	check(sim.phase == "lost" and sim.last_contact == "tackle" and sim.tackler == 3,"close defender slides in on a waiting carrier (%s, %s)" % [sim.phase,sim.reason])
	# Far defenders do not press; a quick kick ends the pressure.
	sim.reset([[0,-2],[-10,4],[10,4],[0,12],[-12,8],[12,8],[0,-21]],0,1)
	sim.hero_ai = true
	sim.start_pressure()
	for i in 120: sim.press_tick(Football.STEP)
	check(sim.phase == "decision","no tackle when nobody is within pressing range")
	# Keeper low exit on a carrier inside the box.
	sim.reset([[2,-16],[-10,-4],[10,-4],[-12,8],[12,8],[12,12],[0,-21]],0,1)
	sim.hero_ai = true
	sim.place_keeper()
	sim.start_pressure()
	var k0: Vector3 = sim.players[6].pos
	for i in 400:
		sim.press_tick(Football.STEP)
		if sim.phase != "decision": break
	check(sim.players[6].pos.z > k0.z+1.0,"keeper rushes out low at a carrier in the box")
	check(sim.phase == "lost" and sim.tackler == 6,"keeper smothers a hesitant carrier (%s)" % sim.reason)
	# Allies: one-two for the passer, overlap on the wing, cut inside.
	sim.reset([[0,-4],[-3,-9],[10,-6],[3,-12],[-6,-15],[8,-14],[0,-21]],0,1)
	sim.hero_ai = true
	sim.place_keeper()
	sim.face_goal(0)
	var wing0: Vector3 = sim.players[2].pos
	var at: Vector3 = sim.players[1].pos
	sim.path_kick(arc(sim.ball,Vector3(at.x,Football.RADIUS,at.z),0.0,20),1.0,0.0)
	settle(sim)
	sim.start_pressure()
	for i in 90: sim.press_tick(Football.STEP)
	check(sim.players[0].pos.z < -5.0,"passer goes for the return ball (one-two) (%.1f)" % sim.players[0].pos.z)
	check(sim.players[2].pos.z < wing0.z-0.8,"wide mate overlaps forward (%.1f -> %.1f)" % [wing0.z,sim.players[2].pos.z])
	# Free kick: the wall jumps; corner: first ball is lofted.
	sim.reset([[3,-2],[-9,-12],[10,-11],[0.9,-11],[1.7,-11.1],[2.5,-11.2],[0,-21]],0,1)
	sim.hero_ai = true
	sim.wall = [3,4,5]
	sim.set_piece = "free_kick"
	sim.place_keeper()
	sim.face_goal(0)
	sim.path_kick(arc(sim.ball,Vector3(1.6,1.0,-22),0.0,20),1.15,0.0)
	settle(sim)
	check(sim.phase != "goal" and sim.last_contact != "","straight low free kick into the wall is blocked (%s %s)" % [sim.phase,sim.last_contact])
	sim.reset([[13.4,-21.4],[-1,-15],[4,-16],[0,-17.5],[4,-18.5],[-3,-17],[0,-21]],0,1)
	sim.set_piece = "corner"
	var cross := arc(sim.ball,Vector3(-1,Football.RADIUS,-15),0.0,20)
	check(sim.auto_loft(cross) == 1.0,"corner: first ball always lofted")

func logic_checks() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	var h := HeroMode.new(TEST_SAVE)
	check(h.levels().size() == 14,"fourteen Ego Striker levels")
	for i in h.levels().size():
		var l: Dictionary = h.levels()[i]
		check(l.objectives.size() == 2 and l.moments.size() >= 1,"level %d has 2 objectives and moments" % (i+1))
		for m in l.moments:
			var ok: bool = m.positions.size() == 7 and Football.allied(int(m.holder))
			for a in m.positions.size():
				for b in a:
					if Vector2(m.positions[a][0],m.positions[a][1]).distance_to(Vector2(m.positions[b][0],m.positions[b][1])) < 0.7: ok = false
			check(ok,"level %d moment layout valid" % (i+1))
	check(h.unlocked(0) and not h.unlocked(1),"only the first level starts unlocked")
	check(not h.start(1) and h.start(0),"locked levels cannot start")
	h.record_kick({"kicker":0,"first_time":false,"contact":0.0,"origin":Vector3(1,0.11,-9),"curl":20.0,"lob":false,"moment":0})
	check(h.record_goal(0),"single-moment level completes on goal")
	check(h.evaluate() == [true,true,true],"curl + no rewind give three stars")
	check(h.finish() == 3 and h.unlocked(1),"stars saved and next level unlocked")
	var reload := HeroMode.new(TEST_SAVE)
	check(reload.stars("h01") == 3,"progress persists offline")
	h.start(1)
	h.record_kick({"kicker":0,"first_time":false,"contact":0.0,"origin":Vector3(-3,0.11,-2),"curl":0.0,"lob":false,"moment":0})
	h.record_kick({"kicker":1,"first_time":true,"contact":0.5,"origin":Vector3(6,0.5,-11),"curl":0.0,"lob":false,"moment":0})
	h.record_goal(1)
	check(h.evaluate() == [true,true,true],"assist + first-time goal recognised")
	h.retry()
	check(h.use_rewind() and h.use_rewind() and not h.use_rewind(),"two rewinds per level")
	for l in h.levels(): h.progress[str(l.id)] = 1
	h.start(6)
	h.record_kick({"kicker":0,"first_time":false,"contact":0.0,"origin":Vector3(2,0.11,-7),"curl":0.0,"lob":false,"moment":0})
	check(not h.record_goal(0) and h.moment == 1,"multi-moment level advances to the next moment")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

func scene_checks() -> void:
	root.size = Vector2i(1280,720)
	var game = load("res://gameplay/Training.tscn").instantiate()
	game.standalone = true
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.enable_hero(TEST_SAVE)
	game.hero_load_level(0)
	await process_frame
	check(game.hero_hud.card.visible and game.hero_state == "card","pre-level card shown")
	check(not game.live_top.visible and not game.live_bottom.visible,"training HUD hidden in Ego Striker")
	game.start_drag(game.camera.unproject_position(game.ball_model.position))
	check(game.drag_kind == "","no drawing while the card is open")
	game.hero_play()
	check(game.hero_state == "play" and not game.hero_hud.blocking(),"play closes the card")
	# Draw a curled line from the ball to the right corner of the goal.
	var start: Vector2 = game.camera.unproject_position(game.ball_model.position)
	var corner: Vector2 = game.camera.unproject_position(Vector3(2.9,1.7,-22.0))
	game.start_drag(start)
	check(game.drag_kind == "aim","drag from the ball aims")
	for i in range(1,13):
		var t := i/12.0
		var p: Vector2 = start.lerp(corner,t) + Vector2(-140.0*sin(PI*t),0)
		game.drag(p,Vector2.ZERO)
	var pts: PackedVector3Array = game.hero_points()
	check(pts.size() > 3 and game.sim.automatic_goal(pts[-1]),"line drawn into the goal mouth becomes a shot")
	game.end_drag(corner)
	check(game.sim.phase == "windup" and game.sim.kick_type == "shot" and not game.sim.spin_schedule.is_empty(),"drawn shot launched with path schedule")
	var slowed := false
	for i in range(900):
		game._physics_process(1.0/60.0)
		if Engine.time_scale < 0.99: slowed = true
		if game.hero_state not in ["play"]: break
	check(game.hero_state in ["goal_last","fail"],"shot resolves (%s, %s)" % [game.hero_state,game.sim.reason])
	check(not slowed,"no slow motion: game stays at real time")
	if game.hero_state == "goal_last":
		check(game.hero_hud.banner.visible and game.hero_hud.banner.text == "GOL!","big GOL! banner on goal")
	if game.hero_state == "fail":
		for i in 200: game._physics_process(1.0/60.0)
		check(game.hero_hud.result.visible and game.hero_hud.result_rewind.visible,"failure offers rewind")
		game.hero_rewind()
		check(game.sim.phase == "decision" and game.hero.rewinds_left == 1,"rewind restores the decision")
	else:
		game.tape.playing = false
		game.tape.recording = false
		game.auto_replay_age = -1.0
		for i in 200: game._physics_process(1.0/60.0)
		check(game.hero_hud.result.visible and game.hero_state == "result","goal ends the level with stars")
	Engine.time_scale = 1.0
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

func menu_checks() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HeroMode.SAVE_PATH))
	var a = load("res://story/Adventure.tscn").instantiate()
	root.add_child(a)
	await process_frame
	a.minigames()
	check(a.layer.find_child("Hero",true,false) != null,"Minigiochi lists Ego Striker")
	a.hero_map()
	check(a.layer.find_child("HeroLevel0",true,false) != null and a.layer.find_child("HeroLevel1",true,false) == null,"map: first level open, second locked")
	a.play_hero(0)
	await process_frame
	check(is_instance_valid(a.field) and a.field.hero != null and a.field.hero_hud.card.visible,"map launches the level card")
	a.field.hero_exit()
	await process_frame
	await process_frame
	check(a.page == "hero_map","exit returns to the map")
	a.free()
