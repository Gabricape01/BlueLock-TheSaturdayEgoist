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
			if not a.current_scene().choices.is_empty(): a.choose(1)
			a.next_line()
		if i in [0,7]:
			check(a.page=="rhythm" and a.minigame.chart.id==a.story_track() and a.minigame.level==a.story_level(),"chapter track "+str(i))
			if i==7: check(a.minigame.level==3,"chapter 07 finale only in World Class")
			a.minigame.autoplay()
			a.rhythm_continue()
			continue
		if i==6:
			check(a.page=="master","club interview")
			a.choose_master(1)
			a.complete_master()
		check(a.page=="brief","trial briefing")
		a.home()
		a.resume("auto")
		check(a.page=="brief","resume briefing")
		check(not a.layer.has_node("BriefBlock") and a.layer.has_node("BriefProfile"),"no explorable block")
		var kept_xp:int=a.state.xp
		a.manual()
		a.home()
		a.resume("manual")
		check(a.state.ch==i and a.state.xp==kept_xp and a.page=="brief","manual save")
		a.begin()
		if i==5:
			check(a.page=="u20_intro","U-20 intro precedes match")
			check(a.layer.has_node("SkipU20"),"U-20 intro skippable")
			a.u20_shot(2)
			check(a.page=="u20_intro" and not a.state.flags.has("u20_intro_seen"),"U-20 intermediate shot does not mark complete")
			a.home()
			a.resume("auto")
			check(a.page=="u20_intro","U-20 resume unfinished intro")
			a.u20_skip()
			check(a.page=="rhythm" and a.state.flags.get("u20_intro_seen",false),"U-20 skip persists and opens the tunnel Rhythm")
		check(a.page=="rhythm" and a.minigame.chart.id==a.story_track() and a.minigame.level==a.story_level(),"chapter track "+str(i))
		check(a.minigame.level>=a.MIN_LEVEL[i],"minimum level "+str(i))
		a.minigame.autoplay()
		a.home()
		a.resume("auto")
		check(a.page=="rhythm","resume reopens unfinished Rhythm")
		a.minigame.autoplay()
		check(a.state.flags.get(a.story_stars_key(),0)==3,"stars kept "+str(i))
		a.rhythm_continue()
		await process_frame
		check(a.page=="result" and a.state.won,"result "+str(i))
		a.advance()
	check(a.page=="final" and a.state.wins==6 and a.state.club=="Manshine City" and a.state.flags.get("rhythm7",false),"signed contract")
	a.home()
	a.resume("auto")
	check(a.page=="final","reload final")
	a.home()
	check(a.layer.find_child("Minigames",true,false)!=null and a.layer.find_child("Settings",true,false)!=null,"home menu")
	for name in ["Allenamento","Test capitoli","Test touch"]:
		var found:=false
		for node in a.layer.find_children("*","Button",true,false):
			if node.text==name: found=true
		check(not found,"no debug entry "+name)
	for slot in ["manual","auto"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+slot+".json"))
	# Independent QA chapters never mutate campaign files.
	a.fresh()
	a.manual()
	var campaign_auto:=FileAccess.get_file_as_string(a.prefix+"auto.json")
	var campaign_manual:=FileAccess.get_file_as_string(a.prefix+"manual.json")
	for i in 7:
		a.start_test_chapter(i,false)
		check(a.state.ch==i and a.page=="talk" and a.test_mode,"QA chapter "+str(i))
		a.write_slot()
		a.manual()
		a.home()
		check(a.page=="home" and not a.test_mode,"QA return to home")
	for i in range(1,6):
		a.start_test_chapter(i,true)
		check(a.page in ["rhythm","trial","pitch","u20_intro"],"QA direct gameplay "+str(i))
		if i==5:
			a.u20_skip()
			check(a.page=="rhythm" and a.minigame.chart.id=="ch05_tunnel","QA tunnel Rhythm playable")
		a.home()
	a.start_test_chapter(0,false)
	a.advance()
	check(a.page=="home","QA chapter completion")
	check(FileAccess.get_file_as_string(a.prefix+"auto.json")==campaign_auto,"QA preserves auto save")
	check(FileAccess.get_file_as_string(a.prefix+"manual.json")==campaign_manual,"QA preserves manual save")
	for slot in ["auto","manual"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+slot+".json"))
	a.queue_free()
	await create_timer(0.15).timeout
	quit(1 if errors else 0)
