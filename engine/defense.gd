extends RefCounted
# Isolated defensive phase; existing offensive engine stays untouched.
const Football = preload("res://engine/football.gd")
const TeamAI = preload("res://engine/team_ai.gd")
const PlayerAI = preload("res://engine/player_ai.gd")
const OpponentAI = preload("res://engine/opponent_ai.gd")
const MAX_POSSESSION_ACTIONS := 4
const DATA := [
	["Intercettazione","Anticipa il filtrante di Rin.",[[3,1],[-9,-3],[10,-5],[-5,-4],[-11,4],[5,9],[0,-21]],3],
	["Contrasto e pressing","Chiudi la corsa di Barou.",[[2,5],[-9,2],[9,-4],[-10,-4],[0,0],[11,8],[0,-21]],4],
	["Blocco del tiro","Chiudi lo specchio contro Nagi.",[[2,15],[-9,9],[9,8],[-10,1],[10,1],[0,10],[0,-21]],5]
]
var index := 0
var action := ""
var rival := 3
var receiver := -1
var target := Vector3.ZERO
var route: Array[Vector3] = []
var cursor := 0
var age := 0.0
var released := false
var recovered := false
var active := false
var blocked := false
var outcome := ""
var goal_conceded := false
var windup := 0.55
var last_path := PackedVector3Array()
var cover_assignments: Dictionary={}
var next_cover_update := 0.0
var autonomous := false
var can_continue := false
var opponent_actions := 0
var decision_options: Array[Dictionary]=[]

func reset_turn() -> void:
	autonomous=false
	can_continue=false
	opponent_actions=0
	goal_conceded=false
	decision_options.clear()

func setup(sim: Football, which: int, level: int, four: bool=false, dynamic: bool=false) -> void:
	reset_turn()
	index=clampi(which,0,DATA.size()-1)
	var d: Array=DATA[index]
	rival=int(d[3])
	sim.reset(Football.expand_layout(d[2]) if four else d[2],rival,level)
	sim.phase="defense_decision"
	sim.reason=""
	cover_assignments.clear()
	next_cover_update=0.0
	route.clear()
	last_path.clear()
	cursor=0
	age=0.0
	released=false
	recovered=false
	active=false
	blocked=false
	outcome=""
	goal_conceded=false
	receiver=-1
	windup=[0.78,0.65,0.55,0.48][sim.difficulty]
	# Rin prefers an advanced passing lane, Barou carries, Nagi shoots close to goal.
	if rival==3:
		action="pass"
		var best := -INF
		for i in sim.team_ids(1):
			if i==rival: continue
			var p: Vector3=sim.players[i].pos
			var origin: Vector3=sim.players[rival].pos
			var value := PlayerAI.passing_score(rival,sim.players,sim.team_ids(0),origin,p)
			if value>best:
				best=value
				receiver=i
		target=sim.players[receiver].pos+Vector3.UP*Football.RADIUS
	elif rival==4:
		action="carry"
		target=Vector3(0,0,12)
	else:
		action="shot"
		# Nagi targets the least covered side, within the goal.
		var grise: Vector3=sim.players[0].pos
		target=Vector3(-1.1 if grise.x>0.0 else 1.1,Football.RADIUS,Football.HALF_LENGTH)
	sim.players[rival].face=(Vector3(target.x,0,target.z)-sim.players[rival].pos).normalized()
	sim.attach_ball()
	if dynamic: prepare_autonomous(sim)

# A rival who wins possession can finish from the current pitch layout.
func prepare_followup_shot(sim: Football) -> bool:
	if not Football.rival_outfield(sim.owner): return false
	rival=sim.owner
	action="shot"
	receiver=-1
	route.clear()
	last_path.clear()
	cursor=0
	age=0.0
	released=false
	recovered=false
	active=false
	blocked=false
	goal_conceded=false
	outcome=""
	windup=[0.78,0.65,0.55,0.48][sim.difficulty]
	target=PlayerAI.shot_target(rival,sim.players,sim.team_ids(0),sim.players[rival].pos,Football.HALF_LENGTH,Football.RADIUS)
	sim.players[rival].face=(Vector3(target.x,0,target.z)-sim.players[rival].pos).normalized()
	cover_assignments.clear()
	next_cover_update=0.0
	sim.finish("defense_decision","Possesso rivale: chiudi il tiro.")
	sim.attach_ball()
	return true

