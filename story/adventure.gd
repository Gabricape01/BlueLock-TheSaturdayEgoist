extends Control
const UI = preload("res://interface/ego_theme.gd")
const BOOK = preload("res://story/chapter.json")
const FIELD = preload("res://gameplay/Training.tscn")
const HERO = preload("res://assets/ui/grise.svg")
const CYAN = Color("60ecff")
const GOLD = Color("ffd66b")
const PALE = Color("afc8dc")
const ROOMS = ["Dormitorio","Palestra","Mensa","Spogliatoi","Sala video","Campo","Tunnel","Arena"]
const LEVELS = [1,1,1,1,2,2,5,1]
const PEOPLE = ["Isagi","Ego","Rin","Isagi","Anri","Rin","Isagi","Ego"]
const CHAT = ["Ho tenuto libero il letto vicino alla porta. Stanotte niente replay a volume alto, promesso.","Se carichi il destro troppo presto, il portiere sa già dove andrai. Prova a nascondere la rincorsa.","Scommetto il mio dolce che non mi salti due volte di fila.","Tienimi d’occhio sul secondo palo. Se tiro via un uomo, tu entra.","Ferma l’immagine prima che parta il passaggio. Dove guarda il centrale?","Segui la mia spalla. Appena giro il busto, attacca il lato opposto.","Li senti? Fino a ieri giocavamo davanti a sei persone.","Il campo è pronto. Puoi provare ancora o andare alla sfida ufficiale."]
var prefix := "user://grise_story_"
var state := {}
var page := ""
var layer: Control
var field
var slow := false
var assist := false
var line_label: Label
var hero := Vector2(640,350)
var target := hero
var room := -1
var destination := -1
var avatar: Control
var marker: Label
var clock := 0.0
var hits := 0
var goal := 3
var sequence := []
var activity := ""
var practice := false

var archive := false
var save_error := false

func _ready():
	theme=UI.make_theme()
	var cfg := ConfigFile.new()
	if cfg.load(prefix+"prefs.cfg")==OK:
		slow=cfg.get_value("play","instant",false)
		assist=cfg.get_value("play","assist",false)
	resized.connect(center)
	home()

func center():
	if is_instance_valid(layer): layer.position=(size-Vector2(1280,720))*0.5

func box(x,y,w,h,color)->ColorRect:
	var rect := ColorRect.new()
	rect.position=Vector2(x,y)
	rect.size=Vector2(w,h)
	rect.color=color
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	return rect

func txt(words,x,y,w,h,px:=20,color:=Color.WHITE)->Label:
	var t:=Label.new()
	t.position=Vector2(x,y)
	t.size=Vector2(w,h)
	t.text=words
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	t.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_font_size_override("font_size",px)
	t.add_theme_color_override("font_color",color)
	t.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(t)
	return t

func btn(words,x,y,w,action:Callable,lit:=false)->Button:
	var b:=Button.new()
	b.text=words
	b.position=Vector2(x,y)
	b.size=Vector2(w,54)
	if lit: UI.accent(b)
	b.pressed.connect(action)
	layer.add_child(b)
	return b

func screen(id:String,heading:String):
	page=id
	line_label=null
	if is_instance_valid(layer):
		remove_child(layer)
		layer.queue_free()
	layer=Control.new()
	layer.size=Vector2(1280,720)
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	center()
	box(-2500,-1500,6200,3800,Color("060d1b"))
	for i in 12:
		var stripe:=box(650+i*68,-80,47,1050,Color("0a1a2e") if i%2 else Color("0d223b"))
		stripe.rotation=-0.28
	box(44,34,6,32,CYAN)
	txt("SATURDAY   /   09      +      "+heading,68,24,950,52,18,CYAN)
	box(44,86,1192,1,Color("304961"))
	if id!="home": btn("Menu",1106,17,130,home)
	if id!="pitch" and not slow:
		layer.modulate.a=0.25
		layer.create_tween().tween_property(layer,"modulate:a",1.0,0.16)
	if save_error: txt("Salvataggio non riuscito",740,22,295,44,16,GOLD)

