extends Node2D

signal sound(effect: String)
signal fire(at: Vector2)
signal transformed

const Food := preload("res://scripts/twizzler.gd")
const Chef := preload("res://scripts/chef.gd")
const MICROWAVE := preload("res://art/microwave.webp")
const BLENDER := preload("res://art/blender.webp")
const OVEN := Rect2(9, 536, 153, 94)
const WINDOW := Rect2(19, 554, 101, 54)
const MIXER := Rect2(403, 378, 123, 177)
const JAR := Rect2(417, 392, 83, 99)
const CAPACITY := 3

var stored := 0
var cook_time := 0.0
var volley := 0
var launch_delay := 0.0
var jar_loaded := false
var blend_time := 0.0
var puff := 0.0
var clock := 0.0
var oven_target := false
var jar_target := false
var jeremy: Chef

func load_food() -> bool:
	if cook_time > 0 or volley > 0 or stored >= CAPACITY:
		return false
	stored += 1
	sound.emit("appliance_button")
	return true

func cook() -> void:
	if stored > 0 and cook_time <= 0 and volley == 0:
		cook_time = 2.1
		sound.emit("microwave")

func blend() -> void:
	if jar_loaded and blend_time <= 0:
		blend_time = 2.0
		sound.emit("blender")

func reset() -> void:
	stored = 0
	cook_time = 0
	volley = 0
	launch_delay = 0
	jar_loaded = false
	blend_time = 0
	puff = 0
	oven_target = false
	jar_target = false
	queue_redraw()

func tick(delta: float) -> void:
	clock += delta
	if cook_time > 0:
		cook_time -= delta
		if cook_time <= 0:
			volley = stored
			stored = 0
			launch_delay = 0
			sound.emit("appliance_button")
	if volley > 0:
		launch_delay -= delta
		if launch_delay <= 0:
			volley -= 1
			launch_delay = 0.15
			fire.emit(Vector2(145, 578))
	if blend_time > 0:
		blend_time -= delta
		if blend_time <= 0:
			jar_loaded = false
			puff = 0.72
			transformed.emit()
	puff = maxf(0, puff - delta)
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(MICROWAVE, OVEN, false)
	draw_texture_rect(BLENDER, MIXER, false)
	if cook_time > 0:
		draw_rect(WINDOW, Color(1, 0.46, 0.06, 0.30 + 0.12 * sin(clock * 14)))
		draw_circle(Vector2(136, 577), 7, Color("#ffe189"), true, -1, true)
	for i in range(stored):
		var angle := clock * 6 + i * TAU / CAPACITY if cook_time > 0 else i * 0.38
		Food.draw_food(self, WINDOW.get_center() + Vector2((i - 1) * 22 + 7, 0), angle, 0.41)
	if oven_target:
		draw_rect(WINDOW, Color("#ffd267"), false, 3)
	if jar_target:
		draw_rect(JAR, Color("#9af4e6"), false, 3)
	if jar_loaded and is_instance_valid(jeremy):
		var phase := clock * 17 if blend_time > 0 else 0.0
		var at := JAR.get_center() + Vector2(sin(phase) * 12, cos(phase * 1.2) * 3)
		draw_set_transform(at, sin(phase) * 0.33)
		draw_texture_rect(jeremy._expression(), Rect2(-29, -39, 58, 71), false)
		draw_set_transform(Vector2.ZERO)
		if blend_time > 0:
			for i in range(4):
				draw_arc(JAR.get_center(), 24 + i * 4, phase + i, phase + i + 2.4, 18, Color("#ffdc87"), 3, true)
	if puff > 0:
		for i in range(9):
			var direction := Vector2.from_angle(i * TAU / 9)
			var drift := direction * (0.72 - puff) * 138
			draw_circle(JAR.get_center() + drift, 8 + i % 3 * 5, Color(1, 0.94, 0.73, puff), true, -1, true)