# A new decision is committed before the user draws, never in response to hidden input.
# A finite action budget keeps Score Hero-style situations short.
func prepare_autonomous(sim: Football) -> bool:
	if not Football.rival_outfield(sim.owner) or opponent_actions>=MAX_POSSESSION_ACTIONS: return false
	var holder: int=sim.owner
	var options:=OpponentAI.candidates(holder,sim.players,sim.team_ids(1),sim.team_ids(0),Football.HALF_WIDTH,Football.HALF_LENGTH,Football.RADIUS,float(Football.LEVELS[sim.difficulty][0]))
	var best: Dictionary={}
	for option in options:
		if best.is_empty() or float(option.score)>float(best.score)+0.000001: best=option
	if best.is_empty(): return false
	if not prepare_followup_shot(sim): return false
	autonomous=true
	can_continue=false
	opponent_actions+=1
	decision_options=options
	action=str(best.kind)
	receiver=int(best.receiver)
	target=best.target
	sim.support_anchor.clear()
	for p in sim.players: sim.support_anchor.append(p.pos)
	sim.first_touch_available=false
	sim.trail.clear()
	sim.players[rival].face=(Vector3(target.x,0,target.z)-sim.players[rival].pos).normalized()
	sim.attach_ball()
	sim.reason="Leggi il movimento avversario e chiudi lo spazio."
	return true

func submit(sim: Football, points: PackedVector3Array) -> bool:
	if sim.phase!="defense_decision" or points.is_empty() or points.size()>64: return false
	var origin: Vector3=sim.players[0].pos
	var previous := origin
	var length := 0.0
	var clean: Array[Vector3]=[]
	for raw in points:
		if not raw.is_finite() or absf(raw.x)>Football.HALF_WIDTH or absf(raw.z)>Football.HALF_LENGTH: return false
		var p := Vector3(raw.x,0,raw.z)
		var gap := previous.distance_to(p)
		if gap<0.15: continue
		length+=gap
		if length>20.0: return false
		clean.append(p)
		previous=p
	if length<0.45 or clean.is_empty(): return false
	route=clean
	last_path=points
	cursor=0
	active=true
	sim.phase="defense_run"
	sim.reason="Grise in movimento."
	return true

func move(sim: Football, i: int, destination: Vector3, speed: float, dt: float) -> void:
	var p: Dictionary=sim.players[i]
	var delta: Vector3=destination-p.pos
	var desired: Vector3=delta.normalized()*minf(speed,delta.length()*9.0)
	p.vel=p.vel.move_toward(desired,float(p.accel)*dt)
	var step: Vector3=p.vel*dt
	if step.length()>delta.length() and step.dot(delta)>0.0:
		step=delta
		p.vel=Vector3.ZERO
	p.pos+=step
	p.pos.x=clampf(p.pos.x,-Football.HALF_WIDTH+0.25,Football.HALF_WIDTH-0.25)
	p.pos.z=clampf(p.pos.z,-Football.HALF_LENGTH+0.25,Football.HALF_LENGTH-0.25)
	if step.length()>0.002: p.face=step.normalized()

func recover(sim: Football, message: String, who: int=0) -> void:
	active=false
	recovered=true
	outcome="recovery"
	sim.owner=who
	can_continue=false
	sim.last_contact="interception"
	sim.contact_serial+=1
	sim.finish("decision",message+" Ora attacca.")
	sim.players[who].face=Vector3.FORWARD
	sim.attach_ball()

func fail(sim: Football, message: String) -> void:
	active=false
	outcome="failed"
	sim.finish("lost",message)