func illustration(path:String):
	if path.is_empty() or not ResourceLoader.exists(path): return
	var image:=TextureRect.new()
	image.texture=load(path)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.position=Vector2(45,99)
	image.size=Vector2(1190,566)
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(image)
	box(45,99,1190,566,Color("07132182"))

func portrait(x,y,w):
	var face:=TextureRect.new()
	face.texture=HERO
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.position=Vector2(x,y)
	face.size=Vector2(w,w*1.125)
	face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(face)

func write_slot(slot:="auto"):
	var path:=prefix+slot+".json"
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	save_error=f==null
	if save_error: return
	f.store_string(JSON.stringify(state))
	f.flush()
	save_error=f.get_error()!=OK
	f.close()
	if not save_error: save_error=DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))!=OK

func read_slot(slot:String)->Dictionary:
	var path:=prefix+slot+".json"
	if not FileAccess.file_exists(path): return {}
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("version")!=1: return {}
	for key in ["ch","line","xp","bond","rival","skill","wins","pick","tries","intro"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT]: return {}
		data[key]=int(data[key])
	if data.ch<0 or data.ch>=BOOK.data.size() or data.line<0: return {}
	# V7.0 stored only the last choice. Keep its effects and resume at the briefing.
	if not data.has("part"):
		data.part=2 if data.stage!="talk" else 0
		data.line=0
		if data.stage=="talk": data.pick=0
	if not data.part is float and not data.part is int: return {}
	data.part=int(data.part)
	if data.part<0 or data.part>=3: return {}
	var current:Dictionary=BOOK.data[data.ch].scenes[data.part]
	if data.line>current.lines.size(): return {}
	if data.get("stage") not in ["talk","reply","hub","play","result","final"]: return {}
	if not data.get("log") is Array or not data.get("flags") is Dictionary or not data.get("match") is Dictionary: return {}
	if data.pick<0 or data.pick>=current.choices.size(): return {}
	if data.stage in ["hub","play","result"] and data.ch not in [1,2,3,4,5,6]: return {}
	if data.stage=="final" and data.ch!=7: return {}
	if not data.has_all(["result","club","bonus","won","intro"]): return {}
	return data

func home():
	if is_instance_valid(field): remove_field()
	archive=false
	screen("home","THE SATURDAY EGOIST")
	txt("GRISE",54,98,740,160,119)
	txt("IL SABATO SI GIOCA.",61,258,630,58,32,CYAN)
	txt("Otto capitoli    /    Un contratto    /    Numero 09",64,321,710,44,20,PALE)
	portrait(793,124,413)
	txt("IT–01     •     PUNTA CENTRALE",809,600,410,40,18,GOLD)
	var auto:=read_slot("auto")
	btn("Continua" if auto.is_empty() else "Continua   /   %02d   %s"%[auto.ch,BOOK.data[auto.ch].title],64,395,560,resume.bind("auto"),true).disabled=auto.is_empty()
	btn("Nuova partita",64,461,272,confirm_new)
	btn("Carica manuale",352,461,272,resume.bind("manual")).disabled=read_slot("manual").is_empty()
	btn("Allenamento",64,527,272,launch.bind(true))
	btn("Extra  /  Capitoli",352,527,272,extras)
	btn("Impostazioni",64,593,272,settings)
	txt("BUILD   7.1     /     OFFLINE",362,600,300,42,15,PALE)

func settings():
	screen("settings","IMPOSTAZIONI")
	txt("Preferenze",72,139,710,80,54)
	btn("Testo istantaneo   ·   "+("ON" if slow else "OFF"),76,275,480,option.bind(true))
	btn("Difficoltà assistita   ·   "+("ON" if assist else "OFF"),76,345,480,option.bind(false))
	txt("La modalità assistita concede più tempo nelle prove e riduce la difficoltà delle nuove partite. Per l’audio apri il menu di pausa in allenamento.",76,437,870,125,22,PALE)

func option(text_mode:bool):
	if text_mode: slow=not slow
	else: assist=not assist
	var cfg:=ConfigFile.new()
	cfg.set_value("play","instant",slow)
	cfg.set_value("play","assist",assist)
	save_error=cfg.save(prefix+"prefs.cfg")!=OK
	settings()

