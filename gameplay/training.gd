extends Node3D
const Football = preload("res://engine/football.gd")
const Arena = preload("res://engine/arena.gd")
const CameraRig = preload("res://engine/camera_rig.gd")
const Scenarios = preload("res://gameplay/scenarios.gd")
const MatchEngine = preload("res://gameplay/match_engine.gd")
const Defense = preload("res://engine/defense.gd")
var defense := Defense.new()
var defense_mode := false
var defense_index := 0
var match_model := MatchEngine.new()
var match_mode := false
var match_save_warning := ""
var match_retry: Button
var match_resume: Button
const AimOverlay = preload("res://interface/aim_overlay.gd")
const MODELS := [preload("res://assets/Grise.glb"),preload("res://assets/Isagi.glb"),preload("res://assets/Bachira.glb"),preload("res://assets/Rin.glb"),preload("res://assets/Barou.glb"),preload("res://assets/Nagi.glb"),preload("res://assets/BLMan.glb"),preload("res://assets/Isagi.glb"),preload("res://assets/Barou.glb")]
const TOON = preload("res://engine/toon.gdshader")
const OUTLINE = preload("res://engine/character_outline.gdshader")
const Face = preload("res://engine/facial_controller.gd")
var faces: Array[Face] = []
const Aura = preload("res://engine/flow_aura.gd")
var ally_aura: Aura
var enemy_aura: Aura
var flow_clock := 0.0
var flow_button: Button
var flow_meter: ProgressBar
var flow_label: Label
var lane_mesh: MeshInstance3D
const Sound = preload("res://engine/audio_director.gd")
var sound: Sound
var audio_menu: Control
var audio_sliders: Dictionary = {}
var replay_sound_index := -1
var audio_events: Array = []

const EgoTheme = preload("res://interface/ego_theme.gd")
var pause_menu: Control
var outcome_panel: PanelContainer
var outcome_title: Label
var outcome_detail: Label
var outcome_key := ""
var outcome_tween: Tween
var outcome_replay: Button
var outcome_next: Button
var identity_label: Label
var portrait: TextureRect
var live_top: Control
var live_bottom: Control
const PORTRAITS := [preload("res://assets/ui/grise.svg"),preload("res://assets/ui/isagi.svg"),preload("res://assets/ui/bachira.svg")]

const Editor = preload("res://interface/scenario_editor.gd")
const Library = preload("res://gameplay/scenario_library.gd")
var editor_layer: CanvasLayer
var editor: Editor
var editor_active := false
var custom_action: Dictionary = {}
var editor_button: Button
var before_editor_paused := false
func scenario_data() -> Array:
	if hero!=null and hero.level_index>=0:
		var m: Dictionary=hero.moment_data()
		return [str(hero.level().get("title","")),str(m.get("intro","")),m.get("positions",Scenarios.DATA[0][2]),0,true,-1]
	if defense_mode:
		var d: Array=Defense.DATA[defense_index]
		return [d[0],d[1],d[2],0,true,-1]
	if custom_action.is_empty(): return Scenarios.DATA[scenario]
	return [custom_action.name,custom_action.description,custom_action.positions,custom_action.passes,custom_action.goal,custom_action.receiver]

const Tape = preload("res://engine/replay_tape.gd")
var tape := Tape.new()
var replay_button: Button
var replay_ui: CanvasLayer
var replay_caption: Label
var replay_speed_button: Button
var replay_angle_button: Button
var replay_saved: Dictionary = {}
var replay_camera: Dictionary = {}
var auto_replay_age := -1.0
const REPLAY_ANGLES := ["Hero","Laterale","Porta"]

const NUMBERS := [9,11,8,10,13,7,1,6,14]
var sim = Football.new()
var camera: CameraRig
var actors: Array[Node3D] = []
var animators: Array[AnimationPlayer] = []
var clips: Array[String] = []
var markers: Array[Label3D] = []
var ball_model: MeshInstance3D
var holder_ring: MeshInstance3D
var trail_mesh: MeshInstance3D
var ui: CanvasLayer
var aim_overlay: AimOverlay
var scenario_select: OptionButton
var difficulty_select: OptionButton
var heading: Label
var objective: Label
var info: Label
var status: Label
var view_button: Button
var cinematic_button: Button
var next_button: Button
var rewind_button: Button
var pause_button: Button
var hint_labels: Array[Label] = []
var scenario := 0
var level := 1
var paused := false
var completed := false
var record := {}
var last_phase := ""
var last_owner := -1
var kick_age := 0.0
var receive_age := 10.0
var receive_actor := -1
var receive_origin := Vector3.ZERO
const FIRST_TOUCH_WINDOW := 0.45
const HERO_TOUCH_WINDOW := 1.5
const HeroMode = preload("res://gameplay/hero_mode.gd")
const HeroHud = preload("res://interface/hero_hud.gd")
var hero: HeroMode = null
var hero_hud: HeroHud
var hero_state := ""
var hero_age := 0.0
var hero_acc := 0.0
var hero_last_feedback := 0
var hero_seen_contact := 0
var tackle_age := 10.0
var tackle_actor := -1
const RECEIVE_SETTLE := 0.12
var direct_gesture := false
var keeper_pose_age := 10.0
var seen_contact := 0
var drag_kind := ""
var drag_points := PackedVector2Array()
var touch := {}
var pinch_active := false
var mobile_input := OS.get_name()=="Android" or OS.get_name()=="iOS" or OS.has_feature("mobile")
var mouse_gesture := false
var mouse_blocked := false
var mouse_point := Vector2.ZERO
var blocked_touch := {}
var native_events := 0
var mouse_events := 0
var touch_debug: Label
var last_tap := -10.0
var last_tap_pos := Vector2.ZERO
var camera_follow := false
var arena: Arena
var toon_cache := {}

const StoryArt = preload("res://story/art.gd")
var move_buttons:Array[Button]=[]
var manga:Control
var manga_anim:Tween
var story_score: Label
var story_face: Texture2D
signal story_concede
signal story_exit
signal story_finish(won: bool, detail: String)
signal story_turn(data: Dictionary)
var adventure := false
var standalone := false
# Ego Striker level played as a story finisher: "Continua" and giving up
# report to the campaign instead of the level map.
var story_hero := false
var story_hero_stars := 0
var story_hero_fails := 0
var boost := 0.0
var starting_flow := 100
var holder_override := 0

func _ready() -> void:
	set_process_input(true)
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("111b28")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("d6e7ff")
	env.environment.ambient_light_energy=0.54
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-66,-28,0)
	light.light_energy=1.28
	light.shadow_enabled=true
	light.directional_shadow_max_distance=60.0
	add_child(light)
	# Cool opposing fill makes silhouettes readable without mobile-costly spotlights.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-35,145,0)
	fill.light_color=Color("9fcaff")
	fill.light_energy=0.42
	fill.shadow_enabled=false
	add_child(fill)
	arena=Arena.new()
	add_child(arena)
	for i in range(MODELS.size()):
		var actor := Node3D.new()
		add_child(actor)
		var model = MODELS[i].instantiate()
		actor.add_child(model)
		apply_toon(model)
		var face := Face.new()
		face.bind(model,float(i)*0.51)
		faces.append(face)
		actors.append(actor)
		animators.append(model.find_child("AnimationPlayer",true,false) as AnimationPlayer)
		clips.append("")
		var label := Label3D.new()
		label.text=Football.PROFILES[i][0]+" #"+str(NUMBERS[i])
		label.font_size=38
		label.pixel_size=0.005
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.outline_size=5
		label.modulate=Color("a9eaff") if Football.allied(i) else Color("ffc1be")
		label.position.y=1.99
		actor.add_child(label)
		markers.append(label)
		var shirt_parent: Node3D = actor
		var rig := model.find_child("Skeleton3D",true,false) as Skeleton3D
		if rig!=null and rig.find_bone("Spine")>=0:
			var attachment := BoneAttachment3D.new()
			attachment.bone_name="Spine"
			rig.add_child(attachment)
			shirt_parent=attachment
		for side in [-1,1]:
			var number := Label3D.new()
			number.text=str(NUMBERS[i])
			number.font_size=64
			number.pixel_size=0.0017
			number.outline_size=0
			number.position=Vector3(0,0.205 if shirt_parent!=actor else 1.21,0.12*side)
			if side<0: number.rotation.y=PI
			shirt_parent.add_child(number)
	ball_model=MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius=Football.RADIUS
	sphere.height=Football.RADIUS*2.0
	ball_model.mesh=sphere
	var white := StandardMaterial3D.new()
	white.albedo_color=Color("f5f7ed")
	ball_model.material_override=white
	add_child(ball_model)
	# Visible dark panels on a three-dimensional football.
	for axis in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var panel := MeshInstance3D.new()
		var patch := SphereMesh.new()
		patch.radius=0.040
		patch.height=0.014
		panel.mesh=patch
		var ink := StandardMaterial3D.new()
		ink.albedo_color=Color("142033")
		panel.material_override=ink
		ball_model.add_child(panel)
		panel.position=axis*0.105
		panel.quaternion=Quaternion(Vector3.UP,axis)
	holder_ring=MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius=0.52
	torus.outer_radius=0.60
	holder_ring.mesh=torus
	var glow := StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color("8ff4ff")
	holder_ring.material_override=glow
	add_child(holder_ring)
	trail_mesh=MeshInstance3D.new()
	trail_mesh.mesh=ImmediateMesh.new()
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.albedo_color=Color("a2e8ff")
	trail_mesh.material_override=trail_mat
	add_child(trail_mesh)
	ally_aura=Aura.new()
	add_child(ally_aura)
	enemy_aura=Aura.new()
	add_child(enemy_aura)
	lane_mesh=MeshInstance3D.new()
	lane_mesh.mesh=ImmediateMesh.new()
	var lanes_material := StandardMaterial3D.new()
	lanes_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lanes_material.vertex_color_use_as_albedo=true
	lane_mesh.material_override=lanes_material
	lane_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lane_mesh)
	camera=CameraRig.new()
	camera.fov=CameraRig.HERO_FOV
	camera.far=120.0
	add_child(camera)
	camera.current=true
	sound=Sound.new()
	add_child(sound)
	load_record()
	build_ui()
	reset_scenario()

func apply_toon(node: Node) -> void:
	var mesh_instance := node as MeshInstance3D
	if mesh_instance!=null and mesh_instance.mesh!=null:
		for i in range(mesh_instance.mesh.get_surface_count()):
			var original = mesh_instance.mesh.surface_get_material(i)
			if original is StandardMaterial3D:
				var color: Color = original.albedo_color
				var surface_name: String = original.resource_name.to_lower()
				var outlined := surface_name in ["hair","hairlight","blue","bluelight","black"]
				var key := color.to_html()+str(outlined)
				if not toon_cache.has(key):
					var mat := ShaderMaterial.new()
					mat.shader=TOON
					mat.set_shader_parameter("base_color",color)
					if outlined:
						var ink := ShaderMaterial.new()
						ink.shader=OUTLINE
						mat.next_pass=ink
					toon_cache[key]=mat
				mesh_instance.set_surface_override_material(i,toon_cache[key])
	for child in node.get_children(): apply_toon(child)

func play_clip(i: int, name: String, loop: bool, speed: float=1.0) -> void:
	var player := animators[i]
	if player==null: return
	if clips[i]==name:
		player.speed_scale=speed
		return
	var key := StringName(name)
	if not player.has_animation(key):
		for candidate in player.get_animation_list():
			if str(candidate).get_file().to_lower()==name.to_lower(): key=candidate; break
	if not player.has_animation(key): return
	player.get_animation(key).loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	# The procedural clips are articulated rigid parts, not a weighted skeleton.
	player.speed_scale=1.0
	player.play(key,0.12)
	player.speed_scale=speed
	clips[i]=name

