extends CanvasLayer
## Private inspection viewport. No writes to match state or imported resources.
const Probe = preload("sole_probe.gd")
const Style = preload("character_style.gd")
const Weights = preload("weights.gd")
const Face = preload("res://engine/facial_controller.gd")
const ROSTER = ["Grise","Isagi","Bachira","Rin","Barou","Nagi","Kaiser","Isagi HD"]
const CLIPS = ["Idle","Run","Sprint","Pass","Shot","Receive"]
const MINT = Color("5af4cb")
const GOLD = Color("ffc264")
const WHITE = Color("e4efff")
const MUTED = Color("96aec7")
var probe
var view: SubViewport
var camera: Camera3D
var overlay: Control
var actors := []
var model: OptionButton
var clip: OptionButton
var expression: OptionButton
var joint: OptionButton
var compare: Button
var bones: Button
var feet: Button
var heat: Button
var toon: Button
var play: Button
var scrub: HSlider
var readout: Label
var stats: Label
var info: Label
var standard: Button
var direct: Button
var elapsed := 0.0
var duration := 1.0
var speed := 1.0
var running := true
var yaw := 0.36
var pitch := 0.09
var distance := 3.55
var aim := 0.97
var comparison_cache := {}

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("091323")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font_size = 17
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal":Color("1a304a"),"hover":Color("254563"),"pressed":Color("09675f"),"disabled":Color("142235"),"focus":Color.TRANSPARENT}[state]
		box.set_corner_radius_all(7)
		box.content_margin_left = 12
		box.content_margin_right = 12
		if state == "focus":
			box.set_border_width_all(1)
			box.border_color = MINT
		for type in ["Button","OptionButton"]: theme.set_stylebox(state,type,box)
	bg.theme = theme
	var margin := MarginContainer.new()
	bg.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+side,16)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	layout.add_theme_constant_override("separation",10)
	var header := row(layout)
	label(header,"EGO  /  MOTION LAB",MINT,24)
	label(header,"   5.10.0    •    DEMO",MUTED,15)
	stats = label(header,"",MUTED)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button(header,"Chiudi  ×",close_lab)
	var main := row(layout)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var screen := SubViewportContainer.new()
	screen.stretch = true
	screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(screen)
	view = SubViewport.new()
	view.own_world_3d = true
	screen.add_child(view)
	overlay = Control.new()
	screen.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(draw_overlay)
	overlay.gui_input.connect(orbit)
	stage()
	var panel := VBoxContainer.new()
	main.add_child(panel)
	panel.custom_minimum_size.x = 354
	panel.add_theme_constant_override("separation",7)
	label(panel,"01    MODELLO  /  CLIP",MINT,14)
	var selectors := row(panel)
	model = menu(selectors,ROSTER,func(_i): rebuild(true))
	clip = menu(selectors,CLIPS,func(_i): start_clip())
	clip.select(4)
	expression = menu(panel,["Neutral","Blink","Focus","Joy","Effort","Surprise"],func(_i): sample_pose())
	var pair := row(panel)
	compare = toggle(pair,"Confronta",false,func(): rebuild(false))
	toon = toggle(pair,"Toon",true,func(): rebuild(false))
	label(panel,"02    ANALISI",MINT,14)
	var toggles := row(panel)
	bones = toggle(toggles,"Scheletro",false,redraw)
	feet = toggle(toggles,"Appoggi",true,redraw)
	heat = toggle(toggles,"Pesi",false,func(): rebuild(false))
	joint = menu(panel,[],func(_i):
		if heat.button_pressed: rebuild(false)
		else: redraw())
	info = label(panel,"",MUTED,15)
	var cameras := row(panel)
	button(cameras,"Corpo",func(): frame_view(0.36,0.97,3.55))
	button(cameras,"Profilo",func(): frame_view(PI/2,0.97,3.55))
	button(cameras,"Volto",func(): frame_view(0,1.67,0.94))
	var zoom := row(panel)
	button(zoom,"−",func(): zoom_by(1.2))
	button(zoom,"Piedi",func(): frame_view(1.25,0.3,1.55))
	button(zoom,"+",func(): zoom_by(0.83))
	label(panel,"03    RILASCIO PALLA  /  MOTORE",MINT,14)
	var marks := row(panel)
	standard = button(marks,"Normale  290 ms",func(): release_pose(0.29))
	direct = button(marks,"Prima  100 ms",func(): release_pose(0.10))
	var bar := row(layout)
	play = button(bar,"Pausa",toggle_run)
	button(bar,"−1 f",func(): step(-1))
	button(bar,"+1 f",func(): step(1))
	scrub = HSlider.new()
	scrub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrub.custom_minimum_size = Vector2(260,44)
	scrub.step = 0.0001
	bar.add_child(scrub)
	scrub.value_changed.connect(seek_pose)
	readout = label(bar,"",WHITE,16)
	readout.custom_minimum_size.x = 202
	var rate := menu(bar,["0.10×","0.25×","0.50×","1.00×","1.75×"],func(i): speed = [0.1,0.25,0.5,1.0,1.75][i])
	rate.select(3)
	rate.size_flags_horizontal = Control.SIZE_SHRINK_END
	rebuild(true)