func confirm_new():
	if read_slot("auto").is_empty(): fresh(); return
	screen("confirm","NUOVA PARTITA")
	txt("Ricominciare dall’invito?",65,190,1150,80,50)
	txt("Sostituirai il salvataggio automatico. Quello manuale rimarrà disponibile.",68,292,960,90,25,PALE)
	btn("Annulla",68,410,250,home)
	btn("Ricomincia",332,410,250,fresh,true)

func fresh():
	state={"version":1,"part":0,"ch":0,"line":0,"stage":"talk","xp":0,"bond":0,"rival":0,"skill":0,"wins":0,"pick":0,"tries":0,"log":[],"flags":{},"match":{},"result":"","club":"","bonus":false,"won":false,"intro":0}
	route()

func resume(slot:String):
	state=read_slot(slot)
	if state.is_empty(): home(); return
	route()

func chapter()->Dictionary:
	return BOOK.data[state.ch]

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and not archive and not state.is_empty() and page not in ["home","extras","settings","confirm"]:
		write_slot()

func route():
	write_slot()
	match state.stage:
		"talk","reply": dialogue()
		"hub": hub()
		"play": play_task()
		"result": result_screen()
		"final": ending()

func extras():
	screen("extras","ARCHIVIO   /   DIALOGHI")
	var data:=read_slot("auto")
	for i in BOOK.data.size():
		var locked:bool=data.is_empty() or i>data.ch
		btn("%02d    /    "%i+("Bloccato" if locked else BOOK.data[i].title),70+(i%2)*573,146+int(i/2)*94,545,read_chapter.bind(i)).disabled=locked
	txt("Rileggi gli episodi sbloccati senza cambiare il salvataggio.",74,560,1100,70,23,PALE)

func read_chapter(i:int):
	archive=true
	state=read_slot("auto")
	state.ch=i
	state.part=0
	state.line=0
	state.stage="talk"
	dialogue()

func current_scene()->Dictionary:
	return chapter().scenes[state.part]

func dialogue():
	var c:=current_scene()
	screen("talk","%02d    /    %s     •     SCENA %d/3"%[state.ch,chapter().place,state.part+1])
	illustration(c.insert if state.stage=="reply" and ResourceLoader.exists(c.insert) else c.background)
	txt(chapter().title.to_upper(),56,125,775,148,60)
	var path:String=c.portrait[state.line] if state.line<c.lines.size() else ""
	if path!="" and ResourceLoader.exists(path):
		portrait(917,110,247)
		layer.get_child(-1).texture=load(path)
	else: portrait(917,110,247)
	if (archive or state.ch<2 or state.part>0 or state.line!=0) and state.line<c.lines.size() and c.lines[state.line][0]!="GRISE":
		txt("IN ASCOLTO   /   09",65,307,600,48,18,PALE)
	if state.line==c.lines.size() and state.stage=="talk":
		txt("Cosa rispondi?",62,275,695,70,28,CYAN)
		for i in c.choices.size():
			btn(c.choices[i],63,359+i*63,690,choose.bind(i),i==0)
		return
	var entry:Array=c.lines[state.line] if state.stage=="talk" else ["ESITO",c.reply[state.pick]]
	if state.stage=="reply" and state.part<2:
		entry[0]+="    /    "+("Rivalità +1" if state.pick==0 else "Intesa +1")
	if not archive and state.stage=="talk" and state.part==0 and state.line==0 and state.ch>=2:
		var previous:String=state.flags.get("echo"+str(state.ch-1),"")
		if previous!="": txt(previous,64,293,790,78,17,GOLD)
	box(46,390,1188,286,Color("0d1d32"))
	box(46,390,1188,4,CYAN)
	txt(entry[0],76,413,830,44,21,CYAN)
	line_label=txt(entry[1],76,457,1117,126,26)
	if not slow:
		line_label.visible_ratio=0
		line_label.create_tween().tween_property(line_label,"visible_ratio",1.0,entry[1].length()*0.017)
	btn("Indietro",76,601,156,back_line).disabled=state.line==0 or state.stage=="reply"
	btn("Alla scelta",249,601,180,skip_lines).disabled=state.stage=="reply"
	btn("Avanti   →",979,601,218,next_line,true)

