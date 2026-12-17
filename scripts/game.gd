extends Node2D

const Chef = preload("res://scripts/chef.gd")
const FoodArt = preload("res://scripts/twizzler.gd")
const Sounds = preload("res://scripts/sounds.gd")
const CANTEEN = preload("res://art/canteen.svg")
const INK := Color("#203532")
const CREAM := Color("#fff1c8")
const MINT := Color("#bde0a7")
const GOLD := Color("#f4b960")
const COURT := Rect2(0, 146, 540, 674)
const MAX_PROJECTILES := 10
const MAX_STUCK := 8
const QUIPS := [
	"Think of the nutritional value!",
	"Where are the vegetables?!",
	"That's highly processed!",
	"I had a perfectly good lentil plan.",
	"This is a very unusual parents’ evening.",
	"That's a Category Five lunch.",
	"Someone get the dinner bell!",
]
const FEED_QUIPS := [
	"Not another one!",
	"I've made a terrible mistake.",
	"I can hear my waistcoat thinking.",
	"Does gravy count as a vegetable?",
]
const MODES := ["Whip", "Throw", "Feed"]
const HELP := [
	"Swipe across Jamie to land a slap.",
	"Flick towards Jamie. Faster flicks hit harder.",
	"Drag a twizzler into Jamie’s mouth.",
]

var chef: Chef
var sounds: Sounds
var fonts: Font
var overlay: Node2D
var touch_button: Button
var touch_button_id := -1
var touch_controls: Array[Button] = []
var ui: CanvasLayer
var surface: Control
var mode_buttons: Array[Button] = []
var sound_button: Button
var hits_label: Label
var eats_label: Label
var hint: Label
var hits := 0
var mode := 0
var pointer := -2
var finger := Vector2.ZERO
var swipe_start := Vector2.ZERO
var last_sample := Vector2.ZERO
var gesture_age := 0.0
var swing_angle := 0.0
var gesture_hit := false
var held_food := false
var swing_segments: Array[Dictionary] = []
var projectiles: Dictionary = {}
var stuck: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var bubble := ""
var bubble_life := 0.0
var mouth_ping := 0.0
var swallow_in := 0.0

func _ready() -> void:
	RenderingServer.set_default_clear_color(INK)
	fonts = ThemeDB.fallback_font
	sounds = Sounds.new()
	add_child(sounds)
	_make_boundaries()
	_make_ui()
	_reset()
	overlay = Node2D.new()
	overlay.z_index = 1
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)

func _make_boundaries() -> void:
	for wall in [Rect2(-16, 144, 16, 702), Rect2(540, 144, 16, 702),
			Rect2(0, 786, 540, 40), Rect2(0, 118, 540, 28)]:
		var body := StaticBody2D.new()
		var shape := RectangleShape2D.new()
		shape.size = wall.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		body.position = wall.get_center()
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.38
		body.add_child(collider)
		add_child(body)