func reset_scenario() -> void:
	clear_manga()
	defense.reset_turn()
	if match_mode:
		match_model.discard()
		if match_model.integrated:
			defense_mode=match_model.defensive_turn()
			defense_index=match_model.defensive_index()
	if tape.playing: stop_replay()
	sound.clear()
	audio_events.clear()
	tape.clear()
	auto_replay_age=-1.0
	var d := scenario_data()
	var holder: int = holder_override if custom_action.is_empty() else int(custom_action.holder)
	sim.flow_enabled=true
	flow_clock=0.0
	var four: bool=match_mode and match_model.team_size==4
	if defense_mode:
		defense.setup(sim,defense_index,level,four,match_mode and match_model.integrated)
	else:
		var positions: Array = Football.expand_layout(d[2]) if four else d[2]
		if sim.pair_drill and holder==1:
			positions=positions.duplicate(true)
			positions[0]=d[2][1]
			positions[1]=d[2][0]
		sim.reset(positions,holder,level)
	if adventure:
		sim.players[0].control += boost
		sim.flow_charge = starting_flow
		if sim.pair_drill:
			for id in [2,5]: sim.players[id].pos = Vector3(80,0,80)
	sim.configure_memory(match_mode and match_model.integrated,match_model.memory_lanes() if match_mode else [])
	for i in range(actors.size()):
		actors[i].visible=i<sim.players.size() and not sim.benched(i)
		if i>=sim.players.size() and i<hint_labels.size(): hint_labels[i].hide()
	for face in faces: face.reset()
	arena.clear_effects()
	paused=false
	if audio_menu!=null: audio_menu.visible=false
	completed=match_mode and match_model.finished()
	last_phase=""
	last_owner=-1
	kick_age=0.0
	receive_age=10.0
	receive_actor=-1
	keeper_pose_age=10.0
	seen_contact=0
	cancel_gesture()
	reset_pointer_state()
	camera.story_angle=adventure and not defense_mode
	camera.reset_view(sim.players[holder].pos+Vector3.FORWARD*CameraRig.HERO_LOOK_AHEAD)
	if camera.story_angle:
		camera.story_view()
		camera.update_view(true)
	camera_follow=false
	for i in range(sim.players.size()):
		clips[i]=""
		play_clip(i,"Idle",true)
	update_hud()
	update_scene(0.0)
	update_flow_visuals(0.0)

func _physics_process(dt: float) -> void:
	if editor_active: return
	if tape.playing:
		step_replay(dt)
		return
	if not paused and not completed:
		if defense_mode and sim.phase=="defense_run": defense.tick(sim,dt)
		elif hero!=null: hero_step(dt)
		else: sim.tick(dt)
	sound.update_mix(dt,sim.phase in ["windup","flight","defense_run","burst"] or sim.flow_armed,paused)
	if not paused:
		if not direct_gesture: receive_age+=dt
		keeper_pose_age+=dt
		tackle_age+=dt
		if last_phase=="windup" and sim.phase=="flight":
			sound.cue("shot" if sim.kick_type=="shot" else "pass",sim.ball)
			if absf(sim.spin)>8.0: sound.cue("curve",sim.ball)
			if sim.flow_actor>=0: sound.cue("flow_"+str(sim.flow_actor),sim.players[sim.flow_actor].pos)
			if sim.rival_flow>=0: sound.cue("flow_"+str(sim.rival_flow),sim.players[sim.rival_flow].pos)
		if sim.phase in ["flight","defense_run","burst"]: sound.update_steps(dt,sim.players,sim.ball)
		if sim.contact_serial!=seen_contact:
			var contact_sound: String = {"catch":"catch","parry":"parry","receive":"receive","interception":"intercept","challenge":"challenge","deflection":"deflect","pass":"pass","shot":"shot"}.get(sim.last_contact,"")
			if not contact_sound.is_empty(): sound.cue(contact_sound,sim.ball)
			seen_contact=sim.contact_serial
			if sim.last_contact in ["catch","parry"]: keeper_pose_age=0.0
			update_hud()
		if sim.phase=="windup" or sim.phase=="flight": kick_age+=dt
		if sim.phase=="burst" and camera.mode==0:
			camera.focus=sim.ball+Vector3.FORWARD*CameraRig.HERO_LOOK_AHEAD
		if sim.phase=="flight": camera_follow=true
		elif sim.phase not in ["windup"]: camera_follow=false
		if sim.phase=="decision" and last_phase in ["flight","defense_run","burst"]:
			receive_actor=sim.owner if last_phase!="burst" else -1
			receive_origin=sim.first_touch_point if sim.first_touch_available else ball_model.position
			receive_age=10.0 if last_phase=="burst" else 0.0
			camera_follow=false
			camera.frame_decision(sim.players[sim.owner].pos)
		if camera_follow: camera.direct_action(sim.ball,sim.velocity,sim.kick_type,float(sim.spin))
		update_scene(dt)
		update_flow_visuals(dt)
		var was_completed := completed
		check_objective()
		if completed and not was_completed: sound.cue("success",sim.ball)
	if not paused: arena.tick_visuals(dt)
	if adventure and camera.cinematic_enabled and last_phase!=sim.phase:
		if sim.phase=="goal": show_manga(2,"GOL   /   "+str(sim.players[sim.kicker].name).to_upper())
		elif sim.phase=="lost": show_manga(7,"INTERCETTO")
		elif sim.phase=="windup" and sim.flow_actor>=0: show_manga(4,"FLOW")
	if sim.phase=="goal" and last_phase!="goal":
		sound.cue("net",sim.ball)
		sound.cue("goal",sim.ball)
		arena.goal_impact(sim.ball)
		var scorer: Vector3 = sim.players[sim.kicker].pos if sim.kicker>=0 else sim.ball
		camera.direct_goal(sim.ball,scorer)
	if sim.phase=="out" and last_phase!="out": sound.cue("out",sim.ball)
	arena.update_display(sim.phase,sim.passes)
	if last_phase!=sim.phase or last_owner!=sim.owner:
		update_hud()
		last_phase=sim.phase
		last_owner=sim.owner
	update_offscreen()
	arena.adjust_walls(camera.position)
	audio_events=sound.drain()
	if not paused:
		if tape.recording:
			tape.append_frame(visual_frame())
			if sim.phase not in ["windup","flight","defense_run","burst"]:
				tape.recording=false
				if sim.phase=="goal" and camera.cinematic_enabled: auto_replay_age=0.65
				update_hud()
		elif auto_replay_age>=0.0:
			auto_replay_age-=dt
			if auto_replay_age<=0.0:
				auto_replay_age=-1.0
				start_replay()

func update_scene(dt: float) -> void:
	for i in range(sim.players.size()):
		var p: Dictionary = sim.players[i]
		actors[i].position=p.pos
		var facing := atan2(p.face.x,p.face.z)
		actors[i].rotation.y=rotate_toward(actors[i].rotation.y,facing,dt*12.0) if dt>0.0 else facing
		if i==sim.kicker and sim.phase in ["windup","flight"] and kick_age<0.7:
			play_clip(i,"Shot" if sim.kick_type=="shot" else "Pass",false,1.75)
		elif i==receive_actor and receive_age<0.65 and sim.phase=="decision": play_clip(i,"Receive",false)
		elif p.vel.length()>5.5 and sim.phase in ["flight","defense_run","burst"]: play_clip(i,"Sprint",true,clampf(p.vel.length()/7.0,0.8,1.4))
		elif p.vel.length()>0.5 and sim.phase in ["flight","defense_run","burst"]: play_clip(i,"Run",true,clampf(p.vel.length()/5.0,0.8,1.5))
		else: play_clip(i,"Idle",true)
		var expression := "Neutral"
		if sim.phase=="goal": expression="Joy" if Football.allied(i) else "Surprise"
		elif sim.phase=="lost": expression="Surprise" if Football.allied(i) else "Focus"
		elif clips[i] in ["Shot","Sprint"]: expression="Effort"
		elif sim.phase=="flight" or sim.owner==i: expression="Focus"
		faces[i].step(dt,expression)
		if i==6:
			var lean: float = sin(clampf(keeper_pose_age/0.55,0.0,1.0)*PI)*float(sim.keeper_side)*0.65
			actors[i].rotation.z=lean
		# Sliding tackle / low keeper exit: body drops and tilts back for a moment.
		var slide: float = sin(clampf(tackle_age/0.6,0.0,1.0)*PI) if i==tackle_actor else 0.0
		actors[i].rotation.x=-slide*0.9
		actors[i].position.y-=slide*0.35
	if sim.phase=="decision" and receive_age<touch_window()+RECEIVE_SETTLE:
		ball_model.position=receive_origin.lerp(sim.ball,smoothstep(touch_window(),touch_window()+RECEIVE_SETTLE,receive_age))
	else:
		ball_model.position=sim.ball
	if sim.velocity.length()>0.1 and dt>0.0:
		var axis := Vector3.UP.cross(sim.velocity)
		if axis.length()>0.01: ball_model.rotate(axis.normalized(),sim.velocity.length()*dt/Football.RADIUS)
	holder_ring.visible=(sim.owner>=0 and sim.phase=="decision") or (defense_mode and sim.phase in ["defense_decision","defense_run"])
	if holder_ring.visible:
		var controlled: int=0 if sim.phase in ["defense_decision","defense_run"] else sim.owner
		holder_ring.position=sim.players[controlled].pos+Vector3.UP*0.025
	var mesh := trail_mesh.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if sim.trail.size()>1 and sim.phase in ["flight","defense_run","burst"]:
		mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in sim.trail: mesh.surface_add_vertex(p)
		mesh.surface_end()

func check_objective() -> void:
	if hero!=null:
		hero_check()
		return
	if match_mode and match_model.integrated:
		check_full_match()
		return
	if defense_mode:
		if not completed and (sim.phase=="defended" or (defense.recovered and sim.phase=="goal")):
			completed=true
			update_hud()
		return
	if match_mode:
		if match_model.finished() or not match_model.pending.is_empty(): return
		if sim.phase not in ["goal","lost","out"]: return
		var action: Array=scenario_data()
		var won: bool=sim.phase=="goal" and sim.passes>=action[3] and (action[5]<0 or sim.last_receiver==action[5])
		var explanation: String="Gol e obiettivo completato." if won else ("Gol senza i passaggi richiesti." if sim.phase=="goal" else sim.reason)
		match_model.stage(won,sim.passes,sim.history.size(),explanation)
		completed=won
		update_hud()
		return
	if completed: return
	var d: Array = scenario_data()
	var enough: bool = sim.passes>=d[3]
	var receiver_ok: bool = d[5]<0 or sim.last_receiver==d[5]
	if enough and receiver_ok and ((d[4] and sim.phase=="goal") or (not d[4] and sim.phase=="decision")):
		completed=true
		if custom_action.is_empty() and not adventure:
			record[str(scenario)+":"+str(level)]=true
			save_record()
		update_hud()

