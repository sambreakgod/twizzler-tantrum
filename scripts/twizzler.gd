extends Node2D

const CRUST := Color("#713831")
const ORANGE := Color("#e78041")
const CRUMB := Color("#ffc278")

static func draw_food(canvas: CanvasItem, at: Vector2, angle: float, size := 1.0) -> void:
	canvas.draw_set_transform(at, angle, Vector2.ONE * size)
	var spiral := PackedVector2Array()
	for step in range(25):
		var x := step * 2.25 - 27.0
		spiral.append(Vector2(x, sin(step * 0.74) * 6.0))
	canvas.draw_polyline(spiral, CRUST, 12, true)
	canvas.draw_circle(spiral[0], 6, CRUST, true, -1, true)
	canvas.draw_circle(spiral[-1], 6, CRUST, true, -1, true)
	canvas.draw_polyline(spiral, ORANGE, 8, true)
	for step in [2, 6, 10, 14, 18, 22]:
		canvas.draw_circle(spiral[step] + Vector2(0, -2), 1.5, CRUMB)
	canvas.draw_set_transform(Vector2.ZERO)
