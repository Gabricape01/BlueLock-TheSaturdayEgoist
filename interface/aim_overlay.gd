extends Control
var points := PackedVector2Array()
var prediction := PackedVector2Array()

func set_points(value: PackedVector2Array) -> void:
	points = value
	queue_redraw()

func set_prediction(value: PackedVector2Array) -> void:
	prediction = value
	queue_redraw()

func _draw() -> void:
	# A single blue line: the realizable interpretation of the gesture.
	var line := prediction if prediction.size()>1 else points
	if line.size()>1:
		draw_polyline(line,Color(0.03,0.12,0.2,0.8),7.0,true)
		draw_polyline(line,Color(0.60,0.96,1.0),3.0,true)
		draw_circle(line[-1],5.0,Color(0.85,0.98,1.0))