# Six playable situations. A possession change stays in the same scene.
func check_full_match() -> void:
	if match_model.finished() or not match_model.pending.is_empty(): return
	if sim.phase not in ["goal","lost","out","defended"]: return
	if sim.phase=="lost" and Football.rival_outfield(sim.owner):
		if not defense_mode or defense.recovered or defense.can_continue:
			if defense.prepare_autonomous(sim):
				defense_mode=true
				cancel_gesture()
				camera.frame_decision(sim.players[0].pos)
				update_hud()
				return
			if defense.opponent_actions>=Defense.MAX_POSSESSION_ACTIONS:
				sim.reason="Azione avversaria conclusa: nessun gol."
	var home: int=1 if sim.phase=="goal" else 0
	var away: int=1 if defense_mode and defense.goal_conceded else 0
	var explanation: String=sim.reason
	if home==1: explanation="Gol Team Grise."
	elif away==1: explanation="Gol Team Rin."
	elif sim.phase=="defended": explanation="Tiro bloccato: nessun gol."
	match_model.stage_score(home,away,sim.passes,sim.history.size(),explanation,sim.observed_lanes)
	completed=true
	update_hud()

func load_record() -> void:
	var file := FileAccess.open("user://training_51.json",FileAccess.READ)
	if file!=null:
		var data = JSON.parse_string(file.get_as_text())
		if data is Dictionary: record=data
func save_record() -> void:
	var file := FileAccess.open("user://training_51.json",FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(record))

func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text=text
	b.custom_minimum_size=Vector2(80,48)
	b.pressed.connect(func(): sound.click(); action.call())
	return b
func make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",EgoTheme.style(EgoTheme.PANEL,Color("34546f")))
	return panel

