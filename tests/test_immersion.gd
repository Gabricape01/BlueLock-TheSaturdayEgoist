extends SceneTree
const Football=preload("res://engine/football.gd")
const Scenarios=preload("res://gameplay/scenarios.gd")
var errors:=0

func check(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok: errors+=1

func _initialize():
	call_deferred("run")

func play(s,side:int):
	if not s.grise_move(side): return
	for i in 65:
		s.tick()
		if s.phase!="burst": return

func run():
	var sim=Football.new()
	for holder in [0,1]:
		for side in [-1,1]:
			sim.reset(Scenarios.DATA[6][2],holder,1)
			var before=sim.snapshot()
			play(sim,side)
			var after=sim.snapshot()
			check(sim.phase=="decision" and sim.owner==holder and sim.passes==0,"possession and pass count")
			check((sim.players[0].pos.x-before.players[0].pos.x)*side>0.6,"cut direction")
			check((sim.ball==before.ball)==(holder==1),"ball follows only the holder")
			check(not sim.grise_move(side),"cannot chain before a kick")
			check(sim.rewind() and sim.snapshot()==before,"movement rewind")
			play(sim,side)
			check(sim.snapshot()==after,"deterministic repeat")
			check(sim.kick(Vector3(0,0,-12),"pass") and not sim.move_used,"new kick clears limit")
			check(sim.rewind() and sim.move_used,"rewind restores limit")
	sim.reset(Scenarios.DATA[6][2],0,1)
	sim.players[3].pos=sim.players[0].pos+Vector3.FORWARD*1.25
	play(sim,1)
	check(sim.phase=="lost" and sim.owner==3,"defender wins tackle")
	sim.reset(Scenarios.DATA[6][2],0,1)
	sim.players[0].pos.x=13
	check(not sim.grise_move(1) and sim.history.is_empty(),"no illegal escape past sideline")
	root.size=Vector2i(1280,720)
	var a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://immersion_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	a.fresh()
	a.state.ch=5
	a.state.stage="hub"
	a.write_slot()
	a.resume("auto")
	check(a.page=="brief" and a.state.stage=="brief","legacy corridor save opens the briefing")
	a.state.ch=3
	a.launch(false)
	var g=a.field
	g.set_physics_process(false)
	await process_frame
	await process_frame
	check(g.move_buttons[0].visible and g.live_bottom.get_global_rect().end.x<=1280,"controls within screen")
	g.start_move(-1)
	for i in 60: g._physics_process(1.0/60)
	check(g.tape.frames.size()>30 and not g.tape.recording and not g.move_buttons[0].visible,"motion replay recorded")
	g.rewind()
	check(g.sim.phase=="decision" and not g.sim.move_used and g.move_buttons[0].visible,"rewind HUD")
	g.show_manga(2,"GOL")
	check(g.manga.visible,"manga insert")
	g.clear_manga()
	a.remove_field()
	a.state.ch=7
	a.state.stage="final"
	a.state.club="Torino"
	a.ending()
	a.sign_deal()
	a.home()
	a.resume("auto")
	check(a.page=="final" and a.state.flags.signed,"signature persisted")
	a.player_card()
	check(a.page=="card","personalized card")
	a.reveal_gift()
	check(a.page=="final" and a.layer.has_node("Gift") and a.layer.has_node("OpenGift"),"gift package waits closed")
	a.open_gift()
	check(a.page=="final" and a.layer.has_node("Jersey") and not a.layer.has_node("Gift"),"gift opens on the jersey")
	var gift_text:=""
	for node in a.layer.get_children():
		if node is Label: gift_text+=node.text+"\n"
	check(gift_text.contains("MARCO   «GRISE»") and gift_text.contains("La prossima maglia è tua.") and gift_text.contains("Per Marco, da Gabri"),"gift text kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await create_timer(0.2).timeout
	quit(1 if errors else 0)
