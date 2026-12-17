extends Node2D

const Chef = preload("res://scripts/chef.gd")
const FoodArt = preload("res://scripts/twizzler.gd")
const Sounds = preload("res://scripts/sounds.gd")
const Appliances := preload("res://scripts/appliances.gd")
const HOT_QUIPS := [
	"Ow! That's piping hot!", "Why is it spicy now?!", "My face is being flash-fried!",
	"That should have come with a warning!", "Please stop cooking the ammunition!",
]
const SNACK_QUIPS := [
	"You've turned me into lunch!", "I'm still conscious!", "Why have I become the product?!",
	"This is deeply undignified.", "I used to be a chef...", "I've become my own worst nightmare.",
]
const Jordan := preload("res://scripts/jordan.gd")
const StudioUI := preload("res://scripts/studio_ui.gd")
const STUDIO := preload("res://art/studio.webp")
const CARTON := preload("res://art/carton.webp")
const INK := StudioUI.INK
const CREAM := StudioUI.CREAM
const GOLD := StudioUI.GOLD
const MINT := Color("#70ffe9")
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
const UPSET_QUIPS := [
	"I only wanted healthier school dinners!",
	"I miss cooking vegetables.",
	"This is the worst cooking show ever.",
	"Can somebody get me a salad?",
	"I want to go home.",
]
const FEED_QUIPS := [
	"Not another one!",
	"I've made a terrible mistake.",
	"I can hear my waistcoat thinking.",
	"Does gravy count as a vegetable?",
]
const HELP := [
	"Swipe across Jeremy to land a slap.",
	"Flick towards Jeremy. Faster flicks hit harder.",
	"Drag a twizzler into Jeremy’s mouth.",
]

var chef: Chef
var appliances := Appliances.new()
var grab_mode := false
var grabbing := false
var grab_offset := Vector2.ZERO
var hot_dialogue_delay := 0.0
var jordan := Jordan.new()
var released_swing := false
var sounds: Sounds
var ui := StudioUI.new()
var overlay := Node2D.new()
var paper := StyleBoxFlat.new()
var shake := 0.0
var feed_angle := 0.0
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
	paper.bg_color = CREAM
	paper.set_corner_radius_all(20)
	paper.border_color = INK
	paper.set_border_width_all(3)
	add_child(ui)
	ui.started.connect(_start)
	ui.menu_requested.connect(_title)
	ui.sound_toggled.connect(_toggle_sound)
	ui.reset_requested.connect(_reset)
	ui.mode_selected.connect(_set_mode)
	sounds = Sounds.new()
	add_child(sounds)
	_make_boundaries()
	jordan.z_index = 2
	add_child(jordan)
	jordan.speaking.connect(func(approval: bool) -> void:
		sounds.play("jordan_praise" if approval else "jordan_shout"))
	appliances.z_index = 1
	add_child(appliances)
	appliances.sound.connect(sounds.play)
	appliances.fire.connect(_fire_hot)
	appliances.transformed.connect(_finish_blend)
	ui.cook_requested.connect(_cook)
	ui.blender_requested.connect(_use_blender)
	_title()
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

func _title() -> void:
	ui.show_title(true)
	_set_mode(0)
	_reset()

func _start() -> void:
	ui.show_title(false)
	appliances.show()
	chef.on_title = false
	queue_redraw()

func _set_mode(index: int) -> void:
	mode = index
	grab_mode = false
	_cancel()
	ui.select_mode(index, HELP[index])

func _toggle_sound() -> void:
	sounds.enabled = not sounds.enabled
	if not sounds.enabled:
		sounds.stop()
	ui.update_sound(sounds.enabled)

func _reset() -> void:
	_cancel()
	grab_mode = false
	appliances.reset()
	appliances.visible = not ui.title.visible
	ui.select_mode(mode, HELP[mode])
	hot_dialogue_delay = 0.0
	jordan.reset()
	for projectile in projectiles:
		remove_child(projectile)
		projectile.queue_free()
	projectiles.clear()
	if is_instance_valid(chef):
		remove_child(chef)
		chef.queue_free()
	chef = Chef.new()
	appliances.jeremy = chef
	chef.on_title = ui.title.visible
	shake = 0
	get_viewport().canvas_transform = Transform2D.IDENTITY
	queue_redraw()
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
	_update_appliance_labels()