func ui_text(parent: Node, words: String, px: int, color: Color=Color("e4f2ff")) -> Label:
	var l := Label.new()
	l.text=words
	l.add_theme_font_size_override("font_size",px)
	l.modulate=color
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func build_ui() -> void:
	ui=CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme=EgoTheme.make_theme()
	aim_overlay=AimOverlay.new()
	root.add_child(aim_overlay)
	aim_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aim_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in range(MODELS.size()):
		var label := ui_text(root,"",13,Color("b0efff") if Football.allied(i) else Color("ffbab9"))
		label.add_theme_color_override("font_shadow_color",Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x",2)
		label.add_theme_constant_override("shadow_offset_y",2)
		hint_labels.append(label)
	var top := HBoxContainer.new()
	live_top=top
	root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left=16; top.offset_top=12; top.offset_right=-16; top.offset_bottom=76
	top.add_theme_constant_override("separation",10)
	if adventure:
		story_face=StoryArt.tile(StoryArt.INK,1)
		var board:=make_panel()
		board.add_theme_stylebox_override("panel",EgoTheme.style(Color("f0f5ff"),Color("1462f4"),2,9))
		top.add_child(board)
		story_score=ui_text(board,"GRISE   /   09",19,Color("0b245c"))
		story_score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		StoryArt.headline(story_score)
		story_score.custom_minimum_size.x=204
	var mission := make_panel()
	top.add_child(mission)
	mission.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var texts := VBoxContainer.new()
	mission.add_child(texts)
	heading=ui_text(texts,"",20,EgoTheme.CYAN)
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	objective=ui_text(texts,"",15,EgoTheme.MUTED)
	objective.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var right := make_panel()
	top.add_child(right)
	var right_row := HBoxContainer.new()
	right.add_child(right_row)
	pause_button=button("Ⅱ  Menu",toggle_pause)
	right_row.add_child(pause_button)
	var bottom := HBoxContainer.new()
	live_bottom=bottom
	root.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left=16; bottom.offset_right=-16; bottom.offset_top=-112; bottom.offset_bottom=-12
	bottom.add_theme_constant_override("separation",12)
	var flow_card := make_panel()
	flow_card.custom_minimum_size.x=344
	bottom.add_child(flow_card)
	var flow_row := HBoxContainer.new()
	flow_card.add_child(flow_row)
	portrait=TextureRect.new()
	portrait.custom_minimum_size=Vector2(64,72)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flow_row.add_child(portrait)
	var flow_col := VBoxContainer.new()
	flow_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	flow_row.add_child(flow_col)
	identity_label=ui_text(flow_col,"GRISE  /  #09",17)
	flow_label=ui_text(flow_col,"",13,EgoTheme.CYAN)
	flow_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	flow_meter=ProgressBar.new()
	flow_meter.max_value=100
	flow_meter.show_percentage=false
	flow_meter.custom_minimum_size.y=8
	flow_col.add_child(flow_meter)
	flow_button=button("FLOW",toggle_flow)
	EgoTheme.accent(flow_button)
	flow_row.add_child(flow_button)
	var command := make_panel()
	command.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bottom.add_child(command)
	var stack := VBoxContainer.new()
	command.add_child(stack)
	status=ui_text(stack,"",16,EgoTheme.CYAN)
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	stack.add_child(actions)
	view_button=button("Hero",cycle_view)
	actions.add_child(view_button)
	replay_button=button("Replay",start_replay)
	actions.add_child(replay_button)
	rewind_button=button("↶ Rewind",rewind)
	actions.add_child(rewind_button)
	if adventure:
		for side in [-1,1]:
			var b:=button("Scatto",start_move.bind(side))
			actions.add_child(b)
			move_buttons.append(b)
	var stretch := Control.new()
	stretch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stretch.mouse_filter=Control.MOUSE_FILTER_IGNORE
	actions.add_child(stretch)
	next_button=button("Avanti →",next_scenario)
	EgoTheme.accent(next_button)
	actions.add_child(next_button)
	info=ui_text(root,"TRACCIA DAL PALLONE  ·  DISTANZA = POTENZA",14,EgoTheme.MUTED)
	info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	info.offset_left=20; info.offset_top=-140; info.offset_bottom=-118
	# Visible on every platform, above the pitch; never depends on feature tags.
	touch_debug=ui_text(root,"V"+str(ProjectSettings.get_setting("application/config/version"))+"  |  "+OS.get_name()+"  |  INPUT T:0 M:0",20,Color("79ddff"))
	touch_debug.position=Vector2(24,92)
	touch_debug.size=Vector2(840,32)
	touch_debug.add_theme_color_override("font_shadow_color",Color.BLACK)
	touch_debug.add_theme_constant_override("shadow_offset_x",2)
	touch_debug.add_theme_constant_override("shadow_offset_y",2)
	build_pause_menu(root)
	build_outcome(root)
	build_audio_menu(root)
	build_replay_ui()

func build_pause_menu(root: Control) -> void:
	pause_menu=Control.new()
	root.add_child(pause_menu)
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color=Color(0.015,0.035,0.065,0.78)
	pause_menu.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	pause_menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := make_panel()
	panel.custom_minimum_size.x=490
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	panel.add_child(col)
	ui_text(col,"BLUE LOCK  /  EGO ENGINE",15,EgoTheme.CYAN)
	ui_text(col,"PARTITA IN PAUSA",30)
	ui_text(col,"ALLENAMENTO",13,EgoTheme.MUTED)
	scenario_select=OptionButton.new()
	for i in range(Scenarios.DATA.size()): scenario_select.add_item("%02d · %s"%[i+1,Scenarios.DATA[i][0]])
	scenario_select.custom_minimum_size.y=48
	scenario_select.item_selected.connect(select_builtin)
	col.add_child(scenario_select)
	difficulty_select=OptionButton.new()
	for name in ["Assistita","Standard","Egoista","World Class"]: difficulty_select.add_item(name)
	difficulty_select.select(level)
	difficulty_select.item_selected.connect(func(i):
		if match_mode: return
		level=i
		reset_scenario())
	col.add_child(difficulty_select)
	var row := HBoxContainer.new()
	col.add_child(row)
	cinematic_button=button("Regia ON",toggle_cinematic)
	row.add_child(cinematic_button)
	row.add_child(button("Centra",center_camera))
	row.add_child(button("Reset",reset_scenario))
	editor_button=button("Scenario Lab",open_editor)
	var labs := HBoxContainer.new()
	col.add_child(labs)
	editor_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	labs.add_child(editor_button)
	if OS.is_debug_build() and ResourceLoader.exists("res://lab/models/Grise_GAME.glb"):
		labs.add_child(button("Motion Lab",open_motion_lab))
	var options := HBoxContainer.new()
	col.add_child(options)
	options.add_child(button("Audio e volumi",open_audio_menu))
	var defense_select := OptionButton.new()
	defense_select.add_item("Difesa · scegli prova")
	for d in Defense.DATA: defense_select.add_item(d[0])
	defense_select.item_selected.connect(func(i):
		if i>0: start_defense(i-1)
		defense_select.select(0))
	options.add_child(defense_select)
	var match_row := HBoxContainer.new()
	col.add_child(match_row)
	match_row.add_child(button("Nuovo 3v3",new_match))
	match_row.add_child(button("Nuovo 4v4",func(): new_match(true,4)))
	match_resume=button("Continua match",resume_match)
	match_row.add_child(match_resume)
	match_row.add_child(button("Allenamento",exit_match))
	var resume := button("RIPRENDI  →",toggle_pause)
	EgoTheme.accent(resume)
	col.add_child(resume)
	if adventure:
		for item in [scenario_select,difficulty_select,labs,options,match_row]: item.hide()
		col.add_child(button("Torna al blocco",func(): story_exit.emit()))
		col.add_child(button("Ritirati dalla prova",func(): story_concede.emit()))
	elif standalone:
		col.add_child(button("Torna al blocco" if story_hero else "Menu principale",func(): story_exit.emit()))
	pause_menu.visible=false

func build_outcome(root: Control) -> void:
	outcome_panel=make_panel()
	root.add_child(outcome_panel)
	outcome_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	outcome_panel.offset_left=-245; outcome_panel.offset_right=245
	outcome_panel.offset_top=-290; outcome_panel.offset_bottom=-150
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",6)
	outcome_panel.add_child(col)
	outcome_title=ui_text(col,"",25,EgoTheme.CYAN)
	outcome_detail=ui_text(col,"",15,EgoTheme.MUTED)
	outcome_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	col.add_child(row)
	match_retry=button("Riprova",rewind)
	row.add_child(match_retry)
	outcome_replay=button("Replay",start_replay)
	row.add_child(outcome_replay)
	outcome_next=button("Continua →",next_scenario)
	EgoTheme.accent(outcome_next)
	row.add_child(outcome_next)
	outcome_panel.visible=false

func update_outcome() -> void:
	if outcome_panel==null: return
	if hero!=null:
		outcome_panel.visible=false
		return
	if match_mode:
		update_match_outcome()
		return
	match_retry.visible=true
	match_retry.disabled=false
	outcome_next.text="Continua →"
	var key: String = "success" if completed else (sim.phase if sim.phase in ["goal","lost","out"] else "")
	var show: bool = not key.is_empty() and not paused
	outcome_panel.visible=show
	if not show:
		outcome_key=""
		return
	outcome_replay.disabled=tape.recording or tape.frames.size()<2
	outcome_next.visible=completed
	outcome_title.text="OBIETTIVO COMPLETATO" if completed else ("GOL!" if key=="goal" else "AZIONE INTERROTTA")
	outcome_title.modulate=Color("72f5ba") if completed else (EgoTheme.CYAN if key=="goal" else Color("ff9f91"))
	outcome_detail.text="Continua il percorso dell'Egoista." if completed else ("Completa anche i passaggi richiesti." if key=="goal" else sim.reason)
	if defense_mode:
		outcome_title.text=("TIRO BLOCCATO" if defense.blocked else "CONTROPIEDE RIUSCITO") if completed else "AZIONE INTERROTTA"
		outcome_detail.text=sim.reason
		outcome_next.text="Prossima difesa →"
	if outcome_key!=key:
		outcome_key=key
		if outcome_tween!=null: outcome_tween.kill()
		outcome_panel.modulate.a=0.0
		outcome_tween=create_tween()
		outcome_tween.tween_property(outcome_panel,"modulate:a",1.0,0.24)

func toggle_cinematic() -> void:
	cancel_gesture()
	camera.set_cinematic(not camera.cinematic_enabled)
	cinematic_button.text="Regia ON" if camera.cinematic_enabled else "Regia OFF"
	if camera.mode==0:
		if sim.phase=="flight": camera.direct_action(sim.ball,sim.velocity,sim.kick_type,float(sim.spin))
		elif sim.phase=="goal":
			var scorer: Vector3 = sim.players[sim.kicker].pos if sim.kicker>=0 else sim.ball
			camera.direct_goal(sim.ball,scorer)
		else: camera.frame_decision(sim.players[sim.owner].pos if sim.owner>=0 else sim.ball)

func cycle_view() -> void:
	cancel_gesture()
	camera.next_view()
	if camera.mode==0:
		if sim.phase=="flight": camera.direct_action(sim.ball,sim.velocity,sim.kick_type,float(sim.spin))
		else: camera.frame_decision(sim.players[sim.owner].pos if sim.owner>=0 else sim.ball)
	update_hud()
func center_camera() -> void:
	var point: Vector3 = sim.players[0].pos if defense_mode and not defense.recovered else (sim.players[sim.owner].pos if sim.owner>=0 else sim.ball)
	cancel_gesture()
	camera.reset_view(point+Vector3.FORWARD*CameraRig.HERO_LOOK_AHEAD)
	update_hud()
func rewind() -> void:
	clear_manga()
	if hero!=null:
		hero_rewind()
		return
	if match_mode and match_model.integrated:
		if match_model.finished(): return
		if defense_mode or sim.history.is_empty():
			reset_scenario()
			return
	if defense_mode and (not defense.recovered or sim.history.is_empty()):
		reset_scenario()
		return
	if match_mode and match_model.finished(): return
	if tape.playing: stop_replay()
	if sim.rewind():
		if match_mode: match_model.discard()
		after_rewind()

func after_rewind() -> void:
	sound.clear()
	sound.cue("rewind",sim.ball,false)
	audio_events.clear()
	tape.clear()
	auto_replay_age=-1.0
	arena.clear_effects()
	completed=false
	for i in range(clips.size()): clips[i]=""
	paused=false
	last_phase=""
	receive_age=10.0
	receive_actor=-1
	keeper_pose_age=10.0
	seen_contact=0
	camera_follow=false
	cancel_gesture()
	center_camera()
	update_flow_visuals(0.0)
	update_hud()
func next_scenario() -> void:
	if adventure:
		if paused or tape.playing: return
		if match_mode:
			if not match_model.confirm(): return
			story_turn.emit(match_model.serialize())
			if not match_model.finished():
				load_match_turn()
				return
			var score := match_model.score()
			story_finish.emit(score.x>score.y,"%s  %d – %d" % [match_model.verdict(),score.x,score.y])
		elif completed:
			story_finish.emit(true,"Prova superata · %d passaggi" % sim.passes)
		return
	if defense_mode and not match_mode:
		if not completed or paused or tape.playing: return
		defense_index=(defense_index+1)%Defense.DATA.size()
		reset_scenario()
		return
	if match_mode:
		if tape.playing or paused or not match_model.confirm(): return
		persist_match()
		if match_model.finished():
			completed=true
			update_hud()
		else:
			load_match_turn()
		return
	if not custom_action.is_empty():
		open_editor()
		return
	scenario=(scenario+1)%Scenarios.DATA.size()
	scenario_select.select(scenario)
	reset_scenario()
func toggle_pause() -> void:
	paused=not paused
	if audio_menu!=null: audio_menu.visible=false
	sound.update_mix(0.0,false,paused)
	if paused: sound.clear()
	cancel_gesture()
	reset_pointer_state()
	for i in range(sim.players.size()):
		var player: AnimationPlayer = animators[i]
		if player!=null and not String(player.assigned_animation).is_empty():
			if paused: player.pause()
			else: player.play()
	update_hud()
func update_hud() -> void:
	if heading==null: return
	if hero!=null:
		hero_update_hud()
		return
	var d: Array = scenario_data()
	heading.text=("CUSTOM  /  "+str(d[0])) if not custom_action.is_empty() else "ALLENAMENTO  %02d  /  %s"%[scenario+1,d[0]]
	objective.text=d[1]+"   |   Passaggi: %d / %d"%[sim.passes,d[3]]
	var text := "Palla: "+str(sim.players[sim.owner].name)+" · leggi gli spazi e disegna." if sim.owner>=0 else "Pallone in gioco · corsa e intercetto in tempo reale."
	if sim.reason!="": text=sim.reason
	if sim.phase=="windup": text="Di prima!" if sim.first_time_kick else "Esecuzione..."
	if sim.phase=="goal" and not completed: text="Gol, ma obiettivo passaggi non completato. Usa Rewind."
	if completed: text="PROVA CUSTOM COMPLETATA" if not custom_action.is_empty() else "PROVA COMPLETATA · "+str(record.size())+" record registrati."
	if paused: text="IN PAUSA · premi Riprendi."
	status.text=text
	pause_button.text="Riprendi" if paused else "Ⅱ  Menu"
	pause_menu.visible=paused
	update_outcome()
	next_button.disabled=not completed and custom_action.is_empty()
	next_button.text="Editor" if not custom_action.is_empty() else "Avanti →"
	rewind_button.disabled=sim.history.is_empty()
	view_button.text=CameraRig.MODES[camera.mode]
	if replay_button!=null: replay_button.disabled=tape.recording or tape.frames.size()<2 or sim.phase in ["flight","windup","defense_run","burst"]
	update_flow_hud()
	if match_resume!=null: match_resume.disabled=not FileAccess.file_exists(match_model.save_path)
	difficulty_select.disabled=match_mode
	if match_mode: update_match_hud()
	if adventure and story_score!=null:
		for i in move_buttons.size():
			var b:=move_buttons[i]
			b.text=("Dribbla" if sim.owner==0 else "Taglia")+(" SX" if i==0 else " DX")
			b.visible=sim.phase=="decision" and not completed and not sim.move_used and not paused
		if sim.phase=="burst": status.text=sim.reason
		if match_mode:
			var tally:=match_model.score()
			tally.x+=int(match_model.pending.get("home",0))
			tally.y+=int(match_model.pending.get("away",0))
			story_score.text="GRISE   %d – %d   RIVALI"%[tally.x,tally.y]
			heading.text="%dv%d    /    AZIONE %d DI %d"%[match_model.team_size,match_model.team_size,mini(match_model.results.size()+1,6),match_model.turn_count()]
		else:
			story_score.text="GRISE    /    09"
	if adventure and match_mode and match_model.results.size()==3 and sim.phase=="decision" and not paused:
		status.text="Isagi  /  Chiudono il centro. Prova ad allargare il gioco."
	if adventure and not match_mode:
		heading.text=("2v2   /   " if sim.pair_drill else "STORIA   /   ")+str(d[0])
		if completed: status.text="Prova superata. Continua la storia."
	if defense_mode and not match_mode: update_defense_hud()
	elif not defense_mode: info.text="TRACCIA DAL PALLONE  ·  DISTANZA = POTENZA"

func update_offscreen() -> void:
	if hint_labels.is_empty(): return
	var size := get_viewport().get_visible_rect().size
	for i in range(sim.players.size()):
		var label := hint_labels[i]
		if sim.benched(i):
			label.hide()
			continue
		var point: Vector3 = actors[i].position+Vector3.UP*1.1
		var screen := camera.unproject_position(point)
		var behind := camera.is_position_behind(point)
		if behind: screen=size-screen
		var rect := Rect2(36,86,size.x-72,maxf(1.0,size.y-230))
		label.visible=not paused and sim.phase=="decision" and (behind or not rect.has_point(screen))
		if label.visible:
			var edge := Vector2(clampf(screen.x,rect.position.x,rect.end.x-100),clampf(screen.y,rect.position.y,rect.end.y))
			label.text=("◀ " if screen.x<size.x/2 else "▶ ")+str(sim.players[i].name)
			label.position=edge

func cancel_gesture() -> void:
	if hero_hud!=null: hero_hud.clear_feedback()
	direct_gesture=false
	drag_kind=""
	if camera!=null: camera.set_aim_locked(false)
	drag_points.clear()
	if aim_overlay!=null:
		aim_overlay.set_points(drag_points)
		aim_overlay.set_sector(PackedVector2Array())
func near_ball(point: Vector2) -> bool:
	return sim.phase=="decision" and receive_age>=RECEIVE_SETTLE and not completed and sim.owner>=0 and not camera.is_position_behind(ball_model.position) and camera.unproject_position(ball_model.position).distance_to(point)<(84.0 if mobile_input else 58.0)
func start_drag(point: Vector2, forced: String="") -> void:
	if paused or (hero!=null and (hero_state!="play" or sim.phase!="decision")): return
	drag_kind=forced if forced!="" else ("defend" if near_defender(point) else ("aim" if near_ball(point) else "orbit"))
	if drag_kind=="defend":
		camera.set_aim_locked(true)
		drag_points=PackedVector2Array([camera.unproject_position(sim.players[0].pos+Vector3.UP*0.5)])
		aim_overlay.set_points(drag_points)
	if drag_kind=="aim":
		camera.set_aim_locked(true)
		direct_gesture=sim.first_touch_available and receive_age<touch_window()
		drag_points=PackedVector2Array([camera.unproject_position(ball_model.position)])
		if hero==null: aim_overlay.set_sector(gesture_sector())
		aim_overlay.set_points(drag_points)
func drag(point: Vector2, relative: Vector2) -> void:
	if paused: return
	match drag_kind:
		"aim","defend":
			if drag_points.is_empty() or drag_points[-1].distance_to(point)>3.0:
				drag_points.append(point)
				aim_overlay.set_points(drag_points)
				if hero!=null and drag_kind=="aim": hero_feedback(false)
		"orbit": camera.orbit(relative); view_button.text="Libera"
		"pan": camera.pan(relative); view_button.text="Libera"
func gesture_sector() -> PackedVector2Array:
	# Project a compact guide, not the entire 38 m boundary across the screen.
	# The actual range and angle are still enforced by the simulation.
	var origin: Vector3 = sim.ball
	var face: Vector3 = sim.players[sim.owner].face
	var polygon := PackedVector2Array([camera.unproject_position(origin)])
	for i in range(25):
		var angle := deg_to_rad(lerpf(-Football.GESTURE_HALF_ANGLE,Football.GESTURE_HALF_ANGLE,i/24.0))
		var p := origin+face.rotated(Vector3.UP,angle)*2.8
		if camera.is_position_behind(p): return PackedVector2Array()
		polygon.append(camera.unproject_position(p))
	polygon.append(polygon[0])
	return polygon

func screen_target(point: Vector2) -> Variant:
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var goal = Plane(Vector3(0,0,1),-Football.HALF_LENGTH).intersects_ray(origin,direction)
	if goal is Vector3 and absf(goal.x)<=Football.GOAL_HALF+0.35 and goal.y>=Football.RADIUS and goal.y<=Football.GOAL_HEIGHT+0.25:
		return goal
	var ground = Plane(Vector3.UP,Football.RADIUS).intersects_ray(origin,direction)
	if ground is Vector3:
		if absf(ground.x)>Football.HALF_WIDTH or absf(ground.z)>Football.HALF_LENGTH: return null
	return ground

# Compare the entire drawn gesture with the projected free-flight path, up to its target.
func fit_error(destination: Vector3, bend: float, _chord: Vector2) -> float:
	var path: PackedVector3Array = sim.preview_path(destination,"auto",bend,1.0,direct_gesture)
	if path.size()<2: return INF
	var line := PackedVector2Array()
	var normal := Vector3.FORWARD if sim.automatic_goal(destination) else Vector3(destination.x-path[0].x,0,destination.z-path[0].z).normalized()
	for i in range(path.size()):
		var p := path[i]
		var reached := false
		if i>0:
			var before := (path[i-1]-destination).dot(normal)
			var after := (p-destination).dot(normal)
			if before<0.0 and after>=0.0:
				p=path[i-1].lerp(p,-before/(after-before))
				reached=true
		if camera.is_position_behind(p): break
		line.append(camera.unproject_position(p))
		if reached: break
	if line.size()<2: return INF
	# Compare in both directions so a tight drawn arc is not mistaken for
	# a nearly straight kick or a large loop through an unrelated region.
	var error := stroke_distance(drag_points,line)
	var reverse_error := stroke_distance(line,drag_points)
	return error+0.65*reverse_error+0.4*line[-1].distance_squared_to(drag_points[-1])+absf(bend)*0.25

func stroke_distance(source: PackedVector2Array, reference: PackedVector2Array) -> float:
	var error := 0.0
	var total := 0.0
	for i in range(1,source.size()):
		var weight := source[i].distance_to(source[i-1])
		var sample := source[i-1].lerp(source[i],0.5)
		var nearest := INF
		for j in range(1,reference.size()):
			var closest := Geometry2D.get_closest_point_to_segment(sample,reference[j-1],reference[j])
			nearest=minf(nearest,sample.distance_squared_to(closest))
		error+=nearest*weight
		total+=weight
	return error/maxf(total,1.0)

func aim_plan(point: Vector2) -> Dictionary:
	if drag_points.size()<2: return {}
	var destination = screen_target(point)
	if not destination is Vector3 or not sim.gesture_allowed(destination): return {}
	var chord := point-drag_points[0]
	if chord.length()<20.0: return {}
	var best := 0.0
	var best_error := fit_error(destination,0.0,chord)
	for i in range(-6,7):
		var bend := i/6.0
		var error := fit_error(destination,bend,chord)
		if error<best_error:
			best=bend
			best_error=error
	var center := best
	for i in range(-3,4):
		var bend := clampf(center+i*0.0277778,-1.0,1.0)
		var error := fit_error(destination,bend,chord)
		if error<best_error:
			best=bend
			best_error=error
	return {"destination":destination,"bend":best}

func end_drag(point: Vector2) -> void:
	if drag_kind=="defend":
		if not drag_points.is_empty() and drag_points[0].distance_to(point)>20.0:
			drag_points.append(point)
			submit_defense_gesture()
		cancel_gesture()
		return
	if hero!=null and drag_kind=="aim":
		if drag_points[-1].distance_to(point)>0.1:
			drag_points.append(point)
		hero_kick()
		cancel_gesture()
		return
	if drag_kind=="aim" and not drag_points.is_empty() and drag_points[0].distance_to(point)>20.0:
		if drag_points[-1].distance_to(point)>0.1: drag_points.append(point)
		var plan := aim_plan(point)
		if not plan.is_empty():
			if sim.kick(plan.destination,"auto",plan.bend,1.0,direct_gesture):
				kick_age=0.0
				auto_replay_age=-1.0
				update_flow_visuals(0.0)
				audio_events.clear()
				sound.drain()
				tape.begin(visual_frame())
				seen_contact=0
				keeper_pose_age=10.0
				update_hud()
		else: status.text="Fuori dal raggio di calcio: mira all'interno del campo e dell'imbuto."
	cancel_gesture()
func focus_nearest(point: Vector2) -> void:
	var closest := -1
	var dist := 65.0
	for i in range(sim.players.size()):
		var pos: Vector3 = actors[i].position+Vector3.UP*0.9
		if camera.is_position_behind(pos): continue
		var d := camera.unproject_position(pos).distance_to(point)
		if d<dist: dist=d; closest=i
	if closest>=0:
		cancel_gesture()
		camera.focus_player(actors[closest].position)
		update_hud()
func _unhandled_input(event: InputEvent) -> void:
	if get_node_or_null("CharacterLab") != null: return
	if editor_active: return
	if tape.playing:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: stop_replay()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q: camera.orbit(Vector2(45,0)); update_hud()
			KEY_E: camera.orbit(Vector2(-45,0)); update_hud()
			KEY_C: cycle_view()
			KEY_F: toggle_flow()
			KEY_SPACE: center_camera()
			KEY_R: rewind()
			KEY_ESCAPE: toggle_pause()
	if paused: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT: return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP and event.pressed: camera.zoom(0.88)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN and event.pressed: camera.zoom(1.14)
		elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				if event.double_click and event.button_index==MOUSE_BUTTON_LEFT: focus_nearest(event.position); return
				start_drag(event.position,"orbit" if event.button_index==MOUSE_BUTTON_RIGHT else ("pan" if event.button_index==MOUSE_BUTTON_MIDDLE else ""))
			else: end_drag(event.position)
	elif event is InputEventMouseMotion and drag_kind!="" and not mouse_gesture and touch.is_empty(): drag(event.position,event.relative)

# Capture native and emulated Android pointers before GUI dispatch. A pointer
# beginning on an actual button belongs to that button, not to the field.
func touch_hits_hud(point: Vector2) -> bool:
	for control in [live_top, live_bottom, outcome_panel, hero_hud]:
		if is_instance_valid(control) and interactive_at(control,point):
			return true
	return false

func interactive_at(control: Control, point: Vector2) -> bool:
	if not control.is_visible_in_tree(): return false
	if control is BaseButton and not control.disabled:
		var local: Vector2=control.get_global_transform_with_canvas().affine_inverse()*point
		if Rect2(Vector2.ZERO,control.size).has_point(local): return true
	for child in control.get_children():
		if child is Control and interactive_at(child,point): return true
	return false

func reset_pointer_state() -> void:
	touch.clear()
	blocked_touch.clear()
	mouse_gesture=false
	mouse_blocked=false
	pinch_active=false
	cancel_gesture()

func touch_status(source: String) -> void:
	if is_instance_valid(touch_debug):
		touch_debug.text="V%s  %s  |  INPUT T:%d M:%d  |  %s %s"%[str(ProjectSettings.get_setting("application/config/version")),OS.get_name(),native_events,mouse_events,source,drag_kind.to_upper()]

func update_single_pointer(point: Vector2, old: Vector2) -> void:
	if point.distance_squared_to(old)>0.01:
		drag(point,point-old)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(ui) or not ui.visible or paused or editor_active or tape.playing or get_node_or_null("CharacterLab") != null: return
	if event is InputEventScreenTouch:
		native_events+=1
		touch_status("TOUCH")
		if event.pressed:
			if touch.has(event.index): return
			if touch_hits_hud(event.position):
				blocked_touch[event.index]=true
				touch_status("HUD")
				return
			touch[event.index]=event.position
			if touch.size()==1:
				pinch_active=false
				# Mouse emulation may arrive before the corresponding native press.
				if not mouse_gesture: start_drag(event.position)
				mouse_gesture=false
			else:
				pinch_active=true
				cancel_gesture()
		else:
			if blocked_touch.erase(event.index): return
			if not touch.has(event.index): return
			touch.erase(event.index)
			if event.canceled:
				cancel_gesture()
				pinch_active=not touch.is_empty()
			elif not pinch_active:
				end_drag(event.position)
			if touch.is_empty():
				pinch_active=false
				cancel_gesture()
		touch_status("TOUCH")
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		native_events+=1
		touch_status("TOUCH DRAG")
		if blocked_touch.has(event.index): return
		if not touch.has(event.index):
			# Recover a drag if Android did not deliver the initial down event.
			var origin:Vector2=event.position-event.relative
			if touch_hits_hud(origin): return
			touch[event.index]=origin
			if touch.size()==1:
				pinch_active=false
				if not mouse_gesture: start_drag(origin)
				mouse_gesture=false
			else:
				pinch_active=true
				cancel_gesture()
		var old:Vector2=touch[event.index]
		if touch.size()==2:
			var keys:=touch.keys()
			var other:Vector2=touch[keys[1] if keys[0]==event.index else keys[0]]
			camera.zoom(maxf(1.0,old.distance_to(other))/maxf(1.0,event.position.distance_to(other)))
			camera.pan((event.position-old)*0.5)
			view_button.text="Libera"
		elif touch.size()==1 and not pinch_active:
			update_single_pointer(event.position,old)
		touch[event.index]=event.position
		touch_status("TOUCH DRAG")
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		mouse_events+=1
		touch_status("MOUSE")
		if event.pressed:
			if not touch.is_empty():
				get_viewport().set_input_as_handled()
				return
			mouse_blocked=touch_hits_hud(event.position)
			if mouse_blocked: return
			mouse_gesture=true
			mouse_point=event.position
			if event.double_click and not mobile_input:
				focus_nearest(mouse_point)
			else:
				start_drag(mouse_point)
		else:
			if mouse_blocked:
				mouse_blocked=false
				return
			if not touch.is_empty():
				get_viewport().set_input_as_handled()
				return
			if not mouse_gesture: return
			mouse_gesture=false
			end_drag(event.position)
		touch_status("MOUSE")
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		mouse_events+=1
		touch_status("MOUSE DRAG")
		if mouse_blocked or not blocked_touch.is_empty(): return
		if not touch.is_empty():
			# Native and emulated motion can both arrive. Use absolute positions
			# to avoid applying the same rotation twice.
			if touch.size()==1 and not pinch_active:
				var index: int=touch.keys()[0]
				update_single_pointer(event.position,touch[index])
				touch[index]=event.position
			get_viewport().set_input_as_handled()
			return
		if not mouse_gesture:
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT): return
			mouse_point=event.position-event.relative
			if touch_hits_hud(mouse_point): return
			mouse_gesture=true
			start_drag(mouse_point)
		update_single_pointer(event.position,mouse_point)
		mouse_point=event.position
		touch_status("MOUSE DRAG")
		get_viewport().set_input_as_handled()

