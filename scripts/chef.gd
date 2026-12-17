extends Node2D

const HEAD = preload("res://art/head.svg")
const JACKET = preload("res://art/jacket.svg")
const INK := Color("#382d33")
const SKIN := Color("#ffc496")
const SHIRT := Color("#fff8e6")
const DENIM := Color("#537da0")
const SAUCE := Color("#b95335")
const REST := Vector2(268, 510)

var parts: Dictionary = {}
var pose: Dictionary = {}
var marks: Array[Dictionary] = []
var eaten := 0
var reaction_time := 0.0
var chew_time := 0.0
var burp_time := 0.0
var clock := 0.0
var fullness := 0.0

func _ready() -> void:
	var torso := _part("torso", REST, Vector2(86, 108), 4.5)
	var head := _part("head", REST + Vector2(0, -108), Vector2(100, 102), 2.5)
	_pin(torso, head, REST + Vector2(0, -59))
	for side in [-1, 1]:
		var id := "l" if side == -1 else "r"
		var arm := _part(id + "arm", REST + Vector2(54 * side, -3), Vector2(25, 65), 0.8, -side * 0.27)
		var wrist := _part(id + "hand", REST + Vector2(69 * side, 44), Vector2(27, 45), 0.65, -side * 0.2)
		var thigh := _part(id + "thigh", REST + Vector2(22 * side, 77), Vector2(32, 65), 1.4, -side * 0.07)
		var shin := _part(id + "shin", REST + Vector2(25 * side, 131), Vector2(31, 62), 1.1, -side * 0.05)
		_pin(torso, arm, REST + Vector2(47 * side, -29))
		_pin(arm, wrist, REST + Vector2(63 * side, 23))
		_pin(torso, thigh, REST + Vector2(20 * side, 49))
		_pin(thigh, shin, REST + Vector2(24 * side, 104))

func _part(id: String, center: Vector2, size: Vector2, weight: float, angle := 0.0) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = center
	body.rotation = angle
	body.mass = weight
	body.collision_layer = 2
	body.collision_mask = 1
	body.gravity_scale = 0.0
	body.linear_damp = 1.8
	body.angular_damp = 5.0
	body.can_sleep = false
	var collider := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = size.x * 0.5
	shape.height = size.y
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	parts[id] = body
	pose[id] = Transform2D(angle, center)
	return body

func _pin(a: RigidBody2D, b: RigidBody2D, anchor: Vector2) -> void:
	var joint := PinJoint2D.new()
	joint.position = anchor
	joint.softness = 0.15
	add_child(joint)
	joint.node_a = joint.get_path_to(a)
	joint.node_b = joint.get_path_to(b)

func _physics_process(_delta: float) -> void:
	# Soft pose recovery keeps the chef within reach while the joints transmit impacts.
	for id in parts:
		var body: RigidBody2D = parts[id]
		var rest: Transform2D = pose[id]
		var spring := 16.0 if id == "torso" else 8.0
		var force := (rest.origin - body.position) * spring - body.linear_velocity * 2.2
		body.apply_central_force(force.limit_length(4500.0) * body.mass)
		var angle := angle_difference(body.rotation, rest.get_rotation())
		body.apply_torque(clampf(angle * 19000.0, -44000.0, 44000.0))

func _process(delta: float) -> void:
	clock += delta
	reaction_time = maxf(reaction_time - delta, 0.0)
	chew_time = maxf(chew_time - delta, 0.0)
	burp_time = maxf(burp_time - delta, 0.0)
	fullness = move_toward(fullness, minf(eaten / 16.0, 1.0), delta * 0.85)
	queue_redraw()

func mouth() -> Vector2:
	return parts.head.transform * Vector2(1, 40)

func strike(body: RigidBody2D, contact: Vector2, impulse: Vector2) -> void:
	body.apply_impulse(impulse, (contact - body.position).limit_length(32))
	reaction_time = 0.59
	if marks.size() >= 16:
		marks.pop_front()
	var local_contact := body.to_local(contact)
	local_contact = local_contact.limit_length(43.0 if body == parts.head or body == parts.torso else 19.0)
	if body == parts.head:
		local_contact = Vector2(-54 if local_contact.x < 0 else 54, clampf(local_contact.y, -8, 32))
	elif body == parts.torso:
		local_contact.x /= 1.0 + fullness * 0.45
	marks.append({"body": body, "at": local_contact, "seed": randf()})

func feed() -> void:
	eaten += 1
	chew_time = 0.92
	parts.head.apply_central_impulse(Vector2(0, -22))