func _update_counts() -> void:
	ui.hits.text = "%02d" % hits
	ui.eaten.text = "%02d" % chef.eaten

func _cook() -> void:
	if appliances.stored == 0 and appliances.cook_time <= 0 and appliances.volley == 0:
		ui.hint.text = "Drag up to three twizzlers into the microwave."
	appliances.cook()
	_update_appliance_labels()

func _use_blender() -> void:
	if appliances.jar_loaded:
		appliances.blend()
	elif not chef.twizzler_form:
		_cancel()
		grab_mode = not grab_mode
		ui.hint.text = "Drag Jeremy into the blender jar." if grab_mode else HELP[mode]
	_update_appliance_labels()

func _capture_chef() -> void:
	appliances.jar_loaded = true
	chef.hide()
	chef.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	stuck.clear()
	grab_mode = false
	swallow_in = 0
	mouth_ping = 0
	bubble_life = 0
	sounds.play("appliance_button")
	ui.hint.text = "Press BLEND to give Jeremy a spin."
	_update_appliance_labels()

func _finish_blend() -> void:
	chef.become_twizzler()
	chef.process_mode = Node.PROCESS_MODE_INHERIT
	chef.show()
	jordan.snack = true
	sounds.play("twizzler_voice")
	_say(SNACK_QUIPS[0])
	ui.hint.text = HELP[mode]
	_update_appliance_labels()

func _fire_hot(at: Vector2) -> void:
	var target: Vector2 = chef.parts.torso.position
	var velocity := at.direction_to(target) * 1250
	_launch(at, velocity, true)

func _update_appliance_labels() -> void:
	var oven := "COOK  %d/%d" % [appliances.stored, Appliances.CAPACITY]
	if appliances.cook_time > 0:
		oven = "COOKING…"
	elif appliances.volley > 0:
		oven = "LOOK OUT!"
	var blender := "GRAB JEREMY"
	if appliances.blend_time > 0:
		blender = "BLENDING…"
	elif appliances.jar_loaded:
		blender = "BLEND"
	elif chef.twizzler_form:
		blender = "ALL BLENDED"
	elif grab_mode:
		blender = "DRAG TO JAR"
	ui.update_appliances(oven, blender, grab_mode)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		jordan.interact()
	if event is InputEventScreenTouch:
		if ui.handle_touch(event):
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
		ui.cancel_touch()

func _begin(id: int, at: Vector2) -> void:
	if ui.title.visible or pointer != -2 or not COURT.has_point(at) or ui.over_button(at):
		return
	if grab_mode:
		var head: Vector2 = chef.parts.head.position
		var torso: Vector2 = chef.parts.torso.position
		if at.distance_to(head) > 95 and at.distance_to(torso) > 75:
			return
		grabbing = true
		chef.grabbed = true
		grab_offset = torso - at
		chef.grab_target = torso
	pointer = id
	swipe_start = at
	finger = at
	last_sample = at
	gesture_age = 0.0
	gesture_hit = false
	held_food = not grabbing
	swing_angle = 0.0

func _drag(at: Vector2) -> void:
	jordan.interact()
	var bounds := COURT.grow(-2)
	at = at.clamp(bounds.position, bounds.end)
	var motion := at - finger
	if motion.length_squared() < 1.0:
		return
	if grabbing:
		chef.grab_target = at + grab_offset
		finger = at
		return
	if mode == 0 and held_food and chef.visible and not gesture_hit:
		if swing_segments.size() >= 32:
			swing_segments.pop_front()
		swing_segments.append({"from": finger, "to": at, "age": gesture_age})
	elif mode == 2 and held_food and chef.visible:
		var mouth := chef.mouth()
		if Geometry2D.get_closest_point_to_segment(mouth, finger, at).distance_to(mouth) <= 25:
			_feed()
	last_sample = finger
	finger = at
	swing_angle = motion.angle()