# Record presentation state, never mutate the simulator during playback.
func visual_frame() -> Dictionary:
	var frame := {"ball":ball_model.transform,"actors":[],"animations":[],"faces":[],"phase":sim.phase,"passes":sim.passes,"ring":holder_ring.visible,"ring_pos":holder_ring.position,"net_age":arena.net_age,"net_side":arena.active_net,"flow_ally":ally_aura.actor if ally_aura.visible else -1,"flow_rival":enemy_aura.actor if enemy_aura.visible else -1,"flow_time":flow_clock,"audio_events":audio_events.duplicate(true)}
	for i in range(sim.players.size()):
		frame.actors.append(actors[i].transform)
		var player := animators[i]
		var item := {"clip":"","time":0.0,"speed":1.0,"playing":false}
		if player!=null:
			item.clip=String(player.assigned_animation)
			if not item.clip.is_empty():
				item.time=player.current_animation_position
			item.speed=player.speed_scale
			item.playing=player.is_playing()
		frame.animations.append(item)
		var weights: Array[float] = []
		var mesh: MeshInstance3D = faces[i].mesh
		if mesh!=null:
			for j in range(mesh.get_blend_shape_count()): weights.append(mesh.get_blend_shape_value(j))
		frame.faces.append(weights)
	return frame

