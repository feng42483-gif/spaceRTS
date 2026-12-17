extends SceneTree

const Sandbox = preload("res://archive/single_3d/sandbox.gd")
var scene: Sandbox
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func click(button: MouseButton, pixel := Vector2.ZERO) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = pixel
	event.pressed = true
	root.push_input(event, true)


func physical_key(code: Key, down: bool) -> void:
	var input := InputEventKey.new()
	input.physical_keycode = code
	input.pressed = down
	Input.parse_input_event(input)
	Input.flush_buffered_events()


func run() -> void:
	scene = load("res://archive/single_3d/sandbox.tscn").instantiate()
	scene.get_node("Ship").flight_height = 1.5
	root.add_child(scene)
	await physics_frame
	var rig := scene.rig
	var camera := rig.camera
	var ship := scene.ship
	check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "orthographic")
	var goal := Vector3(5, 1.5, -3)
	click(MOUSE_BUTTON_RIGHT, camera.unproject_position(goal))
	check(ship.destination.distance_to(goal) < 0.001, "initial picking")
	var before := camera.size
	click(MOUSE_BUTTON_WHEEL_UP)
	check(camera.size < before, "wheel in")
	click(MOUSE_BUTTON_WHEEL_DOWN)
	check(is_equal_approx(camera.size, before), "wheel out")
	rig.zoom(-100.0)
	check(camera.size == rig.min_size, "min size")
	rig.zoom(100.0)
	check(camera.size == rig.max_size, "max size")
	rig.zoom(-6.0)
	var start_yaw := rig.rotation.y
	rig.navigate(Vector2.ZERO, 1, 1.0)
	check(is_equal_approx(rig.rotation.y - start_yaw, deg_to_rad(rig.yaw_speed)), "yaw")
	var center := camera.unproject_position(Vector3.ZERO)
	rig.navigate(Vector2.RIGHT, 0, 0.1)
	var shift := camera.unproject_position(Vector3.ZERO) - center
	check(shift.x < 0 and absf(shift.y) < 0.001, "camera-relative pan")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.relative = Vector2(45, -34)
	drag.position = center + drag.relative
	var anchor: Vector3 = rig.project_to_plane(center, 0)
	click(MOUSE_BUTTON_MIDDLE, center)
	root.push_input(drag, true)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_MIDDLE
	root.push_input(release, true)
	check(camera.unproject_position(anchor).distance_to(drag.position) < 0.01, "middle drag")
	goal = Vector3(-6, 1.5, 3)
	click(MOUSE_BUTTON_RIGHT, camera.unproject_position(goal))
	check(ship.destination.distance_to(goal) < 0.001, "retarget after yaw, pan, drag and zoom")
	var start := ship.global_position
	await physics_frame
	check(ship.global_position.distance_to(goal) < start.distance_to(goal)
		and absf(ship.rotation.y) > 0 and absf(ship.rotation.y) < 0.1, "gradual turn and movement")
	await process_frame
	await process_frame
	check(scene.marker.visible and scene.marker.global_position.distance_to(goal) < 0.001, "marker")
	var level := true
	for i in range(120):
		await physics_frame
		level = level and ship.global_position.y == 1.5
	check(level, "height lock")
	check(not ship.moving and ship.global_position == ship.destination and not scene.marker.visible, "arrival")
	check((-ship.global_basis.z).dot((goal - start).normalized()) > 0.999, "final heading")
	var here := ship.global_position
	ship.move_to(here + Vector3.UP * 20)
	check(not ship.moving, "zero XZ distance")
	ship.move_to(here + Vector3.RIGHT * 0.01)
	await physics_frame
	check(not ship.moving and ship.global_position == ship.destination, "last short step")
	ship.move_to(Vector3(100, 999, 100))
	await physics_frame
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key, true)
	here = ship.global_position
	await physics_frame
	check(not ship.moving and here == ship.global_position and here.y == 1.5, "stop")
	var saved := rig.transform
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E]:
		rig.transform = saved
		physical_key(code, true)
		await process_frame
		await process_frame
		physical_key(code, false)
		var local := saved.affine_inverse() * rig.position
		var yaw := rig.rotation.y - saved.basis.get_euler().y
		var expected := {KEY_W: -local.z, KEY_A: -local.x, KEY_S: local.z,
			KEY_D: local.x, KEY_Q: yaw, KEY_E: -yaw}
		check(expected[code] > 0, OS.get_keycode_string(code))
	print("Failures: ", failures)
	quit(1 if failures else 0)
