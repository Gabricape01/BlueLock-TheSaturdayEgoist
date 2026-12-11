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
	if points.size()>1:
		draw_polyline(points,Color(0.6,0.96,1.0,0.45),2.0,true)
	if prediction.size()>1:
		draw_polyline(prediction,Color(0.03,0.12,0.2,0.8),7.0,true)
		draw_polyline(prediction,Color(1.0,0.83,0.35),3.0,true)
		for i in range(0,prediction.size(),3):
			draw_circle(prediction[i],3.0,Color(1.0,0.95,0.7))