func apply_visual_frame(frame: Dictionary, resume: bool=false) -> void:
	ball_model.transform=frame.ball
	for i in range(frame.actors.size()):
		actors[i].transform=frame.actors[i]
		var player := animators[i]
		var item: Dictionary = frame.animations[i]
		if player!=null and not item.clip.is_empty() and player.has_animation(item.clip):
			if player.assigned_animation!=item.clip: player.play(item.clip)
			player.seek(float(item.time),true)
			player.speed_scale=float(item.speed)
			if resume and item.playing: player.play()
			else: player.pause()
		var mesh: MeshInstance3D = faces[i].mesh
		if mesh!=null:
			for j in range(frame.faces[i].size()): mesh.set_blend_shape_value(j,float(frame.faces[i][j]))
	holder_ring.visible=frame.ring if resume else false
	holder_ring.position=frame.ring_pos
	arena.update_display(frame.phase,frame.passes)
	for side in arena.net_materials:
		arena.net_materials[side].set_shader_parameter("age",frame.net_age if side==frame.net_side else 10.0)

func build_replay_ui() -> void:
	replay_ui=CanvasLayer.new()
	replay_ui.layer=5
	add_child(replay_ui)
	var surface := Control.new()
	surface.theme=EgoTheme.make_theme()
	replay_ui.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.mouse_filter=Control.MOUSE_FILTER_STOP
	var top := make_panel()
	surface.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left=16; top.offset_right=-16; top.offset_top=14; top.offset_bottom=76
	var title_row := HBoxContainer.new()
	top.add_child(title_row)
	replay_caption=Label.new()
	replay_caption.add_theme_font_size_override("font_size",24)
	replay_caption.add_theme_color_override("font_color",Color("9ce6ff"))
	replay_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title_row.add_child(replay_caption)
	title_row.add_child(button("Esci",stop_replay))
	var bottom := make_panel()
	surface.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left=16; bottom.offset_right=-16; bottom.offset_top=-80; bottom.offset_bottom=-14
	var controls := HBoxContainer.new()
	bottom.add_child(controls)
	replay_speed_button=button("0,5x",cycle_replay_rate)
	controls.add_child(replay_speed_button)
	replay_angle_button=button("Hero",cycle_replay_angle)
	controls.add_child(replay_angle_button)
	controls.add_child(button("Ricomincia",restart_replay))
	replay_ui.visible=false

func cycle_replay_rate() -> void:
	tape.rate=1.0 if tape.rate==0.5 else (0.25 if tape.rate==1.0 else 0.5)
	replay_speed_button.text="%.2fx"%tape.rate

func cycle_replay_angle() -> void:
	tape.angle=(tape.angle+1)%REPLAY_ANGLES.size()
	replay_angle_button.text=REPLAY_ANGLES[tape.angle]
	if tape.playing: show_replay_frame()

func restart_replay() -> void:
	tape.cursor=0.0
	replay_sound_index=-1
	sound.clear()
	if tape.playing: show_replay_frame()

func start_replay() -> void:
	if tape.playing or sim.phase in ["windup","flight","defense_run","burst"] or not tape.start(): return
	auto_replay_age=-1.0
	cancel_gesture()
	reset_pointer_state()
	sound.clear()
	replay_sound_index=-1
	sound.update_mix(0.0,false,true)
	replay_saved=visual_frame()
	replay_camera={"focus":camera.focus,"yaw":camera.yaw,"pitch":camera.pitch,"distance":camera.distance,"offset":camera.offset,"mode":camera.mode,"target_fov":camera.target_fov,"framing":camera.framing,"transform":camera.transform,"fov":camera.fov,"look_point":camera.look_point}
	camera.set_process(false)
	for player in animators:
		if player!=null: player.pause()
	for label in markers: label.visible=false
	trail_mesh.visible=false
	lane_mesh.visible=false
	ui.visible=false
	replay_ui.visible=true
	show_replay_frame()

func show_replay_frame() -> void:
	var frame := tape.sample()
	if frame.is_empty(): return
	apply_visual_frame(frame)
	apply_replay_auras(frame)
	var point: Vector3 = frame.ball.origin
	camera.offset=Vector3.ZERO
	camera.focus=point+Vector3(0,0.2,-1.3)
	match tape.angle:
		0:
			camera.yaw=0.18
			camera.pitch=0.69
			camera.distance=16.0
			camera.target_fov=50.0
		1:
			camera.yaw=1.15
			camera.pitch=0.35
			camera.distance=12.0
			camera.target_fov=54.0
		2:
			camera.yaw=-0.55
			camera.pitch=0.30
			camera.distance=10.0
			camera.target_fov=58.0
			camera.focus=point.lerp(Vector3(0,1.0,-22),0.32)
	camera.update_view(true)
	arena.adjust_walls(camera.position)
	replay_caption.text="REPLAY  /  %s  ·  %.1f / %.1f s"%[REPLAY_ANGLES[tape.angle],tape.cursor,tape.duration()]

func step_replay(dt: float) -> void:
	var ended: bool=tape.advance(dt)
	play_replay_audio()
	if ended:
		stop_replay(false)
		return
	show_replay_frame()

func play_replay_audio() -> void:
	var index := mini(int(floorf(tape.cursor/Tape.STEP)),tape.frames.size()-1)
	for i in range(replay_sound_index+1,index+1):
		for event in tape.frames[i].get("audio_events",[]):
			sound.cue(event.name,event.position,false,sqrt(tape.rate))
	replay_sound_index=index


func stop_replay(stop_sounds: bool=true) -> void:
	if not tape.playing: return
	tape.playing=false
	if stop_sounds: sound.clear()
	sound.update_mix(0.0,false,paused)
	apply_visual_frame(replay_saved,true)
	update_flow_visuals(0.0)
	camera.focus=replay_camera.focus
	camera.yaw=replay_camera.yaw
	camera.pitch=replay_camera.pitch
	camera.distance=replay_camera.distance
	camera.offset=replay_camera.offset
	camera.mode=replay_camera.mode
	camera.target_fov=replay_camera.target_fov
	camera.framing=replay_camera.framing
	camera.transform=replay_camera.transform
	camera.fov=replay_camera.fov
	camera.look_point=replay_camera.look_point
	camera.set_process(true)
	for label in markers: label.visible=true
	trail_mesh.visible=true
	replay_ui.visible=false
	ui.visible=true
	arena.adjust_walls(camera.position)
	update_hud()

func select_builtin(index: int) -> void:
	if index>=Scenarios.DATA.size(): return
	defense_mode=false
	match_mode=false
	match_model.discard()
	custom_action.clear()
	if scenario_select.item_count>Scenarios.DATA.size(): scenario_select.remove_item(Scenarios.DATA.size())
	scenario=index
	scenario_select.select(index)
	reset_scenario()

func open_editor() -> void:
	if editor_active: return
	if tape.playing: stop_replay()
	cancel_gesture()
	reset_pointer_state()
	before_editor_paused=paused
	if not paused: toggle_pause()
	editor_active=true
	ui.visible=false
	camera.set_process(false)
	if editor_layer==null:
		editor_layer=CanvasLayer.new()
		editor_layer.layer=10
		add_child(editor_layer)
		editor=Editor.new()
		editor_layer.add_child(editor)
		editor.play_requested.connect(play_custom)
		editor.closed.connect(close_editor)
	editor_layer.visible=true

func close_editor() -> void:
	if not editor_active: return
	editor_active=false
	editor_layer.visible=false
	ui.visible=true
	camera.set_process(true)
	if paused!=before_editor_paused: toggle_pause()

func play_custom(data: Dictionary) -> void:
	if not Library.valid(data): return
	close_editor()
	defense_mode=false
	match_mode=false
	match_model.discard()
	custom_action=data.duplicate(true)
	level=int(data.level)
	difficulty_select.select(level)
	if scenario_select.item_count>Scenarios.DATA.size(): scenario_select.remove_item(Scenarios.DATA.size())
	scenario_select.add_item("CUSTOM · "+str(data.name))
	scenario_select.select(Scenarios.DATA.size())
	reset_scenario()

func toggle_flow() -> void:
	if paused or completed or editor_active or tape.playing or drag_kind=="aim": return
	if sim.arm_flow():
		if sim.flow_armed: sound.cue("flow_"+str(sim.owner),sim.ball,false)
		update_flow_hud()
		update_flow_visuals(0.0)

func update_flow_hud() -> void:
	if flow_meter==null: return
	flow_meter.value=sim.flow_charge
	flow_button.disabled=paused or completed or sim.phase!="decision" or sim.owner<0 or sim.owner>=3 or sim.flow_charge<100
	flow_button.text="FLOW ✓" if sim.flow_armed else "FLOW"
	var index: int = 0 if defense_mode and not defense.recovered else (sim.flow_actor if sim.flow_actor>=0 else sim.owner)
	var ability: String = Football.FLOW_NAMES[index] if index>=0 and index<3 else "EGO"
	if index>=0 and index<3:
		portrait.texture=story_face if adventure and index==0 else PORTRAITS[index]
		identity_label.text="%s  /  #%02d"%[Football.PROFILES[index][0].to_upper(),NUMBERS[index]]
	elif index==7:
		portrait.texture=null
		identity_label.text="ALLEATO 4  /  #06"
	flow_label.text=("ATTIVO  ·  "+ability) if sim.flow_armed or sim.flow_actor>=0 else "%s  ·  %d%%"%[ability,sim.flow_charge]
	if sim.rival_flow>=0: flow_label.text+="  |  "+Football.FLOW_NAMES[sim.rival_flow]

func update_flow_visuals(dt: float) -> void:
	flow_clock+=dt
	var ally: int = sim.flow_actor if sim.flow_actor>=0 else (sim.owner if sim.flow_armed else -1)
	var rival: int = sim.rival_flow
	ally_aura.show_actor(ally,actors[ally].position if ally>=0 else Vector3.ZERO,flow_clock)
	enemy_aura.show_actor(rival,actors[rival].position if rival>=0 else Vector3.ZERO,flow_clock)
	var mesh := lane_mesh.mesh as ImmediateMesh
	mesh.clear_surfaces()
	lane_mesh.visible=sim.phase=="decision" and sim.flow_armed and sim.owner==1
	if lane_mesh.visible:
		mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		for i in sim.team_ids(0):
			if i==1: continue
			var gap: float = sim.lane_clearance(i)
			mesh.surface_set_color(Color("68f6b6") if gap>=1.5 else Color("ffc06e"))
			mesh.surface_add_vertex(Vector3(sim.ball.x,0.045,sim.ball.z))
			mesh.surface_add_vertex(actors[i].position+Vector3.UP*0.045)
		mesh.surface_end()

func apply_replay_auras(frame: Dictionary) -> void:
	var ally: int = frame.get("flow_ally",-1)
	var rival: int = frame.get("flow_rival",-1)
	var time: float = frame.get("flow_time",0.0)
	ally_aura.show_actor(ally,actors[ally].position if ally>=0 else Vector3.ZERO,time)
	enemy_aura.show_actor(rival,actors[rival].position if rival>=0 else Vector3.ZERO,time)

