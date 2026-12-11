extends Camera3D
## Presentation-only orbit camera. Never changes the deterministic simulation.
const MODES := ["Hero", "Libera", "Tattica", "Ravvicinata"]
const HERO_PITCH := 0.83
const HERO_DISTANCE := 20.0
const HERO_FOV := 49.0
const HERO_LOOK_AHEAD := 5.0
const SMOOTH_SPEED := 8.0

var focus := Vector3.ZERO
var yaw := 0.0
var pitch := HERO_PITCH
var distance := HERO_DISTANCE
var offset := Vector3.ZERO
var mode := 0
var aim_locked := false
var target_fov := HERO_FOV
var look_point := Vector3.ZERO
var initialized := false

func reset_view(point: Vector3, direction: Vector3 = Vector3.FORWARD) -> void:
	focus = point
	var back := -direction
	yaw = atan2(back.x, back.z)
	pitch = HERO_PITCH
	distance = HERO_DISTANCE
	offset = Vector3.ZERO
	mode = 0
	target_fov = HERO_FOV
	aim_locked = false
	update_view(true)

func next_view() -> void:
	mode = (mode + 1) % MODES.size()
	offset = Vector3.ZERO
	match mode:
		0:
			pitch = HERO_PITCH
			distance = HERO_DISTANCE
			target_fov = HERO_FOV
		1:
			pitch = 0.64
			distance = 16.0
			target_fov = 52.0
		2:
			pitch = 1.27
			distance = 36.0
			target_fov = 48.0
		3:
			pitch = 0.32
			distance = 4.8
			target_fov = 54.0

func set_aim_locked(value: bool) -> void:
	# Projection must stay stable while the user is drawing a trajectory.
	aim_locked = value

func orbit(delta: Vector2) -> void:
	if aim_locked:
		return
	yaw = wrapf(yaw - delta.x * 0.006, -PI, PI)
	pitch = clampf(pitch + delta.y * 0.004, 0.12, 1.48)
	mode = 1
	update_view(true)

func zoom(factor: float) -> void:
	if aim_locked:
		return
	distance = clampf(distance * factor, 3.0, 45.0)
	update_view(true)

func pan(delta: Vector2) -> void:
	if aim_locked:
		return
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(sin(yaw), 0, cos(yaw))
	offset += (-right * delta.x + forward * delta.y) * distance * 0.0016
	offset = offset.limit_length(19.0)
	mode = 1
	update_view(true)

func frame_decision(point: Vector3) -> void:
	if mode != 0:
		return
	focus = point + Vector3.FORWARD * HERO_LOOK_AHEAD
	offset = Vector3.ZERO

func follow_action(ball: Vector3, velocity: Vector3) -> void:
	if mode != 0:
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	var lead := flat * 0.26
	lead = lead.limit_length(4.0)
	focus = Vector3(ball.x, clampf(ball.y * 0.25, 0.0, 1.0), ball.z) + lead + Vector3.FORWARD * 2.5

func focus_player(point: Vector3) -> void:
	focus = point + Vector3.UP * 0.3
	offset = Vector3.ZERO
	distance = 4.8
	pitch = 0.32
	target_fov = 54.0
	mode = 3

func _process(dt: float) -> void:
	if initialized and not aim_locked:
		update_view(false, dt)

func update_view(immediate: bool = false, dt: float = 0.0) -> void:
	if aim_locked:
		return
	var desired_look := focus + offset + Vector3.UP * 0.65
	var desired_pos := desired_look + distance * Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var weight := 1.0 if immediate or not initialized else 1.0 - exp(-SMOOTH_SPEED * maxf(dt, 0.0))
	position = position.lerp(desired_pos, weight)
	look_point = look_point.lerp(desired_look, weight)
	fov = lerpf(fov, target_fov, weight)
	if position.distance_squared_to(look_point) > 0.0001:
		look_at(look_point, Vector3.UP)
	initialized = true
