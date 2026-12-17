extends SceneTree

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
		await _ticks(30)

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
	_touch(Vector2(50, 171), true)
	_touch(Vector2(50, 171), false)
	_check(game.ui.title.visible and not game.ui.hud.visible, "menu returns to title")
	print("Twizzler Tantrum smoke test finished with %d failures." % failures)
	quit(1 if failures else 0)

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