func build_audio_menu(root: Control) -> void:
	audio_menu=Control.new()
	root.add_child(audio_menu)
	audio_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color=Color(0.015,0.035,0.065,0.90)
	audio_menu.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	audio_menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := make_panel()
	panel.custom_minimum_size.x=530
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",12)
	panel.add_child(col)
	ui_text(col,"EGO ENGINE / SOUND DESIGN",15,EgoTheme.CYAN)
	ui_text(col,"IMPOSTAZIONI AUDIO",28)
	for key in ["master","music","effects","ui"]:
		var row := HBoxContainer.new()
		col.add_child(row)
		var title := ui_text(row,{"master":"Generale","music":"Musica","effects":"Effetti","ui":"Interfaccia"}[key],17)
		title.custom_minimum_size.x=116
		var slider := HSlider.new()
		slider.max_value=100
		slider.step=1
		slider.value=float(sound.levels[key])*100.0
		slider.custom_minimum_size=Vector2(240,48)
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(slider)
		var amount := ui_text(row,"%d%%"%int(slider.value),16,EgoTheme.CYAN)
		amount.custom_minimum_size.x=54
		audio_sliders[key]=slider
		slider.value_changed.connect(func(v): sound.set_level(key,v/100.0); amount.text="%d%%"%int(v))
	var preview := HBoxContainer.new()
	col.add_child(preview)
	preview.add_child(button("Prova tiro",func(): sound.cue("shot",sim.ball,false)))
	preview.add_child(button("Prova Flow",func(): sound.cue("flow_0",sim.ball,false)))
	var done := button("SALVA E TORNA",close_audio_menu)
	EgoTheme.accent(done)
	col.add_child(done)
	audio_menu.visible=false

func open_audio_menu() -> void:
	if not paused: return
	audio_menu.visible=true

func close_audio_menu() -> void:
	sound.save_settings()
	audio_menu.visible=false

# V5.9.4: orchestration deliberately reuses the proven offensive scenarios.
func persist_match() -> void:
	match_save_warning="" if match_model.save_progress() else " · Salvataggio non riuscito"

func new_match(full: bool=true, size: int=3) -> void:
	defense_mode=false
	match_model.start(level,full,size)
	match_mode=true
	persist_match()
	load_match_turn()

func resume_match() -> void:
	if not match_model.load_progress():
		match_save_warning="Checkpoint non valido o non disponibile"
		status.text=match_save_warning
		return
	defense_mode=false
	match_mode=true
	match_save_warning=""
	load_match_turn()

func exit_match() -> void:
	match_mode=false
	match_model.discard()
	select_builtin(0)

func load_match_turn() -> void:
	custom_action.clear()
	if scenario_select.item_count>Scenarios.DATA.size(): scenario_select.remove_item(Scenarios.DATA.size())
	level=match_model.difficulty
	difficulty_select.select(level)
	scenario=match_model.scenario_index()
	scenario_select.select(scenario)
	reset_scenario()
	if match_model.finished():
		completed=true
		update_hud()

func update_match_hud() -> void:
	var score := match_model.score()
	var turn := mini(match_model.results.size()+1,match_model.turn_count())
	heading.text="%dv%d · GRISE %d – %d RIVALI  |  %d/%d"%[match_model.team_size,match_model.team_size,score.x,score.y,turn,match_model.turn_count()]
	objective.text=str(scenario_data()[0])+" · "+str(scenario_data()[1])+" | Passaggi %d/%d"%[sim.passes,scenario_data()[3]]
	var pending := not match_model.pending.is_empty()
	next_button.disabled=not pending or match_model.finished() or paused
	next_button.text="Conferma →"
	rewind_button.disabled=match_model.finished() or (sim.history.is_empty() and not match_model.integrated)
	if match_model.integrated:
		if defense_mode and not defense.recovered:
			objective.text="DIFESA · Leggi il movimento e chiudi lo spazio" if defense.autonomous else "DIFESA · "+("Chiudi il tiro avversario" if defense.action=="shot" else str(Defense.DATA[defense_index][1]))
			info.text="TRACCIA DA GRISE  ·  ANTICIPA L'AVVERSARIO"
		elif defense_mode:
			objective.text="CONTROPIEDE · recupero riuscito, cerca il gol"
			info.text="TRACCIA DAL PALLONE  ·  CONTROPIEDE"
		else: objective.text="ATTACCO · "+str(scenario_data()[0])
	if match_model.finished():
		status.text=match_model.verdict()+match_save_warning
	elif pending:
		status.text=(full_result_label() if match_model.integrated else ("Gol Grise" if match_model.pending.won else "Punto simulato rivali"))+" · conferma o riprova"+match_save_warning
	elif not match_save_warning.is_empty():
		status.text+=match_save_warning

func full_result_label() -> String:
	if int(match_model.pending.get("home",0))==1: return "GOL TEAM GRISE"
	if int(match_model.pending.get("away",0))==1: return "GOL TEAM RIN"
	return "AZIONE SENZA GOL"

func update_match_outcome() -> void:
	var match_finished := match_model.finished()
	var pending := not match_model.pending.is_empty()
	outcome_panel.visible=(match_finished or pending) and not paused
	outcome_key=""
	if outcome_tween!=null: outcome_tween.kill()
	outcome_panel.modulate.a=1.0
	match_retry.visible=not match_finished
	match_retry.disabled=sim.history.is_empty() and not match_model.integrated
	outcome_replay.disabled=tape.recording or tape.frames.size()<2
	outcome_next.visible=pending and not match_finished
	outcome_next.text="Conferma turno →"
	if match_finished:
		var score := match_model.score()
		var totals := match_model.stats()
		outcome_title.text="%s  %d – %d"%[match_model.verdict(),score.x,score.y]
		outcome_title.modulate=Color("72f5ba") if score.x>score.y else EgoTheme.CYAN
		outcome_detail.text="Passaggi: %d · Calci: %d · %d/%d turni. Menu per un nuovo match."%[totals.passes,totals.kicks,totals.turns,match_model.turn_count()]+match_save_warning
	elif pending:
		outcome_title.text=full_result_label() if match_model.integrated else ("GOL GRISE" if match_model.pending.won else "PUNTO RIVALI (SIMULATO)")
		outcome_title.modulate=Color("72f5ba") if match_model.pending.won else Color("ff9f91")
		outcome_detail.text=str(match_model.pending.reason)+" Conferma il turno oppure riprova."

func start_defense(which: int=0) -> void:
	match_mode=false
	match_model.discard()
	custom_action.clear()
	if scenario_select.item_count>Scenarios.DATA.size(): scenario_select.remove_item(Scenarios.DATA.size())
	defense_mode=true
	defense_index=clampi(which,0,Defense.DATA.size()-1)
	reset_scenario()

func near_defender(point: Vector2) -> bool:
	if not defense_mode or sim.phase!="defense_decision" or completed: return false
	var p: Vector3=sim.players[0].pos+Vector3.UP*0.5
	return not camera.is_position_behind(p) and camera.unproject_position(p).distance_to(point)<65.0

func submit_defense_gesture() -> void:
	var route := PackedVector3Array()
	# Decimate long gestures to bounded waypoints; project to pitch, not goal plane.
	var stride := maxi(1,ceili(float(drag_points.size())/48.0))
	for i in range(1,drag_points.size(),stride):
		var screen: Vector2=drag_points[i]
		var ground = Plane(Vector3.UP,0.0).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
		if ground is Vector3: route.append(ground)
	var end: Vector2=drag_points[-1]
	var last = Plane(Vector3.UP,0.0).intersects_ray(camera.project_ray_origin(end),camera.project_ray_normal(end))
	if last is Vector3: route.append(last)
	if defense.submit(sim,route):
		auto_replay_age=-1.0
		audio_events.clear()
		sound.drain()
		tape.begin(visual_frame())
		update_hud()
	else: status.text="Percorso non valido: traccia sul campo da Grise, massimo 20 m."

func update_defense_hud() -> void:
	heading.text="DIFESA  %d/%d  /  %s"%[defense_index+1,Defense.DATA.size(),Defense.DATA[defense_index][0]]
	objective.text="Recupera e segna in contropiede" if defense.recovered else Defense.DATA[defense_index][1]
	info.text="TRACCIA DA GRISE  ·  ANTICIPA L'AVVERSARIO" if not defense.recovered else "TRACCIA DAL PALLONE  ·  CONTROPIEDE"
	if not paused:
		if sim.phase=="defense_decision": status.text="Disegna la corsa di Grise per chiudere lo spazio."
		elif sim.phase=="defense_run": status.text="Azione difensiva in corso."
		elif sim.phase=="decision" and defense.recovered: status.text=sim.reason
	rewind_button.disabled=sim.phase=="defense_decision"
	next_button.disabled=not completed or paused
	next_button.text="Prossima →"

func open_motion_lab() -> void:
	if paused and not has_node("CharacterLab"):
		add_child(load("res://lab/Lab.tscn").instantiate())

func start_move(side:int) -> void:
	if not adventure or paused or completed or tape.playing or drag_kind!="": return
	if not sim.grise_move(side):
		status.text="Spazio insufficiente. Cambia lato o gioca il pallone."
		return
	auto_replay_age=-1.0
	receive_actor=-1
	receive_age=10
	seen_contact=0
	audio_events.clear()
	sound.drain()
	tape.begin(visual_frame())
	update_hud()

func clear_manga() -> void:
	if manga_anim and manga_anim.is_valid(): manga_anim.kill()
	if is_instance_valid(manga):
		manga.queue_free()
		manga=null

func show_manga(tile:int, caption:String) -> void:
	clear_manga()
	manga=Control.new()
	manga.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(manga)
	manga.position=Vector2(18,115)
	StoryArt.art(manga,StoryArt.tile(StoryArt.INK,tile),0,0,258,150)
	var band:=ColorRect.new()
	band.position=Vector2(0,150)
	band.size=Vector2(258,38)
	band.color=StoryArt.BLUE
	band.mouse_filter=Control.MOUSE_FILTER_IGNORE
	manga.add_child(band)
	var title:=ui_text(band,caption,20,Color.WHITE)
	title.position=Vector2(13,5)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	manga_anim=create_tween()
	manga_anim.tween_property(manga,"position:x",18.0,0.12).from(-265.0)
	manga_anim.tween_interval(0.55)
	manga_anim.tween_property(manga,"modulate:a",0.0,0.18)
	manga_anim.tween_callback(manga.queue_free)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		reset_pointer_state()


# ---------------- Ego Striker (Score!-Hero-style draw mode) ----------------
func now_seconds() -> float:
	return Time.get_ticks_usec()/1000000.0

func touch_window() -> float:
	return HERO_TOUCH_WINDOW if hero!=null else FIRST_TOUCH_WINDOW

func enable_hero(save_path: String = HeroMode.SAVE_PATH) -> void:
	hero=HeroMode.new(save_path)
	hero_hud=HeroHud.new()
	hero_hud.name="HeroHud"
	ui.get_child(0).add_child(hero_hud)
	hero_hud.play_pressed.connect(hero_play)
	hero_hud.retry_pressed.connect(func(): hero_load_level(hero.level_index,story_hero))
	hero_hud.rewind_pressed.connect(hero_rewind)
	hero_hud.next_pressed.connect(hero_next)
	hero_hud.map_pressed.connect(hero_exit)
	if story_hero:
		var map: Button=hero_hud.find_child("HeroMap",true,false)
		if map!=null: map.text="Blocco"
	hero_hud.pause_pressed.connect(toggle_pause)
	live_top.hide()
	live_bottom.hide()
	info.hide()
	touch_debug.hide()

func hero_exit() -> void:
	story_exit.emit()

func hero_next() -> void:
	if not story_hero:
		hero_load_level(hero.level_index+1)
	elif hero_state=="result":
		story_finish.emit(true,"%s  ·  %d stelle su 3"%[str(hero.level().get("title","")),story_hero_stars])
	elif hero_state=="failed" and story_hero_fails>=2:
		story_finish.emit(false,"Prova assistita")

func hero_load_level(index: int, force: bool = false) -> void:
	if not hero.start(index,force): return
	hero_load_moment()
	var l: Dictionary=hero.level()
	var rows: Array=["Completa il livello"]
	for o in l.get("objectives",[]): rows.append(str(o.text))
	hero_hud.show_card(str(l.get("context","")),"%02d  ·  %s"%[index+1,str(l.title)],str(hero.moment_data().get("intro","")),rows,"GIOCA")
	hero_state="card"

