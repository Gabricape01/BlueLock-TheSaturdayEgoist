extends SceneTree
# Reproducible pass, return and shot using the live 2v2 drill and controls.
func _initialize():
	call_deferred("run")

func run():
	var errors:=0
	var game=load("res://gameplay/Training.tscn").instantiate()
	game.adventure=true
	root.add_child(game)
	for level in [0,1]:
		for holder in [0,1]:
			game.level=level
			game.holder_override=holder
			game.scenario=6
			game.sim.pair_drill=true
			game.reset_scenario()
			var sim=game.sim
			var ret:=Vector3(-3.847,0,5.388) if holder==0 else Vector3(-3.941,0,5.223)
			for action in [[Vector3(6,0,-1.5),-0.5],[ret,0.5],[Vector3(-3.1,0.35,-22),-0.5]]:
				if not sim.kick(action[0],"auto",action[1],1.0): break
				for tick in 600:
					sim.tick()
					if sim.phase not in ["flight","windup"]: break
				game.check_objective()
			var success:bool=game.completed and sim.passes==2 and sim.phase=="goal"
			if not success: errors+=1
			print("PASS " if success else "FAIL ","2v2 level ",level," holder ",holder," ",sim.phase)
	for p in game.sound.music: p.stop()
	game.queue_free()
	await create_timer(0.15).timeout
	quit(1 if errors else 0)
