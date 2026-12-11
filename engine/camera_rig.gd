extends Camera3D
var focus := Vector3.ZERO
var yaw := 0.0
var pitch := 0.58
var distance := 16.0
var offset := Vector3.ZERO
var mode := 0
const MODES := ["Hero", "Libera", "Tattica", "Ravvicinata"]
func reset_view(point: Vector3, direction: Vector3 = Vector3.FORWARD) -> void:
	focus = point
	var back := -direction
	yaw = atan2(back.x,back.z)
	pitch = 0.58
	distance = 16.0
	offset = Vector3.ZERO
	mode = 0
	update_view()
func next_view() -> void:
	mode = (mode+1)%MODES.size()
	offset = Vector3.ZERO
	match mode:
		0: pitch=0.58; distance=16.0
		1: pitch=0.52; distance=13.0
		2: pitch=1.27; distance=33.0
		3: pitch=0.34; distance=4.2
	update_view()
func orbit(delta: Vector2) -> void:
	yaw -= delta.x*0.006
	pitch = clampf(pitch+delta.y*0.004,0.12,1.48)
	mode = 1
	update_view()
func zoom(factor: float) -> void:
	distance = clampf(distance*factor,3.0,45.0)
	update_view()
func pan(delta: Vector2) -> void:
	var right := Vector3(cos(yaw),0,-sin(yaw))
	var forward := Vector3(sin(yaw),0,cos(yaw))
	offset += (-right*delta.x + forward*delta.y)*distance*0.0016
	offset = offset.limit_length(19.0)
	update_view()
func follow(point: Vector3, dt: float) -> void:
	focus = focus.lerp(point,1.0-exp(-6.0*dt))
	update_view()
func update_view() -> void:
	var point := focus+offset+Vector3.UP*0.65
	position = point+distance*Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	look_at(point,Vector3.UP)
