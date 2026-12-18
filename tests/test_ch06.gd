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

func enter_selection():
	a.fresh()
	a.state.ch=6
	a.route()
	for part in 2:
		a.skip_lines()
		if not a.current_scene().choices.is_empty(): a.choose(0)
		a.next_line()
	a.skip_lines()

func bounds():
	var buttons:Array=[]
	for n in a.layer.get_children():
		if n is Button:
			check(Rect2(0,0,1280,720).encloses(n.get_rect()),"button inside viewport "+n.text)
			for other in buttons:
				check(not n.get_rect().intersects(other.get_rect()),"no overlap "+n.text)
			buttons.append(n)

func run():
	root.size=Vector2i(1280,720)
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ch06_test_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	a.start_test_chapter(6,false)
	var seen:Dictionary={}
	for part in 3:
		a.state.part=part
		var scene:Dictionary=a.current_scene()
		check(scene.shots.size()==scene.lines.size(),"shot alignment")
		for n in scene.lines.size():
			a.state.line=n
			a.dialogue()
			var shot:int=int(scene.shots[n])
			seen[shot]=true
			var speaker:String=scene.lines[n][0]
			if a.nel_panel_line(scene,n):
				check(a.layer.get_node("DialoguePicture").texture==a.shot_texture(shot),"impact panel")
			else:
				var stage:Control=a.layer.get_node("SpriteStage")
				check(stage.get_node("StageBackground").texture!=null,"NEL background")
				check(stage.has_node("Sprite_grise"),"Grise present")
				var id:String="grise" if speaker.begins_with("GRISE") else "noa" if speaker=="NOEL NOA" else speaker.to_lower()
				var actor=stage.find_child("Sprite_"+id,true,false)
				check(actor!=null and actor.texture!=null and actor.modulate==Color.WHITE,"active speaker "+speaker)
			a.layer.get_node("PanelZoom").pressed.emit()
			check(a.layer.get_node("VignetteZoom/PanelArt").texture==a.shot_texture(shot),"actual NEL panel")
			a.layer.get_node("VignetteZoom").free()
			check(a.line_label.get_minimum_size().y<=64,"dialogue fits "+a.line_label.text)
	check(seen.size()==10,"ten narrative illustrations")
	# Every illustrated shot opens on its panel at least once during the dialogue.
	var opened:Dictionary={}
	for part in 3:
		var scene:Dictionary=a.chapter().scenes[part]
		for n in scene.lines.size():
			if a.nel_panel_line(scene,n): opened[int(scene.shots[n])]=true
	check(opened.size()==10,"every NEL panel shown in the flow")
	# NEL cast: planned poses resolve to a texture (the bust until the atlas exists).
	for id in a.Sprites.BOOK.data.nel_cast:
		for pose in a.Sprites.poses(id):
			check(a.Sprites.texture(id,pose)!=null,"NEL pose "+id+" "+pose)
	for id in a.Sprites.BOOK.data.nel_cast:
		check(a.Sprites.poses(id).size()==10 and a.Sprites.nel_atlas_ready(id),"ten expressions "+id)
	a.home()
	var ids:Array=[]
	var names:Array=[]
	var responses:Array=[]
	var expected:=[2,8,4,5,7]
	check(a.NEL.data.size()==5,"five clubs")
	for club_index in 5:
		var club:Dictionary=a.NEL.data[club_index]
		check(club.id not in ids and club.name not in names,"unique club")
		ids.append(club.id)
		names.append(club.name)
		check(club.choices.size()==2 and club.replies.size()==2 and club.focus.size()==2,"two paired branches")
		check(club.scenario==expected[club_index],"legacy scouting mapping")
		for answer_index in 2:
			enter_selection()
			bounds()
			check(a.layer.has_node("Club"+str(club_index)),"selectable club card")
			a.layer.get_node("Club"+str(club_index)).pressed.emit()
			check(a.state.club==club.name and a.state.flags.nel_club_id==club.id,"club stored")
			a.resume("auto")
			check(a.state.stage=="reply" and a.state.pick==club_index,"club restored at confirmation")
			a.next_line()
			check(a.page=="master" and a.state.stage=="master","interview reached")
			a.resume("auto")
			check(a.page=="master" and a.state.pick==club_index,"unfinished interview restored")
			bounds()
			var expected_panel:String="res://art/ch06/interviews/"+["munchen","manshine","barcha","ubers","paris"][club_index]+".png"
			var master_id:String=["noa","prince","lavinho","snuffy","loki"][club_index]
			check(a.layer.has_node("SpriteStage/Sprite_"+master_id),"selected master")
			check(a.layer.has_node("SpriteStage/Sprite_grise"),"Grise at interview")
			a.layer.get_node("MasterZoom").pressed.emit()
			var picture:TextureRect=a.layer.get_node("VignetteZoom/PanelArt")
			check(picture.texture.resource_path==expected_panel,"correct club art")
			check(picture.stretch_mode==TextureRect.STRETCH_KEEP_ASPECT_CENTERED,"uncropped")
			check(a.layer.has_node("VignetteZoom"),"full screen interview")
			a.layer.get_node("VignetteZoom").free()
			var xp:int=a.state.xp
			var stats:Array=[a.state.bond,a.state.rival,a.state.skill]
			a.layer.get_node("MasterChoice"+str(answer_index)).pressed.emit()
			check(a.state.flags.nel_master_choice==answer_index,"master response recorded")
			check(a.state.flags.nel_focus==club.focus[answer_index],"focus recorded")
			var reply:String=a.layer.get_node("MasterReply").text
			check(reply==club.replies[answer_index] and reply not in responses,"unique branch text")
			responses.append(reply)
			a.choose_master(1-answer_index)
			check(a.state.flags.nel_master_choice==answer_index,"duplicate click ignored")
			a.resume("auto")
			check(a.state.stage=="master_reply" and a.layer.get_node("MasterReply").text==reply,"interview reply restored")
			bounds()
			check(a.layer.has_node("SpriteStage/Sprite_"+master_id),"restored master")
			a.layer.get_node("MasterZoom").pressed.emit()
			check(a.layer.get_node("VignetteZoom/PanelArt").texture.resource_path==expected_panel,"restored reply art")
			a.layer.get_node("VignetteZoom").free()
			a.complete_master()
			check(a.page=="brief" and a.state.stage=="brief" and not a.layer.has_node("BriefBlock"),"briefing after interview")
			a.complete_master()
			check(a.state.xp==xp and [a.state.bond,a.state.rival,a.state.skill]==stats,"no extra stats")
			a.manual()
			a.home()
			a.resume("manual")
			check(a.state.flags.nel_focus==club.focus[answer_index] and a.state.pick==club_index,"manual checkpoint")
			a.begin()
			check(a.page=="rhythm" and a.minigame.chart.id=="ch06_"+club.id and a.minigame.level>=1,"club track for the trial")
			a.rhythm_leave()
			check(a.page=="brief" and a.state.flags.nel_master_choice==answer_index,"retry preserves choice")
			a.finish(true,"Provino superato")
			a.advance()
			check(a.state.ch==7 and a.state.club==club.name and a.state.flags.nel_focus==club.focus[answer_index],"chapter 07 retains selection")
			check(a.state.xp==xp+50,"reward counted once")
			await process_frame
	# Legacy completed club choice can resume its old scouting without replaying the interview.
	enter_selection()
	a.choose(1)
	a.state.stage="hub"
	a.state.club="City"
	a.state.erase("chapter6_revision")
	a.state.flags.erase("nel_club_id")
	var legacy:=FileAccess.open(a.prefix+"auto.json",FileAccess.WRITE)
	legacy.store_string(JSON.stringify(a.state))
	legacy.close()
	a.resume("auto")
	check(a.page=="brief" and a.state.stage=="brief" and a.state.club=="Manshine City" and a.state.pick==1,"legacy save migrated")
	a.manual()
	var auto_before:=FileAccess.get_file_as_string(a.prefix+"auto.json")
	var manual_before:=FileAccess.get_file_as_string(a.prefix+"manual.json")
	a.test_chapters()
	bounds()
	a.start_test_chapter(6,false)
	check(a.test_mode and a.state.ch==6 and a.page=="talk","full chapter in QA")
	a.home()
	a.start_test_chapter(6,true)
	check(a.test_mode and a.layer.has_node("Club4"),"direct club selection in QA")
	a.choose(4)
	a.next_line()
	a.choose_master(0)
	a.complete_master()
	a.manual()
	a.begin()
	check(a.page=="rhythm" and a.minigame.chart.id=="ch06_paris","QA selected club track")
	a.minigame.autoplay()
	a.rhythm_continue()
	await process_frame
	check(a.page=="result" and a.state.won,"QA club track result")
	a.advance()
	check(a.page=="test_chapters","QA returns to chapter list")
	check(FileAccess.get_file_as_string(a.prefix+"auto.json")==auto_before,"QA autosave unchanged")
	check(FileAccess.get_file_as_string(a.prefix+"manual.json")==manual_before,"QA manual unchanged")
	for slot in ["auto","manual"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+slot+".json"))
	a.queue_free()
	await create_timer(0.2).timeout
	if errors==0: print("PASS chapter 06: five clubs, ten branches, persistence, QA isolation, ",checks," checks")
	quit(1 if errors else 0)
