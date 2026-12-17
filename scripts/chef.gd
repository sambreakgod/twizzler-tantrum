extends Node2D

enum Mood { CHEERFUL, IRRITATED, SAD, CRYING, MISERABLE }

const IRRITATED := preload("res://art/irritated.webp")
const SAD := preload("res://art/sad.webp")
const CRYING := preload("res://art/crying.webp")
const PLEADING := preload("res://art/pleading.webp")
const FOOD := preload("res://art/twizzler.webp")
const SMILE := preload("res://art/smile.webp")
const BLINK := preload("res://art/blink.webp")
const WINCE := preload("res://art/wince.webp")
const GASP := preload("res://art/gasp.webp")
const CHEW := preload("res://art/chew.webp")
const JACKET := preload("res://art/jacket.webp")
const ARM := preload("res://art/arm.webp")
const LEG := preload("res://art/leg.webp")
const INK := Color("#401930")
const SKIN := Color("#ffc496")
const SAUCE := Color("#b52319")
const REST := Vector2(268, 510)

var on_title := true
var anticipating := false
var parts: Dictionary = {}
var pose: Dictionary = {}
var marks: Array[Dictionary] = []
var eaten := 0
var reaction_time := 0.0
var chew_time := 0.0
var burp_time := 0.0
var clock := 0.0
var fullness := 0.0
var grabbed := false
var grab_target := Vector2.ZERO
var twizzler_form := false
var heat := 0.0
var mood := Mood.CHEERFUL
var damage := 0.0
var dizzy := 0.0
var fall_time := 0.0
var fall_side := 1.0
var looking_at_jordan := false

func _ready() -> void:
	var torso := _part("torso", REST, Vector2(123, 135), 4.5)
	var head := _part("head", REST + Vector2(0, -108), Vector2(166, 186), 2.5)
	# Centre the collider on the cheeks and hair above the collar.
	head.get_child(0).position.y = -20
	_pin(torso, head, REST + Vector2(0, -59))
	for side in [-1, 1]:
		var id := "l" if side == -1 else "r"
		var arm := _part(id + "arm", REST + Vector2(54 * side, -3), Vector2(36, 65), 0.8, -side * 0.27)
		var wrist := _part(id + "hand", REST + Vector2(69 * side, 44), Vector2(36, 58), 0.65, -side * 0.2)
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

func _physics_process(delta: float) -> void:
	fall_time = maxf(0, fall_time - delta)
	var fall := smoothstep(0.0, 0.64, fall_time) * (1 - smoothstep(0.90, 1.48, fall_time))
	var tumble := Transform2D(fall_side * fall * 1.48, REST + Vector2(fall_side * 38, 158) * fall)
	# Soft pose recovery keeps the chef within reach while the joints transmit impacts.
	for id in parts:
		var body: RigidBody2D = parts[id]
		var rest: Transform2D = pose[id]
		if mood == Mood.MISERABLE and not twizzler_form:
			rest.origin.y += 104
			if id.ends_with("thigh") or id.ends_with("shin"):
				var side := -1.0 if id.begins_with("l") else 1.0
				var foot: bool = id.ends_with("shin")
				rest.origin += Vector2(side * (59 if foot else 29), -84 if foot else -43)
				rest = Transform2D(-side * (1.03 if foot else 0.94), rest.origin)
		rest = tumble * Transform2D(0, -REST) * rest
		if twizzler_form:
			rest.origin += Vector2(sin(clock * 4 - rest.origin.y * 0.04) * 21,
				48 - absf(sin(clock * 3)) * 18)
		if heat > 0:
			rest.origin.y -= absf(sin(clock * 18)) * 28
		if grabbed:
			rest.origin = pose[id].origin + grab_target - REST
		var spring := 16.0 if id == "torso" else 8.0
		var force := (rest.origin - body.position) * (44.0 if grabbed else spring) - body.linear_velocity * 2.2
		body.apply_central_force(force.limit_length(4500.0) * body.mass)
		var angle := angle_difference(body.rotation, rest.get_rotation())
		body.apply_torque(clampf(angle * 19000.0, -44000.0, 44000.0))

func _process(delta: float) -> void:
	clock += delta
	heat = maxf(0, heat - delta)
	dizzy = maxf(0, dizzy - delta)
	reaction_time = maxf(reaction_time - delta, 0.0)
	chew_time = maxf(chew_time - delta, 0.0)
	burp_time = maxf(burp_time - delta, 0.0)
	fullness = move_toward(fullness, minf(eaten / 16.0, 1.0), delta * 0.85)
	queue_redraw()

func mouth() -> Vector2:
	return _head_pose() * (Vector2(3, 16) if twizzler_form else Vector2(5, 25))

