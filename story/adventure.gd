extends Control
const Art=preload("res://story/art.gd")
const Sprites=preload("res://story/sprites.gd")
const PAPER=Art.PAPER
const BLACK=Art.BLACK
const BLUE=Art.BLUE
var printing:Tween
const UI = preload("res://interface/ego_theme.gd")
const BOOK = preload("res://story/chapter.json")
const NEL = preload("res://story/nel_clubs.json")
const MARKET = preload("res://story/nel_market.gd")
const FIELD = preload("res://gameplay/Training.tscn")
const RHYTHM = preload("res://story/minigames/rhythm.gd")
const QTE = preload("res://story/minigames/qte.gd")
const RHYTHM_MATCH = preload("res://story/minigames/rhythm_match.gd")
const RHYTHM_CHARTS = ["ch00_replay","ch01_varchi","ch02_terzo_uomo","ch03_cambi","ch04_punto_cieco","ch05_tunnel","ch06_munchen","ch06_manshine","ch06_barcha","ch06_ubers","ch06_paris","ch06_kaiser","ch07_settimo","x1_contropiede","x2_tiki_taka","x3_raffica","x4_ego_assoluto"]
# Extra tracks (V9.15): outside the story, always open in Minigiochi > Ritmo and
# in the leaderboard. Faster, only quick tap combinations (max two at once).
const RHYTHM_EXTRA = ["x1_contropiede","x2_tiki_taka","x3_raffica","x4_ego_assoluto"]
const QTE_PACKS = ["ch00_replay","ch02_terzo_uomo","ch04_punto_cieco","ch05_decisivo","ch06_kaiser"]
const HERO = preload("res://assets/ui/grise.svg")
const MENU_ART = preload("res://art/menu/sfondo_menu.webp")
var menu_backdrop:TextureRect
var menu_left:Control
var menu_right:Control
const MARKET_STEPS = ["scout","auction","offers","sign","duel"]
const DUEL_SCENARIO = 9
const VERSION = "V9.13.0"
# Story wiring of the minigames: a Rhythm warm-up, then an Ego Striker
# finisher (level index in gameplay/hero_levels.json) or the chapter's match.
# Every story trial is a Rhythm track. Chapter 06 picks the track of the
# chosen club, and the Kaiser duel has its own boss track.
const STORY_RHYTHM = {0:"ch00_replay",1:"ch01_varchi",2:"ch02_terzo_uomo",3:"ch03_cambi",4:"ch04_punto_cieco",5:"ch05_tunnel",6:"ch06_",7:"ch07_settimo"}
# Lowest level allowed in each chapter (0 Facile ... 3 World Class).
const MIN_LEVEL = [0,0,0,0,1,1,1,3]
const PASS_STARS = 2
const STAR_XP = 5
const STAR_FLOW = 2
const STAR_FLOW_MAX = 20
const HERO_MODE = preload("res://gameplay/hero_mode.gd")
const CYAN = Color("60ecff")
const GOLD = Color("ffd66b")
const PALE = Color("afc8dc")
var prefix := "user://grise_story_"
var state := {}
var page := ""
var probe_label: Label
var probe_trace: Line2D
var probe_native:=0
var probe_mouse:=0
var probe_down:=false
var probe_mouse_down:=false
var layer: Control
var field
var slow := false
var assist := false
var rhythm_level := 1
var rhythm_pick := 1
var line_label: Label
var export_busy := false

var archive := false
# Temporary QA menu, disabled in the final gift build.
const TEST_CHAPTERS_ENABLED := true
var test_mode := false
var save_error := false
var minigame: Control
var from_minigames := false
var from_hero := false
var latency_ms := 0

var score:=preload("res://story/score.gd").new()

func _ready():
	set_process_input(true)
	add_child(score)
	theme=UI.make_theme()
	var cfg := ConfigFile.new()
	if cfg.load(prefix+"prefs.cfg")==OK:
		score.enabled=cfg.get_value("play","theme",true)
		slow=cfg.get_value("play","instant",false)
		assist=cfg.get_value("play","assist",false)
		rhythm_level=clampi(int(cfg.get_value("play","rhythm_level",1)),0,RHYTHM.LEVEL_NAMES.size()-1)
		latency_ms=int(cfg.get_value("play","latency_ms",0))
	resized.connect(center)
	home()

func center():
	if is_instance_valid(layer): layer.position=(size-Vector2(1280,720))*0.5
	if is_instance_valid(menu_backdrop) and is_instance_valid(layer):
		# Cover the whole screen, keeping the head and the jersey in view.
		var k:=maxf(size.x/1672.0,size.y/941.0)
		menu_backdrop.size=Vector2(1672,941)*k
		menu_backdrop.position=-layer.position+Vector2((size.x-menu_backdrop.size.x)*0.5,(size.y-menu_backdrop.size.y)*0.2)
		# Wide phones: title and buttons hug the left edge, the tag the right one.
		var spare:=maxf(layer.position.x,0.0)
		menu_left.position.x=-spare*0.85
		menu_right.position.x=spare*0.85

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
	Art.menu_button(b,lit)
	b.pressed.connect(score.cue)
	b.pressed.connect(action)
	layer.add_child(b)
	return b

func screen(id:String,heading:String):
	var turn_page:=page=="talk" and id=="talk"
	score.arrange(id)
	page=id
	menu_backdrop=null
	line_label=null
	if is_instance_valid(layer):
		remove_child(layer)
		layer.queue_free()
	layer=Control.new()
	layer.size=Vector2(1280,720)
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	center()
	box(-2500,-1500,6200,3800,Color("05080f"))
	if id in MENU_PAGES:
		menu_chrome(heading)
	elif id!="home":
		Art.focus_lines(layer,Vector2(1500,360),70,Color(0.38,0.6,1.0,0.07))
		box(44,34,6,32,CYAN)
		txt("SATURDAY   /   09      +      "+heading,68,24,950,52,18,CYAN)
		box(44,86,1192,1,Color("304961"))
	if id not in ["home","u20_intro"]: btn("Menu",1106,17,130,home).name="MenuButton"
	if id!="pitch" and not slow and not turn_page:
		layer.modulate.a=0.25
		layer.create_tween().tween_property(layer,"modulate:a",1.0,0.16)
	if save_error: txt("Salvataggio non riuscito",740,22,295,44,16,GOLD)

# Menu pages share the title-screen voice: ink page, focus lines converging
# behind the content, one slanted title block. Story pages keep their header.
const MENU_PAGES=["settings","minigames","match_menu","hero_map","extras","sprites","confirm","test_chapters","touch_probe","rhythm_board","brief","ego","profile"]
const PAPER_EDGE=Color(0.9,0.94,1.0,0.82)

func menu_chrome(heading:String):
	Art.focus_lines(layer,Vector2(1480,330),90,Color(0.45,0.65,1.0,0.1))
	var band:=Polygon2D.new()
	band.polygon=PackedVector2Array([Vector2(-1200,8),Vector2(980,8),Vector2(962,80),Vector2(-1200,80)])
	band.color=Color(0,0,0,0.72)
	layer.add_child(band)
	var cut:=Polygon2D.new()
	cut.polygon=PackedVector2Array([Vector2(-1200,80),Vector2(962,80),Vector2(960,86),Vector2(-1200,86)])
	cut.color=BLUE
	layer.add_child(cut)
	var title:=Art.headline(txt(heading,52,12,900,66,38,Color.WHITE))
	title.name="ScreenTitle"
	title.clip_text=true
	title.autowrap_mode=TextServer.AUTOWRAP_OFF

# A manga panel: ink fill, paper-white frame, hard black offset shadow.
func panel(x,y,w,h,accent:=Color(0,0,0,0))->Panel:
	box(x+7,y+7,w,h,Color(0,0,0,0.85))
	var p:=Panel.new()
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("0a1222")
	style.border_color=PAPER_EDGE
	style.set_border_width_all(2)
	if accent.a>0:
		style.border_width_top=6
		style.border_color=PAPER_EDGE
	p.add_theme_stylebox_override("panel",style)
	layer.add_child(p)
	if accent.a>0: box(x,y,w,6,accent)
	return p

func portrait(x,y,w):
	Art.art(layer,Art.tile(Art.INK,1),x,y,w,w*1.12)

func page_art(index:int,x,y,w,h):
	return Art.art(layer,Art.tile(Art.INK,index),x,y,w,h)

func spread(index:int):
	box(36,100,1208,586,PAPER)
	page_art(index,666,108,570,570)
	box(59,122,53,6,BLUE)

func write_slot(slot:="auto"):
	if test_mode: return
	var path:=prefix+slot+".json"
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	save_error=f==null
	if save_error: return
	state.script_revision=74
	state.chapter0_revision=1
	state.chapter1_revision=1
	state.chapter2_revision=1
	state.chapter3_revision=1
	state.chapter4_revision=1
	state.chapter5_revision=1
	state.chapter6_revision=2
	state.story_revision=2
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
	var saved_flags:Variant=data.get("flags")
	var saved_club:String=str(saved_flags.get("nel_club_id","")) if saved_flags is Dictionary else ""
	var current:Dictionary=merged_scene(BOOK.data[data.ch].scenes[data.part],saved_club)
	# V9 replaces only chapter 00. Old mid-scene saves restart the current scene;
	# confirmed replies retain the selected choice and already granted stats.
	if data.ch==0 and data.get("chapter0_revision",0)<1:
		data.line=current.lines.size() if data.stage=="reply" else 0
	elif data.ch==1 and data.get("chapter1_revision",0)<1:
		# Retain confirmed choices, progression and results; restart only a rewritten scene.
		data.line=0 if data.stage=="talk" else current.lines.size()
	elif data.ch==2 and data.get("chapter2_revision",0)<1:
		data.line=0 if data.stage=="talk" else current.lines.size()
	elif data.ch==3 and data.get("chapter3_revision",0)<1:
		data.line=0 if data.stage=="talk" else current.lines.size()
	elif data.ch==4 and data.get("chapter4_revision",0)<1:
		data.line=0 if data.stage=="talk" else current.lines.size()
	elif data.ch==5 and data.get("chapter5_revision",0)<1:
		data.line=0 if data.stage=="talk" else current.lines.size()
	elif data.ch==6 and data.get("chapter6_revision",0)<2:
		data.line=0 if data.stage=="talk" else current.lines.size()
	elif data.get("script_revision",0)<74 and current.has("added_at") and data.line>=current.added_at:
		data.line+=4
	# The V9.9.9 script rewrote every scene: restart the current scene, keep progress.
	if data.get("story_revision",0)<2 and data.stage in ["talk","reply"]:
		data.stage="talk"
		data.line=0
		data.pick=0
	elif data.get("story_revision",0)<2 and data.stage in ["master","master_reply","market"]:
		data.line=current.lines.size()
	if data.line>current.lines.size(): return {}
	if data.get("stage") not in ["talk","reply","master","master_reply","market","hub","brief","play","result","final"]: return {}
	# V9.11 removed the explorable Blocco 09: old corridor saves resume at the briefing.
	if data.stage=="hub": data.stage="brief"
	if not data.get("log") is Array or not data.get("flags") is Dictionary or not data.get("match") is Dictionary: return {}
	if not current.choices.is_empty() and (data.pick<0 or data.pick>=current.choices.size()): return {}
	if data.stage in ["brief","play","result"] and data.ch not in [1,2,3,4,5,6]: return {}
	if data.stage=="final" and data.ch!=7: return {}
	if not data.has_all(["result","club","bonus","won","intro"]): return {}
	# Preserve the old scouting index and migrate the abbreviated club name.
	# A completed legacy scouting run is never forced through the new interview.
	if data.ch==6 and data.part==2 and data.stage!="talk" and not data.flags.has("nel_signed_id"):
		var club:Dictionary=NEL.data[data.pick]
		data.club=club.name
		data.flags["nel_club_id"]=club.id
	if data.stage=="market":
		if data.ch!=6 or data.part!=2 or data.line!=current.lines.size(): return {}
		var market:Variant=data.flags.get("nel_market")
		if not market is Dictionary or market.get("step") not in MARKET_STEPS or not market.get("levers") is Array: return {}
	if data.stage in ["master","master_reply"]:
		if data.ch!=6 or data.part!=2 or data.line!=current.lines.size(): return {}
		if data.stage=="master_reply":
			if not valid_master_choice(data.flags.get("nel_master_choice",-1)): return {}
			data.flags["nel_master_choice"]=int(data.flags["nel_master_choice"])
			data.flags["nel_focus"]=NEL.data[data.pick].focus[data.flags["nel_master_choice"]]
	return data

func home():
	if test_mode:
		test_chapters()
		return
	if is_instance_valid(field): remove_field()
	remove_minigame()
	from_minigames=false
	archive=false
	screen("home","THE SATURDAY EGOIST")
	var root_layer:=layer
	home_backdrop()
	layer=menu_left
	var auto:=read_slot("auto")
	var resume_btn:=menu_btn("CONTINUA",46,340,452,resume.bind("auto"),not auto.is_empty())
	resume_btn.disabled=auto.is_empty()
	resume_btn.name="Continue"
	if not auto.is_empty():
		var where:=txt("CAP. %02d"%auto.ch,330,340,120,64,16,PALE)
		where.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	menu_btn("NUOVA PARTITA",46,418,432,confirm_new,auto.is_empty()).name="NewGame"
	menu_btn("MINIGIOCHI",46,496,412,minigames).name="Minigames"
	menu_btn("IMPOSTAZIONI",46,574,392,settings).name="Settings"
	var extra:=[["Carica",resume.bind("manual"),read_slot("manual").is_empty()],["Allenamento",launch.bind(true),false],["Test capitoli" if TEST_CHAPTERS_ENABLED else "Extra",test_chapters if TEST_CHAPTERS_ENABLED else extras,false],["Test touch",touch_probe,false]]
	var x:=46
	for e in extra:
		var b:=Button.new()
		b.text=e[0]
		b.flat=true
		b.position=Vector2(x,656)
		b.size=Vector2(0,44)
		b.disabled=e[2]
		b.add_theme_font_size_override("font_size",16)
		b.add_theme_color_override("font_color",PALE)
		b.add_theme_color_override("font_hover_color",CYAN)
		b.add_theme_color_override("font_disabled_color",Color("5d6f84"))
		b.pressed.connect(score.cue)
		b.pressed.connect(e[1])
		layer.add_child(b)
		x+=int(b.get_combined_minimum_size().x)+10
	layer=root_layer
	center()