# Same coordinator for 3v3 and 4v4. Grise remains human-controlled.
func move_support(sim: Football, dt: float) -> void:
	var defenders := sim.team_ids(0)
	defenders.erase(0)
	var attackers := sim.team_ids(1)
	attackers.erase(rival)
	if age>=next_cover_update or cover_assignments.is_empty():
		cover_assignments=TeamAI.assign(sim.players,defenders,attackers,cover_assignments)
		next_cover_update=age+TeamAI.ROLE_INTERVAL
	for a in defenders:
		if age<sim.reaction(a): continue
		var r: int=cover_assignments.get(a,-1)
		var mark: Vector3=sim.players[r].pos if r>=0 else Vector3(sim.ball.x,0,sim.ball.z)
		var dest:=TeamAI.goal_side(mark,Vector3(0,0,Football.HALF_LENGTH),0.12)
		move(sim,a,dest,sim.speed_limit(a)*0.72,dt)
	for r in attackers:
		if r==receiver or age<sim.reaction(r): continue
		var dest:=TeamAI.support_lane(sim.support_anchor[r],sim.ball,1.0,Football.HALF_WIDTH,Football.HALF_LENGTH)
		dest=PlayerAI.support_destination(r,sim.players,sim.team_ids(1),sim.team_ids(0),sim.ball,dest,1.0,Football.HALF_WIDTH,Football.HALF_LENGTH)
		move(sim,r,dest,sim.speed_limit(r)*0.55,dt)

func tactical_roles(sim: Football, team: int) -> Dictionary:
	return TeamAI.roles(sim.team_ids(team),0 if team==0 else rival,cover_assignments if team==0 else {},team==1)

# In autonomous matches, all allied contacts and rival receptions use swept
# collision geometry; a pass never succeeds just because it reaches a point.
func resolve_autonomous(sim: Football, old_ball: Vector3, old_positions: Array[Vector3]) -> void:
	var crossing:=2.0
	var goal_cross:=false
	if old_ball.z<Football.HALF_LENGTH and sim.ball.z>=Football.HALF_LENGTH:
		crossing=(Football.HALF_LENGTH-old_ball.z)/(sim.ball.z-old_ball.z)
		goal_cross=true
	if absf(sim.ball.x)>Football.HALF_WIDTH and absf(old_ball.x)<=Football.HALF_WIDTH:
		var edge:=signf(sim.ball.x)*Football.HALF_WIDTH
		var fraction: float=(edge-old_ball.x)/(sim.ball.x-old_ball.x)
		if fraction<crossing:
			crossing=fraction
			goal_cross=false
	if old_ball.z>-Football.HALF_LENGTH and sim.ball.z<=-Football.HALF_LENGTH:
		var fraction: float=(-Football.HALF_LENGTH-old_ball.z)/(sim.ball.z-old_ball.z)
		if fraction<crossing:
			crossing=fraction
			goal_cross=false
	var best_t:=crossing
	var contact_id:=-1
	if action=="carry" or released:
		for a in sim.team_ids(0):
			if a!=0 and age<sim.reaction(a): continue
			var t:=sim.contact_fraction(old_ball,sim.ball,old_positions[a],sim.players[a].pos,0.65 if action=="carry" else 0.52,1.25)
			if t>=0.0 and t<best_t:
				best_t=t
				contact_id=a
		if action=="pass" and receiver>=0:
			var t:=sim.contact_fraction(old_ball,sim.ball,old_positions[receiver],sim.players[receiver].pos,0.48,1.28)
			var relative: Vector3=sim.velocity-sim.players[receiver].vel
			if t>=0.0 and t<best_t and relative.length()<=sim.control_limit(receiver,old_ball.lerp(sim.ball,t).y):
				best_t=t
				contact_id=receiver
	if contact_id>=0:
		sim.ball=old_ball.lerp(sim.ball,best_t)
		if contact_id==receiver and action=="pass":
			sim.owner=receiver
			sim.last_contact="receive"
			sim.contact_serial+=1
			sim.attach_ball()
			can_continue=true
			fail(sim,"Passaggio ricevuto da "+str(sim.players[receiver].name)+".")
		elif action=="shot":
			sim.owner=-1
			sim.last_contact="deflection"
			sim.contact_serial+=1
			blocked=true
			active=false
			outcome="block"
			sim.finish("defended","Tiro bloccato da "+str(sim.players[contact_id].name)+".")
		else:
			recover(sim,"Recupero di "+str(sim.players[contact_id].name)+"!",contact_id)
		return
	if crossing<=1.0:
		sim.ball=old_ball.lerp(sim.ball,crossing)
		sim.owner=-1
		goal_conceded=goal_cross and absf(sim.ball.x)<Football.GOAL_HALF-Football.RADIUS and sim.ball.y<Football.GOAL_HEIGHT-Football.RADIUS
		fail(sim,"Gol avversario." if goal_conceded else "Pallone fuori.")
		return
	if action=="carry" and sim.players[rival].pos.distance_to(target)<0.45:
		can_continue=true
		fail(sim,str(sim.players[rival].name)+" conserva il possesso.")
	elif age>5.0 or absf(sim.ball.z)>Football.HALF_LENGTH or absf(sim.ball.x)>Football.HALF_WIDTH or (released and sim.velocity.length()<0.2):
		fail(sim,"Azione esaurita: nessun gol.")

