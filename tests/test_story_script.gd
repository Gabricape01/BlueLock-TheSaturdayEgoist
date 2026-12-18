extends SceneTree
var a
var errors:=0
var checks:=0

func _initialize():
	call_deferred("run")

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		errors+=1
		print("FAIL ",what)

func run():
	root.size=Vector2i(1280,720)
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://script_test_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	# 24 scenes: twelve linear, twelve with one narrative choice.
	var linear:=0
	var branching:=0
	for chapter in a.BOOK.data:
		for scene in chapter.scenes:
			if scene.choices.is_empty(): linear+=1
			else: branching+=1
			check(scene.reply.size()==scene.choices.size(),"reply per choice")
			if scene.choices.is_empty(): check(scene.reply_panels.is_empty() if scene.has("reply_panels") else true,"no reply panels")
	check(linear==12 and branching==12,"twelve linear and twelve branching scenes")
	# Dialogue choices carry no bonus and no gameplay effect.
	for ch in [0,1,2,3,4,5,7]:
		a.fresh()
		a.state.ch=ch
		a.state.part=0 if ch!=0 else 0
		a.state.stage="talk"
		var c:Dictionary=a.current_scene()
		if c.choices.is_empty(): continue
		a.skip_lines()
		var before:=[a.state.rival,a.state.bond,a.state.skill,a.state.xp]
		a.choose(0)
		check(before==[a.state.rival,a.state.bond,a.state.skill,a.state.xp],"choice %d has no bonus"%ch)
		check(a.state.flags.get("decision_%d_0"%ch)==0,"choice remembered for the callback")
	# The callback opens scene 2 and follows the previous answer.
	for ch in [0,2,3,4,5,7]:
		a.fresh()
		a.state.ch=ch
		a.state.part=1
		a.state.line=0
		a.state.stage="talk"
		var c:Dictionary=a.current_scene()
		check(c.has("recall") and c.recall.size()==2,"recall present in chapter %d"%ch)
		for pick in 2:
			a.state.flags["decision_%d_0"%ch]=pick
			a.dialogue()
			check(a.layer.has_node("Recall") and a.layer.get_node("Recall").text.ends_with(c.recall[pick]),"recall %d %d"%[ch,pick])
	# Chapter 07: seven goals, one of them an own goal. Never "Sei".
	var seven:Dictionary=a.BOOK.data[7].scenes[0]
	var blob:=JSON.stringify(seven)
	check(not blob.contains("\"Sei.") and blob.contains("Sette. Uno è autogol"),"chapter 07 uses seven goals with one own goal")
	# Chapter 05 introduces observers and the dossier before they matter.
	var early:=JSON.stringify(a.BOOK.data[5].scenes[0].lines)+JSON.stringify(a.BOOK.data[5].scenes[1].lines)
	check(early.contains("osservatori") and early.contains("dossier"),"observers and dossier introduced in scenes 1-2")
	# The club chosen in chapter 06 changes chapter 07.
	var seen:Dictionary={}
	for i in 5:
		var club:Dictionary=a.NEL.data[i]
		a.fresh()
		a.state.ch=6
		a.state.part=2
		a.state.stage="talk"
		a.state.line=a.current_scene().lines.size()
		a.choose(i)
		check(a.state.flags.nel_club_id==club.id,"club chosen "+club.id)
		a.state.ch=7
		var all:=""
		for part in 3:
			a.state.part=part
			a.state.stage="talk"
			var scene:Dictionary=a.current_scene()
			var raw:Dictionary=a.chapter().scenes[part]
			check(scene.lines.size()==raw.lines.size()+raw.club_lines[club.id].size(),"club lines inserted %s %d"%[club.id,part])
			for key in ["portrait","faces"]: check(scene[key].size()==scene.lines.size(),"aligned "+key)
			check(scene.lines[int(raw.club_at)][1]==raw.club_lines[club.id][0][1],"club line placement")
			for n in scene.lines.size():
				a.state.line=n
				a.dialogue()
				check(a.line_label.text==scene.lines[n][1],"club dialogue shown")
			all+=JSON.stringify(scene.lines)
			if part==2:
				a.state.line=scene.lines.size()
				a.choose(0)
				check(a.line_label.text.ends_with(raw.club_reply[club.id]),"club closes the reply")
		seen[all]=true
		a.state.flags["signed"]=true
		a.ending()
		var shown:=""
		for node in a.layer.get_children():
			if node is Label: shown+=node.text+"\n"
		check(shown.contains(club.clause),"contract carries the club clause "+club.id)
		check(not a.layer.get_children().any(func(n): return n is Label and n.text.contains("Rivalità +1")),"no bonus label")
	check(seen.size()==5,"five different endings")
	# A chapter 07 save without a chosen club still works.
	a.fresh()
	a.state.ch=7
	a.state.part=2
	check(a.current_scene().lines.size()==a.chapter().scenes[2].lines.size(),"no club, base script")
	# Linear scenes: the last line leads to the next scene without a choice.
	a.fresh()
	a.state.ch=1
	a.state.part=0
	a.state.stage="talk"
	a.state.line=0
	a.route()
	a.skip_lines()
	check(a.state.line==a.current_scene().lines.size()-1 and a.page=="talk","linear scene stops on its last line")
	a.next_line()
	check(a.state.part==1 and a.state.line==0 and a.state.stage=="talk","linear scene continues to scene 2")
	# Old saves from the previous script restart the scene instead of breaking.
	a.fresh()
	a.state.ch=3
	a.state.part=2
	a.state.stage="reply"
	a.state.line=5
	a.state.pick=1
	a.state.erase("story_revision")
	var file:=FileAccess.open(a.prefix+"auto.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(a.state))
	file.close()
	var loaded:Dictionary=a.read_slot("auto")
	check(not loaded.is_empty() and loaded.stage=="talk" and loaded.line==0,"old reply-stage save restarts the linear scene")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await process_frame
	if errors==0: print("PASS story script: ",checks," checks, linear scenes, recall, no bonus, club ending")
	quit(1 if errors else 0)