func _release(at: Vector2) -> void:
	_drag(at)
	if grabbing:
		if Appliances.JAR.grow(15).has_point(at):
			_capture_chef()
		_cancel()
		return
	if held_food and Appliances.OVEN.has_point(at) and finger.distance_to(swipe_start) >= 16:
		if appliances.load_food():
			_update_appliance_labels()
		_cancel()
		return
	if mode == 1 and finger.distance_to(swipe_start) >= 23.0:
		var swipe := finger - swipe_start
		var speed := clampf(swipe.length() / maxf(gesture_age, 0.065), 240.0, 1550.0)
		var end_direction := finger - last_sample
		var direction := swipe.normalized()
		if end_direction.length() >= 6.0 and end_direction.normalized().dot(direction) > 0.5:
			direction = direction.lerp(end_direction.normalized(), 0.35).normalized()
		_launch(swipe_start + direction * 15, direction * speed)
	released_swing = mode == 0 and not swing_segments.is_empty()
	pointer = -2
	held_food = false

func _cancel() -> void:
	grabbing = false
	if is_instance_valid(chef):
		chef.grabbed = false
	released_swing = false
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
	if released_swing and not gesture_hit:
		jordan.miss()
	released_swing = false
	swing_segments.clear()
	for projectile in projectiles.keys():
		var data: Dictionary = projectiles[projectile]
		data.life -= delta
		if data.life <= 0 or not Rect2(-55, 93, 650, 764).has_point(projectile.position):
			if not data.scored and not data.hot:
				jordan.miss()
			_discard(projectile)
	for index in range(stuck.size() - 1, -1, -1):
		stuck[index].life -= delta
		if stuck[index].life <= 0:
			stuck.remove_at(index)

func _launch(from: Vector2, velocity: Vector2, hot := false) -> void:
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
	projectiles[food] = {"life": 4.4, "scored": false, "launch_speed": velocity.length(), "hot": hot}
	food.body_entered.connect(_contact.bind(food))
	add_child(food)

func _contact(body: Node, projectile: RigidBody2D) -> void:
	_resolve_contact.call_deferred(body, projectile)

func _resolve_contact(body: Node, projectile: RigidBody2D) -> void:
	if not is_instance_valid(projectile) or not projectiles.has(projectile) or not is_instance_valid(body):
		return
	var data: Dictionary = projectiles[projectile]
	if body is RigidBody2D and body.get_parent() == chef and chef.visible and not data.scored:
		data.scored = true
		var direction: Vector2 = (body.position - projectile.position).normalized()
		var strength := clampf(data.launch_speed * 0.22, 80, 310)
		_hit(body, projectile.position, direction * strength, data.hot)
		if data.hot:
			_discard(projectile)
			return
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

func _hit(body: RigidBody2D, at: Vector2, impulse: Vector2, hot := false) -> void:
	hits += 1
	var force := impulse.length() * (1.65 if hot else 1.0)
	var prior_mood := chef.mood
	chef.strike(body, at, impulse * (1.65 if hot else 1.0))
	if hot:
		chef.react_to_heat()
		sounds.play("sizzle")
		if hot_dialogue_delay <= 0:
			_say(HOT_QUIPS.pick_random())
			hot_dialogue_delay = 1.25
	else:
		jordan.hit(force)
	_update_counts()
	sounds.play("heavy_slap" if force >= 270 else "slap")
	if force >= 270:
		shake = clampf(force / 75, 3, 6)
	if chef.mood >= Chef.Mood.CRYING and prior_mood != chef.mood:
		sounds.play("sob")
	if sparks.size() >= 12:
		sparks.pop_front()
	sparks.append({"at": at, "life": 0.33, "impact": true, "hot": hot})
	if not hot and (prior_mood != chef.mood or hits == 1 or (hits % 3 == 0 and bubble_life < 1)):
		if chef.twizzler_form:
			_say(SNACK_QUIPS.pick_random())
			sounds.play("twizzler_voice")
		else:
			_say(UPSET_QUIPS.pick_random() if chef.mood >= Chef.Mood.SAD else QUIPS.pick_random())

