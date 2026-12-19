extends SceneTree
var errors:=0

func check(ok:bool,what:String):
	print("PASS " if ok else "FAIL ",what)
	if not ok: errors+=1

func _initialize():
	call_deferred("run")

func run():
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
	if errors==0: print("PASS immersion: saves, ending and gift")
	quit(1 if errors else 0)