func strike(body: RigidBody2D, contact: Vector2, impulse: Vector2) -> void:
	var power := impulse.length()
	body.apply_impulse(impulse * 3.0, (contact - body.position).limit_length(32))
	damage = minf(24, damage + lerpf(0.7, 2.0, power / 430.0))
	mood = Mood.IRRITATED
	if damage >= 17:
		mood = Mood.MISERABLE
	elif damage >= 10:
		mood = Mood.CRYING
	elif damage >= 5:
		mood = Mood.SAD
	reaction_time = 0.72 if power >= 270 else 0.59
	if power >= 270:
		dizzy = 1.7
	if power >= 300 and mood != Mood.MISERABLE and fall_time < 0.25:
		fall_side = -1.0 if impulse.x < 0 else 1.0
		fall_time = 1.48
	if marks.size() >= 22:
		marks.pop_front()
	var local_contact := body.to_local(contact)
	local_contact = local_contact.limit_length(43.0 if body == parts.head or body == parts.torso else 19.0)
	if body == parts.head:
		local_contact = Vector2(-68 if local_contact.x < 0 else 63, clampf(local_contact.y, -8, 32))
	elif body == parts.torso:
		local_contact.x /= 1.0 + fullness * 0.45
	marks.append({"body": body, "at": local_contact, "seed": randf()})

func feed() -> void:
	eaten += 1
	chew_time = 0.92
	parts.head.apply_central_impulse(Vector2(0, -22))

func react_to_heat() -> void:
	heat = 1.6
	parts.torso.apply_central_impulse(Vector2(0, -235))

func become_twizzler() -> void:
	twizzler_form = true
	damage = maxf(damage, 5)
	mood = Mood.SAD
	var head: RigidBody2D = parts.head
	var head_shape := head.get_child(0) as CollisionShape2D
	head_shape.shape = CapsuleShape2D.new()
	head_shape.shape.radius = 39
	head_shape.shape.height = 117
	head_shape.position.y = -14
	for id in parts:
		if id != "head" and id != "torso":
			parts[id].collision_layer = 0

func _head_pose() -> Transform2D:
	var head: RigidBody2D = parts.head
	var breath := sin(clock * 2.6)
	var nod := sin(clock * 1.7) * 0.036
	if looking_at_jordan:
		nod += 0.12
	elif mood >= Mood.SAD:
		nod += sin(clock * 21) * 0.023
	if dizzy > 0:
		nod += sin(clock * 14) * minf(dizzy, 1) * 0.11
	var bounce := sin(reaction_time * 25) * reaction_time * 0.28
	var munch := absf(sin(chew_time * 14)) * minf(chew_time * 5, 1)
	var stretch := bounce - munch * 0.075 + sin(burp_time * 6.54) * 0.13
	var sob := maxf(0, sin(clock * 9)) * 4 if mood >= Mood.CRYING else 0.0
	var origin := head.position + Vector2(0, breath * 3 + munch * 4 + sob)
	return Transform2D(head.rotation + nod, Vector2(1 - stretch, 1 + stretch), 0, origin)

func _expression() -> Texture2D:
	if heat > 0:
		return GASP if sin(clock * 19) > -0.45 else CRYING
	if reaction_time > 0.31:
		return WINCE
	if reaction_time > 0.06 or burp_time > 0 or anticipating or chew_time > 0.78:
		return GASP
	if chew_time > 0.23:
		return CHEW
	if looking_at_jordan or (twizzler_form and sin(clock * 3) > 0.4):
		return PLEADING
	match mood:
		Mood.MISERABLE:
			return PLEADING if sin(clock * 3) > 0.15 else CRYING
		Mood.CRYING:
			return CRYING if sin(clock * 5) > -0.4 else SAD
		Mood.SAD:
			return SAD
		Mood.IRRITATED:
			return IRRITATED
	if chew_time > 0 or fmod(clock, 3.81) > 3.66:
		return BLINK
	return SMILE

