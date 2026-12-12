extends Control
signal changed
const Names = preload("res://gameplay/scenario_library.gd").NAMES
var positions: Array = []
var holder := 0
var selected := -1
var dragging := false
func _ready() -> void:
	custom_minimum_size=Vector2(360,420)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_STOP
func field_rect() -> Rect2:
	var h := minf(size.y-40.0,(size.x-40.0)*44.0/28.0)
	var w := h*28.0/44.0
	return Rect2((size-Vector2(w,h))*0.5,Vector2(w,h))
func screen_point(p: Array) -> Vector2:
	var r := field_rect()
	return r.position+Vector2((p[0]+14.0)/28.0,(p[1]+22.0)/44.0)*r.size
func set_layout(p: Array, owner: int) -> void:
	positions=p.duplicate(true)
	holder=owner
	selected=-1
	queue_redraw()
func _draw() -> void:
	var r := field_rect()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c1928"))
	draw_rect(r.grow(10),Color("263e50"))
	for i in range(10):
		draw_rect(Rect2(r.position+Vector2(0,r.size.y*i/10.0),Vector2(r.size.x,r.size.y/10.0)),Color("214d40") if i%2==0 else Color("285b48"))
	draw_rect(r,Color("d4e4df"),false,2.0)
	draw_line(Vector2(r.position.x,r.get_center().y),Vector2(r.end.x,r.get_center().y),Color.WHITE,1.5,true)
	draw_arc(r.get_center(),r.size.x*4.0/28.0,0,TAU,64,Color.WHITE,1.5,true)
	for side in [-1,1]:
		var z: float=22.0*side
		for dims in [Vector2(9,7),Vector2(4.6,2.7)]:
			var a := screen_point([-dims.x,z])
			var b := screen_point([dims.x,z-side*dims.y])
			draw_rect(Rect2(a,b-a).abs(),Color.WHITE,false,1.5)
		var a := screen_point([-3.66,z])
		var b := screen_point([3.66,z+side*1.1])
		draw_rect(Rect2(a,b-a).abs(),Color("dce5ef"),false,2.0)
	var font := ThemeDB.fallback_font
	for i in range(positions.size()):
		var p := screen_point(positions[i])
		draw_circle(p,15,Color("101c2a"))
		draw_circle(p,12,Color("40a9ef") if i<3 or i==7 else (Color("f8c46b") if i==6 else Color("e36d82")))
		if i==holder: draw_arc(p,19,0,TAU,40,Color("8cfaff"),3.0,true)
		if i==selected: draw_arc(p,23,0,TAU,40,Color.WHITE,2.0,true)
		draw_string(font,p+Vector2(-4,5),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("102033"))
		draw_string(font,p+Vector2(19,5),Names[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
func begin_drag(point: Vector2) -> void:
	selected=-1
	var best := 25.0
	for i in range(positions.size()):
		var distance := point.distance_to(screen_point(positions[i]))
		if distance<best:
			best=distance
			selected=i
	dragging=selected>=0
	queue_redraw()
func move_drag(point: Vector2) -> void:
	if not dragging or selected<0: return
	var r := field_rect()
	var uv := (point-r.position)/r.size
	var x := snappedf(clampf(uv.x*28.0-14.0,-13.5,13.5),0.25)
	var z := snappedf(clampf(uv.y*44.0-22.0,-21.5,21.5),0.25)
	positions[selected]=[x,z]
	queue_redraw()
	changed.emit()
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed: begin_drag(event.position)
		else: dragging=false
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		move_drag(event.position)
		accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed: begin_drag(event.position)
		else: dragging=false
		accept_event()
	elif event is InputEventScreenDrag and dragging:
		move_drag(event.position)
		accept_event()