func _feed() -> void:
	held_food = false
	chef.feed()
	_update_counts()
	mouth_ping = 0.28
	feed_angle = swing_angle
	swallow_in = 0.65
	sounds.play("chew")
	if chef.eaten == 1 or chef.eaten % 4 == 0:
		_say(SNACK_QUIPS.pick_random() if chef.twizzler_form else FEED_QUIPS.pick_random())

func _say(line: String) -> void:
	bubble = line
	bubble_life = 2.5

func _process(delta: float) -> void:
	if not is_instance_valid(chef):
		return
	if not ui.title.visible:
		if pointer != -2:
			jordan.interact()
		jordan.tick(delta)
		appliances.oven_target = held_food and Appliances.OVEN.has_point(finger)
		appliances.jar_target = grab_mode
		appliances.tick(delta)
		_update_appliance_labels()
	hot_dialogue_delay = maxf(0, hot_dialogue_delay - delta)
	chef.looking_at_jordan = jordan.active()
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
	chef.anticipating = mode == 2 and held_food
	if shake > 0:
		shake = maxf(0, shake - delta * 36)
		var offset := Vector2(sin(shake * 3.2), cos(shake * 4.0)) * shake
		get_viewport().canvas_transform = Transform2D(0, offset)
	overlay.queue_redraw()

