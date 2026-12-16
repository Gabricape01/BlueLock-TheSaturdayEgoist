extends SceneTree
# Bounded search for reproducible winning sequences, not an exhaustive proof.
const Football = preload("res://engine/football.gd")
const Scenarios = preload("res://gameplay/scenarios.gd")

func attempt(sim, action: Array) -> void:
	if not sim.kick(action[0],action[1],action[2],action[3]): return
	for frame in range(600):
		sim.tick()
		if sim.phase not in ["windup","flight"]: break

func candidates(sim, allow_shot: bool) -> Array:
	var result := []
	for i in range(3):
		if i==sim.owner: continue
		var point: Vector3 = sim.players[i].pos
		for lead in [Vector3.ZERO,Vector3(0,0,-2.5),Vector3(2,0,-1),Vector3(-2,0,-1)]:
			for bend in [0.0,-0.5,0.5]:
				if sim.gesture_allowed(point+lead): result.append([point+lead,"auto",bend,1.0])
	if allow_shot:
		for x in [-3.1,-2.0,0.0,2.0,3.1]:
			for y in [0.35,1.9]:
				for bend in [-0.5,0.0,0.5]:
					var aim := Vector3(x,y,-Football.HALF_LENGTH)
					if sim.gesture_allowed(aim): result.append([aim,"auto",bend,1.0])
	return result

func solve(index: int, level: int) -> Dictionary:
	var data: Array = Scenarios.DATA[index]
	var sim = Football.new()
	sim.reset(data[2],0,level)
	var frontier: Array = [{"state":sim.snapshot(),"actions":[],"score":0.0}]
	for depth in range(int(data[3])+3):
		var next_frontier: Array = []
		for node in frontier:
			sim.players.assign(node.state.players.duplicate(true))
			sim.ball=node.state.ball
			sim.owner=node.state.owner
			sim.passes=node.state.passes
			sim.interceptions=node.state.interceptions
			sim.last_receiver=node.state.last_receiver
			sim.first_touch_point=node.state.first_touch_point
			sim.first_touch_available=node.state.first_touch_available
			sim.phase="decision"
			sim.history.clear()
			for action in candidates(sim,bool(data[4]) and sim.passes>=int(data[3])):
				attempt(sim,action)
				var receiver_ok: bool = int(data[5])<0 or sim.last_receiver==int(data[5])
				var actions: Array = node.actions.duplicate()
				actions.append(action)
				if sim.passes>=int(data[3]) and receiver_ok and ((data[4] and sim.phase=="goal") or (not data[4] and sim.phase=="decision")):
					return {"found":true,"actions":actions}
				if sim.phase=="decision" and sim.passes>int(node.state.passes):
					next_frontier.append({"state":sim.snapshot(),"actions":actions,"score":float(sim.passes)*20.0-sim.ball.z})
				if not sim.rewind(): break
		next_frontier.sort_custom(func(a,b): return a.score>b.score)
		frontier=next_frontier.slice(0,4)
		if frontier.is_empty(): break
	return {"found":false,"actions":[]}

func _initialize() -> void:
	var found := 0
	for level in range(4):
		for index in range(Scenarios.DATA.size()):
			var result := solve(index,level)
			if result.found:
				found+=1
				print("SOLVED ",index+1," level ",level," ",result.actions)
			else:
				print("UNRESOLVED ",index+1," level ",level," (bounded search)")
	print("SCENARIO COVERAGE ",found,"/",Scenarios.DATA.size()*4)
	quit(0)
