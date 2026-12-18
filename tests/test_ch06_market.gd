extends SceneTree
# Chapter 06 scouting, auction, offers, signing and final duel (headless logic + UI flow).
const Market=preload("res://story/nel_market.gd")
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

func profile(won:bool,wins:int,bond:int,rival:int,skill:int,club:String)->Dictionary:
	return {"won":won,"wins":wins,"bond":bond,"rival":rival,"skill":skill,"club":club,"master_choice":0}

func bounds():
	var buttons:Array=[]
	for n in a.layer.get_children():
		if n is Button:
			check(Rect2(0,0,1280,720).encloses(n.get_rect()),"button inside viewport "+n.text)
			for other in buttons:
				check(not n.get_rect().intersects(other.get_rect()),"no overlap "+n.text)
			buttons.append(n)
	for n in a.layer.get_children():
		if n is Label and n.name.begins_with("Interest"): check(a.layer.get_rect().size.x>0,"labels exist")

func to_result(club:int,won:bool):
	a.fresh()
	a.state.ch=6
	a.route()
	for part in 2:
		a.skip_lines()
		if not a.current_scene().choices.is_empty(): a.choose(0)
		a.next_line()
	a.skip_lines()
	if not a.current_scene().choices.is_empty(): a.choose(club)
	a.next_line()
	a.choose_master(0)
	a.complete_master()
	a.begin()
	a.finish(won,"Test")

func run():
	root.size=Vector2i(1280,720)
	# Pure logic.
	var low:=profile(false,0,0,0,0,"ubers")
	var high:=profile(true,6,8,8,8,"munchen")
	for id in Market.CLUBS:
		check(Market.interest(id,low)>=10 and Market.interest(id,high)<=99,"interest clamped "+id)
		check(Market.interest(id,high)>Market.interest(id,low),"better profile raises interest "+id)
	check(Market.interest("ubers",low)>Market.interest("munchen",low),"trial club gets a bonus")
	check(Market.scouting(high)==Market.scouting(high),"scouting deterministic")
	check(Market.auction(low,[]).size()>=Market.MIN_OFFERS,"at least two offers on a weak profile")
	check(Market.auction(high,[0,1,2]).size()==5,"five offers on a strong profile")
	var base:=Market.auction(high,[])
	var pushed:=Market.auction(high,[0,0,0])
	check(Market.find_offer(pushed,"munchen").money>Market.find_offer(base,"munchen").money,"money lever raises money")
	check(Market.find_offer(pushed,"munchen").minutes==Market.find_offer(base,"munchen").minutes,"money lever leaves minutes")
	check(Market.find_offer(pushed,"munchen").money<=Market.CAP,"terms capped")
	check(Market.auction(high,[0,1,2])==Market.auction(high,[0,1,2]),"auction deterministic")
	check(Market.auction(high,[7,-1])==Market.auction(high,[]),"invalid levers ignored")
	var sorted:=true
	var offers:=Market.auction(high,[2,2,1])
	for i in offers.size()-1:
		if offers[i].value<offers[i+1].value: sorted=false
	check(sorted,"offers sorted by value")
	# UI flow.
	a=load("res://story/Adventure.tscn").instantiate()
	a.prefix="user://ch06_market_%d_"%Time.get_ticks_usec()
	root.add_child(a)
	a.slow=true
	for club in 5:
		to_result(club,true)
		var xp:int=a.state.xp
		a.enter_market()
		check(a.state.stage=="market" and a.page=="market","market entered")
		check(a.state.xp==xp,"no XP before the end")
		check(a.layer.has_node("ToAuction"),"scouting screen")
		bounds()
		a.resume("auto")
		check(a.state.stage=="market" and a.layer.has_node("ToAuction"),"scouting restored")
		a.layer.get_node("ToAuction").pressed.emit()
		for r in 3:
			check(a.layer.has_node("Lever0"),"auction round buttons")
			a.layer.get_node("Lever"+str(r%3)).pressed.emit()
			a.resume("auto")
		check(a.state.flags.nel_market.step=="offers","offers after three rounds")
		a.market_lever(0)
		check(a.state.flags.nel_market.levers.size()==3,"extra lever ignored")
		bounds()
		a.layer.get_node("ToSign").pressed.emit()
		bounds()
		var offers_now:Array=a.market_offers()
		var chosen:String=offers_now[offers_now.size()-1].id
		check(a.layer.has_node("Sign"+chosen),"sign button")
		a.sign_club("not_a_club")
		check(not a.state.flags.has("nel_signed_id"),"unknown club rejected")
		a.layer.get_node("Sign"+chosen).pressed.emit()
		check(a.state.flags.nel_signed_id==chosen and a.state.club==a.club_by_id(chosen).name,"signed club stored")
		a.resume("auto")
		check(a.state.club==a.club_by_id(chosen).name and a.layer.has_node("StartDuel"),"signature survives resume")
		a.layer.get_node("StartDuel").pressed.emit()
		check(a.page=="rhythm" and a.minigame.chart.id=="ch06_kaiser" and a.minigame.bosses.size()>0,"Kaiser boss track")
		a.rhythm_leave()
		check(a.state.stage=="market" and a.state.flags.nel_duel,"abort returns to market")
		a.start_duel()
		a.finish(club%2==0,"Duello")
		check(a.state.flags.nel_trial_won==true,"trial outcome kept")
		a.resume("auto")
		check(a.state.stage=="result" and a.state.club==a.club_by_id(chosen).name,"duel result restored")
		a.finish_duel()
		check(a.state.ch==7 and a.state.club==a.club_by_id(chosen).name,"chapter 07 with signed club")
		check(a.state.xp==xp+50+(25 if club%2==0 else 10),"trial reward once plus duel reward")
		check(not a.state.flags.has("nel_duel") and a.state.flags.nel_duel_won==(club%2==0),"duel recorded")
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.prefix+"auto.json"))
	a.queue_free()
	await create_timer(0.2).timeout
	if errors==0: print("PASS chapter 06 market: scouting, auction, offers, signing, duel, ",checks," checks")
	quit(1 if errors else 0)