func _draw() -> void:
	if parts.is_empty():
		return
	for id in ["lthigh", "rthigh", "lshin", "rshin", "larm", "rarm", "lhand", "rhand", "torso", "head"]:
		var body: RigidBody2D = parts[id]
		var scale_x := 1.0 + fullness * 0.45 if id == "torso" else 1.0
		draw_set_transform(body.position, body.rotation, Vector2(scale_x, 1))
		match id:
			"head":
				draw_texture(HEAD, Vector2(-77, -77))
				_draw_face()
			"torso":
				draw_texture(JACKET, Vector2(-53, -62))
			"lthigh", "rthigh":
				_sleeve(Vector2(0, -22), Vector2(0, 25), 33, DENIM)
				draw_line(Vector2(-9, -17), Vector2(-9, 24), Color("#83aac0"), 2, true)
			"lshin", "rshin":
				_sleeve(Vector2(0, -22), Vector2(0, 22), 30, DENIM)
				draw_line(Vector2(-8, -15), Vector2(-8, 19), Color("#83aac0"), 2, true)
				var toe := -15.0 if id == "lshin" else 15.0
				_sleeve(Vector2(0, 26), Vector2(toe, 28), 23, Color("#573f43"))
				draw_line(Vector2(-13, 34), Vector2(13, 34), Color("#ddc6a1"), 3, true)
			"larm", "rarm":
				_sleeve(Vector2(0, -19), Vector2(0, 18), 27, SHIRT)
			"lhand", "rhand":
				_sleeve(Vector2(0, -14), Vector2(0, 9), 24, SHIRT)
				_sleeve(Vector2(0, 13), Vector2(0, 20), 20, SKIN)
				draw_line(Vector2(3, 15), Vector2(5, 22), Color("#d78c70"), 2, true)
		for mark in marks:
			if mark.body == body:
				_draw_mark(mark.at, mark.seed, id == "head")
	draw_set_transform(Vector2.ZERO)

func _sleeve(a: Vector2, b: Vector2, width: float, colour: Color) -> void:
	draw_line(a, b, INK, width + 7, true)
	draw_circle(a, (width + 7) * 0.5, INK, true, -1, true)
	draw_circle(b, (width + 7) * 0.5, INK, true, -1, true)
	draw_line(a, b, colour, width, true)
	draw_circle(a, width * 0.5, colour, true, -1, true)
	draw_circle(b, width * 0.5, colour, true, -1, true)

func _draw_mark(at: Vector2, seed: float, bump: bool) -> void:
	if bump:
		draw_circle(at, 8 + seed * 4, INK)
		draw_circle(at, 6 + seed * 4, Color("#ed937b"))
		draw_arc(at, 4, 3.4, 5.1, 7, SKIN, 2, true)
	else:
		var radius := 5.0 + seed * 7.0
		draw_circle(at, radius, SAUCE)
		draw_circle(at + Vector2(9, -4), radius * 0.54, Color("#e68a4e"))
		draw_circle(at + Vector2(-3, 11), radius * 0.29, SAUCE)

func _draw_face() -> void:
	var blinking := fmod(clock, 4.1) > 3.93
	var wincing := reaction_time > 0.13
	for x in [-23, 22]:
		var brow_y := -6.0 if wincing else -3.0
		var tilt := 6.0 if x < 0 else -6.0
		draw_line(Vector2(x - 9, brow_y), Vector2(x + 9, brow_y + tilt), INK, 4, true)
		if blinking or wincing:
			draw_polyline(PackedVector2Array([Vector2(x - 8, 14), Vector2(x, 10), Vector2(x + 8, 15)]), INK, 3, true)
		else:
			draw_circle(Vector2(x, 13), 10, Color("#ffeed8"), true, -1, true)
			draw_circle(Vector2(x + 1, 14), 5, INK, true, -1, true)
			draw_circle(Vector2(x + 2, 12), 1.7, Color.WHITE)
	if chew_time > 0 or burp_time > 0 or wincing:
		var aperture := 12.0 if wincing or burp_time > 0 else 5.0 + absf(sin(chew_time * 24.0)) * 8.0
		draw_set_transform(parts.head.position, parts.head.rotation, Vector2.ONE)
		var mouth_shape := PackedVector2Array()
		for point in range(24):
			var angle := TAU * point / 24.0
			mouth_shape.append(Vector2(cos(angle) * 15, 40 + sin(angle) * aperture))
		draw_colored_polygon(mouth_shape, INK)
		draw_line(Vector2(-7, 43), Vector2(7, 43), Color("#e98779"), 4, true)
	else:
		draw_polyline(PackedVector2Array([Vector2(-13, 37), Vector2(-6, 42), Vector2(5, 43), Vector2(12, 39)]), INK, 3, true)
