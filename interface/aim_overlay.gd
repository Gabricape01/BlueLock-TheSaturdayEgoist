extends Control
var points := PackedVector2Array()
var sector := PackedVector2Array()

func set_points(value: PackedVector2Array) -> void:
	points = value
	queue_redraw()

func set_sector(value: PackedVector2Array) -> void:
	sector = value
	queue_redraw()

func _draw() -> void:
	if sector.size()>1:
		draw_polyline(sector,Color(0.55,0.82,1.0,0.28),2.0,true)
	# Always draw the actual input, never a predicted replacement.
	if points.size()>1:
		draw_polyline(points,Color(0.03,0.12,0.2,0.8),7.0,true)
		draw_polyline(points,Color("37e8ff"),3.0,true)
		var axis:=points[-1]-points[-2]
		if axis.length_squared()>0.01:
			var tip:=points[-1]
			var arm:=-axis.normalized()*16.0
			for turn in [-0.5,0.5]:
				draw_line(tip,tip+arm.rotated(turn),Color("c4ffff"),4.0,true)
		draw_circle(points[-1],5.0,Color(0.85,0.98,1.0))
