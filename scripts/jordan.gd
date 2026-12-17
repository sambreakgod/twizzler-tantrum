extends Node2D

const ART := preload("res://art/jordan.webp")
const UI := preload("res://scripts/studio_ui.gd")
const SCOLDS := [
	"IT'S A TWIZZLER, NOT A BLOODY FEATHER!",
	"MY NAN COULD HIT HARDER THAN THAT!",
	"PUT SOME EFFORT INTO IT!",
	"THAT WAS BLOODY PATHETIC!",
	"YOU CALL THAT A SWING?!",
	"COME ON, YOU DONUT!",
	"IT'S BLOODY RAW!",
]
const SNACK := [
	"LOOK AT THE STATE OF YOU!",
	"YOU'RE NOT A CHEF ANYMORE, YOU'RE A SNACK!",
	"FINALLY, SOMETHING ON THIS MENU HAS SOME FLAVOUR!",
	"THAT'S THE MOST USEFUL YOU'VE EVER BEEN!",
]
const PRAISE := [
	"NOW THAT'S MORE LIKE IT!",
	"FINALLY! SOME COMPETENCE!",
	"BEAUTIFUL. ABSOLUTELY BEAUTIFUL.",
]
const ENTER := 0.72
const EXIT := 4.15
const END := 4.8

signal speaking(approval: bool)
var age := END
var cooldown := 0.0
var idle := 0.0
var weak := 0
var strong := 0
var misses := 0
var snack := false
var approval := false
var line := ""
var idle_visit := false
var bubble := StyleBoxFlat.new()

func _ready() -> void:
	bubble.bg_color = UI.CREAM
	bubble.border_color = UI.INK
	bubble.set_border_width_all(4)
	bubble.set_corner_radius_all(18)

func active() -> bool:
	return age < END

func interact() -> void:
	idle = 0.0
	idle_visit = false

func hit(force: float) -> void:
	misses = 0
	weak = weak + 1 if force <= 160 else 0
	strong = strong + 1 if force >= 270 else 0
	if weak >= 5:
		_visit(false)
	elif strong >= 3 and randf() < 0.50:
		_visit(true)

func miss() -> void:
	weak = 0
	strong = 0
	misses += 1
	if misses >= 3:
		_visit(false)

func tick(delta: float) -> void:
	if active():
		var before := age
		age = minf(age + delta, END)
		if before < ENTER and age >= ENTER:
			speaking.emit(approval)
		queue_redraw()
		return
	cooldown = maxf(0.0, cooldown - delta)
	idle += delta
	if idle >= 15.0 and not idle_visit and _visit(false):
		idle_visit = true

func reset() -> void:
	snack = false
	age = END
	cooldown = 0
	weak = 0
	strong = 0
	misses = 0
	interact()
	queue_redraw()

func _visit(praise: bool) -> bool:
	if active() or cooldown > 0:
		return false
	age = 0
	cooldown = randf_range(18, 32)
	weak = 0
	strong = 0
	misses = 0
	approval = praise
	line = SNACK.pick_random() if snack else (PRAISE.pick_random() if praise else SCOLDS.pick_random())
	queue_redraw()
	return true

func _draw() -> void:
	if not active():
		return
	var arrival := smoothstep(0, ENTER, age)
	var departure := smoothstep(EXIT, END, age)
	var at := Vector2(451 + (1 - arrival + departure) * 200, 562)
	var stamp := sin(age * 36) * (7.0 if age < ENTER or age > EXIT else 1.5)
	var shout := maxf(0, 1 - absf(age - ENTER) * 5)
	draw_set_transform(at + Vector2(0, -absf(stamp)), stamp * 0.009, Vector2(1 + shout * 0.1, 1 - shout * 0.07))
	draw_texture_rect(ART, Rect2(-92, -178, 184, 325), false)
	draw_set_transform(Vector2.ZERO)
	if age < ENTER or age > EXIT:
		return
	var font_size := 16 if line.length() > 43 else 20
	var width := maxf(268, UI.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 28)
	var panel := Rect2(525 - width, 164, width, 62)
	var tail := PackedVector2Array([Vector2(451, 223), Vector2(466, 244), Vector2(477, 223)])
	draw_colored_polygon(tail, UI.CREAM)
	draw_polyline(tail, UI.INK, 4, true)
	draw_style_box(bubble, panel)
	draw_string(UI.FONT, panel.position + Vector2(0, 22), "JORDAN RAMSIDE", HORIZONTAL_ALIGNMENT_CENTER, width, 15, Color("#a12a45"))
	draw_string(UI.FONT, panel.position + Vector2(0, 47), line, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, UI.INK)