# Main menu: full-bleed key art, title block, slanted buttons and Grise tag.
func home_backdrop():
	menu_backdrop=TextureRect.new()
	menu_backdrop.texture=MENU_ART
	menu_backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	menu_backdrop.stretch_mode=TextureRect.STRETCH_SCALE
	menu_backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	menu_backdrop.name="MenuArt"
	layer.add_child(menu_backdrop)
	var root_layer:=layer
	for side in ["MenuLeft","MenuRight"]:
		var group:=Control.new()
		group.name=side
		group.size=Vector2(1280,720)
		group.mouse_filter=Control.MOUSE_FILTER_IGNORE
		root_layer.add_child(group)
		if side=="MenuLeft": menu_left=group
		else: menu_right=group
	layer=menu_left
	var shade:=Polygon2D.new()
	shade.polygon=PackedVector2Array([Vector2(-900,0),Vector2(610,0),Vector2(420,720),Vector2(-900,720)])
	shade.color=Color(0.02,0.04,0.09,0.62)
	layer.add_child(shade)
	var edge:=Line2D.new()
	edge.points=PackedVector2Array([Vector2(610,0),Vector2(420,720)])
	edge.width=2
	edge.default_color=Color(0.38,0.93,1.0,0.35)
	layer.add_child(edge)
	Art.headline(txt("THE",62,92,200,40,30,Color.WHITE))
	box(128,113,300,2,Color.WHITE)
	Art.headline(txt("SATURDAY",52,120,560,90,80,Color.WHITE))
	var ego:=Art.headline(txt("EGOIST",86,196,560,110,98,CYAN))
	ego.add_theme_color_override("font_shadow_color",Color(0.08,0.27,0.9,0.85))
	ego.add_theme_constant_override("shadow_offset_x",4)
	ego.add_theme_constant_override("shadow_offset_y",4)
	layer=menu_right
	var tag:=Art.headline(txt("GRISE",1052,258,120,50,32,Color.WHITE))
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	Art.headline(txt("/",1182,258,24,50,32,Color(1,1,1,0.7)))
	Art.headline(txt("09",1204,258,60,50,32,CYAN))
	var tick:=Line2D.new()
	tick.points=PackedVector2Array([Vector2(1250,306),Vector2(1086,306),Vector2(1040,340)])
	tick.width=2
	tick.default_color=Color(1,1,1,0.75)
	layer.add_child(tick)
	var ver:=txt("V"+str(ProjectSettings.get_setting("application/config/version")),1100,672,140,36,17,Color(1,1,1,0.85))
	ver.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	layer=root_layer