func back_line():
	state.line-=1
	dialogue()

func skip_lines():
	state.line=current_scene().lines.size()
	dialogue()

func next_line():
	if line_label.visible_ratio<0.999: line_label.visible_ratio=1; slow_finish(); return
	if state.stage=="reply":
		if state.part<2:
			state.part+=1
			state.line=0
			state.pick=0
			state.stage="talk"
			if archive: dialogue()
			else: route()
			return
		if archive: archive=false; extras(); return
		state.stage="final" if state.ch==7 else ("play" if state.ch==0 else "hub")
		if state.ch==0: advance(); return
	else: state.line+=1
	if archive: dialogue()
	else: route()

func slow_finish():
	var words:=line_label.text
	line_label.hide()
	txt(words,76,457,1117,126,26)
	line_label=layer.get_child(-1)

func choose(i:int):
	state.pick=i
	state.stage="reply"
	if archive: dialogue(); return
	state.flags["decision_%d_%d"%[state.ch,state.part]]=i
	if state.part<2:
		if i==0: state.rival+=1
		else: state.bond+=1
		route()
		return
	if state.ch==0: state.intro=i
	if state.ch==6: state.club=current_scene().choices[i].get_slice(" · ",0)
	if state.ch==3 and i==0: state.skill+=1
	if i==0: state.rival+=1
	else: state.bond+=1
	route()

func hub():
	room=-1
	hero=Vector2(625,345)
	target=hero
	destination=-1
	screen("hub","BLOCCO 09    /    CAP. %02d    •    %s"%[state.ch,chapter().title])
	btn("Profilo",783,17,142,profile)
	btn("Salva",939,17,146,manual)
	for i in ROOMS.size():
		var pos:=door(i)
		var locked:bool=state.ch<LEVELS[i]
		var b:=btn(ROOMS[i] if not locked else "Cap. %02d  ·  %s"%[LEVELS[i],ROOMS[i]],pos.x-124,pos.y-27,248,walk.bind(i))
		b.disabled=locked
		box(pos.x-123,pos.y+30,246,3,CYAN if not locked else Color("22374c"))
	box(56,247,1160,182,Color("112844"))
	for i in 25: box(72+46*i,339,24,2,Color("346083"))
	avatar=box(0,0,42,42,CYAN)
	var sprite:=TextureRect.new()
	sprite.texture=HERO
	sprite.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sprite.size=Vector2(38,42)
	sprite.position=Vector2(2,0)
	avatar.add_child(sprite)
	avatar.position=hero-Vector2(21,21)
	txt("Tocca il corridoio per muoverti o una porta per entrare.",66,545,730,40,18,PALE)
	txt("MISSIONE   /   "+chapter().task,65,591,740,82,24)
	var visits:=0
	for i in ROOMS.size():
		if state.flags.has("%d-%d"%[state.ch,i]): visits+=1
	var q:Array=chapter().quest
	var step:=quest_step()
	var hint:String="Fatto  +20 XP" if step==2 else ROOMS[int(q[step])]
	txt("%s   →   %s       /       Incontri %d/2"%[q[2],hint,mini(visits,2)],65,661,1110,48,18,GOLD)
	btn("Vai alla prova   →",875,601,330,begin,true)

func manual():
	write_slot("manual")
	if layer.has_node("Saved"): return
	txt("Salvataggio riuscito" if not save_error else "Errore di scrittura",816,94,400,40,16,GOLD).name="Saved"

func door(i:int)->Vector2:
	return Vector2(187+298*(i%4),165 if i<4 else 490)

func walk(i:int):
	destination=i
	target=door(i)

func _input(e:InputEvent):
	if page=="hub" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var p:Vector2=e.position-layer.position
		if Rect2(56,247,1160,182).has_point(p):
			destination=-1
			target=p

func _process(dt):
	if page=="hub":
		var direction:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
		if direction!=Vector2.ZERO:
			destination=-1
			target=(hero+direction*360*dt).clamp(Vector2(70,255),Vector2(1200,420))
		hero=hero.move_toward(target,dt*530)
		avatar.position=hero-Vector2(21,21)
		if hero==target and destination>=0: visit(destination)
	elif page=="trial":
		clock-=dt
		if clock<=0: trial_end(false); return
		marker.text="%.1f s    /    %d su %d"%[clock,hits,goal]
		refresh_guard()