func _draw() -> void:
	if twizzler_form:
		_draw_twizzler()
		return
	var stage := Transform2D.IDENTITY
	if on_title:
		stage = Transform2D(0, Vector2.ONE * 1.33, 0, Vector2(270, 539) - REST * 1.33)
	var breath := sin(clock * 2.6)
	for side in [-1, 1]:
		var prefix := "l" if side < 0 else "r"
		var thigh: RigidBody2D = parts[prefix + "thigh"]
		var shin: RigidBody2D = parts[prefix + "shin"]
		var arm: RigidBody2D = parts[prefix + "arm"]
		var hand: RigidBody2D = parts[prefix + "hand"]
		var hip: Vector2 = parts.torso.transform * Vector2(27 * side, 40)
		var knee := shin.transform * Vector2(5 * side, -27)
		var foot := shin.transform * Vector2(5 * side, 45)
		_limb(stage, LEG, hip, knee, foot, 79, 0.46, side)
		var slump := 13 + sin(clock * 9) * 4 if mood >= Mood.CRYING else 0.0
		var shoulder: Vector2 = parts.torso.transform * Vector2(side * (51 + fullness * 21), -39 + breath * 2 + slump)
		var elbow := arm.transform * Vector2(side * (14 + fullness * 17), 21)
		var fist := hand.transform * Vector2(side * (14 + fullness * 17 + breath * 3), 40)
		_limb(stage, ARM, shoulder, elbow, fist, 58, 0.51, side)
		for part in [thigh, shin, arm, hand]:
			draw_set_transform_matrix(stage * part.transform)
			_marks(part)
	var gulp := sin(clampf((0.32 - chew_time) / 0.32, 0, 1) * PI) * 0.07
	var jacket_scale := Vector2(1 + fullness * 0.45 + gulp - breath * 0.012, 1 - breath * 0.018)
	draw_set_transform_matrix(stage * parts.torso.transform.scaled_local(jacket_scale))
	draw_texture_rect(JACKET, Rect2(-73, -57, 146, 143), false)
	_marks(parts.torso)
	# Transfer crumbs to the jacket even when most hits land on the face.
	for i in range(mini(8, int(damage / 2.5))):
		var stain := Vector2(sin(i * 4.3) * 48, 3 + fmod(i * 31.0, 68))
		_draw_mark(stain, fmod(0.37 * i, 0.65), false)
	draw_set_transform_matrix(stage * _head_pose())
	draw_portrait(self)
	_marks(parts.head)
	draw_set_transform(Vector2.ZERO)
	if heat > 0:
		_draw_tears(mouth())
	if dizzy > 0:
		_draw_stars(parts.head.position + Vector2(0, -132))

func _draw_twizzler() -> void:
	var head := _head_pose()
	var torso: RigidBody2D = parts.torso
	var top := head.origin + Vector2(0, -18).rotated(head.get_rotation())
	var bottom := torso.transform * Vector2(0, 65)
	var axis := bottom - top
	draw_set_transform(top, Vector2.DOWN.angle_to(axis))
	draw_texture_rect(FOOD, Rect2(-53 - fullness * 12, 0, 106 + fullness * 24, axis.length()), false)
	draw_set_transform(Vector2.ZERO)
	for side in [-1, 1]:
		var arm := top.lerp(bottom, 0.63) + Vector2(25 * side, 0)
		var flail := sin(clock * (16 if reaction_time > 0 else 6) + side)
		var fist := arm + Vector2(31 * side, 11 + flail * 14)
		_draw_stub(arm, fist, 10)
		var ankle := bottom + Vector2(16 * side, -20)
		var boot := ankle + Vector2(12 * side, 31 + absf(flail) * 6)
		_draw_stub(ankle, boot, 11)
		draw_arc(boot - Vector2(0, 2), 6, PI, TAU, 9, Color("#ffe39a"), 2, true)
	draw_set_transform_matrix(head)
	# A crooked scrap of the shirt collar survives the blender.
	var collar := PackedVector2Array([Vector2(-24, 37), Vector2(-7, 42), Vector2(4, 49),
		Vector2(23, 40), Vector2(21, 58), Vector2(3, 61), Vector2(-19, 55)])
	draw_colored_polygon(collar, Color("#33456b"))
	var collar_outline := collar.duplicate()
	collar_outline.append(collar[0])
	draw_polyline(collar_outline, INK, 3, true)
	draw_line(Vector2(-18, 46), Vector2(3, 55), Color("#8092b1"), 2, true)
	draw_portrait(self, 0.64)
	draw_set_transform(Vector2.ZERO)
	_draw_tears(head.origin)
	if dizzy > 0:
		_draw_stars(head.origin + Vector2(0, -74))

func _draw_stub(base: Vector2, tip: Vector2, radius: float) -> void:
	draw_line(base, tip, INK, radius * 1.7, true)
	draw_line(base, tip, Color("#d77927"), radius * 1.15, true)
	draw_circle(tip, radius, INK, true, -1, true)
	draw_circle(tip, radius - 3, Color("#ffc14e"), true, -1, true)

