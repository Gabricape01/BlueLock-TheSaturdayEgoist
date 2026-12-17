extends SceneTree
var a
var errors := 0

func check(ok:bool,desc:String):
	print(("PASS " if ok else "FAIL ")+desc)
	if not ok: errors+=1

func _initialize():
	call_deferred("journey")

func journey():
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://trial_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	a.fresh()
	for i in 8:
		check(a.state.ch==i and a.page=="talk","chapter "+str(i))
		a.next_line()
		for scene_id in 3:
			a.skip_lines()
			a.choose(1)
			a.next_line()
		if i in [0,7]: continue
		if i==6:
			check(a.page=="master","club interview")
			a.choose_master(1)
			a.complete_master()
		check(a.page=="brief","trial briefing")
		a.home()
		a.resume("auto")
		check(a.page=="brief","resume briefing")
		a.open_block()
		check(a.page=="hub","optional corridor")
		a.walk(1)
		a._process(2)
		check(a.page=="room","walk to gym")
		a.interact("%d-1"%i,1)
		a.hub()
		a.manual()
		a.home()
		a.resume("manual")
		check(a.state.ch==i and a.state.skill==i,"manual save")
		if i==1:
			a.visit(1)
			a.trial("Allenamento",true)
			for k in a.sequence.duplicate(): a.tap_lane(k)
			check(a.state.bonus and a.state.xp==25,"memory drill")
			a.resume("manual")
		a.begin()
		if i==5:
			check(a.page=="u20_intro" and not is_instance_valid(a.field),"U-20 intro precedes match")
			check(a.layer.has_node("SkipU20"),"U-20 intro skippable")
			a.u20_shot(2)
			check(a.page=="u20_intro" and not a.state.flags.has("u20_intro_seen"),"U-20 intermediate shot does not mark complete")
			a.home()
			a.resume("auto")
			check(a.page=="u20_intro","U-20 resume unfinished intro")
			a.u20_skip()
			check(a.page=="rhythm" and a.state.flags.get("u20_intro_seen",false),"U-20 skip persists and opens the tunnel Rhythm")
		if a.page=="rhythm":
			a.minigame.complete()
			a.home()
			a.resume("auto")
			check(a.page=="rhythm","resume reopens unfinished Rhythm")
			a.minigame.complete()
			a.rhythm_continue()
			check(a.page=="pitch","Rhythm continues to the chapter game")
		if a.page=="trial":
			for j in 4:
				if a.page!="trial": break
				if i==4:
					a.tap_lane(a.blocked())
					continue
				if i==3: a.clock=9.5
				for k in 3:
					if k!=a.blocked() and not a.layer.get_node("Lane"+str(k)).disabled:
						a.tap_lane(k)
						break
		if i==4:
			a.field.toggle_pause()
			a.confirm_concede()
			a.cancel_concede()
			check(not a.field.paused,"cancel withdrawal")
		if i in [1,3]:
			var g=a.field
			check(g.story_hero and not g.adventure,"Ego Striker finisher attached")
			g.hero_state="result"
			g.story_hero_stars=3
			g.hero_next()
			await process_frame
			await process_frame
		else:
			var g=a.field
			check(g.adventure,"training scene attached")
			if i in [2,5]:
				check(g.sim.team_ids(0).size()==(3 if i==2 else 4),"match size")
				for n in 6:
					# Fixture at the simulation boundary, testing the orchestration.
					g.sim.phase="goal" if n%2==0 else "defended"
					g.check_objective()
					g.next_scenario()
					if n==1:
						a.abort_task()
						a.resume("auto")
						a.begin()
						if i==5: check(a.page=="pitch","U-20 resume bypasses cinematic")
						g=a.field
						check(g.match_model.results.size()==2,"resume two confirmed turns")
			else:
				if i==4:
					check(g.sim.team_ids(0)==[0,1] and g.sim.team_ids(1)==[3,4],"2v2")
					check(g.sim.kick(Vector3(-4,0,-9),"pass"),"2v2 pass")
					for tick in 90: g.sim.tick()
					check(g.sim.players[2].pos.x==80 and g.sim.players[5].pos.x==80,"benched actors excluded")
				g.sim.passes=3
				g.sim.phase="goal"
				g.check_objective()
				g.next_scenario()
			await process_frame
			await process_frame
		check(a.page=="result" and a.state.won,"result "+str(i))
		a.advance()
	check(a.page=="final" and a.state.wins==6 and a.state.club=="Manshine City","signed contract")
	a.home()
	a.resume("auto")
	check(a.page=="final","reload final")
	a.home()
	a.launch(true)
	a.field.toggle_pause()
	a.field.story_exit.emit()
	await process_frame
	await process_frame
	check(a.page=="home","exit training")
	for slot in ["manual","auto"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+slot+".json"))
	# Independent QA chapters never mutate campaign files.
	a.fresh()
	a.manual()
	var campaign_auto:=FileAccess.get_file_as_string(a.prefix+"auto.json")
	var campaign_manual:=FileAccess.get_file_as_string(a.prefix+"manual.json")
	a.test_chapters()
	check(a.page=="test_chapters","unlocked QA menu")
	for i in 7:
		a.start_test_chapter(i,false)
		check(a.state.ch==i and a.page=="talk" and a.test_mode,"QA chapter "+str(i))
		a.write_slot()
		a.manual()
		a.home()
		check(a.page=="test_chapters","QA return to selection")
	for i in range(1,6):
		a.start_test_chapter(i,true)
		check(a.page in ["rhythm","trial","pitch","u20_intro"],"QA direct gameplay "+str(i))
		if i==5:
			a.u20_skip()
			a.rhythm_continue()
			check(a.page=="pitch" and a.field.sim.team_ids(0).size()==4,"QA 4v4 playable")
		a.home()
	a.start_test_chapter(0,false)
	a.advance()
	check(a.page=="test_chapters","QA chapter completion")
	check(FileAccess.get_file_as_string(a.prefix+"auto.json")==campaign_auto,"QA preserves auto save")
	check(FileAccess.get_file_as_string(a.prefix+"manual.json")==campaign_manual,"QA preserves manual save")
	for slot in ["auto","manual"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+slot+".json"))
	a.queue_free()
	await create_timer(0.15).timeout
	quit(1 if errors else 0)