func menu_btn(words,x,y,w,action:Callable,lit:=false)->Button:
	var b:=Button.new()
	b.text=words
	b.position=Vector2(x,y)
	b.size=Vector2(w,64)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	for key in ["normal","hover","pressed","disabled","focus"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color(0.06,0.27,0.85,0.92) if lit else Color(0.05,0.09,0.17,0.82)
		if key=="hover": style.bg_color=Color(0.13,0.35,0.92,0.95)
		if key=="pressed": style.bg_color=Color(0.07,0.16,0.44,0.95)
		if key=="disabled": style.bg_color=Color(0.12,0.16,0.23,0.7)
		if key=="focus": style.draw_center=false
		style.skew=Vector2(0.22,0)
		style.border_width_left=8 if lit else 0
		style.border_width_bottom=0 if lit else 1
		style.border_color=CYAN if lit else Color(0.4,0.55,0.75,0.45)
		style.content_margin_left=28
		b.add_theme_stylebox_override(key,style)
	b.add_theme_font_size_override("font_size",30)
	b.add_theme_color_override("font_color",Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("7d8da2"))
	var font:=FontVariation.new()
	font.base_font=b.get_theme_font("font")
	font.variation_embolden=0.6
	font.variation_transform=Transform2D(Vector2(0.92,0),Vector2(-0.12,1),Vector2.ZERO)
	b.add_theme_font_override("font",font)
	b.pressed.connect(score.cue)
	b.pressed.connect(action)
	layer.add_child(b)
	return b

func touch_probe():
	screen("touch_probe","DIAGNOSTICA TOUCH  /  V"+str(ProjectSettings.get_setting("application/config/version")))
	probe_native=0
	probe_mouse=0
	probe_down=false
	probe_mouse_down=false
	txt("Trascina un dito nel riquadro. La linea deve seguire il dito.",70,104,1140,66,30)
	box(65,185,1150,415,Color("19394c"))
	probe_trace=Line2D.new()
	probe_trace.width=7
	probe_trace.default_color=CYAN
	layer.add_child(probe_trace)
	probe_label=txt("T:0   M:0   |   "+OS.get_name(),80,616,850,70,30,CYAN)
	btn("Allenamento",960,624,255,launch.bind(true),true)

func probe_event(e:InputEvent):
	var point:=Vector2.ZERO
	var pressed:=false
	var movement:=false
	if e is InputEventScreenTouch:
		probe_native+=1
		point=e.position-layer.position
		probe_down=e.pressed
		pressed=e.pressed
	elif e is InputEventScreenDrag:
		probe_native+=1
		point=e.position-layer.position
		movement=true
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		probe_mouse+=1
		point=e.position-layer.position
		probe_mouse_down=e.pressed
		pressed=e.pressed
	elif e is InputEventMouseMotion:
		probe_mouse+=1
		point=e.position-layer.position
		movement=true
	else: return
	if Rect2(65,185,1150,415).has_point(point):
		if pressed:
			probe_trace.clear_points()
			probe_trace.add_point(point)
		elif movement and (probe_down or probe_mouse_down):
			if probe_trace.get_point_count()==0 or probe_trace.get_point_position(probe_trace.get_point_count()-1).distance_to(point)>2.0:
				probe_trace.add_point(point)
	probe_label.text="T:%d   M:%d   |   %s   |   %s"%[probe_native,probe_mouse,OS.get_name(),e.get_class()]

func settings():
	screen("settings","IMPOSTAZIONI")
	var rows:=[
		["Testo istantaneo","Le battute compaiono subito, senza effetto macchina da scrivere.","OptInstant",slow,option.bind(true)],
		["Difficoltà assistita","Più tempo nelle prove e QTE più lenti. Vale anche per le partite nuove.","OptAssist",assist,option.bind(false)],
		["Musica della storia","Tema di sottofondo nei dialoghi e nei menu.","OptMusic",score.enabled,toggle_theme],
	]
	for i in rows.size():
		var y:=112+i*104
		panel(64,y,1152,88)
		Art.headline(txt(rows[i][0],92,y+8,700,40,26,Color.WHITE))
		txt(rows[i][1],92,y+46,820,32,17,PALE)
		var on:bool=rows[i][3]
		btn("Attivo" if on else "Spento",1000,y+17,180,rows[i][4],on).name=rows[i][2]
	var y:=112+3*104
	panel(64,y,1152,88)
	Art.headline(txt("Ritardo audio",92,y+8,700,40,26,Color.WHITE))
	txt("Se le note del Ritmo arrivano dopo il suono, alza il valore.",92,y+46,820,32,17,PALE)
	btn("−",900,y+17,70,set_latency.bind(-10)).name="OptLatencyDown"
	var value:=txt("%+d ms"%latency_ms,976,y+17,128,54,22,Color.WHITE)
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	value.name="OptLatency"
	btn("+",1110,y+17,70,set_latency.bind(10)).name="OptLatencyUp"
	y+=104
	panel(64,y,1152,88)
	Art.headline(txt("Livello del Ritmo",92,y+8,700,40,26,Color.WHITE))
	txt("Vale per i minigiochi. Nella storia alcuni capitoli hanno un livello minimo.",92,y+46,820,32,17,PALE)
	btn(RHYTHM.LEVEL_NAMES[rhythm_level],1000,y+17,180,set_rhythm_level).name="OptLevel"
	txt("Volume e audio della partita: menu di pausa in allenamento.",64,650,1152,40,16,PALE)

func set_latency(step:int):
	latency_ms=clampi(latency_ms+step,-200,200)
	save_options()

func set_rhythm_level():
	rhythm_level=(rhythm_level+1)%RHYTHM.LEVEL_NAMES.size()
	save_options()

func toggle_theme():
	score.enabled=not score.enabled
	save_options()

func option(text_mode:bool):
	if text_mode: slow=not slow
	else: assist=not assist
	save_options()

func save_options():
	save_prefs()
	settings()

func save_prefs():
	var cfg:=ConfigFile.new()
	cfg.set_value("play","theme",score.enabled)
	cfg.set_value("play","instant",slow)
	cfg.set_value("play","assist",assist)
	cfg.set_value("play","latency_ms",latency_ms)
	cfg.set_value("play","rhythm_level",rhythm_level)
	save_error=cfg.save(prefix+"prefs.cfg")!=OK

# Minigame test area: each minigame alone, outside the story and its saves.
func minigame_data(kind:String,id:String)->Dictionary:
	var folder:="charts" if kind=="rhythm" else "qte"
	var res=load("res://story/minigames/%s/%s.json"%[folder,id])
	return res.data if res is JSON and res.data is Dictionary else {}

func minigame_best(id:String)->int:
	var cfg:=ConfigFile.new()
	if cfg.load(prefix+"minigames.cfg")!=OK: return 0
	return int(cfg.get_value("best",id,0))

func record_minigame(id:String,_ok:bool,stars:int,_stats:Dictionary):
	if test_mode or stars<=minigame_best(id): return
	var cfg:=ConfigFile.new()
	cfg.load(prefix+"minigames.cfg")
	cfg.set_value("best",id,stars)
	cfg.save(prefix+"minigames.cfg")

func remove_minigame():
	if is_instance_valid(minigame):
		minigame.get_parent().remove_child(minigame)
		minigame.queue_free()
	minigame=null

func stars_text(id:String)->String:
	var n:=minigame_best(id)
	return "   "+"★".repeat(n)+"☆".repeat(3-n)

func minigames():
	remove_field()
	remove_minigame()
	from_minigames=false
	screen("minigames","MINIGIOCHI")
	txt("Ogni minigioco da solo: storia e salvataggi della campagna non cambiano.",64,96,1150,34,19,PALE)
	from_hero=false
	var columns:=[["Tiro disegnato","Carriera a livelli. Disegna la linea, la palla la segue.",CYAN],["Ritmo","Tre colonne in verticale. Tocca la fascia quando arriva la nota.",GOLD],["QTE","Il tempo rallenta: scegli prima che scada.",CYAN]]
	for c in 3:
		var x:int=64+c*390
		panel(x,140,370,440,columns[c][2])
		Art.headline(txt(columns[c][0],x+18,154,340,44,30,columns[c][2]))
		txt(columns[c][1],x+18,198,336,52,16,PALE)
	var striker:=HERO_MODE.new()
	btn("Ego Striker   %d/%d ★"%[striker.total_stars(),striker.levels().size()*3],82,262,334,hero_map,true).name="Hero"
	btn("Allenamento libero",82,328,334,play_shot).name="Shot"
	txt("Scenari liberi: scegli dal menu di pausa.",82,390,334,44,16,PALE)
	rhythm_pick=clampi(rhythm_pick,0,RHYTHM_CHARTS.size()-1)
	var pick_id:String=RHYTHM_CHARTS[rhythm_pick]
	var pick_data:=minigame_data("rhythm",pick_id)
	btn("◀",472,256,62,shift_rhythm_pick.bind(-1)).name="RhythmPrev"
	btn("▶",744,256,62,shift_rhythm_pick.bind(1)).name="RhythmNext"
	var track:=txt(str(pick_data.get("title","?")).replace("Cap. ",""),540,256,198,54,17)
	track.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	track.name="RhythmTrack"
	btn("Gioca"+stars_text(pick_id),472,320,334,start_minigame.bind("rhythm",pick_id),true).name="RhythmPlay"
	var earned:=0
	for id in RHYTHM_CHARTS: earned+=minigame_best(id)
	var record:=board_best(pick_id,rhythm_level)
	var where:="Traccia %d di %d"%[rhythm_pick+1,RHYTHM_CHARTS.size()-RHYTHM_EXTRA.size()]
	if pick_id in RHYTHM_EXTRA: where="EXTRA %d di %d"%[RHYTHM_EXTRA.find(pick_id)+1,RHYTHM_EXTRA.size()]
	txt("%s   ·   record %s"%[where,RHYTHM.format_points(record) if record>0 else "—"],472,378,334,36,15,GOLD if pick_id in RHYTHM_EXTRA else PALE)
	btn("Classifica   %d/%d ★"%[earned,RHYTHM_CHARTS.size()*3],472,418,334,rhythm_board.bind(rhythm_pick,rhythm_level)).name="RhythmBoard"
	btn("Livello   "+RHYTHM.LEVEL_NAMES[rhythm_level],472,482,334,cycle_rhythm_level).name="RhythmLevel"
	txt(["Più tempo, meno note, 8 errori concessi.","5 errori di fila = duello perso.","Finestre strette, note più fitte.","Note velocissime, 3 errori di fila."][rhythm_level],472,540,334,36,15,PALE)
	for i in QTE_PACKS.size():
		var data:=minigame_data("qte",QTE_PACKS[i])
		btn(str(data.get("title","?")).replace("Cap. ","")+stars_text(QTE_PACKS[i]),862,252+i*62,334,start_minigame.bind("qte",QTE_PACKS[i]),i==3).name="Qte"+str(i)
	txt("Ritardo audio  %+d ms"%latency_ms,64,604,260,50,19)
	btn("−",300,602,62,shift_latency.bind(-10)).name="LatencyDown"
	btn("+",372,602,62,shift_latency.bind(10)).name="LatencyUp"
	btn("QTE assistito   "+("sì" if assist else "no"),462,602,300,toggle_minigame_assist).name="Assist"
	btn("Partita a ritmo",886,602,330,match_menu,true).name="RhythmMatch"
	txt("Se le note sembrano in ritardo rispetto al suono, alza il ritardo audio.",64,660,800,36,15,PALE)

# Personal Rhythm leaderboard: best runs per track and level, from the same
# file the end panel writes (minigames.cfg, section "scores").
func board_runs(id:String,level:int)->Array:
	var cfg:=ConfigFile.new()
	if cfg.load(prefix+"minigames.cfg")!=OK: return []
	var runs=cfg.get_value("scores","%s_%d"%[id,level],[])
	return runs if runs is Array else []

func board_best(id:String,level:int)->int:
	var runs:=board_runs(id,level)
	return int(runs[0].get("score",0)) if not runs.is_empty() and runs[0] is Dictionary else 0

func rhythm_board(pick:int=-1,level:int=-1):
	remove_minigame()
	pick=posmod(rhythm_pick if pick<0 else pick,RHYTHM_CHARTS.size())
	level=clampi(rhythm_level if level<0 else level,0,RHYTHM.LEVEL_NAMES.size()-1)
	screen("rhythm_board","CLASSIFICA RITMO")
	var earned:=0
	for id in RHYTHM_CHARTS: earned+=minigame_best(id)
	var sum:=txt("%d / %d ★"%[earned,RHYTHM_CHARTS.size()*3],820,24,270,44,24,GOLD)
	sum.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	# Track list: best score at the selected level beside each title.
	var dy:=mini(44,floori(580.0/RHYTHM_CHARTS.size()))
	for i in RHYTHM_CHARTS.size():
		var id:String=RHYTHM_CHARTS[i]
		var title:=str(minigame_data("rhythm",id).get("title","?")).replace("Cap. ","")
		var b:=btn(title,48,100+i*dy,420,rhythm_board.bind(i,level),i==pick)
		b.size.y=dy-4
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",15 if dy>=40 else 13)
		b.name="BoardTrack%d"%i
		if id in RHYTHM_EXTRA: b.add_theme_color_override("font_color",GOLD)
		var best:=board_best(id,level)
		var right:=txt(RHYTHM.format_points(best) if best>0 else "—",300,100+i*dy,152,dy-4,15 if dy>=40 else 13,GOLD if best>0 else Color("6d7d92"))
		right.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var id:String=RHYTHM_CHARTS[pick]
	var data:=minigame_data("rhythm",id)
	panel(500,100,732,566,GOLD)
	Art.headline(txt(str(data.get("title","?")),526,118,520,50,30,Color.WHITE))
	var stars:=txt("★".repeat(minigame_best(id))+"☆".repeat(3-minigame_best(id)),1050,118,160,50,28,GOLD)
	stars.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for k in RHYTHM.LEVEL_NAMES.size():
		btn(RHYTHM.LEVEL_NAMES[k],526+k*172,178,160,rhythm_board.bind(pick,k),k==level).name="BoardLevel%d"%k
	var runs:=board_runs(id,level)
	var cols:=[[530,"#"],[580,"Punti"],[760,"Precisione"],[900,"Combo"],[1000,"Stelle"],[1100,"Data"]]
	for c in cols: txt(c[1],c[0],250,150,30,15,PALE)
	box(526,282,680,2,PAPER_EDGE)
	if runs.is_empty():
		Art.headline(txt("Ancora nessuna partita a livello "+RHYTHM.LEVEL_NAMES[level]+".",530,330,660,44,24,Color.WHITE))
		txt("Gioca la traccia: le 5 partite migliori entrano qui, con il record in evidenza.",530,376,660,60,18,PALE)
	for k in runs.size():
		var e:Dictionary=runs[k] if runs[k] is Dictionary else {}
		var y:=292+k*58
		var color:=GOLD if k==0 else Color.WHITE
		if k==0: box(520,y,692,52,Color(1.0,0.84,0.42,0.1))
		var rank:=Art.headline(txt(str(k+1),530,y,44,52,28,color))
		rank.name="BoardRank%d"%k
		Art.headline(txt(RHYTHM.format_points(int(e.get("score",0))),580,y,180,52,26,color))
		txt("%d%%"%roundi(float(e.get("acc",0))*100.0),760,y,130,52,20,Color.WHITE)
		txt(str(int(e.get("combo",0))),900,y,90,52,20,Color.WHITE)
		txt("★".repeat(int(e.get("stars",0))),1000,y,100,52,20,GOLD)
		var date:=str(e.get("date",""))
		txt(date.substr(8,2)+"/"+date.substr(5,2) if date.length()>=10 else date,1100,y,100,52,17,PALE)
	btn("Gioca a livello "+RHYTHM.LEVEL_NAMES[level],526,592,380,play_from_board.bind(pick,level),true).name="BoardPlay"
	btn("Minigiochi",926,592,280,minigames).name="BoardBack"

var from_board:=false

func play_from_board(pick:int,level:int):
	rhythm_pick=pick
	rhythm_level=level
	save_prefs()
	start_minigame("rhythm",RHYTHM_CHARTS[pick])
	from_board=true

# Rhythm match (experimental): a chart played as a match, menu only.
func match_list()->Array:
	var res=load("res://story/minigames/matches.json")
	return res.data.get("matches",[]) if res is JSON and res.data is Dictionary else []

func match_menu():
	remove_field()
	remove_minigame()
	screen("match_menu","PARTITA A RITMO")
	txt("Prova sperimentale. Il brano è una partita: ogni frase è un'azione, in attacco o in difesa.",64,96,1150,40,22,PALE)
	var rules:=["ATTACCO  ·  chiudi l'azione con l'85% di precisione = GOL.","DIFESA  ·  sotto il 70% segnano loro.","Difesa quasi perfetta = CONTROPIEDE.   In FLOW senza errori = gol sicuro.","Pareggio = RIGORI: solo il PERFETTO segna.   Per passare devi vincere."]
	for i in rules.size():
		txt(rules[i],64,140+i*32,1150,30,18,Color.WHITE if i<3 else GOLD)
	var all:=match_list()
	for i in all.size():
		var x:int=64+i*290
		panel(x,290,272,270,GOLD)
		Art.headline(txt(str(all[i].title),x+14,302,248,44,22,GOLD))
		txt(str(all[i].get("intro","")),x+14,348,248,110,16,PALE)
		btn("Gioca"+stars_text(str(all[i].id)),x+14,486,244,start_match.bind(i),i==0).name="Match"+str(i)
	btn("Livello   ·   "+RHYTHM.LEVEL_NAMES[rhythm_level],64,596,338,cycle_match_level).name="MatchLevel"
	btn("Minigiochi",885,648,330,minigames)

func cycle_match_level():
	rhythm_level=(rhythm_level+1)%RHYTHM.LEVEL_NAMES.size()
	save_prefs()
	match_menu()

func start_match(index:int):
	var info:Dictionary=match_list()[index]
	var data:=minigame_data("rhythm",str(info.chart))
	if data.is_empty(): return
	screen("minigame",str(info.title).to_upper())
	score.silence()
	var node=RHYTHM_MATCH.new()
	node.setup_match(info,data,latency_ms,rhythm_level)
	node.name="Minigame"
	var id:=str(info.id)
	node.finished.connect(func(ok,stars,stats): if ok: record_minigame(id,ok,stars,stats))
	node.exit_requested.connect(match_menu.call_deferred)
	minigame=node
	layer.add_child(node)

func shift_latency(step:int):
	latency_ms=clampi(latency_ms+step,-200,200)
	save_prefs()
	minigames()

func shift_rhythm_pick(step:int):
	rhythm_pick=posmod(rhythm_pick+step,RHYTHM_CHARTS.size())
	minigames()

func cycle_rhythm_level():
	rhythm_level=(rhythm_level+1)%RHYTHM.LEVEL_NAMES.size()
	save_prefs()
	minigames()

func toggle_minigame_assist():
	assist=not assist
	save_prefs()
	minigames()

func hero_map():
	remove_field()
	remove_minigame()
	from_hero=false
	screen("hero_map","EGO STRIKER")
	var striker:=HERO_MODE.new()
	txt(str(striker.data.get("chapter",""))+"   ·   %d / %d ★"%[striker.total_stars(),striker.levels().size()*3],64,96,1150,40,22,PALE)
	var all:=striker.levels()
	for i in all.size():
		var x:int=48+(i%6)*200
		var y:int=170+(i/6)*210
		var open:=striker.unlocked(i)
		var n:=striker.stars(str(all[i].id))
		panel(x,y,188,180,GOLD if n==3 else (CYAN if open else Color("2a3d52")))
		txt("%02d"%(i+1),x+14,y+14,80,40,30,CYAN if open else Color("4c6178"))
		txt(str(all[i].title),x+12,y+56,170,50,17,Color.WHITE if open else Color("4c6178"))
		txt("★".repeat(n)+"☆".repeat(3-n),x+14,y+102,170,30,24,GOLD)
		if open: btn("Gioca",x+12,y+126,164,play_hero.bind(i),n==0).name="HeroLevel"+str(i)
		else: txt("Bloccato",x+12,y+130,164,40,17,Color("4c6178"))
	btn("Minigiochi",885,648,330,minigames)

func play_hero(index:int):
	launch(true)
	from_minigames=true
	from_hero=true
	field.enable_hero()
	field.hero_load_level(index)

func play_shot():
	launch(true)
	from_minigames=true

func start_minigame(kind:String,id:String):
	var data:=minigame_data(kind,id)
	if data.is_empty(): return
	screen("minigame",str(data.get("title","MINIGIOCO")).to_upper())
	score.silence()
	var node:Control
	if kind=="rhythm":
		node=RHYTHM.new()
		node.setup(data,false,latency_ms,rhythm_level)
		node.board_path=prefix+"minigames.cfg"
	else:
		node=QTE.new()
		node.setup(data,assist)
	node.name="Minigame"
	node.finished.connect(func(ok,stars,stats): record_minigame(id,ok,stars,stats))
	node.exit_requested.connect(minigame_exit.call_deferred)
	from_board=false
	minigame=node
	layer.add_child(node)

func minigame_exit():
	if from_board: rhythm_board(rhythm_pick,rhythm_level)
	else: minigames()

func confirm_new():
	if read_slot("auto").is_empty(): fresh(); return
	screen("confirm","NUOVA PARTITA")
	txt("Ricominciare dall’invito?",65,190,1150,80,50)
	txt("Sostituirai il salvataggio automatico. Quello manuale rimarrà disponibile.",68,292,960,90,25,PALE)
	btn("Annulla",68,410,250,home)
	btn("Ricomincia",332,410,250,fresh,true)

func initial_state()->Dictionary:
	return {"version":1,"part":0,"ch":0,"line":0,"stage":"talk","xp":0,"bond":0,"rival":0,"skill":0,"wins":0,"pick":0,"tries":0,"log":[],"flags":{},"match":{},"result":"","club":"","bonus":false,"won":false,"intro":0}

func fresh():
	test_mode=false
	state=initial_state()
	route()

func test_chapters():
	if not TEST_CHAPTERS_ENABLED:
		home()
		return
	remove_field()
	test_mode=false
	archive=false
	state=read_slot("auto")
	screen("test_chapters","TEST CAPITOLI   /   "+VERSION)
	txt("Seleziona un capitolo senza avanzare nella storia.",64,100,1150,40,23,PALE)
	for i in 7:
		var y:int=145+i*64
		box(64,y,1152,60,Color("14263c"))
		txt("%02d   /   %s"%[i,BOOK.data[i].title],78,y,548,60,23)
		btn("Capitolo completo",635,y+3,275,start_test_chapter.bind(i,false),true)
		btn("Solo selezione" if i==6 else "Solo prova",925,y+3,275,start_test_chapter.bind(i,true)).disabled=i==0
	txt("Modalità temporanea: i salvataggi della campagna non vengono modificati.",65,598,1150,38,19,GOLD)
	btn("Archivio e sprite",65,648,330,extras)
	btn("Menu principale",885,648,330,home)

func start_test_chapter(i:int,direct:bool=false):
	if not TEST_CHAPTERS_ENABLED or i<0 or i>6: return
	remove_field()
	test_mode=true
	archive=false
	state=initial_state()
	state.ch=i
	if direct and i>0:
		state.part=2
		state.line=chapter().scenes[2].lines.size()
		state.stage="talk" if i==6 else "play"
	route()

func resume(slot:String):
	test_mode=false
	state=read_slot(slot)
	if state.is_empty(): home(); return
	route()

func chapter()->Dictionary:
	return BOOK.data[state.ch]

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and not archive and not state.is_empty() and page not in ["home","extras","settings","confirm","test_chapters","sprites","touch_probe","minigames","minigame","match_menu"]:
		write_slot()

func route():
	write_slot()
	match state.stage:
		"talk","reply": dialogue()
		"master","master_reply": master_dialogue()
		"market": market_screen()
		"brief": briefing()
		"play": play_task()
		"result": result_screen()
		"final":
			if state.ch==7 and not state.flags.get("rhythm7",false) and not state.flags.get("signed",false): story_rhythm()
			else: ending()

func extras():
	screen("extras","ARCHIVIO   /   DIALOGHI")
	var data:=read_slot("auto")
	for i in BOOK.data.size():
		var locked:bool=data.is_empty() or i>data.ch
		btn("%02d    /    "%i+("Bloccato" if locked else BOOK.data[i].title),70+(i%2)*573,146+int(i/2)*94,545,read_chapter.bind(i)).disabled=locked
	txt("Rileggi gli episodi sbloccati senza cambiare il salvataggio.",74,560,1100,70,23,PALE)
	btn("Libreria sprite  /  Anteprima",74,635,450,sprite_gallery.bind(0,0,false,0),true)

# Asset preview, independent of campaign state and saves.
func sprite_gallery(character_index:int=0,pose_index:int=0,group:bool=false,background_index:int=0):
	var roster:=Sprites.roster()
	character_index=posmod(character_index,roster.size())
	var character:String=roster[character_index]
	var poses:=Sprites.poses(character)
	pose_index=posmod(pose_index,poses.size())
	background_index=posmod(background_index,4)
	var pose:String=poses[pose_index]
	var record:Dictionary=Sprites.BOOK.data.characters[character]
	var expression:String=record.poses[pose].label
	screen("sprites","LIBRERIA SPRITE  /  100 POSE")
	var actors:Array=[{"character":character,"pose":pose,"x":0.50,"scale":1.0,"active":true}]
	if group:
		actors=[
			{"character":"isagi" if character!="isagi" else "rin","pose":"neutral","x":0.20,"scale":0.96,"active":false},
			{"character":character,"pose":pose,"x":0.50,"scale":1.0,"active":true},
			{"character":"grise" if character!="grise" and character!="isagi" else "bachira","pose":"neutral","x":0.80,"scale":0.96,"active":false}
		]
	var backgrounds:Array[String]=["res://art/backgrounds/ch00/sala.webp","res://art/backgrounds/ch00/campetto.webp","res://art/backgrounds/ch00/cancello.webp","res://art/backgrounds/ch00/esterno.webp"]
	var bg:Texture2D=load(backgrounds[background_index])
	Sprites.compose(layer,bg,Rect2(40,98,1200,520),actors)
	box(40,499,1200,119,Color(0.025,0.06,0.12,0.83))
	box(40,499,1200,2,CYAN)
	box(60,473,315,38,Color("15509a"))
	txt(record.display_name.to_upper(),72,473,290,38,20,Color.WHITE)
	txt("Espressione: "+expression+"   •   %d / %d"%[pose_index+1,poses.size()],65,516,1148,44,26,Color.WHITE)
	txt("Anteprima tecnica: lo sfondo non cambia quando cambia la posa.",65,560,1148,44,18,PALE)
	btn("Personaggio  < ",40,640,185,sprite_gallery.bind(character_index-1,0,group,background_index))
	btn("Personaggio  >",233,640,185,sprite_gallery.bind(character_index+1,0,group,background_index))
	btn("Posa  <",426,640,138,sprite_gallery.bind(character_index,pose_index-1,group,background_index))
	btn("Posa  >",572,640,138,sprite_gallery.bind(character_index,pose_index+1,group,background_index),true)
	btn("Singolo" if group else "Gruppo",718,640,150,sprite_gallery.bind(character_index,pose_index,not group,background_index))
	btn("Sfondo",876,640,165,sprite_gallery.bind(character_index,pose_index,group,background_index+1))
	btn("Archivio",1049,640,191,extras)

func read_chapter(i:int):
	archive=true
	state=read_slot("auto")
	state.ch=i
	state.part=0
	state.line=0
	state.stage="talk"
	dialogue()

func current_scene()->Dictionary:
	return merged_scene(chapter().scenes[state.part],str(state.flags.get("nel_club_id","")))

# Chapter 07 reacts to the club chosen in chapter 06: extra lines are inserted
# at club_at and the final reply gets the club's own closing beat.
static func merged_scene(raw:Dictionary,club_id:String)->Dictionary:
	if club_id.is_empty() or not raw.has("club_lines") or not raw.club_lines.has(club_id): return raw
	var scene:Dictionary=raw.duplicate(true)
	var at:int=int(raw.club_at)
	var extra:Array=raw.club_lines[club_id]
	for k in extra.size():
		var narration:bool=extra[k][0]=="FUORI CAMPO"
		scene.lines.insert(at+k,extra[k].duplicate())
		for key in ["portrait","faces","panels","vn","shots"]:
			if not scene.has(key): continue
			var value:Variant=raw[key][mini(at,raw[key].size()-1)]
			if narration:
				value="" if key=="portrait" else (-1 if key=="faces" else (null if key=="vn" else value))
			scene[key].insert(at+k,value.duplicate(true) if value is Array or value is Dictionary else value)
	if raw.has("club_reply") and raw.club_reply.has(club_id):
		for k in scene.reply.size(): scene.reply[k]=str(scene.reply[k])+" "+str(raw.club_reply[club_id])
	return scene


# Every beat resolves to a real, local texture. Do not display another
# character's face when a bespoke portrait is absent.
func dialogue_picture(c:Dictionary,speaker:String,deciding:bool,answer:bool,photo:Texture2D)->Texture2D:
	var scene_file:String=c.get("insert","")
	if answer:
		if not scene_file.is_empty() and ResourceLoader.exists(scene_file,"Texture2D"): return load(scene_file)
		return Art.tile(Art.INK,Art.PANELS[state.ch][state.part])
	if state.ch==0 and state.part==2 and (speaker=="EGO" or deciding): return Art.GATE
	if deciding: return photo
	var portraits:Array=c.get("portrait",[])
	if state.line<portraits.size():
		var file:String=portraits[state.line]
		if not file.is_empty() and ResourceLoader.exists(file,"Texture2D"): return load(file)
	var faces:Array=c.get("faces",[])
	var face:int=int(faces[state.line]) if state.line<faces.size() else -1
	if speaker.begins_with("GRISE"):
		return Art.tile(Art.VOICES,face if face in [0,1,2,3] else 0)
	if speaker=="SAMI": return Art.tile(Art.VOICES,face if face in [4,5] else 5)
	if speaker=="NICO": return Art.tile(Art.VOICES,face if face in [6,7] else 7)
	if speaker=="EGO": return Art.tile(Art.VOICES,8)
	if speaker=="ISAGI": return preload("res://assets/ui/isagi.svg")
	if speaker=="RIN" or speaker=="ANRI": return photo
	if not scene_file.is_empty() and ResourceLoader.exists(scene_file,"Texture2D"): return load(scene_file)
	return photo

func show_vignette(texture:Texture2D):
	if layer.has_node("VignetteZoom"): return
	var overlay:=Control.new()
	overlay.name="VignetteZoom"
	overlay.size=Vector2(1280,720)
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	layer.add_child(overlay)
	var shade:=ColorRect.new()
	shade.size=overlay.size
	shade.color=Color("050a12")
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	var full:=Art.art(overlay,texture,16,12,1248,624)
	full.name="PanelArt"
	full.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if int(state.get("ch",0))>=6:
		ink(full)
	if state.get("ch")==6:
		if texture.resource_path.ends_with("01_cinque_schermi.webp"): screen_crests(full)
		if texture.resource_path.ends_with("04_noa.webp"): noa_crest(full)
		if page=="master":
			full.position=Vector2(88,10)
			full.size=Vector2(1104,621)
			interview_frame(overlay,full)
	var close:=Button.new()
	close.position=Vector2(455,648)
	close.size=Vector2(370,56)
	close.text="CHIUDI  ×"
	Art.button(close,true)
	close.pressed.connect(overlay.queue_free)
	overlay.add_child(close)

# The prologue uses individual cinematic panels, indexed by narrative beat.
func hybrid_panel_paths()->Array:
	if state.ch==0: return Art.CH00_PANELS
	if state.ch==1: return Art.CH01_PANELS
	if state.ch==2: return Art.CH02_PANELS
	if state.ch==3: return Art.CH03_PANELS
	return Art.CH04_PANELS

func chapter0_panel(c:Dictionary,deciding:bool,answer:bool)->int:
	if answer: return int(c.reply_panels[state.pick])
	if deciding: return int(c.choice_panel)
	return int(c.panels[state.line])

# A VN beat has a fixed background and independently staged transparent sprites.
# A null beat is a cinematic narrative illustration.
func chapter0_vn(c:Dictionary,deciding:bool,answer:bool):
	if deciding or answer or not c.has("vn"): return null
	return c.vn[state.line]

# Chapter 05 dedicated assets may be supplied independently of the dialogue data.
func chapter5_texture(path:String,fallback:String)->Texture2D:
	if ResourceLoader.exists(path,"Texture2D"): return load(path)
	return Art.place(fallback)

# A beat may name a fallback: another local file or a place tile, used until
# the dedicated background exists.
func vn_background(beat_data:Dictionary)->Texture2D:
	if state.ch==5: return chapter5_texture(beat_data.background,beat_data.get("fallback","stadio"))
	if beat_data.has("fallback"): return staged_texture(beat_data.background,beat_data.fallback)
	return load(beat_data.background)

func staged_texture(path:String,fallback:String)->Texture2D:
	if ResourceLoader.exists(path,"Texture2D"): return load(path)
	if fallback.begins_with("res://") and ResourceLoader.exists(fallback,"Texture2D"): return load(fallback)
	return Art.place(fallback.get_file().get_basename())

func chapter0_dialogue(c:Dictionary,deciding:bool,answer:bool):
	var index:=int(c.shots[mini(state.line,c.shots.size()-1)]) if state.ch==6 else chapter0_panel(c,deciding,answer)
	var primary:Texture2D
	if state.ch==6:
		primary=shot_texture(index)
	elif state.ch==5:
		var files:Array=["01_tunnel.webp","02_controllo.webp","03_stadio.webp"]
		primary=chapter5_texture("res://art/ch05/"+files[index-1],c.bg)
	elif state.ch==7:
		primary=chapter7_panel(index)
	else:
		primary=load(hybrid_panel_paths()[index-1])
	var beat_data=nel_beat(c,deciding,answer) if state.ch==6 else chapter0_vn(c,deciding,answer)
	var spoken:bool=beat_data!=null
	var area:=Rect2(36,94,1208,612)
	box(36,94,1208,612,Color("03070c"))
	if spoken:
		var background:Texture2D=vn_background(beat_data)
		var stage:=Sprites.compose(layer,background,area,beat_data.actors)
		if state.ch>=6: monochrome_stage(stage)
	else:
		var picture:=Art.art(layer,primary,36,94,1208,612)
		picture.name="DialoguePicture"
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if state.ch>=6: ink(picture)
		if state.ch==6:
			if index==1: screen_crests(picture)
			if index==4: noa_crest(picture)
	if not spoken or state.ch==6:
		btn("VIGNETTA  +",908,17,180,show_vignette.bind(primary)).name="PanelZoom"
	# Transparent caption overlays the image itself, leaving faces unobstructed.
	var caption:=box(48,533,1184,163,Color(0.025,0.055,0.10,0.86))
	caption.name="DialogueOverlay"
	box(48,533,1184,2,CYAN)
	if deciding:
		txt("LA TUA SCELTA   /   "+c.name.to_upper(),66,543,1148,36,19,CYAN)
		var count:int=c.choices.size()
		var width:float=(1148.0-12.0*(count-1))/count
		for i in count:
			btn(c.choices[i],66+i*(width+12),595,width,choose.bind(i),i==0)
		txt("SCENA %d / 3"%(state.part+1),66,655,1100,30,15,PALE)
		return
	var entry:Array=c.lines[state.line] if not answer else ["ESITO",c.reply[state.pick]]
	var speaker:String="GRISE" if state.ch==6 and answer else entry[0]
	if spoken:
		box(65,506,325,39,Color("143f74"))
		box(65,506,5,39,CYAN)
		Art.headline(txt(speaker,82,506,300,39,22,Color.WHITE))
	else:
		txt(speaker,66,539,1148,32,20,CYAN)
	line_label=txt(entry[1],66,553 if spoken else 574,1148,68,25,Color("f1f5fb"))
	line_label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	var caption_font:=25
	while line_label.get_minimum_size().y>64.0 and caption_font>20:
		caption_font-=1
		line_label.add_theme_font_size_override("font_size",caption_font)
	line_label.size=Vector2(1148,68)
	var recall:=recall_text(c,answer)
	if recall!="":
		txt("GRISE  /  "+recall,66,645,710,48,17,PALE).name="Recall"
	else:
		txt(("DIALOGO" if spoken else "INTERMEZZO")+"  •  SCENA %d / 3"%(state.part+1),66,650,700,34,14,PALE)
	if not slow:
		line_label.visible_ratio=0
		printing=line_label.create_tween()
		printing.tween_property(line_label,"visible_ratio",1.0,entry[1].length()*0.017)
	btn("Indietro",789,641,132,back_line).disabled=state.line==0 or answer
	btn("Alla scelta" if not c.choices.is_empty() else "Alla fine",930,641,144,skip_lines).disabled=answer or (c.choices.is_empty() and state.line>=c.lines.size()-1)
	btn("Avanti   →",1083,641,149,next_line,true)

const NEL_SHOTS=["01_cinque_schermi","02_kaiser","03_kaiser_impact","04_noa","05_confronto","06_provino","07_anri_club","08_fermo_immagine","09_ego_scelta","10_noa_grise"]
# Planned chapter 06 panels shown in place of the missing file until it exists.
const NEL_SHOT_FALLBACK={7:1,8:3,9:1,10:4}
# Chapter 07 panels, by narrative beat, with an existing panel as a placeholder.
const CH07_PANELS=["01_ufficio","02_video_sette","03_armadietto","04_ci_sono","05_sette_matita","06_firma"]
const CH07_FALLBACK=["res://art/ch00/10_ego_monitor.webp","res://art/ch00/02_sette_gol.webp","res://art/ch00/04_notifica.webp","res://art/ch07/03_armadietto.webp","res://art/ch00/07_decisione.webp","res://art/ch00/07_decisione.webp"]
# Dedicated NEL backgrounds, with the chapter 02 rooms as placeholders.
const NEL_ROOMS={"sala":["res://art/backgrounds/ch06/sala_nel.webp","res://art/backgrounds/ch02/sala_video.webp"],"campo":["res://art/backgrounds/ch06/campo_nel.webp","res://art/backgrounds/ch02/campo.webp"]}
const NEL_INTERVIEW_ROOM="res://art/backgrounds/ch06/colloquio.webp"

func chapter7_panel(number:int)->Texture2D:
	var path:String="res://art/ch07/"+CH07_PANELS[number-1]+".webp"
	if ResourceLoader.exists(path,"Texture2D"): return load(path)
	return load(CH07_FALLBACK[number-1])

func ink(item:CanvasItem):
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://story/ink.gdshader")
	item.material=mat

func shot_texture(number:int)->Texture2D:
	var path:String="res://art/ch06/"+NEL_SHOTS[number-1]+".webp"
	if not ResourceLoader.exists(path,"Texture2D") and NEL_SHOT_FALLBACK.has(number): return shot_texture(NEL_SHOT_FALLBACK[number])
	return load(path)

func crest(club:Dictionary,x:int,y:int,parent:Control=layer,factor:float=1.0):
	var badge:=Control.new()
	badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	badge.position=Vector2(x,y)
	badge.scale=Vector2.ONE*factor
	parent.add_child(badge)
	var outline:=PackedVector2Array([Vector2(0,0),Vector2(56,0),Vector2(54,38),Vector2(28,55),Vector2(2,38)])
	for outer in [true,false]:
		var emblem:=Polygon2D.new()
		emblem.polygon=outline
		emblem.color=Color.WHITE if outer else Color("101010")
		if not outer:
			emblem.scale=Vector2(0.90,0.90)
			emblem.position=Vector2(2.8,2.4)
		badge.add_child(emblem)
	var initials:=Label.new()
	initials.text=club.code
	initials.position=Vector2(0,5)
	initials.size=Vector2(56,34)
	initials.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	initials.add_theme_font_size_override("font_size",18)
	initials.mouse_filter=Control.MOUSE_FILTER_IGNORE
	badge.add_child(initials)

func noa_crest(picture:TextureRect):
	var width:=picture.size.y*828.0/462.0
	var left:=(picture.size.x-width)*0.5
	crest(NEL.data[0],roundi(left+width*0.516),roundi(picture.size.y*0.397),picture,width/1550.0)

func screen_crests(picture:TextureRect):
	var width:=picture.size.y*828.0/462.0
	var left:=(picture.size.x-width)*0.5
	var centers:=[Vector2(0.13,0.50),Vector2(0.355,0.51),Vector2(0.50,0.55),Vector2(0.68,0.49),Vector2(0.86,0.41)]
	for i in 5:
		var factor:float=width/650.0
		crest(NEL.data[i],roundi(left+width*centers[i].x-28*factor),roundi(picture.size.y*centers[i].y-27*factor),picture,factor)

func monochrome_stage(stage:Node):
	for child in stage.get_children():
		if child is TextureRect:
			ink(child)
		else:
			monochrome_stage(child)

func nel_actor(id:String,pose:String,x:float,active:bool)->Dictionary:
	return {"character":id,"pose":pose,"x":x,"active":active,"scale":1.0 if active else 0.94,"monitor":id=="ego"}

func nel_beat(c:Dictionary,deciding:bool,answer:bool):
	var n:int=mini(state.line,c.lines.size()-1)
	var speaker:String="GRISE" if deciding or answer else c.lines[n][0]
	if speaker=="FUORI CAMPO": return null
	if not deciding and not answer and nel_panel_line(c,n): return null
	var player:=speaker.begins_with("GRISE")
	var pose:String="thinking" if deciding or speaker.ends_with("PENSIERO") else "determined" if answer else NEL_GRISE_POSES[n%NEL_GRISE_POSES.size()]
	var partner:String=nel_partner(c,n)
	var room:Array=NEL_ROOMS.sala if state.part==0 or partner in ["ego","anri"] else NEL_ROOMS.campo
	var expression:String="neutral" if player else nel_expression(partner,n)
	var actors:Array=[]
	actors.append(nel_actor(partner,expression,0.73,not player))
	actors.append(nel_actor("grise",pose,0.5 if partner=="" else 0.2 if partner=="ego" else 0.27,player))
	return {"background":room[0],"fallback":room[1],"actors":actors}

# A line opens on its panel when the illustrated shot changes, as the earlier
# chapters do; the following lines return to the sprites.
static func nel_panel_line(c:Dictionary,n:int)->bool:
	if not c.has("shots") or n>=c.lines.size(): return false
	if c.lines[n][0]=="FUORI CAMPO": return true
	return n==0 or int(c.shots[n])!=int(c.shots[n-1])

const NEL_MOODS={"kaiser":["smirk","smile","serious","smirk","determined"],"noa":["serious","neutral","determined","serious"]}

func nel_expression(partner:String,n:int)->String:
	if NEL_MOODS.has(partner): return NEL_MOODS[partner][n%NEL_MOODS[partner].size()]
	return "speaking"

const NEL_PARTNERS={"EGO":"ego","ANRI":"anri","KAISER":"kaiser","NOEL NOA":"noa","ISAGI":"isagi"}
const NEL_GRISE_POSES=["focused","confident","determined","thinking","speaking","focused","neutral"]

# The partner on stage is whoever speaks nearest to the line, so the staging
# follows the script instead of fixed line numbers.
func nel_partner(c:Dictionary,n:int)->String:
	for k in range(n,-1,-1):
		if NEL_PARTNERS.has(c.lines[k][0]): return NEL_PARTNERS[c.lines[k][0]]
	for k in range(n+1,c.lines.size()):
		if NEL_PARTNERS.has(c.lines[k][0]): return NEL_PARTNERS[c.lines[k][0]]
	return "ego"

func dialogue():
	var c:=current_scene()
	var heading:String="%02d    /    %s     •     SCENA %d/3"%[state.ch,chapter().place,state.part+1]
	if state.ch<=6 and c.has("name"): heading="%02d   /   %s    •    SCENA %d/3"%[state.ch,c.name.to_upper(),state.part+1]
	screen("talk",heading)
	var deciding:bool=state.line==c.lines.size() and state.stage=="talk"
	var answer:bool=state.stage=="reply"
	if state.ch==6 and state.part==2 and deciding:
		club_selection()
		return
	if state.ch==6:
		chapter0_dialogue(c,deciding,answer)
		return
	var speaker:String=c.lines[state.line][0] if not deciding and not answer else ""
	if (state.ch<=5 or state.ch==7) and c.has("panels"):
		chapter0_dialogue(c,deciding,answer)
		return
	var photo:Texture2D=Art.place(c.bg)
	var background:String=c.get("background","")
	if not background.is_empty() and ResourceLoader.exists(background,"Texture2D"):
		photo=load(background)
	var primary:Texture2D=dialogue_picture(c,speaker,deciding,answer,photo)
	box(36,102,1208,586,PAPER)
	box(43,109,663,572,BLACK)
	var picture:=Art.art(layer,primary,47,113,655,506)
	picture.name="DialoguePicture"
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	btn("VIGNETTA  +",47,625,655,show_vignette.bind(primary))

	Art.headline(txt(chapter().title.to_upper(),732,124,489,76,32,BLACK))
	box(735,210,465,3,BLUE)
	if deciding:
		txt("LA TUA SCELTA",735,226,465,44,19,BLUE)
		for i in c.choices.size():
			btn(c.choices[i],735,286+i*72,471,choose.bind(i),i==0)
		return
	var entry:Array=c.lines[state.line] if not answer else ["ESITO",c.reply[state.pick]]
	txt(entry[0],735,224,471,54,20,BLUE)
	line_label=txt(entry[1],735,286,469,183,24,BLACK)
	line_label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	var recall:=recall_text(c,answer)
	if recall!="":
		txt("GRISE    /    "+recall,735,478,466,96,17,Color("395578")).name="Recall"
	if not archive and not answer and state.part==0 and state.line==0 and state.ch>=2:
		var previous:String=state.flags.get("echo"+str(state.ch-1),"")
		if previous!="": txt(previous,735,478,466,96,17,Color("395578"))
	if not slow:
		line_label.visible_ratio=0
		printing=line_label.create_tween()
		printing.tween_property(line_label,"visible_ratio",1.0,entry[1].length()*0.017)
	btn("Indietro",734,598,126,back_line).disabled=state.line==0 or answer
	btn("Alla scelta" if not c.choices.is_empty() else "Alla fine",869,598,145,skip_lines).disabled=answer or (c.choices.is_empty() and state.line>=c.lines.size()-1)
	btn("Avanti   →",1023,598,184,next_line,true)

# Scene 2 opens with a callback to the answer given in scene 1 (narrative only).
func recall_text(c:Dictionary,answer:bool)->String:
	if archive or not c.has("recall"): return ""
	if not answer and state.line!=0: return ""
	var choice:int=int(state.flags.get("decision_%d_0"%state.ch,-1))
	if choice in [0,1]: return str(c.recall[choice])
	return ""

func linear_scene()->bool:
	return current_scene().choices.is_empty()

func back_line():
	state.line-=1
	dialogue()

func skip_lines():
	var c:=current_scene()
	state.line=c.lines.size() if not c.choices.is_empty() else c.lines.size()-1
	dialogue()

func next_line():
	if line_label.visible_ratio<0.999: line_label.visible_ratio=1; slow_finish(); return
	if state.stage=="reply" or (state.stage=="talk" and linear_scene() and state.line>=current_scene().lines.size()-1):
		finish_scene()
		return
	state.line+=1
	if archive: dialogue()
	else: route()

# Leaves a scene after its answer, or after its last line when it has no choice.
func finish_scene():
	if state.part<2:
		state.part+=1
		state.line=0
		state.pick=0
		state.stage="talk"
		if archive: dialogue()
		else: route()
		return
	if state.ch==6:
		state.stage="master"
		if archive: master_dialogue()
		else: route()
		return
	if archive: archive=false; extras(); return
	state.stage="final" if state.ch==7 else ("play" if state.ch==0 else "brief")
	route()

func slow_finish():
	if printing and printing.is_valid(): printing.kill()
	line_label.visible_ratio=1.0

func choose(i:int):
	if i<0 or i>=current_scene().choices.size(): return
	if state.ch==6 and state.part==2 and state.stage!="talk": return
	score.cue("receive")
	state.pick=i
	state.stage="reply"
	if state.ch==6 and state.part==2:
		state.club=NEL.data[i].name
		state.flags["nel_club_id"]=NEL.data[i].id
		state.flags.erase("nel_master_choice")
		state.flags.erase("nel_focus")
	if archive: dialogue(); return
	# Dialogue choices are narrative only: no bonus, skill or gameplay effect.
	state.flags["decision_%d_%d"%[state.ch,state.part]]=i
	route()

# The club index is deliberately the legacy scouting index. The interview
# uses a separate flag so it cannot change the selected football scenario.
func valid_master_choice(value:Variant)->bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and (value==0 or value==1)

func selected_club()->Dictionary:
	return NEL.data[int(state.pick)]

func club_selection():
	box(36,102,1208,586,PAPER)
	Art.headline(txt("SCEGLI IL TUO CLUB",62,110,1155,62,38,BLACK))
	txt("Cinque filosofie. Una sola scelta per il provino.",65,170,1150,40,22,BLUE)
	for i in NEL.data.size():
		var club:Dictionary=NEL.data[i]
		var y:int=219+i*89
		box(63,y,1155,80,Color("dce5f1"))
		box(63,y,6,80,Color(club.accent))
		crest(club,78,y+13)
		txt(club.name,147,y+3,262,36,22,BLACK)
		txt(club.style,147,y+37,262,38,17,BLUE)
		txt(club.description,413,y+5,548,70,20,BLACK)
		btn("Seleziona",985,y+13,211,choose.bind(i)).name="Club"+str(i)

# Shared chapter sprite and divider keep the two sides of the interview consistent.
func interview_frame(parent:Control,picture:TextureRect):
	var width:=picture.size.x
	var height:=picture.size.y
	var club:=selected_club()
	# Top-left and width of each kit patch in normalized panel coordinates.
	# Loki's jacket has no embroidered mark.
	var patches:={
		"munchen":Vector3(0.765,0.686,0.063),
		"manshine":Vector3(0.753,0.510,0.091),
		"barcha":Vector3(0.784,0.657,0.079),
		"ubers":Vector3(0.838,0.578,0.075)
	}
	if patches.has(club.id):
		var patch:Vector3=patches[club.id]
		crest(club,roundi(width*patch.x),roundi(height*patch.y),picture,width*patch.z/56.0)
	var inset:=Control.new()
	inset.position=picture.position
	inset.size=Vector2(width*(0.565 if club.id=="barcha" else 0.49),height)
	inset.clip_contents=true
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(inset)
	var paper:=ColorRect.new()
	paper.size=inset.size
	paper.color=Color("181818")
	inset.add_child(paper)
	var pose:String="determined" if state.stage=="master_reply" else "thinking"
	var player:=Art.art(inset,Sprites.texture("grise",pose),inset.size.x*0.5-width*0.29,0,width*0.58,width*0.696)
	ink(player)
	var border:=ColorRect.new()
	border.color=Color.WHITE
	border.position=Vector2(inset.size.x-4,0)
	border.size=Vector2(4,height)
	inset.add_child(border)
	if club.id=="barcha":
		var slash:=Polygon2D.new()
		slash.position=picture.position+Vector2(inset.size.x-4,0)
		slash.polygon=PackedVector2Array([Vector2.ZERO,Vector2(width*0.105,0),Vector2(0,height*0.56)])
		slash.color=paper.color
		parent.add_child(slash)
		var edge:=Line2D.new()
		edge.position=slash.position
		edge.points=PackedVector2Array([Vector2(width*0.105,0),Vector2(2,height*0.56),Vector2(2,height)])
		edge.width=4
		edge.default_color=Color.WHITE
		parent.add_child(edge)
	var k:=width/580.0
	crest(club,roundi(picture.position.x+inset.size.x-28*k),roundi(picture.position.y+height-62*k),parent,k)

func master_dialogue():
	var club:=selected_club()
	var answered:bool=state.stage=="master_reply"
	screen("master","06   /   COLLOQUIO  •  "+club.name.to_upper())
	var panel:Texture2D=load("res://art/ch06/interviews/"+club.id+".png")
	var master:String={"munchen":"noa","manshine":"prince","barcha":"lavinho","ubers":"snuffy","paris":"loki"}[club.id]
	var actors:=[nel_actor("grise","determined" if answered else "thinking",0.26,false),nel_actor(master,"smile" if answered else "neutral",0.74,true)]
	var room:Texture2D=load(NEL_INTERVIEW_ROOM) if ResourceLoader.exists(NEL_INTERVIEW_ROOM,"Texture2D") else Art.place(club.background)
	var stage:=Sprites.compose(layer,room,Rect2(36,94,1208,612),actors)
	monochrome_stage(stage)
	btn("VIGNETTA  +",908,17,180,show_vignette.bind(panel)).name="MasterZoom"
	box(48,475,1184,221,Color(0.025,0.055,0.10,0.93)).name="DialogueOverlay"
	box(48,475,1184,2,CYAN)
	box(65,448,325,39,Color("143f74"))
	box(65,448,5,39,CYAN)
	Art.headline(txt(club.master.to_upper(),82,448,300,39,22,Color.WHITE))
	if answered:
		var index:int=int(state.flags["nel_master_choice"])
		txt("GRISE  /  "+club.choices[index],68,490,1144,35,19,CYAN)
		txt(club.replies[index],68,530,1144,82,24).name="MasterReply"
		txt("OBIETTIVO   /   "+club.focus[index],68,620,740,56,20,CYAN)
		btn("Conferma e prosegui",847,620,365,complete_master,true)
	else:
		txt(club.opening,68,490,1144,77,24)
		txt(club.question,68,568,1144,40,21,CYAN)
		for i in club.choices.size():
			btn(club.choices[i],68+578*i,620,566,choose_master.bind(i),i==0).name="MasterChoice"+str(i)

func choose_master(i:int):
	if state.ch!=6 or state.stage!="master" or not valid_master_choice(i): return
	state.flags["nel_master_choice"]=i
	state.flags["nel_focus"]=selected_club().focus[i]
	state.stage="master_reply"
	if archive: master_dialogue()
	else: route()

func complete_master():
	if state.ch!=6 or state.stage!="master_reply": return
	if archive:
		archive=false
		extras()
		return
	state.stage="brief"
	route()

func manual():
	if test_mode:
		if not layer.has_node("Saved"): txt("Test: nessun salvataggio",816,94,400,40,16,GOLD).name="Saved"
		return
	write_slot("manual")
	if layer.has_node("Saved"): return
	txt("Salvataggio riuscito" if not save_error else "Errore di scrittura",816,94,400,40,16,GOLD).name="Saved"

func _input(e:InputEvent):
	if page=="touch_probe": probe_event(e)

func profile():
	screen("profile","DOSSIER IT–01")
	portrait(78,141,279)
	txt("GRISE    /    N° 09",419,118,800,80,49)
	txt("Livello %d      •      %d XP      •      Ranking #%d"%[1+int(state.xp/60),state.xp,maxi(1,300-int(state.xp/2)-state.wins*14)],422,222,785,58,25,CYAN)
	txt("Controllo %d     /     Intesa %d     /     Rivalità %d\nFlow iniziale %d%%  ·  Sinistro %d"%[65+state.skill,state.bond,state.rival,charge(),37 if state.ch>=4 else 32],422,295,780,92,23)
	var items:=PackedStringArray()
	for i in state.ch: items.append(BOOK.data[i].reward)
	txt("INVENTARIO    /    "+", ".join(items),422,415,741,142,20,PALE)
	btn("Briefing",65,600,241,briefing)

func charge()->int:
	return mini(100,50+state.bond*10+state.rival*5+(25 if state.bonus else 0)+star_flow())

# Stars earned in the story minigames: best per chapter and per game.
func chapter_stars(ch:int=-1)->int:
	if ch<0: ch=state.ch
	return int(state.flags.get("stars_rhythm%d"%ch,0))+int(state.flags.get("stars_kaiser%d"%ch,0))

func total_stars()->int:
	var n:=0
	for ch in 8: n+=chapter_stars(ch)
	return n

func star_flow()->int:
	return mini(STAR_FLOW_MAX,total_stars()*STAR_FLOW)

func keep_stars(key:String,stars:int):
	if stars>int(state.flags.get(key,0)): state.flags[key]=stars

func reward_xp()->int:
	return (50 if state.won else 15)+chapter_stars()*STAR_XP

func plan_steps()->Array:
	var steps:=["Ritmo   ·   "+rhythm_title(state.ch)+"   ·   "+RHYTHM.LEVEL_NAMES[story_level()]]
	if state.ch==6: steps.append("Mercato e duello con Kaiser")
	steps.append("Per andare avanti servono %s"%"★".repeat(PASS_STARS))
	return steps

func story_track(ch:int=-1)->String:
	if ch<0: ch=state.ch
	if not STORY_RHYTHM.has(ch): return ""
	if ch==6:
		if state.flags.get("nel_duel",false): return "ch06_kaiser"
		return "ch06_"+str(selected_club().id)
	return STORY_RHYTHM[ch]

func story_level(ch:int=-1)->int:
	if ch<0: ch=state.ch
	return maxi(rhythm_level,MIN_LEVEL[clampi(ch,0,MIN_LEVEL.size()-1)])

func rhythm_title(ch:int)->String:
	return str(minigame_data("rhythm",story_track(ch)).get("title","Ritmo")).get_slice("·",1).strip_edges()

# Short stop between the last dialogue and the trial. The block is optional.
func briefing():
	screen("brief","CAP. %02d   /   PROSSIMA PROVA"%state.ch)
	Art.art(layer,Art.place("corridoio"),45,102,1190,586)
	box(45,102,1190,586,Color("031226d0"))
	Art.headline(txt(chapter().title.to_upper(),70,118,1100,70,40))
	var mission:String=chapter().task
	if state.ch==6 and state.flags.has("nel_focus"): mission=state.club+"   /   "+str(state.flags["nel_focus"])
	txt("MISSIONE   /   "+mission,72,196,1100,46,24,CYAN)
	var steps:=plan_steps()
	for i in steps.size():
		panel(72,262+i*70,760,58)
		box(72,262+i*70,6,58,CYAN)
		txt("%d   ·   %s"%[i+1,steps[i]],92,262+i*70,730,58,22)
	if STORY_RHYTHM.has(state.ch):
		var level_btn:=btn("Livello   ·   "+RHYTHM.LEVEL_NAMES[story_level()],860,266,330,cycle_story_rhythm_level)
		level_btn.name="BriefLevel"
		level_btn.disabled=MIN_LEVEL[state.ch]>=RHYTHM.LEVEL_NAMES.size()-1
		if MIN_LEVEL[state.ch]>0: txt("Da qui niente "+RHYTHM.LEVEL_NAMES[MIN_LEVEL[state.ch]-1],860,312,340,28,16,PALE)
	txt("Stelle %d   ·   XP %d"%[total_stars(),state.xp],860,340,340,48,20,GOLD)
	txt("Ogni stella: +%d XP a fine capitolo. Gli XP sbloccano le abilità Ego."%STAR_XP,72,420,760,44,18,PALE)
	if STORY_RHYTHM.has(state.ch):
		var names:=[]
		for id in equipped_ego(): names.append(ego_info(id).name)
		btn("Abilità Ego   ·   %d/%d"%[names.size(),ego_slots()],860,500,330,ego_screen).name="BriefEgo"
		txt(", ".join(names) if names else "Nessuna abilità attiva",860,548,340,40,16,PALE)
	btn("Inizia la prova   →",72,600,380,begin,true).name="BriefStart"
	btn("Profilo",470,600,250,profile).name="BriefProfile"
	btn("Salva",1050,600,150,manual)

# Ego abilities unlock with campaign XP (never spent) and are equipped in
# a limited number of slots: one, two from chapter 05.
func ego_slots()->int:
	return 2 if state.ch>=5 else 1

func ego_info(id:String)->Dictionary:
	for e in RHYTHM.EGO:
		if e.id==id: return e
	return {}

func ego_unlocked(id:String)->bool:
	var e:=ego_info(id)
	return not e.is_empty() and int(state.xp)>=int(e.xp)

func equipped_ego()->Array:
	var out:=[]
	for id in state.flags.get("ego",[]):
		if ego_unlocked(str(id)) and not out.has(str(id)) and out.size()<ego_slots(): out.append(str(id))
	return out

func toggle_ego(id:String):
	var list:=equipped_ego()
	if list.has(id): list.erase(id)
	elif ego_unlocked(id):
		if list.size()>=ego_slots(): list.pop_front()
		list.append(id)
	state.flags["ego"]=list
	write_slot()
	ego_screen()

func ego_screen():
	screen("ego","ABILITÀ EGO")
	txt("XP %d   ·   slot %d   ·   le abilità si sbloccano con l’esperienza e valgono in tutti i brani della storia."%[state.xp,ego_slots()],64,96,1150,40,20,PALE)
	var on:=equipped_ego()
	for i in RHYTHM.EGO.size():
		var e:Dictionary=RHYTHM.EGO[i]
		var x:int=48+i*300
		var open:=ego_unlocked(e.id)
		panel(x,150,284,420,GOLD if on.has(e.id) else (CYAN if open else Color("2a3d52")))
		Art.headline(txt(str(e.name).to_upper(),x+14,166,260,60,24,CYAN if open else Color("4c6178")))
		txt(str(e.text),x+14,236,256,120,18,Color.WHITE if open else Color("4c6178"))
		txt("%d XP"%int(e.xp),x+14,380,256,40,22,GOLD)
		var b:=btn("Togli" if on.has(e.id) else ("Equipaggia" if open else "Bloccata"),x+14,490,256,toggle_ego.bind(e.id),on.has(e.id))
		b.name="Ego_"+str(e.id)
		b.disabled=not open
	btn("Torna al briefing",885,648,330,briefing,true).name="EgoBack"

func cycle_story_rhythm_level():
	var low:int=MIN_LEVEL[state.ch]
	var span:int=RHYTHM.LEVEL_NAMES.size()-low
	rhythm_level=low+(story_level()-low+1)%span
	save_prefs()
	briefing()

func begin():
	state.stage="play"
	route()

func play_task():
	if state.ch==5 and state.match.is_empty() and state.tries==0 and not state.flags.get("u20_intro_seen",false):
		u20_shot(0)
	elif story_track()!="":
		story_rhythm()
	else: launch(false)

# Every story trial is a Rhythm track. The chapter goes on only with
# PASS_STARS stars; the end panel otherwise offers only Retry and Exit.
func story_rhythm():
	var id:=story_track()
	var data:=minigame_data("rhythm",id)
	if data.is_empty():
		push_warning("Missing story track "+id)
		finish(true,"")
		return
	screen("rhythm","%02d   /   %s"%[state.ch,str(data.get("title","RITMO")).to_upper()])
	score.silence()
	var node:=RHYTHM.new()
	node.setup(data,false,latency_ms,story_level())
	node.story_mode=true
	node.pass_stars=PASS_STARS
	node.ego=equipped_ego()
	node.board_path=prefix+"minigames.cfg"
	node.name="Minigame"
	node.finished.connect(func(_ok,stars,_stats): story_stars(stars))
	node.continue_requested.connect(rhythm_continue.call_deferred)
	node.exit_requested.connect(rhythm_leave.call_deferred)
	minigame=node
	layer.add_child(node)

func story_stars_key()->String:
	return "stars_kaiser6" if state.ch==6 and state.flags.get("nel_duel",false) else "stars_rhythm%d"%state.ch

func story_stars(stars:int):
	state.flags["last_stars"]=stars
	keep_stars(story_stars_key(),stars)
	write_slot()

func rhythm_continue():
	if page!="rhythm" or state.stage not in ["play","final"]: return
	var stars:int=int(state.flags.get("last_stars",0))
	if stars<PASS_STARS: return
	var title:=rhythm_title(state.ch)
	remove_minigame()
	state.flags.erase("last_stars")
	if state.ch==0:
		write_slot()
		advance()
	elif state.ch==7:
		state.flags["rhythm7"]=true
		route()
	else:
		finish(true,"%s   ·   %s"%[title,"★".repeat(stars)])

func rhythm_leave():
	if page!="rhythm": return
	remove_minigame()
	state.flags.erase("last_stars")
	if state.ch in [0,7]:
		write_slot()
		home()
		return
	abort_task()

# Chapter 05 entrance: a skippable, save-safe real-time manga sequence.
# Reuses the existing sprite library and location atlas until bespoke art arrives.
# Each shot is owned by its screen; leaving the screen cancels its tween.
func u20_actors()->Array:
	var roster:Array=[]
	for actor in [
		{"character":"isagi","pose":"determined","x":0.16,"scale":0.90,"active":true},
		{"character":"grise","pose":"determined","x":0.40,"scale":1.12,"active":true},
		{"character":"rin","pose":"focused","x":0.66,"scale":1.02,"active":true},
		{"character":"bachira","pose":"focused","x":0.87,"scale":0.90,"active":true}
	]:
		var record:Dictionary=Sprites.BOOK.data.characters[actor.character]
		if ResourceLoader.exists(record.atlas,"Texture2D"): roster.append(actor)
	return roster

func u20_focus()->Texture2D:
	var record:Dictionary=Sprites.BOOK.data.characters.grise
	if ResourceLoader.exists(record.atlas,"Texture2D"):
		var image:Texture2D=Sprites.texture("grise","focused")
		if image!=null: return image
	return Art.tile(Art.VOICES,1)

func u20_shot(index:int):
	if state.ch!=5 or state.stage!="play": return
	if index>=5:
		u20_skip()
		return
	screen("u20_intro","CAPITOLO 05")
	var shot_layer:Control=layer
	var lengths:Array[float]=[3.0,2.4,3.8,2.8,3.2]
	var duration:float=lengths[index]
	var location:String="tunnel" if index<2 else "stadio"
	var picture:Texture2D=chapter5_texture("res://art/backgrounds/ch05/"+location+".webp",location)
	if index==3 and ResourceLoader.exists("res://art/ch05/04_partita.webp","Texture2D"):
		picture=load("res://art/ch05/04_partita.webp")
	var actors:Array=u20_actors() if index in [0,2] else []
	box(0,0,1280,720,Color("02050b"))
	var stage:Control=Sprites.compose(layer,picture,Rect2(0,60,1280,600),actors)
	var back:Control=stage.get_node("StageBackground")
	back.pivot_offset=Vector2(640,300)
	back.scale=Vector2(1.13,1.13)
	back.modulate=Color(0.58,0.70,0.91,1.0) if index<2 else Color.WHITE
	var motion:=shot_layer.create_tween().set_parallel(true)
	motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(back,"scale",Vector2(1.27,1.27) if index in [0,2] else Vector2(1.20,1.20),duration)
	motion.tween_property(back,"position",Vector2(-24,12) if index<2 else Vector2(24,-12),duration)
	for actor in actors:
		var sprite:Control=stage.get_node_or_null("Sprite_"+str(actor.character))
		if sprite==null: continue
		sprite.pivot_offset=Vector2(sprite.size.x*0.5,sprite.size.y)
		motion.tween_property(sprite,"scale",Vector2(1.12,1.12),duration)
		var drift:float=(float(actor.x)-0.5)*92.0
		motion.tween_property(sprite,"position",sprite.position+Vector2(drift,-8),duration)
	if index in [1,4]:
		var closeup:=Art.art(stage,u20_focus(),210,-120,860,810)
		closeup.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		closeup.pivot_offset=Vector2(430,405)
		motion.tween_property(closeup,"scale",Vector2(1.15,1.15),duration)
		motion.tween_property(closeup,"position",closeup.position+Vector2(-22,18),duration)
	# Composited lighting over the animated scene, not a blocking image slideshow.
	var wash:=box(0,60,1280,600,Color(0.08,0.28,0.62,0.20))
	if index==2: wash.color=Color(0.82,0.94,1.0,0.78)
	motion.tween_property(wash,"color:a",0.0,duration*0.65)
	box(0,0,1280,60,Color("02050b"))
	box(0,660,1280,60,Color("02050b"))
	box(36,80,5,29,CYAN)
	txt("U-20    /    BLUE LOCK",52,73,650,40,18,CYAN)
	if index==3:
		box(280,235,720,210,Color(0.02,0.05,0.11,0.90))
		box(280,235,720,3,CYAN)
		var matchup:=Art.headline(txt("BLUE LOCK   VS   U-20",302,260,676,82,41))
		matchup.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var caption:=txt("SFIDA INTERNAZIONALE",302,346,676,60,23,PALE)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	elif index==4:
		box(0,425,1280,235,Color(0.01,0.025,0.06,0.81))
		txt("CAPITOLO 05",72,455,1100,45,22,CYAN)
		Art.headline(txt("DAVANTI AL MONDO",68,498,1140,92,66))
		txt("GRISE   /   09",74,594,1110,39,23,PALE)
	# A dark fade at each cut. No flashes, and no new audio bypassing preferences.
	var fade_rect:=box(0,60,1280,600,Color(0.0,0.0,0.0,0.85))
	var fade:=shot_layer.create_tween()
	fade.tween_property(fade_rect,"color:a",0.0,0.28)
	fade.tween_interval(duration-0.58)
	fade.tween_property(fade_rect,"color:a",1.0,0.30)
	fade.tween_callback(u20_next.bind(shot_layer,index+1))
	for n in 5:
		box(46+n*54,685,44,4,CYAN if n<=index else Color("344153"))
	txt("INGRESSO IN CAMPO   /   %02d   DI   05"%(index+1),330,666,500,44,16,PALE)
	btn("Salta   →",1022,664,214,u20_skip,true).name="SkipU20"
	btn("Menu",1106,4,130,home)

func u20_next(shot_layer:Control,index:int):
	if is_instance_valid(shot_layer) and layer==shot_layer and page=="u20_intro":
		u20_shot(index)

func u20_skip():
	if page!="u20_intro" or state.ch!=5 or state.stage!="play": return
	state.flags["u20_intro_seen"]=true
	write_slot()
	play_task()

func campaign_level()->int:
	if assist or state.tries>=2: return 0
	if state.ch in [5,6] and state.wins>=3 and state.tries==0: return 2
	return 1

func launch(free:bool,story_hero:=false):
	score.silence()
	page="pitch"
	layer.hide()
	field=FIELD.instantiate()
	field.adventure=not free
	field.standalone=free
	field.story_hero=story_hero
	field.story_exit.connect(abort_task.call_deferred)
	field.story_concede.connect(confirm_concede.call_deferred)
	field.story_finish.connect(defer_finish)
	field.story_turn.connect(turn)
	add_child(field)
	if free: return
	field.level=campaign_level()
	field.starting_flow=charge()
	field.boost=minf(0.13,state.skill*0.012+state.bond*0.003)
	if state.ch in [2,5]:
		field.match_mode=true
		if state.match.is_empty() or not field.match_model.restore(state.match):
			field.match_model.start(field.level,true,3 if state.ch==2 else 4)
		field.load_match_turn()
	else:
		field.sim.pair_drill=state.ch==4
		field.holder_override=0
		field.scenario=6 if state.ch==4 else (DUEL_SCENARIO if state.ch==6 and state.flags.get("nel_duel",false) else (int(selected_club().scenario) if state.ch==6 else 8))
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
		midpoint.call_deferred(field)

func midpoint(current):
	if not is_instance_valid(current) or field!=current or page!="pitch": return
	if field.camera.cinematic_enabled:
		var points:Vector2i=field.match_model.score()
		field.show_manga(4,"DIFENDI IL VANTAGGIO" if points.x>points.y else "CERCA SPAZIO")

func defer_finish(ok:bool,detail:String):
	if is_instance_valid(field) and field.story_hero and ok:
		keep_stars("stars_striker%d"%state.ch,field.story_hero_stars)
	finish.call_deferred(ok,detail)

func remove_field():
	if is_instance_valid(field):
		for music in field.sound.music: music.stop()
		remove_child(field)
		field.queue_free()
		field=null
		score.mix.load_settings()

func abort_task():
	var free:bool=is_instance_valid(field) and field.standalone and not field.story_hero
	remove_field()
	if free:
		if from_hero: hero_map()
		elif from_minigames: minigames()
		else: home()
		return
	state.stage="market" if state.flags.get("nel_duel",false) else "brief"
	route()

func finish(ok:bool,detail:String):
	remove_field()
	state.match={}
	score.cue("success" if ok else "out")
	state.won=ok
	state.result=detail
	state.tries+=1
	state.stage="result"
	route()

# Result dialogue branches are selected by the real exam outcome.
# Advancing a spoken beat never grants XP or changes the campaign save.
func chapter1_result(step:int=0):
	var draw:bool=state.result.begins_with("PAREGGIO") and chapter().post_vn.has("draw")
	var beats:Array=chapter().post_vn.win if state.won else (chapter().post_vn.draw if draw else chapter().post_vn.loss)
	step=clampi(step,0,beats.size()-1)
	var entry:Dictionary=beats[step]
	screen("result",chapter().title)
	var background:Texture2D=vn_background(entry)
	Sprites.compose(layer,background,Rect2(36,94,1208,612),entry.actors)
	box(48,108,1184,82,Color(0.025,0.055,0.10,0.86))
	var result_title:String=("VITTORIA" if state.won else ("PAREGGIO" if draw else "SCONFITTA")) if state.ch in [2,5] else ("PROVA SUPERATA" if state.won else "PROVA PERSA")
	txt(result_title,66,111,1135,34,25,CYAN)
	txt(state.result,66,148,1135,35,20,Color.WHITE)
	var caption:=box(48,533,1184,163,Color(0.025,0.055,0.10,0.86))
	caption.name="DialogueOverlay"
	box(48,533,1184,2,CYAN)
	box(65,506,325,39,Color("143f74"))
	box(65,506,5,39,CYAN)
	Art.headline(txt(entry.speaker,82,506,300,39,22,Color.WHITE))
	line_label=txt(entry.text,66,553,1148,68,25,Color("f1f5fb"))
	line_label.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	var reward:int=reward_xp()
	var star_note:String="   •   ★ %d"%chapter_stars() if chapter_stars()>0 else ""
	txt("ESITO %d / %d   •   +%d XP%s"%[step+1,beats.size(),reward,star_note],66,650,370,34,16,PALE)
	btn("Riprova",450,641,155,begin)
	if step<beats.size()-1:
		btn("Avanti   →",1083,641,149,chapter1_result.bind(step+1),true)
	else:
		btn("Conferma   /   +%d XP"%reward,885,641,347,advance,true)

func nel_result():
	var club:=selected_club()
	screen("result","06   /   "+club.name.to_upper())
	var art:=Art.art(layer,shot_texture(5 if state.won else 6),44,108,607,340)
	ink(art)
	crest(club,54,480)
	txt(club.master,133,472,504,47,24,CYAN)
	txt(club.verdict[0 if state.won else 1],133,521,505,90,22)
	txt("PROVINO SUPERATO" if state.won else "PROVINO NON SUPERATO",682,121,543,64,32,GOLD)
	txt(club.name+"   /   "+str(state.flags.get("nel_focus",club.style)),682,191,533,76,21,PALE)
	txt(chapter().post[0 if state.won else 1],682,278,530,114,23)
	if state.won:
		txt("Grise  /  Puoi chiamarmi Grise.\nKaiser  /  Non esagerare.",682,392,530,89,22)
		txt("Potenza, lettura dello spazio e tiro di prima. Ecco la mia formula.",682,484,532,98,21,CYAN)
	btn("Riprova",679,615,170,begin)
	btn("Mercato   →",861,615,365,enter_market,true)

func result_screen():
	if state.ch==6:
		if state.flags.get("nel_duel",false): duel_result()
		else: nel_result()
		return
	if state.ch in [1,2,3,4,5] and chapter().has("post_vn"):
		chapter1_result()
		return
	screen("result",chapter().title)
	var draw:bool=state.result.begins_with("PAREGGIO")
	spread(2 if state.won else (1 if draw else 3))
	var title:="VITTORIA" if state.won else ("PAREGGIO" if draw else "PROVA PERSA")
	Art.headline(txt(title,68,143,570,90,62,BLACK))
	txt(state.result,72,232,548,70,25,BLUE)
	txt(chapter().post[0 if state.won else 1],72,307,555,114,22,BLACK)
	txt("Rin  /  Ci rivediamo alla prossima prova." if state.rival>state.bond else "Isagi  /  Ho capito il tuo movimento. Me lo segno.",72,425,545,70,18,Color("395578"))
	var reward:=reward_xp()
	txt("GRISE    /    %d XP     →     %d XP"%[state.xp,state.xp+reward],73,496,548,48,19,BLUE)
	box(73,547,543,8,Color("c2d2e5"))
	box(73,547,543*float((state.xp+reward)%60)/60,8,BLUE)
	btn("Riprova",72,591,182,begin)
	btn("Conferma   /   +%d XP"%reward,267,591,351,advance,true)

func advance():
	if test_mode:
		test_chapters()
		return
	if state.ch>0:
		state.xp+=reward_xp()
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

const GIFT_JERSEY="res://art/ch07/07_maglia.webp"
const GIFT_BOX="res://art/ch07/07_pacchetto.webp"
var gift_breath:Tween

# Ending, part 1: the Secret Santa package waits closed until Grise opens it.
func reveal_gift():
	screen("final","IL REGALO    /    "+state.club)
	var rays:=gift_rays(640,372,0.10)
	rays.name="Rays"
	Art.headline(txt("SECRET SANTA",64,112,1152,64,40,PAPER)).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	txt("Per Marco «Grise»     •     da Gabri",64,170,1152,40,20,GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var package:=gift_package()
	package.position=Vector2(640-170,234)
	layer.add_child(package)
	var hint:=txt("Tocca il pacchetto per aprirlo.",64,560,1152,30,18,PALE)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var open_button:=btn("Apri il pacchetto",490,612,300,open_gift,true)
	open_button.name="OpenGift"
	package.gui_input.connect(func(e:InputEvent):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and is_instance_valid(open_button) and not open_button.disabled: open_gift())
	if not slow:
		gift_breath=package.create_tween().set_loops()
		gift_breath.tween_property(package,"scale",Vector2.ONE*1.035,0.7).set_trans(Tween.TRANS_SINE)
		gift_breath.tween_property(package,"scale",Vector2.ONE,0.7).set_trans(Tween.TRANS_SINE)

# Package drawn in ink: optional artwork, otherwise a black box with a white ribbon.
func gift_package()->Control:
	var package:=Control.new()
	package.name="Gift"
	package.size=Vector2(340,300)
	package.pivot_offset=Vector2(170,300)
	package.mouse_filter=Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(GIFT_BOX,"Texture2D"):
		var art:=Art.art(package,load(GIFT_BOX),0,0,340,300)
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ink(art)
		return package
	var body:=Control.new()
	body.name="Body"
	body.position=Vector2(10,96)
	body.size=Vector2(320,204)
	package.add_child(body)
	gift_rect(body,0,0,320,204,Color("0d0d0d"))
	gift_rect(body,0,0,320,4,Color("e6e6e6"))
	for i in 9: gift_rect(body,18+i*34,22,2,170,Color("1d1d1d"))
	gift_rect(body,142,0,36,204,PAPER)
	gift_rect(body,154,0,3,204,Color("1a1a1a"))
	var lid:=Control.new()
	lid.name="Lid"
	lid.position=Vector2(0,48)
	lid.size=Vector2(340,58)
	lid.pivot_offset=Vector2(170,58)
	package.add_child(lid)
	gift_rect(lid,0,0,340,58,Color("161616"))
	gift_rect(lid,0,52,340,6,Color("050505"))
	gift_rect(lid,0,0,340,3,Color("f0f0f0"))
	gift_rect(lid,152,0,36,58,PAPER)
	for side in [-1,1]:
		var loop:=Polygon2D.new()
		loop.polygon=PackedVector2Array([Vector2(170,4),Vector2(170+side*82,-46),Vector2(170+side*96,-14),Vector2(170+side*58,6)])
		loop.color=PAPER
		lid.add_child(loop)
		var hole:=Polygon2D.new()
		hole.polygon=PackedVector2Array([Vector2(170+side*22,-4),Vector2(170+side*76,-34),Vector2(170+side*82,-16),Vector2(170+side*52,-2)])
		hole.color=Color("0d0d0d")
		lid.add_child(hole)
		var tail:=Polygon2D.new()
		tail.polygon=PackedVector2Array([Vector2(170,6),Vector2(170+side*26,70),Vector2(170+side*12,62),Vector2(170+side*4,76)])
		tail.color=Color("d9d9d9")
		lid.add_child(tail)
	gift_rect(lid,156,-14,28,24,Color("f7f7f7"))
	var tag:=Control.new()
	tag.position=Vector2(250,112)
	tag.rotation=0.18
	body.add_child(tag)
	gift_rect(tag,0,0,62,34,PAPER)
	var label:=Label.new()
	label.text="09"
	label.size=Vector2(62,34)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_color_override("font_color",Color("0d0d0d"))
	Art.headline(label)
	tag.add_child(label)
	return package

func gift_rect(parent:Control,x,y,w,h,color:Color)->ColorRect:
	var rect:=ColorRect.new()
	rect.position=Vector2(x,y)
	rect.size=Vector2(w,h)
	rect.color=color
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

# Manga speed lines behind the reveal, slowly turning.
func gift_rays(x:float,y:float,alpha:float)->Node2D:
	var rays:=Node2D.new()
	rays.position=Vector2(x,y)
	for i in 28:
		var a:=TAU*i/28.0
		var spike:=Polygon2D.new()
		var width:=0.045 if i%2 else 0.022
		spike.polygon=PackedVector2Array([Vector2.from_angle(a-width)*70,Vector2.from_angle(a)*(760 if i%3 else 620),Vector2.from_angle(a+width)*70])
		spike.color=Color(1,1,1,alpha*(1.0 if i%2 else 0.6))
		rays.add_child(spike)
	layer.add_child(rays)
	if not slow:
		var spin:=rays.create_tween().set_loops()
		spin.tween_property(rays,"rotation",TAU/28.0,2.4).as_relative()
	return rays

# Ending, part 2: the package shakes, the lid flies, a flash, then the jersey.
func open_gift():
	if not is_instance_valid(layer) or not layer.has_node("Gift"): return
	var package:Control=layer.get_node("Gift")
	if layer.has_node("OpenGift"): layer.get_node("OpenGift").disabled=true
	score.cue("unwrap")
	if slow:
		gift_revealed(false)
		return
	if gift_breath and gift_breath.is_valid(): gift_breath.kill()
	package.scale=Vector2.ONE
	var opening:=layer.create_tween()
	for i in 6:
		opening.tween_property(package,"rotation",0.07*(1 if i%2 else -1)*(1.0+i*0.25),0.07)
	opening.tween_property(package,"rotation",0.0,0.06)
	if package.has_node("Lid"):
		var lid:Control=package.get_node("Lid")
		opening.tween_property(lid,"position",lid.position+Vector2(140,-420),0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		opening.parallel().tween_property(lid,"rotation",1.1,0.42)
	opening.parallel().tween_property(package,"scale",Vector2(1.12,0.9),0.18)
	var flash:=box(-2500,-1500,6200,3800,Color(1,1,1,0))
	flash.name="Flash"
	opening.tween_callback(score.cue.bind("reveal"))
	opening.tween_property(flash,"color:a",1.0,0.12)
	opening.tween_callback(gift_revealed.bind(true))

func gift_revealed(animated:bool):
	screen("final","FIRMA    /    "+state.club)
	if not slow and animated:
		layer.modulate.a=1.0
		var flash:=box(-2500,-1500,6200,3800,Color(1,1,1,1))
		var fade:=layer.create_tween()
		fade.tween_property(flash,"color:a",0.0,0.5).set_ease(Tween.EASE_OUT)
		fade.tween_callback(flash.queue_free)
	gift_rays(977,385,0.08)
	var jersey:=gift_jersey()
	jersey.position=Vector2(720,128)
	layer.add_child(jersey)
	var lines:Array[Control]=[]
	lines.append(Art.headline(txt("MARCO   «GRISE»",64,117,642,92,57)))
	lines.append(txt("N° 09    /    %s    /    %d XP    /    %d prove vinte"%( [state.club,state.xp,state.wins] ),68,217,630,65,21,CYAN))
	var note: String="Per la squadra del sabato." if state.pick==0 else "Per chi ha contato anche il settimo."
	if state.flags.get("decision_0_0",0)==1:
		note+="    /    Ora leggo il terzino prima di ricevere."
	else:
		note+="    /    Adesso so perché Gabri urlava «Lasciala!»."
	lines.append(txt(note,69,286,605,91,21,GOLD))
	lines.append(txt("Il tuo contratto è pronto. Resta una cosa da fare.\nApri il pacchetto del Secret Santa. La prossima maglia è tua.",69,388,606,165,27))
	lines.append(txt("Per Marco, da Gabri     •     Ci vediamo sabato.",69,545,627,79,21,GOLD))
	var back:=btn("Contratto e carta",68,628,296,ending)
	lines.append(back)
	lines.append(btn("Riapri il pacchetto",380,628,300,reveal_gift))
	if slow or not animated: return
	jersey.scale=Vector2.ONE*0.35
	jersey.rotation=-0.12
	var show:=layer.create_tween()
	show.tween_property(jersey,"scale",Vector2.ONE*1.06,0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	show.parallel().tween_property(jersey,"rotation",0.0,0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	show.tween_property(jersey,"scale",Vector2.ONE,0.2)
	for i in lines.size():
		var item:=lines[i]
		item.modulate.a=0.0
		var start:=item.position
		item.position.x-=40
		var t:=layer.create_tween()
		t.tween_interval(0.45+i*0.22)
		t.tween_property(item,"modulate:a",1.0,0.3)
		t.parallel().tween_property(item,"position",start,0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# The jersey: Gabri's artwork (07_maglia.webp), otherwise an ink drawing of the back, «GRISE» 09.
func gift_jersey()->Control:
	var jersey:=Control.new()
	jersey.name="Jersey"
	jersey.size=Vector2(515,515)
	jersey.pivot_offset=Vector2(257,257)
	jersey.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(GIFT_JERSEY,"Texture2D"):
		# Gabri's jersey stays in colour: the only colour in the black-and-white finale.
		var art:=Art.art(jersey,load(GIFT_JERSEY),0,0,515,515)
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return jersey
	var outline:=PackedVector2Array([Vector2(180,40),Vector2(214,56),Vector2(257,62),Vector2(300,56),Vector2(334,40),Vector2(444,92),Vector2(492,214),Vector2(420,244),Vector2(398,190),Vector2(398,478),Vector2(116,478),Vector2(116,190),Vector2(94,244),Vector2(22,214),Vector2(70,92)])
	var shadow:=Polygon2D.new()
	shadow.polygon=outline
	shadow.position=Vector2(10,12)
	shadow.color=Color(0,0,0,0.55)
	jersey.add_child(shadow)
	var shirt:=Polygon2D.new()
	shirt.polygon=outline
	shirt.color=Color("101010")
	jersey.add_child(shirt)
	for stripe in [[Vector2(112,96),Vector2(60,206)],[Vector2(402,96),Vector2(454,206)]]:
		var trim:=Line2D.new()
		trim.points=PackedVector2Array(stripe)
		trim.width=10
		trim.default_color=Color("e8e8e8")
		jersey.add_child(trim)
	for cuff in [[Vector2(22,214),Vector2(94,244)],[Vector2(492,214),Vector2(420,244)]]:
		var line:=Line2D.new()
		line.points=PackedVector2Array(cuff)
		line.width=9
		line.default_color=PAPER
		jersey.add_child(line)
	var collar:=Line2D.new()
	collar.points=PackedVector2Array([Vector2(180,40),Vector2(214,56),Vector2(257,62),Vector2(300,56),Vector2(334,40)])
	collar.width=9
	collar.default_color=PAPER
	jersey.add_child(collar)
	var edge:=Line2D.new()
	edge.points=outline
	edge.closed=true
	edge.width=3
	edge.default_color=Color("bdbdbd")
	jersey.add_child(edge)
	for i in 7:
		gift_rect(jersey,136+i*40,200,1,270,Color("1c1c1c"))
	var name_label:=Label.new()
	name_label.text="GRISE"
	name_label.position=Vector2(116,96)
	name_label.size=Vector2(282,70)
	name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size",52)
	name_label.add_theme_color_override("font_color",PAPER)
	jersey.add_child(Art.headline(name_label))
	var number:=Label.new()
	number.text="09"
	number.position=Vector2(116,150)
	number.size=Vector2(282,240)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size",200)
	number.add_theme_color_override("font_color",PAPER)
	number.add_theme_constant_override("outline_size",10)
	number.add_theme_color_override("font_outline_color",Color("3a3a3a"))
	jersey.add_child(Art.headline(number))
	var crest_label:=Label.new()
	crest_label.text="SATURDAY   EGOIST"
	crest_label.position=Vector2(116,420)
	crest_label.size=Vector2(282,40)
	crest_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	crest_label.add_theme_font_size_override("font_size",16)
	crest_label.add_theme_color_override("font_color",Color("9a9a9a"))
	jersey.add_child(crest_label)
	return jersey

func ending():
	screen("final","FIRMA    /    "+state.club)
	var signed_deal:bool=state.flags.get("signed",false)
	box(45,106,1190,450,PAPER)
	box(45,106,1190,9,BLUE)
	Art.headline(txt("CONTRATTO DI INGAGGIO",81,135,818,79,46,BLACK))
	txt("IT–01   /   "+state.club.to_upper()+"     •     N° 09",84,216,750,48,23,BLUE)
	var terms:="Marco «Grise» entra in squadra come punta centrale.\nPrimo impegno: sabato, al solito campo.\nClausola speciale: il settimo gol si conta."
	for club in NEL.data:
		if club.id==state.flags.get("nel_club_id","") and club.has("clause"): terms+="\n"+club.clause
	txt(terms,83,271,757,128,23,BLACK)
	txt("PROVE VINTE   %d / 6      +      %d XP      +      LIV. %d"%[state.wins,state.xp,1+int(state.xp/60)],84,405,749,47,19,BLUE)
	box(84,516,586,2,BLACK)
	Art.headline(txt("Marco   /   Grise" if signed_deal else "In attesa della firma",86,456,660,56,28,BLACK))
	page_art(2 if signed_deal else 6,822,137,383,383)
	if signed_deal:
		btn("Apri il regalo",56,592,272,reveal_gift,true)
		btn("Carta giocatore",344,592,260,player_card)
		btn("Salva contratto PNG",621,592,298,save_print.bind("Contratto",Rect2(45,106,1190,450)))
	else:
		btn("Firma come Grise",56,592,330,sign_deal,true)

func sign_deal():
	state.flags.signed=true
	write_slot()
	ending()

func player_card():
	screen("card","GRISE    /    CARTA GIOCATORE")
	box(50,102,1180,458,PAPER)
	page_art(2,59,111,440,440)
	Art.headline(txt("09   /   GRISE",538,127,663,99,62,BLACK))
	txt(state.club.to_upper()+"   •   PUNTA CENTRALE",542,230,631,53,24,BLUE)
	txt("CONTROLLO     %d       INTESA     %d       RIVALITÀ     %d"%[65+state.skill,state.bond,state.rival],541,304,653,62,20,BLACK)
	txt("LIVELLO  %d     /     %d XP     /     %d PROVE VINTE"%[1+int(state.xp/60),state.xp,state.wins],541,374,651,61,21,BLACK)
	txt("Finalizzatore" if state.rival>state.bond else "Regista offensivo",542,459,621,62,31,BLUE)
	btn("Contratto",57,592,250,ending)
	btn("Salva carta PNG",329,592,275,save_print.bind("Carta",Rect2(50,102,1180,458)),true)

func save_print(kind:String,area:Rect2):
	if export_busy or DisplayServer.get_name()=="headless": return
	export_busy=true
	var source:=layer
	source.modulate.a=1
	await RenderingServer.frame_post_draw
	export_busy=false
	if not is_instance_valid(source) or source!=layer: return
	var shot:=get_viewport().get_texture().get_image()
	if shot==null or shot.is_empty():
		txt("Cattura non disponibile",57,655,1080,40,17,GOLD)
		return
	var ratio:=Vector2(shot.get_size())/get_viewport().get_visible_rect().size
	var cut:=shot.get_region(Rect2i(Rect2((layer.position+area.position)*ratio,area.size*ratio)))
	var filename:="Grise_%s_%d.png"%[kind,int(Time.get_unix_time_from_system())]
	var path:=OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(filename)
	var err:=cut.save_png(path)
	if err!=OK:
		path=ProjectSettings.globalize_path("user://"+filename)
		err=cut.save_png(path)
	if not layer.has_node("Receipt"):
		txt("",57,655,1145,50,16,GOLD).name="Receipt"
	layer.get_node("Receipt").text="Salvato in "+path if err==OK else "Salvataggio non riuscito"


# ---- Chapter 06: scouting, auction, offers, signing and final duel (V9.7.4) ----
# The trial reward is granted once by advance() after the duel, as before.
# Market progress lives in flags.nel_market and is replayed deterministically.
func market_state()->Dictionary:
	var m:Variant=state.flags.get("nel_market")
	if not m is Dictionary or m.get("step") not in MARKET_STEPS or not m.get("levers") is Array:
		m={"step":"scout","levers":[]}
		state.flags["nel_market"]=m
	return m

func market_offers()->Array:
	return MARKET.auction(MARKET.profile(state),market_state().levers)

func club_by_id(id:String)->Dictionary:
	for club in NEL.data:
		if club.id==id: return club
	return {}

func enter_market():
	if state.ch!=6 or state.stage!="result" or state.flags.get("nel_duel",false): return
	state.flags["nel_trial_won"]=state.won
	state.flags["nel_trial_result"]=state.result
	state.flags["nel_market"]={"step":"scout","levers":[]}
	state.stage="market"
	route()

func market_step(step:String):
	market_state().step=step
	route()

func market_screen():
	var m:=market_state()
	screen("market","06   /   MERCATO   •   "+state.club.to_upper())
	match m.step:
		"scout": market_scout()
		"auction": market_auction()
		"offers","sign": market_offers_screen(m.step=="sign")
		"duel": market_duel()

func market_header(title:String,note:String):
	box(36,102,1208,586,PAPER)
	Art.headline(txt(title,62,110,1155,62,38,BLACK))
	txt(note,65,170,1150,40,21,BLUE)

func market_scout():
	market_header("SCOUTING","Gli osservatori della lega hanno visto il tuo provino. Ecco quanto interessi ai cinque club.")
	var rows:Array=MARKET.scouting(MARKET.profile(state))
	for i in rows.size():
		var club:=club_by_id(rows[i].id)
		var y:int=215+i*76
		var value:int=rows[i].interest
		box(63,y,1155,70,Color("dce5f1"))
		box(63,y,6,70,Color(club.accent))
		crest(club,78,y+7)
		txt(club.name,147,y+3,300,36,22,BLACK)
		txt(club.master,147,y+33,300,34,17,BLUE)
		box(470,y+27,500,16,Color("b7c7da"))
		box(470,y+30,5*value,16,Color(club.accent))
		txt("INTERESSE  %d"%value,990,y+3,220,36,19,BLACK).name="Interest"+str(i)
		txt("Grado  "+MARKET.grade(value),990,y+34,220,36,19,BLUE)
	btn("Apri l'asta   →",950,628,266,market_step.bind("auction"),true).name="ToAuction"

func market_auction():
	var m:=market_state()
	var round_index:int=m.levers.size()
	if round_index>=MARKET.ROUNDS:
		market_step("offers")
		return
	market_header("ASTA   /   ROUND %d di %d"%[round_index+1,MARKET.ROUNDS],"Su quale richiesta spingi? I club rilanciano di più dove sono più forti.")
	var offers:=market_offers()
	for i in offers.size():
		var offer:Dictionary=offers[i]
		var club:=club_by_id(offer.id)
		var y:int=219+i*62
		box(63,y,1155,56,Color("dce5f1"))
		box(63,y,6,56,Color(club.accent))
		txt(club.name,84,y,300,56,21,BLACK)
		txt("Ingaggio ¥%d M     Minuti %d%%     Libertà %d/9"%[MARKET.salary(offer.money),MARKET.minutes_percent(offer.minutes),offer.freedom],400,y,800,56,19,BLUE)
	for i in MARKET.LEVERS.size():
		btn(MARKET.LEVER_NAMES[i],68+386*i,612,370,market_lever.bind(i),i==0).name="Lever"+str(i)

func market_lever(i:int):
	if state.stage!="market" or market_state().step!="auction" or i<0 or i>=MARKET.LEVERS.size(): return
	var m:=market_state()
	if m.levers.size()>=MARKET.ROUNDS: return
	m.levers.append(i)
	if m.levers.size()>=MARKET.ROUNDS: m.step="offers"
	route()

func market_offers_screen(signing:bool):
	market_header("OFFERTE" if not signing else "FIRMA","Ordinate per valore complessivo." if not signing else "Scegli il club con cui firmare. La sfida conclusiva si gioca con la sua maglia.")
	var offers:=market_offers()
	for i in offers.size():
		var offer:Dictionary=offers[i]
		var club:=club_by_id(offer.id)
		var y:int=215+i*76
		box(63,y,1155,70,Color("dce5f1"))
		box(63,y,6,70,Color(club.accent))
		crest(club,78,y+7)
		txt(club.name,147,y+3,300,36,22,BLACK)
		txt("Valore %d"%offer.value,147,y+33,300,34,17,BLUE)
		txt("Ingaggio ¥%d M\nMinuti %d%%   Libertà %d/9"%[MARKET.salary(offer.money),MARKET.minutes_percent(offer.minutes),offer.freedom],470,y+4,500,72,20,BLACK)
		if signing: btn("Firma",985,y+8,211,sign_club.bind(offer.id)).name="Sign"+offer.id
	if not signing: btn("Scegli il club   →",950,628,266,market_step.bind("sign"),true).name="ToSign"

func sign_club(id:String):
	if state.stage!="market" or market_state().step!="sign": return
	var offer:=MARKET.find_offer(market_offers(),id)
	if offer.is_empty(): return
	state.club=club_by_id(id).name
	state.flags["nel_signed_id"]=id
	state.flags["nel_offer"]=offer
	market_state().step="duel"
	route()

func market_duel():
	var club:=club_by_id(str(state.flags.get("nel_signed_id","")))
	if club.is_empty():
		market_step("sign")
		return
	market_header("SFIDA CONCLUSIVA","Kaiser ti aspetta con la maglia %s. Chemical Reaction: tre passaggi e un gol."%club.name)
	crest(club,78,230,layer,2.0)
	txt("Il contratto non è ancora firmato. Dimostra che le tue caratteristiche sono sufficienti.",230,230,950,100,26,BLACK)
	btn("Inizia la sfida",68,612,370,start_duel,true).name="StartDuel"
	btn("Cambia club",452,612,260,market_step.bind("sign"))

func start_duel():
	if state.stage!="market" or market_state().step!="duel": return
	state.flags["nel_duel"]=true
	state.tries=0
	begin()

func duel_result():
	var club:=club_by_id(str(state.flags.get("nel_signed_id","")))
	screen("result","06   /   SFIDA CONCLUSIVA")
	box(36,102,1208,586,PAPER)
	crest(club,78,150,layer,2.0)
	Art.headline(txt("DUELLO VINTO" if state.won else "DUELLO PERSO",230,140,950,80,52,BLACK))
	txt(state.result,230,230,950,50,24,BLUE)
	txt("Kaiser  /  Non male, piccolo egoista." if state.won else "Kaiser  /  Succede. Il contratto resta, la prossima volta no.",230,300,950,80,26,BLACK)
	txt("+%d XP"%(25 if state.won else 10),230,400,300,50,26,BLUE)
	btn("Riprova",72,600,250,begin)
	btn("Conferma   /   Firma",420,600,360,finish_duel,true)

func finish_duel():
	if state.ch!=6 or not state.flags.get("nel_duel",false): return
	var won:bool=state.won
	state.flags["nel_duel_won"]=won
	state.flags.erase("nel_duel")
	state.flags.erase("nel_market")
	if not test_mode: state.xp+=25 if won else 10
	state.won=bool(state.flags.get("nel_trial_won",true))
	state.result=str(state.flags.get("nel_trial_result",""))
	advance()