func _draw_tears(origin: Vector2) -> void:
	for i in range(6):
		var phase := fmod(clock * 2.2 + i * 0.27, 1)
		var side := 1 if i % 2 == 0 else -1
		var drop := origin + Vector2(side * (33 + phase * 30), 9 + phase * phase * 39)
		draw_circle(drop, 6 * (1 - phase * 0.6), Color("#5cc8f6"), true, -1, true)
		draw_circle(drop - Vector2(1, 1), 2, Color("#dbfaff"), true, -1, true)

# The studio, blender and snack all share the same expression and damage progression.
func draw_portrait(canvas: CanvasItem, size := 1.0) -> void:
	var distress := clampf(damage / 17.0, 0, 1)
	var puff := 0.10 * fullness + 0.09 * distress
	var width := 197 * size * (1 + puff)
	var height := 196 * size * (1 + puff * 0.26)
	var rect := Rect2(-width / 2, -height * 0.607, width, height)
	var flush := Color(1, 1 - 0.19 * distress, 1 - 0.15 * distress)
	# Flyaways grow from behind the crown so they never obscure the eyes.
	for i in range(mini(8, int(damage / 2))):
		var side := -1.0 if i % 2 else 1.0
		var root := Vector2(side * width * (0.20 + i * 0.027), -height * (0.42 - i * 0.024))
		var curl := sin(clock * 4 + i) * 4
		var tip := root + Vector2(side * (31 + i * 1.8), -28 + curl) * size
		var peak := root + Vector2(side * 14, -51 - i) * size
		var base := root + Vector2(side * 15, 10) * size
		var lock := PackedVector2Array()
		for step in range(11):
			var t := step / 10.0
			lock.append(root.bezier_interpolate(peak, tip - Vector2(side * 9, 14) * size, tip, t))
		for step in range(1, 11):
			var t := step / 10.0
			lock.append(tip.bezier_interpolate(tip - Vector2(side * 22, 16) * size, base, base, t))
		canvas.draw_colored_polygon(lock, Color("#682e1c"))
		canvas.draw_polyline(lock, Color("#371319"), 1.8 * size, true)
	canvas.draw_texture_rect(_expression(), rect, false, flush)

func _draw_stars(center: Vector2) -> void:
	for i in range(4):
		var phase := clock * 7 + i * TAU / 4
		var at := center + Vector2(cos(phase) * 92, sin(phase) * 13)
		var shape := PackedVector2Array()
		for p in range(10):
			var radius := 11.0 if p % 2 == 0 else 4.6
			shape.append(at + Vector2.from_angle(p * TAU / 10 + phase) * radius)
		draw_colored_polygon(shape, Color("#ffe06a"))
		shape.append(shape[0])
		draw_polyline(shape, INK, 1.8, true)

# Split the continuous costume at the elbow or knee, overlapping at the seam.
func _limb(stage: Transform2D, art: Texture2D, start: Vector2, joint: Vector2,
		end: Vector2, width: float, split: float, side: int) -> void:
	var size := art.get_size()
	var mirror := Vector2(-side, 1)
	var pivot := 0.67 if art == LEG else 0.50
	var top := joint - start
	var base := end - joint
	draw_set_transform_matrix(stage * Transform2D(Vector2.DOWN.angle_to(base), mirror, 0, joint))
	draw_texture_rect_region(art, Rect2(-pivot * width, -7, width, base.length() + 7),
		Rect2(0, size.y * (split - 0.05), size.x, size.y * (1.05 - split)))
	draw_set_transform_matrix(stage * Transform2D(Vector2.DOWN.angle_to(top), mirror, 0, start))
	draw_texture_rect_region(art, Rect2(-pivot * width, 0, width, top.length() + 5),
		Rect2(0, 0, size.x, size.y * (split + 0.04)))

func _marks(body: RigidBody2D) -> void:
	for mark in marks:
		if mark.body == body:
			_draw_mark(mark.at, mark.seed, body == parts.head)

func _draw_mark(at: Vector2, seed: float, bump: bool) -> void:
	if bump:
		draw_circle(at, 8 + seed * 4, INK)
		draw_circle(at, 6 + seed * 4, Color("#c271a0") if damage >= 5 else Color("#ed937b"))
		draw_circle(at + Vector2(-2, -1), 3 + seed * 3, Color("#eda2ae"))
		draw_arc(at, 4, 3.4, 5.1, 7, SKIN, 2, true)
	else:
		var radius := 5.0 + seed * 7.0
		for drop in range(6):
			var direction := Vector2.from_angle(drop * TAU / 6 + seed)
			draw_circle(at + direction * radius, 2 + seed * (drop % 3), SAUCE)
		draw_circle(at, radius, SAUCE)
		draw_circle(at + Vector2(9, -4), radius * 0.54, Color("#e68a4e"))
		draw_circle(at + Vector2(-3, 11), radius * 0.29, SAUCE)
