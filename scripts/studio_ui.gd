extends CanvasLayer

signal cook_requested
signal blender_requested
signal started
signal menu_requested
signal mode_selected(index: int)
signal reset_requested
signal sound_toggled

const FONT := preload("res://art/LilitaOne-Regular.ttf")
const LOGO := preload("res://art/logo.webp")
const SOUND := preload("res://art/sound.webp")
const RESET := preload("res://art/reset.webp")
const BURST := preload("res://art/burst.webp")
const ICONS := [preload("res://art/whip.webp"), preload("res://art/throw.webp"), preload("res://art/feed.webp")]
const MODES := ["WHIP", "THROW", "FEED"]
const INK := Color("#301331")
const CREAM := Color("#fff5cd")
const GOLD := Color("#ffd03c")
const RED := Color("#ed3436")
const TEAL := Color("#087f83")

var buttons: Array[Button] = []
var modes: Array[Button] = []
var title := Control.new()
var hud := Control.new()
var hits: Label
var eaten: Label
var hint: Label
var sound_buttons: Array[Button] = []
var touch_id := -1
var pressed: Button
var oven_label: Label
var blender_label: Label
var blender_button: Button

func _ready() -> void:
	for group in [title, hud]:
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(group)
	var logo := _picture(title, LOGO, Rect2(36, 22, 468, 240))
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(logo, "position:y", 32.0, 1.3)
	bob.tween_property(logo, "position:y", 22.0, 1.3)
	var play := _button(title, Rect2(107, 785, 326, 93), "PLAY", RED)
	_text(play, "PLAY", Rect2(0, 4, 326, 80), 60)
	play.pressed.connect(started.emit)
	_sound_control(title, Vector2(448, 810))
	_picture(hud, LOGO, Rect2(158, 12, 223, 114))
	_text(hud, "JEREMY OLIVEHAIR", Rect2(148, 125, 244, 21), 16, GOLD)
	hits = _counter(BURST, "HITS", 15)
	eaten = _counter(ICONS[2], "EATEN", 81)
	var reset := _button(hud, Rect2(443, 9, 73, 57), "Reset", RED)
	_picture(reset, RESET, Rect2(15, 7, 43, 42))
	reset.pressed.connect(reset_requested.emit)
	_sound_control(hud, Vector2(443, 80))
	var home := _button(hud, Rect2(12, 153, 86, 39), "Menu", INK)
	_text(home, "MENU", Rect2(0, 0, 86, 39), 19)
	home.pressed.connect(menu_requested.emit)
	hint = _text(hud, "", Rect2(0, 761, 540, 47), 22)
	for index in range(3):
		var button := _button(hud, Rect2(16 + index * 172, 825, 162, 110), MODES[index], TEAL)
		button.toggle_mode = true
		button.pressed.connect(mode_selected.emit.bind(index))
		_picture(button, ICONS[index], Rect2(35, -14, 92, 86))
		_text(button, MODES[index], Rect2(0, 66, 162, 40), 32)
		modes.append(button)
	var cook_button := _button(hud, Rect2(12, 632, 146, 49), "Cook loaded twizzlers", RED)
	oven_label = _text(cook_button, "", Rect2(0, 0, 146, 49), 18)
	cook_button.pressed.connect(cook_requested.emit)
	blender_button = _button(hud, Rect2(402, 553, 126, 48), "Grab Jeremy for the blender", TEAL)
	blender_label = _text(blender_button, "", Rect2(0, 0, 126, 48), 18)
	blender_button.pressed.connect(blender_requested.emit)
	show_title(true)

func show_title(visible: bool) -> void:
	title.visible = visible
	hud.visible = not visible
	touch_id = -1
	pressed = null

func select_mode(index: int, help: String) -> void:
	for i in range(modes.size()):
		var active := i == index
		modes[i].set_pressed_no_signal(active)
		modes[i].position.y = 814 if active else 825
	hint.text = help

