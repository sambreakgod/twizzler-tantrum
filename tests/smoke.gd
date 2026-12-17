extends SceneTree

const Chef := preload("res://scripts/chef.gd")
const MAIN := preload("res://main.tscn")
var game: Node2D
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = MAIN.instantiate()
	root.add_child(game)
	await _ticks(5)
	_check(game.chef.parts.size() == 10, "ten jointed ragdoll parts")

	_check(game.ui.title.visible, "title shown on launch")
	_touch(Vector2(270, 834), true)
	_touch(Vector2(270, 834), false)
	_check(game.ui.hud.visible and not game.chef.on_title, "play enters the studio")

	_mouse_button(Vector2(75, 330), true)
	_mouse_drag(Vector2(89, 391))
	_mouse_drag(Vector2(323, 405))
	_mouse_button(Vector2(340, 406), false)
	await _ticks(5)
	_check(game.hits == 1 and game.chef.marks.size() == 1, "mouse whip scores once and marks the chef")
	_check(game.chef.parts.head.position.distance_to(Vector2(268, 402)) > 1, "ragdoll moves on impact")

	_touch(Vector2(270, 900), true)
	_touch(Vector2(270, 900), false)
	_check(game.mode == 1, "touch selects Throw")
	for shot in range(3):
		var target: Vector2 = game.chef.parts.torso.position
		var count: int = game.hits
		_touch(Vector2(65, target.y), true)
		_touch_drag(Vector2(100, target.y))
		await _ticks(2)
		_touch(Vector2(220, target.y), false)
		for frame in range(80):
			if game.hits > count:
				break
			await _ticks(1)
		_check(game.hits == count + 1, "flick hits once")
		if shot == 0:
			_check(game.stuck.size() == 1, "second impact sticks to clothing")
		await _ticks(115)

	_touch(Vector2(463, 31), true)
	_touch(Vector2(463, 31), false)
	_touch(Vector2(455, 900), true)
	_touch(Vector2(455, 900), false)
	_check(game.mode == 2, "touch selects Feed")
	for meal in range(20):
		var mouth: Vector2 = game.chef.mouth()
		_touch(mouth + Vector2(-130, 0), true)
		_touch_drag(mouth)
		_touch_drag(mouth + Vector2(12, 0))
		_touch(mouth, false)
		await _ticks(1)
	_check(game.chef.eaten == 20, "one twizzler consumed per drag")
	await create_timer(1.4).timeout
	_check(is_equal_approx(game.chef.fullness, 1.0), "belly expansion is capped")
	_check(game.ui.eaten.text.ends_with("20"), "eaten counter reflects feeding")
	_check(game.bubble == "Pardon my lunch.", "fifth-meal burp dialogue")

	for shot in range(30):
		game._launch(Vector2(35, 300), Vector2(800, 0))
	_check(game.projectiles.size() == 10, "projectile cap")
	await _ticks(4)
	Input.warp_mouse(Vector2(450, 109))
	_touch(Vector2(450, 109), true)
	_touch(Vector2(450, 109), false)
	_check(not game.sounds.enabled, "sound toggle works with touch")
	for attempt in range(6):
		_touch(Vector2(463, 31), true)
		_touch(Vector2(463, 31), false)
		await _ticks(3)
		_check(game.hits == 0 and game.chef.eaten == 0 and game.chef.fullness == 0,
			"reset clears counters and restores original size")
		_check(game.projectiles.is_empty() and game.stuck.is_empty() and game.chef.marks.is_empty()
			and game.sparks.is_empty(), "reset clears all transient objects")
		_check(game.chef.parts.torso.position.distance_to(Vector2(268, 510)) < 2, "reset restores original pose")

	game._launch(Vector2(45, 680), Vector2(-450, 0))
	await _ticks(15)
	var bouncing_food: RigidBody2D = game.projectiles.keys()[0]
	_check(bouncing_food.linear_velocity.x > 0.0, "projectile bounces off a wall")
	await create_timer(4.6).timeout
	_check(game.projectiles.is_empty(), "uncollected projectiles expire")
	await _test_reactions()
	await _test_appliances()
	_touch(Vector2(50, 171), true)
	_touch(Vector2(50, 171), false)
	_check(game.ui.title.visible and not game.ui.hud.visible, "menu returns to title")
	print("Twizzler Tantrum smoke test finished with %d failures." % failures)
	quit(1 if failures else 0)