func quest_step()->int:
	return int(state.flags.get("quest"+str(state.ch),0))

func resolve_quest():
	var step:=quest_step()
	if step>=2 or room!=int(chapter().quest[step]): return
	state.flags["quest"+str(state.ch)]=step+1
	if step==1:
		state.xp+=20
		state.bond+=1
	write_slot()
	visit(room)

func visit(i:int):
	room=i
	screen("room","BLOCCO 09    /    "+ROOMS[i])
	txt(ROOMS[i].to_upper(),60,124,1040,100,54)
	txt(PEOPLE[i],66,262,600,60,24,CYAN)
	var q:Array=chapter().quest
	var step:=quest_step()
	var message:String=CHAT[i]
	if i==int(q[0]) and step==0: message=q[3]
	if i==int(q[1]) and step==2: message=q[4]
	txt(message,66,317,1100,110,26)
	if step<2 and i==int(q[step]):
		btn("Accetta missione" if step==0 else "Consegna   /   +20 XP",330,593,338,resolve_quest,true)
	elif step==1: txt("Porta la consegna in "+ROOMS[int(q[1])],337,593,840,54,20,GOLD)
	var key:="%s-%s"%[state.ch,i]
	var done:bool=state.flags.has(key)
	btn("Già completata" if done else "Parla   /   +10 XP",64,492,300,interact.bind(key,i),true).disabled=done
	if i in [1,4,5]: btn("Allenati",383,492,218,trial.bind("Allenamento",true))
	if i==7: btn("Vai alla prova",383,492,218,begin,true)
	btn("Corridoio",64,593,240,hub)
	if i in [1,4,5]: txt("Allenamento completato · bonus già attivo" if state.bonus else "Sfida memoria   /   +15 XP e +25 Flow",634,491,586,56,19,CYAN)
	if done: txt("Missione completata  ·  "+state.flags[key],65,432,1100,44,19,GOLD)

func interact(key:String,i:int):
	if state.flags.has(key): return
	state.xp+=10
	var previous:=0
	for j in ROOMS.size():
		if state.flags.has("%d-%d"%[state.ch,j]): previous+=1
	if previous==1: state.xp+=10
	state.flags[key]="Intesa +1"
	if i in [1,4,5]:
		state.skill+=1
		state.flags[key]="Controllo +1"
	elif i==2:
		state.rival+=1
		state.flags[key]="Rivalità +1"
	else: state.bond+=1
	write_slot()
	visit(i)

func profile():
	screen("profile","DOSSIER IT–01")
	portrait(78,141,279)
	txt("GRISE    /    N° 09",419,118,800,80,49)
	txt("Livello %d      •      %d XP      •      Ranking #%d"%[1+int(state.xp/60),state.xp,maxi(1,300-int(state.xp/2)-state.wins*14)],422,222,785,58,25,CYAN)
	txt("Controllo %d     /     Intesa %d     /     Rivalità %d\nFlow iniziale %d%%  ·  Sinistro %d"%[65+state.skill,state.bond,state.rival,charge(),37 if state.ch>=4 else 32],422,295,780,92,23)
	var items:=PackedStringArray()
	for i in state.ch: items.append(BOOK.data[i].reward)
	txt("INVENTARIO    /    "+", ".join(items),422,415,741,142,20,PALE)
	btn("Corridoio",65,600,241,hub)

func charge()->int:
	return mini(100,50+state.bond*10+state.rival*5+(25 if state.bonus else 0))

func begin():
	state.stage="play"
	route()

func play_task():
	if state.ch in [1,3,4] and not state.flags.has("trial"+str(state.ch)):
		trial({1:"Gabbia",3:"Dribbling",4:"Smarcamento"}[state.ch],false)
	else: launch(false)

func lane_x(i:int)->int: return 326+314*i
func blocked()->int: return (int(clock*1.25)+state.intro+hits)%3