func tick(sim: Football, dt: float) -> void:
	if not active or sim.phase!="defense_run": return
	age+=dt
	var old_player: Vector3=sim.players[0].pos
	var old_ball := sim.ball
	var old_positions: Array[Vector3]=[]
	if autonomous:
		for p in sim.players: old_positions.append(p.pos)
	if cursor<route.size() and old_player.distance_to(route[cursor])<0.28: cursor+=1
	var dest: Vector3=route[cursor] if cursor<route.size() else route[-1]
	move(sim,0,dest,float(sim.players[0].speed),dt)
	move_support(sim,dt)
	if action=="carry":
		if age>=windup:
			move(sim,rival,target,3.8*float(Football.LEVELS[sim.difficulty][0]),dt)
		sim.attach_ball()
	else:
		if not released and age>=windup:
			released=true
			sim.owner=-1
			sim.kicker=rival
			var speed: float=18.0 if action=="shot" else 14.0
			sim.velocity=(target-sim.ball).normalized()*speed*float(Football.LEVELS[sim.difficulty][0])
			sim.last_contact="pass" if action=="pass" else "shot"
			sim.contact_serial+=1
		if released:
			var next: Dictionary=sim.advance_ball(sim.ball,sim.velocity,0.0,dt)
			sim.ball=next.pos
			sim.velocity=next.vel
			sim.trail.append(sim.ball)
			if sim.trail.size()>35: sim.trail.pop_front()
	if autonomous:
		resolve_autonomous(sim,old_ball,old_positions)
		return
	var contact := sim.contact_fraction(old_ball,sim.ball,old_player,sim.players[0].pos,0.65 if action=="carry" else 0.52,1.25)
	if contact>=0.0 and (action=="carry" or released):
		if action=="shot":
			# A block is not a clean catch; the defensive objective ends here.
			sim.ball=old_ball.lerp(sim.ball,contact)
			sim.owner=-1
			sim.last_contact="deflection"
			sim.contact_serial+=1
			blocked=true
			active=false
			outcome="block"
			sim.finish("defended","Tiro bloccato da Grise.")
		else:
			recover(sim,"Contrasto riuscito!" if action=="carry" else "Intercetto riuscito!")
		return
	if action=="carry" and (sim.players[rival].pos.z>=11.5 or age>4.5):
		fail(sim,"Barou supera il pressing.")
	elif action=="pass" and released and sim.ball.distance_to(target)<0.65:
		sim.owner=receiver
		sim.attach_ball()
		fail(sim,"Il passaggio di Rin arriva a "+str(sim.players[receiver].name)+".")
	elif action=="shot" and sim.ball.z>=Football.HALF_LENGTH:
		var crossing := old_ball.lerp(sim.ball,clampf((Football.HALF_LENGTH-old_ball.z)/maxf(0.00001,sim.ball.z-old_ball.z),0.0,1.0))
		goal_conceded=absf(crossing.x)<Football.GOAL_HALF-Football.RADIUS and crossing.y<Football.GOAL_HEIGHT-Football.RADIUS
		fail(sim,"Gol avversario: non hai chiuso la traiettoria." if goal_conceded else "Tiro avversario fuori.")
	elif age>5.0 or absf(sim.ball.x)>Football.HALF_WIDTH:
		fail(sim,"Tempo esaurito: possesso non recuperato.")