func _draw() -> void:
	draw_texture_rect(STUDIO, Rect2(-7, -8, 554, 976), false)
	draw_rect(Rect2(-7, -8, 554, 976), Color(0.10, 0.02, 0.18, 0.26 if ui.title.visible else 0.14))
	var feet := Vector2(270, 766) if ui.title.visible else Vector2(270, 682)
	draw_set_transform(feet, 0, Vector2(1, 0.18))
	for radius in [126, 108, 92, 77]:
		draw_circle(Vector2.ZERO, radius, Color(0.16, 0.03, 0.12, 0.20), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if not ui.title.visible:
		draw_texture_rect(CARTON, Rect2(406, 614, 114, 146), false)

func _draw_overlay() -> void:
	if ui.title.visible:
		var t := chef.clock
		for i in range(10):
			var point := Vector2(80 + i * 43, 263 + fmod(i * 137.0, 380))
			var glint := maxf(0, sin(t * 3 + i * 2.4)) ** 4 * 10
			if glint > 1:
				overlay.draw_line(point - Vector2.UP * glint, point + Vector2.UP * glint, CREAM, 2, true)
				overlay.draw_line(point - Vector2.RIGHT * glint, point + Vector2.RIGHT * glint, CREAM, 2, true)
		FoodArt.draw_food(overlay, Vector2(78, 337 + 10 * sin(t * 2)), t * 0.65, 1.44)
		FoodArt.draw_food(overlay, Vector2(458, 461 + 12 * cos(t * 2)), -t * 0.75, 1.36)
		overlay.draw_texture_rect(CARTON, Rect2(358, 596, 156, 196), false)
		return
	if chef.visible and chef.mood == Chef.Mood.MISERABLE and not chef.twizzler_form:
		for i in range(9):
			var pile := Vector2(130 + i * 35, 735 + sin(i * 7) * 25)
			FoodArt.draw_food(overlay, pile, i * 1.76, 0.62)
	for projectile in projectiles:
		if projectiles[projectile].hot:
			overlay.draw_circle(projectile.position, 23, Color(1, 0.61, 0.15, 0.47), true, -1, true)
			for i in range(3):
				var trail: Vector2 = projectile.position - projectile.linear_velocity.normalized() * (27 + 13 * i)
				trail.y -= i * 6 + sin(chef.clock * 19 + i) * 4
				overlay.draw_circle(trail, 6 + i * 2, Color(1, 0.94, 0.79, 0.36 - i * 0.08), true, -1, true)
		FoodArt.draw_food(overlay, projectile.position, projectile.rotation, 0.83)
	for food in stuck:
		var body: RigidBody2D = food.body
		var sag := 0.12 * sin(food.life * 6)
		FoodArt.draw_food(overlay, body.to_global(food.at), body.rotation + food.angle + sag, 0.65 * minf(food.life * 4, 1))
	for spark in sparks:
		var at: Vector2 = spark.at
		var age: float = (0.33 if spark.impact else 0.6) - spark.life
		if spark.impact:
			if spark.hot:
				for i in range(6):
					var steam := at + Vector2(sin(i * 2.7) * 32, -age * 138 - i * 6)
					overlay.draw_circle(steam, 8 + i, Color(1, 0.95, 0.81, spark.life * 1.8), true, -1, true)
			var size := 110 * sin(PI * pow(maxf(age, 0) / 0.33, 0.65))
			overlay.draw_texture_rect(StudioUI.BURST, Rect2(at - Vector2.ONE * size / 2, Vector2.ONE * size), false)
			for step in range(11):
				var ray := Vector2.from_angle(step * TAU / 11)
				var crumb := at + ray * (16 + age * (180 + step % 3 * 65))
				crumb.y += age * age * 330
				overlay.draw_circle(crumb, spark.life * 16, GOLD if step % 2 else CREAM, true, -1, true)
		else:
			for step in range(4):
				var center := at + Vector2(12 + step * 9, -12 - age * 66 - step * 5)
				overlay.draw_circle(center, 8 + step, Color(1, 0.93, 0.69, spark.life), true, -1, true)
	if held_food:
		if mode == 2 and chef.visible:
			var target := chef.mouth()
			overlay.draw_arc(target, 25, 0, TAU, 36, MINT, 3, true)
		if mode == 0 and finger.distance_to(last_sample) > 8:
			var tip := finger + Vector2.from_angle(swing_angle) * 28
			var tail := finger.lerp(last_sample, 0.7)
			overlay.draw_line(tail, tip, Color(1, 0.88, 0.59, 0.66), 7, true)
		FoodArt.draw_food(overlay, finger, swing_angle, 1.03)
	if mouth_ping > 0:
		var remaining := mouth_ping / 0.28
		FoodArt.draw_food(overlay, chef.mouth(), feed_angle + remaining * 0.7, remaining)
		for step in range(8):
			var ray := Vector2.from_angle(step * TAU / 8)
			overlay.draw_circle(chef.mouth() + ray * (57 - 40 * remaining), remaining * 4, GOLD)
	if bubble_life > 0 and not jordan.active():
		_draw_bubble()

func _draw_bubble() -> void:
	var width := minf(StudioUI.FONT.get_string_size(bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40, 490.0)
	var head: Vector2 = chef.parts.head.position
	var center := Vector2(clampf(head.x, width * 0.5 + 17, 523 - width * 0.5), clampf(head.y - 194, 174, 340))
	var pop := smoothstep(0, 0.14, minf(bubble_life, 2.5 - bubble_life))
	overlay.draw_set_transform(center * (1 - pop), 0, Vector2.ONE * pop)
	var rect := Rect2(center - Vector2(width * 0.5, 23), Vector2(width, 46))
	overlay.draw_style_box(paper, rect)
	var tail_x := clampf(head.x, rect.position.x + 14, rect.end.x - 15)
	var tail := PackedVector2Array([Vector2(tail_x - 9, rect.end.y - 3),
		Vector2(tail_x + 3, rect.end.y + 14), Vector2(tail_x + 12, rect.end.y - 3)])
	overlay.draw_colored_polygon(tail, CREAM)
	overlay.draw_polyline(tail, INK, 3, true)
	overlay.draw_string(StudioUI.FONT, rect.position + Vector2(0, 29), bubble,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 18, INK)
	overlay.draw_set_transform(Vector2.ZERO)