func trial(title:String,optional:bool):
	activity=title
	practice=optional
	hits=0
	goal=3 if title=="Gabbia" else 4
	clock=(15 if assist else 10)+(1 if not optional and state.flags.get("decision_%d_0"%state.ch,1)==0 else 0)
	sequence.clear()
	for k in 4:
		var lane:=randi_range(0,2)
		if k>0 and sequence.back()==lane: lane=(lane+1)%3
		sequence.append(lane)
	screen("trial","PROVA   /   "+title)
	txt(title.to_upper(),60,114,795,90,48)
	marker=txt("",895,123,340,65,25,GOLD)
	var instruction: String={"Smarcamento":"Segui il segnale di Isagi. Entra nello spazio indicato prima che cambi.", "Dribbling":"Supera il difensore cambiando lato. Tocca solo quando compare il verde.", "Allenamento":"Memorizza la sequenza, poi ripetila da sinistra a destra."}.get(title,"Tocca una corsia libera. Evita il rosso e cambia lato a ogni tocco.")
	txt(instruction,64,213,1120,66,23)
	for i in 3:
		box(lane_x(i)-120,302,240,158,Color("193957"))
		var b:=btn(["Sinistra","Centro","Destra"][i],lane_x(i)-120,482,240,tap_lane.bind(i),true)
		b.name="Lane"+str(i)
	var guard:=txt("CHIUSO",lane_x(blocked())-86,350,172,54,30,Color("ff7575"))
	guard.name="Guard"
	guard.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	refresh_guard()
	btn("Torna al blocco",66,603,240,abort_task)

func refresh_guard():
	var guard:Label=layer.get_node("Guard")
	guard.position.x=lane_x(blocked())-86
	if activity=="Smarcamento":
		guard.text="TAGLIA"
		guard.add_theme_color_override("font_color",CYAN)
	elif activity=="Dribbling":
		guard.text="FINTA" if fmod(clock,1.5)>0.88 else "VAI"
		guard.add_theme_color_override("font_color",GOLD if guard.text=="FINTA" else Color("69ffb7"))
		guard.position.x=554
		for j in 3:
			layer.get_node("Lane"+str(j)).text="Difensore" if j==blocked() else ["Sinistra","Centro","Destra"][j]
	elif activity=="Allenamento":
		guard.position.x=390
		guard.size.x=500
		guard.text="   ".join(sequence.map(func(k): return ["SX","C","DX"][k])) if hits==0 else "Ripeti la sequenza"
		guard.add_theme_color_override("font_color",CYAN)

func tap_lane(i:int):
	if page!="trial": return
	var bad:=i==blocked()
	if activity=="Allenamento": bad=i!=sequence[hits]
	elif activity=="Smarcamento": bad=i!=blocked()
	elif activity=="Dribbling": bad=bad or fmod(clock,1.5)>0.88
	if bad: trial_end(false); return
	hits+=1
	if hits>=goal: trial_end(true); return
	for j in 3: layer.get_node("Lane"+str(j)).disabled=i==j and activity!="Smarcamento"
	refresh_guard()

func trial_end(ok:bool):
	if ok:
		if practice:
			if not state.bonus:
				state.bonus=true
				state.xp+=15
				state.skill+=1
			write_slot()
			visit(room)
			return
		state.flags["trial"+str(state.ch)]=true
		if state.ch==1: finish(true,"Tre varchi superati"); return
		write_slot()
		launch(false)
		return
	if not practice: state.tries+=1; write_slot()
	screen("retry",activity)
	txt("Corsia chiusa",73,172,950,90,55)
	txt("Controlla il segnale prima del prossimo tocco.",76,302,944,80,26,PALE)
	btn("Riprova",74,443,230,trial.bind(activity,practice),true)
	btn("Corridoio",324,443,220,abort_task)
	if state.tries>=2 and not practice: btn("Prosegui con penalità",568,443,323,finish.bind(false,"Prova assistita"))

