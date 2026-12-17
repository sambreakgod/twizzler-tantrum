extends RefCounted

const FOOD := preload("res://art/twizzler.webp")

static func draw_food(canvas: CanvasItem, at: Vector2, angle: float, size := 1.0) -> void:
	canvas.draw_set_transform(at, angle + PI * 0.5, Vector2.ONE * size)
	canvas.draw_texture_rect(FOOD, Rect2(-15, -37, 30, 74), false)
	canvas.draw_set_transform(Vector2.ZERO)