func update_appliances(oven: String, blender: String, grabbing: bool) -> void:
	oven_label.text = oven
	blender_label.text = blender
	blender_button.set_pressed_no_signal(grabbing)

func _sound_control(parent: Control, at: Vector2) -> void:
	var button := _button(parent, Rect2(at, Vector2(73, 57)), "Mute sound", TEAL)
	_picture(button, SOUND, Rect2(13, 8, 47, 41))
	var slash := Line2D.new()
	slash.points = PackedVector2Array([Vector2(16, 47), Vector2(56, 10)])
	slash.default_color = RED
	slash.width = 6
	slash.antialiased = true
	slash.visible = false
	button.add_child(slash)
	button.pressed.connect(sound_toggled.emit)
	sound_buttons.append(button)

func update_sound(enabled: bool) -> void:
	for button in sound_buttons:
		button.tooltip_text = "Mute sound" if enabled else "Enable sound"
		button.get_child(1).visible = not enabled

func _counter(texture: Texture2D, caption: String, y: int) -> Label:
	var plate := Panel.new()
	plate.position = Vector2(16, y)
	plate.size = Vector2(122, 56)
	plate.add_theme_stylebox_override("panel", _box(INK, Color("#ffbd54"), 2, 23))
	hud.add_child(plate)
	_picture(plate, texture, Rect2(-7, 0, 60, 58))
	_text(plate, caption, Rect2(47, 1, 68, 20), 15, GOLD)
	return _text(plate, "", Rect2(47, 18, 68, 34), 30)

func _picture(parent: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = rect.position
	picture.size = rect.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture

func _text(parent: Control, value: String, rect: Rect2, height: int, color := CREAM) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 7 if height >= 20 else 0)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.add_theme_color_override("font_shadow_color", INK)
	parent.add_child(label)
	return label

func _box(fill: Color, edge: Color, border: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	return box

func _button(parent: Control, rect: Rect2, caption: String, color: Color) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	for state in ["hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.position = rect.position
	button.size = rect.size
	button.tooltip_text = caption
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.draw.connect(_paint_button.bind(button, color))
	parent.add_child(button)
	buttons.append(button)
	return button

func _paint_button(button: Button, color: Color) -> void:
	var active := button.button_pressed or button == pressed
	var fill := GOLD if active else color
	if button.is_hovered():
		fill = fill.lightened(0.12)
	var rect := Rect2(Vector2.ZERO, button.size)
	var radius := mini(30, int(button.size.y * 0.43))
	var depth := 5 if button.size.y < 70 else 8
	button.draw_style_box(_box(fill.darkened(0.5), INK, 4, radius), rect.grow_side(SIDE_BOTTOM, depth))
	button.draw_style_box(_box(fill, INK, 4, radius), rect)
	button.draw_style_box(_box(Color.TRANSPARENT, CREAM if active else Color("#ffcb74"), 3, radius - 4), rect.grow(-5))
	if button.size.y > 70:
		button.draw_line(Vector2(radius, 11), Vector2(rect.size.x - radius, 11), Color(1, 1, 1, 0.25), 5, true)
	button.draw_arc(Vector2(radius, radius), radius - 11, PI * 1.12, PI * 1.45, 10, Color(1, 1, 1, 0.52), 3, true)

func over_button(at: Vector2) -> Button:
	for button in buttons:
		if button.is_visible_in_tree() and button.get_rect().has_point(at):
			return button
	return null

func handle_touch(event: InputEventScreenTouch) -> bool:
	if event.pressed and not event.canceled and touch_id < 0:
		pressed = over_button(event.position)
		if pressed:
			touch_id = event.index
			pressed.queue_redraw()
			return true
	if event.index == touch_id and not event.pressed:
		var button := pressed
		cancel_touch()
		if not event.canceled and button.get_rect().has_point(event.position):
			button.pressed.emit()
		return true
	return false

func cancel_touch() -> void:
	if pressed:
		pressed.queue_redraw()
	pressed = null
	touch_id = -1
