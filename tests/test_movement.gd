extends SceneTree

const Sandbox = preload("res://archive/single_2d/movement_sandbox.gd")
var sandbox: Sandbox
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1


func right_click(point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = sandbox.get_canvas_transform() * point
	root.push_input(click, true)


func run() -> void:
	sandbox = load("res://archive/single_2d/movement_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	var ship := sandbox.ship
	# physics_frame 在节点物理回调前发出，先同步到一步的起点。
	await physics_frame
	var start := ship.global_position
	var step := ship.speed / Engine.physics_ticks_per_second
	right_click(start + Vector2(60, 80))
	for i in range(1, 4):
		await physics_frame
		check(ship.global_position.is_equal_approx(start + Vector2(0.6, 0.8) * step * i)
			and ship.velocity.is_equal_approx(Vector2(0.6, 0.8) * ship.speed)
			and Vector2.RIGHT.rotated(ship.global_rotation).is_equal_approx(Vector2(0.6, 0.8)),
			"diagonal speed and heading %d" % i)

	var turn := ship.global_position
	var goal := turn + Vector2.LEFT * step * 1.25
	right_click(goal)
	await physics_frame
	check(ship.global_position.is_equal_approx(turn + Vector2.LEFT * step)
		and ship.velocity.x < 0, "retarget")
	await physics_frame
	check(ship.global_position == goal and not ship.is_moving and ship.velocity == Vector2.ZERO, "arrival")
	for i in range(5):
		await physics_frame
	check(ship.global_position == goal, "no oscillation")

	right_click(goal + Vector2.DOWN * 100)
	await physics_frame
	var here := ship.global_position
	right_click(here)
	await physics_frame
	check(here != goal and ship.global_position == here and not ship.is_moving
		and ship.velocity == Vector2.ZERO, "click current position")

	ship.speed = 120.0
	right_click(here + Vector2.RIGHT * 200)
	await physics_frame
	var before_stop := ship.global_position
	check(is_equal_approx(before_stop.x - here.x, 120.0 / Engine.physics_ticks_per_second)
		and ship.velocity == Vector2(120, 0), "speed change")
	var key := InputEventKey.new()
	key.keycode = KEY_S
	key.pressed = true
	root.push_input(key, true)
	await physics_frame
	await physics_frame
	check(not ship.is_moving and ship.velocity == Vector2.ZERO
		and ship.global_position == before_stop, "S stop")
	print("Failures: ", failures)
	quit(1 if failures else 0)