func row(parent: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",8)
	parent.add_child(h)
	return h

func label(parent: Node, words: String, color: Color, px := 16) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func button(parent: Node, words: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(78,44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if parent.get_parent() is VBoxContainer and parent.get_parent().custom_minimum_size.x > 0 else Control.SIZE_FILL
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func toggle(parent: Node, words: String, active: bool, action: Callable) -> Button:
	var b := button(parent,words,action)
	b.toggle_mode = true
	b.button_pressed = active
	return b

func menu(parent: Node, items: Array, action: Callable) -> OptionButton:
	var m := OptionButton.new()
	for item in items: m.add_item(item)
	m.custom_minimum_size.y = 44
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(m)
	m.item_selected.connect(action)
	return m

func stage() -> void:
	camera = Camera3D.new()
	camera.fov = 36
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("11233c")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("a6bfe0")
	camera.environment.ambient_light_energy = 0.65
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38,-32,0)
	view.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30,30)
	prop(view,floor_mesh,Color("162f48"),Vector3.ZERO)
	for i in range(-10,11):
		for axis in [0,1]:
			var strip := BoxMesh.new()
			strip.size = Vector3(10,0.001,0.006) if axis else Vector3(0.006,0.001,10)
			prop(view,strip,Color("25445d"),Vector3(0,0,i*0.5) if axis else Vector3(i*0.5,0,0))

func prop(parent: Node, mesh: Mesh, color: Color, pos: Vector3) -> void:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos

func has_baseline(who: String) -> bool:
	if not comparison_cache.has(who):
		var path := "res://assets/"+who+".glb"
		comparison_cache[who] = false
		if ResourceLoader.exists(path):
			var probe := (load(path) as PackedScene).instantiate()
			var rig := probe.find_child("Skeleton3D",true,false) as Skeleton3D
			comparison_cache[who] = rig != null and rig.find_bone("Foot_R") >= 0
			probe.free()
	return comparison_cache[who]

func rebuild(reset: bool) -> void:
	for a in actors: a.root.free()
	actors.clear()
	var who: String = ROSTER[model.selected].get_slice(" ",0)
	compare.disabled = not has_baseline(who)
	if compare.disabled: compare.button_pressed = false
	compare.tooltip_text = "Nessun rig di partita compatibile" if compare.disabled else "Stessa fase del gesto, durata normalizzata"
	var dual := compare.button_pressed
	var path := "res://lab/models/"+who+("_HD" if model.selected == 7 else "_GAME")+".glb"
	add_actor(path,0.76 if dual else 0.0,false)
	if dual: add_actor("res://assets/"+who+".glb",-0.76,true)
	toon.disabled = heat.button_pressed
	expression.disabled = heat.button_pressed
	info.text = "Blu  0%     Verde  50%     Oro  100%" if heat.button_pressed else "Trascina per ruotare  ·  Rotella per zoom"
	if reset:
		frame_view(0.36,0.97,3.55)
		start_clip()
	else: sample_pose()

func add_actor(path: String, x: float, old: bool) -> void:
	var base := Node3D.new()
	view.add_child(base)
	base.position.x = x
	var body := (load(path) as PackedScene).instantiate()
	base.add_child(body)
	var rig := body.find_child("Skeleton3D",true,false) as Skeleton3D
	var anim := body.find_child("AnimationPlayer",true,false) as AnimationPlayer
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var face := Face.new()
	face.bind(body)
	if not old:
		probe = Probe.new()
		probe.bind(body,rig)
	if not old and joint.item_count == 0:
		for i in rig.get_bone_count(): joint.add_item(rig.get_bone_name(i))
		joint.select(rig.find_bone("LowerLeg.R"))
	if heat.button_pressed:
		var bone := joint.text
		if old: bone = bone.replace("LowerLeg","Shin").replace("UpperLeg","Thigh").replace("LowerArm","Forearm").replace(".","_")
		for mi in body.find_children("*","MeshInstance3D",true,false): Weights.paint(mi,bone)
	elif toon.button_pressed:
		var style := Style.new()
		style.apply_style(body)
		style.free()
	var ball := SphereMesh.new()
	ball.radius = 0.11
	ball.height = 0.22
	prop(base,ball,GOLD,Vector3(0,0.11,0.42))
	actors.append({"root":base,"rig":rig,"anim":anim,"face":face,"old":old})

func start_clip() -> void:
	elapsed = 0
	duration = actors[0].anim.get_animation(clip.text).length
	scrub.max_value = duration
	standard.disabled = clip.selected not in [3,4]
	direct.disabled = standard.disabled
	sample_pose()

func sample_pose() -> void:
	for a in actors:
		var anim: AnimationPlayer = a.anim
		if anim.assigned_animation != clip.text: anim.play(clip.text,0)
		anim.seek(elapsed/duration*anim.get_animation(clip.text).length,true)
		if not heat.button_pressed:
			a.face.reset()
			a.face.step(0,expression.text)
	scrub.set_value_no_signal(elapsed)
	readout.text = "%05.3f / %.2f s    f %02d" % [elapsed,duration,roundi(elapsed*30)]
	redraw()

func toggle_run() -> void:
	running = not running
	play.text = "Pausa" if running else "Avvia"

func seek_pose(t: float) -> void:
	if running: toggle_run()
	elapsed = clampf(t,0,duration)
	sample_pose()

func release_pose(delay: float) -> void:
	seek_pose(delay*1.75)

func step(direction: int) -> void:
	seek_pose((roundi(elapsed*30)+direction)/30.0)

func _process(dt: float) -> void:
	if running:
		elapsed = fmod(elapsed+dt*speed,duration)
		sample_pose()
	stats.text = "%d FPS    /    %d draw call    " % [Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]

func frame_view(angle: float, height: float, dist: float) -> void:
	yaw = angle
	pitch = 0.06
	aim = height
	distance = dist
	redraw()

func zoom_by(factor: float) -> void:
	distance = clampf(distance*factor,0.55,7)
	redraw()

func orbit(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_by(0.9)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1.1)
	if e is InputEventScreenDrag:
		yaw -= e.relative.x*0.008
		pitch = clampf(pitch+e.relative.y*0.006,-0.5,1.22)
		redraw()
	if e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= e.relative.x*0.008
		pitch = clampf(pitch+e.relative.y*0.006,-0.5,1.22)
		redraw()

func redraw() -> void:
	var focus := Vector3(0,aim,0)
	var radius := maxf(distance,3.6) if actors.size()==2 else distance
	camera.position = focus + radius*Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	camera.look_at(focus)
	overlay.queue_redraw()

func project(point: Vector3) -> Vector2:
	return camera.unproject_position(point)

func draw_overlay() -> void:
	var font := ThemeDB.fallback_font
	for a in actors:
		var rig: Skeleton3D = a.rig
		var points: Array[Vector3] = []
		var accent: Color = GOLD if a.old else MINT
		for i in rig.get_bone_count():
			var p := rig.global_transform * rig.get_bone_global_pose(i).origin
			points.append(p)
			if camera.is_position_behind(p): continue
			var parent := rig.get_bone_parent(i)
			if bones.button_pressed and parent >= 0 and not camera.is_position_behind(points[parent]):
				overlay.draw_line(project(points[parent]),project(p),accent,2,true)
				overlay.draw_circle(project(p),4,WHITE if rig.get_bone_name(i) != joint.text else GOLD)
			if feet.button_pressed and rig.get_bone_name(i).begins_with("Foot"):
				var floor_point := Vector3(p.x,0,p.z)
				if camera.is_position_behind(floor_point): continue
				overlay.draw_line(project(p),project(floor_point),accent,2)
				overlay.draw_circle(project(floor_point),5,accent)
		var idx := rig.find_bone("Foot_R" if a.old else "Foot.R")
		var ankle := points[idx]
		var x := 18.0 if actors.size()==1 or (a.old == (cos(yaw) >= 0)) else overlay.size.x*0.5+10
		var title := "PARTITA" if a.old else "LAB V2"
		var name_tag := "Isagi" if a.old and model.selected==7 else model.text
		overlay.draw_string(font,Vector2(x,30),"%s    /    %s    /    %d ossa" % [title,name_tag,points.size()],HORIZONTAL_ALIGNMENT_LEFT,-1,18,accent)
		if feet.button_pressed:
			if not a.old:
				var clearance: float = probe.gap(rig,a.root.position+Vector3(0,0.11,0.42))
				if is_finite(clearance):
					overlay.draw_string(font,Vector2(x,overlay.size.y-44),"Scarpa D  /  palla fissa    %+.1f cm" % (100*clearance),HORIZONTAL_ALIGNMENT_LEFT,-1,17,GOLD)
			var gap := ankle.distance_to(a.root.position+Vector3(0,0.11,0.42))
			overlay.draw_string(font,Vector2(x,overlay.size.y-18),"Caviglia D  ·  quota %.0f cm  /  centro palla %.0f cm" % [ankle.y*100,gap*100],HORIZONTAL_ALIGNMENT_LEFT,-1,15,WHITE)

func close_lab() -> void:
	if get_tree().current_scene == self: get_tree().quit()
	else: queue_free()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: close_lab()
			KEY_SPACE: toggle_run()
			KEY_LEFT: step(-1)
			KEY_RIGHT: step(1)
			_: return
		get_viewport().set_input_as_handled()