func _test_reactions() -> void:
	game._reset()
	var probe := RigidBody2D.new()
	probe.gravity_scale = 0
	probe.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	probe.collision_layer = 0
	probe.collision_mask = 0
	game.add_child(probe)
	game.chef.strike(probe, probe.position, Vector2(100, 0))
	await _ticks(3)
	_check(is_equal_approx(probe.linear_velocity.x, 300), "impact applies triple impulse")
	probe.queue_free()
	game._reset()
	var torso: RigidBody2D = game.chef.parts.torso
	game._hit(torso, torso.position, Vector2(300, 0))
	_check(game.chef.dizzy > 0 and game.chef.fall_time > 0 and game.shake > 0, "powerful hit starts dizzy knockdown")
	var tilt := 0.0
	for i in range(50):
		await _ticks(1)
		tilt = maxf(tilt, absf(torso.rotation))
	_check(tilt > 0.45, "knockdown tips Jeremy off his feet (%.2f radians)" % tilt)
	await _ticks(115)
	_check(absf(torso.rotation) < 0.3 and torso.position.y < 551, "Jeremy recovers to standing")
	for i in range(4):
		game._hit(torso, torso.position, Vector2(90, 0))
	_check(not game.jordan.active(), "four weak hits do not trigger Jordan")
	game._hit(torso, torso.position, Vector2(90, 0))
	_check(game.jordan.active() and not game.jordan.approval, "five weak hits bring Jordan in")
	_check(game.chef.mood == Chef.Mood.SAD, "damage progresses to sad")
	await _ticks(2)
	_check(game.chef.looking_at_jordan, "Jeremy looks at Jordan")
	for i in range(4):
		game._hit(torso, torso.position, Vector2(300, 0))
	_check(game.chef.mood == Chef.Mood.CRYING, "heavy damage makes Jeremy cry")
	for i in range(6):
		game._hit(torso, torso.position, Vector2(300, 0))
	await _ticks(150)
	_check(game.chef.mood == Chef.Mood.MISERABLE and torso.position.y >= 590, "extreme damage seats Jeremy")
	var cooldown: float = game.jordan.cooldown
	game.jordan.tick(4.9)
	game.jordan.tick(15)
	_check(cooldown >= 18 and cooldown <= 32 and not game.jordan.active(), "Jordan leaves and observes a randomized cooldown")

	game._reset()
	_check(game.chef.mood == Chef.Mood.CHEERFUL and game.chef.damage == 0 and not game.jordan.active()
		and game.jordan.cooldown == 0, "reset clears emotions, appearance and visit state")
	game.jordan.tick(14.9)
	_check(not game.jordan.active(), "idle visit waits fifteen seconds")
	game.jordan.tick(0.2)
	_check(game.jordan.active(), "idle triggers Jordan")
	game._reset()
	game._set_mode(0)
	for i in range(3):
		_mouse_button(Vector2(40, 235), true)
		_mouse_drag(Vector2(100, 240))
		_mouse_button(Vector2(120, 245), false)
		await _ticks(2)
	_check(game.jordan.active() and game.hits == 0, "three missed swipes trigger Jordan")
	game._reset()
	for i in range(40):
		game.jordan.hit(300)
	_check(game.jordan.active() and game.jordan.approval, "strong streak can earn Jordan's approval")

func _test_appliances() -> void:
	game._reset()
	game._set_mode(1)
	for i in range(4):
		_touch(Vector2(30, 717), true)
		_touch_drag(Vector2(85, 576))
		_touch(Vector2(85, 576), false)
	_check(game.appliances.stored == 3 and game.projectiles.is_empty(), "microwave caps loading at three and consumes the drag")
	_touch(Vector2(90, 654), true)
	_touch(Vector2(90, 654), false)
	_check(game.appliances.cook_time > 0, "Cook starts the microwave")
	await _ticks(155)
	_check(game.hits > 0 and game.chef.heat > 0, "hot volley strikes Jeremy and makes him hop")
	_check(game.chef.damage > game.hits, "hot volley adds extra damage")
	game._reset()
	_touch(Vector2(466, 579), true)
	_touch(Vector2(466, 579), false)
	_touch(game.chef.parts.torso.position, true)
	_touch_drag(Vector2(450, 439))
	_touch(Vector2(450, 439), false)
	await _ticks(2)
	_check(game.appliances.jar_loaded and not game.chef.visible, "Grab places Jeremy inside the jar")
	_touch(Vector2(466, 579), true)
	_touch(Vector2(466, 579), false)
	_check(game.appliances.blend_time > 0, "Blend starts the cartoon spin")
	await _ticks(130)
	_check(game.chef.twizzler_form and game.chef.visible and game.jordan.snack, "Blend releases living twizzler Jeremy")
	game._set_mode(2)
	var mouth: Vector2 = game.chef.mouth()
	_touch(mouth - Vector2(110, 0), true)
	_touch_drag(mouth)
	_touch(mouth, false)
	_check(game.chef.eaten == 1, "living twizzler Jeremy can be fed")
	game._set_mode(0)
	var head: Vector2 = game.chef.parts.head.position
	_mouse_button(head - Vector2(104, 0), true)
	_mouse_drag(head + Vector2(25, 0))
	_mouse_button(head + Vector2(30, 0), false)
	await _ticks(5)
	_check(game.hits == 1, "living twizzler Jeremy can be whipped")
	await _ticks(110)
	game._set_mode(1)
	var target: Vector2 = game.chef.parts.torso.position
	_touch(Vector2(85, target.y), true)
	_touch_drag(Vector2(133, target.y))
	_touch(Vector2(232, target.y), false)
	for frame in range(70):
		if game.hits > 1:
			break
		await _ticks(1)
	_check(game.hits == 2, "living twizzler Jeremy can be hit by a throw")
	game.jordan.tick(16.0)
	_check(game.jordan.active() and game.jordan.line in game.jordan.SNACK, "Jordan uses twizzler-form dialogue")
	game._reset()
	_check(not game.chef.twizzler_form and not game.jordan.snack and game.chef.heat == 0, "reset restores the original chef")
	game.appliances.load_food()
	game.appliances.cook()
	game.appliances.jar_loaded = true
	game.appliances.blend()
	game._reset()
	await _ticks(135)
	_check(game.appliances.stored == 0 and game.appliances.cook_time == 0 and game.appliances.blend_time == 0
		and not game.appliances.jar_loaded and game.projectiles.is_empty() and not game.chef.twizzler_form,
		"reset cancels both timers and clears temporary effects")

func _ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS  " + message)
	else:
		failures += 1
		push_error("FAIL  " + message)

func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	game._input(event)

func _mouse_drag(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	game._input(event)

func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	game._input(event)

func _touch_drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	game._input(event)