func _make_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	surface = Control.new()
	surface.size = Vector2(540, 960)
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(surface)
	_panel(Rect2(0, 0, 540, 138), INK)
	_panel(Rect2(0, 138, 540, 5), GOLD)
	_panel(Rect2(0, 813, 540, 147), INK)
	_panel(Rect2(0, 809, 540, 4), GOLD)
	_label("THE SCHOOL CANTEEN", Rect2(24, 13, 320, 25), 15, MINT)
	_label("Twizzler Tantrum", Rect2(22, 35, 485, 57), 41, CREAM)
	eats_label = _label("", Rect2(24, 96, 252, 25), 17, CREAM)
	hits_label = _label("", Rect2(222, 96, 145, 25), 17, CREAM)
	sound_button = _button("Sound on", Rect2(399, 88, 117, 41), INK.lightened(0.12), CREAM)
	sound_button.pressed.connect(_toggle_sound)
	var reset := _button("Reset", Rect2(418, 15, 98, 37), GOLD, INK)
	reset.pressed.connect(_reset)
	hint = _label("", Rect2(18, 824, 504, 30), 16, CREAM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for index in range(MODES.size()):
		var control := _button(MODES[index], Rect2(19 + index * 170, 866, 162, 66), MINT, INK)
		control.toggle_mode = true
		control.pressed.connect(_set_mode.bind(index))
		mode_buttons.append(control)
	_set_mode(0)

func _panel(rect: Rect2, colour: Color) -> void:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.color = colour
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(panel)

func _label(value: String, rect: Rect2, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", fonts)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	surface.add_child(label)
	return label

func _button(value: String, rect: Rect2, fill: Color, colour: Color) -> Button:
	var button := Button.new()
	button.text = value
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_override("font", fonts)
	button.add_theme_font_size_override("font_size", 22 if rect.size.y > 50 else 15)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, colour)
	button.add_theme_stylebox_override("normal", _style(fill))
	button.add_theme_stylebox_override("hover", _style(fill.lightened(0.16)))
	button.add_theme_stylebox_override("pressed", _style(GOLD))
	var focus := _style(Color.TRANSPARENT)
	focus.set_border_width_all(3)
	focus.border_color = CREAM
	button.add_theme_stylebox_override("focus", focus)
	surface.add_child(button)
	touch_controls.append(button)
	return button

func _style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(12)
	style.shadow_color = Color("#102320")
	style.shadow_size = 3 if fill.a > 0 else 0
	style.shadow_offset = Vector2(0, 3)
	return style

func _set_mode(index: int) -> void:
	mode = index
	_cancel()
	for other in range(mode_buttons.size()):
		mode_buttons[other].set_pressed_no_signal(other == mode)
	hint.text = HELP[mode]

func _toggle_sound() -> void:
	sounds.enabled = not sounds.enabled
	if not sounds.enabled:
		sounds.stop()
	sound_button.text = "Sound on" if sounds.enabled else "Sound off"

func _reset() -> void:
	_cancel()
	for projectile in projectiles:
		remove_child(projectile)
		projectile.queue_free()
	projectiles.clear()
	if is_instance_valid(chef):
		remove_child(chef)
		chef.queue_free()
	chef = Chef.new()
	add_child(chef)
	stuck.clear()
	sparks.clear()
	hits = 0
	bubble = ""
	bubble_life = 0.0
	mouth_ping = 0.0
	swallow_in = 0.0
	sounds.stop()
	_update_counts()

func _update_counts() -> void:
	hits_label.text = "HITS  %02d" % hits
	eats_label.text = "TWIZZLERS EATEN  %02d" % chef.eaten

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.index == touch_button_id and not event.pressed:
			var selected := touch_button
			touch_button = null
			touch_button_id = -1
			if not event.canceled and selected.get_rect().has_point(event.position):
				selected.pressed.emit()
			return
		if event.pressed and touch_button_id == -1:
			for button in touch_controls:
				if button.get_rect().has_point(event.position):
					touch_button = button
					touch_button_id = event.index
					return
		if event.canceled and event.index == pointer:
			_cancel()
		elif event.pressed:
			_begin(event.index, event.position)
		elif pointer == event.index:
			_release(event.position)
	elif event is InputEventScreenDrag and event.index == pointer:
		_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin(-1, event.position)
		elif pointer == -1:
			_release(event.position)
	elif event is InputEventMouseMotion and pointer == -1:
		_drag(event.position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel()
		touch_button = null
		touch_button_id = -1

func _begin(id: int, at: Vector2) -> void:
	if pointer != -2 or not COURT.has_point(at):
		return
	pointer = id
	swipe_start = at
	finger = at
	last_sample = at
	gesture_age = 0.0
	gesture_hit = false
	held_food = true
	swing_angle = 0.0

func _drag(at: Vector2) -> void:
	var bounds := COURT.grow(-2)
	at = at.clamp(bounds.position, bounds.end)
	var motion := at - finger
	if motion.length_squared() < 1.0:
		return
	if mode == 0 and held_food and not gesture_hit:
		if swing_segments.size() >= 32:
			swing_segments.pop_front()
		swing_segments.append({"from": finger, "to": at, "age": gesture_age})
	elif mode == 2 and held_food:
		var mouth := chef.mouth()
		if Geometry2D.get_closest_point_to_segment(mouth, finger, at).distance_to(mouth) <= 25:
			_feed()
	last_sample = finger
	finger = at
	swing_angle = motion.angle()

func _release(at: Vector2) -> void:
	_drag(at)
	if mode == 1 and finger.distance_to(swipe_start) >= 23.0:
		var swipe := finger - swipe_start
		var speed := clampf(swipe.length() / maxf(gesture_age, 0.065), 240.0, 1550.0)
		var end_direction := finger - last_sample
		var direction := swipe.normalized()
		if end_direction.length() >= 6.0 and end_direction.normalized().dot(direction) > 0.5:
			direction = direction.lerp(end_direction.normalized(), 0.35).normalized()
		_launch(swipe_start + direction * 15, direction * speed)
	pointer = -2
	held_food = false

func _cancel() -> void:
	pointer = -2
	held_food = false
	gesture_hit = false
	swing_segments.clear()

func _physics_process(delta: float) -> void:
	if pointer != -2:
		gesture_age += delta
	if not gesture_hit:
		for segment in swing_segments:
			var motion: Vector2 = segment.to - segment.from
			var direction := motion.normalized()
			var query := PhysicsRayQueryParameters2D.create(segment.from, segment.to + direction * 29.0, 2)
			query.hit_from_inside = true
			var result := get_world_2d().direct_space_state.intersect_ray(query)
			if not result.is_empty():
				gesture_hit = true
				var power := clampf(motion.length() / maxf(delta, minf(segment.age, 0.14)), 90.0, 430.0)
				_hit(result.collider, result.position, direction * power)
				break
	swing_segments.clear()
	for projectile in projectiles.keys():
		var data: Dictionary = projectiles[projectile]
		data.life -= delta
		if data.life <= 0 or not Rect2(-55, 93, 650, 764).has_point(projectile.position):
			_discard(projectile)
	for index in range(stuck.size() - 1, -1, -1):
		stuck[index].life -= delta
		if stuck[index].life <= 0:
			stuck.remove_at(index)

func _launch(from: Vector2, velocity: Vector2) -> void:
	if projectiles.size() >= MAX_PROJECTILES:
		_discard(projectiles.keys()[0])
	var food := RigidBody2D.new()
	food.position = from.clamp(Vector2(9, 155), Vector2(531, 774))
	food.rotation = velocity.angle()
	food.linear_velocity = velocity
	food.angular_velocity = clampf(velocity.x * 0.022, -21, 21)
	food.mass = 0.32
	food.gravity_scale = 0.62
	food.collision_layer = 0
	food.collision_mask = 3
	food.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	food.contact_monitor = true
	food.max_contacts_reported = 4
	food.physics_material_override = PhysicsMaterial.new()
	food.physics_material_override.bounce = 0.52
	var collider := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13
	collider.shape = shape
	food.add_child(collider)
	projectiles[food] = {"life": 4.4, "scored": false, "launch_speed": velocity.length()}
	food.body_entered.connect(_contact.bind(food))
	add_child(food)

func _contact(body: Node, projectile: RigidBody2D) -> void:
	_resolve_contact.call_deferred(body, projectile)

func _resolve_contact(body: Node, projectile: RigidBody2D) -> void:
	if not is_instance_valid(projectile) or not projectiles.has(projectile) or not is_instance_valid(body):
		return
	var data: Dictionary = projectiles[projectile]
	if body is RigidBody2D and body.get_parent() == chef and not data.scored:
		data.scored = true
		var direction: Vector2 = (body.position - projectile.position).normalized()
		var strength := clampf(data.launch_speed * 0.22, 80, 310)
		_hit(body, projectile.position, direction * strength)
		if hits % 3 == 2 and body != chef.parts.head:
			if stuck.size() >= MAX_STUCK:
				stuck.pop_front()
			stuck.append({"body": body, "at": body.to_local(projectile.position).limit_length(37),
				"angle": projectile.rotation - body.rotation, "life": 2.9})
			_discard(projectile)
	elif body is StaticBody2D and projectile.linear_velocity.length() > 115:
		sounds.play("bounce")

func _discard(projectile: RigidBody2D) -> void:
	projectiles.erase(projectile)
	remove_child(projectile)
	projectile.queue_free()

func _hit(body: RigidBody2D, at: Vector2, impulse: Vector2) -> void:
	hits += 1
	chef.strike(body, at, impulse)
	_update_counts()
	sounds.play("slap")
	if sparks.size() >= 12:
		sparks.pop_front()
	sparks.append({"at": at, "life": 0.33, "impact": true})
	if hits == 1 or hits % 3 == 0:
		_say(QUIPS.pick_random())

func _feed() -> void:
	held_food = false
	chef.feed()
	_update_counts()
	mouth_ping = 0.28
	swallow_in = 0.65
	sounds.play("chew")
	if chef.eaten == 1 or chef.eaten % 4 == 0:
		_say(FEED_QUIPS.pick_random())

func _say(line: String) -> void:
	bubble = line
	bubble_life = 2.5

func _process(delta: float) -> void:
	if not is_instance_valid(chef):
		return
	bubble_life = maxf(0.0, bubble_life - delta)
	mouth_ping = maxf(0.0, mouth_ping - delta)
	if swallow_in > 0.0:
		swallow_in -= delta
		if swallow_in <= 0.0:
			if chef.eaten % 5 == 0:
				sounds.play("burp")
				chef.burp_time = 0.48
				_say("Pardon my lunch.")
				if sparks.size() >= 12:
					sparks.pop_front()
				sparks.append({"at": chef.mouth(), "life": 0.6, "impact": false})
			else:
				sounds.play("swallow")
	for index in range(sparks.size() - 1, -1, -1):
		sparks[index].life -= delta
		if sparks[index].life <= 0:
			sparks.remove_at(index)
	overlay.queue_redraw()

func _draw() -> void:
	draw_texture(CANTEEN, Vector2.ZERO)
	draw_string(fonts, Vector2(135, 346), "HOT  SCHOOL  DINNERS", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, INK)
	draw_string(fonts, Vector2(50, 180), "GIVE PEAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	draw_string(fonts, Vector2(53, 271), "A CHANCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	draw_string(fonts, Vector2(425, 181), "EAT YOUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	draw_string(fonts, Vector2(424, 268), "GREENS!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	draw_string(fonts, Vector2(400, 721), "TURKEY", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	draw_string(fonts, Vector2(395, 742), "TWIZZLERS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	draw_set_transform(Vector2(268, 680), 0.0, Vector2(2.8, 0.42))
	draw_circle(Vector2.ZERO, 34, Color("#31574f"), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func _draw_overlay() -> void:
	for projectile in projectiles:
		FoodArt.draw_food(overlay, projectile.position, projectile.rotation, 0.83)
	for food in stuck:
		var body: RigidBody2D = food.body
		FoodArt.draw_food(overlay, body.to_global(food.at), body.rotation + food.angle, 0.65)
	for spark in sparks:
		var at: Vector2 = spark.at
		var age: float = (0.33 if spark.impact else 0.6) - spark.life
		if spark.impact:
			for step in range(7):
				var ray := Vector2.from_angle(step * TAU / 7.0)
				var start := at + ray * (16 + age * 74)
				overlay.draw_line(start, start + ray * (16 - age * 30), GOLD, 4, true)
		else:
			for step in range(4):
				var center := at + Vector2(12 + step * 9, -12 - age * 66 - step * 5)
				overlay.draw_circle(center, 8 + step, Color(1, 0.93, 0.69, spark.life), true, -1, true)
	if held_food:
		if mode == 2:
			var target := chef.mouth()
			overlay.draw_arc(target, 25, 0, TAU, 36, MINT, 3, true)
		if mode == 0 and finger.distance_to(last_sample) > 8:
			var tip := finger + Vector2.from_angle(swing_angle) * 28
			var tail := finger.lerp(last_sample, 0.7)
			overlay.draw_line(tail, tip, Color(1, 0.88, 0.59, 0.66), 7, true)
		FoodArt.draw_food(overlay, finger, swing_angle, 1.03)
	if mouth_ping > 0:
		overlay.draw_arc(chef.mouth(), 30 * (1.15 - mouth_ping), 0, TAU, 36, MINT, 4, true)
	if bubble_life > 0:
		_draw_bubble()

func _draw_bubble() -> void:
	var width := minf(fonts.get_string_size(bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40, 490.0)
	var head: Vector2 = chef.parts.head.position
	var center := Vector2(clampf(head.x, width * 0.5 + 17, 523 - width * 0.5), clampf(head.y - 105, 190, 340))
	var rect := Rect2(center - Vector2(width * 0.5, 23), Vector2(width, 46))
	var paper := _style(CREAM)
	paper.border_color = INK
	paper.set_border_width_all(3)
	overlay.draw_style_box(paper, rect)
	var tail_x := clampf(head.x, rect.position.x + 14, rect.end.x - 15)
	var tail := PackedVector2Array([Vector2(tail_x - 9, rect.end.y - 3),
		Vector2(tail_x + 3, rect.end.y + 14), Vector2(tail_x + 12, rect.end.y - 3)])
	overlay.draw_colored_polygon(tail, CREAM)
	overlay.draw_polyline(tail, INK, 3, true)
	overlay.draw_string(fonts, rect.position + Vector2(0, 29), bubble,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 18, INK)
