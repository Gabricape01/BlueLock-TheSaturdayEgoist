extends Control
var points := PackedVector2Array()
func set_points(value: PackedVector2Array) -> void:
	points = value
	queue_redraw()
func _draw() -> void:
	if points.size()>1:
		draw_polyline(points,Color(0.03,0.12,0.2,0.8),8.0,true)
		draw_polyline(points,Color(0.6,0.96,1.0),3.0,true)
		draw_circle(points[-1],8.0,Color(0.9,1,1))