func hero_load_moment() -> void:
	holder_override=int(hero.moment_data().get("holder",0))
	level=int(hero.level().get("difficulty",1))
	hero_acc=0.0
	hero_seen_contact=0
	tackle_actor=-1
	reset_scenario()
	sim.flow_enabled=false
	sim.hero_ai=true
	var m: Dictionary=hero.moment_data()
	sim.set_piece=str(m.get("set_piece",""))
	sim.wall=m.get("wall",[]).duplicate()
	sim.place_keeper()
	sim.face_goal(sim.owner)
	update_scene(0.0)
	# Low camera behind the holder, looking along his line to goal.
	var face: Vector3=sim.players[sim.owner].face
	camera.story_angle=true
	camera.reset_view(sim.players[sim.owner].pos+face*CameraRig.HERO_LOOK_AHEAD,face)
	camera.story_view()
	camera.yaw=atan2(-face.x,-face.z)
	camera.update_view(true)
	update_hud()

func hero_play() -> void:
	hero_hud.hide_panels()
	hero_state="play"
	update_hud()

# Fixed 60 Hz simulation steps at real time (no slow motion).
func hero_step(dt: float) -> void:
	hero_acc+=dt
	var before: String=sim.phase
	while hero_acc>=Football.STEP*0.999:
		sim.tick(Football.STEP)
		if sim.phase=="decision": sim.press_tick(Football.STEP)
		hero_acc-=Football.STEP
	# The receiver opens his body to goal and the defence starts to press.
	if before=="flight" and sim.phase=="decision" and Football.allied(sim.owner):
		sim.face_goal(sim.owner)
		sim.start_pressure()

# Drawn screen line -> pitch line. The end can sit on the goal mouth.
func hero_points() -> PackedVector3Array:
	var pts := PackedVector3Array([Vector3(sim.ball.x,Football.RADIUS,sim.ball.z)])
	# Only where the finger lifts decides a shot: a line crossing the goal
	# mouth on its way to a corner still ends in that corner.
	for i in range(1,drag_points.size()):
		var t = screen_target(drag_points[i])
		if not t is Vector3: continue
		if sim.automatic_goal(t):
			if i==drag_points.size()-1: pts.append(t)
			continue
		if Vector2(t.x-pts[-1].x,t.z-pts[-1].z).length()>0.25: pts.append(Vector3(t.x,Football.RADIUS,t.z))
	if pts.size()<2 or sim.automatic_goal(pts[-1]): return pts
	# Soft magnet: a line ending near a teammate bends its tail onto his feet.
	var end := pts[-1]
	var best := -1
	var best_gap := 2.6
	for i in sim.team_ids(0):
		if i==sim.owner: continue
		var gap := Vector2(sim.players[i].pos.x-end.x,sim.players[i].pos.z-end.z).length()
		if gap<best_gap:
			best=i
			best_gap=gap
	if best>=0:
		var shift: Vector3=sim.players[best].pos-Vector3(end.x,0,end.z)
		shift.y=0.0
		for k in range(pts.size()):
			pts[k]+=shift*smoothstep(0.45,1.0,float(k)/(pts.size()-1))
	return pts

# Pass or shot is decided by where the line ends; power by its length;
# height is automatic (over a defender or a long ball). Finger speed is ignored.
func hero_power(pts: PackedVector3Array) -> Dictionary:
	if sim.automatic_goal(pts[-1]):
		var ok: bool=sim.shot_allowed(pts[-1])
		return {"power":1.15,"loft":0.0,"level":1.0 if ok else 0.0,"tier":"TIRO" if ok else "FUORI TIRO","ok":ok}
	var loft: float=sim.auto_loft(pts)
	var length: float=sim.stroke_length(Football.single_arc(pts))
	return {"power":1.0,"loft":loft,"level":clampf(length/30.0,0.05,1.0),"tier":"PALLA ALTA" if loft>0.5 else "RASOTERRA","ok":true}

func hero_feedback(final: bool) -> void:
	hero_last_feedback+=1
	if not final and hero_last_feedback%3!=0: return
	var pts := hero_points()
	if pts.size()<2:
		hero_hud.clear_feedback()
		return
	var pw := hero_power(pts)
	var plan: Dictionary=sim.path_plan(pts,pw.power,pw.loft,direct_gesture)
	var danger: Array[Vector2]=[]
	var landing := camera.unproject_position(pts[-1])
	if not plan.is_empty():
		var flight: PackedVector3Array=sim.path_preview(plan)
		for i in sim.team_ids(1):
			var q: Vector3=sim.players[i].pos
			for f in flight:
				if f.y<1.3 and Vector2(f.x-q.x,f.z-q.z).length()<1.3:
					if not camera.is_position_behind(q): danger.append(camera.unproject_position(q))
					break
	hero_hud.set_feedback(pw.level,pw.tier,danger,landing,not plan.is_empty())

func hero_kick() -> void:
	var pts := hero_points()
	if pts.size()<2 or drag_points[0].distance_to(drag_points[-1])<20.0:
		hero_hud.hint.text="Traccia troppo corta: parti dal pallone e trascina."
		return
	var pw := hero_power(pts)
	if not pw.ok:
		hero_hud.hint.text="Fuori tiro: avvicinati (25 m) o mettiti davanti alla porta."
		return
	var contact: float=sim.first_touch_point.y if direct_gesture else 0.0
	if not sim.path_kick(pts,pw.power,pw.loft,direct_gesture):
		hero_hud.hint.text="Fuori portata: disegna in avanti, dentro il campo."
		return
	var curl := 0.0
	for c in sim.spin_schedule: curl=maxf(curl,absf(c))
	hero.record_kick({"kicker":sim.kicker,"first_time":sim.first_time_kick,"contact":contact,"origin":sim.ball,"curl":curl,"lob":pw.loft>0.5,"moment":hero.moment})
	kick_age=0.0
	auto_replay_age=-1.0
	audio_events.clear()
	sound.drain()
	tape.begin(visual_frame())
	seen_contact=0
	keeper_pose_age=10.0
	update_hud()

func hero_rewind() -> void:
	if hero_state not in ["play","fail","failed"] or sim.history.is_empty() or sim.phase in ["windup","flight"]: return
	if not hero.use_rewind(): return
	if tape.playing: stop_replay()
	if sim.rewind(): after_rewind()
	hero_hud.hide_panels()
	hero_state="play"
	update_hud()

func buzz(ms: int) -> void:
	if mobile_input: Input.vibrate_handheld(ms)

func hero_contact_feedback(kind: String) -> void:
	match kind:
		"catch": hero_hud.flash("PARATA!",Color("ff9f91")); buzz(160)
		"parry": hero_hud.flash("RESPINTA!",Color("ffb36b")); buzz(160)
		"interception": hero_hud.flash("INTERCETTO!",Color("ff6b6b")); buzz(200)
		"tackle":
			hero_hud.flash("SCIVOLATA!" if sim.tackler!=6 else "USCITA BASSA!",Color("ff6b6b"))
			buzz(220)
			if sim.tackler>=0: tackle_age=0.0; tackle_actor=sim.tackler
		"receive": buzz(30)

func hero_check() -> void:
	if hero_hud==null: return
	var dt := get_physics_process_delta_time()
	match hero_state:
		"play":
			if sim.contact_serial!=hero_seen_contact:
				hero_seen_contact=sim.contact_serial
				hero_contact_feedback(sim.last_contact)
			var window: bool = sim.phase=="decision" and sim.first_touch_available and receive_age<HERO_TOUCH_WINDOW and sim.passes>0
			var height: float=sim.first_touch_point.y
			hero_hud.show_prompt(1.0-receive_age/HERO_TOUCH_WINDOW if window else 0.0,"DI TESTA!" if height>1.0 else ("AL VOLO!" if height>0.35 else "DI PRIMA!"))
			if sim.phase=="goal":
				hero_hud.show_prompt(0.0)
				hero_hud.flash("GOL!",Color("ffd24a"))
				buzz(450)
				hero_state="goal_last" if hero.record_goal(sim.passes) else "goal"
				hero_age=0.0
			elif sim.phase in ["lost","out"]:
				hero_hud.show_prompt(0.0)
				hero_state="fail"
				hero_age=0.0
		"goal","goal_last":
			hero_age+=dt
			if hero_age<1.4 or tape.recording or tape.playing or auto_replay_age>=0.0: return
			if hero_state=="goal_last":
				var flags: Array=hero.evaluate()
				var n: int=hero.finish()
				var has_next: bool=hero.level_index+1<hero.levels().size()
				if story_hero:
					story_hero_stars=flags.count(true)
					hero_hud.show_result(true,"PROVA SUPERATA",flags,"%d stelle su 3"%story_hero_stars,hero.rewinds_left,true)
					hero_hud.result_next.text="Continua →"
				else:
					hero_hud.show_result(true,"LIVELLO COMPLETATO",flags,"%d stelle su 3 · totale %d"%[n,hero.total_stars()],hero.rewinds_left,has_next)
				hero_state="result"
				sound.cue("success",sim.ball)
			else:
				hero_load_moment()
				hero_hud.show_card(str(hero.level().get("context","")),"MOMENTO %d / %d"%[hero.moment+1,hero.moment_count()],str(hero.moment_data().get("intro","")),[],"CONTINUA")
				hero_state="card"
		"fail":
			hero_age+=dt
			if hero_age<1.0 or tape.recording or tape.playing: return
			hero_hud.show_result(false,"AZIONE FALLITA",[],sim.reason+"  Riavvolgi l'ultimo colpo o riprova il livello.",hero.rewinds_left,false)
			hero_hud.result_rewind.disabled=hero.rewinds_left<=0 or sim.history.is_empty()
			if story_hero:
				story_hero_fails+=1
				if story_hero_fails>=2:
					hero_hud.result_next.text="Prosegui con penalità"
					hero_hud.result_next.show()
			hero_state="failed"
	update_hero_objectives()

func update_hero_objectives() -> void:
	var l: Dictionary=hero.level()
	var rows: Array=["Completa il livello"]
	var flags: Array=[hero.goals.size()>=hero.moment_count()]
	for o in l.get("objectives",[]):
		rows.append(str(o.text))
		flags.append(hero.rewinds_used==0 if str(o.type)=="no_rewind" else hero.objective_met(o))
	hero_hud.show_objectives("%s  ·  MOMENTO %d/%d"%[str(l.get("title","")).to_upper(),mini(hero.moment+1,hero.moment_count()),hero.moment_count()],rows,flags)

func hero_update_hud() -> void:
	pause_menu.visible=paused
	update_outcome()
	if hero_hud==null or hero.level_index<0: return
	update_hero_objectives()
	hero_hud.set_rewinds(hero.rewinds_left,hero_state=="play" and sim.phase=="decision" and not sim.history.is_empty())
	var text := ""
	if hero_state=="play" and sim.phase=="decision":
		text="Disegna dal pallone. Fine su un compagno = passaggio, fine nella porta = tiro. Tratto lungo = più forte."
		if sim.owner>=0 and sim.owner!=int(hero.moment_data().get("holder",0)): text="Palla a "+str(sim.players[sim.owner].name)+": decidi prima che ti pressino!"
		if sim.set_piece=="free_kick" and sim.passes==0: text="Punizione: gira il tiro sopra o attorno alla barriera."
		if sim.set_piece=="corner" and sim.passes==0: text="Calcio d'angolo: disegna il cross in area, la palla si alza da sola."
	elif sim.phase=="flight" and sim.reason!="": text=sim.reason
	hero_hud.hint.text=text