func launch(free:bool):
	page="pitch"
	layer.hide()
	field=FIELD.instantiate()
	field.adventure=not free
	field.standalone=free
	field.story_exit.connect(abort_task.call_deferred)
	field.story_concede.connect(confirm_concede.call_deferred)
	field.story_finish.connect(defer_finish)
	field.story_turn.connect(turn)
	add_child(field)
	if free: return
	field.level=0 if assist or state.tries>=2 else 1
	field.starting_flow=charge()
	field.boost=minf(0.13,state.skill*0.012+state.bond*0.003+(0.025 if state.flags.get("decision_%d_1"%state.ch,1)==0 else 0))
	if state.ch in [2,5]:
		field.match_mode=true
		if state.match.is_empty() or not field.match_model.restore(state.match):
			field.match_model.start(field.level,true,3 if state.ch==2 else 4)
		field.load_match_turn()
	else:
		field.sim.pair_drill=state.ch==4
		field.holder_override=1 if state.ch==4 and state.pick==1 else 0
		field.scenario=6 if state.ch==4 else ([2,8,4,5,7][state.pick] if state.ch==6 else 8)
		field.reset_scenario()

func confirm_concede():
	if not is_instance_valid(field): return
	field.ui.hide()
	screen("concede","RITIRO")
	layer.get_child(0).color=Color("081323")
	txt("Lasciare la prova?",72,180,1100,100,52)
	txt("Perderai il risultato in corso. Potrai riprovare o accettare 15 XP.",72,310,1050,100,25,PALE)
	btn("Riprendi",72,480,240,cancel_concede,true)
	btn("Conferma ritiro",335,480,265,finish.bind(false,"Ritiro dalla prova"))

func cancel_concede():
	page="pitch"
	layer.hide()
	field.ui.show()
	field.toggle_pause()

func turn(data:Dictionary):
	state.match=data
	if data.results.size()<6: write_slot()
	if data.results.size()==3:
		field.status.text="Isagi  /  Chiudono il centro. Prova ad allargare il gioco."

func defer_finish(ok:bool,detail:String):
	finish.call_deferred(ok,detail)

func remove_field():
	if is_instance_valid(field):
		for music in field.sound.music: music.stop()
		remove_child(field)
		field.queue_free()
		field=null

func abort_task():
	var free:bool=is_instance_valid(field) and field.standalone
	remove_field()
	if free: home(); return
	state.stage="hub"
	route()

func finish(ok:bool,detail:String):
	remove_field()
	state.match={}
	state.won=ok
	state.result=detail
	state.tries+=1
	state.stage="result"
	route()

func result_screen():
	screen("result",chapter().title)
	txt(state.result,68,142,1120,128,45,CYAN if state.won else GOLD)
	txt(chapter().post[0 if state.won else 1],72,294,1090,131,28)
	txt("Rin  /  Ci rivediamo alla prossima prova." if state.rival>state.bond else "Isagi  /  Ho capito il tuo movimento. Me lo segno.",72,423,1100,52,21,CYAN)
	btn("Riprova",72,495,234,begin)
	btn("Conferma   /   +%d XP"%(50 if state.won else 15),329,495,357,advance,true)

func advance():
	if state.ch>0:
		state.xp+=50 if state.won else 15
		if state.won: state.wins+=1
		state.flags["echo"+str(state.ch)]=chapter().post[0 if state.won else 1]
	state.log.append([state.ch,state.pick,state.result])
	state.result=""
	state.ch+=1
	state.part=0
	state.line=0
	state.pick=0
	state.tries=0
	state.bonus=false
	state.stage="talk"
	route()

func ending():
	screen("final","FIRMA    /    "+state.club)
	txt("MARCO   «GRISE»",64,137,1110,92,64)
	txt("N° 09    /    %s    /    %d XP    /    %d prove vinte"%( [state.club,state.xp,state.wins] ),68,263,1120,60,26,CYAN)
	var note: String="Per la squadra del sabato." if state.pick==0 else "Per chi ha contato anche il settimo."
	if state.flags.get("decision_0_0",0)==1:
		note+="    /    Ora leggo il terzino prima di ricevere."
	else:
		note+="    /    Adesso so perché Gabri urlava «Lasciala!»."
	txt(note,69,323,1115,45,22,GOLD)
	txt("Il tuo contratto è pronto. Resta una cosa da fare.\nApri il pacchetto del Secret Santa. La prossima maglia è tua.",69,366,1105,148,31)
	txt("Per Marco, da Gabri     •     Ci vediamo sabato.",69,580,1050,79,24,GOLD)
